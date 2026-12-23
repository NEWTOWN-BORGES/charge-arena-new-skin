shader_type canvas_item;
// O fundo do cartão VS: o ecrã em duas metades, separadas por uma linha inclinada. Em cima, a arena na cor do rival; em baixo, a
// energia da tua cor. Raios a sair do meio, uma trama de pontos junto à racha, o clarão e a onda do embate. `gap` afasta as metades
// (píxeis de cada lado); entre elas não se desenha nada.
render_mode unshaded;

uniform sampler2D arena : source_color, filter_linear, repeat_disable;
uniform vec2 arena_size = vec2(1080.0, 1920.0);
uniform vec2 box = vec2(720.0, 1560.0);
uniform vec2 middle = vec2(360.0, 760.0);
uniform vec2 along = vec2(0.97, -0.24);
uniform vec4 above : source_color = vec4(1.0, 0.36, 0.4, 1.0);
uniform vec4 below : source_color = vec4(0.2, 0.78, 1.0, 1.0);
uniform float gap = 0.0;
uniform float clock = 0.0;
uniform float hit = -1.0;

float hash(float n) { return fract(sin(n) * 43758.5453); }
float noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	vec2 down = vec2(-along.y, along.x);
	vec2 at = UV * box - middle;
	float side = sign(dot(at, down));
	at -= down * side * gap;                    // de volta ao sítio de onde esta metade saiu
	float d = dot(at, down);
	if (d * side < 0.0) {
		discard;
	}
	float far = abs(d);
	vec4 tone = side < 0.0 ? above : below;
	vec3 color;
	if (side < 0.0) {
		// A arena, a encher a metade de cima, a aproximar-se devagar.
		vec2 room = vec2(box.x, box.y * 0.62);
		float fit = max(room.x / arena_size.x, room.y / arena_size.y) * (1.04 + clock * 0.02);
		vec2 uv = (at - vec2(0.0, -room.y * 0.5)) / (arena_size * fit) + vec2(0.5, 0.33);
		vec3 picture = texture(arena, clamp(uv, vec2(0.002), vec2(0.998))).rgb;
		float grey = dot(picture, vec3(0.3, 0.6, 0.1));
		picture = mix(vec3(grey), picture, 1.12);
		color = picture * mix(0.92, 0.42, smoothstep(0.0, -room.y, -far * 1.0) * 0.0 + smoothstep(420.0, 0.0, far));
		color = mix(color, tone.rgb * (0.30 + grey * 0.55), smoothstep(520.0, 20.0, far) * 0.62);
	} else {
		color = mix(vec3(0.020, 0.028, 0.050), tone.rgb * 0.40, smoothstep(760.0, 0.0, far));
	}
	// Os raios que saem do meio, a correr para fora.
	float r = length(at);
	float a = atan(at.y, at.x);
	float ray = noise(a * 26.0 + side * 7.0) * noise(a * 61.0 - clock * 2.0);
	float run = noise(r * 0.012 - clock * 9.0 + a * 9.0);
	color += tone.rgb * pow(ray, 2.2) * (0.35 + run) * smoothstep(70.0, 460.0, r) * (side < 0.0 ? 0.42 : 0.85);
	// A trama de pontos, mais cheia ao pé da racha.
	vec2 q = vec2(dot(at, along), d);
	q = vec2(q.x - q.y, q.x + q.y) * 0.7071 / 17.0;
	float dot_r = 0.44 * smoothstep(430.0, 30.0, far);
	float dots = smoothstep(dot_r + 0.06, dot_r - 0.02, length(fract(q) - 0.5)) * step(0.02, dot_r);
	color += tone.rgb * dots * 0.17;
	// Em cima e em baixo escurece, para o que lá está escrito se ler.
	float y = UV.y;
	color *= mix(0.30, 1.0, smoothstep(0.0, 0.17, y)) * mix(0.16, 1.0, smoothstep(1.0, 0.80, y));
	// A racha ilumina as duas bordas, mais ainda quando elas se afastam.
	color += mix(tone.rgb, vec3(1.0), 0.5) * exp(-far / (18.0 + gap * 0.05)) * (hit >= 0.0 ? 0.9 : 0.55);
	if (hit >= 0.0) {
		float wave = abs(r - hit * 2300.0);
		color += (tone.rgb * 0.8 + 0.4) * smoothstep(70.0, 0.0, wave) * exp(-hit * 4.5);
		// O clarão: branco no instante do embate, logo a seguir já na cor de cada um.
		color = mix(color, mix(tone.rgb, vec3(1.0), exp(-hit * 26.0)), exp(-hit * 13.0) * 0.94);
	}
	COLOR = vec4(color, 1.0);
}
