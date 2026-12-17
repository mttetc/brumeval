// Traînée d'arme : un ruban en arc, bord extérieur brillant, queue qui s'efface.
// L'opacité est posée par paliers pour garder l'esprit pixel art.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.85, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.85, 0.5, 1.0);
uniform float intensity = 2.2;
uniform float fade = 1.0;
uniform float steps = 5.0;

void fragment() {
	float along = UV.x;
	float across = UV.y;
	float tail = smoothstep(0.0, 0.85, along);
	float edge = smoothstep(0.55, 0.92, across) * (1.0 - smoothstep(0.92, 1.0, across));
	float body = smoothstep(0.05, 0.6, across) * 0.35;
	float streak = 0.75 + 0.25 * sin(across * 40.0 + along * 6.0);
	float a = (edge + body * streak) * tail * fade;
	a = floor(a * steps + 0.5) / steps;
	vec3 color = mix(edge_color.rgb, core_color.rgb, smoothstep(0.7, 1.0, across) * smoothstep(0.6, 1.0, along));
	ALBEDO = color * intensity * a;
}
