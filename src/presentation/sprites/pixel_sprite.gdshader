// Sprite indexé : la planche stocke (matériau * 16 + ton) dans le rouge et la profondeur
// dans le vert ; la palette (16 tons x 16 matériaux) donne la couleur. Changer de palette
// recolore le personnage sans toucher à la planche.
// Couches : l'arme équipée a sa propre planche (mêmes gestes) et sa palette. À chaque
// pixel, la couche la plus proche de la caméra l'emporte : la masse passe derrière la
// tête quand elle est armée, devant le corps quand elle frappe.
shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;

uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
// Image courante dans la planche, en pixels : x, y, largeur, hauteur.
uniform vec4 frame_rect = vec4(0.0, 0.0, 64.0, 72.0);
uniform sampler2D weapon_sheet : filter_nearest, repeat_disable;
uniform sampler2D weapon_palette : source_color, filter_nearest, repeat_disable;
uniform vec4 weapon_rect = vec4(0.0, 0.0, 64.0, 72.0);
uniform bool has_weapon = false;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float emission_strength = 0.0;
// Redresse la normale vers le ciel : le sprite s'éclaire comme le sol qui l'entoure.
uniform float normal_up_bias : hint_range(0.0, 1.0) = 0.55;
// Lumière minimale, pour que les sprites restent lisibles dans l'ombre.
uniform float self_light = 0.12;
// Le sprite fait face à la caméra, donc penche en arrière : sa tête entrerait dans un mur
// ou une falaise juste derrière lui. On le dessine à la profondeur qu'aurait un sprite
// debout sur ses pieds (rapprochement vers la caméra proportionnel à la hauteur), sans
// rien changer à sa place à l'écran ni à son éclairage.
uniform float depth_pull = 0.65;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * view;
	if (IN_SHADOW_PASS) {
		POSITION = clip;
	} else {
		vec3 toward_camera = normalize(-view.xyz);
		vec4 pulled = PROJECTION_MATRIX * vec4(view.xyz + toward_camera * max(VERTEX.y, 0.0) * depth_pull, 1.0);
		POSITION = vec4(clip.xy * (pulled.w / clip.w), pulled.z, pulled.w);
	}
}

void fragment() {
	ivec2 origin = ivec2(frame_rect.xy);
	ivec2 size = ivec2(frame_rect.zw);
	ivec2 px = origin + clamp(ivec2(floor(UV * frame_rect.zw)), ivec2(0), size - 1);
	vec4 texel = texelFetch(sheet, px, 0);
	int index = int(round(texel.r * 255.0));
	vec3 color = texelFetch(palette, ivec2(index % 16, index / 16), 0).rgb;
	if (has_weapon) {
		ivec2 wpx = ivec2(weapon_rect.xy) + clamp(ivec2(floor(UV * weapon_rect.zw)), ivec2(0), ivec2(weapon_rect.zw) - 1);
		vec4 held = texelFetch(weapon_sheet, wpx, 0);
		if (held.a > 0.5 && (texel.a < 0.5 || held.g <= texel.g)) {
			int windex = int(round(held.r * 255.0));
			color = texelFetch(weapon_palette, ivec2(windex % 16, windex / 16), 0).rgb;
			texel = held;
		}
	}

	float noise = fract(sin(dot(vec2(px), vec2(12.9898, 78.233))) * 43758.5453);
	ALPHA = texel.a * step(dissolve, noise);
	ALPHA_SCISSOR_THRESHOLD = 0.5;

	vec3 up_view = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, up_view, normal_up_bias));
	ALBEDO = mix(color, flash_color.rgb, flash);
	ROUGHNESS = 1.0;
	EMISSION = color * (emission_strength + self_light) + flash_color.rgb * flash * 0.8;
}
