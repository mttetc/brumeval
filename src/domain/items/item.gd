class_name Item
extends RefCounted

var uid: String
var base: String
var rarity: String
var element: String = ""
var level: int = 1
var name: String
var stats: Dictionary[String, float] = {}
var mods: Dictionary[String, float] = {}


static func from_dict(data: Dictionary) -> Item:
	var item := Item.new()
	item.uid = data["uid"]
	item.base = data["base"]
	item.rarity = data.get("rarity", "common")
	item.element = data.get("element", "")
	item.level = int(data.get("level", 1))
	item.name = data.get("name", item.base)
	for key: String in data.get("stats", {}):
		item.stats[key] = float(data["stats"][key])
	for key: String in data.get("mods", {}):
		item.mods[key] = float(data["mods"][key])
	return item


func to_dict() -> Dictionary:
	return {
		"uid": uid,
		"base": base,
		"rarity": rarity,
		"element": element,
		"level": level,
		"name": name,
		"stats": stats.duplicate(),
		"mods": mods.duplicate(),
	}


func stat_bonus() -> Stats:
	return Stats.from_dict(stats)


func effects() -> Dictionary:
	var merged := {}
	for key in stats:
		merged[key] = stats[key]
	for key in mods:
		merged[key] = mods[key]
	return merged
