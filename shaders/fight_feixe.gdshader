shader_type spatial;
// O feixe da luta (scripts/fight/fight_show.gd): no primeiro instante é uma elipse enorme, depois um tubo de bandas de borda dura
// que pulsa e salta de cor, com uma fita escura a dar-lhe a volta e dois raios agarrados a ele; no fim afina até ao fio e parte-se.
//   origem = a boca; base y = daí até onde acaba. UV = (ao comprido, lado); UV2.x = a parte:
//   0 o tubo, 1 e 2 as fitas, 3 e 4 os raios, 5 as pétalas da boca, 6 as agulhas do fim (UV2.y = qual)
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;

uniform float idade = 0.0;
uniform float vida = 0.8;
uniform float largura = 0.55;
uniform float estouro = 1.0;              // o tamanho da elipse do primeiro instante
uniform vec3 claro : source_color = vec3(0.97, 1.0, 1.0);
uniform vec3 cor_a : source_color = vec3(0.37, 0.90, 1.0);
uniform vec3 cor_b : source_color = vec3(0.10, 0.52, 1.0);
uniform vec3 cor_c : source_color = vec3(0.55, 0.45, 1.0);
uniform vec3 fundo : source_color = vec3(0.09, 0.07, 0.36);
varying vec2 at;
varying float wide;
varying float dist;
varying flat float part;

float acaso(float n) {
	return fract(sin(n * 12.9898 + 4.1) * 43758.5453);
}

float ruido(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(acaso(i), acaso(i + 1.0), f * f * (3.0 - 2.0 * f));
}

float grossura(float t) {
	float burst = estouro * 3.2 * exp(-t / 0.030);
	float beat = 1.0 + 0.16 * step(0.5, fract(t * 14.0));
	return largura * (burst + smoothstep(0.0, 0.02, t) * beat * clamp((vida - t) / 0.22, 0.0, 1.0));
}

void vertex() {
	vec3 mouth = MODEL_MATRIX[3].xyz;
	vec3 up = MODEL_MATRIX[1].xyz;
	float tall = max(length(up), 0.001);
	vec3 axis = up / tall;
	vec3 e1 = normalize(cross(axis, abs(axis.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 e2 = cross(axis, e1);
	float w = grossura(idade);
	float u = UV.x;
	part = UV2.x;
	at = UV;
	dist = u * tall;
	vec3 p = mouth + up * u;
	vec3 along = axis;
	wide = w;
	bool gone = idade > vida;
	if (part < 0.5) {
		float oval = sqrt(max(1.0 - (2.0 * u - 1.0) * (2.0 * u - 1.0), 0.0));
		wide *= mix(1.0, oval, exp(-idade / 0.030)) * mix(0.42, 1.0, smoothstep(0.0, 1.1, dist));
	} else if (part < 2.5) {
		float turn = dist * 1.35 - idade * 17.0 + part * 3.14159;
		float r = w * 0.62 + 0.05;
		vec3 out_ = e1 * cos(turn) + e2 * sin(turn);
		p += out_ * r;
		along = normalize(axis + (e2 * cos(turn) - e1 * sin(turn)) * 1.35 * r);
		// Uma pincelada que corre pelo feixe, não uma mola inteira.
		wide = 0.30 * largura * max(sin(6.2832 * (u * tall * 0.13 - idade * 2.3) + part * 2.2), 0.0);
		gone = gone || idade < 0.07 || idade > vida - 0.20;
	} else if (part < 4.5) {
		float shape = floor(idade * 24.0) + part * 17.0;
		float i = floor(u * 30.0 + 0.5);
		vec2 a = (vec2(acaso(i + shape), acaso(i * 1.9 + shape + 3.0)) - 0.5) * 2.0;
		vec2 b = (vec2(acaso(i + 1.0 + shape), acaso((i + 1.0) * 1.9 + shape + 3.0)) - 0.5) * 2.0;
		float r = (w * 0.62 + 0.10) * smoothstep(0.0, 0.05, u);
		p += (e1 * a.x + e2 * a.y) * r;
		along = normalize(axis * tall / 30.0 + (e1 * (b.x - a.x) + e2 * (b.y - a.y)) * r);
		wide = 0.055 * (0.5 + largura);
		gone = gone || idade > vida - 0.10;
	} else {
		// As pétalas da boca e as agulhas de onde bate: uma forma nova de dois em dois fotogramas.
		float s = UV2.y * 5.3 + part + floor(idade * 30.0) * 7.0;
		float a = (UV2.y + acaso(s)) / 9.0 * 6.2832;
		float open = mix(0.35, 1.25, acaso(s + 1.0));
		float dir = part < 5.5 ? 1.0 : -1.0;
		vec3 way = axis * dir * cos(open) + (e1 * cos(a) + e2 * sin(a)) * sin(open);
		float far = (part < 5.5 ? mix(0.6, 1.3, acaso(s + 2.0)) : mix(0.9, 2.1, acaso(s + 2.0))) * (0.4 + largura);
		p = (part < 5.5 ? mouth : mouth + up) + way * far * UV.x;
		along = way;
		wide = (part < 5.5 ? 0.34 : 0.16) * (0.4 + largura) * sin(3.14159 * min(UV.x * 0.8 + 0.2, 1.0));
		gone = gone || idade > vida - 0.16;
	}
	vec3 eye = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec3 dir_ = (VIEW_MATRIX * vec4(along, 0.0)).xyz;
	VERTEX = gone ? vec3(0.0, 0.0, 9.0) : eye + normalize(cross(dir_, eye) + vec3(0.00001)) * UV.y * wide * 0.5;
}

void fragment() {
	float a = abs(at.y);
	// As cores não passam umas para as outras: saltam.
	float n = floor(mod(idade * 30.0, 15.0));
	vec3 body = n < 2.0 || n == 5.0 || n == 10.0 ? cor_a : (n < 4.0 || (n > 5.5 && n < 8.5) ? cor_b : cor_c);
	vec3 tone = claro;
	if (part < 0.5) {
		a += (ruido(dist * 2.1 - idade * 34.0 + sign(at.y) * 7.0) - 0.5) * 0.24;
		float left = vida - idade;
		if (a > 1.0 || (left < 0.16 && acaso(floor(dist * 2.6)) > left / 0.16)) {
			discard;
		}
		float edge = clamp(0.045 / max(wide, 0.01), 0.07, 0.30);
		tone = a > 1.0 - edge ? fundo : (a > 0.70 ? body : (a > 0.48 ? mix(body, claro, 0.55) : claro));
	} else if (part < 2.5) {
		tone = a > 0.66 ? cor_c : fundo;
	} else if (part > 4.5) {
		tone = a > 0.62 ? body : claro;
	}
	ALBEDO = tone;
}
