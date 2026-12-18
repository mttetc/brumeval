## Réglages du joueur, gardés d'une partie à l'autre (user://settings.cfg).
class_name GameSettings
extends RefCounted

const PATH := "user://settings.cfg"
## Préférence de ciblage automatique : l'ennemi le plus proche, le plus loin (dans la
## portée), ou celui qui a le moins de PV.
const TARGETING := ["near", "far", "weak"]
const TARGETING_NAMES := ["le plus proche", "le plus loin", "le moins de PV"]

static var _file: ConfigFile


static func _config() -> ConfigFile:
	if _file == null:
		_file = ConfigFile.new()
		_file.load(PATH)
	return _file


static func targeting() -> String:
	var value := String(_config().get_value("combat", "targeting", "near"))
	return value if value in TARGETING else "near"


static func set_targeting(value: String) -> void:
	_config().set_value("combat", "targeting", value)
	_config().save(PATH)
