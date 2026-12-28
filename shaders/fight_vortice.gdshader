shader_type spatial;
// O vórtice da ÓRBITA (scripts/fight/fight_show.gd): uma galáxia deitada no chão, de bandas de borda dura; abre-se num instante, roda
// cada vez mais depressa e, no fim, o centro engole-lhe os braços um a um. UV = (ângulo, raio).
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float idade = 0.0;
uniform float vida = 1.35;
uniform float bracos = 5.0;
uniform vec3 claro : source_color = vec3(0.96, 0.90, 1.0);
uniform vec3 corpo : source_color = vec3(0.66, 0.40, 1.0);
uniform vec3 fundo : source_color = vec3(0.23, 0.10, 0.52);

float acaso(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(acaso(i), acaso(i + vec2(1.0, 0.0)), f.x), mix(acaso(i + vec2(0.0, 1.0)), acaso(i + vec2(1.0)), f.x), f.y);
}

void fragment() {
	float r = UV.y;
	float k = clamp(idade / vida, 0.0, 1.0);
	float open = 1.0 - pow(1.0 - clamp(idade / 0.34, 0.0, 1.0), 3.0);
	float sp = UV.x * bracos + 0.85 * log(max(r, 0.03)) + idade * (1.4 + 3.0 * k);
	float id = mod(floor(sp), bracos);
	float arm = abs(fract(sp) - 0.5) * 2.0;
	// Cada braço tem a sua vez de ser engolido.
	float turn = 0.58 + 0.30 * id / bracos;
	float reach = open * (1.0 - smoothstep(turn, turn + 0.13, k)) * (0.93 + 0.07 * ruido(vec2(UV.x * 40.0, idade * 9.0)));
	float body = 0.80 - 0.62 * smoothstep(0.25, 1.0, r) + 0.22 * (ruido(vec2(sp * 6.0, r * 9.0)) - 0.5);
	float heart = 0.20 * open * (1.0 - smoothstep(0.90, 1.0, k));
	if (r > heart && (r > reach || arm > body)) {
		discard;
	}
	float in_ = r < heart ? r / heart : arm / max(body, 0.01);
	ALBEDO = r < heart ? (in_ > 0.80 ? claro : fundo * 0.45) : (in_ < 0.24 ? claro : (in_ < 0.62 ? corpo : fundo));
}
