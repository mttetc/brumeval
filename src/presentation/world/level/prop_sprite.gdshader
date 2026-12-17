// Objets du décor dessinés en pixel art (arbres, rochers, meubles), en grand
// nombre via MultiMesh. Les feuillages ondulent ; ce qui se trouve devant le
// héros s'efface en trame pour ne jamais le cacher.
shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;

uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
uniform vec2 tex_size = vec2(64.0, 64.0);
uniform float sway = 0.0;
uniform float normal_up_bias : hint_range(0.0, 1.0) = 0.6;
uniform float self_light = 0.08;
uniform bool fade_near_player = true;
global uniform vec3 player_position;

varying vec3 origin;
varying float flip;

void vertex() {
	origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	flip = INSTANCE_CUSTOM.x;
	float top = 1.0 - UV.y;
	float phase = origin.x * 0.7 + origin.z * 0.5;
	VERTEX.x += sway * top * top * (sin(TIME * 1.3 + phase) * 0.05 + sin(TIME * 2.9 + phase * 1.7) * 0.02);
}

void fragment() {
	vec2 uv = UV;
	if (flip > 0.5) {
		uv.x = 1.0 - uv.x;
	}
	ivec2 px = clamp(ivec2(floor(uv * tex_size)), ivec2(0), ivec2(tex_size) - 1);
	vec4 color = texelFetch(tex, px, 0);
	float alpha = color.a;
	if (fade_near_player && origin.z > player_position.z + 0.3 && alpha > 0.5) {
		vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(player_position + vec3(0.0, 0.8, 0.0), 1.0);
		vec2 player_uv = clip.xy / clip.w * 0.5 + 0.5;
		vec2 delta = (SCREEN_UV - player_uv) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
		float near = 1.0 - smoothstep(0.07, 0.13, length(delta));
		const float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		ivec2 f = ivec2(FRAGCOORD.xy) / 3 % 4;
		if (near * 0.85 > (bayer[f.y * 4 + f.x] + 0.5) / 16.0) {
			alpha = 0.0;
		}
	}
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 up_view = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, up_view, normal_up_bias));
	ALBEDO = color.rgb;
	ROUGHNESS = 1.0;
	EMISSION = color.rgb * self_light;
}
