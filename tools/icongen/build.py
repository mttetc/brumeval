# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "pillow", "scipy"]
# ///

import argparse
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SPEC = HERE / "icons.json"
SVG = HERE / "svg"
ICONS = ROOT / "assets" / "ui" / "icons"
GLYPHS = ROOT / "assets" / "ui" / "glyphs"
CURSORS = ROOT / "assets" / "ui" / "cursors"
CREDITS = ROOT / "assets" / "ui" / "CREDITS.md"
WORK = 512
ICON_SIZE = 128
GLYPH_SIZE = 128
ICON_GLYPH_SCALE = 0.7
GLYPH_SCALE = 0.86
AUTHORS = {
    "lorc": "Lorc",
    "delapouite": "Delapouite",
    "sbed": "Sbed",
    "skoll": "Skoll",
    "willdabeast": "Willdabeast",
    "felbrigg": "Felbrigg",
    "darkzaitzev": "DarkZaitzev",
    "carl-olsen": "Carl Olsen",
    "caro-asercion": "Caro Asercion",
    "cathelineau": "Cathelineau",
}


def hex_rgb(value: str) -> np.ndarray:
    value = value.lstrip("#")
    return np.array([int(value[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)


def gather(spec: dict, source: Path | None) -> list[str]:
    names = sorted({entry["glyph"] for entry in spec["icons"].values()} | set(spec["glyphs"].values())
                   | {entry["glyph"] for entry in spec.get("cursors", {}).values()})
    for name in names:
        target = SVG / f"{name}.svg"
        if target.exists():
            continue
        if source is None:
            raise SystemExit(f"svg absent : {name} (passer --source vers une copie de game-icons)")
        origin = source / f"{name}.svg"
        if not origin.exists():
            raise SystemExit(f"svg introuvable dans la source : {name}")
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(origin, target)
    return names


def rasterize(names: list[str], folder: Path) -> dict[str, np.ndarray]:
    listing = folder / "list.tsv"
    listing.write_text("".join(f"{SVG / (n + '.svg')}\t{folder / n.replace('/', '~')}.png\n" for n in names))
    godot = shutil.which("godot") or "/opt/homebrew/bin/godot"
    subprocess.run([godot, "--headless", "--path", str(ROOT), "--script", str(HERE / "raster.gd"), "--", str(listing), str(WORK)],
                   check=True, capture_output=True)
    masks = {}
    for name in names:
        image = np.asarray(Image.open(folder / f"{name.replace('/', '~')}.png").convert("L"), np.float32) / 255.0
        masks[name] = image
    return masks


def placed(mask: np.ndarray, scale: float, shift: tuple[float, float] = (0.0, 0.0)) -> np.ndarray:
    side = int(round(WORK * scale))
    small = np.asarray(Image.fromarray((mask * 255).astype(np.uint8)).resize((side, side), Image.LANCZOS), np.float32) / 255.0
    canvas = np.zeros((WORK, WORK), np.float32)
    top = (WORK - side) // 2 + int(shift[1])
    left = (WORK - side) // 2 + int(shift[0])
    canvas[top:top + side, left:left + side] = small
    return canvas


def grown(mask: np.ndarray, radius: float) -> np.ndarray:
    outside = ndimage.distance_transform_edt(mask < 0.5)
    return np.clip(radius + 1.0 - outside, 0.0, 1.0)


def gradient3(stops: list[np.ndarray], t: np.ndarray) -> np.ndarray:
    t = np.clip(t, 0.0, 1.0)[..., None]
    low = stops[0] + (stops[1] - stops[0]) * np.clip(t * 2.0, 0.0, 1.0)
    return np.where(t < 0.5, low, stops[1] + (stops[2] - stops[1]) * np.clip(t * 2.0 - 1.0, 0.0, 1.0))


def rounded(size: int, radius: float) -> np.ndarray:
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) + 0.5
    cx = np.clip(xx, radius, size - radius)
    cy = np.clip(yy, radius, size - radius)
    return np.clip(radius + 0.5 - np.hypot(xx - cx, yy - cy), 0.0, 1.0)


def skill_icon(mask: np.ndarray, school: dict, seed: int) -> Image.Image:
    yy, xx = np.mgrid[0:WORK, 0:WORK].astype(np.float32) / WORK
    light, dark = hex_rgb(school["bg"][0]), hex_rgb(school["bg"][1])
    glow = hex_rgb(school["glow"])
    edge = hex_rgb(school["edge"])
    fill = [hex_rgb(c) for c in school["fill"]]

    reach = np.clip(np.hypot(xx - 0.5, yy - 0.5) / 0.75, 0.0, 1.0)
    out = light[None, None] + (dark - light)[None, None] * reach[..., None]

    glyph = placed(mask, ICON_GLYPH_SCALE)
    halo = ndimage.gaussian_filter(grown(glyph, 8.0), 30.0)
    out = out + glow[None, None] * (halo * 0.38)[..., None]

    rim = grown(glyph, 7.0)
    out = out * (1.0 - rim[..., None] * 0.85) + edge[None, None] * rim[..., None] * 0.85

    rows = np.where(glyph.max(axis=1) > 0.5)[0]
    top, bottom = (rows[0], rows[-1]) if rows.size else (0, WORK)
    t = np.clip((np.arange(WORK, dtype=np.float32)[:, None] - top) / max(bottom - top, 1), 0.0, 1.0)
    color = fill[0][None, None] + (fill[1] - fill[0])[None, None] * np.broadcast_to(t, (WORK, WORK))[..., None]
    out = out * (1.0 - glyph[..., None]) + color * glyph[..., None]

    corner = rounded(WORK, 20.0)
    frame = corner - np.pad(rounded(WORK - 12, 16.0), 6)
    out = out * (1.0 - frame[..., None]) + edge[None, None] * frame[..., None]

    rgba = np.dstack([np.clip(out, 0.0, 1.0), corner])
    return Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").resize((ICON_SIZE, ICON_SIZE), Image.LANCZOS)


def glyph_icon(mask: np.ndarray) -> Image.Image:
    glyph = placed(mask, GLYPH_SCALE)
    shadow = ndimage.gaussian_filter(ndimage.shift(grown(glyph, 6.0), (10, 6), order=1), 6.0) * 0.75
    alpha = np.maximum(glyph, shadow * (1.0 - glyph))
    shade = np.where(alpha > 0, glyph / np.maximum(alpha, 1e-4), 0.0)
    rgb = np.dstack([shade] * 3)
    rgba = np.dstack([rgb, alpha])
    return Image.fromarray((np.clip(rgba, 0.0, 1.0) * 255).astype(np.uint8), "RGBA").resize((GLYPH_SIZE, GLYPH_SIZE), Image.LANCZOS)


def cursor_icon(mask: np.ndarray, entry: dict) -> tuple[Image.Image, list[int]]:
    glyph = np.rot90(placed(mask, 0.84), k=int(entry["rotate"]) // 90)
    rim = grown(glyph, 22.0)
    shadow = ndimage.gaussian_filter(ndimage.shift(rim, (14, 10), order=1), 8.0) * 0.6
    alpha = np.maximum(np.maximum(glyph, rim), shadow)
    rgb = np.where(glyph[..., None] > 0.0, np.ones(3, np.float32) * glyph[..., None], 0.0)
    rgb = rgb + (1.0 - glyph[..., None]) * np.array([0.04, 0.035, 0.05], np.float32) * (rim[..., None] > 0)
    tint = np.array([1.0, 0.97, 0.9], np.float32)
    rgba = np.dstack([np.clip(rgb * tint, 0.0, 1.0), np.clip(alpha, 0.0, 1.0)])
    size = int(entry["size"])
    image = Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").resize((size, size), Image.LANCZOS)
    if entry["hotspot"] == "tip":
        ys, xs = np.nonzero(rim > 0.5)
        index = int(np.argmin(xs + ys))
        hotspot = [int(xs[index] * size / WORK), int(ys[index] * size / WORK)]
    else:
        hotspot = [size // 2, size // 2]
    return image, hotspot


def credits(names: list[str]) -> None:
    by_author: dict[str, list[str]] = {}
    for name in names:
        author, icon = name.split("/")
        by_author.setdefault(AUTHORS.get(author, author), []).append(icon)
    lines = [
        "# Icônes",
        "",
        "Dessins de game-icons.net, sous licence CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/).",
        "Mis en forme pour le jeu par tools/icongen/build.py (fond, dégradé, contour).",
        "",
    ]
    for author in sorted(by_author):
        lines.append(f"- Icons made by {author} : {', '.join(sorted(by_author[author]))}")
    CREDITS.write_text("\n".join(lines) + "\n")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path)
    args = parser.parse_args()
    spec = json.loads(SPEC.read_text())
    names = gather(spec, args.source)
    with tempfile.TemporaryDirectory() as folder:
        masks = rasterize(names, Path(folder))
    ICONS.mkdir(parents=True, exist_ok=True)
    GLYPHS.mkdir(parents=True, exist_ok=True)
    manifest = {}
    for index, (icon_id, entry) in enumerate(sorted(spec["icons"].items())):
        skill_icon(masks[entry["glyph"]], spec["schools"][entry["school"]], index).save(ICONS / f"{icon_id}.png")
        manifest[icon_id] = {"size": [ICON_SIZE, ICON_SIZE], "source": f"game-icons.net {entry['glyph']}", "license": "CC BY 3.0"}
    (ICONS / "icons.json").write_text(json.dumps(manifest, indent="\t", ensure_ascii=False) + "\n")
    for glyph_id, name in sorted(spec["glyphs"].items()):
        glyph_icon(masks[name]).save(GLYPHS / f"{glyph_id}.png")
    CURSORS.mkdir(parents=True, exist_ok=True)
    hotspots = {}
    for cursor_id, entry in sorted(spec.get("cursors", {}).items()):
        image, hotspot = cursor_icon(masks[entry["glyph"]], entry)
        image.save(CURSORS / f"{cursor_id}.png")
        hotspots[cursor_id] = {"hotspot": hotspot}
    (CURSORS / "cursors.json").write_text(json.dumps(hotspots, indent="\t") + "\n")
    credits(names)
    print(f"{len(spec['icons'])} icônes, {len(spec['glyphs'])} glyphes")


if __name__ == "__main__":
    main()
