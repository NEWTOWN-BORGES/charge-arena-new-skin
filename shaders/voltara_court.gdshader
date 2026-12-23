shader_type spatial;
// O chão das arenas em miniatura no mapa 3D, o mesmo desenho da arena a sério (court.gdshader):
// placas hexagonais, balizas nas cores das equipas, círculo central e o escudo do campeão. A cor
// do mundo vem em INSTANCE_CUSTOM (rgb) e a do brilho das juntas em COLOR; UV em metros do jogo.
render_mode unshaded, cull_disabled;
uniform float night = 0.0;
uniform vec3 haze_color = vec3(0.71, 0.79, 0.86);
uniform float haze_near = 1400.0;
uniform float haze_far = 5200.0;
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_pos;
varying flat vec3 floor_tone;
varying flat vec3 glow_tone;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	floor_tone = INSTANCE_CUSTOM.rgb;
	glow_tone = COLOR.rgb;
}

float hex_edge(vec2 p) {
	p = abs(p);
	return max(dot(p, vec2(0.5, 0.8660254)), p.x);
}

float line(float d, float w, float px) {
	return 1.0 - smoothstep(w, w + px, abs(d));
}

void fragment() {
	vec2 p = UV;
	float px = max(max(length(dFdx(p)), length(dFdy(p))), 0.0005);
	float close = 1.0 - smoothstep(0.12, 0.45, px);
	vec2 q = p / 0.94;
	const vec2 r = vec2(1.0, 1.7320508);
	vec2 a = mod(q, r) - r * 0.5;
	vec2 b = mod(q - r * 0.5, r) - r * 0.5;
	vec2 cell = dot(a, a) < dot(b, b) ? a : b;
	vec2 id = floor((q - cell) * 2.0 + 0.5);
	float edge = 0.5 - hex_edge(cell);
	float pick = fract(sin(dot(id, vec2(127.1, 311.7))) * 43758.5453);
	float joint = (1.0 - smoothstep(0.012, 0.012 + px * 1.3, edge)) * close;
	float bevel = (1.0 - smoothstep(0.02, 0.10, edge)) * (1.0 - joint) * close;

	vec3 look = normalize(world_pos - CAMERA_POSITION_WORLD);
	vec3 base = floor_tone * (0.94 + 0.12 * pick);
	// O céu refletido no chão polido.
	float sky = texture(ruido, p * 0.030 + look.xz * 0.35).r;
	base += mix(vec3(0.10, 0.14, 0.18), vec3(0.05, 0.05, 0.10), night) * smoothstep(0.42, 0.80, sky);
	base = mix(base, base * 1.35 + 0.03, bevel * 0.55);
	// Cada metade puxa para a sua equipa, mais em frente às balizas.
	vec3 team = p.y > 0.0 ? vec3(0.16, 0.86, 0.76) : vec3(1.0, 0.45, 0.32);
	float reach = smoothstep(2.5, 8.4, abs(p.y));
	base = mix(base, team, reach * reach * 0.42);
	base = mix(base, mix(base * 0.55, glow_tone, 0.55 + 0.35 * night), joint * 0.8);
	// As marcas: círculo central, linha do meio, área de cada baliza e a orla.
	float rad = length(p);
	float paint = line(rad - 2.12, 0.05, px) + line(rad - 2.40, 0.02, px) * 0.7;
	paint += line(p.y, 0.035, px) * step(2.4, abs(p.x));
	paint += line(length(vec2(p.x, abs(p.y) - 8.6)) - 2.9, 0.045, px);
	paint += step(0.80, fract(atan(p.y, p.x) * 24.0 / 6.28318)) * line(rad - 2.62, 0.07, px) * 0.8;
	base = mix(base, mix(vec3(0.96, 0.98, 1.0), glow_tone, 0.25 + 0.4 * night), clamp(paint, 0.0, 1.0) * 0.88);
	// O escudo do campeão.
	vec2 c = p / 0.95;
	float rim = max(abs(c.x) * 0.85 + max(-c.y, 0.0) * 0.55, abs(c.y) * 0.8);
	float crown = step(-0.25, c.y) * step(c.y, 0.18 + 0.34 * abs(c.x) / 0.60 + 0.40 * max(0.0, 1.0 - abs(c.x) / 0.20)) * step(abs(c.x), 0.60);
	float crest = max((1.0 - smoothstep(0.90, 0.96, rim)) * smoothstep(0.72, 0.78, rim), crown);
	base = mix(base, vec3(1.0, 0.70, 0.14), crest * 0.95);
	base *= mix(1.0, 0.78, night);
	base += glow_tone * (joint * 0.35 + paint * 0.12) * night;
	float haze = smoothstep(haze_near, haze_far, length(world_pos - CAMERA_POSITION_WORLD));
	vec3 shown = mix(clamp(base, 0.0, 1.0), haze_color, haze);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = shown;
#else
	ALBEDO = pow(shown, vec3(2.2));
#endif
}
