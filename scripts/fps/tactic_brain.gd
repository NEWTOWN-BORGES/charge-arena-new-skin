extends RefCounted
## O chefe de uma equipa do TÁTICO. Em cada ronda escolhe a jogada, reparte os papéis, diz o que se compra e quem leva o núcleo;
## depois junta a equipa antes de entrar, reparte o fumo e os clarões, vira de local quando corre mal, roda a defesa com o que se
## viu e ouviu (e desconfia das fintas), guarda o núcleo em fogo cruzado, retoma em grupo e poupa as armas quando já não dá.
## Lembra-se das rondas jogadas. Tu também mandas: a jogada escolhe-se na compra e o local toca-se no minimapa.

const Rules = preload("res://scripts/fps/tactic_rules.gd")
const Map = preload("res://scripts/fps/tactic_map.gd")

# Por onde se entra em cada local: [onde a equipa se junta, a porta].
const GATES := {
	"A": {"frente": [Vector3(-43, 0, 4), Vector3(-42, 0, -10)], "meio": [Vector3(-13, 0, -3), Vector3(-27, 0, -13.4)], "casa": [Vector3(-18, 0, -8), Vector3(-27, 0, -19.4)]},
	"B": {"frente": [Vector3(-3, 0, -2.5), Vector3(0, 0, -14)], "meio": [Vector3(-19, 0, -9.5), Vector3(-12.6, 0, -22)], "casa": [Vector3(19, 0, -9.5), Vector3(12.6, 0, -22)]},
	"C": {"frente": [Vector3(43, 0, 4), Vector3(42, 0, -10)], "meio": [Vector3(13, 0, -3), Vector3(27, 0, -13.4)], "casa": [Vector3(18, 0, -8), Vector3(27, 0, -19.4)]},
}
# Por onde a defesa chega a cada local (o que se tapa com fumo ao entrar e o que se vigia depois de plantar).
const BACKS := {"A": [Vector3(-38, 0, -35), Vector3(-26.4, 0, -19.4), Vector3(-27, 0, -13.4)], "B": [Vector3(0, 0, -36), Vector3(-13.2, 0, -22), Vector3(13.2, 0, -22)], "C": [Vector3(38, 0, -35), Vector3(26.4, 0, -19.4), Vector3(27, 0, -13.4)]}
# Onde se junta quem retoma, e o caminho de meia rotação entre locais vizinhos.
const REGROUP := {"A": [Vector3(-38, 0, -42), Vector3(-18, 0, -20)], "B": [Vector3(0, 0, -43), Vector3(-18, 0, -20), Vector3(18, 0, -20)], "C": [Vector3(38, 0, -42), Vector3(18, 0, -20)]}
const FORWARD := {"A": Vector3(-43, 0, -2), "B": Vector3(0, 0, -7), "C": Vector3(43, 0, -2)}
const NEXT_TO := {"A": "B", "B": "", "C": "B"}

const ATTACKS := {"rapida": "RÁPIDA", "execucao": "EXECUÇÃO", "dividir": "DIVIDIR", "finta": "FINTA", "controlo": "CONTROLO"}
const DEFENCES := {"padrao": "2 · 1 · 2", "reforco": "REFORÇO", "adiantada": "ADIANTADA", "retoma": "RETOMA"}
# Quanto se espera por quem falta antes de entrar.
const PATIENCE := {"rapida": 0.0, "execucao": 34.0, "dividir": 36.0, "finta": 34.0, "controlo": 30.0}
const SHOPPING := {
	"ASSALTO": ["adrenalina", "metralhadora", "explosao", "choque", "fragmentacao", "espelho", "iman", "rajada_ar"],
	"BATEDOR": ["drone", "certeiro", "iman", "dreno", "fantasma", "perfurante", "ricochete"],
	"CONTROLO": ["emp", "gelo", "acido", "morteiro", "eco"],
	"SUPORTE": ["reconstrucao", "solda", "cupula", "eco", "muralhas", "esponja"],
	"DEFESA": ["muralhas", "gelo", "laser", "espinhos", "cupula", "morteiro", "acido"],
}

var game
var team := 0
var play := ""                        # a jogada (ATTACKS ou DEFENCES)
var site := "B"                       # o local a atacar, ou o que a defesa mais espera
var bait := ""                        # o local da finta
var stage := ""                       # juntar, entrar, guardar | defender, reunir, retomar, poupar, fugir
var stage_t := 0.0
var jobs := {}                        # id -> {role, gate, wait, enter, post, look, inside, noise, site}
var tasks: Array = []                 # {id, slot, point}: abilidades combinadas, para quando estiver ao alcance
var defuser := -1
var fetcher := -1
var choice := "auto"                  # a jogada que a pessoa escolheu
var seen := {}                        # rival -> [há quanto tempo, local, sítio]
var noise := {"A": 0.0, "B": 0.0, "C": 0.0}
var tried := {"A": 0.0, "B": 0.0, "C": 0.0}      # quanto cada local rendeu (a atacar) ou foi atacado (a defender)
var called := ""
var fallen := ""                      # o local de onde se recuou, à espera dos outros
var _lost := 0                        # quantos caíram desde que se entrou
var _turned := false
var _think_in := 0.0
var _radio_in := 0.0
var _last_play := ""
var _was_attack := false
var _dice := RandomNumberGenerator.new()

func setup(p_game, p_team: int) -> void:
	game = p_game
	team = p_team
	_dice.randomize()

func attacking() -> bool:
	return game.attack == team

func alive() -> Array:
	return range(game.pilots.size()).filter(func(k): return game.info[k].team == team and game.pilots[k].alive)

func foes() -> int:
	return game.alive_of(1 - team)

func bots() -> Array:
	return alive().filter(func(k): return game.info[k].bot != null)

func at_of(id: int) -> Vector3:
	return game.pilots[id].global_position

static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

static func center(letter: String) -> Vector3:
	var c: Vector2 = (Map.SITES[letter] as Rect2).get_center()
	return Vector3(c.x, 0, c.y)

## O local a que um sítio pertence: o próprio, ou as portas por onde se lá entra. "" se fica longe de todos.
static func zone_of(at: Vector3) -> String:
	var best := ""
	var near := 999.0
	for letter in Map.SITES:
		var far := flat(at, center(letter)) - 19.0
		for gate in GATES[letter].values():
			far = minf(far, flat(at, gate[1]) - 9.0)
			if gate == GATES[letter].frente:
				far = minf(far, flat(at, gate[0]) - 9.0)
		if far < 0.0 and far < near:
			near = far
			best = letter
	return best

# ---- o começo da ronda

func new_round() -> void:
	jobs = {}
	tasks = []
	seen = {}
	noise = {"A": 0.0, "B": 0.0, "C": 0.0}
	defuser = -1
	fetcher = -1
	called = ""
	fallen = ""
	bait = ""
	_lost = 0
	_turned = false
	stage_t = 0.0
	if game.net.role == "client":
		return
	if attacking() != _was_attack or game.round_no == 1:
		_was_attack = attacking()
		tried = {"A": 0.0, "B": 0.0, "C": 0.0}
	for id in game.team_of_side(attacking()):
		jobs[id] = {"role": Rules.AGENTS[game.pilots[id].skin].role, "gate": "frente", "wait": Vector3.ZERO, "enter": Vector3.ZERO, "post": Vector3.ZERO, "look": Vector3.ZERO, "inside": false, "noise": false, "site": "B"}
	var mood := _purse()
	_choose(mood)
	if attacking():
		stage = "juntar"
		_plan_attack()
	else:
		stage = "defender"
		_plan_defence()
	_shop(mood)
	if _has_people():
		game.radio(-1, team, "PLANO: %s", [plan_name()])

func _has_people() -> bool:
	return range(game.pilots.size()).any(func(k): return game.info[k].team == team and game.info[k].bot == null)

func plan_name() -> String:
	if attacking():
		var name: String = game.tr(ATTACKS[play])
		if play == "finta":
			return "%s  %s ▸ %s" % [name, bait, site]
		return name if play == "controlo" and stage == "juntar" else "%s  %s" % [name, site]
	return "%s  %s" % [game.tr(DEFENCES[play]), site] if play == "reforco" else game.tr(DEFENCES[play])

## Com que bolsa se joga: "tudo", "meia" ou "poupa" (para a ronda seguinte ter tudo).
func _purse() -> String:
	var fresh: bool = game.round_no == 1 or game.round_no == Rules.HALF + 1
	if fresh:
		return "meia"
	var last_chance: bool = game.score[1 - team] >= Rules.TO_WIN - 1 or game.round_no == Rules.HALF
	var ids: Array = bots()
	if ids.is_empty():
		return "tudo"
	var sum := 0.0
	for id in ids:
		sum += game.info[id].credits + (Rules.weapon(game.info[id].weapon).price if game.info[id].weapon != "pistola" else 0)
	var each := sum / ids.size()
	if each >= 3700.0 or last_chance:
		return "tudo"
	return "meia" if each >= 2700.0 else "poupa"

func _shop(mood: String) -> void:
	for id in bots():
		var wants: Array = (SHOPPING[jobs[id].role] as Array).duplicate()
		wants.shuffle()
		if game.level == 0 and _dice.randf() < 0.5:
			wants = []
		game.bot_buy(id, mood, wants)

func _choose(mood: String) -> void:
	var easy: bool = game.level == 0
	var weights: Dictionary
	if attacking():
		weights = {"rapida": 1.0, "execucao": 1.7, "dividir": 1.3, "finta": 1.1, "controlo": 1.4}
		if mood == "poupa":
			weights = {"rapida": 3.0, "execucao": 0.5, "dividir": 0.6, "finta": 0.8, "controlo": 0.4}
		elif easy:
			weights = {"rapida": 2.2, "execucao": 1.2, "dividir": 0.3, "finta": 0.2, "controlo": 0.3}
	else:
		weights = {"padrao": 1.8, "reforco": 0.7, "adiantada": 0.9, "retoma": 0.8}
		if tried.values().max() >= 1.5:
			weights.reforco = 2.2
		if mood == "poupa":
			weights = {"padrao": 0.6, "reforco": 2.2, "adiantada": 1.2, "retoma": 0.4}
		elif easy:
			weights = {"padrao": 3.0, "reforco": 0.5, "adiantada": 0.2, "retoma": 0.1}
	if weights.has(_last_play):
		weights[_last_play] *= 0.45                   # não se repete muito
	play = choice if weights.has(choice) else String(_draw(weights))
	_last_play = play
	var spots := {}
	for letter in Map.SITES:
		# A atacar vai-se mais ao que tem rendido; a defender espera-se mais onde têm batido.
		spots[letter] = maxf(1.0 + float(tried[letter]) * (0.5 if attacking() else 1.0), 0.25)
	site = _draw(spots)
	if play == "finta":
		spots.erase(site)
		bait = site
		site = _draw(spots)

func _draw(weights: Dictionary) -> Variant:
	var sum := 0.0
	for key in weights:
		sum += weights[key]
	var at := _dice.randf() * sum
	for key in weights:
		at -= weights[key]
		if at <= 0.0:
			return key
	return weights.keys()[0]

## Quem leva o núcleo: nem quem entra primeiro, nem quem fica para trás.
func pick_carrier() -> int:
	var ids: Array = game.team_of_side(true)
	if game.net.role == "client" or ids.is_empty():
		return ids[0] if not ids.is_empty() else -1
	var people: Array = ids.filter(func(k): return game.info[k].bot == null)
	if not people.is_empty() and _dice.randf() < 0.35:
		return people[_dice.randi() % people.size()]
	var order := {"SUPORTE": 0, "CONTROLO": 1, "DEFESA": 2, "BATEDOR": 3, "ASSALTO": 4}
	ids = ids.filter(func(k): return game.info[k].bot != null and not jobs[k].noise)
	if ids.is_empty():
		return people[0]
	ids.sort_custom(func(a, b): return order[jobs[a].role] < order[jobs[b].role])
	return ids[0]

# ---- atacar

## Reparte a equipa pelas portas do local, conforme a jogada.
func _plan_attack() -> void:
	var ids: Array = jobs.keys().filter(func(k): return game.info[k].bot != null and game.pilots[k].alive)
	var order := {"ASSALTO": 0, "BATEDOR": 1, "CONTROLO": 2, "DEFESA": 3, "SUPORTE": 4}
	ids.sort_custom(func(a, b): return order[jobs[a].role] < order[jobs[b].role])
	var other: String = "meio" if _dice.randf() < 0.6 else "casa"
	for n in ids.size():
		var job: Dictionary = jobs[ids[n]]
		job.noise = false
		job.site = site
		match play:
			"rapida":
				job.gate = "frente" if n < 4 or site == "B" else other
			"execucao":
				job.gate = "frente" if n < 4 else other
			"dividir":
				job.gate = "frente" if n % 2 == 0 else other
			"finta":
				# Os que melhor se safam sozinhos fazem barulho no outro local.
				job.noise = n in [1, 3] if ids.size() >= 4 else n == 1
				job.site = bait if job.noise else site
				job.gate = "frente" if job.noise else ("meio" if n % 2 == 0 else other)
			"controlo":
				job.site = ["B", "A", "B", "C", "B"][n % 5]
				job.gate = "frente"
		_place(ids[n], n)

## Os pontos de quem ataca: onde espera, por que porta entra e o canto que limpa lá dentro.
func _place(id: int, n: int) -> void:
	var job: Dictionary = jobs[id]
	var gate: Array = GATES[job.site][job.gate]
	var side := Vector3(_dice.randf_range(-2.6, 2.6), 0, _dice.randf_range(-2.0, 2.6))
	job.wait = game.map.near(Map.level(gate[0] + side))
	job.enter = game.map.near(Map.level(gate[1]))
	job.inside = false
	var corners: Array = Map.HOLDS[job.site] + Map.PLANTS[job.site]
	job.post = game.map.near(Map.level(corners[(n * 2 + _dice.randi() % 2) % corners.size()]))
	job.look = Map.level(BACKS[job.site][n % 3])

## Todos lá para dentro: reparte o que cada um atira.
func _enter() -> void:
	stage = "entrar"
	stage_t = 0.0
	_lost = 0
	tasks = []
	var backs: Array = (BACKS[site] as Array).duplicate()
	var corners: Array = (Map.HOLDS[site] as Array).duplicate()
	corners.shuffle()
	for id in bots():
		if jobs[id].noise or jobs[id].site != site:
			continue
		for slot in ["q", "e", "c"]:
			if game.info[id][slot] <= 0:
				continue
			var skill: String = game.abilities.skill_of(id, slot)
			var point := Vector3.INF
			if skill in ["fumo", "orbital"] and not backs.is_empty():
				point = backs.pop_front()
			elif skill in ["molotov", "acido", "gelo", "fragmentacao", "barril", "morteiro"] and not corners.is_empty():
				point = corners.pop_front()
			elif skill == "clarao":
				point = jobs[id].enter.lerp(center(site), 0.35)
			elif skill == "emp":
				point = center(site)
			if point != Vector3.INF:
				tasks.append({"id": id, "slot": slot, "skill": skill, "point": Map.level(point)})
	_radio(_voice(), "Entramos em %s!", [site])

func _voice() -> int:
	var ids := bots()
	return ids[_dice.randi() % ids.size()] if not ids.is_empty() else -1

## Correu mal, ou mandaste: a equipa muda de local.
func turn_to(letter: String, why := "Viramos para %s!") -> void:
	if game.spike.planted:
		return
	site = letter
	bait = ""
	play = "execucao" if play in ["finta", "controlo"] else play
	stage = "juntar"
	stage_t = 0.0
	tasks = []
	var ids := bots()
	for n in ids.size():
		var job: Dictionary = jobs[ids[n]]
		job.noise = false
		job.site = letter
		# Cada um pela porta que lhe fica mais à mão.
		var best := INF
		for gate in GATES[letter]:
			var far := flat(at_of(ids[n]), GATES[letter][gate][0]) + _dice.randf() * 8.0
			if far < best:
				best = far
				job.gate = gate
		_place(ids[n], n)
	_radio(_voice(), why, [letter])

func _think_attack() -> void:
	var spike: Dictionary = game.spike
	if spike.planted:
		_think_guard()
		return
	_fetch()
	var mine := bots()
	if mine.is_empty():
		return
	# A pessoa leva o núcleo para outro lado: a equipa vai com ela.
	var c: int = spike.carrier
	if c >= 0 and game.info[c].bot == null and game.info[c].team == team:
		var zone := zone_of(at_of(c))
		if zone != "" and zone != site and flat(at_of(c), center(zone)) < 26.0 and stage_t > 3.0:
			turn_to(zone, "Vamos contigo para %s!")
			return
	match stage:
		"juntar":
			var ready := 0
			var real := mine.filter(func(k): return not jobs[k].noise)
			for k in real:
				if flat(at_of(k), jobs[k].wait) < 6.0:
					ready += 1
			var late: bool = game.left < 46.0
			var met := seen.values().filter(func(v): return v[0] < 1.5).size() > 0
			if play == "controlo" and not _turned and (stage_t > 21.0 or (met and stage_t > 12.0) or late):
				_turned = true
				site = _weakest()
				for n in mine.size():
					jobs[mine[n]].site = site
					jobs[mine[n]].gate = "frente" if flat(at_of(mine[n]), GATES[site].frente[0]) < flat(at_of(mine[n]), GATES[site].meio[0]) else "meio"
					_place(mine[n], n)
				stage_t = 0.0
				_radio(_voice(), "%s está fraco, vamos!", [site])
				return
			var full: bool = ready >= ceili(real.size() * 0.8)
			if play == "finta" and full and stage_t < PATIENCE.finta:
				# Só entra quando a finta já fez barulho que chegue.
				full = noise_made > 5.0 or mine.filter(func(k): return jobs[k].noise).is_empty()
			if play == "rapida" or full or stage_t > float(PATIENCE[play]) or late:
				if play != "controlo" or _turned:
					_enter()
		"entrar":
			for k in mine:
				if not jobs[k].inside and (flat(at_of(k), jobs[k].enter) < 3.0 or Map.site_at(at_of(k)) == jobs[k].site):
					jobs[k].inside = true
				if jobs[k].noise and stage_t > 4.0:
					# Quem fez a finta vem por trás.
					jobs[k].noise = false
					jobs[k].site = site
					jobs[k].gate = "casa"
					_place(k, 3)
			if _lost >= 2 and foes() > alive().size() and game.left > 44.0 and not _turned and game.level > 0 and Map.site_at(spike.at) != site:
				_turned = true
				var others := ["A", "B", "C"].filter(func(l): return l != site)
				turn_to(others[_dice.randi() % 2])

var noise_made := 0.0                  # segundos de tiros da finta

## Alguém larga o plano para apanhar o núcleo caído.
func _fetch() -> void:
	var spike: Dictionary = game.spike
	fetcher = -1
	if spike.carrier >= 0:
		return
	var near := INF
	for k in bots():
		var far := flat(at_of(k), spike.at)
		if far < near:
			near = far
			fetcher = k

func _weakest() -> String:
	var worth := {}
	for letter in Map.SITES:
		worth[letter] = 1.0 + float(tried[letter]) * 0.4
	for v in seen.values():
		if v[1] != "" and v[0] < 20.0:
			worth[v[1]] = maxf(worth[v[1]] * 0.45, 0.05)
	return _draw(worth)

# ---- depois de plantar

func on_planted() -> void:
	stage_t = 0.0
	tasks = []
	defuser = -1
	fetcher = -1
	if game.net.role == "client":
		return
	if attacking():
		stage = "guardar"
		var letter: String = game.spike.site
		var posts: Array = (Map.POSTS[letter] as Array).duplicate()
		var ids := bots()
		for n in ids.size():
			var here := at_of(ids[n])
			posts.sort_custom(func(a, b): return flat(a, here) < flat(b, here))
			var post: Vector3 = posts.pop_front() if not posts.is_empty() else here
			var job: Dictionary = jobs[ids[n]]
			job.look = game.spike.at if n % 2 == 0 else Map.level(BACKS[letter][n % 3])
			job.post = good_spot(Map.level(post), 5.0, game.spike.at)
			job.noise = false
		_radio(_voice(), "Guardem o núcleo!", [])
	else:
		_regroup()

func _think_guard() -> void:
	# A rebentar e ninguém a desarmar: sai-se dali.
	if game.spike.timer < 5.0 and game.spike.defuser < 0 and stage != "fugir":
		stage = "fugir"

# ---- defender

func _plan_defence() -> void:
	var ids := bots()
	var people := jobs.keys().filter(func(k): return game.info[k].bot == null).size()
	var order := {"DEFESA": 0, "SUPORTE": 1, "CONTROLO": 2, "BATEDOR": 3, "ASSALTO": 4}
	ids.sort_custom(func(a, b): return order[jobs[a].role] < order[jobs[b].role])
	var spread: Array = ["A", "C", "B", "A", "C"]
	match play:
		"reforco":
			spread = [site, ["A", "B", "C"].filter(func(l): return l != site)[0], ["A", "B", "C"].filter(func(l): return l != site)[1], site, site]
		"retoma":
			spread = ["A", "C", "B", "B", "B"]
		"adiantada":
			spread = ["A", "C", "B", "A", "C"]
	if people > 0:
		if play == "reforco":
			spread.pop_front()
		else:
			spread.pop_back()
	var count := {"A": 0, "B": 0, "C": 0}
	for n in ids.size():
		var letter: String = spread[n % spread.size()]
		var job: Dictionary = jobs[ids[n]]
		job.site = letter
		_guard(ids[n], count[letter])
		count[letter] += 1
		if play == "adiantada" and n >= 3:
			# Dois adiantam-se para ver quem vem, e recuam depois.
			job.enter = good_spot(Map.level(FORWARD[letter]), 5.0, Map.level(GATES[letter].frente[0]))
			job.noise = true

## O posto de quem guarda: um sítio com vista para a porta e tapado do resto, diferente de ronda para ronda.
func _guard(id: int, n: int) -> void:
	var job: Dictionary = jobs[id]
	var gates: Array = ["frente", "meio", "casa"]
	job.gate = gates[n % 3]
	job.look = Map.level(GATES[job.site][job.gate][1])
	var holds: Array = Map.HOLDS[job.site]
	job.post = good_spot(Map.level(holds[(n + _dice.randi() % 2) % 3]), 7.0, job.look)
	job.noise = false

## Um sítio dos do mapa perto de `around`, de onde se vê `look` e com o mais possível de lados tapados.
func good_spot(around: Vector3, radius: float, look: Vector3) -> Vector3:
	var best := -INF
	var pick: Vector3 = game.map.near(around)
	for s in game.map.spots:
		var at: Vector3 = s[0]
		var far := flat(at, around)
		if far > radius or absf(at.y - around.y) > 1.6:
			continue
		var hid := 0
		for k in 16:
			hid += int(s[1]) >> k & 1
		var worth := hid * 0.35 - far * 0.18 + _dice.randf() * 2.2
		if worth <= best:
			continue
		if game.map.ray(at + Vector3(0, 1.5, 0), look + Vector3(0, 1.1, 0)).is_empty():
			best = worth
			pick = at
	return pick

func _think_defence() -> void:
	var spike: Dictionary = game.spike
	if spike.planted:
		_think_retake()
		return
	# O que se sabe de cada local.
	var heat := heat_of()
	if play == "adiantada":
		for k in bots():
			if jobs[k].noise and (stage_t > 16.0 or heat[jobs[k].site] >= 0.7):
				jobs[k].noise = false            # já se viu quem vinha: recua para o posto
				game.info[k].bot.hurry()
	if _outnumbered():
		return
	var top := "A"
	for letter in heat:
		if heat[letter] > heat[top]:
			top = letter
	var there := bots().filter(func(k): return jobs[k].site == top).size()
	if heat[top] >= (2.2 if game.level == 2 else 1.9) and there < 4:
		if called != top + "!":
			called = top + "!"
			_send(top, clampi(ceili(heat[top]) + 1, 2, 4))
			_radio(_voice(), "Rodem para %s!", [top])
	elif heat[top] >= 0.8 and called == "" and game.level > 0:
		# Só barulho ou só um: pode ser finta. Um chega-se a meio caminho.
		called = top
		_send(top, there + 1)
		if _dice.randf() < 0.5:
			_radio(_voice(), "Barulho em %s, pode ser finta", [top])
	elif called != "" and heat[top] < 0.3 and stage_t > 8.0:
		called = ""
		stage_t = 0.0
		_plan_defence()

## Poucos contra muitos não se morre um a um: quem lá está recua para a porta da defesa, atrasa como puder e espera pelos outros.
func _outnumbered() -> bool:
	if game.level == 0:
		return false
	if fallen != "":
		var near := bots().filter(func(k): return jobs[k].site == fallen and flat(at_of(k), center(fallen)) < 34.0)
		var rivals := _rivals_at(fallen, 7.0)
		if near.size() >= mini(rivals, 3) or rivals == 0 or game.left < 12.0:
			for n in near.size():
				_guard(near[n], n)
				game.info[near[n]].bot.hurry()
			fallen = ""
		return fallen != ""
	for letter in Map.SITES:
		var here := bots().filter(func(k): return jobs[k].site == letter and flat(at_of(k), center(letter)) < 24.0)
		if here.is_empty() or _rivals_at(letter, 3.0) < here.size() + 2:
			continue
		fallen = letter
		called = letter + "!"
		_send(letter, 4)
		for k in here:
			var best := INF
			for door in REGROUP[letter]:
				if flat(at_of(k), door) < best:
					best = flat(at_of(k), door)
					jobs[k].post = game.map.near(Map.level(door))
			jobs[k].look = Map.level(center(letter))
			jobs[k].noise = false
			game.info[k].bot.fall_back()
		_radio(here[0], "São muitos em %s, venham!", [letter])
		return true
	return false

func _rivals_at(letter: String, age: float) -> int:
	return seen.values().filter(func(v): return v[1] == letter and v[0] < age).size()

func heat_of() -> Dictionary:
	var heat: Dictionary = noise.duplicate()
	for id in seen:
		var v: Array = seen[id]
		if v[1] == "" or v[0] > 9.0:
			continue
		var worth := 1.0 - clampf((v[0] - 4.0) / 5.0, 0.0, 1.0)
		if game.spike.carrier == id:
			worth += 1.0
		heat[v[1]] += worth
	return heat

## Manda gente para um local até lá haver `many`, os que estão mais perto primeiro; o mais longe fica sempre a guardar o seu.
func _send(letter: String, many: int) -> void:
	var there := bots().filter(func(k): return jobs[k].site == letter).size()
	var movers := bots().filter(func(k): return jobs[k].site != letter)
	var mid := center(letter)
	movers.sort_custom(func(a, b): return flat(at_of(a), mid) < flat(at_of(b), mid))
	if movers.size() > 1 and game.left > 25.0:
		movers.pop_back()
	for k in movers:
		if there >= many:
			break
		jobs[k].site = letter
		_guard(k, there)
		game.info[k].bot.hurry()
		there += 1

func _regroup() -> void:
	stage = "reunir"
	stage_t = 0.0
	var letter: String = game.spike.site
	site = letter
	var doors: Array = REGROUP[letter]
	var ids := bots()
	for n in ids.size():
		var job: Dictionary = jobs[ids[n]]
		job.site = letter
		job.noise = false
		var best := INF
		for door in doors:
			var far := flat(at_of(ids[n]), door) + _dice.randf() * 6.0
			if far < best:
				best = far
				job.wait = game.map.near(Map.level(door + Vector3(_dice.randf_range(-2, 2), 0, _dice.randf_range(-1.5, 1.5))))
		job.post = good_spot(Map.level((Map.HOLDS[letter] + Map.PLANTS[letter])[_dice.randi() % 6]), 5.0, game.spike.at)
		job.look = Map.level(Map.POSTS[letter][n % 5])
		game.info[ids[n]].bot.hurry()
	_radio(_voice(), "Retomamos juntos!", [])

func _think_retake() -> void:
	var spike: Dictionary = game.spike
	var mine := bots()
	if mine.is_empty():
		return
	mine.sort_custom(func(a, b): return flat(at_of(a), spike.at) < flat(at_of(b), spike.at))
	var need: float = flat(at_of(mine[0]), spike.at) / 5.2 + (Rules.DEFUSE_TIME - (Rules.DEFUSE_HALF if spike.half else 0.0))
	var hopeless: bool = (alive().size() + 3 <= foes() and game.score[1 - team] < Rules.TO_WIN - 1) or (spike.timer < need - 0.4 and spike.defuser < 0)
	match stage:
		"reunir":
			var ready := mine.filter(func(k): return flat(at_of(k), jobs[k].wait) < 5.0 or flat(at_of(k), spike.at) < 12.0).size()
			if hopeless and stage_t > 1.0:
				_save()
			elif foes() == 0 or ready >= mine.size() or (ready >= 3 and stage_t > 5.0) or (ready >= 2 and stage_t > 11.0) or spike.timer < need + 8.0:
				stage = "retomar"
				stage_t = 0.0
				defuser = mine[0]
				for id in mine:
					for slot in ["q", "e", "c"]:
						if game.info[id][slot] <= 0:
							continue
						var skill: String = game.abilities.skill_of(id, slot)
						if skill in ["molotov", "clarao", "fragmentacao", "gelo", "acido", "morteiro", "barril"] and tasks.size() < 4:
							var posts: Array = Map.POSTS[spike.site]
							tasks.append({"id": id, "slot": slot, "skill": skill, "point": Map.level(posts[_dice.randi() % posts.size()])})
				_radio(defuser, "Eu desarmo, cubram-me!", [])
		"retomar":
			if not mine.has(defuser) or (spike.defuser >= 0 and mine.has(spike.defuser)):
				defuser = spike.defuser if mine.has(spike.defuser) else mine[0]
			if hopeless:
				_save()

func _save() -> void:
	stage = "poupar" if game.spike.timer > 9.0 else "fugir"
	defuser = -1
	_radio(_voice(), "Poupem as armas!", [])

# ---- o que cada bot tem a fazer agora

## {at, look, run, hold}: para onde ir, para onde olhar lá, se é para correr e se fica à espera.
func order(id: int) -> Dictionary:
	var job: Dictionary = jobs.get(id, {})
	var here := at_of(id)
	if job.is_empty():
		return {"at": here, "look": here + game.pilots[id].ahead() * 5.0, "run": false, "hold": true}
	var spike: Dictionary = game.spike
	match stage:
		"juntar":
			if fetcher == id:
				return {"at": spike.at, "look": job.enter, "run": true, "hold": false}
			if job.noise:
				return {"at": job.enter, "look": Map.level(center(job.site)), "run": flat(here, job.enter) > 14.0, "hold": true}
			return {"at": job.wait, "look": job.enter, "run": flat(here, job.wait) > 12.0 or play == "rapida", "hold": true}
		"entrar":
			if fetcher == id:
				return {"at": spike.at, "look": job.look, "run": true, "hold": false}
			if job.noise:
				return {"at": job.enter, "look": Map.level(center(job.site)), "run": false, "hold": true}
			if spike.carrier == id:
				# O núcleo entra atrás de dois, ou quando está calmo, ou quando já não há tempo.
				var inside := bots().filter(func(k): return k != id and jobs[k].inside).size()
				var clear_way: bool = inside >= mini(2, alive().size() - 1) or stage_t > 7.0 or game.left < 30.0
				var plant: Vector3 = game.map.near(Map.level(Map.PLANTS[site][id % 3]))
				if Map.site_at(here) == site or clear_way:
					return {"at": plant, "look": job.look, "run": true, "hold": false}
				return {"at": job.enter.lerp(job.wait, 0.4), "look": job.enter, "run": false, "hold": true}
			if not job.inside:
				return {"at": job.enter, "look": Map.level(center(site)), "run": true, "hold": false}
			return {"at": job.post, "look": job.look, "run": false, "hold": true}
		"guardar":
			return {"at": job.post, "look": job.look if spike.defuser < 0 else spike.at, "run": flat(here, job.post) > 9.0, "hold": true}
		"defender":
			if job.noise:
				return {"at": job.enter, "look": Map.level(GATES[job.site].frente[0]), "run": true, "hold": true}
			return {"at": job.post, "look": job.look, "run": flat(here, job.post) > 6.0, "hold": true}
		"reunir":
			return {"at": job.wait, "look": spike.at, "run": true, "hold": true}
		"retomar":
			if defuser == id:
				return {"at": spike.at, "look": job.look, "run": true, "hold": false}
			return {"at": job.post, "look": job.look, "run": true, "hold": true}
	# poupar, fugir: o mais longe possível do núcleo, para os lados de onde se nasceu.
	var away := Vector3(-signf(spike.at.x + 0.01) * 14.0, 0, 44.0 if attacking() else -45.0)
	return {"at": game.map.near(Map.level(away)), "look": spike.at, "run": true, "hold": true}

## A tarefa combinada que já está ao alcance deste bot: {slot, skill, point} ou {}.
func task_of(id: int) -> Dictionary:
	for t in tasks:
		if t.id == id:
			return t
	return {}

func done(task: Dictionary) -> void:
	tasks.erase(task)

## Pode largar o posto para ir atrás de alguém?
func may_chase(id: int) -> bool:
	if stage in ["poupar", "fugir", "reunir"] or defuser == id or game.spike.carrier == id or fetcher == id:
		return false
	return stage == "entrar" or stage == "retomar" or (stage == "defender" and foes() <= alive().size() - 2)

## O maior grupo de rivais vistos há pouco: [onde, quantos].
func cluster(age := 2.5, reach := 6.0) -> Array:
	var spots: Array = seen.values().filter(func(v): return v[0] < age).map(func(v): return v[2])
	var best := [Vector3.INF, 0]
	for a in spots:
		var group: Array = spots.filter(func(b): return a.distance_to(b) < reach)
		if group.size() > best[1]:
			var mid := Vector3.ZERO
			for b in group:
				mid += b / group.size()
			best = [mid, group.size()]
	return best

# ---- o que chega do jogo

func go() -> void:
	stage_t = 0.0
	noise_made = 0.0

func think(dt: float) -> void:
	if game.net.role == "client" or jobs.is_empty():
		return
	stage_t += dt
	_radio_in = maxf(_radio_in - dt, 0.0)
	for v in seen.values():
		v[0] += dt
	for letter in noise:
		noise[letter] = maxf(noise[letter] - dt * 0.22, 0.0)
	if stage == "juntar" and play == "finta":
		for k in bots():
			if jobs[k].noise and flat(at_of(k), jobs[k].enter) < 7.0:
				noise_made += dt
				break
	_think_in -= dt
	if _think_in > 0.0:
		return
	_think_in = 0.25
	if attacking():
		_think_attack()
	else:
		_think_defence()

## Um dos meus viu o rival `id`.
func saw(id: int) -> void:
	var at := at_of(id)
	var fresh: bool = not seen.has(id) or seen[id][0] > 6.0
	var zone := zone_of(at)
	seen[id] = [0.0, zone, at]
	if fresh and zone != "" and not attacking() and not game.spike.planted:
		var many := seen.values().filter(func(v): return v[0] < 5.0 and v[1] == zone).size()
		if many >= 2:
			_radio(_voice(), "%d em %s!", [many, zone])

var _heard_at := 0.0

## Tiros e passos de rivais que os meus ouviram (o mesmo tiro, ouvido por três, conta uma vez).
func heard(at: Vector3, loud: float) -> void:
	if game._time - _heard_at < 0.11:
		return
	_heard_at = game._time
	var zone := zone_of(at)
	if zone != "":
		noise[zone] = minf(noise[zone] + (0.12 if loud > 30.0 else 0.04), 1.2)

func heard_skill(id: int, _skill: String) -> void:
	if game.info[id].team != team and game.net.role != "client":
		var zone := zone_of(at_of(id))
		if zone != "":
			noise[zone] = minf(noise[zone] + 0.4, 1.4)

func fell(id: int, killer: int, at: Vector3) -> void:
	if game.net.role == "client":
		return
	if game.info[id].team == team:
		_lost += 1
		var zone := zone_of(at)
		if zone != "" and not attacking():
			noise[zone] = minf(noise[zone] + 0.8, 1.8)
		if killer >= 0:
			seen[killer] = [0.0, zone_of(at_of(killer)), at_of(killer)]
			# Quem está perto troca a baixa.
			for k in bots():
				if at_of(k).distance_to(at) < 16.0 and game.info[k].bot.seeing <= 0.0:
					game.info[k].bot.avenge(at_of(killer))
	else:
		seen.erase(id)

## Um bot entrou para o lugar de quem saiu.
func joined(id: int) -> void:
	if game.net.role == "client":
		return
	if not jobs.has(id):
		jobs[id] = {"role": Rules.AGENTS[game.pilots[id].skin].role, "gate": "frente", "wait": Vector3.ZERO, "enter": Vector3.ZERO, "post": Vector3.ZERO, "look": Vector3.ZERO, "inside": false, "noise": false, "site": site}
	jobs[id].site = site
	if attacking():
		_place(id, 0)
	else:
		_guard(id, 0)

func round_over(side: int) -> void:
	if game.net.role == "client":
		return
	var won := side == team
	var letter: String = game.spike.site if game.spike.planted else site
	for key in tried:
		tried[key] *= 0.7
	if attacking():
		tried[letter] += 0.9 if won else -0.6
	else:
		var hot := heat_of()
		var where: String = game.spike.site if game.spike.planted else ""
		for key in hot:
			if where == "" and hot[key] > 0.7:
				where = key
		if where != "":
			tried[where] += 1.0

## A pessoa toca num local do minimapa: a atacar, vai tudo para lá; a defender, vão dois.
func ask(letter: String) -> void:
	if game.net.role == "client" or not Map.SITES.has(letter) or jobs.is_empty() or game.spike.planted:
		return
	if attacking():
		turn_to(letter, "Entendido: %s")
	else:
		var there := bots().filter(func(k): return jobs[k].site == letter).size()
		called = letter + "!"
		_send(letter, there + 2)
		_radio(_voice(), "Entendido: %s", [letter])

## A jogada escolhida na compra. Refaz o plano da ronda.
func choose(what: String) -> void:
	choice = what
	if game.net.role == "client" or game.phase != "conta" or not (ATTACKS.has(what) or DEFENCES.has(what) or what == "auto"):
		return
	_last_play = ""
	_choose("tudo")
	if attacking():
		stage = "juntar"
		_plan_attack()
	else:
		_plan_defence()
	game.radio(-1, team, "PLANO: %s", [plan_name()])

func _radio(id: int, key: String, args: Array) -> void:
	if _radio_in > 0.0 or id < 0:
		return
	_radio_in = 2.2
	game.radio(id, team, key, args)
