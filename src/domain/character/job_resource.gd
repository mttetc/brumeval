class_name JobResource
extends RefCounted

var id: String = "sp"
var name: String = "PT"
var color: String = "#73b3ff"
var start: float = 1.0
var regen: float = 0.0
var regen_moving: float = -1.0
var regen_delay: float = 0.0
var decay: float = 0.0
var decay_delay: float = 0.0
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
