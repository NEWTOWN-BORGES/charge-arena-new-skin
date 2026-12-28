extends Node3D
## As marcas e o REMATE. Um combo vai deixando no rival coisas de quem lhe bate (células, kunais, luas, sementes…), até três: uma
## por cada três golpes ou por cada golpe forte. Manter o ATAQUE depois de um golpe que entrou é o REMATE: quem bate vira-lhe as
## costas, faz o seu sinal (fight_moves.gd, `*_remate`) e elas rebentam uma a uma. Cada marca rebenta à maneira de quem a deixou,
## e três de robôs diferentes doem mais. Quem foge a tempo leva-as para fora do corpo.

const Rules = preload("res://scripts/fight/fight_rules.gd")
const Steel = preload("res://scripts/fight/fight_steel.gd")
const Flora = preload("res://scripts/fight/fight_flora.gd")
const Powers = preload("res://scripts/fight/fight_powers.gd")

const MOST := 3
const LAST := 11.0                       # segundos sem levar até caírem sozinhas
const GAP := 0.135                       # entre uma a rebentar e a seguinte
const APART := 0.20                      # entre uma a colar-se e a seguinte
const HOLD := 0.20                       # quanto se mantém o ATAQUE
const HURT := 21.0                       # o que faz cada uma
const EXTRA := 13.0                      # o que a última junta por cada marca
const MIX := 15.0                        # e por cada robô diferente a seguir ao primeiro

## O sinal de cada escola.
const SIGN := {"boxe": "bit_remate", "trincheira": "sal_remate", "astros": "orb_remate", "jardim": "bro_remate", "florido": "bro_remate", "luta": "big_remate", "vazio": "ecl_remate", "oficina": "ros_remate", "ninja": "nin_remate", "trovao": "tro_remate", "mare": "mar_remate",
	"ritmo": "bat_remate", "corrente": "gan_remate", "cavaleiro": "hel_remate", "iman": "mag_remate", "lanceiro": "poe_remate", "foice": "foi_remate"}

## O que cada um deixa: o objeto (fight_props.gd), o tamanho, e se fica espetado ou a andar à roda.
const THING := {0: ["celula", 1.0, "crava"], 1: ["missil", 0.8, "crava"], 2: ["lua", 0.42, "roda"], 3: ["botao", 1.0, "crava"], 4: ["peso", 0.55, "crava"], 5: ["espinho0", 0.34, "crava"], 6: ["parafuso", 1.0, "crava"],
	7: ["kunai", 1.1, "crava"], 8: ["coracao", 0.7, "roda"], 9: ["arpeu", 0.55, "crava"], 10: ["sol", 0.32, "roda"], 11: ["sucata", 0.62, "crava"], 21: ["dardo", 0.62, "crava"], 16: ["lua_rubra", 0.36, "roda"]}

## Onde ficam: à altura do peito, da anca e do ombro, à volta do corpo.
const SPOTS := [Vector3(0.30, 0.22, -0.26), Vector3(-0.32, -0.18, -0.22), Vector3(0.10, 0.42, 0.30)]

var game
var _on := [[], []]                      # por equipa de quem as tem em cima
var _wait := [0.0, 0.0]
var _guests: Array = []                  # os assistentes que vieram assinar: [quem, segundos que faltam]
var _dice := RandomNumberGenerator.new()

func _init(p_game) -> void:
	game = p_game
	name = "Marcas"
	_dice.randomize()

func clear() -> void:
	for list in _on:
		for m in list:
			_free(m)
		list.clear()
	for g in _guests:
		if is_instance_valid(g[0]) and g[0].state == "ult" and game.leader(g[0].team) != g[0]:
			game._leave(g[0])
	_guests.clear()

func many(vic) -> int:
	return _on[vic.team].size()

## De quantos robôs diferentes são as que ele tem.
func kinds(vic) -> int:
	var seen := {}
	for m in _on[vic.team]:
		seen[m.of] = true
	return seen.size()

static func of(f) -> int:
	return f.skin if THING.has(f.skin) and f.skin > 11 else f.base

# ---- colar

## Um golpe de `att` entrou: chegou a altura de lhe deixar mais uma?
func struck(att, vic, h: Dictionary, before: float, now: float) -> void:
	if h.has("marca") or att.skin == Rules.DUMMY or game.phase != "luta":
		return
	for m in _on[vic.team]:
		m.age = 0.0
	if h.get("forte", false) or int(now / 3.0 + 0.001) > int(before / 3.0 + 0.001):
		leave(att, vic)

func leave(att, vic) -> bool:
	var list: Array = _on[vic.team]
	var what := of(att)
	if list.size() >= MOST and _wait[vic.team] <= 0.0 and THING.has(what) and not list.any(func(m): return m.of == what):
		# Chega outro robô e já não há lugar: a dele fica com o de uma repetida.
		for m in list:
			if list.filter(func(o): return o.of == m.of).size() > 1:
				_free(m)
				list.erase(m)
				break
	if list.size() >= MOST or _wait[vic.team] > 0.0 or not THING.has(what):
		return false
	_wait[vic.team] = APART
	var slot := 0
	while list.any(func(m): return m.slot == slot):
		slot += 1
	var m := {"of": what, "by": att, "slot": slot, "age": 0.0, "born": 0.0, "node": _make(what, att), "tone": att.shot, "tones": Steel.ramp(att.skin, att.shot), "spin": _dice.randf() * TAU}
	list.append(m)
	_place(m, vic)
	var at: Vector3 = m.node.global_position
	game.fx.star(at, att.shot.lightened(0.4), 0.7, 0.12)
	game.look.ring(at, 0.1, 0.7, 0.04, att.shot, 0.2)
	game.sound.at("laser_tique" if list.size() < MOST else "sol_tique", at, 1.3, 0.9 + 0.22 * list.size())
	if list.size() == MOST:
		game.hud.marked(vic.team)
	return true

func _make(what: int, f) -> Node3D:
	var thing: Array = THING[what]
	var node: MeshInstance3D
	match String(thing[0]):
		"botao":
			# A semente do BROTO: um botão de flor, fechado.
			var bud := Node3D.new()
			var skin: ShaderMaterial = game.flora._skin(f.awake)
			skin.set_shader_parameter("petala_a", Vector3(1.0, 0.45, 0.66) if not f.awake else Vector3(1.0, 0.86, 0.52))
			for k in 5:
				var leaf := MeshInstance3D.new()
				leaf.mesh = Flora.shape("botao_petala" if k < 3 else "botao_sepala")
				leaf.material_override = skin
				leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				leaf.basis = Basis(Vector3.UP, TAU * k / 3.0) * Basis(Vector3.RIGHT, 0.12)
				leaf.scale = Vector3.ONE * (0.20 if k < 3 else 0.17)
				bud.add_child(leaf)
			add_child(bud)
			return bud
		"lua":
			node = game.props.make(game, "lua%d" % _dice.randi_range(0, 2), game.props.paint_of(game, f))
		"lua_rubra":
			node = game.props.make(game, "lua1", {"shell": Color("c81e34"), "trim": Color("4a0a16"), "dark": Color("2a060e"), "metal": Color("7a1424"), "glow": Color("ff4d5e")})
		"sucata":
			node = game.props.make(game, "sucata%d" % _dice.randi_range(0, 4))
		_:
			node = game.props.make(game, thing[0], game.props.paint_of(game, f))
	add_child(node)
	return node

## O sítio de uma marca neste instante: presa ao corpo dele, caia ele como cair, ou à roda dele.
func _place(m: Dictionary, vic) -> void:
	var thing: Array = THING[m.of]
	var pop := 1.0 + 1.1 * maxf(0.0, 1.0 - m.born / 0.16) - 0.25 * maxf(0.0, 1.0 - absf(m.born - 0.20) / 0.06)
	var size: float = float(thing[1]) * pop
	var body: Transform3D = vic.pivot.global_transform.orthonormalized()
	var heart: Vector3 = body * Vector3(0, 1.15 * vic.big, 0)
	if thing[2] == "roda":
		var turn: float = game.time * 3.4 + TAU * m.slot / 3.0
		var out := Vector3(cos(turn), 0.28 * sin(turn * 1.0 + m.slot), sin(turn))
		var beat := 1.0 + (0.16 * maxf(sin(game.time * 9.0), 0.0) if m.of == 8 else 0.0)
		m.node.global_transform = Transform3D(Basis(Vector3.UP, -turn).scaled(Vector3.ONE * maxf(size * beat, 0.03)), heart + out * 0.72 * vic.big)
	else:
		var spot: Vector3 = SPOTS[m.slot] * vic.big
		var out: Vector3 = (body.basis * Vector3(spot.x, spot.y * 0.35, spot.z)).normalized()
		var shiver := sin(game.time * 60.0) * 0.02 if m.has("hot") else 0.0
		m.node.global_transform = Transform3D(game.props.facing(-out if m.of != 3 else out, m.spin, maxf(size, 0.03)) * (Basis(Vector3.RIGHT, -PI * 0.5) if m.of == 3 else Basis.IDENTITY), heart + body.basis * spot + out * (0.10 + shiver))

# ---- largar

func _free(m: Dictionary) -> void:
	m.gone = true
	if is_instance_valid(m.node):
		m.node.queue_free()

## Fugiu, trocou ou ficou limpo: as que tinha soltam-se e caem ali.
func drop(vic) -> void:
	for m in _on[vic.team]:
		if is_instance_valid(m.node):
			var at: Vector3 = m.node.global_position
			game.fx.sparks(at, m.tone, 5, 4.0, 0.06, 0.3)
			game.fx.glow(at, m.tone, 0.6, 0.18)
		_free(m)
	_on[vic.team].clear()

func tick(dt: float) -> void:
	for g in _guests:
		g[1] -= dt
		if g[1] <= 0.0 and is_instance_valid(g[0]) and g[0].state == "ult" and game.leader(g[0].team) != g[0]:
			game._leave(g[0])
	_guests = _guests.filter(func(g): return g[1] > 0.0)
	for team in 2:
		_wait[team] = maxf(_wait[team] - dt, 0.0)
		var vic = game.leader(team)
		if _on[team].is_empty():
			continue
		for m in _on[team]:
			m.age += dt
		if _on[team][0].age > LAST or vic == null or not vic.visible:
			drop(vic)

## Já com o corpo desenhado.
func carry(dt: float) -> void:
	for team in 2:
		for m in _on[team]:
			m.born += dt
			if is_instance_valid(m.node):
				_place(m, game.leader(team))

# ---- o REMATE

func ready(f) -> bool:
	return game.phase == "luta" and SIGN.has(f.kit.escola) and many(f.foe()) > 0

## Quem bate virou costas: o rival fica suspenso no golpe até ao sinal.
func begin(f, seconds: float) -> void:
	var vic = f.foe()
	vic.vel *= 0.12
	vic.stun = maxf(vic.stun, vic.t + seconds + 0.35)
	if vic.state == "voa":
		vic.vel.y = 1.4
		vic.floaty = seconds + 0.3
		vic.spin = 0.4
	else:
		vic.play("leva_c", 0.55, 0.08)
	vic.hurt_age = 0.0
	for m in _on[vic.team]:
		m.hot = true
	game.sides[f.team].combo_t = maxf(game.sides[f.team].combo_t, seconds + 0.8)
	game.eye.film(f, vic, "sinal", seconds + GAP * many(vic) + 0.46)
	_invite(f, vic)
	game.sound.at("inspira", vic.chest(), 0.8, 1.2)
	game.hud.finisher(f.team, many(vic), kinds(vic))

## Os outros da equipa que também lá deixaram marcas aparecem ao lado dele, cada um com o seu sinal.
func _invite(f, vic) -> void:
	var way: Vector3 = (vic.position - f.position) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.1 else f.ahead()
	var side: Vector3 = way.cross(Vector3.UP)
	if game.netted():
		game.eye._film["side"] = side      # a dois, cada câmara está do seu lado: o sítio deles tem de ser o mesmo nos dois telemóveis
	else:
		side = game.eye._film.get("side", side)
	for m in _on[vic.team]:
		var g = m.by
		if g == f or g.team != f.team or g.state != "fora" or _guests.size() >= 2:
			continue
		var spot: Vector3 = f.position * Vector3(1, 0, 1) + (way * 0.2 - side * 1.6 if _guests.is_empty() else way * 0.9 + side * 1.3)
		g.place(game.map.near(spot), vic.position)
		g.enter("ult")
		g.play(SIGN[g.kit.escola], 1.0, 0.05)
		game.look.blink(f.position, g.position, g.shot)
		_guests.append([g, 1.15])
	if not _guests.is_empty():
		game.eye._film["wide"] = 1.32

## Numa cena: rebenta a primeira que lá estiver, sem contas.
func pop(vic, k: int, end: bool) -> void:
	if _on[vic.team].is_empty():
		return
	var m: Dictionary = _on[vic.team].pop_front()
	var at: Vector3 = m.node.global_position
	_free(m)
	call("_as_%d" % m.of, m, at, vic.position * Vector3(1, 0, 1), vic, k, end)

## O sinal: rebentam por ordem.
func fire(f) -> bool:
	var vic = f.foe()
	var list: Array = _on[vic.team].duplicate()
	if list.is_empty() or game.phase != "luta":
		return false
	var mixed := kinds(vic)
	game.sound.at("zas_forte", f.chest(), 0.7, 1.3)
	game.fx.star(f.eye() + Vector3(0, 0.35, 0), Color.WHITE, 0.9, 0.12)
	for k in list.size():
		var end: bool = k == list.size() - 1
		game.arts.later(0.03 + GAP * k + (0.07 if end and k > 0 else 0.0), _burst.bind(f, vic, list[k], k, end, list.size(), mixed))
	return true

func _burst(f, vic, m: Dictionary, k: int, end: bool, all: int, mixed: int) -> void:
	if m.has("gone") or not is_instance_valid(vic) or vic != game.leader(vic.team) or game.phase != "luta":
		return
	var at: Vector3 = m.node.global_position
	_on[vic.team].erase(m)
	_free(m)
	var hurt := HURT + (EXTRA * all + MIX * (mixed - 1) if end else 0.0)
	var up: bool = vic.position.y > 0.3
	var ground: Vector3 = vic.position * Vector3(1, 0, 1)
	call("_as_%d" % m.of, m, at, ground, vic, k, end)
	var got: String = game.strike(f, vic, {"dano": hurt, "tipo": "longe" if end else ("ar" if up else "medio"), "forte": end, "para": 0.13 if end else 0.045, "vezes": 5 if not end else 1, "de_longe": true, "marca": true,
		"tom": m.tone, "brilho": 1.5 if end else 1.1, "atordoa": 0.7, "empurra": 0.92 if end else 0.25})
	if got != "acerta" or not end:
		return
	if all == MOST:
		game.grand.blow(f, vic, vic.chest(), m.tone)
		game.slow_motion(0.26, 0.30)
		game.look.explosion(at, 2.0, m.tone, true)
	game.eye.slam(0.5 + 0.15 * all)
	game.map.cheer(0.9)

# ---- como rebenta a de cada um: (marca, onde está, o chão por baixo, quem a tem, a ordem, se é a última)

func _as_0(m: Dictionary, at: Vector3, _g: Vector3, _v, k: int, _end: bool) -> void:
	# BIT: a célula entra em curto.
	game.look.explosion(at, 1.0, m.tone)
	game.look.shock(at, 1.5, m.tone)
	game.grand.star(at, 1.5, Color.WHITE, m.tone, 0.16)
	game.sound.at("explode", at, 1.0, 1.1 + 0.08 * k)

func _as_1(m: Dictionary, at: Vector3, g: Vector3, _v, k: int, end: bool) -> void:
	# SALVO: o míssil colado acaba a viagem.
	game.look.explosion(at, 1.3, m.tone, end)
	game.fx.smoke(at, Color("6a625a"), 8, 0.9, 0.9, 0.5, 0.8)
	for n in 2:
		game.props.toss(game.props.put("capsula", null, 1.6), at, Vector3(_dice.randf_range(-3, 3), _dice.randf_range(3, 6), _dice.randf_range(-3, 3)), 1.0)
	if end:
		game.props.crack(g, 1.5)
	game.sound.at("explode_grande" if end else "explode", at, 1.0, 0.9 + 0.06 * k)

func _as_2(m: Dictionary, at: Vector3, _g: Vector3, v, k: int, end: bool) -> void:
	# ÓRBITA: a lua cai do seu lugar para dentro dele.
	var heart: Vector3 = v.chest()
	game.grand.rope(at + (at - heart) * 1.6, heart, m.tones, 0.5, 0.26, 2)
	game.look.ring(heart, 0.2, 2.0, 0.07, m.tone, 0.32)
	game.fx.debris(heart, [m.tones[0], m.tones[1], Color("d9d2f2")], 9, 5.0, 0.16, 0.9, (heart - at) * 3.0)
	if end:
		game.look.collapse(heart, 2.2, m.tone)
	game.sound.at("lua_forte" if end else "lua", heart, 1.1, 0.9 + 0.1 * k)

func _as_3(m: Dictionary, at: Vector3, g: Vector3, v, k: int, end: bool) -> void:
	# BROTO: a semente abre-se de repente.
	var wild: bool = m.by.awake
	game.flora.petals(at, 12, (at - v.chest()) * 6.0 + Vector3(0, 1.5, 0), 4.0, wild)
	if end:
		game.flora.grow("arvore", g, _dice.randf() * TAU, 0.10, 0.45, 0.4, 0.85, wild)
	else:
		game.flora.grow("espeto", g + Vector3(0.5, 0, 0).rotated(Vector3.UP, TAU * k / 3.0), _dice.randf() * TAU, 0.07, 0.4, 0.3, 0.9, wild)
	game.sound.at("tronco" if end else "raiz", at, 1.0, 1.0 + 0.1 * k)

func _as_4(m: Dictionary, at: Vector3, g: Vector3, v, k: int, end: bool) -> void:
	# BIGORNA: o peso multiplica-se e cai-lhe em cima.
	var big: float = 1.5 if end else 1.0
	var node: MeshInstance3D = game.props.put("bigorna" if end else "peso", m.by, big)
	var over := Vector3(0.35, 0, 0).rotated(Vector3.UP, TAU * k / 3.0) * (0.0 if end else 1.0)
	game.props.run(node, 0.5, func(n: Node3D, t: float, _d: float) -> void:
		n.position = v.position + over + Vector3(0, lerpf(1.7 * v.big + 1.1, 0.35 * big, minf(t * 5.0, 1.0)), 0)
		n.rotation.y = 0.6 * k
		n.scale = Vector3.ONE * big * (1.0 - smoothstep(0.75, 1.0, t) * 0.96))
	game.quake(g, 0.5 if end else 0.25)
	if end:
		game.grand.rocks(g, Powers._around(7, 0.0), 2.4, m.tones, {"vida": 1.2, "tamanho": 0.7, "pedra": game.map.rubble(), "corre": 0.04})
	game.sound.at("bigorna" if end else "ferro_forte", at, 1.0, 0.86 + 0.08 * k)

func _as_5(m: Dictionary, at: Vector3, _g: Vector3, v, k: int, end: bool) -> void:
	# ECLIPSE: o vazio que lhe deixou puxa tudo para dentro.
	game.grand.black_star(at, 1.6 if not end else 2.6, m.tone, 0.22)
	if end:
		game.grand.vortex(v.chest(), 1.5, m.tones, 0.6)
		game.look.collapse(v.chest(), 2.4, m.tone)
	game.sound.at("colapso" if end else "aspira", at, 1.0, 1.1 + 0.12 * k)

func _as_6(m: Dictionary, at: Vector3, _g: Vector3, v, k: int, end: bool) -> void:
	# ROSCA: o parafuso aperta até saltar.
	var out: Vector3 = (at - v.chest()).normalized()
	game.fx.sparks(at, Color("ffd9a0"), 14, 9.0, 0.08, 0.4, out, 45.0, -9.0)
	for n in (4 if end else 2):
		game.props.toss(game.props.put("porca" if n % 2 == 0 else "parafuso", m.by, 1.1), at, out.rotated(Vector3.UP, _dice.randf_range(-1, 1)) * 5.0 + Vector3(0, _dice.randf_range(3, 6), 0), 1.1)
	game.look.explosion(at, 1.2 if end else 0.8, m.tone, end)
	game.sound.at("ferro_forte" if end else "ferro", at, 1.0, 1.1 + 0.14 * k)

func _as_7(m: Dictionary, at: Vector3, g: Vector3, _v, k: int, end: bool) -> void:
	# FAÍSCA: cada kunai é um para-raios.
	game.grand.bolt(g + (at - g) * Vector3(1, 0, 1), m.tones, 1.5 if end else 0.9)
	game.look.lightning(g, 1.8 if end else 1.0, m.tone)
	game.sound.at("trovao_grande" if end else "trovao", at, 1.0, 1.05 + 0.08 * k)

func _as_8(m: Dictionary, at: Vector3, g: Vector3, v, k: int, end: bool) -> void:
	# BATIDA: três batidas, e à terceira pára.
	var heart: Vector3 = v.chest()
	game.look.ring(heart, 0.2, 2.6 if end else 1.6, 0.09, m.tone, 0.34)
	game.look.ring(g + Vector3(0, 0.08, 0), 0.3, 3.4 if end else 2.0, 0.07, m.tone, 0.4)
	game.grand.star(at, 1.2, Color.WHITE, m.tone, 0.14)
	if end:
		game.look.lightning(g, 1.4, m.tone)
	game.sound.at("coracao" if not end else "embate", at, 1.4, 1.0 + 0.12 * k)

func _as_9(m: Dictionary, at: Vector3, _g: Vector3, v, k: int, end: bool) -> void:
	# GANCHO: uma bala de canhão por cada arpéu.
	var from: Vector3 = v.chest() + Vector3(5.0, 2.6, 0).rotated(Vector3.UP, TAU * k / 3.0 + 0.5)
	game.grand.rope(from, at, m.tones, 0.32, 0.18, 1)
	game.look.explosion(at, 1.5 if end else 1.0, Color("ff9a3c"), end)
	game.fx.debris(at, [Color("7a4a26"), Color("a87038"), Color("4a3020")], 8, 6.0, 0.16, 0.9)
	game.sound.at("canhao", at, 1.0, 1.05 - 0.08 * k)

func _as_10(m: Dictionary, at: Vector3, g: Vector3, _v, k: int, end: bool) -> void:
	# HÉLIO: o sol que lá ficou guardado sai numa coluna de luz.
	var spot := g + (at - g) * Vector3(1, 0, 1)
	game.grand.column(g if end else spot, 1.2 if end else 0.5, 7.0, m.tones, 0.6 if end else 0.4)
	game.look.ring(spot + Vector3(0, 0.08, 0), 0.2, 2.6 if end else 1.4, 0.08, m.tone, 0.4)
	game.sound.at("sol" if end else "feixe", at, 0.9, 1.1 + 0.1 * k)

func _as_11(m: Dictionary, at: Vector3, _g: Vector3, v, k: int, end: bool) -> void:
	# MAGNUS: a sucata chama mais sucata, e fecha-se nele.
	var heart: Vector3 = v.chest()
	for n in (6 if end else 3):
		var far := Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-0.2, 1.0), _dice.randf_range(-1, 1)).normalized() * 2.6
		var node: MeshInstance3D = game.props.scrap(-1, 1.0)
		var size: float = node.scale.x
		game.props.run(node, 0.36, func(p: Node3D, t: float, _d: float) -> void:
			p.position = heart + far * (1.0 - smoothstep(0.0, 0.35, t)) * (1.0 if t < 0.4 else 0.0) + far * 0.6 * maxf(t - 0.4, 0.0)
			p.rotation += Vector3(0.2, 0.3, 0.1)
			p.scale = Vector3.ONE * size * (1.0 - 0.9 * smoothstep(0.6, 1.0, t)))
	game.fx.sparks(at, m.tone, 10, 8.0, 0.08, 0.35)
	if end:
		game.look.explosion(heart, 1.6, m.tone, true)
	game.sound.at("placa" if not end else "ferro_forte", at, 1.1, 0.9 + 0.1 * k)

func _as_21(m: Dictionary, at: Vector3, g: Vector3, v, k: int, end: bool) -> void:
	# POENTE: o dardo ainda tinha brasa.
	game.fx.fire(at, m.tone, 14, 0.7, 0.45, 0.5, 3.0)
	game.fx.embers(at, m.tone.lightened(0.3), 10, 5.0, 0.08, 0.7)
	game.look.explosion(at, 1.4 if end else 0.9, m.tone, end)
	if end:
		game.grand.column(g, 1.0, 5.5, m.tones, 0.5)
	else:
		game.ninja.slash(at, (at - v.chest()).normalized(), m.tone, 2.0, 0.2)
	game.sound.at("chama", at, 1.0, 1.0 + 0.12 * k)

func _as_16(m: Dictionary, at: Vector3, _g: Vector3, v, k: int, end: bool) -> void:
	# ECLIPSE RUBRO: a lua vermelha abre-se numa foice.
	var heart: Vector3 = v.chest()
	var way := Vector3(1, 0, 0).rotated(Vector3.UP, TAU * k / 3.0 + 0.4)
	for n in (3 if end else 1):
		game.ninja.slash(heart, way.rotated(Vector3.UP, 1.05 * n) + Vector3(0, 0.5 - 0.5 * n, 0), m.tone, 3.4 if end else 2.4, 0.24)
	game.grand.black_star(heart, 2.4 if end else 1.3, m.tone, 0.2)
	game.sound.at("talho_forte" if end else "talho", at, 1.0, 0.9 + 0.1 * k)
