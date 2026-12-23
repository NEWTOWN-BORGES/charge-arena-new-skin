shader_type canvas_item;
// Um lutador do cartão VS: a luz da equipa na borda, um halo da mesma cor à volta, o clarão do embate e, no rival, o corte pela
// racha do ecrã (o que passa para a outra metade não se vê).
render_mode unshaded;

uniform vec4 tone : source_color = vec4(0.2, 0.78, 1.0, 1.0);
uniform vec2 light = vec2(-0.7, 0.7);         // de onde vem a luz da racha, na imagem
uniform float clock = 0.0;
uniform float flash = 0.0;
uniform vec2 middle = vec2(360.0, 760.0);
uniform vec2 down = vec2(0.24, 0.97);
uniform float cut = -1.0;                       // >= 0: corta a esta distância da racha
uniform float sink = 100000.0;                  // a altura do ecrã a partir da qual se desfaz
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// (Fora da imagem não há robô: sem isto, a borda dela repetia-se para fora.)
float inside(vec2 uv) {
	return step(0.0, uv.x) * step(0.0, uv.y) * step(uv.x, 1.0) * step(uv.y, 1.0);
}

void fragment() {
	vec4 robot = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	float near = 0.0;
	float wide = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7854;
		vec2 way = vec2(cos(a), sin(a)) * px;
		near += texture(TEXTURE, UV + way * 7.0).a * inside(UV + way * 7.0);
		wide += texture(TEXTURE, UV + way * 20.0).a * inside(UV + way * 20.0);
	}
	near /= 8.0;
	wide /= 8.0;
	vec2 beside = UV + light * px * 9.0;
	float open_side = 1.0 - texture(TEXTURE, beside).a * inside(beside);
	float beat = 0.86 + 0.14 * sin(clock * 38.0) * sin(clock * 23.0 + 1.7);
	vec3 color = robot.rgb;
	color = (color - 0.5) * 1.08 + 0.5;
	color += tone.rgb * open_side * 0.85 * beat;                 // o fio de luz do lado da racha
	color += tone.rgb * (1.0 - near) * 0.35;
	color = mix(color, mix(tone.rgb, vec3(1.0), flash * flash), flash * 0.85);
	float halo = clamp(near * 0.75 + wide * 0.38, 0.0, 1.0) * beat;
	vec3 aura = mix(tone.rgb, vec3(1.0), near * 0.45);
	float alpha = max(robot.a, halo * 0.85 * (1.0 - robot.a));
	COLOR = vec4(mix(aura, color, robot.a), alpha);
	float across = dot(at - middle, down);
	if (cut >= 0.0) {
		COLOR.a *= smoothstep(-cut + 1.5, -cut - 1.5, across);
	}
	COLOR.a *= smoothstep(sink, sink - 260.0, at.y);
}
