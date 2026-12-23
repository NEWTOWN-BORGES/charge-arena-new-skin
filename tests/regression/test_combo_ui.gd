extends SceneTree
## Os combos à vista: o livro na LOJA (LEVAR, o que falta comprar, os que já fizeste), as fichas «combina com», o aro que se fecha
## no botão durante a partida, o CEDO/TARDE/PERFEITO, o letreiro e o que fica guardado. (As regras estão em test_combos.gd.)
const Combos = preload("res://scripts/gameplay/combos.gd")
const Powers = preload("res://scripts/gameplay/powers.gd")
const Rules = preload("res://scripts/gameplay/arena_rules.gd")
const SAVE := "user://teste_combos.cfg"
var failed := 0

func check(ok: bool, what: String) -> void:
	if ok: print("ok  ", what)
	else:
		failed += 1
		push_error("FAIL: " + what)

func _initialize() -> void: call_deferred("run")

func frames(n: int) -> void:
	for i in n: await process_frame

func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await frames(2)
	var hud = game.hud
	if hud.privacy_prompt_open(): hud.answer_privacy(false)
	game.game_settings.tutorial_lobby = true
	game.game_settings.tutorial_match = true
	game.power_shop.config_path = SAVE
	game.power_shop.owned = ["blast", "air", "ghost", "rapid", "magnet"]
	game.power_shop.kit = ["blast", "air"]
	game.power_shop.bricks = 0
	game.power_shop.combos_done = []
	game.power_shop.combos_perfect = []
	game.skins.selected = 1
	hud.sync_skins(game.skins)
	hud.sync_powers(game.power_shop)

	# ------------------------------------------------ a loja
	hud.open_powers()
	if hud.tutorial_running(): hud.tutorial.close(true)
	hud.set_power_filter(3)
	await frames(2)
	var book = hud.combo_book
	check(book.visible and not hud.shop_scroll.visible and book.rows.size() == Combos.LIST.size(), "o separador COMBOS mostra os %d" % Combos.LIST.size())
	check(book.how.is_visible_in_tree() and book.how.size.y > 100.0, "e em cima, como se fazem")
	check(hud.own_ultimate() == "volley", "o terceiro do kit é a ultimate do robô escolhido")
	book.pick(Combos.entry("ghost_rapid"))
	check(game.power_shop.kit == ["ghost", "rapid"], "LEVAR põe as duas metades na mochila (%s)" % [game.power_shop.kit])
	book.pick(Combos.entry("magnet_rapid"))
	check(game.power_shop.kit.has("magnet") and game.power_shop.kit.has("rapid"), "e troca-as quando se escolhe outro")
	var need: Dictionary = book.missing(Combos.entry("drone_laser"), game.power_shop, hud.own_ultimate())
	check(need.buy == ["drone", "laser"], "diz o que falta comprar")
	book.pick(Combos.entry("drone_laser"))
	await frames(1)
	check(hud.power_sheet.visible and String(hud.shop_entries()[hud.shop_index].id) == "drone", "e abre a folha da que falta")
	check(hud.partner_row.get_child_count() == Combos.with("drone").size(), "com as fichas do que ela combina")
	hud.close_power_sheet()
	check(book.missing(Combos.entry("thunder_emp"), game.power_shop, hud.own_ultimate()).robot == 7, "a ultimate de outro robô diz de quem é")
	hud.set_power_filter(0)
	check(hud.shop_scroll.visible and not book.visible, "e volta-se às abilidades")
	hud.close_powers()

	# ------------------------------------------------ a partida
	game.power_shop.kit = ["ghost", "rapid"]
	game.start_level(0)
	await frames(3)
	if game.get("intro") != null and is_instance_valid(game.intro): game.intro.hide()
	game.pve_paused = false
	game.pause_ai = true
	var rules = game.rules
	rules.phase = "play"
	rules.loadouts[0] = ["ghost", "rapid", "volley"]
	rules.powers[0].charge = [99, 99, 99]
	hud.update_match(rules, "")
	check(hud.combo_keys.all(func(k): return k.is_empty()), "sem nada usado, nenhum botão tem aro")
	var press := func(slot: int, off: float):
		var frame: Dictionary = rules.combo_beat(0, slot)
		if not frame.is_empty():
			if frame.chain: rules.powers[0].chain_at = rules.elapsed - frame.beat - off
			else: rules.powers[0].pressed[Combos.partner(frame.entry, rules.key_id(0, slot))] = rules.elapsed - frame.beat - off
		rules.events.clear()
		rules.activate_power(0, slot)
		game.play_events()
	press.call(0, 0.0)
	hud.update_match(rules, "")
	check(not hud.combo_keys[1].is_empty() and hud.combo_waiting(), "usada a primeira, o aro começa a fechar-se na segunda")
	press.call(1, 0.4)
	check(hud.timing_marks[1][0] == "TARDE" and not hud.combo_splash.visible and game.power_shop.combos_done.is_empty(), "fora de tempo: TARDE, e não há combo")
	rules.powers[0].cool = [0.0, 0.0, 0.0]
	rules.powers[0].rapid_time = 0.0
	rules.powers[0].combo = {}
	press.call(1, 0.0)
	check(hud.timing_marks[1][0] == "PERFEITO" and hud.combo_splash.visible and hud.combo_splash.title == "RAJADA FANTASMA", "no ponto: PERFEITO, e o nome do combo")
	check(game.power_shop.combos_done == ["ghost_rapid"] and game.power_shop.combos_perfect == ["ghost_rapid"], "e fica no livro, com a estrela")
	hud.update_match(rules, "")
	check(hud.combo_keys[2].get("chain", false), "a ultimate fica com um aro só dela")
	press.call(2, 0.0)
	check(hud.combo_splash.title == "COMBO X3" and hud.combo_splash.ids.size() == 3, "encadeada: COMBO X3")
	check(hud.tr(hud.combo_splash.title) != "", "com o nome escrito")
	# A arena não se queixa de nada disto durante uns segundos de jogo.
	for i in 90:
		rules.step(1.0 / 60, [{"move": Vector2.ZERO, "fire": true}, {"move": Vector2.ZERO, "fire": false}])
		game.play_events()
		game.arena.update_state(rules, 0, 1.0 / 60)
	await frames(3)
	# ------------------------------------------------ fica guardado
	check(game.power_shop.save_preferences() == OK, "guarda-se")
	var again = Powers.new()
	again.config_path = SAVE
	again.load_preferences()
	check(again.combos_done == ["ghost_rapid"] and again.combos_perfect == ["ghost_rapid"], "e volta igual")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("COMBO_UI_RESULT failures=", failed)
	game.queue_free()
	await frames(3)
	quit(1 if failed > 0 else 0)
