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
var items: Array[Item] = []
var equipped: String = ""
var item_serial: int = 0
var legacy_weapons: Array[String] = []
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
	for entry: Dictionary in data.get("items", []):
		hero.items.append(Item.from_dict(entry))
	hero.equipped = data.get("equipped", "")
	hero.item_serial = int(data.get("item_serial", hero.items.size()))
	if not data.has("items"):
		for id in [String(data.get("weapon_id", ""))] + Array(data.get("found_weapons", [])):
			if not id.is_empty() and id not in hero.legacy_weapons:
				hero.legacy_weapons.append(id)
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
		"items": items.map(func(item: Item) -> Dictionary: return item.to_dict()),
		"equipped": equipped,
		"item_serial": item_serial,
		"hotbar": hotbar.duplicate(),
	}


func weapon_for(job: JobDefinition) -> String:
	var held := equipped_item()
	return held.base if held != null else job.starting_weapon


func equipped_item() -> Item:
	return item(equipped)


func item(uid: String) -> Item:
	for entry in items:
		if entry.uid == uid:
			return entry
	return null


func next_uid() -> String:
	item_serial += 1
	return "item_%d" % item_serial


static func validate_name(candidate: String) -> String:
	var trimmed := candidate.strip_edges()
	if trimmed.is_empty():
		return "name_empty"
	if trimmed.length() > NAME_MAX_LENGTH:
		return "name_too_long"
	return ""
