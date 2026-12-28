shader_type spatial;
// As pétalas no ar do BROTO EM FLOR (scripts/fight/fight_garden.gd). Quem as mexe é a placa gráfica: o jogo só lhe diz a idade.
// INSTANCE_CUSTOM = quatro números ao acaso. modo: 0 a chuva do jardim, 1 o remoinho, 2 o vento (corre para +Z), 3 a roda que se abre.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform int modo = 0;
uniform vec3 caixa = vec3(16.0, 7.0, 16.0);     // meia largura, altura, meia largura
uniform float quanto = 1.0;                     // quantas se veem (0..1)
uniform float idade = 0.0;
uniform float dura = 1.0;
uniform float raio = 1.2;
uniform float tamanho = 0.15;
uniform vec3 cor_a = vec3(1.0, 0.95, 0.90);
uniform vec3 cor_b = vec3(1.0, 0.62, 0.79);
uniform vec3 cor_c = vec3(0.93, 0.34, 0.60);
uniform vec4 corte = vec4(0.0);                 // na chuva do jardim: a fronteira com o mundo do outro
varying vec3 cor;

mat3 roda(vec3 e, float a) {
	float s = sin(a);
	float c = cos(a);
	float t = 1.0 - c;
	return mat3(vec3(t * e.x * e.x + c, t * e.x * e.y + s * e.z, t * e.x * e.z - s * e.y),
		vec3(t * e.x * e.y - s * e.z, t * e.y * e.y + c, t * e.y * e.z + s * e.x),
		vec3(t * e.x * e.z + s * e.y, t * e.y * e.z - s * e.x, t * e.z * e.z + c));
}

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float k = clamp(idade / dura, 0.0, 1.0);
	float s = tamanho * (0.65 + 0.7 * fract(r.w * 7.13));
	float volta = r.x * 40.0;
	vec3 p;
	if (modo == 0) {
		float h = fract(r.y - TIME * mix(0.55, 1.05, r.w) / caixa.y);
		p = vec3((fract(r.x + TIME * 0.010) * 2.0 - 1.0) * caixa.x + sin(TIME * (0.6 + r.w) + r.z * 40.0) * 0.8, h * caixa.y,
			(r.z * 2.0 - 1.0) * caixa.z + cos(TIME * (0.5 + r.w) + r.x * 40.0) * 0.6);
		s *= smoothstep(0.0, 0.03, h) * smoothstep(1.0, 0.9, h) * step(fract(r.w * 3.7), quanto);
		if (corte.w != 0.0) {
			s *= smoothstep(-0.6, 0.4, dot(p.xz, corte.xy) - corte.z);
		}
		volta += TIME * mix(1.4, 3.6, r.w);
	} else if (modo == 1) {
		float h = fract(r.y + idade * 1.25);
		float a = r.x * 6.2832 + idade * (10.0 + 4.0 * r.w) + h * 2.6;
		float fora = raio * mix(0.55, 1.30, h) * (0.78 + 0.44 * r.z) * smoothstep(0.0, 0.22, k);
		p = vec3(cos(a) * fora, h * caixa.y, sin(a) * fora);
		s *= smoothstep(0.0, 0.16, k) * (1.0 - smoothstep(0.76, 1.0, k)) * smoothstep(1.0, 0.86, h);
		volta += idade * 9.0;
	} else if (modo == 2) {
		float z = mix(-4.6, 7.4, k * 1.55 - r.x * 0.55);
		p = vec3((r.y * 2.0 - 1.0) * raio + sin(z * 1.2 + r.w * 6.3) * 0.45, 0.15 + r.z * caixa.y + sin(z * 0.9 + r.x * 9.0) * 0.25, z);
		s *= smoothstep(-4.6, -3.2, z) * (1.0 - smoothstep(4.6, 7.2, z));
		volta += idade * 13.0;
	} else {
		float a = r.x * 6.2832 + idade * mix(2.0, 7.0, r.w);
		float fora = raio * (1.0 - exp(-idade * 8.0)) * (0.72 + 0.42 * r.y);
		p = vec3(cos(a) * fora, 0.20 + r.z * caixa.y * (0.6 + k), sin(a) * fora);
		s *= 1.0 - smoothstep(0.55, 1.0, k);
		volta += idade * 11.0;
	}
	mat3 m = roda(normalize(vec3(r.x - 0.5, r.y - 0.5, r.z - 0.5) + vec3(0.01, 0.02, 0.0)), volta);
	VERTEX = p + m * VERTEX * s;
	float luz = 0.88 + 0.16 * (m * NORMAL).y;
	cor = mix(cor_c, mix(cor_a, cor_b, r.z), smoothstep(0.0, 0.55, COLOR.r)) * luz;
}

void fragment() {
	ALBEDO = cor * (FRONT_FACING ? 1.0 : 0.93);
}
