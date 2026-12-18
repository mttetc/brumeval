class_name Hero
extends RefCounted

const NAME_MAX_LENGTH := 16

var name: String
var job_id: String
var appearance: Appearance
var level: int = 1
var experience: int = 0
var grid_points: int = 0
var grid_nodes: Array[String] = []
var weapon_id: String = ""
var found_weapons: Array[String] = []
var hotbar: Array[String] = []


static func from_dict(data: Dictionary) -> Hero:
	var hero := Hero.new()
	hero.name = data["name"]
	hero.job_id = data["job_id"]
	hero.appearance = Appearance.from_dict(data.get("appearance", {}))
	hero.level = int(data.get("level", 1))
	hero.experience = int(data.get("experience", 0))
	hero.grid_points = int(data.get("grid_points", -1))
	hero.grid_nodes.assign(data.get("grid_nodes", []))
	hero.weapon_id = data.get("weapon_id", "")
	hero.found_weapons.assign(data.get("found_weapons", []))
	hero.hotbar.assign(data.get("hotbar", []))
	return hero


func to_dict() -> Dictionary:
	return {
		"name": name,
		"job_id": job_id,
		"appearance": appearance.to_dict(),
		"level": level,
		"experience": experience,
		"grid_points": grid_points,
		"grid_nodes": grid_nodes.duplicate(),
		"weapon_id": weapon_id,
		"found_weapons": found_weapons.duplicate(),
		"hotbar": hotbar.duplicate(),
	}


func weapon_for(job: JobDefinition) -> String:
	return weapon_id if not weapon_id.is_empty() else job.starting_weapon


static func validate_name(candidate: String) -> String:
	var trimmed := candidate.strip_edges()
	if trimmed.is_empty():
		return "name_empty"
	if trimmed.length() > NAME_MAX_LENGTH:
		return "name_too_long"
	return ""
