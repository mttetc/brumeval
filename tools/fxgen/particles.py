# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow"]
# ///
"""Planches de particules du jeu, tirées du Particle Pack de Kenney (CC0).

Le pack n'est pas dans le dépôt : ce script lit son dossier, choisit les images utiles,
les réduit et les range en planches (une image par case), que Fx tire au hasard case par
case. Il écrit assets/fx/particles/<planche>.png, la licence et CREDITS.md.

  uv run tools/fxgen/particles.py --source <dossier kenney_particle_pack>
"""

import argparse
import shutil
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "fx" / "particles"
PACK = ("Particle Pack", "Kenney (kenney.nl)", "https://kenney.nl/assets/particle-pack")

# planche : (taille d'une case en pixels, colonnes, images du pack, à quoi elle sert)
SHEETS = {
    "smoke": (128, 4, [f"smoke_0{i}" for i in range(1, 9)], "fumée, poussière, brume"),
    "dust_ring": (256, 2, ["smoke_09", "smoke_10"], "anneau de poussière soulevé par un choc au sol"),
    "debris": (128, 3, ["dirt_01", "dirt_02", "dirt_03"], "mottes et cailloux projetés"),
    "crater": (256, 3, ["scorch_01", "scorch_02", "scorch_03"], "trace de choc au sol, éclat d'impact"),
    "shock": (256, 2, ["circle_02", "circle_03", "light_01", "light_03"], "onde de choc"),
    "flame": (128, 3, ["fire_01", "fire_02", "flame_01", "flame_02", "flame_03", "flame_04"], "flammes"),
    "tongue": (128, 4, ["muzzle_02", "muzzle_03", "muzzle_04", "muzzle_05"], "langues de feu"),
    "bolt": (128, 4, ["spark_01", "spark_02", "spark_03", "spark_04"], "arcs électriques"),
    "star": (128, 4, ["star_01", "star_06", "star_07", "star_08", "star_09", "magic_05", "star_04", "flare_01"], "éclats d'impact"),
    "slash": (256, 4, ["slash_01", "slash_02", "slash_03", "slash_04", "twirl_01", "twirl_02", "twirl_03", "scratch_01"], "coups de lame"),
    "streak": (128, 4, ["trace_01", "trace_02", "trace_03", "trace_06"], "étincelles étirées"),
}


def sheet(source: Path, cell: int, columns: int, names: list[str]) -> Image.Image:
    rows = (len(names) + columns - 1) // columns
    out = Image.new("RGBA", (cell * columns, cell * rows), (0, 0, 0, 0))
    for i, name in enumerate(names):
        image = Image.open(source / f"{name}.png").convert("RGBA")
        # Le pack est blanc sur transparent : on garde la forme dans l'alpha et une
        # couleur blanche, que le jeu teinte.
        alpha = image.getchannel("A")
        luma = image.convert("L")
        shape = Image.composite(luma, Image.new("L", image.size, 0), alpha)
        white = Image.merge("RGBA", (Image.new("L", image.size, 255),) * 3 + (shape,))
        out.paste(white.resize((cell, cell), Image.LANCZOS), ((i % columns) * cell, (i // columns) * cell))
    return out


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", required=True, type=Path)
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    lines = ["# Particules : provenance", "",
             f"Planches tirées du **{PACK[0]}** de {PACK[1]}, {PACK[2]}, sous licence CC0",
             "(texte dans `LICENSE-kenney.txt`). Produites par `tools/fxgen/particles.py`.", "",
             "| Planche | Cases | Images du pack | Usage |", "|---|---|---|---|"]
    for name, (cell, columns, names, use) in SHEETS.items():
        sheet(args.source, cell, columns, names).save(OUT / f"{name}.png", optimize=True)
        rows = (len(names) + columns - 1) // columns
        lines.append(f"| `{name}.png` | {columns}×{rows} de {cell} px | {', '.join(names)} | {use} |")
        print(f"{name:10s} {columns}x{rows} x {cell}px")
    shutil.copyfile(args.source / "LICENSE.txt", OUT / "LICENSE-kenney.txt")
    (OUT / "CREDITS.md").write_text("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
