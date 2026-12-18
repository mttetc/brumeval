# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pillow", "scipy"]
# ///
"""Prépare une carte extérieure à partir de son plan (content/maps/<id>.json).

Sorties, dans assets/maps/ :
  <id>_splat.png  couches du sol, 4 pixels par mètre : R chemin, G pavés, B sous-bois, A berge
  <id>.json       relief (rivière creusée), tracé lissé de la rivière, ponts, objets placés
  <id>_preview.png  vue de dessus pour vérifier la disposition

Usage : uv run tools/spritegen/mapgen.py [id ...]
"""

import base64
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CONTENT = ROOT / "content" / "maps"
OUT = ROOT / "assets" / "maps"
SPLAT_PER_M = 4
SPACING = 0.5
DEFAULT_WATER = -0.3
PROPS = json.loads((ROOT / "assets" / "sprites" / "props" / "props.json").read_text())
FOOTPRINT = {name: spec["footprint"] for name, spec in PROPS.items()}


def catmull_rom(points, step=0.5):
    """Courbe lisse passant par les points, échantillonnée tous les `step` mètres."""
    p = np.asarray(points, np.float32)
    if len(p) < 3:
        out = [p[0]]
        for a, b in zip(p[:-1], p[1:]):
            n = max(1, int(np.linalg.norm(b - a) / step))
            out += [a + (b - a) * (i / n) for i in range(1, n + 1)]
        return np.array(out, np.float32)
    ext = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        n = max(2, int(np.linalg.norm(p2 - p1) / step))
        for k in range(n):
            t = k / n
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(p[-1])
    return np.array(out, np.float32)


def polyline_distance(px, pz, line):
    """Distance de chaque point (px, pz) à la polyligne."""
    best = np.full(px.shape, 1e9, np.float32)
    for a, b in zip(line[:-1], line[1:]):
        d = b - a
        length2 = float(d @ d) or 1e-6
        t = np.clip(((px - a[0]) * d[0] + (pz - a[1]) * d[1]) / length2, 0, 1)
        dist = np.hypot(px - (a[0] + t * d[0]), pz - (a[1] + t * d[1]))
        best = np.minimum(best, dist)
    return best


def polyline_nearest(px, pz, line):
    """Distance de chaque point à la polyligne, et indice du segment le plus proche."""
    best = np.full(px.shape, 1e9, np.float32)
    index = np.zeros(px.shape, np.int32)
    for k, (a, b) in enumerate(zip(line[:-1], line[1:])):
        d = b - a
        length2 = float(d @ d) or 1e-6
        t = np.clip(((px - a[0]) * d[0] + (pz - a[1]) * d[1]) / length2, 0, 1)
        dist = np.hypot(px - (a[0] + t * d[0]), pz - (a[1] + t * d[1]))
        closer = dist < best
        best = np.where(closer, dist, best)
        index = np.where(closer, k, index)
    return best, index


def river_falls(levels, line, width):
    """Les chutes d'eau : là où le niveau de la rivière descend d'un coup."""
    falls = []
    n = len(levels)
    j = 0
    while j < n - 1:
        if levels[j] - levels[j + 1] > 0.08:
            start = j
            while j < n - 1 and levels[j] - levels[j + 1] > 0.02:
                j += 1
            if levels[start] - levels[j] > 0.6:
                a, b = line[max(start - 3, 0)], line[min(j + 3, n - 1)]
                mid = (line[start] + line[j]) / 2
                falls.append({"at": mid.round(2).tolist(), "top": round(float(levels[start]), 2),
                              "bottom": round(float(levels[j]), 2), "width": width,
                              "angle": round(math.degrees(math.atan2(b[0] - a[0], b[1] - a[1])), 1)})
        j += 1
    return falls


def value_noise(shape, cell, seed):
    rng = np.random.default_rng(seed)
    gh, gw = shape[0] // cell + 2, shape[1] // cell + 2
    grid = rng.random((gh, gw)).astype(np.float32)
    y = np.arange(shape[0]) / cell
    x = np.arange(shape[1]) / cell
    y0, x0 = y.astype(int), x.astype(int)
    fy, fx = (y - y0)[:, None], (x - x0)[None, :]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a = grid[y0][:, x0] * (1 - fx) + grid[y0][:, x0 + 1] * fx
    b = grid[y0 + 1][:, x0] * (1 - fx) + grid[y0 + 1][:, x0 + 1] * fx
    return a * (1 - fy) + b * fy


def polygon_sdf(px, pz, poly):
    """Distance signée au polygone : négative dedans, positive dehors."""
    p = np.asarray(poly, np.float32)
    best = np.full(px.shape, 1e9, np.float32)
    inside = np.zeros(px.shape, bool)
    for a, b in zip(p, np.roll(p, -1, axis=0)):
        d = b - a
        length2 = float(d @ d) or 1e-6
        t = np.clip(((px - a[0]) * d[0] + (pz - a[1]) * d[1]) / length2, 0, 1)
        best = np.minimum(best, np.hypot(px - (a[0] + t * d[0]), pz - (a[1] + t * d[1])))
        crosses = ((a[1] > pz) != (b[1] > pz)) & (px < (b[0] - a[0]) * (pz - a[1]) / ((b[1] - a[1]) or 1e-6) + a[0])
        inside ^= crosses
    return np.where(inside, -best, best)


def shape_sdf(px, pz, shape):
    if "circle" in shape:
        cx, cz, r = shape["circle"]
        return np.hypot(px - cx, pz - cz) - r
    if "rect" in shape:
        rx, rz, rw, rd = shape["rect"]
        return polygon_sdf(px, pz, [[rx, rz], [rx + rw, rz], [rx + rw, rz + rd], [rx, rz + rd]])
    return polygon_sdf(px, pz, shape["poly"])


# Pente la plus forte d'une berge (tangente) : 30°, qu'on monte en marchant.
BANK_SLOPE = 0.55
# Profondeur d'un gué, où l'on marche et se bat ; celle d'une fosse, où l'on nage.
FORD_DEPTH = 0.45
POOL_DEPTH = 1.25


def river_depths(river, line, levels):
    """Profondeur de la rivière le long de son cours : un gué presque partout, des fosses
    où l'on nage là où le plan en pose (`pools`) et au pied de chaque chute."""
    along = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    depths = np.full(len(line), float(river.get("ford", FORD_DEPTH)), np.float32)
    pools = [dict(p) for p in river.get("pools", [])]
    for fall in river_falls(levels, line, river["width"]):
        j = int(np.argmin(np.linalg.norm(line - np.asarray(fall["at"]), axis=1)))
        downstream = min(j + int(3.0 / 0.5), len(line) - 1)
        pools.append({"at": line[downstream].tolist(), "length": 5.0, "depth": POOL_DEPTH})
    for pool in pools:
        j = int(np.argmin(np.linalg.norm(line - np.asarray(pool["at"]), axis=1)))
        reach = float(pool.get("length", 6.0)) / 2
        weight = smoothstep(reach + 3.0, reach, np.abs(along - along[j]))
        depths = np.maximum(depths, depths * (1 - weight) + float(pool.get("depth", POOL_DEPTH)) * weight)
    return depths


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0), 0, 1)
    return t * t * (3 - 2 * t)


def terrain(plan, hx, hz, river_line):
    """Relief en terrasses, à la manière de l'éditeur par blocs d'Acquire.

    Chaque plateau est une forme (polygone, rectangle, cercle) posée à une hauteur. Son bord
    est une falaise quasi verticale (« cliff » ou « wall » pour un mur de pierre) ou une pente
    douce (« slope »). Les rampes et escaliers relient deux niveaux. Renvoie les hauteurs et
    le masque des murs de pierre (pour la texture des parois).

    La rivière suit les terrasses qu'elle traverse : son niveau ne fait que descendre vers
    l'aval, et chaque marche devient une chute d'eau. Renvoie aussi ce niveau, échantillon
    par échantillon, et une carte de profondeur sous l'eau (pour mouiller les berges).
    """
    spec = plan.get("terrain", {})
    shape = hx.shape
    heights = np.full(shape, float(spec.get("base", 0.0)), np.float32)
    walls = np.zeros(shape, np.float32)
    wobble = (value_noise(shape, 5, 11) - 0.5) * 1.2 + (value_noise(shape, 2, 12) - 0.5) * 0.45
    for plateau in spec.get("plateaus", []):
        sdf = shape_sdf(hx, hz, plateau)
        edge = plateau.get("edge", "cliff")
        if edge == "slope":
            soft = float(plateau.get("soft", 4.0))
            t = smoothstep(soft * 0.5, -soft * 0.5, sdf + wobble * 0.6)
        elif edge == "wall":
            t = smoothstep(0.22, -0.22, sdf)
            walls = np.maximum(walls, smoothstep(1.2, 0.4, np.abs(sdf)) * (np.abs(heights - plateau["height"]) > 0.3))
        else:
            t = smoothstep(0.25, -0.25, sdf + wobble * float(plateau.get("rough", 1.0)))
        heights = heights * (1 - t) + float(plateau["height"]) * t

    # Rampes et escaliers : un plan incliné entre deux points, bords nets.
    for ramp in spec.get("ramps", []):
        a = np.asarray(ramp["from"], np.float32)
        b = np.asarray(ramp["to"], np.float32)
        ia = (int(round((a[1] - hz[0, 0]) / SPACING)), int(round((a[0] - hx[0, 0]) / SPACING)))
        ib = (int(round((b[1] - hz[0, 0]) / SPACING)), int(round((b[0] - hx[0, 0]) / SPACING)))
        ha = float(ramp.get("from_height", heights[ia]))
        hb = float(ramp.get("to_height", heights[ib]))
        ramp["from_height"], ramp["to_height"] = ha, hb
        d = b - a
        length = float(np.linalg.norm(d)) or 1e-6
        u = d / length
        along = ((hx - a[0]) * u[0] + (hz - a[1]) * u[1]) / length
        side = np.abs((hx - a[0]) * -u[1] + (hz - a[1]) * u[0])
        half = float(ramp.get("width", 2.4)) / 2
        inside = smoothstep(half + 0.2, half - 0.05, side) * smoothstep(-0.12, 0.0, along) * smoothstep(1.12, 1.0, along)
        inside *= (along > -0.15) & (along < 1.15)
        target = ha + (hb - ha) * np.clip(along, 0, 1)
        heights = heights * (1 - inside) + target * inside

    # Pentes de maison : chaque bâtiment est posé sur un terre-plein à plat.
    for building in plan.get("buildings", []):
        bx, bz = building["pos"]
        hw, hd = building["size"][0] / 2 + 0.6, building["size"][1] / 2 + 0.6
        i = (int(round((bz - hz[0, 0]) / SPACING)), int(round((bx - hx[0, 0]) / SPACING)))
        level = float(building.get("ground", heights[i]))
        building["ground"] = level
        box = np.maximum(np.abs(hx - bx) - hw, np.abs(hz - bz) - hd)
        t = smoothstep(0.6, 0.0, box)
        heights = heights * (1 - t) + level * t

    # La rivière creuse son lit dans ce qui l'entoure, terrasse par terrasse.
    river = plan.get("river")
    levels = None
    wet = np.zeros(shape, np.float32)
    if river is not None:
        offset = float(river.get("level", DEFAULT_WATER))
        ix = np.clip(np.round((river_line[:, 0] - hx[0, 0]) / SPACING).astype(int), 0, shape[1] - 1)
        iz = np.clip(np.round((river_line[:, 1] - hz[0, 0]) / SPACING).astype(int), 0, shape[0] - 1)
        levels = np.minimum.accumulate(heights[iz, ix]) + offset
        dist, index = polyline_nearest(hx, hz, river_line)
        local = levels[index]
        half = river["width"] / 2
        depths = river_depths(river, river_line, levels)
        depth = depths[index]
        edge = half + 0.4
        # Les berges tiennent l'eau : là où le niveau d'amont passe au-dessus d'une terrasse
        # plus basse (au bord d'une chute), le sol remonte en lèvre de roche.
        lip = (dist > half - 0.6) & (dist < half + 2.2)
        heights = np.where(lip, np.maximum(heights, local + 0.15 - np.clip(dist - edge, 0, None) * 1.6), heights)
        # Berge en pente douce (30° au plus) depuis le bord de l'eau : on peut toujours sortir
        # de l'eau en marchant, et le relief qui borde la rivière s'y abaisse.
        # (Continue avec le lit : au bord, berge et lit sont tous deux au niveau de l'eau.)
        heights = np.minimum(heights, local + np.clip(dist - edge, 0, None) * BANK_SLOPE)
        # Le lit : plat au milieu, en pente presque régulière jusqu'au bord (30° au plus
        # dans une fosse).
        across = np.clip((edge - dist) / (edge - half * 0.15), 0, 1)
        profile = 0.65 * across + 0.35 * across * across * (3 - 2 * across)
        heights = np.where(dist < edge, np.minimum(heights, local - depth * profile), heights)
        # Le lit change de segment aux coudes de la rivière : un léger flou, dans l'eau et
        # sur ses bords seulement, efface le pli.
        from scipy import ndimage
        soft = ndimage.gaussian_filter(heights, 0.8)
        near = smoothstep(edge + 1.5, edge + 0.5, dist)
        heights = heights * (1 - near) + soft * near
        wet = np.where(dist < half + 3.0, local, -1000.0).astype(np.float32)

    # Un léger modelé pour que rien ne soit parfaitement plat.
    heights += (value_noise(shape, 7, 13) - 0.5) * 0.12
    return heights, walls, levels, wet


def auto_bridges(plan, paths, river_line):
    """Un pont là où chaque chemin croise la rivière, dans l'axe du chemin."""
    river = plan.get("river")
    if river is None:
        return []
    bridges = []
    for spec, (layer, width, line) in zip(plan.get("paths", []), paths):
        dist = polyline_distance(line[:, 0], line[:, 1], river_line)
        for i in range(1, len(line) - 1):
            if dist[i] <= dist[i - 1] and dist[i] <= dist[i + 1] and dist[i] < 0.8:
                a, b = line[max(i - 3, 0)], line[min(i + 3, len(line) - 1)]
                heading = math.degrees(math.atan2(b[0] - a[0], b[1] - a[1]))
                j = int(np.argmin(np.linalg.norm(river_line - line[i], axis=1)))
                ra, rb = river_line[max(j - 3, 0)], river_line[min(j + 3, len(river_line) - 1)]
                flow = (rb - ra) / (np.linalg.norm(rb - ra) or 1)
                path_dir = (b - a) / (np.linalg.norm(b - a) or 1)
                crossing = abs(float(flow[0] * path_dir[1] - flow[1] * path_dir[0])) or 0.3
                bridges.append({"pos": line[i].round(2).tolist(), "angle": round(heading, 1),
                                "length": round(river["width"] / max(crossing, 0.45) + 3.2, 2),
                                "width": round(max(width + 0.8, 2.4), 2),
                                "kind": spec.get("bridge", "stone" if layer == "cobble" else "wood"),
                                "index": j})
    return bridges


def build(map_id: str):
    plan = json.loads((CONTENT / f"{map_id}.json").read_text())
    x0, z0, w, d = plan["bounds"]

    # --- Couches du sol -----------------------------------------------------
    sw, sh = int(w * SPLAT_PER_M), int(d * SPLAT_PER_M)
    sx = x0 + (np.arange(sw) + 0.5) / SPLAT_PER_M
    sz = z0 + (np.arange(sh) + 0.5) / SPLAT_PER_M
    gx, gz = np.meshgrid(sx, sz)
    wobble = (value_noise((sh, sw), 6, 7) - 0.5) * 0.9
    layers = {name: np.zeros((sh, sw), np.float32) for name in ("path", "cobble", "forest", "sand")}

    river = plan.get("river")
    river_line = catmull_rom(river["points"]) if river else None
    if river:
        dist = polyline_distance(gx, gz, river_line)
        layers["sand"] = np.clip((river["width"] / 2 + 1.3 + wobble - dist) / 0.6, 0, 1)

    paths = [(p["layer"], p["width"], catmull_rom(p["points"])) for p in plan.get("paths", [])]
    for layer, width, line in paths:
        dist = polyline_distance(gx, gz, line)
        layers[layer] = np.maximum(layers[layer], np.clip((width / 2 + wobble * 0.6 - dist) / 0.4, 0, 1))
    for area in plan.get("areas", []):
        if "circle" in area:
            cx, cz, r = area["circle"]
            value = np.clip((r + wobble - np.hypot(gx - cx, gz - cz)) / 0.5, 0, 1)
        else:
            rx, rz, rw, rd = area["rect"]
            edge = area.get("edge", 1.0)
            inside = np.minimum.reduce([gx - rx, rx + rw - gx, gz - rz, rz + rd - gz])
            value = np.clip((inside + wobble * edge * 0.8) / edge, 0, 1)
        layers[area["layer"]] = np.maximum(layers[area["layer"]], value)
    layers["forest"] *= 1 - np.maximum(layers["path"], layers["cobble"])
    splat = np.dstack([layers["path"], layers["cobble"], layers["forest"], layers["sand"]])
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray((splat * 255).round().astype(np.uint8), "RGBA").save(OUT / f"{map_id}_splat.png")

    # --- Relief : terrasses, rampes, terre-pleins, lit de la rivière ------------
    nx, nz = int(w / SPACING) + 1, int(d / SPACING) + 1
    hx, hz = np.meshgrid(x0 + np.arange(nx) * SPACING, z0 + np.arange(nz) * SPACING)
    heights, walls, levels, wet = terrain(plan, hx, hz, river_line)
    # Profondeur sous l'eau voisine, de -0,5 (sec) à 1,5 m, sur un octet par point.
    below = np.clip((wet - heights + 0.5) / 2.0, 0, 1)
    falls = river_falls(levels, river_line, river["width"]) if river else []
    # Occlusion de cavité : le pied des parois et des murs reste dans la pénombre.
    from scipy import ndimage
    higher = ndimage.maximum_filter(heights, size=7, mode="nearest")
    cavity = np.clip((ndimage.gaussian_filter(higher, 1.0) - heights - 0.2) / 1.6, 0, 1)
    gy, gx_ = np.gradient(heights, SPACING)
    steep = np.hypot(gx_, gy)
    Image.fromarray((np.clip(walls, 0, 1) * 255).astype(np.uint8), "L").save(OUT / f"{map_id}_walls.png")

    def height_at(x, z):
        fx = (x - x0) / SPACING
        fz = (z - z0) / SPACING
        ix, iz = int(np.clip(fx, 0, nx - 2)), int(np.clip(fz, 0, nz - 2))
        tx, tz = fx - ix, fz - iz
        top = heights[iz, ix] * (1 - tx) + heights[iz, ix + 1] * tx
        bottom = heights[iz + 1, ix] * (1 - tx) + heights[iz + 1, ix + 1] * tx
        return float(top * (1 - tz) + bottom * tz)

    def steepness(x, z, radius=0.8):
        ix = int(np.clip((x - x0) / SPACING, 0, nx - 1))
        iz = int(np.clip((z - z0) / SPACING, 0, nz - 1))
        r = int(math.ceil(radius / SPACING))
        return float(steep[max(iz - r, 0):iz + r + 1, max(ix - r, 0):ix + r + 1].max())

    # --- Ponts : là où les chemins traversent la rivière -----------------------
    bridges = auto_bridges(plan, paths, river_line)
    for bridge in bridges:
        bx, bz = bridge["pos"]
        rad = math.radians(bridge["angle"])
        half = bridge["length"] / 2
        ends = [height_at(bx + math.sin(rad) * half * s_, bz + math.cos(rad) * half * s_) for s_ in (-1, 1)]
        bridge["water"] = round(float(levels[bridge["index"]]), 2)
        bridge["deck"] = round(max(ends + [bridge["water"] + 0.35]), 2)

    # --- Objets : ceux du plan, puis ceux semés ---------------------------------
    placed = [[name, float(x), float(z), False, round(height_at(x, z), 2)] for name, x, z in plan.get("props", [])]
    blockers = [(x, z, FOOTPRINT.get(name, 0.3)) for name, x, z, *_ in placed]
    footprints = [(b["pos"][0], b["pos"][1], b["size"][0] / 2, b["size"][1] / 2) for b in plan.get("buildings", [])]
    clear = [c["circle"] for c in plan.get("clear", [])]

    def free(x, z, keep, walkable):
        if not (x0 + 1 < x < x0 + w - 1 and z0 + 1 < z < z0 + d - 1):
            return False
        if steepness(x, z, 0.4 if walkable else 1.0) > 0.9:
            return False
        for bx, bz, hw, hd in footprints:
            if abs(x - bx) < hw + keep + (0.5 if walkable else 1.8) and abs(z - bz) < hd + keep + (0.5 if walkable else 2.4):
                return False
        if river is not None:
            if polyline_distance(np.array([x]), np.array([z]), river_line)[0] < river["width"] / 2 + (0.4 if walkable else keep + 0.6):
                return False
        for _, width, line in paths:
            if polyline_distance(np.array([x]), np.array([z]), line)[0] < width / 2 + (0.2 if walkable else keep + 0.4):
                return False
        if not walkable:
            for cx, cz, r in clear:
                if math.hypot(x - cx, z - cz) < r:
                    return False
        else:
            iz = int((z - z0) * SPLAT_PER_M)
            ix = int((x - x0) * SPLAT_PER_M)
            if splat[iz, ix, 1] > 0.2 or splat[iz, ix, 0] > 0.2:
                return False
        for bx, bz, r in blockers:
            if math.hypot(x - bx, z - bz) < r + keep:
                return False
        return True

    for rule in plan.get("scatter", []):
        rng = np.random.default_rng(rule["seed"])
        rx, rz, rw, rd = rule["rect"]
        step = rule["spacing"]
        walkable = rule.get("walkable", False)
        for cz in np.arange(rz, rz + rd, step):
            for cx in np.arange(rx, rx + rw, step):
                if rng.random() > rule["density"]:
                    continue
                x = float(cx + rng.uniform(0.1, 0.9) * step)
                z = float(cz + rng.uniform(0.1, 0.9) * step)
                name = str(rng.choice(rule["props"]))
                if not free(x, z, rule["keep"] if not walkable else 0.0, walkable):
                    continue
                placed.append([name, round(x, 2), round(z, 2), bool(rng.random() < 0.5), round(height_at(x, z), 2)])
                if not walkable:
                    blockers.append((x, z, FOOTPRINT.get(name, 0.3)))

    data = {
        "ground": {"origin": [x0, z0], "spacing": SPACING, "size": [nx, nz],
                   "heights": base64.b64encode(heights.astype("<f4").tobytes()).decode(),
                   "wet": base64.b64encode((below * 255).round().astype(np.uint8).tobytes()).decode(),
                   "cavity": base64.b64encode((cavity * 255).round().astype(np.uint8).tobytes()).decode()},
        "splat": {"origin": [x0, z0], "size": [w, d], "per_meter": SPLAT_PER_M},
        "river": {"center": river_line.round(2).tolist(), "width": river["width"],
                  "depths": river_depths(river, river_line, levels).round(2).tolist(),
                  "levels": levels.round(2).tolist(), "falls": falls} if river else None,
        "bridges": bridges,
        "props": placed,
        "ramps": plan.get("terrain", {}).get("ramps", []),
        "buildings": {b["id"]: b["ground"] for b in plan.get("buildings", [])},
    }
    problems = check_layout(plan, paths, bridges, river_line, height_at)
    (OUT / f"{map_id}.json").write_text(json.dumps(data, separators=(",", ":")))
    preview(map_id, plan, splat, heights, placed, bridges, below)
    counts = {}
    for name, *_ in placed:
        counts[name] = counts.get(name, 0) + 1
    print(map_id, "ponts :", [(b["kind"], b["pos"], b["deck"]) for b in bridges])
    print(map_id, "chutes :", [(f["at"], round(f["top"] - f["bottom"], 1)) for f in falls])
    print(map_id, "objets :", len(placed), counts)
    for problem in problems:
        print("PROBLÈME :", problem)
    if problems:
        sys.exit(f"{map_id} : {len(problems)} problème(s) de plan")


def door_front(building):
    """Le point devant la porte d'un bâtiment (les portes donnent au sud, vers la caméra)."""
    door = building.get("door", {})
    return (building["pos"][0] + float(door.get("offset", 0.0)), building["pos"][1] + building["size"][1] / 2 + 1.4)


def check_layout(plan, paths, bridges, river_line, height_at):
    """Ce qu'un plan de village ne doit jamais faire : un chemin qui traverse une maison,
    qui finit dans le vide, qui franchit un mur sans escalier ; un pont qui débouche sur
    un bâtiment. Renvoie la liste des problèmes."""
    problems = []
    x0, z0, w, d = plan["bounds"]
    buildings = plan.get("buildings", [])
    ramps = plan.get("terrain", {}).get("ramps", [])
    river = plan.get("river")
    # Un chemin peut finir devant une porte, à un lieu nommé, au pied ou en haut d'un
    # escalier ou d'une rampe (qui le prolonge), sur une place, à un autre chemin ou au
    # bord de la carte.
    anchors = [door_front(b) for b in buildings] + [tuple(v) for v in plan.get("spots", {}).values()]
    anchors += [tuple(r[end]) for r in ramps for end in ("from", "to")]
    areas = [a["circle"] for a in plan.get("areas", []) if "circle" in a and a["layer"] in ("cobble", "path")]

    def inside_building(x, z, margin):
        for b in buildings:
            if abs(x - b["pos"][0]) < b["size"][0] / 2 + margin and abs(z - b["pos"][1]) < b["size"][1] / 2 + margin:
                return b["id"]
        return None

    def on_ramp(x, z):
        for r in ramps:
            a, b = np.asarray(r["from"], np.float32), np.asarray(r["to"], np.float32)
            u = (b - a) / (np.linalg.norm(b - a) or 1)
            t = float(np.dot(np.array([x, z]) - a, u))
            side = abs(float((x - a[0]) * -u[1] + (z - a[1]) * u[0]))
            if -1.0 < t < np.linalg.norm(b - a) + 1.0 and side < r.get("width", 2.4) / 2 + 0.6:
                return True
        return False

    def near_river(x, z):
        return river is not None and polyline_distance(np.array([x]), np.array([z]), river_line)[0] < river["width"] / 2 + 2.5

    for n, (layer, width, line) in enumerate(paths):
        label = f"chemin {n} ({plan['paths'][n]['points'][0]} → {plan['paths'][n]['points'][-1]})"
        crossed = set()
        for i, (x, z) in enumerate(line):
            hit = inside_building(x, z, width / 2 - 0.15)
            if hit and hit not in crossed:
                crossed.add(hit)
                problems.append(f"{label} traverse « {hit} » en ({x:.1f}, {z:.1f})")
            if i > 0:
                px, pz = line[i - 1]
                rise = abs(height_at(x, z) - height_at(px, pz)) / max(math.hypot(x - px, z - pz), 1e-3)
                if rise > 0.7 and not on_ramp(x, z) and not near_river(x, z):
                    problems.append(f"{label} franchit un mur en ({x:.1f}, {z:.1f}), {math.degrees(math.atan(rise)):.0f}°")
                    break
        for end in (line[0], line[-1]):
            x, z = float(end[0]), float(end[1])
            fine = any(math.hypot(x - ax, z - az) < 1.3 for ax, az in anchors)
            fine = fine or any(math.hypot(x - cx, z - cz) < r for cx, cz, r in areas)
            fine = fine or not (x0 + 2 < x < x0 + w - 2 and z0 + 2 < z < z0 + d - 2)
            for m, (_, _, other) in enumerate(paths):
                if m != n and np.min(np.hypot(other[:, 0] - x, other[:, 1] - z)) < 1.0:
                    fine = True
            if not fine:
                problems.append(f"{label} finit dans le vide en ({x:.1f}, {z:.1f})")
    for bridge in bridges:
        rad = math.radians(bridge["angle"])
        for s_ in (-1, 1):
            x = bridge["pos"][0] + math.sin(rad) * bridge["length"] / 2 * s_
            z = bridge["pos"][1] + math.cos(rad) * bridge["length"] / 2 * s_
            hit = inside_building(x, z, 1.5)
            if hit:
                problems.append(f"le pont en {bridge['pos']} débouche sur « {hit} » en ({x:.1f}, {z:.1f})")
    return problems


def preview(map_id, plan, splat, heights, placed, bridges, below):
    colors = {"grass": (95, 141, 62), "path": (156, 123, 82), "cobble": (141, 138, 134), "forest": (63, 90, 46), "sand": (196, 174, 128)}
    img = np.zeros(splat.shape[:2] + (3,), np.float32)
    img[:] = colors["grass"]
    for i, name in enumerate(("path", "cobble", "forest", "sand")):
        a = (splat[..., i] > 0.5)[..., None]
        img = np.where(a, np.array(colors[name], np.float32), img)
    x0, z0, w, d = plan["bounds"]
    hz = np.clip(((np.arange(img.shape[0]) + 0.5) / SPLAT_PER_M) / SPACING, 0, heights.shape[0] - 1).astype(int)
    hx = np.clip(((np.arange(img.shape[1]) + 0.5) / SPLAT_PER_M) / SPACING, 0, heights.shape[1] - 1).astype(int)
    sampled = heights[hz][:, hx]
    gy, gx = np.gradient(sampled)
    shade = np.clip(1.0 + (gx * -0.6 + gy * -0.8) * 1.5, 0.45, 1.5)
    img = img * shade[..., None] * (0.8 + 0.06 * np.clip(sampled, -2, 6))[..., None]
    water = below[hz][:, hx] > 0.27
    img[water] = (58, 110, 150)
    img = np.clip(img, 0, 255)
    im = Image.fromarray(img.astype(np.uint8))
    from PIL import ImageDraw
    draw = ImageDraw.Draw(im)
    s = SPLAT_PER_M
    for b in plan.get("buildings", []):
        bx, bz = b["pos"]
        hw, hd = b["size"][0] / 2, b["size"][1] / 2
        draw.rectangle([(bx - hw - x0) * s, (bz - hd - z0) * s, (bx + hw - x0) * s, (bz + hd - z0) * s], fill=(170, 80, 60))
    for br in bridges:
        bx, bz = br["pos"]
        draw.ellipse([(bx - 1.5 - x0) * s, (bz - 1.5 - z0) * s, (bx + 1.5 - x0) * s, (bz + 1.5 - z0) * s], fill=(120, 90, 60))
    for name, x, z, *_ in placed:
        r = 0.6 if name.startswith(("oak", "pine")) else 0.25
        col = (30, 70, 30) if name.startswith(("oak", "pine")) else (220, 220, 120)
        draw.ellipse([(x - r - x0) * s, (z - r - z0) * s, (x + r - x0) * s, (z + r - z0) * s], fill=col)
    for name, x, z in plan.get("enemies", []):
        draw.rectangle([(x - 0.6 - x0) * s, (z - 0.6 - z0) * s, (x + 0.6 - x0) * s, (z + 0.6 - z0) * s], fill=(220, 40, 40))
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(OUT / f"{map_id}_preview.png")


if __name__ == "__main__":
    for map_id in sys.argv[1:] or [p.stem for p in CONTENT.glob("*.json") if json.loads(p.read_text()).get("kind") == "outdoor"]:
        build(map_id)
