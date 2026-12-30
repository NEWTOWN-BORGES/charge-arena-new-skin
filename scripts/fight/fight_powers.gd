extends Node3D
## O que fazem as abilidades da LUTA (Rules.POWERS): os disparos, as bolas que perseguem, as minas do chão, a torre, os campos e os
## feixes. Um lutador chama fire() nos instantes marcados; o que voa ou fica no ringue vive aqui. O dano passa sempre por
## fight_match.gd (strike) e o que se vê vem da biblioteca de efeitos (scripts/fps/tactic_fx.gd).

const Rules = preload("res://scripts/fight/fight_rules.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Props = preload("res://scripts/fight/fight_props.gd")

var game
var shots: Array = []          # {node, at, vel, by, life, size, h, home, tone, kind, puff}
var fields: Array = []         # {kind, at, by, left, t, ...}
var beams: Array = []          # {by, left, bite, tone, h}
var turrets: Array = []        # {node, gun, rotor, at, by, left, cool}
var _wait: Array = []

func clear() -> void:
	clear_shots()
	for item in turrets:
		if is_instance_valid(item.node):
			item.node.queue_free()
		_drop(item)
	turrets = []

## A simulação dos disparos pára durante as cenas e o K.O. Nenhum projétil
## deve ficar suspenso na imagem nem voltar a acertar depois da cena.
func clear_shots() -> void:
	for s in shots:
		if is_instance_valid(s.node):
			s.node.queue_free()
		_drop(s)
	shots.clear()
	for w in _wait:
		for node in w[2]:
			if is_instance_valid(node):
				node.queue_free()
	_wait.clear()
	# Os avisos no chão acabam durante a cena. Nem as pedras do poço
	# ficam suspensas nem a onda retoma sem aviso quando a luta volta.
	for z in fields:
		_drop(z)
	fields.clear()
	for beam in beams:
		game.grand.cut(beam.ray, beam.turn)
	beams.clear()

## Quem ainda pode segurar um objeto. Um disparo já solto segue sozinho.
func _holding(f) -> bool:
	return is_instance_valid(f) and f.visible and not f.broken and not f.down() and f.state not in ["fora", "sai", "ult", "perdido"]

## Os objetos que um disparo ou um campo ainda tenha no ringue.
func _drop(item: Dictionary) -> void:
	for node in item.get("nodes", []) + [item.get("cord")]:
		if node != null and is_instance_valid(node):
			node.queue_free()

func _after(seconds: float, call: Callable, nodes := []) -> void:
	_wait.append([seconds, call, nodes])

## Um golpe que não vem de um punho: `dano`, `tipo` e o resto como em Rules.HITS.
static func blow(dano: float, tipo: String, tone: Color, more := {}) -> Dictionary:
	var h := {"dano": dano, "tipo": tipo, "tom": tone, "para": 0.05, "de_longe": true, "ganha": 0.4}
	h.merge(more, true)
	return h

func _near(f, reach: float, high := 2.2) -> bool:
	var enemy = f.foe()
	var d: Vector3 = enemy.position - f.position
	return Vector2(d.x, d.z).length() < reach and absf(d.y) < high

# ---- os disparos

## O disparo de longe: a bola de cada robô; quem tem lâmina atira o corte.
func bolt(f) -> void:
	if f.ninja():
		game.ninja.throw(f, f._shots)
		return
	var way: Vector3 = f.aim_way()
	var from: Vector3 = f.mouth() if not f.blade() else f.chest() + way * 0.8
	var node: Node3D
	if f.gardener():
		# No ar a vinha acompanha a colisão real, até quando falha o alvo.
		var air: bool = not f.grounded() or not f.foe().grounded()
		node = game.flora.vine(f.awake) if air else game.flora.blade(0.62, f.awake)
		var shot := _launch(f, node, from, way * 24.0, 0.44, blow(11.0, "leve", Rules.SEIVA, {"para": 0.02, "brilho": 0.6, "atordoa": 0.30, "som": "folha"}), 0.95, 1.6, "vinha" if air else "folha")
		if air:
			shot.rose = f.awake
			game.flora.stretch_vine(node, game.flora.hand(f, "r"), shot.vel, shot.rose)
		game.fx.embers(from, Rules.SEIVA, 3, 2.0, 0.08, 0.3)
		return
	if f.blade():
		node = _crescent(1.5, f.shot)
		node.basis = Basis.looking_at(way, Vector3.UP) * Basis(Vector3.BACK, randf_range(-0.7, 0.7))
	var h := blow(10.0, "leve", f.shot, {"para": 0.02, "brilho": 0.6, "atordoa": 0.30, "lamina": f.blade()})
	if f.blade():
		_launch(f, node, from, way * 27.0, 0.42, h, 0.9, 0.0)
		return
	# Cada um dispara uma coisa dele: a carga de plasma, a bala, a lua, o peso, o parafuso, a seringa, a bala de canhão, a roda dentada.
	var form: Array = Props.SHOTS.get(String(f.kit.a), Props.SHOTS.explosao)
	game.fx.muzzle(from, way, f.shot, 0.05, 2, 0.5)
	_object(f, form[0], form[1], from, way * 27.0, 0.42, h, 0.9, 0.0, form[2], form[3])

## Dispara um objeto: `turns` voltas por segundo, sobre o eixo do voo (`ahead`) ou às cambalhotas.
func _object(f, what: String, big: float, at: Vector3, vel: Vector3, size: float, h: Dictionary, life: float, home: float, turns: float, ahead: bool, kind := "") -> Dictionary:
	var node: Node3D = game.props.put(what, f, big)
	if what == "bala":
		node.add_child(game.Ninja._tail(h.tom, 0.62, 0.030))
	var one := _launch(f, node, at, vel, size, h, life, home, kind)
	one.merge({"roll": turns * TAU, "turned": randf() * TAU, "ahead": ahead, "big": big})
	node.basis = Props.facing(vel, 0.0, big)
	return one

func _launch(f, node: Node3D, at: Vector3, vel: Vector3, size: float, h: Dictionary, life: float, home: float, kind := "") -> Dictionary:
	node.position = at
	var one := {"node": node, "at": at, "vel": vel, "by": f, "life": life, "size": size, "h": h, "home": home, "tone": h.tom, "kind": kind, "puff": 0.0}
	shots.append(one)
	return one

## Um crescente de luz deitado: o corte que voa.
func _crescent(size: float, tone: Color) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 14:
		var pair := []
		for s in [k / 14.0, (k + 1) / 14.0]:
			var a := lerpf(-1.25, 1.25, s)
			var thick: float = 0.30 * cos(a * 1.18)
			pair.append(Vector3(sin(a), 0, -cos(a)) * size)
			pair.append(Vector3(sin(a), 0, -cos(a)) * (size - maxf(thick, 0.0) * size) + Vector3(0, 0, 0.12 * size))
		for i in [0, 2, 3, 0, 3, 1]:
			st.add_vertex(pair[i])
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = tone.lightened(0.25)
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

## A sucata que fica no lugar de quem trocou: peças dele, com as cores dele, que caem.
func decoy(f) -> void:
	var tone: Color = game.tone_of(f.team)
	for k in 9:
		var from: Vector3 = f.position + Vector3(randf_range(-0.35, 0.35), 0.25 + k * 0.17, randf_range(-0.3, 0.3))
		var out := Vector3(randf_range(-1.9, 1.9), randf_range(0.8, 3.8), randf_range(-1.9, 1.9))
		game.props.toss(game.props.put("peca%d" % (k % 4), f, randf_range(0.9, 1.15)), from, out, 1.3)
	game.fx.smoke(f.chest(), Color("f4efe6"), 14, 1.1, 0.6, 0.8, 0.3)
	game.fx.sparks(f.chest(), tone, 12, 6.0, 0.08, 0.4)

# ---- o que cada abilidade faz no seu instante `n`

func fire(f, what: String, n: int) -> void:
	# A pose de um assistente pode acabar durante uma cena ou depois do sino.
	if game.phase != "luta":
		return
	var enemy = f.foe()
	var look = game.look
	var tone: Color = Rules.tone(what)
	var way: Vector3 = f.aim_way()
	var flat: Vector3 = Vector3(way.x, 0, way.z).normalized() if Vector2(way.x, way.z).length() > 0.05 else f.ahead()
	# Os campos que percorrem o chão e as suas marcas ficam na arena mesmo num salto.
	var ground: Vector3 = f.position * Vector3(1, 0, 1)
	var icon: String = Rules.POWERS[what].icone
	var from: Vector3 = f.mouth()
	match what:
		"explosao":
			var shot := _object(f, "celula", 1.35, from, way * 21.0, 0.8, blow(92.0, "longe", tone, {"forte": true, "para": 0.12, "brilho": 1.5}), 1.4, 1.6, 1.3, true, "rebenta")
			look.Light.ball(shot.node, Vector3.ZERO, 0.24, tone)
			game.fx.muzzle(from, way, tone, 0.08, 6, 1.2)
			look.ring(from, 0.3, 1.5, 0.08, tone, 0.3).basis = Basis.looking_at(way) * Basis(Vector3.RIGHT, PI * 0.5)
			game.sound.at("canhao", from, 1.0, 1.12)
			game.shake(0.35)
		"laser":
			var ray: Dictionary = game.grand.ray(from, from + f.aim_way() * 18.0, game.Steel.ramp(f.skin, tone), 0.36, 0.96, 0.62)
			beams.append({"by": f, "left": 0.92, "bite": 0.0, "tone": tone, "n": 0, "ray": ray, "turn": ray.turn})
			game.sound.at("feixe", from, 0.8, 1.06)
		"morteiro":
			var spot: Vector3 = enemy.position + enemy.vel * Vector3(0.35, 0, 0.35) + Vector3(game.dice.randf_range(-0.8, 0.8), 0, game.dice.randf_range(-0.8, 0.8)) * n
			spot = game.map.near(spot)
			var node: Node3D = game.props.put("morteiro", f, 1.05)
			look.fly(node, from + Vector3(0, 0.4, 0), spot, 0.85, 5.0, tone)
			var mark: Node3D = look.landing(spot, 2.0, 0.85, tone)
			game.fx.muzzle(from, Vector3.UP, tone, 0.08, 4, 0.8)
			game.sound.at("morteiro", from, 1.0, 1.0 + 0.04 * n)
			_after(0.85, func() -> void: _burst(f, spot, 2.3, blow(40.0, "varre", tone, {"forte": n == 2, "para": 0.07})), [node, mark])
		"metralhadora":
			var wide := Vector3(game.dice.randf_range(-0.05, 0.05), game.dice.randf_range(-0.03, 0.04), game.dice.randf_range(-0.05, 0.05))
			_object(f, "bala", 2.4, from, (way + wide).normalized() * 34.0, 0.42, blow(9.5, "leve", tone, {"para": 0.012, "brilho": 0.55, "atordoa": 0.28}), 0.5, 0.0, 4.0, true)
			game.props.shell_out(from, way)
			game.fx.muzzle(from, way, tone, 0.04, 2, 0.6)
			game.sound.at("metralha", from, 0.9)
			f.vel -= flat * 0.7
		"gravidade":
			var spot: Vector3 = enemy.position
			spot.y = 0.0
			var rocks := []
			for k in 7:
				rocks.append(game.props.put("meteoro%d" % (k % 2), null, 0.01))
			fields.append({"kind": "gravidade", "at": spot, "by": f, "left": 1.35, "t": 0.0, "radius": 3.0, "held": false, "nodes": rocks})
			look.gravity_well(spot, 3.0, 1.4, tone)
			game.grand.vortex(spot, 3.3, game.Steel.ramp(f.skin, tone), 1.42)
			game.sound.at("aspira", spot, 0.7, 1.15)
		"orbes":
			var side: Vector3 = flat.cross(Vector3.UP) * (n - 1) * 0.9
			_object(f, "lua%d" % n, 1.05, f.chest() + side + Vector3(0, 1.0, 0), (side * 3.0 + Vector3(0, 3.0, 0) + flat * 5.0), 0.62, blow(33.0, "medio", tone, {"para": 0.05}), 2.6, 9.0, 0.7, false)
			game.sound.at("tiro_orbes", f.chest(), 1.0, 0.95 + 0.1 * n)
		"raizes":
			fields.append({"kind": "raizes", "at": ground + flat * 1.4, "way": flat, "by": f, "left": 0.75, "t": 0.0, "n": 0, "hit": false})
			game.sound.at(game.flora.rustle("raiz", f.awake), f.position, 1.0, 0.8)
			game.sound.at("folhas", f.position, 1.0, 1.1)
		"cura":
			var side: Dictionary = game.sides[f.team]
			var boss = game.leader(f.team)
			side.life = minf(side.life + 32.0, Rules.LIFE)
			side.shown = maxf(side.shown, side.life)
			look.heal(f.position, boss.position, tone)
			if n == 0:
				game.flora.grow("canteiro", boss.position * Vector3(1, 0, 1), randf() * TAU, 0.35, 0.9, 0.5, 1.0, f.awake)
			game.flora.petals(boss.chest(), 7, Vector3.UP * 1.5, 1.6, f.awake)
			game.sound.at("flor_abre", boss.chest(), 1.0, 1.0 + 0.1 * n)
			game.sound.at("ability_weld", boss.chest(), 0.35, 1.0 + 0.1 * n)
		"abalo":
			look.quake_line(ground, flat, tone)
			look.mark(ground, 5.6, look.Light.Mark.SHOCK, tone, 0.6)
			game.shake(0.7)
			game.sound.at("abalo", ground, 1.0)
			game.sound.duck(5.0)
			fields.append({"kind": "abalo", "at": ground, "way": flat, "by": f, "left": 0.45, "t": 0.0, "n": 0, "hit": false})
		"couraca":
			f.armor = 7.0
			game.props.plate(f)
			look.aura(f.id, "couraca", tone, 7.0, 1.2)
			look.ring(f.position + Vector3(0, 0.8, 0), 2.2, 0.5, 0.07, tone, 0.4)
			game.sound.at("cristal", f.chest(), 0.4)
		"lunar":
			var node := _crescent(2.1, tone)
			node.basis = Basis.looking_at(flat) * Basis(Vector3.BACK, 0.35)
			_launch(f, node, f.chest() + flat * 0.8, flat * 19.0, 1.35, blow(82.0, "medio", tone, {"forte": true, "lamina": true, "para": 0.10, "brilho": 1.4, "atordoa": 0.85}), 1.0, 0.0, "atravessa")
			game.sound.at("gira_forte", f.chest(), 1.4, 0.8)
			game.sound.at("onda", f.chest(), 0.6, 1.2)
			game.shake(0.3)
		"piscar":
			if n == 0:
				var was: Vector3 = f.position
				var there: Vector3 = enemy.position - enemy.ahead() * 1.7
				there.y = maxf(enemy.position.y, 0.0)
				if f.far() < 14.5:
					f.position = game.map.near(there) + Vector3(0, there.y, 0)
				f.vel = Vector3.ZERO
				f.safe = 0.14
				f.face(enemy.position)
				look.blink(was, f.position, tone)
				game.sound.at("some", f.chest(), 1.1, 0.8)
			elif _near(f, 2.9):
				game.strike(f, enemy, blow(64.0, "medio", tone, {"forte": true, "lamina": true, "para": 0.10, "atordoa": 0.8, "de_longe": false}))
		"broca":
			fields.append({"kind": "broca", "at": f.position, "way": flat, "by": f, "left": 0.62, "t": 0.0, "bite": 0.0, "n": 0, "nodes": [game.props.put("broca", f, 1.15)]})
			f.vel = flat * 15.0 + Vector3.UP * f.vel.y
			game.sound.at("broca", f.chest(), 1.2)
		"torre":
			for k in range(turrets.size() - 1, -1, -1):
				if turrets[k].by.team == f.team:
					turrets[k].left = minf(turrets[k].left, 0.01)
			var spot: Vector3 = game.map.near(f.position + flat * 1.5)
			var set: Dictionary = look.sentry(spot, f.team, 0.8)
			set.merge({"at": spot, "by": f, "left": 7.5, "cool": 0.7})
			turrets.append(set)
			game.sound.at("transforma", spot, 1.0, 1.1)
			game.sound.at("sentinelas", spot, 0.35)
		"relampago":
			_through(f, enemy, n, flat, tone)
		"kunai":
			game.ninja.mark(f)
		"dreno":
			if _near(f, 9.5, 3.5):
				look.drain(enemy, f, tone)
				if game.strike(f, enemy, blow(17.0, "leve", tone, {"para": 0.02, "atordoa": 0.40})) == "acerta":
					var side: Dictionary = game.sides[f.team]
					var his: Dictionary = game.sides[enemy.team]
					side.life = minf(side.life + 13.0, Rules.LIFE)
					var took := minf(his.energy, 5.0)
					his.energy -= took
					side.energy = minf(side.energy + took, Rules.ENERGY)
				game.sound.at("tiro_dreno", f.chest(), 1.0, 0.9 + 0.08 * n)
		"onda":
			look.tower(f.position, 0.4, 4.9, 2.2, tone, 0.5)
			look.mark(ground, 9.6, look.Light.Mark.BLOSSOM, tone, 0.7)
			look.ring(f.chest(), 0.4, 4.9, 0.05, tone, 0.45)
			_heart(f)
			game.sound.at("coracao", f.chest(), 1.4, 1.1)
			game.sound.at("solta", f.chest(), 0.9, 1.15)
			game.shake(0.35)
			if _near(f, 5.2, 3.0):
				game.strike(f, enemy, blow(58.0, "longe", tone, {"forte": true, "para": 0.10}))
		"arpeu":
			var shot := _object(f, "arpeu", 1.2, from, way * 30.0, 0.8, blow(30.0, "agarra", tone, {"para": 0.08, "atordoa": 1.0}), 0.62, 2.0, 1.5, true, "gancho")
			shot.cord = game.props.cord("corda")
			game.sound.at("arpeu", from, 1.0)
			game.sound.at("corda", from, 0.8)
		"barril":
			var node: Node3D = game.props.put("barril", f)
			look.Light.ball(node, Vector3(0.0, 0.53, 0.0), 0.06, Color("ffc06a"))
			var spot: Vector3 = game.map.near(enemy.position + enemy.vel * Vector3(0.3, 0, 0.3))
			var seconds := clampf(f.far() / 17.0, 0.30, 0.95)
			look.fly(node, f.chest() + flat * 0.5, spot + Vector3(0, 0.3, 0), seconds, 2.2, tone, 9.0, false)
			var mark: Node3D = look.landing(spot, 2.6, seconds, tone)
			_after(seconds, func() -> void: _burst(f, spot, 2.9, blow(88.0, "longe", tone, {"forte": true, "para": 0.12}), true), [node, mark])
			game.sound.at("gira_forte", f.chest(), 1.0, 0.85)
			game.sound.at("barril", f.chest(), 0.8)
		"solar":
			game.grand.column(ground + flat * 1.35, 0.60, 7.0, game.Steel.ramp(f.skin, tone), 0.70)
			game.grand.rocks(ground + flat * 1.2, _around(6), 1.7, game.Steel.ramp(f.skin, tone), {"vida": 1.0, "tamanho": 0.55, "corre": 0.03, "pedra": game.map.rubble()})
			for k in 4:
				game.fx.fire(f.position + flat * 1.2 + Vector3(0, 0.4 + k * 0.7, 0), tone, 4, 0.8, 0.5, 0.4, 3.0)
			look.mark(ground + flat * 1.1, 4.0, look.Light.Mark.BURN, Color("ff9a3a"), 1.8)
			game.sound.at("chama", f.chest(), 1.0)
			f.vel = flat * 5.0 + Vector3(0, 6.5, 0)
			f.position.y = maxf(f.position.y, 0.05)
			if _near(f, 3.6, 4.0):
				game.strike(f, enemy, blow(84.0, "lanca", tone, {"forte": true, "lamina": true, "para": 0.13, "brilho": 1.4}))
		"clarao":
			look.flare(f.chest() + flat * 1.2 + Vector3(0, 1.2, 0))
			_sun(f.chest() + flat * 1.2 + Vector3(0, 1.2, 0), flat)
			game.sound.at("chama", f.chest(), 0.8, 1.3)
			game.sound.at("solta", f.chest(), 0.7, 1.5)
			if enemy.safe <= 0.0 and f.far() < 7.5 and f.ahead().dot((enemy.position - f.position).normalized()) > 0.2:
				if enemy.state == "guarda":
					enemy.guarding = false
					enemy.loose()                # de olhos fechados não se defende
				var got: String = game.strike(f, enemy, blow(24.0, "medio", tone, {"forte": true, "para": 0.08, "atordoa": 1.35}))
				if got == "acerta" and enemy.team == game.my_team:
					game.hud.dazzle(0.8)
		"iman":
			game.sound.at("iman", from, 1.1)
			game.props.run(game.props.put("iman", f, 1.0), 0.62, func(n: Node3D, x: float, _d: float) -> void:
				if not _holding(f) or f.power != "iman":
					n.queue_free()
					return
				var open := minf(x * 7.0, 1.0) * minf((1.0 - x) * 7.0, 1.0)
				n.transform = Transform3D(Props.facing(f.aim_way(), 0.10 * sin(x * 60.0) * (1.0 - x), maxf(1.15 * open, 0.01)), f.mouth() + f.aim_way() * 0.25))
			for k in 5:
				_after(k * 0.05, func() -> void: look.bolts.stroke([from, enemy.chest()], 0.05, tone, 0.2, 0.3))
			if f.far() < 14.5 and game.strike(f, enemy, blow(22.0, "agarra", tone, {"para": 0.05, "atordoa": 0.95})) == "acerta":
				fields.append({"kind": "puxa", "by": f, "target": enemy, "left": 0.32, "t": 0.0, "end": "cabecada"})
		"sucata":
			fields.append({"kind": "sucata", "by": f, "left": 2.1, "t": 0.0, "n": 0, "nodes": _scraps(f)})
			game.sound.at("iman", f.chest(), 0.9, 1.2)
			game.sound.at("corrente", f.chest(), 0.7, 0.8)
		_:
			game.sound.at("ability_" + icon, f.chest(), 0.7)

## Cinco peças de sucata, todas diferentes.
func _scraps(_f) -> Array:
	var first := randi() % 7
	return range(5).map(func(k: int) -> Node3D: return game.props.scrap(first + k, randf_range(0.85, 1.05)))

## O coração da BATIDA: aparece por cima dela, bate duas vezes e desfaz-se.
func _heart(f) -> void:
	game.props.run(game.props.put("coracao", f, 0.01), 0.80, func(n: Node3D, x: float, _d: float) -> void:
		if not is_instance_valid(f) or not f.visible or f.broken:
			n.queue_free()
			return
		var t := x * 0.80
		var beat := exp(-pow((t - 0.10) * 13.0, 2.0)) + 0.8 * exp(-pow((t - 0.34) * 13.0, 2.0))
		var size := (0.85 + 0.40 * beat) * minf(t * 14.0, 1.0) * minf((0.80 - t) * 7.0, 1.0)
		var at: Vector3 = f.chest() + Vector3(0, 1.45 + 0.35 * x, 0)
		n.transform = Transform3D(Props.facing((game.camera.global_position - at) * Vector3(1, 0.4, 1), 0.10 * sin(t * 9.0), maxf(size, 0.01)), at))

## O sol do HÉLIO: o aro de ouro abre-se, roda e desaparece na luz.
func _sun(at: Vector3, way: Vector3, size := 0.85, seconds := 0.55) -> void:
	game.props.run(game.props.put("sol", null, 0.01), seconds, func(n: Node3D, x: float, _d: float) -> void:
		var open := 1.0 - pow(1.0 - minf(x * 3.0, 1.0), 3.0)
		n.transform = Transform3D(Props.facing(way, x * 3.4, maxf(size * open * (1.0 + 0.5 * x) * minf((1.0 - x) * 6.0, 1.0), 0.01)), at))

## Um rebentamento no chão: fere quem estiver a menos de `radius`.
func _burst(f, at: Vector3, radius: float, h: Dictionary, big := false) -> void:
	if game.phase != "luta" and game.phase != "cena":
		return
	game.look.explosion(at, radius, h.tom, big)
	if big:
		game.props.crack(at, radius * 0.48, 2.2)
	game.sound.at("explode", at, 1.0 if big else 0.85, randf_range(0.85, 0.95) if big else randf_range(0.95, 1.15))
	game.sound.duck(4.0 if big else 2.0)
	var enemy = f.foe()
	if Vector2(enemy.position.x - at.x, enemy.position.z - at.z).length() < radius + 0.4 and enemy.position.y < radius + 0.6:
		game.strike(f, enemy, h, at - (enemy.position - at).normalized() * 0.4)

# ---- o tempo

func tick(dt: float) -> void:
	if game.phase != "luta":
		return
	for k in range(_wait.size() - 1, -1, -1):
		_wait[k][0] -= dt
		if _wait[k][0] <= 0.0:
			var call: Callable = _wait[k][1]
			_wait.remove_at(k)
			call.call()
	if game.phase != "luta":
		return
	_tick_shots(dt)
	_tick_fields(dt)
	_tick_beams(dt)
	_tick_turrets(dt)

## O RELÂMPAGO do FAÍSCA: passa pelo rival quatro vezes, cada vez por um lado, e pára de costas para ele. O corte grande só chega aí.
func _through(f, enemy, n: int, flat: Vector3, tone: Color) -> void:
	var look = game.look
	if n == 0:
		f.set_meta("cadeia", true)
	if not f.get_meta("cadeia", false):
		return
	if n == 4:
		f.play("nin_fim", 1.0, 0.03)
		f.clip_t = 0.30
		game.sound.at("trovao", enemy.chest(), 1.1, 1.05)
		game.sound.duck(5.0)
		game.grand.bolt(enemy.position * Vector3(1, 0, 1), game.Steel.ramp(f.skin, tone), 1.8)
		game.strike(f, enemy, blow(34.0, "longe", tone, {"forte": true, "lamina": true, "para": 0.14, "brilho": 1.3}))
		for a in [0.5, -0.6, 1.5]:
			game.ninja.slash(enemy.chest(), flat.rotated(Vector3.UP, a), tone, 2.6, 0.26)
		return
	var was: Vector3 = f.position
	var way := flat.rotated(Vector3.UP, [0.0, 0.75, -0.75, 0.0][n])
	var end: Vector3 = enemy.position * Vector3(1, 0, 1) + way * 2.4
	if n == 0:
		end = f.position * Vector3(1, 0, 1) + flat * clampf(f.far() + 2.4, 3.0, 13.5)
	end = game.map.near(end)
	# As passagens são horizontais, à altura em que o FAÍSCA vai na queda.
	end.y = was.y
	var line := Geometry3D.get_closest_point_to_segment(enemy.position, was, end)
	var delta: Vector3 = enemy.position - line
	var hits := Vector2(delta.x, delta.z).length() < 1.5 and absf(delta.y) < 2.4
	game.ninja.shade(f, 0.30, 1.0)
	f.play("nin_rasto" if n % 2 == 0 else "nin_volta", 1.6, 0.02)
	f.position = end
	f.yaw = atan2(-(end - was).x, -(end - was).z)
	f.vel.x = 0.0
	f.vel.z = 0.0
	f.safe = 0.14
	f.clear_trails()
	game.grand.rope(was + Vector3(0, 0.95, 0), end + Vector3(0, 0.95, 0), game.Steel.ramp(f.skin, tone))
	game.sound.at("some", end, 0.8, 1.0 + 0.12 * n)
	game.sound.at("raio", end, 1.0, 0.9 + 0.1 * n)
	if n == 0:
		look.mark(was.lerp(end, 0.5) * Vector3(1, 0, 1), 5.0, look.Light.Mark.WEB, tone, 0.6)
		game.sound.at("trovao", end, 0.6, 1.5)
	var got := "nada"
	if hits:
		got = game.strike(f, enemy, blow(13.0, "leve", tone, {"lamina": true, "para": 0.04, "atordoa": 0.62, "brilho": 0.9}), was)
	f.set_meta("cadeia", got == "acerta")

## `many` direções à roda.
static func _around(many: int, turn := 0.3) -> Array:
	return range(many).map(func(k: int) -> Vector3: return Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * k / many))

func _tick_shots(dt: float) -> void:
	for k in range(shots.size() - 1, -1, -1):
		if k >= shots.size():
			continue
		var s: Dictionary = shots[k]
		if s.kind == "gancho" and not _holding(s.by):
			_drop(s)
			s.node.queue_free()
			shots.remove_at(k)
			continue
		var enemy = s.by.foe()
		s.life -= dt
		if s.home > 0.0:
			var want: Vector3 = (enemy.chest() - s.at).normalized() * maxf((s.vel as Vector3).length(), 15.0)
			s.vel = (s.vel as Vector3).lerp(want, minf(s.home * dt, 1.0))
		var before: Vector3 = s.at
		s.at += s.vel * dt
		var node: Node3D = s.node
		node.position = s.at
		s.puff -= dt
		if s.puff <= 0.0:
			s.puff = 0.03
			game.fx.emit("glow", s.at, Vector3.ZERO, s.tone, s.size * 0.8, 0.08, 0.22)
			if s.size > 0.5:
				game.fx.emit("spark", s.at, -(s.vel as Vector3) * 0.15, (s.tone as Color).lightened(0.3), 0.10, 0.03, 0.3)
		if s.kind == "folha":
			node.basis = Basis.looking_at(s.vel) * Basis(Vector3.BACK, s.life * 24.0)
		elif s.kind == "vinha":
			var grip: Vector3 = game.flora.hand(s.by, "r") if _holding(s.by) else s.at - (s.vel as Vector3).normalized()
			game.flora.stretch_vine(node, grip, s.vel, s.rose)
		if s.has("roll"):
			s.turned += s.roll * dt
			node.basis = Props.facing(s.vel, s.turned, s.big) if s.ahead else Basis(Vector3(0.36, 0.80, 0.48), s.turned).scaled(Vector3.ONE * s.big)
		if s.kind == "gancho":
			game.props.stretch(s.cord, s.by.mouth(), s.at - (s.vel as Vector3).normalized() * 0.42, 0.10, 0.17, s.life)
		var done: bool = s.life <= 0.0 or s.at.y < 0.02 or Vector2(s.at.x, s.at.z).length() > game.map.radius + 1.2
		# A 30 FPS a bala pode atravessar o ombro entre duas imagens. Testar
		# todo o trajeto também conserva o lado certo da guarda à queima-roupa.
		var chest: Vector3 = enemy.chest()
		var contact := Geometry3D.get_closest_point_to_segment(chest, before, s.at)
		if contact.distance_to(chest) < s.size + 0.62:
			var got: String = game.strike(s.by, enemy, s.h, contact - (s.vel as Vector3).normalized())
			if got != "nada":
				s.at = contact
				node.position = contact
				done = true
				if s.kind == "gancho":
					game.sound.at("crava", s.at, 1.0, 0.8)
				if s.kind == "gancho" and got == "acerta":
					game.sound.at("corda", s.at, 1.0, 0.8)
					fields.append({"kind": "puxa", "by": s.by, "target": enemy, "left": 0.34, "t": 0.0, "end": "", "nodes": [node], "cord": s.cord})
					shots.remove_at(k)
					continue
			elif enemy.state == "investida":
				done = s.size < 0.7
		if done:
			if s.kind == "rebenta":
				game.look.explosion(Vector3(s.at.x, maxf(s.at.y - 0.6, 0.0), s.at.z), 2.0, s.tone, true)
				game.sound.at("explode", s.at, 1.0)
				game.sound.duck(4.0)
			if s.kind == "gancho":
				# Falhou: a corda traz o arpéu de volta.
				game.sound.at("corda", s.at, 0.9, 1.2)
				fields.append({"kind": "recolhe", "by": s.by, "left": 0.26, "t": 0.0, "at": s.at, "nodes": [node], "cord": s.cord})
				shots.remove_at(k)
				continue
			node.queue_free()
			shots.remove_at(k)

func _tick_fields(dt: float) -> void:
	for k in range(fields.size() - 1, -1, -1):
		if k >= fields.size():
			continue
		var z: Dictionary = fields[k]
		var f = z.by
		var escaped: bool = z.has("target") and (z.target != f.foe() or not z.target.trapped())
		if escaped or (z.kind in ["puxa", "recolhe", "broca", "sucata"] and not _holding(f)):
			_drop(z)
			fields.remove_at(k)
			continue
		var enemy = f.foe()
		z.t += dt
		z.left -= dt
		match String(z.kind):
			"gravidade":
				var d: Vector3 = z.at - enemy.position
				var inside: bool = Vector2(d.x, d.z).length() < z.radius
				if inside and enemy.safe <= 0.0 and enemy.state != "preso":
					# Puxa para o meio e não deixa sair; no fim esmaga.
					enemy.position += Vector3(d.x, 0, d.z) * minf(dt * 3.2, 1.0)
					enemy.vel *= Vector3(0.80, 1.0, 0.80)
					# O poço prende uma vez, mesmo que o rival defenda. As pedras são só visuais.
					if z.t > 0.25 and z.left > 0.0 and not z.held:
						z.held = game.strike(f, enemy, blow(18.0, "medio", Rules.tone("gravidade"), {"para": 0.03, "atordoa": 1.15})) != "nada"
				# As pedras andam à roda do poço, cada vez mais perto e mais depressa.
				for i in z.nodes.size():
					var deep := clampf(z.t / 1.35, 0.0, 1.0)
					var a: float = TAU * i / 7.0 + z.t * (3.0 + 9.0 * deep) + i
					var far: float = lerpf(2.7, 0.25, deep * deep) * (0.8 + 0.1 * (i % 3))
					var size: float = (0.20 + 0.07 * (i % 3)) * minf(z.t * 6.0, 1.0) * (1.0 - 0.6 * deep * deep)
					z.nodes[i].transform = Transform3D(Basis(Vector3(0.6, 0.64, 0.48), z.t * 5.0 + i).scaled(Vector3.ONE * maxf(size, 0.01)), z.at + Vector3(cos(a) * far, lerpf(0.25 + 0.28 * (i % 4), 1.1, deep), sin(a) * far))
				if z.left <= 0.0:
					game.look.collapse(z.at + Vector3(0, 1.1, 0), 2.6, Rules.tone("gravidade"))
					game.grand.black_star(z.at + Vector3(0, 1.1, 0), 2.6, Rules.tone("gravidade"))
					game.sound.at("colapso", z.at, 0.7, 1.15)
					if inside:
						game.strike(f, enemy, blow(62.0, "cai", Rules.tone("gravidade"), {"forte": true, "para": 0.12}), z.at)
			"raizes":
				# Os espinhos correm pelo chão até ao rival e atiram-no ao ar.
				while z.t > z.n * 0.055 and z.n < 11:
					z.n += 1
					var spot: Vector3 = z.at + z.way * z.n * 0.95
					if Vector2(spot.x, spot.z).length() > game.map.radius:
						break
					_thorn(spot, z.n, f.awake)
					if z.n % 2 == 1:
						game.sound.at(game.flora.rustle("raiz", f.awake), spot, 0.6, 0.95 + 0.03 * z.n)
					if not z.hit and Vector2(enemy.position.x - spot.x, enemy.position.z - spot.z).length() < 1.15 and enemy.position.y < 1.4:
						z.hit = game.strike(f, enemy, blow(84.0, "lanca", Rules.tone("raizes"), {"forte": true, "para": 0.11, "som": game.flora.rustle("madeira", f.awake)})) != "nada"
						if z.hit:
							game.flora.grow("mola", enemy.position * Vector3(1, 0, 1), randf() * TAU, 0.12, 0.55, 0.35, 1.05, f.awake)
							game.flora.dirt(enemy.position * Vector3(1, 0, 1), 1.6, f.awake)
							game.sound.at(game.flora.rustle("raiz", f.awake), enemy.position, 1.0, 0.8)
			"abalo":
				var front: float = z.t / 0.42 * 9.5
				# O chão rompe por onde a onda passa, cada vez mais alto.
				while z.n < 7 and front > 1.3 + z.n * 1.22:
					game.props.wedge(z.at + z.way * (1.3 + z.n * 1.22) + z.way.cross(Vector3.UP) * randf_range(-0.25, 0.25), z.way, 0.80 + 0.09 * z.n, 1.0 + 0.04 * z.n)
					z.n += 1
				var d: Vector3 = enemy.position - z.at
				var along: float = d.dot(z.way)
				var off: float = (d - z.way * along).length()
				if not z.hit and enemy.position.y < 0.8 and ((along > 0.0 and along < front and off < 1.4 + along * 0.22) or d.length() < 2.4):
					z.hit = game.strike(f, enemy, blow(82.0, "varre", Rules.tone("abalo"), {"forte": true, "para": 0.12}), z.at) != "nada"
			"broca":
				if f.state in ["abilidade", "apoio"]:
					z.nodes[0].transform = Transform3D(Props.facing(z.way, z.t * 46.0, 1.15 * minf(z.t * 12.0, 1.0) + 0.01), f.mouth() + z.way * 0.30)
					f.vel = z.way * 14.0 + Vector3.UP * f.vel.y
					# Preservar a fração do passo que sobrou, sem acumular golpes
					# durante a aproximação se a broca ainda não chegou ao rival.
					z.bite = maxf(z.bite, 0.0) - dt
					if z.bite <= 0.0 and _near(f, 2.3, 1.8):
						z.bite += 0.085
						z.n += 1
						f.vel = z.way * 5.0 + Vector3.UP * f.vel.y
						game.strike(f, enemy, blow(13.0, "leve", Rules.tone("broca"), {"para": 0.02, "atordoa": 0.34}))
						game.fx.sparks(enemy.chest(), Color("ffd28a"), 8, 9.0, 0.08, 0.3, -z.way, 60.0)
						game.sound.at("aco", enemy.chest(), 0.6, randf_range(1.1, 1.3))
					if fmod(z.t, 0.05) < dt:
						game.look.ring(f.chest() + z.way * 0.9, 0.2, 0.9, 0.09, Rules.tone("broca"), 0.2).basis = Basis.looking_at(z.way) * Basis(Vector3.RIGHT, PI * 0.5)
					if z.left <= 0.0 and _near(f, 2.8, 2.0):
						game.strike(f, enemy, blow(30.0, "longe", Rules.tone("broca"), {"forte": true, "para": 0.12}))
				else:
					z.left = 0.0
			"recolhe":
				var back := clampf(z.t / 0.26, 0.0, 1.0)
				var tip: Vector3 = (z.at as Vector3).lerp(f.mouth(), back * back)
				var line: Vector3 = (z.at as Vector3) - f.mouth()
				z.nodes[0].transform = Transform3D(Props.facing(line, 0.0, 1.2), tip)
				game.props.stretch(z.cord, f.mouth(), tip - line.normalized() * 0.42, 0.25 * (1.0 - back), 0.10, z.t)
			"puxa":
				if z.has("cord"):
					var line: Vector3 = enemy.chest() - f.mouth()
					z.nodes[0].transform = Transform3D(Props.facing(line, 0.0, 1.2), enemy.chest() - line.normalized() * 0.30)
					game.props.stretch(z.cord, f.mouth(), enemy.chest() - line.normalized() * 0.72, 0.0, 0.03, z.t)
				if enemy.state in ["atingido", "voa"]:
					var to: Vector3 = f.position + f.ahead() * 1.5 - enemy.position
					enemy.position += to * minf(dt * 13.0, 1.0)
					enemy.vel = Vector3.ZERO
				if z.left <= 0.0 and z.end == "cabecada" and _near(f, 2.6):
					f.play("cabecada", 1.2, 0.04)
					game.strike(f, enemy, blow(58.0, "cai", Rules.tone("iman"), {"forte": true, "para": 0.14, "de_longe": false}))
			"sucata":
				for i in z.nodes.size():
					var node: Node3D = z.nodes[i]
					if node == null or not is_instance_valid(node):
						continue
					var a: float = TAU * i / 5.0 + z.t * 5.0
					node.position = f.chest() + Vector3(cos(a) * 1.5, 0.35 * sin(z.t * 6.0 + i), sin(a) * 1.5)
					node.rotation += Vector3(3, 4, 2) * dt
				if z.t > 0.45 + z.n * 0.27 and z.n < 5:
					var node: Node3D = z.nodes[z.n]
					z.nodes[z.n] = null
					z.n += 1
					_launch(f, node, node.position, (enemy.chest() - node.position).normalized() * 25.0, 0.6, blow(24.0, "medio", Rules.tone("sucata"), {"para": 0.05}), 1.1, 2.5)
					game.sound.at("gira", node.position, 1.2, 0.85)
					game.sound.at("placa", node.position, 0.6, 0.9)
		if z.left <= 0.0:
			_drop(z)
			fields.remove_at(k)

## Uma raiz que rompe o ringue; cada quarta é das grandes. Em flor são florinhas, e as grandes lírios e ramos de roseira.
func _thorn(at: Vector3, n: int, wild := false) -> void:
	var big: bool = n % 4 == 3
	game.flora.grow("espeto" if big else "raizinha", at + Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25)), randf() * TAU, 0.10, 0.34, 0.30, randf_range(0.8, 1.0) if big else randf_range(1.0, 1.5), wild)
	game.flora.dirt(at, 0.7 if big else 0.35, wild)
	if n % 3 == 0:
		game.shake(0.10)

func _tick_beams(dt: float) -> void:
	for k in range(beams.size() - 1, -1, -1):
		var b: Dictionary = beams[k]
		var f = b.by
		b.left -= dt
		if b.left <= 0.0 or not f.state in ["abilidade", "apoio"]:
			game.grand.cut(b.ray, b.turn)
			beams.remove_at(k)
			continue
		var from: Vector3 = f.mouth()
		var way: Vector3 = f.aim_way()
		f.face(f.foe().position, dt, 5.0)
		var to := from + way * 18.0
		var enemy = f.foe()
		b.bite -= dt
		var near := Geometry3D.get_closest_point_to_segment(enemy.chest(), from, to)
		var hits: bool = near.distance_to(enemy.chest()) < 0.9
		if hits:
			to = near
		if b.ray.turn == b.turn:
			game.grand.aim(b.ray, from, to)
		game.fx.glow(from, b.tone, 0.9, 0.06)
		if b.bite <= 0.0:
			b.bite += 0.125  # conservar a cadência também a 30 FPS
			b.n += 1
			game.sound.at("laser_tique", from, 0.25)
			if hits:
				game.strike(f, enemy, blow(15.0 if b.left > 0.14 else 26.0, "leve" if b.left > 0.14 else "longe", b.tone, {"para": 0.02, "brilho": 0.8, "atordoa": 0.34, "forte": b.left <= 0.14}))
			f.vel -= f.ahead() * 0.5

func _tick_turrets(dt: float) -> void:
	for k in range(turrets.size() - 1, -1, -1):
		var t: Dictionary = turrets[k]
		var enemy = t.by.foe()
		t.left -= dt
		t.cool = maxf(t.cool, 0.0) - dt
		if t.left <= 0.0:
			game.look.explosion(t.at, 1.1, Color("ffb05a"))
			game.sound.at("explode", t.at, 0.5, 1.35)
			t.node.queue_free()
			turrets.remove_at(k)
			continue
		var muzzle: Vector3 = t.at + Vector3(0, 0.75, 0)
		var to: Vector3 = enemy.chest() - muzzle
		t.gun.rotation.y = lerp_angle(t.gun.rotation.y, atan2(to.x, to.z), minf(dt * 9.0, 1.0))
		t.rotor.rotate_object_local(Vector3.BACK, 24.0 * dt)
		if t.cool <= 0.0 and to.length() < 15.0:
			t.cool += 0.42
			var node: Node3D = game.look.Light.ball(self, muzzle, 0.11, Rules.tone("torre"))
			_launch(t.by, node, muzzle, to.normalized() * 24.0, 0.42, blow(11.0, "leve", Rules.tone("torre"), {"para": 0.015, "brilho": 0.6, "atordoa": 0.26}), 0.8, 0.0)
			game.fx.muzzle(muzzle, to.normalized(), Rules.tone("torre"), 0.04, 1, 0.4)
			game.sound.at("tiro_broca", muzzle, 0.8, 1.15)
