shader_type spatial;
// O mapa de Voltara na versão para PC (pc_look.gd): a mesma cor e a mesma matéria do voltara_baked_hd.gdshader, com as sombras
// verdadeiras dos prédios, das árvores e das serras por cima. São de propósito leves e azuladas: a luz do Cycles já lá está.
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#define DETALHE
#include "res://shaders/voltara_baked.gdshaderinc"

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += mix(vec3(0.56, 0.62, 0.78), vec3(1.0), ATTENUATION);
	}
}
