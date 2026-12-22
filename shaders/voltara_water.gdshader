shader_type spatial;
// O mar e o rio de Voltara: água transparente por cima do fundo cozido (vêem-se as arenas do
// fundo do mar), com reflexos que se mexem devagar. À noite fica escura e azulada.
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform float night = 0.0;
uniform vec3 shallow : source_color = vec3(0.22, 0.76, 0.84);
uniform vec3 deep : source_color = vec3(0.03, 0.34, 0.58);
uniform float clarity = 0.5;
// As paredes do corte da maquete (o lado do bloco de água): 0 com o mundo à volta da ilha,
// onde o mar continua para lá do mapa.
uniform float walls = 1.0;
// A neblina ao longe, como em voltara_baked.gdshader.
uniform vec3 haze_color = vec3(0.71, 0.79, 0.86);
uniform float haze_near = 1400.0;
uniform float haze_far = 5200.0;

varying vec3 world_pos;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 face = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
	bool side = abs(face.y) < 0.5;
	if (side && walls < 0.5) {
		discard;
	}
	float n = noise2(world_pos.xz * 0.045 + vec2(TIME * 0.05, TIME * 0.03));
	float sparkle = smoothstep(0.80, 0.93, noise2(world_pos.xz * 0.19 - vec2(TIME * 0.09, TIME * 0.05)));
	vec3 col = mix(shallow, deep, 0.4 + 0.3 * n);
	col += vec3(0.85, 0.95, 1.0) * sparkle * 0.35;
	col = mix(col, col * vec3(0.22, 0.30, 0.52), night);
	// As paredes do corte da maquete mostram a água mais cheia; o tampo deixa ver o fundo.
	float alpha = side ? 0.62 : clamp(clarity + 0.12 * n + sparkle * 0.2, 0.0, 0.9);
	float haze = smoothstep(haze_near, haze_far, length(world_pos - CAMERA_POSITION_WORLD));
	ALBEDO = mix(col, haze_color, haze);
	ALPHA = mix(alpha, 1.0, haze);
}
