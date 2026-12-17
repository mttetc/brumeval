## Bloc de statistiques. Valeur immuable : les opérations renvoient un nouvel objet.
class_name Stats
extends RefCounted

const KEYS: Array[String] = [
	"max_hp", "max_sp", "attack", "magic", "defense", "resistance", "speed", "crit",
]

var max_hp: float
var max_sp: float
var attack: float
var magic: float
var defense: float
var resistance: float
var speed: float
## Chance de coup critique, entre 0 et 1.
var crit: float


static func from_dict(data: Dictionary) -> Stats:
	var stats := Stats.new()
	for key in KEYS:
		stats.set(key, float(data.get(key, 0.0)))
	return stats


func to_dict() -> Dictionary:
	var data := {}
	for key in KEYS:
		data[key] = get(key)
	return data


func plus(other: Stats) -> Stats:
	var result := Stats.new()
	for key in KEYS:
		result.set(key, float(get(key)) + float(other.get(key)))
	return result


func times(factor: float) -> Stats:
	var result := Stats.new()
	for key in KEYS:
		result.set(key, float(get(key)) * factor)
	return result


func value_of(key: String) -> float:
	assert(key in KEYS, "Statistique inconnue : %s" % key)
	return float(get(key))
