// Feuillage des arbres en volume : des cartes tournées vers la caméra, chacune
// portant une touffe peinte au pixel (atlas de foliagegen.py).
// - La normale de chaque carte part du cœur de la couronne : le volume entier
//   s'éclaire comme une boule de feuillage (dessus et côté soleil clairs,
//   dessous sombre), tandis que la touffe garde son propre modelé.
// - Le cœur de la couronne est assombri (occlusion portée par la couleur des sommets).
// - Le vent fait onduler les touffes, davantage en haut.
// - Les ombres portées gardent la découpe des feuilles (taches de lumière).
// - Un arbre devant le héros s'efface en trame autour de lui.
shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;

uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform float sway = 1.0;
uniform float translucency = 0.35;
uniform bool fade_near_player = true;
global uniform vec3 player_position;

varying float occlusion;
varying float bend;
varying float tint;
varying vec3 tree_origin;

vec2 crisp(vec2 uv, vec2 size) {
	vec2 p = uv * size;
	vec2 c = floor(p) + 0.5;
	vec2 w = max(fwidth(p), vec2(0.0001));
	return (c + clamp((p - c) / w, -0.5, 0.5)) / size;
}

void vertex() {
	tree_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	occlusion = COLOR.r;
	bend = COLOR.g;
	tint = COLOR.b;
	float phase = tree_origin.x * 0.7 + tree_origin.z * 0.5;
	float gust = sin(TIME * 0.6 + phase * 0.3) * 0.5 + 0.5;
	vec3 wind = vec3(
		sin(TIME * 1.1 + phase) * 0.05 + sin(TIME * 2.9 + phase * 1.7 + VERTEX.y * 1.3) * 0.022,
		sin(TIME * 2.3 + phase + VERTEX.x) * 0.01,
		cos(TIME * 0.9 + phase) * 0.025);
	VERTEX += wind * sway * bend * bend * (0.6 + gust * 0.6);
}

void fragment() {
	vec2 size = vec2(textureSize(atlas, 0));
	vec4 color = textureGrad(atlas, crisp(UV, size), dFdx(UV), dFdy(UV));
	float alpha = color.a;
	if (fade_near_player && !IN_SHADOW_PASS && tree_origin.z > player_position.z + 0.4 && alpha > 0.5) {
		vec3 head = player_position + vec3(0.0, 0.9, 0.0);
		vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(head, 1.0);
		vec2 head_uv = clip.xy / clip.w * 0.5 + 0.5;
		vec2 delta = (SCREEN_UV - head_uv) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
		float near = 1.0 - smoothstep(0.08, 0.15, length(delta));
		const float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		ivec2 f = ivec2(FRAGCOORD.xy) / 3 % 4;
		if (near * 0.9 > (bayer[f.y * 4 + f.x] + 0.5) / 16.0) {
			alpha = 0.0;
		}
	}
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 albedo = color.rgb * mix(1.08, 0.55, occlusion) * (0.9 + tint * 0.2);
	ALBEDO = albedo;
	BACKLIGHT = albedo * translucency;
	ROUGHNESS = 1.0;
}
