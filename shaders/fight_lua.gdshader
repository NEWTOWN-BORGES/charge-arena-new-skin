shader_type spatial;
// O crescente dos golpes pesados de lâmina (scripts/fight/fight_show.gd): nasce já grande, com uma cabeça que corre e a cauda
// atrás dela, o miolo quase branco, e por dentro uma faixa escura que o faz ler-se num chão claro. No fim desfaz-se em fios.
// A malha é um anel: UV.x = ao comprido (0 = cauda, 1 = cabeça), UV.y = de fora para dentro.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float idade = 0.0;
uniform float vida = 0.3;
uniform float abertura = 4.4;             // quantos radianos tem o anel
uniform float grosso = 0.42;              // a grossura da cabeça, em raios
uniform float onda = 0.0;                 // 0 = golpe que varre; 1 = crescente parado, igual dos dois lados
uniform vec3 fora : source_color = vec3(1.0);
uniform vec3 perto : source_color = vec3(1.0, 0.88, 0.29);
uniform vec3 meio : source_color = vec3(1.0, 0.6, 0.12);
uniform vec3 dentro : source_color = vec3(0.24, 0.07, 0.09);
varying float along;

float acaso(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(acaso(i), acaso(i + vec2(1.0, 0.0)), f.x), mix(acaso(i + vec2(0.0, 1.0)), acaso(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	float k = clamp(idade / vida, 0.0, 1.0);
	float rush = 1.0 - pow(1.0 - clamp(idade / 0.11, 0.0, 1.0), 3.0);
	float head = mix(mix(0.40, 1.0, rush), 1.0, onda);
	float tail = mix(smoothstep(0.22, 1.0, k) * 0.86, 0.0, onda);
	along = mix(tail, head, UV.x);
	float shape = mix(pow(UV.x, 1.25) * (1.0 - pow(UV.x, 10.0)) * 1.38, sin(3.14159 * UV.x), onda);
	float r = 1.0 - grosso * shape * (1.0 - 0.5 * k) * UV.y * 1.5;
	float a = (along - 0.5) * abertura;
	VERTEX = vec3(sin(a) * r, 0.0, cos(a) * r);
}

void fragment() {
	float k = clamp(idade / vida, 0.0, 1.0);
	float band = UV.y * 1.5;
	float dark = step(1.0, band);
	float eat = smoothstep(0.40, 1.0, k) * 1.30;
	// Fios paralelos ao arco: a cauda vai primeiro e a faixa escura é a última a ir-se.
	float n = ruido(vec2(along * 7.0, band * 12.0)) * 0.68 + mix(UV.x, 0.5, onda) * 0.32;
	if (n < eat - dark * 0.20) {
		discard;
	}
	ALBEDO = dark > 0.5 ? dentro : (band > 0.84 ? meio : (band > 0.64 || band < 0.07 ? perto : fora));
}
