shader_type spatial;
// O navio do GANCHO (tools/blender/navio_luta.py): a luz do Cycles já vem na imagem. Nas cores dos vértices: R = luz própria (janelas e
// lampiões), G = quanto abana ao vento. Isto é o que pode ficar entre a câmara e a
// luta (a amurada, os canhões, a carga, as bandeiras): aí desfaz-se em pontos.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D luz : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float ganho = 1.12;
uniform float noite = 0.0;        // as cenas das ultimates escurecem o navio
uniform vec4 clima = vec4(1.0, 1.0, 1.0, 0.0);      // a cor de quem se transformou e quanto dela (fight_forms.gd)
uniform vec3 brilho_cor = vec3(1.0);
uniform float brilho = 0.0;       // o clarão de um golpe grande
uniform vec3 olho = vec3(0.0, 50.0, 0.0);      // a câmara
uniform vec3 foco = vec3(0.0);                 // e para onde ela olha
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
	return max(mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, 1.12), vec3(0.0));      // o AgX do ecrã lava as cores: vão com mais
}

vec3 decode(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (COLOR.g > 0.001) {
		float f = TIME * 2.3 + at.x * 0.9 + at.z * 1.1;
		VERTEX += (inverse(MODEL_MATRIX) * vec4(vec3(sin(f), 0.25 * sin(f * 1.7 + at.y), cos(f * 0.8 + at.y * 1.6)) * COLOR.g * 0.15, 0.0)).xyz;
	}
}

void fragment() {
	vec3 linha = foco - olho;
	vec3 aqui = at - olho;
	float t = dot(aqui, linha) / max(dot(linha, linha), 0.01);
	float fora = length(aqui - linha * clamp(t, 0.0, 1.0));
	float ve = max(smoothstep(0.45, 1.25, fora), smoothstep(0.72, 0.92, t));
	ve = min(ve, smoothstep(0.55, 1.5, length(aqui)));
	if (ve < 0.999 && ve < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) + 0.001) {
		discard;
	}
	vec3 light = decode(texture(luz, UV).rgb) * 2.0 * ganho;
	float aceso = step(0.4, COLOR.r);
	light *= 1.0 + aceso * (0.10 * sin(TIME * 7.0 + at.x * 2.0) * sin(TIME * 4.3 + at.z) + 0.45 * noite);
	light *= mix(1.0 - 0.72 * noite, 1.0, aceso);
	light = mix(light, mix(light, vec3(dot(light, vec3(0.3, 0.6, 0.1))), 0.30) * clima.rgb, clima.a);
	light += brilho_cor * brilho * (0.10 + 0.9 * light) * 0.6;
	light = filme(light);
	ALBEDO = mix(light * 12.92, 1.055 * pow(max(light, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), light));
}
