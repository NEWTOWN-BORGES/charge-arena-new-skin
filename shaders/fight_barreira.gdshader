shader_type spatial;
// A barreira de luz à volta do ringue: só se vê onde alguém lhe bate, em favos que se acendem e se apagam a partir dali.
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 toques[4];           // onde (mundo) e há quanto tempo
uniform float forcas[4];
uniform vec3 cor : source_color = vec3(0.42, 0.90, 1.0);
uniform float raio_todo = 17.9;
varying vec3 at;

float favo(vec2 p) {
	p.x *= 1.1547;
	p.y += mod(floor(p.x), 2.0) * 0.5;
	p = abs(fract(p) - 0.5);
	return abs(max(p.x * 1.5 + p.y, p.y * 2.0) - 1.0);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float a = 0.0;
	vec2 q = vec2(atan(at.x, at.z) * raio_todo, at.y) * 1.5;
	float borda = smoothstep(0.16, 0.02, favo(q));
	for (int k = 0; k < 4; k++) {
		float t = toques[k].w;
		if (t < 1.0) {
			float d = distance(at, toques[k].xyz);
			float raio = (1.0 - pow(1.0 - t, 2.5)) * 7.0 * forcas[k];
			float anel = exp(-pow((d - raio) * 1.6, 2.0));
			float dentro = smoothstep(raio + 0.3, raio * 0.3, d);
			a += (anel * (0.35 + 0.9 * borda) + dentro * borda * 0.55 + exp(-d * d * 1.2) * 0.8 * (1.0 - t)) * (1.0 - t) * (1.0 - t * 0.5);
		}
	}
	a *= smoothstep(6.8, 4.5, at.y);
	ALBEDO = cor * a * 1.3;
	ALPHA = clamp(a, 0.0, 1.0);
}
