shader_type spatial;
// O chão da área dos castelos do Castle Siege: o campo hexagonal da arena original de que o mapa
// é gémeo (siege_hex.gdshaderinc), opaco, com as cores do visual escolhido no jogo.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/siege_hex.gdshaderinc"

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 albedo;
	vec3 emission;
	float roughness;
	float specular;
	hex_court(world_pos.xz, TIME, albedo, emission, roughness, specular);
	ALBEDO = albedo;
	EMISSION = emission;
	METALLIC = 0.15;
	ROUGHNESS = roughness;
	SPECULAR = specular;
}
