extends SceneTree
## O hangar mostra o robô como o lobby: no mesmo sítio (o mundo dele ou, se falta vencê-lo, o palco azul), com as mesmas
## luzes e o mesmo céu, desenhado nos píxeis do ecrã (e não nos 720 de largura dos menus) e com poucos botões à volta.
const Robots = preload("res://scripts/presentation/robots.gd")

var failures := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func frames(n: int) -> void:
	for i in n:
		await process_frame

## Que parte da altura do ecrã o robô ocupa, da base ao topo, visto pela câmara do hangar.
func height_on_screen(hud) -> float:
	var cam: Camera3D = hud.viewer_camera
	var k: float = float(hud.viewer_viewport.size.y)
	return absf(cam.unproject_position(Vector3(0, hud.viewer_tall, 0)).y - cam.unproject_position(Vector3.ZERO).y) / k

func run() -> void:
	Robots.force_new = Robots.NEW_ROBOTS.values()
	root.size = Vector2i(1080, 2340)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await frames(4)
	var hud = game.hud
	game.skins.unlock_all = true
	hud.open_skins()
	await frames(4)
	check(hud.skins_panel.visible and not hud.hangar_grid.visible, "o hangar abre no teu piloto, não numa lista")
	check(hud.viewer.size.is_equal_approx(hud.size), "o robô tem o ecrã todo")
	# Os píxeis do ecrã, como o lobby.
	check(hud.viewer_viewport.size == root.size, "desenhado nos píxeis do ecrã: %s em %s" % [hud.viewer_viewport.size, root.size])
	check(is_equal_approx(hud.viewer_viewport.scaling_3d_scale, root.scaling_3d_scale), "com a mesma escala do 3D do lobby")
	# O mesmo sítio: o mundo do piloto, com o mesmo céu e as mesmas luzes que tem no lobby.
	var arena = game.arena
	var home = arena.home
	check(is_instance_valid(home) and hud.viewer_set.id == home.id and hud.viewer_set.skin == home.skin, "no hangar está o mundo que ele tem no lobby")
	check(hud.viewer_set.get_node("SkyLayer/Sky").material.shader == home.sky.shader and hud.viewer_set.env.ambient_light_color == home.env.ambient_light_color and hud.viewer_set.lights[0].transform.is_equal_approx(home.lights[0].transform) and is_equal_approx(hud.viewer_set.lights[0].light_energy, home.lights[0].light_energy), "o mesmo céu, o mesmo ar e o mesmo sol")
	# Quem falta vencer está no palco azul do lobby.
	game.skins.unlock_all = false
	hud.open_skin_detail(11)
	await frames(3)
	check(hud.viewer_locked, "o último piloto ainda está por vencer")
	var air: Environment = hud.viewer_set.get_node("Air").environment
	var there: Environment = arena.presentation_environment
	check(is_equal_approx(air.tonemap_exposure, there.tonemap_exposure) and is_equal_approx(air.adjustment_saturation, there.adjustment_saturation) and is_equal_approx(air.ambient_light_energy, there.ambient_light_energy) and air.background_mode == there.background_mode, "a mesma exposição, a mesma cor e o mesmo ambiente")
	var lamps: Array = hud.viewer_set.find_children("*", "DirectionalLight3D", true, false)
	var sun: DirectionalLight3D = arena.key_light
	check(lamps.any(func(l): return l.transform.is_equal_approx(sun.transform) and is_equal_approx(l.light_energy, sun.light_energy) and l.light_color == sun.light_color and l.shadow_enabled == sun.shadow_enabled), "o mesmo sol")
	check(hud.viewer_set.find_children("*", "OmniLight3D", true, false).size() == 2, "as duas lâmpadas do pedestal")
	var sky: ShaderMaterial = hud.viewer_set.get_node("SkyLayer/Sky").material
	check(sky.shader == arena.backdrop_mat.shader and float(sky.get_shader_parameter("lobby_mode")) == 1.0, "o mesmo céu azul")
	game.skins.unlock_all = true
	# Grande: mais de metade do ecrã, e sem sair dele.
	for skin in [0, 1, 4, 10, 20]:
		hud.open_skin_detail(skin)
		await frames(3)
		var tall: float = height_on_screen(hud)
		check(tall > 0.44 and tall < 0.9, "piloto %d: ocupa %d%% da altura do ecrã" % [skin, roundi(tall * 100.0)])
	# Poucos botões, pequenos, e nenhum em cima do outro.
	var keys: Array = hud.hangar_keys.values().filter(func(k): return k.is_visible_in_tree())
	check(keys.size() == 4, "só %d botões pequenos à volta do robô, além de EQUIPAR" % keys.size())
	var screen: Rect2 = Rect2(Vector2.ZERO, hud.size)
	var rects: Array = (keys + [hud.skin_action]).map(func(k): return k.get_global_rect())
	var clash := 0
	for a in rects.size():
		if not screen.encloses(rects[a]):
			clash += 1
		for b in range(a + 1, rects.size()):
			if rects[a].grow(-2.0).intersects(rects[b]):
				clash += 1
	check(clash == 0, "os botões cabem no ecrã e não se tapam (%d)" % clash)
	# As setas andam pela coleção.
	hud.open_skin_detail(0)
	hud.hangar_keys.depois.pressed.emit()
	check(hud.preview_index == 1 and hud.viewer_skin == 1, "a seta da direita mostra o piloto seguinte")
	hud.hangar_keys.antes.pressed.emit()
	check(hud.preview_index == 0, "a da esquerda volta")
	# O que não se vê está a um toque: os movimentos, a ficha e a oficina, e voltar fecha um de cada vez.
	check(not hud.viewer_moves.visible and not hud.hangar_card.visible, "em repouso só se vê o robô e EQUIPAR")
	var alone: float = height_on_screen(hud)
	hud.hangar_keys.menu.pressed.emit()
	check(hud.hangar_drawer.visible and hud.hangar_keys.movimentos.is_visible_in_tree() and hud.hangar_keys.menu.chosen, "o menu abre as quatro linhas")
	hud.hangar_keys.movimentos.pressed.emit()
	check(hud.viewer_moves.visible and not hud.hangar_drawer.visible, "os movimentos abrem na sua linha, e o menu fecha")
	hud.show_move("correr")
	hud.hangar_keys.info.pressed.emit()
	await frames(3)
	check(hud.skins_scroll.is_visible_in_tree() and not hud.viewer_moves.visible and hud.viewer_move == "", "a ficha abre e o robô pára")
	check(hud.viewer_bricks.size() == 2 and hud.viewer_bricks[0].visible, "com a ficha, os tijolos do piloto vão ao palco")
	for i in 40: hud.animate_viewer(0.05)
	check(hud.viewer_goal().end.y < hud.hangar_foot.position.y + 20.0 and height_on_screen(hud) < alone, "o robô encolhe para o espaço que lhe fica, não fica tapado")
	check(hud.hangar_back() and not hud.hangar_card.visible and hud.skins_panel.visible, "voltar fecha a ficha")
	hud.set_workshop(true)
	check(hud.workshop_scroll.is_visible_in_tree() and hud.workshop_action.visible and not hud.skin_action.visible, "a oficina abre na sua linha")
	check(hud.hangar_back() and not hud.workshop_mode, "voltar fecha a oficina")
	hud.hangar_keys.grelha.pressed.emit()
	check(hud.hangar_grid.visible and not hud.skins_panel.visible, "a coleção abre na sua linha")
	check(hud.hangar_back() and hud.skins_panel.visible, "voltar da coleção é ao piloto")
	check(not hud.hangar_back(), "e daí voltar fecha o hangar")
	# Dois toques enquadram outra vez (o antigo botão ENQUADRAR); a roda e os dois dedos aproximam.
	hud.zoom_viewer(-0.4)
	check(hud.viewer_zoom < 0.7, "aproxima")
	var twice := InputEventMouseButton.new()
	twice.button_index = MOUSE_BUTTON_LEFT
	twice.pressed = true
	twice.double_click = true
	hud.viewer_input(twice)
	check(is_equal_approx(hud.viewer_zoom, 1.0), "dois toques voltam a enquadrar")
	hud.close_skins()
	game.queue_free()
	await frames(2)
	print("HANGAR_STUDIO OK" if failures == 0 else "HANGAR_STUDIO: %d falhas" % failures)
	quit(failures)
