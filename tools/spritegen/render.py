"""Rendu d'une scène SDF en pixel art indexé.

Chaque pixel reçoit un matériau (ligne de la palette) et un ton (colonne de la
palette). Les étapes suivent la façon dont un pixel artist pose ses pixels :
ombrage en aplats, occlusion au contact, traits internes entre formes qui se
chevauchent, contour coloré (plus clair côté lumière), nettoyage des pixels isolés.
"""

from dataclasses import dataclass

import numpy as np

from sdf import Scene, rot_y

MATERIALS = {
    "none": 0, "skin": 1, "hair": 2, "eye": 3, "main": 4, "second": 5, "leather": 6,
    "metal": 7, "gold": 8, "cape": 9, "wood": 10, "white": 11, "gem": 12, "dark": 13,
    "blade": 14, "accent": 15,
}
SHINY = {MATERIALS[m] for m in ("metal", "gold", "gem", "blade")}
# Reflet en bande sur les cheveux (l'« anneau de lumière » des sprites japonais).
SHEEN = {MATERIALS["hair"]: 0.80}

# Seuils d'éclairage (lambert) pour passer aux tons 4, 3 et 2. En dessous : ton 1.
SHADE_RULES = {
    "default": (0.66, 0.34, -0.12),
    "skin": (0.62, 0.22, -1.1),
    "hair": (0.74, 0.36, -0.10),
    "white": (0.60, 0.28, -0.20),
}

# Lumière principale, dans le repère de la caméra : en haut à gauche, vers l'avant.
LIGHT_VIEW = np.array([-0.55, 0.70, 0.55], dtype=np.float32)
LIGHT_VIEW /= np.linalg.norm(LIGHT_VIEW)


@dataclass
class Camera:
    width: int = 64
    height: int = 72
    feet_x: float = 32.0
    feet_y: float = 66.0
    elevation: float = 22.0

    def basis(self):
        e = np.radians(self.elevation)
        right = np.array([1.0, 0.0, 0.0], np.float32)
        up = np.array([0.0, np.cos(e), -np.sin(e)], np.float32)
        to_camera = np.array([0.0, np.sin(e), np.cos(e)], np.float32)
        return right, up, to_camera


@dataclass
class Frame:
    material: np.ndarray  # (H, W) int
    tone: np.ndarray  # (H, W) int
    alpha: np.ndarray  # (H, W) bool
    depth: np.ndarray  # (H, W) float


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
    """`facing_deg` : 0 = de face, 90 = tourné vers la droite de l'écran.
    `eyes` : liste de (position, normale) dans le repère du modèle."""
    W, H = camera.width, camera.height
    right, up, to_cam = camera.basis()
    model_to_world = rot_y(facing_deg)
    world_to_model = model_to_world.T

    xs = np.arange(W, dtype=np.float32) + 0.5 - camera.feet_x
    ys = camera.feet_y - (np.arange(H, dtype=np.float32) + 0.5)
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
        # Occlusion au contact : un point coincé contre une autre forme s'assombrit.
        probe = scene.distance(p + n_model * 1.6)
        lam = lam - np.clip(1.2 - probe, 0.0, 1.2) * 0.55

        tones = np.ones(len(idx), np.int32)
        names = {v: k for k, v in MATERIALS.items()}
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
        material[idx] = mat
        tone[idx] = tones
        depth[idx] = t[idx]

    frame = Frame(material.reshape(H, W), tone.reshape(H, W), hit.reshape(H, W), depth.reshape(H, W))
    _internal_lines(frame)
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
    """Un pixel situé nettement derrière son voisin devient un trait sombre :
    c'est ce qui détache un bras du torse ou une mèche du visage."""
    behind = np.zeros_like(frame.alpha)
    for nd, nm in zip(_neighbors(frame.depth, 1e9), _neighbors(frame.material, 0)):
        behind |= (frame.depth - nd > threshold) & (nm > 0)
    line = behind & frame.alpha
    frame.tone[line] = np.minimum(frame.tone[line], 1)
    frame.tone[line & (frame.tone <= 1)] = 0


def _cleanup(frame: Frame):
    """Un pixel dont le ton diffère de tous ses voisins de même matériau
    prend le ton majoritaire autour de lui : pas de pixel orphelin."""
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
    """Contour extérieur d'un pixel, coloré par le matériau voisin.
    Côté lumière (haut et gauche), le contour prend le ton 1, plus doux."""
    a = frame.alpha
    mat, depth = frame.material, frame.depth
    out_mat = np.zeros_like(mat)
    out_depth = np.full_like(depth, 1e9)
    lit = np.zeros_like(a)
    # Le voisin rempli situé en dessous ou à droite signifie que ce contour est côté lumière.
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


def _stamp_eyes(frame: Frame, eyes, model_to_world, camera: Camera):
    right, up, to_cam = camera.basis()
    eye_id = MATERIALS["eye"]
    for position, normal in eyes:
        pw = model_to_world @ np.asarray(position, np.float32)
        nw = model_to_world @ np.asarray(normal, np.float32)
        facing = float(nw @ to_cam)
        if facing < 0.18:
            continue
        x = int(np.floor(camera.feet_x + pw @ right))
        y = int(np.floor(camera.feet_y - pw @ up))
        if not (0 <= x < camera.width and 1 <= y < camera.height - 1):
            continue
        # L'œil n'apparaît que si la peau est visible à cet endroit (pas de mèche devant).
        if frame.material[y, x] != MATERIALS["skin"]:
            continue
        frame.material[y - 1, x] = eye_id
        frame.tone[y - 1, x] = 0
        frame.material[y, x] = eye_id
        frame.tone[y, x] = 3 if facing > 0.5 else 2


def colorize(frame: Frame, palette: dict[int, np.ndarray]) -> np.ndarray:
    """Image RGBA (H, W, 4) en octets, à partir d'une palette {matériau: rampe (6, 3)}."""
    H, W = frame.material.shape
    rgba = np.zeros((H, W, 4), np.uint8)
    for mid, ramp in palette.items():
        sel = (frame.material == mid) & frame.alpha
        if sel.any():
            rgba[sel, :3] = (ramp[np.clip(frame.tone[sel], 0, len(ramp) - 1)] * 255).round().astype(np.uint8)
            rgba[sel, 3] = 255
    return rgba


# Profondeur codée dans le vert : distance le long du rayon de la caméra, en pixels,
# autour de DEPTH_ZERO, DEPTH_SCALE codes par pixel (de -42 à +42 pixels). Le jeu
# superpose ainsi les couches (corps, arme) pixel par pixel : la plus proche l'emporte.
DEPTH_ZERO = 80.0
DEPTH_SCALE = 3.0


def encode_indexed(frame: Frame) -> np.ndarray:
    """Image RGBA (H, W, 4) : rouge = matériau * 16 + ton, vert = profondeur (1 = le plus
    proche, 255 = le plus loin), alpha = couverture."""
    H, W = frame.material.shape
    rgba = np.zeros((H, W, 4), np.uint8)
    rgba[..., 0] = (frame.material * 16 + frame.tone).astype(np.uint8)
    depth = np.clip(np.round(128.0 + (frame.depth - DEPTH_ZERO) * DEPTH_SCALE), 1, 255)
    rgba[..., 1] = np.where(frame.alpha, depth, 0).astype(np.uint8)
    rgba[..., 3] = np.where(frame.alpha, 255, 0)
    return rgba
