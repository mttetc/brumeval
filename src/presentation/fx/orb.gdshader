// Orbe de sort, face caméra : cœur clair, bord teinté, halo. Trois caractères,
// dosés par uniforme : langues de feu qui lèchent le bord (boule de feu),
// tourbillon (éclat arcanique), rayons qui tournent (lumière sacrée).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core : source_color = vec4(1.0, 0.96, 0.85, 1.0);
uniform vec4 rim : source_color = vec4(1.0, 0.45, 0.12, 1.0);
uniform float intensity = 2.2;
uniform float flames = 0.0;
uniform float swirl = 0.0;
uniform float rays = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float t = TIME + seed;
	// Bord du corps : déformé par les flammes (bruit qui monte) et le tourbillon.
	float lick = noise(vec2(a * 2.2 + seed, t * 5.0 - r * 3.0));
	float edge = 0.5 + flames * (lick - 0.35) * 0.45 + swirl * 0.07 * sin(a * 5.0 - t * 9.0);
	float body = 1.0 - smoothstep(edge - 0.18, edge, r);
	float halo = exp(-r * r * 5.0) * 0.55;
	float inner = 1.0 - smoothstep(0.0, edge * 0.75, r);
	vec3 color = mix(rim.rgb, core.rgb, inner * inner);
	// Bandes du tourbillon : spirales claires à l'intérieur.
	float spiral = swirl * smoothstep(0.6, 1.0, sin(a * 3.0 + r * 10.0 - t * 12.0)) * body * 0.6;
	// Rayons : quatre branches longues qui tournent lentement, et quatre courtes.
	float beam = rays * (pow(max(cos(2.0 * (a + t * 0.8)), 0.0), 18.0) + 0.5 * pow(max(cos(2.0 * (a - t * 0.5) + 0.785), 0.0), 24.0));
	beam *= smoothstep(1.0, 0.3, r);
	float alpha = clamp(body + halo + spiral + beam, 0.0, 1.0) * fade;
	ALBEDO = (color + vec3(spiral + beam)) * intensity;
	ALPHA = alpha;
}
