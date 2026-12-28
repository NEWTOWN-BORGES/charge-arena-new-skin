shader_type spatial;
// A tripulação do navio (tools/blender/navio_luta.py -- tripulacao): marujos-robô, cada um com o seu compasso, as suas cores e a sua vez na
// onda. Nas cores dos vértices: R = quanto apanha de luz, G = braço (levanta-se), B = de que é feito, em oitavos (0 camisola, 1 pano, 2 chapa,
// 3 ferro escuro, 4 couro, 5 latão, 6 calças, 7 ecrã). Em INSTANCE_CUSTOM: compasso, feitio, lugar na volta, cor.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float festa = 0.15;
uniform float onda = -1.0;
uniform vec3 sol = vec3(0.65, 0.55, 0.53);
uniform float noite = 0.0;
uniform vec4 clima = vec4(1.0, 1.0, 1.0, 0.0);      // a cor de quem se transformou e quanto dela (fight_forms.gd)
uniform vec3 brilho_cor = vec3(1.0);
uniform float brilho = 0.0;
varying flat vec3 pele;
varying flat vec4 quem;           // tipo, riscas, compasso, alegria
varying flat vec3 olho;
varying vec3 n;
varying vec3 at;
varying float alto;
varying float apanha;

const vec3 CORES[8] = { vec3(0.62, 0.060, 0.030), vec3(0.90, 0.80, 0.62), vec3(0.020, 0.30, 0.31), vec3(0.055, 0.105, 0.26), vec3(0.86, 0.47, 0.070), vec3(0.30, 0.15, 0.070), vec3(0.90, 0.80, 0.62), vec3(0.050, 0.23, 0.40) };

void vertex() {
	vec4 d = INSTANCE_CUSTOM;
	int tipo = int(COLOR.b * 8.0 + 0.5);
	float t = TIME * (5.0 + 3.5 * d.y) + d.x * 6.283;
	float salta = step(d.y, 0.22 + festa * 0.9);
	float volta = onda < 0.0 ? 1.0 : abs(fract(d.z - onda + 0.5) - 0.5);
	float ola = smoothstep(0.075, 0.0, volta);
	float braco = clamp(salta * smoothstep(0.25, 0.8, festa + 0.25 * sin(t * 0.37)) + ola, 0.0, 1.0);
	alto = VERTEX.y;
	float ergue = COLOR.g * braco;
	VERTEX.y += ergue * 0.86 * (0.9 + 0.1 * sin(t * 1.3));
	VERTEX.x *= 1.0 + ergue * (0.25 + 0.10 * sin(t * 1.1));
	VERTEX.y += abs(sin(t)) * salta * (0.02 + 0.28 * festa) + ola * 0.30;
	VERTEX.x += VERTEX.y * sin(t * 0.5) * 0.06 * salta;
	vec3 camisa = CORES[int(d.w * 7.99)];
	vec3 pano = CORES[int(fract(d.y * 5.13 + d.x) * 7.99)];
	vec3 chapa = mix(vec3(0.60, 0.60, 0.58), mix(vec3(0.70, 0.40, 0.16), vec3(0.78, 0.72, 0.62), step(0.5, fract(d.y * 13.7))), step(0.55, fract(d.y * 7.31)));
	vec3 calcas = fract(d.x * 9.1) < 0.5 ? vec3(0.055, 0.075, 0.15) : vec3(0.42, 0.33, 0.22);
	pele = tipo == 0 ? camisa : (tipo == 1 ? pano : (tipo == 2 ? chapa : (tipo == 3 ? vec3(0.040, 0.042, 0.055) : (tipo == 4 ? vec3(0.15, 0.070, 0.032) : (tipo == 5 ? vec3(0.80, 0.46, 0.10) : (tipo == 6 ? calcas : vec3(0.010, 0.020, 0.035)))))));
	quem = vec4(float(tipo), step(0.42, fract(d.x * 3.77)), d.x, max(festa * salta, ola));
	olho = mix(vec3(0.25, 1.35, 1.55), vec3(1.65, 1.05, 0.28), step(0.5, fract(d.x * 5.7)));
	apanha = COLOR.r;
	n = mat3(MODEL_MATRIX) * NORMAL;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	int tipo = int(quem.x + 0.5);
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	vec3 m = normalize(n);
	vec3 s = normalize(sol);
	vec3 c = pele;
	if (tipo == 0) {
		// Riscas de marinheiro, ou lisa com a fila de botões.
		float px = fwidth(alto) * 7.0;
		float r = abs(fract(alto * 7.0) - 0.5);
		vec3 outra = dot(c, vec3(0.33)) > 0.4 ? vec3(0.055, 0.105, 0.26) : vec3(0.90, 0.80, 0.62);
		c = mix(c, outra, quem.y * smoothstep(0.25 - px, 0.25 + px, r));
	}
	float luz = max(dot(m, s), 0.0);
	float ceu = 0.5 + 0.5 * m.y;
	vec3 l = vec3(1.62, 1.18, 0.76) * luz + mix(vec3(0.34, 0.24, 0.17), vec3(0.42, 0.50, 0.68), ceu);
	// O ar da tarde a contornar o corpo.
	float raso = pow(1.0 - clamp(dot(m, v), 0.0, 1.0), 3.0);
	l += vec3(0.62, 0.40, 0.26) * raso;
	c *= l * mix(0.42, 1.0, apanha) * mix(0.70, 1.0, smoothstep(0.0, 0.55, alto));
	if (tipo == 2 || tipo == 5) {
		float e = pow(max(dot(reflect(-v, m), s), 0.0), 18.0);
		c += pele * vec3(1.5, 1.1, 0.7) * e * apanha;
		c += pele * vec3(0.30, 0.38, 0.52) * smoothstep(0.1, 0.9, reflect(-v, m).y) * 0.5 * apanha;
	}
	c *= 1.0 - 0.68 * noite;
	c = mix(c, mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), 0.30) * clima.rgb, clima.a);
	c += brilho_cor * brilho * (0.03 + pele) * 0.6;
	if (tipo == 7) {
		// O ecrã: dois olhos que piscam, sorriem quando há festa, e um reflexo de vidro.
		float pisca = 1.0 - smoothstep(0.965, 0.98, sin(TIME * (0.7 + 0.5 * quem.z) + quem.z * 40.0)) * 0.92;
		vec2 e = vec2(UV.x, 1.0 - UV.y);          // o glTF conta o V de cima para baixo
		vec2 q = vec2(abs(e.x) - 0.066, e.y - 0.004);
		float w = max(fwidth(UV.x), 0.0015);
		float alegre = smoothstep(0.35, 0.55, quem.w);
		q.y += alegre * (q.x * q.x * 14.0 - 0.012);
		vec2 meio = vec2(0.026, mix(0.036, 0.013, alegre) * pisca);
		vec2 b = abs(q) - meio + 0.010;
		float o = length(max(b, 0.0)) + min(max(b.x, b.y), 0.0) - 0.010;
		c = vec3(0.012, 0.022, 0.036) + vec3(0.10, 0.13, 0.17) * smoothstep(0.02, 0.09, e.y + e.x * 0.5) * 0.5;
		c += olho * exp(-max(o, 0.0) * 26.0) * 0.16;
		c = mix(c, olho, 1.0 - smoothstep(-w, w, o));
	}
	c = c * 1.02 / (1.0 + dot(c, vec3(0.2126, 0.7152, 0.0722)) * 0.24);
	ALBEDO = mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}
