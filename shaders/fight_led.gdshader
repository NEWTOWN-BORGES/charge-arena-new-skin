shader_type spatial;
// As fitas de luz do estádio. UV.x em metros à volta, UV.y de cima para baixo. modo 0: o nome da Taça a passar; 1: barras que sobem
// com a torcida. Um golpe grande passa por elas na cor de quem bateu.
render_mode unshaded, shadows_disabled, fog_disabled;
uniform sampler2D letras : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int modo = 0;
uniform float alto = 0.9;
uniform float comprido = 27.75;
uniform float festa = 0.15;
uniform vec3 golpe_cor : source_color = vec3(1.0);
uniform float golpe = 0.0;

void fragment() {
	vec3 c = vec3(0.012, 0.022, 0.05);
	float perto = 1.0 - smoothstep(0.02, 0.07, fwidth(UV.x));
	vec3 teal = vec3(0.05, 0.85, 0.74);
	vec3 laranja = vec3(1.0, 0.42, 0.08);
	if (modo == 0) {
		float letra = texture(letras, vec2(UV.x / comprido + TIME * 0.035, UV.y)).r;
		vec3 fundo = mix(teal, laranja, step(0.5, fract(UV.x / comprido * 1.5 + TIME * 0.0525))) * 0.10;
		c += fundo + letra * vec3(1.0, 0.92, 0.70) * 0.95;
	} else {
		float x = floor(UV.x / 0.42);
		float h = 0.14 + (0.20 + 0.62 * festa) * (0.5 + 0.5 * sin(TIME * (3.0 + 2.0 * fract(x * 0.371)) + x * 1.7)) * (0.55 + 0.45 * sin(x * 0.37 - TIME * 2.2));
		float barra = step(1.0 - UV.y, h) * step(0.16, fract(UV.x / 0.42));
		c += mix(teal, laranja, smoothstep(0.1, 0.9, 1.0 - UV.y)) * barra * 0.95;
		c += vec3(1.0, 0.85, 0.5) * step(abs((1.0 - UV.y) - h - 0.05), 0.02) * step(0.16, fract(UV.x / 0.42));
	}
	if (golpe > 0.0) {
		float seta = step(0.5, fract(UV.x / 3.0 + abs(UV.y - 0.5) * 0.5 - TIME * 3.0));
		c = mix(c, golpe_cor * (0.35 + 0.95 * seta), clamp(golpe * 1.4, 0.0, 1.0));
	}
	// Os pontos do painel, só ao perto.
	vec2 q = fract(vec2(UV.x, UV.y * alto) * 16.0) - 0.5;
	c *= mix(1.0, smoothstep(0.62, 0.30, length(q)) * 1.25, perto);
	ALBEDO = mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}
