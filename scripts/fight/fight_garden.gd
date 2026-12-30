extends Node3D
## O que só o BROTO EM FLOR faz: as plantas dos golpes dele (cast), o escudo-flor com que se defende (shield) e o jardim em que o campo
## se torna enquanto ele está em flor (open): um prado, flores do tamanho de árvores à volta e uma chuva de pétalas. Só há flores, folhas
## e ramos de roseira: nem troncos nem raízes. Os modelos são de tools/blender/luta_flora.py --jardim.

const Flora = preload("res://scripts/fight/fight_flora.gd")
const PETALS := preload("res://shaders/fight_petalas.gdshader")
const MEADOW := preload("res://shaders/fight_prado.gdshader")
const PINK := [Color("fffaf0"), Color("ffe08a"), Color("ff86be"), Color("c22f78")]
const GOLD := [Color("fffef0"), Color("fff0a0"), Color("ffc23a"), Color("ff7a4a")]
const SHUT := 0.16                     # segundos que o lótus leva a fechar-se

var game
var _dice := RandomNumberGenerator.new()
var _clouds := {}                      # quantas pétalas -> a nuvem delas (não muda: quem a mexe é o sombreador)
var _storms: Array = []
var _fliers: Array = []                # as folhas que vão e vêm
var _rings: Array = []                 # as folhas em roda
var _lotus := {}                       # quem o lançou -> o lótus fechado sobre o rival
var _shields := {}
var _place: Node3D                     # o jardim
var _place_of = null                   # o campo para que foi feito
var _meadow: Array = []
var _rain: ShaderMaterial
var _giants: Array = []                # as flores e as folhas grandes da borda
var _beds: Array = []
var _open := false
var _peek := 0.0                       # segundos em que o jardim aparece vazio, só para o telemóvel compilar os sombreadores

func _rich() -> bool:
	return game.quality_level > 1

# ---- as pétalas que a placa gráfica mexe

func _cloud(many: int) -> MultiMesh:
	if not _clouds.has(many):
		var list: Array = []
		for k in many:
			list.append([Transform3D.IDENTITY, Color(_dice.randf(), _dice.randf(), _dice.randf(), _dice.randf())])
		_clouds[many] = game.flora._many("petala", list)
	return _clouds[many]

## Uma ventania de pétalas, virada para `way`: 1 remoinho, 2 vento, 3 roda que se abre. `with` leva-a atrás de alguém.
func storm(mode: int, at: Vector3, way: Vector3, many: int, radius: float, tall: float, life: float, size := 0.17, with = null) -> void:
	var node := MultiMeshInstance3D.new()
	node.multimesh = _cloud(many if _rich() else int(many * 0.6))
	var mat := ShaderMaterial.new()
	mat.shader = PETALS
	mat.set_shader_parameter("modo", mode)
	mat.set_shader_parameter("caixa", Vector3(radius, tall, radius))
	mat.set_shader_parameter("raio", radius)
	mat.set_shader_parameter("dura", life)
	mat.set_shader_parameter("tamanho", size)
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-9, -1, -9), Vector3(18, 12, 18))
	node.position = at
	node.rotation.y = Flora.yaw_of(way)
	add_child(node)
	_storms.append({"node": node, "mat": mat, "t": 0.0, "life": life, "with": with, "off": at - with.position if with != null else Vector3.ZERO})

# ---- os golpes

## Chamado um instante antes de o golpe bater, como em fight_flora.gd. `spot` é onde o rival vai estar.
func cast(f, what: String, spot: Vector3, way: Vector3) -> void:
	way = Vector3(way.x, 0, way.z).normalized()
	var flora = game.flora
	var side := way.cross(Vector3.UP)
	var ground := Vector3(spot.x, 0, spot.z)
	var enemy = f.foe()
	match what:
		"corte_d":
			# Um ramo de roseira com espinhos, e a lua de pétalas que ele deixa.
			flora.whip(f, 1.0, 0.27)
			game.grand.moon(spot + Vector3(0, 1.05, 0) - way * 0.75, side, way, 1.25, PINK, {"vida": 0.30, "abertura": 4.2, "grosso": 0.34, "onda": 0.7})
			game.sound.at("chicote", f.chest(), 0.9, _dice.randf_range(1.05, 1.15))
		"corte_e":
			# Duas folhas enormes vão, cruzam-se nele e seguem.
			for s in 2:
				_fly(f, "l" if s == 0 else "r", spot + Vector3(0, 1.0, 0), 0.13 + 0.07 * s, -1.0 if s == 0 else 1.0)
			game.sound.at("gira", f.chest(), 1.0, 1.15)
		"rosas":
			# Um ramo de cada lado, um com espinhos e outro sem, a fecharem-se nele como duas mãos.
			for s in 2:
				var base: Vector3 = ground + side * (1.52 if s == 0 else -1.52) - way * 0.12
				flora.grow("ramo%d" % s, base, Flora.yaw_of(ground - base), 0.10, 0.20, 0.26, 1.0, true)
				flora.dirt(base, 0.7, true)
			storm(1, ground, way, 40, 1.0, 1.9, 0.45, 0.15, enemy)
			game.sound.at("folhas", spot, 1.0, 1.1)
		"remoinho":
			var low: Vector3 = ground if spot.y < 0.6 else spot
			storm(1, low, way, 100, 1.25, 3.2, 0.66, 0.17, enemy)
			_ring(low + Vector3(0, 0.9, 0), 10, 1.15, 0.60, 1.0, enemy)
			game.look.ring(low + Vector3(0, 0.08, 0), 0.4, 2.3, 0.08, PINK[2], 0.5)
			game.sound.at("folhas", spot, 1.0, 0.95)
		"girassol":
			_sunflower(f, way)
		"lotus":
			_close(f, enemy)
		"lotus_abre":
			_burst(f, spot)
		"rosa":
			flora.grow("rosa0", ground, _dice.randf() * TAU, 0.11, 0.30, 0.30, 0.80, true)
			storm(3, ground, way, 44, 1.9, 1.1, 0.60)
			game.look.mark(ground, 4.6, game.look.Light.Mark.BLOSSOM, PINK[2], 0.8)
			flora.petals(ground + Vector3(0, 0.6, 0), 12, Vector3.UP * 6.0, 2.0, true)
			game.sound.at("flor_abre", spot, 1.0, 1.0)
		"vento":
			storm(2, Vector3(spot.x, maxf(spot.y - 0.3, 0.0), spot.z), way, 130, 1.7, 2.6, 0.66, 0.18)
			flora.swarm([Flora.hand(f, "r"), Flora.hand(f, "l")], spot + Vector3(0, 1.0, 0), 12, 0.30, 0.50, true)
			game.look.gust(f.position + way * 0.4 + Vector3(0, 0.4, 0), way, Color("ffd6e8"))
			game.sound.at("folhas", f.chest(), 1.0, 0.85)
		"saia":
			storm(3, f.position, way, 80, 2.5, 1.5, 0.55, 0.18, f)
			_ring(f.position + Vector3(0, 0.75, 0), 12, 2.35, 0.46, 1.25, f)
			game.grand.moon(f.chest() - Vector3(0, 0.25, 0), side, way, 2.3, PINK, {"vida": 0.34, "abertura": 6.0, "grosso": 0.28, "onda": 1.0})
			game.sound.at("gira_forte", f.position, 0.9, 1.1)
		"onda_flor":
			for k in 5:
				var out := way.rotated(Vector3.UP, (k - 2) * 0.42)
				flora.grow(["ramo1", "lanca0", "ramo0", "lanca1", "ramo1"][k], f.position * Vector3(1, 0, 1) + out * 0.75, Flora.yaw_of(out), 0.09, 0.18, 0.28, 0.88 if k != 2 else 1.05, true)
			storm(3, f.position * Vector3(1, 0, 1) + way * 1.2, way, 40, 1.9, 1.0, 0.5)
			game.sound.at("flor_abre", f.position, 1.0, 1.15)
			game.shake(0.12)
		"sol_cai":
			_fall(enemy, way)

## Uma folha do tamanho dele, a rodar deitada: sai da mão, bate no rival ao fim de `when` e segue.
func _fly(f, from: String, to: Vector3, when: float, lean: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Flora.shape("folha")
	node.material_override = game.flora._skin(true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_fliers.append({"node": node, "a": Flora.hand(f, from), "b": to, "when": when, "lean": lean, "t": 0.0})
	_steer(_fliers[-1])

func _steer(o: Dictionary) -> void:
	var way: Vector3 = (o.b - o.a) * Vector3(1, 0, 1)
	var side := way.normalized().cross(Vector3.UP)
	var q: float = float(o.t) / float(o.when)
	var at: Vector3 = (o.a as Vector3).lerp(o.b, minf(q, 1.0)) + side * float(o.lean) * 1.5 * sin(minf(q, 1.0) * PI)
	if q > 1.0:
		at += way.normalized() * (q - 1.0) * 3.4 - side * float(o.lean) * (q - 1.0) * 1.6 + Vector3(0, 0.5 * (q - 1.0), 0)
	var small := smoothstep(0.0, 0.25, q) * (1.0 - smoothstep(1.5, 2.1, q))
	o.node.transform = Transform3D((Basis(Vector3.UP, float(o.t) * 34.0 * float(o.lean)) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, 0.35)).scaled(Vector3.ONE * maxf(1.55 * small, 0.02)), at)

## Folhas em roda, deitadas como as pás de uma hélice.
func _ring(at: Vector3, many: int, radius: float, life: float, size: float, with = null) -> void:
	var list: Array = []
	for k in many:
		game.flora._bit(list, Vector3.ZERO, Vector3.UP, 1.0, -0.2)
	var node := MultiMeshInstance3D.new()
	node.multimesh = game.flora._many("folha", list)
	node.material_override = game.flora._skin(true, true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 5, 8))
	node.position = at
	add_child(node)
	_rings.append({"node": node, "t": 0.0, "life": life, "radius": radius, "size": size, "with": with, "off": at - with.position if with != null else Vector3.ZERO})
	_turn(_rings[-1])

func _turn(r: Dictionary) -> void:
	var mm: MultiMesh = r.node.multimesh
	var k: float = float(r.t) / float(r.life)
	var small := smoothstep(0.0, 0.18, k) * (1.0 - smoothstep(0.62, 1.0, k))
	var far: float = float(r.radius) * (1.0 - exp(-float(r.t) * 11.0))
	for n in mm.instance_count:
		var a := TAU * n / mm.instance_count - float(r.t) * 13.0
		var out := Vector3(cos(a), 0, sin(a))
		var y := (out * 0.55 + Vector3(sin(a), 0.16, -cos(a))).normalized()
		var x := y.cross(Vector3.UP).normalized()
		mm.set_instance_transform(n, Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * maxf(float(r.size) * small, 0.01)), out * far + Vector3(0, 0.30 * sin(a * 3.0 + float(r.t) * 9.0), 0)))

## O girassol: nasce atrás dele, olha para o rival, bebe a luz e dispara-a.
func _sunflower(f, way: Vector3) -> void:
	var base: Vector3 = f.position * Vector3(1, 0, 1) - way * 0.60
	game.flora.grow("girassol0", base, Flora.yaw_of(way), 0.15, 0.50, 0.30, 1.0, true)
	game.flora.dirt(base, 1.2, true)
	var face := base + Vector3(0, 2.38, 0) + way * 0.55
	game.sound.at("flor_abre", base, 1.0, 0.85)
	game.sound.at("inspira", base, 0.8, 1.3)
	game.flora.later(0.10, func() -> void:
		game.fx.embers(face, GOLD[1], 18, 5.0, 0.12, 0.35, way, 170.0, 0.0)
		game.fx.glow(face, GOLD[2], 2.4, 0.22, 1.4))
	game.flora.later(0.24, func() -> void:
		var enemy = f.foe()
		var to: Vector3 = enemy.chest() if game.phase == "luta" else face + way * 9.0
		game.grand.ray(face, to + (to - face).normalized() * 1.4, GOLD, 0.62, 0.46, 1.0)
		game.fx.glow(face, GOLD[0], 3.2, 0.18, 1.6)
		game.look.ring(enemy.position * Vector3(1, 0, 1) + Vector3(0, 0.08, 0), 0.4, 3.0, 0.08, GOLD[2], 0.4)
		game.sound.at("feixe", face, 1.0, 1.1)
		game.shake(0.25))

## O lótus: abre-se no chão à volta do rival, fecha-se sobre ele e aperta até rebentar.
func _close(f, enemy) -> void:
	_free_lotus(f.id)
	var list: Array = []
	for k in 14:
		list.append([Transform3D.IDENTITY, Color(-0.2, _dice.randf(), _dice.randf_range(0.1, 0.9), 1.0)])
	var node := MultiMeshInstance3D.new()
	node.multimesh = game.flora._many("botao_petala", list)
	node.material_override = game.flora._skin(true, true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))
	add_child(node)
	_lotus[f.id] = {"node": node, "v": enemy, "t": 0.0, "out": -1.0, "beat": 0, "turn": _dice.randf() * TAU}
	_fold(_lotus[f.id])
	storm(3, enemy.position, Vector3.FORWARD, 30, 1.8, 0.7, 0.5)
	game.look.mark(enemy.position * Vector3(1, 0, 1), 4.4, game.look.Light.Mark.BLOSSOM, PINK[2], 1.0)
	game.sound.at("botao", enemy.position, 1.0, 0.9)

## O botão em que ele próprio se fecha para florir (fight_cinema.gd): como o lótus, mas devagar, e só se abre quando o mandarem (_burst).
func cocoon(f) -> void:
	_close(f, f)
	_lotus[f.id].merge({"pace": 0.26, "stay": 9.0, "beat": 3, "size": 1.32}, true)

func _fold(o: Dictionary) -> void:
	var v = o.v
	var t: float = float(o.t) * float(o.get("pace", 1.0))
	var stay: float = float(o.get("stay", 1.0))
	var shut := smoothstep(0.02, SHUT, t)
	var out: float = 0.0 if o.out < 0.0 else 1.0 - exp(-float(o.out) * 14.0)
	var gone := smoothstep(0.30, 0.62, float(o.out)) if o.out >= 0.0 else smoothstep(stay, stay + 0.25, float(o.t))
	var pump := 0.0
	for beat in 3:
		pump += exp(-pow((t - SHUT - 0.03 - 0.13 * beat) * 26.0, 2.0))
	if o.out < 0.0:
		o.node.position = Vector3(v.position.x, maxf(v.position.y - 0.25, 0.0), v.position.z)
	var size: float = 1.10 * float(o.get("size", 1.0)) * v.big * lerpf(0.6, 1.0, shut) * (1.0 + 0.10 * out)
	for k in 14:
		var inner: bool = k < 7
		var a := TAU * k / 7.0 + (0.0 if inner else PI / 7.0) + float(o.turn) + float(o.t) * 0.7
		var lean := lerpf(1.50, 0.04 if inner else 0.12, shut)
		lean = lerpf(lean, 1.28 if inner else 1.62, out)
		var fat := (0.90 if inner else 1.0) * (1.0 - 0.10 * pump)
		var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, lean)
		(o.node.multimesh as MultiMesh).set_instance_transform(k, Transform3D(b.scaled(Vector3.ONE * maxf(size * fat * (1.0 - gone), 0.01)), Vector3.ZERO))

func _burst(f, spot: Vector3) -> void:
	var at := Vector3(spot.x, maxf(spot.y, 0.0), spot.z)
	if _lotus.has(f.id):
		_lotus[f.id].out = 0.0
	storm(3, at, Vector3.FORWARD, 110, 3.2, 2.4, 0.85, 0.19)
	for k in 2:
		game.flora.petals(at + Vector3(0, 0.9 + 0.5 * k, 0), 16, Vector3.UP * 2.0, 6.5, true, 0.19)
	game.look.tower(at, 0.5, 2.6, 5.0, PINK[1], 0.45)
	game.look.ring(at + Vector3(0, 0.1, 0), 0.5, 4.6, 0.10, PINK[2], 0.55)
	game.fx.glow(at + Vector3(0, 1.0, 0), PINK[1], 3.6, 0.25, 1.6)
	game.sound.at("flor_abre", at, 1.0, 0.75)
	game.sound.at("arvore", at, 0.7, 1.3)
	game.shake(0.35)

func _free_lotus(id: int) -> void:
	if _lotus.has(id):
		_lotus[id].node.queue_free()
		_lotus.erase(id)

## O girassol que cai do céu de cara para baixo e leva o rival ao chão.
func _fall(enemy, way: Vector3) -> void:
	var size := 1.30
	var down := Basis(Vector3.UP, Flora.yaw_of(way)) * Basis(Vector3.RIGHT, deg_to_rad(112.8))
	var head := down * (Vector3(0.02, 3.0, 0.24) * size)
	var step_ := func(n: Node3D, t: float, _d: float) -> void:
		var fall := pow(clampf(t / 0.18, 0.0, 1.0), 2.0)
		var over: Vector3 = enemy.position
		n.basis = down.scaled(Vector3.ONE * size)
		n.position = Vector3(over.x, lerpf(over.y + 5.0, maxf(over.y + 1.0, 0.45), fall), over.z) - head
	var flower: Dictionary = game.flora.grow("gigante1", enemy.position, 0.0, 0.03, 0.42, 0.30, size, true, step_)
	step_.call(flower.node, 0.0, 0.0)
	game.sound.at("gira_forte", enemy.position, 0.9, 0.8)
	game.flora.later(0.18, func() -> void:
		var at: Vector3 = enemy.position * Vector3(1, 0, 1)
		storm(3, at, way, 70, 2.8, 1.5, 0.7, 0.18)
		game.look.ring(at + Vector3(0, 0.1, 0), 0.5, 3.8, 0.10, GOLD[2], 0.45)
		game.sound.at("flor_abre", at, 1.0, 0.8)
		game.shake(0.3))

# ---- a defesa: uma flor aberta à frente dele, em três rodas que giram ao contrário umas das outras, com uma borda de espinhos

func shield(f, on: bool) -> void:
	if on and not _shields.has(f.id):
		var node := Node3D.new()
		add_child(node)
		var mat: ShaderMaterial = game.flora._skin(true)
		var parts: Array = []
		for what in ["escudo_c", "escudo_a", "escudo_b"]:
			var one := MeshInstance3D.new()
			one.mesh = Flora.shape(what)
			one.material_override = mat
			one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(one)
			parts.append(one)
		_shields[f.id] = {"node": node, "f": f, "parts": parts, "mat": mat, "k": 0.0, "on": true, "knock": 0.0, "turn": _dice.randf() * TAU}
		_hold(_shields[f.id], 0.0)
		game.sound.at("flor_abre", f.chest(), 0.8, 1.3)
	if _shields.has(f.id):
		_shields[f.id].on = on

func shield_hit(f, at: Vector3, way: Vector3) -> void:
	if _shields.has(f.id):
		_shields[f.id].knock = 1.0
	game.flora.petals(at, 8, way * -2.5, 2.4, true)
	game.look.ring(at, 0.2, 1.3, 0.05, PINK[2], 0.28)
	game.sound.at("folha", at, 0.8, 1.1)

## Farta-se: a flor abre-se de repente e varre quem lhe estava a bater.
func shield_burst(f) -> void:
	var way: Vector3 = f.ahead()
	if _shields.has(f.id):
		_shields[f.id].knock = 2.2
	storm(3, f.position + way * 0.6, way, 80, 2.7, 1.7, 0.6, 0.19)
	game.grand.moon(f.chest() + way * 0.3, way.cross(Vector3.UP), way, 2.0, PINK, {"vida": 0.36, "abertura": 5.4, "grosso": 0.34, "onda": 1.0})
	game.look.ring(f.position + Vector3(0, 0.1, 0), 0.5, 3.6, 0.09, PINK[1], 0.45)
	game.sound.at("flor_abre", f.chest(), 1.0, 0.95)

func _hold(o: Dictionary, dt: float) -> void:
	var f = o.f
	o.k = move_toward(float(o.k), 1.0 if o.on else 0.0, dt * (8.0 if o.on else 6.5))
	o.knock = float(o.knock) * exp(-dt * 7.0)
	o.turn = float(o.turn) + dt * (1.0 + 7.0 * float(o.knock))
	var k: float = o.k
	var way: Vector3 = f.ahead()
	var size: float = 0.88 * k * (1.0 + 0.9 * (1.0 - k) * k) * (1.0 + 0.09 * float(o.knock))
	o.node.transform = Transform3D((Basis(Vector3.UP, Flora.yaw_of(way)) * Basis(Vector3.RIGHT, -0.10)).scaled(Vector3.ONE * maxf(size, 0.02)), f.position + Vector3(0, 0.90, 0) + way * (0.80 - 0.10 * float(o.knock)))
	for n in 3:
		o.parts[n].rotation.z = float(o.turn) * [0.45, -0.85, 1.6][n]
	(o.mat as ShaderMaterial).set_shader_parameter("cresce", k)
	(o.mat as ShaderMaterial).set_shader_parameter("calor", minf(float(o.knock), 1.2))

# ---- o jardim

## Faz já o jardim deste campo, escondido: quando ele florir é só deixá-lo crescer.
func warm() -> void:
	for what in ["escudo_a", "petala", "flor", "gigante0"]:
		Flora.shape(what)
	_build()
	# O jardim de uma desforra reutiliza as mesmas malhas e materiais.
	for mat in _meadow:
		mat.set_shader_parameter("onda", 0.0)
	_rain.set_shader_parameter("quanto", 0.0)
	for g in _giants:
		g.k = 0.0
		g.is = 0.0
		(g.mm as MultiMesh).set_instance_custom_data(int(g.n), g.tone)
	_peek = 0.25
	_place.visible = true
	storm(3, Vector3(0, 0.4, -1.0), Vector3.FORWARD, 30, 0.02, 0.02, 0.4, 0.01)

func _build() -> void:
	if _place != null and _place_of == game.map:
		return
	if _place != null:
		_place.queue_free()
	_place = Node3D.new()
	_place.name = "Jardim"
	_place.visible = false
	add_child(_place)
	_place_of = game.map
	_meadow = []
	_giants = []
	_beds = []
	var wide: float = game.map.wall
	var area := wide * wide
	var dice_ := RandomNumberGenerator.new()
	dice_.seed = 77
	for one in [["relva", 1.0, 0.15, 0.27, 4], ["margarida", 0.46, 0.20, 0.34, 3]]:
		var many := int(clampf(area * 7.0, 700.0, 1500.0) * float(one[1]) * (1.0 if _rich() else 0.5))
		var list: Array = []
		while list.size() < many:
			# Em tufos, como num prado: um sítio e uns quantos à volta dele.
			var a := dice_.randf() * TAU
			var mid := Vector3(cos(a), 0, sin(a)) * sqrt(dice_.randf()) * (wide - 0.3)
			for k in int(one[4]):
				var at := mid + Vector3(dice_.randfn(0.0, 0.42), 0, dice_.randfn(0.0, 0.42))
				if at.length() < wide - 0.1:
					var size := dice_.randf_range(one[2], one[3])
					list.append([Transform3D((Basis(Vector3.UP, dice_.randf() * TAU) * Basis(Vector3.RIGHT, dice_.randf_range(-0.16, 0.16))).scaled(Vector3(size * 1.2, size, size * 1.2)), at),
						Color(dice_.randf(), dice_.randf(), dice_.randf(), 1.0)])
		var mat := ShaderMaterial.new()
		mat.shader = MEADOW
		_meadow.append(mat)
		_lay(game.flora._many(one[0], list), mat)
	# À volta, por trás da barreira: maciços de folhas e flores do tamanho de árvores. Uma malha por feitio, cada pé com a sua altura.
	var beds := {}
	var count := int(maxf(wide * 1.35, 14.0) * (1.0 if _rich() else 0.65))
	var large := clampf(wide / 11.0, 1.0, 1.55)
	for k in count:
		var kind: String = ["folhagem0", "gigante0", "folhagem1", "gigante1", "folhagem0", "gigante2"][k % 6]
		var a := TAU * (k + dice_.randf_range(-0.22, 0.22)) / count
		var out := Vector3(cos(a), 0, sin(a))
		var at := out * (wide + dice_.randf_range(0.45, 0.95) * large)
		var size := large * dice_.randf_range(0.88, 1.15) * (1.22 if kind.begins_with("gigante") else 1.0)
		if not beds.has(kind):
			beds[kind] = []
		beds[kind].append([Transform3D(Basis(Vector3.UP, Flora.yaw_of(-out) + dice_.randf_range(-0.5, 0.5)).scaled(Vector3.ONE * size), at), Color(1.3, dice_.randf(), dice_.randf(), 1.0)])
		_giants.append({"kind": kind, "at": at, "size": size, "k": 0.0, "is": -1.0, "n": beds[kind].size() - 1, "tone": beds[kind][-1][1]})
	for kind in beds:
		var node := _lay(game.flora._many(kind, beds[kind]), game.flora._skin(true, true, kind))
		for g in _giants:
			if g.kind == kind:
				g.mm = node.multimesh
	_rain = ShaderMaterial.new()
	_rain.shader = PETALS
	_rain.set_shader_parameter("modo", 0)
	_rain.set_shader_parameter("quanto", 0.0)
	var half := minf(wide, 13.0)
	_rain.set_shader_parameter("caixa", Vector3(half, 7.0, half))
	_rain.set_shader_parameter("tamanho", 0.15)
	_lay(_cloud(150 if _rich() else 60), _rain)

func _lay(what: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = what
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-26, -1, -26), Vector3(52, 14, 52))
	_place.add_child(node)
	return node

## O jardim nasce: `at` é onde ele se transformou.
func open(at: Vector3) -> void:
	_build()
	_open = true
	_place.visible = true
	for mat in _meadow:
		mat.set_shader_parameter("centro", Vector2(at.x, at.z))
		mat.set_shader_parameter("onda", 0.0)
	for g in _giants:
		g.k = 0.0

## `now`: já não se vê nada dele (o mundo do outro passou-lhe por cima, ou a ronda acabou).
func shut(now := false) -> void:
	_open = false
	if now and _place != null:
		_peek = 0.0
		_place.visible = false

## Chamado por fight_forms.gd em cada imagem: a camada do jardim (até onde a onda chegou e, se houver outro mundo, por onde passa a
## fronteira), quanto dele já se vê e quão escura está a cena.
func bloom(lay: Dictionary, much: float, night: float, dt: float) -> void:
	if _place == null or not _place.visible:
		return
	_peek -= dt
	if not _open and (lay.is_empty() or much <= 0.0):
		_place.visible = _peek > 0.0 and _place_of == game.map
		return
	var feet: Array = game.forms.fighters()
	for mat in _meadow:
		mat.set_shader_parameter("onda", float(lay.get("reach", 0.0)) * much)
		mat.set_shader_parameter("corte", lay.get("cut", Vector4.ZERO))
		mat.set_shader_parameter("outra", lay.get("foe", Vector3.ZERO))
		mat.set_shader_parameter("noite", night)
		mat.set_shader_parameter("pe_a", feet[0] if feet.size() > 0 else Vector3.ONE * 99.0)
		mat.set_shader_parameter("pe_b", feet[1] if feet.size() > 1 else Vector3.ONE * 99.0)
	_rain.set_shader_parameter("quanto", much if _open else much * 0.6)
	_rain.set_shader_parameter("corte", lay.get("cut", Vector4.ZERO))
	# As da borda crescem quando a onda lhes toca, e encolhem-se se ficarem entre a câmara e a luta.
	var eye: Vector3 = game.camera.global_position * Vector3(1, 0, 1)
	for g in _giants:
		var clear: bool = game.forms.unobstructed(eye, g.at, feet, 1.5 * float(g.size) + 0.4, 2.4 * float(g.size))
		var want: float = 1.0 if _open and clear and game.forms.holds(lay, g.at) else 0.0
		g.k = move_toward(float(g.k), want, dt * (1.5 if want > 0.5 else (3.6 if clear else 12.0)))
		if absf(float(g.k) - float(g.is)) > 0.002:
			g.is = g.k
			var tone: Color = g.tone
			(g.mm as MultiMesh).set_instance_custom_data(int(g.n), Color(1.3 * (1.0 - float(g.k)), tone.g, tone.b, 1.0))

# ---- o tempo

func clear() -> void:
	for list in [_storms, _fliers, _rings]:
		for one in list:
			one.node.queue_free()
		list.clear()
	for id in _lotus.keys():
		_free_lotus(id)
	for id in _shields:
		_shields[id].node.queue_free()
	_shields.clear()

func tick(dt: float) -> void:
	for k in range(_storms.size() - 1, -1, -1):
		var s: Dictionary = _storms[k]
		s.t += dt
		if s.t >= s.life:
			s.node.queue_free()
			_storms.remove_at(k)
			continue
		if s.with != null:
			s.node.position = s.with.position + s.off
		(s.mat as ShaderMaterial).set_shader_parameter("idade", s.t)
	for k in range(_fliers.size() - 1, -1, -1):
		var o: Dictionary = _fliers[k]
		o.t += dt
		if float(o.t) > float(o.when) * 2.1:
			o.node.queue_free()
			_fliers.remove_at(k)
			continue
		_steer(o)
	for k in range(_rings.size() - 1, -1, -1):
		var r: Dictionary = _rings[k]
		r.t += dt
		if r.t >= r.life:
			r.node.queue_free()
			_rings.remove_at(k)
			continue
		if r.with != null:
			r.node.position = r.with.position + r.off
		_turn(r)
	for id in _lotus.keys():
		var o: Dictionary = _lotus[id]
		o.t += dt
		if o.out >= 0.0:
			o.out += dt
		if o.out > 0.62 or o.out < 0.0 and o.t > float(o.get("stay", 1.0)) + 0.25:
			_free_lotus(id)
			continue
		if o.out < 0.0 and o.beat < 3 and o.t > SHUT + 0.13 * o.beat:
			# A cada aperto a luz foge pelas frestas.
			o.beat += 1
			game.fx.glow(o.v.chest(), PINK[1], 1.4 + 0.4 * o.beat, 0.16, 1.5)
			game.flora.petals(o.v.chest(), 5, Vector3.UP * 1.5, 2.6, true)
		_fold(o)
	for id in _shields.keys():
		var o: Dictionary = _shields[id]
		_hold(o, dt)
		if not o.on and o.k <= 0.0:
			o.node.queue_free()
			_shields.erase(id)
