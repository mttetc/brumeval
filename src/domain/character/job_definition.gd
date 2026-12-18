class_name JobDefinition
extends RefCounted

var id: String
var name: String
var title: String
var description: String
var starting_weapon: String
var weapon_families: Array[String] = []
var base_stats: Stats
var growth: Stats
var combo: Array[String] = []
var heavy: String
var skills: Array[String] = []
var talent_tree: String
var resource := JobResource.new()
var mobility: String = "roll"
var signature: String = ""


func can_wield(weapon: WeaponDefinition) -> bool:
	return weapon != null and weapon.family in weapon_families


static func from_dict(data: Dictionary) -> JobDefinition:
	var job := JobDefinition.new()
	job.id = data["id"]
	job.name = data.get("name", job.id)
	job.title = data.get("title", "")
	job.description = data.get("description", "")
	job.starting_weapon = data.get("starting_weapon", "")
	job.weapon_families.assign(data.get("weapon_families", []))
	job.base_stats = Stats.from_dict(data.get("base_stats", {}))
	job.growth = Stats.from_dict(data.get("growth", {}))
	job.combo.assign(data.get("combo", []))
	job.heavy = data.get("heavy", "")
	job.skills.assign(data.get("skills", []))
	job.talent_tree = data.get("talent_tree", "")
	job.resource = JobResource.from_dict(data.get("resource", {}))
	job.mobility = data.get("mobility", "roll")
	job.signature = data.get("signature", "")
	return job
