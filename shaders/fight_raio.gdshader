shader_type spatial;
// Os relâmpagos da luta (scripts/fight/fight_show.gd): nascem com metros de largura, ficam num fio em décimas de segundo e
// partem-se em traços. Opacos, com o miolo branco e um contorno escuro, para se lerem de dia. Um raio por instância; tudo o que
// ele tem (o tronco, três ramos, o anel de espuma no chão e as agulhas) vai na mesma malha, num só desenho.
//   origem = onde cai; base y = daí até ao cimo (ou até à outra ponta, numa corda);
//   base x = (largura no primeiro instante, quanto ziguezagueia, 1 = com o anel e as agulhas);
//   base z = (trança: a que distância do eixo, quantas voltas, por onde começa); INSTANCE_CUSTOM = (semente, atraso, vida)
//   UV = (nó ou ângulo, lado); UV2 = (0 tronco, 1 a 3 ramos, 8 anel, 9 agulhas; quantos nós ou que agulha)
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;

uniform float idade = 0.0;
uniform vec3 miolo : source_color = vec3(1.0);
uniform vec3 corpo : source_color = vec3(0.45, 0.80, 1.0);
uniform vec3 fundo : source_color = vec3(0.07, 0.10, 0.30);
const float NOS = 14.0;
varying vec2 at;
varying float wide;
varying float age;
varying flat vec3 who;                    // semente, que parte é, vida

float acaso(float n) {
	return fract(sin(n * 12.9898 + 4.1) * 43758.5453);
}

// O nó `i` de um raio que vai de `a` a `b`.
vec3 ponto(float i, float many, vec3 a, vec3 b, vec3 e1, vec3 e2, float jag, float seed, vec3 braid) {
	float u = i / many;
	float loose = smoothstep(0.0, 0.10, u) * smoothstep(0.0, 0.10, 1.0 - u);
	vec2 off = (vec2(acaso(i + seed), acaso(i * 1.7 + seed + 9.0)) - 0.5) * 2.0 * jag;
	float turn = u * braid.y * 6.2832 + braid.z;
	off += vec2(cos(turn), sin(turn)) * braid.x;
	return mix(a, b, u) + (e1 * off.x + e2 * off.y) * loose;
}

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 up = MODEL_MATRIX[1].xyz;
	vec3 how = MODEL_MATRIX[0].xyz;
	vec3 braid = MODEL_MATRIX[2].xyz;
	float seed = INSTANCE_CUSTOM.x * 97.0;
	float life = max(INSTANCE_CUSTOM.z, 0.01);
	float part = UV2.x;
	age = idade - INSTANCE_CUSTOM.y;
	at = UV;
	who = vec3(seed, part, life);
	float tall = max(length(up), 0.001);
	vec3 axis = up / tall;
	vec3 e1 = normalize(cross(axis, abs(axis.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 e2 = cross(axis, e1);
	float grow = how.x / 1.4;
	wide = 1.0;
	vec3 out_ = vec3(0.0, 0.0, 9.0);                 // atrás da câmara: não se vê
	if (age < 0.0 || age > life || (part > 7.5 && (how.z < 0.5 || age > 0.42))) {
		VERTEX = out_;
	} else if (part < 7.5) {
		vec3 a = base + up;
		vec3 b = base;
		float many = NOS;
		float jag = how.y * tall / NOS;
		float fat = 1.0;
		float s = seed;
		if (part > 0.5) {
			// Um ramo: sai do tronco a meio e foge para o lado.
			s = seed + part * 13.0;
			float from = floor(mix(2.0, 10.5, acaso(s)));
			a = ponto(from, NOS, a, b, e1, e2, jag, seed, braid);
			vec3 way = normalize(-axis * 0.75 + (e1 * (acaso(s + 1.0) - 0.5) + e2 * (acaso(s + 2.0) - 0.5)) * 2.8);
			b = a + way * tall * mix(0.14, 0.30, acaso(s + 3.0));
			many = UV2.y;
			jag *= 0.55;
			fat = 0.40;
			braid = vec3(0.0);
		}
		float i = UV.x;
		vec3 p = ponto(i, many, a, b, e1, e2, jag, s, braid);
		vec3 next = ponto(min(i + 1.0, many), many, a, b, e1, e2, jag, s, braid);
		vec3 last = ponto(max(i - 1.0, 0.0), many, a, b, e1, e2, jag, s, braid);
		// A lei da grossura: cai para um décimo num instante, e daí afina até ao fio.
		wide = how.x * (0.88 * exp(-age / 0.045) + 0.12 * max(1.0 - age / life, 0.0)) * fat * mix(0.60, 1.35, acaso(i * 3.7 + s));
		if (part > 0.5) {
			wide *= 1.0 - i / many;
		}
		vec3 eye = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
		vec3 along = (VIEW_MATRIX * vec4(next - last, 0.0)).xyz;
		VERTEX = eye + normalize(cross(along, eye) + vec3(0.00001)) * UV.y * wide * 0.5;
	} else if (part < 8.5) {
		// O anel de espuma que se abre no chão.
		float a = UV.x * 6.2832;
		float r = (0.25 + 1.35 * (1.0 - exp(-age / 0.09))) * grow;
		float band = 0.46 * (1.0 - age / 0.42) * grow * (0.75 + 0.5 * acaso(floor(UV.x * 24.0 + 0.5) + seed));
		wide = band;
		VERTEX = (VIEW_MATRIX * vec4(base + vec3(cos(a), 0.0, sin(a)) * (r + band * (UV.y - 0.5)) + vec3(0.0, 0.05, 0.0), 1.0)).xyz;
	} else {
		// As agulhas que saltam de onde bate.
		float s = seed + UV2.y * 5.3;
		float a = (UV2.y + acaso(s)) / 9.0 * 6.2832;
		float high = mix(0.10, 1.15, acaso(s + 1.0));
		vec3 way = vec3(cos(a) * cos(high), sin(high), sin(a) * cos(high));
		float far = mix(0.9, 2.2, acaso(s + 2.0)) * grow;
		float k = min(age / 0.30, 1.0);
		float tip = far * (1.0 - pow(1.0 - k, 4.0));
		float root = far * (1.0 - pow(1.0 - k, 1.6)) * 0.95;
		vec3 p = base + vec3(0.0, 0.08, 0.0) + way * mix(root, tip, UV.x);
		wide = 0.13 * grow * (1.0 - k) * (1.0 - UV.x);
		vec3 eye = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
		vec3 along = (VIEW_MATRIX * vec4(way, 0.0)).xyz;
		VERTEX = k >= 1.0 ? out_ : eye + normalize(cross(along, eye) + vec3(0.00001)) * UV.y * wide * 0.5;
	}
}

void fragment() {
	float a = abs(at.y);
	vec3 tone = miolo;
	if (who.y < 7.5) {
		// Nos primeiros instantes a borda vem rasgada; no fim parte-se em traços.
		a += acaso(floor(at.x * 5.0) + who.x * 3.0 + floor(age * 45.0)) * 0.22 * smoothstep(0.25, 0.9, wide);
		if (a > 1.0 || acaso(floor(at.x * 2.4) + who.x) < smoothstep(0.40, 1.0, age / who.z) * 1.1) {
			discard;
		}
		float edge = clamp(0.034 / max(wide, 0.01), 0.05, 0.32);
		tone = a > 1.0 - edge ? fundo : (a > 0.56 ? corpo : miolo);
	} else if (who.y < 8.5) {
		float foam = acaso(floor(at.x * 60.0) + who.x) * 0.55 + acaso(floor(at.x * 23.0) + who.x) * 0.35;
		if (at.y < foam * smoothstep(0.02, 0.36, age) + 0.05) {
			discard;
		}
		tone = at.y > 0.62 ? miolo : (at.y > 0.34 ? corpo : fundo);
	} else {
		tone = a > 0.72 ? corpo : miolo;
	}
	ALBEDO = tone;
}
