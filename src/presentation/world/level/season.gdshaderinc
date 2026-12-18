global uniform sampler2D season_light;
global uniform sampler2D season_dark;
global uniform sampler2D season_lift;
global uniform vec4 season_rect;

vec3 season_tint(vec3 color, vec3 world) {
	vec2 uv = (world.xz - season_rect.xy) / season_rect.zw;
	vec4 light = texture(season_light, uv);
	vec4 dark = texture(season_dark, uv);
	float green = clamp((color.g - max(color.r, color.b)) * 12.0, 0.0, 1.0);
	float amount = max(light.a * green, dark.a);
	if (amount < 0.004) {
		return color;
	}
	vec3 weights = vec3(0.299, 0.587, 0.114);
	float luma = dot(color, weights);
	vec3 target = mix(dark.rgb, light.rgb, smoothstep(0.04, 0.42, luma));
	float patch = 0.5 + 0.5 * sin(world.x * 0.31 + sin(world.z * 0.23) * 2.0);
	target = mix(target, target * vec3(1.0, 0.82, 0.74), patch * 0.35);
	float lift = texture(season_lift, uv).r;
	target *= (luma + lift * (1.0 - luma) * green) / max(dot(target, weights), 0.001);
	return mix(color, target, amount);
}
