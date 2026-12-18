# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pillow"]
# ///
"""Icônes de compétences en pixel art, 32 × 32, pour la barre de compétences.

Cadre technique (fiche create-game-assets) :
- 32 × 32 pixels, opaques, peints jusqu'au bord. Le cadre est dessiné par l'interface.
- Lumière en haut à gauche, comme les sprites ; contours colorés, jamais noirs.
- Fond : dégradé radial dans la teinte de l'élément, en quatre tons. Les transitions
  sont tramées sur une bande étroite, pour éviter les grands aplats.
- Les objets (épées, bâton, arc, masse, bouclier, éclats de glace) sont modelés en
  volume et rendus par le moteur SDF des sprites (render.py), avec les mêmes rampes
  de tons. Les effets (flammes, entailles, éclairs, rayons) sont peints en 2D.
- Une icône par compétence, plus les gestes communs (mobilité, Élan).

Usage : uv run tools/spritegen/icongen.py [identifiant...]
Écrit assets/ui/icons/<id>.png, une planche de contrôle et le manifeste icons.json.
"""

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from color import hex_to_rgb, ramp_array  # noqa: E402
from palette import build_palette  # noqa: E402
from render import MATERIALS, Camera, colorize, render  # noqa: E402
from sdf import Scene, box, capsule, cone, ellipsoid, frame_from_axis, sphere  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "ui" / "icons"
S = 32
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16.0


def hexes(*values):
    return np.array([hex_to_rgb(v) for v in values], np.float32)


# Rampes des effets, du plus sombre au plus clair.
FIRE = hexes("#3a1010", "#7a1e14", "#c23a1c", "#e8702a", "#f6b24a", "#fff2c0")
ICE = hexes("#14284a", "#24508a", "#3f86c8", "#7cc0ea", "#bfe6fa", "#ffffff")
BOLT = hexes("#2a2440", "#5a4a8a", "#c8a83a", "#f0d850", "#fff4a0", "#ffffff")
HOLY = hexes("#4a3410", "#8a6420", "#c89a3a", "#f0cc6a", "#fff0b0", "#ffffff")
ARCANE = hexes("#24143a", "#4a2a7a", "#7a4fc8", "#a888ea", "#dacaff", "#ffffff")
WIND = hexes("#123a2a", "#1f6a48", "#3fa070", "#7cd29a", "#c4f2d2", "#ffffff")
STEEL = hexes("#1a2a3a", "#3a5a7a", "#7a9ab8", "#b8d0e6", "#e8f4ff", "#ffffff")
DUST = hexes("#3a2e24", "#5a4a3a", "#8a7660", "#b8a68c", "#e0d4bc", "#fffaf0")


# --- Outils ----------------------------------------------------------------------

def noise(scale: float, seed: int, shape=(S, S)) -> np.ndarray:
    """Bruit de valeur lissé, entre 0 et 1."""
    rng = np.random.default_rng(seed)
    h, w = shape
    grid = rng.random((int(h / scale) + 3, int(w / scale) + 3))
    ys, xs = np.arange(h) / scale, np.arange(w) / scale
    y0, x0 = np.floor(ys).astype(int), np.floor(xs).astype(int)
    fy, fx = ys - y0, xs - x0
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a, b = grid[y0][:, x0], grid[y0][:, x0 + 1]
    c, d = grid[y0 + 1][:, x0], grid[y0 + 1][:, x0 + 1]
    top = a + (b - a) * fx[None, :]
    bottom = c + (d - c) * fx[None, :]
    return top + (bottom - top) * fy[:, None]


def grid():
    ys, xs = np.mgrid[0:S, 0:S].astype(np.float32)
    return xs + 0.5, ys + 0.5


def quantize(value: np.ndarray, levels: int, spread: float = 0.45) -> np.ndarray:
    """Valeur continue (0..levels-1) vers un indice entier, tramé sur une bande étroite."""
    dither = (np.tile(BAYER, (S // 4, S // 4)) - 0.5) * spread
    return np.clip(np.floor(value + 0.5 + dither), 0, levels - 1).astype(int)


class Icon:
    def __init__(self, seed: int):
        self.rgb = np.zeros((S, S, 3), np.float32)
        self.seed = seed

    # Fond ------------------------------------------------------------------------
    def background(self, base: str, center=(11.0, 10.0), reach=34.0, contrast=1.0):
        """Dégradé radial en quatre tons de la rampe de `base`, clair en haut à gauche,
        assombri sur le pourtour. Le tramage ne touche que la frontière entre deux tons."""
        ramp = ramp_array(base, contrast)
        x, y = grid()
        d = np.hypot(x - center[0], y - center[1]) / reach
        value = (1.0 - d ** 1.15) * 3.4 + 0.2 + (noise(7.0, self.seed) - 0.5) * 0.22
        rim = np.minimum.reduce([x, y, S - x, S - y])
        value -= np.clip(2.5 - rim, 0.0, 2.5) * 0.35
        tone = quantize(np.clip(value, 0.0, 3.0), 4, 0.32) + 1
        self.rgb[:] = ramp[tone]
        self.ramp = ramp
        return self

    def rays(self, center, count=9, strength=1, phase=0.0, fade=26.0):
        """Rayons qui partent d'un point : un ton plus clair, en éventail."""
        x, y = grid()
        angle = np.arctan2(y - center[1], x - center[0]) + phase
        dist = np.hypot(x - center[0], y - center[1])
        stripe = (np.sin(angle * count) > 0.55) & (dist < fade) & (dist > 2.5)
        self._shift(stripe & (np.tile(BAYER, (8, 8)) < 1.0 - dist / fade), strength)
        return self

    def specks(self, colors, count, area=(0, 0, S, S), seed=0):
        rng = np.random.default_rng(self.seed + seed)
        for _ in range(count):
            x = int(rng.integers(area[0], area[2]))
            y = int(rng.integers(area[1], area[3]))
            self.rgb[y, x] = colors[int(rng.integers(0, len(colors)))]
        return self

    def _shift(self, mask, steps):
        """Décale d'un ou plusieurs tons dans la rampe du fond les pixels de `mask`."""
        flat = self.rgb.reshape(-1, 3)
        idx = np.argmin(((flat[:, None, :] - self.ramp[None, :, :]) ** 2).sum(-1), axis=1).reshape(S, S)
        idx = np.clip(idx + steps, 0, 5)
        self.rgb[mask] = self.ramp[idx[mask]]

    # Objets en volume -------------------------------------------------------------
    def model(self, prims, colors=None, feet=(16.0, 16.0), shades=None):
        """Rend des primitives SDF (unités : pixels, y vers le haut, origine à `feet`)."""
        camera = Camera(width=S, height=S, feet_x=feet[0], feet_y=feet[1], elevation=0.0)
        frame = render(Scene(prims, MATERIALS), 0.0, camera, shade_overrides=shades)
        rgba = colorize(frame, build_palette(colors or {}))
        alpha = rgba[..., 3] > 0
        self.rgb[alpha] = rgba[alpha, :3] / 255.0
        return alpha

    # Effets peints ----------------------------------------------------------------
    def paint(self, field, ramp, low=0.12, levels=None, mask=None):
        """Peint un champ d'intensité (0..1) avec une rampe d'effet. Sous `low` : rien."""
        levels = len(ramp) if levels is None else levels
        value = np.clip((field - low) / (1.0 - low), 0.0, 1.0) * (levels - 1)
        idx = quantize(value, levels, 0.6)
        show = field > low
        if mask is not None:
            show &= mask
        self.rgb[show] = ramp[len(ramp) - levels + idx[show]]
        return show

    def pixel(self, x, y, color):
        if 0 <= x < S and 0 <= y < S:
            self.rgb[int(y), int(x)] = color

    def sparkle(self, x, y, size, ramp):
        """Étoile à quatre branches : centre blanc, branches dégradées."""
        self.pixel(x, y, ramp[-1])
        for k in range(1, size + 1):
            tone = ramp[max(len(ramp) - 1 - k, 2)]
            for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k)):
                self.pixel(x + dx, y + dy, tone)
        if size >= 3:
            for dx, dy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
                self.pixel(x + dx, y + dy, ramp[-3])

    def head(self, x, y, dx, dy, size, ramp):
        """Pointe de flèche pleine, dirigée selon (dx, dy) en pixels écran."""
        n = np.hypot(dx, dy)
        dx, dy = dx / n, dy / n
        px, py = -dy, dx
        gx, gy = grid()
        rx, ry = gx - x, gy - y
        along_ = rx * dx + ry * dy
        side = np.abs(rx * px + ry * py)
        inside = (along_ <= size * 0.6) & (along_ >= -size * 0.6) & (side <= (size * 0.6 - along_) * 0.9)
        edge = inside & (side > (size * 0.6 - along_) * 0.9 - 1.0)
        self.rgb[inside] = ramp[-2]
        self.rgb[edge] = ramp[2]

    def line(self, p0, p1, color, width=1):
        x0, y0 = p0
        x1, y1 = p1
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for t in np.linspace(0.0, 1.0, n * 2):
            x = int(round(x0 + (x1 - x0) * t))
            y = int(round(y0 + (y1 - y0) * t))
            for wx in range(width):
                self.pixel(x + wx, y, color)

    def save(self, name):
        OUT.mkdir(parents=True, exist_ok=True)
        image = Image.fromarray((np.clip(self.rgb, 0, 1) * 255).round().astype(np.uint8), "RGB")
        image.save(OUT / f"{name}.png")
        return image


# --- Champs d'effets ---------------------------------------------------------------

def crescent(cx, cy, radius, width, start, end, taper=0.6, rise=False):
    """Entaille en croissant : arc épais au milieu, effilé aux bouts.
    Angles en degrés, sens trigonométrique, y vers le haut."""
    x, y = grid()
    dx, dy = x - cx, cy - y
    r = np.hypot(dx, dy)
    a = np.degrees(np.arctan2(dy, dx))
    span = (end - start) % 360.0
    t = ((a - start) % 360.0) / span
    inside = t <= 1.0
    profile = np.clip(t * 1.3, 0.0, 1.0) if rise else np.clip(np.sin(np.clip(t, 0, 1) * np.pi), 0.0, 1.0)
    thick = width * profile ** taper
    edge = radius - r
    field = np.where(inside & (edge >= 0) & (edge <= thick), 1.0 - edge / np.maximum(thick, 0.01) * 0.75, 0.0)
    # La traîne (début de l'arc) s'éteint.
    return field * np.clip(t * 1.6, 0.0, 1.0)


def tongues(roots, seed, height=(4.0, 8.0), width=(1.6, 2.6), sway=1.5):
    """Langues de feu : chacune part d'un point (pixels), monte en s'effilant et
    ondule. Renvoie (champ 0..1 au centre de la langue, hauteur relative 0..1)."""
    rng = np.random.default_rng(seed)
    x, y = grid()
    field = np.zeros((S, S), np.float32)
    rise = np.ones((S, S), np.float32)
    for rx, ry in roots:
        h = rng.uniform(*height)
        w = rng.uniform(*width)
        bend = rng.uniform(-sway, sway)
        t = ((ry + 0.5) - y) / h
        inside = (t > -0.25) & (t < 1.0)
        center = rx + 0.5 + bend * np.clip(t, 0, 1) ** 1.6
        half = w * np.clip(1.0 - t, 0.0, 1.0) ** 0.75 + 0.15
        f = np.where(inside, 1.0 - np.abs(x - center) / half, 0.0)
        f = np.clip(f, 0.0, 1.0)
        take = f > field
        field = np.where(take, f, field)
        rise = np.where(take, np.clip(t, 0, 1), rise)
    return field, rise


def paint_fire(icon, field, rise, ramp=FIRE, outline=True):
    """Feu en couches : liseré sombre, rouge, orange, jaune, cœur clair près de la base."""
    inside = field > 0.02
    if outline:
        grown = inside.copy()
        grown[1:] |= inside[:-1]
        grown[:-1] |= inside[1:]
        grown[:, 1:] |= inside[:, :-1]
        grown[:, :-1] |= inside[:, 1:]
        icon.rgb[grown & ~inside] = ramp[1]
    heat = field * (1.0 - rise * 0.55)
    layers = [(0.02, 2), (0.32, 3), (0.55, 4), (0.78, 5)]
    for low, tone in layers:
        icon.rgb[heat > low] = ramp[tone]
    return inside


def streak(p0, p1, width):
    """Entaille droite, effilée aux deux bouts."""
    x, y = grid()
    ax, ay = p0
    vx, vy = p1[0] - ax, p1[1] - ay
    length = np.hypot(vx, vy)
    t = ((x - ax) * vx + (y - ay) * vy) / (length * length)
    d = np.abs((x - ax) * vy - (y - ay) * vx) / length
    half = width * np.clip(np.sin(np.clip(t, 0, 1) * np.pi), 0, 1) ** 0.7
    return np.where((t > 0) & (t < 1), np.clip(1.0 - d / np.maximum(half, 0.01), 0, 1), 0.0)


def glow(cx, cy, radius, power=1.0):
    x, y = grid()
    return np.clip(1.0 - np.hypot(x - cx, y - cy) / radius, 0.0, 1.0) ** power


def beam(p0, p1, width):
    x, y = grid()
    ax, ay = p0
    bx, by = p1
    vx, vy = bx - ax, by - ay
    length = np.hypot(vx, vy)
    t = np.clip(((x - ax) * vx + (y - ay) * vy) / (length * length), 0.0, 1.0)
    d = np.hypot(x - (ax + vx * t), y - (ay + vy * t))
    return np.clip(1.0 - d / width, 0.0, 1.0)


def ring(cx, cy, rx, ry, width):
    x, y = grid()
    r = np.hypot((x - cx) / rx, (y - cy) / ry)
    return np.clip(1.0 - np.abs(r - 1.0) * min(rx, ry) / width, 0.0, 1.0)


def bolt_path(p0, p1, seed, jag=2.4, steps=7):
    rng = np.random.default_rng(seed)
    pts = [np.array(p0, float)]
    direction = np.array(p1, float) - np.array(p0, float)
    side = np.array([-direction[1], direction[0]]) / np.linalg.norm(direction)
    for i in range(1, steps):
        t = i / steps
        pts.append(np.array(p0, float) + direction * t + side * rng.uniform(-jag, jag))
    pts.append(np.array(p1, float))
    return pts


def polyline_field(points, width):
    field = np.zeros((S, S), np.float32)
    for a, b in zip(points, points[1:]):
        field = np.maximum(field, beam(a, b, width))
    return field


# --- Objets ------------------------------------------------------------------------

def v(*xyz):
    return np.array(xyz, np.float32)


def unit(a):
    a = np.asarray(a, np.float32)
    return a / np.linalg.norm(a)


def sword(hilt, d, s=1.0, blade="blade"):
    f = frame_from_axis(d)
    return [
        sphere(hilt - d * 5.6 * s, 1.7 * s, "gold", group="sword"),
        capsule(hilt - d * 4.6 * s, hilt - d * 1.0 * s, 1.15 * s, "leather", group="sword"),
        box(hilt, (4.4 * s, 0.95 * s, 1.1 * s), "gold", rot=f, round=0.35, group="sword"),
        box(hilt + d * 9.6 * s, (1.7 * s, 8.6 * s, 0.55 * s), blade, rot=f, round=0.3, group="sword"),
        cone(hilt + d * 17.9 * s, hilt + d * 21.4 * s, 1.7 * s, 0.1, blade, squash=(1.0, 0.33), group="sword"),
    ]


def staff(base, d, s=1.0):
    f = frame_from_axis(d)
    return [
        capsule(base, base + d * 20.0 * s, 1.15 * s, "wood", group="staff"),
        capsule(base + d * 18.5 * s, base + d * 20.2 * s, 1.7 * s, "gold", group="staff"),
        ellipsoid(base + d * 23.6 * s, (2.6 * s, 3.3 * s, 2.6 * s), "gem", rot=f, group="gem"),
        capsule(base + d * 20.0 * s, base + d * 24.5 * s + f[:, 0] * 2.6 * s, 0.6 * s, "gold", group="claw"),
        capsule(base + d * 20.0 * s, base + d * 24.5 * s - f[:, 0] * 2.6 * s, 0.6 * s, "gold", group="claw"),
    ]


def mace(base, d, s=1.0):
    f = frame_from_axis(d)
    head = base + d * 17.0 * s
    prims = [
        capsule(base, base + d * 14.0 * s, 1.2 * s, "wood", group="mace"),
        sphere(base - d * 0.6 * s, 1.6 * s, "gold", group="mace"),
        capsule(base + d * 12.6 * s, base + d * 14.2 * s, 1.8 * s, "gold", group="mace"),
        sphere(head, 3.4 * s, "metal", group="mace_head", blend=0.6),
    ]
    for side in (1.0, -1.0):
        prims.append(box(head + f[:, 0] * side * 3.2 * s, (1.6 * s, 2.6 * s, 0.9 * s), "metal", rot=f, round=0.4,
                         group="mace_head", blend=0.6))
    prims.append(box(head + f[:, 2] * 3.2 * s, (0.9 * s, 2.6 * s, 1.6 * s), "metal", rot=f, round=0.4, group="mace_head", blend=0.6))
    prims.append(cone(head + d * 3.0 * s, head + d * 5.6 * s, 1.2 * s, 0.1, "gold", group="mace_tip"))
    return prims


def hammer(base, d, s=1.0):
    f = frame_from_axis(d)
    head = base + d * 17.5 * s
    return [
        capsule(base, base + d * 16.0 * s, 1.15 * s, "wood", group="hammer"),
        capsule(base + d * 14.6 * s, base + d * 16.2 * s, 1.7 * s, "gold", group="hammer"),
        box(head, (6.0 * s, 3.0 * s, 2.8 * s), "metal", rot=f, round=0.6, group="hammer_head"),
        box(head + f[:, 0] * 4.6 * s, (0.7 * s, 3.3 * s, 3.1 * s), "gold", rot=f, round=0.3, group="hammer_band"),
        box(head - f[:, 0] * 4.6 * s, (0.7 * s, 3.3 * s, 3.1 * s), "gold", rot=f, round=0.3, group="hammer_band2"),
    ]


def arrow(tail, d, length=24.0, s=1.0, head="metal", fletch="accent"):
    f = frame_from_axis(d)
    tip = tail + d * length * s
    prims = [
        capsule(tail + d * 1.0 * s, tip - d * 2.6 * s, 0.6 * s, "wood", group="arrow"),
        cone(tip - d * 3.2 * s, tip, 1.9 * s, 0.1, head, squash=(1.0, 0.35), group="arrow_head"),
    ]
    for side in (1.0, -1.0):
        prims.append(box(tail + d * 2.6 * s + f[:, 0] * side * 1.1 * s, (1.0 * s, 2.4 * s, 0.3 * s), fletch,
                         rot=f, round=0.2, group=f"fletch{side}"))
    return prims


def bow(center, s=1.0, draw=0.0):
    """Arc vertical dont la corde est à gauche ; `draw` tire la corde (0..1)."""
    pts = []
    for t in np.linspace(-1.0, 1.0, 9):
        pts.append(center + v(4.0 * s - t * t * 6.0 * s, t * 12.5 * s, 0.0))
    prims = [capsule(pts[i], pts[i + 1], 1.1 * s, "wood", group="bow") for i in range(8)]
    prims.append(capsule(center + v(4.0 * s, -2.0 * s, 0), center + v(4.0 * s, 2.0 * s, 0), 1.5 * s, "leather", group="grip"))
    nock = center + v(-2.0 * s - draw * 6.0 * s, 0, 0.6)
    prims.append(capsule(pts[0], nock, 0.38 * s, "white", group="string"))
    prims.append(capsule(nock, pts[-1], 0.38 * s, "white", group="string"))
    return prims, nock


def shield(center, s=1.0):
    top = center + v(0, 3.0 * s, 0)
    return [
        box(top, (8.6 * s, 6.0 * s, 1.6 * s), "gold", round=1.4, group="rim"),
        cone(center + v(0, 0.5 * s, 0), center + v(0, -11.5 * s, 0), 8.6 * s, 0.6 * s, "gold", squash=(1.0, 0.18), group="rim"),
        box(top + v(0, 0, 0.9), (7.2 * s, 5.0 * s, 1.4 * s), "main", round=1.2, group="face"),
        cone(center + v(0, 0.5 * s, 0.9), center + v(0, -10.0 * s, 0.9), 7.2 * s, 0.4 * s, "main", squash=(1.0, 0.2), group="face"),
        box(center + v(0, 0.5 * s, 2.0), (1.1 * s, 9.0 * s, 0.8 * s), "white", round=0.3, group="cross"),
        box(center + v(0, 3.4 * s, 2.0), (5.2 * s, 1.1 * s, 0.8 * s), "white", round=0.3, group="cross"),
    ]


def shard(base, d, length, width, s=1.0):
    f = frame_from_axis(d)
    mid = base + d * length * 0.35 * s
    return [
        cone(base, mid, width * 0.4 * s, width * s, "gem", squash=(1.0, 0.55), group=f"shard{base[0]:.1f}"),
        cone(mid, base + d * length * s, width * s, 0.1, "gem", squash=(1.0, 0.55), group=f"shard{base[0]:.1f}"),
    ]


DIAG = unit((1.0, 1.0, 0.0))
SHINY = {"gem": (0.62, 0.2, -0.3)}


# --- Icônes --------------------------------------------------------------------------

WEAPON = {"blade": "#cfd8e4", "gold": "#d8a640", "leather": "#6e4630", "wood": "#8b6239", "metal": "#9aa6b8"}


def along(px, py, origin, d):
    """Distance, le long de la direction `d` (repère modèle), d'un pixel à `origin` (pixels)."""
    return (px - origin[0]) * d[0] - (py - origin[1]) * d[1]


def lame_flame(icon):
    icon.background("#7a2a22", center=(9, 8))
    hilt = v(-5.5, -5.5, 0)
    probe = Icon(icon.seed)
    alpha = probe.model(sword(hilt, DIAG), WEAPON)
    x, y = grid()
    guard = (16 + hilt[0], 16 - hilt[1])
    blade = alpha & (along(x, y, guard, DIAG) > 3.0)
    # Racines des langues : le bord supérieur de la lame, une sur deux ou trois colonnes.
    roots = []
    for col in range(S):
        rows = np.nonzero(blade[:, col])[0]
        if len(rows) and col % 2 == 0:
            roots.append((col, rows.min() + 1))
    field, rise = tongues(roots, icon.seed, height=(6.0, 11.0), width=(1.8, 3.0), sway=2.0)
    paint_fire(icon, field, rise)
    icon.model(sword(hilt, DIAG), WEAPON)
    # La lame chauffe : elle tire vers l'orange en allant vers la pointe.
    heat = np.clip(along(x, y, guard, DIAG) / 20.0, 0.0, 1.0)[..., None] * 0.55
    icon.rgb[blade] = (icon.rgb * (1.0 - heat) + FIRE[4] * heat)[blade]
    front, front_rise = tongues([r for r in roots[1::2]], icon.seed + 5, height=(3.0, 6.0), width=(1.2, 1.8), sway=1.0)
    lick = (front > 0.05) & (np.roll(blade, 2, axis=0) | blade)
    icon.rgb[lick & (front > 0.05)] = FIRE[3]
    icon.rgb[lick & (front > 0.45)] = FIRE[4]
    icon.rgb[lick & (front > 0.75)] = FIRE[5]
    icon.specks(FIRE[3:], 6, area=(6, 1, 30, 12), seed=3)



def slash(icon, cx, cy, radius, width, start, end, ramp=STEEL, taper=0.6):
    field = crescent(cx, cy, radius, width, start, end, taper)
    icon.paint(field, ramp[2:], low=0.05)
    return field


def lame_slash(icon):
    icon.background("#3f5f8a")
    icon.model(sword(v(-6.5, -6.5, 0), DIAG, s=0.95), WEAPON)
    slash(icon, 13, 19, 14.5, 3.2, 20, 175)
    icon.sparkle(25, 9, 2, STEEL)


def lame_cleave(icon):
    icon.background("#8a3424", center=(16, 8))
    down = unit((0.0, -1.0, 0.0))
    icon.model(sword(v(0, 11.5, 0), down, s=0.95), WEAPON)
    for i in range(3):
        cy = 9 + i * 5
        for k in range(4):
            icon.pixel(4 + k, cy - k * 0.5 + 2, FIRE[3 + (i == 2)])
            icon.pixel(4 + k, cy + k * 0.5 + 2, FIRE[3 + (i == 2)])
    x, y = grid()
    crack = ring(16, 29.5, 9.0, 2.2, 1.2)
    icon.paint(crack, FIRE[2:], low=0.3)
    for dx in (-7, -4, 4, 7):
        icon.line((16 + dx * 0.4, 28), (16 + dx, 24), FIRE[4])


def lame_cross(icon):
    icon.background("#2f6f9f")
    for p0, p1 in (((3, 4), (29, 28)), ((29, 4), (3, 28))):
        field = streak(p0, p1, 3.0)
        rim = streak(p0, p1, 4.2)
        icon.paint(rim, STEEL[1:3], low=0.02)
        icon.paint(field, STEEL[3:], low=0.02)
    icon.sparkle(16, 16, 4, STEEL)
    icon.specks(STEEL[4:], 5, area=(2, 2, 30, 30), seed=4)


def lame_leap(icon):
    icon.background("#9a6a2a", center=(10, 7))
    for i, t in enumerate(np.linspace(0.0, 1.0, 7)):
        px = 4 + t * 18
        py = 20 - np.sin(t * np.pi) * 15
        if i % 2 == 0:
            icon.pixel(px, py, DUST[4])
            icon.pixel(px + 1, py, DUST[3])
    down = unit((0.25, -1.0, 0.0))
    icon.model(sword(v(4.5, 8.5, 0), down, s=0.78), WEAPON)
    icon.paint(ring(22, 28.5, 8.5, 2.0, 1.1), DUST[2:], low=0.25)
    icon.sparkle(21, 27, 2, HOLY)


def lame_whirl(icon):
    icon.background("#4f7390", center=(16, 14))
    slash(icon, 16, 16, 13.0, 3.0, 30, 200)
    slash(icon, 16, 16, 13.0, 3.0, 210, 380)
    icon.model(sword(v(-3.0, -3.0, 0), DIAG, s=0.6), WEAPON)
    icon.sparkle(16, 16, 1, STEEL)


def roll(icon):
    icon.background("#2f78a8")
    field = crescent(16, 15, 11.0, 3.0, 40, 330, taper=0.35)
    icon.paint(field, STEEL[2:], low=0.05)
    for k in range(5):
        icon.line((24 - k, 8 + k * 0.2), (24 - k, 8 - k), STEEL[5 - (k > 2)])
    icon.paint(ring(12, 28, 7.0, 1.6, 1.1), DUST[2:], low=0.3)
    icon.specks(DUST[3:], 5, area=(4, 24, 22, 30), seed=2)


def arc_bolt(icon):
    icon.background("#4a3088", center=(18, 8))
    icon.model(staff(v(-10.5, -12.5, 0), DIAG, s=0.85), WEAPON | {"gem": "#b890ff"}, shades=SHINY)
    icon.paint(glow(24, 7, 6.5, 1.4), ARCANE[2:], low=0.25)
    icon.sparkle(24, 7, 3, ARCANE)
    icon.specks(ARCANE[3:], 6, area=(14, 1, 31, 14), seed=4)


def arc_nova(icon):
    icon.background("#2a2a66", center=(16, 18), reach=24)
    for rx, ry, ramp_from in ((13.5, 6.0, 2), (8.5, 3.8, 3)):
        icon.paint(ring(16, 21, rx, ry, 1.5), ARCANE[ramp_from:], low=0.2)
    icon.paint(glow(16, 13, 7.5, 0.9), ARCANE[1:], low=0.2)
    icon.paint(glow(15, 12, 3.5, 1.0), ARCANE[4:], low=0.1)
    icon.sparkle(15, 12, 2, ARCANE)
    rng = np.random.default_rng(icon.seed)
    for _ in range(7):
        a = rng.uniform(0, np.pi * 2)
        icon.sparkle(16 + np.cos(a) * 14, 21 + np.sin(a) * 6.5, 1, ARCANE)


def arc_cata(icon):
    icon.background("#341a48", center=(16, 16), reach=22)
    icon.paint(glow(16, 16, 9.0, 1.1), ARCANE[1:], low=0.15)
    icon.sparkle(16, 16, 4, ARCANE)
    for (cx, cy), ramp in zip(((16, 4), (28, 16), (16, 28), (4, 16)), (FIRE, ICE, BOLT, WIND)):
        for dy in range(-3, 4):
            w = 3 - abs(dy)
            for dx in range(-w, w + 1):
                edge = abs(dx) == w or abs(dy) == 3
                icon.pixel(cx + dx, cy + dy, ramp[1] if edge else ramp[4 if dx + dy < 0 else 3])
        icon.pixel(cx, cy, ramp[5])


def arc_fire(icon):
    icon.background("#7a2420", center=(20, 10))
    x, y = grid()
    trail = beam((6, 26), (19, 13), 3.6) * np.clip(((x - 4) + (30 - y)) / 30, 0.2, 1.0)
    trail *= 0.6 + 0.5 * noise(2.5, icon.seed)
    icon.paint(trail, FIRE, low=0.18)
    ball = glow(20, 12, 7.5, 0.8)
    edge = ball > 0.01
    icon.rgb[edge] = FIRE[1]
    icon.paint(ball * (0.75 + 0.35 * noise(2.0, icon.seed + 1)), FIRE[2:], low=0.12)
    icon.paint(glow(18.5, 10.5, 3.2, 1.0), FIRE[4:], low=0.05)
    icon.specks(FIRE[3:], 6, area=(2, 14, 20, 31), seed=5)


def arc_ice(icon):
    icon.background("#24508a", center=(12, 10))
    ice = {"gem": "#8fd4f0"}
    prims = []
    for k, angle in enumerate((-28.0, 0.0, 28.0)):
        a = np.radians(angle)
        d = unit((np.sin(a) + 0.6, np.cos(a), 0.0))
        prims += shard(v(-9.0, -12.0, 0) + v(k * 2.0, 0, 0), d, 21.0 - abs(angle) * 0.12, 2.6)
    icon.model(prims, ice, shades=SHINY)
    icon.specks(ICE[4:], 8, area=(2, 2, 30, 30), seed=6)
    icon.sparkle(26, 6, 2, ICE)


def arc_storm(icon):
    icon.background("#28324e", center=(16, 6))
    cloud = {"white": "#8e98b0"}
    icon.model([ellipsoid(v(-6, 10, 0), (6.5, 4.0, 3.0), "white", group="c", blend=2.0),
                ellipsoid(v(2, 11.5, 0), (7.5, 5.0, 3.0), "white", group="c", blend=2.0),
                ellipsoid(v(9, 9.5, 0), (5.5, 3.6, 3.0), "white", group="c", blend=2.0)], cloud)
    path = bolt_path((15, 10), (12, 30), icon.seed, jag=3.0, steps=5)
    icon.paint(polyline_field(path, 2.2), BOLT[2:], low=0.15)
    icon.paint(polyline_field(path, 1.0), BOLT[4:], low=0.3)
    icon.paint(ring(12, 29.5, 6.5, 1.6, 1.1), BOLT[3:], low=0.3)


def arc_wind(icon):
    icon.background("#246a4c", center=(10, 10))
    for k, (cx, cy, r) in enumerate(((18, 12, 9.0), (14, 19, 10.0), (19, 25, 7.0))):
        icon.paint(crescent(cx, cy, r, 2.4, 120 - k * 10, 330 - k * 10, taper=0.5), WIND[2:], low=0.05)
    icon.specks(WIND[4:], 6, area=(2, 2, 30, 30), seed=7)


def blink(icon):
    icon.background("#3c2f7a", center=(22, 12))
    for k, alpha in enumerate((0.25, 0.45, 0.7)):
        cx = 6 + k * 5
        field = glow(cx, 17, 3.2, 1.0) * alpha
        icon.paint(field, ARCANE[1:], low=0.08)
    for k in range(4):
        icon.line((3 + k, 9 + k * 4), (13 + k * 2, 9 + k * 4), ARCANE[3])
    icon.paint(glow(24, 15, 6.0, 1.2), ARCANE[2:], low=0.2)
    icon.sparkle(24, 15, 3, ARCANE)
    icon.paint(ring(24, 26, 6.0, 1.6, 1.0), ARCANE[3:], low=0.3)


def hunt_shot(icon):
    icon.background("#3a6636", center=(10, 9))
    icon.model(arrow(v(-10.0, -10.0, 0), DIAG, length=26.0), WEAPON | {"accent": "#c84a3a"})
    for (x0, y0), n in (((7, 31), 5), ((1, 25), 6), ((1, 19), 3)):
        icon.line((x0, y0), (x0 + n, y0 - n), STEEL[3])
        icon.pixel(x0 + n, y0 - n, STEEL[4])


def hunt_pierce(icon):
    icon.background("#8a6a24", center=(14, 14), reach=26)
    prims, nock = bow(v(-3.0, 0.0, 0), s=1.0, draw=0.9)
    prims += arrow(nock + v(0, 0, 0.4), unit((1.0, 0.0, 0.0)), length=17.0)
    icon.model(prims, WEAPON | {"accent": "#e0d8c0"})
    icon.sparkle(28, 16, 3, HOLY)
    icon.paint(glow(28, 16, 4.0, 1.0), HOLY[3:], low=0.4)


def hunt_rain(icon):
    icon.background("#454878", center=(16, 6))
    prims = []
    for k, (x0, y0) in enumerate(((-9.0, 14.0), (-2.0, 8.0), (5.0, 15.0), (11.0, 7.0))):
        prims += arrow(v(x0, y0, k * 0.1), unit((0.12, -1.0, 0.0)), length=14.0, s=0.8)
    icon.model(prims, WEAPON | {"accent": "#c84a3a"})
    icon.paint(ring(16, 29, 12.0, 1.8, 1.0), DUST[2:], low=0.3)


def hunt_frost(icon):
    icon.background("#2f5f92", center=(10, 9))
    icon.model(arrow(v(-12.0, -12.0, 0), DIAG, length=27.0, head="gem", fletch="white"),
               WEAPON | {"gem": "#9fe0f6", "white": "#dceef8"}, shades=SHINY)
    icon.paint(glow(26, 6, 5.5, 1.0), ICE[3:], low=0.35)
    icon.sparkle(26, 6, 3, ICE)
    icon.specks(ICE[4:], 7, area=(10, 1, 31, 20), seed=8)


def hunt_blast(icon):
    icon.background("#8a3e20", center=(22, 9))
    icon.model(arrow(v(-13.0, -13.0, 0), DIAG, length=20.0), WEAPON | {"accent": "#c84a3a"})
    roots = [(22 + int(np.cos(a) * 2), 9 + int(np.sin(a) * 2)) for a in np.linspace(0, np.pi * 2, 7)[:-1]]
    field, rise = tongues(roots, icon.seed, height=(3.0, 6.0), width=(1.6, 2.6), sway=2.5)
    paint_fire(icon, np.maximum(field, glow(22, 9, 5.5, 0.8)), rise)
    icon.paint(glow(22, 9, 3.0, 1.0), FIRE[4:], low=0.05)
    icon.specks(FIRE[3:], 8, area=(12, 0, 32, 20), seed=9)


def hunt_volley(icon):
    icon.background("#2c6460", center=(10, 22))
    prims = []
    for k, angle in enumerate((14.0, 45.0, 76.0)):
        a = np.radians(angle)
        d = unit((np.cos(a), np.sin(a), 0.0))
        prims += arrow(v(-13.0, -13.0, k * 0.3) + d * 9.0, d, length=21.0, s=0.8)
    icon.model(prims, WEAPON | {"accent": "#c84a3a"})
    for k in range(3):
        icon.pixel(3 + k, 29 - k, STEEL[4])


def leap(icon):
    icon.background("#46743a", center=(20, 10))
    icon.paint(crescent(16, 25, 12.0, 3.2, 15, 165, taper=0.8, rise=True), WIND[2:], low=0.05)
    icon.head(4.6, 23.5, -0.3, 1.0, 7.0, WIND)
    icon.paint(ring(26, 29, 5.5, 1.4, 1.0), DUST[2:], low=0.3)
    icon.specks(DUST[3:], 5, area=(18, 25, 31, 31), seed=10)
    for k in range(3):
        icon.pixel(9 + k * 2, 8 + k, WIND[5])


def clerc_mace(icon):
    icon.background("#2c6874", center=(10, 9))
    icon.model(mace(v(-10.0, -10.0, 0), DIAG, s=0.95), WEAPON)
    icon.sparkle(25, 7, 2, HOLY)


def clerc_smite(icon):
    icon.background("#8a6a22", center=(16, 22), reach=26)
    icon.rays((16, 24), count=10, strength=1)
    icon.paint(glow(16, 24, 9.0, 1.0), HOLY[2:], low=0.2)
    down = unit((0.35, -1.0, 0.0))
    icon.model(mace(v(-6.0, 13.0, 0), down, s=0.85), WEAPON)
    for k in range(-4, 5):
        icon.pixel(16 + k, 30, HOLY[4])
    icon.sparkle(16, 24, 3, HOLY)


def clerc_heal(icon):
    icon.background("#2f7a50", center=(16, 16), reach=22)
    icon.rays((16, 16), count=8, strength=1, phase=0.2)
    icon.paint(glow(16, 16, 10.0, 0.9), HOLY[2:], low=0.25)
    for dy in range(-7, 8):
        for dx in range(-7, 8):
            arm = (abs(dx) <= 1 and abs(dy) <= 7) or (abs(dy) <= 1 and abs(dx) <= 7)
            if not arm:
                continue
            border = (abs(dx) == 1 and abs(dy) > 1) or (abs(dy) == 1 and abs(dx) > 1) or abs(dx) == 7 or abs(dy) == 7
            icon.pixel(16 + dx, 16 + dy, HOLY[3] if border else HOLY[5])
    icon.specks([WIND[4], HOLY[5]], 8, area=(2, 2, 30, 30), seed=11)


def clerc_holy(icon):
    icon.background("#5a4a26", center=(6, 6))
    x, y = grid()
    dist = np.hypot(x - 5, y - 5)
    cone_ = beam((5, 5), (31, 31), 1.0) * 0 + np.clip(1.0 - np.abs((x - 5) - (y - 5)) / (1.2 + dist * 0.22), 0, 1)
    icon.paint(cone_ * np.clip(dist / 6.0, 0, 1), HOLY[1:], low=0.15)
    icon.paint(beam((5, 5), (30, 30), 1.7), HOLY[4:], low=0.1)
    icon.rays((5, 5), count=7, strength=1, fade=14.0)
    icon.paint(glow(5, 5, 5.0, 1.0), HOLY[3:], low=0.05)
    icon.sparkle(5, 5, 3, HOLY)
    icon.sparkle(24, 24, 2, HOLY)


def clerc_hammer(icon):
    icon.background("#8a5c22", center=(12, 12))
    icon.paint(crescent(16, 16, 14.0, 2.4, 60, 250, taper=0.5), HOLY[2:], low=0.05)
    icon.model(hammer(v(-9.0, -10.0, 0), DIAG, s=0.85), WEAPON)
    icon.paint(glow(22, 9, 6.0, 1.2), HOLY[3:], low=0.45)
    icon.sparkle(25, 5, 2, HOLY)


def clerc_judgement(icon):
    icon.background("#222c58", center=(16, 8))
    icon.paint(beam((16, -2), (16, 26), 5.0), HOLY[1:], low=0.12)
    icon.paint(beam((16, -2), (16, 26), 2.0), HOLY[4:], low=0.1)
    icon.paint(ring(16, 27, 11.0, 3.0, 1.3), HOLY[2:], low=0.25)
    for k in range(-2, 3):
        icon.pixel(16 + k * 4, 26 - abs(k), HOLY[5])
    icon.sparkle(16, 26, 2, HOLY)


def guard(icon):
    icon.background("#2c6460", center=(10, 8))
    icon.model(shield(v(0, 2.0, 0), s=1.05), WEAPON | {"main": "#2f7d8c", "white": "#f0e6c8"})
    icon.sparkle(8, 7, 2, HOLY)


def boost(icon):
    icon.background("#8a5422", center=(16, 20))
    icon.paint(glow(16, 18, 12.0, 1.0), FIRE[2:], low=0.35)
    for k in range(3):
        top = 6 + k * 7
        for i in range(8):
            for w in range(3):
                tone = FIRE[5] if k == 0 else FIRE[4 - (k == 2)]
                icon.pixel(16 - i, top + i * 0.75 + w, tone)
                icon.pixel(16 + i, top + i * 0.75 + w, tone)
        icon.pixel(16, top - 1, FIRE[5])


ICONS = {
    "lame_slash": lame_slash, "lame_cleave": lame_cleave, "lame_cross": lame_cross, "lame_flame": lame_flame,
    "lame_leap": lame_leap, "lame_whirl": lame_whirl, "roll": roll,
    "arc_bolt": arc_bolt, "arc_nova": arc_nova, "arc_cata": arc_cata, "arc_fire": arc_fire, "arc_ice": arc_ice,
    "arc_storm": arc_storm, "arc_wind": arc_wind, "blink": blink,
    "hunt_shot": hunt_shot, "hunt_pierce": hunt_pierce, "hunt_rain": hunt_rain, "hunt_frost": hunt_frost,
    "hunt_blast": hunt_blast, "hunt_volley": hunt_volley, "leap": leap,
    "clerc_mace": clerc_mace, "clerc_smite": clerc_smite, "clerc_heal": clerc_heal, "clerc_holy": clerc_holy,
    "clerc_hammer": clerc_hammer, "clerc_judgement": clerc_judgement, "guard": guard,
    "boost": boost,
}


def bevel_frame(size: int, name: str):
    """Cadre doré de `size` pixels, intérieur transparent de size - 8 : liseré sombre,
    biseau éclairé en haut à gauche, filet intérieur, rivets aux coins et au milieu des côtés."""
    rgba = np.zeros((size, size, 4), np.uint8)
    dark = (26, 20, 32, 255)
    inner = (42, 32, 48, 255)
    light, gold, shade, deep = (250, 226, 150, 255), (216, 166, 64, 255), (168, 116, 42, 255), (110, 72, 30, 255)
    for y in range(size):
        for x in range(size):
            d = min(x, y, size - 1 - x, size - 1 - y)
            if d == 0:
                color = dark
            elif d in (1, 2):
                bottom_right = (x == size - 1 - d) or (y == size - 1 - d)
                if bottom_right and not (x == d or y == d):
                    color = deep if d == 1 else shade
                else:
                    color = light if d == 1 else gold
            elif d == 3:
                color = inner
            else:
                continue
            rgba[y, x] = color
    for cx, cy in ((0, 0), (size - 1, 0), (0, size - 1), (size - 1, size - 1)):
        rgba[cy, cx] = 0
    for cx, cy in ((2, 2), (size - 3, 2), (2, size - 3), (size - 3, size - 3)):
        rgba[cy, cx] = (255, 246, 200, 255)
    for mid in (size // 2 - 1, size // 2):
        for edge in (1, size - 2):
            rgba[edge, mid] = (255, 240, 180, 255) if edge == 1 else gold
            rgba[mid, edge] = (255, 240, 180, 255) if edge == 1 else gold
    Image.fromarray(rgba, "RGBA").save(OUT.parent / f"{name}.png")


def portrait_background(size: int = 40):
    """Fond de portrait en gris, teinté en jeu par la couleur de la classe : halo
    clair derrière la tête, quatre tons tramés, bord assombri."""
    ramp = np.array([[0.16] * 3, [0.3] * 3, [0.48] * 3, [0.68] * 3, [0.86] * 3], np.float32)
    ys, xs = np.mgrid[0:size, 0:size].astype(np.float32) + 0.5
    d = np.hypot(xs - size * 0.5, ys - size * 0.42) / (size * 0.62)
    value = (1.0 - d) * 4.2 + (noise(7.0, 5, (size, size)) - 0.5) * 0.3
    rim = np.minimum.reduce([xs, ys, size - xs, size - ys])
    value -= np.clip(3.0 - rim, 0.0, 3.0) * 0.4
    dither = (np.tile(BAYER, (size // 4, size // 4)) - 0.5) * 0.4
    tone = np.clip(np.floor(value + 0.5 + dither), 0, 4).astype(int)
    rgb = (ramp[tone] * 255).round().astype(np.uint8)
    Image.fromarray(rgb, "RGB").save(OUT.parent / "portrait_bg.png")


def object_sprite(name, prims, colors, feet=(16.0, 16.0)):
    """Objet seul sur fond transparent (projectiles qui tournoient), même rendu que les icônes."""
    camera = Camera(width=S, height=S, feet_x=feet[0], feet_y=feet[1], elevation=0.0)
    frame = render(Scene(prims, MATERIALS), 0.0, camera)
    rgba = colorize(frame, build_palette(colors))
    out = ROOT / "assets" / "fx"
    out.mkdir(parents=True, exist_ok=True)
    Image.fromarray(rgba.astype(np.uint8), "RGBA").save(out / f"{name}.png")


def sheet(names, scale=6):
    cols = min(len(names), 6)
    rows = (len(names) + cols - 1) // cols
    pad = 4
    board = Image.new("RGB", (cols * (S * scale + pad) + pad, rows * (S * scale + pad) + pad), (24, 22, 30))
    for i, name in enumerate(names):
        image = Image.open(OUT / f"{name}.png").resize((S * scale, S * scale), Image.NEAREST)
        board.paste(image, (pad + (i % cols) * (S * scale + pad), pad + (i // cols) * (S * scale + pad)))
    return board


def main():
    wanted = sys.argv[1:] or list(ICONS)
    bevel_frame(40, "slot_frame")
    object_sprite("holy_hammer", hammer(v(-9.0, -10.0, 0), DIAG, s=0.85), WEAPON | {"metal": "#e8dcc0", "gold": "#f0c050"})
    bevel_frame(48, "portrait_frame")
    portrait_background()
    for name in wanted:
        icon = Icon(sum(map(ord, name)))
        ICONS[name](icon)
        icon.save(name)
    if len(wanted) == len(ICONS):
        # Planche de contrôle de toute la famille, seulement quand tout est refait.
        sheet_dir = ROOT / "docs" / "art"
        sheet_dir.mkdir(parents=True, exist_ok=True)
        sheet(wanted).save(sheet_dir / "icon_sheet.png")
    manifest = {name: {"size": [S, S], "source": "procédural : tools/spritegen/icongen.py", "license": "projet"} for name in ICONS}
    (OUT / "icons.json").write_text(json.dumps(manifest, ensure_ascii=False, indent="\t") + "\n")
    print("icônes :", ", ".join(wanted))


if __name__ == "__main__":
    main()
