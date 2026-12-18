class_name WeaponFamily
extends RefCounted

const SHEATHED := "sheathed"

var id: String
var name: String
var damage_type: String
var grip: String
var sheath: String
var impact: String
var trail: String
var sounds: Dictionary = {}
var moves: Dictionary = {}


static func from_dict(data: Dictionary, common_moves: Dictionary = {}) -> WeaponFamily:
	var family := WeaponFamily.new()
	family.id = data["id"]
	family.name = data.get("name", family.id)
	family.damage_type = data.get("damage_type", family.id)
	family.grip = data.get("grip", "one_hand")
	family.sheath = data.get("sheath", "")
	family.impact = data.get("impact", "")
	family.trail = data.get("trail", "bright")
	family.sounds = data.get("sounds", {})
	family.moves = common_moves.duplicate()
	family.moves.merge(data.get("moves", {}), true)
	return family


func has_role(role: String) -> bool:
	return moves.has(role)


func anim(role: String) -> String:
	return "%s/%s" % [id, role] if moves.has(role) else ""


func move_id(role: String) -> String:
	return String(moves.get(role, ""))


func sound(kind: String, fallback: String = "") -> String:
	return String(sounds.get(kind, fallback))


static func sheathed_anim(role: String) -> String:
	return "%s/%s" % [SHEATHED, role]
