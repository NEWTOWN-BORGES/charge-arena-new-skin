extends RefCounted
## As texturas dos mapas feitos no Blender (tools/compose_world_textures.py → art/castle_siege/):
## cada material, pela peça (chão, casca, rocha, madeira, folhas, chapa), ganha a sua textura em
## triplanar (não precisa de coordenadas na malha), multiplicada pela cor da peça. Nos
## telemóveis fracos vai só a cor da textura, sem o relevo.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const ArtStyle = preload("res://scripts/presentation/art_style.gd")
const ArenaFinish = preload("res://scripts/presentation/arena_finish.gd")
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

## O chão de vidro das pontes (as peças "_glass"): o mesmo do campo da Estação Orbital do jogo,
## com as cores do visual escolhido (ArtStyle) — no neon, placas hexagonais de vidro escuro e os
## tubos das beiras acesos (ciano por dentro, rosa por fora), como o ringue. Vai antes dos outros
## transparentes (como o chão da Estação Orbital): um tiro ou uma ultimate por cima da ponte
## desenha-se sempre por cima do vidro, nunca por baixo dele.
static func glass(scene: Node, weak: bool) -> void:
	var theme: Dictionary = ArenaTheme.theme("orbita")
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/siege_hex_glass.gdshader")
	mat.set_shader_parameter("floor_color", theme.floor)
	mat.set_shader_parameter("floor_alt", theme.floor_alt)
	mat.set_shader_parameter("seam_color", theme.seam)
	mat.set_shader_parameter("team_near", Config.COLOR_BLUE)
	mat.set_shader_parameter("team_far", Config.COLOR_RED)
	mat.set_shader_parameter("gloss", float(ArtStyle.look().get("court_gloss", 0.0)))
	mat.set_shader_parameter("finish_quality", 0.0 if weak else 2.0)
	mat.set_shader_parameter("surface_grain", ArenaFinish.SURFACES.graphite[0])
	mat.render_priority = Material.RENDER_PRIORITY_MIN
	# Os tubos das beiras: acesos no neon; nos outros visuais, a linha e a junta do campo.
	var neon: bool = theme.has("neon")
	var edges := {}
	for key in ["glass_edge", "glass_edge2"]:
		var tube := StandardMaterial3D.new()
		var color: Color = (theme.neon if key == "glass_edge" else theme.get("neon_alt", theme.neon)) if neon else (theme.line if key == "glass_edge" else theme.seam)
		tube.albedo_color = color
		if neon:
			tube.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		edges[key] = tube
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var name: String = String(m.name)
		for key in edges:
			if name.ends_with("_" + key):
				m.material_override = edges[key]
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if name.ends_with("_glass"):
			m.material_override = mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
