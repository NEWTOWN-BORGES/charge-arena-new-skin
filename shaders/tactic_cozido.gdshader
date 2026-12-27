shader_type spatial;
// O que tem a luz do Cycles cozida na ESTUFA VIVA (tools/blender/estufa_viva.py): a obra, as casas e as peças que se repetem.
// Nas cores dos vértices: R = luz própria, G = quanto abana ao vento. (tactic_map.gd troca cull_disabled por cull_back no que é maciço.)
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D luz : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grao : filter_linear_mipmap, repeat_enable;
uniform float ganho = 1.0;
uniform float grao_forca = 0.10;
uniform float vento = 0.10;
uniform float variado = 0.0;      // o tom muda de peça para peça (as plantas)
uniform vec3 ar = vec3(0.74, 0.86, 0.79);
uniform vec4 clarao[2];
uniform vec3 clarao_cor[2];
varying vec3 at;
varying vec3 cara;
varying float nevoa;
varying float tom;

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

float acaso(vec2 p) {
	return fract(sin(dot(p, vec2(41.31, 289.17))) * 4375.85);
}

// O desenho das superfícies grandes, em metros: 1 pedra em fiadas, 2 tábuas ao alto, 3 tijoleira, 4 soalho, 5 tijolo no chão,
// 6 chapa de ferro. Devolve quanto clareia ou escurece; ao longe apaga-se, para não tremer.
float desenho(int tipo, vec3 p, vec3 n) {
	vec2 q;
	if (abs(n.y) > 0.6) {
		q = p.xz;
	} else {
		vec2 t = normalize(vec2(n.z, -n.x) + vec2(1e-5));
		q = vec2(dot(t, p.xz), p.y);
	}
	vec2 lado = vec2(0.52, 0.26);
	float junta = 0.011;
	float funda = 0.62;
	float roda = 0.5;
	if (tipo == 2) { lado = vec2(0.17, 3.0); junta = 0.006; funda = 0.60; roda = 0.0; q.y += acaso(vec2(floor(q.x / 0.17), 3.0)) * 3.0; }
	else if (tipo == 3) { lado = vec2(0.42); junta = 0.010; funda = 1.30; roda = 0.0; }
	else if (tipo == 4) { lado = vec2(2.6, 0.19); junta = 0.006; funda = 0.52; roda = 0.37; }
	else if (tipo == 5) { lado = vec2(0.40, 0.20); junta = 0.008; funda = 0.66; }
	else if (tipo == 6) { lado = vec2(1.2); junta = 0.010; funda = 0.60; roda = 0.0; }
	float fila = floor(q.y / lado.y);
	q.x += lado.x * fract(fila * roda);
	vec2 c = vec2(floor(q.x / lado.x), fila);
	vec2 f = fract(q / lado);
	vec2 e = min(f, 1.0 - f) * lado;
	float w = max(fwidth(q.x), fwidth(q.y));
	float perto = 1.0 - smoothstep(0.035, 0.11, w);
	float d = min(e.x, e.y);
	float linha = smoothstep(junta * 0.45, junta + w * 1.2, d);
	float claro = 0.89 + 0.20 * acaso(c + 0.37);
	// A aresta de cima apanha luz, a de baixo faz sombra.
	float aresta = smoothstep(0.035, 0.0, e.y) * (f.y > 0.5 ? 0.09 : -0.08);
	if (tipo == 2 || tipo == 4) {
		vec2 v = tipo == 2 ? vec2(p.y * 0.23, q.x * 3.1) : vec2(q.x * 0.21, q.y * 3.1);
		claro *= 0.86 + 0.28 * texture(grao, v + acaso(c) * 5.0).g;
		aresta = 0.0;
	} else if (tipo == 6) {
		vec2 g = fract(vec2(q.x + q.y, q.x - q.y) * 7.0) - 0.5;
		claro = 0.98 + 0.13 * smoothstep(0.24, 0.10, abs(g.x) + 0.35 * abs(g.y));
	}
	return mix(1.0, mix(funda, claro + aresta, linha), perto);
}

void vertex() {
	vec3 sitio = MODEL_MATRIX[3].xyz;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cara = normalize(mat3(MODEL_MATRIX) * NORMAL);
	tom = 1.0 + variado * (fract(sin(dot(sitio.xz, vec2(12.9898, 78.233))) * 43758.5453) - 0.5);
	if (COLOR.g > 0.001) {
		float f = TIME * 1.25 + sitio.x * 0.35 + sitio.z * 0.27;
		vec3 sopro = vec3(sin(f) + 0.45 * sin(f * 2.3 + at.y * 1.7), 0.35 * sin(f * 1.7 + at.x * 2.1), cos(f * 0.83) + 0.45 * sin(f * 2.9 + at.z * 1.9));
		VERTEX += (inverse(MODEL_MATRIX) * vec4(sopro * COLOR.g * vento, 0.0)).xyz;
	}
	nevoa = smoothstep(22.0, 105.0, length(at - CAMERA_POSITION_WORLD)) * 0.34;
}

void fragment() {
	vec3 light = decode(texture(luz, UV).rgb) * 2.0 * ganho * mix(tom, 1.0, COLOR.r);
	vec3 n = abs(cara);
	vec2 p = n.y > n.x && n.y > n.z ? at.xz : (n.x > n.z ? at.zy : at.xy);
	float g = texture(grao, p * 1.7).r * 0.6 + texture(grao, p * 5.3).g * 0.4;
	light *= mix(mix(1.0 - grao_forca, 1.0 + grao_forca, g), 1.0, COLOR.r);
	int tipo = int(COLOR.b * 10.0 + 0.5);
	if (tipo > 0) {
		light *= desenho(tipo, at, cara);
	}
	for (int k = 0; k < 2; k++) {
		vec3 way = clarao[k].xyz - at;
		float d = length(way);
		float near = clamp(1.0 - d / clarao[k].w, 0.0, 1.0);
		light += clarao_cor[k] * near * near * (0.35 + 0.65 * max(dot(cara, way / max(d, 0.001)), 0.0)) * (0.25 + light);
	}
	light = mix(light, ar, nevoa);
	light = filme(light);
	ALBEDO = mix(light * 12.92, 1.055 * pow(max(light, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), light));
}
