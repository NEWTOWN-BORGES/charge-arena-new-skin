shader_type spatial;
// O chão da ESTUFA VIVA (scripts/fps/tactic_map.gd): três ladrilhos (laje, relva, terra) misturados pela planta pintada
// (tools/fps/estufa_texturas.py), a luz suave do Cycles e, nos patamares, os embutidos de latão. Dois clarões, como no resto.
render_mode unshaded, shadows_disabled, fog_disabled;
uniform sampler2D laje : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relva : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terra : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mistura : filter_linear_mipmap, repeat_disable;
uniform sampler2D luz : filter_linear_mipmap, repeat_disable;
uniform sampler2D grao : filter_linear_mipmap, repeat_enable;
uniform vec3 sol = vec3(0.35, 0.80, 0.48);
uniform float lado = 52.0;
uniform float ganho = 1.0;
uniform vec3 ar = vec3(0.74, 0.86, 0.79);
uniform vec4 clarao[2];
uniform vec3 clarao_cor[2];
uniform float expo = 1.0;
uniform float forca = 1.22;
uniform float viva = 1.05;
varying vec3 at;
varying float nevoa;

// A curva do Blender (AgX, contraste médio-alto), para o jogo sair com as cores dos desenhos do mapa.
vec3 filme(vec3 c) {
	c = mat3(vec3(0.8425, 0.0423, 0.0424), vec3(0.0784, 0.8785, 0.0784), vec3(0.0792, 0.0792, 0.8791)) * max(c * expo, vec3(1e-6));
	c = clamp((log2(c) + 12.47393) / 16.5, vec3(0.0), vec3(1.0));
	vec3 c2 = c * c;
	vec3 c4 = c2 * c2;
	c = 15.5 * c4 * c2 - 40.14 * c4 * c + 31.96 * c4 - 6.868 * c2 * c + 0.4298 * c2 + 0.1191 * c - 0.00232;
	c = pow(max(c, vec3(0.0)), vec3(forca));
	c = mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, viva);
	c = mat3(vec3(1.1969, -0.0529, -0.0530), vec3(-0.0980, 1.1519, -0.0980), vec3(-0.0990, -0.0990, 1.1511)) * c;
	return clamp(c, vec3(0.0), vec3(1.0));
}

// O ambiente do jogo ainda passa a sua curva por cima: dá-se-lhe o que, depois dela, fica como se quer (tools/fps/curva_ecra.gd).
vec3 ecra(vec3 y) {
	vec3 a = max((y - 0.5) * 2.0, vec3(0.0));
	return (0.10 + 0.73 * y + 0.87 * a * a * a) * smoothstep(vec3(0.0), vec3(0.03), y);
}

vec3 decode(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nevoa = smoothstep(38.0, 120.0, length(at - CAMERA_POSITION_WORLD)) * 0.20;
}

void fragment() {
	vec2 p = at.xz / (2.0 * lado) + 0.5;
	vec4 m = texture(mistura, p);
	vec4 a = texture(laje, at.xz / 6.0, -0.8);
	vec4 b = texture(relva, at.xz / 2.7, -0.5);
	vec4 b2 = texture(relva, vec2(at.z, -at.x) / 9.7 + 0.31);
	vec4 c = texture(terra, at.xz / 2.6, -0.5);
	// O relevo: a altura um dedo mais para o lado do sol diz se ali é aresta que apanha luz ou encosto que a perde.
	float sobe = a.a - texture(laje, at.xz / 6.0 + sol.xz * 0.0045, -0.8).a;
	// Ao longe a relva mostra manchas largas, e não o desenho a repetir-se.
	b.rgb = mix(b.rgb, b.rgb * (0.55 + b2.g * 0.95), 0.75);
	float solo = smoothstep(0.34, 0.66, m.g + (c.a - b.a) * 0.42);
	vec4 baixo = mix(b, c, solo);
	float pedra = smoothstep(0.38, 0.62, m.r + (a.a - baixo.a * 0.75) * 0.40 * (1.0 - smoothstep(0.90, 1.0, m.r)));
	vec3 cor = mix(decode(baixo.rgb), decode(a.rgb), pedra);
	float poro = texture(grao, at.xz * 1.9).r * 0.45 + texture(grao, at.xz * 6.3).g * 0.55;
	// A pedra é creme, não amarela, com poros finos.
	cor = mix(cor, mix(vec3(dot(cor, vec3(0.30, 0.50, 0.20))) * vec3(1.05, 1.00, 0.86), cor, 0.72) * vec3(1.0, 1.02, 1.10), pedra);
	cor *= mix(1.0, mix(0.90, 1.09, poro) * (1.0 + clamp(sobe * 1.3, -0.30, 0.30)), pedra);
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
	ALBEDO = ecra(cor);
}
