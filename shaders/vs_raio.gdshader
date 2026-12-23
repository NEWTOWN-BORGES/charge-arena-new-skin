shader_type canvas_item;
// O relâmpago da racha do cartão VS: uma faixa ao longo da linha (x = ao longo, y = de través, em píxeis), com um raio grosso e três
// finos que mudam de caminho a cada instante. Nasce no meio e corre para os lados.
render_mode unshaded, blend_add;

uniform vec2 box = vec2(1100.0, 420.0);
uniform vec4 above : source_color = vec4(1.0, 0.36, 0.4, 1.0);
uniform vec4 below : source_color = vec4(0.2, 0.78, 1.0, 1.0);
uniform float clock = 0.0;
uniform float hit = -1.0;
uniform float power = 1.0;

float hash(float n) { return fract(sin(n) * 43758.5453); }
float noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f);
}
float path(float x, float seed) {
	return (noise(x * 0.011 + seed) - 0.5) + (noise(x * 0.034 + seed * 3.1) - 0.5) * 0.45 + (noise(x * 0.11 + seed * 7.7) - 0.5) * 0.18;
}

void fragment() {
	vec2 at = (UV - 0.5) * box;
	float t = floor(clock * 22.0);
	float glow = 0.0;
	float core = 0.0;
	for (int i = 0; i < 4; i++) {
		float k = float(i);
		float seed = hash(t * 1.37 + k * 9.1) * 90.0 + k * 31.0;
		float sway = i == 0 ? 78.0 : 150.0 + k * 32.0;
		float width = i == 0 ? 8.5 : 2.9;
		float pinch = 1.0 - pow(clamp(abs(at.x) / (box.x * 0.5), 0.0, 1.0), 4.0);
		float d = abs(at.y - path(at.x, seed) * sway * (i == 0 ? 1.0 : pinch));
		float alive = i == 0 ? 1.0 : step(0.35, hash(t * 2.3 + k));
		core += smoothstep(width, width * 0.35, d) * alive;
		glow += width * 2.4 / (d + width * 1.5) * alive * (i == 0 ? 0.78 : 0.36);
	}
	float reach = hit * 5200.0;
	float born = smoothstep(reach, reach - 220.0, abs(at.x));
	float ends = smoothstep(box.y * 0.5, box.y * 0.22, abs(at.y));
	vec3 tone = mix(above.rgb, below.rgb, smoothstep(-26.0, 26.0, at.y));
	vec3 color = tone * glow + vec3(core);
	COLOR = vec4(color, 1.0) * born * ends * power;
	COLOR.a = clamp(max(COLOR.r, max(COLOR.g, COLOR.b)), 0.0, 1.0);
}
