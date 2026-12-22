extends Node3D
## Uma peça que flutua sem nada que a segure (os tambores do trovão do FAÍSCA novo, e os raios entre eles):
## sobe e desce devagar à volta do seu sítio e atrasa-se um pouco quando o robô se mexe. Um tambor acende-se
## quando lhe batem: a TROVOADA acende os seis, um a um, enquanto carrega, e cada raio que cai é uma batida.

var rest := Vector3.ZERO      # o sítio dela, no espaço do pai
var sway := 0.0               # quanto sobe e desce (m)
var pace := 1.0               # radianos por segundo
var phase := 0.0
var trail := 0.0              # quanto se pode atrasar (m)
var axis := Vector3.ZERO      # e se também anda à roda (a auréola do HÉLIO novo): à volta de quê
var turn := 0.0               # e a que passo (radianos por segundo)
var lit := false              # aceso, à espera do trovão
var _clock := 0.0
var _seen := Vector3.INF      # onde ficou, no mundo
var _beat: Tween

func setup(values: Array) -> void:
	rest = position
	sway = float(values[0])
	pace = float(values[1])
	phase = float(values[2])
	trail = float(values[3])
	if values.size() > 7:
		axis = Vector3(values[4], values[5], values[6]).normalized()
		turn = float(values[7])

func _process(dt: float) -> void:
	_clock += dt
	var at := rest + Vector3(0, sin(_clock * pace + phase) * sway, 0)
	if trail > 0.0:
		var home: Transform3D = (get_parent() as Node3D).global_transform
		var goal: Vector3 = home * at
		_seen = _seen.lerp(goal, 1.0 - exp(-dt * 12.0)) if _seen.is_finite() else goal
		at += (home.affine_inverse() * _seen - at).limit_length(trail)
		_seen = home * at
	position = at
	if turn != 0.0:
		basis = basis * Basis(axis, turn * dt)

## Uma batida: as peles acendem-se e o tambor salta. Com `lit` fica aceso; senão, apaga-se.
func strike() -> void:
	var skin: MeshInstance3D = get_node_or_null("Robot_spark")
	if skin == null or not is_inside_tree():
		return
	if _beat != null and _beat.is_valid():
		_beat.kill()
	skin.visible = true
	_beat = create_tween()
	_beat.tween_method(_light, 2.4, 1.1 if lit else 0.0, 0.42)
	if not lit:
		_beat.tween_callback(skin.hide)

func _light(power: float) -> void:
	charge(get_node("Robot_spark"), power)
	scale = Vector3.ONE * (1.0 + 0.14 * maxf(power - 1.1, 0.0))

## A força da eletricidade numa malha (1 é a de sempre): passa a ter um material só seu.
static func charge(mesh: MeshInstance3D, power: float) -> void:
	if not mesh.has_meta("own_spark"):
		mesh.material_override = mesh.material_override.duplicate()
		mesh.set_meta("own_spark", true)
	(mesh.material_override as ShaderMaterial).set_shader_parameter("power", power)

static func storm(robot: Node) -> Node:
	return robot.find_child("RStorm", true, false) if robot != null and is_instance_valid(robot) else null

static func drums(robot: Node) -> Array:
	var all := storm(robot)
	return all.get_children().filter(func(n): return n.has_method("strike")) if all != null else []

## A TROVOADA a carregar (`wind` de 0 a 1): os tambores acendem-se um a um e a crista cresce de luz. Com 0,
## os que estavam acesos dão a última batida.
static func roll(robot: Node, wind: float) -> void:
	var all := drums(robot)
	if all.is_empty():
		return
	for i in all.size():
		var on: bool = wind * (all.size() + 0.4) > i + 0.4
		if on != all[i].lit:
			all[i].lit = on
			all[i].strike()
	for mesh in robot.find_children("Robot_spark", "MeshInstance3D", true, false):
		if not mesh.get_parent().get_parent() == all[0].get_parent():      # a crista e os raios, não as peles
			charge(mesh, 1.0 + 0.9 * wind)

## Cada raio que cai é uma batida, num tambor de cada vez.
static func beat(robot: Node) -> void:
	var all := drums(robot)
	if all.is_empty():
		return
	var turn: int = int(robot.get_meta("drum", 0))
	robot.set_meta("drum", turn + 1)
	all[turn % all.size()].strike()
