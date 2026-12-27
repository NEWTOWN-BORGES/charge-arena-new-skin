shader_type spatial;
// As plantas da ESTUFA (scripts/fps/tactic_plants.gd): cor nos vértices, luz dos dois lados e as pontas (alfa) a abanar devagar.
render_mode unshaded, cull_disabled;

uniform vec3 sun = vec3(-0.42, 0.52, 0.74);
varying float lit;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = at.x * 0.61 + at.z * 0.47 + at.y * 0.33;
	float sway = COLOR.a;
	VERTEX.x += sin(TIME * 1.5 + phase) * 0.05 * sway;
	VERTEX.z += cos(TIME * 1.1 + phase * 1.3) * 0.04 * sway;
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lit = 0.74 + 0.36 * abs(dot(n, normalize(sun))) + 0.10 * abs(n.y);
}

void fragment() {
	ALBEDO = COLOR.rgb * lit * (FRONT_FACING ? 1.0 : 1.08);
}
