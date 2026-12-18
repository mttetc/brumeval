// Feuillage invisible au-dessus de la scène : il n'est jamais dessiné, il ne fait
// que porter ombre. Le soleil passe par ses trous et tachette le sol, les héros
// et les toits ; la brume volumétrique en tire des rayons. Le motif est fixé au
// monde (il ne suit pas la caméra) et ondule doucement comme des branches au vent.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float coverage = 0.5;
uniform float leaf_scale = 0.09;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 sway = vec2(sin(TIME * 0.31 + world_pos.z * 0.05), cos(TIME * 0.27 + world_pos.x * 0.05)) * 0.006;
	vec2 p = world_pos.xz * leaf_scale + sway;
	float leaves = texture(noise_tex, p).r * 0.6 + texture(noise_tex, p * 2.9 + 0.31).g * 0.4;
	float clouds = texture(noise_tex, world_pos.xz * 0.006 + TIME * vec2(0.0009, 0.0004)).b;
	float shade = mix(clouds, leaves, smoothstep(0.25, 0.4, coverage));
	if (shade < 1.0 - coverage) {
		discard;
	}
	ALBEDO = vec3(0.0);
}
