shader_type spatial;
// Os jorros da fonte e dos canos: fitas de água a cair. UV.x de lado a lado, UV.y do bico até à água.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;

void fragment() {
	float n = texture(ruido, vec2(UV.x * 0.35 + UV2.x, UV.y * 0.5 - TIME * 1.35)).r;
	float m = texture(ruido, vec2(UV.x * 0.8 + UV2.x * 3.0, UV.y * 1.3 - TIME * 2.1)).g;
	float lado = smoothstep(0.0, 0.28, min(UV.x, 1.0 - UV.x));
	float corpo = smoothstep(0.34, 0.66, n * 0.6 + m * 0.4 + 0.16 * (1.0 - UV.y));
	ALBEDO = mix(vec3(0.66, 0.88, 0.92), vec3(1.0), smoothstep(0.45, 0.75, m));
	ALPHA = lado * mix(0.30, 0.85, corpo) * smoothstep(0.0, 0.05, UV.y) * (1.0 - 0.35 * UV.y);
}
