shader_type spatial;
// O assento de cada árvore no chão do mapa de Voltara: um tom muito leve debaixo da copa, para ela
// não parecer a flutuar (o chão do mapa não tem manchas escuras). À noite quase some.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float night = 0.0;

void fragment() {
	float d = length((UV - 0.5) * 2.0);
	float a = 1.0 - smoothstep(0.3, 1.0, d);
	ALBEDO = vec3(0.12, 0.20, 0.14);
	ALPHA = a * a * mix(0.20, 0.08, night);
}
