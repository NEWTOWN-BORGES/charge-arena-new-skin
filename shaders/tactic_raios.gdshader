shader_type spatial;
// Os raios de sol que descem da cobertura da ESTUFA VIVA: fitas de luz muito leves. UV.x de lado a lado, UV.y de cima a baixo.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying float longe;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(at - CAMERA_POSITION_WORLD);
	longe = smoothstep(2.5, 9.0, d) * (1.0 - smoothstep(55.0, 95.0, d));
}

void fragment() {
	float lado = smoothstep(0.0, 0.42, min(UV.x, 1.0 - UV.x));
	float n = texture(ruido, vec2(UV.x * 0.6 + UV2.x, TIME * 0.006 + UV2.x * 3.0)).r;
	float fios = 0.55 + 0.9 * smoothstep(0.35, 0.75, n);
	float a = lado * fios * smoothstep(0.0, 0.18, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y)) * longe;
	ALBEDO = vec3(1.0, 0.93, 0.74) * a * 0.070;
}
