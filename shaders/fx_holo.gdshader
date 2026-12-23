shader_type spatial;
// Uma pele de luz por cima de um tijolo (a capa espelho, a esponja): faces quase transparentes com uma malha a passar, arestas acesas.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.2, 0.85, 1.0, 1.0);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// UV de uma BoxMesh: cada face ocupa um sexto do quadrado (3 por 2).
	vec2 face = fract(UV * vec2(3.0, 2.0));
	vec2 rim = min(face, 1.0 - face);
	float edge = smoothstep(0.085, 0.0, min(rim.x, rim.y));
	float line = smoothstep(0.020, 0.0, min(rim.x, rim.y));
	float sweep = pow(0.5 + 0.5 * sin(world.x * 1.3 + world.z * 0.9 - TIME * 5.0), 10.0);
	float scan = 0.5 + 0.5 * sin(world.y * 46.0 - TIME * 8.0);
	float facing = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	float body = 0.15 + scan * 0.07 + edge * 0.85 + sweep * 0.42 + facing * 0.12;
	ALBEDO = tint.rgb * body + vec3(1.0) * (line * 0.75 + sweep * edge * 0.4);
	ALPHA = clamp(body * 0.62 + line * 0.4, 0.0, 1.0);
}
