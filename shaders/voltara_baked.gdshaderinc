// O mapa de Voltara (tools/blender/voltara_jogo.py → art/voltara/): a luz do Cycles vem nas cores,
// a metade e em sRGB (como em baked_world.gdshader), por isso aqui nada se ilumina de novo.
// O alfa da cor diz o tipo de superfície: 0 normal, 0.25 fachada com janelas, 0.5 torre de
// vidro, 1 luz ou néon. As janelas desenham-se aqui, a partir do UV em metros das paredes;
// à noite (Temporada 2) a cidade escurece, as janelas acendem-se ao acaso e as luzes brilham.
const float BAKE_RANGE = 2.0;
// A cor final passa pela curva AgX, como no render do Blender ("AgX - Medium High Contrast"):
// sem ela, a relva e os telhados saturam e as fachadas ao sol queimam a branco.
const mat3 AGX_IN = mat3(vec3(0.842479, 0.0423282, 0.0423757), vec3(0.0784336, 0.878469, 0.0784336), vec3(0.0792237, 0.0791661, 0.879143));
const mat3 AGX_OUT = mat3(vec3(1.196879, -0.0528969, -0.0529716), vec3(-0.0980209, 1.151903, -0.0980435), vec3(-0.0990297, -0.0989612, 1.151074));
uniform float exposure = 1.0;
// O look "Medium High Contrast": contraste no logaritmo, em volta do cinzento médio.
uniform float contrast = 1.3;
// Mais cor onde ela falta (paredes, telhados, rocha); a relva, já saturada, quase não sobe.
uniform float vibrance = 0.55;
uniform float soften = 1.0;
uniform float night = 0.0;
uniform vec3 night_tint = vec3(0.22, 0.28, 0.50);
// As sombras das nuvens a passar: cada uma no chão, para o lado contrário ao sol (x, z do
// centro e o raio; o voltara_3d.gd mexe-as com as nuvens).
uniform float cloud_shadow = 0.0;
uniform vec4 cloud_spots[16];
uniform int cloud_count = 0;
// Silhueta escura (o próximo passo ainda fechado).
uniform float silhouette = 0.0;
// A neblina ao longe (o mundo à volta da ilha perde-se nela): a cor do céu no horizonte, já em
// cores do ecrã, entre haze_near e haze_far metros da câmara (o voltara_3d.gd segue o zoom).
uniform vec3 haze_color = vec3(0.71, 0.79, 0.86);
uniform float haze_near = 1400.0;
uniform float haze_far = 5200.0;

varying vec3 world_pos;

#ifdef DETALHE
// A matéria das superfícies (S23 e PC): um ruído que se repete sem costuras, com quatro desenhos
// (R manchas macias, G grão, B gretas, A riscos). As médias são neutras: de longe não muda nada.
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;
// O sol do Blender: 42 graus de altura, a sudoeste.
const vec3 SUN_DIR = vec3(-0.3716, 0.6691, 0.6436);
// As árvores: por dentro da copa a luz cozida é quase preta; aqui é um verde fundo.
uniform float foliage = 0.0;
#endif

vec3 decode(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 agx_curve(vec3 x) {
	vec3 x2 = x * x;
	vec3 x4 = x2 * x2;
	return 15.5 * x4 * x2 - 40.14 * x4 * x + 31.96 * x4 - 6.868 * x2 * x + 0.4298 * x2 + 0.1191 * x - 0.00232;
}

// Luz linear -> AgX com o look do render, já em cores do ecrã (sRGB).
vec3 agx(vec3 v) {
	const float lo = -12.47393;
	const float hi = 4.026069;
	v = AGX_IN * max(v, vec3(1e-10));
	v = (clamp(log2(v), lo, hi) - lo) / (hi - lo);
	// O cinzento médio (0,18) cai em 0,606 nesta escala.
	v = clamp((v - 0.606) * contrast + 0.606, 0.0, 1.0);
	v = agx_curve(v);
	return clamp(AGX_OUT * v, 0.0, 1.0);
}

vec3 vivid(vec3 c) {
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	float have = (hi - lo) / max(hi, 0.001);
	float grey = dot(c, vec3(0.2126, 0.7152, 0.0722));
	// O que é mesmo neutro (o asfalto) fica neutro: não ganha um tom que não tem.
	float need = smoothstep(0.04, 0.14, have) * (1.0 - smoothstep(0.2, 0.65, have));
	return clamp(mix(vec3(grey), c, 1.0 + vibrance * need), 0.0, 1.0);
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(vec3(i, 1.0));
	float b = hash(vec3(i + vec2(1.0, 0.0), 1.0));
	float c = hash(vec3(i + vec2(0.0, 1.0), 1.0));
	float d = hash(vec3(i + vec2(1.0, 1.0), 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

#ifdef DETALHE
// Uma linha macia de meia largura w em volta de 0 (d em metros), que se apaga ao longe.
float seam(float d, float w, float px) {
	return (1.0 - smoothstep(w, w + px, d)) * (1.0 - smoothstep(0.35, 1.1, px));
}

// Dá matéria a cada superfície pela cor cozida (s) e pela inclinação: relva, asfalto, passeio,
// areia, rocha, neve e telhas. No chão só há textura clara, nunca manchas escuras.
vec3 matter(vec3 c, vec3 s, vec3 n, vec3 p, float px) {
	float hi = max(s.r, max(s.g, s.b));
	float lo = min(s.r, min(s.g, s.b));
	float sat = (hi - lo) / max(hi, 0.001);
	float level_ = smoothstep(0.60, 0.88, n.y);
	vec2 q = n.y > 0.55 ? p.xz : (abs(n.x) > abs(n.z) ? p.zy : p.xy);
	vec4 fine = texture(ruido, q * 0.057) - 0.5;
	vec4 mid = texture(ruido, q.yx * 0.0141 + 0.31) - 0.5;
	vec4 wide = texture(ruido, p.xz * 0.0033 + 0.17) - 0.5;
	float warm = step(s.b, s.g) * step(s.g, s.r + 0.004);

	// Relva e copas: tufos finos e manchas largas entre o verde e o amarelo, à mesma claridade.
	float green = smoothstep(0.02, 0.09, s.g - max(s.r, s.b));
	vec3 lawn = c * (1.0 + fine.g * 0.80 + mid.g * 0.55 + fine.r * 0.16);
	lawn *= vec3(1.0) + wide.r * vec3(0.50, 0.12, -0.30) + mid.r * vec3(0.30, 0.10, -0.10);
	// Umas flores do campo, só de perto.
	float bloom = smoothstep(0.36, 0.42, fine.g) * smoothstep(0.10, 0.30, mid.r) * level_ * (1.0 - smoothstep(0.10, 0.28, px));
	lawn = mix(lawn, vec3(1.05, 1.0, 0.72), bloom * 0.75);
	c = mix(c, lawn, green);

	// Asfalto: grão claro e escuro, muito fino.
	float tar = level_ * (1.0 - smoothstep(0.08, 0.14, sat)) * smoothstep(0.20, 0.28, hi) * (1.0 - smoothstep(0.48, 0.58, hi));
	c = mix(c, c * (1.04 + fine.g * 0.46 + mid.g * 0.12), tar);

	// Passeios, praças e terraços: lajes de 1,5 m, cada uma com o seu tom.
	float pave = level_ * (1.0 - green) * smoothstep(0.60, 0.70, hi) * (1.0 - smoothstep(0.40, 0.50, sat)) * smoothstep(3.6, 5.2, p.y) * max(warm, 1.0 - smoothstep(0.12, 0.20, sat));
	vec2 slab = p.xz / 1.5;
	vec2 edge = (0.5 - abs(fract(slab) - 0.5)) * 1.5;
	float tone = fract(sin(dot(floor(slab), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	float close = 1.0 - smoothstep(0.35, 1.1, px);
	c = mix(c, c * (1.0 + tone * 0.11 * close + fine.g * 0.16) * (1.0 - 0.17 * seam(min(edge.x, edge.y), 0.03, px)), pave);

	// Areia: ondinhas do vento e, junto à água, o brilho húmido.
	float sand = level_ * warm * smoothstep(0.10, 0.20, sat) * (1.0 - smoothstep(0.44, 0.52, sat)) * smoothstep(0.62, 0.72, hi) * (1.0 - smoothstep(3.4, 5.0, p.y));
	vec3 dune = c * (1.0 + (texture(ruido, p.xz * vec2(0.05, 0.11)).a - 0.5) * 0.17 + fine.g * 0.14 + wide.r * 0.10);
	dune *= mix(vec3(1.0), vec3(0.90, 0.87, 0.83), 1.0 - smoothstep(0.15, 1.5, p.y + mid.r * 1.2));
	c = mix(c, dune, sand);

	// Rocha: camadas deitadas, gretas e grão; mais marcadas nas paredes.
	float rock = warm * (1.0 - green) * smoothstep(0.08, 0.16, sat) * (1.0 - smoothstep(0.50, 0.60, sat)) * (1.0 - smoothstep(0.70, 0.84, hi)) * (1.0 - pave);
	float steep = 1.0 - smoothstep(0.55, 0.92, n.y);
	float strata = texture(ruido, vec2(p.y * 0.040 + wide.r * 0.35, (p.x + p.z) * 0.0035)).a - 0.5;
	c = mix(c, c * (1.0 + strata * mix(0.16, 0.62, steep) + mid.b * mix(0.06, 0.24, steep) + fine.g * 0.24 + mid.r * 0.18), rock);

	// Neve: grão leve, azulada do lado da sombra.
	float snow = (1.0 - smoothstep(0.07, 0.15, sat)) * smoothstep(0.70, 0.80, hi) * smoothstep(55.0, 85.0, p.y);
	c = mix(c, c * (1.0 + mid.r * 0.12 + fine.g * 0.08), snow);

	// Telhados inclinados: fiadas de telhas, com a crista clara.
	float slope = smoothstep(0.42, 0.52, n.y) * (1.0 - smoothstep(0.955, 0.985, n.y));
	float clay = max(step(s.g, s.r) * step(s.b, s.g + 0.05) * smoothstep(0.40, 0.50, sat), step(s.r, s.g) * step(s.g, s.b) * smoothstep(0.30, 0.40, sat));
	if (slope * clay > 0.01) {
		float run = p.y / max(sqrt(1.0 - n.y * n.y), 0.05);
		float across = dot(p.xz, normalize(vec2(-n.z, n.x) + 1e-5));
		float row = fract(run / 0.85);
		float wave = abs(fract(across / 0.62 + 0.5 * step(0.5, fract(run / 1.7))) - 0.5) * 2.0;
		float tiles = mix(0.80, 1.13, smoothstep(0.0, 0.55, row)) * mix(1.06, 0.93, wave * wave);
		c = mix(c, c * mix(1.0, tiles, 1.0 - smoothstep(0.30, 0.95, px)) * (1.0 + fine.g * 0.14 + mid.r * 0.16), slope * clay);
	}

	// Mais volume: o que está de lado ao sol fica quente, o outro lado frio. O chão não muda.
	float up = 1.0 - smoothstep(0.80, 0.95, n.y);
	vec3 side_light = mix(vec3(0.82, 0.88, 1.02), vec3(1.10, 1.05, 0.97), smoothstep(-0.35, 0.55, dot(n, SUN_DIR)));
	return max(c, vec3(0.0)) * mix(vec3(1.0), side_light, up * mix(0.85, 0.5, green));
}
#endif

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 light = decode(COLOR.rgb) * BAKE_RANGE * exposure;
	float grey = dot(light, vec3(0.2126, 0.7152, 0.0722));
	vec3 col = mix(vec3(grey), light, soften);
	float kind = COLOR.a;
	vec3 emit = vec3(0.0);
	// A parede vê-se pela derivada da posição (o mapa vem sem normais).
	vec3 face = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
	bool wall = abs(face.y) < 0.45;
#ifdef DETALHE
	vec3 look = normalize(world_pos - CAMERA_POSITION_WORLD);
	face *= -sign(dot(face, look) + 1e-6);   // para fora, para quem olha
	float px = max(max(length(dFdx(world_pos)), length(dFdy(world_pos))) * 0.75, 1e-4);
	if (kind < 0.9) {
		vec3 seen = COLOR.rgb;
		if (foliage > 0.5) {
			float deep = 1.0 - smoothstep(0.10, 0.42, max(seen.r, max(seen.g, seen.b)));
			col = mix(col, vec3(0.050, 0.165, 0.045), deep * 0.85);
			seen = mix(seen, vec3(0.20, 0.40, 0.18), deep);
		}
		col = matter(col, seen, face, world_pos, px);
	}
#endif
	if (wall && kind > 0.15 && kind < 0.6) {
		float u = UV.x;
		float h = 1.0 - UV.y;   // o glTF vira o V: a altura em metros volta assim
		bool glass = kind > 0.4;
		vec2 cell = glass ? vec2(u / 1.7, h / 3.4) : vec2(u / 3.0, (h - 0.3) / 3.2);
		vec2 f = fract(cell);
		float lit_seed = hash(vec3(floor(cell), floor(world_pos.x / 40.0) + floor(world_pos.z / 40.0) * 57.0));
		if (glass) {
#ifdef DETALHE
			// Torre: faixas de laje na cor do prédio e, entre elas, vidro com o céu refletido
			// (mais claro em cima), cada painel um pouco torcido, e o brilho do sol.
			float far = smoothstep(0.5, 1.6, px);
			float slab_ = mix(step(f.y, 0.20), 0.20, far);
			float bar_ = mix(step(f.x, 0.075), 0.075, far);
			float lum = clamp(grey / 0.62, 0.30, 1.35);
			float twist = (hash(vec3(floor(cell), 3.0)) - 0.5) * (1.0 - far);
			float rise = clamp(world_pos.y / 150.0, 0.0, 1.0);
			vec2 drift = vec2(u * 0.0065 + dot(look.xz, vec2(0.9, 0.6)) + twist * 0.03, world_pos.y * 0.0075 + look.y * 0.5);
			float cloud = smoothstep(0.50, 0.78, texture(ruido, drift).r);
			vec3 sky = mix(vec3(0.030, 0.125, 0.235), vec3(0.150, 0.420, 0.760), clamp(rise * 0.85 + f.y * 0.18 + twist * 0.35, 0.0, 1.0));
			sky = mix(sky, vec3(0.72, 0.86, 0.96), cloud * mix(0.18, 0.55, rise));
			float glance = pow(1.0 - clamp(-dot(look, face), 0.0, 1.0), 3.0);
			sky = mix(sky, vec3(0.62, 0.80, 0.95), glance * 0.55);
			vec3 bent = normalize(face + vec3(twist * 0.10, 0.34 + twist * 0.16, twist * 0.10));
			float glint = pow(max(dot(reflect(look, bent), SUN_DIR), 0.0), 26.0);
			vec3 pane = sky * mix(0.55, 1.0, lum) + vec3(1.0, 0.84, 0.58) * glint * 0.75 * smoothstep(0.45, 0.8, lum);
			pane = mix(pane, pane * 0.62, (1.0 - far) * smoothstep(0.30, 0.20, f.y));
			float frame = max(slab_, bar_ * 0.75);
			col = mix(pane, col * mix(1.0, 1.06, slab_), frame);
			if (night > 0.5 && slab_ < 0.5 && lit_seed > 0.74) {
				emit = mix(vec3(1.0, 0.56, 0.20), vec3(0.42, 0.66, 1.0), step(0.93, lit_seed)) * 0.85 * (1.0 - bar_);
			}
#else
			float frame = max(step(f.x, 0.07), step(f.y, 0.09));
			vec3 pane = mix(col, vec3(0.10, 0.15, 0.22), 0.55) + vec3(0.05, 0.07, 0.10) * smoothstep(0.0, 1.0, f.y);
			col = mix(pane, col * 1.05, frame);
			if (night > 0.5 && frame < 0.5 && lit_seed > 0.8) {
				// Escritórios: uns com luz quente, outros com luz fria.
				emit = mix(vec3(1.0, 0.56, 0.20), vec3(0.42, 0.66, 1.0), step(0.93, lit_seed)) * 0.8;
			}
#endif
		} else {
			// De longe, quando uma janela já não chega a um par de píxeis, fica a cor média.
			float near = 1.0 - smoothstep(0.9, 2.4, max(fwidth(u), fwidth(h)));
			float up = step(0.3, h);
			float frame = step(0.17, f.x) * step(f.x, 0.83) * step(0.24, f.y) * step(f.y, 0.88) * up;
			float win = step(0.23, f.x) * step(f.x, 0.77) * step(0.30, f.y) * step(f.y, 0.82) * up;
			float bar = 1.0 - step(abs(f.x - 0.5), 0.025);
			// No rés do chão, uma porta de vez em quando.
			float door = up * step(h, 3.5) * step(0.72, hash(vec3(floor(cell.x), floor(world_pos.xz / 9.0))));
			vec3 glass_col = mix(vec3(0.07, 0.15, 0.26), vec3(0.24, 0.42, 0.60), f.y);
#ifdef DETALHE
			// Rodapé de pedra, linha entre pisos, e em cada janela a sombra do vão, o céu refletido
			// e, numas quantas, cortinas ou a persiana a meio.
			col *= mix(0.80, 1.0, smoothstep(0.0, 0.10, h - 0.55 + step(0.55, h)));
			col *= mix(1.0, 0.90, seam(abs(f.y - 0.04) * 3.2, 0.05, px));
			float sheen = texture(ruido, vec2(u * 0.013 + look.x * 0.8, world_pos.y * 0.017 + look.z * 0.6)).r;
			glass_col = mix(vec3(0.045, 0.120, 0.210), vec3(0.24, 0.50, 0.74), clamp(f.y * 0.55 + sheen * 0.75 - 0.22, 0.0, 1.0));
			float blind = step(0.62, lit_seed) * step(mix(0.42, 0.72, fract(lit_seed * 13.7)), f.y);
			glass_col = mix(glass_col, vec3(0.80, 0.74, 0.62) * mix(0.75, 1.0, fract(lit_seed * 5.1)), blind * 0.85);
			glass_col *= 1.0 - 0.50 * max(smoothstep(0.76, 0.82, f.y), 1.0 - smoothstep(0.23, 0.27, f.x));
			glass_col *= clamp(0.45 + grey * 0.75, 0.45, 1.25);
#endif
			vec3 wall_col = col;
			col = mix(col, vec3(1.15, 1.10, 1.0), (frame - win) * 0.8 * (1.0 - door));
			col = mix(col, glass_col, win * bar * (1.0 - door));
			float leaf = door * step(0.28, f.x) * step(f.x, 0.72) * step(f.y, 0.74);
			col = mix(col, vec3(0.20, 0.09, 0.04) + 0.25 * vec3(lit_seed, 0.3 * lit_seed, 0.6 - 0.5 * lit_seed), leaf);
			win *= 1.0 - door;
			col = mix(mix(wall_col, glass_col, 0.22 * up), col, near);
			if (night > 0.5 && win > 0.5 && lit_seed > 0.66) {
				emit = vec3(1.0, 0.50, 0.15) * mix(0.7, 1.15, fract(lit_seed * 7.3));
			}
		}
	}
	if (cloud_shadow > 0.0 && cloud_count > 0) {
		float wob = noise2(world_pos.xz * 0.025);
		float shade = 0.0;
		for (int i = 0; i < 16; i++) {
			if (i >= cloud_count) {
				break;
			}
			vec4 c = cloud_spots[i];
			float d = length(world_pos.xz - c.xy) / max(c.z, 1.0);
			shade = max(shade, 1.0 - smoothstep(0.35 + 0.25 * wob, 1.0, d));
		}
		col *= 1.0 - cloud_shadow * (1.0 - 0.7 * night) * shade;
	}
	// A noite: luar azul, mais claro nos telhados e no chão (lê-se bem o mapa).
	vec3 moon = night_tint * (1.0 + 0.35 * smoothstep(0.5, 0.95, abs(face.y)));
	// (De noite as cores também se apagam um pouco: a relva não brilha como de dia.)
	float dim = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(col, mix(vec3(dim), col, 0.72) * moon, night);
	if (kind > 0.9) {
		emit += light * mix(0.15, 2.2, night);
	}
	col = mix(col, vec3(0.05, 0.06, 0.09), silhouette);
	emit *= 1.0 - silhouette;
	// Sem luz, o brilho soma-se à cor (unshaded não usa EMISSION).
	// O Compatibility (o renderizador dos telemóveis) lê o ALBEDO como sRGB e passa-o ele próprio
	// a luz linear (como na tinta dos robôs, robot_paint.gdshader): entrega-se a cor do ecrã. Em
	// luz linear, cada cor era convertida duas vezes: relva saturada e sombras esmagadas.
	vec3 shown = vivid(agx(col + emit));
	float haze = smoothstep(haze_near, haze_far, length(world_pos - CAMERA_POSITION_WORLD));
	// Mais neblina nos vales do que nos cumes: as cristas das serras saem dela.
	haze *= mix(1.0, 0.45, smoothstep(40.0, 330.0, world_pos.y));
	shown = mix(shown, haze_color, haze * (1.0 - silhouette));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = shown;
#else
	ALBEDO = pow(shown, vec3(2.2));
#endif
}
