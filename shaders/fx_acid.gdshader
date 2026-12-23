shader_type spatial;
// O ácido num tijolo (abilidade ÁCIDO): uma calda verde que cobre o topo e escorre pelos lados, com bolhas a rebentar. O tijolo
// continua a ver-se por entre os pingos.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.62, 0.92, 0.10, 1.0);
varying vec3 world;
varying vec3 up;

float bump(float x, float seed) {
	return 0.5 + 0.25 * sin(x * 9.0 + seed) + 0.25 * sin(x * 17.0 - seed * 1.7);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
}

void fragment() {
	// UV de uma BoxMesh: cada face ocupa um sexto do quadrado (3 por 2). Nos lados, face.y cresce para baixo.
	vec2 face = fract(UV * vec2(3.0, 2.0));
	float seed = floor(world.x * 1.9) * 2.3 + floor(world.z * 2.7) * 4.1;
	float cover = 1.0;
	float edge = 0.0;
	if (up.y > 0.5) {
		vec2 rim = min(face, 1.0 - face);
		edge = smoothstep(0.14, 0.0, min(rim.x, rim.y));
	} else {
		float reach = 0.16 + 0.62 * pow(bump(face.x + up.x * 0.7 + up.z * 0.3, seed), 2.0) + 0.05 * sin(TIME * 1.4 + face.x * 8.0 + seed);
		cover = smoothstep(reach + 0.03, reach - 0.03, face.y);
		edge = cover * smoothstep(reach - 0.24, reach, face.y);
	}
	// As bolhas: cada casa tem a sua, que incha e rebenta ao seu ritmo.
	vec2 grid = (up.y > 0.5 ? world.xz : vec2(world.x + world.z, world.y)) * 8.0;
	vec2 cell = floor(grid);
	float own = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float swell = fract(TIME * (0.45 + own * 0.6) + own * 7.0);
	float far = length(fract(grid) - 0.5);
	float bubble = smoothstep(0.05, 0.0, abs(far - swell * 0.42)) * (1.0 - swell) * step(0.35, own);
	float gloss = pow(0.5 + 0.5 * sin(world.x * 3.1 + world.z * 2.3 - TIME * 2.2), 8.0);
	vec3 color = tint.rgb * (0.74 + edge * 0.55 + gloss * 0.25) + vec3(0.95, 1.0, 0.70) * (bubble * 0.85 + edge * 0.18);
	ALPHA = cover * clamp(0.66 + edge * 0.30 + bubble * 0.4, 0.0, 1.0);
	ALBEDO = color * ALPHA;
}
