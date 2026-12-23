shader_type canvas_item;
// O poder a juntar-se, na arma ou na mão do robô do cartão da ultimate: um lume, uma estrela a rodar e um anel que se aperta.
render_mode unshaded, blend_add;

uniform vec4 tone : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float clock = 0.0;
uniform float solid = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float beat = 0.88 + 0.12 * sin(clock * 41.0) * sin(clock * 27.0 + 1.3);
	float lume = exp(-d * d * 34.0) * 0.95 + exp(-d * 6.5) * 0.40;
	float turn = clock * 0.9;
	vec2 r = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	vec2 q = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * r;
	float estrela = exp(-abs(r.x) * 42.0) * exp(-abs(r.y) * 4.2) + exp(-abs(r.y) * 42.0) * exp(-abs(r.x) * 4.2);
	estrela += 0.55 * (exp(-abs(q.x) * 60.0) * exp(-abs(q.y) * 7.0) + exp(-abs(q.y) * 60.0) * exp(-abs(q.x) * 7.0));
	float volta = fract(clock * 1.9);
	float anel = exp(-abs(d - mix(0.86, 0.10, volta)) * 34.0) * volta * (1.0 - volta) * 2.4;
	float sum = (lume + estrela * 0.9) * beat + anel;
	vec3 color = mix(tone.rgb, vec3(1.0), clamp(lume * 0.9 + estrela * 0.35, 0.0, 1.0));
	COLOR = vec4(color, clamp(sum, 0.0, 1.0) * smoothstep(1.0, 0.82, d) * solid);
}
