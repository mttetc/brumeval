"""Habitants du village : tenues civiles sur le même pantin que les héros."""

from anims import pose_for
from humanoid import SIDES, build_custom, capsule, cone, ellipsoid, v, box, sphere

ANIM_LIST = ["idle", "walk"]


def miller(rig):
    s = rig.s
    mats = dict(torso="main", hips="second", upper_arm="main", forearm="main", hand="skin", thigh="second", shin="second", foot="leather")
    prims = [
        cone(rig.up(v(0, 4.0, 0)), rig.up(v(0, -3.0, 0)), 4.4 * s, 5.0 * s, "main", squash=(1.0, 0.8), group="shirt", round=0.3),
        box(rig.up(v(0, -1.5, 3.7)), (3.4 * s, 6.5 * s, 0.4 * s), "white", rot=rig.upper, round=0.5, group="apron"),
        ellipsoid(rig.at_head(v(0, 4.6, -0.6)), (7.6 * s, 2.6 * s, 7.6 * s), "cape", rot=rig.head_rot, group="cap"),
    ]
    return mats, prims


def innkeeper(rig):
    s = rig.s
    mats = dict(torso="second", hips="main", upper_arm="white", forearm="skin", hand="skin", thigh="main", shin="main", foot="leather")
    hem = (rig.ankle["l"] + rig.ankle["r"]) / 2 * v(0.5, 0, 0.5) + v(0, 2.8 * s, 0) + rig.pose.sway * 0.4
    prims = [
        cone(rig.up(v(0, 1.0, 0)), hem, 4.0 * s, 6.6 * s, "main", squash=(1.0, 0.85), group="dress", round=0.3),
        box(rig.up(v(0, -5.0, 4.4)), (3.0 * s, 6.0 * s, 0.4 * s), "white", rot=rig.upper @ _tilt(), round=0.6, group="apron"),
        ellipsoid(rig.at_head(v(0, 3.8, -1.2)), (7.9 * s, 4.0 * s, 7.6 * s), "cape", rot=rig.head_rot, group="scarf"),
    ]
    return mats, prims


def smith(rig):
    s = rig.s
    mats = dict(torso="main", hips="second", upper_arm="main", forearm="skin", hand="dark", thigh="second", shin="leather", foot="leather")
    prims = [
        cone(rig.up(v(0, 3.5, 0)), rig.up(v(0, -3.0, 0)), 4.3 * s, 4.9 * s, "main", squash=(1.0, 0.8), group="shirt", round=0.3),
        box(rig.up(v(0, 0.0, 3.5)), (3.4 * s, 9.5 * s, 0.45 * s), "leather", rot=rig.upper @ _tilt(), round=0.6, group="apron"),
    ]
    for k in SIDES:
        prims.append(capsule(rig.elbow[k] + (rig.hand[k] - rig.elbow[k]) * 0.6, rig.hand[k], 1.6 * s, "dark", group=f"arm_{k}", blend=0.4))
    return mats, prims


def child(rig):
    s = rig.s
    mats = dict(torso="main", hips="second", upper_arm="main", forearm="skin", hand="skin", thigh="second", shin="skin", foot="leather")
    prims = [cone(rig.up(v(0, 4.0, 0)), rig.up(v(0, -3.5, 0)), 4.4 * s, 5.0 * s, "main", squash=(1.0, 0.8), group="shirt", round=0.3)]
    return mats, prims


def elder(rig):
    s = rig.s
    mats = dict(torso="main", hips="main", upper_arm="main", forearm="main", hand="skin", thigh="second", shin="second", foot="leather")
    prims = [
        cone(rig.up(v(0, 9.0, 0)), rig.up(v(0, -9.0, 0)), 4.7 * s, 6.0 * s, "main", squash=(1.0, 0.82), group="coat", round=0.3),
        cone(rig.up(v(0, 0.6, 0)), rig.up(v(0, 2.0, 0)), 4.9 * s, 4.9 * s, "leather", squash=(1.0, 0.82), group="belt"),
        ellipsoid(rig.at_head(v(0, -4.6, 3.2)), (4.2 * s, 4.0 * s, 3.0 * s), "white", rot=rig.head_rot, group="beard", blend=0.6),
        cone(rig.at_head(v(0, 4.2, -0.4)), rig.at_head(v(0, 6.6, -0.4)), 11.0 * s, 4.4 * s, "second", squash=(1.0, 1.0), group="hat", round=0.4),
    ]
    return mats, prims


def _tilt():
    from sdf import rot_x
    return rot_x(-6)


NPCS = {
    "villager_m": {"outfit": miller, "build": "a", "hair": 0, "colors": {"main": "#d9c9a3", "second": "#6b5540", "cape": "#e6dfcf", "hair": "#7d6a5a", "skin": "#e2a77c"}},
    "villager_f": {"outfit": innkeeper, "build": "b", "hair": 2, "colors": {"main": "#8c3b3b", "second": "#4a3a5c", "cape": "#d9b36c", "hair": "#a8462c", "white": "#efe9dc"}},
    "villager_f2": {"outfit": smith, "build": "b", "hair": 1, "colors": {"main": "#4f5a63", "second": "#4a3d31", "hair": "#2d3048", "skin": "#c48a5c", "dark": "#2b2a30"}},
    "child": {"outfit": child, "build": "child", "hair": 0, "colors": {"main": "#d4a83a", "second": "#5a6b8c", "hair": "#d6ab55", "skin": "#f0c6a3"}},
    "elder": {"outfit": elder, "build": "elder", "hair": 0, "colors": {"main": "#5d6b52", "second": "#8a7350", "hair": "#d8d8dc", "white": "#e8e8ec"}},
}


class NpcFrames:
    def __init__(self, name):
        self.name = name

    def __call__(self, anim, i):
        spec = NPCS[self.name]
        return build_custom(spec["outfit"], spec["build"], spec["hair"], pose_for(anim, i, "none"), "none")
