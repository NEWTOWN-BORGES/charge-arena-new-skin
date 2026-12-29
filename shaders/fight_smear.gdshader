shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled;
// As duas faces e as quatro tiras da malha de robot_smear.gd. Cada junta segue
// a passagem real por três poses. A cauda afina sem puxar vértices da armadura.
uniform vec3 from_at[16];
uniform vec3 mid_at[16];
uniform vec3 now_at[16];
uniform vec4 limb[4]; // reservado, intensidade, fase fixa, meia largura

varying vec3 coat;
varying vec4 cut;

vec3 along(vec3 a, vec3 b, vec3 c, vec3 d, float u) {
	return u < 0.42 ? mix(a, b, u / 0.42) : (u < 0.84 ? mix(b, c, (u - 0.42) / 0.42) : mix(c, d, (u - 0.84) / 0.16));
}

void vertex() {
	int k = int(UV2.x + 0.5);
	vec4 how = limb[k];
	k *= 4;
	float u = VERTEX.y;
	float t = VERTEX.z;
	// A última tira sai além da ponta do pé ou da mão, como um crescente fino.
	float edge = step(3.4, UV.y);
	float taper = 4.0 * t * (1.0 - t);
	vec3 a = along(from_at[k], from_at[k+1], from_at[k+2], from_at[k+3], u);
	vec3 m = along(mid_at[k], mid_at[k+1], mid_at[k+2], mid_at[k+3], u);
	vec3 b = along(now_at[k], now_at[k+1], now_at[k+2], now_at[k+3], u);
	// Parabólica limitada. Evita o salto de um arco de quase meia volta.
	vec3 bend = m - mix(a, b, 0.5);
	bend *= min(1.0, 0.34 / max(length(bend), 0.001));
	vec3 curve = mix(a, b, t) + bend * taper;
	vec3 joint = mix(from_at[k], now_at[k], t);
	vec3 normal = cross(b - a, curve - joint);
	vec3 aside = normal * inversesqrt(dot(normal, normal) + 0.0001);
	float width = how.w * (0.32 + 0.64 * smoothstep(0.0, 0.77, t));
	vec3 fringe = mix(aside * width, (curve - joint) * (0.018 * taper), edge);
	VERTEX = curve + fringe * VERTEX.x + (curve - joint) * (0.024 * UV2.y + 0.075 * edge * taper);
	coat = COLOR.rgb;
	// A sola pousada apaga o último fio antes que atravesse o chão da arena.
	float height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	cut = vec4(UV.x, UV.y, how.z, how.y * smoothstep(0.0, 0.095, height));
}

// Recortes presos ao membro, sem ruído que mude com o relógio do ecrã.
float tooth(float y) {
	vec2 x = floor(y) + vec2(0.0, 1.0);
	vec2 edge = fract((x * 0.1031 + 0.19) * (x * 0.372 + 7.59));
	return mix(edge.x, edge.y, fract(y));
}

void fragment() {
	float y = cut.y + cut.z;
	float ink = 0.68 * tooth(y * 16.0) + 0.32 * tooth(y * 37.0);
	float edge = step(3.4, cut.y);
	float start = (1.0 - cut.w) * 0.46 + mix(0.54 * ink, 0.04, edge);
	float tip = smoothstep(start, start + 0.055, cut.x);
	float body = smoothstep(0.14, 0.78, cut.x);
	float streak = max(edge, smoothstep(0.65, 0.83, ink));
	ALBEDO = coat * (1.05 + 0.28 * streak) + vec3(0.035 + 0.11 * streak);
	ALPHA = tip * cut.w * (0.34 + 0.33 * body + 0.15 * streak) * smoothstep(0.4, 1.4, -VERTEX.z);
}
