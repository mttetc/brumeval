// Carte d'effet lumineuse (éclat, lame, onde) : additive, sans éclairage.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://src/presentation/fx/fx_card.gdshaderinc"

void fragment() {
	ALBEDO = color.rgb * intensity * card_alpha(UV);
}
