// Éclat d'impact : étoile à quatre branches, dessinée sur une grille de pixels.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform float intensity = 3.0;
uniform float fade = 1.0;
uniform float grid = 24.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 c = (floor(UV * grid) + 0.5) / grid * 2.0 - 1.0;
	float arms = max(1.0 - abs(c.x) * 9.0 - abs(c.y) * 1.1, 1.0 - abs(c.y) * 9.0 - abs(c.x) * 1.1);
	float core = 1.0 - smoothstep(0.0, 0.35, length(c));
	float a = clamp(max(arms, core), 0.0, 1.0) * fade;
	a = floor(a * 4.0 + 0.5) / 4.0;
	ALBEDO = color.rgb * intensity * a;
}
