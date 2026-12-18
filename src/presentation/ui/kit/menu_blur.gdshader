shader_type canvas_item;

uniform sampler2D screen: hint_screen_texture, filter_linear_mipmap;
uniform float blur = 3.2;
uniform float darken = 0.5;
uniform vec4 tint: source_color = vec4(0.06, 0.07, 0.1, 1.0);

void fragment() {
	vec3 color = textureLod(screen, SCREEN_UV, blur).rgb;
	color = mix(color, tint.rgb, darken);
	COLOR = vec4(color, 1.0);
}
