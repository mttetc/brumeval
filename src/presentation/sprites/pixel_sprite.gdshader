shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;

uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
uniform vec4 frame_rect = vec4(0.0, 0.0, 64.0, 72.0);
uniform sampler2D weapon_sheet : filter_nearest, repeat_disable;
uniform sampler2D weapon_palette : source_color, filter_nearest, repeat_disable;
uniform vec4 weapon_rect = vec4(0.0, 0.0, 64.0, 72.0);
uniform bool has_weapon = false;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float emission_strength = 0.0;
uniform float normal_up_bias : hint_range(0.0, 1.0) = 0.55;
uniform float self_light = 0.12;
uniform float depth_pull = 0.65;
uniform vec4 weapon_glow : source_color = vec4(0.0);
uniform vec4 weapon_core : source_color = vec4(1.0);
uniform float glow_energy = 0.0;
uniform int glow_rise = 0;
uniform float glow_flicker = 6.0;
uniform float glow_density = 0.4;
uniform vec4 aura_color : source_color = vec4(1.0);
uniform vec4 aura_core : source_color = vec4(1.0);
uniform float aura_energy = 0.0;
uniform float aura_reach = 8.0;
uniform float aura_speed = 12.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

bool weapon_pixel(ivec2 local) {
	ivec2 size = ivec2(weapon_rect.zw);
	if (local.x < 0 || local.y < 0 || local.x >= size.x || local.y >= size.y) {
		return false;
	}
	return texelFetch(weapon_sheet, ivec2(weapon_rect.xy) + local, 0).a > 0.5;
}

bool body_pixel(ivec2 local) {
	ivec2 size = ivec2(frame_rect.zw);
	if (local.x < 0 || local.y < 0 || local.x >= size.x || local.y >= size.y) {
		return false;
	}
	return texelFetch(sheet, ivec2(frame_rect.xy) + local, 0).a > 0.5;
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x);
	float b = mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x);
	return mix(a, b, f.y);
}

vec4 aura(ivec2 cell) {
	float tick = floor(TIME * aura_speed);
	float column = value_noise(vec2(float(cell.x) * 0.42, tick * 0.3));
	float height = aura_reach * (0.25 + 0.75 * column);
	int reach = int(aura_reach * 1.6);
	float heat = 0.0;
	bool near = false;
	for (int dx = -2; dx <= 2; dx++) {
		for (int d = 0; d <= 24; d++) {
			if (d > reach) {
				break;
			}
			if (body_pixel(cell + ivec2(dx, d))) {
				near = true;
				heat = max(heat, 1.0 - (float(d) + float(abs(dx)) * 3.0) / (height + 1.5));
				break;
			}
		}
	}
	heat -= 0.22 * hash(vec2(cell) * 1.3 + tick);
	if (heat <= 0.0) {
		float ember = hash(vec2(float(cell.x), float(cell.y) + tick));
		if (!near || ember < 0.985) {
			return vec4(0.0);
		}
		heat = 0.3;
	}
	if (heat < 0.22 && hash(vec2(cell) + tick * 0.71) < 0.5) {
		return vec4(0.0);
	}
	vec3 tone = heat > 0.8 ? aura_core.rgb : (heat > 0.5 ? aura_color.rgb : aura_color.rgb * (heat > 0.25 ? 0.78 : 0.6));
	return vec4(tone, 1.0);
}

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
	vec3 glow = vec3(0.0);
	bool on_weapon = false;
	if (has_weapon) {
		ivec2 local = clamp(ivec2(floor(UV * weapon_rect.zw)), ivec2(0), ivec2(weapon_rect.zw) - 1);
		vec4 held = texelFetch(weapon_sheet, ivec2(weapon_rect.xy) + local, 0);
		if (held.a > 0.5 && (texel.a < 0.5 || held.g <= texel.g)) {
			int windex = int(round(held.r * 255.0));
			color = texelFetch(weapon_palette, ivec2(windex % 16, windex / 16), 0).rgb;
			texel = held;
			on_weapon = true;
			if (glow_energy > 0.0) {
				float shimmer = hash(vec2(local) + floor(TIME * glow_flicker));
				color = mix(color, weapon_glow.rgb, 0.18);
				glow = weapon_glow.rgb * glow_energy * (0.22 + 0.3 * shimmer);
			}
		} else if (glow_energy > 0.0 && texel.a < 0.5) {
			float tick = floor(TIME * glow_flicker);
			float best = 0.0;
			for (int lift = 1; lift <= 3; lift++) {
				if (lift <= max(glow_rise, 1) && weapon_pixel(local + ivec2(0, lift))) {
					best = max(best, 1.0 - float(lift - 1) / float(max(glow_rise, 1) + 1));
				}
			}
			if (weapon_pixel(local + ivec2(1, 0)) || weapon_pixel(local + ivec2(-1, 0)) || weapon_pixel(local + ivec2(0, -1))) {
				best = max(best, 0.7);
			}
			float chance = best * (glow_density + 0.45 * hash(vec2(local) * 1.7 + tick));
			if (best > 0.0 && chance > 0.42) {
				texel = vec4(1.0, 0.0, 0.0, 1.0);
				color = mix(weapon_glow.rgb, weapon_core.rgb, best * best * hash(vec2(local) + tick * 0.37));
				glow = color * glow_energy;
			}
		}
	}
	if (aura_energy > 0.0) {
		if (texel.a < 0.5) {
			vec4 lick = aura(clamp(ivec2(floor(UV * frame_rect.zw)), ivec2(0), size - 1));
			if (lick.a > 0.0) {
				texel = vec4(1.0, 0.0, 0.0, 1.0);
				color = lick.rgb;
				glow = lick.rgb * aura_energy * 0.55;
			}
		} else {
			float pulse = 0.6 + 0.4 * sin(TIME * 14.0);
			glow += (on_weapon ? aura_core.rgb * 0.5 : aura_color.rgb * 0.04) * aura_energy * pulse;
		}
	}

	float noise = fract(sin(dot(vec2(px), vec2(12.9898, 78.233))) * 43758.5453);
	ALPHA = texel.a * step(dissolve, noise);
	ALPHA_SCISSOR_THRESHOLD = 0.5;

	vec3 up_view = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, up_view, normal_up_bias));
	ALBEDO = mix(color, flash_color.rgb, flash);
	ROUGHNESS = 1.0;
	EMISSION = color * (emission_strength + self_light) + flash_color.rgb * flash * 0.8 + glow;
}
