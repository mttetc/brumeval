"""Modèles d'armes : la forme de chaque arme équipable, en primitives SDF.

Une arme du jeu est une entrée de content/weapons.json : sa famille (gestes, prise en main,
emplacement une fois rangée, voir content/weapon_families.json) et son "model", la forme
décrite par un type de modèle connu ici (MODELS) et ses paramètres (longueur de lame,
courbure, forme de la tête...).

L'arme est rendue sur sa propre planche, avec la même pose et la même caméra que le corps,
et la profondeur de chaque pixel : le jeu superpose les deux couches pixel par pixel. Un
sabre ramassé se voit donc dans chaque geste, devant ou derrière le bras selon la pose.

Ajouter une arme : une entrée dans content/weapons.json, rien ici.
Ajouter un type de modèle (fléau, dague, katar, lance, livre, baguette...) : une classe
WeaponModel enregistrée dans MODELS. Elle dit comment l'arme se pose dans une main
(`prims`) et où est son milieu (`balance`) ; rangée et posée au sol, elle suit les versions
génériques, qu'un modèle remplace s'il le faut (le fourreau d'une épée, l'arc dans le dos).

Unités : un pixel du sprite. `axis` est l'axe de l'arme (du pommeau vers la pointe), `hand`
le centre de la main qui la tient. Les tailles visent la lisibilité d'OT2 : une arme se lit
à sa silhouette (tête de masse massive, lame longue avec son reflet d'un pixel).
"""

import numpy as np

import content
from sdf import box, capsule, cone, ellipsoid, frame_from_axis, rot_y, rot_z, sphere

# Emplacements de rangement (champ "sheath" d'une famille), dans le repère du haut du corps
# relatif au bassin. anchor : point d'attache ; axis : sens de l'arme rangée (du pommeau
# vers la pointe) ; hold : "grip" si elle y pend par la poignée, "center" si elle y est
# sanglée en son milieu.
SLOTS = {
    "hip_left": dict(anchor=(4.6, 1.6, 1.6), axis=(0.12, -0.5, -0.86), hold="grip"),
    "belt_back": dict(anchor=(-3.6, 1.6, -2.6), axis=(0.08, -1.0, -0.12), hold="grip"),
    "back": dict(anchor=(0.0, 6.5, -3.4), axis=(-0.5, 0.86, -0.04), hold="center"),
}


def _v(*xyz):
    return np.array(xyz, dtype=np.float32)


def _unit(a):
    a = np.asarray(a, np.float32)
    return a / max(float(np.linalg.norm(a)), 1e-6)


def _frame(axis, side):
    """Base dont y suit `axis` et x suit `side` (redressé perpendiculaire) : le plat de la
    lame reste dans le même plan le long d'une lame courbe."""
    y = _unit(axis)
    x = np.asarray(side, np.float32) - y * float(np.dot(side, y))
    x = _unit(x) if np.linalg.norm(x) > 1e-4 else frame_from_axis(y)[:, 0]
    z = np.cross(x, y)
    return np.stack([x, y, z], axis=1)


class WeaponModel:
    """Un type de modèle d'arme (voir le haut du fichier)."""

    def prims(self, hand, axis, m: dict, s: float, grip: float | None = None) -> list:
        """L'arme tenue : `hand` centre de la main, `axis` du pommeau vers la pointe.
        `grip` : où la main tient une arme longue (None = prise habituelle)."""
        raise NotImplementedError

    def balance(self, m: dict) -> float:
        """Distance de la main au milieu de l'arme, le long de son axe."""
        return 0.0

    def held(self, rig, m: dict) -> list:
        return self.prims(rig.hand["r"], rig.weapon_dir, m, rig.s, rig.pose.grip)

    def sheathed(self, rig, m: dict, slot: dict) -> list:
        axis = _unit(rig.upper @ _v(*slot["axis"]))
        anchor = rig.up(_v(*slot["anchor"]))
        hand = anchor - axis * self.balance(m) * rig.s if slot["hold"] == "center" else anchor
        return self.prims(hand, axis, m, rig.s)

    def ground_axis(self, m: dict):
        """Axe de l'arme couchée au sol (le long de x, à peine relevée)."""
        return _unit(_v(1.0, 0.03, 0.0))

    def ground_height(self, m: dict) -> float:
        return 1.0

    def on_ground(self, m: dict) -> list:
        """L'arme posée au sol (butin), son milieu sur le pied du sprite."""
        axis = self.ground_axis(m)
        return self.prims(_v(0.0, self.ground_height(m), 0.0) - axis * self.balance(m), axis, m, 1.0)


def _hilt(hand, d, m: dict, s: float):
    """Poignée, pommeau et garde d'une épée ; renvoie aussi le point de départ de la lame."""
    f = frame_from_axis(d)
    edge = f[:, 0]
    grip = float(m.get("grip", 3.6))
    prims = [capsule(hand - d * grip * 0.55 * s, hand + d * grip * 0.45 * s, 0.8 * s, "leather", group="weapon")]
    pommel = hand - d * (grip * 0.55 + 0.7) * s
    if m.get("pommel", "ball") == "ring":
        prims.append(ellipsoid(pommel, (1.1 * s, 1.1 * s, 0.45 * s), "gold", rot=f, group="weapon"))
    else:
        prims.append(sphere(pommel, 1.0 * s, "gold", group="weapon"))
    guard_at = hand + d * (grip * 0.45 + 0.5) * s
    guard = m.get("guard", "bar")
    if guard == "disc":
        prims.append(ellipsoid(guard_at, (1.7 * s, 0.45 * s, 1.5 * s), "gold", rot=f, group="weapon"))
    elif guard == "cross":
        prims.append(box(guard_at, (3.0 * s, 0.55 * s, 0.7 * s), "gold", rot=f, round=0.25, group="weapon"))
        for sd in (1.0, -1.0):
            prims.append(sphere(guard_at + edge * sd * 3.0 * s, 0.75 * s, "gold", group="weapon"))
    else:
        prims.append(box(guard_at, (2.4 * s, 0.5 * s, 0.65 * s), "gold", rot=f, round=0.2, group="weapon"))
    return prims, guard_at + d * 0.5 * s


class Sword(WeaponModel):
    """Épée, sabre, katana, épée courte : poignée, garde, lame droite ou courbe."""

    def prims(self, hand, axis, m, s, grip=None):
        return _sword(hand, axis, m, s)

    def balance(self, m):
        return (float(m.get("blade", 15.0)) - float(m.get("grip", 3.6))) * 0.5

    def sheathed(self, rig, m, slot):
        """Au fourreau : la poignée dépasse, le fourreau prend la place de la lame (la courbe
        d'un sabre se devine encore)."""
        axis = _unit(rig.upper @ _v(*slot["axis"]))
        hand, s = rig.up(_v(*slot["anchor"])), rig.s
        prims, start = _hilt(hand, axis, m, s)
        edge = frame_from_axis(axis)[:, 0]
        blade, curve = float(m.get("blade", 15.0)), float(m.get("curve", 0.0))
        pieces = 5
        for i in range(pieces):
            t0, t1 = i / pieces, (i + 1) / pieces
            p0 = start + axis * (t0 * blade * s) + edge * (curve * blade * t0 * t0 * s)
            p1 = start + axis * (t1 * blade * s) + edge * (curve * blade * t1 * t1 * s)
            prims.append(capsule(p0, p1, 1.05 * s, "leather", group="weapon"))
        tip = start + axis * (blade * s) + edge * (curve * blade * s)
        prims.append(capsule(tip - axis * 1.2 * s, tip + axis * 0.6 * s, 1.15 * s, "gold", group="weapon"))
        prims.append(capsule(start, start + axis * 0.9 * s, 1.2 * s, "gold", group="weapon"))
        return prims


def _sword(hand, d, m: dict, s: float) -> list:
    """Épée, sabre : poignée, garde, lame (droite ou courbe) et pointe."""
    edge = frame_from_axis(d)[:, 0]
    blade, half_w, curve = float(m.get("blade", 15.0)), float(m.get("width", 0.9)), float(m.get("curve", 0.0))
    prims, start = _hilt(hand, d, m, s)
    # Lame en tronçons le long d'une courbe : un sabre s'incurve vers le dos de la lame.
    pieces = 7
    for i in range(pieces):
        t0, t1 = i / pieces, (i + 1) / pieces
        p0 = start + d * (t0 * blade * s) + edge * (curve * blade * t0 * t0 * s)
        p1 = start + d * (t1 * blade * s) + edge * (curve * blade * t1 * t1 * s)
        width = half_w * (1.0 - 0.18 * t1)
        prims.append(box((p0 + p1) / 2, (width * s, float(np.linalg.norm(p1 - p0)) * 0.5 + 0.12, 0.3 * s), "blade",
                         rot=_frame(p1 - p0, edge), round=0.12, group="weapon"))
    tip_dir = _unit(d + edge * (2.0 * curve))
    tip = start + d * (blade * s) + edge * (curve * blade * s)
    prims.append(cone(tip, tip + tip_dir * 2.2 * s, half_w * 0.85 * s, 0.05, "blade", squash=(1.0, 0.35), group="weapon"))
    return prims


class Mace(WeaponModel):
    """Masse : manche, bague, et une tête lourde (à ailettes, à pointes ou ronde)."""

    def prims(self, hand, axis, m, s, grip=None):
        return _mace(hand, axis, m, s)

    def balance(self, m):
        return float(m.get("shaft", 11.0)) * 0.45

    def ground_axis(self, m):
        # Le manche repose au sol, la tête relevée de son propre rayon.
        shaft, head = float(m.get("shaft", 11.0)), float(m.get("head_size", 2.6))
        return _unit(_v(1.0, (head - 0.9) / shaft, 0.0))

    def ground_height(self, m):
        return 0.9


def _mace(hand, d, m: dict, s: float) -> list:
    """Masse : manche, bague, et une tête lourde qui se lit de loin (à ailettes, à pointes
    ou ronde cerclée)."""
    f = frame_from_axis(d)
    shaft, r = float(m.get("shaft", 11.0)), float(m.get("head_size", 2.6))
    head = hand + d * (shaft - 1.2) * s
    prims = [
        capsule(hand - d * 2.4 * s, hand + d * (shaft - 2.5) * s, 0.8 * s, "wood", group="weapon"),
        capsule(hand - d * 1.6 * s, hand + d * 1.6 * s, 0.95 * s, "leather", group="weapon"),
        sphere(hand - d * 2.8 * s, 0.95 * s, "metal", group="weapon"),
        capsule(head - d * (r + 0.4) * s, head - d * (r - 0.6) * s, 1.15 * s, "gold", group="weapon"),
        sphere(head, r * s, "metal", group="mace_head", blend=0.4),
    ]
    kind = m.get("head", "flanged")
    if kind == "flanged":
        for ang in range(0, 360, 60):
            out = f @ (rot_y(ang) @ _v(1, 0, 0))
            prims.append(box(head + out * r * 0.75 * s, (r * 0.42 * s, r * 0.95 * s, 0.38 * s), "metal",
                             rot=f @ rot_y(ang), round=0.2, group="mace_head", blend=0.3))
    elif kind == "spiked":
        for ang in range(0, 360, 72):
            for tilt in (-0.55, 0.0, 0.55):
                out = _unit(f @ (rot_y(ang + tilt * 36) @ _v(1, tilt, 0)))
                prims.append(cone(head + out * r * 0.8 * s, head + out * (r + 1.6) * s, 0.6 * s, 0.05, "metal", group="mace_head"))
        prims.append(cone(head + d * r * 0.8 * s, head + d * (r + 1.8) * s, 0.65 * s, 0.05, "metal", group="mace_head"))
    else:
        prims.append(capsule(head - d * 0.5 * s, head + d * 0.5 * s, (r + 0.35) * s, "gold", group="mace_head"))
    return prims


class Staff(WeaponModel):
    """Bâton : long fût, tête à gemme sertie ou crosse. Tenu au tiers bas, ou plus haut pour
    le planter au sol (le geste donne alors sa prise)."""

    GRIP = 10.0

    def prims(self, hand, axis, m, s, grip=None):
        return _staff(hand, axis, m, s, grip or self.GRIP)

    def balance(self, m):
        return float(m.get("length", 28.0)) * 0.5 - self.GRIP

    def ground_axis(self, m):
        return _unit(_v(1.0, 0.06, 0.0))


def _staff(hand, d, m: dict, s: float, grip: float) -> list:
    """Bâton : long fût, tête à gemme sertie ou crosse. `grip` : distance de la main au pied
    du bâton (on le tient plus haut pour le planter au sol)."""
    length = float(m.get("length", 28.0))
    low, high = hand - d * grip * s, hand + d * (length - grip) * s
    prims = [
        capsule(low, high, 0.8 * s, "wood", group="weapon"),
        capsule(high - d * 0.8 * s, high + d * 0.4 * s, 1.2 * s, "gold", group="weapon"),
        capsule(low - d * 0.6 * s, low + d * 0.4 * s, 1.0 * s, "metal", group="weapon"),
    ]
    if m.get("head", "gem") == "gem":
        gem = high + d * 2.4 * s
        prims.append(ellipsoid(gem, (1.8 * s, 2.4 * s, 1.8 * s), "gem", rot=frame_from_axis(d), group="gem"))
        for sd in (1.0, -1.0):
            side = frame_from_axis(d)[:, 0] * sd
            prims.append(capsule(high, gem + side * 1.9 * s + d * 1.6 * s, 0.4 * s, "gold", group="weapon"))
    else:
        side = frame_from_axis(d)[:, 0]
        top = high + d * 2.5 * s
        prims.append(capsule(high, top, 0.8 * s, "wood", group="weapon"))
        prims.append(capsule(top, top + side * 3.0 * s - d * 0.5 * s, 0.8 * s, "wood", group="weapon"))
        prims.append(capsule(top + side * 3.0 * s - d * 0.5 * s, top + side * 3.2 * s - d * 2.6 * s, 0.75 * s, "wood", group="weapon"))
    return prims


class Bow(WeaponModel):
    """Arc : tenu dans la main gauche ; la corde suit la main droite quand il est bandé."""

    def held(self, rig, m):
        up = _unit(np.cross(np.cross(rig.weapon_dir, rig.upper @ _v(0, 1, 0)), rig.weapon_dir))
        if float(up @ _v(0, 1, 0)) < 0:
            up = -up
        draw = rig.pose.bow_draw
        return _bow(rig.hand["l"], rig.weapon_dir, up, draw, rig.hand["r"] if draw > 0.2 else None, m, rig.s)

    def sheathed(self, rig, m, slot):
        """En travers du dos, les branches le long de l'emplacement, la corde contre le buste."""
        up = _unit(rig.upper @ _v(*slot["axis"]))
        return _bow(rig.up(_v(*slot["anchor"])), _unit(rig.upper @ _v(0, 0, 1)), up, 0.0, None, m, rig.s)

    def on_ground(self, m):
        # À plat, les branches le long de x comme les autres armes, le ventre vers +z.
        return _bow(_v(0.0, 0.9, 0.0), _v(0, 0, 1), _v(1, 0, 0), 0.0, None, m, 1.0)


def _bow(hand, aim, up, draw: float, nock_at, m: dict, s: float) -> list:
    """Branches le long de `up`, ventre vers `aim` ; `nock_at` : main qui bande la corde."""
    half = float(m.get("length", 9.5))
    recurve = float(m.get("recurve", 0.0))
    pts = []
    for t in np.linspace(-1.0, 1.0, 9):
        bend = (t * t) * 2.6 - recurve * max(abs(t) - 0.7, 0.0) * 6.0
        pts.append(hand + up * (t * half * s) - aim * (bend * s) + aim * 0.6 * s)
    prims = [capsule(pts[i], pts[i + 1], 0.75 * s, "wood", rb=0.7 * s, group="bow") for i in range(len(pts) - 1)]
    prims.append(capsule(hand - up * 1.5 * s, hand + up * 1.5 * s, 1.0 * s, "leather", group="bow"))
    for tip in (pts[0], pts[-1]):
        prims.append(sphere(tip, 0.75 * s, "gold", group="bow"))
    top, bottom = pts[0], pts[-1]
    nock = nock_at if nock_at is not None else (top + bottom) / 2
    prims.append(capsule(top, nock, 0.28 * s, "white", group="string"))
    prims.append(capsule(nock, bottom, 0.28 * s, "white", group="string"))
    if nock_at is not None:
        prims.append(capsule(nock, hand + aim * 3.5 * s, 0.35 * s, "wood", group="arrow"))
        prims.append(cone(hand + aim * 3.5 * s, hand + aim * 5.0 * s, 0.6 * s, 0.05, "metal", group="arrow"))
    return prims


# Types de modèles connus : le champ "kind" du "model" d'une arme.
MODELS: dict[str, WeaponModel] = {"sword": Sword(), "mace": Mace(), "staff": Staff(), "bow": Bow()}


def build(item: dict, rig) -> list:
    """L'arme `item` (une entrée de content/weapons.json) sur ce pantin : en main, ou rangée
    à l'emplacement de sa famille si la pose le dit."""
    model = MODELS[item["model"]["kind"]]
    if rig.pose.sheathed:
        slot = SLOTS[content.families()[item["family"]]["sheath"]]
        return model.sheathed(rig, item["model"], slot)
    return model.held(rig, item["model"])


def ground(item: dict) -> list:
    """L'arme `item` posée au sol (butin)."""
    return MODELS[item["model"]["kind"]].on_ground(item["model"])


def check() -> None:
    """Chaque arme du contenu a un type de modèle connu et une famille au rangement connu."""
    for item in content.weapons():
        assert item["model"]["kind"] in MODELS, f"{item['id']} : type de modèle inconnu {item['model']['kind']}"
        family = content.families().get(item["family"])
        assert family, f"{item['id']} : famille inconnue {item['family']}"
        assert family["sheath"] in SLOTS, f"{family['id']} : emplacement inconnu {family['sheath']}"
