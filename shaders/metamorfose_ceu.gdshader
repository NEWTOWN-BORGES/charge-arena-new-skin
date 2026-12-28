shader_type spatial;
// O céu por trás de quem se transforma no hangar (scripts/presentation/metamorfose_mundo.gd): azul a sério, o sol a espreitar e castelos
// de nuvens de fundo direito. Só se vê a parte da frente: o desenho é feito em ângulos à volta do robô.
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 baixo = vec3(1.0, 0.95, 0.92);
uniform vec3 alto = vec3(0.31, 0.71, 0.95);
uniform vec3 sol = vec3(-0.22, 0.30, -0.93);
uniform vec3 sol_cor = vec3(1.0, 0.92, 0.70);
uniform vec3 clara = vec3(1.0, 0.98, 0.97);
uniform vec3 sombra = vec3(0.90, 0.78, 0.88);
uniform float cheio = 0.0;                      // mais nuvens (positivo) ou menos
varying vec3 way;

void vertex() {
	way = VERTEX;
}

float monte(vec2 p) {
	return texture(ruido, p * 0.42).r * 0.58 + texture(ruido, p * 0.97 + 0.31).r * 0.27 + texture(ruido, p * 2.30 + 0.72).r * 0.15;
}

void fragment() {
	vec3 d = normalize(way);
	float az = atan(d.x, -d.z);
	float h = asin(clamp(d.y, -1.0, 1.0));
	float s = max(dot(d, normalize(sol)), 0.0);
	vec3 c = mix(baixo, alto, smoothstep(-0.03, 0.30, h));
	c += sol_cor * (pow(s, 26.0) * 0.30 + pow(s, 420.0) * 0.55);
	for (int k = 0; k < 2; k++) {
		// Primeiro as altas, desfiadas; depois os castelos, que assentam numa linha perto do horizonte.
		float chao = k == 0 ? 0.235 : 0.045;
		float teto = k == 0 ? 0.13 : 0.17;
		float grande = k == 0 ? 3.4 : 4.6;
		vec2 p = vec2(az * grande + TIME * (k == 0 ? 0.0022 : 0.0012) + float(k) * 3.7, (h - chao) * grande * 1.35);
		float n = monte(p);
		float sobe = (h - chao) / teto;
		float lim = 0.625 - cheio + 0.15 * max(sobe, 0.0) + (k == 0 ? 0.05 : 0.0);
		float ha = smoothstep(lim, lim + (k == 0 ? 0.10 : 0.045), n) * smoothstep(-0.10, 0.10, sobe + (n - 0.5) * 0.5);
		float luz = clamp(0.52 + (n - monte(p + vec2(-0.045, 0.060))) * 3.6 + sobe * 0.34, 0.0, 1.0);
		c = mix(c, mix(sombra, clara, smoothstep(0.15, 0.80, luz)) + sol_cor * pow(s, 14.0) * 0.12, ha * (k == 0 ? 0.70 : 0.96));
	}
	ALBEDO = mix(c, baixo, exp(-max(h, 0.0) * 34.0) * 0.55);
}
