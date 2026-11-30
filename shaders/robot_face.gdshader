shader_type spatial;
// The robot's face: a dark glass screen with glowing eyes drawn as distance fields, so every
// style stays crisp from the gallery close-up down to a few pixels in the arena.
// style: 0 capsule, 1 dots, 2 bars, 3 square, 4 slant, 5 monocle, 6 visor, 7 equalizer,
//        8 single, 9 rings, 10 stars, 11 arcs, 12 slits.  mood: 0 calm, 1 happy, 2 dizzy,
//        3 angry (season two's corrupted friends: brows slanting down to the middle).
// Moods 4+ are the screen's emotions (BIT's face is a real screen): 4 laugh, 5 sad, 6 surprised,
// 7 in love, 8 star-struck, 9 KO, 10 focus (crosshair), 11 sleepy, 12 wink, 13 confused,
// 14 cool (shades), 15 scared, 16 alert (!), 17 low battery, 18 trophy, 19 rage.
// Each draws in the eye colour plus an accent colour of its own (hearts pink, tears blue…).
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

vec3 accent_color() {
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

void fragment() {
	vec2 p = vec2((0.5 - UV.x) * aspect, 0.5 - UV.y);
	float gap = style == 12 ? aspect * 0.2 : clamp(0.21 * aspect, 0.17, 0.33);
	// A blink every few seconds, offset per robot so two never blink together.
	float t = mod(TIME + seed, 3.7);
	float lid = t < 0.14 ? max(abs(t - 0.07) / 0.07, 0.08) : 1.0;
	vec2 at = p - vec2(0.0, style == 12 ? 0.0 : 0.03);
	at.y /= lid;
	float d;
	float acc = 9.0;
	if (mood >= 4) {
		vec2 e = emote(p, at, clamp(0.21 * aspect, 0.17, 0.33));
		d = e.x;
		acc = e.y;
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
	ALBEDO = col;
}
