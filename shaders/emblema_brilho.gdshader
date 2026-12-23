shader_type canvas_item;
render_mode blend_add;
// O reflexo que passa por cima de um emblema da RANQUEADA (scripts/ui/rank_emblem.gd): duas faixas enviesadas, só onde há emblema.
uniform float faixa = -1000.0;
varying vec2 onde;

void vertex() {
	onde = VERTEX;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float d = onde.x + onde.y * 0.55 - faixa;
	float b = exp(-d * d / 3200.0) + 0.45 * exp(-(d - 84.0) * (d - 84.0) / 420.0);
	COLOR = vec4((0.30 + c.rgb * 0.80) * b, c.a);
}
