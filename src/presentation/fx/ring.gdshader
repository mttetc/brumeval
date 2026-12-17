// Anneau au sol (onde de choc, zone d'effet) : bord net, intérieur léger.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.8, 0.5, 1.0);
uniform float intensity = 2.0;
uniform float fade = 1.0;
uniform float thickness = 0.12;

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float ring = smoothstep(1.0 - thickness, 1.0 - thickness * 0.4, r) * (1.0 - smoothstep(0.97, 1.0, r));
	float fill = (1.0 - smoothstep(0.0, 1.0, r)) * 0.12 * step(r, 1.0);
	float a = floor((ring + fill) * fade * 6.0 + 0.5) / 6.0;
	ALBEDO = color.rgb * intensity * a;
}
