shader_type spatial;
// A terra até ao horizonte no mundo de quem se transforma no hangar (scripts/presentation/metamorfose_mundo.gd): 0 = colinas com campos
// de flores às manchas; 2 = o mar de nuvens; 3 = o mar a sério, raso ao pé dele e azul ao largo; 1 = a planície acesa de quem ainda não tem mundo seu. Ao longe perde-se na cor do céu.
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform int estilo = 0;
uniform vec3 cor_a = vec3(0.52, 0.72, 0.38);
uniform vec3 cor_b = vec3(0.70, 0.85, 0.51);
uniform vec3 cor_c = vec3(1.0, 0.88, 0.56);
uniform vec3 cor_d = vec3(1.0, 0.66, 0.82);
uniform vec3 ar = vec3(1.0, 0.93, 0.94);
uniform vec3 sol = vec3(-0.45, 0.60, -0.30);
varying vec3 w;
varying vec3 vira;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vira = NORMAL;
	if (estilo == 2) {
		// As nuvens respiram e passam devagar.
		VERTEX.y += (sin(TIME * 0.35 + w.x * 0.35) + sin(TIME * 0.27 + w.z * 0.42)) * 0.10 * smoothstep(8.0, 16.0, length(w.xz));
	} else if (estilo == 3) {
		VERTEX.y += (sin(TIME * 0.9 + w.x * 0.42 + w.z * 0.20) + sin(TIME * 0.65 - w.z * 0.50)) * 0.11 * smoothstep(5.0, 15.0, length(w.xz));
	}
}

void fragment() {
	float d = length(w.xz);
	vec4 n = texture(ruido, w.xz * 0.021);
	vec4 m = texture(ruido, w.xz * 0.115);
	float luz = dot(normalize(vira), normalize(sol));
	vec3 c;
	if (estilo == 0) {
		c = mix(cor_a, cor_b, smoothstep(0.30, 0.70, n.g * 0.5 + m.r * 0.5));
		// Os campos de flores: manchas compridas, cada uma da sua cor, com o recorte miúdo de quem está cheio delas.
		float campo = smoothstep(0.555, 0.595, n.r * 0.72 + m.b * 0.28);
		float faixa = fract((w.x * 0.9 + w.z * 0.42 + n.r * 5.0) * 0.17) * 3.0;
		vec3 flor = faixa < 1.0 ? cor_d : (faixa < 2.0 ? vec3(1.0, 0.95, 0.97) : cor_c);
		c = mix(c, flor * (0.86 + 0.20 * m.a), campo * smoothstep(0.02, 0.22, abs(fract(faixa) - 0.5) * -1.0 + 0.5) * 0.92 * smoothstep(8.0, 14.0, d));
		c *= 0.56 + 0.60 * luz;
	} else if (estilo == 2) {
		float claro = luz * 0.95 - 0.06 + (m.r - 0.58) * 0.40 + w.y * 0.03;
		c = mix(vec3(0.42, 0.60, 0.96), cor_b, smoothstep(0.24, 0.82, claro));
		c = mix(c, cor_c, smoothstep(0.80, 1.05, claro) * 0.60);
	} else if (estilo == 3) {
		float largo = smoothstep(5.0, 34.0, d);
		vec2 corre = vec2(TIME * 0.0060, TIME * 0.0095);
		float a1 = texture(ruido, w.xz * 0.055 + corre).r;
		float a2 = texture(ruido, w.zx * 0.055 - corre * 1.4).r;
		float rede = pow(clamp(1.0 - abs(a1 - a2) * 5.2, 0.0, 1.0), 4.0);
		c = mix(mix(cor_a, cor_b, a1 * 0.7), mix(vec3(0.07, 0.46, 0.74), vec3(0.16, 0.66, 0.82), a2), largo);
		c = mix(c, vec3(0.93, 1.0, 0.98), rede * mix(0.55, 0.22, largo));
		// As vagas: mais claras no alto, com carneirinhos de espuma; e a estrada de luz por baixo do sol.
		c *= 0.80 + 0.34 * luz;
		c = mix(c, vec3(1.0), smoothstep(0.62, 0.72, texture(ruido, w.xz * vec2(0.05, 0.13) + vec2(TIME * 0.010, 0.0)).b) * smoothstep(0.25, 1.1, w.y + 0.25) * 0.85);
		float rota = abs(dot(normalize(w.xz), normalize(vec2(sol.z, -sol.x))));
		c = mix(c, cor_d, smoothstep(0.30, 0.0, rota) * step(0.0, dot(w.xz, sol.xz)) * smoothstep(0.52, 0.66, texture(ruido, w.xz * vec2(0.09, 0.30) + corre * 5.0).g) * smoothstep(9.0, 22.0, d) * 0.9);
	} else {
		c = mix(cor_a, cor_b, 0.25 + 0.35 * m.r) * (0.75 + 0.30 * luz);
	}
	ALBEDO = mix(c, ar, 1.0 - exp(-max(d - 9.0, 0.0) * 0.0078));
}
