shader_type spatial;
// O mar à volta das arenas da costa na versão para PC (pc_look.gd, world_around): vagas, o céu refletido, o caminho do sol, a água
// a clarear e a fazer espuma onde encontra a terra, e a névoa do horizonte.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D fundura : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 fundo : source_color = vec3(0.03, 0.30, 0.42);
uniform vec3 raso : source_color = vec3(0.20, 0.72, 0.72);
uniform vec3 alto : source_color = vec3(0.2, 0.5, 0.85);
uniform vec3 ar : source_color = vec3(0.85, 0.92, 0.95);
uniform vec3 sol = vec3(0.35, 0.42, -0.84);
uniform vec3 sol_cor : source_color = vec3(1.0, 0.93, 0.80);
uniform float brilho = 1.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 way = at - CAMERA_POSITION_WORLD;
	float far = length(way);
	vec3 v = way / far;
	vec2 p = at.xz;
	vec2 a = texture(ruido, p * 0.021 + vec2(TIME * 0.009, TIME * 0.005)).rg - 0.5;
	vec2 b = texture(ruido, p * 0.067 - vec2(TIME * 0.015, -TIME * 0.010)).gb - 0.5;
	vec2 e = texture(ruido, p * 0.270 + vec2(-TIME * 0.026, TIME * 0.021)).br - 0.5;
	float calm = 1.0 / (1.0 + far * 0.035);
	vec2 slope = a * 0.55 + b * 0.55 + e * 0.42 * calm;
	slope *= mix(0.16, 0.42, calm);
	vec3 n = normalize(vec3(slope.x, 1.0, slope.y));
	float mirror = 0.03 + 0.97 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 5.0);
	vec3 up = reflect(v, n);
	vec3 sky = mix(ar, alto, smoothstep(0.02, 0.60, abs(up.y)));
	// Quanta água há por baixo de quem olha.
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(fundura, SCREEN_UV).r, 1.0);
	float deep = max(VERTEX.z - q.z / q.w, 0.0) * clamp(-v.y, 0.04, 1.0);
	float swell = a.x + b.x * 0.7;
	vec3 water = mix(fundo, raso, clamp(exp(-deep * 0.85) * 0.9 + swell * 0.55 + 0.08, 0.0, 1.0));
	vec3 c = mix(water, sky, clamp(mirror, 0.0, 0.85));
	vec3 half_way = normalize(normalize(sol) - v);
	float glint = max(dot(n, half_way), 0.0);
	c += sol_cor * (pow(glint, 700.0) * 7.0 + pow(glint, 70.0) * 0.30) * brilho;
	float lap = sin(TIME * 0.8 + a.x * 12.0) * 0.10;
	float foam = smoothstep(0.42 + lap, 0.04, deep + e.x * 0.45);
	foam = max(foam, smoothstep(0.30, 0.44, swell + e.y * 0.30) * calm * 0.55);
	c = mix(c, vec3(0.93, 0.97, 0.98), clamp(foam, 0.0, 1.0) * 0.8);
	ALBEDO = mix(c, ar, smoothstep(50.0, 430.0, far));
	ALPHA = clamp(deep * 14.0 + 0.15, 0.0, 1.0);
}
