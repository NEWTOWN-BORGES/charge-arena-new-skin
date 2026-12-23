shader_type spatial;
// O céu à volta de uma arena na versão para PC (pc_look.gd, world_around): vê-se de dentro dela, em 3.ª pessoa, e vira-se com a
// câmara. Um degradê com as cores do tema, o sol, nuvens, estrelas e, no horizonte, as serras.
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 alto : source_color = vec3(0.2, 0.5, 0.85);
uniform vec3 meio : source_color = vec3(0.5, 0.75, 0.9);
uniform vec3 baixo : source_color = vec3(0.85, 0.92, 0.95);
uniform float estrelas = 0.0;
uniform float nuvens = 0.8;
uniform vec3 nuvem : source_color = vec3(1.0);
uniform vec3 nuvem_sombra : source_color = vec3(0.70, 0.78, 0.88);
uniform vec3 sol = vec3(0.35, 0.42, -0.84);
uniform vec3 sol_cor : source_color = vec3(1.0, 0.93, 0.80);
uniform float sol_forca = 1.0;
// As serras ao longe e os montes à frente delas: a cor e a altura (0 = não há).
uniform vec3 serra : source_color = vec3(0.5, 0.65, 0.75);
uniform float serra_alta = 0.0;
uniform vec3 monte : source_color = vec3(0.4, 0.6, 0.4);
uniform float monte_alto = 0.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 dir;

void vertex() {
	dir = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
}

float crista(vec2 em_volta, float passo, float outro) {
	vec2 p = em_volta * passo + outro;
	return textureLod(ruido, p * 0.11, 0.0).r * 0.60 + textureLod(ruido, p * 0.31, 0.0).g * 0.28 + textureLod(ruido, p * 0.90, 0.0).b * 0.12;
}

float dado(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float estrela(vec3 d, float malha, float raras) {
	vec3 q = d * malha;
	vec3 c = floor(q);
	vec3 fora = (vec3(dado(c + 1.3), dado(c + 5.1), dado(c + 9.7)) - 0.5) * 0.6;
	return step(raras, dado(c)) * smoothstep(0.17, 0.02, length(q - c - 0.5 - fora)) * (0.35 + 0.65 * dado(c + 3.3));
}

void fragment() {
	vec3 d = normalize(dir);
	float h = d.y;
	vec3 c = mix(baixo, meio, smoothstep(-0.01, 0.20, h));
	c = mix(c, alto, smoothstep(0.14, 0.72, h));
	float ao_sol = max(dot(d, normalize(sol)), 0.0);
	c += sol_cor * (pow(ao_sol, 8.0) * 0.10 + pow(ao_sol, 60.0) * 0.22) * sol_forca;
	c = mix(c, vec3(1.0, 0.97, 0.9) * 6.0, smoothstep(0.99930, 0.99965, ao_sol) * min(sol_forca, 1.0));
	if (estrelas > 0.0) {
		c += (estrela(d, 95.0, 0.90) * 0.8 + estrela(d, 47.0, 0.955) * 1.8) * vec3(0.92, 0.95, 1.0) * estrelas * smoothstep(0.0, 0.25, h);
	}
	if (nuvens > 0.0 && h > 0.01) {
		// Um teto de nuvens visto de baixo: ao longe, junto ao horizonte, ficam mais apertadas e perdem-se na névoa.
		vec2 p = d.xz / (h + 0.16) * 0.085 + vec2(TIME * 0.0012, TIME * 0.0005);
		float n = texture(ruido, p).r * 0.56 + texture(ruido, p * 2.7 + 0.31).g * 0.29 + texture(ruido, p * 6.9 + 0.67).b * 0.15;
		vec2 para_o_sol = normalize(sol.xz + 0.0001) * 0.012;
		float m = texture(ruido, p + para_o_sol).r * 0.56 + texture(ruido, (p + para_o_sol) * 2.7 + 0.31).g * 0.29 + 0.075;
		float corpo = smoothstep(0.52, 0.66, n);
		float luz = clamp(0.62 + (n - m) * 4.0, 0.0, 1.0);
		vec3 branco = mix(nuvem_sombra, nuvem, luz) * (1.0 + pow(ao_sol, 6.0) * 0.35 * sol_forca);
		c = mix(c, branco, corpo * smoothstep(0.02, 0.16, h) * nuvens);
	}
	vec2 em_volta = normalize(d.xz + 0.00001);
	if (serra_alta > 0.0) {
		float topo = serra_alta * (0.25 + 1.5 * max(crista(em_volta, 3.1, 0.3) - 0.28, 0.0));
		float borda = max(fwidth(h), 0.0008);
		vec3 longe = mix(serra, baixo, 0.45 - 0.30 * clamp(h / max(topo, 0.001), 0.0, 1.0));
		c = mix(c, longe, smoothstep(borda, -borda, h - topo));
	}
	if (monte_alto > 0.0) {
		float topo = monte_alto * (0.30 + 1.3 * max(crista(em_volta, 7.7, 4.1) - 0.25, 0.0));
		float borda = max(fwidth(h), 0.0008);
		vec3 perto = mix(monte, baixo, 0.34 - 0.24 * clamp(h / max(topo, 0.001), 0.0, 1.0));
		c = mix(c, perto, smoothstep(borda, -borda, h - topo));
	}
	ALBEDO = c;
}
