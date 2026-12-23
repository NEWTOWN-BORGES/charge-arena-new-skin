shader_type spatial;
// O mapa de Voltara com a matéria das superfícies (S23 e PC): ver o .gdshaderinc.
render_mode unshaded, cull_disabled;
#define DETALHE
#include "res://shaders/voltara_baked.gdshaderinc"
