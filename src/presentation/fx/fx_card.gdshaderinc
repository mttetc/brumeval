// Carte d'effet : une case d'une planche de particules (assets/fx/particles), face à la
// caméra (éclat, coup de lame) ou posée à plat au sol (onde de choc, trace d'impact).
// Les fichiers fx_card_add (lumière) et fx_card_mix (matière : poussière, terre) l'incluent.

uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 frames = vec2(1.0, 1.0);
uniform float frame = 0.0;
uniform vec4 color : source_color = vec4(1.0);
uniform float intensity = 1.0;
uniform float fade = 1.0;
uniform float angle = 0.0;
uniform bool billboard = true;

void vertex() {
	if (billboard) {
		float c = cos(angle);
		float s = sin(angle);
		VERTEX.xy = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy;
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

float card_alpha(vec2 uv) {
	vec2 cell = vec2(mod(frame, frames.x), floor(frame / frames.x));
	return texture(sheet, (cell + clamp(uv, 0.001, 0.999)) / frames).a * color.a * fade;
}
