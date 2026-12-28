shader_type spatial;
// A salva dos canhões: o clarão e o fumo branco a sair pelas portinholas. Em INSTANCE_CUSTOM: atraso, tamanho, voltas, 1 = clarão. A normal da
// instância (o eixo x dela) é para onde o canhão aponta.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float idade = 99.0;
uniform vec3 cor : source_color = vec3(1.0);
varying float vida;
varying float clarao;
varying vec2 muda;
varying vec2 lado;

void vertex() {
	vec4 d = INSTANCE_CUSTOM;
	float t = idade - d.x;
	clarao = d.w;
	float dura = d.w > 0.5 ? 0.16 : 3.1;
	vida = clamp(t / dura, 0.0, 1.0);
	float viva = step(0.0, t) * step(t, dura);
	vec3 fora = MODEL_MATRIX[0].xyz;
	float vai = 1.0 - exp(-3.2 * max(t, 0.0));
	vec3 at = MODEL_MATRIX[3].xyz + fora * (d.w > 0.5 ? 0.35 : vai * (1.2 + 3.4 * d.z)) + vec3(0.0, d.w > 0.5 ? 0.0 : t * 0.75 + vai * (0.35 + d.y * 1.5), (d.y - 0.5) * vai * 1.6);
	float s = d.w > 0.5 ? 2.6 * (0.6 + vida) : (0.45 + 3.0 * vai) * (0.7 + 0.6 * d.y);
	float a = d.z * 6.28 + t * (d.y - 0.5) * 0.8;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	vec4 meio = VIEW_MATRIX * vec4(at, 1.0);
	meio.xy += q * s * viva;
	lado = q;
	POSITION = PROJECTION_MATRIX * meio;
	muda = vec2(d.x * 7.0 + d.y, d.z * 3.0);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	vec2 w = lado * 9.0 + muda * 11.0;
	float n = 0.5 + 0.26 * sin(w.x + 1.7 * sin(w.y * 0.8 + muda.x * 3.0)) * cos(w.y + 1.3 * sin(w.x * 0.7)) + 0.11 * sin(w.x * 2.3 + w.y * 1.9);
	if (clarao > 0.5) {
		float raios = 0.6 + 0.4 * sin(atan(UV.y - 0.5, UV.x - 0.5) * 7.0 + muda.x * 9.0);
		float a = smoothstep(1.0, 0.1, d / raios) * (1.0 - vida);
		ALBEDO = mix(vec3(1.0, 0.62, 0.18), vec3(1.25, 1.15, 0.95), smoothstep(0.7, 0.1, d));
		ALPHA = clamp(a, 0.0, 1.0);
	} else {
		float corpo = d + (n - 0.5) * 0.85 + vida * 0.35;
		float a = smoothstep(1.0, 0.42, corpo) * (1.0 - vida * vida) * 0.94;
		// Fumo branco com volume: o sol dá-lhe de cima e do lado, o resto fica na sombra azulada.
		float sol = clamp(0.52 + lado.y * 1.05 + lado.x * 0.45 + (n - 0.5) * 1.1, 0.0, 1.0);
		vec3 c = mix(vec3(0.60, 0.62, 0.74), vec3(1.06, 1.01, 0.94), smoothstep(0.12, 0.88, sol));
		// Mal sai do cano, o clarão pinta-o por dentro; e nas bordas fica um resto da cor de quem ganhou.
		c = mix(c, vec3(1.25, 0.66, 0.26), smoothstep(0.13, 0.0, vida) * smoothstep(1.0, 0.2, d) * 0.85);
		ALBEDO = mix(c, c * (0.40 + 0.95 * cor), 0.24 * smoothstep(0.30, 0.95, corpo));
		ALPHA = clamp(a, 0.0, 1.0);
	}
}
