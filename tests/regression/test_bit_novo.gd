extends SceneTree
## O BIT novo, o estudante de engenharia (tools/blender/bit_estudante.py e bit_estudante_jogo.py, entrada
## "alt"."bit_novo" do roster), e o BIT DE ELITE (bit_elite.py, versoes_jogo.py). Só se vestem com a marca de exportação
## "bit_novo" (aqui pedida com Robots.force_new_bit); sem ela fica o BIT de sempre. A mão direita recolhe e o antebraço
## abre-se em quatro folhas para o canhão crescer em dois lanços; parado, é uma malha só. O de elite tem mais uma bobina
## no canhão, o escudo de luz no braço e as asas de luz, que se abrem com a ultimate.
const Robots = preload("res://scripts/presentation/robots.gd")
const FakeView = preload("res://tests/support/fake_view.gd")
const ArenaView = preload("res://scripts/presentation/arena_view.gd")
const Wings = preload("res://scripts/presentation/wings.gd")
const LOOSE := ["RLeaf0", "RLeaf3", "RStage0", "RStage1", "RMouth", "RSight", "RPalm", "RCoil0", "RCoil2"]

var failures := 0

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
	check(String(Robots.recipe(22).parts.head) == "bit2_head", "e o BIT DE ELITE também")
	Robots.force_new_bit = true
	check(String(Robots.recipe(1).parts.head) == "salvo2_head" or not String(Robots.recipe(1).parts.head).begins_with("salvon"), "a marca do BIT não mexe nos outros")
	for one in [[0, "bitn_", 1.95, 2.25, 90000], [22, "bite_", 1.95, 2.25, 100000]]:
		dress(one[0], one[1], one[2], one[3], one[4])
	elite()
	Robots.force_new_bit = false
	print("BIT_NOVO OK" if failures == 0 else "BIT_NOVO: %d falhas" % failures)
	quit(failures)

func dress(skin: int, prefix: String, low: float, high: float, budget: int) -> void:
	var who := String(Robots.cast()[skin].name)
	var plan: Dictionary = Robots.recipe(skin)
	check(String(plan.parts.head) == prefix + "head" and String(plan.key) == "cast%dn" % skin, "com a marca, o %s veste as peças novas com uma chave própria" % who)
	for name in ["head", "torso", "pelvis", "pad_l", "upper_l", "fore_l", "hand_l", "upper_r", "gun", "rforearm", "relaxed", "armed", "leg_l_thigh", "leg_r_shin", "leg_l_foot", "leg_r_toe"]:
		if Robots.part(prefix + name).is_empty():
			check(false, "falta a peça " + prefix + name)
	var screens: int = Robots.part(prefix + "head").filter(func(item): return String(item[1]) == "screen").size()
	check(screens == 1, "a cabeça tem um só ecrã")
	check(Robots.KNEES.data.has(prefix + "leg_l") and Robots.ANKLES.data.has(prefix + "leg_l") and Robots.TOES.data.has(prefix + "leg_r"), "as juntas das pernas estão nas tabelas")
	var view := FakeView.new()
	root.add_child(view)
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, skin, Color("00caff"))
	for path in ["Head", "Pelvis", "PadL", "PadR", "Gun", "LegL/Knee/Ankle/Toe", "LegR/Knee/Ankle/Toe", "Arm/UpperR", "Arm/UpperL/ForeL/HandL", "RFan", "RJet0", "RJet1",
			"Arm/RForearm/RPalm/RThumb", "Arm/RForearm/RPalm/RFingers0/RFingers1/RFingers2"] + LOOSE.map(func(n): return "Arm/RForearm/" + n):
		check(body.get_node_or_null(path) != null, "o %s montado tem %s" % [who, path])
	check(Robots._face(body) != null, "o ecrã da cara tem o shader dos olhos")
	var fore: Node3D = body.get_node("Arm/RForearm")
	var flash: Node3D = body.get_node("Gun/Flash")
	var pose := func(t: float) -> void:
		body.set_meta("deploy", t)
		Robots.pose_rig(body, t)
		Robots.carry_gun(body)
	var loose := func(on: bool) -> bool: return LOOSE.all(func(n): return fore.get_node(n).visible == on)
	pose.call(1.0)
	check(fore.get_node("RArmed").visible and not fore.get_node("RRelaxed").visible and loose.call(false), "armado, o braço é uma malha só")
	var muzzle: Vector3 = body.global_transform.affine_inverse() * flash.global_position
	check(muzzle.distance_to(plan.muzzle) < 0.02, "o clarão sai da boca do canhão (%s)" % str(muzzle))
	var box := AABB()
	var triangles := 0
	var tip := INF
	for node in body.find_children("Robot_*", "MeshInstance3D", true, false):
		if node.is_visible_in_tree() and node.mesh != null:
			var one: AABB = body.global_transform.affine_inverse() * node.global_transform * node.mesh.get_aabb()
			box = one if triangles == 0 else box.merge(one)
			triangles += node.mesh.surface_get_array_index_len(0) / 3
			if body.get_node("Gun").is_ancestor_of(node):
				tip = minf(tip, one.position.z)
	check(absf(tip - muzzle.z) < 0.02, "e a boca do canhão está mesmo ali (%.3f)" % tip)
	check(absf(box.position.y) < 0.02 and box.end.y > low and box.end.y < high, "assenta no chão e tem %.2f m" % box.end.y)
	check(triangles < budget, "cabe no orçamento do S23: %d triângulos" % triangles)
	pose.call(0.5)
	check(not fore.get_node("RArmed").visible and not fore.get_node("RRelaxed").visible and fore.get_node("RLeaf0").visible and fore.get_node("RStage0").visible, "a meio, as peças mexem-se uma a uma")
	pose.call(0.0)
	check(fore.get_node("RRelaxed").visible and not fore.get_node("RArmed").visible and loose.call(false), "em mão, volta a ser uma malha só")
	var down: Vector3 = body.global_transform.affine_inverse() * flash.global_position
	check(down.y < plan.muzzle.y - 0.2, "e a boca desce com o antebraço (%s)" % str(down))
	view.free()

## O BIT DE ELITE não é um corrompido: a cara é a do BIT. As asas respiram, ficam em guarda e abrem-se com a ultimate.
func elite() -> void:
	var view := ArenaView.new()
	root.add_child(view)
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, 22, Color("00caff"))
	check(body.get_node_or_null("Arm/RForearm/RCoil3") != null, "o canhão do BIT DE ELITE tem mais uma bobina")
	check(float(Robots._face(body).get_shader_parameter("evil")) < 0.5, "e não faz caras malévolas: ninguém o corrompeu")
	var pair: Array = Wings.of(body)
	check(pair.size() == 2 and pair.all(func(w): return w.quills.size() == 7), "duas asas de luz, com sete lâminas cada uma")
	var high := func() -> float:
		var out := 0.0
		for mesh in body.find_children("Robot_*", "MeshInstance3D", true, false):
			if String(mesh.get_parent().name).begins_with("RQuill"):
				out = maxf(out, (body.global_transform.affine_inverse() * mesh.global_transform * mesh.mesh.get_aabb()).end.y)
		return out
	var turn := func() -> void:
		for w in pair:
			for i in 80:
				w._process(0.05)
	body.set_meta("deploy", 0.0)
	turn.call()
	var rest: float = high.call()
	view.spread_wings(0, body, true)
	turn.call()
	check(pair.all(func(w): return w.open > 0.98) and high.call() > rest + 0.3, "abrem-se em leque com a ultimate (%.2f para %.2f m)" % [rest, high.call()])
	view.spread_wings(0, body, false)
	turn.call()
	check(pair.all(func(w): return not w.called and w.open < 0.05), "e fecham-se no fim")
	view.free()
