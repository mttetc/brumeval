## Construit un lieu extérieur : relief et sol, rivière et ponts, cascade,
## falaises, maisons, objets, lanternes et monstres. Le plan vient de
## content/maps, la géométrie précalculée de assets/maps (tools/spritegen/mapgen.py).
class_name OutdoorBuilder
extends RefCounted

## Hauteur de l'eau par défaut, si le plan n'en donne pas.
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
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/maps/%s.json" % level.id))
	var terrain := Terrain.from_data(data["ground"])
	level.terrain = terrain
	level.river = data.get("river")
	var splat_info: Dictionary = data["splat"]
	var splat_texture: Texture2D = load("res://assets/maps/%s_splat.png" % level.id)
	level.splat = splat_texture.get_image()
	if level.splat.is_compressed():
		level.splat.decompress()
	level.splat_rect = Rect2(splat_info["origin"][0], splat_info["origin"][1], splat_info["size"][0], splat_info["size"][1])
	level.spawn_point = _on_ground(terrain, data, Vector3(plan["spawn"][0], 0.0, plan["spawn"][1]))
	for name: String in plan.get("spots", {}):
		var at: Array = plan["spots"][name]
		level.spots[name] = _on_ground(terrain, data, Vector3(at[0], 0.0, at[1]))

	var world := level.navigation
	level.add_child(world)
	_ground(world, plan, data)
	if data.get("river") != null:
		_river(world, data)
	if plan.has("waterfall"):
		_waterfall(world, plan["waterfall"])
	if data.get("river") != null:
		for fall: Dictionary in data["river"].get("falls", []):
			_waterfall(world, fall)
	for cliff: Dictionary in plan.get("cliffs", []):
		_cliff(world, cliff)
	for ramp: Dictionary in data.get("ramps", []):
		if ramp.get("kind", "slope") == "stairs":
			_stairs(world, ramp)
	_bounds(world, plan["bounds"])
	var grounds: Dictionary = data.get("buildings", {})
	for building: Dictionary in plan.get("buildings", []):
		var placed := building.duplicate()
		placed["y"] = float(grounds.get(building["id"], terrain.height_at(building["pos"][0], building["pos"][1])))
		BuildingBuilder.build(placed, level, world)
	var props := PropField.new()
	world.add_child(props)
	props.build(data["props"], camera_pitch)
	for item: Array in data["props"]:
		if item[0] == "lamp":
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.72, 0.42)
			light.omni_range = 7.5
			light.omni_attenuation = 1.4
			light.position = Vector3(float(item[1]) + (-0.28 if item[3] else 0.28), float(item[4]) + 1.75, item[2])
			world.add_child(light)
			level.add_lamp(light, 2.4)
	for entry: Array in plan.get("enemies", []):
		var enemy := Enemy.new()
		enemy.setup(App.catalog.get_enemy(entry[0]), camera_pitch)
		enemy.position = terrain.on_ground(Vector3(entry[1], 0.0, entry[2])) + Vector3.UP * 0.2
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
	var steepness := PackedColorArray()
	var wet := Marshalls.base64_to_raw(ground["wet"]) if ground.has("wet") else PackedByteArray()
	var cavity := Marshalls.base64_to_raw(ground["cavity"]) if ground.has("cavity") else PackedByteArray()
	vertices.resize(nx * nz)
	normals.resize(nx * nz)
	steepness.resize(nx * nz)
	for z in nz:
		for x in nx:
			var i := z * nx + x
			vertices[i] = Vector3(origin.x + x * spacing, heights[i], origin.y + z * spacing)
			var left := heights[z * nx + maxi(x - 1, 0)]
			var right := heights[z * nx + mini(x + 1, nx - 1)]
			var up := heights[maxi(z - 1, 0) * nx + x]
			var down := heights[mini(z + 1, nz - 1) * nx + x]
			normals[i] = Vector3(left - right, 2.0 * spacing, up - down).normalized()
			# Raideur réelle : la plus forte marche vers un voisin, en mètres par mètre.
			var h := heights[i]
			var drop := maxf(maxf(absf(h - left), absf(h - right)), maxf(absf(h - up), absf(h - down)))
			steepness[i] = Color(clampf(drop / spacing / 4.0, 0.0, 1.0), wet[i] / 255.0 if not wet.is_empty() else 0.0,
				cavity[i] / 255.0 if not cavity.is_empty() else 0.0)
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
	arrays[Mesh.ARRAY_COLOR] = steepness
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/presentation/world/level/ground.gdshader")
	var layers := {"grass": "grass", "meadow": "meadow", "path": "path", "cobble": "cobble", "sand": "sand",
		"riverbed": "riverbed", "forest": "forest_floor", "cliff": "cliff", "wall": "stone_wall"}
	for key: String in layers:
		material.set_shader_parameter(key + "_tex", Textures.get_texture(layers[key]))
		material.set_shader_parameter(key + "_n", Textures.get_texture(layers[key] + "_n"))
	material.set_shader_parameter("noise_tex", Textures.get_texture("noise"))
	var walls_path := "res://assets/maps/%s_walls.png" % plan["id"]
	if ResourceLoader.exists(walls_path):
		material.set_shader_parameter("walls", load(walls_path))
	material.set_shader_parameter("ground_origin", origin)
	material.set_shader_parameter("ground_size", Vector2((nx - 1) * spacing, (nz - 1) * spacing))
	var splat: Dictionary = data["splat"]
	material.set_shader_parameter("splat", load("res://assets/maps/%s_splat.png" % plan["id"]))
	material.set_shader_parameter("splat_origin", Vector2(splat["origin"][0], splat["origin"][1]))
	material.set_shader_parameter("splat_size", Vector2(splat["size"][0], splat["size"][1]))
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)

	# Collision : les triangles du sol eux-mêmes, exacts au centimètre près.
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	parent.add_child(body)


## Niveau de l'eau au point `i` du tracé de la rivière.
static func _level(river: Dictionary, i: int) -> float:
	var levels: Array = river.get("levels", [])
	if levels.is_empty():
		return WATER_LEVEL
	return float(levels[clampi(i, 0, levels.size() - 1)])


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
		var y := _level(river, i)
		var row := PackedVector3Array([Vector3(left.x, y, left.y), Vector3(right.x, y, right.y)])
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

	# Berges : un obstacle pour les monstres, les PNJ et la navigation (couche BANKS),
	# que le héros ignore : lui entre dans l'eau, passe à gué sur les bords et nage au milieu.
	var spans: Array[Vector2] = []
	for bridge: Dictionary in data["bridges"]:
		# Le lit reste ouvert sur toute la largeur du pont (deux points par mètre), plus une
		# marge : un pont qui croise en biais couvre plus de rivière que sa largeur.
		var reach := float(bridge["width"]) * 0.5 / 0.5 + 2.0
		spans.append(Vector2(float(bridge["index"]) - reach, float(bridge["index"]) + reach))
		_bridge(parent, bridge)
	var body := StaticBody3D.new()
	body.collision_layer = Level.BANKS_LAYER
	body.collision_mask = 0
	parent.add_child(body)
	for i in range(0, points.size() - 1, 2):
		var blocked := true
		for span in spans:
			if i + 2 >= span.x and i <= span.y:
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
		shape.transform = Transform3D(Basis(Vector3.UP, atan2(b.x - a.x, b.y - a.y)), Vector3(mid.x, _level(river, i) + 1.0, mid.y))
		body.add_child(shape)


static func along_prev(along: float, points: PackedVector2Array, i: int) -> float:
	return along - points[i].distance_to(points[i - 1])


## Le sol sous un point, ponts compris : un lieu posé sur un pont est sur son tablier,
## pas dans le lit de la rivière en dessous.
static func _on_ground(terrain: Terrain, data: Dictionary, point: Vector3) -> Vector3:
	var ground := terrain.on_ground(point)
	for bridge: Dictionary in data.get("bridges", []):
		var rad := deg_to_rad(float(bridge["angle"]))
		var along := Vector2(sin(rad), cos(rad))
		var offset := Vector2(point.x - float(bridge["pos"][0]), point.z - float(bridge["pos"][1]))
		if absf(offset.dot(along)) < float(bridge["length"]) * 0.5 and absf(offset.dot(Vector2(along.y, -along.x))) < float(bridge["width"]) * 0.5:
			ground.y = maxf(ground.y, float(bridge["deck"]) + 0.08)
	return ground


static func _bridge(parent: Node3D, bridge: Dictionary) -> void:
	var root := Node3D.new()
	root.position = Vector3(bridge["pos"][0], float(bridge.get("deck", 0.0)), bridge["pos"][1])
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
		var drop := maxf(float(bridge.get("deck", 0.0)) - float(bridge.get("water", -1.0)) + 0.4, 1.0)
		BuildingBuilder.box(root, Vector3(width + 0.1, drop, length * 0.55), Vector3(0, -0.1 - drop * 0.5, 0), side)
	for x in [-width * 0.5, width * 0.5]:
		if stone:
			BuildingBuilder.box(root, Vector3(0.35, 0.55, length), Vector3(x, 0.3, 0), side)
		else:
			var foot := float(bridge.get("water", -1.0)) - float(bridge.get("deck", 0.0)) - 0.4
			for z in [-length * 0.5 + 0.2, 0.0, length * 0.5 - 0.2]:
				BuildingBuilder.beam(root, Vector3(x, minf(foot, -1.2), z), Vector3(x, 0.85, z), side, 0.18)
			BuildingBuilder.beam(root, Vector3(x, 0.8, -length * 0.5), Vector3(x, 0.8, length * 0.5), side, 0.14)
	var body := StaticBody3D.new()
	body.set_meta("surface", "wood")
	root.add_child(body)
	for x in [-width * 0.5 - 0.1, width * 0.5 + 0.1]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.3, 2.0, length - 0.4)
		shape.shape = box
		shape.position = Vector3(x, 1.0, 0)
		body.add_child(shape)
	# Le tablier est un bloc plein jusqu'au fond du lit : on ne se glisse pas dessous à la nage.
	var water := float(bridge.get("water", -1.0)) - float(bridge.get("deck", 0.0))
	var bottom := water - 2.5
	_solid(body, Vector3(width, 0.08 - bottom, length), Transform3D(Basis.IDENTITY, Vector3(0, (0.08 + bottom) * 0.5, 0)))
	# Aux deux bouts, une rampe douce relie le tablier au sol : pas de marche qui arrête le pas.
	var run := 1.6
	var drop := 0.5
	var slope := atan2(drop, run)
	var ramp_length := sqrt(run * run + drop * drop) + 0.1
	for end in [-1.0, 1.0]:
		var tilt := Basis(Vector3.RIGHT, slope * end)
		var surface := Vector3(0, 0.08 - drop * 0.5, end * (length * 0.5 + run * 0.5))
		var at := surface - tilt.y * 0.15
		_solid(body, Vector3(width, 0.3, ramp_length), Transform3D(tilt, at))
		BuildingBuilder.box(root, Vector3(width, 0.3, ramp_length), at - tilt.y * 0.005, deck, tilt)


static func _solid(body: StaticBody3D, size: Vector3, transform: Transform3D) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = transform
	body.add_child(shape)


## Escalier de pierre posé sur une rampe : des marches de 25 cm environ, avec
## un muret de chaque côté. La collision reste le plan incliné du relief.
static func _stairs(parent: Node3D, ramp: Dictionary) -> void:
	var a := Vector3(ramp["from"][0], float(ramp["from_height"]), ramp["from"][1])
	var b := Vector3(ramp["to"][0], float(ramp["to_height"]), ramp["to"][1])
	var width := float(ramp.get("width", 2.4))
	var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var run := flat.length()
	var rise := b.y - a.y
	var steps := maxi(int(round(absf(rise) / 0.25)), 2)
	var basis := Basis(Vector3.UP, atan2(flat.x, flat.z))
	var stone := Textures.surface("stone_wall")
	var tread := Textures.surface("cobble")
	for i in steps:
		var t0 := float(i) / steps
		var t1 := float(i + 1) / steps
		var top := a.y + rise * t1 if rise > 0.0 else a.y + rise * t0
		var bottom := minf(a.y, b.y) - 0.4
		var center := a + flat * ((t0 + t1) * 0.5)
		var depth := run / steps + 0.02
		BuildingBuilder.box(parent, Vector3(width, top - bottom, depth), Vector3(center.x, (top + bottom) * 0.5, center.z), tread if i % 2 == 0 else stone, basis)
	for side in [-1.0, 1.0]:
		var offset := basis * Vector3(side * (width * 0.5 + 0.18), 0.0, 0.0)
		var low := Vector3(a.x, a.y, a.z) + offset
		var high := Vector3(b.x, b.y, b.z) + offset
		var mid := (low + high) * 0.5
		var length := low.distance_to(high)
		var tilt := Basis(Vector3.UP, atan2(flat.x, flat.z)) * Basis(Vector3.RIGHT, -atan2(rise, run))
		BuildingBuilder.box(parent, Vector3(0.36, 0.5, length + 0.3), mid + Vector3.UP * 0.2, stone, tilt)


## Chute d'eau : un rideau de filets qui tombent, et sa brume au pied. Le plan peut en
## poser une à la main (`at`, `width`, `height`) ; la rivière pose les siennes à chaque
## marche (`top`, `bottom`, `angle` : le sens du courant).
static func _waterfall(parent: Node3D, spec: Dictionary) -> void:
	var width := float(spec["width"])
	var bottom := float(spec.get("bottom", WATER_LEVEL))
	var height := float(spec["top"]) - bottom if spec.has("top") else float(spec["height"])
	var flow := Basis(Vector3.UP, deg_to_rad(float(spec.get("angle", 0.0))))
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height + 0.4)
	var fall := MeshInstance3D.new()
	fall.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/presentation/world/level/waterfall.gdshader")
	material.set_shader_parameter("noise_tex", Textures.get_texture("noise"))
	material.set_shader_parameter("size_m", quad.size)
	fall.material_override = material
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var foot := Vector3(spec["at"][0], bottom, spec["at"][1]) + flow * Vector3(0, 0, 0.25)
	fall.transform = Transform3D(flow, foot + Vector3.UP * (height * 0.5 - 0.15))
	parent.add_child(fall)
	var mist := Fx.burst(parent, foot + flow * Vector3(0, 0.35, 0.6), {
		"amount": int(20 + width * 6), "lifetime": 1.6, "speed_min": 0.6, "speed_max": 1.6, "gravity": -0.4,
		"color": Color(0.9, 0.95, 1.0, 0.5), "size": 0.35, "ring": width * 0.45, "one_shot": false, "soft": true})
	mist.name = "Mist"


static func _cliff(parent: Node3D, spec: Dictionary) -> void:
	var points: Array = spec["points"]
	var height := float(spec["height"])
	var rock := Textures.surface("cliff")
	var top := Textures.surface("grass")
	var body := StaticBody3D.new()
	body.set_meta("material", "stone")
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
	body.set_meta("material", "none")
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
