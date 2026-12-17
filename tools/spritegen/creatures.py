"""Monstres : gelée, loup de brume, feu follet, gardien moussu.

Même moteur que les personnages ; chaque créature décrit ses formes pour une
animation et une image données. Elle regarde vers +z.
"""

import math

import numpy as np

from humanoid import unit, v
from render import Camera
from sdf import box, capsule, cone, ellipsoid, rot_x, rot_y, sphere

# nom : (images, images par seconde, en boucle)
ANIMS = {
    "idle": (4, 6, True),
    "move": (6, 10, True),
    "windup": (2, 6, False),
    "attack": (3, 12, False),
    "hurt": (2, 8, False),
    "windup_sweep": (2, 5, False),
    "sweep": (3, 10, False),
}


def _rz(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], np.float32)


def slime(anim, i):
    phase = 2 * math.pi * i / ANIMS[anim][0]
    sx, sy, lift, lean = 1.0, 1.0, 0.0, 0.0
    if anim == "idle":
        sy = 1.0 + 0.06 * math.sin(phase)
        sx = 1.0 - 0.04 * math.sin(phase)
    elif anim == "move":
        hop = max(0.0, math.sin(phase))
        sy = 0.82 + 0.35 * hop if hop > 0 else 0.82
        sx = 1.12 - 0.2 * hop
        lift = 5.0 * hop
    elif anim == "windup":
        sy, sx, lean = (0.72, 1.22, -6) if i else (0.8, 1.14, -3)
    elif anim == "attack":
        sy, sx, lean = [(1.15, 0.9, 18), (1.05, 0.95, 22), (0.9, 1.08, 6)][i]
        lift = [3.0, 4.0, 1.0][i]
    elif anim == "hurt":
        sy, sx = (0.7, 1.25) if i == 0 else (0.85, 1.12)
    r = 9.0
    center = v(0, r * 0.78 * sy + lift, 0)
    tilt = rot_x(lean)
    body = ellipsoid(center, (r * sx * 1.05, r * 0.82 * sy, r * sx), "main", rot=tilt, group="body", blend=1.5)
    drip = ellipsoid(center + tilt @ v(0, 4.5 * sy, -1.0), (3.2 * sx, 3.0 * sy, 3.0), "main", rot=tilt, group="body", blend=1.5)
    face = tilt @ v(0, 1.2 * sy, r * sx * 0.92)
    prims = [body, drip]
    for side in (-1, 1):
        prims.append(ellipsoid(center + face + tilt @ v(side * 3.0, 0.6, 0.2), (0.95, 1.7, 0.6), "dark", rot=tilt, group=f"eye{side}"))
        prims.append(sphere(center + face + tilt @ v(side * 3.0 - 0.35, 1.3, 0.8), 0.45, "white", group=f"shine{side}"))
    prims.append(ellipsoid(center + face + tilt @ v(0, -2.0, 0.0), (1.6, 0.7 if anim != "attack" else 1.4, 0.5), "dark", rot=tilt, group="mouth"))
    return prims, []


def wolf(anim, i):
    n = ANIMS[anim][0]
    phase = 2 * math.pi * i / n
    prims = []
    body_y, pitch, stretch, jaw = 14.0, 0.0, 1.0, 0.0
    legs = {k: 0.0 for k in ("fl", "fr", "bl", "br")}
    tail = 0.0
    if anim == "idle":
        body_y += 0.4 * math.sin(phase)
        tail = 6 * math.sin(phase)
    elif anim == "move":
        gallop = math.sin(phase)
        body_y += 1.2 * abs(math.cos(phase))
        pitch = 6 * gallop
        legs = {"fl": 28 * gallop, "fr": 22 * gallop, "bl": -28 * gallop, "br": -22 * gallop}
        tail = 10 * gallop
    elif anim == "windup":
        body_y -= 2.0 + i
        pitch = -8 - 4 * i
        legs = {"fl": -10, "fr": -10, "bl": 18, "br": 18}
        jaw = 6.0
    elif anim == "attack":
        pitch, stretch, jaw = [(14, 1.12, 26.0), (10, 1.15, 30.0), (4, 1.04, 8.0)][i]
        body_y += [3.0, 2.0, 0.5][i]
        legs = {"fl": 50, "fr": 46, "bl": -40, "br": -36}
    elif anim == "hurt":
        pitch, body_y = (-14 + 6 * i, body_y - 1.0)
        jaw = 12.0
    tilt = rot_x(pitch)
    c = v(0, body_y, 0)
    prims.append(ellipsoid(c + tilt @ v(0, 0.5, 3.5 * stretch), (5.0, 5.6, 6.5), "main", rot=tilt, group="body", blend=2.0))
    prims.append(ellipsoid(c + tilt @ v(0, 0, -4.5 * stretch), (4.2, 4.6, 6.0), "main", rot=tilt, group="body", blend=2.0))
    prims.append(ellipsoid(c + tilt @ v(0, -2.6, 1.5), (3.6, 2.6, 7.0), "second", rot=tilt, group="belly", blend=1.0))
    ruff = c + tilt @ v(0, 3.0, 7.0 * stretch)
    prims.append(ellipsoid(ruff, (5.4, 4.6, 3.6), "second", rot=tilt @ rot_x(-20), group="ruff", blend=1.0))
    head = c + tilt @ v(0, 5.5, 11.0 * stretch)
    head_rot = tilt @ rot_x(-pitch * 0.5)
    prims.append(ellipsoid(head, (4.0, 3.8, 4.4), "main", rot=head_rot, group="head", blend=1.2))
    snout_tip = head + head_rot @ v(0, -1.6, 6.2)
    prims.append(capsule(head + head_rot @ v(0, -0.6, 2.0), snout_tip, 2.1, "main", rb=1.4, group="head", blend=1.2))
    prims.append(sphere(snout_tip + head_rot @ v(0, 0.3, 0.9), 0.9, "dark", group="nose"))
    jaw_rot = head_rot @ rot_x(jaw)
    prims.append(capsule(head + head_rot @ v(0, -2.4, 1.6), head + head_rot @ v(0, -2.4, 1.6) + jaw_rot @ v(0, -0.6, 4.6), 1.3, "second", rb=0.9, group="jaw"))
    for side in (-1, 1):
        prims.append(cone(head + head_rot @ v(side * 2.2, 2.6, -0.8), head + head_rot @ v(side * 2.8, 6.6, -1.6), 1.6, 0.2, "main", group=f"ear{side}"))
        prims.append(sphere(head + head_rot @ v(side * 2.1, 0.6, 3.4), 0.75, "gem", group=f"eye{side}"))
    for key, x, z in (("fl", 2.8, 6.5), ("fr", -2.8, 6.5), ("bl", 2.9, -6.5), ("br", -2.9, -6.5)):
        hip = c + tilt @ v(x, -1.0, z * stretch)
        swing = rot_x(legs[key])
        knee = hip + swing @ v(0, -6.0, 0.8 if z < 0 else -0.4)
        paw = knee + swing @ v(0, -5.6, 0.6)
        paw[1] = max(paw[1], 1.2)
        prims.append(capsule(hip, knee, 2.0, "main", rb=1.5, group=f"leg{key}", blend=0.8))
        prims.append(capsule(knee, paw, 1.4, "main", rb=1.2, group=f"leg{key}", blend=0.8))
        prims.append(ellipsoid(paw + v(0, 0, 0.8), (1.5, 1.1, 2.0), "second", group=f"leg{key}", blend=0.6))
    base = c + tilt @ v(0, 2.5, -10.0 * stretch)
    tip = base + rot_y(tail) @ v(0, 3.5, -7.5)
    prims.append(capsule(base, tip, 2.2, "main", rb=1.4, group="tail", blend=1.0))
    prims.append(ellipsoid(tip, (1.8, 1.8, 2.4), "second", group="tail", blend=1.0))
    return prims, []


def wisp(anim, i):
    n = ANIMS[anim][0]
    phase = 2 * math.pi * i / n
    bob = 2.0 * math.sin(phase)
    scale = 1.0
    if anim == "windup":
        scale = 1.15 + 0.1 * i
    elif anim == "attack":
        scale = [1.3, 0.9, 1.0][i]
    elif anim == "hurt":
        scale = 0.8
    c = v(0, 26 + bob, 0)
    prims = [sphere(c, 5.2 * scale, "gem", group="core", blend=2.0)]
    for k in range(5):
        a = k * 72 + 25 * math.sin(phase + k)
        d = rot_y(a) @ v(0, 0, 3.2 * scale)
        tip = c + d + v(0.0, 9.0 * scale + 2.0 * math.sin(phase * 2 + k), 0.0) + rot_y(a) @ v(0, 0, -1.5)
        prims.append(cone(c + d * 0.6, tip, 3.0 * scale, 0.3, "main", group="core", blend=2.5))
    prims.append(cone(c - v(0, 3.0, 0), c - v(0, 13.0 + bob, 0), 3.2 * scale, 0.3, "main", group="core", blend=2.5))
    for side in (-1, 1):
        prims.append(ellipsoid(c + v(side * 1.9, 0.6, 4.8 * scale), (0.8, 1.4, 0.5), "dark", group=f"eye{side}"))
    return prims, []


def golem(anim, i):
    n = ANIMS[anim][0]
    phase = 2 * math.pi * i / n
    y = 0.0
    lean, twist = 0.0, 0.0
    arm_r = dict(fwd=-10.0, out=12.0)
    arm_l = dict(fwd=-10.0, out=12.0)
    step = 0.0
    if anim == "idle":
        y = 0.8 * math.sin(phase)
    elif anim == "move":
        step = math.sin(phase)
        y = 1.5 * abs(math.cos(phase))
        twist = 6 * step
        arm_r["fwd"], arm_l["fwd"] = 18 * step, -18 * step
    elif anim == "windup":
        lean = -12 - 4 * i
        arm_r = dict(fwd=150 + 10 * i, out=10)
        arm_l = dict(fwd=150 + 10 * i, out=10)
    elif anim == "attack":
        lean = [24, 30, 18][i]
        y = [-4, -6, -3][i]
        arm_r = dict(fwd=[60, 30, 35][i], out=8)
        arm_l = dict(fwd=[60, 30, 35][i], out=8)
    elif anim == "windup_sweep":
        twist = -35 - 10 * i
        arm_r = dict(fwd=40, out=85)
    elif anim == "sweep":
        twist = [10, 45, 30][i]
        arm_r = dict(fwd=70, out=[60, 30, 20][i])
    elif anim == "hurt":
        lean = -10 + 5 * i
    upper = rot_x(lean) @ rot_y(twist)
    pelvis = v(0, 34 + y, 0)

    def up(p):
        return pelvis + upper @ np.asarray(p, np.float32)

    prims = [
        box(up(v(0, 20, 0)), (17, 15, 11), "main", rot=upper, round=5.0, group="torso", blend=1.0),
        box(up(v(0, 3, 0)), (13, 7, 9), "main", rot=upper, round=4.0, group="torso", blend=1.0),
        box(up(v(0, 41, 4)), (8, 7, 7), "main", rot=upper, round=3.0, group="head", blend=1.0),
        ellipsoid(up(v(-8, 34, -2)), (11, 4.5, 10), "second", rot=upper, group="moss", blend=1.5),
        ellipsoid(up(v(0, 47, 3)), (7, 3, 6), "second", rot=upper, group="moss_head", blend=1.0),
        box(up(v(0, 22, 11.2)), (4.5, 4.5, 0.6), "gem", rot=upper @ _rz(45), round=0.5, group="rune"),
    ]
    for side in (-1, 1):
        prims.append(box(up(v(side * 3.2, 42, 11.0)), (1.6, 1.0, 0.6), "gem", rot=upper, group=f"eye{side}"))
    for side, arm in ((-1, arm_r), (1, arm_l)):
        shoulder = up(v(side * 20, 30, 0))
        rot = upper @ rot_x(-arm["fwd"]) @ _rz(side * arm["out"])
        elbow = shoulder + rot @ v(0, -17, 0)
        fist = elbow + rot @ v(0, -15, 3)
        prims.append(sphere(shoulder, 8.5, "main", group=f"arm{side}", blend=1.5))
        prims.append(capsule(shoulder, elbow, 7.0, "main", rb=6.0, group=f"arm{side}", blend=1.5))
        prims.append(capsule(elbow, fist, 6.5, "main", rb=7.5, group=f"arm{side}", blend=1.5))
        prims.append(box(fist, (6.5, 6.0, 6.5), "main", rot=rot, round=3.0, group=f"arm{side}", blend=1.5))
        prims.append(ellipsoid(shoulder + v(0, 6, 0), (7, 3, 7), "second", group=f"armmoss{side}", blend=1.0))
    for side in (-1, 1):
        lift = max(0.0, side * step) * 5.0
        hip = pelvis + v(side * 9, -2, 0)
        foot = v(side * 10, 6 + lift, side * step * 6.0)
        prims.append(capsule(hip, foot, 8.0, "main", rb=7.0, group=f"leg{side}", blend=1.0))
        prims.append(box(foot - v(0, 3, -2), (8, 4, 10), "main", round=3.0, group=f"leg{side}", blend=1.0))
    return prims, []


CREATURES = {
    "slime": {"build": slime, "anims": ["idle", "move", "windup", "attack", "hurt"], "camera": (56, 48, 28, 44),
              "colors": {"main": "#5fae7a", "dark": "#1f3a2e", "white": "#f4fff6"}},
    "wolf": {"build": wolf, "anims": ["idle", "move", "windup", "attack", "hurt"], "camera": (88, 72, 44, 66),
             "colors": {"main": "#6a7a96", "second": "#c4cad6", "dark": "#22232c", "gem": "#ffcf4a"}},
    "wisp": {"build": wisp, "anims": ["idle", "move", "windup", "attack", "hurt"], "camera": (56, 72, 28, 66),
             "colors": {"main": "#5ec8ff", "gem": "#d8f6ff", "dark": "#163049"}},
    "golem": {"build": golem, "anims": ["idle", "move", "windup", "attack", "windup_sweep", "sweep", "hurt"], "camera": (176, 176, 88, 168),
              "colors": {"main": "#8a8f88", "second": "#5f8a3e", "gem": "#7ef0d0"}},
}


def camera_for(name: str) -> Camera:
    w, h, fx, fy = CREATURES[name]["camera"]
    return Camera(width=w, height=h, feet_x=fx, feet_y=fy)


class CreatureFrames:
    def __init__(self, name):
        self.name = name

    def __call__(self, anim, i):
        return CREATURES[self.name]["build"](anim, i)
