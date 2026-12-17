# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pillow"]
# ///
"""Arbres et objets du décor, rendus par le même moteur que les personnages.

Une seule vue (de face), déjà en couleurs : le décor ne change pas de palette.
Le jeu peut retourner une image pour varier. Sortie : assets/sprites/props/.
"""

import json
import math
import os
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image

from palette import build_palette
from render import MATERIALS, Camera, colorize, render
from sdf import Scene, box, capsule, cone, ellipsoid, rot_x, rot_y, rot_z, sphere

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "sprites" / "props"
LEAVES = {MATERIALS["main"], MATERIALS["second"]}


def v(*xyz):
    return np.array(xyz, np.float32)


def clump(center, radius, count, seed, material="main", group="clump"):
    """Touffe de feuillage : une boule centrale et des boules plus petites en surface."""
    rng = np.random.default_rng(seed)
    prims = [sphere(center, radius * 0.72, material, group=group, blend=radius * 0.25)]
    for _ in range(count):
        d = rng.normal(size=3)
        d[1] = abs(d[1]) * 0.8 + 0.2
        d /= np.linalg.norm(d)
        r = radius * rng.uniform(0.38, 0.52)
        prims.append(sphere(center + d * radius * 0.62, r, material, group=group, blend=radius * 0.25))
    return prims


def oak(seed: int, scale: float = 1.0):
    rng = np.random.default_rng(seed)
    s = scale
    prims = [cone(v(0, 0, 0), v(0, 52 * s, 0), 6.5 * s, 4 * s, "wood", group="trunk", blend=3)]
    for side in (-1, 1):
        prims.append(capsule(v(0, 3, 0), v(side * 9 * s, 0, rng.uniform(-3, 3)), 2.6 * s, "wood", rb=1.6, group="trunk", blend=3))
        prims.append(capsule(v(0, 40 * s, 0), v(side * 18 * s, 62 * s, rng.uniform(-6, 2)), 2.6 * s, "wood", rb=1.8, group="trunk", blend=2))
    layout = [(0, 90, -4, 30), (-25, 74, 2, 22), (25, 76, -4, 22), (-11, 108, -6, 22), (14, 104, 4, 20), (2, 70, 16, 19)]
    for i, (x, y, z, r) in enumerate(layout):
        jitter = rng.uniform(-3, 3, 3)
        prims += clump(v(x, y, z) * s + jitter, r * s, 7, seed * 10 + i, group=f"crown{i}")
    return prims


def pine(seed: int, scale: float = 1.0):
    rng = np.random.default_rng(seed)
    s = scale
    prims = [cone(v(0, 0, 0), v(0, 40 * s, 0), 5 * s, 3 * s, "wood", group="trunk")]
    for i in range(5):
        base = (20 + i * 23) * s
        radius = (36 - i * 6.5) * s
        tilt = rot_z(rng.uniform(-4, 4)) @ rot_x(rng.uniform(-4, 4))
        prims.append(cone(v(0, base, 0), v(0, base + 42 * s, 0) + tilt @ v(0, 1, 0), radius, 2.0, "main", squash=(1.0, 0.92), round=1.5, group=f"layer{i}"))
        for k in range(7):
            a = k / 7 * math.tau + rng.uniform(0, 0.6)
            tip = v(math.cos(a) * radius * 0.95, base + 2, math.sin(a) * radius * 0.95)
            prims.append(sphere(tip, 5.5 * s, "main", group=f"layer{i}", blend=4))
    return prims


def bush(seed: int, flowers: bool):
    rng = np.random.default_rng(seed)
    prims = []
    for i, (x, y, z, r) in enumerate([(0, 13, -2, 13), (-11, 9, 3, 10), (11, 9, 1, 10)]):
        prims += clump(v(x, y, z), r, 6, seed * 7 + i, group=f"b{i}")
    if flowers:
        for _ in range(11):
            a = rng.uniform(-1.2, 1.2)
            h = rng.uniform(6, 22)
            prims.append(sphere(v(math.sin(a) * 15, h, math.cos(a) * 12 + 2), 1.6, "accent", group="flowers"))
    return prims


def rock(seed: int, size: float):
    rng = np.random.default_rng(seed)
    prims = []
    top = 0.0
    for i in range(4):
        c = v(rng.uniform(-6, 6) * size, rng.uniform(4, 9) * size, rng.uniform(-4, 4) * size)
        radii = v(rng.uniform(8, 12), rng.uniform(6, 9), rng.uniform(7, 10)) * size
        top = max(top, c[1] + radii[1] * 0.8)
        prims.append(ellipsoid(c, radii, "second", rot=rot_y(rng.uniform(0, 90)), group="rock", blend=2))
    prims.append(ellipsoid(v(-2, top, 0), v(8, 2.5, 6) * size, "main", group="rock", blend=1))
    return prims


def stump():
    return [cone(v(0, 0, 0), v(0, 12, 0), 10, 8.5, "wood", group="s", blend=2),
            cone(v(0, 12, 0), v(0, 13, 0), 8, 8, "leather", group="top"),
            capsule(v(0, 2, 0), v(-14, 0, 4), 3, "wood", rb=1.5, group="s", blend=3),
            capsule(v(0, 2, 0), v(12, 0, -3), 3, "wood", rb=1.5, group="s", blend=3)]


def barrel():
    prims = [cone(v(0, 0, 0), v(0, 10, 0), 9, 10.5, "wood", group="b", blend=3),
             cone(v(0, 10, 0), v(0, 20, 0), 10.5, 9, "wood", group="b", blend=3)]
    for y in (3, 17):
        prims.append(cone(v(0, y - 1.2, 0), v(0, y + 1.2, 0), 10.2 if y == 3 else 9.9, 10.2 if y == 3 else 9.9, "metal", group=f"band{y}"))
    prims.append(cone(v(0, 20, 0), v(0, 20.6, 0), 8.2, 8.2, "leather", group="lid"))
    return prims


def crate():
    prims = [box(v(0, 9, 0), v(9, 9, 9), "wood", round=0.5, group="c")]
    for sx in (-1, 1):
        for sz in (-1, 1):
            prims.append(box(v(sx * 8.4, 9, sz * 8.4), v(1.5, 9.3, 1.5), "leather", group=f"e{sx}{sz}"))
    prims.append(box(v(0, 9, 9.2), v(1.4, 11.5, 0.6), "leather", rot=rot_z(45), group="x1"))
    return prims


def lamp():
    return [cone(v(0, 0, 0), v(0, 4, 0), 4, 2.5, "dark", group="p"),
            capsule(v(0, 4, 0), v(0, 66, 0), 1.6, "dark", group="p", blend=1),
            capsule(v(0, 62, 0), v(7, 64, 0), 1.2, "dark", group="arm"),
            box(v(9, 56, 0), v(3.5, 5, 3.5), "gem", round=0.6, group="lantern"),
            cone(v(9, 61, 0), v(9, 65, 0), 5, 1, "dark", group="cap")]


def sign():
    return [capsule(v(0, 0, 0), v(0, 34, 0), 1.8, "wood", group="post"),
            box(v(5, 27, 2), v(12, 4.5, 1.2), "wood", rot=rot_z(-4), round=0.4, group="board"),
            box(v(-4, 18, 2), v(10, 4, 1.2), "wood", rot=rot_z(5) @ rot_y(10), round=0.4, group="board2")]


def fence():
    prims = []
    for x in (-15, 15):
        prims.append(box(v(x, 11, 0), v(1.8, 11, 1.8), "wood", round=0.4, group=f"post{x}"))
    for y in (8, 17):
        prims.append(box(v(0, y, 0.8), v(17, 1.4, 1.0), "wood", rot=rot_z(1.5 if y == 8 else -1), group=f"rail{y}"))
    return prims


def sacks():
    prims = []
    for i, (x, z, r) in enumerate([(-6, 0, 7), (6, -2, 7), (0, 6, 6)]):
        prims.append(ellipsoid(v(x, r * 0.9, z), v(r, r * 0.95, r * 0.85), "white", group=f"s{i}"))
        prims.append(ellipsoid(v(x, r * 1.8, z), v(2.6, 2.2, 2.4), "white", group=f"s{i}", blend=2))
        prims.append(cone(v(x, r * 1.75, z), v(x, r * 1.75 + 1, z), 2.4, 2.4, "leather", group=f"tie{i}"))
    return prims


def logs():
    prims = []
    for i, (x, y) in enumerate([(-7, 4.5), (0, 4.5), (7, 4.5), (-3.5, 11.5), (3.5, 11.5), (0, 18)]):
        prims.append(capsule(v(x, y, -12), v(x, y, 12), 3.8, "wood", group=f"l{i}"))
        prims.append(ellipsoid(v(x, y, 14.6), v(3.2, 3.2, 0.6), "leather", group=f"cut{i}"))
    return prims


def reeds(seed: int):
    rng = np.random.default_rng(seed)
    prims = []
    for i in range(11):
        base = v(rng.uniform(-9, 9), 0, rng.uniform(-4, 4))
        top = base + v(rng.uniform(-4, 4), rng.uniform(18, 30), 0)
        prims.append(capsule(base, top, 1.1, "main", rb=0.4, group=f"r{i}"))
        if i % 3 == 0:
            prims.append(capsule(top - v(0, 6, 0), top - v(0, 1, 0), 1.6, "leather", group=f"r{i}", blend=0.5))
    return prims


def mushrooms(seed: int):
    rng = np.random.default_rng(seed)
    prims = []
    for i in range(4):
        x, z = rng.uniform(-8, 8), rng.uniform(-4, 4)
        h = rng.uniform(4, 9)
        r = rng.uniform(3, 5.5)
        prims.append(capsule(v(x, 0, z), v(x, h, z), r * 0.32, "white", group=f"m{i}"))
        prims.append(ellipsoid(v(x, h + 0.5, z), v(r, r * 0.6, r), "accent", group=f"m{i}c", clips=[(v(0, -1, 0), -(h - 0.4))]))
    return prims


def tuft(seed: int, flowers: bool):
    rng = np.random.default_rng(seed)
    prims = []
    for i in range(9):
        base = v(rng.uniform(-6, 6), 0, rng.uniform(-3, 3))
        top = base + v(rng.uniform(-5, 5), rng.uniform(7, 12), rng.uniform(-1, 1))
        prims.append(capsule(base, top, 1.3, "main", rb=0.3, group=f"t{i}"))
    if flowers:
        for i in range(4):
            prims.append(sphere(v(rng.uniform(-7, 7), rng.uniform(7, 11), rng.uniform(-1, 3)), 1.7, "accent", group=f"f{i}"))
    return prims


def well():
    prims = [cone(v(0, 0, 0), v(0, 14, 0), 17, 16, "second", group="ring", round=1),
             cone(v(0, 14, 0), v(0, 16, 0), 17, 17, "second", group="lip"),
             cone(v(0, 12, 0), v(0, 17, 0), 12.5, 12.5, "dark", group="hole")]
    for x in (-15, 15):
        prims.append(box(v(x, 30, 0), v(1.8, 16, 1.8), "wood", group=f"post{x}"))
    prims.append(capsule(v(-15, 38, 0), v(15, 38, 0), 1.6, "wood", group="axle"))
    prims.append(box(v(0, 48, 0), v(21, 1.6, 11), "cape", rot=rot_z(22) @ rot_x(0), group="roofl", clips=[(v(1, 0, 0), 0.5)]))
    prims.append(box(v(0, 48, 0), v(21, 1.6, 11), "cape", rot=rot_z(-22), group="roofr", clips=[(v(-1, 0, 0), 0.5)]))
    prims.append(cone(v(-4, 26, 0), v(-4, 32, 0), 3.2, 3.8, "wood", group="bucket"))
    return prims


def stall():
    prims = []
    for x in (-24, 24):
        for z in (-8, 8):
            prims.append(box(v(x, 22, z), v(1.6, 22, 1.6), "wood", group=f"p{x}{z}"))
    prims.append(box(v(0, 14, 6), v(25, 2, 6), "wood", round=0.5, group="table"))
    prims.append(box(v(0, 7, 10), v(24, 6, 0.8), "wood", group="front"))
    for i in range(6):
        prims.append(box(v(-20 + i * 8, 46, 0), v(4, 1.5, 14), "cape" if i % 2 == 0 else "white", rot=rot_x(-14), group=f"awning{i}"))
    for i, x in enumerate((-16, -6, 5, 15)):
        prims.append(sphere(v(x, 18.5, 6 + (i % 2) * 2), 3.2, "accent" if i % 2 else "gold", group=f"goods{i}"))
    return prims


def hay():
    return [capsule(v(-9, 8, 0), v(9, 8, 0), 8.5, "gold", group="h"),
            ellipsoid(v(-18, 8, 0), v(1.6, 8, 8), "gold", group="h", blend=2),
            ellipsoid(v(18, 8, 0), v(1.6, 8, 8), "gold", group="h", blend=2),
            box(v(-4, 8, 0), v(0.8, 9.2, 9.2), "leather", group="band1"),
            box(v(5, 8, 0), v(0.8, 9.2, 9.2), "leather", group="band2")]


def bench():
    prims = [box(v(0, 9, 0), v(16, 1.3, 4.5), "wood", round=0.4, group="seat"),
             box(v(0, 16, -4.2), v(16, 3, 1), "wood", round=0.4, group="back")]
    for x in (-13, 13):
        prims.append(box(v(x, 4.5, 0), v(1.3, 4.5, 3.8), "dark", group=f"leg{x}"))
    return prims


def anvil():
    return [box(v(0, 5, 0), v(6, 5, 5), "wood", group="block"),
            box(v(0, 12, 0), v(3, 2, 2.6), "metal", group="waist"),
            box(v(0, 15.5, 0), v(8, 1.8, 3.6), "metal", round=0.4, group="top"),
            cone(v(8, 15.5, 0), v(13, 15.5, 0), 2.2, 0.4, "metal", group="horn")]


def table():
    prims = [box(v(0, 17, 0), v(20, 1.4, 12), "wood", round=0.5, group="top")]
    for x in (-17, 17):
        for z in (-9, 9):
            prims.append(box(v(x, 8, z), v(1.4, 8, 1.4), "wood", group=f"leg{x}{z}"))
    prims.append(cone(v(-6, 18.4, 2), v(-6, 22, 2), 3, 3.4, "metal", group="mug"))
    prims.append(ellipsoid(v(7, 19.5, -1), v(5, 1.6, 4), "white", group="plate"))
    prims.append(ellipsoid(v(7, 21, -1), v(3, 1.8, 2.4), "leather", group="bread"))
    return prims


def bed():
    return [box(v(0, 6, 0), v(13, 6, 22), "wood", round=0.6, group="frame"),
            box(v(0, 13, 2), v(12, 2.5, 19), "white", round=1.5, group="sheet"),
            box(v(0, 14, 9), v(12.2, 2.4, 12), "cape", round=1.4, group="blanket"),
            ellipsoid(v(0, 16, -16), v(8, 2.6, 4), "white", group="pillow"),
            box(v(0, 16, -22), v(13.5, 10, 1.5), "wood", round=0.5, group="head")]


def shelf():
    prims = [box(v(0, 30, 0), v(18, 30, 6), "wood", round=0.3, group="body")]
    colors = ["cape", "main", "gold", "white", "accent"]
    for row, y in enumerate((14, 30, 46)):
        prims.append(box(v(0, y - 7, 3), v(16, 0.8, 4), "leather", group=f"board{row}"))
        for k in range(5):
            prims.append(box(v(-13 + k * 6.4, y, 3.2), v(2.4, 5.5 - (k % 2) * 1.5, 3.4), colors[(k + row) % 5], group=f"item{row}{k}"))
    return prims


def counter():
    prims = [box(v(0, 12, 0), v(30, 12, 7), "wood", round=0.4, group="body"),
             box(v(0, 24.5, 0), v(31, 1.2, 8), "leather", round=0.3, group="top")]
    for x in (-20, -8, 10):
        prims.append(cone(v(x, 25.5, 0), v(x, 30, 0), 2.8, 3.2, "metal", group=f"mug{x}"))
    prims.append(capsule(v(22, 29, -2), v(22, 29, 4), 4.5, "wood", group="keg"))
    return prims


def hearth():
    return [box(v(0, 20, 0), v(22, 20, 7), "second", round=0.6, group="stone"),
            box(v(0, 12, 6), v(12, 9, 2.5), "dark", group="mouth"),
            box(v(0, 22, 7.5), v(24, 1.6, 2), "wood", group="mantel"),
            sphere(v(-3, 6, 6), 3.4, "gem", group="fire1"),
            sphere(v(3, 5, 7), 2.6, "gem", group="fire2"),
            capsule(v(-7, 3, 7), v(7, 3, 7), 1.8, "wood", group="log")]


GREY = {"second": "#8c877c", "main": "#6c8f3f"}
PROPS = {
    # nom : (formes, (largeur, hauteur, pied x, pied y), couleurs, balancement)
    "oak_a": (lambda: oak(1), (128, 160, 64, 152), {"main": "#5d8a3a", "wood": "#6b4a32"}, 1.0),
    "oak_b": (lambda: oak(2, 0.85), (112, 140, 56, 132), {"main": "#6a933c", "wood": "#6b4a32"}, 1.0),
    "oak_c": (lambda: oak(3, 1.15), (144, 184, 72, 176), {"main": "#4f7f3c", "wood": "#5e4230"}, 1.0),
    "pine_a": (lambda: pine(4), (96, 176, 48, 168), {"main": "#2f6650", "wood": "#5e4230"}, 0.6),
    "pine_b": (lambda: pine(5, 0.8), (80, 148, 40, 140), {"main": "#3a6e52", "wood": "#5e4230"}, 0.6),
    "bush_a": (lambda: bush(6, False), (64, 48, 32, 42), {"main": "#4f8240"}, 0.5),
    "bush_b": (lambda: bush(7, True), (64, 48, 32, 42), {"main": "#5b8a40", "accent": "#f0d7e8"}, 0.5),
    "rock_a": (lambda: rock(8, 1.0), (64, 48, 32, 42), GREY, 0.0),
    "rock_b": (lambda: rock(9, 1.6), (80, 64, 40, 58), GREY, 0.0),
    "stump": (stump, (48, 32, 24, 26), {"wood": "#6b4a32", "leather": "#c9a273"}, 0.0),
    "barrel": (barrel, (32, 40, 16, 34), {"wood": "#8a6040", "metal": "#5b5f6a", "leather": "#a07850"}, 0.0),
    "crate": (crate, (40, 40, 20, 34), {"wood": "#a07a4e", "leather": "#6e4e30"}, 0.0),
    "lamp": (lamp, (32, 80, 12, 74), {"dark": "#3b3648", "gem": "#ffd27a"}, 0.0),
    "sign": (sign, (48, 48, 20, 44), {"wood": "#8a6644"}, 0.0),
    "fence": (fence, (48, 32, 24, 28), {"wood": "#8a6644"}, 0.0),
    "sacks": (sacks, (40, 32, 20, 28), {"white": "#d8c8a0", "leather": "#7c5335"}, 0.0),
    "logs": (logs, (40, 40, 20, 30), {"wood": "#6b4a32", "leather": "#d0a878"}, 0.0),
    "reeds": (lambda: reeds(10), (40, 40, 20, 36), {"main": "#6e8f45", "leather": "#6a4a32"}, 1.4),
    "mushrooms": (lambda: mushrooms(11), (32, 24, 16, 20), {"accent": "#c0443a", "white": "#efe6d2"}, 0.0),
    "tuft": (lambda: tuft(12, False), (24, 20, 12, 17), {"main": "#5f8d3e"}, 1.6),
    "tuft_flowers": (lambda: tuft(13, True), (24, 20, 12, 17), {"main": "#6b9442", "accent": "#f2d25e"}, 1.6),
    "well": (well, (56, 72, 28, 64), {"second": "#9a9184", "wood": "#7a5838", "cape": "#a8503a", "dark": "#1f2630"}, 0.0),
    "stall": (stall, (80, 80, 40, 70), {"wood": "#8a6644", "cape": "#b04a3a", "white": "#ece2c8", "gold": "#e0b040", "accent": "#7fb04a"}, 0.0),
    "bench": (bench, (48, 32, 24, 26), {"wood": "#8a6644", "dark": "#3b3648"}, 0.0),
    "anvil": (anvil, (40, 32, 16, 26), {"wood": "#6b4a32", "metal": "#5b5f6a"}, 0.0),
    "table": (table, (64, 48, 32, 40), {"wood": "#8a6040", "metal": "#98a4b5", "white": "#ece6d6", "leather": "#c88a4a"}, 0.0),
    "bed": (bed, (48, 64, 24, 50), {"wood": "#7a5838", "white": "#ece6d6", "cape": "#8c3b3b"}, 0.0),
    "shelf": (shelf, (48, 80, 24, 72), {"wood": "#6e4e30", "leather": "#5a3d26", "cape": "#a03a36", "main": "#3e5f98", "accent": "#5f8a3e"}, 0.0),
    "counter": (counter, (80, 48, 40, 38), {"wood": "#7a5838", "leather": "#9a7450", "metal": "#98a4b5"}, 0.0),
    "hearth": (hearth, (64, 64, 32, 52), {"second": "#8f877a", "dark": "#1a1416", "wood": "#5e4230", "gem": "#ffb050"}, 0.0),
    "hay": (hay, (56, 32, 28, 26), {"gold": "#d4b25a", "leather": "#8a6040"}, 0.0),
}


# Rayon d'encombrement au sol, en mètres (0 : on marche à travers).
FOOTPRINT = {
    "oak_a": 0.45, "oak_b": 0.4, "oak_c": 0.5, "pine_a": 0.4, "pine_b": 0.35, "bush_a": 0.6, "bush_b": 0.6,
    "rock_a": 0.55, "rock_b": 0.9, "stump": 0.4, "barrel": 0.35, "crate": 0.4, "lamp": 0.15, "sign": 0.2,
    "fence": 0.8, "sacks": 0.55, "logs": 0.6, "well": 0.75, "stall": 1.3, "hay": 0.8, "bench": 0.6, "anvil": 0.35,
    "table": 0.8, "bed": 0.7, "shelf": 0.6, "counter": 1.1, "hearth": 0.9,
}


def foliage(frame, seed: int):
    """Grain de feuillage : petits traits sombres et éclats clairs, comme posés à la main."""
    rng = np.random.default_rng(seed)
    leaf = np.isin(frame.material, list(LEAVES)) & (frame.tone >= 2)
    noise = rng.random(frame.tone.shape)
    dark = leaf & (noise < 0.10)
    frame.tone[dark] -= 1
    shifted = np.zeros_like(dark)
    shifted[:, 1:] = dark[:, :-1]
    frame.tone[shifted & leaf] = np.maximum(frame.tone[shifted & leaf] - 1, 1)
    bright = leaf & (frame.tone >= 3) & (noise > 0.93)
    frame.tone[bright] = np.minimum(frame.tone[bright] + 1, 4)


def render_prop(name):
    build, (w, h, fx, fy), colors, sway = PROPS[name]
    camera = Camera(width=w, height=h, feet_x=fx, feet_y=fy)
    frame = render(Scene(build(), MATERIALS), 0.0, camera)
    foliage(frame, hash(name) % 1000)
    rgba = colorize(frame, build_palette(colors))
    Image.fromarray(rgba, "RGBA").save(OUT / f"{name}.png", optimize=True)
    return name, {"size": [w, h], "origin": [fx, fy], "sway": sway, "footprint": FOOTPRINT.get(name, 0.0)}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    with Pool(max(1, (os.cpu_count() or 2) - 1)) as pool:
        results = dict(pool.map(render_prop, PROPS))
    (OUT / "props.json").write_text(json.dumps(results, indent="\t"))
    print("objets :", len(results))


if __name__ == "__main__":
    main()
