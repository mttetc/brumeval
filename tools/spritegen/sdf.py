from dataclasses import dataclass, field

import numpy as np


def _len(v):
    return np.sqrt(np.einsum("ij,ij->i", v, v))


def rot_y(deg: float) -> np.ndarray:
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], dtype=np.float32)


def rot_x(deg: float) -> np.ndarray:
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]], dtype=np.float32)


def rot_z(deg: float) -> np.ndarray:
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], dtype=np.float32)


def frame_from_axis(axis) -> np.ndarray:
    y = np.asarray(axis, dtype=np.float32)
    y = y / max(np.linalg.norm(y), 1e-6)
    helper = np.array([0, 0, 1], dtype=np.float32) if abs(y[2]) < 0.9 else np.array([1, 0, 0], dtype=np.float32)
    x = np.cross(helper, y)
    x /= np.linalg.norm(x)
    z = np.cross(x, y)
    return np.stack([x, y, z], axis=1)


@dataclass
class Prim:

    kind: str
    material: str
    params: dict = field(default_factory=dict)
    blend: float = 0.0
    group: str = ""
    clips: list = field(default_factory=list)

    def local(self, p: np.ndarray) -> np.ndarray:
        params = self.params
        if self.kind in ("ellipsoid", "box"):
            return (p - params["c"]) @ params["rot"]
        if self.kind in ("capsule", "cone"):
            return (p - params["a"]) @ frame_from_axis(params["b"] - params["a"])
        return p - params["c"]

    def distance(self, p: np.ndarray) -> np.ndarray:
        d = _DISPATCH[self.kind](p, **self.params)
        for normal, offset in self.clips:
            d = np.maximum(d, p @ np.asarray(normal, np.float32) - offset)
        return d


def sphere(c, r, material, **kw) -> Prim:
    return Prim("sphere", material, {"c": np.asarray(c, np.float32), "r": float(r)}, **kw)


def ellipsoid(c, radii, material, rot=None, **kw) -> Prim:
    rot = np.eye(3, dtype=np.float32) if rot is None else np.asarray(rot, np.float32)
    return Prim("ellipsoid", material, {"c": np.asarray(c, np.float32), "radii": np.asarray(radii, np.float32), "rot": rot}, **kw)


def capsule(a, b, ra, material, rb=None, **kw) -> Prim:
    rb = ra if rb is None else rb
    return Prim("capsule", material, {"a": np.asarray(a, np.float32), "b": np.asarray(b, np.float32), "ra": float(ra), "rb": float(rb)}, **kw)


def box(c, half, material, rot=None, round=0.0, **kw) -> Prim:
    rot = np.eye(3, dtype=np.float32) if rot is None else np.asarray(rot, np.float32)
    return Prim("box", material, {"c": np.asarray(c, np.float32), "half": np.asarray(half, np.float32), "rot": rot, "round": float(round)}, **kw)


def cone(a, b, ra, rb, material, squash=(1.0, 1.0), round=0.0, **kw) -> Prim:
    return Prim(
        "cone", material,
        {"a": np.asarray(a, np.float32), "b": np.asarray(b, np.float32), "ra": float(ra), "rb": float(rb),
         "squash": np.asarray(squash, np.float32), "round": float(round)},
        **kw,
    )


def _sphere(p, c, r):
    return _len(p - c) - r


def _ellipsoid(p, c, radii, rot):
    q = (p - c) @ rot
    k0 = _len(q / radii)
    k1 = _len(q / (radii * radii))
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)


def _capsule(p, a, b, ra, rb):
    pa = p - a
    ba = b - a
    h = np.clip((pa @ ba) / max(float(ba @ ba), 1e-6), 0.0, 1.0)
    return _len(pa - h[:, None] * ba) - (ra + (rb - ra) * h)


def _box(p, c, half, rot, round):
    q = np.abs((p - c) @ rot) - half + round
    outside = _len(np.maximum(q, 0.0))
    inside = np.minimum(q.max(axis=1), 0.0)
    return outside + inside - round


def _cone(p, a, b, ra, rb, squash, round):
    axis = b - a
    frame = frame_from_axis(axis)
    local = (p - a) @ frame
    local[:, 0] /= squash[0]
    local[:, 2] /= squash[1]
    h = float(np.linalg.norm(axis))
    x = np.sqrt(local[:, 0] ** 2 + local[:, 2] ** 2)
    y = local[:, 1]
    rba = rb - ra
    baba = h * h
    paba = y / h
    cax = np.maximum(0.0, x - np.where(paba < 0.5, ra, rb))
    cay = np.abs(paba - 0.5) - 0.5
    k = rba * rba + baba
    f = np.clip((rba * (x - ra) + paba * baba) / k, 0.0, 1.0)
    cbx = x - ra - f * rba
    cby = paba - f
    s = np.where((cbx < 0.0) & (cay < 0.0), -1.0, 1.0)
    d = s * np.sqrt(np.minimum(cax * cax + cay * cay * baba, cbx * cbx + cby * cby * baba))
    return d * min(float(squash.min()), 1.0) - round


_DISPATCH = {
    "sphere": _sphere,
    "ellipsoid": _ellipsoid,
    "capsule": _capsule,
    "box": _box,
    "cone": _cone,
}


def smin(a, b, k):
    if k <= 0.0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * h - k * h * (1.0 - h)


class Scene:

    def __init__(self, prims: list[Prim], materials: dict[str, int]):
        self.materials = materials
        groups: dict[str, list[Prim]] = {}
        for i, prim in enumerate(prims):
            key = prim.group or f"__{i}"
            groups.setdefault(key, []).append(prim)
        self.groups = list(groups.values())

    def evaluate(self, p: np.ndarray):
        best = np.full(len(p), 1e9, dtype=np.float32)
        mat = np.zeros(len(p), dtype=np.int32)
        grp = np.zeros(len(p), dtype=np.int32)
        for gi, group in enumerate(self.groups):
            d_group = None
            m_group = None
            m_best = None
            for prim in group:
                d = prim.distance(p).astype(np.float32)
                mid = self.materials[prim.material]
                if d_group is None:
                    d_group, m_group, m_best = d, np.full(len(p), mid, np.int32), d
                else:
                    closer = d < m_best
                    m_group = np.where(closer, mid, m_group)
                    m_best = np.minimum(m_best, d)
                    d_group = smin(d_group, d, prim.blend)
            closer = d_group < best
            best = np.where(closer, d_group, best)
            mat = np.where(closer, m_group, mat)
            grp = np.where(closer, gi, grp)
        return best, mat, grp

    def distance(self, p: np.ndarray) -> np.ndarray:
        return self.evaluate(p)[0]

    def local(self, p: np.ndarray):
        prims = [prim for group in self.groups for prim in group]
        best = np.full(len(p), 1e9, dtype=np.float32)
        owner = np.zeros(len(p), dtype=np.int32)
        for i, prim in enumerate(prims):
            d = prim.distance(p)
            closer = d < best
            best = np.where(closer, d, best)
            owner = np.where(closer, i, owner)
        coords = np.zeros_like(p)
        for i in np.unique(owner):
            sel = owner == i
            coords[sel] = prims[int(i)].local(p[sel])
        return coords, owner
