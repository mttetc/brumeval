"""Le contenu du jeu (content/*.json), vu du générateur de sprites.

Le générateur n'a pas de liste à lui : les classes, les armes, les familles d'armes et les
gestes viennent des mêmes fichiers que ceux du jeu. Ajouter une arme ou une famille se fait
dans le contenu ; le code n'ajoute que ce qui ne s'écrit pas en données (la forme d'un
nouveau modèle d'arme, les poses d'un nouveau geste).

Planches et noms d'animation (mêmes règles que WeaponFamily.anim côté Godot) :
  <famille>/<rôle>    geste tenu, par exemple "mace/strike_1" ;
  sheathed/<rôle>     arme rangée (hors combat, à la nage).
"""

import json
from dataclasses import dataclass
from functools import cache
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / "content"
SHEATHED = "sheathed"


@cache
def _read(name: str):
    return json.loads((ROOT / name).read_text())


def jobs() -> list[dict]:
    return _read("jobs.json")


def job(job_id: str) -> dict:
    return next(j for j in jobs() if j["id"] == job_id)


def weapons() -> list[dict]:
    return _read("weapons.json")


def weapon(weapon_id: str) -> dict:
    return next(w for w in weapons() if w["id"] == weapon_id)


def moves() -> dict[str, dict]:
    return {m["id"]: m for m in _read("moves.json")}


def families() -> dict[str, dict]:
    """Familles d'armes, avec leurs gestes complets (gestes communs puis les leurs)."""
    data = _read("weapon_families.json")
    result = {}
    for family in data["families"]:
        result[family["id"]] = dict(family, moves={**data["common_moves"], **family["moves"]})
    return result


def sheathed_moves() -> dict[str, str]:
    return _read("weapon_families.json")["sheathed_moves"]


@dataclass(frozen=True)
class Clip:
    """Une animation d'une planche : son nom, le geste qui la pose et la prise en main."""
    name: str
    move: str
    grip: str
    sheathed: bool = False

    @property
    def frames(self) -> int:
        return moves()[self.move]["frames"]

    @property
    def fps(self) -> int:
        return moves()[self.move]["fps"]

    @property
    def loop(self) -> bool:
        return bool(moves()[self.move].get("loop", False))


def sheathed_clips() -> list[Clip]:
    return [Clip(f"{SHEATHED}/{role}", move, "none", True) for role, move in sheathed_moves().items()]


def family_clips(family_id: str) -> list[Clip]:
    family = families()[family_id]
    return [Clip(f"{family_id}/{role}", move, family["grip"]) for role, move in family["moves"].items()]


def job_clips(job_id: str) -> list[Clip]:
    """Toutes les animations d'un corps de cette classe : arme rangée, puis chaque famille
    qu'elle manie (une classe à deux familles a les gestes des deux)."""
    clips = sheathed_clips()
    for family_id in job(job_id)["weapon_families"]:
        clips += family_clips(family_id)
    return clips


def weapon_clips(weapon_id: str) -> list[Clip]:
    """Les animations d'une planche d'arme : les mêmes noms que le corps qui la tient."""
    return sheathed_clips() + family_clips(weapon(weapon_id)["family"])
