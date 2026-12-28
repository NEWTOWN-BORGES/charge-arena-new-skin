extends Node3D
## As artes do FAÍSCA na LUTA: as kunais (voam, espetam-se no rival e no chão, ressaltam numa guarda), a kunai do trovão, a que ele vai
## buscar num relâmpago, o papel que rebenta, as sombras que ficam onde ele estava quando desaparece, os clones e o boneco de treino
## da substituição. Quem decide o que um golpe tira é a partida (fight_match.gd, strike).

const Rules = preload("res://scripts/fight/fight_rules.gd")
const SPEED := 31.0                    # das kunais, em metros por segundo
const REACH := 0.36                    # segundos a direito; depois caem
const MOST := 22                       # kunais espetadas ao mesmo tempo
const STEEL := Color("dfe7ee")
const PAPER := Color("f7efd8")
const PUFF := Color(1.75, 1.72, 1.66)    # a bomba de fumo: mais do que branca, que o fumo do jogo (fx_smoke.gdshader) escurece por baixo

## A sombra: a forma dele num azul de relâmpago, mais viva nas bordas, que se rasga em tiras ao apagar-se.
const SHADE := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.5, 0.9, 1.0, 1.0);
uniform float left = 1.0;
varying vec3 spot;
void vertex() { spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float strip = fract(sin(floor(spot.y * 34.0) * 12.9898) * 43758.5453);
	if (strip > left * 1.6) { discard; }
	ALBEDO = mix(tint.rgb * 0.30, tint.rgb * 1.25, rim * rim + 0.18);
	ALPHA = clamp(left * (0.34 + 0.62 * rim), 0.0, 1.0);
}"

var game
var flying: Array = []                 # {node, at, vel, by, life, h, kind, turn}
var stuck: Array = []                  # {node, on (quem a leva espetada, ou null), left, tag}
var _shades: Array = []                # {root, mat, parts, t, life, from, to}
var _idle: Array = []                  # sombras já feitas, à espera de vez
var _wait: Array = []
var _seals := {}                       # quem está a fazer os selos -> as três kunais do chão e o tempo
static var _blade: ArrayMesh
static var _line: ArrayMesh
static var _card: ArrayMesh
static var _shade: Shader
static var _steel: StandardMaterial3D

func clear() -> void:
	for list in [flying, stuck]:
		for k in list:
			if is_instance_valid(k.node):
				k.node.queue_free()
	flying = []
	stuck = []
	_wait = []
	_seals = {}
	for s in _shades:
		s.root.visible = false
		_idle.append(s)
	_shades = []

func later(seconds: float, call: Callable) -> void:
	_wait.append([seconds, call])

func tick(dt: float) -> void:
	for k in range(_wait.size() - 1, -1, -1):
		if k >= _wait.size():
			continue
		_wait[k][0] -= dt
		if _wait[k][0] <= 0.0:
			var call: Callable = _wait[k][1]
			_wait.remove_at(k)
			call.call()
	_fly(dt)
	_hold(dt)
	_fade(dt)
	_seal(dt)

# ---- a kunai

## A folha em losango, o punho enrolado e a argola; a ponta para -Z.
static func shape() -> ArrayMesh:
	if _blade != null:
		return _blade
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, tone: Color) -> void:
		var n := (c - a).cross(b - a).normalized()
		for p in [a, b, c]:
			st.set_color(tone)
			st.set_normal(n)
			st.add_vertex(p)
	# a folha: quatro faces, a ponta comprida e os ombros junto ao punho
	var tip := Vector3(0, 0, -0.30)
	var back := Vector3(0, 0, 0.0)
	var ring := [Vector3(0.062, 0, -0.055), Vector3(0, 0.020, -0.055), Vector3(-0.062, 0, -0.055), Vector3(0, -0.020, -0.055)]
	for k in 4:
		var tone: Color = STEEL if k % 2 == 0 else Color("a9b7c4")
		tri.call(tip, ring[k], ring[(k + 1) % 4], tone)
		tri.call(back, ring[(k + 1) % 4], ring[k], tone.darkened(0.18))
	# o punho, com a fita
	var tube := func(z0: float, z1: float, r: float, tone: Color) -> void:
		for k in 6:
			var a := TAU * k / 6.0
			var b := TAU * (k + 1) / 6.0
			var p := Vector3(cos(a) * r, sin(a) * r, 0)
			var q := Vector3(cos(b) * r, sin(b) * r, 0)
			tri.call(p + Vector3(0, 0, z0), q + Vector3(0, 0, z1), q + Vector3(0, 0, z0), tone)
			tri.call(p + Vector3(0, 0, z0), p + Vector3(0, 0, z1), q + Vector3(0, 0, z1), tone)
	for k in 5:
		tube.call(-0.012 + 0.024 * k, 0.012 + 0.024 * k, 0.0145 if k % 2 == 0 else 0.0115, Color("2b3558") if k % 2 == 0 else Color("e9b44c"))
	# a argola
	for k in 10:
		var a := TAU * k / 10.0
		var b := TAU * (k + 1) / 10.0
		var c := Vector3(0, 0, 0.142)
		var u := Vector3(cos(a), 0, sin(a))
		var v := Vector3(cos(b), 0, sin(b))
		for s in [1.0, -1.0]:
			var up := Vector3(0, 0.009 * s, 0)
			tri.call(c + u * 0.020 + up, c + (u if s > 0 else v) * 0.036 + up * 0.4, c + (v if s > 0 else u) * 0.036 + up * 0.4, STEEL)
			tri.call(c + (u if s > 0 else v) * 0.020 + up, c + v * 0.036 + up * 0.4, c + (v if s > 0 else u) * 0.020 + up, STEEL.darkened(0.1))
	_blade = st.commit()
	_steel = StandardMaterial3D.new()
	_steel.vertex_color_use_as_albedo = true
	_steel.vertex_color_is_srgb = true
	_steel.metallic = 0.15
	_steel.roughness = 0.35
	_steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _blade

## Uma kunai nova. `size`: exagerada, para se ver num telemóvel.
static func make(size := 1.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape()
	node.material_override = _steel
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3.ONE * size
	return node

## A risca de luz que uma kunai deixa atrás dela.
static func _tail(tone: Color, long: float, wide: float) -> MeshInstance3D:
	if _line == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side in [Vector3.RIGHT, Vector3.UP]:
			for p in [[side, 0.0, 1.0], [-side, 0.0, 1.0], [Vector3.ZERO, 1.0, 0.0]]:
				st.set_color(Color(1, 1, 1, p[2]))
				st.add_vertex((p[0] as Vector3) + Vector3(0, 0, p[1]))
		_line = st.commit()
	var node := MeshInstance3D.new()
	node.mesh = _line
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = tone
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3(wide, wide, long)
	node.position = Vector3(0, 0, 0.10)
	return node

## O papel que rebenta, atado à argola.
static func _paper() -> MeshInstance3D:
	if _card == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var put := func(a: Vector2, b: Vector2, z: float, tone: Color) -> void:
			for p in [a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)]:
				st.set_color(tone)
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(p.x, z, p.y))
		put.call(Vector2(-0.035, 0.0), Vector2(0.035, 0.17), 0.0, PAPER)
		for s in [0.002, -0.002]:
			put.call(Vector2(-0.026, 0.015), Vector2(0.026, 0.026), s, Color("d8433a"))
			put.call(Vector2(-0.026, 0.142), Vector2(0.026, 0.153), s, Color("d8433a"))
			put.call(Vector2(-0.006, 0.040), Vector2(0.006, 0.128), s, Color("26262c"))
			put.call(Vector2(-0.018, 0.062), Vector2(0.018, 0.073), s, Color("26262c"))
			put.call(Vector2(-0.018, 0.094), Vector2(0.018, 0.105), s, Color("26262c"))
		_card = st.commit()
	shape()
	var node := MeshInstance3D.new()
	node.mesh = _card
	node.material_override = _steel
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = Vector3(0, 0, 0.17)
	return node

## A mão esquerda atira: uma, duas, três em leque, e à quarta uma com um papel que rebenta.
func throw(f, n: int) -> void:
	var way: Vector3 = f.aim_way()
	var from: Vector3 = f.motion._hand_l.global_position
	var fans: Array = [[0.0], [-0.055, 0.055], [-0.13, 0.0, 0.13], [0.0]][clampi(n - 1, 0, 3)]
	for a in fans:
		_send(f, from, way.rotated(Vector3.UP, a), "papel" if n >= 4 else "")
	game.sound.at("kunai", from, 0.75, 1.0 + 0.06 * n)

## Do mortal para trás caem três de uma vez.
func scatter(f) -> void:
	var from: Vector3 = f.chest()
	var way: Vector3 = f.aim_way()
	for a in [-0.10, 0.0, 0.10]:
		_send(f, from, way.rotated(Vector3.UP, a), "")
	game.sound.at("kunai", from, 0.9, 0.9)

## A kunai do trovão: maior, com um relâmpago atado; onde ela acertar, ele aparece.
func mark(f) -> void:
	_send(f, f.motion._hand_l.global_position, f.aim_way(), "trovao")
	game.sound.at("kunai", f.chest(), 1.0, 0.8)
	game.sound.at("trovao", f.chest(), 0.35, 1.8)

func _send(f, from: Vector3, way: Vector3, kind: String) -> void:
	var node := make({"trovao": 2.3, "papel": 2.0}.get(kind, 1.8))
	add_child(node)
	var tone: Color = f.shot
	node.add_child(_tail(Color(tone, 0.85), 0.85 if kind == "" else 1.3, 0.024 if kind == "" else 0.040))
	if kind == "papel":
		node.add_child(_paper())
	var h: Dictionary = {"dano": 9.0, "tipo": "leve", "tom": tone, "para": 0.015, "brilho": 0.55, "atordoa": 0.30, "som": "crava", "de_longe": true, "ganha": 0.4}
	if kind == "trovao":
		h.merge({"dano": 16.0, "brilho": 0.9, "atordoa": 0.60, "forte": true}, true)
	node.position = from
	node.basis = _along(way).scaled(node.scale)
	flying.append({"node": node, "at": from, "vel": way.normalized() * (SPEED if kind != "trovao" else 38.0), "by": f, "life": REACH if kind != "trovao" else 0.40, "h": h, "kind": kind, "turn": randf() * TAU, "size": node.scale.x, "done": false})

static func _along(way: Vector3) -> Basis:
	return Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.97 else Vector3.RIGHT)

func _fly(dt: float) -> void:
	for k in range(flying.size() - 1, -1, -1):
		if k >= flying.size():
			continue
		var s: Dictionary = flying[k]
		s.life -= dt
		if s.done:
			# ressaltou: roda no ar e cai
			s.vel.y -= 22.0 * dt
			s.turn += dt * 26.0
		elif s.life < 0.0:
			s.vel.y -= 30.0 * dt
		var was: Vector3 = s.at
		s.at += s.vel * dt
		var node: Node3D = s.node
		var dir: Vector3 = (s.vel as Vector3).normalized()
		node.transform = Transform3D((_along(dir) * (Basis(Vector3.RIGHT, s.turn) if s.done else Basis(Vector3.BACK, s.turn))).scaled(Vector3.ONE * s.size), s.at)
		var gone := false
		if not s.done:
			var enemy = s.by.foe()
			var near := Geometry3D.get_closest_point_to_segment(enemy.chest(), was, s.at)
			if near.distance_to(enemy.chest()) < 0.78 and s.life > -0.05:
				gone = _reach(s, enemy, near, dir)
		if not gone and s.at.y < 0.03:
			gone = true
			if s.done:
				node.queue_free()
			else:
				_plant(s, dir)
		if not gone and Vector2(s.at.x, s.at.z).length() > game.map.radius + 1.0 and not s.done:
			_bounce(s, -Vector3(s.at.x, 0, s.at.z).normalized())
			game.map.ring_hit(s.at, 0.2)
			if s.kind == "trovao":
				_arrive(s, false, null)
		if s.life < -2.5:
			gone = true
			node.queue_free()
		if gone:
			flying.remove_at(k)

## Chegou ao rival. Devolve se deixou de voar.
func _reach(s: Dictionary, enemy, near: Vector3, dir: Vector3) -> bool:
	var got: String = game.strike(s.by, enemy, s.h, near - dir)
	match got:
		"acerta":
			_stick(s, enemy, near, dir)
			if s.kind == "trovao":
				_arrive(s, true, enemy)
			return true
		"defende", "quebra", "perfeita":
			game.sound.at("aco", near, 0.6, 1.3)
			_bounce(s, -dir)
	return false

func _bounce(s: Dictionary, out: Vector3) -> void:
	s.done = true
	s.vel = out * 3.5 + Vector3(randf_range(-2.0, 2.0), randf_range(5.0, 7.5), randf_range(-2.0, 2.0))
	for n in s.node.get_children():
		n.queue_free()

## Fica espetada no rival e vai com ele.
func _stick(s: Dictionary, enemy, near: Vector3, dir: Vector3) -> void:
	var node: Node3D = s.node
	for n in node.get_children():
		if n is MeshInstance3D and n.mesh == _line:
			n.queue_free()
	remove_child(node)
	enemy.pivot.add_child(node)
	var at: Vector3 = enemy.chest() + Vector3(randf_range(-0.13, 0.13), randf_range(-0.28, 0.16), 0) - Vector3(dir.x, 0, dir.z).normalized() * 0.34
	node.global_transform = Transform3D(_along(dir).scaled(Vector3.ONE * s.size), at.lerp(near, 0.15))
	stuck.append({"node": node, "on": enemy, "left": 1.3 if s.kind != "papel" else 9.0, "tag": s.kind, "by": s.by, "fuse": 0.50})

## Fica espetada no chão.
func _plant(s: Dictionary, dir: Vector3) -> void:
	var node: Node3D = s.node
	for n in node.get_children():
		if n is MeshInstance3D and n.mesh == _line:
			n.queue_free()
	var way := Vector3(dir.x, 0, dir.z).normalized() if Vector2(dir.x, dir.z).length() > 0.05 else Vector3.FORWARD
	var spot := Vector3(s.at.x, 0.17 * s.size, s.at.z)
	node.transform = Transform3D(_along(way * 0.5 + Vector3.DOWN).scaled(Vector3.ONE * s.size), spot)
	game.sound.at("crava", spot, 0.35, 1.3)
	game.fx.sparks(Vector3(spot.x, 0.05, spot.z), STEEL, 3, 3.0, 0.05, 0.22)
	stuck.append({"node": node, "on": null, "left": 2.4 if s.kind != "papel" else 9.0, "tag": s.kind, "by": s.by, "fuse": 0.50})
	if s.kind == "trovao":
		_arrive(s, false, null)
	if stuck.size() > MOST:
		stuck[0].left = 0.0

func _hold(dt: float) -> void:
	for k in range(stuck.size() - 1, -1, -1):
		if k >= stuck.size():
			continue
		var s: Dictionary = stuck[k]
		if not is_instance_valid(s.node):
			stuck.remove_at(k)
			continue
		s.left -= dt
		if s.tag == "papel":
			s.fuse -= dt
			if fmod(s.fuse + 9.0, 0.10) < dt:
				game.fx.embers(s.node.global_position, Color("ffd27a"), 2, 1.6, 0.07, 0.3)
			if s.fuse <= 0.0:
				_burst(s)
				s.left = 0.0
		if s.left < 0.2 and s.left > 0.0:
			s.node.scale = s.node.scale * maxf(1.0 - dt * 6.0, 0.4)
		if s.left <= 0.0:
			s.node.queue_free()
			stuck.remove_at(k)

func _burst(s: Dictionary) -> void:
	var at: Vector3 = s.node.global_position
	var enemy = s.by.foe()
	game.look.explosion(Vector3(at.x, maxf(at.y - 0.4, 0.0), at.z), 1.5, Color("ffb45a"), true)
	game.sound.at("explode", at, 0.7, 1.35)
	if enemy.chest().distance_to(at) < 1.9:
		game.strike(s.by, enemy, {"dano": 26.0, "tipo": "medio", "tom": Color("ffb45a"), "para": 0.06, "forte": true, "brilho": 1.1, "atordoa": 0.6, "de_longe": true, "ganha": 0.5}, at - (enemy.chest() - at).normalized() * 0.5)

## A kunai do trovão chegou a algum lado: ele aparece lá. Se acertou, já vem a cortar para cima.
func _arrive(s: Dictionary, hit: bool, enemy) -> void:
	var f = s.by
	if f != game.leader(f.team) or not f.state in ["abilidade", "livre", "salto"] or game.phase != "luta":
		return
	var to: Vector3 = game.map.near(Vector3(s.at.x, 0, s.at.z))
	if hit:
		var way: Vector3 = enemy.position - f.position
		way.y = 0.0
		way = way.normalized() if way.length() > 0.05 else f.ahead()
		to = enemy.position - way * 1.15
	vanish(f, to, enemy.position if hit else f.foe().position, 1.0)
	game.look.lightning(to * Vector3(1, 0, 1), 1.3, f.shot)
	game.sound.at("trovao", to, 0.7, 1.5)
	if hit:
		f.jumps = 0
		f.start_attack("raio", 0)
	else:
		f.loose()

# ---- desaparecer

## Num instante está noutro sítio: fica a sombra onde estava, um fio de relâmpago até onde apareceu, e o corpo chega esticado.
func vanish(f, to: Vector3, look_at: Vector3, much := 1.0) -> void:
	var was: Vector3 = f.position
	shade(f, 0.30, 0.95)
	f.position = game.map.near(to) + Vector3(0, maxf(to.y, 0.0), 0)
	f.face(look_at)
	f.vel = Vector3.ZERO
	f._drag = (was - f.position).limit_length(1.3)
	if f.motion.smear != null:
		f.motion.smear.forget()
	var half := Vector3(0, 0.95, 0)
	game.look.bolts.stroke([was + half, f.position + half], 0.055 * much, f.shot, 0.20, 0.30)
	for k in 4:
		var y := 0.35 + 0.42 * k
		var side := Vector3(randf_range(-0.25, 0.25), y, randf_range(-0.25, 0.25))
		var way: Vector3 = (f.position - was).normalized() if f.position.distance_to(was) > 0.1 else f.ahead()
		game.look.bolts.stroke([f.position + side - way * randf_range(0.9, 1.7), f.position + side - way * 0.2], 0.014, Color("f2fbff"), 0.14)
	if was.y < 0.6:
		game.fx.smoke(was + Vector3(0, 0.12, 0), PUFF, 3, 0.55, 0.35, 0.3, 0.2)
	game.sound.at("some", f.chest(), 0.55 * much, randf_range(1.0, 1.2))

## A forma dele agora, parada (ou a ir de um sítio a outro, se `to` for dado: um clone que passa a cortar).
func shade(f, life: float, strong := 1.0, from := Vector3.INF, to := Vector3.INF, yaw := INF) -> void:
	if f.robot == null or f.broken or not f.visible:
		return
	var s: Dictionary
	if _idle.is_empty():
		if _shades.size() >= 9:
			return
		if _shade == null:
			_shade = Shader.new()
			_shade.code = SHADE
		var mat := ShaderMaterial.new()
		mat.shader = _shade
		var root := Node3D.new()
		add_child(root)
		s = {"root": root, "mat": mat, "parts": []}
	else:
		s = _idle.pop_back()
	s.mat.set_shader_parameter("tint", (f.shot as Color).lightened(0.12))
	s.root.transform = Transform3D(f.global_transform.basis, f.global_position)
	s.root.visible = true
	var list := pieces(f)
	while s.parts.size() < list.size():
		var node := MeshInstance3D.new()
		node.material_override = s.mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.root.add_child(node)
		s.parts.append(node)
	var back: Transform3D = f.global_transform.affine_inverse()
	for k in s.parts.size():
		var node: MeshInstance3D = s.parts[k]
		node.visible = k < list.size() and list[k].is_visible_in_tree()
		if node.visible:
			node.mesh = list[k].mesh
			node.transform = back * (list[k] as Node3D).global_transform
	s.t = 0.0
	s.life = life
	s.strong = strong
	s.from = from
	s.to = to
	if yaw != INF:
		s.root.basis = Basis(Vector3.UP, yaw)
	_shades.append(s)

## As peças grandes de um robô: chegam para se conhecer a forma, e são poucas.
func pieces(f) -> Array:
	if f.has_meta("pecas") and f.get_meta("pecas_de") == f.robot.get_instance_id():
		return f.get_meta("pecas")
	var list: Array = []
	for n in f.robot.find_children("*", "MeshInstance3D", true, false):
		if n.mesh == null or String(n.name).begins_with("Smear") or String(n.name).begins_with("Flash"):
			continue
		var box: Vector3 = n.mesh.get_aabb().size
		list.append([box.x * box.y + box.y * box.z + box.x * box.z, n])
	list.sort_custom(func(a, b): return a[0] > b[0])
	var out: Array = list.slice(0, 16).map(func(e): return e[1])
	f.set_meta("pecas", out)
	f.set_meta("pecas_de", f.robot.get_instance_id())
	return out

func _fade(dt: float) -> void:
	for k in range(_shades.size() - 1, -1, -1):
		var s: Dictionary = _shades[k]
		s.t += dt
		var x: float = s.t / s.life
		if x >= 1.0:
			s.root.visible = false
			_shades.remove_at(k)
			_idle.append(s)
			continue
		s.mat.set_shader_parameter("left", (1.0 - x) * s.strong)
		if s.to != Vector3.INF:
			s.root.position = (s.from as Vector3).lerp(s.to, 1.0 - pow(1.0 - x, 3.0))

## Dois clones aparecem dos lados do rival e passam por ele a cortar, com a pose que ele tem agora.
func clones(f, enemy, seconds := 0.22) -> void:
	var way: Vector3 = enemy.position - f.position
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else f.ahead()
	for s in [2.1, -2.1]:
		var out: Vector3 = way.rotated(Vector3.UP, s)
		var from: Vector3 = enemy.position - out * 2.7
		var to: Vector3 = enemy.position + out * 2.2
		shade(f, seconds + 0.12, 1.25, from, to, atan2(-out.x, -out.z))
		game.look.bolts.stroke([from + Vector3(0, 0.95, 0), to + Vector3(0, 1.05, 0)], 0.05, f.shot, 0.24, 0.12)
		slash(enemy.chest(), out, f.shot, 1.7, 0.18)

## A linha de um corte: fina, branca por dentro, que se abre e fecha.
func slash(at: Vector3, way: Vector3, tone: Color, long: float, life: float) -> void:
	var tilt := way.normalized() * long + Vector3(0, randf_range(-0.5, 0.5) * long * 0.6, 0)
	game.look.bolts.stroke([at - tilt, at + tilt], 0.075, tone, life)
	game.look.bolts.stroke([at - tilt * 0.9, at + tilt * 0.9], 0.028, Color("ffffff"), life * 0.8)

# ---- os selos: a carregar energia

func seals(f, on: bool) -> void:
	if on:
		var list: Array = []
		for k in 3:
			var node := make(1.7)
			add_child(node)
			var a: float = f.yaw + TAU * k / 3.0
			var spot: Vector3 = f.position + Vector3(sin(a), 0, cos(a)) * 1.25
			node.transform = Transform3D(_along(Vector3(-sin(a) * 0.35, -1.0, -cos(a) * 0.35)).scaled(Vector3.ONE * 1.7), spot + Vector3(0, 0.32, 0))
			list.append(node)
		_seals[f] = {"nodes": list, "t": 0.0, "next": 0.0}
		game.sound.at("crava", f.position, 0.6, 1.1)
	elif _seals.has(f):
		for node in _seals[f].nodes:
			stuck.append({"node": node, "on": null, "left": 0.35, "tag": "", "by": f, "fuse": 0.0})
		_seals.erase(f)

func _seal(dt: float) -> void:
	for f in _seals:
		var s: Dictionary = _seals[f]
		s.next -= dt
		if s.next <= 0.0:
			s.next = 0.07
			var a: Node3D = s.nodes[randi() % 3]
			var b: Node3D = s.nodes[randi() % 3]
			if a != b:
				game.look.bolts.stroke([a.position + Vector3(0, 0.05, 0), b.position + Vector3(0, 0.05, 0)], 0.022, f.shot, 0.10, 0.22)
			game.look.bolts.stroke([a.position, f.chest() + f.ahead() * 0.32], 0.018, f.shot, 0.10, 0.30)

# ---- a substituição

## Fica um boneco de treino de madeira com o lenço dele, que se desfaz em três com o golpe que era para ele.
func dummy(f) -> void:
	var at: Vector3 = f.position
	var wood := [Color("b98a55"), Color("a5763f"), Color("d3a870")]
	var parts := [["poste", 0.42, 0.34, Vector3(0, 0.24, 0)], ["poste", 0.42, 0.36, Vector3(0, 0.72, 0)], ["cabeca", 0.34, 0.20, Vector3(0, 1.34, 0)], ["braco", 0.16, 0.78, Vector3(0, 1.02, 0)]]
	for k in parts.size():
		var node := MeshInstance3D.new()
		if parts[k][0] == "cabeca":
			var m := SphereMesh.new()
			m.radius = 0.19
			m.height = 0.40
			m.radial_segments = 12
			m.rings = 6
			node.mesh = m
		else:
			var m := CylinderMesh.new()
			m.top_radius = 0.17 if parts[k][0] == "poste" else 0.055
			m.bottom_radius = m.top_radius
			m.height = 0.46 if parts[k][0] == "poste" else 0.80
			m.radial_segments = 10
			m.rings = 1
			node.mesh = m
		var mat := StandardMaterial3D.new()
		mat.albedo_color = wood[k % 3]
		mat.roughness = 0.85
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if parts[k][0] == "cabeca":
			# o lenço, na cor da equipa
			var band := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.20
			bm.bottom_radius = 0.20
			bm.height = 0.09
			bm.radial_segments = 12
			bm.rings = 1
			band.mesh = bm
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = game.tone_of(f.team)
			band.material_override = bmat
			band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(band)
		var from: Vector3 = at + (parts[k][3] as Vector3)
		var stand := Basis(Vector3.BACK, PI * 0.5) if parts[k][0] == "braco" else Basis()
		var out := Vector3(randf_range(-1.8, 1.8), 1.2 + 1.1 * k, randf_range(-1.8, 1.8))
		var spin := Vector3(randf_range(-5, 5), randf_range(-3, 3), randf_range(-5, 5))
		game.look.add_child(node)
		game.look.act(node, 1.25, func(n: Node3D, x: float, _d: float) -> void:
			var t := maxf(x * 1.25 - 0.13, 0.0)
			n.position = from + out * t + Vector3(0, -8.5 * t * t, 0)
			n.position.y = maxf(n.position.y, 0.14)
			n.basis = (Basis.from_euler(spin * minf(t, 0.55)) * stand).scaled(Vector3.ONE * minf((1.0 - x) * 5.0, 1.0)))
	game.fx.smoke(at + Vector3(0, 0.9, 0), PUFF, 16, 1.2, 0.6, 0.9, 0.35)
	game.look.ring(at + Vector3(0, 0.1, 0), 0.3, 1.8, 0.07, Color("fff6e0"), 0.3)
	game.sound.at("fumo", at, 0.9)
	later(0.12, func() -> void:
		game.fx.debris(at + Vector3(0, 0.9, 0), wood, 10, 5.0, 0.11, 0.7)
		slash(at + Vector3(0, 0.95, 0), Vector3(1, 0.3, 0.4), Color("fff6e0"), 0.9, 0.16))
