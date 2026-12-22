extends Node3D
## Uma asa do HÉLIO novo. Em repouso respira devagar; com a arma feita levanta-se um pouco, em guarda; e abre-se toda em
## leque, pena a pena, enquanto a ultimate carrega e dispara (RAIO SOLAR).

const GUARD := 0.30           # quanto se abre em guarda
const SPAN := 1.16            # do meio do robô à ponta da asa, vista de perto (para o enquadrar no hangar)
var axis := Vector3.FORWARD
var lift := 0.0               # quanto a asa inteira se levanta ao abrir (radianos)
var quills: Array = []        # [nó, eixo, quanto roda até abrir]
var called := false           # a ultimate chama-as: abertas até ao fim
var open := 0.0
var _clock := 0.0

func setup(values: Array) -> void:
	axis = Vector3(values[0], values[1], values[2]).normalized()
	lift = float(values[3])

func hold(quill: Node3D, values: Array) -> void:
	quills.append([quill, Vector3(values[0], values[1], values[2]).normalized(), float(values[3])])

func _process(dt: float) -> void:
	_clock += dt
	var goal: float = 1.0 if called else GUARD * float(get_parent().get_meta("deploy", 1.0))
	open = lerpf(open, goal, 1.0 - exp(-dt * (6.0 if goal > open else 2.4)))
	basis = Basis(axis, lift * open + 0.020 * sin(_clock * 1.15))
	for i in quills.size():
		(quills[i][0] as Node3D).basis = Basis(quills[i][1], quills[i][2] * open + 0.014 * sin(_clock * 1.15 - 0.45 * i))

static func of(robot: Node) -> Array:
	if robot == null or not is_instance_valid(robot):
		return []
	return ["RWing0", "RWing1"].map(func(wing): return robot.find_child(wing, true, false)).filter(func(wing): return wing != null and wing.has_method("hold"))

## Abre ou fecha as asas do robô, se as tiver; a roda do sol e, no corrompido, as labaredas do sol negro disparam a girar.
static func spread(robot: Node, on: bool, seconds: float = 2.0) -> void:
	var pair := of(robot)
	for wing in pair:
		wing.called = on
	if not on or pair.is_empty():
		return
	for part in ["RHub", "RFlames"]:
		var wheel: Node = robot.find_child(part, true, false)
		if wheel != null and wheel.has_method("whirl"):
			wheel.whirl(5.0, seconds)
