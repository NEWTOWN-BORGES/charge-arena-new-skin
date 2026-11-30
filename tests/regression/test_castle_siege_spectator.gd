extends SceneTree
## Castle Siege: o MODO ESPECTADOR. Seis bots jogam 3 contra 3 (nenhum é teu, todos personagens
## diferentes); a câmara do espectador é a que se vê e segue um robô de perto; as setas e o
## toque num robô mudam quem se segue; em AUTO, quando o seguido é destruído, a câmara passa
## para quem o destruiu; a lista de abates usa os nomes (não há "TU"); no fim diz quem ganhou.
## O ecrã de escolha tem o botão do MODO ESPECTADOR.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const SiegePick = preload("res://scripts/castle_siege/siege_pick.gd")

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
		await physics_frame
	await process_frame

func seconds(t: float) -> void:
	for i in int(ceil(t * Engine.physics_ticks_per_second)):
		await physics_frame
	await process_frame

func run() -> void:
	seed(5150)
	# O botão no ecrã de escolha.
	var pick = SiegePick.new()
	root.add_child(pick)
	await frames(2)
	var got := [false]
	pick.confirmed.connect(func(_skin: int, _picks: Array) -> void: got[0] = bool(pick.spectate))
	pick._act({"id": "spectate", "arg": null})
	check(got[0], "o ecrã de escolha tem o MODO ESPECTADOR")
	pick.queue_free()
	await frames(2)

	var cs = CastleSiege.new()
	cs.spectator = true
	cs.team_size = 3
	cs.open_shop_at_start = false
	root.add_child(cs)
	await frames(10)
	var blue: int = cs.robots.filter(func(r): return int(r.team) == Config.TEAM_BLUE).size()
	check(cs.robots.size() == 6 and blue == 3 and cs.bots.size() == 6, "seis bots, 3 contra 3 (%d robôs, %d azuis, %d bots)" % [cs.robots.size(), blue, cs.bots.size()])
	check(cs.robots.all(func(r): return not bool(r.is_local)), "nenhum robô é teu (todos jogam sozinhos)")
	var chars := {}
	for r in cs.robots:
		chars[SiegePowers.character_of(int(r.skin))] = true
	check(chars.size() == 6, "seis personagens diferentes (%d)" % chars.size())
	var spec = cs.spectate
	check(spec != null and spec.camera.current and cs.get_viewport().get_camera_3d() == spec.camera, "a câmara do espectador é a que se vê")
	await seconds(1.5)
	check(spec.target != null and spec.camera.global_position.distance_to(spec.target.global_position) < 9.0, "a câmara segue um robô de perto (%.1f m)" % spec.camera.global_position.distance_to(spec.target.global_position))
	var start: Array = cs.robots.map(func(r): return r.global_position)
	await seconds(5.0)
	var moved := 0
	for i in cs.robots.size():
		if (cs.robots[i].global_position as Vector3).distance_to(start[i]) > 3.0:
			moved += 1
	check(moved >= 4, "os bots jogam sozinhos (%d de 6 andaram)" % moved)
	# As setas e o toque num robô.
	var before = spec.target
	spec._act({"id": "next"})
	check(spec.target != before and not spec.auto, "a seta passa ao robô seguinte (e a câmara deixa de escolher sozinha)")
	var pick_r = cs.robots[4]
	spec._act({"id": "robot", "arg": pick_r})
	check(spec.target == pick_r, "tocar num robô segue-o")
	spec._act({"id": "view"})
	await seconds(1.5)
	check(spec.view == 1 and spec.camera.global_position.distance_to(pick_r.global_position) < 16.0, "VISTA: LONGE (%.1f m)" % spec.camera.global_position.distance_to(pick_r.global_position))
	spec._act({"id": "view"})
	spec._act({"id": "view"})
	# Em AUTO: o seguido é destruído e a câmara passa para quem o destruiu.
	spec._act({"id": "auto"})
	check(spec.auto, "AUTO volta a ligar")
	var victim = spec.target
	var killer = cs.robots.filter(func(r): return int(r.team) != int(victim.team) and bool(r.alive))[0]
	spec.follow(victim, true)
	victim.shield = 0.0
	victim.take_damage(999.0, victim.global_position + Vector3(1, 1, 0), killer)
	await seconds(2.2)
	check(not bool(victim.alive) or victim.killer == killer, "o seguido é destruído")
	check(spec.target == killer, "a câmara passa para quem o destruiu")
	check(cs.controls._feed.size() >= 1 and String(cs.controls._feed[0].a) != "TU" and String(cs.controls._feed[0].b) != "TU", "a lista de abates usa os nomes (não há TU)")
	cs._finish(Config.TEAM_RED)
	await seconds(0.5)
	check(cs.score.spectator and cs.winner == Config.TEAM_RED, "no fim diz que equipa ganhou")
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
