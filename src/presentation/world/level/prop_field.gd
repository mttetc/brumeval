## Tous les objets dessinés d'un lieu, regroupés par image dans des MultiMesh :
## un quad incliné face caméra pour l'image, un quad vertical pour l'ombre,
## et un cylindre de collision pour ceux qui encombrent.
class_name PropField
extends Node3D

const SHADER := preload("res://src/presentation/world/level/prop_sprite.gdshader")
const PIXEL := 1.0 / 32.0

## Les arbres et buissons du plan deviennent des volumes (TreeForms) :
## nom de l'objet -> [forme, paramètres...]. Trois variantes par nom.
const TREES := {
	"pine_a": ["pine", 6.6, 1.55],
	"pine_b": ["pine", 5.2, 1.25],
	"oak_a": ["broadleaf", 5.6, 1.9, "oak"],
	"oak_b": ["broadleaf", 4.8, 1.65, "oak"],
	"oak_c": ["broadleaf", 6.0, 2.1, "oak"],
	"bush_a": ["bush", 0.85, "bush"],
	"bush_b": ["bush", 0.72, "bush"],
}
const VARIANTS := 3
## Matière de chaque objet, pour ce que font les projectiles qui le touchent (bois par
## défaut, arbres compris).
const MATERIALS := {
	"rock_a": "stone", "rock_b": "stone", "well": "stone", "hearth": "stone",
	"anvil": "metal", "lamp": "metal",
	"bush_a": "soft", "bush_b": "soft", "reeds": "soft", "hay": "soft", "sacks": "soft",
	"tuft": "soft", "tuft_flowers": "soft", "mushrooms": "soft",
}

static var _specs: Dictionary = {}
static var _tree_meshes: Dictionary = {}

var obstacles := StaticBody3D.new()


static func spec(name: String) -> Dictionary:
	if _specs.is_empty():
		_specs = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/props/props.json"))
	return _specs.get(name, {})


## `items` : liste de [nom, x, z, retourné].
func build(items: Array, camera_pitch: float, fade: bool = true) -> void:
	add_child(obstacles)
	var groups: Dictionary[String, Array] = {}
	var trees: Dictionary[String, Array] = {}
	for item: Array in items:
		if TREES.has(item[0]):
			if not trees.has(item[0]):
				trees[item[0]] = []
			trees[item[0]].append(item)
			continue
		if spec(item[0]).is_empty():
			push_warning("Objet inconnu : %s" % item[0])
			continue
		if not groups.has(item[0]):
			groups[item[0]] = []
		groups[item[0]].append(item)
	for name in groups:
		_build_group(name, groups[name], camera_pitch, fade)
	for name in trees:
		_build_trees(name, trees[name], camera_pitch)


static func tree_mesh(name: String, variant: int, camera_pitch: float) -> ArrayMesh:
	var key := "%s/%d" % [name, variant]
	if not _tree_meshes.has(key):
		var form: Array = TREES[name]
		var seed := hash(key)
		match form[0]:
			"pine":
				_tree_meshes[key] = TreeForms.pine(seed, camera_pitch, form[1], form[2])
			"broadleaf":
				# Une variante sur trois prend les couleurs de l'automne.
				var species: String = "oak_autumn" if variant == 2 else form[3]
				_tree_meshes[key] = TreeForms.broadleaf(seed, camera_pitch, form[1], form[2], species)
			"bush":
				_tree_meshes[key] = TreeForms.bush(seed, camera_pitch, form[1], "bush_rust" if variant == 2 and name == "bush_b" else form[2])
	return _tree_meshes[key]


func _build_trees(name: String, items: Array, camera_pitch: float) -> void:
	var by_variant: Array[Array] = []
	for v in VARIANTS:
		by_variant.append([])
	for item: Array in items:
		by_variant[absi(hash(Vector2(item[1], item[2]))) % VARIANTS].append(item)
	for v in VARIANTS:
		var list: Array = by_variant[v]
		if list.is_empty():
			continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = false
		multimesh.mesh = tree_mesh(name, v, camera_pitch)
		multimesh.instance_count = list.size()
		for i in list.size():
			var item: Array = list[i]
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(Vector2(item[1], item[2]))
			var scale := rng.randf_range(0.85, 1.15)
			var basis := Basis.from_scale(Vector3(-scale if item[3] else scale, scale * rng.randf_range(0.92, 1.08), scale))
			var at := Vector3(item[1], float(item[4]) if item.size() > 4 else 0.0, item[2])
			multimesh.set_instance_transform(i, Transform3D(basis, at))
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(instance)
	var footprint := float(spec(name).get("footprint", 0.0))
	if footprint > 0.0:
		var cylinder := CylinderShape3D.new()
		cylinder.radius = footprint * 0.7
		cylinder.height = 2.0
		for item: Array in items:
			var collider := CollisionShape3D.new()
			collider.shape = cylinder
			collider.position = Vector3(item[1], (float(item[4]) if item.size() > 4 else 0.0) + 1.0, item[2])
			collider.set_meta("material", MATERIALS.get(name, "wood"))
			obstacles.add_child(collider)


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
			collider.set_meta("material", MATERIALS.get(name, "wood"))
			obstacles.add_child(collider)
