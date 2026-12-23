shader_type spatial;
// O mapa do duelo em 1.ª pessoa na versão para PC (fps_map.gd): a luz do Cycles cozida na imagem, um grão com relevo para se ver de
// perto, as sombras de quem anda por cima da luz do sol e as luzes dos tiros e das explosões a sério.
render_mode cull_back, ambient_light_disabled, specular_disabled;
uniform sampler2D luz : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grao : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float longe = 0.0;
uniform float ganho = 1.35;
uniform vec3 ar : source_color = vec3(0.91, 0.72, 0.58);
const float RANGE = 2.0;
varying vec3 at;
varying vec3 cara;
varying float do_sol;

vec3 decode(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cara = NORMAL;
}

float ler(vec2 p) {
	return texture(grao, p * 1.7).r * 0.5 + texture(grao, p * 5.3).g * 0.3 + texture(grao, p * 14.0).b * 0.2;
}

void fragment() {
	vec3 light = decode(texture(luz, UV).rgb) * RANGE * ganho;
	vec3 n = abs(cara);
	vec2 p = n.y > n.x && n.y > n.z ? at.xz : (n.x > n.z ? at.zy : at.xy);
	float g = ler(p);
	float own = COLOR.r;
	float d = length(at - CAMERA_POSITION_WORLD);
	light *= mix(mix(0.80, 1.20, g), 1.0, max(longe, own));
	light = mix(light, ar, mix(smoothstep(20.0, 130.0, d) * 0.22, smoothstep(30.0, 130.0, d) * 0.55, longe));
	float shaded = 0.55 * (1.0 - own) * (1.0 - longe);
	ALBEDO = light;
	EMISSION = light * (1.0 - shaded) * (1.0 + own * 0.8);
	vec3 bump = vec3(ler(p + vec2(0.004, 0.0)) - g, 0.0, ler(p + vec2(0.0, 0.004)) - g) * 1.4 * (1.0 - smoothstep(4.0, 16.0, d));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(cara - bump), 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	do_sol = shaded;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += vec3(do_sol * ATTENUATION);
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * 0.34;
	}
}
