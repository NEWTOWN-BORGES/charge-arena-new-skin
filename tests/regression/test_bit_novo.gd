extends SceneTree
## O BIT novo (tools/blender/bit_novo_jogo.py, entrada "alt"."bit_novo" do roster): só veste o BIT
## com a marca de exportação "bit_novo" (aqui pedido com Robots.force_new_bit). Monta-se com as
## peças bitn_*: as pernas compridas com joelho, tornozelo e dedos, o ecrã da cara e o braço
## direito que passa de mão a canhão (rig "bitn": a mão recolhe, a tampa fecha, o cano sai e as
## aletas abrem-se). Sem a marca fica o BIT de sempre, e o BIT DE ELITE nunca muda.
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

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func run() -> void:
	Robots.force_new_bit = false
	var old: Dictionary = Robots.recipe(0)
	check(String(old.parts.head) == "bit2_head" and String(old.key) == "cast0", "sem a marca, o BIT é o de sempre")
	Robots.force_new_bit = true
	var plan: Dictionary = Robots.recipe(0)
	check(String(plan.parts.head) == "bitn_head" and String(plan.parts.arm) == "bitn_arm" and String(plan.parts.gun) == "bitn_gun",
		"com a marca, o BIT veste as peças bitn_*")
	check(String(plan.key) == "cast0n", "e tem uma chave própria (não reaproveita as malhas do BIT de sempre)")
	check(is_equal_approx((plan.hip as Vector3).y, 1.12), "as pernas compridas: a anca a 1,12 m")
	check(String(Robots.recipe(22).parts.head) == "bit2_head", "o BIT DE ELITE não muda")
	for name in ["bitn_head", "bitn_torso", "bitn_shoulders", "bitn_arm", "bitn_gun", "bitn_rforearm", "bitn_rhand",
			"bitn_rcover", "bitn_rfins", "bitn_leg_l_thigh", "bitn_leg_r_shin", "bitn_leg_l_foot", "bitn_leg_r_toe", "lo_bitn_torso"]:
		check(not Robots.part(name).is_empty(), "o kit do BIT novo tem a peça " + name)
	var screens := 0
	for item in Robots.part("bitn_head"):
		if String(item[1]) == "screen":
			screens += 1
	check(screens == 1, "a cabeça tem um só ecrã (a lente e os miolos não são «screen»)")
	check(Robots.RIGS.data.has("bitn") and Robots.KNEES.data.has("bitn_leg_l") and Robots.ANKLES.data.has("bitn_leg_l")
		and Robots.TOES.data.has("bitn_leg_r"), "o rig e as juntas das pernas estão nas tabelas")

	var view := FakeView.new()
	root.add_child(view)
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, 0, Color("00caff"))
	for path in ["Head", "Arm", "Gun", "LegL/Knee/Ankle/Toe", "LegR/Knee/Ankle/Toe", "Arm/RForearm/RHand", "Arm/RForearm/RCover", "Gun/RFins"]:
		check(body.get_node_or_null(path) != null, "o BIT novo montado tem " + path)
	check((body.get_node("LegL") as Node3D).position.is_equal_approx(Vector3(-0.14, 1.12, -0.02)), "a perna esquerda pendura-se na anca")
	check(is_equal_approx((body.get_node("LegL/Knee") as Node3D).position.y, -0.425), "o joelho a 0,425 m da anca")
	check(Robots._face(body) != null, "o ecrã da cara tem o shader dos olhos")

	var hand: Node3D = body.get_node("Arm/RForearm/RHand")
	var cover: Node3D = body.get_node("Arm/RForearm/RCover")
	var fins: Node3D = body.get_node("Gun/RFins")
	var flash: Node3D = body.get_node("Gun/Flash")
	body.set_meta("deploy", 1.0)
	Robots.pose_rig(body, 1.0)
	Robots.carry_gun(body)
	check(not hand.visible and cover.visible and fins.visible, "em canhão: sem mão, a janela fechada e as aletas abertas")
	var muzzle: Vector3 = body.global_transform.affine_inverse() * flash.global_position
	check(muzzle.distance_to(plan.muzzle) < 0.03, "o clarão sai da boca do canhão (%s)" % str(muzzle))
	body.set_meta("deploy", 0.0)
	Robots.pose_rig(body, 0.0)
	Robots.carry_gun(body)
	check(hand.visible and not cover.visible and not fins.visible, "em mão: a mão de fora, a janela aberta e as aletas escondidas")
	var retracted: Vector3 = body.global_transform.affine_inverse() * flash.global_position
	check(retracted.y < plan.muzzle.y - 0.2, "em mão, o antebraço pende e o cano recolhido desce com ele (%s)" % str(retracted))
	view.free()
	Robots.force_new_bit = false
	print("BIT_NOVO OK" if failures == 0 else "BIT_NOVO: %d falhas" % failures)
	quit(failures)
