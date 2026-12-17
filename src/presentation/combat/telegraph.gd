## Signal au sol d'une attaque ennemie : la zone se remplit pendant l'anticipation.
class_name Telegraph
extends MeshInstance3D

const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float progress = 0.0;
uniform vec4 color : source_color = vec4(1.0, 0.2, 0.12, 1.0);
void fragment() {
	float r = UV.y;
	float fill = step(r, progress) * 0.28;
	float edge = smoothstep(0.9, 0.97, r) * 0.9 + smoothstep(0.0, 0.05, UV.x) * (1.0 - smoothstep(0.05, 0.1, UV.x)) * 0.0;
	float front = smoothstep(progress - 0.04, progress, r) * (1.0 - step(progress, r)) * 0.8;
	float a = floor((fill + edge + front) * 5.0 + 0.5) / 5.0;
	ALBEDO = color.rgb * 1.6 * a;
}
"""

static var _shader: Shader

var _material := ShaderMaterial.new()
var _duration: float
var _age: float = 0.0


static func spawn(actor: Actor, spec: AttackSpec, aim: Vector3, duration: float) -> Telegraph:
	var p := spec.presentation
	if p.has("projectile"):
		return null
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	var telegraph := Telegraph.new()
	telegraph._duration = maxf(duration, 0.05)
	telegraph._material.shader = _shader
	telegraph.material_override = telegraph._material
	telegraph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var center := Vector3.ZERO
	if p.has("aoe"):
		telegraph.mesh = _sector(float(p["aoe"]), 360.0)
		center = aim * float(p.get("at_distance", 0.0))
	else:
		var reach := float(p.get("reach", 1.5)) + float(p.get("lunge", 0.0)) * 0.22
		telegraph.mesh = _sector(reach + actor.radius, float(p.get("arc", 90.0)))
		telegraph.rotation.y = atan2(aim.x, aim.z)
	actor.add_child(telegraph)
	telegraph.position = center + Vector3.UP * 0.05
	return telegraph


static func _sector(radius: float, arc: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 40
	for i in segments:
		var a0 := deg_to_rad(-arc * 0.5 + arc * float(i) / segments)
		var a1 := deg_to_rad(-arc * 0.5 + arc * float(i + 1) / segments)
		var u0 := float(i) / segments
		var u1 := float(i + 1) / segments
		tool.set_uv(Vector2(u0, 0.0))
		tool.add_vertex(Vector3.ZERO)
		tool.set_uv(Vector2(u0, 1.0))
		tool.add_vertex(Vector3(sin(a0), 0.0, cos(a0)) * radius)
		tool.set_uv(Vector2(u1, 1.0))
		tool.add_vertex(Vector3(sin(a1), 0.0, cos(a1)) * radius)
	return tool.commit()


func _process(delta: float) -> void:
	_age += delta
	_material.set_shader_parameter("progress", clampf(_age / _duration, 0.0, 1.0))
