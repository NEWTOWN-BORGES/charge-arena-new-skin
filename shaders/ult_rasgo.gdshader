shader_type canvas_item;
// A faixa do cartão da ultimate: um rasgão de lado a lado do ecrã, com o branco do papel nas bordas e, lá dentro, a cor do robô a
// jorrar do sítio onde ele junta o poder.
render_mode unshaded;
#include "res://shaders/rasgo.gdshaderinc"

uniform vec2 box = vec2(880.0, 440.0);
uniform vec4 deep : source_color = vec4(0.05, 0.10, 0.20, 1.0);
uniform vec4 tone : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform vec2 focus = vec2(-120.0, -40.0);
uniform float clock = 0.0;
uniform float wipe = 1.0;                   // até onde o rasgão já correu
uniform float side = 1.0;                   // 1 = corre da esquerda para a direita
uniform float flash = 0.0;
uniform float solid = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * box;
	float soft = max(fwidth(p.y), 0.35);
	float cima = borda_cima(p.x);
	float baixo = borda_baixo(p.x);
	float folha = smoothstep(cima - soft, cima + soft, p.y) * smoothstep(baixo + soft, baixo - soft, p.y);
	float tinta = smoothstep(-soft, soft, p.y - cima - papel(p.x, seed)) * smoothstep(-soft, soft, baixo - papel(p.x, seed + 4.0) - p.y);

	// Os raios saem do poder e mudam aos saltos, como num desenho animado.
	vec2 d = p - focus;
	float far = length(d);
	float a = atan(d.y, d.x);
	float jump = floor(clock * 14.0);
	float largo = smoothstep(0.50, 0.56, onda(a * 5.1 + 40.0 + seed * 3.0));
	float fino = smoothstep(0.70, 0.78, onda(a * 23.0 + 200.0 + jump * 7.31));
	float lume = exp(-far * far / 15000.0);
	vec3 color = mix(deep.rgb * 0.55, deep.rgb, largo);
	color = mix(color, tone.rgb, largo * smoothstep(620.0, 60.0, far) * 0.80);
	color = mix(color, mix(tone.rgb, vec3(1.0), 0.35), fino * smoothstep(60.0, 220.0, far) * 0.80);
	color = mix(color, mix(tone.rgb, vec3(1.0), 0.75), lume);
	// A trama de pontos escurece o lado do nome.
	vec2 g = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * p / 12.0;
	float peso = smoothstep(-20.0, tall, p.y);
	float ponto = 1.0 - smoothstep(peso * 0.62 - 0.07, peso * 0.62 + 0.07, length(fract(g) - 0.5));
	color = mix(color, deep.rgb * 0.32, ponto * 0.85 * step(0.02, peso));
	color = mix(color, vec3(1.0), flash);

	vec3 fibra = vec3(0.97, 0.965, 0.94) - 0.10 * onda(p.x * 0.9 + p.y * 0.7);
	color = mix(fibra, color, tinta);
	float frente = mix(-0.5 * box.x - 40.0, 0.5 * box.x + 40.0, wipe);
	float corre = smoothstep(18.0, -18.0, p.x * side - frente);
	COLOR = vec4(color, folha * corre * solid);
}
