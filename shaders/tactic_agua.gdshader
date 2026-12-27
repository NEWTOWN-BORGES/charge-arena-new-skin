shader_type spatial;
// A água da ESTUFA VIVA: o lago, a fonte e o ribeiro. UV = (raio, volta) nos tanques, (para onde corre, margem) no ribeiro;
// COLOR.r = corre, COLOR.g = é uma taça pequena. Reflete o céu e as nervuras da cobertura, com ondas, brilhos e espuma nas margens.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 sol = vec3(-0.34, 0.81, 0.47);
varying vec3 at;

// A curva de filme: segura os brancos do vidro e da pedra e dá corpo aos meios-tons (igual em todos os sombreadores do mapa).
vec3 filme(vec3 c) {
	c *= 0.74;
	float l = max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 1e-4);
	float k = l * (1.0 + l / 3.4) / (1.0 + l * 0.85);
	k = 0.18 * pow(k / 0.18, 1.10);
	vec3 a = c * (k / l);
	vec3 b = c * (1.0 + c / 3.4) / (1.0 + c * 0.85);
	b = 0.18 * pow(max(b, vec3(1e-6)) / 0.18, vec3(1.10));
	return mix(a, b, 0.6);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	vec2 corre = COLOR.r > 0.5 ? vec2(UV.x - TIME * 0.9, UV.y * 1.7) : p;
	float a = texture(ruido, corre * 0.21 + vec2(TIME * 0.020, TIME * 0.013)).r;
	float b = texture(ruido, corre * 0.37 - vec2(TIME * 0.017, TIME * 0.024)).g;
	float onda = a + b - 1.0;
	vec3 way = normalize(at - CAMERA_POSITION_WORLD);
	float rente = pow(1.0 - clamp(-way.y, 0.0, 1.0), 2.4);
	float margem = COLOR.r > 0.5 ? smoothstep(0.55, 1.0, abs(UV.y * 2.0 - 1.0)) : smoothstep(0.72, 1.0, UV.x);
	vec3 fundo = mix(vec3(0.020, 0.190, 0.235), vec3(0.060, 0.390, 0.400), clamp(margem + onda * 0.5 + 0.25, 0.0, 1.0));
	// Malhas de luz no fundo.
	float malha = pow(1.0 - abs(onda) * 2.6, 6.0);
	fundo += vec3(0.10, 0.22, 0.18) * clamp(malha, 0.0, 1.0) * 0.55;
	vec3 r = reflect(way, normalize(vec3(onda * 0.32, 1.0, (a - b) * 0.32)));
	vec3 ceu = mix(vec3(0.62, 0.80, 0.80), vec3(0.30, 0.56, 0.78), clamp(r.y, 0.0, 1.0));
	vec3 cor = mix(fundo, ceu, 0.16 + 0.62 * rente);
	cor += vec3(1.0, 0.95, 0.82) * pow(max(dot(r, sol), 0.0), 90.0) * 1.4;
	float espuma = smoothstep(0.80, 1.0, margem + onda * 0.55) + (COLOR.r > 0.5 ? smoothstep(0.60, 0.80, a * b * 2.1) * 0.55 : 0.0) + COLOR.g * smoothstep(0.62, 0.80, a) * 0.5;
	cor = mix(cor, vec3(0.80, 0.94, 0.92), clamp(espuma, 0.0, 1.0) * 0.55);
	cor = filme(cor);
	ALBEDO = mix(cor * 12.92, 1.055 * pow(max(cor, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), cor));
}
