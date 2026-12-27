shader_type spatial;
// Folhas, flores e pétalas das plantas do BROTO (scripts/fight/fight_flora.gd). A cor vem no vértice; em INSTANCE_CUSTOM:
// x = em que altura da planta nasce, y = fase, z = tom (as pétalas vão de um tom ao outro).
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float cresce = 1.0;
uniform float murcha = 0.0;
uniform vec3 petala_a = vec3(1.0, 0.97, 0.96);
uniform vec3 petala_b = vec3(1.0, 0.62, 0.78);
uniform vec3 sol = vec3(0.45, 0.78, 0.42);
varying vec3 cara;
varying vec3 at;
varying float tom;

void vertex() {
	float s = INSTANCE_CUSTOM.x;
	float k = clamp((cresce * 1.18 - s - 0.05) / 0.13, 0.0, 1.0);
	k *= 1.0 + 1.5 * (1.0 - k) * k;                 // rebenta, passa um bocadinho e assenta
	k *= clamp(((1.0 - murcha) * 1.18 - s) / 0.18, 0.0, 1.0);
	VERTEX *= k;
	float f = TIME * 3.2 + INSTANCE_CUSTOM.y * 6.28;
	VERTEX += vec3(sin(f), 0.4 * sin(f * 1.7), cos(f * 0.8)) * 0.07 * length(VERTEX) * VERTEX.y;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cara = normalize(mat3(MODEL_MATRIX) * NORMAL);
	tom = INSTANCE_CUSTOM.z;
}

void fragment() {
	// A cor do vértice: o verde é folha tal e qual; onde o azul manda é pétala (B = quanto, R = sombra ao pé do meio).
	vec3 c = COLOR.rgb;
	if (COLOR.a < 0.5) {
		c = mix(petala_a, petala_b, tom) * mix(0.72, 1.0, COLOR.r);
		c = mix(c, petala_b, (1.0 - COLOR.r) * 0.55);
	}
	vec3 n = normalize(cara) * (FRONT_FACING ? 1.0 : -1.0);
	float luz = dot(n, normalize(sol)) * 0.5 + 0.5;
	c *= mix(vec3(0.62, 0.66, 0.74), vec3(1.14, 1.10, 0.98), luz);
	c += c * vec3(0.30, 0.34, 0.10) * (1.0 - luz) * 0.6;      // a luz passa pela folha
	ALBEDO = c;
}
