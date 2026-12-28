shader_type spatial;
// O chão polido do ringue da LUTA: o desenho (tools/fight/chao_taca.py), a linha de luz do limite, o céu e as bancadas a refletirem-se
// de lado e, nos telemóveis de topo e no PC, os próprios lutadores (a imagem de uma câmara virada ao contrário).
render_mode unshaded, shadows_disabled, fog_disabled;
uniform sampler2D desenho : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D aceso : filter_linear_mipmap, repeat_disable;
uniform sampler2D grao : filter_linear_mipmap, repeat_enable;
uniform sampler2D espelho : source_color, filter_linear, repeat_disable;
uniform float espelha = 0.0;
uniform float lado = 37.6;
uniform float polido = 1.0;                      // quanto reflete o que está à volta
// As cores do que se vê à volta, de baixo para cima: o muro, as bancadas (duas cores às fatias), as velas e o céu.
uniform vec3 volta_muro = vec3(0.16, 0.22, 0.36);
uniform vec3 volta_um = vec3(0.95, 0.42, 0.12);
uniform vec3 volta_dois = vec3(0.10, 0.62, 0.56);
uniform vec3 volta_alto = vec3(0.95, 0.93, 0.88);
uniform vec3 volta_ceu = vec3(0.45, 0.72, 1.0);
uniform vec3 linha : source_color = vec3(0.42, 0.93, 1.0);
uniform float noite = 0.0;
uniform vec4 clima = vec4(1.0, 1.0, 1.0, 0.0);      // a cor de quem se transformou e quanto dela (fight_forms.gd)
uniform vec3 brilho_cor = vec3(1.0);
uniform float brilho = 0.0;
varying vec3 at;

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

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = at.xz / lado + 0.5;
	vec3 c = texture(desenho, uv).rgb;
	float g = texture(grao, at.xz * 0.55).r * 0.55 + texture(grao, at.xz * 2.3).g * 0.45;
	c *= mix(0.95, 1.05, g) * vec3(1.34, 1.27, 1.16);
	vec3 para = at - CAMERA_POSITION_WORLD;
	float longe = length(para);
	vec3 olha = para / longe;
	float raso = pow(1.0 - clamp(-olha.y, 0.0, 1.0), 5.0);
	// O que o chão vê no sentido do reflexo: o muro, as bancadas às cores, as velas e o céu.
	vec3 r = vec3(olha.x, -olha.y, olha.z);
	float fatia = sin(atan(r.x, r.z) * 12.0);
	vec3 bancada = mix(volta_um, volta_dois, smoothstep(-0.25, 0.25, fatia));
	vec3 volta = mix(volta_muro, bancada, smoothstep(0.02, 0.09, r.y));
	volta = mix(volta, volta_alto, smoothstep(0.20, 0.30, r.y));
	volta = mix(volta, volta_ceu, smoothstep(0.34, 0.50, r.y));
	c = mix(c, volta, (0.03 + 0.34 * raso) * mix(0.85, 1.15, g) * polido);
	if (espelha > 0.0) {
		vec2 s = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + (g - 0.5) * vec2(0.004, 0.006);
		vec4 e = texture(espelho, s);
		c = mix(c, e.rgb / max(e.a, 0.01), e.a * espelha * (0.24 + 0.5 * raso));
	}
	float acende = texture(aceso, uv).r;
	c *= 1.0 - 0.60 * noite;
	c = mix(c, mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), 0.30) * clima.rgb, clima.a);
	c = mix(c, linha * (1.15 + 0.25 * sin(TIME * 2.4 + atan(at.x, at.z) * 6.0)), acende);
	c += brilho_cor * brilho * 0.30 * exp(-dot(at.xz, at.xz) * 0.004);
	c = filme(c);
	ALBEDO = mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}
