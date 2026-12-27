shader_type spatial;
// O mapa da ESTUFA (scripts/fps/tactic_map.gd): cor nos vértices e, no alfa, o que é cada face (liso 1.0, lajeado 0.9, sebe 0.8,
// tijolo 0.7, tábuas 0.6, água 0.5, vidro caiado 0.4, terra 0.3, luz 0.2). Sol pintado e sombra junto ao chão; sem luzes nem
// sombras do motor, para os telemóveis.
render_mode unshaded, cull_back;

uniform sampler2D grain : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec3 sun = vec3(-0.42, 0.52, 0.74);
varying vec3 wp;
varying vec3 wn;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	int kind = int(floor(COLOR.a * 10.0 + 0.5));
	vec3 n = abs(wn);
	vec2 uv = n.y > 0.5 ? wp.xz : (n.x > 0.5 ? wp.zy : wp.xy);
	float g = texture(grain, uv * 0.09).r * 0.6 + texture(grain, uv * 0.47).r * 0.4;
	float lit = 0.72 + 0.38 * max(dot(wn, normalize(sun)), 0.0) + 0.12 * max(wn.y, 0.0);
	float ao = n.y > 0.5 ? 1.0 : mix(0.70, 1.0, smoothstep(0.0, 1.2, wp.y));
	vec3 c = COLOR.rgb * (0.86 + 0.28 * g);
	if (kind == 9) {
		// Lajes irregulares com musgo nas juntas.
		vec2 t = wp.xz / vec2(1.25, 0.9);
		float row = floor(t.y);
		t.x += 0.5 * mod(row, 2.0);
		vec2 f = fract(t) - 0.5;
		float d = min((0.5 - abs(f.x)) * 1.25, (0.5 - abs(f.y)) * 0.9) + (g - 0.5) * 0.05;
		c *= 0.93 + 0.14 * hash(vec2(floor(t.x), row));
		c = mix(c, vec3(0.20, 0.30, 0.10), (1.0 - smoothstep(0.012, 0.04, d)) * 0.55);
	} else if (kind == 8) {
		// A folhagem da sebe.
		float a = texture(grain, uv * 1.3).r;
		float b = texture(grain, uv * 3.1 + 0.37).g;
		c = COLOR.rgb * (0.45 + 0.95 * a) * (0.8 + 0.4 * b);
	} else if (kind == 7) {
		vec2 t = uv / vec2(0.52, 0.24);
		float row = floor(t.y);
		t.x += 0.5 * mod(row, 2.0);
		vec2 f = abs(fract(t) - 0.5);
		c *= 0.88 + 0.24 * hash(vec2(floor(t.x), row));
		c = mix(c, vec3(0.55, 0.50, 0.42), max(step(0.46, f.x), step(0.41, f.y)) * 0.55);
	} else if (kind == 6) {
		float run = n.y > 0.5 ? wp.x : wp.y;
		float along = n.y > 0.5 ? wp.z : (n.x > 0.5 ? wp.z : wp.x);
		float plank = floor(run / 0.26);
		c *= 0.88 + 0.22 * hash(vec2(plank, floor(along / 1.7 + plank * 0.37)));
		c *= 1.0 - 0.35 * step(0.93, fract(run / 0.26));
		c *= 0.94 + 0.12 * texture(grain, vec2(along * 0.15, run * 2.4)).g;
	} else if (kind == 5) {
		float w = sin(wp.x * 5.1 + TIME * 1.6 + sin(wp.z * 3.0)) * sin(wp.z * 4.3 - TIME * 1.2);
		float shine = texture(grain, wp.xz * 0.55 + vec2(TIME * 0.025, -TIME * 0.018)).r;
		c = COLOR.rgb * (0.85 + 0.3 * shine) + vec3(0.18, 0.28, 0.30) * smoothstep(0.55, 0.95, w);
		ao = 1.0;
	} else if (kind == 4) {
		// Vidro caiado: claro, com os reflexos em diagonal.
		float streak = smoothstep(0.62, 0.98, fract((uv.x + uv.y * 0.6) * 0.33));
		c = COLOR.rgb * (0.94 + 0.12 * g) + vec3(0.10, 0.12, 0.12) * streak;
		ao = mix(1.0, ao, 0.4);
	} else if (kind == 3) {
		c = COLOR.rgb * (0.84 + 0.32 * texture(grain, uv * 1.1).b);
	}
	if (kind == 2) {
		ALBEDO = COLOR.rgb * 1.2;
	} else {
		ALBEDO = c * lit * ao;
	}
}
