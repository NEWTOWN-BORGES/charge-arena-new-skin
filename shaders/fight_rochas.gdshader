shader_type spatial;
// As rochas que rompem o chão em fila (scripts/fight/fight_show.gd): cada uma sai com o seu atraso, passa do ponto, fica e
// afunda-se; ao pé de cada fila corre uma linha em brasa que arrefece. Um desenho para todas.
//   INSTANCE_CUSTOM = (atraso, semente, tamanho). UV.x = a altura na pedra (0 a base, 1 a ponta), UV.y = 1 na linha de brasa
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform float idade = 0.0;
uniform float vida = 1.5;
uniform vec3 luz : source_color = vec3(0.62, 0.24, 0.24);
uniform vec3 corpo : source_color = vec3(0.38, 0.07, 0.10);
uniform vec3 sombra : source_color = vec3(0.15, 0.02, 0.06);
uniform vec3 brasa : source_color = vec3(1.0, 0.36, 0.42);
varying vec3 way;
varying vec3 how;                         // altura, brasa, idade desta
varying float seed;

float acaso(float n) {
	return fract(sin(n * 12.9898 + 4.1) * 43758.5453);
}

void vertex() {
	float t = idade - INSTANCE_CUSTOM.x;
	seed = INSTANCE_CUSTOM.y;
	float up = smoothstep(0.0, 0.05, t) * (1.0 + 0.38 * exp(-max(t - 0.05, 0.0) / 0.05));
	up *= 1.0 - smoothstep(vida * 0.52, vida, t);
	if (UV.y > 0.5) {
		float open = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.45, 0.95, t));
		VERTEX.x *= 0.30 + 0.95 * open;
		VERTEX.xz *= t < 0.0 || t > 0.95 ? 0.0 : 1.0;
	} else {
		// Cada pedra virada para o seu lado, inclinada para fora.
		float a = seed * 6.2832;
		float s = sin(a);
		float c = cos(a);
		VERTEX.xz = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xz;
		NORMAL.xz = mat2(vec2(c, s), vec2(-s, c)) * NORMAL.xz;
		VERTEX.y = VERTEX.y * up - (1.0 - min(up, 1.0)) * 0.25;
		VERTEX.x += VERTEX.y * (acaso(seed * 31.0) - 0.5) * 0.9;
		VERTEX *= t < 0.0 || up < 0.02 ? 0.0 : INSTANCE_CUSTOM.z;
	}
	how = vec3(UV, t);
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float heat = exp(-max(how.z, 0.0) / 0.34);
	vec3 hot = heat > 0.62 ? vec3(1.0, 0.97, 0.93) : (heat > 0.26 ? brasa : (heat > 0.13 ? mix(brasa, corpo, 0.55) : corpo));
	if (how.y > 0.5) {
		ALBEDO = hot;
	} else {
		float lit = dot(normalize(way), normalize(vec3(0.45, 0.80, 0.35)));
		ALBEDO = how.x < 0.10 + 0.30 * heat ? hot : (lit > 0.52 ? luz : (lit > 0.02 ? corpo : sombra));
	}
}
