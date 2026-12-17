## Braises et cendres qui montent devant les menus.
class_name Embers
extends CPUParticles2D


func _ready() -> void:
	amount = 70
	lifetime = 9.0
	preprocess = 9.0
	emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	emission_rect_extents = Vector2(1100, 20)
	position = Vector2(960, 1120)
	direction = Vector2(0.15, -1)
	spread = 18.0
	gravity = Vector2(6, -12)
	initial_velocity_min = 40.0
	initial_velocity_max = 110.0
	scale_amount_min = 2.0
	scale_amount_max = 5.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.75, 0.35, 0.0))
	ramp.add_point(0.15, Color(1.0, 0.62, 0.28, 0.95))
	ramp.add_point(0.7, Color(0.9, 0.4, 0.2, 0.6))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.5, 0.45, 0.45, 0.0))
	color_ramp = ramp
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
