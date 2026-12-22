shader_type spatial;
// O mapa de Voltara (tools/blender/voltara_jogo.py → art/voltara/): a luz do Cycles vem nas cores,
// a metade e em sRGB (como em baked_world.gdshader), por isso aqui nada se ilumina de novo.
// O alfa da cor diz o tipo de superfície: 0 normal, 0.25 fachada com janelas, 0.5 torre de
// vidro, 1 luz ou néon. As janelas desenham-se aqui, a partir do UV em metros das paredes;
// à noite (Temporada 2) a cidade escurece, as janelas acendem-se ao acaso e as luzes brilham.
render_mode unshaded, cull_disabled;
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
	if (wall && kind > 0.15 && kind < 0.6) {
		float u = UV.x;
		float h = 1.0 - UV.y;   // o glTF vira o V: a altura em metros volta assim
		bool glass = kind > 0.4;
		vec2 cell = glass ? vec2(u / 1.7, h / 3.4) : vec2(u / 3.0, (h - 0.3) / 3.2);
		vec2 f = fract(cell);
		float lit_seed = hash(vec3(floor(cell), floor(world_pos.x / 40.0) + floor(world_pos.z / 40.0) * 57.0));
		if (glass) {
			float frame = max(step(f.x, 0.07), step(f.y, 0.09));
			vec3 pane = mix(col, vec3(0.10, 0.15, 0.22), 0.55) + vec3(0.05, 0.07, 0.10) * smoothstep(0.0, 1.0, f.y);
			col = mix(pane, col * 1.05, frame);
			if (night > 0.5 && frame < 0.5 && lit_seed > 0.8) {
				// Escritórios: uns com luz quente, outros com luz fria.
				emit = mix(vec3(1.0, 0.56, 0.20), vec3(0.42, 0.66, 1.0), step(0.93, lit_seed)) * 0.8;
			}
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
