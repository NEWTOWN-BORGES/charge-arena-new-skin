extends SceneTree

const Net = preload("res://scripts/castle_siege/siege_net.gd")
const Match = preload("res://scenes/castle_siege/castle_siege.tscn")
var net
var game
var pid := -1

func _initialize() -> void:
	call_deferred("run")

func until(condition: Callable, seconds: int) -> bool:
	var deadline := Time.get_ticks_msec() + seconds * 1000
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await create_timer(0.1).timeout
	return false

func run() -> void:
	var guest := "--guest" in OS.get_cmdline_user_args()
	net = Net.ensure(self)
	if guest:
		net.join("127.0.0.1")
	else:
		if not net.host_room():
			await finish(false, "sala indisponível")
			return
		net.set_room("nexus", false, "sobrecarga", 8)
		pid = OS.create_process(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy",
			"--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/regression/test_nexus_lan.gd", "--", "--guest"])
	if not await until(func(): return net.connected, 20):
		await finish(false, "ligação")
		return
	game = Match.instantiate()
	root.add_child(game)
	await create_timer(0.6).timeout
	net.set_pick(3 if guest else 0, ["gancho", "bolha"], true)
	if not await until(func(): return game.player != null and game.loading == null and net.went, 70):
		await finish(false, "entrada na partida")
		return
	if game.map_id != "nexus" or game.nexus_minutes != 8:
		await finish(false, "mapa ou duração")
		return
	var ov = game.overload
	if guest:
		game.player.teleport(Vector3(0, 0.3, 35), 0)
		var acquired := await until(func(): return game.controls._has_nexus_map(), 16)
		var lost := await until(func(): return not game.controls._has_nexus_map(), 12)
		var opened := await until(func(): return not ov.site_alive[0][2] and game.nexus.gates.any(func(g): return g.team == 0 and g.site == 2 and g.open), 16)
		await finish(acquired and lost and opened and ov.station_index == 2, "portador, porta C e estação seguinte no cliente")
	else:
		for bot in game.bots:
			bot.active = false
		var peer = game.robots[net.other_idx]
		if not await until(func(): return peer.global_position.z > 30.0, 15):
			await finish(false, "posição recebida")
			return
		ov.pick(peer)
		await create_timer(1.0).timeout
		ov.drop(peer)
		ov.active_site = 2
		ov._boom(0)
		var ended := await until(func(): return not OS.is_process_running(pid), 38)
		await finish(ended and OS.get_process_exit_code(pid) == 0, "replicação NEXUS em dois processos")

func finish(ok: bool, label: String) -> void:
	if pid > 0 and OS.is_process_running(pid):
		OS.kill(pid)
	if game != null and game.nav != null:
		await game.nav.drain()
	net.close()
	print(("PASS: " if ok else "FAIL: ") + label)
	quit(0 if ok else 1)
