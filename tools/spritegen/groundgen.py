# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pillow", "scipy"]
# ///
"""Textures du sol et des parois, peintes au pixel, à 64 pixels par mètre.

Comme dans le HD-2D d'Acquire, le décor est plus fin que les personnages : chaque
texture fait 256 pixels de côté et couvre 4 mètres. Pas de grands aplats : le fond
reste doux et peu contrasté, le détail vient de petits éléments dessinés un par un
(brins d'herbe, feuilles, cailloux, pavés, dalles de roche), chacun avec son reflet,
son ombre portée et une nuance qui lui est propre. Les grandes variations (lumière,
teinte) sont laissées au moteur, qui les peint à l'échelle du monde.

Chaque texture a sa carte de normales (<nom>_n.png, convention OpenGL), tirée du
relief peint, pour que le soleil du jeu accroche les reliefs.

Usage : uv run tools/spritegen/groundgen.py
"""

from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from color import hex_to_rgb, ramp

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures"
SIZE = 256


# --- Outils --------------------------------------------------------------------

def tones(base: str, contrast: float = 1.0) -> np.ndarray:
    return np.array([hex_to_rgb(c) for c in ramp(base, contrast)], np.float32)


def noise(cells: int, seed: int, octaves: int = 3, size: int = SIZE) -> np.ndarray:
    """Bruit de valeur périodique, entre 0 et 1, raccordable sur les bords."""
    rng = np.random.default_rng(seed)
    total = np.zeros((size, size), np.float32)
    amp, norm = 1.0, 0.0
    for o in range(octaves):
        n = cells * (2 ** o)
        grid = rng.random((n, n)).astype(np.float32)
        t = np.arange(size) * n / size
        i0 = np.floor(t).astype(int)
        f = t - i0
        f = f * f * (3 - 2 * f)
        i1 = (i0 + 1) % n
        a = grid[i0][:, i0] * (1 - f)[None, :] + grid[i0][:, i1] * f[None, :]
        b = grid[i1][:, i0] * (1 - f)[None, :] + grid[i1][:, i1] * f[None, :]
        total += (a * (1 - f)[:, None] + b * f[:, None]) * amp
        norm += amp
        amp *= 0.5
    return total / norm


def fine_dither(seed: int) -> np.ndarray:
    """Bruit haute fréquence centré (bruit blanc moins son flou) : grain sans motif."""
    rng = np.random.default_rng(seed)
    white = rng.random((SIZE, SIZE)).astype(np.float32)
    return white - ndimage.uniform_filter(white, 3, mode="wrap")


def to_index(tone: np.ndarray, seed: int, amount: float = 0.5) -> np.ndarray:
    """Valeur continue (en tons) vers un indice de ton, bords tramés au pixel."""
    return np.clip(np.round(tone + fine_dither(seed) * amount * 1.1), 0, 5).astype(int)


def periodic_voronoi(count: int, seed: int, stretch=(1.0, 1.0), jitter: float = 1.0):
    """Cellules de Voronoï raccordables : propriétaire, distance au bord, décalage au centre."""
    rng = np.random.default_rng(seed)
    side = int(np.ceil(np.sqrt(count)))
    cell = SIZE / side
    grid = np.stack(np.meshgrid(np.arange(side), np.arange(side)), -1).reshape(-1, 2).astype(np.float32)
    pts = (grid + 0.5 + (rng.random(grid.shape) - 0.5) * jitter) * cell
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    best = np.full((SIZE, SIZE), 1e9, np.float32)
    second = np.full((SIZE, SIZE), 1e9, np.float32)
    owner = np.zeros((SIZE, SIZE), int)
    off_x = np.zeros((SIZE, SIZE), np.float32)
    off_y = np.zeros((SIZE, SIZE), np.float32)
    sx, sy = stretch
    for i, (px, py) in enumerate(pts):
        dx = (xx - px + SIZE / 2) % SIZE - SIZE / 2
        dy = (yy - py + SIZE / 2) % SIZE - SIZE / 2
        d = np.hypot(dx / sx, dy / sy)
        closer = d < best
        second = np.where(closer, best, np.minimum(second, d))
        owner = np.where(closer, i, owner)
        off_x = np.where(closer, dx, off_x)
        off_y = np.where(closer, dy, off_y)
        best = np.minimum(best, d)
    return owner, (second - best) * 0.5, off_x, off_y, len(pts)


def light_from(height: np.ndarray, strength: float) -> np.ndarray:
    """Éclairage peint du relief : lumière en haut à gauche, comme le soleil du jeu."""
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5
    return np.clip((-gx * 0.6 - gy * 0.8) * strength, -1.5, 1.5)


def save(name: str, rgb: np.ndarray, height: np.ndarray, bump: float):
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray((np.clip(rgb, 0, 1) * 255).round().astype(np.uint8)).save(OUT / f"{name}.png")
    h = ndimage.gaussian_filter(height.astype(np.float32), 0.6, mode="wrap")
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * bump
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * bump
    n = np.dstack([-gx, gy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).round().astype(np.uint8)).save(OUT / f"{name}_n.png")


def put(img, height, x, y, color, h=None):
    y %= SIZE
    x %= SIZE
    img[y, x] = color
    if h is not None:
        height[y, x] = max(height[y, x], h)


# --- Herbe ---------------------------------------------------------------------

def grass(name: str, base: str, tip: str, seed: int, tufts: int, flowers: int):
    """Herbe vue de haut : un fond sombre (l'ombre entre les brins) couvert de touffes.

    Chaque touffe est un petit éventail de brins : pied sombre, corps moyen, pointe
    claire, et une ombre portée sous la touffe. Les touffes sont dessinées de
    l'arrière vers l'avant pour se recouvrir comme une vraie pelouse.
    """
    pal = tones(base)
    light = tones(tip)
    rng = np.random.default_rng(seed)
    soft = noise(4, seed) * 0.6 + noise(16, seed + 1, 2) * 0.4
    img = pal[to_index(1.9 + (soft - 0.5) * 1.2, seed + 2, 0.3)]
    height = soft * 0.1

    blades = []
    for _ in range(tufts):
        cx, cy = int(rng.integers(0, SIZE)), int(rng.integers(0, SIZE))
        size = rng.uniform(0.7, 1.3)
        count = int(rng.integers(4, 8))
        bright = rng.random()
        for b in range(count):
            spread = (b - (count - 1) / 2) / max(count - 1, 1)
            blades.append((cy, cx + int(round(spread * 4 * size)), int(round(rng.uniform(4, 8) * size)),
                           spread * 3.0 + rng.normal(0, 0.4), bright))
    blades.sort(key=lambda b: b[0])
    for y, x, length, lean, bright in blades:
        put(img, height, x, y + 1, pal[0] if bright < 0.3 else pal[1])
        put(img, height, x + 1, y + 1, pal[1])
        for k in range(length):
            t = k / max(length - 1, 1)
            px = x + int(round(lean * t * t))
            py = y - k
            if k == 0:
                c = pal[1]
            elif t < 0.4:
                c = pal[2]
            elif t < 0.85:
                c = pal[3]
            else:
                c = (light[4] if bright > 0.85 else pal[4])
            if bright < 0.25 and t > 0.4:
                c = pal[2] if t < 0.85 else pal[3]
            put(img, height, px, py, c, 0.3 + 0.7 * (k + 1) / length)

    palettes = [tones(c) for c in ("#f4efe2", "#f0cc52", "#e796b4", "#9fb6ea")]
    for _ in range(flowers):
        x, y = rng.integers(0, SIZE, 2)
        petal = palettes[int(rng.integers(0, len(palettes)))]
        for dx in (-1, 0, 1):
            put(img, height, x + dx, y + 2, pal[0])
        put(img, height, x, y + 1, pal[2])
        for dx, dy, t in ((-1, 0, 3), (1, 0, 3), (0, -1, 5), (0, 1, 2), (-1, -1, 4)):
            put(img, height, x + dx, y + dy, petal[t], 0.9)
        put(img, height, x, y, tones("#e2a83a")[4], 1.0)
    save(name, img, height, 2.0)


# --- Sous-bois ------------------------------------------------------------------

def forest_floor():
    moss = tones("#46612f")
    earth = tones("#5a4630")
    rng = np.random.default_rng(7)
    mix = noise(6, 70) * 0.7 + noise(24, 71, 2) * 0.3
    soft = noise(12, 72, 2)
    tone = 2.1 + (soft - 0.5) * 1.1
    is_moss = (mix + fine_dither(73) * 0.25) > 0.47
    idx = to_index(tone, 74, 0.45)
    img = np.where(is_moss[..., None], moss[idx], earth[idx])
    height = soft * 0.2

    # Aiguilles de pin et brindilles.
    needle = tones("#7a5c38")
    for _ in range(900):
        x, y = rng.integers(0, SIZE, 2)
        dx, dy = [(1, 0), (1, 1), (1, -1), (0, 1)][int(rng.integers(0, 4))]
        t = int(rng.integers(2, 5))
        for k in range(int(rng.integers(2, 5))):
            put(img, height, x + dx * k, y + dy * k, needle[t if k else t - 1], 0.3)
    for _ in range(30):
        x, y = rng.integers(0, SIZE, 2).astype(float)
        angle = rng.uniform(0, np.pi)
        for k in range(int(rng.integers(6, 16))):
            angle += rng.normal(0, 0.25)
            x += np.cos(angle)
            y += np.sin(angle) * 0.6
            put(img, height, int(x), int(y) + 1, earth[0])
            put(img, height, int(x), int(y), needle[1] if k % 3 else needle[3], 0.6)

    # Feuilles mortes : petits ovales avec un reflet et une ombre portée.
    leaves = [tones(c) for c in ("#b8682e", "#c49a3c", "#8a5a30", "#94402a", "#7a7a34")]
    for _ in range(420):
        x, y = rng.integers(0, SIZE, 2)
        leaf = leaves[int(rng.integers(0, len(leaves)))]
        wide = rng.random() < 0.5
        cells = [(0, 0), (1, 0), (0, 1), (1, 1)] + ([(2, 0), (-1, 1)] if wide else [(0, -1), (1, 2)])
        for dx, dy in cells:
            put(img, height, x + dx + 1, y + dy + 1, earth[1])
        for dx, dy in cells:
            put(img, height, x + dx, y + dy, leaf[3], 0.7)
        put(img, height, x, y, leaf[4], 0.8)
        put(img, height, x + 1, y + 1, leaf[2], 0.6)

    # Touffes de mousse.
    for _ in range(500):
        x, y = rng.integers(0, SIZE, 2)
        for k in range(int(rng.integers(2, 4))):
            put(img, height, x, y - k, moss[2 + k], 0.4 + 0.2 * k)
        put(img, height, x, y + 1, moss[1])
    save("forest_floor", img, height, 2.0)


# --- Terre, sable, lit de rivière -----------------------------------------------

def pebble(img, height, x, y, pal, under, r):
    """Petit caillou bombé : reflet en haut à gauche, ombre en bas, ombre portée."""
    for dy in range(-r, r + 1):
        for dx in range(-r - 1, r + 2):
            if (dx / (r + 1.2)) ** 2 + (dy / (r + 0.4)) ** 2 > 1:
                continue
            put(img, height, x + dx + 1, y + dy + 1, under)
    for dy in range(-r, r + 1):
        for dx in range(-r - 1, r + 2):
            d = (dx / (r + 1.2)) ** 2 + (dy / (r + 0.4)) ** 2
            if d > 1:
                continue
            lit = -dx * 0.5 - dy
            t = 3 if abs(lit) < r * 0.6 else (4 if lit > 0 else 2)
            if dy == r:
                t = 1
            put(img, height, x + dx, y + dy, pal[t], 0.5 + 0.5 * (1 - d))
    put(img, height, x - 1, y - r, pal[5], 1.0)


def dirt(name: str, base: str, stone: str, seed: int, pebbles: int, specks: int, cracks: int):
    pal = tones(base)
    rock = tones(stone)
    rng = np.random.default_rng(seed)
    soft = noise(6, seed) * 0.55 + noise(24, seed + 1, 2) * 0.45
    img = pal[to_index(2.6 + (soft - 0.5) * 1.4, seed + 2, 0.5)]
    height = soft * 0.25
    for _ in range(specks):
        x, y = rng.integers(0, SIZE, 2)
        put(img, height, x, y, pal[1] if rng.random() < 0.5 else pal[4])
    for _ in range(cracks):
        x, y = rng.integers(0, SIZE, 2).astype(float)
        angle = rng.uniform(0, 2 * np.pi)
        for _ in range(int(rng.integers(5, 14))):
            angle += rng.normal(0, 0.5)
            x += np.cos(angle)
            y += np.sin(angle)
            put(img, height, int(x), int(y), pal[1])
            height[int(y) % SIZE, int(x) % SIZE] = 0.0
    for _ in range(pebbles):
        x, y = rng.integers(0, SIZE, 2)
        r = int(rng.choice([0, 1, 1, 1, 2, 2, 3]))
        pebble(img, height, int(x), int(y), rock if rng.random() < 0.7 else pal, pal[1], r)
    save(name, img, height, 2.5)


def riverbed():
    rng = np.random.default_rng(5)
    owner, edge, ox, oy, n = periodic_voronoi(420, 50, jitter=0.9)
    stones = [tones(c) for c in ("#6e6a5e", "#5c6268", "#7a6a52", "#4e5048", "#837b6a")]
    choice = rng.integers(0, len(stones), n)
    base = rng.uniform(2.2, 3.2, n)
    dome = np.clip(edge / 4.0, 0, 1)
    height = np.sqrt(dome) * rng.uniform(0.6, 1.0, n)[owner]
    tone = base[owner] + light_from(height, 6.0) - (edge < 1.0) * 1.6
    idx = to_index(tone, 51, 0.35)
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    for k, pal in enumerate(stones):
        img = np.where((choice[owner] == k)[..., None], pal[idx], img)
    algae = tones("#4f6a3a")
    patch = (noise(6, 52) > 0.58) & (height > 0.5) & (fine_dither(53) > -0.1)
    img = np.where(patch[..., None], algae[np.clip(idx, 1, 4)], img)
    silt = tones("#3e3a32")
    img = np.where((edge < 1.0)[..., None], silt[1 + (fine_dither(54) > 0.1).astype(int)], img)
    save("riverbed", img, height, 3.0)


# --- Pavés ----------------------------------------------------------------------

def cobble():
    rng = np.random.default_rng(11)
    owner, edge, ox, oy, n = periodic_voronoi(144, 11, stretch=(1.15, 0.9), jitter=0.8)
    stones = [tones(c, 1.05) for c in ("#8f8b85", "#9a8f7e", "#7e848c", "#857a6c")]
    choice = rng.integers(0, len(stones), n)
    base = rng.uniform(2.4, 3.3, n)
    dome = np.clip((edge - 1.2) / 6.0, 0, 1)
    height = (1 - (1 - dome) ** 2) * rng.uniform(0.7, 1.0, n)[owner] + noise(32, 12, 2) * 0.08
    tone = base[owner] + light_from(height, 9.0) + (noise(24, 13, 2) - 0.5) * 0.8
    idx = to_index(tone, 14, 0.4)
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    for k, pal in enumerate(stones):
        img = np.where((choice[owner] == k)[..., None], pal[idx], img)
    # Usure : éclats sombres sur quelques pierres.
    chips = (noise(40, 15, 1) > 0.78) & (edge > 2.0)
    img = np.where(chips[..., None], stones[0][1], img)
    # Joints : terre sombre, mousse par endroits.
    mortar = tones("#4f4a42")
    moss = tones("#5d7a3a")
    joint = edge < 1.3
    mossy = noise(8, 16) > 0.56
    jt = 1 + (fine_dither(17) > 0.15).astype(int)
    img = np.where(joint[..., None], np.where(mossy[..., None], moss[jt + 1], mortar[jt]), img)
    height = np.where(joint, 0.0, height)
    # Ombre portée sous chaque pavé (joint du bas plus sombre).
    under = (edge < 2.2) & (oy > 0) & ~joint
    img = np.where(under[..., None], np.minimum(img, stones[0][2] * 0.95), img)
    save("cobble", img, height, 3.0)


# --- Parois ---------------------------------------------------------------------

def strata_layers(seed: int, min_h: int, max_h: int):
    """Hauteurs de strates qui remplissent exactement la texture."""
    rng = np.random.default_rng(seed)
    heights = []
    while sum(heights) < SIZE - max_h:
        heights.append(int(rng.integers(min_h, max_h + 1)))
    rest = SIZE - sum(heights)
    if rest < min_h:
        heights[-1] += rest
    else:
        heights.append(rest)
    return np.cumsum([0] + heights)


def cliff():
    """Roche litée : des dalles plates et irrégulières empilées en strates.

    Des cellules de Voronoï très étirées à l'horizontale donnent des dalles de
    formes toutes différentes. Chacune est bombée (arête du haut au soleil, dessous
    dans l'ombre), sépare de ses voisines par une fente sombre, et prend une
    nuance de la strate où elle se trouve. De la mousse s'accroche aux arêtes.
    """
    rng = np.random.default_rng(21)
    rocks = [tones(c, 1.1) for c in ("#867a68", "#94806a", "#77716a", "#8a7258")]
    moss = tones("#5e7d38")
    owner, edge, ox, oy, n = periodic_voronoi(260, 21, stretch=(2.8, 0.7), jitter=1.0)
    out = rng.uniform(0.35, 1.0, n)
    base = rng.uniform(2.7, 3.5, n)
    choice = rng.integers(0, len(rocks), n)
    band = noise(4, 22, 2)[:, :1] * np.ones((1, SIZE))
    dome = np.clip(edge / 3.2, 0, 1)
    height = np.sqrt(dome) * out[owner] + (noise(32, 23, 2) - 0.5) * 0.12

    tone = base[owner] + (band - 0.5) * 1.2 + (noise(20, 24, 2) - 0.5) * 0.7
    tone += light_from(height, 7.0) * 0.8
    tone += ((oy < 0) & (edge < 2.4) & (edge >= 1.0)) * 0.9    # arête du haut au soleil
    tone -= ((oy > 0) & (edge < 3.0)) * 1.2                     # dessous dans l'ombre
    tone -= (1 - out[owner]) * 1.0                               # dalles en retrait
    tone = np.where(edge < 1.0, 0.9, tone)                       # fentes
    idx = to_index(tone, 25, 0.3)
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    for k, pal in enumerate(rocks):
        img = np.where((choice[owner] == k)[..., None], pal[idx], img)
    height = np.where(edge < 1.0, 0.0, height)

    # Fines lignes de litage dans les grandes dalles.
    seam = (np.abs(((np.arange(SIZE)[:, None] + noise(8, 27, 1) * 9) % 7) - 3.5) < 0.5) & (edge > 3.5) & (noise(10, 28) > 0.55)
    img = np.where(seam[..., None], img * 0.82, img)
    # Grain : piqûres sombres et paillettes claires.
    for _ in range(600):
        x, y = rng.integers(0, SIZE, 2)
        if edge[y, x] > 1.5:
            img[y, x] = rocks[0][1] if rng.random() < 0.65 else rocks[0][4]

    # Mousse sur les arêtes du haut, avec quelques brins qui pendent.
    on_top = (oy < 0) & (edge < 3.2) & (edge >= 1.0) & (noise(6, 26) > 0.6)
    img = np.where(on_top[..., None], moss[np.clip(idx, 2, 4)], img)
    for _ in range(90):
        x, y = rng.integers(0, SIZE, 2)
        if on_top[y, x]:
            for k in range(1, int(rng.integers(2, 5))):
                put(img, height, x, y + k, moss[2 - (k > 2)])
    save("cliff", img, height, 3.2)


def stone_wall():
    """Mur de pierres taillées en assises : chaque bloc bombé, joints sombres."""
    rng = np.random.default_rng(8)
    stones = [tones(c, 1.05) for c in ("#938b7e", "#9d9282", "#857f78", "#8c8270")]
    moss = tones("#5d7a3a")
    mortar = tones("#4e4840")
    bounds = strata_layers(8, 16, 22)
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    height = np.zeros((SIZE, SIZE), np.float32)
    grain = noise(32, 9, 2)
    damp = noise(6, 10)
    for li in range(len(bounds) - 1):
        y0, y1 = int(bounds[li]), int(bounds[li + 1])
        x = int(rng.integers(0, 40))
        start = x
        while x < start + SIZE:
            w = int(rng.integers(26, 62))
            w = min(w, start + SIZE - x)
            if w < 10:
                break
            pal = stones[int(rng.integers(0, len(stones)))]
            base = rng.uniform(2.4, 3.3)
            bulge = rng.uniform(0.6, 1.0)
            for yy in range(y0, y1):
                for xx in range(x, x + w):
                    ly, lx = yy - y0, xx - x
                    hgt, wdt = y1 - y0, w
                    X, Y = xx % SIZE, yy % SIZE
                    if ly >= hgt - 2 or lx >= wdt - 2:
                        mossy = damp[Y, X] > 0.62 and ly >= hgt - 2
                        img[Y, X] = moss[2] if mossy else mortar[1 + ((X + Y) % 3 == 0)]
                        height[Y, X] = 0.0
                        continue
                    edge = min(ly, lx, hgt - 3 - ly, wdt - 3 - lx)
                    h = bulge * min(1.0, (edge + 1) / 3.0)
                    t = base + (grain[Y, X] - 0.5) * 1.0
                    if ly == 0 or lx == 0:
                        t += 1.2
                    elif ly == hgt - 3 or lx == wdt - 3:
                        t -= 1.1
                    if damp[Y, X] > 0.7:
                        t -= 0.5
                    img[Y, X] = pal[int(np.clip(round(t + (rng.random() - 0.5) * 0.7), 0, 5))]
                    height[Y, X] = h
            x += w
    for _ in range(260):
        x, y = rng.integers(0, SIZE, 2)
        if height[y, x] > 0.5:
            img[y, x] = stones[0][1]
            img[y, (x + 1) % SIZE] = stones[0][2]
    save("stone_wall", img, height, 3.0)


def main():
    grass("grass", "#5d8540", "#b8c95a", 1, 2100, 0)
    grass("meadow", "#6a9047", "#c9d468", 2, 1900, 70)
    forest_floor()
    dirt("path", "#9a7a52", "#8f8578", 3, 260, 700, 14)
    dirt("sand", "#c9b27f", "#a89a84", 4, 60, 3200, 0)
    riverbed()
    cobble()
    cliff()
    stone_wall()
    print("sols et parois :", sorted(p.stem for p in OUT.glob("*_n.png")))


if __name__ == "__main__":
    main()
