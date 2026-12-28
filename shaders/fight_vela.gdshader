shader_type spatial;
// As velas do navio do GANCHO: lona às riscas, cheia de vento, com o ferro do capitão. Quando há qualquer coisa a dizer (a ronda, K.O., quem
// ganhou) o ferro apaga-se e aparece a palavra, pintada na lona.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D ferro : filter_linear_mipmap, repeat_disable;
uniform sampler2D letras : filter_linear, repeat_disable;
uniform sampler2D grao : filter_linear_mipmap, repeat_enable;
uniform float palavra = 0.0;
uniform vec2 lado = vec2(12.0, 7.5);
uniform vec3 sol = vec3(0.65, 0.55, 0.53);
uniform float noite = 0.0;
uniform vec4 clima = vec4(1.0, 1.0, 1.0, 0.0);      // a cor de quem se transformou e quanto dela (fight_forms.gd)
uniform vec3 brilho_cor = vec3(1.0);
uniform float brilho = 0.0;
varying vec3 at;
varying vec3 pano;               // para onde a lona está virada, ponto a ponto

float bate(vec2 q) {
	float solta = sin(3.14159 * q.x) * sin(3.14159 * clamp(q.y * 0.96 + 0.02, 0.0, 1.0));
	return sin(TIME * 1.1) * 0.16 * solta + sin(TIME * 5.2 - q.y * 9.0 + q.x * 7.0) * 0.035 * solta + sin(TIME * 7.7 + q.x * 15.0) * 0.05 * smoothstep(0.80, 1.0, q.y) * solta;
}

// A barriga da vela (a mesma conta de fight_ship.gd, que faz a malha).
float barriga(vec2 q) {
	q = clamp(q, vec2(0.004), vec2(0.996));
	return 1.9 * pow(sin(3.14159 * q.x), 0.6) * pow(sin(3.14159 * clamp(0.06 + 0.86 * q.y, 0.0, 1.0)), 0.8) + bate(q);
}

void vertex() {
	// O vento: a barriga da vela respira, e a borda de baixo bate.
	VERTEX += NORMAL * bate(UV);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	const float e = 0.02;
	float du = (barriga(UV + vec2(e, 0.0)) - barriga(UV - vec2(e, 0.0))) / (2.0 * e * lado.x);
	float dv = (barriga(UV + vec2(0.0, e)) - barriga(UV - vec2(0.0, e))) / (2.0 * e * lado.y);
	pano = vec3(-du * NORMAL.z, dv, 1.0) * vec3(1.0, 1.0, NORMAL.z);
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - at);
	float px = max(fwidth(UV.x), 1e-4) * 0.75;
	float k = UV.x * 9.0;
	// Cada pano enche um pouco entre as costuras, e a lona puxa rugas para os cantos.
	vec2 canto = (vec2(UV.x < 0.5 ? UV.x : 1.0 - UV.x, UV.y < 0.5 ? UV.y : 1.0 - UV.y)) * lado;
	float ruga = sin(atan(canto.y, canto.x) * 26.0) * exp(-length(canto) * 0.75);
	vec3 n = pano + vec3(0.20 * sin(6.28318 * (fract(k) - 0.5)) + 0.35 * ruga, 0.16 * sin(6.28318 * (fract(UV.y * 4.0) - 0.5)), 0.0);
	n = normalize(n);
	n *= sign(dot(n, v) + 1e-5);
	float risca = smoothstep(0.5 - px * 9.0, 0.5 + px * 9.0, abs(fract(k * 0.5 + 0.25) - 0.5) * 2.0);
	float g = texture(grao, UV * lado * 0.9).g;
	float velha = texture(grao, UV * lado * 0.09).r;
	vec3 c = mix(vec3(0.93, 0.83, 0.64), vec3(0.66, 0.080, 0.036), risca);
	c *= mix(0.90, 1.08, g) * mix(0.86, 1.10, velha);
	// As costuras entre panos, os rizes e a bainha.
	float junta = abs(fract(k) - 0.5);
	c *= 1.0 - 0.22 * smoothstep(0.500 - px * 12.0 - 0.012, 0.5, junta);
	float riz = abs(fract(UV.y * 4.0) - 0.5);
	c *= 1.0 - 0.16 * smoothstep(0.470, 0.5, riz) * step(0.06, UV.y) * step(UV.y, 0.95);
	vec2 beira = min(UV, 1.0 - UV) * lado;
	c *= 1.0 - 0.25 * (1.0 - smoothstep(0.02, 0.14, min(beira.x, beira.y)));
	// O ferro do capitão, ou o que há para dizer.
	vec2 f = (UV - vec2(0.5, 0.52)) * lado / (lado.y * 0.80) + 0.5;
	float tinta = texture(ferro, f).r * (1.0 - palavra);
	c = mix(c, vec3(0.045, 0.028, 0.022), tinta * mix(0.72, 0.94, velha));
	vec2 w = (UV - vec2(0.5, 0.50)) / vec2(0.94, 0.62) + 0.5;
	vec4 diz = texture(letras, w);
	c = mix(c, diz.rgb / max(diz.a, 0.01), diz.a * palavra * step(abs(w.x - 0.5), 0.5) * step(abs(w.y - 0.5), 0.5));
	// Luz: a do sol de frente, a que atravessa a lona por trás, e a do céu.
	vec3 s = normalize(sol);
	float frente = max(dot(n, s), 0.0);
	float tras = max(-dot(n, s), 0.0);
	c *= vec3(1.10, 0.86, 0.62) * (frente * 1.05 + tras * 0.62) + vec3(0.42, 0.46, 0.56) * (0.62 + 0.38 * n.y);
	c *= 1.0 - 0.66 * noite;
	c = mix(c, mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), 0.30) * clima.rgb, clima.a);
	c += brilho_cor * brilho * (0.05 + 0.5 * c);
	c = c * 0.98 / (1.0 + dot(c, vec3(0.2126, 0.7152, 0.0722)) * 0.22);
	ALBEDO = mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}
