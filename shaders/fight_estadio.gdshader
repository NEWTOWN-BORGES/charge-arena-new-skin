shader_type spatial;
// O Estádio de Voltara (tools/blender/estadio_taca.py): a luz do Cycles já vem na imagem. Nas cores dos vértices: R = luz própria
// (1), pano da cor da equipa (0.3) ou néon da cor da equipa (0.5); G = quanto abana ao vento.
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
uniform sampler2D luz : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 equipa : source_color = vec3(0.2, 0.75, 0.95);
uniform vec3 sol = vec3(0.45, 0.78, 0.42);
uniform float ganho = 1.12;
uniform float noite = 0.0;        // as cenas das ultimates escurecem o estádio
uniform vec4 clima = vec4(1.0, 1.0, 1.0, 0.0);      // a cor de quem se transformou e quanto dela (fight_forms.gd)
uniform vec3 brilho_cor = vec3(1.0);
uniform float brilho = 0.0;       // o clarão de um golpe grande nas bancadas
varying vec3 at;
varying vec3 cara;

vec3 filme(vec3 c) {
	c *= 0.74;
	float l = max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 1e-4);
	float k = l * (1.0 + l / 3.4) / (1.0 + l * 0.85);
	k = 0.18 * pow(k / 0.18, 1.10);
	vec3 a = c * (k / l);
	vec3 b = c * (1.0 + c / 3.4) / (1.0 + c * 0.85);
	b = 0.18 * pow(max(b, vec3(1e-6)) / 0.18, vec3(1.10));
	c = mix(a, b, 0.6);
	return max(mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, 1.30), vec3(0.0));      // o AgX do ecrã lava as cores: vão com mais
}

vec3 decode(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cara = normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (COLOR.g > 0.001) {
		float f = TIME * 2.1 + at.x * 0.6 + at.z * 0.5;
		VERTEX += (inverse(MODEL_MATRIX) * vec4(vec3(sin(f), 0.25 * sin(f * 1.7 + at.y), cos(f * 0.8 + at.y * 1.3)) * COLOR.g * 0.16, 0.0)).xyz;
	}
}

void fragment() {
	vec3 light = decode(texture(luz, UV).rgb) * 2.0 * ganho;
	float own = COLOR.r;
	// A fatia repete-se à volta: um lado apanha mais sol do que o outro, para não se notar.
	light *= mix(vec3(0.94, 0.96, 1.02), vec3(1.12, 1.07, 0.98), clamp(dot(cara, sol) * 0.5 + 0.5, 0.0, 1.0));
	if (own > 0.2 && own < 0.4) {
		light *= equipa * 1.15;
	} else if (own >= 0.4 && own < 0.7) {
		light = equipa * 1.9;
	}
	float longe = smoothstep(18.0, 75.0, length(at - CAMERA_POSITION_WORLD));
	light = mix(light, vec3(0.80, 0.90, 1.0), longe * 0.20);
	float aceso = step(0.4, own);
	light *= mix(1.0 - 0.72 * noite, 1.0, aceso);
	light = mix(light, mix(light, vec3(dot(light, vec3(0.3, 0.6, 0.1))), 0.30) * clima.rgb, clima.a);
	light += brilho_cor * brilho * (0.10 + 0.9 * light) * 0.6;
	light = filme(light);
	ALBEDO = mix(light * 12.92, 1.055 * pow(max(light, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), light));
}
