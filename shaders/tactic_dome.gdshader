shader_type spatial;
// O céu visto de dentro da ESTUFA: o degradê e as nuvens lá fora, o arvoredo no horizonte e, por cima de tudo, a cúpula de vidro
// (uma esfera de ferro branco desenhada aqui, com a perspetiva certa de onde se olha; sem transparências).
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 alto : source_color = vec3(0.31, 0.62, 0.86);
uniform vec3 meio : source_color = vec3(0.56, 0.79, 0.93);
uniform vec3 baixo : source_color = vec3(0.87, 0.94, 0.91);
uniform vec3 mata : source_color = vec3(0.34, 0.52, 0.34);
uniform vec3 ferro : source_color = vec3(0.94, 0.97, 0.94);
uniform vec3 vidro : source_color = vec3(0.72, 0.92, 0.84);
uniform vec3 sol = vec3(-0.42, 0.52, 0.74);
uniform vec3 centro = vec3(0.0, -12.0, 0.0);
uniform float raio = 62.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 dir;

void vertex() {
	dir = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
}

void fragment() {
	vec3 d = normalize(dir);
	float h = d.y;
	vec3 c = mix(baixo, meio, smoothstep(0.0, 0.22, h));
	c = mix(c, alto, smoothstep(0.18, 0.75, h));
	float ao_sol = max(dot(d, normalize(sol)), 0.0);
	c += vec3(1.0, 0.93, 0.78) * (pow(ao_sol, 8.0) * 0.12 + pow(ao_sol, 90.0) * 0.4);
	if (h > 0.02) {
		vec2 p = d.xz / (h + 0.16) * 0.085 + vec2(TIME * 0.0012, TIME * 0.0005);
		float n = texture(ruido, p).r * 0.56 + texture(ruido, p * 2.7 + 0.31).g * 0.29 + texture(ruido, p * 6.9 + 0.67).b * 0.15;
		c = mix(c, vec3(1.0), smoothstep(0.52, 0.68, n) * smoothstep(0.02, 0.18, h) * 0.75);
	}
	vec2 volta = normalize(d.xz + 0.00001);
	float copas = texture(ruido, volta * 5.0).r * 0.7 + texture(ruido, volta * 17.0).g * 0.3;
	float topo = 0.04 + copas * 0.13;
	float borda = max(fwidth(h), 0.001);
	vec3 arvores = mix(mata * mix(0.8, 1.2, texture(ruido, volta * 23.0 + h * 3.0).b), baixo, 0.32);
	c = mix(c, arvores, smoothstep(borda, -borda, h - topo));
	// A cúpula: onde o olhar sai da esfera.
	vec3 o = CAMERA_POSITION_WORLD - centro;
	float b = dot(o, d);
	float q = b * b - dot(o, o) + raio * raio;
	if (q > 0.0) {
		vec3 p = o + d * (sqrt(q) - b);
		if (p.y + centro.y > -1.0) {
			float px = length(fwidth(p));
			float el = asin(clamp(p.y / raio, -1.0, 1.0));
			float anel = cos(el) * raio;
			float az = atan(p.x, p.z);
			vec2 g = vec2(az * 24.0 / TAU, el * 9.0 / (PI * 0.5));
			vec2 passo = vec2(TAU / 24.0 * anel, PI * 0.5 / 9.0 * raio);      // o tamanho de cada vidro em metros
			float am = abs(fract(g.x + 0.5) - 0.5) * passo.x;
			float ae = abs(fract(g.y + 0.5) - 0.5) * passo.y;
			float par_fila = mod(floor(g.y), 2.0) < 1.0 ? 1.0 : -1.0;
			float ad = abs(fract(g.x - par_fila * g.y + 0.5) - 0.5) * min(passo.x, passo.y) * 0.75;
			float meridianos = anel > 4.0 ? 1.0 - smoothstep(0.17, 0.17 + px, am) : 0.0;
			float paralelos = 1.0 - smoothstep(0.14, 0.14 + px, ae);
			float diagonais = anel > 9.0 ? (1.0 - smoothstep(0.05, 0.05 + px, ad)) * 0.65 : 0.0;
			float oculo = 1.0 - smoothstep(0.35, 0.35 + px, abs(anel - 5.0));
			float linha = max(max(meridianos, paralelos), max(diagonais, oculo));
			c = mix(c, vidro, 0.12 + 0.10 * smoothstep(0.55, 0.9, texture(ruido, vec2(az * 0.6, el * 1.7)).r));
			c = mix(c, ferro * (0.82 + 0.3 * ao_sol), linha);
		}
	}
	ALBEDO = c;
}
