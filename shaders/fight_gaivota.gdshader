shader_type spatial;
// As gaivotas à volta dos mastros. Em INSTANCE_CUSTOM: raio, altura, compasso, velocidade. Nas cores: R = quanto da asa bate, G = ponta cinzenta.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float noite = 0.0;
uniform vec4 clima = vec4(1.0, 1.0, 1.0, 0.0);      // a cor de quem se transformou e quanto dela (fight_forms.gd)
varying vec3 cor;

void vertex() {
	vec4 d = INSTANCE_CUSTOM;
	float a = TIME * (0.10 + 0.10 * d.w) * (d.z > 0.5 ? 1.0 : -1.0) + d.z * 40.0;
	float plana = smoothstep(-0.2, 0.6, sin(TIME * 0.7 + d.x * 30.0));
	float bate = sin(TIME * (8.0 + 3.0 * d.y) + d.x * 20.0) * mix(1.0, 0.12, plana);
	vec3 v = VERTEX;
	v.y += COLOR.r * (bate * 0.42 + 0.12);
	v.x *= 1.0 - COLOR.r * abs(bate) * 0.12;
	float vira = d.z > 0.5 ? 1.0 : -1.0;
	float deita = 0.35 * vira;
	v.xy = vec2(v.x * cos(deita) - v.y * sin(deita), v.x * sin(deita) + v.y * cos(deita));
	float r = 15.0 + 26.0 * d.x;
	vec3 at = vec3(sin(a) * r, 7.5 + 11.0 * d.y + sin(TIME * 0.5 + d.z * 9.0) * 1.2, cos(a) * r);
	vec3 frente = vec3(cos(a), 0.0, -sin(a)) * vira;
	vec3 lado = vec3(frente.z, 0.0, -frente.x);
	VERTEX = at + lado * v.x + vec3(0.0, v.y, 0.0) + frente * v.z;
	cor = mix(vec3(0.99, 0.95, 0.90), vec3(0.45, 0.47, 0.55), COLOR.g) * (0.86 + 0.14 * COLOR.b) * (1.0 - 0.7 * noite);
	cor = mix(cor, mix(cor, vec3(dot(cor, vec3(0.3, 0.6, 0.1))), 0.30) * clima.rgb, clima.a);
}

void fragment() {
	ALBEDO = cor;
}
