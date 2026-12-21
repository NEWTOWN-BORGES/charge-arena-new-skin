shader_type spatial;
// As nuvens do mapa de Voltara: brancas por cima, mais cinzentas por baixo, com a borda macia.
// A opacidade baixa com o zoom até ficar só a silhueta (nunca desaparecem de todo); as que
// tapam os lugares ainda fechados ficam mais cheias.
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform float alpha = 1.0;
uniform float night = 0.0;

varying vec3 world_normal;

void vertex() {
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	float up = clamp(normalize(world_normal).y * 0.5 + 0.5, 0.0, 1.0);
	vec3 col = mix(vec3(0.72, 0.77, 0.86), vec3(1.0), up);
	// À noite ficam ao luar (azuladas), não escuras como fumo.
	col = mix(col, col * vec3(0.46, 0.52, 0.7), night);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	ALBEDO = col;
	ALPHA = alpha * (1.0 - 0.6 * rim);
}
