## Caméra HD-2D : téléobjectif plongeant, suivi amorti, tremblement, flou de
## profondeur avant et arrière qui donne l'effet maquette.
class_name CameraRig
extends Node3D

const PITCH := -34.0

var target: Node3D
var distance: float = 12.5
var bounds := Rect2(-1000, -1000, 2000, 2000)
var camera := Camera3D.new()
var attributes := CameraAttributesPractical.new()

var _focus := Vector3.ZERO
var _shake: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	camera.fov = 30.0
	camera.near = 0.5
	camera.far = 160.0
	camera.rotation_degrees.x = PITCH
	attributes.dof_blur_far_enabled = true
	attributes.dof_blur_near_enabled = true
	attributes.dof_blur_amount = 0.12
	camera.attributes = attributes
	add_child(camera)
	set_distance(distance)


func set_distance(value: float) -> void:
	distance = value
	attributes.dof_blur_far_distance = distance + 2.0
	attributes.dof_blur_far_transition = 7.0
	attributes.dof_blur_near_distance = distance - 3.5
	attributes.dof_blur_near_transition = 3.0


func snap() -> void:
	if target != null:
		_focus = _clamped(target.global_position)
	_place(Vector3.ZERO)


func shake(amount: float) -> void:
	_shake = minf(_shake + amount, 1.2)


func _process(delta: float) -> void:
	_time += delta
	if target != null:
		var goal := _clamped(target.global_position + Vector3.UP * 0.6)
		_focus = _focus.lerp(goal, 1.0 - exp(-7.0 * delta))
	_shake = maxf(_shake - delta * 2.4, 0.0)
	var jolt := Vector3(sin(_time * 53.0), sin(_time * 47.0 + 1.3), 0.0) * _shake * _shake * 0.35
	_place(jolt)


func _place(offset: Vector3) -> void:
	var pitch := deg_to_rad(-PITCH)
	camera.global_position = _focus + Vector3(0.0, sin(pitch), cos(pitch)) * distance + offset


func _clamped(point: Vector3) -> Vector3:
	return Vector3(clampf(point.x, bounds.position.x, bounds.end.x), point.y, clampf(point.z, bounds.position.y, bounds.end.y))
