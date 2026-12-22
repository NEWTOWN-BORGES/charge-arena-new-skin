extends Node3D
## O mínimo que robots.gd pede a quem o chama, para montar um robô num teste sem ecrã.
var materials: Dictionary = {}
var quality_level: int = 1
var theme: Dictionary = {}

func sphere(parent: Node3D, pos: Vector3, scale_value: Vector3, _color: Color, _luminous: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.position = pos
	mi.scale = scale_value
	parent.add_child(mi)
	return mi
