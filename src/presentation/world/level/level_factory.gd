## Fabrique un lieu à partir de son identifiant.
class_name LevelFactory
extends RefCounted


static func build(id: String, camera_pitch: float) -> Level:
	if id == "arena":
		return load("res://src/presentation/dev/arena.gd").new()
	var plan := App.catalog.get_map(id)
	assert(not plan.is_empty(), "Lieu inconnu : " + id)
	if plan.get("kind") == "interior":
		return InteriorBuilder.build(plan, camera_pitch)
	return OutdoorBuilder.build(plan, camera_pitch)
