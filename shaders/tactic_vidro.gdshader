shader_type spatial;
// O vidro da cobertura e da cúpula da ESTUFA VIVA: não é transparente, desenha ele próprio o céu que está por trás (as nuvens a
// passar e o clarão do sol), com o caiado de cada vidro, a sujidade das bordas e os caixilhos finos. UV = o vidro, COLOR.r = o seu tom.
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

vec3 decode(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 way = normalize(at - CAMERA_POSITION_WORLD);
	float alto = max(way.y, 0.0);
	vec3 ceu = mix(vec3(0.62, 0.86, 0.98), vec3(0.13, 0.40, 0.88), smoothstep(0.02, 0.80, alto));
	vec2 q = way.xz / (alto + 0.22);
	float n = texture(ruido, q * 0.021 + vec2(TIME * 0.0006, 0.0)).r * 0.70 + texture(ruido, q * 0.058 + vec2(TIME * 0.0010, 0.31)).r * 0.30;
	float nuvem = smoothstep(0.585, 0.70, n) * smoothstep(0.0, 0.18, alto);
	ceu = mix(ceu, mix(vec3(0.95, 1.08, 1.14), vec3(1.60), smoothstep(0.60, 0.76, n)), nuvem * 0.92);
	float s = max(dot(way, sol), 0.0);
	ceu += vec3(1.0, 0.90, 0.70) * (pow(s, 180.0) * 1.3 + pow(s, 14.0) * 0.20);
	// O caiado: cada vidro à sua maneira, mais nas bordas.
	vec2 e = min(UV, 1.0 - UV);
	float beira = 1.0 - smoothstep(0.0, 0.16, min(e.x, e.y));
	float mancha = texture(ruido, UV * 0.31 + COLOR.r * 7.0).b;
	float cal = 0.05 + 0.16 * COLOR.r + 0.26 * beira + 0.16 * smoothstep(0.45, 0.8, mancha);
	vec3 cor = mix(ceu, vec3(0.92, 1.12, 1.04), clamp(cal, 0.0, 0.8));
	// Um caixilho fino a meio de cada vão.
	float w = fwidth(UV.x) * 0.8 + 0.010;
	float fio = 1.0 - smoothstep(w * 0.5, w, abs(UV.x - 0.5));
	cor = mix(cor, vec3(0.70, 0.84, 0.82), fio * 0.55);
	cor = filme(cor);
	ALBEDO = mix(cor * 12.92, 1.055 * pow(max(cor, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), cor));
}
