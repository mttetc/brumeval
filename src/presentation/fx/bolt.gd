## Éclair : une ligne brisée lumineuse qui tombe du ciel puis s'éteint.
class_name Bolt
extends MeshInstance3D


static func strike(parent: Node3D, at: Vector3, color: Color) -> void:
	var bolt := Bolt.new()
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	bolt.mesh = mesh
	bolt.material_override = material
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(bolt)
	bolt.global_position = at
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var point := Vector3(0.0, 7.0, 0.0)
	for i in 12:
		var width := 0.12 * (1.0 - float(i) / 14.0)
		mesh.surface_add_vertex(point + Vector3(-width, 0.0, 0.0))
		mesh.surface_add_vertex(point + Vector3(width, 0.0, 0.0))
		point = Vector3(randf_range(-0.5, 0.5), point.y - 7.0 / 11.0, randf_range(-0.2, 0.2))
	mesh.surface_end()
	var tween := bolt.create_tween()
	tween.tween_property(bolt, "transparency", 1.0, 0.22).set_delay(0.06)
	tween.tween_callback(bolt.queue_free)
