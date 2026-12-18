## Image rémanente de l'esquive : une copie teintée du sprite qui s'efface.
class_name Afterimage
extends MeshInstance3D


static func spawn(actor: Actor, color: Color = Color(0.55, 0.8, 1.0), life: float = 0.22) -> void:
	var source := actor.sprite.get_child(0) as MeshInstance3D
	var ghost := Afterimage.new()
	ghost.mesh = source.mesh
	var material := (source.material_override as ShaderMaterial).duplicate() as ShaderMaterial
	material.set_shader_parameter("flash", 0.75)
	material.set_shader_parameter("flash_color", color)
	ghost.material_override = material
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.get_parent().add_child(ghost)
	ghost.global_transform = source.global_transform
	var tween := ghost.create_tween()
	tween.tween_method(func(v: float) -> void: material.set_shader_parameter("dissolve", v), 0.3, 1.0, life)
	tween.tween_callback(ghost.queue_free)
