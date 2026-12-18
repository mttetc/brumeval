shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res:

void fragment() {
	ALBEDO = color.rgb * intensity * card_alpha(UV);
}
