// Cascade : des filets d'eau qui tombent, posés en colonnes de pixels.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley;

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec3 water_color : source_color = vec3(0.45, 0.70, 0.78);
uniform vec3 foam_color : source_color = vec3(0.92, 0.97, 1.0);
uniform vec2 size_m = vec2(6.0, 6.0);

void fragment() {
	vec2 cell = floor(UV * size_m * 32.0) / 32.0;
	float column = texture(noise_tex, vec2(cell.x * 0.37, 0.5)).r;
	float flow = texture(noise_tex, vec2(cell.x * 0.21, cell.y * 0.06 - TIME * (0.55 + column * 0.4))).g;
	vec3 color = mix(water_color * 0.75, water_color, step(0.45, column));
	color = mix(color, foam_color, step(0.62, flow) * 0.9);
	float bottom = smoothstep(0.78, 1.0, UV.y);
	color = mix(color, foam_color, step(0.5, bottom + (flow - 0.5) * 0.6));
	ALBEDO = color;
	EMISSION = color * 0.15;
	ALPHA = 0.92;
	ROUGHNESS = 0.2;
}
