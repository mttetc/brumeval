// Sprite indexé dessiné en 2D : planche (matériau * 16 + ton) et palette.
shader_type canvas_item;

uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform sampler2D palette : filter_nearest, repeat_disable;
uniform vec4 frame_rect = vec4(0.0, 0.0, 64.0, 72.0);
// Arme équipée : sa planche et sa palette, superposées par profondeur (comme en jeu).
uniform sampler2D weapon_sheet : filter_nearest, repeat_disable;
uniform sampler2D weapon_palette : filter_nearest, repeat_disable;
uniform vec4 weapon_rect = vec4(0.0, 0.0, 64.0, 72.0);
uniform bool has_weapon = false;

void fragment() {
	ivec2 size = ivec2(frame_rect.zw);
	ivec2 px = ivec2(frame_rect.xy) + clamp(ivec2(floor(UV * frame_rect.zw)), ivec2(0), size - 1);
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
	COLOR = vec4(color, texel.a);
}
