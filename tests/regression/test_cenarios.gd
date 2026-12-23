extends SceneTree
## Cada personagem no seu mundo (cenario.gd e cenas/*.gd): todos têm um, é o mesmo no hangar e no lobby, as mãos chegam ao
## que agarram, um dedo no robô solta-o da cena, e quando começa uma partida a arena volta a ser a arena.
const Robots = preload("res://scripts/presentation/robots.gd")
const Motion = preload("res://scripts/presentation/robot_motion.gd")
const Cenario = preload("res://scripts/presentation/cenario.gd")
const STEP := 0.1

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

func run() -> void:
	Robots.force_new = Robots.NEW_ROBOTS.values()
	root.size = Vector2i(1080, 2340)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await frames(4)
	var hud = game.hud
	game.skins.unlock_all = true
	hud.open_skins()
	await frames(2)
	# Os doze de origem têm cada um o seu; os corrompidos têm o do robô que foram; a equipa do sol está no templo.
	var seen: Dictionary = {}
	for skin in 12:
		seen[Cenario.of(skin)] = true
	check(seen.size() == 12 and not seen.has(""), "doze personagens, doze mundos diferentes: %s" % ", ".join(seen.keys()))
	check(range(24).all(func(s): return Cenario.of(s) != ""), "os vinte e quatro robôs têm um mundo")
	check(Cenario.of(22) == "templo" and Cenario.of(23) == "templo", "o BIT DE ELITE e o MAGNUS IMPERADOR estão no templo do sol")
	# A viver lá dentro: 29 segundos de cada um.
	for skin in 24:
		hud.open_skin_detail(skin)
		var set = hud.viewer_set
		var mover = Motion.of(hud.viewer_pilot.get_node("Body"))
		var worst := 0.0
		var when := ""
		var broken := ""
		var most := 0.0
		for i in int(29.0 / STEP):
			hud.viewer_idle = 9.0
			hud.animate_viewer(STEP)
			most = maxf(most, set.weight)
			for side in 2:
				if mover.miss[side] > worst:
					worst = mover.miss[side]
					when = "a %s aos %.1f s" % ["esquerda" if side == 0 else "direita", set.act_t]
			for key in set.parts:
				if not (set.parts[key] as Node3D).transform.is_finite():
					broken = key
		check(set is Cenario and set.id == Cenario.of(skin) and most >= 1.0 and broken == "", "piloto %d vive em %s, com %d peças a mexer%s" % [skin, set.id, set.parts.size() - 1, "" if broken == "" else " (partiu-se: %s)" % broken])
		check(worst < 0.07, "piloto %d: as mãos chegam ao que agarram (faltam %d mm no pior%s)" % [skin, roundi(maxf(worst, 0.0) * 1000.0), "" if when == "" else ": " + when])
		check((float(set.mat.get_shader_parameter("corrompido")) > 0.5) == (skin >= 12 and skin <= 21), "piloto %d: %s" % [skin, "às escuras, com o néon dele" if skin >= 12 and skin <= 21 else "à luz do dia dele"])
		check(not hud.viewer_pilot.get_node("TeamRing").visible, "piloto %d: sem o anel da equipa no chão" % skin)
	# Um dedo no robô (ou um movimento da lista) solta-o da cena; parado, volta a ela.
	hud.open_skin_detail(3)
	for i in 40:
		hud.viewer_idle = 9.0
		hud.animate_viewer(STEP)
	var body: Node3D = hud.viewer_pilot.get_node("Body")
	check(hud.viewer_set.weight == 1.0 and Motion.of(body).stage.is_valid(), "sozinho, está na cena")
	for i in 12:
		hud.viewer_idle = 0.0
		hud.animate_viewer(STEP)
	check(hud.viewer_set.weight == 0.0 and not Motion.of(body).stage.is_valid(), "com um dedo em cima, larga tudo")
	# Equipado, vai com o mundo dele para o lobby.
	game.skins.selected = 3
	hud.close_skins()
	game.refresh_showroom()
	await frames(3)
	var arena = game.arena
	check(is_instance_valid(arena.home) and arena.home.id == "estufa" and arena.home.visible, "equipado, o BROTO leva a estufa para o lobby")
	check(arena.air_node.environment == arena.home.env and not arena.key_light.visible, "com o ar e a luz de lá")
	arena.showroom_idle = 9.0
	for i in 40:
		arena.animate_showroom(STEP)
	check(arena.home.weight == 1.0, "e no lobby também rega as plantas")
	arena.show_home(false)
	check(arena.air_node.environment == arena.presentation_environment and arena.key_light.visible and not arena.home.visible, "fora do lobby, a arena volta à sua luz")
	game.queue_free()
	await frames(2)
	print("CENARIOS OK" if failures == 0 else "CENARIOS: %d falhas" % failures)
	quit(failures)
