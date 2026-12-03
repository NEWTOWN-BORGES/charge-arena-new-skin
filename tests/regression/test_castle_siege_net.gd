extends SceneTree
## PvP na rede local, com dois Godot no mesmo computador: este é o anfitrião (P1, azul) e lança o
## P2 noutro processo (net_p2.gd), que se liga a 127.0.0.1. Confirma que os dois passam pela sala
## e entram na mesma partida 3v3; que o P2 anda no telemóvel dele e o anfitrião o segue; que os
## tiros do P2 partem tijolos azuis no anfitrião e o P2 os vê partidos; que a moeda chega ao P2;
## que uma abilidade pedida pelo P2 é lançada no anfitrião e volta para se ver; que a morte do P2
## e o renascer vêm do anfitrião; que o tempo é o mesmo; e que o fim chega aos dois.

const SiegeNet = preload("res://scripts/castle_siege/siege_net.gd")
const Config = preload("res://scripts/castle_siege/siege_config.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")

var failures := 0
var pid := -1

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok:
		failures += 1

func secs(t: float) -> void:
	await create_timer(t).timeout

func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://net_test_p2.json"))
	var net = SiegeNet.ensure(self)
	check(net.host_room(), "o anfitrião abre a sala")
	net.set_room("arena", false)
	pid = OS.create_process(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy", "--path",
		ProjectSettings.globalize_path("res://"), "-s", "res://tests/regression/net_p2.gd"])
	check(pid > 0, "o P2 arranca noutro processo")
	var t := 0.0
	while not net.connected and t < 30.0:
		await secs(0.25)
		t += 0.25
	check(net.connected, "o P2 liga-se à sala")
	var cs = load("res://scenes/castle_siege/castle_siege.tscn").instantiate()
	root.add_child(cs)
	await secs(0.5)
	net.set_pick(0, ["blast", "air"], true)
	t = 0.0
	while (cs.player == null or cs.loading != null) and t < 90.0:
		await secs(0.2)
		t += 0.2
	check(cs.player != null and cs.loading == null, "a partida da rede começa no anfitrião")
	check(cs.robots.size() == 6, "3 contra 3: 6 robôs (%d)" % cs.robots.size())
	var p2 = cs.robots[net.other_idx] if net.other_idx >= 0 else null
	check(p2 != null and bool(p2.remote) and int(p2.team) == Config.TEAM_RED, "o robô do P2 é vermelho e anda pela rede")
	check(cs.bots.size() == 4, "4 bots no anfitrião (%d)" % cs.bots.size())
	var chars := {}
	for e in cs.lineup:
		chars[SiegePowers.character_of(int(e.skin))] = true
	check(chars.size() == 6, "os 6 robôs são personagens diferentes (%d)" % chars.size())
	if p2 == null:
		_end()
		return
	cs.controls.feed = false
	# Os bots do anfitrião ficam parados: aqui só interessa a rede (na SOBRECARGA, os que guardam
	# o núcleo azul abatiam o P2 enquanto ele dispara contra o castelo e lança a abilidade).
	for b in cs.bots:
		b.active = false
	var start_pos: Vector3 = p2.global_position
	var coins0: int = int(p2.kit.coins)
	var blue = cs.castles[Config.TEAM_BLUE]
	var blue0: int = int(blue.alive_count)
	# O P2 anda e dispara (no processo dele); aqui vê-se o resultado.
	await secs(2.0)
	check(p2.global_position.distance_to(start_pos) > 1.0, "o anfitrião vê o P2 a andar (%.1f m)" % p2.global_position.distance_to(start_pos))
	await secs(4.5)
	var lost := 0
	for i in blue.count():
		lost += Config.BRICK_LIVES - int(blue.lives[i])
	check(lost > 0, "os tiros do P2 partem tijolos azuis no anfitrião (%d níveis)" % lost)
	check(int(p2.kit.coins) > coins0, "o P2 ganha moeda no anfitrião (%d → %d)" % [coins0, int(p2.kit.coins)])
	# O pedido do P2 chega quando ele lá chegar (os dois telemóveis não andam ao mesmo passo).
	var cd_t := 0.0
	while cd_t < 5.0 and not (float(p2.kit.cooldown[0]) > 0.0 or float(p2.kit.cooldown[1]) > 0.0):
		await secs(0.2)
		cd_t += 0.2
	check(float(p2.kit.cooldown[0]) > 0.0 or float(p2.kit.cooldown[1]) > 0.0, "a abilidade pedida pelo P2 foi lançada no anfitrião")
	# O arsenal na rede: a granada do P2 sai no anfitrião, a arma comprada conta, a carta também.
	var p2_gear := [0]
	cs.gear.spawned.connect(func(c, _k, _t, _id) -> void:
		if c == p2:
			p2_gear[0] += 1)
	p2.kit.card_offer = ["dano", "vida", "veloz"]
	await secs(4.5)
	check(String(p2.kit.weapon) == "rajada", "o P2 compra a rajada (e no anfitrião fica com ela)")
	check(p2_gear[0] > 0, "a granada do P2 sai no anfitrião")
	check((p2.kit.cards as Array).size() == 1, "a carta escolhida no P2 conta no anfitrião (%s)" % str(p2.kit.cards))
	await secs(1.2)
	# O anfitrião destrói o P2 (a morte é decidida aqui) e ele renasce na base.
	p2.shield = 0.0
	p2.take_damage(500.0, p2.global_position + Vector3(2, 1, 0), cs.player)
	check(not bool(p2.alive), "o P2 é destruído no anfitrião")
	await secs(Config.RESPAWN_TIME + 1.5)
	check(bool(p2.alive), "o P2 renasce no anfitrião")
	await secs(1.0)
	# SOBRECARGA: o anfitrião decide a Carga; o P2 recebe o estado e os acontecimentos.
	check(cs.overload != null and not bool(cs.overload.remote), "a sala joga a SOBRECARGA (o anfitrião decide a Carga)")
	if cs.overload != null:
		# Fora do castelo (lá dentro a Carga não entra).
		cs.player.teleport(cs.nav.closest(Vector3(-24.0, 0.0, 0.0)) + Vector3(0, 0.1, 0), cs.player.yaw)
		await secs(0.2)
		cs.overload.pick(cs.player)
		await secs(0.8)
		cs.overload.drop(cs.player, Vector3.UP * 2.0)
		await secs(0.8)
		cs.overload._boom(Config.TEAM_BLUE)
		await secs(0.4)
	var host_time: float = float(cs.time_left)
	var blue_at_end: int = int(blue.alive_count)
	cs._finish(Config.TEAM_BLUE)
	await secs(3.0)
	_end(host_time, blue_at_end)

func _end(host_time: float = -1.0, blue_at_end: int = -1) -> void:
	var t := 0.0
	while pid > 0 and OS.is_process_running(pid) and t < 20.0:
		await secs(0.25)
		t += 0.25
	if pid > 0 and OS.is_process_running(pid):
		OS.kill(pid)
	var f := FileAccess.open("user://net_test_p2.json", FileAccess.READ)
	check(f != null, "o P2 escreveu o que viu")
	if f != null:
		var p: Dictionary = JSON.parse_string(f.get_as_text())
		print("P2: ", p)
		check(bool(p.get("started", false)), "a partida começa no P2")
		check(String(p.get("map", "")) == "arena", "o P2 joga no mapa do anfitrião")
		check(int(p.get("robots", 0)) == 6 and int(p.get("puppets", 0)) == 5, "o P2 vê os 6 robôs (5 vindos da rede)")
		check(int(p.get("bots_here", -1)) == 0, "o P2 não corre bots (é o anfitrião que os move)")
		check(int(p.get("my_team", -1)) == Config.TEAM_RED, "o P2 joga nos vermelhos")
		check(float(p.get("walked", 0.0)) > 1.0, "o P2 anda no telemóvel dele")
		check(int(p.get("blue_lives_lost", 0)) > 0, "o P2 vê os tijolos azuis partidos pelo anfitrião")
		check(int(p.get("coins_after_shots", 0)) > SiegePowers.START_COINS, "a moeda do P2 chega-lhe do anfitrião (%d)" % int(p.get("coins_after_shots", 0)))
		check(bool(p.get("cast_asked", false)) and int(p.get("cast_seen", 0)) > 0, "a abilidade do P2 volta do anfitrião e vê-se")
		check(bool(p.get("bought", false)), "o P2 compra uma arma na loja dele")
		check(int(p.get("gear_seen", 0)) > 0, "o P2 vê a granada que atirou (voltou do anfitrião)")
		check(int(p.get("offer", 0)) == 3 and int(p.get("cards_after", 0)) == 1, "o P2 recebe as cartas do anfitrião e escolhe uma")
		check(bool(p.get("died", false)), "a morte do P2 chega-lhe do anfitrião")
		check(String(p.get("killer", "")) != "", "o P2 sabe quem o destruiu (%s)" % String(p.get("killer", "")))
		check(bool(p.get("respawned", false)) and float(p.get("health_after_respawn", 0.0)) >= Config.MAX_HEALTH - 0.1, "o P2 renasce com a vida toda")
		if host_time > 0.0:
			check(absf(float(p.get("time_left", 0.0)) - host_time) < 12.0, "o tempo do P2 é o do anfitrião (%.1f vs %.1f)" % [float(p.get("time_left", 0.0)), host_time])
		check(int(p.get("winner", -1)) == Config.TEAM_BLUE, "o fim chega ao P2 (ganham os azuis)")
		check(bool(p.get("overload", false)) and bool(p.get("overload_remote", false)), "no P2 a SOBRECARGA só mostra o que o anfitrião manda")
		var evs: Array = p.get("ov_events", [])
		check(evs.has("pick") and evs.has("drop"), "os acontecimentos da Carga chegam ao P2 (%s)" % str(evs))
		check(evs.has("boom"), "o P2 vê a explosão que derruba o portão azul")
		check(bool(p.get("ov_carried_seen", false)), "o P2 vê quem leva a Carga")
		if blue_at_end >= 0:
			check(int(p.get("blue_bricks_end", -1)) == blue_at_end, "no fim, os dois têm os mesmos tijolos azuis de pé (%d e %d)" % [int(p.get("blue_bricks_end", -1)), blue_at_end])
	print("FAILURES: %d" % failures)
	var n = SiegeNet.find(self)
	if n != null:
		n.close()
	quit(1 if failures > 0 else 0)
