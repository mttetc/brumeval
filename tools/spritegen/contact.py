# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pillow"]
# ///
"""Colorise une planche indexée avec content/palettes.json, pour la regarder.

  contact.py sortie.png creatures/golem creatures [direction] [échelle]
"""

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
out, sheet_name, group = sys.argv[1], sys.argv[2], sys.argv[3]
direction = int(sys.argv[4]) if len(sys.argv) > 4 else -1
scale = int(sys.argv[5]) if len(sys.argv) > 5 else 3
palettes = json.loads((ROOT / "content" / "palettes.json").read_text())
materials = palettes["materials"]
key = Path(sheet_name).name
ramps = palettes[group].get(key) or palettes[group][key.split("_")[0]]
lut = np.zeros((256, 3), np.uint8)
for name, ramp in ramps.items():
    for tone, hexcolor in enumerate(ramp):
        lut[materials[name] * 16 + tone] = [int(hexcolor[i:i + 2], 16) for i in (1, 3, 5)]
img = np.array(Image.open(ROOT / "assets" / "sprites" / f"{sheet_name}.png"))
layout = json.loads((ROOT / "assets" / "sprites" / f"{sheet_name}.json").read_text())
fh = layout["frame"][1]
if direction >= 0:
    rows = [img[(a["row"] + direction) * fh:(a["row"] + direction + 1) * fh] for a in layout["anims"].values()]
    img = np.concatenate(rows, axis=0)
rgb = lut[img[..., 0]]
alpha = img[..., 3:4] / 255.0
comp = (rgb * alpha + np.array([58, 66, 60]) * (1 - alpha)).astype(np.uint8)
Image.fromarray(comp).resize((comp.shape[1] * scale, comp.shape[0] * scale), Image.NEAREST).save(out)
print(out, comp.shape)
