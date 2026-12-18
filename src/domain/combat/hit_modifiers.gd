## Conditions du moment qui changent un coup : dans le dos, à distance, en garde,
## sous un voile de lumière... La présentation les constate, le domaine les applique.
class_name HitModifiers
extends RefCounted

## Multiplicateur de puissance de l'attaquant.
var power: float = 1.0
## Chance de critique ajoutée à celle de l'attaquant.
var crit_bonus: float = 0.0
## Le coup est critique quoi qu'il arrive.
var force_crit: bool = false
## Points de bouclier retirés en plus, sur une faiblesse.
var extra_shield_hits: int = 0
## Part des dégâts que le défenseur subit vraiment (garde : 0,25).
var mitigation: float = 1.0
## Réserve qui absorbe les dégâts avant les PV (voile de lumière).
var absorb: float = 0.0
