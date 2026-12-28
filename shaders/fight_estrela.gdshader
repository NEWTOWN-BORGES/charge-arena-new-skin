shader_type spatial;
// A estrela de quatro pontas e o disco dos golpes finais (scripts/fight/fight_show.gd): uma carta sempre virada para a câmara, por
// cima de tudo, de borda dura. Fecha-se num risco quando `achata` vai para zero.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;

uniform vec3 cor : source_color = vec3(1.0);
uniform vec3 borda : source_color = vec3(0.5, 0.8, 1.0);
uniform float tamanho = 2.0;
uniform float achata = 1.0;
uniform float estica = 1.0;
uniform float gira = 0.0;
uniform float disco = 0.0;                // 0 = estrela, 1 = disco liso, 2 = anel
uniform float rebordo = 0.12;

void vertex() {
	vec3 heart = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec2 c = VERTEX.xy * 2.0 * tamanho * vec2(estica, max(achata, 0.012));
	float s = sin(gira);
	float o = cos(gira);
	heart.xy += vec2(c.x * o - c.y * s, c.x * s + c.y * o);
	VERTEX = heart;
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float d = disco > 0.5 ? length(p) : pow(sqrt(p.x) + sqrt(p.y), 2.0);
	float soft = fwidth(d) + 0.002;
	ALPHA = (1.0 - smoothstep(1.0 - soft, 1.0, d)) * (disco > 1.5 ? step(0.86, d) : 1.0);
	ALBEDO = d > 1.0 - rebordo * (disco > 0.5 ? 1.0 : 2.6) ? borda : cor;
}
