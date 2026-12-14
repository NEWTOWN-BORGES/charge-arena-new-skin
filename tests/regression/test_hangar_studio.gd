extends SceneTree
## O hangar com o estúdio claro dos renders do Blender: o fundo cinzento-claro das folhas de design
## (cerca de 159/163/167 no ecrã), que faz o piloto destacar-se como nos mockups, e o pedestal claro.
## Um piloto bloqueado continua no escuro (a silhueta preta em que só o néon se vê).
const HUD = preload("res://scripts/ui/game_hud.gd")
const BACKDROP = preload("res://shaders/hangar_backdrop.gdshader")

var failures := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func near(a: Color, b: Color, tolerance: int) -> bool:
	return absi(a.r8 - b.r8) <= tolerance and absi(a.g8 - b.g8) <= tolerance and absi(a.b8 - b.b8) <= tolerance

func run() -> void:
	var code: String = BACKDROP.code
	check(code.contains("uniform float halo_strength = 0.42;") and code.contains("uniform float seam_shade = 0.03;") and code.contains("uniform float vignette = 0.4;"), "o fundo escuro fica como era (os valores por omissão)")
	var blender := Color8(159, 163, 167)
	check(near(HUD.STUDIO_BACKDROP_TOP, blender, 15) and near(HUD.STUDIO_BACKDROP_BOTTOM, blender, 15), "o estúdio perto do fundo do Blender (159/163/167)")
	check(HUD.STUDIO_BACKDROP_BOTTOM.get_luminance() >= HUD.STUDIO_BACKDROP_TOP.get_luminance(), "o chão do estúdio um pouco mais claro do que o alto")
	check(HUD.PEDESTAL_BASE.get_luminance() > 0.6 and HUD.PEDESTAL_TOP.get_luminance() > 0.75, "o pedestal é claro")
	check(HUD.PEDESTAL_TOP.get_luminance() < 0.88, "o tampo do pedestal não é branco (não encandeia)")
	# No estúdio claro os pilotos não ficam lavados: menos exposição do que as arenas (1,1) e mais cor.
	check(HUD.HANGAR_EXPOSURE < 1.0 and HUD.HANGAR_EXPOSURE > 0.7, "o hangar com menos exposição (%.2f)" % HUD.HANGAR_EXPOSURE)
	check(HUD.HANGAR_SATURATION > 1.0 and HUD.HANGAR_SATURATION < 1.4, "o hangar com mais saturação (%.2f)" % HUD.HANGAR_SATURATION)
	# O tint_backdrop num HUD mínimo: o fundo e nada mais.
	var hud: Control = HUD.new()
	var rect := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = BACKDROP
	rect.material = mat
	hud.add_child(rect)
	hud.viewer_backdrop = rect
	hud.viewer_skin = 9
	var view: Node3D = preload("res://scripts/presentation/arena_view.gd").new()
	hud.add_child(view)
	hud.arena_view = view
	hud.viewer_pedestal = [MeshInstance3D.new(), MeshInstance3D.new()]
	for part in hud.viewer_pedestal:
		hud.add_child(part)
	hud.viewer_locked = false
	hud.tint_backdrop()
	var base_color: Color = hud.viewer_pedestal[0].material_override.albedo_color
	var top_color: Color = hud.viewer_pedestal[1].material_override.albedo_color
	check(near(base_color, HUD.PEDESTAL_BASE, 1) and near(top_color, HUD.PEDESTAL_TOP, 1), "desbloqueado: o pedestal claro")
	check(near(mat.get_shader_parameter("top"), HUD.STUDIO_BACKDROP_TOP, 1) and near(mat.get_shader_parameter("bottom"), HUD.STUDIO_BACKDROP_BOTTOM, 1), "desbloqueado: o estúdio claro do Blender")
	check(is_zero_approx(float(mat.get_shader_parameter("halo_strength"))) and float(mat.get_shader_parameter("seam_shade")) < 0.0, "desbloqueado: sem halo a brilhar atrás do piloto e juntas um pouco mais escuras")
	hud.viewer_locked = true
	hud.tint_backdrop()
	check(near(mat.get_shader_parameter("top"), Color("0b0c10"), 1) and near(mat.get_shader_parameter("bottom"), Color("040405"), 1), "bloqueado: o escuro de sempre")
	check(is_equal_approx(float(mat.get_shader_parameter("halo_strength")), 0.42) and is_equal_approx(float(mat.get_shader_parameter("vignette")), 0.4), "bloqueado: halo e vinheta como eram")
	base_color = hud.viewer_pedestal[0].material_override.albedo_color
	top_color = hud.viewer_pedestal[1].material_override.albedo_color
	check(near(base_color, view.DARK, 1) and near(top_color, HUD.UiKit.CARD_HI, 1), "bloqueado: o pedestal escuro de sempre")
	hud.free()
	print("HANGAR_STUDIO OK" if failures == 0 else "HANGAR_STUDIO: %d falhas" % failures)
	quit(failures)
