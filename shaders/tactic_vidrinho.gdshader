shader_type spatial;
// Os vidros das casas da ESTUFA VIVA (claraboias, o viveiro, a casa das borboletas): transparentes, com um verde de água, as bordas
// caiadas, o reflexo do céu quando se olham de lado e um risco de luz. UV = o vidro, COLOR.r = o acaso de cada um.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 at;
varying vec3 cara;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cara = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 way = normalize(at - CAMERA_POSITION_WORLD);
	float lado = 1.0 - abs(dot(way, normalize(cara)));
	vec2 e = min(UV, 1.0 - UV);
	float borda = 1.0 - smoothstep(0.0, 0.16, min(e.x, e.y));
	float n = texture(ruido, at.xz * 0.11 + at.y * 0.17 + COLOR.r).r;
	float risco = smoothstep(0.055, 0.0, abs(fract(UV.x * 0.8 + UV.y * 0.55 + COLOR.r + dot(way.xz, vec2(0.35, 0.22))) - 0.5) - 0.03);
	float a = 0.07 + 0.42 * pow(lado, 3.0) + borda * (0.10 + 0.22 * n) + risco * 0.10;
	ALBEDO = mix(vec3(0.66, 0.90, 0.84), vec3(0.95, 1.0, 0.98), clamp(borda * 0.6 + risco * 0.7 + lado * 0.4, 0.0, 1.0));
	ALPHA = clamp(a, 0.0, 0.62);
}
