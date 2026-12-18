## Ombre des frondaisons (ou des nuages, à découvert) : une nappe trouée posée
## au-dessus du héros, qui ne fait que porter ombre. Sa densité suit la zone
## (`canopy` dans le plan : 0 à découvert, 0,5 en sous-bois) et s'y fond doucement.
class_name Canopy
extends MeshInstance3D

const HEIGHT := 12.0

var coverage: float = 0.0
var _material := ShaderMaterial.new()


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(80.0, 80.0)
	mesh = plane
	_material.shader = preload("res://src/presentation/world/canopy.gdshader")
	_material.set_shader_parameter("noise_tex", Textures.get_texture("noise"))
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func update(focus: Vector3, target: float, delta: float) -> void:
	coverage = lerpf(coverage, target, 1.0 - exp(-1.5 * delta))
	global_position = Vector3(focus.x, focus.y + HEIGHT, focus.z)
	_material.set_shader_parameter("coverage", coverage)
	visible = coverage > 0.02
