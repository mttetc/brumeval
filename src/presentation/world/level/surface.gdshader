// Matériau du bâti (maisons, murs, ponts, escaliers, intérieurs), à la manière du
// matériau maître d'Acquire :
// - textures projetées depuis l'objet sur l'axe dominant de chaque face, sans UV ;
// - pixels nets sans scintillement ;
// - relief peint (carte de normales) qui accroche le soleil ;
// - mousse sur les faces tournées vers le ciel ;
// - lueur des fenêtres la nuit ;
// - et, comme dans Octopath Traveler, ce qui passe devant le héros s'efface en
//   trame dans un cercle autour de lui, pour qu'il ne soit jamais caché.
shader_type spatial;
render_mode specular_disabled, diffuse_lambert_wrap;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D glow_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float uv_scale = 0.5;
uniform bool use_uv = false;
uniform bool has_normal = false;
uniform float bump = 0.8;
uniform float glow_energy = 0.0;
uniform float top_moss = 0.0;
uniform vec3 moss_color : source_color = vec3(0.37, 0.49, 0.22);
uniform bool fade_near_player = true;
global uniform vec3 player_position;

varying vec3 local_pos;
varying vec3 local_normal;
varying vec3 world_pos;

float pixel_hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec2 crisp(vec2 uv, vec2 size) {
	vec2 p = uv * size;
	vec2 c = floor(p) + 0.5;
	vec2 w = max(fwidth(p), vec2(0.0001));
	return (c + clamp((p - c) / w, -0.5, 0.5)) / size;
}

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (fade_near_player && !IN_SHADOW_PASS) {
		vec3 head = player_position + vec3(0.0, 0.9, 0.0);
		vec3 head_view = (VIEW_MATRIX * vec4(head, 1.0)).xyz;
		// Seulement ce qui est plus près de la caméra que le héros.
		if (-VERTEX.z < -head_view.z - 0.8) {
			vec4 clip = PROJECTION_MATRIX * vec4(head_view, 1.0);
			vec2 head_uv = clip.xy / clip.w * 0.5 + 0.5;
			vec2 delta = (SCREEN_UV - head_uv) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
			float near = 1.0 - smoothstep(0.1, 0.18, length(delta));
			const float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
			ivec2 f = ivec2(FRAGCOORD.xy) / 3 % 4;
			if (near * 0.92 > (bayer[f.y * 4 + f.x] + 0.5) / 16.0) {
				discard;
			}
		}
	}

	vec2 uv = UV;
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 bitangent = vec3(0.0, 1.0, 0.0);
	vec3 an = abs(local_normal);
	if (!use_uv) {
		if (an.y >= an.x && an.y >= an.z) {
			uv = local_pos.xz * uv_scale;
			bitangent = vec3(0.0, 0.0, -1.0);
		} else if (an.x >= an.z) {
			uv = vec2(local_pos.z, -local_pos.y) * uv_scale;
			tangent = vec3(0.0, 0.0, 1.0);
		} else {
			uv = vec2(local_pos.x, -local_pos.y) * uv_scale;
		}
	}
	vec2 size = vec2(textureSize(albedo_tex, 0));
	vec2 sample_uv = crisp(uv, size);
	vec4 albedo = textureGrad(albedo_tex, sample_uv, dFdx(uv), dFdy(uv));
	vec3 color = albedo.rgb;

	vec3 n = normalize(local_normal);
	if (has_normal && !use_uv) {
		vec2 bent = textureGrad(normal_tex, sample_uv, dFdx(uv), dFdy(uv)).xy * 2.0 - 1.0;
		n = normalize(n + (tangent * bent.x + bitangent * bent.y) * bump);
	}
	vec3 world_n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	if (top_moss > 0.0) {
		float patch = texture(noise_tex, world_pos.xz * 0.35).r + (pixel_hash(floor(world_pos.xz * 64.0)) - 0.5) * 0.25;
		float up = smoothstep(0.6, 0.85, world_n.y);
		float moss = step(0.55, patch) * up * top_moss;
		vec3 tuft = moss_color * mix(0.8, 1.2, pixel_hash(floor(world_pos.xz * 64.0) + 3.1));
		color = mix(color, tuft, moss);
	}

	ALBEDO = color;
	ROUGHNESS = 1.0;
	if (glow_energy > 0.0) {
		EMISSION = texture(glow_tex, sample_uv).rgb * glow_energy;
	}
}
