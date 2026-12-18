## Tous les objets dessinés d'un lieu, regroupés par image dans des MultiMesh :
## un quad incliné face caméra pour l'image, un quad vertical pour l'ombre,
## et un cylindre de collision pour ceux qui encombrent.
class_name PropField
extends Node3D

const SHADER := preload("res://src/presentation/world/level/prop_sprite.gdshader")
const PIXEL := 1.0 / 32.0

static var _specs: Dictionary = {}

var obstacles := StaticBody3D.new()


static func spec(name: String) -> Dictionary:
	if _specs.is_empty():
		_specs = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/props/props.json"))
	return _specs.get(name, {})


## `items` : liste de [nom, x, z, retourné].
func build(items: Array, camera_pitch: float, fade: bool = true) -> void:
	add_child(obstacles)
	var groups: Dictionary[String, Array] = {}
	for item: Array in items:
		if spec(item[0]).is_empty():
			push_warning("Objet inconnu : %s" % item[0])
			continue
		if not groups.has(item[0]):
			groups[item[0]] = []
		groups[item[0]].append(item)
	for name in groups:
		_build_group(name, groups[name], camera_pitch, fade)


func _build_group(name: String, items: Array, camera_pitch: float, fade: bool) -> void:
	var s := spec(name)
	var size := Vector2(s["size"][0], s["size"][1])
	var origin := Vector2(s["origin"][0], s["origin"][1])
	var quad := QuadMesh.new()
	quad.size = size * PIXEL
	quad.center_offset = Vector3((size.x * 0.5 - origin.x) * PIXEL, (origin.y - size.y * 0.5) * PIXEL, 0.0)
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("tex", load("res://assets/sprites/props/%s.png" % name))
	material.set_shader_parameter("tex_size", size)
	material.set_shader_parameter("sway", float(s.get("sway", 0.0)))
	material.set_shader_parameter("fade_near_player", fade and size.y > 40.0)
	var shadow_material := material.duplicate() as ShaderMaterial
	shadow_material.set_shader_parameter("fade_near_player", false)

	var tilt := Basis(Vector3.RIGHT, deg_to_rad(camera_pitch))
	for pass_index in 2:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = quad
		multimesh.instance_count = items.size()
		for i in items.size():
			var item: Array = items[i]
			var at := Vector3(item[1], float(item[4]) if item.size() > 4 else 0.0, item[2])
			multimesh.set_instance_transform(i, Transform3D(tilt if pass_index == 0 else Basis.IDENTITY, at))
			multimesh.set_instance_custom_data(i, Color(1.0 if item[3] else 0.0, 0.0, 0.0, 0.0))
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.material_override = material if pass_index == 0 else shadow_material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if pass_index == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(instance)

	var footprint := float(s.get("footprint", 0.0))
	if footprint > 0.0:
		var cylinder := CylinderShape3D.new()
		cylinder.radius = footprint
		cylinder.height = 2.0
		for item: Array in items:
			var collider := CollisionShape3D.new()
			collider.shape = cylinder
			collider.position = Vector3(item[1], (float(item[4]) if item.size() > 4 else 0.0) + 1.0, item[2])
			obstacles.add_child(collider)
