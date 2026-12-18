# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pillow"]
# ///
"""Touffes de feuillage peintes au pixel, pour les arbres en volume.

Comme dans Octopath Traveler, un arbre n'est pas une image plate : c'est un
volume fait de centaines de petites touffes (rameaux d'aiguilles, grappes de
feuilles). Chaque touffe porte son propre modelé (pointes claires en haut,
dessous sombre, liseré foncé) ; le moteur ajoute la lumière du volume entier.

Sortie : assets/sprites/foliage/leaves.png (atlas de cases de 32 × 32 pixels,
à 64 pixels par mètre) et leaves.json (case de chaque espèce).

Usage : uv run tools/spritegen/foliagegen.py
"""

import json
from pathlib import Path

import numpy as np
from PIL import Image

from color import hex_to_rgb, ramp

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "sprites" / "foliage"
CELL = 32
COLS = 8


def tones(base: str, contrast: float = 1.0) -> np.ndarray:
    return np.array([hex_to_rgb(c) for c in ramp(base, contrast)], np.float32)


class Tuft:
    """Une case : indices de ton (-1 = vide), dessinés puis colorés d'une rampe."""

    def __init__(self):
        self.tone = np.full((CELL, CELL), -1, int)

    def put(self, x, y, t):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < CELL and 0 <= y < CELL:
            self.tone[y, x] = t

    def outline(self, t=0):
        """Liseré sombre sous et autour de la touffe : sa silhouette se lit sur tout fond."""
        filled = self.tone >= 0
        edge = np.zeros_like(filled)
        for dx, dy in ((0, 1), (1, 0), (-1, 0), (0, 1), (1, 1), (-1, 1)):
            edge |= np.roll(np.roll(filled, dy, 0), dx, 1)
        edge &= ~filled
        # Seulement en bas et sur les côtés : le haut reste ouvert à la lumière.
        below = np.roll(filled, 1, 0) | np.roll(np.roll(filled, 1, 0), 1, 1) | np.roll(np.roll(filled, 1, 0), -1, 1)
        self.tone[edge & below] = t

    def rgba(self, pal):
        out = np.zeros((CELL, CELL, 4), np.float32)
        mask = self.tone >= 0
        out[mask, :3] = pal[np.clip(self.tone[mask], 0, len(pal) - 1)]
        out[mask, 3] = 1.0
        return out


def pine_sprig(rng, pal_size=6):
    """Rameau de sapin vu de face : une nervure qui retombe, des aiguilles de part et d'autre."""
    t = Tuft()
    cx, cy = CELL / 2, CELL / 2 - 3
    width = rng.uniform(11, 14)
    droop = rng.uniform(3.0, 5.5)
    for side in (-1, 1):
        for k in range(int(width)):
            u = k / width
            x = cx + side * k
            y = cy + droop * u * u
            # Aiguilles : vers le haut-dehors (claires) et vers le bas (sombres).
            for n in range(1, int(4 - u * 2) + 1):
                t.put(x + side * n * 0.6, y - n, 4 if n == 1 else (5 if rng.random() < 0.35 else 4))
            for n in range(1, int(5 - u * 2) + 1):
                t.put(x + side * n * 0.7, y + n, 2 if n < 3 else 1)
            t.put(x, y, 3)
    # Bouquet central plus dense, pointe éclairée.
    for _ in range(26):
        x = cx + rng.normal(0, 3.2)
        y = cy + rng.normal(1.5, 2.2)
        t.put(x, y, 3 if y < cy + 1 else 2)
    for _ in range(9):
        x = cx + rng.normal(0, 4.5)
        y = cy + rng.uniform(-4, -1)
        t.put(x, y, 5)
    t.outline(0)
    return t


def leaf(t, x, y, angle, size, light):
    """Une feuille : petit ovale pointu orienté, reflet sur le bord haut."""
    ca, sa = np.cos(angle), np.sin(angle)
    for i in range(-size, size + 1):
        half = int(round((1 - (i / (size + 0.5)) ** 2) * size * 0.55))
        for j in range(-half, half + 1):
            px = x + i * ca - j * sa
            py = y + i * sa + j * ca
            tone = 3 + light
            if j < 0:
                tone += 1
            if j == half:
                tone -= 1
            t.put(px, py, int(np.clip(tone, 1, 5)))
    t.put(x - ca * size * 0.3 - sa, y - sa * size * 0.3 - ca, int(np.clip(4 + light, 1, 5)))


def leaf_cluster(rng, big=False):
    """Grappe de feuilles en dôme : celles du haut au soleil, celles du bas dans l'ombre."""
    t = Tuft()
    cx, cy = CELL / 2, CELL / 2 + 1
    count = int(rng.integers(26, 34)) if not big else int(rng.integers(16, 21))
    leaves = []
    for _ in range(count):
        a = rng.uniform(0, 2 * np.pi)
        r = np.sqrt(rng.uniform(0, 1)) * (11 if not big else 11.5)
        x = cx + np.cos(a) * r * 1.1
        y = cy + np.sin(a) * r * 0.75 - (1 - r / 11) * 2.5
        leaves.append((y, x, rng.uniform(0, np.pi), int(rng.integers(2, 4) if not big else rng.integers(3, 5))))
    leaves.sort()
    for y, x, angle, size in leaves:
        light = 1 if y < cy - 4 else (0 if y < cy + 2 else -1)
        if rng.random() < 0.15:
            light -= 1
        leaf(t, x, y, angle, size, light)
    t.outline(0)
    return t


def needle_tip(rng):
    """Cime de sapin : pointe étroite, aiguilles en chevrons."""
    t = Tuft()
    cx = CELL / 2
    for y in range(4, CELL - 4):
        u = (y - 4) / (CELL - 8)
        half = 1 + u * 8
        for x in range(int(cx - half), int(cx + half) + 1):
            d = abs(x - cx) / max(half, 1)
            chevron = (y + int(abs(x - cx) * 0.8)) % 4
            tone = 4 if chevron == 0 else (3 if d < 0.6 else 2)
            if y > CELL - 9 and chevron != 0:
                tone = 2 if d < 0.5 else 1
            if rng.random() < 0.12:
                tone = 5 if tone >= 3 else tone
            t.put(x, y, tone)
    t.outline(0)
    return t


SPECIES = {
    # nom : (fabrique, rampe de base, rampe des reflets, contraste)
    "pine": (pine_sprig, "#3f6b4d", "#a8c26a", 1.15),
    "pine_tip": (needle_tip, "#3f6b4d", "#a8c26a", 1.15),
    "oak": (leaf_cluster, "#5a8a3c", "#c3cf63", 1.1),
    "oak_autumn": (leaf_cluster, "#b5732e", "#e6c25a", 1.1),
    "birch": (leaf_cluster, "#7a9a3e", "#dad76e", 1.05),
    "bush": (lambda rng: leaf_cluster(rng, big=True), "#4f7d38", "#b9c95e", 1.1),
    "bush_rust": (lambda rng: leaf_cluster(rng, big=True), "#9a5a2c", "#d9a650", 1.1),
}
VARIANTS = 6


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    rows = len(SPECIES) * VARIANTS // COLS + 1
    atlas = np.zeros((rows * CELL, COLS * CELL, 4), np.float32)
    index = {}
    k = 0
    for name, (make, base, tip, contrast) in SPECIES.items():
        pal = tones(base, contrast)
        light = tones(tip, contrast)
        # Les deux tons les plus clairs glissent vers la rampe des reflets (jaune-vert).
        pal[4] = pal[4] * 0.5 + light[3] * 0.5
        pal[5] = light[4]
        rng = np.random.default_rng(sum(ord(c) * (i + 1) for i, c in enumerate(name)))
        index[name] = []
        for _ in range(VARIANTS):
            cell = make(rng).rgba(pal)
            x, y = (k % COLS) * CELL, (k // COLS) * CELL
            atlas[y:y + CELL, x:x + CELL] = cell
            index[name].append([x, y])
            k += 1
    Image.fromarray((atlas * 255).round().astype(np.uint8), "RGBA").save(OUT / "leaves.png")
    (OUT / "leaves.json").write_text(json.dumps({"cell": CELL, "per_meter": 64, "species": index}, indent=1))
    print("touffes :", {n: len(v) for n, v in index.items()})


if __name__ == "__main__":
    main()
