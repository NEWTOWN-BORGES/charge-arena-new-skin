shader_type spatial;
// As nuvens do mapa de Voltara, como no render do Blender: brancas por cima e cinza-azuladas por
// baixo, fofas (um ruído leve no brilho e na opacidade) e macias na borda (a opacidade cai até
// zero na silhueta, pelas normais lisas da casca única que vem do Blender). A opacidade baixa
// com o zoom até ficar só a silhueta (nunca desaparecem de todo); as que tapam os lugares ainda
// fechados ficam mais cheias.
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform float alpha = 1.0;
uniform float night = 0.0;
// Para onde está o sol do Blender (42° de altura, a sudoeste): o lado de lá fica mais claro.
const vec3 SUN = vec3(-0.372, 0.669, 0.644);

varying vec3 world_normal;
varying vec3 local_pos;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

void vertex() {
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	local_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(world_normal);
	float up = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	float sun = clamp(dot(n, normalize(SUN)) * 0.5 + 0.5, 0.0, 1.0);
	float puff = noise3(local_pos * 1.7) * 0.62 + noise3(local_pos * 4.1) * 0.38;
	// Ao sol, branco; à sombra e por baixo, cinza-azulado (como os cúmulos do render).
	vec3 col = mix(vec3(0.66, 0.71, 0.81), vec3(1.0, 0.995, 0.98), smoothstep(0.2, 0.92, 0.55 * sun + 0.45 * up));
	col *= 0.94 + 0.09 * puff;
	// À noite ficam ao luar (azuladas), não escuras como fumo.
	col = mix(col, col * vec3(0.46, 0.52, 0.7), night);
	float facing = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	// A borda desfia-se com o ruído (fofa, não recortada).
	float edge = smoothstep(0.03 + 0.32 * (1.0 - puff), 0.72, facing);
	ALBEDO = col;
	ALPHA = clamp(alpha * edge * (0.8 + 0.3 * puff), 0.0, 1.0);
}
