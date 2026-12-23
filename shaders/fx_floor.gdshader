shader_type spatial;
// As marcas de energia que os poderes deixam no chão (light_shapes.gd: mark), numa carta deitada. UV de -1 a 1.
//   0 onda de choque, 1 geada, 2 selo de quem lança, 3 queimadura em brasa, 4 turbilhão, 5 teia elétrica, 6 campo de colmeia, 7 flores, 8 poça de ácido
// `progress` (0..1) é o tempo de vida; só somam luz: nenhuma escurece o chão.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.5, 0.9, 1.0, 1.0);
uniform float progress = 0.5;
uniform float strength = 1.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform float cells = 9.0;                 // o tamanho do desenho
uniform vec2 aspect = vec2(1.0, 1.0);      // lados da carta (para a colmeia não esticar)
uniform int style = 0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 hash2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
// A distância à fronteira entre as células mais próximas: o desenho das fendas, do gelo e dos raios.
float cracks(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = 9.0;
	float b = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + hash2(i + g) - f);
			if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
		}
	}
	return b - a;
}
float hex_edge(vec2 p) {
	const vec2 r = vec2(1.0, 1.7320508);
	vec2 a = mod(p, r) - r * 0.5;
	vec2 b = mod(p - r * 0.5, r) - r * 0.5;
	vec2 c = abs(dot(a, a) < dot(b, b) ? a : b);
	return 0.5 - max(dot(c, normalize(r)), c.x);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	// Fora do círculo não há nada: nem se faz a conta (só o campo de colmeia enche o quadrado).
	if (style != 6 && d > 1.05) {
		discard;
	}
	float a = atan(q.y, q.x);
	float k = clamp(progress, 0.0, 1.0);
	float grey = dot(tint.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 vivid = clamp(mix(vec3(grey), tint.rgb, 1.45), 0.0, 1.0);
	vec3 hot = mix(vivid, vec3(1.0, 0.99, 0.95), 0.85);
	float body = 0.0;                         // luz na cor
	float core = 0.0;                         // luz quase branca
	float edge = smoothstep(1.0, 0.90, d);
	if (style == 0) {
		// A onda: abre depressa, com a frente dura e raios de luz arrastados atrás dela.
		float front = 0.95 * (1.0 - pow(1.0 - k, 2.4));
		if (d > front + 0.07) {
			discard;
		}
		float ray = noise(vec2(a * 8.0 + seed * 9.0, seed)) * 0.6 + noise(vec2(a * 21.0, d * 4.0 - k * 3.0)) * 0.4;
		float behind = clamp((front - d) / max(front * 0.75, 0.05), 0.0, 1.0);
		float wake = step(d, front) * pow(1.0 - behind, 2.0) * smoothstep(0.25, 0.85, ray);
		float line = smoothstep(0.060, 0.0, abs(d - front));
		core = smoothstep(0.022, 0.004, abs(d - front)) * (1.0 - k * 0.6);
		body = (wake * 0.95 + line) * (1.0 - k) + step(d, front) * 0.10 * (1.0 - k);
	} else if (style == 1) {
		// Geada a crescer do meio: agulhas de gelo, cristais e um brilho a passar.
		float grown = 0.98 * smoothstep(0.0, 0.35, k);
		float ragged = d + (noise(vec2(a * 5.0 + seed * 5.0, 1.0)) - 0.5) * 0.30 + (noise(vec2(a * 17.0, seed)) - 0.5) * 0.12;
		float inside = smoothstep(grown, grown - 0.10, ragged);
		float ice = cracks(q * cells * 0.55 + seed * 7.0);
		float fine = cracks(q * cells * 1.5 + seed * 3.0);
		float glint = smoothstep(0.12, 0.0, abs(d - fract(TIME * 0.35) * 1.2));
		body = inside * (0.26 + smoothstep(0.10, 0.0, ice) * 0.75 + smoothstep(0.10, 0.0, fine) * 0.28) + smoothstep(0.09, 0.0, abs(ragged - grown)) * 0.75;
		core = inside * smoothstep(0.035, 0.0, ice) * (0.55 + glint) + smoothstep(0.025, 0.0, abs(ragged - grown)) * 0.7;
		body *= edge;
	} else if (style == 2) {
		// O selo: dois círculos, traços que rodam e um anel a fechar.
		float turn = a + TIME * 0.9;
		float outer = smoothstep(0.020, 0.004, abs(d - 0.90));
		float inner = smoothstep(0.016, 0.003, abs(d - 0.66));
		float ticks = step(0.72, fract(turn * 12.0 / 6.2831853)) * smoothstep(0.80, 0.82, d) * smoothstep(0.90, 0.88, d);
		float arcs = step(0.45, fract(-turn * 3.0 / 6.2831853)) * smoothstep(0.030, 0.010, abs(d - 0.74));
		float star = smoothstep(0.030, 0.0, abs(cos(turn * 3.0) * d - 0.33)) * step(d, 0.66) * 0.7;
		float closing = smoothstep(0.05, 0.0, abs(d - mix(1.0, 0.0, fract(k * 1.0)))) * 0.8;
		core = (outer + inner) * 0.65 + ticks * 0.5;
		body = outer + inner + ticks + arcs + star + closing + smoothstep(0.35, 0.0, abs(d - 0.78)) * 0.22;
	} else if (style == 3) {
		// A queimadura: fendas em brasa que arrefecem de fora para dentro.
		float cool = smoothstep(0.0, 1.0, k);
		float ragged = d + (noise(q * 3.0 + seed * 9.0) - 0.5) * 0.45;
		float reach = smoothstep(0.94 - cool * 0.30, 0.50 - cool * 0.30, ragged);
		float fissure = cracks(q * cells * 0.42 + seed * 11.0);
		core = smoothstep(0.055, 0.0, fissure) * reach * (1.0 - cool);
		body = (smoothstep(0.17, 0.0, fissure) * 0.9 + 0.16 * (1.0 - cool)) * reach * (1.0 - cool * 0.7);
	} else if (style == 4) {
		// O turbilhão: braços em espiral que correm para o meio.
		float arm = sin(a * 3.0 + log(max(d, 0.03)) * 7.5 + TIME * 7.0) * 0.5 + 0.5;
		float fine = noise(vec2(a * 6.0 + log(max(d, 0.03)) * 9.0 + TIME * 6.0, d * 3.0 - TIME));
		float band = smoothstep(0.98, 0.45, d) * smoothstep(0.02, 0.22, d);
		body = pow(arm, 3.0) * band * (0.45 + fine * 0.9);
		core = pow(arm, 12.0) * band * smoothstep(0.62, 0.12, d) * (0.5 + fine);
	} else if (style == 5) {
		// A teia elétrica: raios a correr pelo chão, do meio para fora, a mudar a cada instante.
		float beat = floor(TIME * 18.0);
		vec2 p = q * cells * 0.42 + vec2(hash(vec2(beat, seed)), hash(vec2(seed, beat))) * 0.35;
		p += (vec2(noise(q * 9.0 + beat), noise(q * 9.0 - beat)) - 0.5) * 0.55;
		float web = cracks(p + seed * 5.0);
		float front = 0.98 * smoothstep(0.0, 0.45, k);
		float inside = smoothstep(front, front - 0.12, d);
		float alive = 0.35 + 0.65 * step(0.42, noise(vec2(a * 3.0, beat * 1.7 + seed)));
		core = smoothstep(0.045, 0.0, web) * inside * alive;
		body = smoothstep(0.22, 0.0, web) * inside * alive * 0.75 + smoothstep(0.07, 0.0, abs(d - front)) * 0.8 * (1.0 - k);
		body *= 1.0 - k * 0.6;
		core *= 1.0 - k * 0.5;
	} else if (style == 6) {
		// O campo: uma colmeia de luz com ondas a atravessá-la.
		vec2 p = q * aspect * cells * 0.5;
		float hex = hex_edge(p);
		float roll = fract(length(q * aspect / max(aspect.x, aspect.y)) * 1.6 - TIME * 0.45);
		float wave = pow(roll, 6.0);
		float cell = hash(floor(p * 1.1) + 3.0);
		float border = smoothstep(0.985, 0.955, max(abs(q.x), abs(q.y)));
		float rim = 1.0 - smoothstep(0.0, 0.05, min(1.0 - abs(q.x), 1.0 - abs(q.y)) * 1.0);
		body = (smoothstep(0.07, 0.02, hex) * (0.42 + wave * 1.1) + wave * 0.28 + 0.13 + 0.10 * step(0.86, fract(cell + TIME * 0.12))) * border + rim * 0.85;
		core = smoothstep(0.035, 0.0, hex) * wave * border + rim * 0.4;
	} else if (style == 8) {
		// A poça de ácido: alastra do meio às golfadas, com a borda a brilhar e bolhas a encher e a rebentar.
		vec2 way = q / max(d, 0.001);
		float lobes = (noise(way * 2.1 + seed * 9.0) - 0.5) * 0.62 + (noise(way * 5.3 - seed * 5.0) - 0.5) * 0.26;
		float shore = (0.70 + lobes * 0.55) * smoothstep(0.0, 0.24, k) * (1.0 - 0.18 * smoothstep(0.6, 1.0, k));
		float inside = smoothstep(shore + 0.012, shore - 0.030, d);
		float thick = noise(q * 4.6 + vec2(TIME * 0.35, seed * 7.0)) * 0.6 + noise(q * 11.0 - TIME * 0.5) * 0.4;
		vec2 p = q * cells * 0.62 + seed * 3.0;
		vec2 i = floor(p);
		float beat = fract(TIME * 0.9 + hash(i) * 7.0);
		vec2 c = fract(p) - 0.5 - (hash2(i + 2.0) - 0.5) * 0.45;
		float size_ = mix(0.06, 0.30, hash(i + 4.0)) * smoothstep(0.0, 0.7, beat);
		float skin = smoothstep(0.045, 0.0, abs(length(c) - size_)) * smoothstep(1.0, 0.72, beat) * step(0.35, hash(i + 6.0));
		body = inside * (0.34 + smoothstep(0.45, 0.75, thick) * 0.42 + skin * 0.8) + smoothstep(0.050, 0.0, abs(d - shore)) * 0.95 * step(0.03, k);
		core = inside * (skin * 0.55 + smoothstep(0.70, 0.86, thick) * 0.35) + smoothstep(0.016, 0.0, abs(d - shore)) * 0.5 * step(0.03, k);
		body *= 1.0 - smoothstep(0.7, 1.0, k);
		core *= 1.0 - smoothstep(0.7, 1.0, k);
	} else {
		// Flores de luz a abrir pelo chão.
		vec2 p = q * cells * 0.55;
		vec2 i = floor(p);
		vec2 f = fract(p) - 0.5;
		float when = hash(i + seed);
		float open_ = smoothstep(when * 0.45, when * 0.45 + 0.28, k) * (1.0 - smoothstep(0.75, 1.0, k));
		vec2 c = f - (hash2(i + 5.0 + seed) - 0.5) * 0.35;
		float r = length(c);
		float leaf = 0.44 * open_ * (0.62 + 0.38 * cos(atan(c.y, c.x) * 5.0 + when * 6.0 + TIME * 0.5));
		float inside = step(length((i + 0.5) / (cells * 0.55)), 0.95);
		body = smoothstep(leaf, leaf * 0.72, r) * open_ * inside * 0.95 + smoothstep(0.35, 0.0, r) * 0.22 * open_ * inside;
		core = smoothstep(0.075 * open_, 0.03 * open_, r) * open_ * inside;
		float front = 0.98 * (1.0 - pow(1.0 - min(k * 1.6, 1.0), 2.0));
		body += smoothstep(0.07, 0.0, abs(d - front)) * (1.0 - min(k * 1.6, 1.0)) * 0.9;
	}
	vec3 color = vivid * body + hot * core;
	float seen = strength * fade;
	ALBEDO = color * seen;
	ALPHA = clamp((body * 0.74 + core * 0.9) * seen * mix(0.35, 1.0, min(seen, 1.0)), 0.0, 1.0);
}
