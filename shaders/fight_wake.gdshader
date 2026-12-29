shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// Seis trajetórias de sete pontos. A largura está em metros, no plano da câmara.
uniform vec4 pontos[42];
uniform vec3 tinta : source_color = vec3(0.25, 0.78, 1.0);
varying float luz;
void vertex() {
	int k = int(VERTEX.x + 0.5);
	int j = int(VERTEX.y + 0.5);
	int base = k * 7;
	vec4 ponto = pontos[base + j];
	vec3 antes = pontos[base + max(j - 1, 0)].xyz;
	vec3 depois = pontos[base + min(j + 1, 6)].xyz;
	vec2 d = (mat3(VIEW_MATRIX) * (depois - antes)).xy;
	// Quando o membro inverte o sentido ou aponta à câmara, a fita fecha.
	vec2 lado = vec2(-d.y, d.x) * inversesqrt(dot(d, d) + 0.00018);
	vec3 centro = (VIEW_MATRIX * vec4(ponto.xyz, 1.0)).xyz;
	float ponta = 1.0 - smoothstep(0.12, 1.0, UV.x);
	float raio = (k < 4 ? 0.156 : 0.094) * (0.38 + 0.62 * ponto.w);
	centro.xy += lado * UV.y * ponta * raio;
	VERTEX = centro;
	luz = ponto.w * ponta;
}

void fragment() {
	float y = abs(UV.y);
	float nucleo = 1.0 - smoothstep(0.04, 0.36, y);
	float halo = 1.0 - smoothstep(0.24, 1.0, y);
	ALBEDO = mix(tinta, vec3(1.0), 0.64 * nucleo * luz);
	ALPHA = (0.64 * halo + 0.36 * nucleo) * luz * smoothstep(0.6, 1.6, -VERTEX.z);
}
