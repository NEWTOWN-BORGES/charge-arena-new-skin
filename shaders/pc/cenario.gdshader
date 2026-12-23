shader_type spatial;
// O cenário de uma arena ou de um personagem na versão para PC (pc_look.gd): a luz do Cycles continua a vir na imagem
// (cenario.gdshader), mas aqui os robôs, os tijolos e os tiros fazem sombra verdadeira em cima dela, e as luzes dos tiros e dos
// impactos iluminam-no. Já escrito para o motor do PC: as cores entram e saem em luz linear.
// Só o sol faz sombra no cenário; a segunda luz da cena não o toca (está noutra camada, pc_look.gd).
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
uniform sampler2D luz : filter_linear_mipmap_anisotropic, repeat_disable;
const float RANGE = 2.0;
uniform float ganho = 1.0;
uniform float corrompido = 0.0;
uniform vec3 neon = vec3(0.2, 1.0, 0.8);
uniform vec2 centro = vec2(0.0);
uniform float proprio = 1.0;
uniform float vira = 0.0;
uniform float pulso = 1.0;
uniform float vento = 1.0;
// Quanto da luz pintada se perde à sombra de alguém.
uniform float sombra = 0.52;
// O campo visto de lado: o que fica entre a câmara e ele abre-se, para não o tapar.
uniform float corte = 0.0;
// De que x a que x se desenha: o cenário de um personagem continua, de cada lado, num reflexo dele (cenario.gd, _widen).
uniform vec2 faixa = vec2(-999.0, 999.0);
// Até que altura: a Terra, no céu da Lua, é só uma.
uniform float teto = 999.0;
// E a partir de que altura: o mar pintado dá lugar ao verdadeiro (mar.gdshader).
uniform float seco = -999.0;
// As paredes do campo (o contorno, em x e z) sobem até esta vez a altura delas: em 3.ª pessoa os tiros voam à altura do peito.
uniform vec2 anel[16];
uniform int anel_n = 0;
uniform float muro = 1.0;

varying vec3 at;
varying float do_sol;
varying float altura;

vec3 decode(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	if (anel_n > 1 && VERTEX.y > 0.0) {
		float perto = 99.0;
		for (int k = 0; k < anel_n; k++) {
			vec2 a = anel[k];
			vec2 ab = anel[(k + 1) % anel_n] - a;
			vec2 ap = VERTEX.xz - a;
			perto = min(perto, length(ap - ab * clamp(dot(ap, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0)));
		}
		VERTEX.y *= mix(1.0, muro, smoothstep(0.66, 0.54, perto));
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	altura = VERTEX.y;
	float w = COLOR.g * vento * 0.035;
	VERTEX += vec3(sin(TIME * 1.7 + at.x * 3.1 + at.y * 2.0), 0.35 * sin(TIME * 2.3 + at.x * 5.0), cos(TIME * 1.3 + at.z * 2.7 + at.y * 1.6)) * w;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	if (at.x < faixa.x || at.x > faixa.y || altura > teto || altura < seco) {
		discard;
	}
	if (corte > 0.5 && at.y > 0.25) {
		float speck = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		// Do lado da câmara, as torres e as árvores ficam pelo primeiro metro.
		if (at.x * CAMERA_POSITION_WORLD.x > 0.0 && abs(at.x) > 8.05 && (at.y - 0.95) * 4.0 > speck) {
			discard;
		}
		// Onde cai no chão o olhar que passa por este ponto: se for dentro do campo e o ponto estiver fora dele, tapa-o.
		vec3 eye = CAMERA_POSITION_WORLD;
		vec3 hit = eye + (at - eye) * (eye.y / max(eye.y - at.y, 0.05));
		float over = min(8.4 - abs(hit.x), 11.6 - abs(hit.z));
		float out_of_it = max(abs(at.x) - 8.4, abs(at.z) - 12.4);
		if (over > 0.0 && out_of_it > 0.0 && at.x * eye.x > 0.0) {
			// Desfaz-se em pontos finos ao entrar, e desaparece.
			if (over * 1.6 > speck) {
				discard;
			}
		}
	}
	vec3 light = decode(texture(luz, UV).rgb) * RANGE * ganho;
	float own = COLOR.r;
	if (vira > 0.5 && own > 0.5 && abs(at.x) < 8.0 && abs(at.z) < 12.0) {
		float forca = max(light.r, max(light.g, light.b));
		if (light.b > light.r * 2.4 && light.g > light.r * 1.8) {
			light = vec3(1.0, 0.075, 0.05) * forca;
		} else if (light.r > light.g * 3.5 && light.r > light.b * 3.5) {
			light = vec3(0.05, 0.58, 1.0) * forca;
		}
	}
	vec3 face = normalize(cross(dFdy(at), dFdx(at)));
	if (corrompido > 0.0) {
		float grey = dot(light, vec3(0.2126, 0.7152, 0.0722));
		vec3 look = normalize(at - CAMERA_POSITION_WORLD);
		float rim = pow(1.0 - abs(dot(face, look)), 3.0);
		vec3 dark = mix(vec3(grey), light, 0.40) * vec3(0.060, 0.074, 0.150);
		float near = exp(-dot(at.xz - centro, at.xz - centro) * 0.55);
		dark += neon * neon * (grey * near * 0.10 + rim * 0.030);
		light = mix(light, mix(dark, neon * (0.5 + grey * 1.1) * proprio, own), corrompido);
	}
	light *= mix(1.0, pulso, own);
	// O que tem luz própria brilha a sério (o brilho do ecrã apanha-o); o resto perde parte da luz à sombra.
	float shaded = sombra * (1.0 - own);
	ALBEDO = light;
	EMISSION = light * (1.0 - shaded) * (1.0 + own * 0.35);
	NORMAL = normalize((VIEW_MATRIX * vec4(face, 0.0)).xyz);
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	METALLIC = 0.0;
	do_sol = shaded;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// A parte da luz pintada que é do sol: some-se onde alguém a tapa.
		DIFFUSE_LIGHT += vec3(do_sol * ATTENUATION);
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * 0.32;
	}
}
