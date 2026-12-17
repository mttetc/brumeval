// Sol en pixel art : herbe, chemin, pavés, sous-bois, berge et lit de la rivière
// se mêlent selon une carte de couches, avec des bords dentelés au pixel près.
shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;

uniform sampler2D grass_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D meadow_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D path_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D cobble_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D forest_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D riverbed_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D splat : filter_linear, repeat_disable;
uniform vec2 splat_origin;
uniform vec2 splat_size;

varying vec3 world_pos;

float pixel_hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 texel = floor(world_pos.xz * 32.0);
	vec2 uv = (texel + 0.5) / 64.0;
	vec4 layers = texture(splat, ((texel + 0.5) / 32.0 - splat_origin) / splat_size);
	float grain = pixel_hash(texel) * 0.35 + texture(noise_tex, world_pos.xz * 0.04).r * 0.65;

	float meadow = step(0.56, texture(noise_tex, world_pos.xz * 0.012 + 0.3).g);
	vec3 color = mix(texture(grass_tex, uv).rgb, texture(meadow_tex, uv).rgb, meadow);
	color = mix(color, texture(forest_tex, uv).rgb, step(1.0 - layers.b, grain));
	color = mix(color, texture(sand_tex, uv).rgb, step(1.0 - layers.a, grain));
	color = mix(color, texture(path_tex, uv).rgb, step(1.0 - layers.r, grain * 0.8 + 0.1));
	color = mix(color, texture(cobble_tex, uv).rgb, step(1.0 - layers.g, grain * 0.6 + 0.2));
	float wet = smoothstep(-0.12, -0.32, world_pos.y);
	color = mix(color, texture(riverbed_tex, uv).rgb, step(0.5, wet + (grain - 0.5) * 0.6));
	color *= mix(1.0, 0.75, smoothstep(-0.3, -1.0, world_pos.y));

	ALBEDO = color;
	ROUGHNESS = 1.0;
}
