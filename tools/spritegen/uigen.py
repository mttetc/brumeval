# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pillow"]
# ///

import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "ui"
SCALE = 2

INK_TOP = (0.075, 0.068, 0.11, 0.9)
INK_BOTTOM = (0.035, 0.032, 0.058, 0.93)
EDGE = (0.02, 0.016, 0.03, 1.0)
GOLD_LIGHT = (0.98, 0.86, 0.56, 1.0)
GOLD = (0.8, 0.64, 0.38, 1.0)
GOLD_DARK = (0.5, 0.37, 0.2, 1.0)
GOLD_FAINT = (0.8, 0.64, 0.38, 0.38)
GEM = (1.0, 0.95, 0.78, 1.0)

FRAMES = {
    "panel": {"size": 40, "margin": 12, "ornament": True, "inner": True},
    "plate": {"size": 24, "margin": 6, "ornament": False, "inner": False},
    "slot": {"size": 24, "margin": 6, "ornament": False, "inner": True},
}


def _fill(size: int) -> np.ndarray:
    img = np.zeros((size, size, 4), np.float32)
    rng = np.random.default_rng(size)
    for y in range(size):
        t = y / max(size - 1, 1)
        base = np.array(INK_TOP) * (1 - t) + np.array(INK_BOTTOM) * t
        img[y, :] = base
    grain = (rng.random((size, size)) - 0.5) * 0.012
    img[..., :3] += grain[..., None]
    return img


def _rect(img, inset: int, color, cut: int = 0):
    size = img.shape[0]
    a, b = inset, size - 1 - inset
    for x in range(a + cut, b - cut + 1):
        img[a, x] = color
        img[b, x] = color
    for y in range(a + cut, b - cut + 1):
        img[y, a] = color
        img[y, b] = color


def _gold_rect(img, inset: int, cut: int):
    size = img.shape[0]
    a, b = inset, size - 1 - inset
    for x in range(a + cut, b - cut + 1):
        img[a, x] = GOLD_LIGHT
        img[b, x] = GOLD_DARK
    for y in range(a + cut, b - cut + 1):
        img[y, a] = GOLD
        img[y, b] = GOLD_DARK
    for k in range(cut):
        for (cx, cy, dx, dy) in ((a, a, 1, 1), (b, a, -1, 1), (a, b, 1, -1), (b, b, -1, -1)):
            img[cy + dy * k, cx + dx * (cut - k)] = GOLD


def _diamond(img, cx: int, cy: int):
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            d = abs(dx) + abs(dy)
            if d == 2:
                img[cy + dy, cx + dx] = EDGE
            elif d == 1:
                img[cy + dy, cx + dx] = GOLD_LIGHT if dy < 0 or dx < 0 else GOLD_DARK
            elif d == 0:
                img[cy + dy, cx + dx] = GEM


def frame(spec: dict) -> np.ndarray:
    size = spec["size"]
    img = _fill(size)
    cut = 2 if spec["ornament"] else 1
    _rect(img, 0, EDGE, cut)
    _gold_rect(img, 1, cut)
    if spec["inner"]:
        _rect(img, 3, GOLD_FAINT, cut)
    if spec["ornament"]:
        for cx in (3, size - 4):
            for cy in (3, size - 4):
                _diamond(img, cx, cy)
        mid = size // 2
        for cx, cy in ((mid, 1), (mid, size - 2)):
            for dx in (-1, 0, 1):
                img[cy, cx + dx] = GOLD_LIGHT if dx == 0 else GOLD
    for (cx, cy) in ((0, 0), (size - 1, 0), (0, size - 1), (size - 1, size - 1)):
        img[cy, cx] = (0, 0, 0, 0)
    return img


ICON = 14
INK = (0.03, 0.025, 0.05, 1.0)
STEEL = ((0.95, 0.97, 1.0, 1.0), (0.66, 0.72, 0.8, 1.0))
WOOD = ((0.78, 0.56, 0.32, 1.0), (0.5, 0.33, 0.18, 1.0))
GOLDEN = ((1.0, 0.86, 0.46, 1.0), (0.78, 0.55, 0.22, 1.0))
FIRE = ((1.0, 0.86, 0.4, 1.0), (0.92, 0.36, 0.14, 1.0))
ICE = ((0.86, 0.97, 1.0, 1.0), (0.45, 0.72, 0.95, 1.0))
WIND = ((0.78, 1.0, 0.8, 1.0), (0.36, 0.78, 0.5, 1.0))
BOLT = ((1.0, 0.98, 0.6, 1.0), (0.92, 0.78, 0.2, 1.0))
LIGHT = ((1.0, 0.98, 0.85, 1.0), (0.98, 0.82, 0.42, 1.0))
DARK = ((0.78, 0.55, 0.98, 1.0), (0.42, 0.22, 0.62, 1.0))
SHIELD = ((0.82, 0.88, 0.98, 1.0), (0.44, 0.52, 0.68, 1.0))


def _line(img, p0, p1, color, width=1):
    (x0, y0), (x1, y1) = p0, p1
    steps = int(max(abs(x1 - x0), abs(y1 - y0))) * 2 + 1
    for k in range(steps + 1):
        t = k / steps
        x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
        for dx in range(width):
            for dy in range(width):
                xi, yi = int(round(x)) + dx, int(round(y)) + dy
                if 0 <= xi < ICON and 0 <= yi < ICON:
                    img[yi, xi] = color


def _dot(img, x, y, color):
    if 0 <= x < ICON and 0 <= y < ICON:
        img[y, x] = color


def _disc(img, cx, cy, r, color):
    for y in range(ICON):
        for x in range(ICON):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                img[y, x] = color


def _outlined(draw) -> np.ndarray:
    img = np.zeros((ICON, ICON, 4), np.float32)
    draw(img)
    shape = img[..., 3] > 0
    ring = np.zeros_like(shape)
    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1)):
        ring |= np.roll(np.roll(shape, dy, 0), dx, 1)
    img[ring & ~shape] = INK
    return img


def _sword(img):
    _line(img, (3, 10), (10, 3), STEEL[1], 2)
    _line(img, (3, 10), (10, 3), STEEL[0])
    _line(img, (2, 8), (5, 11), GOLDEN[0])
    _line(img, (1, 12), (3, 10), WOOD[1])


def _spear(img):
    _line(img, (1, 12), (9, 4), WOOD[0])
    _line(img, (9, 4), (12, 1), STEEL[0], 1)
    _line(img, (8, 3), (11, 2), STEEL[1])
    _line(img, (10, 5), (11, 2), STEEL[1])


def _dagger(img):
    _line(img, (5, 8), (10, 3), STEEL[0], 1)
    _line(img, (6, 8), (10, 4), STEEL[1])
    _line(img, (3, 6), (7, 10), GOLDEN[1])
    _line(img, (2, 11), (5, 8), WOOD[1])


def _axe(img):
    _line(img, (2, 12), (9, 2), WOOD[0])
    for y in range(2, 8):
        for x in range(8, 12):
            if (x - 8) + abs(y - 4.5) * 0.7 < 3.6:
                img[y, x] = STEEL[0] if x < 10 else STEEL[1]


def _mace(img):
    _line(img, (2, 12), (7, 7), WOOD[0])
    _disc(img, 9, 5, 3, STEEL[1])
    _disc(img, 8, 4, 1.5, STEEL[0])
    for x, y in ((9, 1), (12, 5), (9, 8)):
        _dot(img, x, y, STEEL[1])


def _bow(img):
    for y in range(1, 13):
        x = int(round(3 + 5 * (1 - ((y - 6.5) / 6) ** 2)))
        img[y, x] = WOOD[0] if y < 7 else WOOD[1]
    _line(img, (3, 1), (3, 12), (0.9, 0.88, 0.8, 1.0))
    _line(img, (3, 6), (12, 6), STEEL[1])
    _dot(img, 12, 6, STEEL[0])


def _staff(img):
    _line(img, (2, 12), (9, 5), WOOD[0])
    _disc(img, 10, 3, 2, ICE[1])
    _dot(img, 9, 2, ICE[0])


def _fist(img):
    for y in range(4, 11):
        for x in range(3, 11):
            img[y, x] = (0.92, 0.72, 0.56, 1.0) if y < 8 else (0.74, 0.52, 0.4, 1.0)
    for x in (5, 7, 9):
        _line(img, (x, 4), (x, 7), (0.6, 0.4, 0.3, 1.0))


def _fire(img):
    for y in range(1, 13):
        t = (y - 1) / 11
        half = 4.8 * t ** 0.7 if t < 0.78 else 4.8 * 0.78 ** 0.7 * (1 - (t - 0.78) / 0.3)
        lean = (1 - t) * 1.6
        for x in range(ICON):
            d = abs(x - 6.5 - lean)
            if d < half:
                core = d < half * 0.45 and t > 0.45
                img[y, x] = FIRE[0] if core else FIRE[1]


def _ice(img):
    _line(img, (7, 1), (7, 12), ICE[0])
    _line(img, (2, 4), (12, 9), ICE[1])
    _line(img, (2, 9), (12, 4), ICE[1])
    _dot(img, 7, 6, (1, 1, 1, 1))


def _wind(img):
    for k, y in enumerate((4, 7, 10)):
        _line(img, (1 + k, y), (10 - k, y), WIND[0] if k != 1 else WIND[1])
        _dot(img, 11 - k, y - 1, WIND[1])


def _lightning(img):
    for a, b in (((9, 0), (4, 7)), ((4, 7), (9, 7)), ((9, 7), (4, 13))):
        _line(img, a, b, BOLT[0], 2)


def _light(img):
    _disc(img, 6.5, 6.5, 2.6, LIGHT[0])
    for a in range(8):
        r0, r1 = 4.0, 6.2
        ang = a * np.pi / 4
        _line(img, (6.5 + np.cos(ang) * r0, 6.5 + np.sin(ang) * r0), (6.5 + np.cos(ang) * r1, 6.5 + np.sin(ang) * r1), LIGHT[1])


def _dark(img):
    _disc(img, 6.5, 6.5, 5, DARK[1])
    _disc(img, 8.5, 5.0, 4, (0, 0, 0, 0))
    _dot(img, 3, 6, DARK[0])
    _dot(img, 4, 9, DARK[0])


def _unknown(img):
    for y in range(1, 13):
        for x in range(2, 12):
            img[y, x] = (0.2, 0.19, 0.26, 1.0)
    for x, y in ((5, 3), (6, 2), (7, 2), (8, 3), (8, 4), (7, 5), (6, 6), (6, 7), (6, 10)):
        img[y, x] = (0.92, 0.9, 0.84, 1.0)


def _shield(img):
    for y in range(0, 13):
        half = 5.6 if y < 7 else 5.6 * (1 - (y - 7) / 6.5)
        for x in range(ICON):
            d = abs(x - 6.5)
            if d < half:
                img[y, x] = SHIELD[1] if d > half - 1.2 or y > 10 else SHIELD[0]


TYPE_ICONS = {
    "sword": _sword, "spear": _spear, "dagger": _dagger, "axe": _axe, "mace": _mace, "bow": _bow,
    "staff": _staff, "fist": _fist, "fire": _fire, "ice": _ice, "wind": _wind, "lightning": _lightning,
    "light": _light, "dark": _dark, "unknown": _unknown, "shield": _shield,
}


def save(name: str, img: np.ndarray):
    OUT.mkdir(parents=True, exist_ok=True)
    data = (np.clip(img, 0, 1) * 255).round().astype(np.uint8)
    picture = Image.fromarray(data, "RGBA")
    picture = picture.resize((picture.width * SCALE, picture.height * SCALE), Image.NEAREST)
    target = OUT / f"{name}.png"
    target.parent.mkdir(parents=True, exist_ok=True)
    picture.save(target)


def main():
    layout = {}
    for name, spec in FRAMES.items():
        save(name, frame(spec))
        layout[name] = {"margin": spec["margin"] * SCALE}
    (OUT / "frames.json").write_text(json.dumps(layout, indent="\t"))
    for name, draw in TYPE_ICONS.items():
        save(f"types/{name}", _outlined(draw))
    print("cadres :", sorted(FRAMES), "types :", len(TYPE_ICONS))


if __name__ == "__main__":
    main()
