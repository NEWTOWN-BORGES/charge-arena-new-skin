extends Node3D
## Uma peça que baloiça sozinha à volta da raiz (os tentáculos do GANCHO NEGRO, as plantas do BROTO SELVAGEM): um vaivém lento,
## nunca bem igual, e fica para trás quando o robô se vira ou arranca.

const LAG := 0.35             # quanto se pode atrasar (radianos)
var axis := Vector3.RIGHT
var reach := 0.1              # quanto vai para cada lado (radianos)
var pace := 1.0               # radianos por segundo
var phase := 0.0
var _clock := 0.0
var _seen := Vector3.INF
var _lean := Vector3.ZERO

func setup(values: Array) -> void:
	axis = Vector3(values[0], values[1], values[2]).normalized()
	reach = float(values[3])
	pace = float(values[4])
	phase = float(values[5])

func _process(dt: float) -> void:
	_clock += dt
	var sway: float = sin(_clock * pace + phase) * reach + sin(_clock * pace * 1.73 + phase * 2.1) * reach * 0.35
	var home: Transform3D = (get_parent() as Node3D).global_transform
	var here: Vector3 = home * position
	var pull := Vector3.ZERO
	if _seen.is_finite() and dt > 0.0:
		pull = home.basis.inverse() * ((here - _seen) / dt)
	_seen = here
	_lean = _lean.lerp((Vector3.UP.cross(pull) * -0.045).limit_length(LAG), 1.0 - exp(-dt * 5.0))
	basis = (Basis(_lean.normalized(), _lean.length()) if _lean.length() > 0.0005 else Basis.IDENTITY) * Basis(axis, sway)
