shader_type spatial;
// Uma malha por contacto. Em UV2, 0 é a luz no chão, 1 e 2 são as duas
// frentes de pressão e 3 são os traços que saem no sentido do golpe.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform vec3 tom : source_color = vec3(1.0, 0.6, 0.16);
uniform float idade = 0.0;
uniform float vida = 0.32;
uniform float tamanho = 1.0;
uniform float energia = 1.0;
uniform float fase = 0.0;
uniform float chao = 0.0;
uniform vec3 rumo = vec3(0.0, 0.0, -1.0);
varying float brilho;
varying float quente;

void vertex() {
	float t = clamp(idade / max(vida, 0.001), 0.0, 1.0);
	vec3 centro = MODEL_MATRIX[3].xyz;
	vec3 pos = (VIEW_MATRIX * vec4(centro, 1.0)).xyz;
	float parte = UV2.x;
	float k = 1.0 - t;
	float abre = 1.0 - k * k * k;
	quente = 0.0;
	if (parte < 0.5) {
		// O reflexo perde alcance nos golpes altos. Não atravessa os lutadores.
		float r = tamanho * (0.78 + 0.75 * abre) * step(0.01, chao);
		vec3 pe = vec3(centro.x + UV.x * r, 0.042, centro.z + UV.y * r);
		pos = (VIEW_MATRIX * vec4(pe, 1.0)).xyz;
		brilho = 0.58 * chao * k * k;
	} else {
		vec2 eixo = (mat3(VIEW_MATRIX) * rumo).xy;
		eixo = dot(eixo, eixo) > 0.001 ? normalize(eixo) : vec2(1.0, 0.0);
		vec2 lado = vec2(-eixo.y, eixo.x);
		float u = UV.x;
		float forma = sin(3.14159265 * u);
		vec2 offset;
		if (parte < 2.5) {
			float sinal = parte < 1.5 ? 1.0 : -1.0;
			float a = sinal * mix(0.38, 2.73, u) + fase * 0.18 + sinal * t * 0.32;
			float raio = (0.13 + 0.82 * abre) * (sinal > 0.0 ? 1.0 : 0.82);
			raio += forma * UV.y * (0.016 + 0.046 * k);
			offset = vec2(cos(a) * 0.78, sin(a)) * raio;
			brilho = forma * k * (0.70 + 0.30 * k);
			quente = 0.38 * k;
		} else {
			float n = UV2.y;
			float seed = fract(n * 0.618 + fase);
			float a = n * 2.40 + fase * 3.0;
			vec2 dir = vec2(cos(a), sin(a));
			float r = (0.21 + abre * (0.54 + seed * 0.77));
			float len = (0.23 + 0.40 * seed) * k;
			offset = dir * (r - (1.0 - u) * len);
			offset += vec2(-dir.y, dir.x) * (0.014 + seed * 0.018) * UV.y * forma;
			brilho = forma * (1.0 - smoothstep(0.20, 0.88, t));
			quente = k * u;
		}
		offset.x += 0.18 * abre;
		pos.xy += tamanho * (eixo * offset.x + lado * offset.y);
		pos.z += 0.045;
	}
	VERTEX = pos;
}

void fragment() {
	float d = abs(UV.y);
	float mask = 1.0 - smoothstep(0.18, 1.0, d);
	if (UV2.x < 0.5) {
		float fall = max(0.0, 1.0 - dot(UV, UV));
		mask = fall * fall * fall;
	}
	ALBEDO = mix(tom, vec3(1.0, 0.98, 0.9), quente * mask);
	ALPHA = clamp(brilho * mask * energia, 0.0, 1.0);
}
