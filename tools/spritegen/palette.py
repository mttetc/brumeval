import numpy as np

from color import ramp_array
from render import MATERIALS

CONTRAST = {"skin": 0.9, "white": 1.05, "metal": 1.3, "blade": 1.3, "gold": 1.15, "gem": 1.2, "hair": 1.35, "main": 1.25,
            "second": 1.2, "cape": 1.2, "leather": 1.2, "dark": 1.15}

DEFAULT = {
    "skin": "#eab38b", "hair": "#6e4130", "eye": "#3d63a8", "main": "#3e5f98", "second": "#5c4536",
    "leather": "#7c5335", "metal": "#98a4b5", "gold": "#d4a343", "cape": "#a03a36", "wood": "#8b6239",
    "white": "#e8e2d4", "gem": "#62d4e2", "dark": "#3b3648", "blade": "#c8d3e0", "accent": "#c0504d",
}


JOB_COLORS = {
    "lame": {"main": "#34527f", "second": "#564034", "cape": "#902f2c"},
    "arcaniste": {"main": "#4b366f", "second": "#2b3150", "dark": "#2b2638", "gem": "#7fe0ff"},
    "chasseur": {"main": "#41643a", "second": "#5e4732", "cape": "#857552"},
    "clerc": {"main": "#2a6976", "white": "#e4ddcb"},
}


def build_palette(overrides: dict | None = None) -> dict[int, np.ndarray]:
    colors = dict(DEFAULT)
    colors.update(overrides or {})
    return {MATERIALS[name]: ramp_array(hex_color, CONTRAST.get(name, 1.0)) for name, hex_color in colors.items()}
