extends RefCounted
## O porte de cada robô quando aparecem juntos (o TÁTICO e a LUTA). As proporções são as da ficha de cada um: o BROTO e o GANCHO
## são os mais baixos, o HÉLIO e o ECLIPSE os mais altos. Os pequenos crescem só um nadinha, para se verem e se apanharem bem.

const BIT_TALL := 1.874                # a medida do BIT em robot_motion.gd (_tall), a régua de todos
const BIT_HEAD := 2.0                  # e o cimo da cabeça dele, sem a antena

## A caixa da cabeça (com o que está preso a ela), no espaço do robô, à escala do modelo.
static func head_box(robot: Node3D) -> AABB:
	var head: Node3D = robot.get_node_or_null("Head")
	var box := AABB()
	if head == null:
		return box
	for node in head.get_children():
		if node is MeshInstance3D and node.mesh != null:
			var one: AABB = head.transform * node.transform * node.mesh.get_aabb()
			box = one if box.size == Vector3.ZERO else box.merge(one)
	return box

## A escala deste robô num jogo onde o BIT mede `tall`.
static func scale_for(robot: Node3D, tall: float) -> float:
	var box := head_box(robot)
	var short := clampf(1.0 - box.end.y / BIT_HEAD, 0.0, 0.5) if box.size != Vector3.ZERO else 0.0
	return tall / BIT_TALL * (1.0 + 0.35 * short)
