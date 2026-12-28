shader_type spatial;
// A imagem partida (scripts/fight/fight_show.gd): uma fotografia da cena, cortada pelas linhas dos golpes. Primeiro os pedaços só se
// desencontram, por trás de quem cortou; depois caem à frente de tudo, como vidro, e deixam ver o que está por trás.
// A malha está em coordenadas do ecrã (-1 a 1). UV = na fotografia, UV2 = o meio do pedaço, COLOR = o acaso de cada um e, no alfa,
// a distância ao bordo (1 = no corte).
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D foto : source_color, filter_linear, repeat_disable;
uniform float abre = 0.0;                 // quanto se desencontram
uniform float queda = 0.0;                // há quantos segundos estão a cair
uniform float aspeto = 2.0;
uniform vec3 fio : source_color = vec3(0.85, 0.97, 1.0);
uniform vec3 tinta : source_color = vec3(0.62, 0.78, 1.0);
varying float edge;

void vertex() {
	vec2 wide = vec2(aspeto, 1.0);
	float q = max(queda - COLOR.b * 0.10, 0.0);
	vec2 p = (VERTEX.xy - UV2) * wide;
	float turn = (COLOR.b - 0.5) * (abre * 0.10 + q * 6.0);
	float s = sin(turn);
	float o = cos(turn);
	p = vec2(p.x * o - p.y * s, p.x * s + p.y * o) / (1.0 + q * 0.9) * (1.0 - 0.012 * abre);
	vec2 move = (COLOR.rg - 0.5) * 0.13 * abre + vec2((COLOR.r - 0.5) * 2.4 * q, COLOR.g * 1.5 * q - 6.4 * q * q);
	edge = COLOR.a;
	vec2 spot = UV2 + (p + move) / wide;
	spot.y *= sign(PROJECTION_MATRIX[1][1]);          // há desenhos em que o ecrã está de pernas para o ar
	POSITION = vec4(spot, queda > 0.0 ? mix(CLIP_SPACE_FAR, 1.0, 0.995) : CLIP_SPACE_FAR, 1.0);
}

void fragment() {
	vec3 seen = texture(foto, UV).rgb * mix(vec3(1.0), tinta, 0.75);
	ALBEDO = edge > 0.972 ? fio : (edge > 0.945 ? mix(seen, fio, 0.45) : seen);
}
