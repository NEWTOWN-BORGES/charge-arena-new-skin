shader_type spatial;
// O halo quente à volta de cada lampião.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float noite = 0.0;
uniform vec3 cor : source_color = vec3(1.0, 0.62, 0.25);
varying float pisca;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	vec4 meio = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	meio.xy += VERTEX.xy * s;
	meio.z += 0.30;
	POSITION = PROJECTION_MATRIX * meio;
	pisca = 0.90 + 0.10 * sin(TIME * 7.0 + MODEL_MATRIX[3].x * 2.0) * sin(TIME * 4.3 + MODEL_MATRIX[3].z);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - d, 0.0), 2.6) * 0.42 + pow(max(1.0 - d * 2.6, 0.0), 2.0) * 0.45;
	ALBEDO = cor * a * pisca * (1.0 + 0.9 * noite);
}
