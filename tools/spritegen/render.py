from dataclasses import dataclass

import numpy as np

from sdf import Scene, rot_y

MATERIALS = {
    "none": 0, "skin": 1, "hair": 2, "eye": 3, "main": 4, "second": 5, "leather": 6,
    "metal": 7, "gold": 8, "cape": 9, "wood": 10, "white": 11, "gem": 12, "dark": 13,
    "blade": 14, "accent": 15,
}
SHINY = {MATERIALS[m] for m in ("metal", "gold", "gem", "blade")}
SHEEN = {MATERIALS["hair"]: 0.80}

SHADE_RULES = {
    "default": (0.66, 0.34, -0.12),
    "skin": (0.62, 0.22, -1.1),
    "hair": (0.74, 0.36, -0.10),
    "white": (0.60, 0.28, -0.20),
}

SURFACE = {
    "hair": {"count": 22, "wobble": 2.4, "crease": 0.45, "from": 99.0, "fade": 1.0},
    "main": {"count": 13, "wobble": 1.6, "crease": 0.55, "from": 16.0, "fade": 8.0},
    "white": {"count": 13, "wobble": 1.6, "crease": 0.55, "from": 16.0, "fade": 8.0},
    "cape": {"count": 11, "wobble": 1.8, "crease": 0.5, "from": 99.0, "fade": 1.0},
    "second": {"count": 10, "wobble": 1.3, "crease": 0.6, "from": 12.0, "fade": 6.0},
}
TEXTURE = {
    "main": (0.62, 0.22, 0.36),
    "second": (0.7, 0.25, 0.34),
    "cape": (0.6, 0.22, 0.36),
    "white": (0.62, 0.22, 0.3),
    "dark": (0.7, 0.25, 0.3),
    "leather": (0.9, 0.5, 0.36),
    "hair": (1.1, 0.45, 0.24),
    "metal": (0.8, 0.8, 0.2),
}
CAST_SHADOW = {"hair": ("skin", 1)}
LINE_SKIP = {"none", "eye"}
LINE_EPSILON = 0.35

EYE_SMALL = ((0,), (3,))
EYE_LARGE = ((0, 0), (5, 3), (2, 2))
EYE_WHITE_TONE = 4
BROW_TONE = 1
BROW_LIFT = 3
MOUTH_TONE = 1

LIGHT_VIEW = np.array([-0.55, 0.70, 0.55], dtype=np.float32)
LIGHT_VIEW /= np.linalg.norm(LIGHT_VIEW)


UNITS_PER_METER = 32.0
DENSITY = 1.5
CHARACTER_FRAME = (64, 72, 32.0, 66.0)


@dataclass
class Camera:
    width: int = 64
    height: int = 72
    feet_x: float = 32.0
    feet_y: float = 66.0
    elevation: float = 22.0
    density: float = 1.0

    @classmethod
    def scaled(cls, width, height, feet_x, feet_y, density: float = DENSITY, **kw):
        return cls(int(round(width * density)), int(round(height * density)), feet_x * density, feet_y * density, density=density, **kw)

    @classmethod
    def character(cls):
        return cls.scaled(*CHARACTER_FRAME)

    @property
    def pixels_per_meter(self) -> float:
        return UNITS_PER_METER * self.density

    def basis(self):
        e = np.radians(self.elevation)
        right = np.array([1.0, 0.0, 0.0], np.float32)
        up = np.array([0.0, np.cos(e), -np.sin(e)], np.float32)
        to_camera = np.array([0.0, np.sin(e), np.cos(e)], np.float32)
        return right, up, to_camera


@dataclass
class Frame:
    material: np.ndarray
    tone: np.ndarray
    alpha: np.ndarray
    depth: np.ndarray


def _march(scene: Scene, origins, direction, t_max, steps=80):
    n = len(origins)
    t = np.zeros(n, np.float32)
    hit = np.zeros(n, bool)
    active = np.arange(n)
    for _ in range(steps):
        if len(active) == 0:
            break
        p = origins[active] + direction[None, :] * t[active, None]
        d = scene.distance(p)
        done = d < 0.02
        hit[active[done]] = True
        t[active] += np.where(done, 0.0, np.maximum(d * 0.8, 0.01))
        keep = ~done & (t[active] < t_max)
        active = active[keep]
    return t, hit


def _normals(scene: Scene, p):
    e = 0.05
    n = np.zeros_like(p)
    for axis in range(3):
        offset = np.zeros(3, np.float32)
        offset[axis] = e
        n[:, axis] = scene.distance(p + offset) - scene.distance(p - offset)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)


def render(scene: Scene, facing_deg: float, camera: Camera, eyes=(), shade_overrides=None) -> Frame:
    W, H = camera.width, camera.height
    right, up, to_cam = camera.basis()
    model_to_world = rot_y(facing_deg)
    world_to_model = model_to_world.T

    xs = (np.arange(W, dtype=np.float32) + 0.5 - camera.feet_x) / camera.density
    ys = (camera.feet_y - (np.arange(H, dtype=np.float32) + 0.5)) / camera.density
    sx, sy = np.meshgrid(xs, ys)
    origins_world = sx.reshape(-1, 1) * right + sy.reshape(-1, 1) * up + to_cam * 80.0
    origins = origins_world @ world_to_model.T
    direction = (-to_cam) @ world_to_model.T

    t, hit = _march(scene, origins.astype(np.float32), direction.astype(np.float32), 160.0)
    material = np.zeros(W * H, np.int32)
    tone = np.zeros(W * H, np.int32)
    depth = np.full(W * H, 1e9, np.float32)

    idx = np.nonzero(hit)[0]
    if len(idx):
        p = origins[idx] + direction[None, :] * t[idx, None]
        _, mat, _ = scene.evaluate(p)
        n_model = _normals(scene, p)
        n_world = n_model @ model_to_world.T
        light_world = LIGHT_VIEW[0] * right + LIGHT_VIEW[1] * up + LIGHT_VIEW[2] * to_cam
        lam = n_world @ light_world
        probe = scene.distance(p + n_model * 1.6)
        lam = lam - np.clip(1.2 - probe, 0.0, 1.2) * 0.55

        names = {v: k for k, v in MATERIALS.items()}
        creased = _surface(p, mat, names)
        tones = np.ones(len(idx), np.int32)
        rules = dict(SHADE_RULES)
        if shade_overrides:
            rules.update(shade_overrides)
        for mid in np.unique(mat):
            sel = mat == mid
            hi, mid_t, lo = rules.get(names[int(mid)], rules["default"])
            l = lam[sel]
            tt = np.where(l > hi, 4, np.where(l > mid_t, 3, np.where(l > lo, 2, 1)))
            if int(mid) in SHINY:
                half = light_world + to_cam
                half /= np.linalg.norm(half)
                spec = n_world[sel] @ half
                tt = np.where(spec > 0.93, 5, tt)
            if int(mid) in SHEEN:
                half = light_world + to_cam
                half /= np.linalg.norm(half)
                tt = np.where((n_world[sel] @ half) > SHEEN[int(mid)], 4, tt)
            tones[sel] = tt
        tones = np.where(creased & (tones < 5), np.maximum(tones - 1, 1), tones)
        tones = _texture(scene, p, mat, names, tones)
        material[idx] = mat
        tone[idx] = tones
        depth[idx] = t[idx]

    frame = Frame(material.reshape(H, W), tone.reshape(H, W), hit.reshape(H, W), depth.reshape(H, W))
    _cast_shadows(frame)
    _internal_lines(frame)
    _material_lines(frame)
    _cleanup(frame)
    _stamp_eyes(frame, eyes, model_to_world, camera)
    _outline(frame)
    return frame


def _neighbors(a, fill):
    up = np.full_like(a, fill); up[1:] = a[:-1]
    down = np.full_like(a, fill); down[:-1] = a[1:]
    left = np.full_like(a, fill); left[:, 1:] = a[:, :-1]
    right = np.full_like(a, fill); right[:, :-1] = a[:, 1:]
    return up, down, left, right


def _internal_lines(frame: Frame, threshold: float = 3.2):
    behind = np.zeros_like(frame.alpha)
    for nd, nm in zip(_neighbors(frame.depth, 1e9), _neighbors(frame.material, 0)):
        behind |= (frame.depth - nd > threshold) & (nm > 0)
    line = behind & frame.alpha
    frame.tone[line] = np.minimum(frame.tone[line], 1)
    frame.tone[line & (frame.tone <= 1)] = 0


def _surface(p, mat, names):
    theta = np.arctan2(p[:, 0], p[:, 2])
    out = np.zeros(len(p), bool)
    for mid in np.unique(mat):
        rule = SURFACE.get(names[int(mid)])
        if rule is None:
            continue
        sel = mat == mid
        y = p[sel, 1]
        wave = np.sin(theta[sel] * rule["count"] + rule["wobble"] * np.sin(y * 0.45 + theta[sel] * 3.0))
        reach = np.clip((rule["from"] - y) / rule["fade"], 0.0, 1.0)
        out[sel] = wave > 1.0 - (1.0 - rule["crease"]) * reach * 2.0
    return out


def _hash3(ix, iy, iz):
    h = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791)
    h &= 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF).astype(np.float32) / 65535.0


def value_noise3(q):
    base = np.floor(q)
    t = q - base
    t = t * t * (3.0 - 2.0 * t)
    i = base.astype(np.int64)
    total = np.zeros(len(q), np.float32)
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (t[:, 0] if dx else 1.0 - t[:, 0]) * (t[:, 1] if dy else 1.0 - t[:, 1]) * (t[:, 2] if dz else 1.0 - t[:, 2])
                total += w * _hash3(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz)
    return total


def _texture(scene, p, mat, names, tones):
    wanted = [m for m in np.unique(mat) if names[int(m)] in TEXTURE]
    if not wanted:
        return tones
    local, owner = scene.local(p)
    for mid in wanted:
        freq, stretch, amount = TEXTURE[names[int(mid)]]
        sel = mat == mid
        q = local[sel] * np.array([freq, freq * stretch, freq], np.float32) + owner[sel, None].astype(np.float32) * 13.7
        n = value_noise3(q)
        t = tones[sel]
        brighter = (n > 1.0 - amount * 0.5) & (t >= 2) & (t <= 3)
        darker = (n < amount * 0.5) & (t >= 2) & (t <= 4)
        tones[sel] = np.where(brighter, t + 1, np.where(darker, t - 1, t))
    return tones


def _cast_shadows(frame: Frame):
    for caster, (receiver, depth) in CAST_SHADOW.items():
        above = frame.material == MATERIALS[caster]
        shade = np.zeros_like(above)
        for step in range(1, depth + 1):
            shifted = np.zeros_like(above)
            shifted[step:] = above[:-step]
            shade |= shifted
        hit = shade & (frame.material == MATERIALS[receiver])
        frame.tone[hit] = np.clip(frame.tone[hit] - 1, 1, 2)


def _material_lines(frame: Frame):
    skip = {MATERIALS[name] for name in LINE_SKIP}
    mat, depth = frame.material, frame.depth
    line = np.zeros_like(frame.alpha)
    for k, (nm, nd) in enumerate(zip(_neighbors(mat, 0), _neighbors(depth, 1e9))):
        other = (nm != mat) & ~np.isin(nm, list(skip)) & ~np.isin(mat, list(skip))
        nearer = nd < depth - LINE_EPSILON
        tie = (np.abs(nd - depth) <= LINE_EPSILON) & (k in (0, 2))
        line |= other & (nearer | tie)
    line &= frame.alpha
    frame.tone[line] = np.where(frame.tone[line] >= 4, 1, 0)


def _cleanup(frame: Frame):
    tone, mat = frame.tone, frame.material
    nts = _neighbors(tone, -1)
    nms = _neighbors(mat, -1)
    stack_t = np.stack(nts)
    same_mat = np.stack([nm == mat for nm in nms])
    differs = np.all((stack_t != tone) | ~same_mat, axis=0) & frame.alpha
    for y, x in zip(*np.nonzero(differs)):
        if tone[y, x] in (0, 5):
            continue
        cands = [int(stack_t[k, y, x]) for k in range(4) if same_mat[k, y, x] and stack_t[k, y, x] > 0]
        if len(cands) >= 3:
            tone[y, x] = max(set(cands), key=cands.count)


def _outline(frame: Frame):
    a = frame.alpha
    mat, depth = frame.material, frame.depth
    out_mat = np.zeros_like(mat)
    out_depth = np.full_like(depth, 1e9)
    lit = np.zeros_like(a)
    for (nm, nd), is_lit in zip(zip(_neighbors(mat, 0), _neighbors(depth, 1e9)), (False, True, False, True)):
        take = (nm > 0) & (nd < out_depth) & ~a
        out_mat = np.where(take, nm, out_mat)
        out_depth = np.where(take, nd, out_depth)
        if is_lit:
            lit |= (nm > 0) & ~a
    border = (out_mat > 0) & ~a
    frame.material[border] = out_mat[border]
    frame.tone[border] = np.where(lit[border], 1, 0)
    frame.alpha[border] = True
    frame.depth[border] = out_depth[border] + 0.5


def _paint(frame: Frame, y: int, x: int, material: str, tone: int, only_on: str = "skin") -> None:
    H, W = frame.material.shape
    if 0 <= y < H and 0 <= x < W and frame.material[y, x] == MATERIALS[only_on]:
        frame.material[y, x] = MATERIALS[material]
        frame.tone[y, x] = tone


def _stamp_eyes(frame: Frame, eyes, model_to_world, camera: Camera):
    right, up, to_cam = camera.basis()
    eye_id = MATERIALS["eye"]
    large = camera.density >= 1.4
    marks = [e if len(e) == 3 else (e[0], e[1], "eye") for e in eyes]
    visible_eyes = 0
    for position, normal, kind in marks:
        if kind == "eye" and float((model_to_world @ np.asarray(normal, np.float32)) @ to_cam) >= 0.18:
            visible_eyes += 1
    for position, normal, kind in marks:
        pw = model_to_world @ np.asarray(position, np.float32)
        nw = model_to_world @ np.asarray(normal, np.float32)
        facing = float(nw @ to_cam)
        if facing < 0.18:
            continue
        x = int(np.floor(camera.feet_x + (pw @ right) * camera.density))
        y = int(np.floor(camera.feet_y - (pw @ up) * camera.density))
        if kind == "mouth":
            if large and visible_eyes > 0 and frame.material[y, x] == MATERIALS["skin"]:
                width = 2 if visible_eyes == 2 else 1
                for c in range(width):
                    _paint(frame, y, x - (width // 2) + c, "skin", MOUTH_TONE)
            continue
        shape = EYE_LARGE if large else EYE_SMALL
        rows, cols = len(shape), len(shape[0])
        if not (1 <= x < camera.width - cols and 1 <= y < camera.height - rows):
            continue
        if frame.material[y, x] != MATERIALS["skin"]:
            continue
        mirror = float(pw @ right) > 0.0
        outward = 1 if mirror else -1
        for r, row in enumerate(shape):
            for c, tone in enumerate(row):
                cx = x + (cols - 1 - c if mirror else c) - (cols - 1)
                cy = y + r - 1
                frame.material[cy, cx] = eye_id
                frame.tone[cy, cx] = tone if facing > 0.5 else min(tone, 2)
        if not large:
            continue
        outer = x + outward if mirror else x - (cols - 1) + outward
        inner = x - (cols - 1) if mirror else x
        if facing > 0.5:
            for r in (1, 2):
                _paint(frame, y + r - 1, outer, "white", EYE_WHITE_TONE)
            _paint(frame, y - 1, outer, "eye", 0)
        brow_y = y - 1 - BROW_LIFT + 1
        for cx, lift in ((inner, 0), (inner + outward * (cols - 1), 0), (outer, 1)):
            _paint(frame, brow_y + lift, cx, "hair", BROW_TONE)


def colorize(frame: Frame, palette: dict[int, np.ndarray]) -> np.ndarray:
    H, W = frame.material.shape
    rgba = np.zeros((H, W, 4), np.uint8)
    for mid, ramp in palette.items():
        sel = (frame.material == mid) & frame.alpha
        if sel.any():
            rgba[sel, :3] = (ramp[np.clip(frame.tone[sel], 0, len(ramp) - 1)] * 255).round().astype(np.uint8)
            rgba[sel, 3] = 255
    return rgba


DEPTH_ZERO = 80.0
DEPTH_SCALE = 3.0


def encode_indexed(frame: Frame) -> np.ndarray:
    H, W = frame.material.shape
    rgba = np.zeros((H, W, 4), np.uint8)
    rgba[..., 0] = (frame.material * 16 + frame.tone).astype(np.uint8)
    depth = np.clip(np.round(128.0 + (frame.depth - DEPTH_ZERO) * DEPTH_SCALE), 1, 255)
    rgba[..., 1] = np.where(frame.alpha, depth, 0).astype(np.uint8)
    rgba[..., 3] = np.where(frame.alpha, 255, 0)
    return rgba
