shader_type spatial;
// O mapa do TÁTICO (scripts/fps/tactic_map.gd): cor nos vértices, sol pintado, sombra junto ao chão e juntas. Sem luzes nem
// sombras do motor, para os telemóveis.
render_mode unshaded, cull_back;

uniform sampler2D grain : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec3 sun = vec3(-0.42, 0.52, 0.74);
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = abs(wn);
	vec2 uv = n.y > 0.5 ? wp.xz : (n.x > 0.5 ? wp.zy : wp.xy);
	float g = texture(grain, uv * 0.09).r * 0.6 + texture(grain, uv * 0.47).r * 0.4;
	float lit = 0.66 + 0.46 * max(dot(wn, normalize(sun)), 0.0) + 0.12 * max(wn.y, 0.0);
	float ao = n.y > 0.5 ? 1.0 : mix(0.60, 1.0, smoothstep(0.0, 1.4, wp.y));
	vec3 c = COLOR.rgb * (0.82 + 0.36 * g) * lit * ao;
	vec2 cell = abs(fract(uv / 2.0) - 0.5);
	c *= 1.0 - 0.14 * smoothstep(0.482, 0.5, max(cell.x, cell.y));
	ALBEDO = c;
}
