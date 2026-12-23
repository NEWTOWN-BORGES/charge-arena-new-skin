shader_type spatial;
// O traço do coração no monitor: corre da esquerda para a direita e apaga-se atrás de si.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 cor : source_color = vec3(0.35, 1.0, 0.75);
uniform float ritmo = 1.0;          // batidas por segundo
uniform float relogio = 0.0;

float beat(float t) {
	float x = fract(t);
	return 0.10 * exp(-pow((x - 0.18) / 0.030, 2.0)) - 0.12 * exp(-pow((x - 0.285) / 0.011, 2.0)) + 0.85 * exp(-pow((x - 0.31) / 0.013, 2.0))
		- 0.24 * exp(-pow((x - 0.34) / 0.013, 2.0)) + 0.20 * exp(-pow((x - 0.52) / 0.045, 2.0));
}

void fragment() {
	float sweep = fract(relogio * 0.42);
	float behind = fract(sweep - UV.x);
	float t = (relogio - behind / 0.42) * ritmo;
	float y = 0.36 + 0.46 * beat(t);
	float slope = abs(beat(t + 0.006) - beat(t - 0.006)) * 26.0;
	float d = abs((1.0 - UV.y) - y) / (1.0 + slope);
	float line = smoothstep(0.022, 0.006, d) + 0.35 * smoothstep(0.075, 0.0, d);
	float fade = pow(1.0 - behind, 1.7);
	vec2 g = abs(fract(UV * vec2(9.0, 6.0)) - 0.5);
	float grid = smoothstep(0.47, 0.50, max(g.x, g.y)) * 0.10;
	float head = smoothstep(0.030, 0.0, length((vec2(UV.x, 1.0 - UV.y) - vec2(sweep, 0.36 + 0.46 * beat(relogio * ritmo))) * vec2(1.0, 0.75)));
	ALBEDO = cor * (line * fade * 1.4 + grid + head * 1.5);
	ALPHA = clamp(line * fade + grid + head, 0.0, 1.0);
}
