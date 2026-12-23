shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled;
// O estalo da corrida (robot_smear.gd): o caminho que uma perna ou um braço varreu de uma pose para a outra, em arcos
// rasgados, da cor do membro. A malha é uma grelha fixa; o sítio de cada ponto sai daqui, entre a pose de onde o membro
// partiu (from_at) e aquela onde está (now_at): roda à volta da anca ou do ombro, em arco.
// VERTEX: x = de que lado do membro (-1 a 1), y = ao longo dele (0 = a anca, 1 = a ponta), z = ao longo do arco (0 = a cauda).
// UV: (ao longo do arco, atravessado); UV2.x = o membro; UV2.y = quanto a tira se espalha (nas do lado de fora do arco).
uniform vec3 from_at[16];
uniform vec3 now_at[16];
uniform vec4 limb[4];         // cauda (0 = o arco todo, 1 = já não há), quanto se vê, semente, meia largura
uniform float gain = 1.7;     // sem luzes, a cor do membro fica como ele se vê iluminado

varying vec3 coat;
varying vec4 cut;             // ao longo, atravessado, semente, quanto se vê

vec3 along(vec3 a, vec3 b, vec3 c, vec3 d, float u) {
	return u < 0.42 ? mix(a, b, u / 0.42) : (u < 0.84 ? mix(b, c, (u - 0.42) / 0.42) : mix(c, d, (u - 0.84) / 0.16));
}

void vertex() {
	int k = int(UV2.x + 0.5);
	vec4 how = limb[k];
	k *= 4;
	vec3 there = along(from_at[k], from_at[k + 1], from_at[k + 2], from_at[k + 3], VERTEX.y);
	vec3 here = along(now_at[k], now_at[k + 1], now_at[k + 2], now_at[k + 3], VERTEX.y);
	float f = mix(how.x, 1.0, VERTEX.z);
	vec3 centre = mix(from_at[k], now_at[k], f);
	vec3 a = there - from_at[k];
	vec3 b = here - now_at[k];
	float la = max(length(a), 0.0001);
	float lb = max(length(b), 0.0001);
	a /= la;
	b /= lb;
	float turn = acos(clamp(dot(a, b), -0.999, 0.9999));
	vec3 way = turn < 0.02 ? b : (a * sin((1.0 - f) * turn) + b * sin(f * turn)) / sin(turn);
	// O lado do membro: para fora do plano em que ele varre.
	vec3 plane = cross(now_at[k + 3] - now_at[k], from_at[k + 3] - from_at[k]);
	vec3 aside = length(plane) > 0.0001 ? normalize(plane) : vec3(1.0, 0.0, 0.0);
	VERTEX = centre + way * mix(la, lb, f) * (1.0 + 0.035 * UV2.y) + aside * VERTEX.x * how.w * mix(1.0, 0.72, VERTEX.y);
	coat = COLOR.rgb;
	cut = vec4(UV, how.z, how.y);
}

float rnd(float n) {
	return fract(sin(n * 91.3458) * 47453.5453);
}

// Bicos: uma linha quebrada, a subir e a descer à sorte.
float teeth(float y) {
	float i = floor(y);
	return mix(rnd(i), rnd(i + 1.0), y - i) - 0.5;
}

// Fiapos ao comprido do arco: à sorte de linha para linha, devagar ao longo dele, e a acabar em bico.
float wisps(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	float row = i.y * 57.0;
	float next = row + 57.0;
	return mix(mix(rnd(i.x + row), rnd(i.x + 1.0 + row), f.x), mix(rnd(i.x + next), rnd(i.x + 1.0 + next), f.x), f.y);
}

void fragment() {
	float x = cut.x + teeth(cut.y * 40.0 + cut.z * 19.0) * 0.20;
	float ink = wisps(vec2(cut.x * 2.3 + cut.z * 11.0, cut.y * 13.0 + cut.z * 7.0)) * 0.6
		+ wisps(vec2(cut.x * 3.8 + cut.z * 5.0, cut.y * 38.0)) * 0.4;
	// Cheio do lado do membro, a rarear para a cauda.
	float need = mix(1.0, mix(0.70, 0.36, smoothstep(0.0, 0.75, x)), cut.w);
	if (x < 0.05 || x > 0.96 || ink < need) {
		discard;
	}
	ALBEDO = coat * gain;
}
