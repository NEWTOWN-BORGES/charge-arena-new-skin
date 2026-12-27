shader_type spatial;
// Os papelinhos do fim: caem às voltas, metade na cor de quem ganhou.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float idade = 0.0;
uniform vec3 cor : source_color = vec3(0.2, 0.75, 0.95);
varying vec3 tinta;

void vertex() {
	vec4 d = INSTANCE_CUSTOM;
	float t = idade * (0.8 + 0.5 * d.x);
	float a = t * (3.0 + 5.0 * d.y) + d.z * 6.28;
	float b = t * (2.0 + 4.0 * d.z) + d.x * 6.28;
	vec3 v = VERTEX;
	v = vec3(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a), 0.0);
	v = vec3(v.x, v.y * cos(b), v.y * sin(b));
	v += vec3(sin(t * 1.7 + d.y * 6.28) * 0.7, -t * (2.2 + 1.1 * d.w), cos(t * 1.4 + d.x * 6.28) * 0.7);
	float chao = 0.02 - MODEL_MATRIX[3].y;
	VERTEX = v;
	vec4 w = MODEL_MATRIX * vec4(v, 1.0);
	if (w.y < 0.03) {
		VERTEX.y += 0.03 - w.y;
	}
	tinta = d.w < 0.5 ? cor : (d.w < 0.7 ? vec3(1.0, 0.80, 0.25) : (d.w < 0.85 ? vec3(1.0) : vec3(0.10, 0.75, 0.68)));
	tinta *= 0.75 + 0.35 * abs(cos(b));
	NORMAL = vec3(0.0, chao * 0.0 + 1.0, 0.0);
}

void fragment() {
	ALBEDO = tinta;
	ALPHA = clamp((8.4 - idade) * 1.5, 0.0, 1.0);
}
