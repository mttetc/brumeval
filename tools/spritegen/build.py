# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pillow"]
# ///
"""Génère les planches de sprites indexées et les palettes du jeu.

  uv run tools/spritegen/build.py            tout
  uv run tools/spritegen/build.py heroes     une seule famille (heroes, weapons, npcs, creatures)
  uv run tools/spritegen/build.py --quick    une coiffure et un corps par job, pour itérer

Sorties :
  assets/sprites/<famille>/<nom>.png   planche indexée (rouge = matériau * 16 + ton, vert =
                                       profondeur, pour superposer le corps et l'arme)
  assets/sprites/weapons/<arme>_<carrure>.png   l'arme seule, mêmes gestes que le corps
  assets/sprites/loot/<arme>.png        l'arme posée au sol (butin), une pose par direction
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
import content
import npcs
import weapons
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
    family, name, frames_for, tracks, camera = task
    cam = camera or Camera()
    layout = {"frame": [cam.width, cam.height], "origin": [cam.feet_x, cam.feet_y], "directions": DIRECTIONS, "anims": {}}
    width = max(track[1] for track in tracks) * cam.width
    rows = []
    for track_name, count, fps, loop, key in tracks:
        layout["anims"][track_name] = {"row": len(rows), "frames": count, "fps": fps, "loop": loop}
        for d in range(DIRECTIONS):
            row = np.zeros((cam.height, width, 4), np.uint8)
            for i in range(count):
                prims, eyes = frames_for(key, i)
                frame = render(Scene(prims, MATERIALS), d * 45.0, cam, eyes=eyes)
                row[:, i * cam.width:(i + 1) * cam.width] = encode_indexed(frame)
            rows.append(row)
    out_dir = SPRITES / family
    out_dir.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.concatenate(rows, axis=0), "RGBA").save(out_dir / f"{name}.png", optimize=True)
    (out_dir / f"{name}.json").write_text(json.dumps(layout, indent="\t"))
    return f"{family}/{name}"


def clip_tracks(clips):
    return [(clip.name, clip.frames, clip.fps, clip.loop, clip) for clip in clips]


def named_tracks(names, table):
    return [(name, *table[name], name) for name in names]


class HeroFrames:
    def __init__(self, job, build_id, style):
        self.job, self.build_id, self.style = job, build_id, style

    def __call__(self, clip, i):
        return humanoid.build_body(self.job, self.build_id, self.style, anims.pose_for(clip.move, i, clip.grip, clip.sheathed))


class WeaponFrames:
    def __init__(self, item, build_id):
        self.item, self.build_id = item, build_id

    def __call__(self, clip, i):
        return humanoid.build_weapon(self.item, self.build_id, anims.pose_for(clip.move, i, clip.grip, clip.sheathed))


class LootFrames:
    def __init__(self, item):
        self.item = item

    def __call__(self, key, i):
        return weapons.ground(self.item), []


def builds(quick: bool):
    return ("a",) if quick else ("a", "b")


def hero_tasks(quick: bool):
    tasks = []
    for job in content.jobs():
        for build_id in builds(quick):
            for style in (0,) if quick else range(len(HAIR_STYLES)):
                tasks.append(("heroes", f"{job['id']}_{build_id}_{style}", HeroFrames(job["id"], build_id, style),
                              clip_tracks(content.job_clips(job["id"])), None))
    return tasks


def weapon_tasks(quick: bool):
    tasks = []
    for item in content.weapons():
        tasks.append(("loot", item["id"], LootFrames(item), [("ground", 1, 1, True, None)], None))
        for build_id in builds(quick):
            tasks.append(("weapons", f"{item['id']}_{build_id}", WeaponFrames(item, build_id),
                          clip_tracks(content.weapon_clips(item["id"])), None))
    return tasks


def npc_tasks(quick: bool):
    return [("npcs", name, npcs.NpcFrames(name), named_tracks(npcs.ANIM_LIST, anims.ANIMS), None) for name in npcs.NPCS]


def creature_tasks(quick: bool):
    return [("creatures", name, creatures.CreatureFrames(name), named_tracks(list(spec["anims"]), creatures.ANIMS),
             creatures.camera_for(name)) for name, spec in creatures.CREATURES.items()]


SHEETS = {"heroes": hero_tasks, "weapons": weapon_tasks, "npcs": npc_tasks, "creatures": creature_tasks}


def write_palettes():
    data = {
        "materials": MATERIALS,
        "jobs": {job: full_ramps(colors) for job, colors in JOB_COLORS.items()},
        "npcs": {name: full_ramps(spec["colors"]) for name, spec in npcs.NPCS.items()},
        "creatures": {name: full_ramps(spec["colors"]) for name, spec in creatures.CREATURES.items()},
        "weapons": {item["id"]: full_ramps(item["colors"]) for item in content.weapons()},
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
    anims.check()
    weapons.check()
    tasks = [task for group in (args or SHEETS) for task in SHEETS[group](quick)]
    write_palettes()
    t0 = time.time()
    with Pool(max(1, (os.cpu_count() or 2) - 1)) as pool:
        for done in pool.imap_unordered(render_sheet, tasks):
            print(f"  {done}  ({time.time() - t0:.0f}s)", flush=True)
    print(f"{len(tasks)} planches en {time.time() - t0:.0f}s")


if __name__ == "__main__":
    main()
