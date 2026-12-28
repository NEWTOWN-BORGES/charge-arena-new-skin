shader_type spatial;
// The robot's face: a dark glass screen with glowing eyes drawn as distance fields, so every
// style stays crisp from the gallery close-up down to a few pixels in the arena.
// style: 0 capsule, 1 dots, 2 bars, 3 square, 4 slant, 5 monocle, 6 visor, 7 equalizer,
//        8 single, 9 rings, 10 stars, 11 arcs, 12 slits, 13 sweet,
//        14 grandpa, 15 cabin, 16 veteran, 17 doctor, 18 astro, 19 ninja, 20 broken, 21 noble, 22 hero, 23 dusk, 24 void.  mood: 0 calm, 1 happy, 2 dizzy,
//        3 angry (season two's corrupted friends: brows slanting down to the middle).
// Moods 4+ are the screen's emotions (BIT's face is a real screen): 4 laugh, 5 sad, 6 surprised,
// 7 in love, 8 star-struck, 9 KO, 10 focus (crosshair), 11 sleepy, 12 wink, 13 confused,
// 14 cool (shades), 15 scared, 16 alert (!), 17 low battery, 18 trophy, 19 rage.
// Each draws in the eye colour plus an accent colour of its own (hearts pink, tears blue…).
// "single" (GANCHO, one eye in a porthole) draws every mood with that eye and one brow above it
// (single_face): a V when angry, a Λ when sad, cocked when confused… with a pirate's eye patch for
// "cool" and a gold doubloon for the trophy.
// "sweet" (the new BROTO) has big round eyes with two glints, a wide smile and blushing cheeks.
// "grandpa" (the new ROSCA) is not one screen but the two round lenses of his glasses.
// "cabin" (the new BIGORNA) is an excavator's windscreen: two heavy square eyes under slanted lids.
// "veteran" (the new SALVO) is a slit in the armour with two tired eyes; his mouth is the loudspeaker below.
// "doctor" (the new BATIDA) is a heart-shaped visor with a kind face: lashes, soft brows and blushing cheeks.
// "astro" (the new ÓRBITA) is a full-moon screen: two ringed eyes, one behind a slowly turning measuring
// reticle, a raised brow and the small smile of someone who has already done the sums.
// "ninja" (the new FAÍSCA) is a folded band between hood and mask: two straight slanted eyes and no mouth, so the
// eyes say it all; now and then a spark jumps from one to the other.
// "broken" (the new MAGNUS) is a cracked visor under a heavy brow: one eye burns, the other keeps losing the signal, and
// once in a while, for a blink, a golden sun shows up that he cannot place. "noble" (MAGNUS IMPERADOR) is the same
// visor, whole: two calm eyes of light. Neither has a mouth on the screen.
// "hero" (the new HÉLIO) keeps the eyes he always had, two suns with their ring, now under the golden V of his brow;
// "dusk" (HÉLIO POENTE) is the same visor with the sun going down in it: half discs cut by the brow, a slit in each.
// "void" (the new ECLIPSE) is a narrow V in a closed mask with two shards of red light. He never smiles: in every mood
// they only narrow, flare up, gutter or go out, and where the others show a heart or a star he shows a black sun.
// "slits" fills a narrow eye slit cut into a hull, not a screen: two bars nearly its height.
render_mode unshaded, shadows_disabled;

uniform vec4 eye_color : source_color = vec4(0.5, 0.95, 1.0, 1.0);
uniform vec4 glass : source_color = vec4(0.035, 0.05, 0.075, 1.0);
uniform int style = 0;
uniform int mood = 0;
uniform float aspect = 1.45;
uniform float seed = 0.0;
uniform float mouth = 0.0;
uniform float brightness = 1.6;
uniform float serio = 0.0;         // o olho só, em sossego: não passeia nem descansa (o REI DOS MARES)
uniform float evil = 0.0;          // um corrompido: as emoções do olho só são todas malévolas e vermelhas

float sd_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float sd_ring(vec2 p, float r, float t) {
	return abs(length(p) - r) - t;
}

float sd_arch(vec2 p, float r, float t) {
	// Upper half ring: the "^" of a smiling eye.
	return p.y > 0.0 ? abs(length(p) - r) - t : length(vec2(abs(p.x) - r, p.y)) - t;
}

float sd_star(vec2 p, float r, float rf) {
	const vec2 k1 = vec2(0.809016994375, -0.587785252292);
	const vec2 k2 = vec2(-k1.x, k1.y);
	p.x = abs(p.x);
	p -= 2.0 * max(dot(k1, p), 0.0) * k1;
	p -= 2.0 * max(dot(k2, p), 0.0) * k2;
	p.x = abs(p.x);
	p.y -= r;
	vec2 ba = rf * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

mat2 turn(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}


float sd_seg(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a, ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - r;
}

float dot2(vec2 v) { return dot(v, v); }

float sd_heart(vec2 p, float s) {
	// Tip at the origin, height about s.
	p /= s;
	p.x = abs(p.x);
	float d;
	if (p.y + p.x > 1.0) d = sqrt(dot2(p - vec2(0.25, 0.75))) - sqrt(2.0) / 4.0;
	else d = sqrt(min(dot2(p - vec2(0.0, 1.0)), dot2(p - 0.5 * max(p.x + p.y, 0.0)))) * sign(p.x - p.y);
	return d * s;
}

float smile(vec2 m, float r, float t) {
	return m.y < 0.0 ? abs(length(m) - r) - t : length(vec2(abs(m.x) - r, m.y)) - t;
}

float frown(vec2 m, float r, float t) { return smile(vec2(m.x, -m.y), r, t); }

float open_mouth(vec2 m, float r) { return max(length(m) - r, m.y); }

float wavy(vec2 m, float w, float a, float f) {
	return max(abs(m.y - a * sin(m.x * f + TIME * 6.0)) - 0.013, abs(m.x) - w);
}

float zigzag(vec2 m, float w) {
	float tri = 0.03 * (abs(fract(m.x * 9.0) - 0.5) * 4.0 - 1.0);
	return max(abs(m.y - tri) - 0.012, abs(m.x) - w);
}

float letter_z(vec2 q, float s) {
	float d = sd_seg(q, vec2(-s, s), vec2(s, s), s * 0.22);
	d = min(d, sd_seg(q, vec2(s, s), vec2(-s, -s), s * 0.22));
	return min(d, sd_seg(q, vec2(-s, -s), vec2(s, -s), s * 0.22));
}

float drop(vec2 q, float r) {
	// A drop of water: round below, pointed above.
	return min(length(q) - r, max(sd_seg(q, vec2(0.0), vec2(0.0, r * 2.2), r * 0.25) - r * 0.6 + q.y * 0.45, -q.y));
}

// Screen emotions: main shape (eye colour) in .x, accent shape in .y.
vec2 emote(vec2 p, vec2 at, float gap) {
	float big = 9.0;
	float d = big, a = big;
	vec2 L = at - vec2(-gap, 0.0), R = at - vec2(gap, 0.0);
	vec2 m = p - vec2(0.0, -0.2);
	if (mood == 4) {
		d = min(sd_arch(L + vec2(0.0, 0.03), 0.09, 0.03), sd_arch(R + vec2(0.0, 0.03), 0.09, 0.03));
		float bounce = 0.012 * sin(TIME * 18.0);
		d = min(d, open_mouth(m - vec2(0.0, 0.05 + bounce), 0.11));
		a = length(m - vec2(0.0, -0.02 + bounce) ) - 0.035;   // a língua
	} else if (mood == 5) {
		d = min(sd_box(turn(-0.35) * L, vec2(0.1, 0.03), 0.03), sd_box(turn(0.35) * R, vec2(0.1, 0.03), 0.03));
		d = min(d, frown(m + vec2(0.0, 0.03), 0.08, 0.016));
		float fall = fract(TIME * 0.7);
		a = drop(L - vec2(0.03, -0.09 - fall * 0.22), 0.03);
	} else if (mood == 6) {
		d = min(sd_ring(L, 0.12, 0.028), sd_ring(R, 0.12, 0.028));
		d = min(d, min(length(L) - 0.035, length(R) - 0.035));
		d = min(d, sd_ring(m - vec2(0.0, -0.02), 0.05, 0.016));
	} else if (mood == 7) {
		float beat = 1.0 + 0.12 * pow(abs(sin(TIME * 4.0)), 6.0);
		a = min(sd_heart(L + vec2(0.0, 0.11 * beat), 0.24 * beat), sd_heart(R + vec2(0.0, 0.11 * beat), 0.24 * beat));
		d = smile(m - vec2(0.0, 0.03), 0.07, 0.015);
	} else if (mood == 8) {
		a = min(sd_star(turn(TIME * 1.5) * L, 0.14, 0.45), sd_star(turn(-TIME * 1.5) * R, 0.14, 0.45));
		d = open_mouth(m - vec2(0.0, 0.05), 0.1);
	} else if (mood == 9) {
		for (int i = 0; i < 2; i++) {
			vec2 q = i == 0 ? L : R;
			d = min(d, min(sd_seg(q, vec2(-0.08), vec2(0.08), 0.025), sd_seg(q, vec2(-0.08, 0.08), vec2(0.08, -0.08), 0.025)));
		}
		d = min(d, wavy(m, 0.13, 0.025, 40.0));
		vec2 orbit = vec2(cos(TIME * 4.0), sin(TIME * 4.0) * 0.3) * 0.25 + vec2(0.0, 0.3);
		a = sd_star(p - orbit, 0.05, 0.45);
	} else if (mood == 10) {
		vec2 c = turn(TIME * 0.8) * (p - vec2(0.0, 0.02));
		a = sd_ring(c, 0.22, 0.016);
		for (int i = 0; i < 4; i++) {
			vec2 r = turn(float(i) * 1.5708) * c;
			a = min(a, sd_seg(r, vec2(0.0, 0.14), vec2(0.0, 0.3), 0.016));
		}
		a = min(a, length(c) - 0.03 * (1.0 + 0.3 * sin(TIME * 10.0)));
		d = min(sd_box(L - vec2(-0.08, 0.0), vec2(0.07, 0.02), 0.02), sd_box(R - vec2(0.08, 0.0), vec2(0.07, 0.02), 0.02));
	} else if (mood == 11) {
		d = min(sd_box(L, vec2(0.09, 0.016), 0.016), sd_box(R, vec2(0.09, 0.016), 0.016));
		d = min(d, length(m - vec2(0.0, 0.02)) - 0.03 - 0.01 * sin(TIME * 2.0));
		for (int i = 0; i < 3; i++) {
			float k = fract(TIME * 0.35 + float(i) / 3.0);
			vec2 z = p - vec2(gap * 0.3 + k * 0.1, 0.1 + k * 0.24);
			a = min(a, letter_z(z, 0.025 + 0.035 * k) + (k > 0.9 ? 1.0 : 0.0));
		}
	} else if (mood == 12) {
		d = min(sd_box(L, vec2(0.065, 0.12), 0.065), sd_arch(R + vec2(0.0, 0.03), 0.09, 0.028));
		d = min(d, smile(m - vec2(0.03, 0.02), 0.08, 0.016));
		a = sd_star(p - vec2(gap + 0.2, 0.18), 0.05 * (0.7 + 0.3 * sin(TIME * 6.0)), 0.45);
	} else if (mood == 13) {
		d = min(sd_ring(L, 0.11, 0.026), length(R) - 0.045);
		d = min(d, wavy(m, 0.11, 0.02, 30.0));
		vec2 q = p - vec2(0.0, 0.25 + 0.02 * sin(TIME * 3.0));
		float hook = abs(length(q - vec2(0.0, 0.05)) - 0.055) - 0.017;
		if (q.x < 0.0 && q.y < 0.05) hook = big;
		a = min(hook, sd_seg(q, vec2(0.0, -0.005), vec2(0.0, -0.04), 0.017));
		a = min(a, length(q - vec2(0.0, -0.085)) - 0.02);
	} else if (mood == 14) {
		d = min(sd_box(L - vec2(0.0, 0.01), vec2(0.13, 0.075), 0.05), sd_box(R - vec2(0.0, 0.01), vec2(0.13, 0.075), 0.05));
		d = min(d, sd_box(at - vec2(0.0, 0.05), vec2(gap - 0.1, 0.015), 0.01));
		d = min(d, sd_seg(m, vec2(-0.06, 0.0), vec2(0.07, 0.03), 0.014));
		float shine = fract(TIME * 0.4) * 2.0 - 0.5;
		a = max(min(sd_box(L - vec2(0.0, 0.01), vec2(0.13, 0.075), 0.05), sd_box(R - vec2(0.0, 0.01), vec2(0.13, 0.075), 0.05)),
				abs(p.x * 0.4 + p.y - shine) - 0.02);
	} else if (mood == 15) {
		vec2 shake = vec2(sin(TIME * 60.0), cos(TIME * 47.0)) * 0.008;
		d = min(sd_ring(L + shake, 0.1, 0.02), sd_ring(R + shake, 0.1, 0.02));
		d = min(d, min(length(L + shake) - 0.03, length(R + shake) - 0.03));
		d = min(d, zigzag(m + shake, 0.12));
		a = drop(p - vec2(-gap - 0.17, 0.12 - fract(TIME * 0.8) * 0.12), 0.03);
	} else if (mood == 16) {
		float on = step(0.5, fract(TIME * 2.5));
		vec2 q = p - vec2(0.0, 0.0);
		float tri = abs(max(abs(q.x) * 0.866 + (q.y + 0.06) * 0.5, -(q.y + 0.06)) - 0.17) - 0.02;
		a = min(tri, min(sd_seg(q, vec2(0.0, 0.06), vec2(0.0, -0.03), 0.022), length(q - vec2(0.0, -0.08)) - 0.022));
		a += (1.0 - on) * 0.03;
	} else if (mood == 17) {
		vec2 q = p - vec2(0.0, 0.02);
		d = min(abs(sd_box(q, vec2(0.26, 0.13), 0.03)) - 0.016, sd_box(q - vec2(0.29, 0.0), vec2(0.02, 0.05), 0.01));
		a = sd_box(q - vec2(-0.2, 0.0), vec2(0.035, 0.085), 0.01) + (step(0.5, fract(TIME * 1.5)) * 0.04);
	} else if (mood == 18) {
		vec2 q = p - vec2(0.0, 0.03 + 0.015 * sin(TIME * 3.0));
		a = max(length(q - vec2(0.0, 0.09)) - 0.15, q.y - 0.09);
		a = min(a, sd_box(q - vec2(0.0, 0.1), vec2(0.17, 0.02), 0.01));
		a = min(a, min(sd_ring(q - vec2(-0.16, 0.03), 0.05, 0.014), sd_ring(q - vec2(0.16, 0.03), 0.05, 0.014)));
		a = min(a, sd_box(q - vec2(0.0, -0.1), vec2(0.022, 0.05), 0.01));
		a = min(a, sd_box(q - vec2(0.0, -0.17), vec2(0.09, 0.022), 0.01));
		d = sd_star(turn(TIME) * (q - vec2(0.0, 0.0)), 0.045, 0.45);
		for (int i = 0; i < 3; i++) {
			float k = fract(TIME * 0.6 + float(i) * 0.33);
			vec2 sp = vec2(sin(float(i) * 2.4) * 0.35, -0.1 + k * 0.4);
			d = min(d, sd_star(p - sp, 0.03 * (1.0 - k), 0.45));
		}
	} else if (mood == 19) {
		for (int i = 0; i < 2; i++) {
			float side = i == 0 ? -1.0 : 1.0;
			vec2 q = i == 0 ? L : R;
			vec2 b = turn(-0.6 * side) * (q - vec2(0.0, 0.07));
			d = min(d, min(sd_box(b, vec2(0.14, 0.028), 0.022), max(length(q + vec2(0.0, 0.02)) - 0.09, b.y + 0.05)));
		}
		d = min(d, zigzag(m - vec2(0.0, 0.01), 0.13));
		// Fumo/raiva: um símbolo de veia a pulsar no canto.
		vec2 v = p - vec2(0.0, 0.27);
		float pulse = 1.0 + 0.2 * sin(TIME * 12.0);
		v /= pulse;
		for (int i = 0; i < 4; i++) {
			vec2 r = turn(float(i) * 1.5708 + 0.785) * v;
			a = min(a, sd_arch(r - vec2(0.0, 0.05), 0.035, 0.012));
		}
	}
	return vec2(d, a);
}

// ---------------------------------------------------------------------------------------------
// "single" (o GANCHO): um olho só, na vigia, e uma sobrancelha por cima que diz o que ele sente.
// A sobrancelha: y(x) = y0 + arch·(1 − u²) + vee·|u| + tilt·u, com u = x / w. arch > 0 arqueia-a;
// vee > 0 dobra-a em V (zangado: desce para o meio); vee < 0 em Λ (triste, aflito); tilt levanta
// um dos lados (desconfiado, convencido). Mais fina nas pontas.
float brow(vec2 p, float y0, float arch, float vee, float tilt, float w, float t) {
	if (evil > 0.5) {
		// Corrompido: a sobrancelha é sempre um V carregado (malévola), mais grossa.
		vee = min(max(vee, 0.0) + 0.11, 0.24);
		y0 -= 0.02;
		arch *= 0.25;
		tilt *= 0.5;
		t *= 1.18;
	}
	float u = clamp(p.x / w, -1.0, 1.0);
	float y = y0 + arch * (1.0 - u * u) + vee * abs(u) + tilt * u;
	float th = t * (1.0 - 0.45 * u * u);
	if (abs(p.x) > w) return length(p - vec2(u * w, y)) - th;
	float slope = (-2.0 * arch * u + vee * sign(u) + tilt) / w;
	return abs(p.y - y) / sqrt(1.0 + slope * slope) - th;
}

// O olho aberto: a íris acesa com um fio escuro por dentro da borda, a menina escura (a olhar
// para `look`) e um brilho nela.
float cy_eye(vec2 q, float r, vec2 look, float pr) {
	float d = length(q) - r;
	d = max(d, -(abs(length(q) - r + 0.05) - 0.011));
	if (evil > 0.5) {
		// Corrompido: a menina é uma fenda (olho de fera) e não tem brilho.
		vec2 e = (q - look) / vec2(pr * 0.38, pr * 1.25);
		return max(d, -((length(e) - 1.0) * pr * 0.38));
	}
	d = max(d, -(length(q - look) - pr));
	return min(d, length(q - look - vec2(-0.4, 0.4) * pr) - pr * 0.3);
}

// A pálpebra de cima: corta o olho acima de h(x) = h0 + vee·|x| + tilt·x e desenha a linha dela.
float cy_lid(float d, vec2 q, float r, float h0, float vee, float tilt) {
	float h = q.y - (h0 + vee * abs(q.x) + tilt * q.x);
	float line = max(abs(h) - 0.022, length(q) - r - 0.02);
	return min(max(d, h), line);
}

// Uma caveira (o olho do corrompido quando destrói alguém, o dobrão amaldiçoado): o crânio, o
// queixo, as órbitas, o nariz e os dentes, do tamanho `s`.
float sd_skull(vec2 q, float s) {
	q /= s;
	float d = min(length(q - vec2(0.0, 0.03)) - 0.15, sd_box(q - vec2(0.0, -0.11), vec2(0.085, 0.06), 0.03));
	d = max(d, -min(length(q - vec2(-0.06, 0.02)) - 0.045, length(q - vec2(0.06, 0.02)) - 0.045));
	d = max(d, -(length(q - vec2(0.0, -0.055)) - 0.02));
	float teeth = max(abs(fract(q.x / 0.045 + 0.5) - 0.5) * 0.045 - 0.006, abs(q.y + 0.13) - 0.035);
	d = max(d, -teeth);
	return d * s;
}

// Olho às voltas (tonto): uma espiral a girar.
float cy_spiral(vec2 q, float r, float turns, float spin) {
	float l = length(q);
	float k = r / turns;
	float s = fract(l / k - (atan(q.y, q.x) + spin) / 6.2831853);
	return max(min(s, 1.0 - s) * k - 0.02, l - r - 0.01);
}

// Os olhos-símbolo do GANCHO. Devolve (forma na cor do olho, forma na cor de destaque).
vec2 single_face(vec2 p, float lid) {
	float big = 9.0;
	float d = big, a = big;
	vec2 ctr = vec2(0.0, -0.06);
	vec2 q = p - ctr;
	vec2 qb = vec2(q.x, q.y / lid);          // o olho a pestanejar (a sobrancelha fica)
	float R = 0.19;
	float W = 0.25;
	if (mood == 0 && serio > 0.5) {
		// Sério: a pálpebra a meio, o olhar em frente, sem piscar para os lados, e a sobrancelha direita e carregada.
		vec2 firme = vec2(0.020 * sin(TIME * 0.35 + seed), -0.012);
		d = cy_lid(cy_eye(qb, R, firme, 0.082), qb, R, 0.055, 0.16, 0.0);
		d = min(d, brow(p, 0.170, 0.0, 0.070, 0.0, W, 0.038));
	} else if (mood == 0) {
		// Calmo: olha à volta, devagar; sobrancelha descansada.
		vec2 look = vec2(0.045 * sin(TIME * 0.6 + seed), 0.025 * sin(TIME * 0.9 + seed * 2.0));
		d = cy_eye(qb, R, look, 0.09);
		if (evil > 0.5) {
			d = cy_lid(d, qb, R, 0.05, 0.45, 0.0);   // corrompido: o olho meio fechado, a tramar
		}
		d = min(d, brow(p, 0.245, 0.035, 0.0, 0.0, W, 0.03));
	} else if (mood == 1) {
		// Contente: olho fechado em "^", sobrancelha alta e arqueada.
		d = sd_arch(q + vec2(0.0, 0.04), 0.15, 0.034);
		d = min(d, brow(p, 0.27, 0.06, 0.0, 0.0, W, 0.03));
	} else if (mood == 2) {
		// Tonto: espiral a rodar, sobrancelha aos baloiços.
		d = cy_spiral(q, R, 2.6, TIME * 7.0);
		d = min(d, brow(p, 0.26, 0.02, 0.0, 0.09 * sin(TIME * 4.0), W, 0.028));
	} else if (mood == 3) {
		// Zangado: a sobrancelha em V a descer para o meio e o olho meio fechado por baixo dela.
		d = cy_lid(cy_eye(qb, R, vec2(0.0, -0.035), 0.075), qb, R, 0.02, 0.6, 0.0);
		d = min(d, brow(p, 0.15, 0.0, 0.15, 0.0, W, 0.036));
	} else if (mood == 4) {
		// A rir às gargalhadas: olho em "^" aos saltos e lágrimas de riso a saltar dos lados.
		float bounce = 0.018 * sin(TIME * 18.0);
		d = sd_arch(q + vec2(0.0, 0.05 + bounce), 0.15, 0.036);
		d = min(d, brow(p - vec2(0.0, bounce * 1.5), 0.3, 0.06, 0.0, 0.0, W, 0.03));
		for (int i = 0; i < 2; i++) {
			float side = i == 0 ? -1.0 : 1.0;
			float k = fract(TIME * 1.4 + float(i) * 0.5);
			if (evil > 0.5) {
				// Corrompido: em vez de lágrimas de riso, faúlhas a subir (uma gargalhada malvada).
				vec2 at = vec2(side * (0.22 + 0.04 * sin(k * 9.0 + float(i))), -0.14 + k * 0.44);
				vec2 f = p - at;
				a = min(a, drop(vec2(f.x, -f.y), 0.03 * (1.0 - 0.6 * k)));
			} else {
				vec2 at = vec2(side * (0.21 + k * 0.17), -0.07 + k * 0.1 - k * k * 0.22);
				a = min(a, drop(p - at, 0.028 * (1.0 - 0.4 * k)));
			}
		}
	} else if (mood == 5) {
		// Triste: sobrancelha em Λ, olho a descair dos lados, a olhar para baixo, uma lágrima.
		d = cy_lid(cy_eye(qb, R, vec2(0.0, -0.06), 0.08), qb, R, 0.1, -0.4, 0.0);
		d = min(d, brow(p, 0.28, 0.0, -0.1, 0.0, W, 0.03));
		float fall = fract(TIME * 0.7);
		a = drop(q - vec2(0.08, -0.2 - fall * 0.2), 0.03);
	} else if (mood == 6) {
		// Surpreendido: sobrancelha lá em cima, olho arregalado de menina pequenina.
		d = cy_eye(q, R + 0.015, vec2(0.0), 0.045);
		d = min(d, brow(p, 0.33, 0.07, 0.0, 0.0, W, 0.03));
	} else if (mood == 7) {
		// Apaixonado: o olho é um coração a bater; corações pequenos a subir.
		float beat = 1.0 + 0.12 * pow(abs(sin(TIME * 4.0)), 6.0);
		a = sd_heart(q + vec2(0.0, 0.2 * beat), 0.4 * beat);
		if (evil > 0.5) {
			// Corrompido: o coração rachado ao meio.
			float crack = abs(q.x - 0.03 * (abs(fract(q.y * 7.0) - 0.5) * 4.0 - 1.0)) - 0.014;
			a = max(a, -crack);
		}
		for (int i = 0; i < 2; i++) {
			float k = fract(TIME * 0.5 + float(i) * 0.5);
			vec2 hp = vec2((i == 0 ? -0.34 : 0.34) + 0.03 * sin(TIME * 3.0 + float(i) * 2.0), -0.2 + k * 0.45);
			a = min(a, sd_heart(p - hp + vec2(0.0, 0.045), 0.09 * (1.0 - 0.5 * k)) + (k > 0.92 ? 1.0 : 0.0));
		}
		d = brow(p, 0.31, 0.06, 0.0, 0.0, W, 0.028);
	} else if (mood == 8 && evil > 0.5) {
		// Corrompido, ao destruir alguém: o olho é uma caveira, com as órbitas acesas.
		vec2 sq = q - vec2(0.0, 0.01 + 0.012 * sin(TIME * 3.0));
		a = sd_skull(sq, 1.15);
		d = min(length(sq - vec2(-0.069, 0.023)) - 0.024, length(sq - vec2(0.069, 0.023)) - 0.024);
		d = min(d, brow(p, 0.31, 0.06, 0.0, 0.0, W, 0.028));
	} else if (mood == 8) {
		// Estrelas nos olhos: uma estrela a girar e brilhos à volta.
		a = sd_star(turn(TIME * 1.5) * q, 0.21, 0.45);
		for (int i = 0; i < 3; i++) {
			float k = fract(TIME * 0.9 + float(i) / 3.0);
			vec2 sp = vec2(sin(float(i) * 2.1 + 0.6) * 0.36, -0.25 + float(i) * 0.22);
			a = min(a, sd_star(p - sp, 0.045 * sin(k * 3.14159), 0.45));
		}
		d = brow(p, 0.31, 0.06, 0.0, 0.0, W, 0.028);
	} else if (mood == 9) {
		// KO: olho em X, sobrancelha torta e estrelinhas a dar voltas à cabeça.
		vec2 r = turn(0.15 * sin(TIME * 2.0)) * q;
		d = min(sd_seg(r, vec2(-0.13), vec2(0.13), 0.034), sd_seg(r, vec2(-0.13, 0.13), vec2(0.13, -0.13), 0.034));
		d = min(d, brow(p, 0.22, 0.0, -0.03, 0.08, W, 0.028));
		for (int i = 0; i < 3; i++) {
			float ang = TIME * 3.0 + float(i) * 2.094;
			vec2 orbit = vec2(cos(ang) * 0.3, sin(ang) * 0.06 + 0.37);
			a = min(a, sd_star(p - orbit, 0.045 + 0.012 * sin(ang), 0.45));
		}
	} else if (mood == 10) {
		// Foco (a mirar): olho semicerrado, sobrancelha baixa e direita, a mira da luneta à volta.
		d = cy_lid(cy_eye(qb, R, vec2(0.0), 0.085), qb, R, 0.075, 0.0, 0.0);
		d = min(d, brow(p, 0.2, 0.0, 0.05, 0.0, W, 0.034));
		// Os quatro cantos da mira a apertar e a abrir, em diagonal (não tocam na sobrancelha).
		float zoom = 0.02 * sin(TIME * 5.0);
		for (int i = 0; i < 4; i++) {
			vec2 r = turn(float(i) * 1.5708 + 0.785) * q;
			a = min(a, sd_seg(r, vec2(0.0, 0.23 + zoom), vec2(0.0, 0.3 + zoom), 0.017));
		}
		a = min(a, length(q) - 0.03 * (1.0 + 0.3 * sin(TIME * 10.0)));
	} else if (mood == 11) {
		// Com sono: olho fechado "‿", sobrancelha descaída e os Z a subir.
		d = smile(q + vec2(0.0, 0.02), 0.13, 0.024);
		d = min(d, brow(p, 0.17, 0.0, -0.03, 0.0, W, 0.026));
		for (int i = 0; i < 3; i++) {
			float k = fract(TIME * 0.35 + float(i) / 3.0);
			vec2 z = p - vec2(0.2 + k * 0.12, 0.08 + k * 0.3);
			a = min(a, letter_z(z, 0.025 + 0.035 * k) + (k > 0.9 ? 1.0 : 0.0));
		}
	} else if (mood == 12) {
		// Piscar de olho: o único olho fechado num "^" maroto, uma ponta da sobrancelha no ar e
		// um brilho ao lado.
		d = sd_arch(turn(-0.15) * (q + vec2(0.0, 0.04)), 0.15, 0.034);
		d = min(d, brow(p, 0.26, 0.02, 0.0, 0.08, W, 0.03));
		a = sd_star(p - vec2(0.33, 0.12), 0.06 * (0.7 + 0.3 * sin(TIME * 6.0)), 0.45);
	} else if (mood == 13) {
		// Confuso: uma sobrancelha levantada só de um lado, o olho a olhar para cima e um "?".
		d = cy_eye(qb, R - 0.02, vec2(-0.04, 0.045), 0.07);
		d = min(d, brow(p - vec2(-0.04, 0.0), 0.27, 0.02, 0.0, -0.11, W * 0.9, 0.03));
		vec2 h = p - vec2(0.33, 0.24 + 0.02 * sin(TIME * 3.0));
		float hook = abs(length(h - vec2(0.0, 0.05)) - 0.055) - 0.017;
		if (h.x < 0.0 && h.y < 0.05) hook = big;
		a = min(hook, sd_seg(h, vec2(0.0, -0.005), vec2(0.0, -0.04), 0.017));
		a = min(a, length(h - vec2(0.0, -0.085)) - 0.02);
	} else if (mood == 14) {
		// Fixe: a pala de pirata com a caveira, as tiras e um brilho a passar; sobrancelha
		// convencida.
		vec2 pq = turn(0.08) * (q - vec2(0.0, 0.01));
		float pad = sd_box(pq, vec2(0.22, 0.175), 0.15);
		float skull = min(length(pq - vec2(0.0, 0.015)) - 0.065, sd_box(pq - vec2(0.0, -0.045), vec2(0.035, 0.03), 0.01));
		float bones = min(sd_seg(pq, vec2(-0.1, -0.1), vec2(0.1, -0.01), 0.013), sd_seg(pq, vec2(-0.1, -0.01), vec2(0.1, -0.1), 0.013));
		float sockets = min(length(pq - vec2(-0.026, 0.02)) - 0.019, length(pq - vec2(0.026, 0.02)) - 0.019);
		d = max(pad, -min(skull, bones));
		d = min(d, max(sockets, skull));
		d = min(d, sd_seg(p, vec2(-0.2, 0.0), vec2(-0.5, 0.12), 0.016));
		d = min(d, sd_seg(p, vec2(0.2, 0.04), vec2(0.5, 0.16), 0.016));
		d = min(d, brow(p, 0.28, 0.02, 0.0, 0.07, W, 0.03));
		float shine = fract(TIME * 0.4) * 2.0 - 0.6;
		a = max(pad, abs(p.x * 0.4 + p.y - shine) - 0.022);
		a = max(a, -min(skull, bones) - 0.004);
	} else if (mood == 15) {
		// Medo: o olho a tremer de menina pequenina, sobrancelha aflita em Λ e uma gota de suor.
		vec2 shake = vec2(sin(TIME * 60.0), cos(TIME * 47.0)) * 0.008;
		d = cy_eye(q + shake, R, vec2(0.0, -0.02), 0.04);
		d = min(d, brow(p + shake, 0.3, 0.0, -0.09, 0.0, W, 0.028));
		a = drop(p - vec2(0.33, 0.14 - fract(TIME * 0.8) * 0.14), 0.03);
	} else if (mood == 16) {
		// Alerta: sobrancelha disparada para cima e um "!" a piscar dentro do olho.
		float on = step(0.5, fract(TIME * 2.5));
		d = sd_ring(q, R + 0.01, 0.032);
		d = min(d, brow(p, 0.35, 0.05, 0.0, 0.0, W, 0.03));
		a = min(sd_seg(q, vec2(0.0, 0.11), vec2(0.0, -0.02), 0.038), length(q - vec2(0.0, -0.105)) - 0.036);
		a += (1.0 - on) * 0.018;
	} else if (mood == 17) {
		// Bateria fraca: o olho a fechar-se de cansaço, sobrancelha descaída e a pilha a piscar.
		vec2 e = p - vec2(0.0, 0.03);
		vec2 eb = vec2(e.x, e.y / lid);
		d = cy_lid(cy_eye(eb, 0.15, vec2(0.0, -0.04), 0.06), eb, 0.15, -0.01, 0.0, 0.0);
		d = min(d, brow(p, 0.26, 0.0, -0.05, 0.0, W * 0.85, 0.026));
		vec2 b = p - vec2(-0.015, -0.3);
		d = min(d, min(abs(sd_box(b, vec2(0.15, 0.07), 0.02)) - 0.014, sd_box(b - vec2(0.17, 0.0), vec2(0.014, 0.03), 0.006)));
		a = sd_box(b - vec2(-0.11, 0.0), vec2(0.022, 0.042), 0.008) + step(0.5, fract(TIME * 1.5)) * 0.04;
	} else if (mood == 18) {
		// Tesouro (vitória): o olho é um dobrão de ouro a girar; brilhos a subir.
		vec2 c = q;
		c.x /= max(abs(cos(TIME * 1.8)), 0.25);
		float coin = length(c) - 0.19;
		coin = max(coin, -(sd_ring(c, 0.145, 0.012)));
		coin = max(coin, evil > 0.5 ? -sd_skull(c, 0.48) : -sd_star(c, 0.08, 0.45));
		a = coin;
		d = brow(p, 0.31, 0.06, 0.0, 0.0, W, 0.028);
		for (int i = 0; i < 3; i++) {
			float k = fract(TIME * 0.6 + float(i) * 0.33);
			vec2 sp = vec2(sin(float(i) * 2.4 + 0.5) * 0.36, -0.3 + k * 0.5);
			d = min(d, sd_star(p - sp, 0.035 * (1.0 - k), 0.45));
		}
	} else if (mood == 19) {
		// Fúria: sobrancelha num V fundo a tremer, o olho em brasa fechado num risco e a veia a
		// pulsar.
		vec2 shake = vec2(sin(TIME * 41.0), cos(TIME * 53.0)) * 0.006;
		a = cy_lid(cy_eye(qb + shake, R, vec2(0.0, -0.05), 0.08), qb + shake, R, -0.02, 0.8, 0.0);
		d = brow(p + shake, 0.1, 0.0, 0.22, 0.0, W, 0.042);
		vec2 v = p - vec2(0.34, 0.33);
		v /= 1.0 + 0.2 * sin(TIME * 12.0);
		for (int i = 0; i < 4; i++) {
			vec2 r = turn(float(i) * 1.5708 + 0.785) * v;
			a = min(a, sd_arch(r - vec2(0.0, 0.05), 0.035, 0.012));
		}
	}
	return vec2(d, a);
}

// The new BROTO: a big round eye with two glints, and the cheeks that blush under the calm moods.
float sweet_eye(vec2 q) {
	float d = (length(q / vec2(0.123, 0.172)) - 1.0) * 0.123;
	d = max(d, 0.044 - length(q - vec2(0.039, 0.066)));
	return max(d, 0.02 - length(q - vec2(-0.042, -0.075)));
}

float cheeks(vec2 p) {
	return (length((vec2(abs(p.x), p.y) - vec2(0.585, -0.145)) / vec2(0.085, 0.052)) - 1.0) * 0.052;
}

vec3 accent_color() {
	if (style == 24) return vec3(0.52, 0.15, 1.0);      // the anomaly's violet
	if (style >= 20 && mood < 4) return vec3(1.0, 0.7, 0.16);      // the sun he forgot
	if (style == 20 && mood != 5 && mood != 15) return vec3(1.0, 0.16, 0.12);
	if (style == 23) return vec3(1.0, 0.24, 0.04);
	if (style == 13 && mood < 4) return vec3(1.0, 0.3, 0.24);
	if (style == 17 && mood < 4) return vec3(1.0, 0.26, 0.36);
	if (evil > 0.5 && ((style >= 13 && style <= 19) || (style == 8 && eye_color.g > eye_color.r))) return eye_color.rgb;      // o néon dele
	if (style == 8 && evil > 0.5) {
		// Corrompido: tudo vermelho (sangue, brasa, carmim).
		if (mood == 5 || mood == 15) return vec3(0.72, 0.0, 0.04);
		if (mood == 4 || mood == 18) return vec3(1.0, 0.34, 0.06);
		if (mood == 7) return vec3(0.92, 0.02, 0.16);
		return vec3(1.0, 0.14, 0.08);
	}
	if (style == 8 && mood == 4) return vec3(0.45, 0.8, 1.0);    // lágrimas de riso
	if (style == 8 && mood == 18) return vec3(1.0, 0.72, 0.12);   // o dobrão, mais carregado
	if (mood == 5 || mood == 15) return vec3(0.35, 0.7, 1.0);
	if (mood == 7) return vec3(1.0, 0.3, 0.55);
	if (mood == 8 || mood == 9 || mood == 12 || mood == 18) return vec3(1.0, 0.82, 0.2);
	if (mood == 10 || mood == 16 || mood == 17 || mood == 19) return vec3(1.0, 0.25, 0.2);
	if (mood == 4) return vec3(1.0, 0.45, 0.5);
	if (mood == 14) return vec3(1.0, 1.0, 1.0);
	return vec3(0.6, 0.9, 1.0);
}

float eye(vec2 q, float side) {
	if (mood == 1) return sd_arch(q + vec2(0.0, 0.03), 0.09, 0.028);
	if (mood == 3) {
		// A brow slanting down towards the middle, and the eye half shut under it.
		vec2 b = turn(-0.45 * side) * (q - vec2(0.0, 0.06));
		float brow = sd_box(b, vec2(0.13, 0.026), 0.022);
		float lens = max(length(q + vec2(0.0, 0.02)) - 0.085, b.y + 0.045);
		return min(brow, lens);
	}
	if (mood == 2) {
		vec2 r = turn(TIME * 5.0 * side) * q;
		return min(sd_box(r, vec2(0.1, 0.022), 0.02), sd_box(r, vec2(0.022, 0.1), 0.02));
	}
	if (style == 0) return sd_box(q, vec2(0.065, 0.13), 0.065);
	if (style == 1) return length(q) - 0.095;
	if (style == 2) return sd_box(q, vec2(0.13, 0.045), 0.04);
	if (style == 3) return sd_box(q, vec2(0.1, 0.1), 0.025);
	if (style == 4) return sd_box(turn(0.3 * side) * q, vec2(0.13, 0.04), 0.035);
	if (style == 5) return side < 0.0 ? min(sd_ring(q, 0.13, 0.026), length(q) - 0.045) : length(q) - 0.06;
	if (style == 9) return min(sd_ring(q, 0.11, 0.028), length(q) - 0.035);
	if (style == 10) return sd_star(q, 0.13, 0.45);
	if (style == 11) return sd_arch(q + vec2(0.0, 0.03), 0.09, 0.028);
	if (style == 12) return sd_box(turn(0.12 * side) * q, vec2(0.34, 0.2), 0.09);
	return length(q) - 0.095;
}

// The new ROSCA: his screen is the two lenses of a pair of glasses (radius 0.5, centres at ±0.66), so
// every mood draws inside each lens: the eyes bigger, half shut under a heavy lid when calm, and what
// the others show in the middle of the face (crosshair, "!", battery, cup) once in each lens.
const float LENS = 0.66;

vec2 grandpa_face(vec2 p, float lid) {
	float side = sign(p.x);
	vec2 q = vec2(p.x - side * LENS, p.y);
	if (mood == 0) {
		vec2 e = vec2(q.x, (q.y + 0.04) / lid);
		float d = max(length(e) - 0.225, e.y - 0.075);
		d = max(d, 0.075 - length(e - vec2(0.035, -0.035)));
		d = min(d, sd_box(q - vec2(0.0, 0.03 + 0.115 * lid), vec2(0.3, 0.032), 0.032));
		return vec2(d, 9.0);
	}
	if (mood < 4) return vec2(eye(vec2(q.x, q.y / lid) / 1.9, side) * 1.9, 9.0);
	if (mood == 10 || mood == 16 || mood == 17 || mood == 18) return emote(q, vec2(50.0), 0.0);
	vec2 e = emote(p / 1.7, vec2(p.x, (p.y - 0.03) / lid) / 1.7, LENS / 1.7) * 1.7;
	return abs(p.x) < 0.26 ? vec2(9.0, e.y) : e;      // the mouth would show at the inner rims
}

// The new BIGORNA: two heavy square eyes, half shut under a slanted lid, and a short straight mouth;
// happy, the eyes close into arches over a wide open grin.
// The glass is wide, so what he shares with the others is drawn larger too.
vec2 cabin_face(vec2 p, float lid) {
	const float K = 1.28;
	float side = sign(p.x);
	if (mood >= 4) return emote(p / K, vec2(p.x, (p.y - 0.03) / lid) / K, 0.36 / K) * K;
	if (mood >= 2) return vec2(eye(vec2(p.x - side * 0.37, (p.y - 0.03) / lid) / 1.4, side) * 1.4, 9.0);
	vec2 q = vec2(abs(p.x) - 0.37, p.y - 0.05);
	if (mood == 1) return vec2(min(sd_arch(q + vec2(0.0, 0.045), 0.125, 0.038), open_mouth(p + vec2(0.0, 0.125), 0.155)), 9.0);
	q.y /= lid;
	float d = max(sd_box(q, vec2(0.16, 0.125), 0.035), (q.y - 0.045 - 0.34 * q.x) * 0.94);
	return vec2(min(d, sd_box(p + vec2(0.0, 0.255), vec2(0.115, 0.024), 0.02)), 9.0);
}

// The new SALVO: the screen shows through two openings, the slit (the eyes, centred at EYES_Y) and the
// loudspeaker under it (the mouth, at MOUTH_Y), so each mood is drawn in two halves.
const float EYES_Y = 0.19;
const float MOUTH_Y = -0.353;

float veteran_mouth(vec2 m) {
	if (mood == 4) {      // a laugh rattles the loudspeaker
		float d = 9.0;
		for (int i = -2; i <= 2; i++)
			d = min(d, sd_box(m - vec2(float(i) * 0.12, 0.0), vec2(0.026, 0.02 + 0.055 * abs(sin(TIME * 13.0 + float(i) * 1.9))), 0.02));
		return d;
	}
	if (mood == 1 || mood == 7 || mood == 8 || mood == 12 || mood == 18) return max(abs(length(m - vec2(0.0, 0.33)) - 0.36) - 0.026, abs(m.x) - 0.27);
	if (mood == 3 || mood == 5) return max(abs(length(m + vec2(0.0, 0.33)) - 0.36) - 0.026, abs(m.x) - 0.25);
	if (mood == 2 || mood == 9 || mood == 13 || mood == 15) return wavy(m, 0.24, 0.032, 26.0);
	if (mood == 6 || mood == 16) return sd_ring(m, 0.05, 0.02);
	if (mood == 19) return zigzag(m * vec2(0.6, 1.4), 0.15);
	return sd_box(m, vec2(mood == 11 ? 0.08 : 0.21, 0.022), 0.02);
}

vec2 veteran_face(vec2 p, float lid) {
	if (p.y < -0.17) return vec2(veteran_mouth(p - vec2(0.0, MOUTH_Y)), 9.0);
	float side = sign(p.x);
	vec2 q = vec2(abs(p.x) - 0.48, p.y - EYES_Y);
	if (mood == 0) {
		q.y /= lid;
		float d = max(sd_box(q, vec2(0.21, 0.135), 0.05), q.y - 0.052 + 0.17 * q.x);
		return vec2(min(d, sd_box(q + vec2(0.0, 0.2), vec2(0.155, 0.014), 0.014)), 9.0);
	}
	if (mood == 1) return vec2(sd_arch(q + vec2(0.0, 0.05), 0.13, 0.04), 9.0);
	if (mood < 4) return vec2(eye(vec2(p.x - side * 0.48, q.y / lid) / 1.5, side) * 1.5, 9.0);
	if (mood == 10 || mood == 16 || mood == 17 || mood == 18) return emote(vec2(p.x, q.y) / 1.05, vec2(50.0), 0.0) * 1.05;
	const float K = 1.4;
	vec2 e = emote(vec2(p.x, q.y + 0.03 * K) / K, vec2(p.x, q.y / lid) / K, 0.48 / K) * K;
	return vec2(max(e.x, -sd_box(vec2(p.x, q.y + 0.27), vec2(0.24, 0.27), 0.0)), e.y);      // the mouth is the loudspeaker's
}

// The new BATIDA: a heart-shaped visor with a kind face: big eyes with lashes under soft brows, blushing
// cheeks and a small smile. When she is out, or scared, the mouth is her heartbeat instead.
float heart_beat(float x) {
	vec4 a = (vec4(x) - vec4(0.22, 0.36, 0.42, 0.48)) / vec4(0.045, 0.018, 0.022, 0.02);
	vec4 b = exp(-a * a);
	float t = (x - 0.68) / 0.06;
	return 0.16 * b.x - 0.22 * b.y + b.z - 0.42 * b.w + 0.26 * exp(-t * t);
}

float heart_trace(vec2 p, float w, float tall) {
	float x = p.x / (2.0 * w) + 0.5 - TIME * 0.9;
	float slope = tall * (heart_beat(fract(x + 0.004)) - heart_beat(fract(x - 0.004))) / (0.016 * w);
	return max(abs(p.y - tall * heart_beat(fract(x))) / sqrt(1.0 + slope * slope) - 0.012, abs(p.x) - w);
}

vec2 doctor_face(vec2 p, float lid) {
	const float GAP = 0.262;
	float side = sign(p.x);
	vec2 q = vec2(abs(p.x) - GAP, p.y - 0.045);
	float blush = (length((q - vec2(0.125, -0.19)) / vec2(0.06, 0.034)) - 1.0) * 0.034;
	vec2 b = turn(0.2) * (q - vec2(0.012, 0.0));      // the inner ends a little up: a caring look
	float brow = max(abs(length(b - vec2(0.0, 0.04)) - 0.165) - 0.0125, 0.163 - b.y);
	float lash = min(sd_seg(q, vec2(0.092, 0.075), vec2(0.152, 0.115), 0.0105), sd_seg(q, vec2(0.104, 0.03), vec2(0.166, 0.05), 0.0105));
	if (mood == 0) {
		vec2 e = vec2(q.x, q.y / lid);
		float d = max((length(e / vec2(0.096, 0.15)) - 1.0) * 0.096, e.y - 0.104);
		d = max(d, 0.032 - length(e - vec2(-0.028, 0.042)));
		return vec2(min(min(d, min(lash, brow)), smile(p + vec2(0.0, 0.145), 0.075, 0.013)), blush);
	}
	if (mood == 1) return vec2(min(min(sd_arch(q + vec2(0.0, 0.035), 0.1, 0.027), min(brow, sd_seg(q, vec2(0.105, -0.02), vec2(0.16, 0.02), 0.0115))), open_mouth(p + vec2(0.0, 0.16), 0.09)), blush);
	vec2 e = mood < 4 ? vec2(eye(vec2(p.x - side * GAP, q.y / lid), side), 9.0) : emote((p - vec2(0.0, 0.03)) / 0.9, vec2(p.x, q.y / lid) / 0.9, GAP / 0.9) * 0.9;
	if (mood == 9 || mood == 15) {      // her heartbeat: flat, or racing
		e.x = max(e.x, -sd_box(p + vec2(0.0, 0.24), vec2(0.2, 0.1), 0.0));
		e.x = min(e.x, heart_trace(p + vec2(0.0, 0.25), 0.2, mood == 9 ? 0.0 : 0.085));
	}
	return e;
}

vec2 astro_face(vec2 p, float lid) {
	const float GAP = 0.194;
	float side = sign(p.x);
	vec2 q = vec2(abs(p.x) - GAP, p.y - 0.022);
	float up = side > 0.0 ? 0.034 : 0.0;             // the brow over the measuring eye is raised
	float arch = 0.172 + up + 0.04 * cos(clamp((q.x - 0.008) * 16.0, -1.57, 1.57)) - 0.14 * q.x;
	float brow = max(abs(q.y - arch) - 0.0105, abs(q.x - 0.008) - 0.094);
	float reticle = 9.0;
	if (side > 0.0 && mood < 2) {
		vec2 r = turn(TIME * 0.5) * vec2(p.x - GAP, q.y / 1.1);
		r = abs(r.x) > abs(r.y) ? r : r.yx;
		reticle = sd_seg(vec2(abs(r.x), r.y), vec2(0.128, 0.0), vec2(0.158, 0.0), 0.0065);
	}
	float lips = smile(p + vec2(-0.008, 0.215), 0.085, 0.0115);
	if (mood == 0) {
		vec2 e = vec2(q.x, q.y / lid);
		vec2 look = vec2(0.018 * sin(TIME * 0.43 + seed) * side, 0.01 * sin(TIME * 0.31 + seed * 2.0));
		float d = abs(length(e / vec2(1.0, 1.1)) - 0.098) - 0.0125;
		d = min(d, length((e - look) / vec2(1.0, 1.1)) - 0.046);
		return vec2(min(min(d, reticle), min(brow, lips)), 9.0);
	}
	if (mood == 1) return vec2(min(min(sd_arch(q + vec2(0.0, 0.035), 0.098, 0.024), brow), open_mouth(p + vec2(0.0, 0.225), 0.082)), 9.0);
	if (mood == 2) {
		// Dizzy: a little moon races round each eye.
		float a = TIME * 6.0 * side;
		return vec2(min(abs(length(q) - 0.07) - 0.012, length(q - vec2(cos(a), sin(a)) * 0.07) - 0.03), 9.0);
	}
	if (mood == 3) return vec2(eye(vec2(p.x - side * GAP, q.y / lid), side), 9.0);
	return emote((p - vec2(0.0, 0.01)) / 0.86, vec2(p.x, q.y / lid) / 0.86, GAP / 0.86) * 0.86;
}

const float NINJA_GAP = 0.786;
const vec2 NINJA_EYE[5] = { vec2(-0.41, -0.12), vec2(0.27, -0.21), vec2(0.46, 0.03), vec2(0.46, 0.21), vec2(-0.36, 0.03) };

float ninja_eye(vec2 p) {
	// Signed distance to the slanted shape, outwards in +x.
	float d = dot2(p - NINJA_EYE[0]);
	float s = 1.0;
	for (int i = 0; i < 5; i++) {
		vec2 a = NINJA_EYE[i];
		vec2 b = NINJA_EYE[(i + 4) % 5];
		vec2 e = b - a;
		vec2 w = p - a;
		d = min(d, dot2(w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0)));
		bool over = p.y >= a.y;
		bool under = p.y < b.y;
		bool left = e.x * w.y > e.y * w.x;
		if ((over && under && left) || (!over && !under && !left)) s = -s;
	}
	return s * sqrt(d);
}

vec2 ninja_face(vec2 p, float lid) {
	float side = sign(p.x);
	vec2 q = vec2(abs(p.x) - NINJA_GAP, p.y);
	if (mood == 0) {
		float glance = 0.07 * smoothstep(0.55, 0.75, sin(TIME * 0.5 + seed)) - 0.07 * smoothstep(0.55, 0.75, sin(TIME * 0.5 + seed + 3.0));
		float t = fract(TIME * 0.29 + seed);
		float jag = 0.11 * (abs(fract(p.x * 2.7 + floor(TIME * 20.0) * 0.37) - 0.5) * 4.0 - 1.0);
		float spark = t < 0.09 ? max(abs(p.y + 0.03 - jag) - 0.028, abs(p.x) - 0.40) : 9.0;
		return vec2(ninja_eye(vec2(q.x - glance * side, q.y / lid)), spark);
	}
	if (mood == 1) return vec2(sd_arch(q + vec2(0.0, 0.11), 0.24, 0.062), 9.0);
	if (mood == 2) return vec2(eye(vec2(p.x - side * NINJA_GAP, q.y) / 2.4, side) * 2.4, 9.0);
	if (mood == 3) return vec2(min(ninja_eye((q + vec2(0.0, 0.10)) / vec2(1.0, 0.92)), sd_seg(q, vec2(-0.42, 0.06), vec2(0.50, 0.36), 0.045)), 9.0);
	if (mood == 10) return side > 0.0 ? emote((p - vec2(NINJA_GAP, 0.0)) / 1.3, vec2(50.0), 0.0) * 1.3 : vec2(sd_seg(q, vec2(-0.36, -0.06), vec2(0.42, 0.06), 0.05), 9.0);
	if (mood == 16 || mood == 17 || mood == 18) return emote(p / 1.7, vec2(50.0), 0.0) * 1.7;
	const float K = 2.1;
	vec2 e = emote(p / K, vec2(p.x, q.y / lid) / K, NINJA_GAP / K) * K;
	return vec2(max(e.x, -sd_box(p + vec2(0.0, 0.42), vec2(0.46, 0.30), 0.0)), e.y);      // the mask hides the mouth
}

const float KNIGHT_GAP = 0.73;
const float HERO_GAP = 0.58;

float hero_eye(vec2 q) {
	return max(min(abs(length(q) - 0.223) - 0.033, length(q) - 0.134), (q.y - 0.153 - 0.26 * q.x) / 1.033);
}

float dusk_eye(vec2 q) {
	float disc = (length(q / vec2(0.33, 0.26)) - 1.0) * 0.26;
	float slit = (length((q - vec2(-0.02, -0.05)) / vec2(0.055, 0.2)) - 1.0) * 0.055;
	return max(max(disc, -slit), (q.y - 0.026 - 0.49 * q.x) / 1.113);
}


float slab4(vec2 p, vec2 a, vec2 b, vec2 c, vec2 d) {
	// A convex quad, corners counterclockwise.
	vec2 v[4] = { a, b, c, d };
	float far = -9.0;
	for (int i = 0; i < 4; i++) {
		vec2 e = normalize(v[(i + 1) % 4] - v[i]);
		far = max(far, dot(p - v[i], vec2(e.y, -e.x)));
	}
	return far;
}

float dice(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// The crack in MAGNUS's visor, over his left eye.
float crack(vec2 p) {
	float d = min(sd_seg(p, vec2(-1.40, 0.36), vec2(-1.07, 0.19), 0.0), sd_seg(p, vec2(-1.07, 0.19), vec2(-1.14, 0.0), 0.0));
	d = min(d, min(sd_seg(p, vec2(-1.14, 0.0), vec2(-0.72, -0.14), 0.0), sd_seg(p, vec2(-0.72, -0.14), vec2(-0.79, -0.33), 0.0)));
	d = min(d, min(sd_seg(p, vec2(-0.79, -0.33), vec2(-0.51, -0.49), 0.0), sd_seg(p, vec2(-1.14, 0.0), vec2(-1.42, -0.09), 0.0)));
	return min(d, min(sd_seg(p, vec2(-0.72, -0.14), vec2(-0.35, -0.05), 0.0), sd_seg(p, vec2(-0.35, -0.05), vec2(-0.14, -0.12), 0.0)));
}

// 1 while the forgotten sun flashes across the broken screen.
float memory_flash() {
	float t = mod(TIME + seed * 3.0, 13.0);
	return mood == 0 && style == 20 && t < 0.42 ? step(0.3, dice(vec2(floor(TIME * 26.0), 7.0))) : 0.0;
}

vec2 knight_face(vec2 p, float lid) {
	float side = sign(p.x);
	bool broken = style == 20;
	if (memory_flash() > 0.5) {
		// A half-remembered sun, torn in strips.
		vec2 q = p - vec2(0.05 * (dice(vec2(floor(p.y * 9.0), floor(TIME * 20.0))) - 0.5), 0.0);
		float a = atan(q.y, q.x);
		float ray = abs(mod(a, 0.5236) - 0.2618) - 0.11 * (1.0 - clamp((length(q) - 0.2) / 0.2, 0.0, 1.0));
		return vec2(9.0, min(length(q) - 0.15, max(ray * length(q), max(0.2 - length(q), length(q) - 0.41))));
	}
	if (broken && side < 0.0) {
		// This eye keeps losing the signal: its strips slide apart and some drop out.
		float tick = floor(TIME * 7.0);
		float row = floor(p.y * 9.0);
		float bad = step(0.35, dice(vec2(floor(TIME * 0.7), 3.0)));
		p.x += bad * 0.26 * (dice(vec2(row, tick)) - 0.5);
		if (bad > 0.5 && (dice(vec2(row, tick + 0.5)) < 0.2 || abs(fract(p.y * 9.0) - 0.5) > 0.40)) return vec2(9.0);
	}
	float gap = style >= 22 ? HERO_GAP : KNIGHT_GAP;
	bool wicked = broken || style == 23;
	vec2 q = vec2(abs(p.x) - gap, p.y + (style >= 22 ? 0.114 : 0.06));
	if (style == 22 && mood == 0) return vec2(hero_eye(vec2(q.x, q.y / lid)), 9.0);
	if (style == 23 && (mood == 0 || mood == 3)) return vec2(dusk_eye(vec2(q.x, mood == 0 ? q.y / lid : q.y)), 9.0);
	if (mood == 0 || (mood == 3 && broken)) {
		if (broken) return vec2(slab4(vec2(q.x, mood == 0 ? q.y / lid : q.y), vec2(-0.47, -0.29), vec2(0.48, -0.20), vec2(0.48, 0.34), vec2(-0.47, mood == 0 ? 0.02 : -0.10)), 9.0);
		vec2 e = turn(0.18) * vec2(q.x, (q.y + 0.03) / lid);
		return vec2(sd_box(e, vec2(0.40, 0.165), 0.13), 9.0);
	}
	if (mood == 1) return vec2(sd_arch(turn(wicked ? 0.32 : 0.0) * (q + vec2(0.0, 0.07)), 0.24, 0.062), 9.0);
	if (mood < 4) return vec2(eye(vec2(p.x - side * gap, q.y) / 2.2, side) * 2.2, 9.0);
	if (mood == 10 || mood == 16 || mood == 17 || mood == 18) return emote(p / 1.6, vec2(50.0), 0.0) * 1.6;
	const float K = 1.95;
	vec2 e = emote(p / K, vec2(p.x, q.y / lid) / K, gap / K) * K;
	if (style >= 22) return e;
	return vec2(max(e.x, -sd_box(p + vec2(0.0, 0.42), vec2(0.42, 0.28), 0.0)), e.y);
}

// The new ECLIPSE. The slit is a V: its middle line, and a shard of light along it from x = a to b, thick by the nose
// and running out to a point. `rag` tears its edge like a flame.
float slit(float x) { return -0.267 + 0.38 * x; }

float ember(vec2 q, float a, float b, float open, float rag) {
	float t = clamp((q.x - a) / (b - a), 0.0, 1.0);
	float w = 0.118 * open * (1.0 - 0.90 * pow(t, 1.5)) * min(1.0, 0.30 + 6.0 * t);
	w += rag * 0.05 * (0.5 + 0.5 * sin(q.x * 31.0 - TIME * 13.0)) * (0.4 + 0.6 * sin(q.x * 13.0 + TIME * 7.0)) * step(0.0, q.y);
	return max(abs(q.y) - w, max(a - q.x, q.x - b)) * 0.90;
}

vec2 void_face(vec2 p) {
	float side = sign(p.x), x = abs(p.x);
	vec2 q = vec2(x, p.y - slit(x));
	float slow = 0.5 + 0.5 * sin(TIME * 1.1 + seed);
	float open = 0.86 + 0.14 * slow, a = 0.17, b = 0.95, rag = 0.0, acc = 9.0;
	if (mood == 1) open = 0.40;                                                       // pleased: he only narrows them
	else if (mood == 2) {                                                             // hit: the light stutters
		float tick = floor(TIME * 14.0);
		q.x += 0.16 * (dice(vec2(floor(p.y * 11.0), tick)) - 0.5);
		open = 0.35 + 0.65 * dice(vec2(side, tick));
	} else if (mood == 3) { open = 1.12; b = 1.05; rag = 1.0; }
	else if (mood == 4) { a = 0.0; open = 0.34; b = 1.06; }                           // where others laugh, one cold line
	else if (mood == 5) { open = 0.30; b = 0.62; q.y += 0.05; }                       // two embers
	else if (mood == 6) {                                                             // wide open, a slit pupil in each
		float d = ember(q, a, 1.0, 1.30, 0.0);
		return vec2(max(d, 0.024 - abs(q.x - 0.40) - 0.10 * abs(q.y)), 9.0);
	} else if (mood == 7 || mood == 8 || mood == 18) {                                // the sun going black
		vec2 c = p - vec2(0.0, slit(0.0) + 0.012);
		float r = length(c), ray = 9.0;
		if (mood != 7) {
			float t = atan(c.y, c.x) + TIME * (mood == 18 ? 0.5 : 1.4);
			ray = max(abs(mod(t, 0.7854) - 0.3927) * r - 0.020, max(0.125 - r, r - (mood == 18 ? 0.30 : 0.22)));
		}
		acc = min(abs(r - 0.112) - 0.015, ray);
		a = 0.36; open = 0.62; b = 1.04;
	} else if (mood == 9) { open = side > 0.0 ? 0.0 : 0.26 * step(0.35, dice(vec2(floor(TIME * 6.0), 1.0))); b = 0.60; }
	else if (mood == 10 || mood == 16) {                                              // on a target: a beam sweeps the slit
		b = 0.52; open = mood == 16 ? 1.2 * step(0.0, sin(TIME * 16.0)) : 0.72;
		acc = max(abs(p.x - 0.98 * sin(TIME * (mood == 16 ? 6.0 : 2.6))) - 0.014, abs(q.y) - 0.15);
	} else if (mood == 11) open = 0.10 + 0.10 * slow;
	else if (mood == 12) open = side > 0.0 ? 0.08 : 0.80;                             // one goes out
	else if (mood == 13) { open = side > 0.0 ? 1.15 : 0.42; b = side > 0.0 ? 0.80 : 0.95; }
	else if (mood == 14) { a = 0.0; open = 0.60; b = 1.10; }
	else if (mood == 15) return vec2(length(vec2(q.x - 0.30 - 0.012 * sin(TIME * 31.0), q.y)) - 0.048, 9.0);
	else if (mood == 17) { b = 0.42; open = 0.7 * step(-0.2, sin(TIME * 5.0)); }
	else if (mood == 19) {                                                            // the anomaly breaks out along the slit
		open = 1.20; b = 1.10; rag = 1.0;
		acc = abs(q.y - 0.10 * (abs(fract(x * 4.3 - TIME * 0.9) - 0.5) * 4.0 - 1.0)) - 0.011;
	}
	return vec2(ember(q, a, b, open, rag), acc);
}

// Os corrompidos: o ECLIPSE apagou-lhes a memória e ficou-lhes a mesma cara má, desenhada nas medidas do ecrã de cada um:
// olhos cortados a direito, com a pupila em fenda, e um sorriso de dentes (menos em quem tem a boca tapada).
float wicked_eye(vec2 q, float slant, float open, float look) {
	float d = (length(q / vec2(1.0, 0.72)) - 1.0) * 0.72;
	d = max(d, (q.y - 0.08 * open - slant * q.x + (1.0 - open) * 0.55) * 0.9);
	return max(d, -(length((q - vec2(look, -0.20)) / vec2(0.13, 0.46)) - 1.0) * 0.13);
}

vec2 wicked_face(vec2 p, float lid) {
	// [meia distância entre os olhos, altura deles, tamanho, altura da boca], e a meia largura da boca (0 = não tem).
	vec4 eyes = vec4(0.36, 0.045, 0.185, -0.235);
	float wide = 0.30;
	if (style == 14) { eyes = vec4(LENS, 0.0, 0.30, 0.0); wide = 0.0; }
	else if (style == 15) { eyes = vec4(0.38, 0.055, 0.215, -0.275); wide = 0.27; }
	else if (style == 16) { eyes = vec4(0.48, EYES_Y, 0.250, MOUTH_Y); wide = 0.25; }
	else if (style == 17) { eyes = vec4(0.262, 0.175, 0.150, 0.0); wide = 0.0; }
	else if (style == 18) { eyes = vec4(0.194, 0.055, 0.135, -0.205); wide = 0.185; }
	else if (style == 19) { eyes = vec4(NINJA_GAP, -0.02, 0.440, 0.0); wide = 0.0; }
	float side = sign(p.x);
	float rage = mood == 3 ? 1.0 : 0.0;
	vec2 shake = rage * 0.010 * vec2(sin(TIME * 47.0), cos(TIME * 39.0));
	vec2 q = (vec2(abs(p.x) - eyes.x, p.y - eyes.y) + shake) / eyes.z;
	float d;
	if (mood == 2) {      // apagado: dois xis a tremer
		q += 0.06 * vec2(sin(TIME * 21.0), 0.0);
		d = min(sd_seg(q, vec2(-0.55, -0.5), vec2(0.55, 0.5), 0.13), sd_seg(q, vec2(-0.55, 0.5), vec2(0.55, -0.5), 0.13)) * eyes.z;
	} else {
		float look = 0.34 * smoothstep(0.5, 0.8, sin(TIME * 0.7 + seed)) - 0.34 * smoothstep(0.5, 0.8, sin(TIME * 0.7 + seed + 3.0));
		d = wicked_eye(q, 0.46 + 0.16 * rage, mood == 1 ? 0.62 : lid * (1.0 + 0.2 * rage), look * side) * eyes.z;
	}
	if (wide > 0.0) {
		vec2 m = p - vec2(0.0, eyes.w);
		float bow = 0.30 * wide * (1.0 - (m.x * m.x) / (wide * wide)) - 0.12 * wide;      // os cantos para cima
		float teeth = 0.145 * wide * (abs(fract(m.x / wide * 2.5) - 0.5) * 4.0 - 1.0);
		float y = m.y + bow;
		float jaw;
		if (mood == 1) {      // ri-se: abre a boca, com dentes em cima e em baixo
			float gape = wide * (0.26 + 0.10 * sin(TIME * 15.0)) * sqrt(max(0.0, 1.0 - (m.x * m.x) / (wide * wide)));
			jaw = max(y - gape - teeth, -y - gape + teeth) * 0.5;
		} else jaw = abs(y - teeth) * 0.52 - 0.060 * wide;
		d = min(d, max(jaw, abs(m.x) - wide));
	}
	return vec2(d, 9.0);
}

void fragment() {
	vec2 p = vec2((0.5 - UV.x) * aspect, 0.5 - UV.y);
	bool wicked = evil > 0.5 && style >= 13 && style <= 19;
	float torn = 0.0;
	if (wicked) {      // a memória a falhar: de vez em quando a imagem rasga-se às tiras
		float beat = floor(TIME * 2.6 + seed);
		torn = step(0.80, dice(vec2(beat, seed))) * step(fract(TIME * 2.6 + seed), 0.42);
		p.x += torn * (dice(vec2(floor(p.y * 11.0), floor(TIME * 22.0))) - 0.5) * 0.30;
	}
	float gap = style == 12 ? aspect * 0.2 : clamp(0.21 * aspect, 0.17, 0.33);
	// A blink every few seconds, offset per robot so two never blink together.
	float t = mod(TIME + seed, 3.7);
	float lid = t < 0.14 ? max(abs(t - 0.07) / 0.07, 0.08) : 1.0;
	vec2 at = p - vec2(0.0, style == 12 ? 0.0 : 0.03);
	at.y /= lid;
	float d;
	float acc = 9.0;
	if (wicked && mood < 4) {
		vec2 e = wicked_face(p, lid);
		d = e.x;
		acc = e.y;
	} else if (style == 8) {
		// Um olho só (o GANCHO): as emoções todas com o olho e a sobrancelha.
		vec2 e = single_face(p, lid);
		d = e.x;
		acc = e.y;
	} else if (style == 14) {
		vec2 e = grandpa_face(p, lid);
		d = e.x;
		acc = e.y;
	} else if (style == 15) {
		vec2 e = cabin_face(p, lid);
		d = e.x;
		acc = e.y;
	} else if (style == 16) {
		vec2 e = veteran_face(p, lid);
		d = e.x;
		acc = e.y;
	} else if (style == 17) {
		vec2 e = doctor_face(p, lid);
		d = e.x;
		acc = e.y;
	} else if (style == 18) {
		vec2 e = astro_face(p, lid);
		d = e.x;
		acc = e.y;
	} else if (style == 19) {
		vec2 e = ninja_face(p, lid);
		d = e.x;
		acc = e.y;
	} else if (style == 24) {
		vec2 e = void_face(p);
		d = e.x;
		acc = e.y;
	} else if (style >= 20) {
		vec2 e = knight_face(p, lid);
		d = e.x;
		acc = e.y;
	} else if (mood >= 4) {
		vec2 e = emote(p, at, clamp(0.21 * aspect, 0.17, 0.33));
		d = e.x;
		acc = e.y;
	} else if (mood == 0 && style == 13) {
		vec2 e = vec2(p.x, (p.y - 0.067) / lid);
		d = min(sweet_eye(e + vec2(0.36, 0.0)), sweet_eye(e - vec2(0.36, 0.0)));
		d = min(d, smile(p + vec2(0.0, 0.1), 0.105, 0.022));
	} else if (mood == 0 && style == 6) {
		// Visor: one bar across with a light running along it.
		d = sd_box(at, vec2(gap + 0.12, 0.05), 0.045);
	} else if (mood == 0 && style == 7) {
		d = 1.0;
		for (int i = 0; i < 5; i++) {
			float x = mix(-gap, gap, float(i) / 4.0);
			float h = 0.04 + 0.09 * abs(sin(TIME * 6.0 + float(i) * 1.7 + seed));
			d = min(d, sd_box(at - vec2(x, 0.0), vec2(0.035, h), 0.025));
		}
	} else if (mood == 0 && style == 8) {
		// A round lens (a square screen) is all eye.
		d = min(length(at + vec2(0.0, 0.03)) - (aspect < 1.1 ? 0.3 : 0.15), 1.0);
	} else {
		d = min(eye(at - vec2(-gap, 0.0), -1.0), eye(at - vec2(gap, 0.0), 1.0));
	}
	if (style == 13 && !wicked) {
		if (mood < 4) acc = cheeks(p);
		if (mood == 1) d = min(d, open_mouth(p + vec2(0.0, 0.08), 0.13));
	}
	if (mouth > 0.5 && mood < 2) {
		vec2 m = p - vec2(0.0, -0.2);
		d = min(d, m.y < 0.0 ? abs(length(m) - 0.05) - 0.012 : length(vec2(abs(m.x) - 0.05, m.y)) - 0.012);
	}
	vec3 col = glass.rgb * (0.9 + 0.1 * sin(UV.y * 220.0));
	col *= mix(0.55, 1.0, smoothstep(0.78, 0.2, length((UV - 0.5) * vec2(1.0, 1.25))));
	col += vec3(smoothstep(0.035, 0.0, abs(UV.x * 0.8 + UV.y * 0.5 - 0.42)) * 0.07);
	float aa = max(fwidth(d), 0.002);
	float fill = 1.0 - smoothstep(-aa, aa, d);
	float halo = exp(-max(d, 0.0) * 26.0) * 0.4;
	vec3 lit = eye_color.rgb * brightness;
	if (torn > 0.5) lit *= 0.55 + 0.9 * dice(vec2(floor(p.y * 60.0), floor(TIME * 30.0)));
	if (mood == 0 && style == 6) {
		lit *= 1.0 + 0.8 * smoothstep(0.08, 0.0, abs(p.x - sin(TIME * 2.2 + seed) * gap));
	}
	col = mix(col, lit, fill) + eye_color.rgb * halo * (1.0 - fill);
	if (acc < 8.0) {
		float aa2 = max(fwidth(acc), 0.002);
		float f2 = 1.0 - smoothstep(-aa2, aa2, acc);
		vec3 ac = accent_color();
		col = mix(col, ac * brightness, f2) + ac * exp(-max(acc, 0.0) * 26.0) * 0.4 * (1.0 - f2);
	}
	if (style == 20) {
		float line = crack(p);
		float wide = max(fwidth(p.y), 0.004);
		col = mix(col, vec3(0.02), 0.75 * (1.0 - smoothstep(0.012, 0.012 + 2.0 * wide, line)));
		col = mix(col, vec3(0.42, 0.46, 0.52), 1.0 - smoothstep(0.004, 0.004 + wide, abs(line - 0.004)));
	}
	ALBEDO = col;
}
