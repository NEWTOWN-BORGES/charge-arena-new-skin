extends SceneTree
## A arma de todos os robôs: o cano vai na caixa do antebraço, que é da peça dos braços (Arm).
## Quando os braços se mexem (a correr, a celebrar, no lobby, na garagem), o cano vai com eles
## e nunca sai da caixa; o recuo do tiro só o faz deslizar para trás ao longo de si próprio.
const Robots = preload("res://scripts/presentation/robots.gd")

var failures := 0

class FakeView extends Node3D:
	var materials: Dictionary = {}
	var quality_level: int = 1
	var theme: Dictionary = {}
	func sphere(parent: Node3D, pos: Vector3, scale_value: Vector3, _color: Color, _luminous: bool = false) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.position = pos
		mi.scale = scale_value
		parent.add_child(mi)
		return mi

func _initialize() -> void: call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func run() -> void:
	var view := FakeView.new()
	root.add_child(view)
	var carried := 0
	var total: int = Robots.cast().size()
	for skin in total:
		var body := Node3D.new()
		view.add_child(body)
		Robots.build(view, body, skin, Color("00caff"))
		var arms: Node3D = body.get_node_or_null("Arm")
		var gun: Node3D = body.get_node("Gun")
		var rest: Transform3D = gun.transform
		if gun.has_meta("rig_keys"):
			# Braço que se transforma (BIT): o cano vai no antebraço; o recuo desliza-o ao longo de si, sem rodar.
			gun.set_meta("kick", 0.0)
			Robots.carry_gun(body)
			var b0: Transform3D = gun.transform
			gun.set_meta("kick", 0.1)
			Robots.carry_gun(body)
			var sl: Vector3 = gun.transform.origin - b0.origin
			check(absf(sl.length() - 0.1) < 0.01 and gun.transform.basis.is_equal_approx(b0.basis), "robô %d: o canhão do braço recua ao longo de si" % skin)
			carried += 1
			body.free()
			continue
		if arms == null or not gun.has_meta("arm_rest"):
			# Sem caixa nos braços: o cano fica no ombro, só desliza no recuo.
			gun.set_meta("kick", 0.1)
			Robots.carry_gun(body)
			check(gun.transform.basis.is_equal_approx(rest.basis) and gun.position.distance_to(rest.origin + Vector3(0, 0, 0.1)) < 0.001, "robô %d: o cano fica no ombro e desliza" % skin)
			body.free()
			continue
		carried += 1
		# Os braços balançam e rodam: o cano vai com eles, sempre no mesmo sítio da caixa.
		arms.rotation = Vector3(0.6, 0.0, 0.2)
		gun.set_meta("kick", 0.0)
		Robots.carry_gun(body)
		var rel: Transform3D = arms.transform.affine_inverse() * gun.transform
		var held: Transform3D = gun.get_meta("arm_rest")
		check(rel.origin.distance_to(held.origin) < 0.001 and rel.basis.is_equal_approx(held.basis), "robô %d: o cano vai com os braços" % skin)
		# Recuo: desliza para trás ao longo do próprio cano, sem rodar.
		var before: Transform3D = gun.transform
		gun.set_meta("kick", 0.12)
		Robots.carry_gun(body)
		var slide: Vector3 = gun.transform.origin - before.origin
		check(absf(slide.length() - 0.12) < 0.001 and slide.normalized().dot(before.basis.z.normalized()) > 0.999 and gun.transform.basis.is_equal_approx(before.basis), "robô %d: o recuo desliza o cano para trás" % skin)
		# De volta ao repouso: o cano está onde o robô o montou.
		arms.rotation = Vector3.ZERO
		gun.set_meta("kick", 0.0)
		Robots.carry_gun(body)
		check(gun.transform.origin.distance_to(rest.origin) < 0.001, "robô %d: em repouso, o cano está no sítio" % skin)
		body.free()
	check(carried >= total / 2, "a maior parte dos robôs segura a arma com os braços (%d de %d)" % [carried, total])
	print("ARMA OK: %d de %d robôs com o cano nos braços" % [carried, total])
	view.free()
	quit(failures)
