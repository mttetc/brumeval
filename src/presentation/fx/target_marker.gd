## Repère de la cible du héros : un anneau doré sous ses pieds, avec quatre chevrons qui
## tournent lentement. Suit la cible ; disparaît quand il n'y en a plus.
class_name TargetMarker
extends MeshInstance3D

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.82, 0.38, 1.0);
uniform float spin = 0.0;
uniform float pulse = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) + spin;
	float ring = smoothstep(0.86, 0.9, r) * (1.0 - smoothstep(0.94, 0.98, r)) * 0.55;
	// Quatre chevrons pointés vers le centre.
	float sector = abs(fract(a / (3.14159265 * 0.5)) - 0.5) * 2.0;
	float chevron = (1.0 - smoothstep(0.1, 0.16, abs(r - 0.78 - sector * 0.12))) * step(sector, 0.55) * step(0.62, r) * step(r, 1.0);
	float alpha = (ring + chevron) * (0.75 + pulse * 0.25);
	ALBEDO = color.rgb * 1.6 * alpha;
}
"""

static var _shader: Shader

var target: Actor
var _material := ShaderMaterial.new()
var _clock: float = 0.0


func _ready() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_material.shader = _shader
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0
	mesh = plane
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or target.dead:
		visible = false
		return
	visible = true
	_clock += delta
	global_position = target.global_position + Vector3.UP * 0.06
	scale = Vector3.ONE * (target.radius + 0.45)
	_material.set_shader_parameter("spin", _clock * 0.8)
	_material.set_shader_parameter("pulse", 0.5 + 0.5 * sin(_clock * 5.0))
