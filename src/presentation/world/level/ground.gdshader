// Sol en pixel art. Sur le dessus : herbe, chemin, pavés, sous-bois et berge se
// mêlent selon une carte de couches, avec des bords dentelés au pixel près.
// Sur les parois raides (falaises, terrasses) : roche, ou mur de pierre là où le
// plan en a posé un, projetés depuis le monde comme chez Acquire (UV monde, 2 m
// par motif). L'herbe déborde en franges irrégulières sur le haut des parois.
shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;

uniform sampler2D grass_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D meadow_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D path_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D cobble_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D forest_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D riverbed_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D cliff_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D wall_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D walls : filter_linear, repeat_disable;
uniform vec2 splat_origin;
uniform vec2 splat_size;
uniform vec2 ground_origin;
uniform vec2 ground_size = vec2(1.0);

varying vec3 world_pos;
varying vec3 world_normal;
varying float steep;
varying float below;

float pixel_hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	steep = COLOR.r * 4.0;
	// Profondeur sous l'eau voisine : négative au sec, positive sous la surface.
	below = COLOR.g * 2.0 - 0.5;
}

vec3 top_color(vec2 texel, float grain) {
	vec2 uv = (texel + 0.5) / 64.0;
	vec4 layers = texture(splat, ((texel + 0.5) / 32.0 - splat_origin) / splat_size);
	float meadow = step(0.56, texture(noise_tex, world_pos.xz * 0.012 + 0.3).g);
	vec3 color = mix(texture(grass_tex, uv).rgb, texture(meadow_tex, uv).rgb, meadow);
	color = mix(color, texture(forest_tex, uv).rgb, step(1.0 - layers.b, grain));
	color = mix(color, texture(sand_tex, uv).rgb, step(1.0 - layers.a, grain));
	color = mix(color, texture(path_tex, uv).rgb, step(1.0 - layers.r, grain * 0.8 + 0.1));
	color = mix(color, texture(cobble_tex, uv).rgb, step(1.0 - layers.g, grain * 0.6 + 0.2));
	return color;
}

void fragment() {
	vec2 texel = floor(world_pos.xz * 32.0);
	float grain = pixel_hash(texel) * 0.35 + texture(noise_tex, world_pos.xz * 0.04).r * 0.65;
	vec3 color = top_color(texel, grain);

	// Paroi : projection sur l'axe horizontal dominant de la normale.
	vec3 n = normalize(world_normal);
	vec2 side = abs(n.x) > abs(n.z) ? vec2(world_pos.z, -world_pos.y) : vec2(world_pos.x, -world_pos.y);
	vec2 side_texel = floor(side * 32.0);
	vec2 side_uv = (side_texel + 0.5) / 64.0;
	float wall_mask = texture(walls, (world_pos.xz - ground_origin) / ground_size).r;
	vec3 rock = mix(texture(cliff_tex, side_uv).rgb, texture(wall_tex, side_uv).rgb, step(0.5, wall_mask));
	// Pied de paroi plus sombre, comme une occlusion.
	float side_grain = pixel_hash(side_texel);
	float lip = (side_grain - 0.5) * 0.18 + (texture(noise_tex, side * 0.25).r - 0.5) * 0.25;
	float cliff = step(1.25 + lip * mix(2.5, 0.8, step(0.5, wall_mask)), steep);
	color = mix(color, rock, cliff);

	float wet = smoothstep(-0.18, 0.02, below);
	color = mix(color, texture(riverbed_tex, (texel + 0.5) / 64.0).rgb, step(0.5, wet + (grain - 0.5) * 0.6) * (1.0 - cliff));
	color *= mix(1.0, 0.72, smoothstep(0.0, 0.8, below));

	ALBEDO = color;
	ROUGHNESS = 1.0;
}
