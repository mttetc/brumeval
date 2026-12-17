# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pillow"]
# ///
"""Aperçus agrandis pour juger les sprites à l'œil.

  preview.py sortie.png job:corps:coiffure[:anim:image] ...   une ligne de 8 directions par spécification
  preview.py sortie.png --anims job:corps:coiffure:direction   toutes les animations d'une direction
"""

import sys
import time

import numpy as np
from PIL import Image

import humanoid
from anims import ANIMS, JOB_ANIMS, pose_for
from palette import JOB_COLORS, build_palette
from render import MATERIALS, Camera, colorize, render
from sdf import Scene

SCALE = 4
cam = Camera()


def tile(job, build_id, style, anim, index, direction):
    pose = pose_for(anim, index, humanoid.WEAPONS[job])
    prims, eye_pts = humanoid.build(job, build_id, style, pose)
    frame = render(Scene(prims, MATERIALS), direction * 45.0, cam, eyes=eye_pts)
    return colorize(frame, build_palette(JOB_COLORS[job]))


def save(rows, out):
    width = max(r.shape[1] for r in rows)
    rows = [np.pad(r, ((0, 0), (0, width - r.shape[1]), (0, 0))) for r in rows]
    sheet = np.concatenate(rows, axis=0)
    a = sheet[..., 3:4] / 255.0
    comp = (sheet[..., :3] * a + np.array([58, 66, 60]) * (1 - a)).astype(np.uint8)
    Image.fromarray(comp).resize((comp.shape[1] * SCALE, comp.shape[0] * SCALE), Image.NEAREST).save(out)


t0 = time.time()
out = sys.argv[1]
rows = []
if sys.argv[2] == "--anims":
    job, build_id, style, direction = sys.argv[3].split(":")
    for anim in JOB_ANIMS[job]:
        rows.append(np.concatenate([tile(job, build_id, int(style), anim, i, int(direction)) for i in range(ANIMS[anim][0])], axis=1))
else:
    for spec in sys.argv[2:]:
        job, build_id, style, *rest = spec.split(":")
        anim = rest[0] if rest else "idle"
        index = int(rest[1]) if len(rest) > 1 else 0
        rows.append(np.concatenate([tile(job, build_id, int(style), anim, index, k) for k in range(8)], axis=1))
save(rows, out)
print(f"{out} {time.time() - t0:.1f}s")
