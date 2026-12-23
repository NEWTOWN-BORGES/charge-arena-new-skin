shader_type canvas_item;
// O robô do cartão da ultimate: salta para fora do papel por cima, e em baixo fica para dentro do rasgão. Entra num clarão.
render_mode unshaded;
#include "res://shaders/rasgo.gdshaderinc"

uniform vec2 origin = vec2(-300.0, -400.0);  // o canto da imagem, em unidades do cartão
uniform vec2 extent = vec2(766.0, 727.0);
uniform vec4 tone : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float mirror = 0.0;
uniform float flash = 0.0;
uniform float solid = 1.0;

void fragment() {
	vec2 p = origin + UV * extent;
	vec2 at = vec2(mix(UV.x, 1.0 - UV.x, mirror), UV.y);
	vec4 robot = texture(TEXTURE, at);
	float baixo = borda_baixo(p.x) - papel(p.x, seed + 4.0);
	robot.a *= smoothstep(1.0, -1.0, p.y - baixo);
	robot.rgb = mix(robot.rgb, mix(tone.rgb, vec3(1.0), 0.6), flash);
	COLOR = vec4(robot.rgb, robot.a * solid);
}
