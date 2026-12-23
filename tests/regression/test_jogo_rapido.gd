extends SceneTree
## Só as doze arenas novas. O JOGO RÁPIDO sorteia uma (as doze antes de repetir, também depois de fechar o jogo); para jogar
## numa em especial vai-se ao sítio dela no mapa; e nada no jogo abre uma arena antiga.
const Campaign = preload("res://scripts/progression/campaign.gd")
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const Rules = preload("res://scripts/gameplay/arena_rules.gd")
const Story = preload("res://scripts/story/story_script.gd")
const BAG := "user://teste_sorteio.cfg"
var failed := 0

func check(ok: bool, what: String) -> void:
	if ok: print("ok  ", what)
	else:
		failed += 1
		push_error("FAIL: " + what)

## Uma arena nova, e com o ringue para que foi feita.
func fits(map: Dictionary) -> bool:
	var place: String = ArenaTheme.id_for(map)
	return Campaign.ARENAS.has(place) and ArenaTheme.baked(place) and Campaign.arena_level(place).map.outline == map.outline

func _initialize() -> void: call_deferred("run")

func run() -> void:
	# O sorteio.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BAG))
	var drawn: Array = []
	for i in 36: drawn.append(Campaign.next_arena(BAG))
	for round_ in 3:
		var once := {}
		for id in drawn.slice(round_ * 12, round_ * 12 + 12): once[id] = true
		check(once.size() == 12, "volta %d do sorteio: as doze arenas, uma vez cada (%d)" % [round_ + 1, once.size()])
	check(range(1, drawn.size()).all(func(i): return drawn[i] != drawn[i - 1]), "nunca a mesma arena duas vezes seguidas")
	check(drawn.slice(0, 12) != drawn.slice(12, 24), "e a ordem muda de volta para volta")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BAG))
	# As arenas: as doze, cada uma com o seu dono, o seu ringue e as suas imagens.
	check(Array(Campaign.ARENAS) == Array(ArenaTheme.WORLDS), "as arenas do jogo são as que têm um mundo feito para elas")
	var owners := {}
	for id in Campaign.ARENAS: owners[Campaign.owner_of(id)] = true
	check(owners.size() == 12, "cada uma é de um robô diferente (%d)" % owners.size())
	for id in Campaign.ARENAS:
		var map: Dictionary = Campaign.quick_map(id)
		check(map.id == id and map.bricks == Campaign.arena_level(id).map.bricks and map.obstacles == Campaign.arena_level(id).map.obstacles and not map.has("corrupted"), "%s: joga-se com os tijolos e os obstáculos dela" % id)
	# Nada do jogo se joga fora delas.
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var hud = game.hud
	if hud.privacy_prompt_open(): hud.answer_privacy(false)
	game.game_settings.tutorial_lobby = true
	game.game_settings.tutorial_match = true
	game.configure_test_access(true)
	check(fits(game.arena.map), "o menu inicial abre numa arena nova (%s)" % ArenaTheme.id_for(game.arena.map))
	var maps: Array = [Rules.default_map(), Rules.tower_map(), Rules.pvp_map()]
	for level in Campaign.LEVELS: maps.append(level.map)
	for hard in [false, true]:
		for boss in (Story.ORDER_HARD if hard else Story.ORDER): maps.append(game.story_map(boss, hard))
	for map in maps: check(fits(map), "%s joga-se em %s" % [map.id, ArenaTheme.id_for(map)])
	for id in Campaign.ARENAS:
		for night in [false, true]: check(ResourceLoader.exists(hud.arena_scene(id, night)), "%s: imagem grande %s" % [id, "de noite" if night else "de dia"])
	# Do mapa: o JOGO RÁPIDO vai sorteando; cada arena joga-se no sítio dela, de dia e na Temporada 2.
	game.open_bosses()
	await process_frame
	var map3d = hud.city_map
	hud.set_hub_lens("modos")
	var quick: Dictionary = map3d.spots.filter(func(s): return s.modo == "quick")[0]
	var seen: Array = []
	hud.play_place(quick)
	await process_frame
	for i in 5:
		check(game.mode == "pve" and Campaign.ARENAS.has(String(game.arena.map.id)) and not hud.bosses_overlay.visible, "jogo rápido em %s" % game.arena.map.id)
		check(seen.is_empty() or seen.back() != game.arena.map.id, "outra partida, outra arena")
		seen.append(game.arena.map.id)
		game.rules.phase = "finished"
		game.replay()
		await process_frame
	game.return_to_menu()
	await process_frame
	await process_frame
	check(hud.bosses_overlay.visible and hud.hub_lens == "modos", "no fim volta ao mapa, em MODOS")
	for night in [false, true]:
		hud.show_bosses_tab(night)
		for spot in map3d.spots.filter(func(s): return s.modo == "arena"):
			hud.play_place(spot)
			await process_frame
			check(game.arena.map.id == spot.arg and game.arena.map.has("corrupted") == night, "%s: joga-se no sítio dela%s" % [spot.nome, ", às escuras" if night else ""])
			game.rules.phase = "finished"
			game.replay()
			await process_frame
			check(game.arena.map.id == spot.arg, "%s: e outra partida é na mesma arena" % spot.nome)
			game.return_to_menu()
			await process_frame
			await process_frame
	print("TEST PASSED" if failed == 0 else "TEST FAILED")
	quit(1 if failed > 0 else 0)
