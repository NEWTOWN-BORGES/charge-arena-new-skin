shader_type spatial;
// O mapa do duelo em 1.ª pessoa (fps_map.gd): a luz do Cycles vem cozida na imagem. Por cima, um grão fino para se ver de perto, a
// névoa do fim da tarde e até dois clarões (tiros e explosões), que o iluminam como luzes.
render_mode unshaded, shadows_disabled, fog_disabled;
uniform sampler2D luz : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grao : filter_linear_mipmap, repeat_enable;
uniform float longe = 0.0;
uniform float ganho = 1.35;
uniform vec3 ar : source_color = vec3(0.91, 0.72, 0.58);
uniform vec4 clarao[2];
uniform vec3 clarao_cor[2];
const float RANGE = 2.0;
varying vec3 at;
varying vec3 cara;
varying float nevoa;

vec3 decode(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cara = NORMAL;
	float d = length(at - CAMERA_POSITION_WORLD);
	nevoa = mix(smoothstep(18.0, 120.0, d) * 0.30, smoothstep(30.0, 130.0, d) * 0.62, longe);
}

void fragment() {
	vec3 light = decode(texture(luz, UV).rgb) * RANGE * ganho;
	vec3 n = abs(cara);
	vec2 p = n.y > n.x && n.y > n.z ? at.xz : (n.x > n.z ? at.zy : at.xy);
	float g = texture(grao, p * 1.7).r * 0.6 + texture(grao, p * 5.3).g * 0.4;
	light *= mix(mix(0.86, 1.14, g), 1.0, max(longe, COLOR.r));
	for (int k = 0; k < 2; k++) {
		vec3 way = clarao[k].xyz - at;
		float d = length(way);
		float near = clamp(1.0 - d / clarao[k].w, 0.0, 1.0);
		light += clarao_cor[k] * near * near * (0.35 + 0.65 * max(dot(cara, way / max(d, 0.001)), 0.0)) * (0.25 + light);
	}
	light = mix(light, ar, nevoa);
	// (Como nos outros cenários dos telemóveis: a cor sai já codificada.)
	ALBEDO = mix(light * 12.92, 1.055 * pow(max(light, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), light));
}
