## Construit un lieu extérieur : relief et sol, rivière et ponts, cascade,
## falaises, maisons, objets, lanternes et monstres. Le plan vient de
## content/maps, la géométrie précalculée de assets/maps (tools/spritegen/mapgen.py).
class_name OutdoorBuilder
extends RefCounted

const WATER_LEVEL := -0.3


static func build(plan: Dictionary, camera_pitch: float) -> Level:
	var level := Level.new()
	level.id = plan["id"]
	level.title = plan.get("name", "")
	level.kind = "outdoor"
	level.music = plan.get("music", "")
	level.zones = plan.get("zones", [])
	level.camera_distance = 19.0
	var cb: Array = plan["camera_bounds"]
	level.camera_bounds = Rect2(cb[0], cb[1], cb[2], cb[3])
	level.spawn_point = Vector3(plan["spawn"][0], 0.0, plan["spawn"][1])
	for name: String in plan.get("spots", {}):
		var at: Array = plan["spots"][name]
		level.spots[name] = Vector3(at[0], 0.0, at[1])
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/maps/%s.json" % level.id))

	var world := level.navigation
	level.add_child(world)
	_ground(world, plan, data)
	if data.get("river") != null:
		_river(world, data)
	if plan.has("waterfall"):
		_waterfall(world, plan["waterfall"])
	for cliff: Dictionary in plan.get("cliffs", []):
		_cliff(world, cliff)
	_bounds(world, plan["bounds"])
	for building: Dictionary in plan.get("buildings", []):
		BuildingBuilder.build(building, level, world)
	var props := PropField.new()
	world.add_child(props)
	props.build(data["props"], camera_pitch)
	for item: Array in data["props"]:
		if item[0] == "lamp":
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.72, 0.42)
			light.omni_range = 7.5
			light.omni_attenuation = 1.4
			light.position = Vector3(float(item[1]) + (-0.28 if item[3] else 0.28), 1.75, item[2])
			world.add_child(light)
			level.add_lamp(light, 2.4)
	for entry: Array in plan.get("enemies", []):
		var enemy := Enemy.new()
		enemy.setup(App.catalog.get_enemy(entry[0]), camera_pitch)
		enemy.position = Vector3(entry[1], 0.0, entry[2])
		level.add_child(enemy)
	return level


static func _ground(parent: Node3D, plan: Dictionary, data: Dictionary) -> void:
	var ground: Dictionary = data["ground"]
	var nx := int(ground["size"][0])
	var nz := int(ground["size"][1])
	var spacing := float(ground["spacing"])
	var origin := Vector2(ground["origin"][0], ground["origin"][1])
	var heights := Marshalls.base64_to_raw(ground["heights"]).to_float32_array()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	vertices.resize(nx * nz)
	normals.resize(nx * nz)
	for z in nz:
		for x in nx:
			var i := z * nx + x
			vertices[i] = Vector3(origin.x + x * spacing, heights[i], origin.y + z * spacing)
			var left := heights[z * nx + maxi(x - 1, 0)]
			var right := heights[z * nx + mini(x + 1, nx - 1)]
			var up := heights[maxi(z - 1, 0) * nx + x]
			var down := heights[mini(z + 1, nz - 1) * nx + x]
			normals[i] = Vector3(left - right, 2.0 * spacing, up - down).normalized()
	var indices := PackedInt32Array()
	indices.resize((nx - 1) * (nz - 1) * 6)
	var k := 0
	for z in nz - 1:
		for x in nx - 1:
			var a := z * nx + x
			var b := a + 1
			var c := a + nx
			var d := c + 1
			indices[k] = a; indices[k + 1] = b; indices[k + 2] = c
			indices[k + 3] = b; indices[k + 4] = d; indices[k + 5] = c
			k += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/presentation/world/level/ground.gdshader")
	for layer in ["grass", "meadow", "path", "cobble", "sand", "riverbed", "noise"]:
		material.set_shader_parameter(layer + "_tex", Textures.get_texture(layer))
	material.set_shader_parameter("forest_tex", Textures.get_texture("forest_floor"))
	var splat: Dictionary = data["splat"]
	material.set_shader_parameter("splat", load("res://assets/maps/%s_splat.png" % plan["id"]))
	material.set_shader_parameter("splat_origin", Vector2(splat["origin"][0], splat["origin"][1]))
	material.set_shader_parameter("splat_size", Vector2(splat["size"][0], splat["size"][1]))
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)

	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3((nx - 1) * spacing, 1.0, (nz - 1) * spacing)
	shape.shape = box
	shape.position = Vector3(origin.x + box.size.x * 0.5, -0.5, origin.y + box.size.z * 0.5)
	body.add_child(shape)
	parent.add_child(body)


static func _river(parent: Node3D, data: Dictionary) -> void:
	var river: Dictionary = data["river"]
	var center: Array = river["center"]
	var width := float(river["width"])
	var points := PackedVector2Array()
	for p: Array in center:
		points.append(Vector2(p[0], p[1]))

	# Surface de l'eau : un ruban le long du courant, un peu plus large que le lit.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := width * 0.5 + 0.7
	var along := 0.0
	var previous := PackedVector3Array()
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var normal := Vector2(-tangent.y, tangent.x)
		if i > 0:
			along += points[i].distance_to(points[i - 1])
		var left := points[i] + normal * half
		var right := points[i] - normal * half
		var row := PackedVector3Array([Vector3(left.x, WATER_LEVEL, left.y), Vector3(right.x, WATER_LEVEL, right.y)])
		if i > 0:
			var quad := [previous[0], previous[1], row[0], row[1]]
			var uvs := [Vector2(half, along_prev(along, points, i)), Vector2(-half, along_prev(along, points, i)), Vector2(half, along), Vector2(-half, along)]
			for idx in [0, 1, 2, 1, 3, 2]:
				tool.set_uv(uvs[idx])
				tool.set_normal(Vector3.UP)
				tool.add_vertex(quad[idx])
		previous = row
	var water := MeshInstance3D.new()
	water.mesh = tool.commit()
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/presentation/world/level/water.gdshader")
	material.set_shader_parameter("noise_tex", Textures.get_texture("noise"))
	material.set_shader_parameter("half_width", half)
	water.material_override = material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)

	# Berges infranchissables, sauf sous les ponts.
	var spans: Array[Vector2] = []
	for bridge: Dictionary in data["bridges"]:
		var reach := float(bridge["width"]) * 0.5 / 0.5 + 0.4
		spans.append(Vector2(float(bridge["index"]) - reach, float(bridge["index"]) + reach))
		_bridge(parent, bridge)
	var body := StaticBody3D.new()
	parent.add_child(body)
	for i in range(0, points.size() - 1, 2):
		var blocked := true
		for span in spans:
			if i >= span.x and i <= span.y:
				blocked = false
		if not blocked:
			continue
		var a := points[i]
		var b := points[mini(i + 2, points.size() - 1)]
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(width - 0.2, 3.0, a.distance_to(b) + 0.3)
		shape.shape = box
		var mid := (a + b) * 0.5
		shape.transform = Transform3D(Basis(Vector3.UP, atan2(b.x - a.x, b.y - a.y)), Vector3(mid.x, 1.5, mid.y))
		body.add_child(shape)


static func along_prev(along: float, points: PackedVector2Array, i: int) -> float:
	return along - points[i].distance_to(points[i - 1])


static func _bridge(parent: Node3D, bridge: Dictionary) -> void:
	var root := Node3D.new()
	root.position = Vector3(bridge["pos"][0], 0.0, bridge["pos"][1])
	root.rotation_degrees.y = float(bridge["angle"])
	parent.add_child(root)
	var length := float(bridge["length"])
	var width := float(bridge["width"])
	var stone: bool = bridge["kind"] == "stone"
	var deck := Textures.surface("cobble" if stone else "planks")
	var side := Textures.surface("stone_wall" if stone else "timber")
	# Le pont va le long de z local (d'une rive à l'autre).
	BuildingBuilder.box(root, Vector3(width, 0.3, length), Vector3(0, -0.07, 0), deck)
	if stone:
		BuildingBuilder.box(root, Vector3(width + 0.1, 1.0, length * 0.55), Vector3(0, -0.6, 0), side)
	for x in [-width * 0.5, width * 0.5]:
		if stone:
			BuildingBuilder.box(root, Vector3(0.35, 0.55, length), Vector3(x, 0.3, 0), side)
		else:
			for z in [-length * 0.5 + 0.2, 0.0, length * 0.5 - 0.2]:
				BuildingBuilder.beam(root, Vector3(x, -1.2, z), Vector3(x, 0.85, z), side, 0.18)
			BuildingBuilder.beam(root, Vector3(x, 0.8, -length * 0.5), Vector3(x, 0.8, length * 0.5), side, 0.14)
	var body := StaticBody3D.new()
	root.add_child(body)
	for x in [-width * 0.5 - 0.1, width * 0.5 + 0.1]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.3, 2.0, length - 0.4)
		shape.shape = box
		shape.position = Vector3(x, 1.0, 0)
		body.add_child(shape)


static func _waterfall(parent: Node3D, spec: Dictionary) -> void:
	var width := float(spec["width"])
	var height := float(spec["height"])
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height + 0.4)
	var fall := MeshInstance3D.new()
	fall.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/presentation/world/level/waterfall.gdshader")
	material.set_shader_parameter("noise_tex", Textures.get_texture("noise"))
	material.set_shader_parameter("size_m", quad.size)
	fall.material_override = material
	fall.position = Vector3(spec["at"][0], height * 0.5 + WATER_LEVEL - 0.2, float(spec["at"][1]) + 0.25)
	parent.add_child(fall)
	var mist := Fx.burst(parent, Vector3(spec["at"][0], 0.1, float(spec["at"][1]) + 0.8), {
		"amount": 40, "lifetime": 1.6, "speed_min": 0.6, "speed_max": 1.6, "gravity": -0.4,
		"color": Color(0.9, 0.95, 1.0, 0.5), "size": 0.35, "ring": width * 0.45, "one_shot": false, "soft": true})
	mist.name = "Mist"


static func _cliff(parent: Node3D, spec: Dictionary) -> void:
	var points: Array = spec["points"]
	var height := float(spec["height"])
	var rock := Textures.surface("cliff")
	var top := Textures.surface("grass")
	var body := StaticBody3D.new()
	parent.add_child(body)
	for i in points.size() - 1:
		var a := Vector3(points[i][0], 0.0, points[i][1])
		var b := Vector3(points[i + 1][0], 0.0, points[i + 1][1])
		var length := a.distance_to(b)
		var basis := Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z) - PI * 0.5)
		var mid := (a + b) * 0.5
		var away := basis * Vector3.FORWARD
		BuildingBuilder.box(parent, Vector3(length, height, 4.0), mid + away * 1.6 + Vector3.UP * height * 0.5, rock, basis)
		BuildingBuilder.box(parent, Vector3(length + 0.2, 0.35, 4.2), mid + away * 1.6 + Vector3.UP * (height + 0.1), top, basis)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(length, height, 4.0)
		shape.shape = box
		shape.transform = Transform3D(basis, mid + away * 1.6 + Vector3.UP * height * 0.5)
		body.add_child(shape)


static func _bounds(parent: Node3D, bounds: Array) -> void:
	var rect := Rect2(bounds[0], bounds[1], bounds[2], bounds[3])
	var body := StaticBody3D.new()
	parent.add_child(body)
	var walls := [
		[Vector3(rect.get_center().x, 2, rect.position.y - 0.5), Vector3(rect.size.x + 2, 4, 1)],
		[Vector3(rect.get_center().x, 2, rect.end.y + 0.5), Vector3(rect.size.x + 2, 4, 1)],
		[Vector3(rect.position.x - 0.5, 2, rect.get_center().y), Vector3(1, 4, rect.size.y + 2)],
		[Vector3(rect.end.x + 0.5, 2, rect.get_center().y), Vector3(1, 4, rect.size.y + 2)],
	]
	for wall: Array in walls:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = wall[1]
		shape.shape = box
		shape.position = wall[0]
		body.add_child(shape)
