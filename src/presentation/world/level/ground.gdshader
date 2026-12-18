// Sol peint au pixel, à 64 pixels par mètre (textures de 256 pixels pour 4 m).
//
// Sur le dessus : herbe, prairie, chemin, pavés, sous-bois, sable et lit de la
// rivière se mêlent selon une carte de couches ; les bords sont tramés au pixel.
// Sur les parois raides : roche litée, ou mur de pierre là où le plan l'a posé,
// projetés depuis le monde comme chez Acquire. L'herbe déborde en franges sur
// le haut des parois.
//
// Comme dans le HD-2D, les grandes variations ne sont pas dans les textures :
// le moteur ajoute des nappes de teinte à l'échelle du monde, une ombre de cavité
// au pied des parois, et le relief peint (cartes de normales) accroche le soleil.
// Les pixels restent nets mais sans scintiller : chaque texel est échantillonné
// avec un bord lissé sur la largeur d'un pixel d'écran.
shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D meadow_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cobble_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D riverbed_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wall_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D meadow_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cobble_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D riverbed_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D wall_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D walls : filter_linear, repeat_disable;
uniform vec2 splat_origin;
uniform vec2 splat_size;
uniform vec2 ground_origin;
uniform vec2 ground_size = vec2(1.0);
uniform float tile_m = 4.0;
uniform float bump = 0.9;

varying vec3 world_pos;
varying vec3 world_normal;
varying float steep;
varying float below;
varying float cavity;

float pixel_hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Coordonnées d'un texel net, au bord lissé sur un pixel d'écran.
vec2 crisp(vec2 uv, vec2 size) {
	vec2 p = uv * size;
	vec2 c = floor(p) + 0.5;
	vec2 w = max(fwidth(p), vec2(0.0001));
	return (c + clamp((p - c) / w, -0.5, 0.5)) / size;
}

vec3 albedo(sampler2D tex, vec2 uv) {
	return textureGrad(tex, crisp(uv, vec2(textureSize(tex, 0))), dFdx(uv), dFdy(uv)).rgb;
}

// Normale de la texture, en espace tangent (convention OpenGL : +y vers le haut de l'image).
vec3 relief(sampler2D tex, vec2 uv) {
	return textureGrad(tex, crisp(uv, vec2(textureSize(tex, 0))), dFdx(uv), dFdy(uv)).xyz * 2.0 - 1.0;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	steep = COLOR.r * 4.0;
	// Profondeur sous l'eau voisine : négative au sec, positive sous la surface.
	below = COLOR.g * 2.0 - 0.5;
	cavity = COLOR.b;
}

void fragment() {
	vec2 uv = world_pos.xz / tile_m;
	vec2 texel = floor(world_pos.xz * 64.0);
	float grain = pixel_hash(texel) * 0.3 + texture(noise_tex, world_pos.xz * 0.05).r * 0.7;
	vec4 layers = texture(splat, ((texel + 0.5) / 64.0 - splat_origin) / splat_size);

	// Dessus : couches successives, chaque passage tramé au pixel.
	float meadow = step(0.5, smoothstep(0.42, 0.62, texture(noise_tex, world_pos.xz * 0.012 + 0.3).g) + (grain - 0.5) * 0.5);
	vec3 color = mix(albedo(grass_tex, uv), albedo(meadow_tex, uv), meadow);
	vec3 n_top = mix(relief(grass_n, uv), relief(meadow_n, uv), meadow);
	float w = step(1.0 - layers.b, grain);
	color = mix(color, albedo(forest_tex, uv), w);
	n_top = mix(n_top, relief(forest_n, uv), w);
	w = step(1.0 - layers.a, grain);
	color = mix(color, albedo(sand_tex, uv), w);
	n_top = mix(n_top, relief(sand_n, uv), w);
	w = step(1.0 - layers.r, grain * 0.8 + 0.1);
	color = mix(color, albedo(path_tex, uv), w);
	n_top = mix(n_top, relief(path_n, uv), w);
	w = step(1.0 - layers.g, grain * 0.6 + 0.2);
	color = mix(color, albedo(cobble_tex, uv), w);
	n_top = mix(n_top, relief(cobble_n, uv), w);
	float wet = step(0.5, smoothstep(-0.18, 0.02, below) + (grain - 0.5) * 0.6);
	color = mix(color, albedo(riverbed_tex, uv), wet);
	n_top = mix(n_top, relief(riverbed_n, uv), wet);

	// Nappes de teinte à l'échelle du monde : jamais deux mètres identiques.
	float broad = texture(noise_tex, world_pos.xz * 0.017).r;
	float warm = texture(noise_tex, world_pos.xz * 0.043 + vec2(0.37, 0.71)).b;
	color *= mix(0.84, 1.1, broad);
	color = mix(color, color * vec3(1.1, 1.05, 0.84), smoothstep(0.45, 0.8, warm) * 0.6);

	// Paroi : projection sur l'axe horizontal dominant de la normale.
	vec3 n = normalize(world_normal);
	bool along_x = abs(n.x) > abs(n.z);
	vec2 side = (along_x ? vec2(world_pos.z, -world_pos.y) : vec2(world_pos.x, -world_pos.y)) / tile_m;
	float wall_mask = step(0.5, texture(walls, (world_pos.xz - ground_origin) / ground_size).r);
	vec3 rock = mix(albedo(cliff_tex, side), albedo(wall_tex, side), wall_mask);
	vec3 n_side = mix(relief(cliff_n, side), relief(wall_n, side), wall_mask);
	vec2 side_texel = floor(side * 256.0);
	float lip = (pixel_hash(side_texel) - 0.5) * 0.18 + (texture(noise_tex, side).r - 0.5) * 0.25;
	float cliff = step(1.25 + lip * mix(2.5, 0.8, wall_mask), steep);
	color = mix(color, rock * mix(1.0, 0.92, broad), cliff);

	// Normale finale : la normale du relief, inclinée par celle de la texture.
	vec3 tangent = along_x ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 bent_top = n + vec3(n_top.x, 0.0, -n_top.y) * bump;
	vec3 bent_side = n + (tangent * n_side.x + vec3(0.0, 1.0, 0.0) * n_side.y) * bump;
	vec3 bent = normalize(mix(bent_top, bent_side, cliff));
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);

	// Ombre de cavité au pied des parois, fond de rivière assombri.
	color *= 1.0 - cavity * 0.45;
	color *= mix(1.0, 0.72, smoothstep(0.0, 0.8, below));

	ALBEDO = color;
	ROUGHNESS = 1.0;
}
