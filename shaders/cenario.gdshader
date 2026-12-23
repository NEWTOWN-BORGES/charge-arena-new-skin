shader_type spatial;
// O cenário de um personagem (tools/blender/cenarios.py): a luz do Cycles já vem na imagem, a metade e em
// sRGB, por isso nada se ilumina aqui. Nas cores dos vértices: R = tem luz própria, G = quanto abana ao vento.
render_mode unshaded, cull_disabled;
uniform sampler2D luz : filter_linear_mipmap_anisotropic, repeat_disable;
const float RANGE = 2.0;
uniform float ganho = 1.0;
// Os corrompidos: o mesmo sítio às escuras, com a luz própria e os contornos no néon deles.
uniform float corrompido = 0.0;
uniform vec3 neon = vec3(0.2, 1.0, 0.8);
uniform vec2 centro = vec2(0.0);
uniform float proprio = 1.0;      // quanto brilha, nos corrompidos, o que tem luz própria (os vidros da estufa, pouco)
// O convidado de um duelo joga do outro lado: a arena dá meia volta com ele, para ver o mesmo cenário ao fundo, e as luzes das
// equipas na borda do campo trocam de cor, porque o ciano continua a ser o lado de quem criou a partida.
uniform float vira = 0.0;
// O pulsar das luzes e o vento.
uniform float pulso = 1.0;
uniform float vento = 1.0;

varying vec3 at;

vec3 decode(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = COLOR.g * vento * 0.035;
	VERTEX += vec3(sin(TIME * 1.7 + at.x * 3.1 + at.y * 2.0), 0.35 * sin(TIME * 2.3 + at.x * 5.0), cos(TIME * 1.3 + at.z * 2.7 + at.y * 1.6)) * w;
}

void fragment() {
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
	if (corrompido > 0.0) {
		float grey = dot(light, vec3(0.2126, 0.7152, 0.0722));
		vec3 face = normalize(cross(dFdx(at), dFdy(at)));
		vec3 look = normalize(at - CAMERA_POSITION_WORLD);
		float rim = pow(1.0 - abs(dot(face, look)), 3.0);
		vec3 dark = mix(vec3(grey), light, 0.40) * vec3(0.060, 0.074, 0.150);
		// O brilho dele no que está perto, e um fio nas arestas viradas de lado.
		float near = exp(-dot(at.xz - centro, at.xz - centro) * 0.55);
		dark += neon * neon * (grey * near * 0.10 + rim * 0.030);
		light = mix(light, mix(dark, neon * (0.5 + grey * 1.1) * proprio, own), corrompido);
	}
	light *= mix(1.0, pulso, own);
	ALBEDO = mix(light * 12.92, 1.055 * pow(max(light, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), light));
}
