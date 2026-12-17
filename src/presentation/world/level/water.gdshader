// Eau moderne au grain pixel : réfraction et profondeur réelles (écran et
// tampon de profondeur), mais courants, écume et reflets posés sur la grille
// de 32 pixels par mètre et en paliers, comme le reste du décor.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec3 shallow_color : source_color = vec3(0.40, 0.76, 0.78);
uniform vec3 deep_color : source_color = vec3(0.10, 0.34, 0.52);
uniform vec3 foam_color : source_color = vec3(0.92, 0.97, 1.0);
uniform vec3 sky_color : source_color = vec3(0.70, 0.86, 0.98);
uniform float flow_speed = 0.7;
uniform float half_width = 2.5;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float scene_depth(vec2 uv, mat4 inv_projection) {
	float raw = texture(depth_tex, uv).r;
	vec4 view = inv_projection * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return -view.z / view.w;
}

void fragment() {
	// UV.x : travers du lit, en mètres ; UV.y : distance le long du courant.
	vec2 cell = floor(UV * 32.0) / 32.0;
	float t = TIME * flow_speed;
	float a = texture(noise_tex, cell * vec2(0.9, 0.22) + vec2(0.0, -t * 0.22)).r;
	float b = texture(noise_tex, cell * vec2(1.3, 0.34) + vec2(0.41, -t * 0.31)).g;
	float n = (a + b) * 0.5;

	float water_depth = scene_depth(SCREEN_UV, INV_PROJECTION_MATRIX) - (-VERTEX.z);
	float deepness = clamp(water_depth / 1.6, 0.0, 1.0);
	deepness = floor(deepness * 5.0 + 0.5) / 5.0;

	vec2 offset = (vec2(a, b) - 0.5) * 0.018 * clamp(water_depth * 2.0, 0.0, 1.0);
	if (scene_depth(SCREEN_UV + offset, INV_PROJECTION_MATRIX) < -VERTEX.z) {
		offset = vec2(0.0);
	}
	vec3 under = textureLod(screen_tex, SCREEN_UV + offset, 0.0).rgb;
	vec3 body = mix(shallow_color, deep_color, deepness);
	vec3 color = mix(body, under * shallow_color * 1.6, (1.0 - deepness) * 0.45);

	// Courants : traînées claires étirées dans le sens de l'eau.
	float streak = step(0.6, n) * (1.0 - step(0.635, n));
	color = mix(color, mix(shallow_color, sky_color, 0.5), streak * 0.7);
	// Reflet du ciel plus marqué au loin.
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	color = mix(color, sky_color, clamp(fresnel * 0.5 + 0.04, 0.0, 0.35));

	// Écume en trame le long des berges et des rochers.
	float shore = 1.0 - clamp(water_depth / (0.12 + n * 0.16), 0.0, 1.0);
	float foam = step(0.45, shore) * step(0.25, hash(floor(UV * 32.0) + floor(TIME * 4.0)));
	color = mix(color, foam_color, foam * 0.9);

	// Scintillements : des pixels isolés qui s'allument au soleil.
	vec2 sparkle_cell = floor(UV * 16.0 + vec2(0.0, -t * 2.0));
	float glint = step(0.992, hash(sparkle_cell + floor(TIME * 2.5))) * step(0.5, n);
	color += sky_color * glint * 1.4;

	ALBEDO = color;
	ALPHA = 1.0;
	ROUGHNESS = 0.06;
	SPECULAR = 0.5;
	vec3 world_normal = normalize(vec3((a - 0.5) * 0.3, 1.0, (b - 0.5) * 0.3));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
}
