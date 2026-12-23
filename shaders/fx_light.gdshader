shader_type spatial;
// As formas de luz dos poderes (scripts/presentation/light_shapes.gd): anéis, feixes e bolas de energia. Cada uma é uma tira ou uma
// carta com o miolo branco, o corpo na cor do poder e um halo à volta, com a energia a correr por dentro.
//   shape 0: anel (uma tira deitada no plano XZ do nó; UV.x de través, UV.y à volta)
//   shape 1: feixe (ao longo do Y do nó, sempre virado para a câmara; UV.x de través, UV.y ao longo)
//   shape 2: bola (uma carta virada para a câmara)
//   shape 3: cortina (uma carta de pé; UV.x ao longo, UV.y para cima): luz que sobe do chão e se desfaz
// Alfa já multiplicado: soma luz e tapa um pouco do que está atrás, para se ver tanto num chão escuro como num claro.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.5, 0.9, 1.0, 1.0);
uniform float strength = 1.0;
uniform float fade = 1.0;
uniform float heat = 1.0;                  // quanto branco leva o miolo
uniform float body = 0.24;                 // a meia largura do corpo, em parte da carta
uniform float flow = 1.0;                  // a pressa da energia
uniform float taper = 0.0;                 // 1: o feixe apaga-se para o fim (as colunas de luz)
uniform float coil = 0.0;                  // dois fios de luz enrolados no feixe: voltas por metro
uniform float rajada = 0.0;                // o feixe em rajada: metros de um dardo ao seguinte (0 = um raio contínuo)
uniform float pressa = 8.0;                // e quantos saem por segundo
uniform float detail_quality = 1.0;
uniform int shape = 0;
varying vec2 at;
varying float metres;

void vertex() {
	at = UV;
	metres = 1.0;
	if (shape == 1) {
		vec3 middle = (VIEW_MATRIX * (MODEL_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0))).xyz;
		vec3 axis = (VIEW_MATRIX * vec4(MODEL_MATRIX[1].xyz, 0.0)).xyz;
		metres = length(axis);
		vec3 side = cross(axis, middle);
		side = length(side) > 0.0001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
		VERTEX = middle + side * VERTEX.x * length(MODEL_MATRIX[0].xyz);
	} else if (shape == 2) {
		vec3 middle = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
		VERTEX = middle + vec3(VERTEX.xy * length(MODEL_MATRIX[0].xyz), 0.0);
	} else {
		metres = length(MODEL_MATRIX[0].xyz);
		VERTEX = (VIEW_MATRIX * (MODEL_MATRIX * vec4(VERTEX, 1.0))).xyz;
	}
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float t = TIME * flow;
	float x;
	float n = 0.5;
	float ends = 1.0;
	float thin = 1.0;                      // num dardo: as pontas são redondas, a cauda um nada mais fina, e entre um e outro não há nada
	float lit_up = 1.0;
	if (shape == 2) {
		x = length(at);
		if (detail_quality > 0.5) {
			vec2 way = x > 0.001 ? at / x : vec2(1.0, 0.0);
			n = noise(way * 3.2 + vec2(t * 1.3, -t * 0.9)) * 0.6 + noise(way * 7.0 - vec2(t * 2.1, t)) * 0.4;
		}
	} else if (shape == 1) {
		x = abs(at.x);
		float run = at.y * metres;
		if (detail_quality > 0.5) n = noise(vec2(run * 2.6 - t * 9.0, at.x * 2.2 + 3.0)) * 0.6 + noise(vec2(run * 6.5 - t * 17.0, at.x * 4.0)) * 0.4;
		float cap = min(0.5, 0.12 / max(metres, 0.12));
		ends = smoothstep(0.0, cap, at.y) * smoothstep(1.0, 1.0 - cap, at.y);
		ends *= mix(1.0, pow(1.0 - at.y, 0.8), taper);
		if (rajada > 0.0) {
			float dart = fract(run / rajada - TIME * pressa) / 0.70;
			float nose = clamp((dart - 0.84) / 0.16, 0.0, 1.0);
			float back = clamp((0.13 - dart) / 0.13, 0.0, 1.0);
			thin = mix(0.72, 1.0, smoothstep(0.0, 0.60, dart)) * sqrt(max(0.0, 1.0 - nose * nose - back * back));
			lit_up = step(dart, 1.0);
		}
	} else {
		x = abs(at.x);
		float a = at.y * 6.2831853;
		vec2 way = vec2(cos(a), sin(a));
		if (detail_quality > 0.5) n = noise(way * 4.0 + vec2(t * 1.6, -t)) * 0.55 + noise(way * 11.0 - vec2(t * 2.6, t * 1.7)) * 0.45;
	}
	float grey = dot(tint.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 vivid = clamp(mix(vec3(grey), tint.rgb, 1.5), 0.0, 1.0);
	if (shape == 3) {
		float run = at.x * metres;
		float tongue = noise(vec2(run * 1.7, t * 1.4)) * 0.55 + noise(vec2(run * 5.3 + 9.0, t * 2.6)) * 0.45;
		float streak = noise(vec2(run * 9.0, at.y * 1.6 - t * 2.2));
		float high = at.y / (0.35 + tongue * 0.65);
		float light = pow(max(0.0, 1.0 - high), 1.5) * (0.45 + 0.75 * streak);
		float base = smoothstep(0.075, 0.0, at.y);
		float sides = smoothstep(0.0, 0.03, at.x) * smoothstep(1.0, 0.97, at.x);
		float lit = strength * fade * sides;
		ALBEDO = (vivid * (light + base * 0.8) + vec3(1.0, 0.99, 0.95) * base * heat * 0.75) * lit;
		ALPHA = clamp((light * 0.70 + base) * lit * mix(0.35, 1.0, min(lit, 1.0)), 0.0, 1.0);
	} else {
	float wide = body * (0.72 + 0.56 * n) * thin;
	float aa = max(fwidth(x), 0.012);
	float core = smoothstep(wide * 0.58 + aa, wide * 0.20 - aa, x) * heat;
	float solid = smoothstep(wide * 1.10 + aa, wide * 0.66 - aa, x) * lit_up;
	core *= lit_up;
	if (rajada > 0.0) core = max(core, smoothstep(0.44, 0.16, x / max(thin, 0.02)) * heat * lit_up);      // o miolo branco dos dardos
	float halo = pow(max(0.0, 1.0 - x / max(thin, 0.02)), 2.5) * (0.62 + 0.62 * n) * lit_up;
	// Nós mais quentes que passam por ela.
	core = clamp(core + solid * smoothstep(0.62, 0.86, n) * 0.55 * heat, 0.0, 1.0);
	vec3 color = vivid * halo * 0.95;
	color = mix(color, vivid * 1.05, solid);
	color = mix(color, mix(vivid, vec3(1.0, 0.99, 0.95), 0.90), core);
	float cover = clamp(max(halo * 0.78, solid * 0.95), 0.0, 1.0);
	if (coil > 0.0 && shape == 1) {
		float wind = sin(at.y * metres * coil * 6.2831853 - t * 12.0) * body * 1.9;
		float wires = smoothstep(body * 0.26, 0.0, min(abs(at.x - wind), abs(at.x + wind)));
		color += mix(vivid, vec3(1.0), 0.6) * wires * 0.9;
		cover = max(cover, wires * 0.8);
	}
	float seen = strength * fade * ends;
	ALBEDO = color * seen;
	// (A meia força tapa menos do que brilha: senão o miolo branco ficava cinzento.)
	ALPHA = clamp(cover * seen * mix(0.35, 1.0, min(seen, 1.0)), 0.0, 1.0);
	}
}
