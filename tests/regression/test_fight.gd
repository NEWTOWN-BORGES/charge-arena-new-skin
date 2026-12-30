extends SceneTree
## A LUTA 1 contra 1 (scripts/fight): os golpes e os combos, a guarda, a troca, a energia, os suportes, a mudança de líder, as 24
## abilidades, as 12 ultimates, a dos três, o despertar, a barreira, o K.O. e a partida inteira robô contra robô. O BROTO luta de
## longe, com as plantas; e os rastos acompanham a corrida e os golpes.

const Match = preload("res://scripts/fight/fight_match.gd")
const Rules = preload("res://scripts/fight/fight_rules.gd")
const Clips = preload("res://scripts/fight/fight_clips.gd")
const Gestures = preload("res://scripts/presentation/robot_clips.gd")
const Cinema = preload("res://scripts/fight/fight_cinema.gd")
const Show = preload("res://scripts/fight/fight_show.gd")
const Brain = preload("res://scripts/fight/fight_brain.gd")
const Forms = preload("res://scripts/fight/fight_forms.gd")
const Floater = preload("res://scripts/presentation/floater.gd")
const Flora = preload("res://scripts/fight/fight_flora.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
var failures := 0
var g

func check(ok: bool, what: String) -> void:
	if ok:
		print("PASS: ", what)
	else:
		failures += 1
		push_error("FAIL: " + what)

func _initialize() -> void:
	call_deferred("run")

## O relógio da luta é nosso: cada passo é um sessenta avos de segundo, tão depressa quanto a máquina der.
func frames(n: int) -> void:
	for k in n:
		await step()

var _steps := 0
func step() -> void:
	g._process(1.0 / 60.0)
	_steps += 1
	if _steps % 20 == 0:
		await process_frame

func until(done: Callable, seconds: float) -> bool:
	for k in int(seconds * 60.0):
		if done.call():
			return true
		await step()
	return done.call()

## Uma luta já a correr, com os dois quietos um à frente do outro.
func fresh(mine: Array, theirs: Array, gap := 1.6) -> void:
	g.start(mine, 1, theirs)
	g.hud.close_menu()
	g.phase = "luta"
	g._phase_t = 0.0
	for side in g.sides:
		side.brain = null
		side.energy = 100.0
		for id in side.crew:
			if g.pilots[id] == g.leader(side.team):
				g.pilots[id].loose()
			else:
				g._leave(g.pilots[id])
	g.leader(0).place(Vector3(0, 0, gap * 0.5), Vector3(0, 0, -1))
	g.leader(1).place(Vector3(0, 0, -gap * 0.5), Vector3(0, 0, 1))

func run() -> void:
	await process_frame
	# Os dados: tudo o que um kit pede existe.
	var fine: bool = Rules.KITS.size() == 12
	for kit in Rules.KITS:
		for route in ["base", "cima", "baixo", "lado", "ar", "perto"]:
			fine = fine and kit.get(route, []).all(func(k): return Rules.HITS.has(k))
		fine = fine and Rules.HITS.has(kit.choque) and Rules.POWERS.has(kit.a) and Rules.POWERS.has(kit.b) and Rules.POWERS.has(kit.apoio) and Rules.ULTS.has(kit.ult) and Clips.STANCES.has(kit.escola)
	check(fine, "The twelve kits only ask for blows, abilities and ultimates that exist")
	check(Rules.HITS.values().all(func(h): return Clips.CLIPS.has(h.clip) and Clips.CLIPS[h.clip].has("hit")) and Rules.POWERS.values().all(func(p): return Clips.CLIPS.has(p.clip) or Gestures.CLIPS.has(p.clip)), "Every blow and ability has its pose")
	# Quem tem golpes só dele (o ECLIPSE RUBRO e a foice) também só pede o que existe, e no resto é igual ao de sempre.
	fine = Rules.OWN.size() > 0
	for skin in Rules.OWN:
		var his: Dictionary = Rules.kit_of(skin)
		for route in ["base", "cima", "baixo", "lado", "ar", "perto"]:
			fine = fine and his.get(route, []).all(func(k): return Rules.HITS.has(k))
		fine = fine and Rules.HITS.has(his.choque) and Clips.STANCES.has(his.escola) and his.ult == Rules.KITS[0 if skin == Rules.DUMMY else Rules.base_of(skin)].ult
	check(fine and Clips.AS_SCYTHE.values().all(func(c): return Clips.CLIPS.has(c)), "The robots with blows of their own only ask for what exists")
	var seen := {}
	for kit in Rules.KITS:
		seen[kit.a] = true
		seen[kit.b] = true
	var scenes = Cinema.new()
	check(seen.size() == 24 and Rules.KITS.all(func(k): return scenes.has_method("_" + String(k.ult))), "Twenty-four different abilities, and a scene for each ultimate")
	scenes.free()
	g = load("res://scenes/fight.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.hud.set_process(false)                 # é ela que lê os dedos: aqui quem manda é o teste
	await frames(4)
	check(g.phase == "menu" and g.models.size() == 3 and g.models[0].skin == g.picks[0], "The menu opens with the team posing")
	# A entrada e o primeiro golpe.
	g.start([0, 7, 10], 0, [5, 1, 3])
	check(g.phase == "entra" and g.pilots.size() == 6 and g.models.is_empty() and g.pilots.all(func(f): return f.visible), "Both teams walk in")
	var waiting: int = g.props._soon.size()
	check(await until(func(): return g.phase == "luta", 4.0) and g.pilots.filter(func(f): return f.visible).size() == 2, "Then only the two leaders stay in the ring")
	check(waiting > 0 and g.props._soon.is_empty() and g.props.NEEDS.values().all(func(list): return list.all(func(what): return g.props.shape(what) != null)), "Their things are ready before the first blow (%d)" % waiting)
	await fields()
	await noise()
	await rhythm()
	await blows()
	await tricks()
	await garden()
	await shadow()
	await reaper()
	await styles()
	await forms()
	await thunder()
	await tides()
	await worlds()
	await grips()
	await steel()
	await spectacle()
	await lens()
	await blur()
	await helpers()
	await powers()
	await ultimates()
	await finish()
	await drill()
	await matches()
	g.open_menu()
	await frames(3)
	check(g.phase == "menu" and g.pilots.is_empty(), "Back to the menu")
	g.queue_free()
	g = null
	await create_timer(1.0).timeout          # os sons acabam de tocar
	check(["Luta", "LutaGolpes", "LutaAr", "LutaMusica"].all(func(b): return AudioServer.get_bus_index(b) < 0), "Leaving, the fight takes its sound channels with it")
	if failures == 0:
		print("PASS FIGHT: combos, guard, swap, energy, supports, leaders, abilities, ultimates, awakening, K.O., whole matches")
	quit(1 if failures > 0 else 0)

## O som: tudo o que a luta pede existe, os golpes grandes nunca ficam sem voz e a mistura mexe-se com a luta.
func noise() -> void:
	var sound = g.sound
	var lost: Array = sound.names().filter(func(n): return not sound.paths_of(n).all(func(p): return ResourceLoader.exists(p)))
	check(sound.names().size() > 100 and lost.is_empty(), "%d sounds, each with its recordings (missing %s)" % [sound.names().size(), str(lost)])
	# Todos os nomes que os guiões da luta pedem.
	var asked := {}
	var find := RegEx.create_from_string("sound\\.(?:at|here|say)\\(([^,\n]*)")
	var word := RegEx.create_from_string("\"([a-z_0-9]+)\"")
	for file in DirAccess.get_files_at("res://scripts/fight"):
		if file.ends_with(".gd"):
			for hit in find.search_all(FileAccess.get_file_as_string("res://scripts/fight/" + file)):
				for w in word.search_all(hit.get_string(1)):
					asked[w.get_string(1)] = file
	for k in 12:
		if not k in [3, 5, 7, 10]:                # as plantas, o ninja e as espadas atiram outras coisas
			asked["tiro_" + String(Rules.KITS[k].a)] = "kit"
	for name in ["lamina", "ability_", "tiro_", "voz_ronda_", "_forte"]:
		asked.erase(name)
	var bad: Array = asked.keys().filter(func(n): return not sound.has(n) and not ResourceLoader.exists("res://audio/sfx/premium/%s.wav" % n))
	# Num APK os guiões vão compilados e não se podem ler: aí só os dos tiros é que contam.
	var source := FileAccess.get_file_as_string("res://scripts/fight/fight_match.gd").contains("func strike")
	check((asked.size() > 80 or not source) and bad.is_empty(), "The fight only asks for sounds that exist (%d; missing %s)" % [asked.size(), str(bad)])
	for bus in ["Luta", "LutaGolpes", "LutaAr", "LutaMusica"]:
		check(AudioServer.get_bus_index(bus) > 0, "Channel " + bus)
	var room := AudioServer.get_bus_effect(AudioServer.get_bus_index("LutaGolpes"), 1) as AudioEffectReverb
	sound.settle("estadio")
	var big: float = room.room_size
	sound.settle("navio")
	check(big > room.room_size + 0.3, "The stadium echoes, the open deck does not")
	# Com as vozes todas ocupadas por coisas pequenas, o golpe final ainda se ouve.
	for k in 60:
		sound._clock += 0.03
		sound.at("gira" if k % 2 == 0 else "servo", Vector3(k * 0.1, 1, 0))
		sound.here("coracao")
	sound.at("ko", Vector3.ZERO)
	sound.at("soco_forte", Vector3.ZERO)
	check(sound._near.any(func(v): return v.what == "ko") and sound._far.any(func(v): return v.what == "soco_forte"), "However busy it gets, the big blows are heard")
	var was := ""
	var twice := false
	for k in 40:
		sound._tape("soco")
		var now: String = sound._last["tape_soco"]
		twice = twice or now == was
		was = now
	check(not twice, "The same recording never plays twice in a row")
	# O vazio antes do golpe final, e a câmara lenta que também se ouve.
	fresh([0, 7, 10], [5, 1, 3], 3.0)
	for k in 60:
		sound._process(1.0 / 60.0)
	var music := AudioServer.get_bus_index("LutaMusica")
	var before := AudioServer.get_bus_volume_db(music)
	sound.hush(0.3)
	for k in 12:
		sound._process(1.0 / 60.0)
	var under := AudioServer.get_bus_volume_db(music)
	for k in 90:
		sound._process(1.0 / 60.0)
	check(under < before - 25.0 and AudioServer.get_bus_volume_db(music) > before - 6.0, "Everything goes quiet before the last blow, then comes back (%.0f, %.0f, %.0f dB)" % [before, under, AudioServer.get_bus_volume_db(music)])
	g.slow_motion(0.25, 1.0)
	for k in 20:
		sound._process(1.0 / 60.0)
	check(sound._slow_pitch() < 0.75, "Slow motion slows the sound too (%.2f)" % sound._slow_pitch())
	g._drag_left = 0.0
	g.sides[1].life = 0.0
	g.sides[0].wins = 1
	g.sides[1].wins = 1
	g.next_round()
	check(sound._tunes[sound._tune].get_meta("what") == "musica_final" and sound._lines.any(func(l): return l[1] == "voz_ultima"), "The deciding round has its own music, and the announcer says so")
	g.open_menu()
	check(sound._tunes[sound._tune].get_meta("what") == "musica_navio", "Back in the menu, the music of the field")

## Os campos de batalha: o navio do GANCHO, pequeno, e o estádio. Escolhem-se no menu e a escolha fica guardada.
func fields() -> void:
	var kept: String = g.place
	g.open_menu()
	await process_frame
	# Cada campo tem um cartão com imagem no menu, e tocar-lhe muda o campo que está por trás.
	for id in ["estadio", "navio"]:
		var card: Button = g.hud.find_child("campo_" + id, true, false)
		check(card != null and ResourceLoader.exists("res://art/fight/campo_%s.jpg" % id), "The menu has a picture of %s" % id)
		card.pressed.emit()
		check(g.place == id and g.phase == "menu", "Tapping the picture picks %s" % id)
		await process_frame
		await process_frame
	g.change_place("estadio")
	check(g.place == "estadio" and g.map.name == "Ringue" and g.map.radius == Rules.RADIUS and g.models.size() == 3, "The stadium can be picked in the menu")
	g.change_place("navio")
	await process_frame
	var ship = g.map
	check(ship.name == "Navio" and ship.radius < Rules.RADIUS * 0.6 and g.get_children().filter(func(n): return n.name in ["Ringue", "Navio"]).size() == 1, "The ship is a much smaller ring, and only one field is there at a time")
	var saved := ConfigFile.new()
	saved.load(Match.SAVE)
	check(saved.get_value("luta", "campo", "") == "navio", "The choice of field is kept")
	var parts: Array = ship.get_children().map(func(n): return String(n.name))
	check(["Chao", "norte", "sul", "bombordo", "estibordo", "casco", "leme", "cabo", "Vela", "Mundo", "Tripulacao", "Lampioes", "Gaivotas", "Salva", "Barreira"].all(func(n): return n in parts) and ship._world.has_node("Mar") and ship._world.has_node("Ceu"),
		"The ship has its deck, castles, guns, sails, sea, sky and crew")
	var seats := 0
	for n in ship.get_children():
		if String(n.name).begins_with("Tripulacao"):
			seats += n.multimesh.instance_count
	# (Sem placa gráfica, o MultiMesh não devolve os lugares: lêem-se de onde vieram.)
	check(seats > 40 and ship._data.lugares.all(func(p): return Vector2(p[0], p[2]).length() > ship.ROPE + 0.3), "The crew watches from outside the rope (%d)" % seats)
	# As duas equipas entram dentro do cabo, e a câmara nunca passa das paredes dos castelos.
	g.start([0, 7, 10], 1, [5, 1, 3])
	check(g.pilots.all(func(f): return Vector2(f.position.x, f.position.z).length() < ship.radius), "Both teams come in inside the rope")
	for at in [Vector2(0, 30), Vector2(30, 0), Vector2(-20, -20), Vector2(0, -14)]:
		var room: Vector2 = ship.eye_room(at)
		if absf(room.y) > ship.DECK.y - 0.8 or room.length() > ship.eye_limit + 0.01:
			check(false, "The camera has room at %s" % str(at))
	check(ship.eye_room(Vector2(3, 4)) == Vector2(3, 4), "The camera stays between the castles")
	# A palavra pinta-se na vela e apaga-se; no fim da ronda disparam os canhões.
	ship.board("K.O.", Color.RED, 1.0)
	for k in 30:
		ship._process(1.0 / 60.0)
	var told: bool = ship._board.word == "K.O." and ship._word > 0.99
	for k in 60:
		ship._process(1.0 / 60.0)
	check(told and ship._word < 0.01, "The word is painted on the sails, and then the anchor comes back")
	ship.salute(Color.RED)
	var fires: bool = ship._smoke.visible
	for k in 230:
		ship._process(1.0 / 60.0)
	check(fires and not ship._smoke.visible, "The guns fire a salute")
	g.open_menu()
	g.change_place(kept)

## As decisões são por golpe e a guarda funciona antes de se resolver qualquer
## contacto do passo, mesmo quando o defensor é o último a ser atualizado.
func rhythm() -> void:
	for fps in [30, 60, 120]:
		var dt := 1.0 / float(fps)
		fresh([0, 7, 10], [5, 1, 3])
		var first = g.leader(0)
		first.press("ataque")
		var elapsed := 0.0
		while elapsed < 1.0 and g.sides[0].combo == 0:
			g.step(dt)
			elapsed += dt
		check(elapsed >= 0.25 - 0.0001 and elapsed < 0.34 and g.sides[0].combo == 1, "BIT opening at %d FPS: %.3f s" % [fps, elapsed])
		var before: float = first.clip_t
		g.step(dt)
		check(first.clip_t > before + dt * 0.1, "Impact keeps moving at %d FPS" % fps)
		var brain = Brain.new()
		brain.setup(g, 0, 1)
		first.clip_t = first.hit_at() + 0.04
		brain._combo(first, first.foe(), g.sides[0])
		var roll: int = brain._dice.state
		for k in 6:
			brain._combo(first, first.foe(), g.sides[0])
		check(brain._dice.state == roll, "AI makes just one choice per blow")
		for team in 2:
			fresh([0, 7, 10], [5, 1, 3])
			var att = g.leader(team)
			var vic = g.leader(1 - team)
			att.start_attack("base", 0)
			att.clip_t = att.hit_at() - dt * att.rate * 0.4
			vic.guarding = true
			vic.press("guarda")
			g.step(dt)
			check(att.state == "atingido" and vic.state == "guarda" and g.sides[vic.team].swaps == Rules.SWAPS, "Last-frame guard parries on side %d at %d FPS" % [vic.team, fps])
		await process_frame

func blows() -> void:
	fresh([0, 7, 10], [5, 1, 3])
	var me = g.leader(0)
	var foe = g.leader(1)
	me.press("ataque")
	check(await until(func(): return g.sides[1].life < Rules.LIFE, 1.0) and foe.state == "atingido" and g.sides[0].combo == 1, "A punch lands and staggers")
	# Carregar seguido encadeia a série toda e acaba a atirar o rival para longe.
	await until(func():
		me.press("ataque")
		return foe.state == "voa", 4.0)
	check(g.sides[0].combo >= 5 and foe.state == "voa", "Tapping chains the whole string (%d hits)" % g.sides[0].combo)
	# Para o rival lança-o ao ar, e o golpe seguinte vai atrás dele.
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	foe = g.leader(1)
	me.lean = Vector2(0, 1)
	var high := [0.0]
	await until(func():
		me.press("ataque")
		high[0] = maxf(high[0], minf(me.position.y, foe.position.y))
		return me.route == "ar" and g.sides[0].combo >= 6, 4.0)
	check(me.route == "ar" and high[0] > 0.8, "Stick towards the rival: launched, and followed into the air")
	# Para trás espeta-o no chão.
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	foe = g.leader(1)
	me.lean = Vector2(0, -1)
	await until(func():
		me.press("ataque")
		return foe.state in ["chao", "levanta"], 5.0)
	check(foe.state in ["chao", "levanta"], "Stick back: slammed to the ground")
	# Um soco ao lado não acerta, e no ar não se fica para sempre.
	fresh([0, 7, 10], [5, 1, 3], 9.0)
	g.leader(0).press("ataque")
	await frames(40)
	check(g.sides[1].life == Rules.LIFE, "From nine metres a punch reaches nobody")

func tricks() -> void:
	# A guarda.
	fresh([0, 7, 10], [5, 1, 3])
	var me = g.leader(0)
	var foe = g.leader(1)
	me.guarding = true
	await until(func(): return me.state == "guarda" and me.t > 0.3, 1.0)
	foe.press("ataque")
	await frames(30)
	check(g.sides[0].guard < Rules.GUARD and g.sides[0].life > Rules.LIFE - 5.0 and me.state == "guarda", "The guard takes the blow")
	await until(func():
		foe.press("ataque")
		return me.state == "quebrada", 8.0)
	check(me.state == "quebrada", "Too much of it breaks the guard")
	# A defesa perfeita.
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	foe = g.leader(1)
	foe.press("ataque")
	await until(func():
		me.guarding = foe.state == "ataque" and foe.clip_t > foe.hit_at() - 0.09
		return foe.state == "atingido", 1.0)
	check(foe.state == "atingido", "Guarding right on time throws the attacker back")
	# A troca.
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	foe = g.leader(1)
	foe.press("ataque")
	await until(func(): return me.state == "atingido", 1.0)
	me.press("guarda")
	check(g.sides[0].swaps < Rules.SWAPS and me.state != "atingido" and (me.position - foe.position).dot(foe.ahead()) < 0.0, "A swap: out of the combo and behind the rival")
	await escapes()
	await marks()
	# A energia e a investida.
	fresh([0, 7, 10], [5, 1, 3], 12.0)
	me = g.leader(0)
	foe = g.leader(1)
	g.sides[0].energy = 20.0
	me.charging = true
	await until(func(): return g.sides[0].energy > 60.0, 3.0)
	check(g.sides[0].energy > 60.0, "Charging fills the energy")
	me.charging = false
	await frames(3)
	me.press("investida")
	check(await until(func(): return g.sides[1].life < Rules.LIFE, 2.0), "The dash crosses the ring and hits")
	# Os disparos.
	fresh([0, 7, 10], [5, 1, 3], 9.0)
	g.leader(0).press("disparo")
	check(await until(func(): return g.sides[1].life < Rules.LIFE, 2.0), "A shot reaches from afar")
	# A barreira.
	fresh([0, 7, 10], [5, 1, 3])
	foe = g.leader(1)
	foe.position = Vector3(0, 0.6, -(g.map.radius - 1.0))
	foe.take_hit("longe", Vector3(0, 5, -17), 0.5)
	check(await until(func(): return g.map._wall.visible and foe.vel.z > 0.0, 1.5) and Vector2(foe.position.x, foe.position.z).length() <= g.map.radius + 0.01, "The barrier throws back whoever is hurled at it")

## Fugir de um combo: em qualquer altura dele, um instante antes de levar, com energia, com um assistente e no ar.
## As marcas que um combo deixa, o REMATE que as rebenta, e as rotas novas do combo.
func marks() -> void:
	fresh([0, 7, 10], [5, 1, 3])
	var me = g.leader(0)
	var foe = g.leader(1)
	me.press("remate")
	await frames(20)
	check(me.state != "ataque" and g.marks.many(foe) == 0, "Holding ATTACK with nothing on the rival does nothing")
	await until(func():
		me.press("ataque")
		return g.sides[0].weary >= 3.0, 3.0)
	check(g.marks.many(foe) >= 1, "The third blow of a combo leaves a mark")
	while g.marks.many(foe) < 3:
		g.marks._wait[1] = 0.0
		g.marks.leave(me, foe)
	await frames(2)
	var near: bool = g.marks._on[1].all(func(m): return g.marks.contact(m, foe).distance_to(foe.chest()) < 1.4)
	check(near and not g.marks.leave(me, foe) and g.marks.get_child_count() == 0, "Three marks at most, with no objects stuck on the body")
	# O REMATE: vira-lhe as costas e rebentam por ordem, e a última atira-o para longe.
	await until(func():
		me.press("ataque")
		return me.state == "ataque" and me.connected, 2.0)
	var life: float = g.sides[1].life
	var seen := {}
	var got: bool = await until(func():
		me.press("remate")
		return me.route == "remate", 1.0)
	var film: bool = g.eye.filming()
	await until(func():
		seen[g.marks.many(foe)] = true
		return g.marks.many(foe) == 0, 2.0)
	check(got and film and seen.has(3) and seen.has(2) and seen.has(1), "Holding ATTACK after a hit: the finisher, and they burst one by one")
	await frames(3)
	check(g.sides[1].life < life - 60.0 and foe.state == "voa" and Vector2(foe.vel.x, foe.vel.z).length() > 8.0, "It hurts and throws him far (%d)" % int(life - g.sides[1].life))
	check(await until(func(): return me.state == "livre", 2.0), "And whoever did it turns back to the fight")
	# Quem foge leva-as do corpo.
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	foe = g.leader(1)
	me.press("ataque")
	await until(func(): return foe.state == "atingido", 1.0)
	for k in 3:
		g.marks._wait[1] = 0.0
		g.marks.leave(me, foe)
	await until(func():
		me.press("remate")
		return me.route == "remate", 1.0)
	foe.press("guarda")
	await frames(2)
	life = g.sides[1].life
	await frames(70)
	check(g.marks.many(foe) == 0 and g.sides[1].life == life, "Escaping in time gets rid of them, and the finisher finds nobody")
	# Os catorze têm a sua marca, o seu sinal e a sua maneira de rebentar.
	var all := true
	var worst := ""
	for skin in [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 16, 21]:
		fresh([skin, 0 if skin != 0 else 1, 10 if skin != 10 else 4], [5 if skin != 5 else 2, 1 if skin != 1 else 6, 3 if skin != 3 else 8], 2.2)
		me = g.leader(0)
		foe = g.leader(1)
		foe.take_hit("medio", Vector3(0, 0, -1), 1.0)
		for k in 3:
			g.marks._wait[1] = 0.0
			g.marks.leave(me, foe)
		life = g.sides[1].life
		var ok: bool = g.marks.many(foe) == 3 and g.marks.get_child_count() == 0 and me.finisher() and Clips.CLIPS.has(me.clip)
		await until(func(): return g.marks.many(foe) == 0, 2.0)
		await frames(4)
		ok = ok and g.sides[1].life < life - 60.0
		if not ok:
			all = false
			worst += " %d" % skin
		await frames(24)
	check(all, "All fourteen leave marks of their own and have their own finisher%s" % worst)
	# De três robôs diferentes doem mais.
	var one := [0.0, 0.0]
	for turn in 2:
		fresh([0, 7, 10], [5, 1, 3], 2.2)
		me = g.leader(0)
		foe = g.leader(1)
		foe.take_hit("medio", Vector3(0, 0, -1), 1.0)
		for k in 3:
			g.marks._wait[1] = 0.0
			g.marks.leave(g.pilots[g.sides[0].crew[k if turn == 1 else 0]], foe)
		life = g.sides[1].life
		me.finisher()
		await until(func(): return g.marks.many(foe) == 0, 2.0)
		await frames(3)
		one[turn] = life - g.sides[1].life
	check(one[1] > one[0] + 15.0, "Marks from three robots hurt more than three from one (%d against %d)" % [one[1], one[0]])
	# Um assistente chamado a meio de um combo continua-o do outro lado, deixa a marca dele e vai-se embora.
	var links := true
	worst = ""
	for skin in [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]:
		var boss := 10 if skin != 10 else 0
		fresh([boss, skin, 4 if skin != 4 else 6], [5 if skin != 5 else 2, 1 if skin != 1 else 7, 3 if skin != 3 else 8])
		me = g.leader(0)
		foe = g.leader(1)
		me.press("ataque")
		await until(func(): return foe.state == "atingido", 1.0)
		var help = g.pilots[g.sides[0].crew[1]]
		var before: int = g.sides[0].combo
		var came: bool = g.call_support(0, 1) and help.state == "apoio" and help.power == ""
		await until(func(): return help.state == "fora", 3.0)
		var fine: bool = came and g.sides[0].combo >= before + 2 and g.marks._on[1].any(func(m): return m.of == skin) and help.state == "fora" and g.leader(0) == me
		if not fine:
			links = false
			worst += " %d(%d)" % [skin, g.sides[0].combo - before]
	check(links, "A support called in the middle of a combo carries it on with blows of its own and leaves its mark%s" % worst)
	# E quem deixou marcas vem assinar o REMATE.
	fresh([0, 7, 10], [5, 1, 3], 2.2)
	me = g.leader(0)
	foe = g.leader(1)
	foe.take_hit("medio", Vector3(0, 0, -1), 1.0)
	for k in 3:
		g.marks._wait[1] = 0.0
		g.marks.leave(g.pilots[g.sides[0].crew[k]], foe)
	me.finisher()
	await frames(5)
	var signed: bool = [1, 2].all(func(k): return g.pilots[g.sides[0].crew[k]].state == "ult" and g.pilots[g.sides[0].crew[k]].clip.ends_with("_remate"))
	await frames(110)
	check(signed and [1, 2].all(func(k): return g.pilots[g.sides[0].crew[k]].state == "fora"), "The ones who left a mark come to sign the finisher, and leave")
	# O braço de ferro: dois golpes ao mesmo tempo, e ganha quem carregar mais depressa.
	for quick in [0, 1]:
		fresh([0, 1, 2], [10, 5, 6], 2.0)
		g.lock._wait = 0.0
		me = g.leader(0)
		foe = g.leader(1)
		me.press("ataque")
		foe.press("ataque")
		var met: bool = await until(func(): return g.lock.on(), 1.0)
		var full: float = g.sides[1 - quick].life
		var k := [0]
		var over: bool = await until(func():
			k[0] += 1
			if k[0] % 8 == 0:
				g.leader(quick).press("ataque")
			if k[0] % 20 == 0:
				g.leader(1 - quick).press("ataque")
			return not g.lock.on(), 3.2)
		check(met and over and g.sides[1 - quick].life < full and g.leader(1 - quick).state == "atingido" and g.sides[quick].life == Rules.LIFE,
			"Two blows at the same time lock together, and team %d wins by tapping faster" % quick)
	fresh([0, 1, 2], [10, 5, 6], 6.0)
	g.lock._wait = 0.0
	g.leader(0).press("investida")
	g.leader(1).press("investida")
	check(await until(func(): return g.lock.on(), 1.5) and await until(func(): return not g.lock.on(), 3.2) and g.sides.all(func(s): return s.life == Rules.LIFE), "Two dashes do too, and a draw throws both back unhurt")
	# Uma direção já não acaba o combo: o ATAQUE volta à sequência, e cada uma só vale uma vez.
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	foe = g.leader(1)
	me.lean = Vector2(0, -1)
	var routes: Array = []
	await until(func():
		me.press("ataque")
		if me.state == "ataque" and (routes.is_empty() or routes[-1] != me.route):
			routes.append(me.route)
		return routes.size() >= 3 or me.state == "livre" and g.sides[0].combo == 0 and routes.size() > 1, 5.0)
	check(routes.slice(0, 3) == ["base", "baixo", "base"], "After a stick blow the string goes on (%s)" % str(routes))
	# E quem é atirado para longe é apanhado no ar, uma vez.
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	foe = g.leader(1)
	var dashes := [0, ""]
	await until(func():
		me.press("ataque")
		if me.state == "investida" and dashes[1] != "investida":
			dashes[0] += 1
		dashes[1] = me.state
		return dashes[0] >= 1 and me.route == "choque" and me.connected, 5.0)
	check(dashes[0] == 1 and me.route == "choque" and me.connected, "Thrown far, he is run down before he lands")

func escapes() -> void:
	# Tarde num golpe ainda dá, e quem batia fica à procura: o contra-ataque entra.
	fresh([0, 7, 10], [5, 1, 3])
	var me = g.leader(0)
	var foe = g.leader(1)
	foe.press("ataque")
	await until(func(): return me.state == "atingido" and me.hurt_age > 0.24, 1.0)
	me.press("guarda")
	check(g.sides[0].swaps < Rules.SWAPS and foe.state == "perdido", "The swap works at any moment of the stagger, and leaves the attacker looking around")
	var life: float = g.sides[1].life
	me.press("ataque")
	check(await until(func(): return g.sides[1].life < life, 0.42) and g.sides[0].combo == 1, "Time enough to strike back")
	# Um instante antes do golpe.
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	foe = g.leader(1)
	foe.press("ataque")
	await until(func(): return foe.state == "ataque" and foe.clip_t > foe.hit_at() - 0.06, 1.0)
	me.press("guarda")
	check(await until(func(): return g.sides[0].swaps < Rules.SWAPS, 0.4) and not me.trapped(), "Pressed a moment too soon, it still counts")
	# A libertação.
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	foe = g.leader(1)
	for k in 3:
		foe.press("ataque")
		await until(func(): return me.state == "atingido" and me.hurt_age < 0.05, 0.6)
	var energy: float = g.sides[0].energy
	me.press("energia")
	check(me.state == "solta" and foe.state == "voa" and g.sides[0].energy < energy - 40.0 and not foe.trapped(), "Energy sets you free and hurls the rival away")
	await until(func(): return foe.far() > 5.0, 1.0)
	check(foe.far() > 4.0 and g.sides[1].combo == 0, "The combo is over (%.1f m)" % foe.far())
	await until(func(): return me.state == "livre" and foe.state == "livre", 3.0)
	me.take_hit("leve", Vector3.ZERO, 0.5)
	check(not g.break_free(me), "But not twice in a row")
	# Quem a adivinha guarda-se.
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	foe = g.leader(1)
	foe.guarding = true
	await frames(6)
	me.take_hit("leve", Vector3.ZERO, 0.5)
	me.press("energia")
	check(me.state == "solta" and foe.state == "guarda", "A guard holds against it")
	# O resgate.
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	foe = g.leader(1)
	foe.press("ataque")
	await until(func(): return me.state == "atingido", 1.0)
	life = g.sides[1].life
	check(g.call_support(0, 1) and g.leader(0) == g.pilots[1] and me.state == "fora" and g.sides[0].wait[2] > 10.0 and g.sides[0].wait[0] > 10.0, "Calling a helper while being hit brings them in to take over")
	check(await until(func(): return g.sides[1].life < life, 1.0), "And they arrive swinging")
	# No ar.
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	me.take_hit("lanca", Vector3(0, 12.2, 0), 0.5)
	await frames(6)
	me.press("salto")
	await frames(2)
	check(me.state == "voa", "In the air, not right after a hit")
	await until(func(): return me.hurt_age > Rules.AIR_BACK, 1.0)
	me.press("salto")
	await frames(2)
	check(me.state == "salto" and me.safe > 0.0, "But a moment later a jump puts you upright")
	# Nenhum combo é para sempre.
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	foe = g.leader(1)
	g.sides[1].weary = Rules.WEARY_MOST + 1.0
	foe.press("ataque")
	await until(func(): return me.state != "livre", 1.0)
	check(me.state == "voa" and me.safe > 0.5, "And no combo lasts for ever: the last blow sets you free")
	# Os botões mostram a saída.
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	check(g.hud.ways_out().is_empty(), "Nothing to flee from, nothing shown")
	me.take_hit("leve", Vector3.ZERO, 0.5)
	check(g.hud.ways_out().size() == 4, "Being hit, the buttons show the four ways out")
	g.sides[0].swaps = 0.4
	g.sides[0].energy = 10.0
	g.sides[0].wait = [0.0, 5.0, 5.0]
	check(g.hud.ways_out().is_empty(), "Only the ones you can pay for")

## O BROTO: as raízes, os troncos e as folhas chegam onde os braços não chegam.
func garden() -> void:
	fresh([3, 7, 10], [0, 1, 5], 7.0)
	var me = g.leader(0)
	var foe = g.leader(1)
	me.press("ataque")
	check(await until(func(): return g.sides[1].life < Rules.LIFE, 1.0) and me.position.distance_to(foe.position) > 5.0, "BROTO's roots reach the rival from seven metres")
	await until(func():
		me.press("ataque")
		return foe.state == "voa", 5.0)
	check(g.sides[0].combo >= 7 and foe.state == "voa" and me.position.distance_to(foe.position) > 4.0, "Roots, leaves, trunk and tree, one after the other (%d hits)" % g.sides[0].combo)
	# A alavanca escolhe o fim: a mola atira-o ao ar, o martelo enterra-o, o laço atira-o para o lado.
	var ends := {}
	for route in [["cima", Vector2(0, 1)], ["baixo", Vector2(0, -1)], ["lado", Vector2(1, 0)]]:
		fresh([3, 7, 10], [0, 1, 5], 7.0)
		me = g.leader(0)
		foe = g.leader(1)
		me.lean = route[1]
		await until(func():
			if me.route != route[0]:
				me.press("ataque")
			return me.route == route[0] and me.connected, 5.0)
		me.lean = Vector2.ZERO
		me.forget()
		var what := {"alto": 0.0, "chao": 9.0, "lado": 0.0}
		var start: float = g.time
		for k in 50:
			await step()
			what.alto = maxf(what.alto, foe.position.y)
			what.lado = maxf(what.lado, absf(foe.position.x))
			if foe.state in ["chao", "levanta"]:
				what.chao = minf(what.chao, g.time - start)
		ends[route[0]] = what
	check(ends.cima.alto > 2.2 and ends.baixo.chao < 0.5 and ends.lado.lado > 3.0, "The stick picks the ending: coil, hammer or lasso (%s)" % str(ends))
	# De perto, sopra o rival para longe; e a investida para trás foge a surfar numa raiz.
	fresh([3, 7, 10], [0, 1, 5], 1.6)
	me = g.leader(0)
	foe = g.leader(1)
	me.press("ataque")
	await until(func(): return foe.state == "voa", 1.0)
	await frames(30)
	check(me.position.distance_to(foe.position) > 3.2, "Up close it blows the rival away (%.1f m)" % me.position.distance_to(foe.position))
	fresh([3, 7, 10], [0, 1, 5], 2.4)
	me = g.leader(0)
	foe = g.leader(1)
	me.lean = Vector2(0, -1)
	me.press("investida")
	await frames(40)
	check(me.position.distance_to(foe.position) > 5.0 and me.position.distance_to(foe.position) < 10.5, "Stick back, the dash surfs away on a root (%.1f m)" % me.position.distance_to(foe.position))
	# Nada fica a crescer para sempre.
	await frames(240)
	check(g.flora.get_child_count() < 40, "The plants wither and are gone (%d left)" % g.flora.get_child_count())
	# O robô a mandar no BROTO guarda a distância.
	fresh([3, 7, 10], [0, 1, 5], 9.0)
	var b = Brain.new()
	b.setup(g, 0, 2)
	g.sides[0].brain = b
	var far := 0.0
	for k in 480:
		await step()
		far += g.leader(0).position.distance_to(g.leader(1).position) / 480.0
	check(far > 3.6 and g.sides[1].life < Rules.LIFE, "Played by the game, it keeps its distance (%.1f m on average)" % far)

## O FAÍSCA: a sequência passa para as costas do rival, a alavanca escolhe o fim, a investida dá três coisas, e as kunais.
func shadow() -> void:
	fresh([7, 3, 10], [0, 1, 5], 2.4)
	var me = g.leader(0)
	var foe = g.leader(1)
	var side := {"tras": false}
	await until(func():
		me.press("ataque")
		if (me.position - foe.position).normalized().z < -0.8:
			side.tras = true
		return foe.state == "voa", 5.0)
	check(side.tras and g.sides[0].combo >= 8, "FAÍSCA vanishes mid-combo and cuts from behind (%d hits)" % g.sides[0].combo)
	var ends := {}
	for route in [["cima", Vector2(0, 1)], ["baixo", Vector2(0, -1)], ["lado", Vector2(1, 0)]]:
		fresh([7, 3, 10], [0, 1, 5], 2.0)
		me = g.leader(0)
		foe = g.leader(1)
		me.lean = route[1]
		await until(func():
			me.press("ataque")
			return me.route == route[0] and me.connected, 5.0)
		me.lean = Vector2.ZERO
		var what := {"rival": 0.0, "dele": me.position.y, "roda": absf((foe.position - me.position).normalized().x)}
		for k in 40:
			await step()
			what.rival = maxf(what.rival, foe.position.y)
		ends[route[0]] = what
	check(ends.cima.rival > 1.9 and ends.baixo.rival < 1.2 and ends.lado.roda > 0.5, "The stick picks the ending: rising kick, from above or from the side (%s)" % str(ends))
	# A investida: a direito, passa por ele; para trás, um mortal que larga kunais; de lado, aparece-lhe nas costas.
	fresh([7, 3, 10], [0, 1, 5], 8.0)
	me = g.leader(0)
	foe = g.leader(1)
	me.press("investida")
	me.press("ataque")
	await until(func(): return g.sides[1].life < Rules.LIFE, 1.2)
	await frames(6)
	check(g.sides[1].life < Rules.LIFE and me.position.z < foe.position.z, "The dash cuts through the rival")
	fresh([7, 3, 10], [0, 1, 5], 2.4)
	me = g.leader(0)
	foe = g.leader(1)
	me.lean = Vector2(0, -1)
	me.press("investida")
	await frames(14)
	check(g.ninja.flying.size() + g.ninja.stuck.size() >= 3, "The backflip lets three kunais go")
	await frames(30)
	check(me.position.distance_to(foe.position) > 5.0 and me.grounded(), "The backflip lands far away (%.1f m)" % me.position.distance_to(foe.position))
	fresh([7, 3, 10], [0, 1, 5], 4.0)
	me = g.leader(0)
	foe = g.leader(1)
	foe.guarding = true
	await frames(12)
	me.lean = Vector2(1, 0)
	me.press("investida")
	me.press("ataque")
	await until(func(): return g.sides[1].life < Rules.LIFE, 1.0)
	check(foe.state == "atingido" and me.position.z < foe.position.z, "Stick to the side, it gets round a guard")
	# As kunais: vão a direito, espetam-se, e a do trovão leva-o até ao rival.
	fresh([7, 3, 10], [0, 1, 5], 8.0)
	me = g.leader(0)
	foe = g.leader(1)
	me.press("disparo")
	await until(func(): return g.sides[1].life < Rules.LIFE, 1.0)
	check(g.sides[1].life < Rules.LIFE and g.ninja.stuck.size() == 1 and me.position.distance_to(foe.position) > 6.0, "A kunai sticks in the rival")
	fresh([7, 3, 10], [0, 1, 5], 8.0)
	me = g.leader(0)
	foe = g.leader(1)
	me.press("b")
	await until(func(): return foe.state == "voa", 1.5)
	check(me.position.distance_to(foe.position) < 3.6, "The thunder kunai takes him to where it struck (%.1f m)" % me.position.distance_to(foe.position))
	await frames(260)
	check(g.ninja.flying.is_empty() and g.ninja.stuck.is_empty() and g.ninja._shades.is_empty(), "No kunai or shadow is left behind")
	# O robô a mandar nele está sempre em cima do rival.
	# (Numa luta só, um lançamento comprido muda tudo: vai de 2 a 7 m. Por isso são dez, com sementes fixas.)
	var far := 0.0
	var hurt := 0
	for fight in 10:
		fresh([7, 3, 10], [0, 1, 5], 9.0)
		seed(fight + 1)
		g.dice.seed = fight + 1
		var b = Brain.new()
		b.setup(g, 0, 2)
		g.sides[0].brain = b
		for k in 480:
			await step()
			far += g.leader(0).position.distance_to(g.leader(1).position) / 4800.0
		hurt += int(g.sides[1].life < Rules.LIFE * 0.9)
	check(far < 4.6 and hurt >= 8, "Played by the game, it is all over the rival (%.1f m on average, %d of 10 fights hurt it)" % [far, hurt])

## Os dois quietos outra vez, sem recomeçar a partida.
func again(gap: float, high := 0.0) -> void:
	g.arts.clear()
	for team in 2:
		var side: Dictionary = g.sides[team]
		side.life = Rules.LIFE
		side.guard = Rules.GUARD
		side.energy = 100.0
		side.combo_t = 0.0
		side.combo = 0
		side.weary = 0.0
		var f = g.leader(team)
		f.place(Vector3(0, high, (0.5 - team) * gap), Vector3(0, 0, -1.0 if team == 0 else 1.0))
		f.vel = Vector3.ZERO
		f.lean = Vector2.ZERO
		f.enter("salto" if high > 0.0 else "livre")
		f.loose()

## O que falha quando `me` faz este caminho todo: os gestos que não chegam ao rival.
func missed(me, route: String, gap: float) -> Array:
	var foe = g.leader(1 - me.team)
	var high := 2.4 if route == "ar" else 0.0
	again(gap, high)
	if route == "ar":
		foe.take_hit("ar", Vector3(0, 4, 0), 0.6)
	var many: int = 1 if route == "choque" else (me.kit[route] as Array).size()
	var first: int = me.blows
	var done := {}
	me.start_attack(route, 0)
	await until(func():
		if me.state == "ataque" and me.route == route:
			done[me.blows] = [String(me.hit.clip), me.connected or (done.get(me.blows, ["", false])[1] as bool)]
		if me.blows - first < many:
			me.press("ataque")
		else:
			me.take("ataque")
		return me.state != "ataque" or me.blows - first > many, 7.0)
	var bad: Array = done.values().filter(func(d): return not d[1]).map(func(d): return d[0])
	if done.size() < many:
		bad.append("%s: %d de %d" % [route, done.size(), many])
	return bad

## Cada robô luta à sua maneira: tudo o que os golpes pedem existe, todos os caminhos de todos chegam ao rival, e o que fazem aparecer
## arruma-se sozinho.
func styles() -> void:
	var lost := []
	for id in Rules.HITS:
		var h: Dictionary = Rules.HITS[id]
		for one in [h, h.get("fim", {}), h.get("ultimo", {})]:
			for what in [one.get("arte", ""), one.get("prepara", "")]:
				if what != "" and not g.arts.knows(what):
					lost.append("%s: %s" % [id, what])
	check(lost.is_empty(), "Everything a blow makes appear exists (missing %s)" % str(lost))
	var schools := {}
	var strings := {}
	for skin in range(12) + Rules.OWN.keys().filter(func(k): return k != Rules.DUMMY):
		var kit: Dictionary = Rules.kit_of(skin)
		schools[kit.escola] = true
		strings[str(kit.base)] = true
	check(schools.size() == 17 and strings.size() == 17, "Seventeen ways of fighting, none like another")
	for skin in [0, 1, 2, 4, 5, 6, 8, 9, 10, 11, 21, 16]:
		var base: int = Rules.base_of(skin)
		fresh([base, 3 if base != 3 else 7, 7], [0 if base != 0 else 8, 3, 7], 2.0)
		var me = g.leader(0)
		if skin != base:
			me.dress(skin)
			me.loose()
			await step()
		var bad := []
		for route in ["base", "cima", "baixo", "lado", "ar", "choque"]:
			bad += await missed(me, route, 2.4 if route != "lado" else minf(me.reach(), 3.0))
		check(bad.is_empty(), "%s: every blow of his reaches the rival (missed %s)" % [me.kit.escola, str(bad)])
		# Nada do que saiu dos golpes fica no ringue (as luas e os punhos de sucata são do corpo, ficam com ele).
		await frames(150)
		var stay: Array = []
		for node in g.arts._own.values():
			if is_instance_valid(node) and node.visible and not (me.kit.escola in ["iman", "astros"]):
				stay.append(node.name)
		check(stay.is_empty() and g.arts._held.is_empty() and g.arts._worn.is_empty() and g.arts._wait.is_empty(), "%s: the ring is clean afterwards (%s)" % [me.kit.escola, str(stay)])
	# As luas da ÓRBITA e os punhos do MAGNUS andam com quem está a lutar, e vão-se embora com quem sai.
	for skin in [2, 11]:
		fresh([skin, 3, 7], [0, 5, 1], 3.0)
		await frames(40)
		var many: int = 3 if skin == 2 else 2
		var about := func() -> int: return g.arts._own.values().filter(func(n): return is_instance_valid(n) and n.visible).size()
		var near: bool = g.arts._own.values().all(func(n): return n.global_position.distance_to(g.leader(0).chest()) < 2.4)
		check(about.call() == many and near, "%s has his %d companions about him" % [g.leader(0).kit.escola, many])
		g.change_leader(0, 1)
		await frames(60)
		check(g.leader(0).skin != skin and about.call() == 0, "They leave with him")
	g.arts.clear()
	await process_frame
	await process_frame
	check(g.arts.get_child_count() == 0 and g.arts._own.is_empty() and g.arts._yard.is_empty(), "Cleared, nothing of theirs is left")

## Quem agarra tem sempre de largar: quando acaba, quando leva um golpe, quando o rival troca, quando falha e quando a ronda acaba.
## Há madeira nesta malha? (o acabamento 1 é a casca: raízes, troncos, a árvore)
func woody(mesh: Mesh) -> bool:
	if not mesh is ArrayMesh:
		return false
	for k in mesh.get_surface_count():
		var paint = mesh.surface_get_arrays(k)[Mesh.ARRAY_COLOR]
		if paint != null and Array(paint).any(func(c): return c.a > 0.95):
			return true
	return false

## A transformação: outro corpo, outro campo, outra música e outros golpes, por um tempo, e depois tudo como era.
func forms() -> void:
	const CORRUPT := [12, 13, 14, 15, 17, 18, 19, 20]
	check(range(12).all(func(k): return not int(Rules.kit_of(k).desperta) in CORRUPT), "Nobody awakens into a corrupted robot")
	fresh([3, 7, 10], [0, 1, 5], 3.0)
	var me = g.leader(0)
	var foe = g.leader(1)
	var rest: String = g.sound._tunes[g.sound._tune].get_meta("what", "")
	g.sides[0].life = 200.0
	check(g.awaken(0) and g.phase == "cena" and me.skin == 3, "BROTO closes up in a bud")
	await until(func(): return me.awake, 4.0)
	var body: Array = me.robot.find_children("*", "MeshInstance3D", true, false).filter(func(n): return n.mesh != null and not String(n.name).begins_with("Flash"))
	var seen_now := func() -> int: return body.filter(func(n): return n.layers != 0).size()
	var early: int = seen_now.call()
	await frames(24)
	var half: int = seen_now.call()
	check(early < body.size() * 0.2 and half > early and half < body.size(), "The new body puts itself together piece by piece (%d, then %d of %d)" % [early, half, body.size()])
	check(await until(func(): return g.phase == "luta", 7.0) and me.awake and me.skin == 83 and me.base == 3 and g.called(me.skin) == tr("BROTO EM FLOR"), "And blooms into a body of its own")
	check(me.robot.has_node("Head/RSprout") and me.robot.has_node("RFlower0") and me.robot.has_node("RRibbon1") and Robots.missing.is_empty(), "With flowers, leaf wings and ribbons, nothing missing")
	check(me.kit.escola == "florido" and me.kit.base != Rules.kit_of(3).base and g.sides[0].awake_t > Rules.AWAKE_TIME - 2.0, "Its own way of fighting, for a while")
	check(body.all(func(n): return is_instance_valid(n) and n.layers != 0 and n.material_overlay == null) and g.forms._mounts.is_empty(), "And by the time the fight resumes it is whole")
	var tune: String = g.sound._tunes[g.sound._tune].get_meta("what", "")
	check(tune == "musica_flor" and tune != rest, "Its own music")
	await until(func(): return g.forms.much >= 1.0 and g.forms.reach > 20.0, 3.0)
	check(g.forms.who == me and g.garden._place.visible and g.forms._now.clima.a > 0.3 and g.garden._giants.any(func(o): return o.k > 0.9), "And its garden over the whole field")
	# Todos os golpes chegam, fazem mais mossa e não têm madeira nenhuma.
	var seen := {}
	var wood := {}
	var look := func() -> void:
		for home in [g.flora, g.garden, g.powers]:
			for node in home.find_children("*", "GeometryInstance3D", true, false):
				var mesh = node.mesh if node is MeshInstance3D else (node.multimesh.mesh if node is MultiMeshInstance3D and node.multimesh != null else null)
				if mesh != null and not seen.has(mesh):
					seen[mesh] = true
					if woody(mesh):
						wood[Flora._kit.find_key(mesh)] = true
	var missed := []
	for blow in [["base", 0], ["base", 1], ["base", 2], ["base", 3], ["base", 4], ["base", 5], ["cima", 0], ["baixo", 0], ["lado", 0], ["choque", 0], ["perto", 0]]:
		for f in [me, foe]:
			f.loose()
			f.vel = Vector3.ZERO
		g.phase = "luta"
		me.position = Vector3(0, 0, 1.0 if blow[0] == "perto" else 2.6)
		foe.position = Vector3(0, 0, -1.0 if blow[0] == "perto" else -2.6)
		foe.safe = 0.0
		g.sides[1].life = Rules.LIFE
		me.face(foe.position)
		me.start_attack(blow[0], blow[1])
		await until(func():
			look.call()
			return g.sides[1].life < Rules.LIFE, 1.6)
		if g.sides[1].life >= Rules.LIFE:
			missed.append(blow)
		for k in 20:
			await step()
			look.call()
	check(missed.is_empty(), "Every flower blow lands (missed %s)" % str(missed))
	check(wood.is_empty() and seen.size() > 12, "Flowers, leaves and rose branches, no wood at all (%d shapes, wood %s)" % [seen.size(), str(wood.keys())])
	var hits_for := []
	for awake in [false, true]:
		fresh([3, 7, 10], [0, 1, 5], 2.0)
		if awake:
			g.awoken(g.leader(0))
		g.strike(g.leader(0), g.leader(1), {"dano": 30.0, "tipo": "leve", "tom": Color.WHITE, "para": 0.0})
		hits_for.append(Rules.LIFE - g.sides[1].life)
	check(hits_for[1] > hits_for[0] * 1.1, "The same blow hurts more (%.1f against %.1f)" % [hits_for[1], hits_for[0]])
	# A defesa dele: a flor com espinhos pica quem insiste.
	fresh_blooming(1.6)
	me = g.leader(0)
	foe = g.leader(1)
	me.guarding = true
	await until(func(): return me.state == "guarda", 1.0)
	await frames(20)
	check(g.garden._shields.has(me.id) and g.garden._shields[me.id].on and not g.flora._buds.has(me.id), "It guards behind an open flower, not in a bud")
	var hurt: float = g.sides[1].life
	var hits := [0]
	await until(func():
		if foe.state == "livre":
			foe.position = me.position + me.ahead() * 1.6
			foe.face(me.position)
			foe.start_attack("base", 0)
			hits[0] += 1
		return g.sides[1].life < hurt, 6.0)
	check(g.sides[1].life == hurt - Rules.PRICK and foe.state == "atingido" and hits[0] == 3, "Whoever insists gets pricked by the third blow (%d, %s)" % [hits[0], foe.state])
	me.guarding = false
	await until(func(): return me.state != "guarda" and not g.garden._shields.has(me.id), 2.0)
	check(not g.garden._shields.has(me.id), "And the flower closes")
	# O rival também se transforma: o campo passa a ser dele, e volta quando ele acaba.
	g.awoken(foe)
	check(g.forms.who == foe and g.forms.other == me and g.forms.halved() and g.garden._open, "Both transformed, the field is split in two worlds")
	g._sleep(g.sides[1])
	check(g.forms.who == me and g.garden._open, "Then it goes back to the garden")
	await until(func(): return not g.forms.halved(), 3.0)
	check(not g.forms.halved() and g.forms._lays.size() == 1 and g.forms._lays[0].base == 3 and g.garden._place.visible, "Which sweeps the other one away")
	# O tempo dela acaba.
	g.sides[0].awake_t = 0.05
	await until(func(): return not me.awake, 1.0)
	check(not me.awake and me.skin == 3 and me.kit.escola == "jardim" and g.forms.who == null, "The bloom ends and BROTO is BROTO again")
	check(g.sound._tunes[g.sound._tune].get_meta("what", "") == rest, "The arena's music comes back")
	await until(func(): return g.forms.much <= 0.0 and not g.garden._place.visible, 4.0)
	await frames(130)
	check(not g.garden._place.visible and not g.forms.seen() and g.forms._now.clima.a < 0.02, "And so does the arena (%s, %s, %s)" % [g.garden._place.visible, g.forms.seen(), g.forms._now.clima.a])
	# Uma forma ainda ativa passa à ronda seguinte sem renovar o tempo.
	g.awoken(me)
	await frames(30)
	var left: float = g.sides[0].awake_t
	g.next_round()
	check(g.forms.who == me and g.forms._lays.size() == 1 and g.garden._open and me.awake and g.sides[0].awake_t == left, "Only the active garden returns for the next round")
	# E os outros têm, por agora, o seu campo de energia.
	var plainly := []
	for base in range(12):
		if base == 3:
			continue
		var place: Dictionary = Forms.place_of(g.leader(0) if base == g.leader(0).base else {"base": base, "shot": Color("ff8a2a")})
		if not place.has_all(["ceu_a", "ceu_b", "key", "fill", "chao", "ar", "clima", "musica", "estilo"]):
			plainly.append(base)
	check(plainly.is_empty(), "The others bring a field of energy of their own colour")

func tune() -> String:
	return g.sound._tunes[g.sound._tune].get_meta("what", "")

## O que se pede a cada transformação com corpo, campo, música, golpes e defesa só seus. Fica-se com ela acordada.
func form_of(base: int, called: String, school: String, song: String, parts: Array) -> void:
	var mates: Array = [3, 10, 6].filter(func(k): return k != base)
	fresh([base, mates[0], mates[1]], [0, 1, 5], 3.0)
	var me = g.leader(0)
	var foe = g.leader(1)
	var rest := tune()
	var usual: Dictionary = Rules.kit_of(base)
	g.sides[0].life = 200.0
	check(g.awaken(0) and g.phase == "cena" and me.skin == base, "%s: the scene starts" % called)
	check(await until(func(): return g.phase == "luta", 7.0) and me.awake and me.skin == 80 + base and me.base == base and g.called(me.skin) == tr(called), "And it turns into a body of its own")
	check(parts.all(func(p): return me.robot.has_node(p)) and Robots.missing.is_empty(), "With new things all over it (missing %s)" % str(parts.filter(func(p): return not me.robot.has_node(p)) + Robots.missing.keys()))
	check(me.kit.escola == school and me.kit.base != usual.base and me.kit.a == usual.a and me.kit.ult == usual.ult and g.sides[0].awake_t > Rules.AWAKE_TIME - 2.0, "Its own way of fighting, for a while")
	check(tune() == song and song != rest and ResourceLoader.exists("res://audio/sfx/fight/%s.ogg" % song), "Its own music (%s)" % tune())
	await until(func(): return g.forms.much >= 1.0 and g.forms.reach > 20.0, 3.0)
	await frames(60)
	var w: Dictionary = g.forms.world._made[base]
	var grown: int = w.things.filter(func(o): return float(o.k) > 0.9).size()
	check(g.forms.who == me and w.node.visible and g.forms.seen() and grown > w.things.size() / 2, "And its own world over the whole field (%d of %d things)" % [grown, w.things.size()])
	var bad := []
	for route in me.kit:
		if me.kit[route] is Array and route in ["base", "cima", "baixo", "lado", "costas", "ar"]:
			bad += await missed(me, route, 2.2)
	bad += await missed(me, "choque", 4.0)
	check(bad.is_empty(), "Every new blow lands (missed %s)" % str(bad))
	# Dá mais dano.
	var hurts := []
	for awake in [false, true]:
		fresh([base, mates[0], mates[1]], [0, 1, 5], 2.0)
		if awake:
			g.awoken(g.leader(0))
		g.strike(g.leader(0), g.leader(1), {"dano": 30.0, "tipo": "leve", "tom": Color.WHITE, "para": 0.0})
		hurts.append(Rules.LIFE - g.sides[1].life)
	check(hurts[1] > hurts[0] * 1.1, "The same blow hurts more (%.1f against %.1f)" % [hurts[1], hurts[0]])
	# A defesa dela: quem insiste paga ao terceiro golpe.
	fresh([base, mates[0], mates[1]], [0, 1, 5], 1.6)
	me = g.leader(0)
	foe = g.leader(1)
	g.awoken(me)
	me.guarding = true
	await until(func(): return me.state == "guarda", 1.0)
	await frames(20)
	check(g.forms.mod(me)._shields.has(me.id) and g.forms.mod(me)._shields[me.id].on, "It has a guard of its own")
	var life: float = g.sides[1].life
	var hits := [0]
	await until(func():
		if foe.state == "livre":
			foe.position = me.position + me.ahead() * 1.6
			foe.face(me.position)
			foe.start_attack("base", 0)
			hits[0] += 1
		return g.sides[1].life < life, 6.0)
	check(g.sides[1].life == life - Rules.PRICK and foe.state == "atingido" and hits[0] == 3, "Whoever insists pays for it at the third blow (%d, %s)" % [hits[0], foe.state])
	me.guarding = false
	await until(func(): return me.state != "guarda" and not g.forms.mod(me)._shields.has(me.id), 2.0)
	check(not g.forms.mod(me)._shields.has(me.id), "And the guard puts itself away")
	# O tempo acaba e tudo volta ao que era.
	g.sides[0].awake_t = 0.05
	await until(func(): return not me.awake, 1.0)
	check(not me.awake and me.skin == base and me.kit.escola == usual.escola and g.forms.who == null and tune() == rest, "It ends and he is himself again, with the arena's music")
	await until(func(): return not g.forms.seen() and not w.node.visible, 4.0)
	check(not w.node.visible and not g.forms.seen(), "The world goes away")
	g.awoken(me)
	await frames(30)
	g.next_round()
	await frames(2)
	check(g.forms.who == me and g.forms._lays.size() == 1 and g.forms._lays[0].base == base and me.awake and g.forms._mounts.is_empty(), "The active form continues without replaying its entrance")
	fresh([base, mates[0], mates[1]], [0, 1, 5], 2.4)
	g.awoken(g.leader(0))

## O FAÍSCA CELESTE: oito tambores às costas, um por golpe, e ao oitavo cai o céu.
func thunder() -> void:
	await form_of(7, "FAÍSCA CELESTE", "trovao", "musica_trovao", ["Head"])
	var me = g.leader(0)
	var foe = g.leader(1)
	var god = g.forms.mod(me)
	check(Floater.drums(me.robot).size() == 8, "Eight drums on his back (%d)" % Floater.drums(me.robot).size())
	var lit := func() -> int: return Floater.drums(me.robot).filter(func(d): return d.lit).size()
	var soft := {"dano": 4.0, "tipo": "leve", "tom": Color.WHITE, "para": 0.0}
	for k in 7:
		foe.safe = 0.0
		g.strike(me, foe, soft)
	check(lit.call() == 7 and god._lit[me.id] == 7.0, "Every blow lights one (%d)" % lit.call())
	var before: float = g.sides[1].life
	foe.safe = 0.0
	g.strike(me, foe, soft)
	var after: float = g.sides[1].life
	check(after < before and after > before - 12.0 and god._lit[me.id] == 0.0, "The eighth calls the thunder")
	check(await until(func(): return g.sides[1].life < after - 20.0, 1.0) and foe.state in ["voa", "atingido", "chao"], "Which falls on the rival a moment later (%.0f, %s)" % [after - g.sides[1].life, foe.state])
	check(lit.call() == 0 and god._lit[me.id] == 0.0, "And they go dark again")
	# Quem sai de lá a tempo escapa.
	g.sides[1].life = Rules.LIFE
	again(2.4)
	god._lit[me.id] = 7.0
	g.strike(me, foe, soft)
	after = g.sides[1].life
	foe.loose()
	foe.enter("livre")
	foe.position += foe.ahead().cross(Vector3.UP) * 4.0
	await frames(40)
	check(g.sides[1].life == after, "Whoever gets out in time escapes it")
	# Uma rajada não os acende todos de uma vez.
	again(2.4)
	god._lit[me.id] = 0.0
	for k in 6:
		foe.safe = 0.0
		g.strike(me, foe, soft.merged({"vezes": 6}))
	check(absf(god._lit[me.id] - 2.04) < 0.05, "A flurry counts for less (%.2f)" % god._lit[me.id])
	# Na ultimate, oito tambores enormes à roda do rival, que saem de cena com ela.
	again(3.0)
	g.sides[1].life = 400.0
	me.press("ult")
	await until(func(): return god._choir.size() == 8, 4.0)
	check(god._choir.size() == 8, "His TROVOADA brings eight giant drums (%d)" % god._choir.size())
	await until(func(): return g.phase == "luta", 9.0)
	await frames(10)
	check(god._choir.is_empty(), "And they leave with it")

## O REI DOS MARES: tridente na direita, gancho na esquerda, perna de pau; cada golpe sobe a maré e, com ela cheia, sai uma baleia.
func tides() -> void:
	await form_of(9, "REI DOS MARES", "mare", "musica_mar", ["Head"])
	var me = g.leader(0)
	var foe = g.leader(1)
	var king = g.forms.mod(me)
	var many := func(what: String) -> int: return me.robot.find_children(what, "Node3D", true, false).size()
	check(many.call("RHelm") == 1 and many.call("RSail?") == 2 and many.call("RTail?") == 2 and many.call("RFish?") == 3 and many.call("RParrot") == 1, "The wheel, the sails, the fish and the parrot came aboard")
	check(me.eye().y > 1.48, "And he stands taller (eyes at %.2f)" % me.eye().y)
	# O tridente: de pé quando está quieto, e no seguimento do braço quando espeta. O braço nunca passa a canhão.
	await frames(40)
	var spear: Dictionary = king._spears[me.id]
	check(spear.node.visible and spear.way.y > 0.92 and me._deploy < 0.05, "At rest the trident stands in his fist (%.2f)" % spear.way.y)
	again(2.6)
	me.start_attack("base", 0)
	await until(func(): return me.connected, 1.0)
	var arm: Array = me.limb_ends("r")
	check((arm[1] - arm[0]).normalized().dot(spear.way) > 0.95 and spear.node.global_position.distance_to(arm[0]) < 1.0, "And follows his arm when he thrusts (%.2f)" % (arm[1] - arm[0]).normalized().dot(spear.way))
	check(foe.position.distance_to(arm[1]) < 2.2, "With its point on the rival (%.1f)" % foe.position.distance_to(arm[1]))
	# A maré.
	var soft := {"dano": 4.0, "tipo": "leve", "tom": Color.WHITE, "para": 0.0}
	again(2.4)
	king._tide[me.id] = 0.0
	for k in 7:
		foe.safe = 0.0
		g.strike(me, foe, soft)
	check(king._tide[me.id] == 7.0, "Every blow raises the tide (%.1f)" % king._tide[me.id])
	var before: float = g.sides[1].life
	foe.safe = 0.0
	g.strike(me, foe, soft)
	var after: float = g.sides[1].life
	check(after < before and after > before - 12.0 and king._tide[me.id] == 0.0, "The eighth calls the whale")
	check(await until(func(): return g.sides[1].life < after - 20.0, 1.2) and foe.state in ["voa", "atingido", "chao"], "Which comes up under the rival a moment later (%.0f, %s)" % [after - g.sides[1].life, foe.state])
	check(king._tide[me.id] == 0.0, "And the whale itself raises nothing")
	g.sides[1].life = Rules.LIFE
	again(2.4)
	king._tide[me.id] = 7.0
	g.strike(me, foe, soft)
	after = g.sides[1].life
	foe.loose()
	foe.enter("livre")
	foe.position += foe.ahead().cross(Vector3.UP) * 4.0
	await frames(40)
	check(g.sides[1].life == after, "Whoever gets out in time escapes it")
	again(2.4)
	king._tide[me.id] = 0.0
	for k in 6:
		foe.safe = 0.0
		g.strike(me, foe, soft.merged({"vezes": 6}))
	check(absf(king._tide[me.id] - 2.04) < 0.05, "A flurry counts for less (%.2f)" % king._tide[me.id])
	# No mar o chão não parte.
	check(g.forms.sea(Vector3.ZERO), "The field is his sea")
	var loose: int = g.props.get_child_count()
	g.props.crack(Vector3(1, 0, 1), 1.0)
	g.props.wedge(Vector3(1, 0, -1), Vector3.FORWARD, 0.6)
	check(g.props.get_child_count() == loose, "Where nothing cracks: it splashes")
	# A onda da investida.
	again(5.0)
	me.go = Vector3(0, 0, 1)
	me.press("investida")
	await frames(6)
	check(king._surf.has(me.id), "He dashes on top of a wave")
	me.go = Vector3.ZERO
	await until(func(): return not king._surf.has(me.id), 2.0)
	check(not king._surf.has(me.id), "Which breaks when he stops")
	# A ultimate: o navio dele, com ele à proa; no fim não fica nada no campo e as contas são as do SAQUE.
	again(3.0)
	g.sides[1].life = 420.0
	g.sides[0].awake_t = 20.0
	me.press("ult")
	await until(func(): return not king._set.is_empty(), 4.0)
	check(king._set.size() == 1 and king._set[0].node.is_inside_tree(), "His ultimate brings the ship")
	await until(func(): return king._set.is_empty() or float(king._set[0].t) > 0.45, 1.0)
	check(me.position.y > 1.0 and me.state == "ult", "With him at the bow (%.1f m up)" % me.position.y)
	await until(func(): return g.phase == "luta", 9.0)
	await frames(10)
	var hurt: float = 420.0 - g.sides[1].life
	check(king._set.is_empty() and me.position.y < 0.1, "Which goes down with the scene")
	check(absf(hurt - (238.0 * 1.2 + 24.0 * Rules.AWAKE_FORCE) * float(me.kit.forca)) < 1.0, "It takes what SAQUE does, and the blow that opens it (%.0f)" % hurt)

## As coisas dos dois mundos que cresceram do lado errado da fronteira: [as do jardim, as das nuvens, quantas há ao todo].
func strays() -> Array:
	var F = g.forms
	var way := Vector2(sin(F._yaw), cos(F._yaw))
	var god: float = 1.0 if F._lays[0].base == 7 else -1.0
	var out := [0, 0, 0, 0]
	for one in g.garden._giants:
		if float(one.k) > 0.95:
			out[2] += 1
			if (Vector2(one.at.x, one.at.z).dot(way) - F._edge) * god > 0.6:
				out[0] += 1
	for one in F.world._made[7].things:
		if float(one.k) > 0.95:
			out[3] += 1
			if (Vector2(one.at.x, one.at.z).dot(way) - F._edge) * god < -0.6:
				out[1] += 1
	return out

## Os dois transformados: o campo parte-se ao meio e a fronteira anda com a luta.
func worlds() -> void:
	fresh([7, 0, 10], [3, 0, 1], 3.0)
	var me = g.leader(0)
	var foe = g.leader(1)
	var F = g.forms
	g.awoken(foe)
	await until(func(): return F.reach > 40.0, 5.0)
	check(not F.halved() and g.garden._open and not F.world.on(7), "First the garden has the whole field")
	g.awoken(me)
	check(F.halved() and F.who == me and F.other == foe and g.garden._open and F.world.on(7) and tune() == "musica_trovao", "Then the clouds come from the other side, with their music")
	await until(func(): return F._lays[0].reach > 40.0, 5.0)
	await frames(60)
	var way := Vector3(sin(F._yaw), 0, cos(F._yaw))
	check(F._lays[0].met and me.position.dot(way) > F._edge + 0.5 and foe.position.dot(way) < F._edge - 0.5, "Each one stands in his own world (%.1f, %.1f, %.1f)" % [me.position.dot(way), F._edge, foe.position.dot(way)])
	var s := strays()
	check(s[0] == 0 and s[1] == 0 and s[2] > 3 and s[3] > 6, "Nothing grows on the wrong side (%s)" % str(s))
	# Quem está a ganhar empurra o mundo do outro.
	var before: float = F._edge
	g.sides[1].life = Rules.LIFE * 0.35
	await frames(90)
	check(F._edge < before - 1.5, "The winner's world gains ground (%.1f to %.1f)" % [before, F._edge])
	g.sides[1].life = Rules.LIFE
	g.sides[0].life = Rules.LIFE * 0.35
	await frames(110)
	check(F._edge > before + 1.5, "And loses it when he is losing (%.1f)" % F._edge)
	g.sides[0].life = Rules.LIFE
	# Uma passagem rápida para trás do outro não vira o mundo; ficar lá sim.
	await frames(60)
	var yaw: float = F._yaw
	me.position = Vector3(0, 0, -3.0)
	foe.position = Vector3.ZERO
	await frames(30)
	check(absf(angle_difference(yaw, F._yaw)) < 0.8, "A quick pass behind the rival does not turn the world round")
	for k in 260:
		me.position = Vector3(0, 0, -3.0)
		foe.position = Vector3.ZERO
		await step()
	check(absf(angle_difference(yaw, F._yaw)) > 2.6, "Staying there does")
	# Numa ultimate o campo é todo de quem a faz; depois volta a haver dois mundos.
	again(3.0)
	g.sides[1].life = 400.0
	me.press("ult")
	await until(func(): return g.phase == "cena", 2.0)
	await until(func(): return F._edge < -g.map.wall, 1.5)
	check(g.phase == "cena" and F._edge < -g.map.wall, "During an ultimate the whole field is his (%.1f)" % F._edge)
	await until(func(): return g.phase == "luta", 9.0)
	await until(func(): return absf(F._edge) < 8.0, 3.0)
	check(F.halved() and absf(F._edge) < 8.0, "Then the two worlds are back (%.1f)" % F._edge)
	# O mais velho acaba primeiro: as nuvens varrem o jardim.
	g._sleep(g.sides[1])
	check(F.who == me and F.other == null and F.halved() and tune() == "musica_trovao", "The bloom ends")
	await until(func(): return not F.halved(), 3.0)
	await frames(70)
	check(not F.halved() and not g.garden._place.visible and F.world.on(7) and F._lays[0].base == 7, "And the clouds sweep the garden away")
	# E ao contrário: acaba o mais novo e fica o jardim.
	g.awoken(foe)
	await frames(40)
	g.awoken(foe)
	g._sleep(g.sides[1])
	await frames(10)
	check(F.who == me and g.sound._tunes[g.sound._tune].get_meta("what", "") == "musica_trovao", "Whoever stays keeps his music")
	await until(func(): return not F.halved(), 3.0)
	g._sleep(g.sides[0])
	check(F.who == null and tune() == g.map_tune() if g.has_method("map_tune") else F.who == null, "Then the other one ends too")
	await until(func(): return not F.seen(), 4.0)
	check(not F.seen() and F._lays.is_empty() and F._now.clima.a < 0.02, "And the field is itself again")
	# Dois da mesma forma: um só mundo.
	fresh([3, 0, 10], [3, 0, 1], 3.0)
	g.awoken(g.leader(0))
	await frames(20)
	g.awoken(g.leader(1))
	check(not F.halved() and F.other != null, "Two of the same share one world")
	g._sleep(g.sides[1])
	check(F.who == g.leader(0) and g.garden._open and F.seen(), "Which stays while one of them does")
	g.next_round()
	check(F.seen() and F._lays.size() == 1 and F.who == g.leader(0) and F.other == null and g.garden._open, "Only the unexpired form brings its world to the next round")

## Uma luta com o BROTO já em flor, sem ver a cena.
func fresh_blooming(gap: float) -> void:
	fresh([3, 7, 10], [0, 1, 5], gap)
	g.awoken(g.leader(0))

func grips() -> void:
	var seen := 0
	for skin in [4, 6, 9]:
		var kit: Dictionary = Rules.KITS[skin]
		var mine := {}
		for route in ["base", "cima", "baixo", "lado", "ar"]:
			for k in (kit[route] as Array).size():
				if Rules.HITS[kit[route][k]].has("agarra") and route != "ar":
					mine[kit[route][k]] = [route, k]
		if mine.is_empty():
			continue
		seen += mine.size()
		fresh([skin, 3, 7], [0, 5, 1], 1.8)
		var me = g.leader(0)
		var foe = g.leader(1)
		for id in mine:
			var at: Array = mine[id]
			# Até ao fim: agarra, leva-o, larga-o e bate.
			again(1.8)
			me.start_attack(at[0], at[1])
			var took: bool = await until(func(): return foe.held(), 1.0)
			var ends: bool = await until(func(): return not foe.held(), 3.0)
			await until(func(): return foe.state in ["livre", "guarda"], 5.0)
			check(took and ends and g.sides[1].life < Rules.LIFE - 20.0 and foe.state == "livre" and foe.position.y > -0.01 and me.state == "livre", "%s: grabbed, thrown, and both free again" % id)
			# Um golpe em quem agarra solta o agarrado.
			again(1.8)
			me.start_attack(at[0], at[1])
			await until(func(): return foe.held(), 1.0)
			me.take_hit("leve", Vector3(0, 0, 1), 0.3)
			await frames(2)
			check(not foe.held() and foe.state != "preso", "%s: hitting him makes him let go" % id)
			# Quem está agarrado também pode trocar.
			again(1.8)
			me.start_attack(at[0], at[1])
			await until(func(): return foe.held(), 1.0)
			g.sides[1].swaps = 2.0
			foe.press("guarda")
			await frames(2)
			check(not foe.held() and foe.state != "preso" and g.sides[1].swaps < 2.0, "%s: the swap gets him out" % id)
			# Falhar não o deixa a fazer a cena sozinho.
			again(8.0)
			me.start_attack(at[0], at[1])
			await until(func(): return me.state != "ataque", 2.0)
			check(me.state != "ataque" and foe.state == "livre" and g.sides[1].life == Rules.LIFE, "%s: missing, he goes back to his guard" % id)
		# A ronda acaba com ele nas mãos.
		again(1.8)
		var last: Array = mine.values()[0]
		me.start_attack(last[0], last[1])
		await until(func(): return foe.held(), 1.0)
		g.clock = 0.0
		await until(func(): return g.phase == "luta" and g.round_no == 2, 12.0)
		await frames(10)
		check(g.leader(0).state != "preso" and g.leader(1).state != "preso" and g.arts._held.is_empty(), "%s: the bell frees him" % kit.escola)
	check(seen >= 3, "The grabs were tried (%d)" % seen)

## O ECLIPSE RUBRO: a foice puxa, roda, é atirada e volta-lhe sempre à mão.
func reaper() -> void:
	fresh([5, 3, 10], [0, 1, 7], 2.4)
	var me = g.leader(0)
	var foe = g.leader(1)
	check(me.kit.escola == "vazio" and me.blade(), "ECLIPSE fights with his sword")
	me.dress(16)
	me.loose()
	await step()
	check(me.scythe() and me.blade() and me.kit.ult == "singularidade" and me.reach() > 3.0, "Awakened, he fights with the scythe")
	# O combo inteiro, e o puxão a meio dele: o rival fica-lhe ao pé.
	var near := {"antes": 0.0, "depois": 99.0, "golpes": []}
	await until(func():
		me.press("ataque")
		if me.state == "ataque" and not me.hit.clip in near.golpes:
			near.golpes.append(me.hit.clip)
		if me.state == "ataque" and me.hit.has("puxa") and not me._struck:
			near.antes = me.position.distance_to(foe.position)
		if near.antes > 0.0 and foe.position.y < 0.5 and near.golpes.size() < 5:
			near.depois = minf(near.depois, me.position.distance_to(foe.position))
		return foe.state == "voa", 6.0)
	check(near.golpes.size() == 6 and foe.state == "voa" and g.sides[0].combo >= 9, "His six blows end with the rival in the air (%s, %d hits)" % [near.golpes, g.sides[0].combo])
	check(near.depois < 2.3, "The blade drags the rival to him (%.1f m, from %.1f)" % [near.depois, near.antes])
	fresh([5, 3, 10], [0, 1, 7], 3.0)
	me = g.leader(0)
	foe = g.leader(1)
	me.dress(16)
	me.loose()
	foe.position = me.position + Vector3(0, 0, -3.2)
	g.strike(me, foe, Rules.HITS.foi_puxa, me.position)
	await frames(30)
	check(me.position.distance_to(foe.position) < 2.4, "Even from the tip of the scythe (%.1f m)" % me.position.distance_to(foe.position))
	# Atirada: sai-lhe da mão, morde três vezes e volta com o rival.
	fresh([5, 3, 10], [0, 1, 7], 5.0)
	me = g.leader(0)
	foe = g.leader(1)
	me.dress(16)
	me.loose()
	await step()
	var gun: Node3D = me.robot.get_node("Gun")
	me.start_attack("lado", 0)
	var threw: bool = await until(func(): return g.reaper.away(me), 1.0)
	check(threw and not gun.visible and g.reaper.get_child_count() == 1, "The thrown scythe leaves his hand")
	await until(func(): return not g.reaper.away(me), 2.0)
	await frames(24)
	check(gun.visible and g.reaper.get_child_count() == 0 and g.sides[0].combo >= 3, "It bites and comes back to his hand (%d hits)" % g.sides[0].combo)
	check(me.position.distance_to(foe.position) < 3.6, "It brings the rival along (%.1f m)" % me.position.distance_to(foe.position))
	# Se levar um golpe, se voltar a ser ECLIPSE ou se a ronda acabar com ela no ar, volta na mesma.
	for how in ["golpe", "volta", "ronda", "ataque"]:
		fresh([5, 3, 10], [0, 1, 7], 5.0)
		me = g.leader(0)
		foe = g.leader(1)
		me.dress(16)
		me.loose()
		await step()
		me.start_attack("lado", 0)
		await until(func(): return g.reaper.away(me), 1.0)
		await frames(3)
		match how:
			"golpe": g.strike(foe, me, Rules.HITS.foi_volta, foe.position)
			"volta": me.dress(5)
			"ronda": g.reaper.clear()
			"ataque":
				me.loose()
				me.start_attack("base", 0)
		var back: bool = await until(func(): return not g.reaper.away(me), 1.2)
		# (Quem está para sair só sai num fotograma a sério.)
		await process_frame
		await process_frame
		var hand: Node3D = me.robot.get_node_or_null("Gun")
		check(back and (hand == null or hand.visible) and g.reaper.get_child_count() == 0, "The scythe comes back whatever happens (%s: %s, %d)" % [how, back, g.reaper.get_child_count()])
	# A mão esquerda do ECLIPSE com a espada continua a segurar o vazio.
	fresh([5, 3, 10], [0, 1, 7], 5.0)
	me = g.leader(0)
	await frames(4)
	var held: float = me.motion.loose
	me.dress(16)
	me.loose()
	await frames(4)
	check(held == 0.0 and me.motion.loose == 1.0, "Only the scythe frees his left arm")
	# O robô a mandar nele acerta-lhe a sério.
	var hurt := 0
	for fight in 3:
		fresh([5, 3, 10], [0, 1, 7], 8.0)
		seed(fight + 1)
		g.leader(0).dress(16)
		g.leader(0).loose()
		var b = Brain.new()
		b.setup(g, 0, 2)
		g.sides[0].brain = b
		await frames(420)
		hurt += int(g.sides[1].life < Rules.LIFE * 0.9)
	check(hurt == 3, "Played by the game, the scythe hurts (%d of 3 fights)" % hurt)

## O estalo da corrida, nas lutas.
## As lâminas: o rival fica branco, saltam lascas, o mundo pára, e o crescente fica no ar; quem bate com os punhos não faz nada disto.
func steel() -> void:
	for skin in [7, 10, 5]:
		fresh([skin, 3, 0], [8, 1, 9], 1.6)
		var me = g.leader(0)
		var foe = g.leader(1)
		await until(func():
			me.press("ataque")
			return g.sides[1].life < Rules.LIFE, 1.5)
		await step()
		var lit: bool = foe.white > 0.0 and not foe._skins.is_empty() and foe._skins.all(func(m): return float(m.get_shader_parameter("clarao")) == 1.0)
		var shards: bool = g.steel._bursts.any(func(b): return b.node.visible)
		var arc: bool = not me._edge._arcs.is_empty() and me._edge._arcs.back().dots.size() > 2 and me._edge._nodes.any(func(n): return n.visible)
		check(lit and shards and arc and g.frozen(), "Skin %d's blade: white flash (%s), shards (%s), crescent (%s), the world stops (%s)" % [skin, lit, shards, arc, g.frozen()])
		await until(func(): return me.state == "livre" and foe.state == "livre", 3.0)
		await frames(30)
		check(foe.white == 0.0 and foe._skins.all(func(m): return float(m.get_shader_parameter("clarao")) == 0.0) and me._edge._arcs.is_empty() and not me._edge._nodes.any(func(n): return n.visible) and not g.steel._bursts.any(func(b): return b.node.visible) and foe.pivot.scale.is_equal_approx(Vector3.ONE) and foe._kick.length() < 0.01, "Then everything goes back to normal")
	fresh([0, 3, 7], [8, 1, 9], 1.6)
	await until(func():
		g.leader(0).press("ataque")
		return g.sides[1].life < Rules.LIFE, 1.5)
	check(g.sides[1].life < Rules.LIFE and g.leader(1).white == 0.0 and not g.steel._bursts.any(func(b): return b.node.visible), "A fist leaves none of it")
	# Sem vida às mãos de uma lâmina: branco, incha e rebenta.
	fresh([7, 3, 0], [8, 1, 9], 1.6)
	g.sides[1].life = 1.0
	var foe = g.leader(1)
	var most := {"incha": 0.0, "branco": false}
	await until(func():
		if g.phase == "luta":
			g.leader(0).press("ataque")
		else:
			most.incha = maxf(most.incha, foe.swell)
			most.branco = most.branco or foe.white > 0.0
		return foe.broken, 2.5)
	check(foe.broken and most.incha > 0.15 and most.branco and foe.swell == 0.0 and g.phase == "ko", "Out of life, the loser swells up and pops (%s)" % str(most))

## A câmara: dança de um lado para o outro com os golpes, sem saltar, e não perde ninguém.
## O ecrã está como dantes: a arena à vista, ninguém pintado, nada partido.
func clean() -> bool:
	return g.camera.cull_mask == Show.EVERY and not g.grand.paged() and g.grand._plated.is_empty() and g.grand._broke == "" and g.grand._glass == null and g.grand._lens == null \
		and g.pilots.all(func(f): return f._skins.all(func(m): return m.get_shader_parameter("chapa") in [null, 0.0]))

func layers_of(f) -> Array:
	return f.find_children("*", "VisualInstance3D", true, false).map(func(n): return n.layers)

func spectacle() -> void:
	fresh([0, 7, 3], [8, 1, 9])
	var scale_before: float = root.scaling_3d_scale
	var quality_before: int = g.fx.quality
	g.fx.quality = 1
	g._pace(0.3, 10.0)
	check(g.fx.quality == 1, "A momentary hitch keeps the visual quality")
	g._pace(2.5, 10.0)
	g._pace(4.0, 60.0)
	check(g.fx.quality == 0 and root.scaling_3d_scale == scale_before, "Sustained load reduces particles without shrinking the arena")
	g._pace(4.0, 60.0)
	check(g.fx.quality == 1 and root.scaling_3d_scale == scale_before, "Stable frames bring the effects back")
	g.fx.quality = quality_before
	g.grand.clear()
	var contacts: Array = g.grand._pool["impacto"]
	var capacity := 3 if g.quality_level < 2 else 5
	g.impact(Vector3.UP, Vector3.RIGHT, Color.CYAN, 1.0, 0.0)
	check(contacts.any(func(p): return p.on and p.node.visible and p.mat.get_shader_parameter("chao") > 0.0), "A low hit lights the floor")
	for i in capacity * 2:
		g.impact(Vector3.UP * 4.0, Vector3.RIGHT, Color.ORANGE, 1.2, 0.0, i % 2 == 0)
	check(contacts.size() == capacity and contacts.all(func(p): return p.on and p.mat.get_shader_parameter("chao") == 0.0), "An aerial combo reuses the meshes without leaving light on the floor")
	await frames(36)
	check(contacts.all(func(p): return not p.on and not p.node.visible), "The impact arcs and the light fade together")
	g.impact(Vector3.UP, Vector3.RIGHT, Color.CYAN, 1.0, 0.0)
	g.grand.clear()
	check(contacts.all(func(p): return not p.on and not p.node.visible), "No impact survives an interrupted round")
	# Cada abilidade com o efeito dela, e nenhum fica no ringue.
	var lacks := []
	for case in [[0, "b", "feixe"], [2, "b", "vortice"], [7, "a", "raio"], [10, "a", "coluna"]]:
		fresh([case[0], 3, 1], [8, 9, 6], 3.4)
		g.leader(0).press(case[1])
		if not await until(func(): return g.grand._pool[case[2]].any(func(p): return p.on and p.node.visible and absf(p.node.transform.basis.determinant()) > 0.0001), 2.5):
			lacks.append(case)
		await until(func(): return g.grand._pool[case[2]].all(func(p): return not p.on and not p.node.visible), 4.0)
		if g.grand._pool[case[2]].any(func(p): return p.on):
			lacks.append([case, "ficou"])
	check(lacks.is_empty(), "The beam, the vortex, the bolts and the column of fire come and go (%s)" % str(lacks))
	# Um golpe final: papel, noite, e a arena de volta; e não há outro clarão logo a seguir.
	fresh([7, 3, 0], [8, 1, 9], 1.6)
	var me = g.leader(0)
	var foe = g.leader(1)
	check(clean() and g.grand.blow(me, foe, foe.chest(), me.shot) and g.camera.cull_mask == Show.STAGE and foe._skins.all(func(m): return m.get_shader_parameter("chapa") == 1.0), "The last blow turns the world into a page")
	var long := [0]
	await until(func():
		long[0] += 1
		return not g.grand.paged(), 1.0)
	check(clean() and long[0] in range(4, 8), "For %d frames, and then the ring is back" % long[0])
	check(not g.grand.blow(me, foe, foe.chest(), me.shot) and clean(), "No second flash right after it")
	await frames(66)
	g.grand.hole(0.24, me, foe)
	check(g.grand.paged() and g.camera.cull_mask == Show.STAGE and foe._skins.all(func(m): return m.get_shader_parameter("chapa") == 1.0), "Before the blow, the two of them alone in the dark")
	g.pause(true)
	check(clean(), "A pause never freezes on a page")
	g.pause(false)
	# A imagem partida: a fotografia, o vidro por trás de quem cortou, os pedaços a cair, e tudo como estava.
	var was := [layers_of(me), layers_of(foe)]
	g.grand.ready_glass()
	g.grand.crack(me, foe, me.shot)
	check(g.grand._lens.render_target_update_mode == SubViewport.UPDATE_ONCE and foe._skins.all(func(m): return m.get_shader_parameter("chapa") in [null, 0.0]), "The picture is taken with the rival whole")
	check(await until(func(): return g.grand._broke == "partida", 1.0) and g.grand._glass.visible and g.camera.cull_mask == Show.STAGE, "The world cracks and stands still")
	g.grand.shatter()
	check(g.camera.cull_mask == Show.EVERY and layers_of(me) == was[0] and layers_of(foe) == was[1], "The pieces fall and the ring is behind them")
	check(await until(func(): return clean(), 1.5), "And nothing is left of the glass")
	g.grand.ready_glass()
	g.grand.crack(me, foe, me.shot)
	await frames(12)
	g.grand.clear()
	check(clean() and layers_of(me) == was[0] and layers_of(foe) == was[1], "Cut short, it mends itself")

func lens() -> void:
	fresh([7, 3, 0], [8, 1, 9], 1.8)
	await frames(30)
	var me = g.leader(0)
	var seen := {"passos": 0, "lado": 0.0, "largo": 0.0, "salto": 0.0, "fora": 0, "imagens": 0}
	var was: Basis = g.camera.global_basis
	var shot := {"quantos": 0, "vira": 0.0, "frente": Vector3.ZERO}
	for k in 260:
		me.press("ataque")
		var before: bool = g.eye.filming()
		var ahead: Vector3 = g.stick_world(Vector2(0, 1))
		await step()
		var cut: bool = before or g.eye.filming()         # um plano de cinema é um corte: não conta como salto
		if g.eye.filming() and not before:
			shot.quantos += 1
		shot.vira = maxf(shot.vira, rad_to_deg(ahead.angle_to(g.stick_world(Vector2(0, 1)))))
		var turn: float = g.eye._want_turn
		if absf(turn) > 0.08 and signf(turn) != float(seen.lado):
			seen.lado = signf(turn)
			seen.passos += 1
		seen.largo = maxf(seen.largo, absf(g.eye._turn))
		var now: Basis = g.camera.global_basis
		if not cut:
			seen.salto = maxf(seen.salto, rad_to_deg(was.z.angle_to(now.z)))
		was = now
		for f in [me, g.leader(1)]:
			seen.imagens += 1
			var p: Vector3 = g.camera.global_transform.affine_inverse() * f.chest()
			var half := tan(deg_to_rad(g.camera.fov * 0.5))
			if p.z > -0.3 or absf(p.y / p.z) > half or absf(p.x / p.z) > half * 1.78:
				seen.fora += 1
	check(seen.passos >= 5 and seen.largo > 0.06 and seen.largo < 0.8, "The camera dances to the blows (%s)" % str(seen))
	check(seen.salto < 9.0 and seen.fora < seen.imagens * 0.04, "It never jumps and keeps both of them in sight (%s)" % str(seen))
	check(shot.quantos >= 1 and shot.vira < 9.0, "The blow that closes a long combo gets its own shot, and the stick keeps its way (%s)" % str(shot))

func blur() -> void:
	fresh([0, 7, 10], [5, 1, 3], 11.0)
	var me = g.leader(0)
	check(me._skins.size() > 0 and me._drag.length() < 0.05, "Standing still, the body is whole")
	me.press("investida")
	var most := [0.0]
	await until(func():
		most[0] = maxf(most[0], me._drag.dot(me.ahead() * -1.0))
		return me.state != "investida" and most[0] > 0.1, 1.5)
	check(most[0] > 0.45, "Dashing, the wake follows the body (%.2f m)" % most[0])
	fresh([0, 7, 10], [5, 1, 3])
	me = g.leader(0)
	var seen := [0, 0]
	await until(func():
		me.press("ataque")
		seen[0] += 1
		seen[1] += int(me._wake.visible)
		return me.route != "" and seen[0] > 110, 3.0)
	check(seen[1] > 8 and seen[1] < seen[0], "The blows leave their arcs in the air (%d of %d frames)" % [seen[1], seen[0]])

func helpers() -> void:
	fresh([0, 7, 10], [5, 1, 3], 5.0)
	check(g.call_support(0, 1) and not g.call_support(0, 0), "A support comes when called; the leader is already there")
	check(g.pilots[1].state == "apoio" and g.sides[0].wait[1] > 5.0, "It does its thing and then must rest")
	check(await until(func(): return g.sides[1].life < Rules.LIFE, 2.0) and await until(func(): return g.pilots[1].state == "fora", 3.0), "It hits and leaves")
	check(not g.call_support(0, 1), "No calling it again so soon")
	var was = g.leader(0)
	check(g.change_leader(0, 2) and g.leader(0) == g.pilots[2] and was.state == "fora" and g.me == g.pilots[2], "Another one leads")
	check(not g.change_leader(0, 0), "And not again right away")
	# A meio de um combo que entra, o novo líder chega já a bater.
	fresh([0, 7, 10], [5, 1, 3])
	var me = g.leader(0)
	me.press("ataque")
	await until(func(): return me.connected, 1.0)
	var combo: int = g.sides[0].combo
	check(g.change_leader(0, 1) and g.leader(0).state == "ataque", "Changing mid-combo keeps the pressure")
	check(await until(func(): return g.sides[0].combo > combo, 1.0), "And the combo goes on")
	# O despertar.
	fresh([0, 7, 10], [5, 1, 3], 5.0)
	check(not g.can_awake(0), "No awakening at full health")
	g.sides[0].life = Rules.LIFE * 0.60 + 1.0
	check(not g.can_awake(0), "The form stays locked above 60 percent")
	g.sides[0].life -= 1.0
	check(g.can_awake(0), "The form unlocks at 60 percent")
	g.sides[0].life = 200.0
	check(g.awaken(0) and g.phase == "cena", "At low health, it awakens")
	check(await until(func(): return g.phase == "luta", 4.0) and g.leader(0).awake and g.leader(0).skin == Rules.KITS[0].desperta, "Into its elite form")
	check(not g.can_awake(0), "Only once a round")

func powers() -> void:
	var worked := []
	var held := []
	for skin in 12:
		for key in ["a", "b"]:
			var foe := 8 if skin != 8 else 3
			fresh([skin, (skin + 1) % 12, (skin + 2) % 12], [foe, 0, 1], 3.4)
			var me = g.leader(0)
			var what: String = me.kit[key]
			var life: float = g.sides[1].life
			g.sides[0].life = 500.0
			await process_frame                  # os objetos da luta anterior saem de vez
			var things: int = g.props.get_child_count()
			me.press(key)
			if await until(func():
				if g.props.get_child_count() > things and not held.has(what):
					held.append(what)
				return g.sides[1].life < life or g.sides[0].life > 501.0 or me.armor > 0.0 or g.powers.fields.size() + g.powers.turrets.size() > 0, 2.4) and me.power == what:
				worked.append(what)
			for k in 70:
				if g.props.get_child_count() > things and not held.has(what):
					held.append(what)
				await step()
	check(worked.size() == 24, "The twenty-four abilities do something: missing %s" % str(Rules.POWERS.keys().filter(func(k): return not worked.has(k))))
	# Os objetos (art/fight/pecas.glb): cada um dispara o seu, as abilidades mostram o que usam, e nada fica esquecido no ringue.
	var lacks := ["explosao", "morteiro", "metralhadora", "gravidade", "orbes", "abalo", "couraca", "broca", "onda", "arpeu", "barril", "clarao", "iman", "sucata"].filter(func(k): return not held.has(k))
	check(lacks.is_empty(), "Barrels, moons, plates, harpoons, scrap: the abilities use real objects (missing %s)" % str(lacks))
	var bare := []
	for skin in 12:
		fresh([skin, (skin + 1) % 12, (skin + 2) % 12], [8 if skin != 8 else 3, 0, 1], 7.0)
		var me = g.leader(0)
		if me.blade() or me.gardener():
			continue
		me.press("disparo")
		await until(func(): return not g.powers.shots.is_empty(), 1.0)
		if g.powers.shots.is_empty() or not (g.powers.shots[0].node as MeshInstance3D).mesh is ArrayMesh or not g.powers.shots[0].has("roll"):
			bare.append(skin)
	check(bare.is_empty(), "And each one shoots something of their own (%s)" % str(bare))
	fresh([9, 4, 11], [8, 0, 1], 8.0)
	g.leader(0).press("a")
	await frames(20)
	g.props.crack(Vector3.ZERO, 1.5)
	g.props.wedge(Vector3(1, 0, 1), Vector3.FORWARD, 1.0)
	g.props.plate(g.leader(1))
	check(g.props.get_child_count() >= 9, "A harpoon on its rope, the broken floor and six plates in the ring")
	fresh([9, 4, 11], [8, 0, 1], 8.0)
	await process_frame
	await process_frame
	check(g.props.get_child_count() == 0, "And a new round finds it clean (%d left)" % g.props.get_child_count())

func ultimates() -> void:
	var worked := []
	var hurts := {}
	var mute := []                           # as que não se ouviram como deviam
	var voice := {"contas": "feixe", "salva": "missil", "meteoros": "meteoro_cai", "florescer": "arvore", "bigorna": "bigorna", "singularidade": "colapso", "sentinelas": "metralha", "trovoada": "trovao_grande", "sobrecarga": "coracao", "saque": "ancora", "raio_sol": "sol", "bazuca": "canhao"}
	# À beira do campo mais pequeno: na cena ninguém pode sair do ringue.
	g.open_menu()
	g.change_place("navio")
	var out := []
	var plain := []                          # as que não mostraram as imagens de impacto ou o efeito delas
	var big := {"contas": "feixe", "salva": "rochas", "meteoros": "estrela", "bigorna": "rochas", "singularidade": "lua", "trovoada": "raio", "raio_sol": "coluna", "bazuca": "rochas"}
	for skin in 12:
		var foe := 8 if skin != 8 else 3
		var seen := {}
		fresh([skin, (skin + 1) % 12, (skin + 2) % 12], [foe, 0, 1], 3.0)
		var me = g.leader(0)
		me.position.x += 5.5
		g.leader(1).position.x += 5.5
		g.sound._last.clear()
		me.press("ult")
		var filmed: bool = await until(func(): return g.phase == "cena", 2.0)
		if filmed and await until(func():
			for f in g.pilots:
				if f.visible and Vector2(f.position.x, f.position.z).length() > g.map.radius + 0.05 and not out.has(skin):
					out.append(skin)
			if g.grand.paged():
				seen.paginas = true
			for kind in g.grand._pool:
				if g.grand._pool[kind].any(func(p): return p.on):
					seen[kind] = true
			return g.phase == "luta", 7.0):
			worked.append(me.kit.ult)
		if not seen.has("paginas") or (big.has(me.kit.ult) and not seen.has(big[me.kit.ult])) or not await until(func(): return clean(), 0.8):
			plain.append(me.kit.ult)
		if not g.sound._last.has(voice[me.kit.ult]) or not g.sound._last.has("cartao") or g.sound._last.has("inspira") != Cinema.HOLD.has(me.kit.ult):
			mute.append(me.kit.ult)
		hurts[me.kit.ult] = roundi((Rules.LIFE - g.sides[1].life) / float(me.kit.forca))
	check(worked.size() == 12, "The twelve ultimates play their scene and give the ring back")
	check(plain.is_empty(), "With the pages of the last blow and the effect of each, and the ring as it was (%s)" % str(plain))
	check(mute.is_empty(), "Each has its own sound, and silence before the last blow (%s)" % str(mute))
	check(out.is_empty(), "Nobody leaves the ring in an ultimate, even at the edge of the ship (%s)" % str(out))
	print("as doze: ", hurts)
	check(hurts.values().min() > 180 and hurts.values().max() < 420 and hurts.values().max() < hurts.values().min() * 1.45, "And hurt about the same: %s" % str(hurts))
	# Falhada, fica-se à mercê.
	fresh([0, 7, 10], [5, 1, 3], 3.0)
	g.leader(1).safe = 5.0
	g.leader(0).press("ult")
	check(await until(func(): return g.leader(0).state == "atingido", 3.0) and g.phase == "luta" and g.sides[1].life == Rules.LIFE, "Missed, it leaves you open")
	# A dos três.
	fresh([0, 7, 10], [5, 1, 3], 3.0)
	g.sides[0].bar = Rules.TEAM_COST
	g.leader(0).press("ult")
	await until(func(): return g.phase == "cena", 1.0)
	await frames(4)
	check(g.phase == "cena" and g.pilots.slice(0, 3).all(func(f): return f.visible), "With the bar full, the three of them strike")
	check(await until(func(): return g.phase == "luta", 8.0) and g.sides[1].life < Rules.LIFE - 250.0 and g.sides[0].bar < 50.0 and g.pilots.slice(0, 3).filter(func(f): return f.visible).size() == 1, "And hits harder than any other")

func finish() -> void:
	fresh([0, 7, 10], [5, 1, 3])
	g.sides[1].life = 5.0
	g.leader(0).press("ataque")
	check(await until(func(): return g.phase == "ko", 1.0) and g.sides[0].wins == 1, "The last blow is a K.O.")
	check(await until(func(): return g.leader(1).broken or g.phase != "ko", 2.0), "The loser comes apart")
	check(await until(func(): return g.phase == "luta" and g.round_no == 2, 12.0) and g.sides[1].life == Rules.LIFE and g.leader(1).alive and not g.leader(1).broken, "Whole again for round two")
	# O tempo.
	for side in g.sides:
		side.brain = null
	g.sides[1].life = 900.0
	g.clock = 0.05
	check(await until(func(): return g.phase == "fim", 8.0) and g.sides[0].wins == Rules.TO_WIN, "Time up: whoever has more life wins, and the match is over")
	# A pausa.
	fresh([0, 7, 10], [5, 1, 3])
	g.pause(true)
	var clock: float = g.clock
	await frames(20)
	check(g.clock == clock and g.paused, "Paused, nothing moves")
	g.pause(false)
	# Os comandos no ecrã, deitado e ao alto.
	g.hud.touch = true
	for screen in [Vector2(2340, 1080), Vector2(1080, 2340)]:
		g.hud.size = screen
		g.hud.place_keys()
		var clear := true
		for a in g.hud.keys:
			var at: Vector2 = g.hud.keys[a][0]
			var r: float = g.hud.keys[a][1]
			clear = clear and at.x - r > 0 and at.y - r > 0 and at.x + r < screen.x and at.y + r < screen.y
			for b in g.hud.keys:
				if a != b:
					clear = clear and at.distance_to(g.hud.keys[b][0]) > r + float(g.hud.keys[b][1])
		check(clear and g.hud.key_at(g.hud.keys.ataque[0]) == "ataque", "The buttons fit and never overlap (%s)" % str(screen))

## A sala de treino: um boneco a meio do ringue, sem relógio nem rondas, e tudo à mão para experimentar.
func drill() -> void:
	var kept: String = g.place
	g.open_menu()
	await process_frame
	var card: Button = g.hud.find_child("campo_treino", true, false)
	card.pressed.emit()
	await process_frame
	await process_frame
	check(g.place == "treino" and g.map.name == "Sala" and g.map._bags.size() == 6 and g.map._data.ecra.size() > 0 and ResourceLoader.exists("res://art/fight/campo_treino.jpg"), "The training hall can be picked in the menu")
	g.teach(0)
	g.start([0, 7, 10], 2)
	var dummy = g.leader(1)
	check(g.drill and g.pilots.size() == 4 and dummy.skin == Rules.DUMMY and dummy.position.length() < 0.1 and dummy.motion != null and ResourceLoader.exists("res://art/robots/portraits/cast_%d.png" % Rules.DUMMY), "A single dummy waits in the middle of the ring")
	check(await until(func(): return g.phase == "luta", 1.2) and g.pilots.filter(func(f): return f.visible).size() == 2, "And there is no waiting: no round, no speeches")
	var clock: float = g.clock
	# Parado, leva tudo; os ecrãs contam, e a vida volta quando o combo acaba.
	var me = g.me
	me.place(Vector3(0, 0, 1.7), Vector3.ZERO)
	for k in 240:
		if k % 9 == 0:
			me.press("ataque")
		await step()
	var best: float = g.tally.melhor
	check(g.tally.mais >= 3 and best > 40.0 and g.sides[0].life == Rules.LIFE, "Standing still, it takes every blow, and they are counted (%d, %d)" % [g.tally.mais, roundi(best)])
	check(await until(func(): return g.sides[1].life == Rules.LIFE, 5.0) and g.tally.melhor >= best, "Its life comes back when the combo ends, and the best stays on the board")
	check(await until(func(): return dummy.position.length() < 0.5 and dummy.state == "livre", 12.0), "And it walks back to its mark")
	# Nunca cai, nem com a ultimate; e a energia não falta.
	g.sides[1].life = 5.0
	g.sides[0].energy = 0.0
	await frames(50)
	check(g.sides[0].energy >= Rules.ENERGY and g.sides[0].bar >= Rules.TEAM_COST, "The energy comes back in a moment")
	var least := [Rules.LIFE]
	var weak := []
	for skin in 12:
		g.train(skin)
		await until(func(): return g.phase == "luta", 1.5)
		me = g.me
		dummy = g.leader(1)
		me.place(Vector3(0, 0, 2.6), Vector3.ZERO)
		g.sides[1].life = 5.0
		me.press("ult")
		var filmed: bool = await until(func(): return g.phase == "cena", 1.5)
		if filmed and g.cinema._kind == "equipa":
			weak.append(skin)
		await until(func():
			least[0] = minf(least[0], g.sides[1].life)
			return g.phase != "cena", 9.0)
		if not filmed or g.phase != "luta" or g.tally.melhor < 100.0 or me.base != skin or dummy.skin != Rules.DUMMY:
			weak.append(skin)
	check(weak.is_empty() and least[0] >= 1.0, "Any robot can be tried in a tap, and no ultimate brings the dummy down (%s)" % str(weak))
	await until(func(): return g.me.state == "livre" and dummy.state == "livre" and dummy.safe <= 0.0, 8.0)
	me.place(dummy.position + Vector3(0, 0, 2.4), dummy.position)
	g.crown()
	check(await until(func(): return g.cinema._kind == "equipa", 1.0) and await until(func(): return g.phase == "luta", 9.0), "The team's ultimate has a button of its own")
	# A forma de elite, quando se quer e enquanto se quiser.
	g.train(5)
	await until(func(): return g.phase == "luta", 1.5)
	check(g.sides[0].life == Rules.LIFE and g.can_awake(0) and not g.can_awake(1) and g.awaken(0), "The elite form can be tried with full life")
	await until(func(): return g.phase == "luta" and g.me.state == "livre", 8.0)
	var left: float = g.sides[0].awake_t
	await frames(60)
	check(g.me.awake and g.me.skin == 16 and g.sides[0].awake_t == left, "It does not wear off")
	check(g.awaken(0) and not g.me.awake and g.me.skin == 5 and g.can_awake(0), "And the same button undoes it")
	# De guarda: tapa os golpes até a guarda se partir, e nunca devolve um.
	g.teach(1)
	me = g.me
	dummy = g.leader(1)
	me.place(dummy.position + Vector3(0, 0, 1.7), dummy.position)
	await frames(10)
	var kept_up: bool = dummy.state == "guarda"
	var broke := [false, true]
	for k in 600:
		if k % 9 == 0:
			me.press("ataque")
		await step()
		broke[0] = broke[0] or dummy.state == "quebrada"
		broke[1] = broke[1] and me.state in ["livre", "ataque", "investida", "salto"]
	check(kept_up and broke[0] and broke[1] and g.sides[0].life == Rules.LIFE, "On guard, it holds until the guard breaks, and never hits back")
	# A atacar: bate, mas nunca te deita abaixo, e também recuperas.
	g.teach(2)
	check(await until(func(): return g.sides[0].life < Rules.LIFE, 14.0), "Told to attack, it does")
	g.sides[0].life = 3.0
	var low := [Rules.LIFE]
	for k in 420:
		await step()
		low[0] = minf(low[0], g.sides[0].life)
	check(low[0] >= 1.0 and g.phase == "luta", "And it never knocks you out")
	g.teach(0)
	check(await until(func(): return g.sides[0].life == Rules.LIFE, 8.0) and g.clock == clock, "Your life comes back too, and the clock never ran")
	# Os comandos: mais dois botões, e o nome do que o boneco faz.
	g.hud.touch = true
	for screen in [Vector2(2340, 1080), Vector2(1080, 2340)]:
		g.hud.size = screen
		g.hud.place_keys()
		var clear := true
		for a in g.hud.keys:
			var at: Vector2 = g.hud.keys[a][0]
			var r: float = g.hud.keys[a][1]
			clear = clear and at.x - r > 0 and at.y - r > 0 and at.x + r < screen.x and at.y + r < screen.y
			for b in g.hud.keys:
				if a != b:
					clear = clear and at.distance_to(g.hud.keys[b][0]) > r + float(g.hud.keys[b][1])
		check(clear and g.hud.key_at(g.hud.keys.equipa[0]) == "equipa" and g.hud.key_at(g.hud.keys.habito[0]) == "habito", "Its buttons fit and never overlap (%s)" % str(screen))
	g.hud._do("habito", true)
	check(g.habit == 1, "A tap on its name changes what it does")
	g.teach(0)
	# Cá fora, volta tudo ao que era.
	g.open_menu()
	g.change_place("navio")
	g.start([0, 7, 10], 1, [5, 1, 3])
	g.hud.place_keys()
	check(not g.drill and g.pilots.size() == 6 and not g.hud.keys.has("equipa") and not g.hud.keys.has("habito") and not g.can_awake(0), "Outside, a fight is a fight again")
	g.hud.touch = false
	g.open_menu()
	g.change_place(kept)

func matches() -> void:
	# Robô contra robô, até ao fim.
	Engine.time_scale = 1.0
	for m in 2:
		g.open_menu()
		g.change_place(["navio", "estadio"][m])
		var all: Array = range(12)
		all.shuffle()
		g.start(all.slice(0, 3), 1, all.slice(3, 6))
		for team in 2:
			var b = Brain.new()
			b.setup(g, team, 1 + m % 2)
			g.sides[team].brain = b
		var inside := [true]
		var flashes := []                    # em que passo se abriu cada página clara
		var bright := [false]
		var over: bool = await until(func():
			var now: bool = g.grand.paged() and (g.grand._page_mat.get_shader_parameter("fundo") as Color).get_luminance() > 0.4
			if now and not bright[0]:
				flashes.append(_steps)
			bright[0] = now
			for f in g.pilots:
				inside[0] = inside[0] and Vector2(f.position.x, f.position.z).length() < g.map.radius + 0.1 and (f.position.y > -0.01 or f.state == "preso") and f.position.y < 14.0
			return g.phase == "fim", 330.0)
		check(over and inside[0], "%s against %s, played to the end" % [str(all.slice(0, 3)), str(all.slice(3, 6))])
		var most := 0                        # ninguém pode apanhar com uma luz a piscar: nunca três clarões num segundo
		for k in flashes.size():
			most = maxi(most, flashes.filter(func(s): return s >= flashes[k] and s < flashes[k] + 60).size())
		check(flashes.size() > 0 and most <= 2, "%d bright pages, never more than two in a second (%d)" % [flashes.size(), most])
