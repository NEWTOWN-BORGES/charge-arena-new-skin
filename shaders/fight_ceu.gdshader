shader_type spatial;
// O céu por cima do estádio: azul, com nuvens a passar devagar e o brilho do sol.
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 sol = vec3(0.45, 0.62, 0.42);
uniform float noite = 0.0;
uniform vec4 clima = vec4(1.0, 1.0, 1.0, 0.0);      // quanto o céu já é o de quem se transformou (fight_forms.gd)
uniform vec3 ceu_a = vec3(1.0, 0.85, 0.76);
uniform vec3 ceu_b = vec3(1.0, 0.62, 0.77);
uniform vec4 corte = vec4(0.0);                     // com dois mundos o céu também se parte: a fronteira do chão continua por ele acima
uniform vec3 ceu_c = vec3(1.0);
uniform vec3 ceu_d = vec3(1.0);
varying vec2 onde;
varying vec3 way;

void vertex() {
	onde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	way = VERTEX;
}

void fragment() {
	vec3 d = normalize(way);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(vec3(0.80, 0.90, 0.97), vec3(0.28, 0.60, 0.95), smoothstep(0.0, 0.34, h));
	c = mix(c, vec3(0.10, 0.36, 0.82), smoothstep(0.28, 1.0, h));
	vec2 p = d.xz / (h + 0.20);
	float n = texture(ruido, p * 0.050 + TIME * 0.0009).r * 0.55 + texture(ruido, p * 0.13 - TIME * 0.0012).r * 0.30 + texture(ruido, p * 0.34).g * 0.15;
	float alto = texture(ruido, p * 0.050 + TIME * 0.0009 + sol.xz * 0.018).r;
	float nuvem = smoothstep(0.50, 0.66, n) * smoothstep(0.02, 0.16, h);
	c = mix(c, mix(vec3(0.78, 0.85, 0.94), vec3(1.0, 0.99, 0.96), clamp(0.6 + (n - alto) * 2.2, 0.0, 1.0)), nuvem * 0.92);
	float s = max(dot(d, normalize(sol)), 0.0);
	c += vec3(1.0, 0.86, 0.60) * (pow(s, 700.0) * 2.0 + pow(s, 24.0) * 0.22);
	vec3 seu = mix(ceu_a, ceu_b, smoothstep(0.0, 0.60, d.y));
	if (corte.w != 0.0) {
		float lado = dot(onde, corte.xy) - corte.z + (texture(ruido, d.xz * 0.9 + d.y * 0.7 + TIME * 0.004).r - 0.5) * length(onde) * 0.34;
		float beira = length(onde) * 0.05 + 0.6;
		seu = mix(mix(ceu_c, ceu_d, smoothstep(0.0, 0.60, d.y)), seu, smoothstep(-beira, beira, lado));
	}
	c = mix(c, seu * (0.66 + 0.44 * dot(c, vec3(0.3, 0.6, 0.1))), min(clima.a * 1.9, 0.94));
	c = mix(c, vec3(0.05, 0.05, 0.16), noite * 0.80);
	ALBEDO = c;
}
