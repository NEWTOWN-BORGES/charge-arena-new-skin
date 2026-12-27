shader_type spatial;
// O contorno vermelho dos rivais: cada peça do robô outra vez, alargada sempre o mesmo no ecrã, de perto e de longe. Alarga-se a
// partir da elipse que envolve a peça (pelas normais da malha abriam-se frestas nas arestas) e desenha-se um nada mais atrás, para
// se ver só à volta do robô e não entre as peças dele. Uma parede tapa-o como tapa o robô.
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform vec3 centro = vec3(0.0);        // o meio da peça e metade do seu tamanho
uniform vec3 meio = vec3(0.2);
uniform vec3 cor = vec3(1.1, 0.0, 0.17);
uniform float grosso = 0.0038;          // quanto alarga, em alturas de ecrã
uniform float recuo = 0.28;             // metros para trás

void vertex() {
	vec3 fora = (VERTEX - centro) / (meio * meio);
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 lado = (MODELVIEW_MATRIX * vec4(fora, 0.0)).xy;
	float longe = max(-at.z, 0.05);
	at.xy += lado / max(length(lado), 1e-4) * grosso * 2.0 * longe / abs(PROJECTION_MATRIX[1][1]);
	VERTEX = at * ((longe + recuo) / longe);
}

void fragment() {
	ALBEDO = cor;
}
