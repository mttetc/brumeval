// Sprite indexé dessiné en 2D : planche (matériau * 16 + ton) et palette.
shader_type canvas_item;

uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform sampler2D palette : filter_nearest, repeat_disable;
uniform vec4 frame_rect = vec4(0.0, 0.0, 64.0, 72.0);

void fragment() {
	ivec2 size = ivec2(frame_rect.zw);
	ivec2 px = ivec2(frame_rect.xy) + clamp(ivec2(floor(UV * frame_rect.zw)), ivec2(0), size - 1);
	vec4 texel = texelFetch(sheet, px, 0);
	int index = int(round(texel.r * 255.0));
	COLOR = vec4(texelFetch(palette, ivec2(index % 16, index / 16), 0).rgb, texel.a);
}
