"""Palettes par défaut et options du créateur de personnage."""

import numpy as np

from color import ramp_array
from render import MATERIALS

# Contraste propre à chaque matière : la peau reste douce, le métal claque.
CONTRAST = {"skin": 0.8, "white": 0.85, "metal": 1.25, "blade": 1.3, "gold": 1.1, "gem": 1.2, "hair": 1.05}

DEFAULT = {
    "skin": "#eab38b", "hair": "#6e4130", "eye": "#3d63a8", "main": "#3e5f98", "second": "#5c4536",
    "leather": "#7c5335", "metal": "#98a4b5", "gold": "#d4a343", "cape": "#a03a36", "wood": "#8b6239",
    "white": "#e8e2d4", "gem": "#62d4e2", "dark": "#3b3648", "blade": "#c8d3e0", "accent": "#c0504d",
}


# Couleurs de tenue par défaut de chaque job.
JOB_COLORS = {
    "lame": {"main": "#3e5f98", "second": "#5c4536", "cape": "#a83a36"},
    "arcaniste": {"main": "#5b3f86", "second": "#2f3558", "dark": "#2b2638", "gem": "#7fe0ff"},
    "chasseur": {"main": "#4f7a3c", "second": "#6a5138", "cape": "#7d4a2c"},
    "clerc": {"main": "#2f7d8c", "white": "#ece6d6"},
}


def build_palette(overrides: dict | None = None) -> dict[int, np.ndarray]:
    colors = dict(DEFAULT)
    colors.update(overrides or {})
    return {MATERIALS[name]: ramp_array(hex_color, CONTRAST.get(name, 1.0)) for name, hex_color in colors.items()}
