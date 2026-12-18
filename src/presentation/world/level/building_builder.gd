## Maisons du village en volumes simples habillés de textures pixel art :
## murs, colombages, soubassement, toit à deux pans, porte, fenêtres qui
## s'allument la nuit, cheminée qui fume, roue de moulin, clocher.
class_name BuildingBuilder
extends RefCounted

const PITCH := 38.0
const OVERHANG := 0.55
const BEAM := 0.2


static func build(spec: Dictionary, level: Level, parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = spec["id"]
	var w := float(spec["size"][0])
	var d := float(spec["size"][1])
	var h := float(spec["height"])
	root.position = Vector3(spec["pos"][0], float(spec.get("y", 0.0)), spec["pos"][1])
	parent.add_child(root)
	var wall := Textures.surface(spec["wall"])
	box(root, Vector3(w, h, d), Vector3(0, h * 0.5, 0), wall)
	if spec.has("base"):
		box(root, Vector3(w + 0.16, 0.7, d + 0.16), Vector3(0, 0.35, 0), Textures.surface(spec["base"]))
	if spec.has("frame"):
		_timber(root, w, h, d, Textures.surface(spec["frame"]))
	var rise := _roof(root, w, h, d, Textures.surface(spec["roof"]), wall)

	var door: Dictionary = spec.get("door", {})
	var door_x := float(door.get("offset", 0.0))
	_door(root, door_x, d)
	_windows(root, w, h, d, door_x, level)
	if spec.has("chimney"):
		_chimney(root, Vector2(spec["chimney"][0], spec["chimney"][1]), h, d, rise, spec.get("smoke", true))
	if spec.has("sign"):
		_sign(root, String(spec["sign"]), door_x, d)
	if spec.get("spire", false):
		_spire(root, w, h, d, rise)
	if spec.has("wheel"):
		_wheel(root, w)

	var body := StaticBody3D.new()
	body.set_meta("material", "stone" if String(spec["wall"]).contains("stone") else "wood")
	var shape := CollisionShape3D.new()
	var extents := BoxShape3D.new()
	extents.size = Vector3(w + 0.2, h, d + 0.2)
	shape.shape = extents
	shape.position.y = h * 0.5
	body.add_child(shape)
	root.add_child(body)

	var front := root.position + Vector3(door_x, 0.0, d * 0.5 + 1.4)
	if door.get("to") != null:
		level.exits[String(door["to"])] = front
		var trigger := DoorTrigger.new()
		trigger.destination = String(door["to"])
		trigger.size = Vector3(1.4, 2.0, 0.6)
		trigger.position = Vector3(door_x, 1.0, d * 0.5 + 0.35)
		root.add_child(trigger)
		trigger.entered.connect(level.request_travel)
	if door.has("spot"):
		level.spots[String(door["spot"])] = front - Vector3(0, 0, 0.9)
		level.hidden_spots[String(door["spot"])] = true


static func box(parent: Node3D, size: Vector3, at: Vector3, material: Material, basis := Basis.IDENTITY) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.transform = Transform3D(basis, at)
	parent.add_child(instance)
	return instance


static func beam(parent: Node3D, from: Vector3, to: Vector3, material: Material, thickness: float = BEAM) -> void:
	var direction := to - from
	var up := Vector3.UP if absf(direction.normalized().y) < 0.95 else Vector3.BACK
	var basis := Basis.looking_at(direction, up)
	box(parent, Vector3(thickness, thickness, direction.length() + thickness), (from + to) * 0.5, material, basis)


static func _timber(root: Node3D, w: float, h: float, d: float, wood: Material) -> void:
	var front := d * 0.5 + 0.04
	var back := -front
	for z in [front, back]:
		for y in [0.75, h - 0.1] + ([h * 0.5] if h > 4.5 else []):
			beam(root, Vector3(-w * 0.5, y, z), Vector3(w * 0.5, y, z), wood)
	for x in [-w * 0.5 - 0.04, w * 0.5 + 0.04]:
		for z in [front, back]:
			beam(root, Vector3(x, 0.0, z), Vector3(x, h, z), wood, 0.26)
		beam(root, Vector3(x, h - 0.1, -d * 0.5), Vector3(x, h - 0.1, d * 0.5), wood)
	var studs := maxi(2, int(w / 2.2))
	for i in range(1, studs):
		var x := -w * 0.5 + w * i / studs
		beam(root, Vector3(x, 0.75, front), Vector3(x, h - 0.1, front), wood)
	var top := h * 0.5 if h > 4.5 else h - 0.1
	beam(root, Vector3(-w * 0.5, 0.75, front), Vector3(-w * 0.5 + 1.1, top, front), wood)
	beam(root, Vector3(w * 0.5, 0.75, front), Vector3(w * 0.5 - 1.1, top, front), wood)


static func _roof(root: Node3D, w: float, h: float, d: float, roof: Material, wall: Material) -> float:
	var slope := deg_to_rad(PITCH)
	var rise := d * 0.5 * tan(slope)
	var half := d * 0.5 + OVERHANG
	var length := half / cos(slope)
	var eave_y := h - OVERHANG * tan(slope)
	for side in [1.0, -1.0]:
		var center := Vector3(0.0, (eave_y + h + rise) * 0.5 + 0.12, side * half * 0.5)
		box(root, Vector3(w + OVERHANG * 1.6, 0.24, length), center, roof, Basis(Vector3.RIGHT, slope * side))
	box(root, Vector3(w + OVERHANG * 1.8, 0.3, 0.34), Vector3(0, h + rise + 0.2, 0), Textures.surface("timber"))
	# Pignons : deux triangles de mur sous le toit.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [-w * 0.5, w * 0.5]:
		var normal := Vector3(signf(x), 0, 0)
		var a := Vector3(x, h, -d * 0.5)
		var b := Vector3(x, h, d * 0.5)
		var c := Vector3(x, h + rise, 0.0)
		for p in ([a, c, b] if x > 0 else [a, b, c]):
			tool.set_normal(normal)
			tool.add_vertex(p)
	var gables := MeshInstance3D.new()
	gables.mesh = tool.commit()
	gables.material_override = wall
	root.add_child(gables)
	return rise


static func _door(root: Node3D, x: float, d: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.3, 2.2)
	var door := MeshInstance3D.new()
	door.mesh = quad
	door.material_override = Textures.decal("door")
	door.position = Vector3(x, 1.1, d * 0.5 + 0.06)
	root.add_child(door)
	var wood := Textures.surface("timber")
	beam(root, Vector3(x - 0.72, 0.0, d * 0.5 + 0.08), Vector3(x - 0.72, 2.3, d * 0.5 + 0.08), wood, 0.18)
	beam(root, Vector3(x + 0.72, 0.0, d * 0.5 + 0.08), Vector3(x + 0.72, 2.3, d * 0.5 + 0.08), wood, 0.18)
	beam(root, Vector3(x - 0.8, 2.3, d * 0.5 + 0.08), Vector3(x + 0.8, 2.3, d * 0.5 + 0.08), wood, 0.22)
	box(root, Vector3(1.9, 0.14, 0.7), Vector3(x, 0.07, d * 0.5 + 0.35), Textures.surface("stone_wall"))


static func _windows(root: Node3D, w: float, h: float, d: float, door_x: float, level: Level) -> void:
	var glass := Textures.decal("window", "window_glow")
	level.window_material = glass
	var rows: Array[float] = [1.75]
	if h >= 5.5:
		rows.append(h - 1.7)
	var count := maxi(1, int((w - 0.6) / 2.3))
	for y in rows:
		for i in count:
			var x := -w * 0.5 + (i + 0.5) * w / count
			if y < 3.0 and absf(x - door_x) < 1.4:
				continue
			_window(root, Vector3(x, y, d * 0.5 + 0.05), 0.0, glass)
	if d >= 5.0:
		_window(root, Vector3(-w * 0.5 - 0.05, 1.75, 0.0), -90.0, glass)
		_window(root, Vector3(w * 0.5 + 0.05, 1.75, 0.0), 90.0, glass)


static func _window(root: Node3D, at: Vector3, yaw: float, glass: Material) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.95, 1.05)
	var pane := MeshInstance3D.new()
	pane.mesh = quad
	pane.material_override = glass
	pane.rotation_degrees.y = yaw
	pane.position = at
	root.add_child(pane)
	var outward := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.BACK
	box(root, Vector3(1.15, 0.12, 0.22), at + Vector3(0, -0.6, 0) + outward * 0.08, Textures.surface("timber"), Basis(Vector3.UP, deg_to_rad(yaw)))


static func _chimney(root: Node3D, at: Vector2, h: float, d: float, rise: float, smoke: bool) -> void:
	var top := h + rise * (1.0 - absf(at.y) / (d * 0.5)) + 1.0
	box(root, Vector3(0.8, top - h + 0.6, 0.8), Vector3(at.x, (top + h - 0.6) * 0.5, at.y), Textures.surface("stone_dark"))
	if not smoke:
		return
	var particles := GPUParticles3D.new()
	particles.amount = 14
	particles.lifetime = 4.5
	particles.position = Vector3(at.x, top + 0.2, at.y)
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0.25, 1, 0)
	process.spread = 12.0
	process.initial_velocity_min = 0.5
	process.initial_velocity_max = 0.8
	process.gravity = Vector3(0.18, 0.05, 0)
	process.scale_min = 0.6
	process.scale_max = 1.0
	var curve := CurveTexture.new()
	curve.curve = Curve.new()
	curve.curve.add_point(Vector2(0, 0.4))
	curve.curve.add_point(Vector2(1, 1.6))
	process.scale_curve = curve
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.set_color(0, Color(0.85, 0.85, 0.88, 0.55))
	fade.gradient.set_color(1, Color(0.85, 0.85, 0.9, 0.0))
	process.color_ramp = fade
	particles.process_material = process
	var puff := QuadMesh.new()
	puff.size = Vector2(0.6, 0.6)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_texture = Fx.soft_dot()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	puff.material = material
	particles.draw_pass_1 = puff
	particles.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 8, 6))
	root.add_child(particles)


static func _sign(root: Node3D, text: String, door_x: float, d: float) -> void:
	var x := door_x + 1.7
	var z := d * 0.5 + 0.55
	beam(root, Vector3(x - 0.75, 3.0, d * 0.5), Vector3(x - 0.75, 3.0, z + 0.1), Textures.surface("timber"), 0.12)
	box(root, Vector3(1.6, 0.55, 0.08), Vector3(x, 2.6, z), Textures.surface("planks"))
	var label := Label3D.new()
	label.text = text
	label.font = load("res://assets/fonts/Cinzel.ttf")
	label.font_size = 44
	label.pixel_size = 0.0045
	label.modulate = Color(0.98, 0.86, 0.55)
	label.outline_size = 10
	label.outline_modulate = Color(0.16, 0.1, 0.06)
	label.position = Vector3(x, 2.6, z + 0.06)
	root.add_child(label)


static func _spire(root: Node3D, w: float, h: float, d: float, rise: float) -> void:
	var stone := Textures.surface("stone_wall")
	var base_y := h + rise * 0.5
	var z := d * 0.5 - 1.3
	box(root, Vector3(1.8, 3.0, 1.8), Vector3(0, base_y + 1.5, z), stone)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.45
	cone.height = 2.8
	cone.radial_segments = 4
	var roof := MeshInstance3D.new()
	roof.mesh = cone
	roof.material_override = Textures.surface("roof_slate")
	roof.position = Vector3(0, base_y + 3.0 + 1.4, z)
	roof.rotation_degrees.y = 45.0
	root.add_child(roof)


static func _wheel(root: Node3D, w: float) -> void:
	var wheel := Spinner.new()
	wheel.axis = Vector3.RIGHT
	wheel.speed = -0.7
	wheel.position = Vector3(-w * 0.5 - 0.6, 1.0, 0.0)
	root.add_child(wheel)
	var wood := Textures.surface("planks")
	var dark := Textures.surface("timber")
	for x in [-0.22, 0.22]:
		var rim := CylinderMesh.new()
		rim.top_radius = 2.2
		rim.bottom_radius = 2.2
		rim.height = 0.12
		rim.radial_segments = 16
		var disc := MeshInstance3D.new()
		disc.mesh = rim
		disc.material_override = dark
		disc.rotation_degrees.z = 90.0
		disc.position.x = x
		wheel.add_child(disc)
	for i in 10:
		var angle := TAU * i / 10.0
		var paddle := box(wheel, Vector3(0.62, 0.1, 0.7), Vector3(0, sin(angle) * 2.05, cos(angle) * 2.05), wood, Basis(Vector3.RIGHT, -angle))
		paddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	beam(root, Vector3(-w * 0.5, 1.0, 0.0), Vector3(-w * 0.5 - 0.9, 1.0, 0.0), dark, 0.25)
