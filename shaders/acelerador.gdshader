shader_type spatial;
// As setas que correm de um acelerador para o campo (arena_view.gd, build_boosters). UV.x ao longo da parede; UV.y da parede (0)
// para o campo (1). INSTANCE_CUSTOM.x: 1 quando uma bola lhe acerta, a apagar-se.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 cor : source_color = vec4(1.0, 0.74, 0.18, 1.0);
varying float golpe;

void vertex() {
	golpe = INSTANCE_CUSTOM.x;
}

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float f = fract(UV.y * 2.6 + x * 0.85 - TIME * 0.85);
	float soft = fwidth(UV.y * 2.6 + x * 0.85);
	float band = smoothstep(0.0, 0.05 + soft, f) * (1.0 - smoothstep(0.36, 0.41 + soft, f));
	float fade = pow(1.0 - UV.y, 1.2) * smoothstep(1.0, 0.86, x);
	ALBEDO = mix(cor.rgb, vec3(1.0, 0.97, 0.86), golpe * 0.7);
	ALPHA = clamp(fade * (band * (0.72 + golpe) + 0.14 + golpe * 0.5), 0.0, 1.0);
}
