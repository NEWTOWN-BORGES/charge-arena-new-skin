shader_type canvas_item;
// A janela da arena posta no ecrã (scripts/presentation/palco.gd). A cor do jogo (exposição, AgX, contraste e saturação), que nas
// outras versões é uma passagem de ecrã inteiro à parte, sai de uma tabela no mesmo gesto em que a imagem se estica.
render_mode unshaded, blend_disabled;
uniform sampler3D tabela : filter_linear, repeat_disable;

void fragment() {
	COLOR = vec4(texture(tabela, texture(TEXTURE, UV).rgb * (32.0 / 33.0) + 0.5 / 33.0).rgb, 1.0);
}
