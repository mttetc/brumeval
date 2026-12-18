// Jauge de l'interface (PV, ressource, boss) : fond creusé, remplissage en volume
// (reflet en haut, ombre en bas), matière qui coule, liseré clair au bord avant,
// traînée des dégâts récents, bouclier (voile) par-dessus, crans réguliers et
// pouls quand la jauge est basse.
shader_type canvas_item;

uniform vec2 size = vec2(320.0, 20.0);
uniform float value : hint_range(0.0, 1.0) = 1.0;
// Ancienne valeur, qui se vide après un délai : montre ce qu'on vient de perdre.
uniform float trail : hint_range(0.0, 1.0) = 1.0;
// Part ajoutée après la valeur (voile du clerc).
uniform float shield : hint_range(0.0, 1.0) = 0.0;
uniform vec4 fill_color : source_color = vec4(0.36, 0.78, 0.38, 1.0);
uniform vec4 trail_color : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform vec4 shield_color : source_color = vec4(1.0, 0.95, 0.72, 1.0);
uniform vec4 back_color : source_color = vec4(0.05, 0.04, 0.08, 0.94);
uniform float ticks = 0.0;
// Vitesse et grain de la matière : lente et dense pour la vie, vive pour la ressource.
uniform float flow = 1.0;
uniform float grain = 0.18;
uniform float pulse = 0.0;
// Éclat bref (soin, jauge pleine).
uniform float flash = 0.0;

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
	vec2 p = UV * size;
	float border = 2.0;
	vec2 inner = size - vec2(border * 2.0);
	vec2 q = (p - vec2(border)) / inner;
	bool outside = q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0;
	// Fond creusé : plus sombre en haut, où tombe l'ombre du cadre.
	vec3 color = back_color.rgb * mix(0.6, 1.15, q.y);
	float alpha = back_color.a;

	if (!outside && q.x <= value) {
		vec3 base = fill_color.rgb;
		// Matière : bruit qui défile, en deux couches, étiré en longueur.
		vec2 n = vec2(p.x * 0.045 - TIME * flow * 0.6, p.y * 0.12);
		float m = noise(n * 2.0) * 0.65 + noise(n * 5.0 + vec2(TIME * flow * 0.4, 0.0)) * 0.35;
		base *= 1.0 + (m - 0.5) * grain * 2.0;
		// Volume : reflet sur le tiers haut, ombre sur le quart bas.
		float shade = smoothstep(0.0, 0.32, q.y) * (1.0 - smoothstep(0.72, 1.0, q.y) * 0.45);
		color = mix(mix(base, vec3(1.0), 0.42), base, shade);
		color *= 1.0 - smoothstep(0.75, 1.0, q.y) * 0.35;
		// Liseré clair au bord avant.
		float lead = 1.0 - smoothstep(0.0, 3.0, (value - q.x) * inner.x);
		color = mix(color, vec3(1.0, 0.98, 0.9), lead * 0.55);
		color = mix(color, vec3(1.0), flash * 0.6);
		color = mix(color, vec3(1.0, 0.25, 0.18), pulse * (0.5 + 0.5 * sin(TIME * 7.0)) * 0.4);
		alpha = 1.0;
	} else if (!outside && q.x <= trail) {
		color = trail_color.rgb * mix(1.1, 0.75, q.y);
		alpha = 1.0;
	}
	// Bouclier : après la valeur ; s'il n'y a plus la place, il recouvre la fin de la
	// jauge, en transparence, comme un surbouclier.
	float shield_start = min(value, 1.0 - shield);
	if (!outside && shield > 0.0 && q.x > shield_start && q.x <= shield_start + shield) {
		float stripe = step(0.5, fract((p.x + p.y - TIME * 18.0) / 8.0));
		vec3 veil = shield_color.rgb * mix(0.92, 1.08, stripe) * mix(1.1, 0.8, q.y);
		color = q.x > value ? veil : mix(color, veil, 0.62);
		alpha = 1.0;
	}
	// Crans : un trait sombre tous les 1/ticks de la jauge.
	if (!outside && ticks > 0.0) {
		float step_px = inner.x / ticks;
		float t = mod(q.x * inner.x, step_px);
		if (t < 1.0 && q.x * inner.x > 1.0) {
			color *= 0.55;
		}
	}
	if (outside) {
		// Cadre : filet sombre, avec un liseré doré en bas qui accroche la lumière.
		color = vec3(0.05, 0.035, 0.07);
		if (p.y > size.y - 1.0) {
			color = vec3(0.55, 0.42, 0.24);
		}
		alpha = 1.0;
	}
	COLOR = vec4(color, alpha);
}
