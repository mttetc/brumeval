from dataclasses import dataclass, field

import numpy as np

from sdf import box, capsule, cone, ellipsoid, rot_x, rot_y, sphere

L_UPPER, L_FORE = 6.0, 5.6
L_THIGH, L_SHIN = 8.4, 7.6
SIDES = {"l": 1.0, "r": -1.0}

BUILDS = {
    "child": dict(shoulder=4.2, hip=2.4, waist=3.4, chest=3.9, depth=0.72, arm=1.6, leg=2.1, head=(9.4, 9.0, 8.8), scale=0.74, hunch=0.0),
    "elder": dict(shoulder=4.8, hip=2.5, waist=4.0, chest=4.5, depth=0.7, arm=1.6, leg=2.1, head=(7.0, 6.7, 6.6), scale=0.97, hunch=14.0),
    "a": dict(shoulder=5.0, hip=2.5, waist=3.8, chest=4.7, depth=0.66, arm=1.75, leg=2.25, head=(7.3, 6.9, 6.8), scale=1.0, hunch=0.0),
    "b": dict(shoulder=4.4, hip=2.7, waist=3.3, chest=4.3, depth=0.70, arm=1.55, leg=2.1, head=(7.1, 6.8, 6.7), scale=1.0, hunch=0.0),
}


def v(*xyz) -> np.ndarray:
    return np.array(xyz, dtype=np.float32)


def unit(a) -> np.ndarray:
    a = np.asarray(a, np.float32)
    return a / max(float(np.linalg.norm(a)), 1e-6)


@dataclass
class Pose:
    pelvis_y: float = 18.0
    lean: float = 0.0
    twist: float = 0.0
    body_yaw: float = 0.0
    head_yaw: float = 0.0
    head_pitch: float = 0.0
    hands: dict = field(default_factory=lambda: {"l": v(6.4, 0.8, 1.2), "r": v(-6.4, 0.8, 1.2)})
    feet: dict = field(default_factory=lambda: {"l": v(2.6, 2.4, 0.3), "r": v(-2.6, 2.4, 0.3)})
    weapon_dir: np.ndarray = field(default_factory=lambda: v(-0.35, -0.55, 0.76))
    bow_draw: float = 0.0
    grip: float | None = None
    sheathed: bool = False
    sway: np.ndarray = field(default_factory=lambda: v(0.0, 0.0, 0.0))


def ik(root, target, l1, l2, pole):
    d = target - root
    dist = float(np.linalg.norm(d))
    direction = d / max(dist, 1e-4)
    dist = min(max(dist, 1e-3), (l1 + l2) * 0.999)
    along = (l1 * l1 + dist * dist - l2 * l2) / (2.0 * dist)
    h = np.sqrt(max(l1 * l1 - along * along, 0.0))
    perp = pole - direction * float(pole @ direction)
    perp = unit(perp) if np.linalg.norm(perp) > 1e-4 else unit(np.cross(direction, v(1, 0, 0)))
    joint = root + direction * along + perp * h
    return joint, root + direction * dist


class Rig:

    def __init__(self, build: dict, pose: Pose):
        self.build = build
        self.pose = pose
        s = build["scale"]
        self.s = s
        self.pelvis = v(0, pose.pelvis_y * s, 0)
        self.upper = rot_y(pose.body_yaw) @ rot_x(pose.lean + build["hunch"]) @ rot_y(pose.twist)
        self.lower = rot_y(pose.body_yaw)
        self.head_rot = self.upper @ rot_y(pose.head_yaw) @ rot_x(pose.head_pitch - build["hunch"] * 0.6)

        self.shoulder = {k: self.up(v(sd * build["shoulder"], 11.5, 0)) for k, sd in SIDES.items()}
        self.neck = self.up(v(0, 13.2, 0))
        self.head = self.neck + self.head_rot @ (v(0, 7.0, 0.4) * s)
        self.hip = {k: self.pelvis + self.lower @ (v(sd * build["hip"], -0.5, 0) * s) for k, sd in SIDES.items()}

        self.elbow, self.hand = {}, {}
        for k, sd in SIDES.items():
            target = self.up(pose.hands[k])
            pole = self.upper @ v(sd * 0.7, -0.2, -1.0)
            self.elbow[k], self.hand[k] = ik(self.shoulder[k], target, L_UPPER * s, L_FORE * s, pole)

        self.knee, self.ankle, self.toe = {}, {}, {}
        for k, sd in SIDES.items():
            target = self.lower @ (pose.feet[k] * s)
            pole = self.lower @ v(sd * 0.15, 0.0, 1.0)
            self.knee[k], self.ankle[k] = ik(self.hip[k], target, L_THIGH * s, L_SHIN * s, pole)
            forward = self.lower @ v(0, 0, 1)
            self.toe[k] = self.ankle[k] + forward * 2.6 * s - v(0, 1.3 * s, 0)

        self.weapon_dir = unit(self.upper @ pose.weapon_dir)

    def up(self, local) -> np.ndarray:
        return self.pelvis + self.upper @ (np.asarray(local, np.float32) * self.s)

    def at_head(self, local) -> np.ndarray:
        return self.head + self.head_rot @ (np.asarray(local, np.float32) * self.s)


def body(rig: Rig, mats: dict) -> list:
    b, s = rig.build, rig.s
    prims = []
    hx, hy, hz = (r * s for r in b["head"])
    prims.append(ellipsoid(rig.head, (hx, hy, hz), "skin", rot=rig.head_rot, group="head", blend=1.2))
    prims.append(ellipsoid(rig.at_head(v(0, -3.4, 1.3)), (hx * 0.68, hy * 0.5, hz * 0.66), "skin", rot=rig.head_rot, group="head", blend=1.2))
    prims.append(capsule(rig.neck - v(0, 1.0 * s, 0), rig.neck + rig.head_rot @ v(0, 2.6 * s, 0.2), 1.6 * s, "skin", group="neck"))

    waist = rig.up(v(0, -1.6, 0))
    chest = rig.up(v(0, 11.8, 0))
    prims.append(cone(waist, chest, b["waist"] * s, b["chest"] * s, mats["torso"], squash=(1.0, b["depth"]), group="torso", blend=1.0))
    prims.append(capsule(rig.shoulder["l"], rig.shoulder["r"], 2.0 * s, mats["torso"], group="torso", blend=1.0))
    prims.append(ellipsoid(rig.pelvis, (4.0 * s, 3.2 * s, 2.9 * s), mats["hips"], rot=rig.lower, group="torso", blend=1.0))

    for k in SIDES:
        prims.append(capsule(rig.shoulder[k], rig.elbow[k], b["arm"] * s, mats["upper_arm"], rb=b["arm"] * 0.9 * s, group=f"arm_{k}", blend=0.6))
        prims.append(capsule(rig.elbow[k], rig.hand[k], b["arm"] * 0.88 * s, mats["forearm"], rb=b["arm"] * 0.78 * s, group=f"arm_{k}", blend=0.6))
        prims.append(sphere(rig.hand[k], 1.55 * s, mats["hand"], group=f"arm_{k}", blend=0.5))
        prims.append(capsule(rig.hip[k], rig.knee[k], b["leg"] * s, mats["thigh"], rb=b["leg"] * 0.86 * s, group=f"leg_{k}", blend=0.6))
        prims.append(capsule(rig.knee[k], rig.ankle[k], b["leg"] * 0.84 * s, mats["shin"], rb=b["leg"] * 0.72 * s, group=f"leg_{k}", blend=0.6))
        prims.append(capsule(rig.ankle[k], rig.toe[k], 1.75 * s, mats["foot"], rb=1.45 * s, group=f"leg_{k}", blend=0.8))
    return prims


def _on_head(rig: Rig, x: float, y: float):
    hx, hy, hz = rig.build["head"]
    z = hz * np.sqrt(max(1.0 - (x / hx) ** 2 - (y / hy) ** 2, 0.0))
    normal = unit(v(x / hx**2, y / hy**2, z / hz**2))
    return rig.at_head(v(x, y, z)), rig.head_rot @ normal


def eyes(rig: Rig) -> list:
    result = [(*_on_head(rig, 2.7 * sd, -0.4), "eye") for sd in (1.0, -1.0)]
    result.append((*_on_head(rig, 0.0, -3.9), "mouth"))
    return result


def hair(rig: Rig, style: int, covered: bool = False) -> list:
    s = rig.s
    hx, hy, hz = rig.build["head"]
    cut_normal = rig.head_rot @ unit(v(0, -0.52, 0.86))
    cut_offset = float(cut_normal @ rig.head) + 2.7 * s
    prims = [
        ellipsoid(rig.at_head(v(0, 1.0, -0.6)), (hx + 0.6, hy + 0.5, hz + 0.7), "hair", rot=rig.head_rot,
                  group="hair", blend=1.0, clips=[(cut_normal, cut_offset)]),
    ]
    fringe = {0: (-2, -1, 0, 1, 2), 1: (0, 1, 2), 2: (-2, -1, 0, 1, 2), 3: (-2, 0, 2)}[style]
    for k in fringe:
        drop = 1.9 - abs(k) * 0.35 + (0.5 if k % 2 else 0.0)
        root = rig.at_head(v(k * 2.2, 6.0 - abs(k) * 0.4, 4.4 - abs(k) * 0.6))
        tip = rig.at_head(v(k * 2.6 + np.sign(k) * 0.4, drop, 6.3 - abs(k) * 0.9))
        prims.append(cone(root, tip, 2.0, 0.3, "hair", round=0.2, group="hair", blend=0.7))
    for sd in (1.0, -1.0):
        prims.append(ellipsoid(rig.at_head(v(sd * 6.3, -1.2, 2.2)), (1.5, 3.4, 1.8), "hair",
                               rot=rig.head_rot @ _rot_z(sd * 8), group="hair", blend=1.0))

    for k, (angle, height, length, tilt) in enumerate(() if covered else TUFTS[style]):
        a = np.radians(angle)
        base = v(np.sin(a) * (hx + 0.2), height, np.cos(a) * (hz + 0.2))
        prims.append(ellipsoid(rig.at_head(base), (1.1, length, 1.0), "hair",
                               rot=rig.head_rot @ rot_y(angle) @ rot_x(tilt) @ _rot_z(8 if k % 2 else -8),
                               group="hair", blend=0.7))

    sway = rig.pose.sway
    if style == 0 and not covered:
        for x, y, z, rx, rz in ((-5.0, 3.0, -4.0, -70, 40), (0.0, 4.5, -5.6, -75, 0), (5.0, 3.0, -4.0, -70, -40), (-2.6, 0.0, -6.6, -100, 15), (2.6, 0.0, -6.6, -100, -15)):
            prims.append(ellipsoid(rig.at_head(v(x, y, z)), (1.9, 3.4, 1.7), "hair",
                                   rot=rig.head_rot @ rot_x(rx) @ _rot_z(rz), group="hair", blend=0.9))
    elif style == 1:
        prims.append(ellipsoid(rig.at_head(v(-2.4, 3.8, 5.0)), (4.0, 2.1, 1.6), "hair",
                               rot=rig.head_rot @ _rot_z(-22) @ rot_x(-12), group="hair", blend=1.1))
        prims.append(ellipsoid(rig.at_head(v(0, -3.6, -3.8)), (6.4, 4.6, 3.8), "hair", rot=rig.head_rot, group="hair", blend=1.2))
    elif style == 2:
        tie = rig.at_head(v(0, 2.2, -7.2))
        prims.append(sphere(tie, 1.2 * s, "gold", group="tie"))
        p1 = tie + rig.head_rot @ v(0, -1.0, -1.6) * s + sway * 0.3
        p2 = p1 + v(0, -6.0, -1.2) * s + sway * 0.8
        p3 = p2 + v(0, -5.0, 0.2) * s + sway * 1.2
        prims.append(capsule(tie, p1, 2.0 * s, "hair", rb=2.2 * s, group="tail", blend=0.8))
        prims.append(capsule(p1, p2, 2.2 * s, "hair", rb=1.7 * s, group="tail", blend=0.8))
        prims.append(capsule(p2, p3, 1.7 * s, "hair", rb=0.7 * s, group="tail", blend=0.8))
    elif style == 3:
        top = rig.at_head(v(0, 1.5, -3.6))
        bottom = rig.at_head(v(0, -15.0, -4.8)) + sway * 1.2
        prims.append(cone(top, bottom, 6.6 * s, 5.4 * s, "hair", squash=(1.0, 0.42), group="hair", blend=1.2, round=0.4))
        for sd in (1.0, -1.0):
            a = rig.at_head(v(sd * 6.2, -1.5, 0.6))
            prims.append(capsule(a, a + v(sd * 0.4, -9.0, -0.6) * s + sway * 0.6, 1.7 * s, "hair", rb=1.0 * s, group="hair", blend=1.0))
    return prims


TUFTS = {
    0: ((70, -1.6, 2.4, 26), (110, -1.0, 2.2, 34), (150, -0.4, 2.4, 30), (210, -0.4, 2.4, 30), (250, -1.0, 2.2, 34),
        (290, -1.6, 2.4, 26)),
    1: ((75, -2.0, 2.6, 22), (285, -2.0, 2.6, 22), (130, -0.2, 2.2, 32), (230, -0.2, 2.2, 32)),
    2: ((80, -2.2, 2.6, 20), (280, -2.2, 2.6, 20), (120, 0.2, 2.0, 30), (240, 0.2, 2.0, 30)),
    3: ((85, -2.8, 2.8, 16), (275, -2.8, 2.8, 16)),
}


def _rot_z(deg):
    a = np.radians(deg)
    c, s_ = np.cos(a), np.sin(a)
    return np.array([[c, -s_, 0], [s_, c, 0], [0, 0, 1]], dtype=np.float32)


def headband(rig: Rig, material: str) -> list:
    s = rig.s
    hx, hy, hz = rig.build["head"]
    sway = rig.pose.sway
    knot = rig.at_head(v(1.2, 4.2, -hz - 0.6))
    return [
        ellipsoid(rig.at_head(v(0, 4.4, -0.2)), (hx + 0.95, 0.85, hz + 0.95), material, rot=rig.head_rot @ rot_x(-8), group="band"),
        sphere(knot, 1.1 * s, material, group="band_tail", blend=0.5),
        capsule(knot, knot + v(1.4, -5.2, -1.6) * s + sway * 1.4, 0.75 * s, material, rb=0.45 * s, group="band_tail", blend=0.5),
        capsule(knot, knot + v(3.0, -3.6, -2.2) * s + sway * 1.0, 0.7 * s, material, rb=0.4 * s, group="band_tail", blend=0.5),
    ]


def circlet(rig: Rig, material: str, gem: str) -> list:
    hx, hy, hz = rig.build["head"]
    return [
        ellipsoid(rig.at_head(v(0, 4.0, -0.1)), (hx + 0.85, 0.55, hz + 0.85), material, rot=rig.head_rot @ rot_x(-10), group="circlet"),
        sphere(rig.at_head(v(0, 4.3, hz + 0.9)), 0.9 * rig.s, gem, group="circlet_gem"),
    ]


def wizard_hat(rig: Rig, material: str, band: str) -> list:
    hx, hy, hz = rig.build["head"]
    base = rig.at_head(v(0, 4.6, -0.4))
    crown_top = rig.at_head(v(0, 13.0, -2.8))
    tip = rig.at_head(v(1.6, 16.6, -6.4))
    return [
        ellipsoid(base, (hx + 4.2, 0.75, hz + 4.0), material, rot=rig.head_rot @ rot_x(-6), group="hat", blend=0.4),
        cone(base, crown_top, hx + 1.2, 2.2, material, round=0.3, group="hat", blend=0.8),
        cone(crown_top, tip, 2.2, 0.3, material, round=0.2, group="hat", blend=0.8),
        cone(rig.at_head(v(0, 5.2, -0.5)), rig.at_head(v(0, 6.9, -0.8)), hx + 1.35, hx + 0.95, band, group="hat_band"),
    ]


def hood_up(rig: Rig, material: str) -> list:
    s = rig.s
    hx, hy, hz = rig.build["head"]
    opening = rig.head_rot @ unit(v(0, -0.2, 1.0))
    offset = float(opening @ rig.head) + 3.6 * s
    return [
        ellipsoid(rig.at_head(v(0, 1.4, -0.9)), (hx + 1.7, hy + 1.6, hz + 1.9), material, rot=rig.head_rot,
                  group="hood_up", blend=0.6, clips=[(opening, offset)]),
        cone(rig.at_head(v(0, 3.2, -6.4)), rig.at_head(v(0, -2.4, -11.2)) + rig.pose.sway * 0.6, 3.4, 0.35, material,
             round=0.2, group="hood_up", blend=0.8),
    ]


def outfit_lame(rig: Rig) -> tuple[dict, list]:
    s = rig.s
    mats = dict(torso="main", hips="second", upper_arm="main", forearm="skin", hand="leather", thigh="second", shin="leather", foot="leather")
    prims = [
        cone(rig.up(v(0, 3.5, 0)), rig.up(v(0, -4.2, 0)), 4.4 * s, 5.5 * s, "main", squash=(1.0, 0.8), group="tunic", round=0.3),
        cone(rig.up(v(0, 1.0, 0)), rig.up(v(0, 2.8, 0)), 5.15 * s, 5.0 * s, "leather", squash=(1.0, 0.8), group="belt"),
        box(rig.up(v(0, 1.9, 4.1)), (1.1 * s, 1.0 * s, 0.5 * s), "gold", rot=rig.upper, round=0.2, group="buckle"),
        cone(rig.up(v(0, -3.4, 0)), rig.up(v(0, -4.4, 0)), 5.45 * s, 5.6 * s, "cape", squash=(1.0, 0.8), group="hem"),
        ellipsoid(rig.shoulder["r"] + rig.upper @ v(-0.4, 0.9, 0) * s, (2.7 * s, 2.0 * s, 2.8 * s), "metal", rot=rig.upper, group="pauldron"),
        ellipsoid(rig.up(v(0, 12.6, -0.2)), (3.9 * s, 1.5 * s, 3.3 * s), "cape", rot=rig.upper, group="scarf", blend=0.6),
        capsule(rig.up(v(1.6, 12.4, -2.6)), rig.up(v(2.8, 6.0, -4.4)) + rig.pose.sway * 1.2, 1.2 * s, "cape", rb=0.9 * s, group="scarf", blend=0.6),
        capsule(rig.up(v(-3.4, 11.0, 3.3)), rig.up(v(3.6, 2.4, 4.0)), 0.75 * s, "leather", group="baldric"),
        capsule(rig.up(v(-3.4, 11.0, -3.1)), rig.up(v(3.6, 2.4, -3.8)), 0.75 * s, "leather", group="baldric"),
    ] + headband(rig, "cape")
    for k in SIDES:
        bracer = rig.elbow[k] + (rig.hand[k] - rig.elbow[k]) * 0.62
        prims.append(capsule(bracer, rig.hand[k] - (rig.hand[k] - rig.elbow[k]) * 0.12, 1.55 * s, "leather", group=f"arm_{k}", blend=0.4))
    return mats, prims


def outfit_arcaniste(rig: Rig) -> tuple[dict, list]:
    s = rig.s
    mats = dict(torso="main", hips="main", upper_arm="main", forearm="main", hand="skin", thigh="main", shin="dark", foot="leather")
    hem_shift = (rig.ankle["l"] + rig.ankle["r"]) / 2 - v(0, 0, 0)
    hem = v(float(hem_shift[0]) * 0.5, 2.6 * s, float(hem_shift[2]) * 0.5) + rig.pose.sway * 0.4
    prims = [
        cone(rig.up(v(0, 8.0, 0)), hem, 4.6 * s, 6.6 * s, "main", squash=(1.0, 0.82), group="robe", round=0.3),
        cone(hem + v(0, 1.3 * s, 0), hem - v(0, 0.2 * s, 0), 6.85 * s, 7.25 * s, "gold", squash=(1.0, 0.84), group="hem"),
        cone(rig.up(v(0, 9.0, 0)), rig.up(v(0, 13.2, 0)), 5.9 * s, 3.4 * s, "second", squash=(1.0, 0.8), group="mantle", round=0.3),
        cone(rig.up(v(0, 0.6, 0)), rig.up(v(0, 2.2, 0)), 4.35 * s, 4.3 * s, "gold", squash=(1.0, 0.8), group="sash"),
        box(rig.up(v(0, 6.0, 3.6)), (0.9 * s, 5.5 * s, 0.4 * s), "gold", rot=rig.upper, round=0.3, group="trim"),
    ] + wizard_hat(rig, "main", "gold")
    for k in SIDES:
        prims.append(cone(rig.elbow[k], rig.hand[k] - (rig.hand[k] - rig.elbow[k]) * 0.15, 1.6 * s, 2.5 * s, "main", group=f"arm_{k}", blend=0.4))
    return mats, prims


def outfit_chasseur(rig: Rig) -> tuple[dict, list]:
    s = rig.s
    mats = dict(torso="main", hips="second", upper_arm="main", forearm="skin", hand="leather", thigh="second", shin="leather", foot="leather")
    sway = rig.pose.sway
    prims = [
        cone(rig.up(v(0, 3.0, 0)), rig.up(v(0, -5.5, 0)), 4.3 * s, 5.2 * s, "main", squash=(1.0, 0.8), group="tunic", round=0.3),
        cone(rig.up(v(0, 1.0, 0)), rig.up(v(0, 2.6, 0)), 5.0 * s, 4.85 * s, "leather", squash=(1.0, 0.8), group="belt"),
        box(rig.up(v(1.6, 1.8, 3.9)), (0.9 * s, 0.8 * s, 0.4 * s), "metal", rot=rig.upper, round=0.2, group="buckle"),
        ellipsoid(rig.up(v(0, 13.0, -1.4)), (5.4 * s, 2.6 * s, 4.4 * s), "cape", rot=rig.upper, group="hood", blend=0.8),
        cone(rig.up(v(0, 12.6, -2.6)), rig.up(v(0, -1.0, -4.8)) + sway * 1.4, 4.8 * s, 6.2 * s, "cape", squash=(1.0, 0.2), group="cape", round=0.3),
        capsule(rig.up(v(-2.0, 13.4, -5.2)), rig.up(v(2.4, 4.4, -6.4)), 1.5 * s, "leather", group="quiver"),
    ]
    for t in (-0.6, 0.0, 0.6):
        prims.append(ellipsoid(rig.up(v(-2.4 + t, 15.0, -5.1)), (0.6 * s, 1.4 * s, 0.6 * s), "white", rot=rig.upper, group="fletch"))
    prims += hood_up(rig, "cape")
    mats["covered"] = True
    for k in SIDES:
        bracer = rig.elbow[k] + (rig.hand[k] - rig.elbow[k]) * 0.55
        prims.append(capsule(bracer, rig.hand[k] - (rig.hand[k] - rig.elbow[k]) * 0.1, 1.5 * s, "leather", group=f"arm_{k}", blend=0.4))
    return mats, prims


def outfit_clerc(rig: Rig) -> tuple[dict, list]:
    s = rig.s
    mats = dict(torso="white", hips="white", upper_arm="white", forearm="white", hand="skin", thigh="white", shin="white", foot="leather")
    hem_shift = (rig.ankle["l"] + rig.ankle["r"]) / 2
    hem = v(float(hem_shift[0]) * 0.5, 3.0 * s, float(hem_shift[2]) * 0.5) + rig.pose.sway * 0.4
    hem_band_top = hem + v(0, 1.6 * s, 0)
    prims = [
        cone(rig.up(v(0, 8.0, 0)), hem, 4.5 * s, 6.3 * s, "white", squash=(1.0, 0.82), group="robe", round=0.3),
        cone(hem_band_top, hem - v(0, 0.2 * s, 0), 6.55 * s, 6.95 * s, "main", squash=(1.0, 0.84), group="hem"),
        cone(rig.up(v(0, 9.6, 0)), rig.up(v(0, 13.0, 0)), 6.0 * s, 3.6 * s, "main", squash=(1.0, 0.82), group="mantle", round=0.3),
        cone(rig.up(v(0, 0.8, 0)), rig.up(v(0, 2.2, 0)), 4.4 * s, 4.35 * s, "gold", squash=(1.0, 0.8), group="sash"),
        ellipsoid(rig.up(v(0, 12.4, -2.4)), (5.6 * s, 2.8 * s, 3.4 * s), "main", rot=rig.upper @ rot_x(18), group="cowl", blend=0.8),
        ellipsoid(rig.up(v(0, 10.6, 4.35)), (1.4 * s, 1.4 * s, 0.45 * s), "gold", rot=rig.upper, group="emblem"),
    ] + circlet(rig, "gold", "gem")
    for sd in (1.0, -1.0):
        prims.append(capsule(rig.up(v(sd * 2.0, 12.0, 2.9)), rig.up(v(sd * 2.3, -8.0, 5.0)), 0.95 * s, "main", group="stole"))
        prims.append(capsule(rig.up(v(sd * 2.3, -8.0, 5.0)), rig.up(v(sd * 2.4, -9.6, 5.2)), 1.1 * s, "gold", group="stole"))
    for k in SIDES:
        prims.append(cone(rig.elbow[k], rig.hand[k] - (rig.hand[k] - rig.elbow[k]) * 0.15, 1.6 * s, 2.3 * s, "white", group=f"arm_{k}", blend=0.4))
    return mats, prims


OUTFITS = {"lame": outfit_lame, "arcaniste": outfit_arcaniste, "chasseur": outfit_chasseur, "clerc": outfit_clerc}


def build_body(job: str, build_id: str, hair_style: int, pose: Pose):
    return build_custom(OUTFITS[job], build_id, hair_style, pose)


def build_weapon(item: dict, build_id: str, pose: Pose):
    import weapons
    return weapons.build(item, Rig(BUILDS[build_id], pose)), []


def build(job: str, build_id: str, hair_style: int, pose: Pose, item: dict | None = None):
    import content
    import weapons
    prims, eye_points = build_body(job, build_id, hair_style, pose)
    item = item or content.weapon(content.job(job)["starting_weapon"])
    return prims + weapons.build(item, Rig(BUILDS[build_id], pose)), eye_points


def build_custom(outfit, build_id: str, hair_style: int, pose: Pose, kind: str = "none"):
    rig = Rig(BUILDS[build_id], pose)
    mats, prims = outfit(rig)
    prims = body(rig, mats) + prims + (hair(rig, hair_style, bool(mats.get("covered", False))) if hair_style >= 0 else [])
    return prims, eyes(rig)
