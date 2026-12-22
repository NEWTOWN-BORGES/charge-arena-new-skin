extends Node3D
## Uma peça que gira sempre, a passo certo, à volta de um eixo seu (o anel de planeta da ÓRBITA nova).

var axis := Vector3.UP
var speed := 1.0            # radianos por segundo
var boost := 1.0

func _process(dt: float) -> void:
	basis = basis * Basis(axis, speed * boost * dt)

## Dispara a girar `times` vezes mais depressa e volta ao passo em `seconds` (a ultimate).
func whirl(times: float, seconds: float) -> void:
	var wind := create_tween()
	wind.tween_property(self, "boost", times, 0.2)
	wind.tween_property(self, "boost", 1.0, maxf(seconds, 0.1)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
