shader_type spatial;
// O chão da ESTUFA VIVA (scripts/fps/tactic_map.gd): três ladrilhos (laje, relva, terra) misturados pela planta pintada
// (tools/fps/estufa_texturas.py), a luz suave do Cycles e, nos patamares, os embutidos de latão. Dois clarões, como no resto.
render_mode unshaded, shadows_disabled, fog_disabled;
uniform sampler2D laje : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relva : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terra : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mistura : filter_linear_mipmap, repeat_disable;
uniform sampler2D luz : filter_linear_mipmap, repeat_disable;
uniform float lado = 52.0;
uniform float ganho = 1.0;
uniform vec3 ar = vec3(0.74, 0.86, 0.79);
uniform vec4 clarao[2];
uniform vec3 clarao_cor[2];
varying vec3 at;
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

vec3 decode(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nevoa = smoothstep(22.0, 105.0, length(at - CAMERA_POSITION_WORLD)) * 0.34;
}

void fragment() {
	vec2 p = at.xz / (2.0 * lado) + 0.5;
	vec4 m = texture(mistura, p);
	vec4 a = texture(laje, at.xz / 6.0);
	vec4 b = texture(relva, at.xz / 2.7);
	vec4 b2 = texture(relva, vec2(at.z, -at.x) / 9.7 + 0.31);
	vec4 c = texture(terra, at.xz / 2.6);
	// Ao longe a relva mostra manchas largas, e não o desenho a repetir-se.
	b.rgb = mix(b.rgb, b.rgb * (0.55 + b2.g * 0.95), 0.75);
	float solo = smoothstep(0.34, 0.66, m.g + (c.a - b.a) * 0.42);
	vec4 baixo = mix(b, c, solo);
	float pedra = smoothstep(0.38, 0.62, m.r + (a.a - baixo.a * 0.75) * 0.40 * (1.0 - smoothstep(0.90, 1.0, m.r)));
	vec3 cor = mix(decode(baixo.rgb), decode(a.rgb), pedra);
	cor *= mix(1.0, 0.86, m.b * 0.6 * (1.0 - pedra));
	// Latão embutido na pedra.
	float fio = smoothstep(0.40, 0.60, m.a) * pedra;
	vec3 vista = normalize(at - CAMERA_POSITION_WORLD);
	float brilho = pow(max(1.0 - abs(vista.y), 0.0), 3.0);
	cor = mix(cor, vec3(0.62, 0.37, 0.10) * (0.9 + 0.9 * brilho) * (0.75 + 0.4 * a.a), fio * 0.92);
	vec3 light = decode(texture(luz, p).rgb) * 2.0 * ganho;
	for (int k = 0; k < 2; k++) {
		vec3 way = clarao[k].xyz - at;
		float perto = clamp(1.0 - length(way) / clarao[k].w, 0.0, 1.0);
		light += clarao_cor[k] * perto * perto * 1.6;
	}
	cor *= light;
	cor = mix(cor, ar, nevoa);
	cor = filme(cor);
	ALBEDO = mix(cor * 12.92, 1.055 * pow(max(cor, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), cor));
}
