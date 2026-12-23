shader_type spatial;
// A água do porto ao fim da tarde (fps_duel.gd): duas ondulações de ruído, o céu que nelas se reflete e o caminho do sol.
render_mode unshaded, shadows_disabled, fog_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 fundo : source_color = vec3(0.10, 0.17, 0.30);
uniform vec3 ceu : source_color = vec3(0.80, 0.58, 0.58);
uniform vec3 ar : source_color = vec3(0.94, 0.72, 0.58);
uniform vec3 sol = vec3(-0.42, 0.52, 0.74);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 way = at - CAMERA_POSITION_WORLD;
	float d = length(way);
	vec3 v = way / d;
	vec2 a = texture(ruido, at.xz * 0.035 + vec2(TIME * 0.010, TIME * 0.006)).rg - 0.5;
	vec2 b = texture(ruido, at.xz * 0.130 - vec2(TIME * 0.018, -TIME * 0.012)).gb - 0.5;
	vec3 n = normalize(vec3((a + b * 0.7) * mix(0.55, 0.16, smoothstep(8.0, 90.0, d)), 1.0).xzy);
	vec3 r = reflect(v, n);
	float f = 0.04 + 0.96 * pow(1.0 - max(dot(-v, n), 0.0), 4.0);
	vec3 c = mix(fundo, mix(ceu, ar, clamp(1.0 - r.y * 2.2, 0.0, 1.0)), clamp(f * 1.15, 0.0, 1.0));
	c += vec3(1.0, 0.74, 0.44) * pow(max(dot(r, normalize(sol)), 0.0), 90.0) * 2.2;
	ALBEDO = mix(c, ar, smoothstep(60.0, 240.0, d) * 0.85);
}
