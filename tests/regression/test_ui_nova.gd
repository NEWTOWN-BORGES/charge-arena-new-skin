extends SceneTree
## A interface: "voltar" é a mesma tecla no mesmo canto (em baixo, à esquerda) em todos os ecrãs; o hangar só tem o mínimo e
## não diz o nome do robô; o jogador escolhe a cor do jogo, que muda na hora e fica guardada; e a luz não se perde quando se
## desce e se volta a subir a qualidade da imagem.
const UiKit = preload("res://scripts/ui/ui_kit.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("ok  ", message)

func _initialize() -> void:
	call_deferred("run")

func back_of(node: Node) -> Button:
	for key in node.find_children("Voltar", "Button", true, false):
		if key.is_visible_in_tree():
			return key
	return null

func run() -> void:
	root.size = Vector2i(720, 1560)
	var before: String = UiKit.palette
	UiKit.use_palette("ambar")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var hud = game.hud
	if hud.privacy_prompt_open():
		hud.answer_privacy(false)
	game.game_settings.tutorial_lobby = true
	game.game_settings.tutorial_shop = true
	if hud.tutorial_running():
		hud.tutorial.close(true)
	game.configure_test_access(true)
	await process_frame
	# Voltar: o mesmo canto e o mesmo tamanho, em todos os ecrãs.
	var corner := Rect2()
	for page in [["hangar", hud.open_skins, hud.close_skins, "skins_overlay"], ["coleção", func(): hud.open_skins(); hud.show_hangar_grid(), hud.close_skins, "skins_overlay"],
			["poderes", hud.open_powers, hud.close_powers, "powers_overlay"], ["um poder", func(): hud.open_powers(); hud.open_power_sheet(), hud.close_powers, "power_sheet"],
			["opções", hud.open_video, hud.close_video, "video_overlay"], ["PvP", hud.open_pvp, hud.close_pvp, "pvp_overlay"],
			["arenas", hud.open_levels, hud.close_levels, "levels_overlay"], ["escolher o mapa", hud.open_map_picker, hud.close_map_picker, "map_overlay"],
			["créditos", hud.open_credits, func(): hud.credits_overlay.hide(), "credits_overlay"], ["ranqueada", hud.open_ranked, func(): hud.ranked_screen.close(true), "ranked_screen"],
			["mapa", game.open_bosses, hud.close_bosses, "bosses_overlay"], ["pausa", func(): hud.show_pause(true), func(): hud.show_pause(false), "pause_overlay"]]:
		page[1].call()
		await create_timer(0.45).timeout
		var key := back_of(hud.get(page[3]))
		check(key != null, "%s: tem voltar" % page[0])
		if key != null:
			var r := key.get_global_rect()
			if not corner.has_area():
				corner = r
				check(r.position.x < 60.0 and r.end.y > hud.size.y - 60.0, "voltar está em baixo, à esquerda (%s)" % r)
			check(r.position.distance_to(corner.position) < 2.0 and r.size.distance_to(corner.size) < 2.0, "%s: voltar no sítio de sempre (%s)" % [page[0], r.position])
		page[2].call()
		await process_frame
	# Uma página abre por cima daquela de onde se abriu: as opções na pausa de uma partida ficavam por trás dela, à vista e
	# sem se lhes chegar.
	game.start_pve()
	await process_frame
	hud.show_pause(true)
	var settings: Button = hud.pause_overlay.find_children("*", "Button", true, false).filter(func(b): return b.text == "OPÇÕES")[0]
	settings.pressed.emit()
	await create_timer(0.5).timeout
	check(hud.video_overlay.visible and hud.pause_overlay.visible and hud.video_overlay.get_index() > hud.pause_overlay.get_index(), "na pausa, as opções abrem por cima dela")
	var tab: Button = hud.video_overlay.find_children("*", "Button", true, false).filter(func(b): return b.text == "JOGO" and b.is_visible_in_tree())[0]
	for down in [true, false]:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = down
		tap.position = root.get_final_transform() * tab.get_global_rect().get_center()
		tap.global_position = tap.position
		root.push_input(tap)
		await process_frame
	check(hud.palette_row.is_visible_in_tree(), "e respondem ao toque")
	hud.close_video()
	check(hud.pause_overlay.visible, "fechadas, volta-se à pausa")
	hud.show_pause(false)
	hud.open_video()
	hud.open_credits()
	check(hud.credits_overlay.get_index() > hud.video_overlay.get_index(), "e os créditos por cima das opções")
	hud.credits_overlay.hide()
	hud.close_video()
	game.return_to_menu()
	await process_frame
	# O hangar: o robô, as setas, voltar, EQUIPAR e o menu. O nome só na ficha.
	hud.open_skins()
	await process_frame
	var keys: Array = hud.skins_panel.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree())
	check(keys.size() == 5, "o hangar tem só cinco teclas: %d" % keys.size())
	var words: Array = hud.skins_panel.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree() and l.text != "")
	check(words.is_empty(), "e nenhum texto, nem o nome do robô")
	hud.open_hangar_sheet("info")
	check(hud.skin_name.is_visible_in_tree(), "o nome está na ficha")
	hud.close_skins()
	# A cor do jogo.
	hud.open_video()
	hud.show_options_tab(1)
	await process_frame
	check(UiKit.palette == "ambar" and hud.palette_row.get_child_count() == UiKit.PALETTES.size() + 1 and hud.palette_row.is_visible_in_tree(), "a cor do robô e seis cores fixas nas opções")
	for entry in UiKit.PALETTES:
		hud.choose_palette(entry.id)
		var play: StyleBoxFlat = hud.campaign_button.get_theme_stylebox("normal")
		check(play.bg_color.is_equal_approx(Color(String(entry.sun))) and hud.campaign_button.get_theme_color("font_color").is_equal_approx(Color(String(entry.ink)))
			and hud.video_overlay.color.is_equal_approx(Color(String(entry.night))), "%s: muda as teclas, as letras e o fundo na hora" % entry.id)
	var file := ConfigFile.new()
	check(file.load(UiKit.PALETTE_FILE) == OK and file.get_value("interface", "colour") == UiKit.PALETTES[-1].id, "e fica guardada")
	# A cor do robô: muda com ele; uma cor escolhida fica.
	var worn: int = game.skins.selected
	hud.choose_palette(UiKit.ROBOT)
	game.skins.selected = 20
	hud.refresh_home()
	check(UiKit.SUN.is_equal_approx(Color(UiKit.ROBOT_SUNS[20])) and UiKit.ROBOT_SUNS.size() == 24, "os menus vestem a cor do robô escolhido")
	hud.choose_palette("ambar")
	game.skins.selected = 5
	hud.refresh_home()
	check(UiKit.SUN.is_equal_approx(Color("f5b83d")), "uma cor escolhida nas opções fica, seja qual for o robô")
	game.skins.selected = worn
	hud.refresh_home()
	# A LOJA do menu inicial, entre HANGAR e OPÇÕES: compra-se e equipa-se antes de entrar no jogo.
	var row: Array = hud.hangar_key.get_parent().get_children()
	check(row == [hud.hangar_key, hud.shop_key, hud.options_key], "LOJA fica entre HANGAR e OPÇÕES")
	hud.close_video()
	game.power_shop.bricks = 5000
	game.power_shop.unlock_all = false
	game.power_shop.owned = game.power_shop.kit.slice(0, 2)
	hud.sync_powers(game.power_shop)
	hud.shop_key.pressed.emit()
	check(hud.powers_overlay.visible and hud.powers_wallet.text == "5000", "LOJA abre os poderes com o saldo")
	var fresh: int = range(hud.shop_entries().size()).filter(func(i): return not game.power_shop.is_owned(hud.shop_entries()[i].id))[0]
	hud.preview_power(fresh)
	hud.open_power_sheet()
	hud.power_buy.pressed.emit()
	hud.power_slot_buttons[1].pressed.emit()
	check(game.power_shop.is_owned(hud.shop_entries()[fresh].id) and game.power_shop.kit[1] == hud.shop_entries()[fresh].id, "compra-se e equipa-se antes da partida")
	hud.close_powers()
	hud.open_video()
	hud.close_video()
	# A luz, depois de descer e subir a qualidade: igual ao que era, de dia e nos mundos de noite, mesmo a meio de uma ultimate.
	for world in ["aurora", "cidade_negra"]:
		hud.map_chosen.emit(world)
		await process_frame
		game.change_video(60, 2, true, false, false)
		await create_timer(0.9).timeout
		var arena = game.arena
		var light := func() -> Array:
			var env: Environment = arena.presentation_environment
			return [env.ambient_light_energy, env.ambient_light_color, env.reflected_light_source, env.ambient_light_source, arena.key_light.light_energy, arena.secondary_light.light_energy, arena.secondary_light.visible]
		var was: Array = light.call()
		var sky: Sky = arena.presentation_environment.sky
		arena.hold_mood(5.0)
		for i in 60: arena.apply_mood(game.rules, 1.0 / 60.0)
		check(arena.key_light.light_energy < was[4] * 0.95, "%s: a ultimate escurece a arena" % world)
		for level in [0, 1, 2]:
			game.change_video(60, level, true, false, false)
		arena.mood_hold = 0.0
		check(light.call() == was, "%s: a luz fica como estava (%s, era %s)" % [world, light.call(), was])
		await create_timer(0.9).timeout
		check(arena.presentation_environment.sky != sky and arena.presentation_environment.sky != null, "%s: o céu que ilumina os robôs volta a ser feito" % world)
		game.return_to_menu()
		await process_frame
		hud.close_bosses()
	UiKit.use_palette(before)
	print("UI NOVA: %d falhas" % failures)
	quit(1 if failures > 0 else 0)
