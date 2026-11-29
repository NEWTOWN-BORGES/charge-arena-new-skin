shader_type spatial;
// O chão de vidro das pontes do ESPAÇO: o mesmo do campo da Estação Orbital do jogo (o campo
// hexagonal com o vidro de arena_view.gd): as placas deixam ver o vazio por baixo, as juntas são
// sólidas. As cores são as do visual escolhido no jogo (no neon, vidro escuro e brilhante).
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/siege_hex.gdshaderinc"
uniform float plate_alpha = 0.82;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 albedo;
	vec3 emission;
	float roughness;
	float specular;
	float seam = hex_court(world_pos.xz, TIME, albedo, emission, roughness, specular);
	ALBEDO = albedo;
	EMISSION = emission;
	METALLIC = 0.15;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	ALPHA = mix(plate_alpha, 1.0, seam);
}
