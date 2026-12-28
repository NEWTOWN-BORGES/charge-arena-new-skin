extends Node3D
## A foice do ECLIPSE RUBRO fora do sítio: atirada, vai a rodar deitada, serra o rival e volta-lhe à mão; e o que se vê quando ele o
## puxa com a lâmina, a crava no chão ou ergue a lua antes da sentença. Os golpes são os de fight_rules.gd (foi_...).

const Steel = preload("res://scripts/fight/fight_steel.gd")
const MIDDLE := Vector3(0, -0.34, -0.86)      # o meio da foice, visto do pulso: é à volta dele que roda no ar
const SPEED := 27.0
const SPIN := 25.0
const SAW := 0.27                             # segundos a serrar

var game
var _out: Array = []                          # as que andam no ar

func _init(p_game) -> void:
	game = p_game
	name = "Foice"

func clear() -> void:
	for s in _out:
		_back(s)
	_out = []

## A foice deste não está na mão dele?
func away(f) -> bool:
	return _out.any(func(s): return s.f == f)

## Volta já para a mão: ele levou, transformou-se ou precisa dela.
func recall(f) -> void:
	for s in _out.duplicate():
		if s.f == f:
			_back(s)
			_out.erase(s)

func throw(f, h: Dictionary) -> void:
	recall(f)
	var gun: Node3D = f.robot.get_node_or_null("Gun")
	if gun == null:
		return
	var s := {"f": f, "h": h, "gun": gun, "t": 0.0, "leg": 0, "bites": 0, "arc": 0.0, "turn": 0.0, "node": Node3D.new()}
	add_child(s.node)
	for part in gun.find_children("*", "MeshInstance3D", true, false):
		if part.name == "Flash" or not part.is_visible_in_tree():
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = part.mesh
		copy.material_override = part.material_override
		copy.cast_shadow = part.cast_shadow
		copy.transform = Transform3D(Basis.IDENTITY, -MIDDLE) * (gun.global_transform.affine_inverse() * part.global_transform)
		s.node.add_child(copy)
	gun.visible = false
	s.from = gun.global_transform * MIDDLE
	s.size = gun.global_transform.basis.get_scale().x
	s.spot = s.from
	s.len = clampf(f.far() / SPEED, 0.09, 0.34)
	_out.append(s)
	game.Show.stage(s.node)
	_lay(s)
	game.sound.at("gira_forte", f.chest(), 1.0, 0.8)

func tick(dt: float) -> void:
	for s in _out.duplicate():
		if not is_instance_valid(s.gun) or not is_instance_valid(s.f) or s.f.broken:
			_back(s)
			_out.erase(s)
			continue
		_fly(s, dt)

func _fly(s: Dictionary, dt: float) -> void:
	var f = s.f
	var enemy = f.foe()
	s.t += dt
	s.turn += dt * SPIN
	var hand: Vector3 = s.gun.global_transform * MIDDLE
	# Quem leva um golpe já não a segura no rival: ela volta logo.
	if s.leg < 2 and not f.state in ["ataque", "livre", "salto"]:
		_home(s)
	match int(s.leg):
		0:
			var k := clampf(s.t / s.len, 0.0, 1.0)
			var goal: Vector3 = enemy.chest()
			var side: Vector3 = (goal - s.from).cross(Vector3.UP).normalized()
			s.spot = (s.from as Vector3).lerp(goal, k) + side * sin(PI * k) * minf(s.len * 5.0, 1.2)
			if k >= 1.0:
				s.leg = 1
				s.t = 0.0
				if enemy.position.distance_to(f.position) > float(s.h.alcance) + 1.0 or enemy.state in ["fora", "entra", "sai"]:
					_home(s)
		1:
			# Fica a serrar: segue-o e morde três vezes.
			s.spot = (s.spot as Vector3).lerp(enemy.chest(), minf(dt * 18.0, 1.0))
			if s.bites < 3 and s.t >= s.bites * SAW / 3.0:
				s.bites += 1
				var got: String = game.strike(f, enemy, s.h, f.position)
				game.fx.sparks(enemy.chest(), Color("ffd0c4"), 8, 8.0, 0.07, 0.3, Vector3.UP, 80.0, -9.0)
				if got in ["nada", "perfeita", "defende"]:
					_home(s)
			if s.t >= SAW:
				# À volta traz o rival com ela.
				if enemy.position.distance_to(s.spot * Vector3(1, 0, 1)) < 2.0:
					var last: Dictionary = {"dano": 18.0, "tipo": "medio", "para": 0.10, "forte": true, "lamina": true, "puxa": 2.4, "atordoa": 0.72}
					if game.strike(f, enemy, last, f.position) == "acerta":
						pulled(f, enemy)
				_home(s)
		2:
			var k := clampf(s.t / s.len, 0.0, 1.0)
			var side: Vector3 = (hand - s.from).cross(Vector3.UP).normalized()
			s.spot = (s.from as Vector3).lerp(hand, k * k) + side * sin(PI * k) * minf(s.len * 4.0, 1.0)
			if k >= 1.0:
				_back(s)
				_out.erase(s)
				game.sound.at("aco", f.chest(), 1.0, 0.8)
				game.grand.glint(func() -> Vector3: return f.limb_ends("r")[1], (f.shot as Color).lightened(0.2))
				return
	s.arc -= dt
	if s.arc <= 0.0:
		s.arc = 0.085
		var way := Vector3.FORWARD.rotated(Vector3.UP, s.turn)
		var me: Dictionary = s
		game.grand.moon(s.spot, way.cross(Vector3.UP), way, 1.25, Steel.ramp(f.skin, f.shot), {"vida": 0.20, "abertura": 3.6, "grosso": 0.34,
			"passo": func(p: Dictionary, _k: float, _d: float) -> void: p.node.global_position = me.spot})
	_lay(s)

## Deitada, com um pouco de inclinação para se ver a lâmina.
func _lay(s: Dictionary) -> void:
	var flat := Basis(Vector3.BACK, PI * 0.5)
	var tilt := Basis((s.f.aim_way() as Vector3), 0.30)
	s.node.global_transform = Transform3D((tilt * Basis(Vector3.UP, s.turn) * flat).scaled(Vector3.ONE * float(s.size)), s.spot)

func _home(s: Dictionary) -> void:
	s.leg = 2
	s.t = 0.0
	s.from = s.spot
	s.len = clampf((s.spot as Vector3).distance_to(s.f.chest()) / SPEED, 0.07, 0.30)

func _back(s: Dictionary) -> void:
	if is_instance_valid(s.gun):
		s.gun.visible = true
	if is_instance_valid(s.node):
		s.node.queue_free()

# ---- os outros golpes

## O rival vem de rastos: o pó que os pés dele levantam e o fio da lâmina por trás.
func pulled(att, vic) -> void:
	var way: Vector3 = (vic.position - att.position) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.05 else att.ahead()
	game.steel.gash(vic.chest() + way * 0.35, way.cross(Vector3.UP), Steel.ramp(att.skin, att.shot), 2.1, 0.20, 0.10)
	if vic.position.y < 0.3:
		game.fx.smoke(vic.position + way * 0.2 + Vector3(0, 0.15, 0), Color("e6dfd2"), 8, 0.7, 0.5, 0.5, 0.2)
	game.sound.at("zas_forte", vic.chest(), 1.0, 0.75)

## Antes da sentença: a lua dele nasce-lhe por trás.
func moonrise(f) -> void:
	var back: Vector3 = -(f.ahead() as Vector3)
	var side: Vector3 = back.cross(Vector3.UP)
	game.grand.moon(f.chest() + back * 0.9 + Vector3(0, 0.75, 0), (side * 0.6 + Vector3.UP).normalized(), side, 1.75, Steel.ramp(f.skin, f.shot),
		{"vida": 0.52, "abertura": 4.9, "grosso": 0.46, "onda": 1.0,
		"passo": func(p: Dictionary, k: float, _d: float) -> void: p.node.global_position = f.chest() + back * 0.9 + Vector3(0, 0.35 + 0.50 * smoothstep(0.0, 0.35, k), 0)})
	game.sound.at("carrega", f.chest(), 0.8, 0.7)

## A lâmina bate no chão: rochas para a frente dele.
func planted(f, much: float) -> void:
	var way: Vector3 = f.ahead()
	var at: Vector3 = f.position * Vector3(1, 0, 1) + way * 1.5
	game.grand.rocks(at, [way.rotated(Vector3.UP, 0.42), way, way.rotated(Vector3.UP, -0.42)], 1.9 * much, Steel.ramp(f.skin, f.shot),
		{"vida": 0.95, "tamanho": 0.60 * much, "pedra": game.map.rubble(), "corre": 0.08})
	game.sound.at("tabuas" if game.props.wood() else "pedras", at, 0.8 * much)
	game.quake(at, 0.35 * much)
