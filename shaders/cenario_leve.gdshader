shader_type spatial;
// O cenário de uma arena na versão do A15: cenario.gdshader sem as contas que só servem aos corrompidos. A luz do Cycles vem na imagem
// a metade e em sRGB; dobrá-la sem sair do sRGB é uma reta (2^(1/2,4) = 1,33484).
render_mode unshaded, cull_disabled;
uniform sampler2D luz : filter_linear_mipmap, repeat_disable;
uniform float vira = 0.0;
uniform float vento = 1.0;
uniform float pulso = 1.0;
uniform float ganho = 1.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = COLOR.g * vento * 0.035;
	VERTEX += vec3(sin(TIME * 1.7 + at.x * 3.1 + at.y * 2.0), 0.35 * sin(TIME * 2.3 + at.x * 5.0), cos(TIME * 1.3 + at.z * 2.7 + at.y * 1.6)) * w;
}

void fragment() {
	vec3 c = texture(luz, UV).rgb;
	if (vira > 0.5 && COLOR.r > 0.5 && abs(at.x) < 8.0 && abs(at.z) < 12.0) {
		vec3 light = c * c;
		float force = sqrt(max(light.r, max(light.g, light.b)));
		if (light.b > light.r * 2.4 && light.g > light.r * 1.8) {
			c = vec3(1.0, 0.30, 0.25) * force;
		} else if (light.r > light.g * 3.5 && light.r > light.b * 3.5) {
			c = vec3(0.25, 0.78, 1.0) * force;
		}
	}
	ALBEDO = min(c * 2.0, c * 1.33484 + 0.018416) * mix(1.0, sqrt(pulso), COLOR.r) * pow(ganho, 0.4545);
}
