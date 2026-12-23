shader_type spatial;
// As rajadas de laser (scripts/presentation/laser_bolts.gd): cada troço de uma rajada é uma cápsula de luz virada para a câmara,
// com o miolo branco, o corpo na cor do robô e um halo à volta. Uma instância por troço (uma rajada que faz ricochete dobra-se em
// dois) e outra, deitada no chão, para o clarão que ela lá deixa. Tudo num só desenho.
// O que vem na instância:
//   origem = a cauda do troço; base x = da cauda à cabeça;
//   base y = (raio do corpo, estilo, semente); base z = (onde começa e onde acaba este troço na rajada, 0..1; 1 = é o clarão do chão)
//   COLOR = a cor e a força; INSTANCE_CUSTOM = (carregada, idade, comprimento da rajada toda, fantasma)
// Estilos: 0 rajada, 1 pesada, 2 dupla, 3 meia-lua, 4 de precisão, 5 granada, 6 em ziguezague, 7 estilhaço.
// Mistura com alfa já multiplicado: soma luz, mas também tapa um pouco o que está por trás, para se ver num chão claro.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;

uniform float halo = 3.4;                 // o halo, em raios do corpo
uniform float fina = 0.0;                 // vista por trás do piloto (o PC): afila nas duas pontas e tem o miolo mais estreito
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
	float reach = shape.x * (shape.y == 3.0 ? 9.0 : (ends.z > 0.5 ? 6.5 : halo * (1.0 + 0.35 * more.x)));
	// O troço, com uma folga à volta para o halo.
	float x = mix(-reach, len + reach, VERTEX.x + 0.5);
	float y = VERTEX.y * 2.0 * reach;
	at = vec2(x, y);
	vec3 along = axis / len;
	if (ends.z > 0.5) {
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

void fragment() {
	float r = shape.x;
	float len = span.x;
	vec2 p = at;
	float u = mix(span.y, span.z, clamp(p.x / len, 0.0, 1.0));      // 0 na cauda da rajada, 1 na cabeça
	float t = TIME + shape.z * 7.0;
	vec3 vivid = tint.rgb;
	if (span.w > 0.5) {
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
