shader_type spatial;
// Os bichos da ESTUFA VIVA (tools/blender/estufa_bichos.py), todos animados aqui: nenhum pede contas ao processador.
// COLOR = a cor; UV.x = quanto a parte bate (a ponta da asa, a cauda), UV.y = 0.5 + 0.5 * lado da asa.
// INSTANCE_CUSTOM = (acaso, raio, velocidade, tom). `modo`: 0 borboleta, 1 arara poisada, 2 carpa, 3 rã, 4 libélula, 5 arara a voar.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform int modo = 0;
varying vec3 cara;
varying vec3 cor;
varying float nevoa;

// A curva de filme: segura os brancos do vidro e da pedra e dá corpo aos meios-tons (igual em todos os sombreadores do mapa).
vec3 filme(vec3 c) {
	c *= 0.74;
	float l = max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 1e-4);
	float k = l * (1.0 + l / 3.4) / (1.0 + l * 0.85);
	k = 0.18 * pow(k / 0.18, 1.10);
	vec3 a = c * (k / l);
	vec3 b = c * (1.0 + c / 3.4) / (1.0 + c * 0.85);
	b = 0.18 * pow(max(b, vec3(1e-6)) / 0.18, vec3(1.10));
	return mix(a, b, 0.6);
}

vec3 vira(vec3 v, float a) {
	float s = sin(a), c = cos(a);
	return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z);
}

vec3 bate(vec3 v, float a) {
	// Roda a asa à volta do eixo do corpo (z = para a frente é -z).
	float s = sin(a), c = cos(a);
	return vec3(c * v.x, v.y + s * abs(v.x), v.z);
}

vec3 matiz(vec3 c, float t) {
	// Troca de cor: laranja, azul, rosa e amarelo a partir da mesma asa.
	if (t < 0.25) { return c; }
	if (t < 0.50) { return c.brg; }
	if (t < 0.75) { return vec3(c.r, c.b * 0.6 + c.g * 0.25, c.g * 0.75 + 0.1); }
	return vec3(c.r, c.g * 1.35 + 0.05, c.b * 0.5);
}

void vertex() {
	float acaso = INSTANCE_CUSTOM.x * 6.2831;
	float raio = INSTANCE_CUSTOM.y;
	float t = TIME * INSTANCE_CUSTOM.z + acaso * 7.0;
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float lado = UV.y * 2.0 - 1.0;
	cor = COLOR.rgb;
	if (modo == 0) {
		cor = matiz(cor, INSTANCE_CUSTOM.w);
		float poisa = smoothstep(0.55, 0.75, sin(t * 0.31 + acaso));
		float a = mix(0.25 + 1.0 * sin(t * 9.0), 1.05 + 0.25 * sin(t * 1.4), poisa);
		v = bate(v, a * step(0.01, UV.x));
		float k = t * 0.62;
		vec3 q = vec3(sin(k) + 0.45 * sin(k * 2.3 + 1.0), 0.55 * sin(k * 1.7) + 0.16 * sin(t * 4.5), cos(k * 0.86) + 0.45 * sin(k * 1.9)) * raio;
		vec3 d = vec3(cos(k) + 1.03 * cos(k * 2.3 + 1.0), 0.0, -0.86 * sin(k * 0.86) + 0.85 * cos(k * 1.9));
		float rumo = atan(-d.x, -d.z);
		v = vira(v, rumo) + q * vec3(1.0, 0.55, 1.0);
		n = vira(n, rumo);
	} else if (modo == 1) {
		cor = matiz(cor, INSTANCE_CUSTOM.w);
		float cabeca = smoothstep(0.24, 0.34, v.y);
		float olha = 0.7 * sign(sin(t * 0.7)) * smoothstep(0.2, 0.6, abs(sin(t * 0.7)));
		v = mix(v, vira(v, olha), cabeca);
		n = mix(n, vira(n, olha), cabeca);
		v.y += 0.012 * sin(t * 2.2) * cabeca;
		float abre = smoothstep(0.93, 1.0, sin(t * 0.23 + acaso));
		v = mix(v, bate(v + vec3(lado * 0.10, 0.10, 0.0) * UV.x, 0.6 * sin(t * 11.0)), abre * step(0.05, UV.x));
	} else if (modo == 2) {
		cor = mix(cor, INSTANCE_CUSTOM.w < 0.4 ? vec3(0.95, 0.95, 0.90) : INSTANCE_CUSTOM.w < 0.7 ? cor : vec3(0.98, 0.70, 0.22), step(0.5, fract(INSTANCE_CUSTOM.w * 7.0)) * 0.8);
		v.x += sin(t * 5.0 + v.z * 7.0) * 0.055 * (UV.x + 0.15);
		float k = t * 0.40;
		float r = raio * (1.0 + 0.16 * sin(k * 2.7));
		v = vira(v, -k + 3.14159) + vec3(cos(k) * r, 0.0, sin(k) * r);
	} else if (modo == 3) {
		v.y *= 1.0 + 0.05 * sin(t * 3.0) * step(0.05, v.y);
		float salto = pow(max(sin(t * 0.21 + acaso), 0.0), 60.0);
		v.y += salto * 0.32;
	} else if (modo == 4) {
		v = bate(v, 0.35 * sin(TIME * 60.0 + acaso) * step(0.01, UV.x));
		float k = floor(t * 0.45);
		float f = smoothstep(0.0, 0.35, fract(t * 0.45));
		vec3 p0 = vec3(sin(k * 12.9 + acaso), 0.3 * sin(k * 4.1), cos(k * 7.7 + acaso * 2.0)) * raio;
		vec3 p1 = vec3(sin((k + 1.0) * 12.9 + acaso), 0.3 * sin((k + 1.0) * 4.1), cos((k + 1.0) * 7.7 + acaso * 2.0)) * raio;
		vec3 d = p1 - p0;
		float rumo = atan(-d.x, -d.z);
		v = vira(v, rumo) + mix(p0, p1, f);
		n = vira(n, rumo);
	} else {
		cor = matiz(cor, INSTANCE_CUSTOM.w);
		float plana = smoothstep(0.1, 0.5, sin(t * 0.9));
		v = bate(v, mix(0.10 + 0.75 * sin(t * 8.5), 0.12, plana) * step(0.02, UV.x));
		float k = t * 0.34;
		vec3 q = vec3(cos(k) * raio, 1.3 * sin(k * 1.7 + acaso), sin(k) * raio * 0.72);
		float rumo = -k + 3.14159;
		v.y += v.x * 0.0;
		v = vira(v, rumo) + q;
		n = vira(n, rumo);
	}
	VERTEX = v;
	cara = normalize(mat3(MODEL_MATRIX) * n);
	vec3 at = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	nevoa = smoothstep(22.0, 105.0, length(at - CAMERA_POSITION_WORLD)) * 0.34;
}

void fragment() {
	vec3 n = normalize(cara) * (FRONT_FACING ? 1.0 : -1.0);
	float dia = 0.62 + 0.30 * n.y + 0.16 * dot(n, vec3(-0.36, 0.3, 0.5));
	vec3 light = mix(cor / 12.92, pow((cor + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), cor)) * clamp(dia, 0.66, 1.15) * 1.42;
	light = mix(vec3(dot(light, vec3(0.30, 0.59, 0.11))), light, 0.86);
	light = mix(light, vec3(0.74, 0.86, 0.79), nevoa);
	light = filme(light);
	ALBEDO = mix(light * 12.92, 1.055 * pow(max(light, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), light));
}
