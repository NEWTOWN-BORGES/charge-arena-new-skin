shader_type spatial;
// A sombra macia de cada árvore no chão do mapa de Voltara (como no render do Blender, onde as
// árvores fazem sombra): uma mancha escura e azulada, mais forte no meio. À noite quase some.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float night = 0.0;

void fragment() {
	float d = length((UV - 0.5) * 2.0);
	float a = 1.0 - smoothstep(0.3, 1.0, d);
	ALBEDO = vec3(0.10, 0.13, 0.18);
	ALPHA = a * a * mix(0.42, 0.12, night);
}
