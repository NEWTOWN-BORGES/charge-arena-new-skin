shader_type spatial;
// O mar e o rio de Voltara no S23 e no PC: a cor pela profundidade (art/voltara/fundo.res, a altura
// do terreno em metros), espuma nas margens, ondas com o céu refletido e o brilho do sol.
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform float night = 0.0;
uniform sampler2D fundo : filter_linear, repeat_disable;
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float walls = 1.0;
// A neblina ao longe, como em voltara_baked.gdshaderinc.
uniform vec3 haze_color = vec3(0.71, 0.79, 0.86);
uniform float haze_near = 1400.0;
uniform float haze_far = 5200.0;
const float MAP_HALF = 600.0;
const vec3 SHORE = vec3(0.58, 0.91, 0.87);
const vec3 LAGOON = vec3(0.16, 0.71, 0.78);
const vec3 DEEP = vec3(0.075, 0.43, 0.68);
// As lagoas claras por cima das arenas do fundo do mar (x, z, raio): vê-se o que lá está.
uniform vec4 lagoons[6];
uniform int lagoon_count = 0;
// O sol, visto na água de quem olha para norte (espelhado para o lado do reflexo).
const vec3 GLITTER = vec3(-0.30, 0.70, -0.648);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float swell(vec2 p) {
	return texture(ruido, p * 0.0105 + vec2(TIME * 0.0060, TIME * 0.0035)).r * 0.62
		+ texture(ruido, p.yx * 0.0290 - vec2(TIME * 0.0090, -TIME * 0.0070)).r * 0.38;
}

void fragment() {
	vec3 face = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
	bool side = abs(face.y) < 0.5;
	if (side && walls < 0.5) {
		discard;
	}
	vec2 p = world_pos.xz;
	vec2 at = p / (MAP_HALF * 2.0) + 0.5;
	vec2 rim = min(at, 1.0 - at);
	float inside = smoothstep(0.0, 0.05, min(rim.x, rim.y));
	float depth = mix(26.0, max(world_pos.y - texture(fundo, clamp(at, 0.001, 0.999)).r, 0.0), inside);

	float clear = 0.0;
	for (int i = 0; i < 6; i++) {
		if (i >= lagoon_count) {
			break;
		}
		clear = max(clear, 1.0 - smoothstep(0.62, 1.25, length(p - lagoons[i].xy) / lagoons[i].z));
	}
	depth = mix(depth, min(depth, 3.4), clear);

	vec3 look = normalize(world_pos - CAMERA_POSITION_WORLD);
	float px = max(length(dFdx(world_pos)), length(dFdy(world_pos)));
	float close = 1.0 - smoothstep(0.7, 3.2, px);
	float h = swell(p);
	vec2 slope = vec2(swell(p + vec2(1.6, 0.0)) - h, swell(p + vec2(0.0, 1.6)) - h);
	vec3 n = normalize(vec3(-slope.x * 5.5, 1.0, -slope.y * 5.5));

	vec3 col = mix(SHORE, LAGOON, smoothstep(0.2, 3.0, depth));
	col = mix(col, DEEP, smoothstep(3.0, 17.0, depth));
	// Cada onda: a crista clara, a cava funda.
	col *= 1.0 + (h - 0.57) * mix(0.16, 0.62, close);
	// A luz a dançar no fundo, onde é baixo.
	float web = min(texture(ruido, p * 0.030 + vec2(TIME * 0.010, 0.0)).b, texture(ruido, p.yx * 0.034 - vec2(0.0, TIME * 0.012)).b);
	col += vec3(0.75, 0.95, 0.85) * pow(1.0 - web, 5.0) * 0.20 * close * (1.0 - smoothstep(1.0, 6.5, depth));
	// O céu refletido, mais nas ondas viradas para longe, e o sol a cintilar.
	float fresnel = 0.05 + 0.75 * pow(1.0 - clamp(dot(n, -look), 0.0, 1.0), 3.0);
	col = mix(col, mix(vec3(0.66, 0.84, 0.95), vec3(0.20, 0.30, 0.52), night), clamp(fresnel, 0.0, 0.6));
	vec3 r = reflect(look, n);
	float spark = pow(max(dot(r, GLITTER), 0.0), 60.0) * smoothstep(0.52, 0.72, texture(ruido, p * 0.047 + vec2(-TIME * 0.02, TIME * 0.015)).g);
	col += vec3(1.0, 0.97, 0.88) * spark * mix(0.35, 0.95, close);

	// Espuma: uma linha que respira na margem e outra mais solta atrás dela.
	float lace = texture(ruido, p * 0.062 + vec2(TIME * 0.008, -TIME * 0.006)).b;
	float breath = 0.5 + 0.5 * sin(TIME * 0.75 + h * 9.0 + (p.x + p.y) * 0.02);
	float surf = 1.0 - smoothstep(0.12, 0.50 + 0.40 * breath, depth);
	float trail = (1.0 - smoothstep(0.05, 0.40, abs(depth - 1.15 - 0.55 * breath))) * (1.0 - smoothstep(0.15, 0.55, lace));
	float foam = clamp(surf * mix(1.0, 0.55 + 0.45 * lace, close) + trail * 0.55, 0.0, 1.0) * inside;
	col = mix(col, vec3(0.97, 0.99, 0.98), foam * 0.85);

	col = mix(col, col * vec3(0.20, 0.28, 0.52), night * (1.0 - 0.35 * foam));
	float alpha = side ? 0.62 : clamp(mix(mix(0.42, 0.90, smoothstep(0.0, 11.0, depth)), 0.30, clear) + fresnel * 0.3 + spark + foam, 0.0, 0.97);
	float haze = smoothstep(haze_near, haze_far, length(world_pos - CAMERA_POSITION_WORLD));
	ALBEDO = mix(clamp(col, 0.0, 1.0), haze_color, haze);
	ALPHA = mix(alpha, 1.0, haze);
}
