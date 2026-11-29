shader_type spatial;
// O vidro do chão das pontes do Castle Siege (como o chão da Estação Orbital do jogo): quase
// transparente de cima (vê-se o vazio por baixo dos pés), mais claro ao longe e de lado (vê-se
// por onde vai a ponte) e com um brilho leve da cor do vidro.
render_mode blend_mix, depth_draw_never, cull_back;

uniform vec4 tint : source_color = vec4(0.75, 0.95, 1.0, 1.0);
uniform float body_alpha = 0.22;
uniform float rim_alpha = 0.7;
uniform float rim_power = 2.2;
uniform float glow = 0.2;

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	ALBEDO = tint.rgb;
	ROUGHNESS = 0.05;
	SPECULAR = 0.9;
	EMISSION = tint.rgb * (glow + rim * 0.45);
	ALPHA = mix(body_alpha, rim_alpha, rim);
}
