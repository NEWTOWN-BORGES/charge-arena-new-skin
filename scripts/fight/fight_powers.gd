extends Node3D
## O que fazem as abilidades da LUTA (Rules.POWERS): os disparos, as bolas que perseguem, as minas do chão, a torre, os campos e os
## feixes. Um lutador chama fire() nos instantes marcados; o que voa ou fica no ringue vive aqui. O dano passa sempre por
## fight_match.gd (strike) e o que se vê vem da biblioteca de efeitos (scripts/fps/tactic_fx.gd).

const Rules = preload("res://scripts/fight/fight_rules.gd")
const Robots = preload("res://scripts/presentation/robots.gd")

var game
var shots: Array = []          # {node, at, vel, by, life, size, h, home, tone, kind, puff}
var fields: Array = []         # {kind, at, by, left, t, ...}
var beams: Array = []          # {by, left, bite, tone, h}
var turrets: Array = []        # {node, gun, rotor, at, by, left, cool}
var _wait: Array = []

func clear() -> void:
	for list in [shots, turrets]:
		for item in list:
			if item.get("node") != null and is_instance_valid(item.node):
				item.node.queue_free()
	shots = []
	fields = []
	beams = []
	turrets = []
	_wait = []

func _after(seconds: float, call: Callable) -> void:
	_wait.append([seconds, call])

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
		# O disparo dele é uma folha, que corta e larga pétalas.
		node = game.flora.blade(0.62)
		_launch(f, node, from, way * 24.0, 0.44, blow(11.0, "leve", Rules.SEIVA, {"para": 0.02, "brilho": 0.6, "atordoa": 0.30, "som": "folha"}), 0.95, 1.6, "folha")
		game.fx.embers(from, Rules.SEIVA, 3, 2.0, 0.08, 0.3)
		return
	if f.blade():
		node = _crescent(1.5, f.shot)
		node.basis = Basis.looking_at(way, Vector3.UP) * Basis(Vector3.BACK, randf_range(-0.7, 0.7))
	else:
		node = game.look.Light.ball(self, from, 0.16, f.shot)
		game.fx.muzzle(from, way, f.shot, 0.05, 2, 0.5)
	_launch(f, node, from, way * 27.0, 0.42, blow(10.0, "leve", f.shot, {"para": 0.02, "brilho": 0.6, "atordoa": 0.30, "lamina": f.blade()}), 0.9, 0.0)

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

func _piece(f, part: String, scale_: float) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	game.look.piece(node, part, game.look.paint_of(f))
	node.scale = Vector3.ONE * scale_
	return node

## A sucata que fica no lugar de quem trocou: a forma do robô em peças, que caem.
func decoy(f) -> void:
	var tone: Color = game.tone_of(f.team)
	var body: Color = Color(String(Robots.colors(f.skin, tone).get("shell", tone).to_html(false))) if Robots.colors(f.skin, tone).has("shell") else tone
	for k in 12:
		var box := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(randf_range(0.10, 0.26), randf_range(0.10, 0.24), randf_range(0.10, 0.22))
		box.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = [body, tone, Color("55585f")][k % 3]
		mat.metallic = 0.3
		mat.roughness = 0.5
		box.material_override = mat
		box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		game.look.add_child(box)
		var from: Vector3 = f.position + Vector3(randf_range(-0.35, 0.35), 0.2 + k * 0.15, randf_range(-0.3, 0.3))
		var out := Vector3(randf_range(-1.7, 1.7), randf_range(0.5, 3.4), randf_range(-1.7, 1.7))
		var turn := Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7))
		game.look.act(box, 1.1, func(n: Node3D, x: float, _d: float) -> void:
			var t := x * 1.1
			n.position = from + out * t + Vector3(0, -8.5 * t * t, 0)
			n.position.y = maxf(n.position.y, 0.1)
			n.rotation = turn * minf(t, 0.6)
			n.scale = Vector3.ONE * minf((1.0 - x) * 4.0, 1.0))
	game.fx.smoke(f.chest(), Color("f4efe6"), 14, 1.1, 0.6, 0.8, 0.3)
	game.fx.sparks(f.chest(), tone, 12, 6.0, 0.08, 0.4)

# ---- o que cada abilidade faz no seu instante `n`

func fire(f, what: String, n: int) -> void:
	var enemy = f.foe()
	var look = game.look
	var tone: Color = Rules.tone(what)
	var way: Vector3 = f.aim_way()
	var flat: Vector3 = Vector3(way.x, 0, way.z).normalized() if Vector2(way.x, way.z).length() > 0.05 else f.ahead()
	var icon: String = Rules.POWERS[what].icone
	var from: Vector3 = f.mouth()
	match what:
		"explosao":
			var node: Node3D = look.Light.ball(self, from, 0.42, tone)
			_launch(f, node, from, way * 21.0, 0.8, blow(92.0, "longe", tone, {"forte": true, "para": 0.12, "brilho": 1.5}), 1.4, 1.6, "rebenta")
			game.fx.muzzle(from, way, tone, 0.08, 6, 1.2)
			look.ring(from, 0.3, 1.5, 0.08, tone, 0.3).basis = Basis.looking_at(way) * Basis(Vector3.RIGHT, PI * 0.5)
			game.sound.at("explode", from, 0.7, 1.25)
			game.shake(0.35)
		"laser":
			beams.append({"by": f, "left": 0.92, "bite": 0.0, "tone": tone, "n": 0})
			game.sound.at("ability_laser", from, 0.9)
		"morteiro":
			var spot: Vector3 = enemy.position + enemy.vel * Vector3(0.35, 0, 0.35) + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8)) * n
			spot = game.map.near(spot)
			var node := _piece(f, "fx_missile", 1.25)
			look.fly(node, from + Vector3(0, 0.4, 0), spot, 0.85, 5.0, tone)
			look.landing(spot, 2.0, 0.85, tone)
			game.fx.muzzle(from, Vector3.UP, tone, 0.08, 4, 0.8)
			game.sound.at("ability_mortar", from, 0.6)
			_after(0.85, func() -> void: _burst(f, spot, 2.3, blow(40.0, "varre", tone, {"forte": n == 2, "para": 0.07})))
		"metralhadora":
			var wide := Vector3(randf_range(-0.05, 0.05), randf_range(-0.03, 0.04), randf_range(-0.05, 0.05))
			var node: Node3D = look.Light.ball(self, from, 0.10, tone)
			_launch(f, node, from, (way + wide).normalized() * 34.0, 0.42, blow(9.5, "leve", tone, {"para": 0.012, "brilho": 0.55, "atordoa": 0.28}), 0.5, 0.0)
			game.fx.muzzle(from, way, tone, 0.04, 2, 0.6)
			game.sound.at("disparo", from, 0.45, 1.25)
			f.vel -= flat * 0.7
		"gravidade":
			var spot: Vector3 = enemy.position
			spot.y = 0.0
			fields.append({"kind": "gravidade", "at": spot, "by": f, "left": 1.35, "t": 0.0, "radius": 3.0, "held": false})
			look.gravity_well(spot, 3.0, 1.4, tone)
			look.mark(spot, 6.4, look.Light.Mark.VORTEX, tone, 1.4, 0.6)
			game.sound.at("ability_slow", spot, 0.9)
		"orbes":
			var side: Vector3 = flat.cross(Vector3.UP) * (n - 1) * 0.9
			var node: Node3D = look.Light.ball(self, f.chest(), 0.30, tone)
			_launch(f, node, f.chest() + side + Vector3(0, 1.0, 0), (side * 3.0 + Vector3(0, 3.0, 0) + flat * 5.0), 0.62, blow(33.0, "medio", tone, {"para": 0.05}), 2.6, 9.0)
			game.sound.at("ability_magnet", f.chest(), 0.5, 1.2 + 0.1 * n)
		"raizes":
			fields.append({"kind": "raizes", "at": f.position + flat * 1.4, "way": flat, "by": f, "left": 0.75, "t": 0.0, "n": 0, "hit": false})
			game.sound.at("flor", f.position, 0.7, 1.1)
		"cura":
			var side: Dictionary = game.sides[f.team]
			var boss = game.leader(f.team)
			side.life = minf(side.life + 32.0, Rules.LIFE)
			side.shown = maxf(side.shown, side.life)
			look.heal(f.position, boss.position, tone)
			if n == 0:
				game.flora.grow("canteiro", boss.position * Vector3(1, 0, 1), randf() * TAU, 0.35, 0.9, 0.5, 1.0, f.awake)
			game.flora.petals(boss.chest(), 7, Vector3.UP * 1.5, 1.6, f.awake)
			game.sound.at("ability_weld", boss.chest(), 0.7, 1.0 + 0.1 * n)
		"abalo":
			look.quake_line(f.position, flat, tone)
			look.mark(f.position, 5.6, look.Light.Mark.SHOCK, tone, 0.6)
			game.shake(0.7)
			game.sound.at("cai", f.position, 1.0, 0.8)
			game.sound.at("explode", f.position, 0.6, 0.8)
			fields.append({"kind": "abalo", "at": f.position, "way": flat, "by": f, "left": 0.45, "t": 0.0, "hit": false})
		"couraca":
			f.armor = 7.0
			look.aura(f.id, "couraca", tone, 7.0, 1.2)
			look.ring(f.position + Vector3(0, 0.8, 0), 2.2, 0.5, 0.07, tone, 0.4)
			game.sound.at("cristal", f.chest(), 0.9)
		"lunar":
			var node := _crescent(2.1, tone)
			node.basis = Basis.looking_at(flat) * Basis(Vector3.BACK, 0.35)
			_launch(f, node, f.chest() + flat * 0.8, flat * 19.0, 1.35, blow(82.0, "medio", tone, {"forte": true, "lamina": true, "para": 0.10, "brilho": 1.4, "atordoa": 0.85}), 1.0, 0.0, "atravessa")
			game.sound.at("onda", f.chest(), 0.8, 1.3)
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
				game.sound.at("ability_ghost", f.chest(), 0.9, 1.2)
			elif _near(f, 2.9):
				game.strike(f, enemy, blow(64.0, "medio", tone, {"forte": true, "lamina": true, "para": 0.10, "atordoa": 0.8, "de_longe": false}))
		"broca":
			fields.append({"kind": "broca", "at": f.position, "way": flat, "by": f, "left": 0.62, "t": 0.0, "bite": 0.0, "n": 0})
			f.vel = flat * 15.0
			game.sound.at("ability_pierce", f.chest(), 0.9)
		"torre":
			for k in range(turrets.size() - 1, -1, -1):
				if turrets[k].by.team == f.team:
					turrets[k].left = minf(turrets[k].left, 0.01)
			var spot: Vector3 = game.map.near(f.position + flat * 1.5)
			var set: Dictionary = look.sentry(spot, f.team, 0.8)
			set.merge({"at": spot, "by": f, "left": 7.5, "cool": 0.7})
			turrets.append(set)
			game.sound.at("sentinelas", spot, 0.7)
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
				game.sound.at("ability_drain", f.chest(), 0.7, 1.0 + 0.08 * n)
		"onda":
			look.tower(f.position, 0.4, 4.9, 2.2, tone, 0.5)
			look.mark(f.position, 9.6, look.Light.Mark.BLOSSOM, tone, 0.7)
			look.ring(f.chest(), 0.4, 4.9, 0.05, tone, 0.45)
			game.sound.at("desperta", f.chest(), 0.8, 1.2)
			game.shake(0.35)
			if _near(f, 5.2, 3.0):
				game.strike(f, enemy, blow(58.0, "longe", tone, {"forte": true, "para": 0.10}))
		"arpeu":
			var node := _piece(f, "fx_missile", 0.9)
			_launch(f, node, from, way * 30.0, 0.8, blow(30.0, "agarra", tone, {"para": 0.08, "atordoa": 1.0}), 0.62, 2.0, "gancho")
			game.sound.at("saque", from, 0.7, 1.3)
		"barril":
			var node: Node3D = _barrel()
			var spot: Vector3 = game.map.near(enemy.position + enemy.vel * Vector3(0.3, 0, 0.3))
			var seconds := clampf(f.far() / 17.0, 0.30, 0.95)
			look.fly(node, f.chest() + flat * 0.5, spot + Vector3(0, 0.3, 0), seconds, 2.2, tone, 9.0, false)
			look.landing(spot, 2.6, seconds, tone)
			_after(seconds, func() -> void: _burst(f, spot, 2.9, blow(88.0, "longe", tone, {"forte": true, "para": 0.12}), true))
			game.sound.at("gira_forte", f.chest(), 0.7)
		"solar":
			look.pillar(f.position + flat * 1.1, 0.75, 6.0, tone, 0.6)
			look.tower(f.position + flat * 1.1, 0.4, 2.2, 3.4, tone, 0.5)
			for k in 4:
				game.fx.fire(f.position + flat * 1.2 + Vector3(0, 0.4 + k * 0.7, 0), tone, 4, 0.8, 0.5, 0.4, 3.0)
			look.mark(f.position + flat * 1.1, 4.0, look.Light.Mark.BURN, Color("ff9a3a"), 1.8)
			game.sound.at("sun_beam", f.chest(), 0.9)
			f.vel = flat * 5.0 + Vector3(0, 6.5, 0)
			f.position.y = 0.05
			if _near(f, 3.6, 4.0):
				game.strike(f, enemy, blow(84.0, "lanca", tone, {"forte": true, "lamina": true, "para": 0.13, "brilho": 1.4}))
		"clarao":
			look.flare(f.chest() + flat * 1.2 + Vector3(0, 1.2, 0))
			game.sound.at("ability_blast", f.chest(), 0.9, 1.3)
			if f.far() < 7.5 and f.ahead().dot((enemy.position - f.position).normalized()) > 0.2:
				if enemy.state == "guarda":
					enemy.guarding = false
					enemy.loose()                # de olhos fechados não se defende
				game.strike(f, enemy, blow(24.0, "medio", tone, {"forte": true, "para": 0.08, "atordoa": 1.35}))
				if enemy.team == game.my_team:
					game.hud.dazzle(0.8)
		"iman":
			game.sound.at("ability_magnet", from, 0.9)
			for k in 5:
				_after(k * 0.05, func() -> void: look.bolts.stroke([from, enemy.chest()], 0.05, tone, 0.2, 0.3))
			if f.far() < 14.5 and game.strike(f, enemy, blow(22.0, "agarra", tone, {"para": 0.05, "atordoa": 0.95})) == "acerta":
				fields.append({"kind": "puxa", "by": f, "left": 0.32, "t": 0.0, "end": "cabecada"})
		"sucata":
			fields.append({"kind": "sucata", "by": f, "left": 2.1, "t": 0.0, "n": 0, "nodes": _scraps(f)})
			game.sound.at("ability_cluster", f.chest(), 0.7, 0.9)
		_:
			game.sound.at("ability_" + icon, f.chest(), 0.7)

func _barrel() -> Node3D:
	var root := Node3D.new()
	for part in [[0.27, 0.68, 0.0, Color("8a5a34")], [0.285, 0.06, 0.19, Color("ffcf5a")], [0.285, 0.06, -0.19, Color("ffcf5a")]]:
		var node := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = part[0]
		mesh.bottom_radius = part[0]
		mesh.height = part[1]
		mesh.radial_segments = 14
		node.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[3]
		node.material_override = mat
		node.position.y = part[2]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
	return root

func _scraps(f) -> Array:
	var out := []
	for k in 5:
		var node := _piece(f, "fx_wall_block", randf_range(0.34, 0.5))
		out.append(node)
	return out

## Um rebentamento no chão: fere quem estiver a menos de `radius`.
func _burst(f, at: Vector3, radius: float, h: Dictionary, big := false) -> void:
	if game.phase != "luta" and game.phase != "cena":
		return
	game.look.explosion(at, radius, h.tom, big)
	game.sound.at("explode", at, 0.8, randf_range(0.9, 1.15))
	var enemy = f.foe()
	if Vector2(enemy.position.x - at.x, enemy.position.z - at.z).length() < radius + 0.4 and enemy.position.y < radius + 0.6:
		game.strike(f, enemy, h, at - (enemy.position - at).normalized() * 0.4)

# ---- o tempo

func tick(dt: float) -> void:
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
		game.sound.at("trovao", enemy.chest(), 0.9, 1.1)
		look.lightning(enemy.position * Vector3(1, 0, 1), 1.6, tone)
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
	var line := Geometry3D.get_closest_point_to_segment(enemy.position * Vector3(1, 0, 1), was * Vector3(1, 0, 1), end)
	var hits: bool = line.distance_to(enemy.position * Vector3(1, 0, 1)) < 1.5 and enemy.position.y < 2.4
	game.ninja.shade(f, 0.30, 1.0)
	f.play("nin_rasto" if n % 2 == 0 else "nin_volta", 1.6, 0.02)
	f.position = end
	f.yaw = atan2(-(end - was).x, -(end - was).z)
	f.vel = Vector3.ZERO
	f.safe = 0.14
	f._drag = (was - end).limit_length(1.5)
	if f.motion.smear != null:
		f.motion.smear.forget()
	for k in 2:
		look.bolts.stroke([was + Vector3(0, 0.8 + 0.4 * k, 0), end + Vector3(0, 0.8 + 0.4 * k, 0)], 0.06, tone, 0.30, 0.35)
	game.sound.at("some", end, 0.7, 1.0 + 0.12 * n)
	if n == 0:
		look.mark(was.lerp(end, 0.5), 5.0, look.Light.Mark.WEB, tone, 0.6)
		game.sound.at("trovao", end, 0.5, 1.6)
	var got := "nada"
	if hits:
		got = game.strike(f, enemy, blow(13.0, "leve", tone, {"lamina": true, "para": 0.04, "atordoa": 0.62, "brilho": 0.9}), was)
	f.set_meta("cadeia", got == "acerta")

func _tick_shots(dt: float) -> void:
	for k in range(shots.size() - 1, -1, -1):
		if k >= shots.size():
			continue
		var s: Dictionary = shots[k]
		var enemy = s.by.foe()
		s.life -= dt
		if s.home > 0.0:
			var want: Vector3 = (enemy.chest() - s.at).normalized() * maxf((s.vel as Vector3).length(), 15.0)
			s.vel = (s.vel as Vector3).lerp(want, minf(s.home * dt, 1.0))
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
		if s.kind == "gancho":
			game.look.bolts.stroke([s.by.mouth(), s.at], 0.03, s.tone, 0.05)
			node.basis = Basis.looking_at(s.vel).scaled(Vector3.ONE * 0.9)
		var done: bool = s.life <= 0.0 or s.at.y < 0.02 or Vector2(s.at.x, s.at.z).length() > game.map.radius + 1.2
		if (s.at as Vector3).distance_to(enemy.chest()) < s.size + 0.62:
			var got: String = game.strike(s.by, enemy, s.h, s.at - (s.vel as Vector3).normalized())
			if got != "nada":
				done = true
				if s.kind == "gancho" and got == "acerta":
					fields.append({"kind": "puxa", "by": s.by, "left": 0.34, "t": 0.0, "end": ""})
			elif enemy.state == "investida":
				done = s.size < 0.7
		if done:
			if s.kind == "rebenta":
				game.look.explosion(Vector3(s.at.x, maxf(s.at.y - 0.6, 0.0), s.at.z), 2.0, s.tone, true)
				game.sound.at("explode", s.at, 0.8)
			node.queue_free()
			shots.remove_at(k)

func _tick_fields(dt: float) -> void:
	for k in range(fields.size() - 1, -1, -1):
		if k >= fields.size():
			continue
		var z: Dictionary = fields[k]
		var f = z.by
		var enemy = f.foe()
		z.t += dt
		z.left -= dt
		match String(z.kind):
			"gravidade":
				var d: Vector3 = z.at - enemy.position
				if Vector2(d.x, d.z).length() < z.radius and enemy.safe <= 0.0 and enemy.state != "preso":
					# Puxa para o meio e não deixa sair; no fim esmaga.
					enemy.position += Vector3(d.x, 0, d.z) * minf(dt * 3.2, 1.0)
					enemy.vel *= Vector3(0.80, 1.0, 0.80)
					if z.t > 0.25 and not z.held:
						z.held = game.strike(f, enemy, blow(18.0, "medio", Rules.tone("gravidade"), {"para": 0.03, "atordoa": 1.15})) == "acerta"
				if z.left <= 0.0:
					game.look.collapse(z.at + Vector3(0, 1.1, 0), 2.6, Rules.tone("gravidade"))
					game.sound.at("vortice_fim", z.at, 0.8, 1.2)
					if Vector2(d.x, d.z).length() < z.radius:
						game.strike(f, enemy, blow(62.0, "cai", Rules.tone("gravidade"), {"forte": true, "para": 0.12}), z.at)
			"raizes":
				# Os espinhos correm pelo chão até ao rival e atiram-no ao ar.
				while z.t > z.n * 0.055 and z.n < 11:
					z.n += 1
					var spot: Vector3 = z.at + z.way * z.n * 0.95
					if Vector2(spot.x, spot.z).length() > game.map.radius:
						break
					_thorn(spot, z.n)
					if not z.hit and Vector2(enemy.position.x - spot.x, enemy.position.z - spot.z).length() < 1.15 and enemy.position.y < 1.4:
						z.hit = game.strike(f, enemy, blow(84.0, "lanca", Rules.tone("raizes"), {"forte": true, "para": 0.11, "som": "madeira"})) != "nada"
						if z.hit:
							game.flora.grow("mola", enemy.position * Vector3(1, 0, 1), randf() * TAU, 0.12, 0.55, 0.35, 1.05, f.awake)
							game.flora.dirt(enemy.position * Vector3(1, 0, 1), 1.6)
							game.sound.at("raiz", enemy.position, 1.0, 0.8)
			"abalo":
				var front: float = z.t / 0.42 * 9.5
				var d: Vector3 = enemy.position - z.at
				var along: float = d.dot(z.way)
				var off: float = (d - z.way * along).length()
				if not z.hit and enemy.position.y < 0.8 and ((along > 0.0 and along < front and off < 1.4 + along * 0.22) or d.length() < 2.4):
					z.hit = game.strike(f, enemy, blow(82.0, "varre", Rules.tone("abalo"), {"forte": true, "para": 0.12}), z.at) != "nada"
			"broca":
				if f.state in ["abilidade", "apoio"]:
					f.vel = z.way * 14.0
					z.bite -= dt
					if z.bite <= 0.0 and _near(f, 2.3, 1.8):
						z.bite = 0.085
						z.n += 1
						f.vel = z.way * 5.0
						game.strike(f, enemy, blow(13.0, "leve", Rules.tone("broca"), {"para": 0.02, "atordoa": 0.34}))
						game.fx.sparks(enemy.chest(), Color("ffd28a"), 8, 9.0, 0.08, 0.3, -z.way, 60.0)
						game.sound.at("laser_tique", f.chest(), 0.5, 0.7)
					if fmod(z.t, 0.05) < dt:
						game.look.ring(f.chest() + z.way * 0.9, 0.2, 0.9, 0.09, Rules.tone("broca"), 0.2).basis = Basis.looking_at(z.way) * Basis(Vector3.RIGHT, PI * 0.5)
					if z.left <= 0.0 and _near(f, 2.8, 2.0):
						game.strike(f, enemy, blow(30.0, "longe", Rules.tone("broca"), {"forte": true, "para": 0.12}))
				else:
					z.left = 0.0
			"puxa":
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
					game.sound.at("gira", node.position, 0.7)
				if z.left <= 0.0:
					for node in z.nodes:
						if node != null and is_instance_valid(node):
							node.queue_free()
		if z.left <= 0.0:
			fields.remove_at(k)

## Uma raiz que rompe o ringue; cada quarta é das grandes.
func _thorn(at: Vector3, n: int) -> void:
	var big: bool = n % 4 == 3
	game.flora.grow("espeto" if big else "raizinha", at + Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25)), randf() * TAU, 0.10, 0.34, 0.30, randf_range(0.8, 1.0) if big else randf_range(1.0, 1.5))
	game.flora.dirt(at, 0.7 if big else 0.35)
	if n % 3 == 0:
		game.shake(0.10)

func _tick_beams(dt: float) -> void:
	for k in range(beams.size() - 1, -1, -1):
		var b: Dictionary = beams[k]
		var f = b.by
		b.left -= dt
		if b.left <= 0.0 or not f.state in ["abilidade", "apoio"]:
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
		game.look.bolts.stroke([from, to], 0.17, b.tone, 0.05)
		game.look.bolts.stroke([from, to], 0.07, Color("fff0ee"), 0.05)
		game.fx.glow(from, b.tone, 0.9, 0.06)
		if b.bite <= 0.0:
			b.bite = 0.125
			b.n += 1
			game.sound.at("laser_tique", from, 0.6)
			if hits:
				game.strike(f, enemy, blow(15.0 if b.left > 0.14 else 26.0, "leve" if b.left > 0.14 else "longe", b.tone, {"para": 0.02, "brilho": 0.8, "atordoa": 0.34, "forte": b.left <= 0.14}))
			f.vel -= f.ahead() * 0.5

func _tick_turrets(dt: float) -> void:
	for k in range(turrets.size() - 1, -1, -1):
		var t: Dictionary = turrets[k]
		var enemy = t.by.foe()
		t.left -= dt
		t.cool -= dt
		if t.left <= 0.0:
			game.look.explosion(t.at, 1.1, Color("ffb05a"))
			t.node.queue_free()
			turrets.remove_at(k)
			continue
		var muzzle: Vector3 = t.at + Vector3(0, 0.75, 0)
		var to: Vector3 = enemy.chest() - muzzle
		t.gun.rotation.y = lerp_angle(t.gun.rotation.y, atan2(to.x, to.z), minf(dt * 9.0, 1.0))
		t.rotor.rotate_object_local(Vector3.BACK, 24.0 * dt)
		if t.cool <= 0.0 and to.length() < 15.0:
			t.cool = 0.42
			var node: Node3D = game.look.Light.ball(self, muzzle, 0.11, Rules.tone("torre"))
			_launch(t.by, node, muzzle, to.normalized() * 24.0, 0.42, blow(11.0, "leve", Rules.tone("torre"), {"para": 0.015, "brilho": 0.6, "atordoa": 0.26}), 0.8, 0.0)
			game.fx.muzzle(muzzle, to.normalized(), Rules.tone("torre"), 0.04, 1, 0.4)
			game.sound.at("sentinela", muzzle, 0.5)
