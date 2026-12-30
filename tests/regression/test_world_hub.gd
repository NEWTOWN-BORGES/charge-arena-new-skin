extends SceneTree
## O mapa de Voltara é a entrada do jogo: o menu inicial tem só JOGAR, HANGAR, LOJA e OPÇÕES; JOGAR
## abre o mapa em ecrã inteiro e cada sítio do mapa joga o seu modo (e no fim volta ao mapa).

const Lobby = preload("res://scripts/ui/lobby.gd")
const Map3D = preload("res://scripts/ui/voltara_3d.gd")
var failures := 0

## Nos telemóveis: o mapa carrega por partes com um véu e a rede de segurança. Se da outra vez
## prendeu (o sinal ficou no disco), abre o 2D.
func check_guard(game) -> void:
	var guard = game.hud.MapGuard
	Engine.set_meta("voltara_guard", true)
	for stuck in [false, true]:
		guard.clear()
		if stuck:
			guard.arm()
		if game.hud.bosses_overlay != null:
			game.hud.bosses_overlay.free()
			game.hud.bosses_overlay = null
		game.open_bosses()
		check(game.hud.map_loading, "O mapa carrega por partes")
		for k in 3000:
			await process_frame
			if not game.hud.map_loading:
				break
		check(game.hud.bosses_overlay != null and game.hud.bosses_overlay.visible, "O mapa abre depois de carregar")
		check(("spots" in game.hud.city_map) != stuck, "Preso da outra vez: 2D; senão 3D")
		for k in 30:
			await process_frame
		check(not guard.tripped(), "O mapa desenhou-se: o sinal sai")
	Engine.remove_meta("voltara_guard")

func check(ok: bool, what: String) -> void:
	if ok:
		print("PASS: ", what)
	else:
		failures += 1
		push_error("FAIL: " + what)

func _initialize() -> void:
	call_deferred("run")

func spot_for(map, mode: String, arg: String = "") -> Dictionary:
	for spot in map.spots:
		if spot.modo == mode and (arg == "" or String(spot.get("arg", "")) == arg):
			return spot
	return {}

func run() -> void:
	root.size = Vector2i(720, 1560)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var hud = game.hud
	if hud.privacy_prompt_open():
		hud.answer_privacy(false)
	game.game_settings.tutorial_lobby = true
	if hud.tutorial_running():
		hud.tutorial.close(true)
	game.configure_test_access(true)
	await process_frame
	# O menu inicial.
	var keys = hud.menu.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree())
	check(keys.size() == 4 and keys.has(hud.shop_key) and keys.has(hud.campaign_button) and keys.has(hud.hangar_key) and keys.has(hud.options_key), "O menu inicial tem só JOGAR, HANGAR, LOJA e OPÇÕES")
	hud.options_key.pressed.emit()
	check(hud.video_overlay.visible, "OPÇÕES abre as opções")
	hud.close_video()
	hud.hangar_key.pressed.emit()
	check(hud.skins_overlay.visible, "HANGAR abre o hangar")
	hud.close_skins()
	# JOGAR: o mapa em ecrã inteiro.
	hud.campaign_button.pressed.emit()
	await process_frame
	await process_frame
	var map = hud.city_map
	check(hud.bosses_overlay.visible and map.get_global_rect().size.is_equal_approx(hud.size), "JOGAR abre o mapa no ecrã todo")
	check(hud.hub_bar.is_visible_in_tree() and hud.hub_bar.get_child_count() == 4 and not hud.hub_drawer.visible, "Em baixo, no mapa: voltar, MODOS, HISTÓRIA e o menu")
	hud.hub_more.pressed.emit()
	check(hud.hub_drawer.is_visible_in_tree() and hud.hub_season.is_visible_in_tree() and hud.hub_drawer.get_child_count() == 3, "O menu abre a temporada, a loja (com os tijolos) e os capítulos")
	hud.hub_more.pressed.emit()
	check(not hud.hub_drawer.visible, "Outro toque fecha")
	# O mapa desenha-se nos píxeis do ecrã, e não nos 720 dos menus.
	var pixels: Vector2 = hud.size * hud.get_viewport().get_final_transform().get_scale().x
	check(Vector2(map.view.size).distance_to(pixels) < 3.0 and map.point(Vector3(map.focus.x, map.ground_y(map.focus.x, map.focus.y), map.focus.y)).distance_to(hud.size * 0.5) < 6.0, "O mapa é nítido e o meio continua a meio (%s)" % map.view.size)
	# Os botões por cima do mapa não se tapam nem saem do ecrã.
	hud.layout_bosses()
	await process_frame
	await process_frame
	hud.layout_bosses()
	var screen: Rect2 = hud.bosses_overlay.get_global_rect().grow(1.0)
	hud.open_hub_drawer(true)
	await process_frame
	check(not hud.hub_bar.get_global_rect().intersects(hud.hub_drawer.get_global_rect()), "A gaveta não tapa a barra do mapa")
	check(screen.encloses(hud.hub_bar.get_global_rect()) and screen.encloses(hud.hub_drawer.get_global_rect()), "A barra e a gaveta cabem no ecrã")
	hud.leave_map()
	check(hud.bosses_overlay.visible and not hud.hub_drawer.visible, "Voltar fecha primeiro a gaveta")
	# A marca para onde se olha (a do meio do ecrã) cresce e acende; a do cartão aberto também.
	hud.set_hub_lens("modos")
	if map.glide_tween != null:
		map.glide_tween.kill()
	var stadium := spot_for(map, "ranked")
	map.zoom = 0.5
	map.focus = Vector2(stadium.pos.x, stadium.pos.z + 30.0)
	map.sync()
	for i in 12: await process_frame
	check(map.lit_spot() == map.spots.find(stadium), "A marca no meio do ecrã é a que se destaca")
	map.open_spot(spot_for(map, "pvp"), 0.0)
	check(map.lit_spot() == map.spots.find(spot_for(map, "pvp")), "Com um cartão aberto, destaca-se a marca dele")
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(map.spot_open.is_empty() and hud.bosses_overlay.visible, "Voltar (também o do telemóvel) fecha primeiro o cartão")
	# Aberto o cartão, a marca fica à vista por cima dele, também a da arena no alto da torre.
	for spot in map.spots:
		map.open_spot(spot, 0.0)
		for i in 3: await process_frame
		var tip: Vector2 = map.point(spot.pos + Vector3(0, 10, 0))
		check(tip.x > 60.0 and tip.x < map.size.x - 60.0 and tip.y > 220.0 and tip.y < map.spot_card.position.y, "%s: a marca vê-se por cima do cartão (%s)" % [spot.nome, tip])
	hud.leave_map()
	# As montanhas de fora não são maiores do que as do mapa.
	var ring = map.world.find_child("mundo", false, false)
	check(ring != null, "O mundo à volta da ilha está no mapa")
	if ring != null:
		var tallest := 0.0
		for node in ring.find_children("*", "MeshInstance3D", true, false):
			tallest = maxf(tallest, node.mesh.get_aabb().end.y)
		check(tallest > 100.0 and tallest <= Array(map.heights).max() + 15.0, "Os picos de fora têm a altura dos do mapa (%.0f m)" % tallest)
	# MODOS e HISTÓRIA à parte, com as setas nas bordas.
	check(hud.hub_view_keys.size() == 2 and hud.hub_arrows.size() == 2, "O mapa tem MODOS, HISTÓRIA e as duas setas")
	var arrows: Array = hud.hub_arrows.map(func(a): return Rect2(a.position, a.size))
	check(hud.hub_arrows.all(func(a): return a.look == "edge") and arrows.all(func(r): return r.size.x >= 60.0 and r.size.y >= 100.0) and arrows[0].position.x == 0.0 and is_equal_approx(arrows[1].end.x, hud.size.x), "As setas são placas presas às duas bordas do ecrã (%s)" % str(arrows))
	hud.set_hub_lens("modos")
	check(not map.pin_root.visible, "Em MODOS não se veem os rivais da História")
	var seen := {}
	for k in map.spots.size():
		hud.hub_arrows[1].pressed.emit()
		seen[map.spot_open.nome] = true
	check(seen.size() == map.spots.size(), "A seta da direita passa por todos os sítios de jogo")
	var last: String = map.spot_open.nome
	hud.hub_arrows[1].pressed.emit()
	hud.hub_arrows[0].pressed.emit()
	check(map.spot_open.nome == last, "A seta da esquerda volta atrás")
	hud.set_hub_lens("historia")
	check(map.pin_root.visible and map.stops().size() >= 1, "Em HISTÓRIA estão as batalhas abertas")
	hud.hub_arrows[1].pressed.emit()
	check(map.spot_open.modo == "story_step" and int(map.spot_open.step) == map.current, "A primeira seta da História abre a batalha em que se vai")
	# O cartão: o rival à frente da arena dele, por cima do nome; as setas ficam livres por cima do cartão.
	for i in 240:
		await process_frame
		if map.rival_stage.fighter != null and map.rival_stage.scene != null: break
	check(map.rival_stage.visible and not map.spot_picture.visible and not map.spot_title.visible, "Na História manda a imagem do rival, com as palavras por cima")
	check(map.rival_stage.fighter != null and map.rival_stage.fighter.resource_path.ends_with("cast_%d.png" % int(map.entries[map.current].skin)) and map.rival_stage.scene != null, "O cartão tem o rival e a arena dele")
	check(map.rival_stage.beaten.size() == map.ROAD.size() and map.rival_stage.number == map.current + 1, "e a linha das onze batalhas")
	check(hud.hub_arrows.all(func(a): return a.position.y + a.size.y < map.spot_card.position.y), "O cartão não tapa as setas")
	map.close_spot()
	check(map.rival_stage.fighter == null and map.rival_stage.scene == null, "Fechado, larga as imagens")
	# As marcas das batalhas: do alto veem-se as onze; tocar numa aberta abre o cartão dela.
	map.overview()
	for i in 12: await process_frame
	check(map.face_box.size() == map.ROAD.size() and map.face_box.values().all(func(b): return Rect2(Vector2.ZERO, map.size).encloses(b)), "Do alto veem-se as onze batalhas (%d)" % map.face_box.size())
	map.choose((map.face_box[map.current] as Rect2).get_center())
	check(map.spot_open.get("step", -1) == map.current and map.lit_face() == map.current, "Tocar na cara de um rival abre o cartão dele, e a marca acende-se")
	var shut: Array = range(map.ROAD.size()).filter(func(i): return not map.entries[i].open)
	if not shut.is_empty():
		map.close_spot()
		map.choose((map.face_box[shut.back()] as Rect2).get_center())
		check(map.spot_open.is_empty(), "Uma batalha fechada não se abre")
	for lab in [false, true]:
		hud.story_can_skip = lab
		map.pick(map.current)
		check(map.spot_skip.visible == lab, "SALTAR BATALHA só no LAB")
	# As placas nunca se tapam, em nenhuma das vistas nem zooms.
	for lens in ["modos", "historia"]:
		hud.set_hub_lens(lens)
		for z in [0.0, 0.22, 0.5, 0.7]:
			map.zoom = z
			map.focus = Vector2(60, -100)
			map.sync()
			await process_frame
			await process_frame
			var clash := 0
			for a in map.taken.size():
				for b in range(a + 1, map.taken.size()):
					# Só as placas e os nomes (24 e 18 de altura): as insígnias já se afastam entre si.
					if map.taken[a].size.y in [24.0, 18.0] and map.taken[b].size.y in [24.0, 18.0] and map.taken[a].intersects(map.taken[b]):
						clash += 1
			check(clash == 0, "%s, zoom %.2f: nenhuma placa tapa outra (%d)" % [lens, z, clash])
	# Uma lista assenta na barra, sem a tapar, e o voltar fecha-a.
	check(map.active.is_empty() and map.entries.size() == map.ROAD.size(), "Só as onze batalhas da História: os episódios dos fillers saíram com eles")
	var rows: VBoxContainer = map.open_list("CAPÍTULOS", "")
	for i in 30: rows.add_child(hud.make_button("%02d" % i, false))
	for i in 3: await process_frame
	var sheet: Rect2 = map.menu.get_global_rect()
	var bar: Rect2 = hud.hub_bar.get_global_rect()
	check(sheet.position.y >= 0.0 and sheet.end.y <= bar.position.y + 1.0 and sheet.size.x > 300.0, "A lista cabe entre o topo e a barra")
	check(not hud.hub_arrows[0].visible, "Com uma lista aberta, as setas saem da frente")
	hud.leave_map()
	check(hud.hub_arrows[0].visible and hud.bosses_overlay.visible, "Voltar fecha a lista e as setas voltam")
	hud.set_hub_lens("modos")
	# Um sítio para cada modo e um para cada arena.
	var modes := {}
	for spot in map.spots:
		modes[spot.modo] = int(modes.get(spot.modo, 0)) + 1
	check(modes == {"quick": 1, "ranked": 1, "pvp": 1, "marathon": 1, "tatico": 1, "luta": 1, "arena": 12}, "Cada modo tem um sítio no mapa, e cada arena também: %s" % str(modes))
	# Em MODOS só se veem as miniaturas das arenas que se jogam; na HISTÓRIA o mapa é o de sempre.
	var minis := func(): return map.arena_nodes.keys().filter(func(n): return map.arena_nodes[n].visible and not String(n).ends_with("_noite"))
	check(["arena_aurora", "arena_cidade", "arena_terra", "arena_jardim"].all(func(n): return not minis.call().has(n)) and minis.call().has("arena_recife"), "Em MODOS, as arenas antigas não se veem no mapa")
	hud.set_hub_lens("historia")
	check(minis.call().has("arena_cidade") and minis.call().has("arena_recife"), "Na HISTÓRIA o mapa não mudou")
	hud.set_hub_lens("modos")
	# Ao abrir em MODOS veem-se todos os sítios, com o JOGO RÁPIDO aceso.
	map.overview()
	for i in 12: await process_frame
	check(map.badge_box.size() == map.spots.size() and map.badge_box.values().all(func(b): return Rect2(Vector2.ZERO, map.size).encloses(b)), "Do alto veem-se todos os sítios (%d de %d)" % [map.badge_box.size(), map.spots.size()])
	check(map.spots[map.lit_spot()].modo == "quick", "e o JOGO RÁPIDO está ao meio, aceso")
	# O MATA-MATA, as ARENAS, a ARENA DE TESTE e os modos de 3 e de 5 contra 5 (Castle Siege) saíram do jogo; os
	# sítios deles ficam na cidade.
	var listed: Array = Lobby.MODES.map(func(m): return m.id)
	check(listed == ["ranked", "quick", "bosses", "marathon", "pvp", "tatico", "luta"], "Os modos do jogo: %s" % str(listed))
	check(["Ferro-Velho", "Universidade de Voltara"].all(func(name): return map.data.lugares.any(func(p): return p.nome == name) and not map.spot_names.has(name)), "O Ferro-Velho e a Universidade são lugares da cidade, sem modo")
	check(map.spot_card == null or map.spot_card.find_children("*", "Button", true, false).all(func(b): return b.text != "ARENA LIVRE"), "O cartão já não tem jogo livre")
	check(map.ROAD.size() == 11, "A HISTÓRIA tem os seus passos no mapa")
	# Tocar num sítio abre o cartão com JOGAR.
	map.open_spot(spot_for(map, "ranked"))
	check(map.spot_card.visible and map.spot_mode.text == tr("RANQUEADA"), "Tocar no Estádio abre o cartão da RANQUEADA")
	map.close_spot()
	# Ranqueada e PvP: os seus ecrãs.
	hud.open_bosses(hud.bosses_entries)
	hud.play_place(spot_for(map, "pvp"))
	check(hud.pvp_overlay.visible and not hud.bosses_overlay.visible, "A Praça do Sol abre o PvP")
	hud.close_pvp()
	# Jogo rápido e maratona: partidas, e no fim de volta ao mapa.
	for mode in ["quick", "marathon"]:
		game.open_bosses()
		await process_frame
		hud.play_place(spot_for(map, mode))
		await process_frame
		check(game.mode == "pve" and not hud.bosses_overlay.visible, "O sítio de %s começa a partida" % mode)
		game.return_to_menu()
		await process_frame
		await process_frame
		check(hud.bosses_overlay.visible and not Engine.has_meta("voltara_volta"), "No fim de %s o jogo volta ao mapa" % mode)
	# Tocar numa arena: o cartão dela. À noite, joga-se às escuras.
	hud.show_bosses_tab(true)
	map.open_spot(spot_for(map, "arena", "recife"), 0.0)
	check(map.spot_title.text == tr("Recife dos Ganchos").to_upper() and map.spot_mode.text.ends_with("GANCHO") and map.rival_stage.visible and not map.spot_picture.visible, "O cartão do Recife diz de quem é a arena e mostra-o")
	for i in 240:
		await process_frame
		if map.rival_stage.fighter != null and map.rival_stage.scene != null: break
	check(map.rival_stage.scene != null and map.rival_stage.scene.resource_path.ends_with("arena_s2_9.png") and map.rival_stage.fighter.resource_path.ends_with("cast_20.png"), "na Temporada 2, o GANCHO NEGRO à frente do recife às escuras")
	check(map.rival_stage.place == tr("GANCHO NEGRO") and map.rival_stage.beaten.is_empty(), "com o nome dele, sem a linha das batalhas")
	hud.play_place(spot_for(map, "arena", "recife"))
	await process_frame
	check(game.mode == "pve" and game.arena.map.id == "recife" and game.arena.theme.has("corrupted"), "Na Temporada 2 o recife joga-se às escuras, no néon dele")
	game.return_to_menu()
	await process_frame
	await process_frame
	hud.show_bosses_tab(false)
	hud.close_bosses()
	# Todos os aparelhos têm o mapa 3D (o A15 e o 15C numa versão leve).
	check(Map3D.wanted(["mobile"]) and Map3D.wanted(["mobile", "s23"]), "O mapa 3D vai para todos os telemóveis")
	await check_guard(game)
	game.queue_free()
	await process_frame
	await create_timer(0.5).timeout
	print("WORLD_HUB failures=", failures)
	quit(failures)
