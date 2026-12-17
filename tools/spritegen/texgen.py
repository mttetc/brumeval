# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pillow"]
# ///
"""Textures de décor en pixel art, raccordables, à 32 pixels par mètre.

Chaque texture fait 64 x 64 pixels (2 m). Le bruit est périodique : les bords
se raccordent. Les tons viennent des mêmes rampes à dérive de teinte que les
personnages, pour que décor et sprites partagent une palette.
"""

from pathlib import Path

import numpy as np
from PIL import Image

from color import hex_to_rgb, ramp

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures"
SIZE = 64


def tones(base: str, contrast: float = 1.0) -> np.ndarray:
    return np.array([hex_to_rgb(c) for c in ramp(base, contrast)], np.float32)


def periodic_noise(size: int, cells: int, seed: int, octaves: int = 3) -> np.ndarray:
    """Bruit de valeur périodique, entre 0 et 1."""
    rng = np.random.default_rng(seed)
    total = np.zeros((size, size), np.float32)
    amp, norm = 1.0, 0.0
    for o in range(octaves):
        n = cells * (2 ** o)
        grid = rng.random((n, n)).astype(np.float32)
        y = np.arange(size) * n / size
        y0 = np.floor(y).astype(int)
        f = y - y0
        f = f * f * (3 - 2 * f)
        y1 = (y0 + 1) % n
        a = grid[y0][:, y0] * (1 - f)[None, :] + grid[y0][:, y1] * f[None, :]
        b = grid[y1][:, y0] * (1 - f)[None, :] + grid[y1][:, y1] * f[None, :]
        layer = a * (1 - f)[:, None] + b * f[:, None]
        total += layer * amp
        norm += amp
        amp *= 0.5
    return total / norm


def quantize(value: np.ndarray, palette: np.ndarray, levels: list[float], first: int) -> np.ndarray:
    """Convertit un champ 0..1 en tons : seuils croissants, à partir du ton `first`."""
    index = np.full(value.shape, first, int)
    for i, threshold in enumerate(levels):
        index[value > threshold] = first + i + 1
    return palette[np.clip(index, 0, len(palette) - 1)]


def save(name: str, rgb: np.ndarray, alpha: np.ndarray | None = None):
    OUT.mkdir(parents=True, exist_ok=True)
    data = (np.clip(rgb, 0, 1) * 255).round().astype(np.uint8)
    if alpha is not None:
        data = np.dstack([data, (alpha * 255).astype(np.uint8)])
    Image.fromarray(data).save(OUT / f"{name}.png")


def stamp(img, x, y, color):
    img[y % SIZE, x % SIZE] = color


# --- Sols ------------------------------------------------------------------

def grass(name: str, base: str, seed: int, flowers: bool):
    pal = tones(base)
    rng = np.random.default_rng(seed)
    field = periodic_noise(SIZE, 4, seed) * 0.7 + periodic_noise(SIZE, 16, seed + 1, 1) * 0.3
    img = quantize(field, pal, [0.38, 0.56], 2)
    for _ in range(150):
        x, y = rng.integers(0, SIZE, 2)
        shade = pal[4] if rng.random() < 0.55 else pal[1]
        stamp(img, x, y, shade)
        stamp(img, x, y - 1, shade if rng.random() < 0.6 else pal[3])
        if rng.random() < 0.4:
            stamp(img, x + 1, y + 1, pal[1])
    if flowers:
        for _ in range(10):
            x, y = rng.integers(0, SIZE, 2)
            petal = np.array(hex_to_rgb(["#f4f1e6", "#f2d25e", "#e89ab8"][rng.integers(0, 3)]))
            stamp(img, x, y, petal)
            stamp(img, x + 1, y, petal * 0.85)
    save(name, img)


def forest_floor():
    pal = tones("#3f5a2e")
    leaf = tones("#7a5a32")
    rng = np.random.default_rng(7)
    field = periodic_noise(SIZE, 4, 7)
    img = quantize(field, pal, [0.35, 0.6], 1)
    for _ in range(90):
        x, y = rng.integers(0, SIZE, 2)
        c = leaf[rng.integers(2, 5)]
        stamp(img, x, y, c)
        stamp(img, x + 1, y, c)
        stamp(img, x, y + 1, leaf[1])
    for _ in range(80):
        x, y = rng.integers(0, SIZE, 2)
        stamp(img, x, y, pal[4])
        stamp(img, x, y - 1, pal[3])
    save("forest_floor", img)


def dirt(name: str, base: str, seed: int, pebbles: int):
    pal = tones(base)
    rng = np.random.default_rng(seed)
    field = periodic_noise(SIZE, 4, seed) * 0.6 + periodic_noise(SIZE, 16, seed + 3, 1) * 0.4
    img = quantize(field, pal, [0.4, 0.62], 2)
    for _ in range(pebbles):
        x, y = rng.integers(0, SIZE, 2)
        w = rng.integers(1, 3)
        for dx in range(w + 1):
            stamp(img, x + dx, y, pal[4])
            stamp(img, x + dx, y + 1, pal[1])
        stamp(img, x - 1, y, pal[2])
    save(name, img)


def cobble():
    pal = tones("#8d8a86", 1.1)
    mortar = tones("#5c5650")
    rng = np.random.default_rng(11)
    pts = rng.random((26, 2)) * SIZE
    shade = rng.random(26)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    best = np.full((SIZE, SIZE), 1e9, np.float32)
    second = np.full((SIZE, SIZE), 1e9, np.float32)
    owner = np.zeros((SIZE, SIZE), int)
    for i, (px, py) in enumerate(pts):
        for ox in (-SIZE, 0, SIZE):
            for oy in (-SIZE, 0, SIZE):
                d = np.hypot(xx - px - ox, yy - py - oy)
                closer = d < best
                second = np.where(closer, best, np.minimum(second, d))
                owner = np.where(closer, i, owner)
                best = np.minimum(best, d)
    edge = second - best
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    base_tone = 2 + (shade[owner] * 2.2).astype(int)
    img[:] = pal[np.clip(base_tone, 2, 4)]
    # Lumière en haut à gauche de chaque pavé, ombre en bas à droite.
    cx = pts[owner, 0]
    cy = pts[owner, 1]
    dx = ((xx - cx + SIZE / 2) % SIZE) - SIZE / 2
    dy = ((yy - cy + SIZE / 2) % SIZE) - SIZE / 2
    lit = (-dx - dy) / 6.0
    img[(lit > 0.9) & (edge > 1.6)] = pal[4]
    img[(lit < -0.9) & (edge > 1.6)] = pal[1]
    img[edge < 1.6] = mortar[1]
    img[(edge >= 1.6) & (edge < 2.4) & (dy > 0)] = pal[1]
    save("cobble", img)


def blocks(name: str, base: str, mortar_hex: str, rows: int, seed: int, rough: float):
    pal = tones(base, 1.1)
    mortar = tones(mortar_hex)
    rng = np.random.default_rng(seed)
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    noise = periodic_noise(SIZE, 8, seed, 2)
    h = SIZE // rows
    for r in range(rows):
        x = int(rng.integers(0, 12))
        while x < SIZE + 12:
            w = int(rng.integers(10, 22))
            t = int(rng.integers(2, 4))
            for yy in range(r * h, r * h + h):
                for xx in range(x, x + w):
                    local_y = yy - r * h
                    local_x = xx - x
                    c = pal[t]
                    if local_y == 0 or local_x == 0:
                        c = pal[min(t + 1, 4)]
                    if local_y == h - 2 or local_x == w - 2:
                        c = pal[max(t - 1, 1)]
                    if local_y == h - 1 or local_x == w - 1:
                        c = mortar[1]
                    if noise[yy % SIZE, xx % SIZE] > 1 - rough * 0.25 and 0 < local_y < h - 2:
                        c = pal[max(t - 1, 1)]
                    img[yy % SIZE, xx % SIZE] = c
            x += w
    save(name, img)


def cliff():
    pal = tones("#7c7466", 1.15)
    moss = tones("#5e7a3a")
    rng = np.random.default_rng(21)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    strata = np.sin(yy / SIZE * np.pi * 2 * 5 + periodic_noise(SIZE, 4, 21) * 6.0)
    field = 0.5 + 0.35 * strata + 0.3 * (periodic_noise(SIZE, 8, 22) - 0.5)
    img = quantize(field, pal, [0.3, 0.55, 0.8], 1)
    crack = periodic_noise(SIZE, 6, 23, 1)
    img[np.abs(crack - 0.5) < 0.02] = pal[0]
    moss_patch = periodic_noise(SIZE, 4, 24, 2)
    img[moss_patch > 0.68] = moss[2]
    img[moss_patch > 0.76] = moss[3]
    for _ in range(20):
        x, y = rng.integers(0, SIZE, 2)
        stamp(img, x, y, pal[4])
    save("cliff", img)


# --- Bâtiments ---------------------------------------------------------------

def plaster(name: str, base: str, seed: int):
    pal = tones(base, 0.7)
    field = periodic_noise(SIZE, 6, seed) * 0.7 + periodic_noise(SIZE, 24, seed + 1, 1) * 0.3
    img = quantize(field, pal, [0.32, 0.6, 0.78], 2)
    rng = np.random.default_rng(seed)
    for _ in range(3):
        x, y = rng.integers(0, SIZE, 2)
        for i in range(rng.integers(3, 7)):
            stamp(img, x + i // 2, y + i, pal[1])
    save(name, img)


def wood(name: str, base: str, horizontal: bool, plank: int, seed: int, nails: bool):
    pal = tones(base, 1.1)
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    along, across = (xx, yy) if horizontal else (yy, xx)
    board = (across // plank).astype(int)
    offset = np.random.default_rng(seed).random(SIZE) * SIZE
    grain = np.sin((along + offset[board]) / SIZE * np.pi * 2 * 3 + across * 0.9) * 0.5 + 0.5
    field = 0.35 + 0.4 * grain + 0.25 * periodic_noise(SIZE, 16, seed, 1)
    img = quantize(field, pal, [0.45, 0.72], 2)
    img[(across % plank) == 0] = pal[1]
    img[(across % plank) == 1] = pal[4]
    for b in range(SIZE // plank):
        joint = int(rng.integers(0, SIZE))
        for k in range(1, plank):
            p = (b * plank + k)
            if horizontal:
                stamp(img, joint, p, pal[1])
            else:
                stamp(img, p, joint, pal[1])
        if nails:
            for j in (joint + 3, joint - 4):
                if horizontal:
                    stamp(img, j, b * plank + plank // 2, pal[0])
                else:
                    stamp(img, b * plank + plank // 2, j, pal[0])
    save(name, img)


def roof_tiles(name: str, base: str, seed: int):
    pal = tones(base, 1.1)
    rng = np.random.default_rng(seed)
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    row_h, tile_w = 8, 8
    for r in range(SIZE // row_h):
        shift = (r % 2) * tile_w // 2
        for c in range(-1, SIZE // tile_w + 1):
            t = int(rng.integers(2, 4))
            for y in range(row_h):
                for x in range(tile_w):
                    px, py = c * tile_w + x + shift, r * row_h + y
                    u = (x + 0.5) / tile_w * 2 - 1
                    bottom = row_h - 1 - int(2.2 * u * u)
                    if y > bottom:
                        continue
                    col = pal[t]
                    if y >= bottom - 1:
                        col = pal[1]
                    elif x == 0 or y == 0:
                        col = pal[min(t + 1, 4)]
                    elif u > 0.55:
                        col = pal[max(t - 1, 1)]
                    img[py % SIZE, px % SIZE] = col
    hole = img.sum(axis=2) == 0
    img[hole] = pal[0]
    save(name, img)


def thatch():
    pal = tones("#b59a5a", 1.1)
    rng = np.random.default_rng(31)
    img = quantize(periodic_noise(SIZE, 8, 31), pal, [0.4, 0.65], 2)
    for _ in range(260):
        x, y = rng.integers(0, SIZE, 2)
        length = rng.integers(4, 9)
        c = pal[rng.integers(1, 5)]
        for i in range(length):
            stamp(img, x, y + i, c)
    for r in range(0, SIZE, 16):
        img[r:r + 2] = pal[1]
    save("thatch", img)


def door():
    pal = tones("#6e4a2c", 1.1)
    iron = tones("#4b4d55")
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    img[:] = quantize(np.sin(yy * 0.4 + (xx // 11) * 3.0) * 0.5 + 0.5, pal, [0.4, 0.75], 2)
    img[(xx % 11) == 0] = pal[1]
    img[(xx % 11) == 1] = pal[4]
    for y in (12, 50):
        img[y:y + 4, 4:60] = iron[2]
        img[y, 4:60] = iron[4]
        img[y + 3, 4:60] = iron[1]
    img[30:35, 50:54] = iron[4]
    img[:3] = pal[1]
    img[:, :3] = pal[1]
    img[:, -3:] = pal[1]
    save("door", img)


def window():
    frame = tones("#5a3d26", 1.1)
    glass = tones("#2b3a52")
    glow = tones("#ffc36b")
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    emit = np.zeros((SIZE, SIZE, 3), np.float32)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    img[:] = glass[2]
    img[(xx + yy) % 23 < 3] = glass[4]
    emit[:] = glow[3]
    emit[(xx > 30) & (yy > 30)] = glow[4]
    mullion = (np.abs(xx - 32) < 3) | (np.abs(yy - 32) < 3) | (xx < 6) | (xx > 57) | (yy < 6) | (yy > 57)
    img[mullion] = frame[3]
    img[mullion & ((xx < 3) | (yy < 3))] = frame[4]
    img[mullion & ((xx > 60) | (yy > 60))] = frame[1]
    emit[mullion] = 0
    save("window", img)
    save("window_glow", emit)


def rug():
    pal = tones("#8c3b3b")
    gold = tones("#d4a343")
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    img[:] = pal[3]
    d = np.abs(xx - 32) + np.abs(yy - 32)
    img[(d % 12) < 2] = gold[3]
    img[(d % 12) == 6] = pal[1]
    img[(xx < 4) | (xx > 59) | (yy < 4) | (yy > 59)] = gold[2]
    img[(xx < 2) | (xx > 61) | (yy < 2) | (yy > 61)] = pal[1]
    save("rug", img)


def noise_texture():
    """Bruit fin pour les transitions entre sols et l'eau."""
    n = periodic_noise(SIZE, 8, 99, 3)
    save("noise", np.dstack([n, periodic_noise(SIZE, 4, 98, 2), periodic_noise(SIZE, 16, 97, 2)]))


def main():
    grass("grass", "#5f8d3e", 1, False)
    grass("meadow", "#6b9442", 2, True)
    forest_floor()
    dirt("path", "#9c7b52", 3, 22)
    dirt("sand", "#c4ae80", 4, 12)
    dirt("riverbed", "#5d5a4a", 5, 30)
    cobble()
    blocks("stone_wall", "#8f877a", "#4e4840", 4, 8, 0.6)
    blocks("stone_dark", "#6b6660", "#3c3834", 8, 9, 0.8)
    cliff()
    plaster("plaster", "#e2d6bc", 12)
    plaster("plaster_warm", "#d9b98f", 13)
    wood("timber", "#4f3624", False, 64, 14, False)
    wood("planks", "#8a6644", True, 8, 15, True)
    wood("floor", "#7a5838", True, 8, 16, False)
    wood("bark", "#5c4430", False, 6, 17, False)
    roof_tiles("roof_red", "#a8503a", 18)
    roof_tiles("roof_teal", "#3f7d82", 19)
    roof_tiles("roof_slate", "#56607a", 20)
    thatch()
    door()
    window()
    rug()
    noise_texture()
    print("textures :", sorted(p.name for p in OUT.glob("*.png")))


if __name__ == "__main__":
    main()
