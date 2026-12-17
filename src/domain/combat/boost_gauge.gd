## Jauge d'Élan, équivalent action des Boost Points d'Octopath.
## Chaque coup porté la remplit ; un cran dépensé renforce l'attaque suivante.
class_name BoostGauge
extends RefCounted

const MAX_PIPS := 5
const CHARGE_PER_PIP := 100.0
## Multiplicateur de puissance par nombre de crans dépensés (0 à 3).
const POWER_BY_PIPS: Array[float] = [1.0, 1.6, 2.2, 3.0]
const MAX_SPEND := 3

var charge: float = 0.0


func pips() -> int:
	return int(charge / CHARGE_PER_PIP)


func gain(amount: float) -> void:
	charge = minf(charge + amount, MAX_PIPS * CHARGE_PER_PIP)


## Dépense jusqu'à `wanted` crans. Renvoie le nombre réellement dépensé.
func spend(wanted: int) -> int:
	var spent := clampi(wanted, 0, mini(pips(), MAX_SPEND))
	charge -= spent * CHARGE_PER_PIP
	return spent


static func power_for(spent_pips: int) -> float:
	return POWER_BY_PIPS[clampi(spent_pips, 0, MAX_SPEND)]


## Un coup renforcé use aussi davantage le bouclier.
static func extra_shield_hits(spent_pips: int) -> int:
	return clampi(spent_pips, 0, MAX_SPEND)
