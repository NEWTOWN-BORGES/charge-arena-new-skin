shader_type spatial;
// O que tem a luz do Cycles cozida na ESTUFA VIVA (tools/blender/estufa_viva.py): a obra, as casas e as peças que se repetem.
// Nas cores dos vértices: R = luz própria, G = quanto abana ao vento. (tactic_map.gd troca cull_disabled por cull_back no que é maciço.)
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D luz : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grao : filter_linear_mipmap, repeat_enable;
uniform sampler2D vultos : filter_linear_mipmap, repeat_enable;      // as plantas por trás dos vidros
uniform float ganho = 1.0;
uniform float grao_forca = 0.10;
uniform float vento = 0.10;
uniform float variado = 0.0;      // o tom muda de peça para peça (as plantas)
uniform vec3 ar = vec3(0.74, 0.86, 0.79);
uniform vec3 sol = vec3(0.35, 0.80, 0.48);
uniform int fino = 2;             // quanto detalhe: 2 nos telemóveis de topo e no PC, 1 no A15
uniform vec4 clarao[2];
uniform vec3 clarao_cor[2];
uniform float expo = 1.0;
uniform float forca = 1.22;
uniform float viva = 1.05;
varying vec3 at;
varying vec3 cara;
varying float nevoa;
varying float tom;

// A curva do Blender (AgX, contraste médio-alto), para o jogo sair com as cores dos desenhos do mapa.
vec3 filme(vec3 c) {
	c = mat3(vec3(0.8425, 0.0423, 0.0424), vec3(0.0784, 0.8785, 0.0784), vec3(0.0792, 0.0792, 0.8791)) * max(c * expo, vec3(1e-6));
	c = clamp((log2(c) + 12.47393) / 16.5, vec3(0.0), vec3(1.0));
	vec3 c2 = c * c;
	vec3 c4 = c2 * c2;
	c = 15.5 * c4 * c2 - 40.14 * c4 * c + 31.96 * c4 - 6.868 * c2 * c + 0.4298 * c2 + 0.1191 * c - 0.00232;
	c = pow(max(c, vec3(0.0)), vec3(forca));
	c = mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, viva);
	c = mat3(vec3(1.1969, -0.0529, -0.0530), vec3(-0.0980, 1.1519, -0.0980), vec3(-0.0990, -0.0990, 1.1511)) * c;
	return clamp(c, vec3(0.0), vec3(1.0));
}

// O ambiente do jogo ainda passa a sua curva por cima: dá-se-lhe o que, depois dela, fica como se quer (tools/fps/curva_ecra.gd).
vec3 ecra(vec3 y) {
	vec3 a = max((y - 0.5) * 2.0, vec3(0.0));
	return (0.10 + 0.73 * y + 0.87 * a * a * a) * smoothstep(vec3(0.0), vec3(0.03), y);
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
	float junta = 0.013;
	float funda = 0.55;
	float roda = 0.5;
	if (tipo == 2) { lado = vec2(0.17, 3.0); junta = 0.007; funda = 0.40; roda = 0.0; q.y += acaso(vec2(floor(q.x / 0.17), 3.0)) * 3.0; }
	else if (tipo == 3) { lado = vec2(0.42); junta = 0.010; funda = 1.30; roda = 0.0; }
	else if (tipo == 4) { lado = vec2(2.6, 0.19); junta = 0.007; funda = 0.36; roda = 0.37; }
	else if (tipo == 5) { lado = vec2(0.40, 0.20); junta = 0.009; funda = 0.46; }
	else if (tipo == 6) { lado = vec2(1.2); junta = 0.012; funda = 0.40; roda = 0.0; }
	float fila = floor(q.y / lado.y);
	q.x += lado.x * fract(fila * roda);
	vec2 c = vec2(floor(q.x / lado.x), fila);
	vec2 f = fract(q / lado);
	vec2 e = min(f, 1.0 - f) * lado;
	float w = max(fwidth(q.x), fwidth(q.y));
	float perto = 1.0 - smoothstep(0.035, 0.11, w);
	float d = min(e.x, e.y);
	float linha = smoothstep(junta * 0.45, junta + w * 1.2, d);
	float claro = 0.91 + 0.17 * acaso(c + 0.37);
	// A aresta de cima apanha luz, a de baixo faz sombra; e cada pedra tem a sua cara, picada e com veios.
	float aresta = smoothstep(0.030, 0.0, e.y) * (f.y > 0.5 ? 0.13 : -0.11) + smoothstep(0.026, 0.0, e.x) * (f.x > 0.5 ? -0.05 : 0.06);
	if (tipo == 1 || tipo == 5) {
		vec2 v = q * 1.9 + acaso(c) * 7.0;
		claro *= 0.90 + 0.13 * texture(grao, v).r + 0.08 * texture(grao, v * 3.7).g;
	}
	if (tipo == 2 || tipo == 4) {
		vec2 v = tipo == 2 ? vec2(p.y * 0.23, q.x * 3.1) : vec2(q.x * 0.21, q.y * 3.1);
		float veio = texture(grao, v + acaso(c) * 5.0).g;
		claro *= 0.76 + 0.40 * veio + 0.12 * smoothstep(0.35, 0.30, abs(fract(veio * 5.0) - 0.5));
		aresta = smoothstep(0.012, 0.0, e.x) * (f.x > 0.5 ? -0.14 : 0.16);
	} else if (tipo == 6) {
		vec2 g = fract(vec2(q.x + q.y, q.x - q.y) * 7.0) - 0.5;
		claro = 0.98 + 0.13 * smoothstep(0.24, 0.10, abs(g.x) + 0.35 * abs(g.y));
	}
	return mix(1.0, mix(funda, claro + aresta, linha), perto);
}

// Os vidros dos painéis: menta e limpos, com a cal muito leve, uma sugestão das plantas que estão do outro lado (mexe-se com quem
// anda) e o reflexo da cúpula quando se olham de lado.
vec3 vidro(vec3 c, vec3 p, vec3 n, vec3 olha) {
	vec2 t = normalize(vec2(n.z, -n.x) + vec2(1e-5));
	vec3 a = p + olha * (1.1 / max(-dot(olha, n), 0.2));
	float planta = texture(vultos, vec2(dot(t, a.xz) / 12.0 + 0.37, 1.0 - clamp(a.y / 5.0, 0.004, 0.996)), 1.0).g * smoothstep(5.0, 3.4, a.y);
	vec2 q = vec2(dot(t, p.xz), p.y);
	float cal = texture(grao, q * vec2(0.11, 0.17)).r;
	c *= mix(0.95, 1.07, cal) * vec3(1.05, 1.01, 1.07);
	c = mix(c, c * vec3(0.62, 0.86, 0.72), planta * 0.34);
	vec3 r = reflect(olha, n);
	float raso = pow(1.0 - abs(dot(olha, n)), 3.0);
	float faixa = fract((r.x * 0.8 + r.z * 0.6) * 1.7 + r.y * 1.2);
	c += vec3(0.80, 0.95, 1.0) * smoothstep(0.0, 0.05, faixa) * smoothstep(0.32, 0.26, faixa) * smoothstep(-0.05, 0.3, r.y) * (0.03 + 0.30 * raso);
	return c;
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
	nevoa = smoothstep(38.0, 120.0, length(at - CAMERA_POSITION_WORLD)) * 0.20;
}

void fragment() {
	vec3 light = decode(texture(luz, UV).rgb);
	// Mais nítido: o que se afasta da média à volta afasta-se um pouco mais (os encostos, as arestas, as nervuras).
	vec3 media = decode(texture(luz, UV, 3.0).rgb);
	light = (COLOR.r > 0.5 ? light : max(light + (light - media) * 0.45, light * 0.60)) * 2.0 * ganho * mix(tom, 1.0, COLOR.r);
	vec3 n = abs(cara);
	vec2 p = n.y > n.x && n.y > n.z ? at.xz : (n.x > n.z ? at.zy : at.xy);
	float g = texture(grao, p * 1.7).r * 0.6 + texture(grao, p * 5.3).g * 0.4;
	light *= mix(mix(1.0 - grao_forca, 1.0 + grao_forca, g), 1.0, COLOR.r);
	vec3 olha = normalize(at - CAMERA_POSITION_WORLD);
	vec3 frente = dot(cara, olha) > 0.0 ? -cara : cara;
	float ao_sol = dot(frente, normalize(sol));
	int tipo = int(COLOR.b * 10.0 + 0.5);
	if (COLOR.r > 0.5) {
		if (light.b > light.r * 1.05) {
			light = vidro(light, at, frente, olha);
		}
	} else {
		// A forma: o lado do sol mais quente e claro, o outro mais fresco.
		light *= mix(vec3(0.93, 0.95, 0.98), vec3(1.07, 1.05, 1.00), smoothstep(-0.7, 0.9, ao_sol));
		if (tipo > 0) {
			light *= desenho(tipo, at, cara);
		}
		float mx = max(light.r, max(light.g, light.b));
		float mn = min(light.r, min(light.g, light.b));
		float brilha = pow(max(dot(reflect(olha, frente), normalize(sol)), 0.0), 18.0);
		float raso = pow(1.0 - abs(dot(olha, frente)), 4.0);
		if (light.g > light.r * 1.12 && light.g > light.b * 1.12) {
			// Folhas: manchas e nervuras finas, a face lustrosa e a luz que as atravessa.
			float fina = texture(grao, p * 4.1).g * 0.5 + texture(grao, p * 13.0).r * 0.5;
			light *= mix(1.0, 0.86 + 0.28 * fina, fino > 1 ? 1.0 : 0.6);
			light += vec3(0.50, 0.60, 0.44) * (brilha * 0.20 + raso * 0.05) * smoothstep(0.05, 0.35, mx);
			light += light * vec3(0.30, 0.30, 0.06) * smoothstep(0.1, -0.8, ao_sol) * 0.4;
		} else {
			// Pedra lisa, ferro pintado, barro, madeira: poros e riscos, e um brilho de lado no que é claro.
			float claro = smoothstep(0.42, 0.80, mn / max(mx, 0.001)) * smoothstep(0.25, 0.7, mx);
			if (tipo == 0) {
				float poro = texture(grao, p * 2.9).g * 0.55 + texture(grao, p * 9.7).r * 0.45;
				light *= mix(0.91, 1.08, poro);
			}
			light += vec3(0.92, 0.98, 1.0) * (brilha * 0.30 + raso * 0.16) * claro * 0.8;
		}
	}
	for (int k = 0; k < 2; k++) {
		vec3 way = clarao[k].xyz - at;
		float d = length(way);
		float near = clamp(1.0 - d / clarao[k].w, 0.0, 1.0);
		light += clarao_cor[k] * near * near * (0.35 + 0.65 * max(dot(cara, way / max(d, 0.001)), 0.0)) * (0.25 + light);
	}
	light = mix(light, ar, nevoa);
	light = filme(light);
	ALBEDO = ecra(light);
}
