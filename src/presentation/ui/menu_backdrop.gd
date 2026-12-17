## Fond des menus : le vrai village à l'heure dorée, survolé lentement par la
## caméra, avec des cendres qui montent.
class_name MenuBackdrop
extends Node3D

const HOUR := 18.4
const PATH: Array[Vector3] = [Vector3(-8, 0, 12), Vector3(-2, 0, 0), Vector3(10, 0, -6), Vector3(4, 0, -16), Vector3(-10, 0, -6)]

var atmosphere := Atmosphere.new()
var rig := CameraRig.new()
var level: Level
var _focus := Node3D.new()
var _time: float = 0.0


func _ready() -> void:
	add_child(atmosphere)
	level = LevelFactory.build("brumeval", CameraRig.PITCH)
	add_child(level)
	add_child(_focus)
	add_child(rig)
	rig.target = _focus
	rig.set_distance(24.0)
	_focus.position = PATH[0]
	rig.snap()
	atmosphere.update(HOUR)
	level.apply_night(atmosphere.night_factor)


func _process(delta: float) -> void:
	_time += delta * 0.035
	var count := PATH.size()
	var i := int(_time) % count
	var t := _time - floorf(_time)
	_focus.position = PATH[i].cubic_interpolate(PATH[(i + 1) % count], PATH[(i - 1 + count) % count], PATH[(i + 2) % count], t)
	RenderingServer.global_shader_parameter_set("player_position", Vector3(0, -100, 0))
