extends SceneTree
# A LUTA a dois (scripts/fight/fight_net.gd): dois jogos no mesmo processo, cada um com a sua ligação, a falar pela rede a sério.
# A sala encontra-se sozinha, os dois ficam prontos, e a luta tem de ser a mesma nos dois, passo a passo, até com pacotes perdidos.
const Match = preload("res://scripts/fight/fight_match.gd")
const Net = preload("res://scripts/fight/fight_net.gd")
var failures := 0
var host
var guest
var bloom := false                       # é a vez de se transformarem
var hands := {}                         # quem -> os comandos ao acaso que está a dar

func check(ok: bool, description: String) -> void:
	if ok:
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("run")

func until(done: Callable, seconds: float) -> bool:
	for k in int(seconds * 60.0):
		if done.call():
			return true
		await process_frame
	return done.call()

func phone(tag: String) -> Node:
	var view := SubViewport.new()
	view.name = tag
	view.own_world_3d = true
	view.size = Vector2i(320, 180)
	root.add_child(view)
	set_multiplayer(MultiplayerAPI.create_default_interface(), view.get_path())
	var g = Match.new()
	view.add_child(g)
	return g

## Um jogador que carrega em tudo: corre para o rival, encadeia golpes, chama assistentes, solta a ultimate.
func play(g, dice: RandomNumberGenerator) -> void:
	if not g.netted() or g.phase in ["fim", "menu"]:
		return
	var f = g.leader(g.my_team)
	var to: Vector3 = (g.leader(1 - g.my_team).position - f.position) * Vector3(1, 0, 1)
	var hand: Dictionary = hands[g]
	hand.t -= 1
	if hand.t <= 0:
		hand.t = dice.randi_range(6, 34)
		hand.lean = [Vector2.ZERO, Vector2(0, 1), Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)][dice.randi() % 6]
		hand.guard = dice.randf() < 0.10
		hand.charge = dice.randf() < 0.10
	var way := to.normalized()
	g.net.stick(way * hand.lean.y + way.cross(Vector3.UP) * hand.lean.x, hand.lean, hand.guard, hand.charge)
	# À espera de que os dois se transformem: ninguém faz mais nada.
	if bloom:
		g.net.stick(Vector3.ZERO, Vector2.ZERO, false, false)
		if g.can_awake(g.my_team) and dice.randf() < 0.3:
			g.order("desperta")
		return
	if dice.randf() < 0.22:
		g.order("ataque")
	if dice.randf() < 0.03:
		g.order(["salto", "investida", "disparo", "a", "b", "remate", "ult", "desperta"][dice.randi() % 8])
	if dice.randf() < 0.012:
		g.order(["apoio1", "apoio2", "lider1", "resgate2", "lider0", "apoio0"][dice.randi() % 6])

## Deixa andar os dois à mão, tantos passos do ecrã, com o convidado a desenhar a outro ritmo.
func fight(frames: int, dice: RandomNumberGenerator, slower := 1.0) -> void:
	for k in frames:
		play(host, dice)
		play(guest, dice)
		host._process(1.0 / 60.0)
		if fmod(k * slower, 1.0) < slower:
			guest._process(1.0 / 60.0 / slower)
		if k % 2 == 0:
			await process_frame

func run() -> void:
	host = phone("Anfitriao")
	guest = phone("Convidado")
	for g in [host, guest]:
		g.set_process(false)
		g.hud.set_process(false)
		hands[g] = {"t": 0, "lean": Vector2.ZERO, "guard": false, "charge": false}
	await process_frame
	host.change_place("navio")
	guest.change_place("treino")
	# Quem comanda cada equipa: dois dos que se transformam (DUELO=7,3 troca-os).
	var duel := Array((OS.get_environment("DUELO") if OS.has_environment("DUELO") else "9,3").split(",")).map(func(k): return int(k))
	host.picks = [duel[0], 0, 10]
	guest.picks = [duel[1], 5, 8]
	check(host.net.host(), "One player opens a room")
	host.hud.open_menu()
	guest.net.seek()
	guest.net.finder.also.append("127.0.0.1")
	guest.hud.show_rooms()
	check(await until(func(): return not guest.net.finder.matches.is_empty(), 8.0), "The other finds it on the network")
	guest.hud._enter(guest.net.finder.matches[0].merged({"ip": "127.0.0.1"}, true))
	check(await until(func(): return guest.net.inside and host.net.inside, 8.0) and guest.net.there == "navio", "And joins, with the field the host chose")
	host.net.want(true)
	check(await until(func(): return guest.net.ready_there, 4.0) and host.phase == "menu", "Being ready alone starts nothing")
	guest.net.want(true)
	check(await until(func(): return host.net.live and guest.net.live, 8.0), "Both ready: it starts")
	check(guest.place == "navio" and host.my_team == 0 and guest.my_team == 1 and host.sides.all(func(s): return s.brain == null) and guest.sides.all(func(s): return s.brain == null)
		and range(6).all(func(k): return host.pilots[k].skin == guest.pilots[k].skin) and guest.leader(1).skin == duel[1] and guest.leader(0).skin == duel[0], "Same ring, same six robots, each player with their own team and no computer")
	# A mesma luta nos dois, com o convidado a desenhar mais devagar.
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	await fight(900, dice, 0.75)
	var hurt: float = host.sides[0].life + host.sides[1].life
	check(host.net.tick > 700 and absi(host.net.tick - guest.net.tick) < 12 and hurt < Match.Rules.LIFE * 2.0 - 60.0, "They fight for real, step by step together (%d and %d steps, %.0f of life gone)" % [host.net.tick, guest.net.tick, Match.Rules.LIFE * 2.0 - hurt])
	check(guest.net.fixes == 0, "And the fight is the same on both without a single correction (%d)" % guest.net.fixes)
	# Um em cada três pacotes perde-se: a luta segue, e continua igual.
	host.net.lossy = 0.33
	guest.net.lossy = 0.33
	var was: int = host.net.tick
	await fight(600, dice)
	host.net.lossy = 0.0
	guest.net.lossy = 0.0
	check(host.net.tick - was > 400 and guest.net.fixes == 0, "With a third of the packets lost it goes on, and stays the same (%d steps, %d corrections)" % [host.net.tick - was, guest.net.fixes])
	# Se alguma conta sair diferente, o convidado acerta-se pelo anfitrião.
	await until_step(func(): return host.phase == "luta" and guest.phase == "luta", dice)
	guest.sides[1].life -= 37.0
	guest.leader(0).position.x += 0.4
	await fight(200, dice)
	check(guest.net.fixes > 0 and absf(guest.sides[1].life - host.sides[1].life) < 40.0, "If something goes wrong the guest falls in with the host")
	await until_step(func(): return host.net.tick % 30 == 5 and guest.net._bad == 0 and host.phase == "luta", dice)
	check(guest.net._bad == 0, "And both see the same fight again")
	# A meio não se pára: a pausa é só uma folha por cima.
	host.pause(true)
	check(not host.paused and host.hud._menu != null, "Pausing does not stop the other player")
	host.pause(false)
	# Ronda decisiva para os dois. Mesmo se a equipa com um ponto de vida
	# escapar ao golpe e contra-atacar, a vitória tem de fechar a partida.
	await until_step(func(): return host.phase == "luta" and guest.phase == "luta", dice)
	for g in [host, guest]:
		for side in g.sides:
			side.wins = Match.Rules.TO_WIN - 1
		g.sides[1].life = 1.0
		g.clock = 12.0
	var ended := await until_step(func(): return host.phase == "fim" and guest.phase == "fim" and not host.net.live and not guest.net.live, dice, 3600)
	check(ended, "A match ends on both")
	check(host._winner == guest._winner and host.hud._menu != null and guest.hud._menu != null, "With the same winner (%d)" % host._winner)
	# Outra vez, se os dois quiserem.
	host.net.want(true)
	guest.net.want(true)
	check(ended and await until(func(): return host.net.live and guest.net.live and host.net.tick == 0 and guest.net.tick == 0, 6.0), "Another one, when both want it")
	# Desta vez entram os dois já com pouca vida, para se transformarem: o campo parte-se em dois mundos, igual nos dois ecrãs.
	for g in [host, guest]:
		g.sides[0].life = 380.0
		g.sides[1].life = 380.0
	bloom = true
	var opened: bool = await until_step(func(): return [host, guest].all(func(g): return g.leader(0).skin == 80 + duel[0] and g.leader(1).skin == 80 + duel[1] and g.phase == "luta"), dice, 2400)
	check(opened and [host, guest].all(func(g): return g.forms.who != null and duel.all(func(k): return g.garden._open if k == 3 else g.forms.world.on(k))), "Both leaders transform, each with a world of its own, on both screens (%s)" % str(duel))
	bloom = false
	var right: int = guest.net.fixes
	await fight(900, dice)
	check(guest.net.fixes == right and guest.net.tick > 420, "And fighting between two worlds is the same on both (%d corrections)" % (guest.net.fixes - right))
	guest.net.leave()
	check(await until(func(): return not host.net.live, 6.0) and host.sides[1].brain != null, "If one leaves, the other finishes against the computer")
	for g in [host, guest]:
		g.net.leave()
		g.get_parent().queue_free()
	await process_frame
	await process_frame
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)

func until_step(done: Callable, dice: RandomNumberGenerator, most := 1800) -> bool:
	for k in most:
		if done.call():
			return true
		await fight(1, dice)
	return done.call()
