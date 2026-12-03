extends SceneTree
## SOBRECARGA (siege_overload.gd): apanhar a Carga a tocar, disparar com ela, o PASSAR que um
## colega apanha, largar ao morrer e ao ser puxado pelo gancho (fica para quem o lançou), voltar
## ao meio, ligar no núcleo inimigo, desligar no anel (e o cabo de guerra), o boom (fusível, muralha,
## empurrão e escudo), a vitória aos 3 fusíveis, o fim do tempo e a morte súbita, a Carga que não
## entra nos castelos, o último tijolo que não acaba a partida, e uma partida só de bots a jogar
## pelo objetivo.
const Config = preload("res://scripts/castle_siege/siege_config.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")
const SiegeOverload = preload("res://scripts/castle_siege/siege_overload.gd")
const SiegeControls = preload("res://scripts/castle_siege/siege_controls.gd")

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

func build(spectator: bool = false):
	var cs = CastleSiege.new()
	cs.team_size = 3
	cs.objective = "sobrecarga"
	cs.spectator = spectator
	cs.open_shop_at_start = false
	root.add_child(cs)
	cs.controls.process_mode = Node.PROCESS_MODE_DISABLED
	return cs

## Põe `r` em `pos`, parado, a olhar para `look`.
func place(r, pos: Vector3, look: Vector3 = Vector3.INF) -> void:
	var yaw: float = r.yaw
	if look != Vector3.INF:
		var d: Vector3 = look - pos
		yaw = atan2(-d.x, -d.z)
	r.teleport(pos, yaw)
	r.velocity = Vector3.ZERO

## Volta tudo ao princípio: a Carga no meio, ninguém a leva, nenhum núcleo ligado nem escudo.
func reset(cs) -> void:
	var ov = cs.overload
	for r in cs.robots:
		r.carrying = false
	ov.carrier = null
	ov.state = SiegeOverload.HOME
	ov.at = ov.home
	ov.velocity = Vector3.ZERO
	ov.plugged = -1
	ov.unplug = 0.0
	ov.timer = 0.0
	ov.shield = [0.0, 0.0]

func run() -> void:
	var cs = build()
	for b in cs.bots:
		b.active = false
	var ov = cs.overload
	var p = cs.player
	await seconds(1.2)
	var allies: Array = cs.robots.filter(func(r): return r != p and int(r.team) == Config.TEAM_BLUE)
	var enemies: Array = cs.robots.filter(func(r): return int(r.team) == Config.TEAM_RED)
	check(ov != null and cs.objective == "sobrecarga", "a SOBRECARGA está em jogo")
	check(is_equal_approx(cs.time_left, SiegeOverload.MATCH_TIME) or cs.time_left > SiegeOverload.MATCH_TIME - 3.0, "a partida tem 5 minutos (%.0f s)" % cs.time_left)
	check(ov.fuses == [3, 3] and ov.state == SiegeOverload.HOME, "3 fusíveis em cada núcleo e a Carga no meio")
	check(ov._snapped and absf(ov.home.x) < 6.0, "a Carga nasce no meio do mapa (%s)" % ov.home)
	for t in 2:
		var box: AABB = cs.footprints[t]
		var c: Vector3 = ov.cores[t]
		var inside: bool = c.x > box.position.x and c.x < box.end.x and c.z > box.position.z and c.z < box.end.z
		check(not inside and c.distance_to(cs.castles[t].front_point()) < 5.0, "o núcleo %d fica à frente do portão, fora da barreira (%s)" % [t, c])
		check(cs.nav.closest(c).distance_to(c) < 1.5, "chega-se ao núcleo %d a andar" % t)
	check(cs.nav.closest(ov.home - Vector3(0, SiegeOverload.HOVER, 0)).distance_to(ov.home - Vector3(0, SiegeOverload.HOVER, 0)) < 1.5, "chega-se à Carga a andar")
	check(cs.score.status_line()[0] == "CARGA NO MEIO", "o placar diz onde está a Carga")

	# ---------------- apanhar a tocar; disparar sem largar a Carga
	place(p, ov.home - Vector3(0, SiegeOverload.HOVER, 0) + Vector3(0, 0.1, 0))
	await frames(4)
	check(ov.carrier == p and bool(p.carrying) and ov.state == SiegeOverload.CARRIED, "tocar na Carga apanha-a")
	var shots: int = p.weapon.shots
	cs.controls._press("fire")
	await seconds(0.65)
	cs.controls._release("fire")
	check(p.weapon.shots > shots and ov.carrier == p and ov.throws == 0, "o portador dispara e conserva a Carga")
	check(cs.score.status_line()[0] == "A TUA EQUIPA TEM A CARGA", "o placar: a tua equipa tem a Carga")
	cs.controls.objective_event("pick", int(p.team), p)
	check(cs.controls._banner == "TENS A CARGA!", "o aviso: TENS A CARGA!")

	# ---------------- PASSAR: botão próprio, um colega apanha-a
	# Em chão plano, no corredor do meio do lado azul.
	var mate = allies[0]
	var from: Vector3 = cs.nav.closest(Vector3(-24.0, 0.0, 0.0)) + Vector3(0, 0.1, 0)
	var to: Vector3 = cs.nav.closest(Vector3(-16.0, 0.0, 0.5)) + Vector3(0, 0.1, 0)
	place(mate, to)
	place(p, from, to + Vector3(0, 1.4, 0))
	p.pitch = 0.0
	await frames(4)
	cs.controls._press("pass")
	cs.controls._release("pass")
	await frames(2)
	check(ov.throws == 1 and ov.carrier != p and not bool(p.carrying), "PASSAR lança a Carga")
	await seconds(1.2)
	check(ov.carrier == mate, "o colega apanha o passe (%s)" % (ov.carrier.name if ov.carrier != null else "ninguém"))

	# Dá ao portador uma linha de tiro livre, sem colega à frente para receber um passe.
	place(p, from - Vector3(3, 0, 0))
	place(mate, from, to)
	place(enemies[0], to)
	mate.pitch = 0.0
	var brain = cs.bots.filter(func(b): return b.player == mate)[0]
	shots = mate.weapon.shots
	brain.active = true
	await seconds(1.0)
	check(mate.weapon.shots > shots and ov.carrier == mate, "o bot portador dispara sobre um defensor enquanto leva a Carga")
	brain.active = false
	place(enemies[0], cs.castles[Config.TEAM_RED].center)

	# ---------------- largar ao morrer; no chão volta ao meio
	mate.shield = 0.0
	mate.take_damage(999.0, mate.global_position + Vector3(1, 1, 0), enemies[0])
	await frames(3)
	check(ov.state == SiegeOverload.LOOSE and ov.carrier == null and not bool(mate.carrying), "quem morre larga a Carga")
	ov.timer = 0.05
	await frames(12)
	check(ov.state == SiegeOverload.HOME and ov.at.distance_to(ov.home) < 0.5, "no chão, volta ao meio ao fim do tempo")

	# ---------------- o gancho rouba a Carga a quem a leva
	reset(cs)
	var foe = enemies[0]
	ov.pick(foe)
	place(foe, p.global_position + Vector3(10.0, 0, 0))
	place(p, p.global_position, foe.global_position + Vector3(0, 1.1, 0))
	await frames(2)
	var aim: Vector3 = (foe.global_position + Vector3(0, 1.0, 0) - p.eye()).normalized()
	cs.abilities._hook(p, {"aim": aim})
	await frames(2)
	check(ov.carrier == p and bool(p.carrying) and not bool(foe.carrying), "o gancho apanha quem leva a Carga e ela fica para quem o lançou")

	# ---------------- a Carga não entra nos castelos
	place(p, cs.castles[Config.TEAM_BLUE].center + Vector3(0, 0.2, 0))
	await frames(3)
	check(ov.state == SiegeOverload.HOME and not bool(p.carrying), "a Carga não entra no castelo: volta ao meio")

	# ---------------- ligar no núcleo inimigo; desligar no anel; o cabo de guerra
	reset(cs)
	var red: int = Config.TEAM_RED
	var core: Vector3 = ov.cores[red]
	var field_front: Vector3 = ov.fronts[red]
	ov.pick(p)
	place(p, core + field_front * 1.2 + Vector3(0, 0.1, 0))
	await frames(3)
	check(ov.state == SiegeOverload.PLUGGED and ov.plugged == red and ov.plugged_by == p, "tocar no núcleo inimigo com a Carga liga-a")
	check(ov.timer > 7.0 and ov.timer <= SiegeOverload.OVERLOAD_TIME, "a sobrecarga dura 8 s (%.1f)" % ov.timer)
	check(cs.score.status_line()[0].begins_with("NÚCLEO INIMIGO EM SOBRECARGA"), "o placar: núcleo inimigo em sobrecarga")
	# Um defensor e um atacante no anel: ninguém avança.
	place(foe, core + field_front * 2.0 + Vector3(0.8, 0.1, 0.8))
	await seconds(1.0)
	check(ov.contested and ov.unplug < 0.05, "com as duas equipas no anel, ninguém desliga (%.2f)" % ov.unplug)
	# Só o defensor: desliga em 3 s (a Carga salta para o chão, ou para as mãos dele).
	place(p, core + field_front * 9.0)
	await seconds(SiegeOverload.UNPLUG_TIME + 0.4)
	check(ov.state != SiegeOverload.PLUGGED and ov.plugged == -1 and ov.booms == 0, "o defensor no anel desliga-a em 3 s")

	# ---------------- o boom: fusível, muralha, empurrão e escudo
	reset(cs)
	place(foe, cs.castles[red].center + Vector3(0, 0.2, 0))
	ov.pick(p)
	place(p, core + field_front * 1.2 + Vector3(0, 0.1, 0))
	await frames(3)
	var field = cs.castles[red]
	var before: int = field.alive_count
	check(ov.state == SiegeOverload.PLUGGED, "ligada outra vez")
	place(p, core + field_front * 3.0)
	ov.timer = 0.01
	await frames(6)
	check(ov.fuses[red] == 2 and ov.booms == 1, "o boom tira um fusível ao núcleo")
	check(field.alive_count < before and field.sections[0].all(func(i): return not field.is_alive(i)) and field.get_node_or_null("MuralhaEmQueda") != null, "o portão cai com animação na primeira explosão")
	check(float(p.pushed) > 0.0 and p.velocity.length() > 5.0, "quem está perto do núcleo é empurrado")
	check(ov.shield[red] > 9.0 and field.armor_left > 9.0, "o castelo atingido fica com escudo")
	check(ov.state == SiegeOverload.RESET, "a Carga vai voltar ao meio")
	await seconds(SiegeOverload.RESET_TIME + 0.3)
	check(ov.state == SiegeOverload.HOME, "a Carga volta ao meio em 5 s")
	# Com escudo, o núcleo não se liga.
	ov.pick(p)
	place(p, core + field_front * 1.2 + Vector3(0, 0.1, 0))
	await frames(3)
	check(ov.state == SiegeOverload.CARRIED, "com o escudo ligado, o núcleo não se liga")
	ov.shield[red] = 0.0
	await frames(3)
	check(ov.state == SiegeOverload.PLUGGED, "sem escudo, já se liga")

	# ---------------- o último tijolo não acaba a partida; três fusíveis sim
	before = field.alive_count
	ov.timer = 0.01
	await frames(6)
	check(ov.fuses[red] == 1 and field.alive_count < before and field.sections[1].all(func(i): return not field.is_alive(i)), "na segunda explosão caem as alas dianteiras")
	before = field.alive_count
	ov.shield[red] = 0.0
	ov.pick(p)
	place(p, core + field_front * 1.2 + Vector3(0, 0.1, 0))
	await frames(3)
	ov.timer = 0.01
	await frames(6)
	check(cs.winner == Config.TEAM_BLUE, "o terceiro fusível rebentado ganha a partida")
	check(field.alive_count < before and field.sections[2].all(func(i): return not field.is_alive(i)), "na terceira explosão cai o topo da torre de menagem")
	check(String(cs.score.status_line()[0]) != "", "o placar continua a desenhar-se no fim")
	cs.queue_free()
	await frames(3)

	# ---------------- o tempo: ganha quem rebentou mais; empatados, morte súbita
	var cs2 = build()
	for b in cs2.bots:
		b.active = false
	await seconds(1.0)
	var ov2 = cs2.overload
	for i in cs2.castles[Config.TEAM_RED].count():
		cs2.castles[Config.TEAM_RED].hit_levels(i, 9, "boom")
	await frames(2)
	check(cs2.winner < 0, "na SOBRECARGA, partir o castelo todo não acaba a partida")
	cs2.time_left = 0.01
	await seconds(0.3)
	check(ov2.sudden and cs2.winner < 0, "tempo esgotado e empatados: MORTE SÚBITA")
	check(cs2.score.status_line()[0] == "CARGA NO MEIO", "a morte súbita continua com a Carga")
	var p2 = cs2.player
	ov2.pick(p2)
	place(p2, ov2.cores[Config.TEAM_RED] + ov2.fronts[Config.TEAM_RED] * 1.2 + Vector3(0, 0.1, 0))
	await frames(3)
	check(ov2.state == SiegeOverload.PLUGGED and ov2.timer <= SiegeOverload.SUDDEN_OVERLOAD, "na morte súbita a sobrecarga dura 5 s")
	ov2.timer = 0.01
	await frames(6)
	check(cs2.winner == Config.TEAM_BLUE, "na morte súbita, a próxima sobrecarga ganha")
	cs2.queue_free()
	await frames(3)

	var cs3 = build()
	for b in cs3.bots:
		b.active = false
	await seconds(1.0)
	cs3.overload.fuses = [3, 2]
	cs3.time_left = 0.01
	await seconds(0.3)
	check(cs3.winner == Config.TEAM_BLUE and cs3.score.timed, "tempo esgotado: ganha quem rebentou mais fusíveis")
	cs3.queue_free()
	await frames(3)

	# ---------------- uma partida só de bots: jogam pelo objetivo
	var cs4 = build(true)
	var ov4 = cs4.overload
	var plugs := [0]
	ov4.event.connect(func(kind: String, _team: int, _who) -> void:
		if kind == "plug":
			plugs[0] += 1)
	var waited := 0.0
	while waited < 150.0 and (ov4.picks == 0 or plugs[0] == 0):
		await seconds(2.0)
		waited += 2.0
	check(ov4.picks >= 1, "os bots vão buscar a Carga (%d vezes apanhada)" % ov4.picks)
	check(plugs[0] >= 1, "os bots levam-na ao núcleo inimigo e ligam-na (%.0f s)" % waited)
	cs4.queue_free()
	await frames(3)
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
