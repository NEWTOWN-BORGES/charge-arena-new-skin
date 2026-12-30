extends Node3D
## As plantas do BROTO na LUTA. Ele não dá socos: rege o jardim, e são elas que batem. Daqui saem as raízes que furam o ringue, os
## troncos floridos, a árvore, as videiras, as folhas que cortam, o botão onde se fecha e a tora que fica no lugar dele.
## São modelos do Blender (tools/blender/luta_flora.py), com o acabamento do robô dele; cada planta é uma cópia com o seu material:
## `cresce` e `murcha` dão-lhe vida (o sombreador fight_planta). Uma planta cresce para +Z; quem a chama roda-a para onde vai.
## O BROTO EM FLOR (`wild`) não usa troncos nem raízes: em vez deles nascem flores, folhas e ramos de roseira (BLOOM).

const PLANT := preload("res://shaders/fight_planta.gdshader")
const GRAIN := preload("res://art/fight/flora.png")                 # o relevo da casca, das folhas e das pétalas
const KIT := "res://art/fight/flora.glb"                            # as plantas, feitas por tools/blender/luta_flora.py
const GARDEN := "res://art/fight/jardim.glb"                        # e as do BROTO EM FLOR
const FLOWERS := [Color("fff8f4"), Color("ff9cc4")]                 # as flores dele
const WILD := [Color("ffecee"), Color("ff5fa8")]                    # e as do BROTO EM FLOR
## As que têm cor própria: [o meio da pétala, a ponta].
const TONES := {"girassol": [Color("ffe76a"), Color("ff9d12")], "gigante1": [Color("f6eaff"), Color("a56bff")], "gigante2": [Color("fff3a8"), Color("ffb01e")],
	"petala": [Color("ffc4de"), Color("ff4f9e")]}
const DIRT := [Color("7a5c42"), Color("a08767"), Color("d8d2c4")]
const CHIPS := [Color("8a5f3a"), Color("c99a62"), Color("7fb04c")]
const LEAFY := [Color("6fbf45"), Color("a2d85c"), Color("ff9cc8"), Color("ffe08a")]
## O que nasce no lugar de cada planta quando ele está em flor, e de que tamanho.
const BLOOM := {"raizinha": [["florinha", 1.30]], "espeto": [["lanca", 1.0], ["ramo", 1.0]], "tronco": [["tulipa", 1.05]], "arvore": [["gigante", 1.35]], "mola": [["rosa", 0.62]],
	"martelo": [["folhona", 1.0]], "arco": [["prancha", 1.25]], "tora": [["ramalhete", 1.35]]}
const RUSTLE := {"raiz": "folhas", "tronco": "flor_abre", "arvore": "flor_abre", "madeira": "folha"}

var game
var _live: Array = []                  # as plantas de pé
var _whips: Array = []
var _swarms: Array = []
var _loose: Array = []                 # pétalas no ar
var _buds := {}                        # quem está fechado no botão
var _rides := {}                       # quem vai em cima de uma raiz
var _spins: Array = []                 # as folhas a rodar por cima da cabeça, a pairar
var _dice := RandomNumberGenerator.new()

# ---- fazer as formas

## O tubo da videira do chicote: muda de forma a cada imagem, por isso tece-se aqui, com a mesma casca das outras plantas.
class Weave:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

	func tube(path: Array, fat: Array, sides: int, tint: Color) -> void:
		var rings := path.size()
		var base := v.size()
		var side := Vector3.ZERO
		var run := 0.0
		for k in rings:
			var dir: Vector3 = path[mini(k + 1, rings - 1)] - path[maxi(k - 1, 0)]
			dir = dir.normalized() if dir.length() > 0.0001 else Vector3.UP
			if k == 0:
				side = dir.cross(Vector3(0.31, 0.17, 0.93)).normalized()
			else:
				run += (path[k] as Vector3).distance_to(path[k - 1])
			side = (side - dir * side.dot(dir)).normalized()
			var up := dir.cross(side)
			for j in sides + 1:
				var a := TAU * j / sides
				var out := side * cos(a) + up * sin(a)
				v.append((path[k] as Vector3) + out * float(fat[k]) * (1.0 + 0.12 * sin(a * 3.0 + k * 1.9)))
				n.append(out)
				uv.append(Vector2(0.02 + 0.20 * j / float(sides), run * 1.5))
				uv2.append(Vector2(1.0, 0.25))
				c.append(tint)
		for k in rings - 1:
			for j in sides:
				var a := base + k * (sides + 1) + j
				var b := a + sides + 1
				i.append_array([a, a + 1, b, a + 1, b + 1, b])

static func _fat(values: Array, steps: int) -> Array:
	var out: Array = []
	for k in steps:
		var s := k / (steps - 1.0) * (values.size() - 1)
		var a := mini(int(s), values.size() - 2)
		out.append(lerpf(values[a], values[a + 1], s - a))
	return out

## Quantos feitios há de cada planta, para não sair sempre a mesma.
const FORMS := {"espeto": 3, "raizinha": 3, "tronco": 2, "canteiro": 2, "lanca": 2, "ramo": 2, "florinha": 3, "gigante": 3, "folhagem": 2}
## Quanto treme na ponta (metros) quando acaba de crescer: as que batem com força.
const SHAKE := {"espeto": 0.045, "raizinha": 0.02, "tronco": 0.07, "martelo": 0.08, "arvore": 0.06, "mola": 0.03,
	"lanca": 0.045, "ramo": 0.05, "tulipa": 0.07, "folhona": 0.09, "gigante": 0.05, "rosa": 0.03}
static var _kit := {}                  # nome -> malha (as plantas e as folhas, flores e pétalas soltas)
static var _read := []                 # os ficheiros já lidos: o do jardim só se abre se alguém o usar

static func shape(what: String) -> ArrayMesh:
	for file in [KIT, GARDEN]:
		if _kit.has(what) or file in _read:
			continue
		_read.append(file)
		var root: Node = (load(file) as PackedScene).instantiate()
		for node in root.find_children("*", "MeshInstance3D", true, false):
			_kit[String(node.name)] = (node as MeshInstance3D).mesh
		root.free()
	return _kit.get(what)

## Uma folha ou uma flor de um molho: onde, para onde aponta e o tamanho.
func _bit(list: Array, at: Vector3, way: Vector3, size: float, s: float) -> void:
	var y := way.normalized()
	var x := y.cross(Vector3(_dice.randf_range(-1, 1), 0.3, _dice.randf_range(-1, 1))).normalized()
	list.append([Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * size), at), Color(s, _dice.randf(), _dice.randf(), 1.0)])

func _many(what: String, list: Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = shape(what)
	mm.instance_count = list.size()
	for k in list.size():
		mm.set_instance_transform(k, list[k][0])
		mm.set_instance_color(k, Color.WHITE)
		mm.set_instance_custom_data(k, list[k][1])
	return mm

## Faz já tudo o que se vai usar, durante a entrada, para nada engasgar a meio de um combo.
func warm() -> void:
	shape("folha")
	# Uma de cada sombreador, do tamanho de um grão, para o telemóvel os compilar agora.
	grow("raizinha", Vector3(0, 0.4, -1.0), 0.0, 0.05, 0.5, 0.05, 0.01)
	petals(Vector3(0, 0.4, -1.0), 2, Vector3.ZERO, 0.0, false, 0.01)

## O som de uma planta a sair: madeira no BROTO, folhas e flores a abrir no BROTO EM FLOR.
static func rustle(what: String, wild: bool) -> String:
	return RUSTLE.get(what, what) if wild else what

# ---- plantar

static func yaw_of(way: Vector3) -> float:
	return atan2(way.x, way.z)

## A pele das plantas; `loose` para as folhas e pétalas soltas (MultiMesh).
func _skin(wild: bool, loose := false, what := "") -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PLANT
	mat.set_shader_parameter("flora", GRAIN)
	mat.set_shader_parameter("enxame", 1.0 if loose else 0.0)
	mat.set_shader_parameter("relevo", 1.0 if game.quality_level > 0 else 0.0)
	var tones: Array = TONES.get(what, TONES.get(what.rstrip("0123456789"), WILD)) if wild else FLOWERS
	mat.set_shader_parameter("petala_a", Vector3(tones[0].r, tones[0].g, tones[0].b))
	mat.set_shader_parameter("petala_b", Vector3(tones[1].r, tones[1].g * 0.72, tones[1].b * 0.86))
	if wild:
		mat.set_shader_parameter("verde", Vector3(1.06, 1.12, 0.86))
		mat.set_shader_parameter("seiva", Vector3(1.0, 0.82, 0.30))
	return mat

## Uma planta neste sítio: cresce em `up` segundos, fica `hold` e recolhe em `down`. `step` mexe nela enquanto vive.
func grow(kind: String, at: Vector3, yaw: float, up := 0.12, hold := 0.24, down := 0.30, size := 1.0, wild := false, step := Callable()) -> Dictionary:
	if wild and BLOOM.has(kind):
		var other: Array = BLOOM[kind][_dice.randi() % BLOOM[kind].size()]
		kind = other[0]
		size *= float(other[1])
	var node := Node3D.new()
	node.position = at
	node.rotation.y = yaw
	node.scale = Vector3.ONE * size
	add_child(node)
	var body := MeshInstance3D.new()
	if not kind.right(1).is_valid_int():
		kind += str(_dice.randi() % int(FORMS.get(kind, 1)))
	body.mesh = shape(kind)
	body.material_override = _skin(wild, false, kind)
	kind = kind.rstrip("0123456789")
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 7, 6))
	node.add_child(body)
	var p := {"node": node, "mat": body.material_override, "t": 0.0, "up": up, "hold": hold, "down": down, "step": step, "stay": false, "shake": float(SHAKE.get(kind, 0.0))}
	_dress(p)
	_live.append(p)
	return p

func _dress(p: Dictionary) -> void:
	var k := clampf(float(p.t) / maxf(float(p.up), 0.001), 0.0, 1.0)
	var gone := clampf((float(p.t) - float(p.up) - float(p.hold)) / maxf(float(p.down), 0.001), 0.0, 1.0)
	var since := maxf(float(p.t) - float(p.up), 0.0)
	var mat: ShaderMaterial = p.mat
	mat.set_shader_parameter("cresce", 1.0 - pow(1.0 - k, 2.0))
	mat.set_shader_parameter("murcha", gone * gone)
	# Chega ao fim com força: a ponta treme e a seiva arrefece nas gretas.
	mat.set_shader_parameter("abalo", float(p.shake) * k * exp(-since * 10.0))
	mat.set_shader_parameter("calor", 1.1 * exp(-since * 6.0))

## Terra e lascas a saltar de onde uma planta fura; em flor, folhinhas e pétalas.
func dirt(at: Vector3, size: float, wild := false) -> void:
	if wild:
		game.fx.debris(at + Vector3(0, 0.08, 0), LEAFY, int(4 * size) + 1, 3.6 + 1.6 * size, 0.08 + 0.03 * size, 0.7)
		petals(at + Vector3(0, 0.15, 0), int(6 * size) + 2, Vector3.UP * (1.4 + size), 1.4 + size, true)
		return
	game.fx.debris(at + Vector3(0, 0.08, 0), DIRT, int(5 * size) + 1, 4.0 + 1.8 * size, 0.10 + 0.05 * size, 0.7)
	game.fx.smoke(at + Vector3(0, 0.10, 0), Color("d9c8ab"), int(2 * size) + 1, 0.5 + 0.4 * size, 0.5, 0.25 * size, 0.3)

## O que salta de um golpe de planta: lascas, folhas e pétalas.
func hit(at: Vector3, way: Vector3, big: bool, wild := false) -> void:
	game.fx.debris(at, LEAFY if wild else CHIPS, 11 if big else 5, 7.0 if big else 5.0, 0.12 if big else 0.08, 0.7, way * 0.7)
	petals(at, 18 if big else 7, way * (3.2 if big else 2.0), 3.6 if big else 2.2, wild)

func petals(at: Vector3, many: int, push: Vector3, speed: float, wild := false, size := 0.15) -> void:
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = shape("petala")
	mm.instance_count = many
	node.multimesh = mm
	node.material_override = _skin(wild, true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 18, 40))
	add_child(node)
	var each: Array = []
	for k in many:
		mm.set_instance_color(k, Color.WHITE)
		mm.set_instance_custom_data(k, Color(-0.2, _dice.randf(), _dice.randf(), 1))
		var out := Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-0.3, 1.1), _dice.randf_range(-1, 1)).normalized()
		each.append([at + out * 0.12, push * _dice.randf_range(0.3, 1.0) + out * speed * _dice.randf_range(0.5, 1.2), Vector3(_dice.randf(), _dice.randf(), _dice.randf()) * TAU, Vector3(_dice.randf_range(-7, 7), _dice.randf_range(-5, 5), _dice.randf_range(-7, 7)), size * _dice.randf_range(0.7, 1.3)])
	_loose.append({"node": node, "mm": mm, "each": each, "t": 0.0, "life": 1.25})
	_fly_petals(_loose[-1], 0.0)

func _fly_petals(b: Dictionary, dt: float) -> void:
	var small: float = 1.0 - smoothstep(0.72, 1.0, float(b.t) / float(b.life))
	for k in b.each.size():
		var e: Array = b.each[k]
		var vel: Vector3 = e[1]
		vel *= exp(-2.4 * dt)
		vel.y -= 2.0 * dt
		e[1] = vel
		e[0] += (vel + Vector3(sin(b.t * 6.0 + k), 0, cos(b.t * 5.0 + k * 1.7)) * 0.5) * dt
		e[2] += (e[3] as Vector3) * dt
		(b.mm as MultiMesh).set_instance_transform(k, Transform3D(Basis.from_euler(e[2]).scaled(Vector3.ONE * float(e[4]) * small), Vector3(e[0].x, maxf(e[0].y, 0.03), e[0].z)))

# ---- os golpes

## A mão que rege: a palma, onde o robô a tem.
static func hand(f, which: String) -> Vector3:
	if which == "r":
		var palm: Node3D = f.robot.get_node_or_null("Arm/RForearm/RPalm")
		if palm != null and palm.is_visible_in_tree():
			return palm.global_position + palm.global_basis.z.normalized() * 0.02
	var ends: Array = f.limb_ends(which)
	return (ends[0] as Vector3).lerp(ends[1], 1.0 if which == "l" else 0.75 * f.big)

## Chamado um instante antes de o golpe bater: a planta tem de crescer. `spot` é onde o rival vai estar.
func cast(f, what: String, spot: Vector3, way: Vector3) -> void:
	# O apoio não muda de rota e um golpe aéreo pode concluir-se já no chão.
	# O lótus já aberto e os dois remates têm a sua própria animação.
	var air_combo: bool = f.hit.get("planta") == what and f.hit.get("tipo") == "ar"
	if what not in ["lotus_abre", "vagem", "sol_cai"] and (air_combo or not f.grounded() or spot.y > 0.02):
		_air_vines(f, what)
		return
	var wild: bool = f.awake
	way = Vector3(way.x, 0.0, way.z).normalized()
	var side := way.cross(Vector3.UP)
	var ground := Vector3(spot.x, 0, spot.z)
	match what:
		"espeto":
			# Um rasto de raízes pequenas corre do BROTO ao rival, e a grande sai-lhe aos pés.
			var base := ground - way * 1.30 + side * _dice.randf_range(-0.35, 0.35)
			var start: Vector3 = f.position * Vector3(1, 0, 1) + way * 0.9
			var steps := clampi(int(start.distance_to(base) / 1.5), 1, 5)
			for k in steps:
				grow("raizinha", start.lerp(base, (k + 0.4) / steps) + side * _dice.randf_range(-0.22, 0.22), yaw_of(way) + _dice.randf_range(-0.5, 0.5), 0.07, 0.05 + 0.03 * k, 0.20, _dice.randf_range(0.65, 0.95), wild)
			grow("espeto", base, yaw_of(ground - base), 0.10, 0.20, 0.28, 1.0, wild)
			dirt(base, 0.9, wild)
			game.sound.at(rustle("raiz", wild), base, 0.9, _dice.randf_range(0.95, 1.1))
		"cruz":
			for s in [-1.0, 1.0]:
				var base: Vector3 = ground + side * s * 1.28 - way * 0.35
				grow("espeto", base, yaw_of(ground + way * 0.1 - base), 0.10, 0.22, 0.28, 0.95, wild)
				dirt(base, 0.7, wild)
			game.sound.at(rustle("raiz", wild), ground, 0.9, 1.2)
		"tronco":
			var base := ground - way * 2.55
			grow("tronco", base, yaw_of(way), 0.13, 0.34, 0.38, 1.0, wild)
			dirt(base, 1.7, wild)
			game.sound.at(rustle("tronco", wild), base, 1.0, _dice.randf_range(0.95, 1.05))
			game.shake(0.14)
		"arvore":
			grow("arvore", ground - way * 0.35, _dice.randf() * TAU, 0.16, 0.85, 0.55, 1.0, wild)
			dirt(ground, 2.6, wild)
			game.sound.at(rustle("arvore", wild), ground, 1.0)
			game.look.mark(ground, 5.4, game.look.Light.Mark.BLOSSOM, (WILD if wild else FLOWERS)[1], 0.9)
			later(0.15, func() -> void: petals(ground + Vector3(0, 3.6, 0), 24, Vector3(0, -0.4, 0), 4.0, wild, 0.17))
			game.shake(0.3)
		"mola":
			grow("mola", ground, _dice.randf() * TAU, 0.11, 0.20, 0.28, 1.0, wild)
			dirt(ground, 1.4, wild)
			game.sound.at(rustle("raiz", wild), ground, 1.0, 0.8)
		"martelo":
			# Nasce atrás do rival, arma-se para trás e cai-lhe em cima.
			var base := ground + way * (2.05 if wild else 2.30)
			var turn := yaw_of(-way)
			var low := 0.22 if wild else 0.0
			grow("martelo", base, turn, 0.10, 0.42, 0.36, 1.0, wild, func(n: Node3D, t: float, _d: float) -> void:
				var swing := smoothstep(0.03, 0.16, t)
				n.basis = (Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, lerpf(-1.25, low, swing * swing))).scaled(n.scale))
			dirt(base, 1.4, wild)
			game.sound.at(rustle("tronco", wild), base, 1.0, 0.85)
		"laca":
			whip(f, 1.0, 0.42, true)
			game.sound.at("chicote", f.chest(), 0.9, 0.9)
		"folhas":
			swarm([hand(f, "r"), hand(f, "l")], spot + Vector3(0, 1.0, 0), 18, 0.24, 0.46, wild)
			game.sound.at("folhas", f.chest(), 0.9)
		"sopro":
			var at: Vector3 = f.position + way * 0.62 + Vector3(0, 1.05 * f.big, 0)
			grow("trompa", at, yaw_of(way), 0.12, 0.16, 0.18, 1.0, wild)
			game.fx.embers(at + way * 0.5, Color("fff0a0"), 22, 9.0, 0.14, 0.5, way, 26.0, 0.0)
			petals(at + way * 0.5, 14, way * 9.0, 1.6, wild)
			var o: Node3D = game.look.ring(at + way * 0.6, 0.3, 2.2, 0.10, Color("ffe9a8"), 0.35)
			o.basis = Basis.looking_at(way) * Basis(Vector3.RIGHT, PI * 0.5)
			game.sound.at("flor_abre", at, 1.0)
		"onda":
			for k in 5:
				var a := (k - 2) * 0.42
				grow("espeto", f.position * Vector3(1, 0, 1) + way.rotated(Vector3.UP, a) * 0.7, yaw_of(way.rotated(Vector3.UP, a)), 0.09, 0.16, 0.26, 0.85, wild)
			dirt(f.position * Vector3(1, 0, 1) + way, 1.8, wild)
			game.sound.at(rustle("tronco", wild), f.position, 0.9, 1.15)
		"chicote_e", "chicote_d":
			whip(f, 1.0 if what == "chicote_d" else -1.0, 0.24)
			game.sound.at("chicote", f.chest(), 0.8, _dice.randf_range(1.0, 1.15))
		"vagem":
			var enemy = f.foe()
			grow("vagem", spot + Vector3(0, 4.4, 0), _dice.randf() * TAU, 0.05, 0.45, 0.14, 1.0, wild, func(n: Node3D, t: float, _d: float) -> void:
				var fall := smoothstep(0.0, 0.16, t)
				var over: Vector3 = enemy.position + Vector3(0, 1.75, 0)
				n.position = Vector3(over.x, lerpf(over.y + 3.0, over.y, fall * fall), over.z)
				n.rotation.x = 0.6 * (1.0 - fall))
			game.sound.at("gira_forte", spot, 0.8, 0.8)
		_:
			game.garden.cast(f, what, spot, way)

# ---- a videira: um chicote que sai da mão

## As duas mãos alternam. No golpe múltiplo as videiras cruzam-se e
## enrolam-se no alvo até ao último impacto, mesmo quando é um apoio.
func _air_vines(f, what: String) -> void:
	var lead := clampf(float(f.hit.get("cresce", 0.10)), 0.08, 0.30)
	var hits := int(f.hit.get("vezes", 1))
	var hold := (hits - 1) * float(f.hit.get("cada", 0.055))
	var left := what in ["chicote_e", "corte_e", "cruz", "rosas"]
	if hits > 1:
		whip(f, 1.0, lead + hold + 0.14, true, lead)
		whip(f, -1.0, lead + hold + 0.14, true, lead)
	else:
		whip(f, -1.0 if left else 1.0, lead + 0.14, what == "laca", lead)
	game.sound.at("chicote", f.chest(), 0.9, 0.90 if hits > 1 else _dice.randf_range(1.0, 1.15))

func vine(wild: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = ArrayMesh.new()
	node.material_override = _skin(wild)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

## Em flor é um ramo de roseira: o da mão direita com espinhos, o da esquerda só com folhas, os dois com rosas.
func whip(f, lean: float, secs: float, coil := false, lead := 0.0) -> void:
	var node := vine(f.awake)
	var list: Array = []
	for k in 14:
		_bit(list, Vector3.ZERO, Vector3.UP, 1.0, -0.2)
	var leaves := MultiMeshInstance3D.new()
	leaves.multimesh = _many("folha", list)
	leaves.material_override = _skin(f.awake, true)
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaves.custom_aabb = AABB(Vector3(-25, -3, -25), Vector3(50, 20, 50))
	node.add_child(leaves)
	var w := {"node": node, "f": f, "lean": lean, "t": 0.0, "secs": secs, "lead": lead, "coil": coil, "leaves": leaves.multimesh, "rose": f.awake}
	if f.awake:
		for one in ([["espinhos", "espinho", 16], ["rosas", "flor", 4]] if lean > 0.0 else [["rosas", "flor", 6]]):
			list = []
			for k in int(one[2]):
				_bit(list, Vector3.ZERO, Vector3.UP, 1.0, -0.2)
			var more := MultiMeshInstance3D.new()
			more.multimesh = _many(one[1], list)
			more.material_override = leaves.material_override
			more.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			more.custom_aabb = leaves.custom_aabb
			node.add_child(more)
			w[one[0]] = more.multimesh
	_whips.append(w)

func _lash(w: Dictionary) -> void:
	var f = w.f
	var enemy = f.foe()
	var q: float = float(w.t) / float(w.secs)
	if w.lead > 0.0:
		# A ponta chega na batida, independentemente da duração do gesto.
		q = 0.42 * w.t / w.lead if w.t < w.lead else lerpf(0.42, 1.0, (w.t - w.lead) / (w.secs - w.lead))
	var a: Vector3 = hand(f, "r" if w.lean > 0.0 else "l")
	var b: Vector3 = enemy.chest()
	var way: Vector3 = (b - a).normalized()
	var side := way.cross(Vector3.UP).normalized()
	var reach := smoothstep(0.10, 0.42, q) * (1.0 - smoothstep(0.78, 1.0, q))
	var swing := cos(clampf(q, 0.0, 1.0) * PI)
	var tip := a.lerp(b, reach) + side * float(w.lean) * swing * 1.8 * (1.0 - reach) + Vector3(0, 1.3 * (1.0 - reach) * maxf(swing, 0.0), 0)
	var far := a.distance_to(b)
	var c1 := a + way * far * 0.28 * reach + side * float(w.lean) * swing * 1.5 + Vector3(0, 0.9 - 0.5 * reach, 0)
	var c2 := a.lerp(tip, 0.72) + side * float(w.lean) * cos(clampf(q, 0.0, 1.0) * PI * 1.25) * 1.1
	var path: Array = []
	for k in 17:
		path.append(a.bezier_interpolate(c1, c2, tip, k / 16.0))
	var fat := _fat([0.085, 0.075, 0.06, 0.045, 0.018] if w.lead > 0.0 else [0.075, 0.065, 0.05, 0.035, 0.012], 17)
	if w.coil and reach > 0.85:
		# Dá a volta ao rival.
		for k in 14:
			var turn: float = TAU * 1.6 * k / 13.0 * w.lean
			path.append(enemy.position + (-way * cos(turn) + side * sin(turn)) * 0.46 + Vector3(0, 1.25 - 0.045 * k, 0))
			fat.append(lerpf(0.05, 0.015, k / 13.0))
	_draw_vine(w.node, path, fat, w.rose)
	# As folhas vão agarradas à videira, um lado de cada vez, a apontar para a ponta.
	var leaves: MultiMesh = w.leaves
	for k in leaves.instance_count:
		var far_on := lerpf(0.10, 0.94, (k + 0.5) / leaves.instance_count) * (path.size() - 1)
		var at := mini(int(far_on), path.size() - 2)
		var dir: Vector3 = ((path[at + 1] as Vector3) - (path[at] as Vector3)).normalized()
		var out := dir.cross(Vector3.UP).normalized() * (1.0 if k % 2 == 0 else -1.0)
		var y := (out + dir * 0.9 + Vector3(0, 0.35, 0)).normalized()
		var x := y.cross(Vector3.UP).normalized()
		leaves.set_instance_transform(k, Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * (0.20 + 0.10 * sin(k * 2.7)) * smoothstep(0.02, 0.30, reach)), (path[at] as Vector3).lerp(path[at + 1], far_on - at)))
	var small_ := smoothstep(0.02, 0.30, reach)
	for what in ["espinhos", "rosas"]:
		if not w.has(what):
			continue
		# As rosas: a maior na ponta, a abrir para a frente. Os espinhos: a toda a volta, virados para trás.
		var some: MultiMesh = w[what]
		for k in some.instance_count:
			var rose: bool = what == "rosas"
			var far_on := (path.size() - 1.0) * ((1.0 - 0.27 * k) if rose else lerpf(0.06, 0.97, (k + 0.5) / some.instance_count))
			var at := clampi(int(far_on), 0, path.size() - 2)
			var dir: Vector3 = ((path[at + 1] as Vector3) - (path[at] as Vector3)).normalized()
			var spot := (path[at] as Vector3).lerp(path[at + 1], clampf(far_on - at, 0.0, 1.0))
			var out := dir.cross(Vector3(0.2, 0.9, 0.3)).normalized().rotated(dir, 2.4 * k)
			var y := (out - dir * 0.5 if not rose else (dir if k == 0 else out + dir * 0.4)).normalized()
			var x := y.cross(Vector3(0.3, 0.8, 0.1)).normalized()
			var size: float = (0.85 if k == 0 else 0.42) if rose else 0.15
			some.set_instance_transform(k, Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * maxf(size * small_, 0.01)), spot + (Vector3.ZERO if rose else out * 0.03)))

## O disparo no ar conserva a velocidade e a colisão do projétil.
## A ponta é a origem local da malha. Se o piloto sair, a ponta segue sozinha.
func stretch_vine(node: MeshInstance3D, grip: Vector3, velocity: Vector3, wild: bool) -> void:
	var start := (grip - node.position).limit_length(10.0)
	if start.length_squared() < 0.001:
		start = -velocity.normalized() * 0.10
	var bend := start.cross(Vector3.UP).normalized() * 0.4 + Vector3.UP * 0.32
	bend *= minf(1.0, start.length() * 0.45)
	var path: Array = []
	for k in 13:
		var t := k / 12.0
		path.append(start * (1.0 - t) + bend * sin(t * TAU))
	_draw_vine(node, path, _fat([0.055, 0.065, 0.05, 0.09, 0.012], 13), wild)

func _draw_vine(node: MeshInstance3D, path: Array, fat: Array, wild: bool) -> void:
	var weave := Weave.new()
	weave.tube(path, fat, 7, Color(0.17, 0.42, 0.07, 0.4) if wild else Color(0.20, 0.30, 0.05, 1.0))
	var mesh: ArrayMesh = node.mesh
	mesh.clear_surfaces()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = weave.v
	arrays[Mesh.ARRAY_NORMAL] = weave.n
	arrays[Mesh.ARRAY_TEX_UV] = weave.uv
	arrays[Mesh.ARRAY_TEX_UV2] = weave.uv2
	arrays[Mesh.ARRAY_COLOR] = weave.c
	arrays[Mesh.ARRAY_INDEX] = weave.i
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

# ---- as folhas que cortam

func swarm(from: Array, to: Vector3, many: int, secs: float, size := 0.46, wild := false) -> void:
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = shape("folha")
	mm.instance_count = many
	node.multimesh = mm
	node.material_override = _skin(wild, true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-25, -3, -25), Vector3(50, 20, 50))
	add_child(node)
	var each: Array = []
	for k in many:
		mm.set_instance_color(k, Color.WHITE)
		mm.set_instance_custom_data(k, Color(-0.2, _dice.randf(), _dice.randf(), 1))
		var spread := (1.0 if k % 2 == 0 else -1.0) * _dice.randf_range(0.5, 2.1)
		var height := _dice.randf_range(-0.2, 1.3)
		each.append([0.30 * k / many, spread, height, _dice.randf_range(-9, 9), size * _dice.randf_range(0.75, 1.25), k % from.size()])
	_swarms.append({"node": node, "mm": mm, "each": each, "from": from, "to": to, "t": 0.0, "secs": secs})
	_fly_leaves(_swarms[-1])

func _fly_leaves(s: Dictionary) -> void:
	var way: Vector3 = s.to - s.from[0]
	var side := way.normalized().cross(Vector3.UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	for k in s.each.size():
		var e: Array = s.each[k]
		var q: float = clampf((float(s.t) / float(s.secs) - e[0]) / 0.70, 0.0, 1.45)
		var start: Vector3 = s.from[e[5]]
		var arc: Vector3 = side * e[1] + Vector3.UP * e[2]
		var at := start.lerp(s.to, q) + arc * sin(q * PI)
		var dir: Vector3 = (s.to - start + arc * (PI * cos(q * PI))).normalized()
		if dir.is_zero_approx():
			dir = Vector3.DOWN
		var x := dir.cross(Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT).normalized()
		var turn := Basis(x, dir, x.cross(dir)) * Basis(Vector3.UP, e[3] * q)
		var small := smoothstep(0.0, 0.08, q) * (1.0 - smoothstep(1.12, 1.42, q))
		small *= smoothstep(0.05, 0.36, at.y)
		s.mm.set_instance_transform(k, Transform3D(turn.scaled(Vector3.ONE * e[4] * small), at))

## Uma folha solta, para os disparos: voa de ponta e a rodar. Em flor são três pétalas em hélice.
func blade(size: float, wild := false) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	var many := 3 if wild else 2
	for k in many:
		var leaf := MeshInstance3D.new()
		leaf.mesh = shape("petala" if wild else "folha")
		leaf.material_override = _skin(wild, false, "petala")
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaf.basis = (Basis(Vector3.BACK, TAU * k / many) * Basis(Vector3.RIGHT, -PI * 0.5)).scaled(Vector3.ONE * size)
		node.add_child(leaf)
	return node

# ---- o botão: fecha-se nas pétalas para defender

func bud(f, on: bool) -> void:
	game.garden.shield(f, on and f.awake)              # em flor não se fecha: abre uma flor à frente dele
	if on and f.awake:
		on = false
	if not _buds.has(f.id):
		if not on:
			return
		var node := Node3D.new()
		add_child(node)
		var petals_: Array = []
		var mat := _skin(false)
		var tones: Array = FLOWERS
		var warm_: Color = (tones[0] as Color).lerp(tones[1], 0.40)
		mat.set_shader_parameter("petala_a", Vector3(warm_.r, warm_.g, warm_.b))
		# Cinco pétalas por dentro, cinco por fora desencontradas, e as folhinhas verdes que as seguram.
		for k in 15:
			var hinge := Node3D.new()
			hinge.rotation.y = TAU * k / 5.0 + (PI / 5.0 if k >= 5 and k < 10 else 0.0)
			node.add_child(hinge)
			var leaf := MeshInstance3D.new()
			leaf.mesh = shape("botao_sepala" if k >= 10 else "botao_petala")
			leaf.material_override = mat
			leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			leaf.scale = Vector3.ONE * (0.97 if k < 5 else (1.0 if k < 10 else 1.03))
			hinge.add_child(leaf)
			petals_.append(leaf)
		_buds[f.id] = {"node": node, "f": f, "petals": petals_, "k": 0.0, "on": true, "knock": 0.0}
		game.sound.at("botao", f.chest(), 0.7)
	_buds[f.id].on = on

## Levou um golpe fechado: o botão estremece e larga pétalas.
func bud_hit(f, at: Vector3, way: Vector3) -> void:
	if f.awake:
		game.garden.shield_hit(f, at, way)
		return
	if _buds.has(f.id):
		_buds[f.id].knock = 1.0
	petals(at, 6, way * 2.0, 2.0, f.awake)

# ---- a surfar numa raiz

func ride(f, on: bool, way := Vector3.FORWARD) -> void:
	if on:
		if f.position.y > 0.10:
			petals(f.position + Vector3.UP * 0.35, 10, -way * 3.0, 1.6, f.awake)
			game.sound.at("folhas", f.position, 0.8)
			return
		var p := grow("arco", f.position * Vector3(1, 0, 1), yaw_of(way), 0.08, 0.0, 0.26, 1.0, f.awake)
		p.stay = true
		_rides[f.id] = {"f": f, "p": p, "last": f.position * Vector3(1, 0, 1)}
		dirt(f.position * Vector3(1, 0, 1), 1.2, f.awake)
		game.sound.at("surfa", f.position, 0.9)
	elif _rides.has(f.id):
		var p: Dictionary = _rides[f.id].p
		p.stay = false
		p.t = p.up
		p.hold = 0.04
		_rides.erase(f.id)

## O segundo salto: as folhas da cabeça rodam como uma hélice e ele desce devagar.
func spin(f) -> void:
	var list: Array = []
	for k in 8:
		_bit(list, Vector3.ZERO, Vector3.UP, 1.0, -0.2)
	var node := MultiMeshInstance3D.new()
	node.multimesh = _many("folha", list)
	node.material_override = _skin(f.awake, true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	add_child(node)
	_spins.append({"node": node, "f": f, "t": 0.0})
	petals(f.position + Vector3(0, 0.4, 0), 8, Vector3(0, -2.0, 0), 1.6, f.awake)
	game.sound.at("folhas", f.position, 0.6, 1.2)

func _whirl(s: Dictionary) -> void:
	var f = s.f
	var mm: MultiMesh = s.node.multimesh
	var small := smoothstep(0.0, 0.10, float(s.t)) * float(s.get("left", 1.0))
	s.node.position = f.position + Vector3(0, 1.86 * f.big, 0)
	for k in 8:
		var a := TAU * k / 8.0 + float(s.t) * (19.0 if k % 2 == 0 else -15.0)
		var out := Vector3(cos(a), 0, sin(a))
		var y := (out + Vector3(0, 0.12, 0)).normalized()
		var x := y.cross(Vector3.UP).normalized()
		mm.set_instance_transform(k, Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * 0.62 * small), out * 0.16 + Vector3(0, 0.10 * (k % 2), 0)))

## A tora que fica no lugar de quem trocou: tomba e rebola um bocadinho.
func log_at(f) -> void:
	var at: Vector3 = f.position
	if at.y > 0.10:
		petals(f.chest(), 18, Vector3.DOWN * 1.8, 3.8, f.awake, 0.23)
		game.sound.at("folhas", at, 0.9)
		return
	var turn := _dice.randf() * TAU
	var fall := Vector3(cos(turn), 0, sin(turn))
	grow("tora", at, turn, 0.03, 0.85, 0.25, 1.05, f.awake, func(n: Node3D, t: float, _d: float) -> void:
		var drop: float = maxf(at.y + 0.9 * t - 9.0 * t * t, 0.0)
		var tip := smoothstep(0.10, 0.48, t) * PI * 0.5
		n.basis = (Basis(fall.cross(Vector3.UP).normalized(), -tip) * Basis(Vector3.UP, turn)).scaled(n.scale)
		n.position = Vector3(at.x, drop + 0.27 * sin(tip), at.z) + fall * smoothstep(0.35, 0.85, t) * 0.5)
	petals(f.chest(), 16, Vector3.UP, 3.0, f.awake)
	game.fx.smoke(f.chest(), Color("f4efe6"), 12, 1.0, 0.55, 0.7, 0.3)
	game.sound.at("tora", at, 0.9)

# ---- o tempo

var _wait: Array = []

func later(seconds: float, call: Callable) -> void:
	_wait.append([seconds, call])

func clear() -> void:
	for p in _live:
		p.node.queue_free()
	for list in [_whips, _swarms, _loose, _spins]:
		for one in list:
			one.node.queue_free()
		list.clear()
	for id in _buds:
		_buds[id].node.queue_free()
	_live.clear()
	_buds.clear()
	_rides.clear()
	_wait.clear()

func tick(dt: float) -> void:
	for k in range(_wait.size() - 1, -1, -1):
		_wait[k][0] -= dt
		if _wait[k][0] <= 0.0:
			var call: Callable = _wait[k][1]
			_wait.remove_at(k)
			call.call()
	for id in _rides:
		var r: Dictionary = _rides[id]
		var f = r.f
		var node: Node3D = r.p.node
		var flat := Vector3(f.vel.x, 0, f.vel.z)
		node.position = f.position * Vector3(1, 0, 1)
		if flat.length() > 1.0:
			node.rotation.y = lerp_angle(node.rotation.y, yaw_of(flat), 0.5)
		if node.position.distance_to(r.last) > 1.05:
			r.last = node.position
			grow("raizinha", node.position - flat.normalized() * 1.1 + Vector3(_dice.randf_range(-0.3, 0.3), 0, _dice.randf_range(-0.3, 0.3)), node.rotation.y + PI, 0.07, 0.10, 0.28, _dice.randf_range(0.7, 1.05), f.awake)
			if f.awake:
				petals(node.position + Vector3(0, 0.25, 0) - flat.normalized() * 0.6, 3, -flat * 0.25 + Vector3.UP, 1.2, true)
			else:
				game.fx.smoke(node.position, Color("d9c8ab"), 1, 0.6, 0.4, 0.2, 0.2)
	for k in range(_live.size() - 1, -1, -1):
		var p: Dictionary = _live[k]
		p.t += dt
		if p.stay:
			p.t = minf(p.t, p.up)
		if p.t >= p.up + p.hold + p.down:
			p.node.queue_free()
			_live.remove_at(k)
			continue
		_dress(p)
		if (p.step as Callable).is_valid():
			p.step.call(p.node, p.t, dt)
	for k in range(_whips.size() - 1, -1, -1):
		var w: Dictionary = _whips[k]
		w.t += dt
		if w.t >= w.secs or w.f.broken or not w.f.visible or w.f.state in ["fora", "sai"]:
			w.node.queue_free()
			_whips.remove_at(k)
		else:
			_lash(w)
	for k in range(_swarms.size() - 1, -1, -1):
		var s: Dictionary = _swarms[k]
		s.t += dt
		if s.t >= s.secs * 1.35:
			s.node.queue_free()
			_swarms.remove_at(k)
		else:
			_fly_leaves(s)
	for k in range(_spins.size() - 1, -1, -1):
		var s: Dictionary = _spins[k]
		s.t += dt
		if s.f.state != "salto" and not (s.f.state == "ataque" and s.f.route == "ar"):
			s.left = maxf(float(s.get("left", 1.0)) - dt * 6.0, 0.0)
		if float(s.get("left", 1.0)) <= 0.0:
			s.node.queue_free()
			_spins.remove_at(k)
		else:
			_whirl(s)
	for k in range(_loose.size() - 1, -1, -1):
		var b: Dictionary = _loose[k]
		b.t += dt
		if b.t >= b.life:
			b.node.queue_free()
			_loose.remove_at(k)
		else:
			_fly_petals(b, dt)
	for id in _buds.keys():
		var b: Dictionary = _buds[id]
		b.k = move_toward(b.k, 1.0 if b.on else 0.0, dt * (11.0 if b.on else 6.0))
		b.knock = move_toward(b.knock, 0.0, dt * 6.0)
		if b.k <= 0.0 and not b.on:
			b.node.queue_free()
			_buds.erase(id)
			continue
		var f = b.f
		b.node.position = f.position
		b.node.rotation.y = f.yaw + 0.25 * sin(b.knock * 9.0) * b.knock
		b.node.scale = Vector3.ONE * f.big * 1.10 * lerpf(0.55, 1.0, b.k) * (1.0 + 0.10 * b.knock)
		for m in b.petals.size():
			var open: float = 1.0 - b.k * (1.0 if m < 5 else (0.97 if m < 10 else 0.80))
			b.petals[m].rotation.x = 1.20 * open
