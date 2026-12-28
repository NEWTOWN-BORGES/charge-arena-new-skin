shader_type spatial;
// O céu do navio: a tarde a cair, quente do lado do sol e lilás do outro, com as nuvens pintadas (tools/blender/ceu_navio.py) a andar devagar.
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D nuvens : filter_linear, repeat_enable;      // a cor (a dividir por 1,6) e, no alfa, quanto tapam
uniform float tem_nuvens = 0.0;
uniform vec2 faixa = vec2(-0.035, 0.80);                      // que alturas (seno) a imagem cobre
uniform vec3 sol = vec3(0.65, 0.55, 0.53);
uniform float noite = 0.0;
uniform vec4 clima = vec4(1.0, 1.0, 1.0, 0.0);      // quanto o céu já é o de quem se transformou (fight_forms.gd)
uniform vec3 ceu_a = vec3(1.0, 0.85, 0.76);
uniform vec3 ceu_b = vec3(1.0, 0.62, 0.77);
uniform vec4 corte = vec4(0.0);                     // com dois mundos o céu também se parte: a fronteira do chão continua por ele acima
uniform vec3 ceu_c = vec3(1.0);
uniform vec3 ceu_d = vec3(1.0);
varying vec2 onde;
varying vec3 way;

vec3 ceu(vec3 d) {
	float h = max(d.y, 0.0);
	float perto = max(dot(normalize(d.xz + vec2(1e-4)), normalize(sol.xz)), 0.0);
	vec3 c = mix(mix(vec3(0.80, 0.50, 0.38), vec3(1.05, 0.62, 0.26), perto * perto), vec3(0.42, 0.58, 0.78), smoothstep(0.0, 0.34, h));
	return mix(c, vec3(0.09, 0.27, 0.60), smoothstep(0.25, 0.95, h));
}

void vertex() {
	onde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	way = VERTEX;
}

void fragment() {
	vec3 d = normalize(way);
	vec3 c = ceu(d);
	float s = max(dot(d, normalize(sol)), 0.0);
	c += vec3(1.0, 0.62, 0.28) * (pow(s, 7.0) * 0.20 + pow(s, 48.0) * 0.40) + vec3(1.0, 0.90, 0.66) * smoothstep(0.99935, 0.99965, s) * 3.0;
	if (tem_nuvens > 0.5) {
		float volta = atan(d.x, -d.z) / 6.283185 + TIME * 0.00012;
		float alto = (d.y - faixa.x) / (faixa.y - faixa.x);
		if (alto > 0.0 && alto < 1.0) {
			vec4 n = textureLod(nuvens, vec2(volta, 1.0 - alto), 0.0);
			vec3 cor = mix(n.rgb / 12.92, pow((n.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), n.rgb)) * 1.6;
			c = mix(c, cor, n.a);
		}
	}
	vec3 seu = mix(ceu_a, ceu_b, smoothstep(0.0, 0.60, d.y));
	if (corte.w != 0.0) {
		float lado = dot(onde, corte.xy) - corte.z + (sin(d.y * 23.0 + TIME * 0.3) * 0.5 + sin(d.y * 51.0 - TIME * 0.2) * 0.28) * length(onde) * 0.06;
		float beira = length(onde) * 0.05 + 0.6;
		seu = mix(mix(ceu_c, ceu_d, smoothstep(0.0, 0.60, d.y)), seu, smoothstep(-beira, beira, lado));
	}
	c = mix(c, pow(seu, vec3(2.2)) * (0.70 + 0.55 * dot(c, vec3(0.3, 0.6, 0.1))), min(clima.a * 1.9, 0.94));
	c *= 1.0 - 0.80 * noite;
	c = c / (1.0 + dot(c, vec3(0.2126, 0.7152, 0.0722)) * 0.20);
	ALBEDO = mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}
