extends SceneTree
## O mapa 3D de Voltara (scripts/ui/voltara_3d.gd, peças em art/voltara/): no PC e no S23 é o
## 3D em todos os aparelhos (leve no A15 e no 15C); cada passo e cada episódio tem o seu sítio; os toques levam
## aos capítulos e às listas dos bandos; a Temporada 2 é a noite com as arenas corrompidas; os
## sítios fechados ficam tapados por nuvens; o zoom e o arrasto param nos limites.

const Story = preload("res://scripts/story/story_script.gd")
const Map3D = preload("res://scripts/ui/voltara_3d.gd")

var failed := false

func _initialize():
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok and not failed:
		failed = true
		print("FAIL: ", what)

func run():
	check(Map3D.wanted(["mobile", "s23"]) and Map3D.wanted(["mobile", "a15"]) and Map3D.wanted(["mobile", "redmi15c"]) and Map3D.wanted(), "Todos os aparelhos têm o mapa 3D (é a entrada do jogo)")
	check(Map3D.detail(["mobile", "s23"]) == 2 and Map3D.detail(["windows"]) == 2, "S23 e PC com o pormenor todo")
	check(Map3D.detail(["mobile", "a15"]) == 1 and Map3D.detail(["mobile", "redmi15c"]) == 0, "A15 e 15C com o mapa leve")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var hud = game.hud
	game.configure_test_access(true)
	hud.story_lab = true
	game.open_bosses()
	await process_frame
	var map = hud.city_map
	check(map.get_script() == Map3D, "o HUD usa o mapa 3D no PC")
	check(map.arena_nodes.size() >= 19 and map.arena_nodes.keys().any(func(n): return String(n).ends_with("_noite")), "arenas e arenas da noite")
	# As versões compactas não incluem os pilotos retirados. Cada pedestal
	# que continua no mapa tem de ter a miniatura certa nas duas temporadas.
	for skin in Map3D.Skins.in_game:
		check(map.robot_meshes.has(skin), "miniatura do lutador %d" % skin)
	for period in ["dia", "noite"]:
		for key in map.data.amigos[period]:
			check(map.robot_meshes.has(int(key)), "miniatura do amigo %s de %s" % [key, period])
	check(map.ROAD.size() == Story.ORDER.size(), "um sítio por passo")
	for at in map.ROAD:
		check(at != Vector3.ZERO, "o passo tem sítio")
	for i in range(Story.ORDER.size(), map.entries.size()):
		check(map.rival_at.has(i), "o episódio %d tem sítio" % i)
	for band in map.pins:
		check(map.BRANCHES.has(band), "o bando %s tem sítio" % band)
	# Tocar num bando abre a lista; tocar num passo abre o cartão da batalha.
	map.set_lens("historia")
	for band in map.active:
		map.choose(map.point(map.BRANCHES[band]))
		check(is_instance_valid(map.menu), "lista do bando " + band)
		map.close_list()
		break
	map.choose(map.point(map.head(map.ROAD[0])))
	check(map.spot_open.get("step", -1) == 0 and map.spot_card.visible, "tocar no primeiro passo abre o cartão dele")
	map.close_spot()
	map.close_list()
	if hud.story_talk_running():
		hud.story_talk.close(true)
	await process_frame
	# A Temporada 2: noite, arenas corrompidas e os mesmos sítios dos passos.
	hud.show_bosses_tab(true)
	check(map.hard and float(map.baked.get_shader_parameter("night")) == 1.0, "noite na Temporada 2")
	check(map.arena_nodes["arena_oficina_noite"].visible and not map.arena_nodes["arena_oficina"].visible, "arena corrompida à noite")
	check(map.active.is_empty() and map.pins.is_empty(), "sem missões na Temporada 2")
	hud.show_bosses_tab(false)
	check(not map.arena_nodes["arena_oficina_noite"].visible and map.arena_nodes["arena_oficina"].visible, "arena de dia")
	# Sítios fechados: só o primeiro passo aberto; o seguinte em silhueta, o resto debaixo de nuvens.
	var locked: Array = []
	for i in map.entries.size():
		var e: Dictionary = map.entries[i].duplicate()
		e.open = i == 0
		e.passed = false
		e.beaten = false
		locked.append(e)
	map.setup(hud, locked, false)
	var fog: int = map.fog_count()
	var shadow := 0
	for node in map.pin_root.get_children():
		if node is MeshInstance3D and node.material_override == map.dark:
			shadow += 1
	check(shadow == 1, "o próximo passo em silhueta")
	check(fog >= 3 * (Story.ORDER.size() - 2), "nuvens nos passos fechados")
	check(map.active.is_empty(), "sem os fillers não há bandos no mapa, nem nuvens por cima deles")
	# Zoom e arrasto nos limites.
	map.magnify(map.size / 2, 1000.0)
	check(is_equal_approx(map.zoom, 1.0), "zoom máximo")
	map.magnify(map.size / 2, 0.0001)
	check(is_equal_approx(map.zoom, 0.0), "zoom mínimo")
	map.focus = Vector2(9000, -9000)
	map.sync()
	check(absf(map.focus.x) <= 600.0 and absf(map.focus.y) <= 600.0, "arrasto pára no limite")
	if not failed:
		print("VOLTARA_3D_PASS ", map.ROAD.size(), " passos, ", map.rival_at.size(), " rivais, ", map.arena_nodes.size(), " arenas")
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)
