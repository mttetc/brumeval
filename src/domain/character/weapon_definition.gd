## Une arme équipable (content/weapons.json). Sa famille choisit les gestes et les sons ;
## son apparence est sa propre planche de sprites, superposée au corps par profondeur
## (assets/sprites/weapons/<id>_<carrure>), avec sa palette.
class_name WeaponDefinition
extends RefCounted

var id: String
var name: String
## sword, mace, staff, bow... (voir docs/DIRECTION.md, familles d'armes).
var family: String


static func from_dict(data: Dictionary) -> WeaponDefinition:
	var weapon := WeaponDefinition.new()
	weapon.id = data["id"]
	weapon.name = data.get("name", weapon.id)
	weapon.family = data.get("family", "sword")
	return weapon
