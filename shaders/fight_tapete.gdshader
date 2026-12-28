shader_type spatial;
// O chão de quem se transformou (scripts/fight/fight_forms.gd): espalha-se dos pés dele com uma orla acesa. estilo 0 = o musgo claro e as
// pétalas do BROTO EM FLOR; 1 = as ondas de energia dos outros, nas cores deles. Só acende e clareia: nunca escurece o chão.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec2 centro = vec2(0.0);
uniform float onda = 0.0;
uniform float fim = 17.0;                       // onde acaba o campo
uniform int estilo = 0;
uniform vec3 cor_a = vec3(0.68, 0.82, 0.50);
uniform vec3 cor_b = vec3(0.84, 0.92, 0.66);
uniform vec3 cor_c = vec3(1.0, 0.88, 0.55);     // a orla
uniform vec3 cor_d = vec3(1.0, 0.72, 0.85);     // as pétalas caídas
uniform float noite = 0.0;
varying vec2 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float acaso(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// As pétalas caídas: uma por casa, cada uma virada para seu lado.
float petalas(vec2 p, float corte) {
	vec2 casa = floor(p);
	float r = acaso(casa);
	vec2 q = fract(p) - 0.5 - 0.26 * (vec2(acaso(casa + 3.1), acaso(casa + 7.7)) * 2.0 - 1.0);
	float a = r * 40.0;
	q = vec2(q.x * cos(a) + q.y * sin(a), q.y * cos(a) - q.x * sin(a));
	q.x += q.y * q.y * 1.6;
	return (1.0 - smoothstep(0.80, 1.0, length(q / vec2(0.105, 0.19)))) * step(corte, acaso(casa + 1.7));
}

void fragment() {
	float d = distance(w, centro);
	vec4 n = texture(ruido, w * 0.085);
	vec4 m = texture(ruido, w * 0.43);
	float e = onda - d + (n.r - 0.5) * 2.4 + (m.g - 0.5) * 0.9;
	float longe = 1.0 - smoothstep(fim - 1.4, fim, length(w));
	float orla = exp(-abs(e - 0.22) * 3.2) * step(0.02, onda) * (1.0 - smoothstep(fim - 2.0, fim + 1.5, onda) * 0.0);
	float dentro = smoothstep(0.0, 1.0, e);
	vec3 c;
	float forte;
	if (estilo == 0) {
		c = mix(cor_a, cor_b, smoothstep(0.30, 0.70, n.g * 0.55 + m.r * 0.45));
		c *= 0.94 + 0.12 * m.a;
		forte = mix(0.74, 0.97, smoothstep(0.30, 0.52, n.a * 0.6 + m.b * 0.25 + 0.10));
		float um = petalas(w * 2.3, 0.52);
		float dois = petalas(w * 3.4 + 5.0, 0.66);
		c = mix(c, mix(cor_d, vec3(1.0, 0.96, 0.95), acaso(floor(w * 2.3))), um);
		c = mix(c, vec3(1.0, 0.93, 0.90), dois);
		forte = max(forte, max(um, dois) * 0.96);
	} else {
		float corre = fract(d * 0.22 - TIME * 0.55);
		float anel = exp(-corre * 7.0) * smoothstep(0.0, 0.04, corre);
		float a = atan(w.y - centro.y, w.x - centro.x);
		float raios = smoothstep(0.86, 1.0, sin(a * 24.0 + n.r * 5.0) * 0.5 + 0.5) * smoothstep(0.42, 0.62, m.r);
		c = mix(cor_a, cor_b, clamp(anel + raios, 0.0, 1.0));
		forte = 0.16 + 0.50 * anel + 0.30 * raios;
	}
	c = mix(c, cor_c, clamp(orla * 1.1, 0.0, 1.0));
	ALBEDO = c * (1.0 - 0.45 * noite) + cor_c * orla * 0.45;
	ALPHA = clamp(dentro * forte + orla, 0.0, 1.0) * longe;
}
