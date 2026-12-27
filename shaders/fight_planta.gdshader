shader_type spatial;
// As plantas do BROTO (scripts/fight/fight_flora.gd): raízes, troncos e videiras. A grossura de cada anel vem em UV2.x e o sítio ao
// longo da planta em UV.y: onde `cresce` ainda não chegou não há planta, e `murcha` recolhe-a da ponta para o chão.
// Cor do vértice: R = casca (0 = corte da madeira), G = quanto musgo apanha por cima, B = terra e pedras partidas do chão.
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
uniform float cresce = 1.0;
uniform float murcha = 0.0;
uniform vec3 casca = vec3(0.62, 0.44, 0.27);
uniform vec3 veio = vec3(0.33, 0.21, 0.13);
uniform vec3 musgo = vec3(0.52, 0.74, 0.27);
uniform vec3 seiva = vec3(0.80, 1.0, 0.42);
uniform vec3 terra = vec3(0.47, 0.36, 0.27);
uniform vec3 sol = vec3(0.45, 0.78, 0.42);
uniform float vento = 0.02;
varying vec3 cara;
varying vec3 at;
varying float frente;

void vertex() {
	float s = UV.y;
	frente = cresce * 1.18 - s;
	float gordo = clamp(frente / 0.18, 0.0, 1.0) * clamp(((1.0 - murcha) * 1.18 - s) / 0.18, 0.0, 1.0);
	VERTEX -= NORMAL * UV2.x * (1.0 - sqrt(gordo));
	VERTEX.x += sin(TIME * 3.1 + s * 4.0 + MODEL_MATRIX[3].x) * vento * s;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cara = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(cara);
	if (COLOR.b > 0.5) {
		n = normalize(cross(dFdy(at), dFdx(at)));      // as pedras têm faces
	}
	// Fibras ao comprido, um pouco torcidas, e nós de vez em quando.
	float torto = sin(UV.y * 23.0 + UV2.y * 5.0) * 0.9 + sin(UV.y * 9.0 + UV2.y) * 1.3;
	float fibra = sin(UV.x * 31.4 + torto) * 0.5 + 0.5;
	fibra = fibra * 0.62 + (sin(UV.x * 81.6 + UV.y * 37.0 + UV2.y * 3.0) * 0.5 + 0.5) * 0.38;
	vec3 c = mix(veio, casca, smoothstep(0.12, 0.72, fibra));
	c = mix(c, casca * 1.22, smoothstep(0.80, 0.98, fibra) * 0.5);
	c = mix(c, musgo * (0.72 + 0.40 * fibra), smoothstep(0.25, 0.85, n.y) * COLOR.g);
	vec3 aneis = mix(vec3(0.90, 0.72, 0.46), vec3(0.72, 0.52, 0.30), smoothstep(0.35, 0.65, sin(UV2.x * 170.0) * 0.5 + 0.5));
	c = mix(aneis, c, COLOR.r);
	c = mix(c, terra * (0.86 + 0.28 * fract(sin(dot(floor(at.xz * 9.0), vec2(12.9, 78.2))) * 43758.5)), COLOR.b);
	float luz = dot(n, normalize(sol)) * 0.5 + 0.5;
	c *= mix(vec3(0.44, 0.47, 0.60), vec3(1.18, 1.10, 0.96), luz * luz * 0.55 + luz * 0.45);
	c *= mix(0.62, 1.0, smoothstep(0.0, 0.10, UV.y));
	float rente = 1.0 - clamp(dot(n, normalize(CAMERA_POSITION_WORLD - at)), 0.0, 1.0);
	c += vec3(0.20, 0.24, 0.12) * pow(rente, 3.0);
	// A seiva brilha na ponta que está a crescer.
	c += seiva * exp(-abs(frente - 0.08) * 20.0) * 0.85 * step(cresce, 0.985) * COLOR.r;
	ALBEDO = c;
}
