class_name WeaponDefinition
extends RefCounted

var id: String
var name: String
var family: String
var implicit: Dictionary = {}


static func from_dict(data: Dictionary) -> WeaponDefinition:
	var weapon := WeaponDefinition.new()
	weapon.id = data["id"]
	weapon.name = data.get("name", weapon.id)
	weapon.family = data.get("family", "sword")
	weapon.implicit = data.get("implicit", {})
	return weapon
