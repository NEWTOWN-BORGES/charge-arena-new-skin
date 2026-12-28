shader_type spatial;
// O clarão de uma peça que troca de corpo no hangar (scripts/presentation/metamorfose.gd): luz por cima do material dela, mais forte nas beiras.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec3 cor = vec3(1.0, 0.6, 0.8);
uniform float forca = 0.0;

void fragment() {
	float beira = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.5);
	ALBEDO = mix(cor, vec3(1.0), 0.45 * forca) * forca * (0.42 + 0.95 * beira);
}
