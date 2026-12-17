"""Couleurs : conversions OKLab et rampes de tons à dérive de teinte.

Une rampe a 6 tons, du contour au reflet :
  0 contour, 1 ombre profonde, 2 ombre, 3 base, 4 lumière, 5 reflet.
Les ombres glissent vers le violet et gagnent en saturation, les lumières glissent
vers le jaune et perdent en saturation : c'est la règle des pixel artists de l'ère
SNES, reprise dans le HD-2D.
"""

import math

import numpy as np

TONES = 6
SHADOW_HUE = 285.0
LIGHT_HUE = 85.0

# (décalage de clarté, facteur de chroma, degrés de dérive de teinte)
# Une dérive négative va vers la teinte d'ombre, positive vers la teinte de lumière.
TONE_RULES = [
    (-0.36, 1.00, -30.0),
    (-0.20, 1.06, -18.0),
    (-0.10, 1.05, -9.0),
    (0.00, 1.00, 0.0),
    (0.085, 0.90, 9.0),
    (0.16, 0.62, 14.0),
]


def hex_to_rgb(value: str) -> tuple[float, float, float]:
    value = value.lstrip("#")
    return tuple(int(value[i : i + 2], 16) / 255.0 for i in (0, 2, 4))


def rgb_to_hex(rgb) -> str:
    return "#" + "".join(f"{int(round(max(0.0, min(1.0, c)) * 255)):02x}" for c in rgb)


def _to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _to_srgb(c: float) -> float:
    return 12.92 * c if c <= 0.0031308 else 1.055 * (c ** (1 / 2.4)) - 0.055


def rgb_to_oklch(rgb):
    r, g, b = (_to_linear(c) for c in rgb)
    l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
    m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
    s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b
    l, m, s = (math.copysign(abs(x) ** (1 / 3), x) for x in (l, m, s))
    L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
    a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    bb = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    return L, math.hypot(a, bb), math.degrees(math.atan2(bb, a)) % 360.0


def oklch_to_rgb(L, C, h):
    a = C * math.cos(math.radians(h))
    b = C * math.sin(math.radians(h))
    l = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s = (L - 0.0894841775 * a - 1.2914855480 * b) ** 3
    r = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
    g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
    bl = -0.0041960863 * l - 0.7034186147 * m + 1.7076199160 * s
    return tuple(_to_srgb(max(0.0, c)) for c in (r, g, bl))


def _in_gamut(L, C, h) -> bool:
    a = C * math.cos(math.radians(h))
    b = C * math.sin(math.radians(h))
    l = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s = (L - 0.0894841775 * a - 1.2914855480 * b) ** 3
    lin = (
        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
        -0.0041960863 * l - 0.7034186147 * m + 1.7076199160 * s,
    )
    return all(-1e-4 <= c <= 1.0001 for c in lin)


def _drift(hue: float, target: float, degrees: float) -> float:
    """Rapproche `hue` de `target` d'au plus `degrees`, par le plus court chemin."""
    delta = (target - hue + 540.0) % 360.0 - 180.0
    step = max(-abs(degrees), min(abs(degrees), delta))
    return (hue + step) % 360.0


def ramp(base_hex: str, contrast: float = 1.0) -> list[str]:
    """Six tons à partir d'une couleur de base. `contrast` étire les écarts de clarté."""
    L, C, h = rgb_to_oklch(hex_to_rgb(base_hex))
    tones = []
    for dl, cf, dh in TONE_RULES:
        target = SHADOW_HUE if dh < 0 else LIGHT_HUE
        # Les couleurs presque grises dérivent moins : un gris ne devient pas violet.
        hue_weight = min(1.0, C / 0.06)
        th = _drift(h, target, abs(dh) * hue_weight) if dh else h
        tl = min(0.97, max(0.10, L + dl * contrast))
        tc = C * cf
        if dl < -0.3:
            tl = max(0.12, min(tl, L * 0.42))
        while tc > 0.0 and not _in_gamut(tl, tc, th):
            tc -= 0.004
        tones.append(rgb_to_hex(oklch_to_rgb(tl, max(tc, 0.0), th)))
    return tones


def ramp_array(base_hex: str, contrast: float = 1.0) -> np.ndarray:
    return np.array([hex_to_rgb(c) for c in ramp(base_hex, contrast)], dtype=np.float32)
