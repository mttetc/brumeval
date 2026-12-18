## Signal au sol d'une attaque ennemie : la zone se remplit pendant l'anticipation.
class_name Telegraph
extends MeshInstance3D

const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float progress = 0.0;
uniform float radius = 1.0;
uniform float arc = 360.0;
uniform float flash = 0.0;
uniform vec4 color : source_color = vec4(1.0, 0.2, 0.08, 1.0);
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	// Grille de 32 pixels par mètre, comme le reste du décor.
	vec2 p = (floor(local.xz * 32.0) + 0.5) / 32.0;
	float d = length(p);
	float r = d / radius;
	if (r > 1.0) {
		discard;
	}
	// Distance au bord, en mètres : l'arc de cercle, et les deux côtés d'un cône.
	float to_edge = (1.0 - r) * radius;
	if (arc < 359.0) {
		float off_side = radians(arc * 0.5 - abs(degrees(atan(p.x, p.y))));
		if (off_side < 0.0) {
			discard;
		}
		to_edge = min(to_edge, sin(min(off_side, 1.5)) * d);
	}
	float pixel = 1.0 / 32.0;
	float rim = step(to_edge, pixel * 2.0);
	// Lueur qui part du bord et s'éteint vers l'intérieur, en paliers.
	float glow = floor((1.0 - smoothstep(0.0, 0.6, to_edge)) * 4.0) / 4.0;
	// Ondes qui courent vers l'extérieur, pas encore remplies.
	float ripple = step(0.86, fract(d * 1.6 - TIME * 1.4));
	// Front vif qui avance du centre au bord en laissant une courte traînée : l'intérieur
	// reste à peine teinté (pas d'aplat), la zone se lit par son bord et son front.
	float filled = step(r, progress);
	float behind = progress * radius - d;
	float front = filled * step(behind, pixel * 3.0);
	float trail = filled * floor((1.0 - smoothstep(0.0, 0.9, behind)) * 4.0) / 4.0;
	float alpha = max(rim * 0.95, 0.07 + filled * 0.06 + trail * 0.34 + glow * 0.3 + (1.0 - filled) * ripple * 0.16);
	alpha = max(alpha, front * 0.9);
	alpha = min(alpha + flash * 0.25, 1.0);
	vec3 hot = mix(color.rgb, vec3(1.0, 0.62, 0.32), 0.45) * 1.8;
	vec3 tint = color.rgb * (1.0 + glow * 0.4 + trail * 0.3);
	ALBEDO = mix(tint, hot, max(max(rim, front), flash));
	ALPHA = alpha;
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
	var radius: float
	var arc := 360.0
	if p.has("aoe"):
		radius = float(p["aoe"])
		center = aim * float(p.get("at_distance", 0.0))
	else:
		radius = float(p.get("reach", 1.5)) + float(p.get("lunge", 0.0)) * 0.22 + actor.radius
		arc = float(p.get("arc", 90.0))
		telegraph.rotation.y = atan2(aim.x, aim.z)
	telegraph.mesh = _sector(radius, arc)
	telegraph._material.set_shader_parameter("radius", radius)
	telegraph._material.set_shader_parameter("arc", arc)
	actor.add_child(telegraph)
	telegraph.position = center + Vector3.UP * 0.07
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
	var t := clampf(_age / _duration, 0.0, 1.0)
	# Le front ralentit en approchant du bord, et la zone s'allume juste avant le coup.
	_material.set_shader_parameter("progress", 1.0 - pow(1.0 - t, 1.6))
	_material.set_shader_parameter("flash", smoothstep(0.88, 1.0, t))
