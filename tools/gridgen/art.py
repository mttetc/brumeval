# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pillow", "scipy"]
# ///

from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "ui" / "grid"
SIZE = 256
SUPER = 2
LIGHT = np.array([-0.5, -0.62, 0.6])
BRASS = [(0.0, "#1c1208"), (0.3, "#4a3418"), (0.55, "#8c6a34"), (0.78, "#cfae66"), (0.92, "#f2dc9a"), (1.0, "#fff6d8")]
MATTE = "#0a0c14"
CREAM = "#efe3c4"


def hex_rgb(code: str) -> np.ndarray:
    code = code.lstrip("#")
    return np.array([int(code[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def ramp(values: np.ndarray, stops: list) -> np.ndarray:
    xs = np.array([s[0] for s in stops])
    colors = np.array([hex_rgb(s[1]) for s in stops])
    return np.stack([np.interp(values, xs, colors[:, c]) for c in range(3)], axis=-1)


def grid(size: int):
    axis = (np.arange(size) + 0.5) / size * 2.0 - 1.0
    x, y = np.meshgrid(axis, axis)
    return x, y, np.hypot(x, y), np.arctan2(y, x)


def noise(size: int, scale: float, seed: int, octaves: int = 4) -> np.ndarray:
    rng = np.random.default_rng(seed)
    total = np.zeros((size, size))
    amplitude = 1.0
    weight = 0.0
    for octave in range(octaves):
        cells = max(2, int(scale * 2 ** octave))
        coarse = rng.random((cells + 1, cells + 1))
        total += ndimage.zoom(coarse, size / cells, order=3)[:size, :size] * amplitude
        weight += amplitude
        amplitude *= 0.5
    return total / weight


def band(r: np.ndarray, inner: np.ndarray | float, outer: np.ndarray | float) -> np.ndarray:
    t = np.clip((r - inner) / np.maximum(outer - inner, 1e-6), 0.0, 1.0)
    inside = (r >= inner) & (r <= outer)
    return np.where(inside, np.sin(t * np.pi) ** 0.6, 0.0)


def coverage(distance: np.ndarray, size: int) -> np.ndarray:
    return np.clip(0.5 - distance * size * 0.5, 0.0, 1.0)


def shade(height: np.ndarray, size: int, depth: float) -> np.ndarray:
    gy, gx = np.gradient(height * depth * size * 0.5)
    normal = np.stack([-gx, -gy, np.ones_like(height)], axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    light = LIGHT / np.linalg.norm(LIGHT)
    diffuse = np.clip((normal * light).sum(-1), 0.0, 1.0)
    half = light + np.array([0.0, 0.0, 1.0])
    half /= np.linalg.norm(half)
    spec = np.clip((normal * half).sum(-1), 0.0, 1.0) ** 28
    return np.clip(0.18 + diffuse * 0.72 + spec * 0.55, 0.0, 1.0)


def metal(height: np.ndarray, alpha: np.ndarray, size: int, seed: int, depth: float = 3.0) -> np.ndarray:
    wear = noise(size, 6, seed) * 0.16 - 0.08
    lit = np.clip(shade(height, size, depth) + wear * (height > 0.02), 0.0, 1.0)
    rgb = ramp(lit, BRASS)
    return np.concatenate([rgb, alpha[..., None]], axis=-1)


def over(top: np.ndarray, bottom: np.ndarray) -> np.ndarray:
    alpha = top[..., 3:4] + bottom[..., 3:4] * (1.0 - top[..., 3:4])
    rgb = (top[..., :3] * top[..., 3:4] + bottom[..., :3] * bottom[..., 3:4] * (1.0 - top[..., 3:4])) / np.maximum(alpha, 1e-6)
    return np.concatenate([rgb, alpha], axis=-1)


def line(r: np.ndarray, at: float, width: float, color: str, strength: float, size: int) -> np.ndarray:
    mask = coverage(np.abs(r - at) - width, size) * strength
    rgb = np.broadcast_to(hex_rgb(color), r.shape + (3,))
    return np.concatenate([rgb, mask[..., None]], axis=-1)


def save(name: str, rgba: np.ndarray) -> None:
    image = Image.fromarray((np.clip(rgba, 0.0, 1.0) * 255).astype(np.uint8), "RGBA")
    image = image.resize((SIZE, SIZE), Image.LANCZOS)
    image.save(OUT / f"{name}.png")


def orb(size: int) -> None:
    x, y, r, _ = grid(size)
    inside = r < 1.0
    z = np.sqrt(np.clip(1.0 - r * r, 0.0, 1.0))
    normal = np.stack([x, y, z], axis=-1)
    light = LIGHT / np.linalg.norm(LIGHT)
    diffuse = np.clip((normal * light).sum(-1), 0.0, 1.0)
    swirl = noise(size, 3, 7, 5)
    mist = ndimage.gaussian_filter(swirl, size * 0.02)
    facets = np.abs(np.sin(np.arctan2(y, x) * 3.0 + mist * 4.0)) ** 12 * np.clip(r * 1.4, 0.0, 1.0)
    depth = 0.4 + diffuse * 0.55 + (mist - 0.5) * 0.4 + facets * 0.08
    caustic = np.clip(1.0 - np.hypot(x - 0.32, y - 0.4) / 0.55, 0.0, 1.0) ** 2 * 0.45
    rim = np.clip((r - 0.82) / 0.18, 0.0, 1.0) ** 2
    value = np.clip(depth + caustic - rim * 0.45, 0.0, 1.0)
    alpha = coverage(r - 1.0, size)
    gray = np.stack([value] * 3 + [alpha], axis=-1)
    gray[~inside, :3] = 0.0
    save("orb", gray)
    half = light + np.array([0.0, 0.0, 1.0])
    half /= np.linalg.norm(half)
    spec = np.clip((normal * half).sum(-1), 0.0, 1.0) ** 40
    window = np.clip(1.0 - np.hypot((x + 0.36) / 0.34, (y + 0.42) / 0.2), 0.0, 1.0) ** 1.5 * 0.55
    rim_light = np.clip((r - 0.86) / 0.14, 0.0, 1.0) * np.clip(x + y, 0.0, 1.0) * 0.35
    gloss = np.clip(spec + window + rim_light, 0.0, 1.0) * alpha
    save("orb_gloss", np.stack([np.ones_like(gloss)] * 3 + [gloss], axis=-1))


def ring_frame(name: str, size: int, inner: float, outer: float, seed: int, studs: int = 0, stud_at: float = 0.0, stud_size: float = 0.0,
               lines: tuple = ()) -> None:
    x, y, r, theta = grid(size)
    height = band(r, inner, outer)
    alpha = coverage(inner - r, size) * coverage(r - outer, size)
    for k in range(studs):
        angle = k / studs * 2 * np.pi
        cx, cy = np.cos(angle) * stud_at, np.sin(angle) * stud_at
        diamond = (np.abs(x - cx) + np.abs(y - cy)) / stud_size
        rotated = (np.abs((x - cx) * np.cos(angle) + (y - cy) * np.sin(angle)) * 0.8 + np.abs(-(x - cx) * np.sin(angle) + (y - cy) * np.cos(angle)) * 1.25) / stud_size
        shape = np.minimum(diamond, rotated)
        height = np.maximum(height, np.clip(1.0 - shape, 0.0, 1.0) * 1.1)
        alpha = np.maximum(alpha, coverage(shape - 1.0, size))
    layer = metal(height, alpha, size, seed)
    for at, width, color, strength in lines:
        layer = over(line(r, at, width, color, strength, size), layer)
    save(name, layer)


def medallion(size: int) -> None:
    x, y, r, theta = grid(size)
    petals = 8
    edge = 0.84 + 0.14 * np.clip(np.cos(theta * petals), 0.0, 1.0) ** 4
    height = band(r, 0.64, 0.76) * 1.0
    plate = np.clip((edge - r) / 0.18, 0.0, 1.0) * (r > 0.74)
    ridge = np.clip(np.cos(theta * petals), 0.0, 1.0) ** 8 * 0.5
    height = np.maximum(height, plate * (0.55 + ridge))
    alpha = coverage(0.64 - r, size) * coverage(r - edge, size)
    for k in range(petals):
        angle = (k + 0.5) / petals * 2 * np.pi
        cx, cy = np.cos(angle) * 0.86, np.sin(angle) * 0.86
        dot = np.hypot(x - cx, y - cy) / 0.055
        height = np.maximum(height, np.clip(1.0 - dot, 0.0, 1.0) ** 0.5 * 0.9)
        alpha = np.maximum(alpha, coverage(dot - 1.0, size))
    layer = metal(height, alpha, size, 11, 3.4)
    layer = over(line(r, 0.645, 0.01, CREAM, 0.9, size), layer)
    layer = over(line(r, 0.79, 0.006, "#2a1c0c", 0.7, size), layer)
    save("frame_talent", layer)


def star(size: int) -> None:
    x, y, r, theta = grid(size)
    points = 8
    wave = np.abs(((theta / (2 * np.pi) * points) % 1.0) - 0.5) * 2.0
    edge = 0.7 + 0.3 * (1.0 - wave) ** 2.2
    inner_points = 0.66 + 0.12 * (1.0 - np.abs(((theta / (2 * np.pi) * points + 0.5) % 1.0) - 0.5) * 2.0) ** 2
    spike = np.clip((edge - r) / np.maximum(edge - 0.7, 0.05), 0.0, 1.0) * (r > 0.66)
    ridge = (1.0 - wave) ** 6
    height = np.maximum(band(r, 0.58, 0.7), spike * (0.4 + ridge * 0.7))
    alpha = coverage(0.58 - r, size) * coverage(r - edge, size)
    back = np.clip((inner_points - r) / 0.1, 0.0, 1.0) * (r > 0.66)
    height = np.maximum(height, back * 0.45)
    layer = metal(height, alpha, size, 23, 3.8)
    layer = over(line(r, 0.585, 0.01, CREAM, 0.9, size), layer)
    save("frame_keystone", layer)


def rhombus(size: int) -> None:
    x, y, r, _ = grid(size)
    l1 = np.abs(x) + np.abs(y)
    height = band(l1, 0.8, 1.0)
    alpha = coverage(0.8 - l1, size) * coverage(l1 - 1.0, size)
    for cx, cy in ((0, -0.9), (0, 0.9), (-0.9, 0), (0.9, 0)):
        dot = np.hypot(x - cx, y - cy) / 0.06
        height = np.maximum(height, np.clip(1.0 - dot, 0.0, 1.0) ** 0.5)
    layer = metal(height, alpha, size, 31, 3.2)
    shell = coverage(0.5 - r, size) * coverage(l1 - 0.82, size)
    back = np.concatenate([np.broadcast_to(hex_rgb(MATTE), r.shape + (3,)), shell[..., None]], axis=-1)
    layer = over(layer, back)
    layer = over(line(r, 0.505, 0.012, CREAM, 0.95, size), layer)
    layer = over(line(l1, 0.78, 0.006, "#2a1c0c", 0.6, size), layer)
    save("frame_skill", layer)


def sunburst(size: int) -> None:
    x, y, r, theta = grid(size)
    rays = 16
    wave = np.abs(((theta / (2 * np.pi) * rays) % 1.0) - 0.5) * 2.0
    long_ray = (np.floor(theta / (2 * np.pi) * rays + 0.5) % 2 == 0)
    edge = 0.78 + np.where(long_ray, 0.22, 0.12) * (1.0 - wave) ** 3
    height = np.maximum(band(r, 0.62, 0.76), np.clip((edge - r) / 0.2, 0.0, 1.0) * (r > 0.74) * (0.5 + (1.0 - wave) ** 6 * 0.6))
    alpha = coverage(0.62 - r, size) * coverage(r - edge, size)
    layer = metal(height, alpha, size, 41, 3.6)
    layer = over(line(r, 0.625, 0.01, CREAM, 0.9, size), layer)
    save("frame_start", layer)


def halo(size: int) -> None:
    _, _, r, _ = grid(size)
    glow = np.clip(1.0 - r, 0.0, 1.0) ** 2.2
    save("halo", np.stack([np.ones_like(r)] * 3 + [glow], axis=-1))


def links() -> None:
    length, width = 128, 32
    u = (np.arange(length) + 0.5) / length
    v = (np.arange(width) + 0.5) / width * 2.0 - 1.0
    uu, vv = np.meshgrid(u, v)
    groove = np.clip(1.0 - np.abs(vv) / 0.55, 0.0, 1.0)
    lip = np.clip(1.0 - np.abs(np.abs(vv) - 0.62) / 0.12, 0.0, 1.0)
    alpha = np.clip(groove * 0.85 + lip * 0.7, 0.0, 1.0)
    value = 0.06 + lip * np.where(vv < 0, 0.55, 0.25)
    idle = np.stack([value, value * 1.02, value * 1.1, alpha], axis=-1)
    Image.fromarray((idle * 255).astype(np.uint8), "RGBA").save(OUT / "link_idle.png")
    core = np.clip(1.0 - np.abs(vv) / 0.22, 0.0, 1.0) ** 1.5
    glow = np.clip(1.0 - np.abs(vv), 0.0, 1.0) ** 2.5 * 0.6
    beads = 0.55 + 0.45 * np.clip(np.cos(uu * 4 * np.pi), 0.0, 1.0) ** 6
    lit_alpha = np.clip(core + glow * beads, 0.0, 1.0)
    lit_value = np.clip(0.55 + core * 0.45 * beads + 0.2 * beads, 0.0, 1.0)
    lit = np.stack([lit_value] * 3 + [lit_alpha], axis=-1)
    Image.fromarray((lit * 255).astype(np.uint8), "RGBA").save(OUT / "link_lit.png")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    size = SIZE * SUPER
    orb(size)
    ring_frame("frame_minor", size, 0.8, 1.0, 3, lines=((0.805, 0.008, "#2a1c0c", 0.6),))
    ring_frame("frame_notable", size, 0.72, 0.9, 5, studs=4, stud_at=0.9, stud_size=0.16,
               lines=((0.725, 0.01, CREAM, 0.85), (0.865, 0.006, "#2a1c0c", 0.6)))
    medallion(size)
    star(size)
    rhombus(size)
    sunburst(size)
    halo(size)
    links()
    print("sphérier :", ", ".join(sorted(p.stem for p in OUT.glob("*.png"))))


if __name__ == "__main__":
    main()
