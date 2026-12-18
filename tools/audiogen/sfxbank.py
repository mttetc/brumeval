# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "scipy", "soundfile"]
# ///
"""Bruitages du jeu, montés à partir de vraies prises de son libres (CC0).

Aucun son n'est synthétisé ici : chaque bruitage est fait de prises réelles,
découpées, transposées, filtrées et superposées comme le ferait un monteur son.
Les packs d'origine ne sont pas dans le dépôt ; ce script les lit dans un dossier
local et écrit les .ogg finis dans assets/audio/sfx, avec CREDITS.md qui dit, pour
chaque fichier, de quelles prises il est fait.

Dossier des sources (--sources) : un sous-dossier par pack, nommé comme dans PACKS.
Les fichiers sont cherchés par leur nom n'importe où dans le sous-dossier.

  uv run tools/audiogen/sfxbank.py --sources ~/sons/brumeval [nom ...]
"""

import argparse
import json
import sys
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

SR = 48000
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "sfx"

PACKS = {
    "kenney_impact": ("Impact Sounds", "Kenney (kenney.nl)", "https://kenney.nl/assets/impact-sounds"),
    "kenney_rpg": ("RPG Audio", "Kenney (kenney.nl)", "https://kenney.nl/assets/rpg-audio"),
    "kenney_interface": ("Interface Sounds", "Kenney (kenney.nl)", "https://kenney.nl/assets/interface-sounds"),
    "kenney_jingles": ("Music Jingles", "Kenney (kenney.nl)", "https://kenney.nl/assets/music-jingles"),
    "lentikula_basic": ("Basic Spell Impacts", "lentikula", "https://lentikula.itch.io/freecc0-basic-spell-impacts-sfx"),
    "lentikula_druid": ("Druid Spell Impacts", "lentikula", "https://lentikula.itch.io/druid-spell-impacts"),
    "lentikula_healing": ("Healing Spell Impacts", "lentikula", "https://lentikula.itch.io/healing-spell-impacts"),
}


def L(pack, name, start=0.0, length=None, gain=0.0, pitch=0.0, delay=0.0, fade=0.04, hp=None, lp=None, pre=0.03, thr=0.3):
    """Une couche : une prise, où la couper, comment la traiter, quand la poser.
    start : secondes, ou "peak" (juste avant le maximum), ou "onset" (dès que le son
    dépasse thr fois son maximum)."""
    return dict(pack=pack, name=name, start=start, length=length, gain=gain, pitch=pitch,
                delay=delay, fade=fade, hp=hp, lp=lp, pre=pre, thr=thr)


# Raccourcis vers les prises les plus employées.
def cloth(i, **k):
    return L("kenney_rpg", f"cloth_{i}.ogg", start="onset", thr=0.08, pre=0.0, **k)


def punch(weight, i, **k):
    return L("kenney_impact", f"impact_punch_{weight}_00{i}.ogg", **k)


def impact(kind, i, **k):
    return L("kenney_impact", f"impact_{kind}_00{i}.ogg", **k)


def spell(pack, family, i, **k):
    folder_name = f"{family} Spell Impact {i}.wav"
    return L(pack, folder_name, **k)


# Chaque bruitage : une liste de variantes, chaque variante une liste de couches.
# "level" : intensité visée (dB RMS sur les 100 ms les plus fortes), "ui" : sans
# spatialisation, "note" : ce que c'est, pour CREDITS.md.
SOUNDS = {
    # --- Gestes d'arme : un souffle d'air (tissu fouetté, transposé), propre à chaque famille.
    "swing_sword": dict(note="épée qui fend l'air, avec un frisson de lame", level=-17, variants=[
        [cloth(1, pitch=5, length=0.32, hp=500), L("kenney_rpg", "draw_knife_2.ogg", start="onset", thr=0.2, length=0.22, gain=-15, pitch=4)],
        [cloth(2, pitch=6, length=0.28, hp=500), L("kenney_rpg", "draw_knife_1.ogg", start="onset", thr=0.2, length=0.2, gain=-15, pitch=5)],
        [cloth(4, pitch=3, length=0.3, hp=450), L("kenney_rpg", "draw_knife_2.ogg", start="onset", thr=0.2, length=0.2, gain=-16, pitch=2)],
    ]),
    "swing_sword_heavy": dict(note="grand revers d'épée : souffle grave et vent", level=-15, variants=[
        [cloth(1, pitch=-2, length=0.5, hp=150), spell("lentikula_druid", "Wind", 5, start="peak", pre=0.12, length=0.55, gain=-6, pitch=3, fade=0.2),
         L("kenney_rpg", "draw_knife_3.ogg", start="onset", length=0.3, gain=-12, pitch=-2)],
    ]),
    "swing_staff": dict(note="bâton qui tourne : souffle rond, sans métal", level=-18, variants=[
        [cloth(3, pitch=2, length=0.34, hp=250)],
        [cloth(1, pitch=1, length=0.36, hp=250)],
    ]),
    "swing_mace": dict(note="masse : souffle lourd", level=-17, variants=[
        [cloth(1, pitch=-3, length=0.4, hp=120), cloth(3, pitch=-5, length=0.4, gain=-6)],
        [cloth(2, pitch=-2, length=0.36, hp=120), cloth(3, pitch=-6, length=0.4, gain=-6)],
    ]),
    "swing_dagger": dict(note="dague : coup sec et rapide", level=-18, variants=[
        [cloth(4, pitch=8, length=0.18, hp=900), L("kenney_rpg", "draw_knife_1.ogg", start="onset", thr=0.2, length=0.12, gain=-14, pitch=7)],
        [cloth(2, pitch=9, length=0.16, hp=900)],
    ]),
    "swing_axe": dict(note="hache : souffle appuyé", level=-16, variants=[
        [cloth(2, pitch=-1, length=0.34, hp=150), cloth(3, pitch=-4, length=0.36, gain=-6)],
    ]),
    "swing_spear": dict(note="lance : estocade qui siffle", level=-18, variants=[
        [cloth(4, pitch=5, length=0.24, hp=700)],
    ]),
    "shoot": dict(note="corde lâchée et flèche qui part", level=-17, variants=[
        [impact("wood_light", 0, gain=-4, pitch=5, length=0.12), cloth(4, pitch=10, length=0.2, hp=1500, delay=0.015)],
        [impact("wood_light", 2, gain=-4, pitch=6, length=0.12), cloth(2, pitch=11, length=0.18, hp=1500, delay=0.015)],
    ]),
    "draw": dict(note="arc que l'on bande : craquement du bois", level=-22, variants=[
        [L("kenney_rpg", "creak_1.ogg", start="onset", thr=0.1, length=0.5, pitch=2, fade=0.15)],
    ]),
    "enemy_attack": dict(note="monstre qui frappe : souffle grave", level=-18, variants=[
        [cloth(1, pitch=-6, length=0.42, hp=90), punch("medium", 0, gain=-16, pitch=-6, delay=0.05)],
        [cloth(3, pitch=-7, length=0.42, hp=90)],
    ]),
    "slam": dict(note="monstre qui frappe le sol : choc sourd, terre qui se fend", level=-12, variants=[
        [impact("soft_heavy", 0, gain=0), impact("wood_heavy", 0, gain=-4, pitch=-3),
         spell("lentikula_druid", "Earth", 2, start="peak", pre=0.02, length=1.1, gain=-4, fade=0.4)],
    ]),
    "cast": dict(note="sort qui part : scintillement", level=-20, variants=[
        [spell("lentikula_healing", "Healing", 10, start="onset", thr=0.15, length=0.45, pitch=-2, fade=0.2)],
        [spell("lentikula_healing", "Healing", 4, start="onset", thr=0.15, length=0.45, pitch=-3, fade=0.2)],
    ]),

    # --- Impacts : le corps (coup de poing réel) et la matière de l'arme.
    "hit_sword": dict(note="lame qui entaille", level=-13, variants=[
        [punch("medium", 0), L("kenney_rpg", "knife_slice_2.ogg", length=0.22, gain=-7, fade=0.1)],
        [punch("medium", 2), L("kenney_rpg", "knife_slice.ogg", start="onset", length=0.22, gain=-7, fade=0.1)],
        [punch("medium", 1), L("kenney_rpg", "knife_slice_2.ogg", length=0.2, gain=-8, pitch=2, fade=0.1)],
    ]),
    "hit_dagger": dict(note="dague qui pique", level=-14, variants=[
        [punch("medium", 3, pitch=3, length=0.3), L("kenney_rpg", "chop.ogg", gain=-6, pitch=4)],
    ]),
    "hit_axe": dict(note="hache qui mord", level=-12, variants=[
        [punch("heavy", 0), L("kenney_rpg", "chop.ogg", gain=-3, pitch=-2)],
    ]),
    "hit_spear": dict(note="lance qui transperce", level=-13, variants=[
        [punch("medium", 4), L("kenney_rpg", "chop.ogg", gain=-6, pitch=3)],
    ]),
    "hit_staff": dict(note="bâton qui cogne", level=-13, variants=[
        [punch("heavy", 2), impact("wood_medium", 0, gain=-4)],
        [punch("heavy", 1), impact("wood_medium", 2, gain=-4)],
    ]),
    "hit_mace": dict(note="masse qui écrase", level=-12, variants=[
        [punch("heavy", 0), impact("plate_medium", 0, gain=-9, length=0.3)],
        [punch("heavy", 3), impact("plate_medium", 2, gain=-9, length=0.3)],
    ]),
    "hit_bow": dict(note="flèche qui se plante", level=-14, variants=[
        [L("kenney_rpg", "chop.ogg", pitch=4), punch("medium", 1, gain=-8, pitch=2, length=0.25)],
        [impact("wood_light", 1, pitch=3), punch("medium", 0, gain=-8, pitch=2, length=0.25)],
    ]),
    "hit_magic": dict(note="sort qui touche sans élément", level=-15, variants=[
        [punch("medium", 2, gain=-4), spell("lentikula_healing", "Healing", 4, start="peak", pre=0.01, length=0.35, gain=-8, fade=0.2)],
    ]),
    "crit": dict(note="coup critique : choc lourd, lame et éclat de métal", level=-11, variants=[
        [punch("heavy", 0), L("kenney_rpg", "knife_slice_2.ogg", length=0.25, gain=-6, fade=0.1), impact("metal_light", 0, gain=-10)],
    ]),
    "hit_weak": dict(note="faiblesse touchée : choc net et éclat cristallin", level=-12, variants=[
        [punch("heavy", 2), impact("glass_light", 0, gain=-8, pitch=3)],
    ]),
    "break": dict(note="bouclier brisé : verre et métal qui volent en éclats", level=-10, variants=[
        [impact("glass_heavy", 0), impact("metal_heavy", 0, gain=-2), punch("heavy", 0, gain=-3, pitch=-3),
         impact("glass_medium", 2, gain=-6, delay=0.05)],
    ]),
    "hurt": dict(note="le héros encaisse", level=-14, variants=[
        [punch("medium", 2, pitch=-2), impact("soft_medium", 0, gain=-4)],
        [punch("medium", 0, pitch=-3), impact("soft_medium", 2, gain=-4)],
    ]),
    "enemy_die": dict(note="monstre qui s'effondre", level=-14, variants=[
        [impact("soft_heavy", 2), punch("heavy", 1, gain=-6, pitch=-5), impact("wood_medium", 0, gain=-10, pitch=-4, delay=0.12)],
    ]),

    # --- Défense et mobilité.
    "block": dict(note="coup paré au bouclier", level=-12, variants=[
        [impact("metal_medium", 0), impact("plate_heavy", 0, gain=-4)],
        [impact("metal_medium", 2), impact("plate_heavy", 2, gain=-4)],
    ]),
    "parry": dict(note="parade parfaite : choc de métal qui sonne", level=-10, variants=[
        [impact("metal_heavy", 0), impact("bell_heavy", 2, gain=-10, pitch=7, length=0.8, fade=0.5), impact("metal_light", 0, gain=-6)],
    ]),
    "guard": dict(note="on lève la garde", level=-20, variants=[
        [L("kenney_rpg", "metal_latch.ogg"), cloth(2, pitch=2, length=0.25, gain=-4)],
    ]),
    "dodge": dict(note="roulade : tissu et appui au sol", level=-18, variants=[
        [cloth(1, pitch=1, length=0.4), L("kenney_rpg", "footstep_3.ogg", gain=-6, delay=0.18)],
        [cloth(3, pitch=2, length=0.4), L("kenney_rpg", "footstep_1.ogg", gain=-6, delay=0.18)],
    ]),
    "blink": dict(note="clignement : souffle magique", level=-17, variants=[
        [spell("lentikula_druid", "Wind", 5, start="peak", pre=0.15, length=0.5, pitch=5, fade=0.25),
         spell("lentikula_healing", "Healing", 10, start="peak", pre=0.02, length=0.35, gain=-9, fade=0.2)],
    ]),
    "boost": dict(note="Élan armé : souffle qui monte et anneau", level=-16, variants=[
        [spell("lentikula_druid", "Wind", 3, start="peak", pre=0.25, length=0.45, pitch=4, fade=0.2),
         impact("bell_heavy", 2, gain=-14, pitch=12, length=0.6, fade=0.4, delay=0.12)],
    ]),

    # --- Mécaniques de classe.
    "charge_1": dict(note="Lame, premier cran de charge : la lame chante", level=-18, variants=[
        [L("kenney_rpg", "draw_knife_3.ogg", start="onset", length=0.35)],
    ]),
    "charge_2": dict(note="Lame, deuxième cran", level=-16, variants=[
        [L("kenney_rpg", "draw_knife_3.ogg", start="onset", length=0.35, pitch=4), impact("metal_light", 2, gain=-12, pitch=5)],
    ]),
    "charge_3": dict(note="Lame, charge pleine : lame et flamme", level=-14, variants=[
        [L("kenney_rpg", "draw_knife_3.ogg", start="onset", length=0.35, pitch=7), impact("metal_light", 0, gain=-10, pitch=7),
         spell("lentikula_basic", "Fire", 4, start="peak", pre=0.05, length=0.5, gain=-10, fade=0.3)],
    ]),
    "rune": dict(note="Arcaniste, rune posée : tintement de cristal", level=-20, variants=[
        [impact("glass_light", 0, pitch=7), spell("lentikula_healing", "Healing", 4, start="peak", pre=0.01, length=0.4, gain=-12, fade=0.25)],
    ]),
    "perfect": dict(note="Chasseur, tir parfait : éclat clair", level=-16, variants=[
        [impact("glass_light", 2, pitch=10), spell("lentikula_healing", "Healing", 10, start="peak", pre=0.01, length=0.45, gain=-6, fade=0.3)],
    ]),
    "seal_burst": dict(note="Clerc, sceaux qui éclatent", level=-14, variants=[
        [spell("lentikula_healing", "Healing", 9, start="peak", pre=0.03, length=0.9, fade=0.4), punch("medium", 0, gain=-8)],
    ]),
    "heal": dict(note="soin", level=-16, variants=[
        [spell("lentikula_healing", "Healing", 2, start="peak", pre=0.15, length=1.1, fade=0.5)],
    ]),

    # --- Éléments, à l'impact.
    "fire": dict(note="impact de feu", level=-14, variants=[
        [spell("lentikula_basic", "Fire", 4, start="peak", pre=0.05, length=0.9, fade=0.4)],
        [spell("lentikula_basic", "Fire", 5, start="peak", pre=0.05, length=0.9, fade=0.4)],
    ]),
    "ice": dict(note="impact de glace", level=-15, variants=[
        [spell("lentikula_basic", "Ice", 5, start="peak", pre=0.05, length=0.8, fade=0.35)],
        [spell("lentikula_basic", "Ice", 4, start="peak", pre=0.05, length=0.8, fade=0.35)],
    ]),
    "lightning": dict(note="impact de foudre", level=-13, variants=[
        [spell("lentikula_basic", "Lightning", 1, start="peak", pre=0.04, length=1.0, fade=0.45)],
        [spell("lentikula_basic", "Lightning", 3, start="peak", pre=0.04, length=1.0, fade=0.45)],
    ]),
    "wind": dict(note="impact de vent", level=-15, variants=[
        [spell("lentikula_druid", "Wind", 5, start="peak", pre=0.08, length=0.9, fade=0.4)],
        [spell("lentikula_druid", "Wind", 1, start="peak", pre=0.08, length=0.9, fade=0.4)],
    ]),
    "light": dict(note="impact de lumière", level=-15, variants=[
        [spell("lentikula_healing", "Healing", 12, start="peak", pre=0.05, length=0.8, fade=0.35)],
    ]),
    "water": dict(note="impact d'eau", level=-15, variants=[
        [spell("lentikula_basic", "Water", 4, start="peak", pre=0.05, length=0.8, fade=0.35)],
    ]),
    "earth": dict(note="impact de terre", level=-14, variants=[
        [spell("lentikula_druid", "Earth", 4, start="peak", pre=0.04, length=0.9, fade=0.4)],
    ]),

    # --- Pas du héros, selon le sol.
    "step_grass": dict(note="pas dans l'herbe", level=-26, variants=[
        [L("kenney_impact", f"footstep_grass_00{i}.ogg", length=0.3, fade=0.1)] for i in range(5)]),
    "step_stone": dict(note="pas sur les pavés", level=-26, variants=[
        [L("kenney_impact", f"footstep_concrete_00{i}.ogg", length=0.3, fade=0.1)] for i in range(5)]),
    "step_wood": dict(note="pas sur le bois", level=-25, variants=[
        [L("kenney_impact", f"footstep_wood_00{i}.ogg", length=0.3, fade=0.1)] for i in range(5)]),
    "step_water": dict(note="pas dans l'eau peu profonde", level=-24, variants=[
        [spell("lentikula_basic", "Water", 1, start="peak", pre=0.02, length=0.3, pitch=5, fade=0.15, gain=-2),
         L("kenney_impact", "footstep_snow_000.ogg", gain=-6)],
        [spell("lentikula_basic", "Water", 2, start="peak", pre=0.02, length=0.3, pitch=6, fade=0.15, gain=-2),
         L("kenney_impact", "footstep_snow_002.ogg", gain=-6)],
    ]),

    # --- Projectiles qui touchent le décor : la flèche qui se plante, le sort qui
    # s'écrase (son de l'élément par-dessus), selon ce qui est touché.
    "stick_wood": dict(note="flèche plantée dans le bois", level=-15, variants=[
        [impact("wood_medium", 0, pitch=4, length=0.28), L("kenney_rpg", "knife_slice.ogg", start="onset", pre=0.0, gain=-10, pitch=3, length=0.18)],
        [impact("wood_medium", 2, pitch=5, length=0.28), L("kenney_rpg", "knife_slice_2.ogg", start="onset", pre=0.0, gain=-10, pitch=3, length=0.18)],
        [impact("wood_light", 3, pitch=3, length=0.28), L("kenney_rpg", "chop.ogg", gain=-8, pitch=5, length=0.2)],
    ]),
    "stick_ground": dict(note="flèche plantée en terre", level=-18, variants=[
        [impact("soft_medium", i, pitch=5, length=0.22), L("kenney_impact", f"footstep_grass_00{i}.ogg", gain=-6, length=0.2, fade=0.08)]
        for i in (0, 2, 4)]),
    "stick_stone": dict(note="flèche qui se fiche entre deux pierres", level=-17, variants=[
        [impact("metal_light", i, pitch=6, length=0.3, fade=0.12), impact("mining", i, gain=-7, pitch=3, length=0.2)]
        for i in (0, 2, 3)]),
    "stick_water": dict(note="flèche qui tombe à l'eau", level=-20, variants=[
        [spell("lentikula_basic", "Water", 2, start="peak", pre=0.02, length=0.35, pitch=6, fade=0.15, hp=400)],
        [spell("lentikula_basic", "Water", 1, start="peak", pre=0.02, length=0.35, pitch=7, fade=0.15, hp=400)],
    ]),
    "thud_wood": dict(note="sort qui s'écrase sur du bois", level=-19, variants=[
        [impact("plank_medium", i, pitch=-2, length=0.35, fade=0.15)] for i in (0, 1, 3)]),
    "thud_stone": dict(note="sort qui s'écrase sur la pierre", level=-19, variants=[
        [impact("mining", i, pitch=-3, length=0.35, fade=0.15), punch("heavy", i, gain=-8, length=0.25)] for i in (1, 4)]),
    "thud_ground": dict(note="sort qui s'écrase au sol", level=-19, variants=[
        [impact("soft_heavy", i, length=0.4, fade=0.2)] for i in (0, 2, 3)]),
    "arcane": dict(note="éclat d'arcane", level=-16, variants=[
        [spell("lentikula_healing", "Healing", 9, start="peak", pre=0.04, length=0.7, pitch=-5, fade=0.3),
         spell("lentikula_basic", "Lightning", 2, start="peak", pre=0.02, length=0.3, gain=-14, fade=0.15, hp=1500)],
        [spell("lentikula_healing", "Healing", 7, start="peak", pre=0.04, length=0.7, pitch=-4, fade=0.3),
         spell("lentikula_basic", "Lightning", 4, start="peak", pre=0.02, length=0.3, gain=-14, fade=0.15, hp=1500)],
    ]),
    "swim": dict(note="brasse : l'eau qu'on écarte", level=-25, variants=[
        [spell("lentikula_basic", "Water", 3, start="peak", pre=0.04, length=0.42, pitch=4, fade=0.2, hp=300)],
        [spell("lentikula_basic", "Water", 5, start="peak", pre=0.04, length=0.42, pitch=5, fade=0.2, hp=300)],
    ]),
    "splash": dict(note="on entre dans l'eau profonde", level=-18, variants=[
        [spell("lentikula_basic", "Water", 1, start="peak", pre=0.03, length=0.7, pitch=-2, fade=0.35),
         impact("soft_medium", 0, gain=-8, pitch=-4)],
    ]),

    # --- Monde et interface.
    "door": dict(note="porte", level=-16, ui=True, variants=[[L("kenney_rpg", "door_open_1.ogg")]]),
    "open": dict(note="menu ouvert : livre qu'on ouvre", level=-20, ui=True, variants=[[L("kenney_rpg", "book_flip_2.ogg")]]),
    "talk": dict(note="réplique qui s'affiche", level=-26, ui=True, variants=[[L("kenney_interface", "select_002.wav")]]),
    "cursor": dict(note="curseur", level=-27, ui=True, variants=[[L("kenney_interface", "tick_002.wav")]]),
    "confirm": dict(note="valider", level=-22, ui=True, variants=[[L("kenney_interface", "confirmation_001.wav")]]),
    "cancel": dict(note="annuler", level=-23, ui=True, variants=[[L("kenney_interface", "back_002.wav")]]),
    "unlock": dict(note="talent appris", level=-18, ui=True, variants=[[L("kenney_jingles", "jingles_pizzi_16.ogg")]]),
    "level_up": dict(note="niveau gagné", level=-16, ui=True, variants=[[L("kenney_jingles", "jingles_pizzi_2.ogg")]]),
    "coins": dict(note="pièces ramassées", level=-20, ui=True, variants=[[L("kenney_rpg", "handle_coins.ogg")]]),
    "loot_drop": dict(note="arme lâchée par un ennemi : elle tombe et sonne au sol", level=-21, variants=[
        [L("kenney_rpg", "metal_pot_2.ogg", start="onset", thr=0.1, length=0.45, pitch=-4, fade=0.2),
         L("kenney_rpg", "drop_leather.ogg", start="onset", thr=0.1, length=0.35, gain=-6)],
        [L("kenney_rpg", "metal_pot_3.ogg", start="onset", thr=0.1, length=0.45, pitch=-5, fade=0.2),
         L("kenney_rpg", "drop_leather.ogg", start="onset", thr=0.1, length=0.35, gain=-6)],
    ]),
    "draw_blade": dict(note="lame tirée du fourreau", level=-24, variants=[
        [L("kenney_rpg", "draw_knife_1.ogg")], [L("kenney_rpg", "draw_knife_2.ogg")], [L("kenney_rpg", "draw_knife_3.ogg")],
    ]),
    "draw_gear": dict(note="arme décrochée de la ceinture ou du dos", level=-25, variants=[
        [L("kenney_rpg", "belt_handle_1.ogg"), cloth(2, gain=-8, delay=0.05)],
        [L("kenney_rpg", "belt_handle_2.ogg"), cloth(3, gain=-8, delay=0.05)],
    ]),
    "sheathe": dict(note="arme rangée", level=-27, variants=[
        [L("kenney_rpg", "cloth_belt.ogg"), L("kenney_rpg", "metal_latch.ogg", gain=-10, delay=0.12)],
        [L("kenney_rpg", "cloth_belt_2.ogg"), L("kenney_rpg", "metal_latch.ogg", gain=-10, delay=0.1)],
    ]),
    "equip": dict(note="arme ramassée et empoignée : on la tire, la poignée claque dans la main", level=-19, ui=True, variants=[
        [L("kenney_rpg", "draw_knife_1.ogg"), L("kenney_rpg", "belt_handle_1.ogg", gain=-8, delay=0.12)],
        [L("kenney_rpg", "draw_knife_2.ogg"), L("kenney_rpg", "belt_handle_2.ogg", gain=-8, delay=0.12)],
    ]),
}

# Anciens noms encore employés par le code, vers leur bruitage.
ALIASES = {"swing": "swing_sword", "swing_heavy": "swing_sword_heavy", "hit": "hit_sword"}


_cache: dict = {}


def find(sources: Path, pack: str, name: str) -> Path:
    key = (pack, name)
    if key not in _cache:
        hits = [p for p in (sources / pack).rglob(name) if p.is_file()]
        if not hits:
            sys.exit(f"introuvable : {pack}/{name}")
        _cache[key] = hits[0]
    return _cache[key]


def load(path: Path) -> np.ndarray:
    data, rate = sf.read(path, always_2d=True, dtype="float32")
    mono = data.mean(axis=1)
    if rate != SR:
        mono = signal.resample_poly(mono, SR, rate).astype(np.float32)
    return mono


def envelope(x: np.ndarray) -> np.ndarray:
    win = int(SR * 0.005)
    return np.sqrt(np.convolve(x * x, np.ones(win) / win, mode="same"))


def layer(sources: Path, spec: dict) -> np.ndarray:
    x = load(find(sources, spec["pack"], spec["name"]))
    env = envelope(x)
    start = spec["start"]
    if start == "peak":
        start = max(np.argmax(env) / SR - spec["pre"], 0.0)
    elif start == "onset":
        start = max(np.argmax(env >= env.max() * spec["thr"]) / SR - spec["pre"], 0.0)
    x = x[int(start * SR):]
    if spec["pitch"]:
        ratio = 2.0 ** (spec["pitch"] / 12.0)
        x = signal.resample(x, max(int(len(x) / ratio), 16)).astype(np.float32)
    if spec["length"]:
        x = x[: int(spec["length"] * SR)]
    if spec["hp"]:
        x = signal.sosfilt(signal.butter(2, spec["hp"], "highpass", fs=SR, output="sos"), x)
    if spec["lp"]:
        x = signal.sosfilt(signal.butter(2, spec["lp"], "lowpass", fs=SR, output="sos"), x)
    n_in = min(int(SR * 0.002), len(x))
    x[:n_in] *= np.linspace(0, 1, n_in)
    n_out = min(int(SR * spec["fade"]), len(x))
    x[len(x) - n_out:] *= np.cos(np.linspace(0, np.pi / 2, n_out)) ** 2
    x *= 10 ** (spec["gain"] / 20)
    return np.concatenate([np.zeros(int(spec["delay"] * SR), np.float32), x.astype(np.float32)])


def master(x: np.ndarray, level: float) -> np.ndarray:
    """Même intensité perçue d'un bruitage à l'autre : RMS des 100 ms les plus
    fortes ramené à `level`, crêtes tenues sous -1 dBFS par un limiteur doux."""
    win = int(SR * 0.1)
    rms = np.sqrt(np.convolve(x * x, np.ones(win) / win, mode="valid").max() if len(x) > win else (x * x).mean())
    x = x * (10 ** (level / 20) / max(rms, 1e-6))
    ceiling = 10 ** (-1 / 20)
    x = np.tanh(x / ceiling) * ceiling
    # Silence de fin retiré.
    loud = np.where(np.abs(x) > 10 ** (-60 / 20))[0]
    return x[: loud[-1] + 1] if len(loud) else x


def build(sources: Path, name: str, spec: dict) -> list[dict]:
    made = []
    for index, variant in enumerate(spec["variants"]):
        parts = [layer(sources, s) for s in variant]
        mix = np.zeros(max(len(p) for p in parts), np.float32)
        for p in parts:
            mix[: len(p)] += p
        out = master(mix, spec["level"])
        file = f"{name}.ogg" if index == 0 else f"{name}_v{index + 1}.ogg"
        sf.write(OUT / file, out, SR, format="OGG", subtype="VORBIS")
        made.append({"file": file, "seconds": round(len(out) / SR, 2),
                     "layers": [f"{PACKS[s['pack']][0]} / {s['name']}" for s in variant]})
    return made


def write_credits(manifest: dict) -> None:
    lines = [
        "# Bruitages : provenance",
        "",
        "Tous les bruitages sont montés à partir de prises de son réelles publiées sous licence",
        "CC0 (domaine public). Ils sont produits par `tools/audiogen/sfxbank.py` : découpe,",
        "transposition, filtrage et superposition de ces prises.",
        "",
        "## Packs d'origine (CC0)",
        "",
    ]
    for pack, (title, author, url) in PACKS.items():
        lines.append(f"- **{title}**, par {author} : {url}")
    lines += ["", "## Fichiers", "", "| Fichier | Ce que c'est | Prises employées |", "|---|---|---|"]
    for name, entry in manifest.items():
        for made in entry["files"]:
            lines.append(f"| `{made['file']}` | {entry['note']} | {' + '.join(made['layers'])} |")
    lines += ["", "Alias employés par le code : " + ", ".join(f"`{a}` → `{b}`" for a, b in ALIASES.items()) + "."]
    (OUT / "CREDITS.md").write_text("\n".join(lines) + "\n")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--sources", required=True, type=Path)
    parser.add_argument("names", nargs="*")
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    # sfx.json : ce que le jeu lit (variantes par bruitage, alias) et la provenance.
    manifest_path = OUT / "sfx.json"
    previous = json.loads(manifest_path.read_text()).get("sounds", {}) if manifest_path.exists() else {}
    names = args.names or list(SOUNDS)
    for name in names:
        spec = SOUNDS[name]
        made = build(args.sources, name, spec)
        previous[name] = {"note": spec["note"], "ui": spec.get("ui", False), "variants": len(made), "files": made}
        print(f"{name:20s} {len(made)} variante(s), {', '.join(str(m['seconds']) + ' s' for m in made)}")
    sounds = {k: previous[k] for k in SOUNDS if k in previous}
    manifest_path.write_text(json.dumps({"aliases": ALIASES, "sounds": sounds}, indent="\t", ensure_ascii=False) + "\n")
    write_credits(sounds)


if __name__ == "__main__":
    main()
