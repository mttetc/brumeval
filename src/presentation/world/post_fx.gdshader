// Finition de l'image : vignette douce et léger étalonnage chaud/froid,
// comme une vieille illustration éclairée à la bougie.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float vignette = 0.45;
uniform vec3 shadow_tint : source_color = vec3(0.84, 0.93, 1.08);
uniform vec3 light_tint : source_color = vec3(1.08, 1.03, 0.9);

void fragment() {
	vec3 color = texture(screen, SCREEN_UV).rgb;
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	color *= mix(shadow_tint, light_tint, smoothstep(0.15, 0.7, luma));
	vec2 centered = (SCREEN_UV - 0.5) * vec2(1.0, 0.85);
	float v = smoothstep(0.26, 0.86, length(centered));
	color *= 1.0 - v * vignette;
	COLOR = vec4(color, 1.0);
}
