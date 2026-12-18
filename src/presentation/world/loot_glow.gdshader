shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.7, 0.36, 1.0, 1.0);
uniform float strength = 1.3;
uniform float fade = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float glow = exp(-d * d * 6.0) * (1.0 - smoothstep(0.8, 1.0, d));
	float wave = fract(TIME * 0.45);
	float ring = exp(-pow((d - wave * 0.95) * 16.0, 2.0)) * (1.0 - wave) * 0.7;
	ALBEDO = tint.rgb * strength;
	ALPHA = clamp((glow + ring) * fade, 0.0, 1.0);
}
