extends RefCounted
## As texturas dos mapas feitos no Blender (tools/compose_world_textures.py → art/castle_siege/):
## cada material, pela peça (chão, casca, rocha, madeira, folhas, chapa), ganha a sua textura em
## triplanar (não precisa de coordenadas na malha), multiplicada pela cor da peça. Nos
## telemóveis fracos vai só a cor da textura, sem o relevo.

const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const SiegeCourt = preload("res://scripts/castle_siege/siege_court.gd")
const DIR := "res://art/castle_siege/"
## peça → [textura, quantas vezes por metro]
const ROLES := {
	"terreno": ["chao", 0.28], "turf": ["chao", 0.28], "path": ["chao", 0.35], "sand": ["chao", 0.35],
	"moss": ["chao", 0.3], "earth": ["chao", 0.35], "grass": ["chao", 0.35],
	"trim": ["casca", 0.9], "dark": ["casca", 0.9],
	"rock": ["rocha", 0.3], "rock2": ["rocha", 0.3], "stone": ["rocha", 0.55], "stone_dark": ["rocha", 0.55],
	"wood": ["madeira", 0.45], "wood_dark": ["madeira", 0.45], "crate": ["madeira", 0.6],
	"leaf": ["folhas", 0.55], "leaf2": ["folhas", 0.55],
	# O ESPAÇO: chapas de metal nas naves-mãe, nos passadiços, nos destroços e nos contentores; pó
	# de rocha no chão dos asteroides e rocha nos lados deles.
	"deck_floor": ["painel", 0.25], "hull": ["painel", 0.5], "hull_white": ["painel", 0.35], "bulwark": ["painel", 0.5],
	"debris": ["painel", 0.6], "cargo": ["painel", 0.6], "grate": ["painel", 0.5], "grate2": ["painel", 0.5],
	"regolith": ["chao", 0.3], "aster": ["rocha", 0.25], "aster2": ["rocha", 0.25], "aster_light": ["rocha", 0.3],
	"aster_rim": ["rocha", 0.3],
}

static func dress(scene: Node, weak: bool) -> void:
	var cache := {}
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var name: String = String(m.name)
		var role: String = name.substr(name.find("_") + 1) if name.find("_") >= 0 else name
		if not ROLES.has(role):
			role = role.get_slice("_", 0)   # leaf_2 → leaf, leaf2_1 → leaf2
		if not ROLES.has(role):
			continue
		var base: Material = m.material_override if m.material_override != null else m.mesh.surface_get_material(0)
		if not base is StandardMaterial3D:
			continue
		var spec: Array = ROLES[role]
		var mat := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
		mat.albedo_texture = _tex(cache, String(spec[0]) + "_cor")
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE * float(spec[1])
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var normal_path: String = DIR + String(spec[0]) + "_normal.png"
		if not weak and ResourceLoader.exists(normal_path):
			mat.normal_enabled = true
			mat.normal_texture = _tex(cache, String(spec[0]) + "_normal")
			mat.normal_scale = 0.8
		m.material_override = mat

static func _tex(cache: Dictionary, name: String) -> Texture2D:
	if not cache.has(name):
		cache[name] = load(DIR + name + ".png")
	return cache[name]

## O chão de vidro das pontes do ESPAÇO (as peças "_glass"): o mesmo do campo da Estação Orbital
## do jogo (`key`: "orbita", ou "eclipse_orbital" na versão sombria), com as cores do visual
## escolhido — no neon, placas hexagonais de vidro escuro e os tubos das beiras acesos (ciano por
## dentro, rosa por fora), como o ringue. Vai antes dos outros transparentes (como o chão da
## Estação Orbital): um tiro ou uma ultimate por cima da ponte desenha-se sempre por cima do
## vidro, nunca por baixo dele.
static func glass(scene: Node, weak: bool, key: String) -> void:
	var theme: Dictionary = ArenaTheme.theme(key)
	var mat: ShaderMaterial = SiegeCourt.hex_material(theme, true, weak)
	mat.set_shader_parameter("plate_alpha", 0.68)   # um pouco mais transparente do que o campo (0,82)
	mat.render_priority = Material.RENDER_PRIORITY_MIN
	var tubes: Array = SiegeCourt.edge_materials(theme)
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var name: String = String(m.name)
		for k in 2:
			if name.ends_with("_glass_edge" if k == 0 else "_glass_edge2"):
				m.material_override = tubes[k]
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if name.ends_with("_glass"):
			m.material_override = mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
