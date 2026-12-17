## Bouclier d'un ennemi. Le frapper sur une faiblesse l'use ; à zéro, l'ennemi
## est brisé : il ne peut plus agir et subit des dégâts doublés pendant un temps.
class_name BreakShield
extends RefCounted

const DEFAULT_BREAK_DURATION := 4.5

var max_points: int
var points: int
var weaknesses: Array[String] = []
var revealed: Array[String] = []
var break_duration: float = DEFAULT_BREAK_DURATION
var broken_time_left: float = 0.0


func _init(shield_points: int = 3, weak_to: Array[String] = []) -> void:
	max_points = shield_points
	points = shield_points
	weaknesses = weak_to


func is_broken() -> bool:
	return broken_time_left > 0.0


func is_weak_to(damage_type: String) -> bool:
	return damage_type in weaknesses


## Applique un coup. Renvoie true si ce coup vient de briser le bouclier.
func strike(damage_type: String, hits: int) -> bool:
	if is_broken() or not is_weak_to(damage_type):
		return false
	if damage_type not in revealed:
		revealed.append(damage_type)
	points = maxi(points - hits, 0)
	if points == 0:
		broken_time_left = break_duration
		return true
	return false


## Fait avancer le temps. Renvoie true quand le bouclier se reforme.
func tick(delta: float) -> bool:
	if not is_broken():
		return false
	broken_time_left = maxf(broken_time_left - delta, 0.0)
	if broken_time_left == 0.0:
		points = max_points
		return true
	return false
