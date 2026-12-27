shader_type spatial;
// As rajadas de laser (scripts/presentation/laser_bolts.gd): cada troço de uma rajada é uma cápsula de luz virada para a câmara,
// com o miolo branco, o corpo na cor do robô e um halo à volta. Uma instância por troço (uma rajada que faz ricochete dobra-se em
// dois) e outra, deitada no chão, para o clarão que ela lá deixa. Tudo num só desenho.
// O que vem na instância:
//   origem = a cauda do troço; base x = da cauda à cabeça;
//   base y = (raio do corpo, estilo, semente); base z = (onde começa e onde acaba este troço na rajada, 0..1; 1 = é o clarão do chão)
//   COLOR = a cor e a força; INSTANCE_CUSTOM = (carregada, idade, comprimento da rajada toda, fantasma)
// Estilos: 0 rajada, 1 pesada, 2 dupla, 3 meia-lua, 4 de precisão, 5 granada, 6 em ziguezague, 7 estilhaço.
// Quem não traz arma de fogo atira outra coisa (scripts/presentation/shot_forms.gd): o estilo leva mais 8 por cada forma, e
// base z.z diz o que é a carta: 0 = a própria coisa (a origem é a ponta de trás), 1 = o clarão do chão, 2 = o rasto dela,
// 3 = o golpe à volta de quem corta. Formas: 1 corte de espada (um C), 2 broca, 3 seringa, 4 arpéu, 5 virote, 6 folha,
// 7 corte de foice, 8 corte de lança, 9 corte do eclipse (como a foice, negro por dentro). A semente leva mais 2 quando o golpe parte da esquerda.
// Mistura com alfa já multiplicado: soma luz, mas também tapa um pouco o que está por trás, para se ver num chão claro.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;

uniform float halo = 3.4;                 // o halo, em raios do corpo
uniform float fina = 0.0;                 // vista por trás do piloto (o PC): afila nas duas pontas e tem o miolo mais estreito
uniform float tomba = 0.24;               // quanto o corte vai de lado (radianos): de cima, quase deitado; por trás, bem na diagonal
varying vec4 tint;
varying flat vec4 more;
varying flat vec3 shape;                  // raio, estilo, semente
varying flat vec4 span;                   // comprimento do troço, u da cauda, u da cabeça, chão
varying vec2 at;                          // ao longo e de través, em metros

void vertex() {
	vec3 tail = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[0].xyz;
	shape = MODEL_MATRIX[1].xyz;
	vec3 ends = MODEL_MATRIX[2].xyz;
	tint = COLOR;
	more = INSTANCE_CUSTOM;
	float len = max(length(axis), 0.001);
	span = vec4(len, ends.x, ends.y, ends.z);
	float form = floor(shape.y / 8.0 + 0.01);
	bool blade = form == 1.0 || form > 6.5;
	float reach = shape.x * (shape.y == 3.0 ? 9.0 : (ends.z > 0.5 ? 6.5 : halo * (1.0 + 0.35 * more.x)));
	// O troço, com uma folga à volta para o halo.
	float x = mix(-reach, len + reach, VERTEX.x + 0.5);
	float y = VERTEX.y * 2.0 * reach;
	vec3 along = axis / len;
	if (form > 0.5 && ends.z != 1.0) {
		// As coisas têm a sua folga: o corte é uma carta larga, as outras são compridas.
		float side_room = ends.z > 2.5 ? len * 1.08 : (ends.z > 1.5 ? 0.24 * shape.x : (blade ? shape.x * 1.45 : 0.46 * shape.x));
		float back_room = ends.z > 2.5 ? len * 1.08 : (ends.z > 1.5 ? 0.0 : 0.26 * shape.x);
		float front_room = ends.z > 2.5 ? len * 0.08 : (ends.z > 1.5 ? 0.0 : (blade ? 0.45 : 0.30) * shape.x);
		x = mix(-back_room, len + front_room, VERTEX.x + 0.5);
		y = VERTEX.y * 2.0 * side_room;
	}
	at = vec2(x, y);
	if (blade && ends.z != 1.0) {
		// O corte vive no plano da lâmina: deitado, com o lado de onde ela vem mais alto.
		float lean = tomba * (shape.z > 1.5 ? -1.0 : 1.0);
		vec3 flat_side = normalize(vec3(-along.z, 0.0, along.x) + vec3(0.0, 0.0, 0.0001));
		vec3 side = (VIEW_MATRIX * vec4(flat_side * cos(lean) + cross(flat_side, along) * sin(lean), 0.0)).xyz;
		vec3 from = (VIEW_MATRIX * vec4(tail, 1.0)).xyz;
		vec3 dir = (VIEW_MATRIX * vec4(along, 0.0)).xyz;
		// Nunca de perfil para quem olha: metade é a diagonal da lâmina, metade é virado para a câmara.
		vec3 facing = normalize(cross(dir, normalize(from + dir * len * 0.5)));
		facing *= dot(facing, (VIEW_MATRIX * vec4(flat_side, 0.0)).xyz) < 0.0 ? -1.0 : 1.0;
		side = normalize(side + facing * 0.85);
		VERTEX = from + dir * x + side * y;
	} else if (ends.z == 1.0) {
		vec3 side = normalize(vec3(-along.z, 0.0, along.x) + vec3(0.0, 0.0, 0.0001));
		VERTEX = (VIEW_MATRIX * vec4(tail + along * x + side * y, 1.0)).xyz;
	} else {
		vec3 a = (VIEW_MATRIX * vec4(tail, 1.0)).xyz;
		vec3 dir = (VIEW_MATRIX * vec4(along, 0.0)).xyz;
		vec3 side = normalize(cross(dir, normalize(a + dir * len * 0.5)));
		VERTEX = a + dir * x + side * y;
	}
}

float hash(float n) { return fract(sin(n) * 43758.5453); }
float noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

// ---- o que atira quem não tem arma de fogo: cada função devolve a cor já multiplicada e quanto tapa ----
float tube(float y, float w) {          // a luz de um cilindro visto de lado: 1 ao meio, 0 na borda
	float s = clamp(y / max(w, 0.001), -1.0, 1.0);
	return sqrt(1.0 - s * s);
}
float zone(float x, float from, float to, float aa) { return smoothstep(from - aa, from + aa, x) * smoothstep(to + aa, to - aa, x); }

// O corte que voa: um C de luz com o gume para a frente. `q` em metros, com a origem a meio do gume; `side` = de que lado partiu.
vec4 cut(vec2 q, float R, float form, float kind, vec3 vivid, float age, float side, float seed, float t, float aa, float frail) {
	q.y *= side;
	q.x *= mix(0.80, 0.56, fina);                                   // fundo como um C, e não um arco: a câmara vê-o achatado, e por trás ainda mais
	float thick = R * mix(0.56, 0.20, frail);                       // grosso ao sair, um fio ao fim
	float trace = mix(1.15, 0.55, frail);
	bool dark = form == 7.0 || form == 9.0;                         // o que sai das lâminas do eclipse é noite com um fio de luz
	if (form == 8.0) { q.x += abs(q.y) * 0.46; thick *= 0.92; }                        // a lança: em ponta
	else if (form == 10.0) { thick *= 0.62; q.x += (noise(q.y * 13.0 / R - t * 30.0) - 0.5) * R * 0.16; }   // a catana: fino e a estalar
	else if (form == 7.0) { q.y += R * 0.15; q.x += q.y * 0.22; thick *= 1.28; }         // a foice: mais funda, uma ponta mais comprida
	if (kind == 1.0) { thick *= 1.45; q.x += (noise(q.y * 9.0 / R + t * 14.0) - 0.5) * R * 0.10; }
	else if (kind == 2.0 || kind == 7.0) { trace = 0.45; }
	else if (kind == 3.0) { thick *= 0.55; trace = 1.4; }
	else if (kind == 4.0) { q.x *= 0.60; }
	else if (kind == 5.0) {                                                              // a granada: o corte vai a rodar
		float turn = t * 24.0;
		vec2 c = q + vec2(R, 0.0);
		q = vec2(c.x * cos(turn) - c.y * sin(turn), c.x * sin(turn) + c.y * cos(turn)) - vec2(R, 0.0);
		trace = 0.0;
	} else if (kind == 6.0) { q.x += (noise(q.y * 15.0 / R - t * 34.0) - 0.5) * R * 0.30; }
	float born = smoothstep(0.0, 0.085, age);
	float g = mix(0.45, 1.0, born);
	float far = R * g;
	thick *= g;
	float outer = length(q + vec2(far, 0.0)) - far;                 // + do gume para fora
	float inner = length(q + vec2(far + thick, 0.0)) - far;         // + da borda de dentro para o gume
	float d = max(outer, -inner);
	float solid = smoothstep(aa, -aa, d);
	float m = clamp(-outer / max(inner - outer, 0.001), 0.0, 1.0);    // 0 no gume, 1 na borda de dentro
	vec3 body = mix(vec3(1.0), vivid, smoothstep(0.14, 0.46, m));
	body = mix(body, vivid * vivid, smoothstep(0.60, 1.0, m) * 0.75);
	float dense = solid * mix(1.0, 0.42, smoothstep(0.55, 1.0, m));
	if (dark) {
		body = mix(vec3(1.0), vivid, smoothstep(0.08, 0.26, m));
		body = mix(body, vivid * vivid * 0.10 + vec3(0.015, 0.008, 0.030), smoothstep(0.26, 0.52, m));
		body += vivid * smoothstep(0.86, 1.0, m) * 0.55;
		dense = solid * mix(0.97, 0.80, m);
	}
	vec3 color = body * dense;
	float cover = dense;
	// O gume: uma linha branca de ponta a ponta.
	float front = smoothstep(-far * 1.34, -far * 1.02, q.x);
	float edge = smoothstep(far * 0.052 + aa, far * 0.014, abs(outer + far * 0.026)) * front;
	color = mix(color, vec3(1.0), edge * 0.92);
	cover = max(cover, edge * 0.95);
	float glow = pow(max(0.0, 1.0 - max(d, 0.0) / (R * 0.42)), 2.6) * (1.0 - solid) * front;
	color += mix(vivid * vivid, vivid, 0.6) * glow * 0.70;
	cover = max(cover, glow * 0.55);
	// Atrás dele, dois ecos do gume e o ar rasgado.
	for (int k = 1; k <= 2; k++) {
		float n = float(k);
		float small = far * (1.0 - 0.08 * n);
		float after = n * far * 0.38;
		float o = length(q + vec2(small + after, 0.0)) - small;
		float i = length(q + vec2(small + after + thick * 0.42, 0.0)) - small;
		float line = smoothstep(aa * 1.4, -aa * 1.4, max(o, -i)) * 0.55 / n * born * min(trace, 1.0) * (1.0 - cover);
		color += vivid * line;
		cover = max(cover, line);
	}
	float h = clamp(abs(q.y) / far, 0.0, 1.0);
	float behind = -far + far * sqrt(1.0 - h * h) - q.x;
	float wind = pow(noise(q.y * 15.0 / R + seed * 91.0), 2.6);
	float streak = wind * smoothstep(thick * 0.5, thick * 1.8, behind) * exp(-max(behind, 0.0) * 2.0 / R) * (1.0 - h * h) * born * trace;
	color += mix(vivid, vec3(1.0), 0.30) * streak * 0.85;
	cover = max(cover, streak * 0.55);
	// Ao nascer, abre-se do lado de onde vem a lâmina.
	if (age < 0.09 && kind != 5.0) {
		float turn = atan(q.y, q.x + far);
		float open = mix(1.9, -2.2, smoothstep(0.0, 0.070, age));
		float seen = max(smoothstep(open - 0.3, open + 0.3, turn), smoothstep(0.065, 0.09, age));
		color *= seen;
		cover *= seen;
	}
	return vec4(color, cover);
}

// O golpe, à volta de quem corta: a lâmina varre de um lado ao outro e deixa o arco de luz no ar.
vec4 swing(vec2 p, float R, vec3 vivid, float age, float side, float seed) {
	p.y *= side;
	float r = length(p) / R;
	float a = atan(p.y, p.x);                                      // 0 em frente; + do lado de onde parte
	float w = clamp(age / 0.115, 0.0, 1.0);
	w = 1.0 - (1.0 - w) * (1.0 - w);
	float behind = a - mix(1.95, -1.75, w);
	float arc = step(0.0, behind) * step(a, 2.0) * pow(max(0.0, 1.0 - behind / 2.7), 1.6);
	float band = smoothstep(0.40, 0.95, r) * smoothstep(1.03, 0.985, r);
	float rim = smoothstep(0.88, 0.975, r) * smoothstep(1.03, 0.99, r);
	float grain = 0.55 + 0.75 * noise(r * 26.0 + seed * 40.0);
	float fade = 1.0 - smoothstep(0.105, 0.205, age);
	float lead = exp(-max(behind, 0.0) * 6.0) * step(0.0, behind);
	float light = arc * fade;
	vec3 color = vivid * band * grain * 0.85 + mix(vivid, vec3(1.0), 0.85) * (rim * 0.95 + lead * band * 0.8);
	return vec4(color * light, clamp((band * 0.62 * grain + rim * 0.5) * light, 0.0, 1.0));
}

// As coisas que se atiram inteiras: `x` = distância à ponta, para trás; `y` = de través; em metros.
vec4 thing(float form, float x, float y, vec3 vivid, float t, float aa) {
	vec3 c = vec3(0.0);
	float a = 0.0;
	float up = 0.72 + 0.28 * smoothstep(0.10, -0.10, y);              // a luz vem de cima
	if (form == 2.0) {
		// A broca do BIGORNA: aço com o canal em espiral, a rodar, os fios em brasa e a ponta branca.
		float cone = 0.098 * pow(clamp(x / 0.46, 0.0, 1.0), 0.55);
		float w = x < 0.46 ? cone : (x < 0.52 ? 0.074 : 0.046);
		float twist = asin(clamp(y / max(w, 0.001), -1.0, 1.0));
		float f = fract(twist * 0.30 + x * 9.5 - t * 7.0);
		if (x < 0.46) { w *= 0.88 + 0.20 * f; }                          // a rosca vê-se no recorte
		float round_ = tube(y, w);
		vec3 steel = mix(vec3(0.30, 0.32, 0.37), vec3(0.97, 0.98, 1.0), round_ * up);
		c = x < 0.46 ? steel * mix(0.42, 1.0, smoothstep(0.08, 0.62, f)) : steel * (x < 0.52 ? 0.62 : 0.42);
		float wire = smoothstep(0.80, 0.90, f) * step(x, 0.46);
		c = mix(c, mix(vivid, vec3(1.0), 0.45), wire);
		c = mix(vec3(1.0, 0.98, 0.90), c, smoothstep(0.02, 0.11, x));
		a = smoothstep(w + aa, w - aa, abs(y)) * zone(x, 0.0, 0.60, aa);
	} else if (form == 3.0) {
		// A seringa da BATIDA: agulha, vidro com a dose, êmbolo.
		float w = x < 0.20 ? 0.015 : (x < 0.26 ? mix(0.026, 0.052, (x - 0.20) / 0.06) : (x < 0.54 ? 0.080 : (x < 0.570 ? 0.135 : (x < 0.655 ? 0.022 : 0.085))));
		float round_ = tube(y, w);
		vec3 white = vec3(0.96, 0.98, 1.0) * mix(0.70, 1.0, round_ * up);
		c = white;
		if (x > 0.27 && x < 0.53) {
			float dose = smoothstep(0.49 + aa, 0.49 - aa, x);
			c = mix(vec3(0.86, 0.92, 0.98), vivid * (0.52 + 0.45 * round_), dose);
			c = mix(c, vec3(1.0), smoothstep(0.018, 0.010, abs(y + 0.034)) * 0.85);      // o brilho do vidro
			c = mix(c, vec3(1.0), step(0.02, y) * smoothstep(0.30, 0.10, abs(fract(x * 17.0) - 0.5)) * 0.75);
			c = mix(white, c, smoothstep(w - 0.004, w - 0.018, abs(y)));
		}
		a = smoothstep(w + aa, w - aa, abs(y)) * zone(x, 0.0, 0.690, aa);
	} else if (form == 4.0) {
		// O arpéu do GANCHO: haste, argola e quatro braços a rodar em volta dela.
		float d = max(abs(y) - 0.030, max(0.03 - x, x - 0.52));
		d = min(d, abs(length(vec2(x - 0.575, y)) - 0.056) - 0.019);
		float barb = 1.0;
		for (int k = 0; k < 2; k++) {
			float s = max(abs(cos(t * 7.0 + float(k) * 1.5708)), 0.16);
			vec2 e = vec2(x - 0.24, abs(y) / s);
			float turn = atan(e.y, -e.x);
			float arm = abs(length(e) - 0.225) - mix(0.042, 0.022, clamp(turn / 1.8, 0.0, 1.0));
			d = min(d, max(arm, (turn - 1.80) * 0.2) * mix(s, 1.0, 0.5));
			float tip = (abs(x - 0.300) * 0.75 + abs(abs(y) / s - 0.215) - 0.062) * mix(s, 1.0, 0.5);
			barb = min(barb, tip);
			d = min(d, tip);
		}
		vec3 steel = mix(vec3(0.42, 0.45, 0.50), vec3(0.96, 0.97, 1.0), smoothstep(0.02, -0.05, d + y * 0.12) * up);
		c = mix(steel, vivid * 1.05, smoothstep(0.012, -0.006, barb) * 0.85);
		c = mix(c, vec3(1.0), smoothstep(0.05, 0.0, x) * 0.6);
		a = smoothstep(aa, -aa, d);
	} else if (form == 5.0) {
		// O virote da besta do FAÍSCA: ponta farpada, haste, penas, e a corrente a estalar à volta.
		float w = 0.115 * clamp(x / 0.24, 0.0, 1.0);
		float head = smoothstep(w + aa, w - aa, abs(y)) * zone(x, 0.0, 0.24, aa) * max(step(x, 0.150), smoothstep(-aa, aa, abs(y) - (x - 0.150) * 1.15));
		float shaft = smoothstep(0.020 + aa, 0.020 - aa, abs(y)) * zone(x, 0.12, 0.76, aa);
		float v = 0.020 + clamp((x - 0.54) / 0.10, 0.0, 1.0) * 0.095;
		float vane = smoothstep(v + aa, v - aa, abs(y)) * smoothstep(0.54, 0.56, x) * smoothstep(0.76 + aa, 0.76 - aa, x + (0.10 - abs(y)) * 0.7);
		float zig = abs(y - (noise(x * 11.0 - t * 38.0) - 0.5) * 0.30);
		float spark = smoothstep(0.016, 0.004, zig) * zone(x, 0.16, 0.74, 0.06) * (1.0 - max(head, vane));
		a = max(max(head, shaft), max(vane, spark * 0.8));
		vec3 dark = vivid * vivid * 0.42;
		c = mix(vivid, dark, vane * smoothstep(0.55, 0.30, abs(fract((x + abs(y) * 0.8) * 24.0) - 0.5)) * 0.8);
		c = mix(c, vec3(1.0), max(max(head * smoothstep(0.004, -0.012, abs(y) - w * 0.62), shaft), spark));
	} else {
		// A folha do BROTO: bicuda, com as nervuras acesas, a rebolar no ar.
		float roll = max(abs(cos(t * 6.0)), 0.42);
		float yy = y / roll;
		float s = clamp(x / 0.52, 0.0, 1.0);
		float w = 0.165 * sin(3.1416 * pow(s, 0.80)) * (1.0 - 0.18 * s);
		float leaf = smoothstep(w + aa, w - aa, abs(yy)) * step(0.0, x) * step(x, 0.52);
		float stalk = smoothstep(0.014 + aa, 0.014 - aa, abs(y)) * zone(x, 0.50, 0.64, aa);
		float vein = smoothstep(0.020, 0.008, abs(yy)) * step(x, 0.50);
		float ribs = smoothstep(0.20, 0.06, abs(fract((x + abs(yy) * 0.9) * 13.0) - 0.5)) * 0.55 * smoothstep(w, w * 0.6, abs(yy));
		c = vivid * mix(0.62, 1.0, smoothstep(-w, w, -yy)) * mix(1.0, 0.72, smoothstep(w * 0.7, w, abs(yy)));
		c = mix(c, vec3(0.98, 1.0, 0.86), max(vein, ribs));
		a = max(leaf, stalk);
	}
	return vec4(c * a, a);
}

// O rasto de cada uma, dobrado com o caminho: `s` = distância à cabeça, `far` = o que ela já andou, `u` = 1 na cabeça.
vec4 wake(float form, float s, float far, float y, float u, vec3 vivid, float t, float seed) {
	float a = 0.0;
	vec3 c = vivid;
	float x = far - s;                                              // parado no ar: é ela que o vai desenhando
	if (form == 2.0) {
		float w = 0.030 + 0.075 * (1.0 - u);
		float coil = min(abs(y - sin(x * 13.0) * w), abs(y + sin(x * 13.0) * w));
		a = smoothstep(0.022, 0.006, coil) * u * 0.75 + smoothstep(0.07, 0.0, abs(y)) * u * u * 0.35;
	} else if (form == 3.0) {
		// O batimento: uma linha direita com o coração a bater nela.
		float f = fract(x / 0.62);
		float beat = 0.045 * exp(-pow((f - 0.22) / 0.05, 2.0)) + 0.150 * exp(-pow((f - 0.46) / 0.028, 2.0)) - 0.100 * exp(-pow((f - 0.54) / 0.028, 2.0)) + 0.040 * exp(-pow((f - 0.74) / 0.06, 2.0));
		float slope = f > 0.38 && f < 0.62 ? 3.6 : 1.0;
		a = smoothstep(0.030, 0.008, abs(y - beat) / slope) * u;
		c = mix(vivid, vec3(1.0), 0.45);
	} else if (form == 4.0) {
		// A corrente: um elo de frente, outro de lado.
		float k = s / 0.105;
		float f = (fract(k) - 0.5) * 0.105;
		float ring = abs(length(vec2(f * 0.80, y)) - 0.036) - 0.012;
		float bar = max(abs(f) - 0.056, abs(y) - 0.012);
		a = smoothstep(0.008, -0.006, mod(floor(k), 2.0) < 0.5 ? ring : bar) * smoothstep(0.0, 0.25, u);
		c = mix(vec3(0.80, 0.83, 0.88), vivid, 0.30);
	} else if (form == 5.0) {
		float zig = abs(y - (noise(x * 10.0 + floor(t * 24.0) * 7.0) - 0.5) * 0.30 * (1.2 - u));
		a = smoothstep(0.030, 0.006, zig) * u * (0.6 + 0.4 * noise(t * 30.0 + seed * 9.0)) + smoothstep(0.09, 0.0, zig) * u * 0.30;
		c = mix(vivid, vec3(1.0), 0.55 * u);
	} else {
		// As folhinhas que vai largando.
		float k = x / 0.30;
		float n = floor(k);
		float f = (fract(k) - 0.5) * 0.30;
		vec2 q = vec2(f, y - (hash(n * 3.7 + seed) - 0.5) * 0.17);
		float turn = hash(n * 5.1) * 6.28 + t * 5.0;
		q = vec2(q.x * cos(turn) - q.y * sin(turn), q.x * sin(turn) + q.y * cos(turn));
		a = smoothstep(0.0, 0.012, 0.030 * (1.0 - pow(abs(q.x) / 0.062, 2.0)) - abs(q.y)) * u * 0.9;
		c = mix(vivid, vec3(1.0, 1.0, 0.8), 0.25);
	}
	a = clamp(a, 0.0, 1.0);
	return vec4(c * a, a * 0.9);
}

void fragment() {
	vec2 grain = fwidth(at);
	float r = shape.x;
	float len = span.x;
	vec2 p = at;
	float u = mix(span.y, span.z, clamp(p.x / len, 0.0, 1.0));      // 0 na cauda da rajada, 1 na cabeça
	float t = TIME + shape.z * 7.0;
	vec3 vivid = tint.rgb;
	float form = floor(shape.y / 8.0 + 0.01);
	if (form > 0.5 && span.w != 1.0) {
		float kind = shape.y - form * 8.0;
		float side = shape.z > 1.5 ? -1.0 : 1.0;
		float seed = fract(shape.z);
		float aa = clamp(max(grain.x, grain.y), 0.003, 0.05);
		vec4 seen;
		if (span.w > 2.5) {
			seen = swing(p, len, vivid, more.y, side, seed);
		} else if (span.w > 1.5) {
			seen = wake(form, (1.0 - u) * more.z / r, more.y * 15.5 / r, p.y / r, u, vivid, t, seed);
		} else if (form == 1.0 || form > 6.5) {
			seen = cut(p - vec2(len, 0.0), r, form, kind, vivid, more.y, side, seed, t, aa, more.z);
		} else {
			// Inteira, com um fio de luz da cor de quem a atirou à volta do recorte (nada de halos redondos: não é uma bola).
			vec2 q = vec2(len - p.x, p.y) / r;
			seen = thing(form, q.x, q.y, vivid, t, aa / r);
			float ink = min(1.0, thing(form, q.x, q.y, vivid, t, aa / r + 0.020).a * 2.4) * (1.0 - seen.a);
			seen += vec4(vec3(0.03, 0.05, 0.09) * ink, ink * 0.92);                        // o contorno
			float around = min(1.0, thing(form, q.x, q.y, vivid, t, aa / r + 0.065).a * 1.5) * (1.0 - seen.a);
			seen += vec4(vivid * around, around * 0.75);
		}
		if (more.w > 0.5) {
			seen *= 0.40 + 0.45 * smoothstep(0.30, 0.60, noise((p.x + p.y) * 9.0 - t * 14.0));
		}
		ALBEDO = seen.rgb * tint.a;
		ALPHA = clamp(seen.a * tint.a, 0.0, 1.0);
	} else if (span.w > 0.5) {
		// O clarão no chão: só luz, sem escurecer nada.
		float d = length(vec2(p.x - clamp(p.x, 0.0, len), p.y)) / (r * 6.5);
		float pool = pow(max(0.0, 1.0 - d), 2.2) * smoothstep(-0.2, 0.7, u) * tint.a;
		ALBEDO = vivid * pool;
		ALPHA = pool * 0.25;
	} else {
		float style = shape.y;
		float thin = mix(0.42, 1.0, smoothstep(0.0, 0.75, u));       // a cauda afina
		thin *= mix(1.0, 0.35 + 0.65 * smoothstep(1.02, 0.80, u), fina);
		float heat = mix(0.55, 1.0, smoothstep(0.0, 0.6, u));
		float d;
		if (style > 2.5 && style < 3.5) {
			// A meia-lua: um arco virado para a frente, a afinar até às pontas, com a energia a ficar para trás.
			vec2 q = vec2(p.x - len, p.y) + vec2(r * 4.6, 0.0);
			float turn = abs(atan(q.y, q.x)) / 1.25;
			float bow = length(q) - r * 5.2;
			float ends = 1.0 - turn * turn;
			d = turn < 1.0 ? abs(bow) / max(ends, 0.02) * (bow < 0.0 ? 0.62 : 1.0) : r * 99.0;
			thin = 0.9;
			heat = 1.0;
		} else {
			if (style > 1.5 && style < 2.5) {
				p.y = abs(p.y) - r * 1.15;                              // duas rajadas lado a lado
				thin *= 0.72;
			} else if (style > 5.5 && style < 6.5) {
				p.y += (noise(p.x * 5.5 / max(r, 0.05) * 0.11 - t * 26.0) - 0.5) * r * 3.6 * smoothstep(1.0, 0.75, u);
			} else if (style > 3.5 && style < 4.5) {
				thin *= 0.80;
			}
			d = length(vec2(p.x - clamp(p.x, 0.0, len), p.y));
		}
		float body = r * thin;
		if (style > 0.5 && style < 1.5 || style > 4.5 && style < 5.5) {
			// As pesadas fervem: a borda anda à volta.
			body *= 1.0 + 0.16 * sin(p.x * 21.0 - t * 34.0) * sin(p.y * 24.0 + t * 19.0);
		}
		float aa = style > 2.5 && style < 3.5 ? r * 0.16 : max(fwidth(d), r * 0.10);
		float inner = body * mix(0.44, 0.30, fina);
		float core = smoothstep(inner + aa, inner - aa, d);
		float solid = smoothstep(body + aa, body - aa, d);
		float glow = pow(max(0.0, 1.0 - d / (r * halo)), 2.6);
		// Uma pulsação corre pela rajada, da cauda para a cabeça.
		float beat = 0.95 + 0.05 * sin(p.x * 9.0 - t * 50.0);
		vec3 deep = vivid * vivid;                                     // mais carregada na borda
		vec3 color = mix(deep, vivid, 0.55) * glow * 0.95;
		float cover = glow * 0.78;
		color = mix(color, vivid * 1.05, solid * heat);
		color = mix(color, mix(vivid, vec3(1.0), 0.88), core * heat);
		cover = max(cover, solid * heat);
		if (more.x > 0.5 && style != 3.0) {
			// Carregada: um anel de energia enrola-se à volta dela.
			float wrap = abs(p.y - sin(p.x * 11.0 - t * 30.0) * r * 1.9);
			float coil = smoothstep(r * 0.42, 0.0, wrap) * smoothstep(-0.02, 0.10, p.x) * smoothstep(len + 0.02, len - 0.10, p.x);
			color += mix(vivid, vec3(1.0), 0.45) * coil * 0.85;
			cover = max(cover, coil * 0.7);
		}
		if (style > 3.5 && style < 4.5) {
			// A de precisão leva dois fios de luz em espiral.
			float wind = sin(p.x * 7.0 - t * 22.0) * r * 1.7;
			float wires = smoothstep(r * 0.26, 0.0, min(abs(p.y - wind), abs(p.y + wind))) * step(0.0, p.x) * step(p.x, len);
			color += mix(vivid, vec3(1.0), 0.35) * wires * 0.7 * u;
			cover = max(cover, wires * 0.5 * u);
		}
		float seen = tint.a;
		if (more.w > 0.5) {
			// A fantasma: em pedaços, a meio aparecer.
			seen *= 0.40 + 0.45 * smoothstep(0.30, 0.60, noise(p.x * 9.0 - t * 14.0));
		}
		ALBEDO = color * beat * seen;
		ALPHA = clamp(cover * seen, 0.0, 1.0);
	}
}
