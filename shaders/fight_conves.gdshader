shader_type spatial;
// O convés do navio do GANCHO: as tábuas (tools/fight/navio.py), a rosa-dos-ventos embutida com o ferro do capitão ao meio, a faixa do
// ringue junto ao cabo, a luz cozida do céu e dos lampiões, o verniz a apanhar o sol e, nos telemóveis de topo e no PC, os lutadores
// refletidos.
render_mode unshaded, shadows_disabled, fog_disabled;
uniform sampler2D tabuas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ferro : filter_linear_mipmap, repeat_disable;
uniform sampler2D luz : filter_linear, repeat_disable;
uniform sampler2D grao : filter_linear_mipmap, repeat_enable;
uniform sampler2D espelho : source_color, filter_linear, repeat_disable;
uniform float espelha = 0.0;
uniform vec2 meio_lado = vec2(12.4, 14.6);
uniform float cabo = 9.75;
uniform vec3 sol = vec3(0.65, 0.55, 0.53);
uniform float noite = 0.0;
uniform vec4 clima = vec4(1.0, 1.0, 1.0, 0.0);      // a cor de quem se transformou e quanto dela (fight_forms.gd)
uniform vec3 brilho_cor = vec3(1.0);
uniform float brilho = 0.0;
varying vec3 at;

const vec3 CREME = vec3(0.86, 0.70, 0.42);
const vec3 VERMELHO = vec3(0.56, 0.072, 0.030);
const vec3 VERMELHO2 = vec3(0.34, 0.036, 0.020);
const vec3 VERDE = vec3(0.020, 0.27, 0.27);
const vec3 VERDE2 = vec3(0.010, 0.14, 0.15);
const vec3 LATAO = vec3(0.86, 0.52, 0.14);

vec3 filme(vec3 c) {
	c *= 0.74;
	float l = max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 1e-4);
	float k = l * (1.0 + l / 3.4) / (1.0 + l * 0.85);
	k = 0.18 * pow(k / 0.18, 1.10);
	vec3 a = c * (k / l);
	vec3 b = c * (1.0 + c / 3.4) / (1.0 + c * 0.85);
	b = 0.18 * pow(max(b, vec3(1e-6)) / 0.18, vec3(1.10));
	c = mix(a, b, 0.6);
	return max(mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, 1.30), vec3(0.0));      // o AgX do ecrã lava as cores: vão com mais
}

float dentro(float d, float px) {
	return 1.0 - smoothstep(-px, px, d);
}

float traco(float d, float meio, float px) {
	return 1.0 - smoothstep(meio - px, meio + px, abs(d));
}

// A rosa-dos-ventos: cor em rgb, quanto tapa em a; `metal` = o latão embutido.
vec4 rosa(vec2 p, float px, out float metal) {
	float r = length(p);
	metal = 0.0;
	if (r > 4.2) {
		return vec4(0.0);
	}
	vec2 q = abs(p);
	bool troca = q.y > q.x;
	if (troca) {
		q = q.yx;
	}
	bool claro = (p.x < 0.0) != (p.y < 0.0) != troca;
	// Pontas compridas (nos eixos) e curtas (nas diagonais), cada uma metade clara, metade escura.
	float longa = dot(q - vec2(3.05, 0.0), vec2(0.2180, 0.9759));
	float curta = -dot(q - vec2(1.56, 1.56), vec2(-0.8770, 0.4802));
	vec3 c = CREME * 0.92;
	float a = dentro(r - 3.36, px) * 0.80;
	c = mix(c, claro ? VERDE : VERDE2, dentro(curta, px));
	metal = max(metal, traco(curta, 0.016, px) * step(r, 2.25));
	float l = dentro(longa, px);
	c = mix(c, claro ? VERMELHO2 : VERMELHO, l);
	metal = mix(metal, 0.0, l);
	metal = max(metal, traco(longa, 0.016, px) * step(r, 3.06));
	// O anel dos rumos, com os seus riscos.
	float anel = traco(r - 3.62, 0.24, px);
	c = mix(c, VERDE2 * 1.25, anel);
	a = max(a, anel * 0.94);
	float volta = atan(p.x, p.y);
	float k = volta * 32.0 / 6.28318;
	float risco = traco((fract(k + 0.5) - 0.5) * 6.28318 * 3.62 / 32.0, 0.020, px) * traco(r - 3.62, mod(floor(k + 0.5), 4.0) < 0.5 ? 0.17 : 0.09, px);
	c = mix(c, CREME, risco);
	metal = max(metal, max(traco(r - 3.38, 0.026, px), traco(r - 3.88, 0.034, px)));
	// O medalhão do meio.
	float meio = dentro(r - 0.80, px);
	c = mix(c, VERMELHO2 * 0.9, meio);
	a = max(a, meio);
	metal *= 1.0 - meio;
	metal = max(metal, traco(r - 0.80, 0.036, px));
	metal = max(metal, texture(ferro, p / 1.36 + 0.5).r * meio);
	return vec4(c, a);
}

vec3 ceu(vec3 d) {
	float h = max(d.y, 0.0);
	float perto = max(dot(normalize(d.xz + vec2(1e-4)), normalize(sol.xz)), 0.0);
	vec3 c = mix(mix(vec3(0.80, 0.50, 0.38), vec3(1.05, 0.62, 0.26), perto * perto), vec3(0.42, 0.58, 0.78), smoothstep(0.0, 0.34, h));
	return mix(c, vec3(0.09, 0.27, 0.60), smoothstep(0.25, 0.95, h));
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	vec3 para = at - CAMERA_POSITION_WORLD;
	float longe = length(para);
	vec3 olha = para / longe;
	float px = max(max(length(dFdx(p)), length(dFdy(p))) * 0.75, 0.0025);
	vec3 pau = texture(tabuas, p / vec2(4.8, 9.6)).rgb;
	float g = texture(grao, p * 0.55).r * 0.55 + texture(grao, p * 2.3).g * 0.45;
	pau *= mix(0.90, 1.12, texture(grao, p * vec2(0.060, 0.034)).r) * mix(0.95, 1.05, g);
	float fio = dot(pau, vec3(0.30, 0.59, 0.11)) / 0.40;          // 1 = uma tábua do costume; as juntas ficam perto de 0,2
	float liso = smoothstep(0.35, 0.9, fio);
	// O que está embutido ou pintado deixa ver as tábuas por baixo, e gasta-se com os passos.
	float metal;
	vec4 r = rosa(p, px, metal);
	float volta = length(p);
	float faixa = traco(volta - (cabo - 0.50), 0.17, px);
	vec3 tinta = mix(r.rgb, VERMELHO, faixa);
	float quanto = max(r.a, faixa * 0.90);
	metal = max(metal, max(traco(volta - (cabo - 0.72), 0.022, px), traco(volta - (cabo - 0.28), 0.022, px)));
	float gasto = smoothstep(0.24, 0.40, texture(grao, p * 0.31).b * 0.6 + g * 0.4);
	vec3 c = mix(pau, tinta * mix(0.30, 1.08, clamp(fio, 0.0, 1.15)), quanto * mix(0.55, 0.96, gasto));
	metal *= mix(0.75, 1.0, gasto);
	c = mix(c, LATAO * mix(0.82, 1.16, g), metal);
	c *= vec3(1.20, 1.06, 0.90);
	c *= 1.0 - 0.30 * exp(-pow((volta - cabo) / 0.14, 2.0));      // o cabo assenta no chão
	vec3 l = texture(luz, vec2(p.x, p.y) / meio_lado * 0.5 + 0.5).rgb * 2.0;
	c *= max(l, vec3(0.52));
	// O verniz: o céu de raspão e a faixa quente do sol.
	float raso = pow(1.0 - clamp(-olha.y, 0.0, 1.0), 5.0);
	vec3 rr = vec3(olha.x, -olha.y, olha.z);
	vec3 torto = normalize(rr + vec3((g - 0.5) * 0.10, 0.0, (g - 0.5) * 0.05));
	c = mix(c, ceu(torto), (0.03 + 0.34 * raso) * mix(0.35, 1.0, liso));
	float s = max(dot(torto, normalize(sol)), 0.0);
	c += vec3(1.0, 0.72, 0.38) * (pow(s, 36.0) * 0.42 + pow(s, 6.0) * 0.07) * liso * (1.0 - noite) * mix(1.0, 1.6, metal);
	if (espelha > 0.0) {
		vec2 sp = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + (g - 0.5) * vec2(0.005, 0.008);
		vec4 e = texture(espelho, sp);
		c = mix(c, e.rgb / max(e.a, 0.01), e.a * espelha * (0.13 + 0.45 * raso) * mix(0.4, 1.0, liso));
	}
	c *= 1.0 - 0.60 * noite;
	c = mix(c, mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), 0.30) * clima.rgb, clima.a);
	c += brilho_cor * brilho * 0.30 * exp(-dot(p, p) * 0.008);
	c = filme(c);
	ALBEDO = mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}
