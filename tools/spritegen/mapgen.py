# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pillow"]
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

    # --- Relief : la rivière creuse son lit ------------------------------------
    nx, nz = int(w / SPACING) + 1, int(d / SPACING) + 1
    hx, hz = np.meshgrid(x0 + np.arange(nx) * SPACING, z0 + np.arange(nz) * SPACING)
    heights = np.zeros((nz, nx), np.float32)
    if river:
        dist = polyline_distance(hx, hz, river_line)
        half = river["width"] / 2
        t = np.clip((half + 0.9 - dist) / 2.2, 0, 1)
        heights -= river["depth"] * t * t * (3 - 2 * t)

    # --- Ponts : posés en travers de la rivière, au point le plus proche -------
    bridges = []
    if river:
        for bridge in river.get("bridges", []):
            near = np.asarray(bridge["near"], np.float32)
            i = int(np.argmin(np.linalg.norm(river_line - near, axis=1)))
            a, b = river_line[max(i - 2, 0)], river_line[min(i + 2, len(river_line) - 1)]
            along = math.degrees(math.atan2(b[0] - a[0], b[1] - a[1]))
            bridges.append({"pos": river_line[i].round(2).tolist(), "angle": round(along + 90.0, 1),
                            "length": river["width"] + 3.0, "width": bridge["width"], "kind": bridge.get("kind", "wood"),
                            "index": i})

    # --- Objets : ceux du plan, puis ceux semés ---------------------------------
    placed = [[name, float(x), float(z), False] for name, x, z in plan.get("props", [])]
    blockers = [(x, z, FOOTPRINT.get(name, 0.3)) for name, x, z, _ in placed]
    footprints = [(b["pos"][0], b["pos"][1], b["size"][0] / 2, b["size"][1] / 2) for b in plan.get("buildings", [])]
    clear = [c["circle"] for c in plan.get("clear", [])]

    def free(x, z, keep, walkable):
        if not (x0 + 1 < x < x0 + w - 1 and z0 + 1 < z < z0 + d - 1):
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
                placed.append([name, round(x, 2), round(z, 2), bool(rng.random() < 0.5)])
                if not walkable:
                    blockers.append((x, z, FOOTPRINT.get(name, 0.3)))

    data = {
        "ground": {"origin": [x0, z0], "spacing": SPACING, "size": [nx, nz],
                   "heights": base64.b64encode(heights.astype("<f4").tobytes()).decode()},
        "splat": {"origin": [x0, z0], "size": [w, d], "per_meter": SPLAT_PER_M},
        "river": {"center": river_line.round(2).tolist(), "width": river["width"], "depth": river["depth"]} if river else None,
        "bridges": bridges,
        "props": placed,
    }
    (OUT / f"{map_id}.json").write_text(json.dumps(data, separators=(",", ":")))
    preview(map_id, plan, splat, heights, placed, bridges)
    counts = {}
    for name, *_ in placed:
        counts[name] = counts.get(name, 0) + 1
    print(map_id, "objets :", len(placed), counts)


def preview(map_id, plan, splat, heights, placed, bridges):
    colors = {"grass": (95, 141, 62), "path": (156, 123, 82), "cobble": (141, 138, 134), "forest": (63, 90, 46), "sand": (196, 174, 128)}
    img = np.zeros(splat.shape[:2] + (3,), np.float32)
    img[:] = colors["grass"]
    for i, name in enumerate(("path", "cobble", "forest", "sand")):
        a = (splat[..., i] > 0.5)[..., None]
        img = np.where(a, np.array(colors[name], np.float32), img)
    x0, z0, w, d = plan["bounds"]
    hz = np.clip(((np.arange(img.shape[0]) + 0.5) / SPLAT_PER_M) / SPACING, 0, heights.shape[0] - 1).astype(int)
    hx = np.clip(((np.arange(img.shape[1]) + 0.5) / SPLAT_PER_M) / SPACING, 0, heights.shape[1] - 1).astype(int)
    water = heights[hz][:, hx] < -0.35
    img[water] = (58, 110, 150)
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
    for name, x, z, _ in placed:
        r = 0.6 if name.startswith(("oak", "pine")) else 0.25
        col = (30, 70, 30) if name.startswith(("oak", "pine")) else (220, 220, 120)
        draw.ellipse([(x - r - x0) * s, (z - r - z0) * s, (x + r - x0) * s, (z + r - z0) * s], fill=col)
    for name, x, z in plan.get("enemies", []):
        draw.rectangle([(x - 0.6 - x0) * s, (z - 0.6 - z0) * s, (x + 0.6 - x0) * s, (z + 0.6 - z0) * s], fill=(220, 40, 40))
    im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(OUT / f"{map_id}_preview.png")


if __name__ == "__main__":
    for map_id in sys.argv[1:] or [p.stem for p in CONTENT.glob("*.json") if json.loads(p.read_text()).get("kind") == "outdoor"]:
        build(map_id)
