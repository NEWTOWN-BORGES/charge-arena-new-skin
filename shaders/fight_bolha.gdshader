shader_type spatial;
// A bolha onde o REI DOS MARES se fecha para se defender: quase só orla, com a película de sabão a correr, a janela de luz de um lado e
// ondas que partem do sítio onde lhe batem.
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform vec3 agua : source_color = vec3(0.12, 0.65, 0.91);
uniform vec3 orla : source_color = vec3(0.75, 0.98, 1.0);
uniform float abre = 1.0;                 // 0: fechada, 1: toda
uniform vec4 toque = vec4(0.0, 0.0, 1.0, 9.0);     // de que lado lhe bateram e há quantos segundos
uniform vec4 antes = vec4(0.0, 0.0, 1.0, 9.0);     // a pancada anterior, que ainda corre
varying vec3 lugar;

float onda(vec3 p, vec4 t) {
	float d = acos(clamp(dot(p, t.xyz), -1.0, 1.0));
	return sin(d * 13.0 - t.w * 24.0) * exp(-t.w * 4.6) * exp(-d * 1.3);
}

void vertex() {
	lugar = normalize(VERTEX);
	float t = TIME;
	float treme = sin(lugar.y * 4.0 + t * 2.9) * 0.014 + sin(lugar.x * 6.0 - t * 2.1) * 0.012 + sin(lugar.z * 5.0 + t * 2.5) * 0.012;
	VERTEX += NORMAL * (treme + (onda(lugar, toque) + onda(lugar, antes)) * 0.085);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float frente = clamp(abs(dot(n, normalize(VIEW))), 0.0, 1.0);
	float beira = pow(1.0 - frente, 2.7);
	vec3 pelicula = 0.5 + 0.5 * cos(6.2832 * (vec3(0.0, 0.33, 0.67) + (1.0 - frente) * 1.35 + lugar.y * 0.45 + TIME * 0.07 + sin(lugar.x * 3.0 + TIME * 0.6) * 0.10));
	// Duas janelas de luz, presas ao olhar: a grande em cima à esquerda, a pequena em baixo à direita.
	float luz = smoothstep(0.952, 0.985, dot(n, normalize(vec3(-0.52, 0.56, 0.64)))) + 0.6 * smoothstep(0.972, 0.994, dot(n, normalize(vec3(0.55, -0.52, 0.65))));
	float bate = abs(onda(lugar, toque)) + abs(onda(lugar, antes));
	float cheia = FRONT_FACING ? 1.0 : 0.45;
	ALBEDO = mix(mix(agua, pelicula, 0.42), orla, clamp(beira * 0.75 + bate * 0.6, 0.0, 1.0)) + vec3(luz);
	ALPHA = clamp((0.07 + 0.78 * beira + 0.50 * bate + luz * 0.85) * cheia, 0.0, 0.95) * abre;
}
