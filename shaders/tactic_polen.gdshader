shader_type spatial;
// O pólen que paira na ESTUFA VIVA: grãos que andam sempre à volta de quem vê (a mesma nuvem dá a volta, sem fim).
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
const float SALA = 15.0;
varying float brilho;

void vertex() {
	vec3 lugar = INSTANCE_CUSTOM.xyz * SALA;
	float s = INSTANCE_CUSTOM.w;
	lugar += vec3(sin(TIME * 0.13 + s * 40.0) * 0.9 + TIME * 0.10, sin(TIME * 0.21 + s * 23.0) * 0.6 - TIME * 0.035, cos(TIME * 0.11 + s * 31.0) * 0.9);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = cam + mod(lugar - cam, vec3(SALA)) - SALA * 0.5;
	float d = length(p - cam);
	float lado = 0.010 + 0.012 * s;
	p += (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * lado;
	brilho = smoothstep(0.5, 1.6, d) * (1.0 - smoothstep(5.0, 7.4, d)) * (0.45 + 0.55 * sin(TIME * (0.7 + s) + s * 60.0));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(1.0, 0.90, 0.62) * smoothstep(1.0, 0.1, r) * max(brilho, 0.0) * 0.75;
}
