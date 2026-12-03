extends SceneTree
const SiegeNet = preload("res://scripts/castle_siege/siege_net.gd")
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok:
		failures += 1
func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://net_cover_result.json"))
	var net = SiegeNet.ensure(self)
	check(net.host_room(), "anfitrião abre sala")
	net.set_room("tatico", false, "sobrecarga")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"), "-s", "res://tests/regression/net_cover_client.gd"])
	for i in 120:
		if net.connected:
			break
		await create_timer(0.25).timeout
	check(net.connected, "cliente ligado")
	if not net.connected:
		if OS.is_process_running(pid):
			OS.kill(pid)
		net.close()
		quit(1)
		return
	var cs = load("res://scenes/castle_siege/castle_siege.tscn").instantiate()
	root.add_child(cs)
	await create_timer(0.5).timeout
	net.set_pick(0, ["gancho", "bolha"], true)
	for i in 400:
		if cs.player != null and cs.loading == null:
			break
		await create_timer(0.25).timeout
	check(cs.player != null and cs.tactical_cover != null, "ambos entram no mapa tático")
	for b in cs.bots:
		b.active = false
	await create_timer(2.0).timeout
	cs.tactical_cover.set_intact(0, false)
	await create_timer(1.0).timeout
	cs.tactical_cover.set_intact(0, true)
	var spot: Vector3 = cs.nav.closest(Vector3(-20, 0, 0)) + Vector3.UP * 0.1
	cs.player.teleport(spot, 0)
	cs.abilities.begin_ultimate(cs.player, "sentries")
	for i in 200:
		if FileAccess.file_exists("user://net_cover_result.json"):
			break
		await create_timer(0.1).timeout
	var file := FileAccess.open("user://net_cover_result.json", FileAccess.READ)
	check(file != null, "cliente enviou resultado")
	if file != null:
		var data: Dictionary = JSON.parse_string(file.get_as_text())
		check(data.get("cover_down", false), "cliente vê cobertura cair")
		check(data.get("cover_up", false), "cliente vê cobertura reconstruída")
		check(data.get("sentry_seen", false), "cliente vê três sentinelas")
		check(data.get("sentry_dead", false), "cliente destrói uma sentinela pelo tiro")
		check(cs.abilities.sentries.all(func(s): return s.id != int(data.get("sentry_id", -1))), "anfitrião confirma a mesma destruição")
	if OS.is_process_running(pid):
		OS.kill(pid)
	net.close()
	print("FAILURES: %d" % failures)
	quit(1 if failures else 0)
