# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pillow"]
# ///
"""Génère les planches de sprites indexées et les palettes du jeu.

  uv run tools/spritegen/build.py            tout
  uv run tools/spritegen/build.py heroes     une seule famille (heroes, npcs, creatures)
  uv run tools/spritegen/build.py --quick    une coiffure et un corps par job, pour itérer

Sorties :
  assets/sprites/<famille>/<nom>.png   planche indexée (rouge = matériau * 16 + ton)
  assets/sprites/<famille>/<nom>.json  disposition : taille d'image, origine, animations
  content/palettes.json                rampes de couleurs par personnage et options du créateur
"""

import json
import os
import sys
import time
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image

import anims
import creatures
import humanoid
import npcs
from color import ramp
from palette import CONTRAST, DEFAULT, JOB_COLORS
from render import MATERIALS, Camera, encode_indexed, render
from sdf import Scene

ROOT = Path(__file__).resolve().parents[2]
SPRITES = ROOT / "assets" / "sprites"
DIRECTIONS = 8

HAIR_COLORS = [
    ("Châtain", "#6e4130"), ("Noir bleuté", "#2d3048"), ("Blond doré", "#d6ab55"),
    ("Argent", "#c3c7d6"), ("Roux", "#a8462c"), ("Prune", "#6a3458"),
]
SKIN_TONES = [("Clair", "#f0c6a3"), ("Pêche", "#eab38b"), ("Hâlé", "#c48a5c"), ("Brun", "#8d583a")]
EYE_COLORS = [("Bleu", "#3d63a8"), ("Vert", "#3f8a4e"), ("Ambre", "#b8782a"), ("Violet", "#7a4bb0"), ("Gris", "#6b7686")]
OUTFIT_COLORS = [
    ("Bleu roi", "#3e5f98"), ("Pourpre", "#5b3f86"), ("Forêt", "#4f7a3c"),
    ("Sarcelle", "#2f7d8c"), ("Carmin", "#9c3434"), ("Ardoise", "#4a5160"),
]
HAIR_STYLES = ["Courts", "Mèche", "Queue", "Longs"]


def full_ramps(colors: dict) -> dict:
    merged = dict(DEFAULT)
    merged.update(colors)
    return {name: ramp(hex_color, CONTRAST.get(name, 1.0)) for name, hex_color in merged.items()}


def render_sheet(task):
    family, name, frames_for, anim_list, camera = task
    cam = camera or Camera()
    layout = {"frame": [cam.width, cam.height], "origin": [cam.feet_x, cam.feet_y], "directions": DIRECTIONS, "anims": {}}
    width = max(anims.ANIMS[a][0] if a in anims.ANIMS else creatures.ANIMS[a][0] for a in anim_list) * cam.width
    rows = []
    for anim in anim_list:
        spec = anims.ANIMS.get(anim) or creatures.ANIMS[anim]
        count, fps, loop = spec
        layout["anims"][anim] = {"row": len(rows), "frames": count, "fps": fps, "loop": loop}
        for d in range(DIRECTIONS):
            row = np.zeros((cam.height, width, 4), np.uint8)
            for i in range(count):
                prims, eyes = frames_for(anim, i)
                frame = render(Scene(prims, MATERIALS), d * 45.0, cam, eyes=eyes)
                row[:, i * cam.width:(i + 1) * cam.width] = encode_indexed(frame)
            rows.append(row)
    out_dir = SPRITES / family
    out_dir.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.concatenate(rows, axis=0), "RGBA").save(out_dir / f"{name}.png", optimize=True)
    (out_dir / f"{name}.json").write_text(json.dumps(layout, indent="\t"))
    return f"{family}/{name}"


class HeroFrames:
    def __init__(self, job, build_id, style):
        self.job, self.build_id, self.style = job, build_id, style

    def __call__(self, anim, i):
        return humanoid.build(self.job, self.build_id, self.style, anims.pose_for(anim, i, humanoid.WEAPONS[self.job]))


def hero_tasks(quick: bool):
    tasks = []
    for job in humanoid.OUTFITS:
        for build_id in ("a",) if quick else ("a", "b"):
            for style in (0,) if quick else range(len(HAIR_STYLES)):
                tasks.append(("heroes", f"{job}_{build_id}_{style}", HeroFrames(job, build_id, style), anims.JOB_ANIMS[job], None))
    return tasks


def npc_tasks():
    return [("npcs", name, npcs.NpcFrames(name), npcs.ANIM_LIST, None) for name in npcs.NPCS]


def creature_tasks():
    return [("creatures", name, creatures.CreatureFrames(name), list(spec["anims"]), creatures.camera_for(name))
            for name, spec in creatures.CREATURES.items()]


def write_palettes():
    data = {
        "materials": MATERIALS,
        "jobs": {job: full_ramps(colors) for job, colors in JOB_COLORS.items()},
        "npcs": {name: full_ramps(spec["colors"]) for name, spec in npcs.NPCS.items()},
        "creatures": {name: full_ramps(spec["colors"]) for name, spec in creatures.CREATURES.items()},
    }
    (ROOT / "content" / "palettes.json").write_text(json.dumps(data, indent="\t", ensure_ascii=False))

    def options(entries, material):
        return [{"name": n, "ramp": ramp(c, CONTRAST.get(material, 1.0))} for n, c in entries]

    appearance = {
        "hair_styles": HAIR_STYLES,
        "builds": [{"id": "a", "name": "Carrure A"}, {"id": "b", "name": "Carrure B"}],
        "hair_colors": options(HAIR_COLORS, "hair"),
        "skin_tones": options(SKIN_TONES, "skin"),
        "eye_colors": options(EYE_COLORS, "eye"),
        "outfit_colors": options(OUTFIT_COLORS, "main"),
    }
    (ROOT / "content" / "appearance.json").write_text(json.dumps(appearance, indent="\t", ensure_ascii=False))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    quick = "--quick" in sys.argv
    families = args or ["heroes", "npcs", "creatures"]
    tasks = []
    if "heroes" in families:
        tasks += hero_tasks(quick)
    if "npcs" in families:
        tasks += npc_tasks()
    if "creatures" in families:
        tasks += creature_tasks()
    write_palettes()
    t0 = time.time()
    with Pool(max(1, (os.cpu_count() or 2) - 1)) as pool:
        for done in pool.imap_unordered(render_sheet, tasks):
            print(f"  {done}  ({time.time() - t0:.0f}s)", flush=True)
    print(f"{len(tasks)} planches en {time.time() - t0:.0f}s")


if __name__ == "__main__":
    main()
