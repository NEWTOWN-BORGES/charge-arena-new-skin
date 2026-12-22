extends SceneTree
## Capturas do mapa 3D de Voltara no ecrã do S23 (1080x2340):
##   xvfb-run -s "-screen 0 1080x2340x24" godot --rendering-driver opengl3 --path . -s tests/capture_voltara_3d.gd -- <prefixo absoluto> [pormenor 0-2]
## Vista geral, a Baixa, de perto, a noite, sítios fechados com nuvens, a lista de um bando e as
## nuvens em silhueta. Escreve também as chamadas de desenho e os triângulos de cada vista.

func _initialize() -> void:
	call_deferred("run")

func grab(path: String) -> void:
	for frame in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var error = root.get_texture().get_image().save_png(path)
	assert(error == OK, "Could not save " + path)
	# Cada ponto do caminho da História já foi uma chamada de desenho: 5000 por imagem.
	if Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME) > 900:
		push_error("Chamadas de desenho a mais em " + path)
	print("CAPTURE ", path, " draw=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func run() -> void:
	var prefix = OS.get_cmdline_user_args()[0]
	# Segundo argumento (opcional): o pormenor do mapa (2 S23, 1 A15, 0 15C).
	if OS.get_cmdline_user_args().size() > 1:
		Engine.set_meta("voltara_detail", int(OS.get_cmdline_user_args()[1]))
	root.size = Vector2i(1080, 2340)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await create_timer(0.6).timeout
	TranslationServer.set_locale("pt")
	if game.hud.privacy_prompt_open():
		game.hud.answer_privacy(false)
	game.configure_test_access(true)
	# A visita guiada do primeiro arranque tapa o ecrã: fecha-a (como se já a tivesse visto).
	game.game_settings.tutorial_lobby = true
	if game.hud.tutorial_running():
		game.hud.tutorial.close(true)
	await create_timer(0.4).timeout
	await grab(prefix + "-menu.png")
	game.hud.campaign_button.pressed.emit()
	await create_timer(0.5).timeout
	var map = game.hud.city_map
	map.zoom = 0.0
	map.focus = Vector2(0, 0)
	map.sync()
	await grab(prefix + "-geral.png")
	# A HISTÓRIA: a linha do tempo de longe e de perto, e o cartão de uma batalha.
	game.hud.set_hub_lens("historia")
	await grab(prefix + "-historia.png")
	map.zoom = 0.3
	map.focus = Vector2(0, -60)
	map.sync()
	await grab(prefix + "-historia-perto.png")
	map.pick(map.current)
	await create_timer(0.8).timeout
	await grab(prefix + "-batalha.png")
	map.close_spot()
	game.hud.set_hub_lens("modos")
	# O cartão de um sítio de jogo (o Ferro-Velho: o MATA-MATA).
	for spot in map.spots:
		if spot.modo == "matamata":
			map.open_spot(spot)
	await grab(prefix + "-cartao.png")
	map.close_spot()
	for spot in map.spots:
		if spot.modo == "castle_siege" and spot.get("arg", "") == "ilhas":
			map.open_spot(spot)
	await grab(prefix + "-cartao-siege.png")
	map.close_spot()
	map.zoom = map.OVERVIEW
	map.focus = Vector2(0, 0)
	map.sync()
	await grab(prefix + "-abertura.png")
	map.zoom = 0.5
	map.focus = Vector2(90, -20)
	map.sync()
	await grab(prefix + "-baixa.png")
	map.zoom = 0.85
	map.focus_step(0)
	map.zoom = 0.85
	map.sync()
	await grab(prefix + "-perto.png")
	map.zoom = 0.62
	map.focus = Vector2(-90, -300)
	map.sync()
	await grab(prefix + "-nuvens.png")
	# A meia distância: as nuvens a passar ainda cheias por cima da cidade e as árvores leves.
	map.zoom = 0.3
	map.focus = Vector2(40, -120)
	map.sync()
	await grab(prefix + "-nuvens-meio.png")
	# Progresso a meio: três passos abertos, o resto fechado (nuvens nos sítios fechados).
	var mid: Array = []
	for i in map.entries.size():
		var e: Dictionary = map.entries[i].duplicate()
		e.open = i < 3 or (i >= 11 and i < 20)
		e.passed = i < 2
		e.beaten = i < 2
		mid.append(e)
	map.setup(game.hud, mid, false)
	map.zoom = 0.12
	map.focus = Vector2(0, -50)
	map.sync()
	await grab(prefix + "-fechado.png")
	for band in map.active:
		map.list_band(band)
		break
	await grab(prefix + "-lista.png")
	map.close_list()
	game.hud.show_bosses_tab(true)
	await create_timer(0.3).timeout
	map.zoom = 0.0
	map.focus = Vector2(0, 0)
	map.sync()
	await grab(prefix + "-noite.png")
	map.zoom = 0.5
	map.focus = Vector2(90, -40)
	map.sync()
	await grab(prefix + "-noite-baixa.png")
	quit()
