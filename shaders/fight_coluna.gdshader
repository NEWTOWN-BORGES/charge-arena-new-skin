shader_type spatial;
// A coluna de fogo (scripts/fight/fight_show.gd): bandas verticais lisas de borda dura, do creme ao meio até um fio muito vivo nas
// bordas, com riscos a correr para cima; nasce num instante, passa do ponto e assenta. Ao fechar, o meio apaga-se primeiro e os
// dois fios das bordas juntam-se. Opaca, uma só camada.
//   origem = o chão. UV2.x = a parte: 0 a coluna (UV = ângulo, altura), 1 os aros (UV = ângulo, lado), 2 os losangos (UV2.y = qual)
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;

uniform float idade = 0.0;
uniform float vida = 0.9;
uniform float raio = 1.0;
uniform float alto = 9.0;
uniform float silhueta = 0.0;             // 1 = toda branca: a imagem de impacto
uniform vec3 creme : source_color = vec3(1.0, 0.97, 0.76);
uniform vec3 claro : source_color = vec3(0.99, 0.86, 0.45);
uniform vec3 meio : source_color = vec3(0.96, 0.60, 0.20);
uniform vec3 forte : source_color = vec3(0.86, 0.32, 0.13);
uniform vec3 fio : source_color = vec3(1.0, 0.22, 0.10);
varying vec3 side;
varying vec2 at;
varying float high;
varying flat vec3 foot;
varying flat vec2 part;

float acaso(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(acaso(i), acaso(i + vec2(1.0, 0.0)), f.x), mix(acaso(i + vec2(0.0, 1.0)), acaso(i + vec2(1.0)), f.x), f.y);
}

float tamanho(float t) {
	float over = 1.0 + 0.30 * exp(-max(t - 0.035, 0.0) / 0.055);
	return mix(0.35, 1.0, smoothstep(0.0, 0.035, t)) * over * (1.0 - 0.64 * smoothstep(vida - 0.26, vida, t)) * (1.0 + 0.03 * sin(t * 74.0));
}

void vertex() {
	foot = MODEL_MATRIX[3].xyz;
	part = UV2;
	at = UV;
	float r = raio * tamanho(idade);
	float tall = alto * mix(0.5, 1.0, smoothstep(0.0, 0.05, idade));
	float a = UV.x * 6.2832;
	vec3 p = foot;
	side = vec3(cos(a), 0.0, sin(a));
	high = UV.y * tall;
	bool gone = idade > vida;
	if (part.x < 0.5) {
		p += side * r * (1.0 + 0.42 * pow(1.0 - UV.y, 9.0)) + vec3(0.0, high, 0.0);
	} else if (part.x < 1.5) {
		// Dois aros finos e inclinados, a dar a volta.
		float lift = part.y < 0.5 ? 0.24 : 0.62;
		float k = smoothstep(0.05, 0.22, idade);
		high = tall * lift + sin(a + part.y * 2.4 + idade * 5.0) * r * 0.34;
		p += side * r * (1.30 + 0.35 * (1.0 - k)) + vec3(0.0, high + (UV.y - 0.5) * 0.10 * raio * k, 0.0);
		gone = gone || idade < 0.05 || idade > vida - 0.24 || silhueta > 0.5;
	} else {
		float s = part.y * 7.7;
		float b = acaso(vec2(s, 1.0)) * 6.2832;
		float up = fract(acaso(vec2(s, 2.0)) + idade * mix(0.9, 1.8, acaso(vec2(s, 3.0))));
		high = up * min(tall, 7.0) * 0.8;
		p += vec3(cos(b), 0.0, sin(b)) * r * mix(1.15, 2.1, acaso(vec2(s, 4.0))) + vec3(0.0, high, 0.0);
		gone = gone || idade < 0.05 || silhueta > 0.5;
	}
	vec3 eye = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	if (part.x > 1.5) {
		float size = mix(0.06, 0.15, acaso(vec2(part.y, 5.0))) * (1.0 - high / (alto * 0.85)) * smoothstep(0.0, 0.10, vida - idade) * (0.6 + 0.4 * raio);
		eye.xy += UV * vec2(0.62, 1.25) * size;
	}
	VERTEX = gone ? vec3(0.0, 0.0, 9.0) : eye;
}

void fragment() {
	vec3 tone = creme;
	if (part.x < 0.5) {
		vec2 to = INV_VIEW_MATRIX[3].xz - foot.xz;
		float far = max(length(to), 0.1);
		float c = dot(normalize(side.xz), to / far);
		float x = min((1.0 - c) / (1.0 - min(raio / far, 0.7)), 1.4);
		float turn = at.x * 6.2832;
		x += (ruido(vec2(at.x * 30.0, high * 0.60 - idade * 13.0)) - 0.5) * 0.36 * (1.0 - smoothstep(0.75, 1.0, x));
		// A base e o topo são comidos por dentes de fogo; a fechar, o meio some-se primeiro.
		float teeth = ruido(vec2(at.x * 26.0, idade * 11.0));
		if (high < teeth * 0.42 * raio * step(0.06, idade) || at.y > 0.70 + 0.30 * ruido(vec2(at.x * 17.0, idade * 9.0))) {
			discard;
		}
		float gone = smoothstep(vida - 0.30, vida - 0.10, idade) * 0.92;
		if (gone > 0.0 && (x < gone || c < 0.0)) {
			discard;
		}
		tone = x < -0.09 ? forte : (x < -0.045 ? meio : creme);
		tone = x < 0.34 ? tone : (x < 0.58 ? claro : (x < 0.78 ? meio : (x < 0.91 ? forte : fio)));
		if (c < 0.0) {
			tone = forte;
		}
	} else if (part.x < 1.5) {
		tone = abs(at.y - 0.5) > 0.30 ? fio : creme;
	} else {
		if (abs(at.x) + abs(at.y) > 1.0) {
			discard;
		}
		tone = abs(at.x) + abs(at.y) > 0.55 ? meio : creme;
	}
	ALBEDO = mix(tone, vec3(1.0), silhueta);
}
