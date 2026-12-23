shader_type spatial;
// A bola de um holograma: escura e transparente por dentro, com o rebordo a brilhar e riscas a correr.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform vec3 cor : source_color = vec3(0.32, 0.86, 1.0);
uniform vec3 fundo : source_color = vec3(0.02, 0.10, 0.20);
uniform float forca = 1.0;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	float lines = 0.5 + 0.5 * sin(at.y * 260.0 - TIME * 5.0);
	float band = smoothstep(0.97, 1.0, sin(at.y * 9.0 - TIME * 1.7));
	float light = rim * (0.75 + 0.25 * lines) + band * 0.22;
	ALBEDO = mix(fundo, cor, clamp(light, 0.0, 1.0));
	ALPHA = clamp((0.58 + 0.42 * light) * forca, 0.0, 1.0);
}
