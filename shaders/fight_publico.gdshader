shader_type spatial;
// A torcida: cada robô tem o seu compasso, as suas cores e a sua vez na onda. Nas cores dos vértices: R = claro ou escuro, G = braço
// (levanta-se), B = corpo (0), cabeça (0.5) ou olhos (1). Em INSTANCE_CUSTOM: compasso, feitio, lugar na volta, cor.
render_mode unshaded, shadows_disabled, fog_disabled;
uniform float festa = 0.15;
uniform float onda = -1.0;        // por onde vai a onda (0 a 1, dá a volta ao estádio); -1 = não há
uniform float noite = 0.0;
uniform vec4 clima = vec4(1.0, 1.0, 1.0, 0.0);      // a cor de quem se transformou e quanto dela (fight_forms.gd)
uniform vec3 brilho_cor = vec3(1.0);
uniform float brilho = 0.0;
varying vec3 cor;

const vec3 CORES[8] = { vec3(0.05, 0.62, 0.54), vec3(1.0, 0.36, 0.07), vec3(0.93, 0.90, 0.82), vec3(0.95, 0.60, 0.10), vec3(0.10, 0.20, 0.48), vec3(0.86, 0.12, 0.16), vec3(0.16, 0.52, 0.92), vec3(0.52, 0.78, 0.24) };

void vertex() {
	vec4 d = INSTANCE_CUSTOM;
	float t = TIME * (5.5 + 3.5 * d.y) + d.x * 6.283;
	float salta = step(d.y, 0.22 + festa * 0.9);
	float volta = onda < 0.0 ? 1.0 : abs(fract(d.z - onda + 0.5) - 0.5);
	float ola = smoothstep(0.075, 0.0, volta);
	float braco = clamp(salta * smoothstep(0.25, 0.8, festa + 0.25 * sin(t * 0.37)) + ola, 0.0, 1.0);
	VERTEX.y += COLOR.g * braco * 0.86 * (0.9 + 0.1 * sin(t * 1.3));
	VERTEX.x *= 1.0 + COLOR.g * braco * 0.25;
	VERTEX.y += abs(sin(t)) * salta * (0.03 + 0.30 * festa) + ola * 0.35;
	VERTEX.x += VERTEX.y * sin(t * 0.5) * 0.06 * salta;
	vec3 corpo = CORES[int(d.w * 7.99)];
	vec3 cabeca = mix(vec3(0.90, 0.90, 0.88), corpo, step(0.62, fract(d.y * 7.31)));
	cor = COLOR.b < 0.25 ? corpo : (COLOR.b < 0.75 ? cabeca : vec3(0.05, 0.09, 0.14) + vec3(0.25, 1.05, 1.15) * step(0.35, fract(d.x * 5.7)));
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	float sol = clamp(dot(n, normalize(vec3(0.45, 0.78, 0.42))) * 0.5 + 0.5, 0.0, 1.0);
	cor *= COLOR.b < 0.75 ? COLOR.r * mix(0.62, 1.22, sol) : 1.0;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cor = mix(cor, vec3(0.62, 0.74, 0.88), smoothstep(18.0, 75.0, length(at - CAMERA_POSITION_WORLD)) * 0.20);
	cor *= 1.0 - 0.72 * noite * (COLOR.b < 0.75 ? 1.0 : 0.0);
	cor = mix(cor, mix(cor, vec3(dot(cor, vec3(0.3, 0.6, 0.1))), 0.30) * clima.rgb, clima.a);
	cor += brilho_cor * brilho * (0.05 + cor) * 0.6;
}

void fragment() {
	ALBEDO = mix(cor * 12.92, 1.055 * pow(max(cor * 0.80, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), cor));
}
