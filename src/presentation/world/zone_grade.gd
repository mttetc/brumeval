class_name ZoneGrade
extends RefCounted

const SOURCE := "res://content/grades.json"

static var _table: Dictionary = {}

var sun := Color.WHITE
var ambient := Color.WHITE
var fog := Color.WHITE
var shadows := Color.WHITE
var lights := Color.WHITE
var saturation: float = 1.0
var contrast: float = 1.0
var foliage: float = 0.0
var wash: float = 0.0
var lift: float = 0.0
var foliage_dark := Color.BLACK
var foliage_light := Color.WHITE


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	return _table


static func named(id: String) -> ZoneGrade:
	var grades: Dictionary = table()["grades"]
	return from_dict(grades.get(id, grades[String(table()["default"])]))


static func default_id() -> String:
	return String(table()["default"])


static func fade_rate() -> float:
	return float(table()["fade"])


static func from_dict(data: Dictionary) -> ZoneGrade:
	var grade := ZoneGrade.new()
	grade.sun = Color.html(String(data["sun"]))
	grade.ambient = Color.html(String(data["ambient"]))
	grade.fog = Color.html(String(data["fog"]))
	grade.shadows = _triple(data["shadows"])
	grade.lights = _triple(data["lights"])
	grade.saturation = float(data["saturation"])
	grade.contrast = float(data["contrast"])
	grade.foliage = float(data.get("foliage", 0.0))
	grade.wash = float(data.get("wash", 0.0))
	grade.lift = float(data.get("lift", 0.0))
	grade.foliage_dark = Color.html(String(data.get("foliage_dark", "#000000")))
	grade.foliage_light = Color.html(String(data.get("foliage_light", "#ffffff")))
	return grade


static func _triple(values: Array) -> Color:
	return Color(float(values[0]), float(values[1]), float(values[2]))


func approach(target: ZoneGrade, t: float) -> void:
	sun = sun.lerp(target.sun, t)
	ambient = ambient.lerp(target.ambient, t)
	fog = fog.lerp(target.fog, t)
	shadows = shadows.lerp(target.shadows, t)
	lights = lights.lerp(target.lights, t)
	saturation = lerpf(saturation, target.saturation, t)
	contrast = lerpf(contrast, target.contrast, t)


func apply_post(material: ShaderMaterial) -> void:
	material.set_shader_parameter("shadow_tint", Vector3(shadows.r, shadows.g, shadows.b))
	material.set_shader_parameter("light_tint", Vector3(lights.r, lights.g, lights.b))
