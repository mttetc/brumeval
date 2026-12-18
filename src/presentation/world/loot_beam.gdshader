shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.7, 0.36, 1.0, 1.0);
uniform float strength = 1.8;
uniform float rise = 1.0;
uniform float fade = 1.0;
uniform float speed = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float sx = UV.x * 2.0 - 1.0;
	float x = abs(sx);
	float h = 1.0 - UV.y;
	float t = TIME * speed;
	float cx = abs(sx - 0.035 * sin(h * 23.0 - t * 7.0));
	float core = exp(-cx * cx * 110.0);
	float body = exp(-cx * cx * 18.0) * 0.34;
	float haze = exp(-x * x * 4.5) * 0.07;
	float strand_a = exp(-pow(sx - 0.36 * sin(h * 26.0 - t * 9.0), 2.0) * 620.0);
	float strand_b = exp(-pow(sx - 0.3 * sin(h * 19.0 - t * 6.5 + 2.1), 2.0) * 620.0);
	float pulses = pow(fract(h * 2.4 - t * 1.5), 12.0) + 0.6 * pow(fract(h * 5.1 - t * 2.6 + 0.37), 16.0);
	float flicker = 0.88 + 0.12 * sin(t * 31.0) * sin(t * 17.0 + 1.3);
	float base = exp(-h * 70.0) * exp(-x * x * 9.0) * 0.9;
	float height = smoothstep(0.0, 0.015, h) * pow(1.0 - h, 1.05);
	float grown = 1.0 - smoothstep(rise - 0.08, rise, h);
	float energy = core * (1.0 + pulses * 1.2) + body * (0.75 + pulses) + haze + (strand_a * 0.5 + strand_b * 0.4) * (0.5 + pulses * 1.5);
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(core * (0.65 + pulses * 0.35), 0.0, 1.0)) * strength;
	ALPHA = clamp((energy * flicker * height + base) * grown * fade, 0.0, 1.0);
}
