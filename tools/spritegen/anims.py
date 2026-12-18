"""Animations : une fonction de pose par animation, image par image.

Les positions des mains sont données dans le repère du haut du corps, relatives
au bassin (l'épaule gauche est en (5, 11.5, 0)). Les pieds sont dans le repère
du modèle. Les poses clés suivent les conventions des action-RPG 16 bits :
anticipation lisible, frappe sur une image, image de suivi, retour.
"""

import math

import numpy as np

from content import moves as _moves
from humanoid import Pose, unit, v

# geste : (images, images par seconde, en boucle), lu dans content/moves.json. Chaque geste
# du contenu a sa fonction de pose ici (POSES) ; check() vérifie qu'il n'en manque aucune.
ANIMS = {move: (spec["frames"], spec["fps"], bool(spec.get("loop", False))) for move, spec in _moves().items()}

# Prises en main (champ "grip" d'une famille d'armes) : mains au repos, sens de l'arme au
# repos, main qui la tient. "style" dit aux gestes partagés comment la porter.
GRIPS = {
    "none": dict(style="none", hands={"r": v(-6.2, 0.8, 1.4)}),
    "one_hand": dict(style="one_hand", holds="r"),
    "one_hand_heavy": dict(style="one_hand", holds="r", axis=v(-0.25, -0.85, 0.45)),
    "long": dict(style="long", holds="r", hands={"r": v(-6.2, 3.4, 2.2)}, axis=v(-0.05, 1.0, 0.12)),
    "bow": dict(style="bow", holds="l", hands={"l": v(6.4, 1.8, 2.2)}, axis=v(0.15, 0.0, 1.0)),
}


def style(grip: str) -> str:
    return GRIPS[grip]["style"]


def rest(grip: str) -> Pose:
    pose = Pose()
    spec = GRIPS[grip]
    for side, hand in spec.get("hands", {}).items():
        pose.hands[side] = hand
    if "axis" in spec:
        pose.weapon_dir = unit(spec["axis"])
    return pose


def _lerp(a, b, t):
    return a + (b - a) * t


def idle(i, n, grip):
    pose = rest(grip)
    breath = math.sin(2 * math.pi * i / n)
    pose.pelvis_y -= 0.25 + 0.25 * breath
    pose.lean = 1.0 + breath * 0.8
    for k in ("l", "r"):
        pose.hands[k] = pose.hands[k] + v(0, -0.35 * breath, 0)
    pose.sway = v(0.0, 0.0, -0.3 * breath)
    return pose


def walk(i, n, grip):
    pose = rest(grip)
    phi = 2 * math.pi * i / n
    stride, lift = 3.8, 1.9
    for k, sign in (("l", 1.0), ("r", -1.0)):
        swing = sign * math.sin(phi)
        moving_forward = sign * math.cos(phi) > 0
        pose.feet[k] = pose.feet[k] + v(0, lift * max(0.0, sign * math.cos(phi)) if moving_forward else 0.0, stride * swing)
    pose.pelvis_y -= 0.9 * abs(math.sin(phi))
    pose.lean = 5.0
    pose.twist = -6.0 * math.sin(phi)
    holds = GRIPS[grip].get("holds", "")
    for k, sign in (("l", 1.0), ("r", -1.0)):
        amp = 1.0 if k == holds else 2.8
        pose.hands[k] = pose.hands[k] + v(0, 0.3 * abs(math.sin(phi)), -amp * sign * math.sin(phi))
    pose.sway = v(0.0, 0.2, -1.4 - 0.4 * abs(math.sin(phi)))
    return pose


def run(i, n, grip):
    """Course : buste penché, grande foulée avec une phase en l'air, bras qui pompent,
    l'arme ramenée contre le corps."""
    pose = rest(grip)
    phi = 2 * math.pi * i / n
    stride, lift = 5.4, 3.4
    for k, sign in (("l", 1.0), ("r", -1.0)):
        swing = sign * math.sin(phi)
        recovering = sign * math.cos(phi) > 0
        # La jambe qui revient se plie haut sous le bassin ; celle d'appui pousse loin derrière.
        pose.feet[k] = pose.feet[k] + v(0, lift * max(0.0, sign * math.cos(phi)) if recovering else 0.0, stride * swing)
    # Deux appuis par cycle : le bassin descend à l'impact et remonte pendant le vol.
    pose.pelvis_y += 0.6 - 1.4 * abs(math.cos(phi))
    pose.lean = 13.0
    pose.head_pitch = -5.0
    pose.twist = -9.0 * math.sin(phi)
    holds = GRIPS[grip].get("holds", "")
    for k, sign in (("l", 1.0), ("r", -1.0)):
        amp = 1.4 if k == holds else 4.2
        pose.hands[k] = pose.hands[k] + v(-0.6 * sign, 1.6 + 0.9 * max(0.0, -sign * math.sin(phi)), -amp * sign * math.sin(phi))
    pose.sway = v(0.0, 0.4, -2.2 - 0.5 * abs(math.sin(phi)))
    return pose


def swim(i, n, grip):
    """Brasse : le buste penché vers l'avant, la tête hors de l'eau ; les bras s'allongent
    ensemble, s'ouvrent en arc, reviennent sous la poitrine ; les jambes battent en
    grenouille derrière. L'arme est rangée (voir _sheathed)."""
    pose = rest(grip)
    t = (i / n) % 1.0
    # Mains (côté gauche ; le droit en miroir) : allongées, ouvertes, ramenées, allongées.
    keys = [(0.0, v(2.4, 11.0, 9.0)), (0.35, v(9.5, 11.6, 4.0)), (0.6, v(4.0, 9.4, 1.8)), (0.8, v(2.6, 10.2, 5.5)), (1.0, v(2.4, 11.0, 9.0))]
    for (t0, a), (t1, b) in zip(keys[:-1], keys[1:]):
        if t0 <= t <= t1:
            k = (t - t0) / (t1 - t0)
            k = k * k * (3 - 2 * k)
            hand = _lerp(a, b, k)
            break
    pose.hands["l"] = hand
    pose.hands["r"] = v(-hand[0], hand[1], hand[2])
    # Jambes : ouvertes pendant que les bras reviennent, serrées pendant la glisse.
    kick = 0.5 - 0.5 * math.cos(2 * math.pi * t)
    for k, sign in (("l", 1.0), ("r", -1.0)):
        pose.feet[k] = v(sign * (1.6 + 2.8 * kick), 6.0 - 1.4 * kick, -6.0 + 1.5 * kick)
    pose.lean = 32.0
    pose.head_pitch = -24.0
    pose.pelvis_y -= 1.2 + 0.5 * math.sin(2 * math.pi * t)
    pose.weapon_dir = unit(v(-0.2, -0.9, -0.4))
    pose.sway = v(0.0, -0.4, -2.6)
    return pose


def hurt(i, n, grip):
    pose = rest(grip)
    k = 1.0 if i == 0 else 0.55
    pose.lean = -14.0 * k
    pose.head_pitch = -12.0 * k
    pose.hands["l"] = v(8.0, 3.5 * k + 1.0, -1.0)
    pose.hands["r"] = v(-8.0, 3.5 * k + 1.0, -1.0)
    pose.feet["l"] = v(2.8, 2.4, 1.4)
    pose.feet["r"] = v(-2.6, 2.4, -1.6)
    pose.sway = v(0, 0.5, 1.2)
    return pose


def dash(i, n, grip):
    pose = rest(grip)
    lean = (16.0, 24.0, 10.0)[i]
    pose.lean = lean
    pose.pelvis_y -= (1.2, 1.8, 0.6)[i]
    pose.hands["l"] = v(6.0, 4.0, -4.5)
    pose.hands["r"] = v(-6.0, 4.0, -4.5)
    pose.feet["l"] = v(2.7, 2.4 + (0.0, 1.5, 0.5)[i], 4.0)
    pose.feet["r"] = v(-2.6, 2.4 + (1.0, 0.0, 0.0)[i], -4.0)
    pose.weapon_dir = unit(v(-0.3, -0.25, -0.9)) if style(grip) == "one_hand" else pose.weapon_dir
    pose.sway = v(0, 0.6, -3.0)
    return pose


def slash_a(i, n, grip):
    """Taille de droite à gauche : armée haute à droite, frappe devant, suivi bas à gauche."""
    pose = rest("one_hand" if style(grip) == "long" else grip)
    keys = [
        dict(twist=-34, lean=-3, hand=v(-7.0, 13.0, -0.5), d=v(-0.45, 0.8, -0.4), off=v(4.5, 6.0, 4.0)),
        dict(twist=8, lean=8, hand=v(-1.5, 8.5, 8.6), d=v(0.25, 0.08, 1.0), off=v(4.5, 5.0, 4.0)),
        dict(twist=34, lean=10, hand=v(5.5, 4.0, 6.0), d=v(0.9, -0.35, 0.35), off=v(6.5, 3.0, -1.0)),
        dict(twist=14, lean=5, hand=v(2.5, 3.0, 4.5), d=v(0.45, -0.6, 0.65), off=v(6.0, 1.5, 0.5)),
    ][i]
    _swing(pose, keys)
    pose.feet["l"] = v(2.8, 2.4, 2.4)
    pose.feet["r"] = v(-2.6, 2.4, -1.8)
    return pose


def slash_b(i, n, grip):
    """Revers de gauche à droite."""
    pose = rest("one_hand" if style(grip) == "long" else grip)
    keys = [
        dict(twist=30, lean=4, hand=v(4.5, 3.5, 4.0), d=v(0.8, -0.45, 0.35), off=v(6.0, 2.0, 0.0)),
        dict(twist=-4, lean=9, hand=v(0.0, 9.0, 8.6), d=v(-0.25, 0.25, 1.0), off=v(5.5, 4.0, 3.0)),
        dict(twist=-34, lean=6, hand=v(-7.5, 10.5, 3.0), d=v(-0.85, 0.45, 0.15), off=v(5.0, 5.0, 4.0)),
        dict(twist=-12, lean=3, hand=v(-6.0, 5.0, 3.0), d=v(-0.5, -0.4, 0.75), off=v(6.0, 2.0, 1.5)),
    ][i]
    _swing(pose, keys)
    pose.feet["l"] = v(2.8, 2.4, -1.6)
    pose.feet["r"] = v(-2.6, 2.4, 2.4)
    return pose


def _swing(pose, key):
    pose.twist = key["twist"]
    pose.lean = key["lean"]
    pose.hands["r"] = key["hand"]
    pose.hands["l"] = key["off"]
    pose.weapon_dir = unit(key["d"])
    pose.head_yaw = -key["twist"] * 0.5
    pose.sway = v(-key["twist"] * 0.03, 0.3, -1.2)


def thrust(i, n, grip):
    pose = rest(grip)
    keys = [
        dict(twist=-22, lean=-5, hand=v(-5.0, 8.0, -2.6), y=0.0, fl=v(2.8, 2.4, 1.0), fr=v(-2.6, 2.4, -2.0)),
        dict(twist=10, lean=14, hand=v(-1.5, 10.0, 10.6), y=-1.4, fl=v(2.9, 2.4, 4.8), fr=v(-2.6, 2.4, -4.0)),
        dict(twist=10, lean=13, hand=v(-1.5, 10.0, 10.4), y=-1.3, fl=v(2.9, 2.4, 4.8), fr=v(-2.6, 2.4, -4.0)),
        dict(twist=0, lean=6, hand=v(-4.5, 5.0, 5.0), y=-0.5, fl=v(2.8, 2.4, 2.0), fr=v(-2.6, 2.4, -1.5)),
    ][i]
    pose.twist, pose.lean = keys["twist"], keys["lean"]
    pose.pelvis_y += keys["y"]
    pose.hands["r"] = keys["hand"]
    pose.hands["l"] = v(6.5, 5.0, -2.0)
    pose.weapon_dir = unit(v(0.05, 0.04, 1.0))
    pose.feet["l"], pose.feet["r"] = keys["fl"], keys["fr"]
    pose.head_yaw = -keys["twist"] * 0.5
    pose.sway = v(0, 0.4, -2.0)
    return pose


def heavy(i, n, grip):
    """Coup vertical à deux mains : armé au-dessus de la tête, écrasement, tenue basse."""
    pose = rest(grip)
    keys = [
        dict(lean=-8, y=0.0, r=v(-1.6, 18.5, -1.0), l=v(1.0, 18.0, -0.8), d=v(-0.1, 0.5, -0.86)),
        dict(lean=-11, y=0.3, r=v(-1.6, 19.0, -1.8), l=v(1.0, 18.6, -1.6), d=v(-0.1, 0.3, -0.95)),
        dict(lean=18, y=-1.6, r=v(-0.6, 7.6, 8.8), l=v(1.2, 7.2, 8.4), d=v(0.0, -0.5, 0.86)),
        dict(lean=20, y=-2.0, r=v(-0.6, 4.8, 8.4), l=v(1.2, 4.6, 8.0), d=v(0.0, -0.85, 0.5)),
        dict(lean=7, y=-0.6, r=v(-4.0, 3.0, 4.0), l=v(5.5, 2.0, 2.0), d=v(-0.3, -0.7, 0.65)),
    ][i]
    pose.lean = keys["lean"]
    pose.pelvis_y += keys["y"]
    pose.hands["r"], pose.hands["l"] = keys["r"], keys["l"]
    pose.weapon_dir = unit(keys["d"])
    wide = 1.0 if i >= 2 else 0.0
    pose.feet["l"] = v(3.0 + wide * 0.6, 2.4, 2.4)
    pose.feet["r"] = v(-2.8 - wide * 0.6, 2.4, -2.2)
    pose.head_pitch = 6.0 if i >= 2 else -6.0
    pose.sway = v(0, 1.0 if i >= 2 else -0.5, -1.0)
    return pose


def spin(i, n, grip):
    pose = rest(grip)
    pose.body_yaw = 360.0 * i / n
    pose.lean = 6.0
    pose.pelvis_y -= 1.0
    pose.hands["r"] = v(-10.0, 9.0, 2.0)
    pose.hands["l"] = v(7.5, 7.5, -1.5)
    pose.weapon_dir = unit(v(-1.0, 0.05, 0.12))
    pose.feet["l"] = v(3.2, 2.4, 1.0)
    pose.feet["r"] = v(-3.2, 2.4, -1.0)
    pose.sway = v(0, 0.8, -2.5)
    return pose


# --- Masse : une arme lourde. Grande anticipation, frappe brève, la tête qui traîne
# derrière le poignet puis l'emporte, et le poids du corps qui suit vers l'avant.

def _mace_pose(pose, key):
    pose.twist, pose.lean = key["twist"], key["lean"]
    pose.pelvis_y += key.get("y", 0.0)
    pose.hands["r"] = key["r"]
    pose.hands["l"] = key["l"]
    pose.weapon_dir = unit(key["d"])
    pose.head_yaw = -key["twist"] * 0.45
    pose.head_pitch = key.get("pitch", 0.0)
    pose.feet["l"], pose.feet["r"] = key["fl"], key["fr"]
    pose.sway = v(-key["twist"] * 0.03, 0.5, -1.4)
    return pose


def mace_a(i, n, grip):
    """Coup d'assommoir : masse armée au-dessus de l'épaule droite, tête pendue dans le
    dos ; elle passe par-dessus et s'abat en diagonale devant, le buste plonge avec elle."""
    keys = [
        dict(twist=-30, lean=-6, y=0.3, r=v(-6.5, 15.5, -2.5), l=v(5.5, 8.0, 4.5), d=v(-0.25, 0.55, -0.8),
             fl=v(2.8, 2.4, 2.2), fr=v(-2.6, 2.4, -2.0), pitch=-6),
        dict(twist=-12, lean=2, y=0.2, r=v(-4.5, 15.8, 3.0), l=v(6.0, 7.0, 3.0), d=v(-0.15, 0.95, 0.25),
             fl=v(2.8, 2.4, 3.0), fr=v(-2.6, 2.4, -2.2), pitch=-2),
        dict(twist=18, lean=18, y=-1.8, r=v(-1.0, 7.0, 9.5), l=v(6.5, 6.0, -2.0), d=v(0.25, -0.55, 0.8),
             fl=v(2.9, 2.4, 4.2), fr=v(-2.6, 2.4, -2.6), pitch=8),
        dict(twist=26, lean=20, y=-2.0, r=v(1.5, 4.0, 7.5), l=v(6.5, 5.5, -2.5), d=v(0.4, -0.85, 0.35),
             fl=v(2.9, 2.4, 4.2), fr=v(-2.6, 2.4, -2.6), pitch=8),
        dict(twist=8, lean=6, y=-0.5, r=v(-3.5, 5.0, 5.0), l=v(6.0, 3.0, 1.5), d=v(-0.2, -0.8, 0.55),
             fl=v(2.8, 2.4, 2.6), fr=v(-2.6, 2.4, -1.6), pitch=2),
    ]
    return _mace_pose(rest(grip), keys[i])


def mace_b(i, n, grip):
    """Revers : la masse ramenée en travers à gauche, puis balayée de gauche à droite à
    hauteur de poitrine ; le pied droit pivote, le buste suit loin derrière la frappe."""
    keys = [
        dict(twist=32, lean=3, r=v(3.0, 10.0, 4.5), l=v(6.0, 7.0, 2.0), d=v(0.85, 0.35, -0.4),
             fl=v(2.8, 2.4, -1.4), fr=v(-2.6, 2.4, 2.4)),
        dict(twist=6, lean=8, r=v(-0.5, 10.5, 9.0), l=v(6.0, 7.5, 1.0), d=v(0.05, 0.15, 1.0),
             fl=v(2.8, 2.4, -1.6), fr=v(-2.6, 2.4, 2.8)),
        dict(twist=-28, lean=10, y=-0.8, r=v(-6.0, 10.0, 6.5), l=v(6.5, 6.5, -1.5), d=v(-0.75, 0.05, 0.65),
             fl=v(2.8, 2.4, -1.8), fr=v(-2.6, 2.4, 3.2)),
        dict(twist=-38, lean=6, y=-0.8, r=v(-8.0, 8.5, 1.5), l=v(6.5, 6.0, -2.0), d=v(-0.8, -0.25, -0.5),
             fl=v(2.8, 2.4, -1.8), fr=v(-2.6, 2.4, 3.2)),
        dict(twist=-12, lean=3, y=-0.3, r=v(-5.5, 5.0, 4.0), l=v(6.0, 3.0, 1.5), d=v(-0.3, -0.75, 0.6),
             fl=v(2.8, 2.4, -0.6), fr=v(-2.6, 2.4, 1.6)),
    ]
    return _mace_pose(rest(grip), keys[i])


def mace_c(i, n, grip):
    """Écrasement : la masse levée à deux mains, un petit bond sur la pointe des pieds,
    puis abattue jusqu'au sol, jambes écartées ; elle reste un instant au sol."""
    keys = [
        dict(twist=0, lean=-8, y=0.4, r=v(-2.2, 21.0, 1.6), l=v(1.6, 20.6, 1.8), d=v(-0.15, 0.85, -0.5),
             fl=v(2.8, 2.4, 1.6), fr=v(-2.6, 2.4, -1.6), pitch=-8),
        dict(twist=0, lean=-11, y=1.6, r=v(-2.2, 21.6, 0.8), l=v(1.6, 21.2, 1.0), d=v(-0.15, 0.7, -0.7),
             fl=v(2.8, 3.6, 1.8), fr=v(-2.6, 3.4, -1.4), pitch=-10),
        dict(twist=0, lean=22, y=-2.4, r=v(-0.8, 6.0, 9.2), l=v(1.0, 5.6, 8.8), d=v(0.0, -0.9, 0.45),
             fl=v(3.6, 2.4, 3.0), fr=v(-3.4, 2.4, -2.6), pitch=10),
        dict(twist=0, lean=24, y=-2.6, r=v(-0.8, 4.4, 8.6), l=v(1.0, 4.1, 8.2), d=v(0.0, -1.0, 0.2),
             fl=v(3.6, 2.4, 3.0), fr=v(-3.4, 2.4, -2.6), pitch=10),
        dict(twist=0, lean=14, y=-1.6, r=v(-1.6, 5.0, 7.0), l=v(2.0, 4.6, 6.4), d=v(-0.05, -0.95, 0.3),
             fl=v(3.4, 2.4, 2.6), fr=v(-3.2, 2.4, -2.2), pitch=6),
        dict(twist=4, lean=6, y=-0.6, r=v(-4.0, 4.0, 4.5), l=v(5.5, 2.5, 2.0), d=v(-0.25, -0.8, 0.55),
             fl=v(2.9, 2.4, 1.8), fr=v(-2.7, 2.4, -1.4), pitch=2),
    ]
    return _mace_pose(rest(grip), keys[i])


def cast(i, n, grip):
    pose = rest(grip)
    keys = [
        dict(r=v(-2.5, 9.0, 3.6), l=v(2.5, 9.0, 3.6), d=v(0.05, 1.0, 0.25), lean=-2),
        dict(r=v(-2.5, 12.5, 9.0), l=v(3.5, 10.5, 7.0), d=v(0.0, 0.6, 0.8), lean=7),
        dict(r=v(-2.5, 12.8, 9.4), l=v(3.8, 10.8, 7.2), d=v(0.0, 0.55, 0.84), lean=8),
        dict(r=v(-5.0, 5.0, 4.0), l=v(5.5, 3.0, 2.0), d=v(-0.05, 1.0, 0.2), lean=2),
    ][i]
    pose.hands["r"], pose.hands["l"] = keys["r"], keys["l"]
    if style(grip) in ("long", "one_hand"):
        pose.weapon_dir = unit(keys["d"])
    pose.lean = keys["lean"]
    pose.feet["l"] = v(2.8, 2.4, 1.8)
    pose.feet["r"] = v(-2.6, 2.4, -1.2)
    pose.sway = v(0, 0.6 if i in (1, 2) else 0.0, -1.0)
    return pose


def _shoot(i, up: bool):
    pose = rest("bow")
    rise = 6.0 if up else 0.0
    aim = unit(v(0.0, 0.75, 0.66)) if up else v(0.0, 0.0, 1.0)
    pose.hands["l"] = v(1.8, 11.5 + rise, 9.4 - rise * 0.6)
    pose.weapon_dir = aim
    draw_hands = [v(1.0, 11.6 + rise, 8.0 - rise * 0.6), v(-0.6, 12.4 + rise * 0.6, 1.6), v(-2.8, 12.6 + rise * 0.4, -0.6), v(-5.0, 6.0, 2.0)]
    pose.hands["r"] = draw_hands[i]
    pose.bow_draw = (0.3, 1.0, 0.0, 0.0)[i]
    pose.lean = -2.0 if up else 3.0
    pose.head_pitch = -14.0 if up else 0.0
    pose.feet["l"] = v(2.9, 2.4, 2.0)
    pose.feet["r"] = v(-2.7, 2.4, -1.8)
    pose.sway = v(0, 0.2, -0.8)
    return pose


def shoot(i, n, grip):
    return _shoot(i, False)


def shoot_up(i, n, grip):
    return _shoot(i, True)


def _staff_pose(pose, key):
    pose.twist, pose.lean = key.get("twist", 0.0), key["lean"]
    pose.pelvis_y += key.get("y", 0.0)
    pose.hands["r"], pose.hands["l"] = key["r"], key["l"]
    pose.weapon_dir = unit(key["d"])
    pose.head_yaw = -pose.twist * 0.4
    pose.feet["l"], pose.feet["r"] = key.get("fl", v(2.8, 2.4, 1.4)), key.get("fr", v(-2.6, 2.4, -1.2))
    pose.sway = v(-pose.twist * 0.03, 0.3, -1.0)
    pose.grip = key.get("grip")
    return pose


def staff_a(i, n, grip):
    """Moulinet : le bâton fait un tour complet devant le buste, d'une main, puis la seconde
    main le reprend et il s'abat en diagonale."""
    keys = [
        dict(twist=-16, lean=2, r=v(-2.5, 10.0, 6.0), l=v(5.0, 5.0, 2.0), d=v(0.05, 1.0, 0.15)),
        dict(twist=-8, lean=3, r=v(-1.5, 10.0, 6.5), l=v(5.0, 5.0, 2.0), d=v(-0.87, -0.5, 0.15)),
        dict(twist=0, lean=3, r=v(-1.0, 10.0, 6.5), l=v(5.0, 5.0, 2.0), d=v(0.87, -0.5, 0.15)),
        dict(twist=-28, lean=-2, y=0.3, r=v(-4.0, 13.0, 3.0), l=v(-1.0, 12.5, 4.5), d=v(0.35, 0.85, -0.35)),
        dict(twist=26, lean=13, y=-0.6, r=v(0.5, 6.0, 8.5), l=v(4.0, 7.5, 7.0), d=v(0.35, -0.3, 1.0),
             fl=v(2.8, 2.4, 3.2), fr=v(-2.6, 2.4, -2.2)),
        dict(twist=14, lean=7, y=-0.3, r=v(-0.5, 5.0, 6.5), l=v(4.0, 6.0, 5.0), d=v(0.25, -0.55, 0.85),
             fl=v(2.8, 2.4, 2.6), fr=v(-2.6, 2.4, -1.8)),
    ][i]
    return _staff_pose(rest(grip), keys)


def staff_point(i, n, grip):
    """Le bâton pointé, gemme en avant, à deux mains : le sort part de la gemme."""
    keys = [
        dict(twist=-18, lean=-3, r=v(-3.0, 8.0, -0.5), l=v(2.0, 9.0, 2.0), d=v(0.0, 0.85, 0.5)),
        dict(twist=10, lean=9, r=v(-1.5, 10.0, 8.5), l=v(2.5, 9.5, 5.0), d=v(0.0, 0.22, 1.0),
             fl=v(2.8, 2.4, 3.0), fr=v(-2.6, 2.4, -2.0)),
        dict(twist=12, lean=10, r=v(-1.5, 10.2, 9.0), l=v(2.5, 9.8, 5.5), d=v(0.0, 0.2, 1.0),
             fl=v(2.8, 2.4, 3.0), fr=v(-2.6, 2.4, -2.0)),
        dict(twist=4, lean=3, r=v(-4.0, 6.0, 4.0), l=v(4.5, 5.0, 2.0), d=v(0.0, 0.95, 0.3)),
    ][i]
    return _staff_pose(rest(grip), keys)


def staff_slam(i, n, grip):
    """Le bâton levé à deux mains, puis planté au sol devant soi : le sort de zone en jaillit."""
    keys = [
        dict(lean=-3, r=v(-2.0, 10.0, 4.0), l=v(2.0, 9.0, 4.0), d=v(0.0, 1.0, 0.1)),
        dict(lean=-9, y=0.8, r=v(-1.5, 15.5, 2.5), l=v(1.5, 14.5, 2.5), d=v(0.0, 1.0, -0.05)),
        dict(lean=12, y=-3.0, r=v(-1.5, 2.5, 6.5), l=v(1.5, 5.5, 6.5), d=v(0.0, 1.0, 0.04), grip=17.5,
             fl=v(3.0, 3.6, 2.6), fr=v(-2.8, 3.2, -2.4)),
        dict(lean=11, y=-2.6, r=v(-1.5, 2.8, 6.5), l=v(1.5, 5.8, 6.5), d=v(0.0, 1.0, 0.04), grip=17.0,
             fl=v(3.0, 3.4, 2.6), fr=v(-2.8, 3.0, -2.4)),
        dict(lean=4, y=-0.8, r=v(-3.0, 5.0, 4.5), l=v(3.5, 6.0, 3.5), d=v(0.0, 1.0, 0.12), grip=14.0),
    ][i]
    return _staff_pose(rest(grip), keys)


POSES = {
    "idle": idle, "walk": walk, "run": run, "swim": swim, "hurt": hurt, "dash": dash, "slash_a": slash_a, "slash_b": slash_b,
    "thrust": thrust, "heavy": heavy, "spin": spin, "cast": cast, "shoot": shoot, "shoot_up": shoot_up,
    "mace_a": mace_a, "mace_b": mace_b, "mace_c": mace_c,
    "staff_a": staff_a, "staff_point": staff_point, "staff_slam": staff_slam,
}


def pose_for(move: str, i: int, grip: str = "none", sheathed: bool = False) -> Pose:
    """Pose de l'image i du geste `move`, l'arme tenue selon `grip` (ou rangée)."""
    pose = POSES[move](i, ANIMS[move][0], grip)
    pose.sheathed = sheathed
    return pose


def check() -> None:
    """Chaque geste du contenu a ses poses, et chaque pose écrite ici est déclarée."""
    missing, undeclared = set(ANIMS) - set(POSES), set(POSES) - set(ANIMS)
    assert not missing, f"gestes sans poses (anims.POSES) : {sorted(missing)}"
    assert not undeclared, f"poses sans geste dans content/moves.json : {sorted(undeclared)}"
