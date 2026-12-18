shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
#include "res://src/presentation/fx/fx_card.gdshaderinc"

void fragment() {
	ALBEDO = color.rgb;
	ROUGHNESS = 1.0;
	ALPHA = card_alpha(UV);
}
