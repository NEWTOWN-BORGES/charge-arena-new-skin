shader_type spatial;
// O raio de um tiro (fps_duel.gd): uma fita virada para a câmara, com o miolo branco e a cor do piloto à volta.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying vec2 q;
varying vec4 cor;

void vertex() {
	vec3 a = MODEL_MATRIX[3].xyz;
	vec3 d = MODEL_MATRIX[1].xyz;
	vec3 at = a + d * (VERTEX.y + 0.5);
	vec3 lado = normalize(cross(d, CAMERA_POSITION_WORLD - at) + vec3(0.00001));
	float grosso = length(MODEL_MATRIX[0].xyz);
	at += lado * VERTEX.x * grosso;
	q = vec2(VERTEX.x * 2.0, VERTEX.y + 0.5);
	cor = COLOR;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float r = abs(q.x);
	float ponta = smoothstep(0.0, 0.55, q.y) * smoothstep(1.0, 0.94, q.y);
	float miolo = smoothstep(0.26, 0.10, r);
	float halo = pow(max(1.0 - r, 0.0), 2.4);
	ALBEDO = (cor.rgb * halo * 1.1 + vec3(1.0, 0.98, 0.92) * miolo * 1.4) * ponta * cor.a;
}
