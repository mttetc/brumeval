## La ressource d'une classe : Fureur, Mana, Concentration, Foi... Chacune se
## remplit à sa manière. Elle est stockée dans les points `sp` du combattant.
class_name JobResource
extends RefCounted

var id: String = "sp"
var name: String = "PT"
## Couleur de la barre, en hexadécimal (la présentation la lit).
var color: String = "#73b3ff"
## Part de la réserve au début d'un lieu (0 : vide, 1 : pleine).
var start: float = 1.0
## Regain par seconde, et en marchant s'il diffère (négatif : même valeur).
var regen: float = 0.0
var regen_moving: float = -1.0
## Le regain ne reprend qu'après ce délai depuis la dernière dépense.
var regen_delay: float = 0.0
## Perte par seconde une fois `decay_delay` secondes passées sans combattre.
var decay: float = 0.0
var decay_delay: float = 0.0
## Gains ponctuels par événement : hit, hit_light, hurt, break, perfect, parry.
var gains: Dictionary = {}


static func from_dict(data: Dictionary) -> JobResource:
	var resource := JobResource.new()
	for key in ["id", "name", "color"]:
		if data.has(key):
			resource.set(key, String(data[key]))
	for key in ["start", "regen", "regen_moving", "regen_delay", "decay", "decay_delay"]:
		if data.has(key):
			resource.set(key, float(data[key]))
	resource.gains = data.get("gains", {})
	return resource


## Variation par seconde selon l'état du héros.
func rate(moving: bool, since_spend: float, since_combat: float) -> float:
	if decay > 0.0 and since_combat >= decay_delay:
		return -decay
	if since_spend < regen_delay:
		return 0.0
	if moving and regen_moving >= 0.0:
		return regen_moving
	return regen


func gain(event: String) -> float:
	return float(gains.get(event, 0.0))
