shader_type spatial;
// O chão de vidro das pontes do Castle Siege: o mesmo do campo da Estação Orbital do jogo
// (court.gdshader com o vidro de arena_view.gd), com as cores do visual escolhido no jogo — no
// neon, placas hexagonais de vidro escuro e brilhante. Sem as marcas do meio do campo; cada lado
// do mapa puxa de leve para a cor da sua equipa e as juntas pulsam com ela, como no jogo.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
varying vec3 world_pos;
uniform vec4 floor_color : source_color = vec4(0.082, 0.086, 0.114, 1.0);
uniform vec4 floor_alt : source_color = vec4(0.071, 0.075, 0.098, 1.0);
uniform vec4 seam_color : source_color = vec4(0.173, 0.184, 0.251, 1.0);
uniform vec4 team_near : source_color = vec4(0.0, 0.79, 1.0, 1.0);    // a equipa azul (x < 0)
uniform vec4 team_far : source_color = vec4(1.0, 0.165, 0.294, 1.0);  // a vermelha (x > 0)
uniform float finish_quality = 2.0;
uniform float gloss = 0.0;
uniform float plate_alpha = 0.82;
uniform sampler2D surface_grain : filter_linear_mipmap_anisotropic, repeat_enable;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hex_edge(vec2 p) {
	p = abs(p);
	return max(dot(p, normalize(vec2(1.0, 1.7320508))), p.x);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 q = p / 0.94;
	const vec2 r = vec2(1.0, 1.7320508);
	vec2 a = mod(q, r) - r * 0.5;
	vec2 b = mod(q - r * 0.5, r) - r * 0.5;
	vec2 cell = dot(a, a) < dot(b, b) ? a : b;
	vec2 id = floor((q - cell) * 2.0 + 0.5);
	float edge = 0.5 - hex_edge(cell);
	float aa = max(fwidth(edge), 0.001);
	float seam = 1.0 - smoothstep(0.01, 0.01 + aa * 1.5, edge);
	float bevel = (1.0 - smoothstep(0.012, 0.06, edge)) * (1.0 - seam);
	float pick = hash(id);
	vec3 base = mix(floor_color.rgb, floor_alt.rgb, step(0.5, pick));
	base *= 0.985 + 0.03 * pick;
	vec3 team = mix(team_far.rgb, team_near.rgb, p.x < 0.0 ? 1.0 : 0.0);
	float reach = smoothstep(8.0, 48.0, abs(p.x));
	base = mix(base, base * mix(vec3(1.0), team, 0.55), reach * 0.35);
	base = mix(base, floor_color.rgb * 0.45, seam * 0.85);
	if (finish_quality > 1.5) {
		float grain = texture(surface_grain, p * 0.7).r;
		base *= 0.94 + grain * 0.10;
	}
	// A beira arredondada de cada placa apanha a luz.
	base = mix(base, seam_color.rgb, bevel * 0.22);
	ALBEDO = base;
	float pulse = finish_quality > 0.5 ? pow(max(0.0, sin(abs(p.x) * 1.8 - TIME * 2.0)), 8.0) : 0.0;
	EMISSION = team * seam * reach * pulse * 0.18;
	METALLIC = 0.15;
	ROUGHNESS = mix(mix(0.40, 0.7, seam), 0.08 + seam * 0.3, gloss);
	SPECULAR = mix(0.45, 0.65, gloss);
	// O vidro: as placas deixam ver o que está por baixo; as juntas são sólidas.
	ALPHA = mix(plate_alpha, 1.0, seam);
}
