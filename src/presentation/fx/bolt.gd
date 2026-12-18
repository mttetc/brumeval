## Éclair : ligne brisée qui tombe du ciel, ou arc qui saute d'un ennemi à l'autre.
## Deux rubans tournés vers la caméra : un halo large et doux, un cœur fin presque
## blanc. Quelques branches partent du tronc. L'éclair scintille avant de s'éteindre.
class_name Bolt
extends MeshInstance3D

const CORE_WIDTH := 0.035
const GLOW_WIDTH := 0.22


static func strike(parent: Node3D, at: Vector3, color: Color) -> void:
	var top := at + Vector3(randf_range(-0.8, 0.8), 7.5, randf_range(-0.4, 0.4))
	_spawn(parent, top, at, color, 18, 0.55, 3)


## Arc électrique entre deux points (la foudre qui rebondit d'un ennemi à l'autre).
static func arc(parent: Node3D, from: Vector3, to: Vector3, color: Color) -> void:
	_spawn(parent, from, to, color, maxi(8, int(from.distance_to(to) * 3.0)), 0.3, 1)


static func _spawn(parent: Node3D, from: Vector3, to: Vector3, color: Color, segments: int, jag: float, branches: int) -> void:
	var bolt := Bolt.new()
	var mesh := ImmediateMesh.new()
	bolt.mesh = mesh
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(bolt)
	bolt.global_position = Vector3.ZERO
	var camera := parent.get_viewport().get_camera_3d()
	var eye := camera.global_position if camera != null else from + Vector3(0, 10, 10)
	var trunk := _path(from, to, segments, jag)
	var paths: Array = [trunk]
	for i in branches:
		var start := trunk[randi_range(segments / 4, segments * 3 / 4)] as Vector3
		var away := (to - from).normalized().slerp(Vector3(randf_range(-1, 1), randf_range(-0.6, 0.2), randf_range(-1, 1)).normalized(), 0.6)
		paths.append(_path(start, start + away * randf_range(0.8, 1.6), 5, jag * 0.5))
	var glow := _material(Color(color.clamp(), 0.45))
	var core := _material(color.lerp(Color(2.0, 2.0, 2.0), 0.6))
	for i in paths.size():
		var scale := 1.0 if i == 0 else 0.55
		_ribbon(mesh, paths[i], GLOW_WIDTH * scale, eye, glow)
		_ribbon(mesh, paths[i], CORE_WIDTH * scale, eye, core)
	# Scintillement : allumé, presque éteint, rallumé, puis s'efface.
	var tween := bolt.create_tween()
	tween.tween_interval(0.05)
	tween.tween_property(bolt, "transparency", 0.75, 0.0)
	tween.tween_interval(0.03)
	tween.tween_property(bolt, "transparency", 0.0, 0.0)
	tween.tween_interval(0.04)
	tween.tween_property(bolt, "transparency", 1.0, 0.16)
	tween.tween_callback(bolt.queue_free)


static func _path(from: Vector3, to: Vector3, segments: int, jag: float) -> Array[Vector3]:
	var span := to - from
	var side := span.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	var lift := span.cross(side).normalized()
	var points: Array[Vector3] = []
	for i in segments + 1:
		var t := float(i) / segments
		var calm := 0.0 if i == 0 or i == segments else 1.0
		points.append(from + span * t + (side * randf_range(-jag, jag) + lift * randf_range(-jag, jag) * 0.5) * calm)
	return points


## Ruban tourné vers l'œil : sa largeur suit la perpendiculaire au segment et au regard,
## il garde donc la même épaisseur sous tous les angles. Il s'affine vers la pointe.
static func _ribbon(mesh: ImmediateMesh, points: Array, width: float, eye: Vector3, material: Material) -> void:
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, material)
	for i in points.size():
		var p: Vector3 = points[i]
		var forward: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := forward.cross((eye - p).normalized()).normalized()
		var w := width * lerpf(1.0, 0.35, float(i) / (points.size() - 1))
		mesh.surface_add_vertex(p - side * w)
		mesh.surface_add_vertex(p + side * w)
	mesh.surface_end()


static func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_fog = true
	return material
