shader_type spatial;
// A marca de um tiro numa parede: queimada à volta, um furo ao meio que ainda brilha um instante.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float agora = 0.0;
varying float quando;
varying float acaso;

void vertex() {
	quando = INSTANCE_CUSTOM.x;
	acaso = INSTANCE_CUSTOM.y;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float a = atan(q.y, q.x);
	float r = length(q) * (1.0 + 0.16 * sin(a * 5.0 + acaso * 9.0) + 0.10 * sin(a * 11.0 + acaso * 31.0));
	float quente = exp(-max(agora - quando, 0.0) * 2.6);
	vec3 c = mix(vec3(0.045, 0.040, 0.040), vec3(1.0, 0.45, 0.12), quente * smoothstep(0.45, 0.10, r));
	ALBEDO = c;
	ALPHA = smoothstep(1.0, 0.25, r) * 0.55 + smoothstep(0.32, 0.22, r) * 0.45;
}
