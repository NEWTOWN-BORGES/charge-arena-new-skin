shader_type spatial;
// O ferro branco da cobertura da ESTUFA VIVA: contra o céu, a face de baixo fica na sombra e a de cima apanha o dia.
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
varying vec3 at;
varying vec3 cara;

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
	cara = NORMAL;
}

void fragment() {
	vec3 n = normalize(cara);
	float dia = 0.60 + 0.22 * n.y + 0.14 * dot(n, vec3(-0.4, 0.3, 0.6));
	vec3 cor = mix(vec3(0.36, 0.50, 0.48), vec3(2.1, 2.15, 2.05), clamp(dia, 0.0, 1.0));
	float d = length(at - CAMERA_POSITION_WORLD);
	cor = mix(cor, vec3(0.74, 0.86, 0.79), smoothstep(38.0, 120.0, d) * 0.25);
	cor = filme(cor);
	ALBEDO = mix(cor * 12.92, 1.055 * pow(max(cor, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), cor));
}
