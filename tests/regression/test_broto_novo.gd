extends SceneTree
## O BROTO novo (tools/blender/broto_novo_jogo.py, entrada "alt"."broto_novo" do roster): só veste o
## BROTO com a marca de exportação "broto_novo" (aqui pedida com Robots.force_new). É baixinho, assenta
## os pés no chão, tem a cara simpática no ecrã e a mão direita transforma-se em semeador peça a peça
## (rig "broton"); parado, o braço é uma malha só.
const Robots = preload("res://scripts/presentation/robots.gd")
const FakeView = preload("res://tests/support/fake_view.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

## A caixa e os triângulos do que se vê do robô.
func measure(body: Node3D) -> Array:
	var box := AABB()
	var triangles := 0
	for node in body.find_children("*", "MeshInstance3D", true, false):
		if node.is_visible_in_tree() and String(node.name).begins_with("Robot_") and node.mesh != null:
			var one: AABB = body.global_transform.affine_inverse() * node.global_transform * node.mesh.get_aabb()
			box = one if triangles == 0 else box.merge(one)
			triangles += node.mesh.surface_get_array_index_len(0) / 3
	return [box, triangles]

func run() -> void:
	Robots.force_new = []
	check(String(Robots.recipe(3).parts.head) == "broto2_head" and String(Robots.recipe(3).key) == "cast3", "sem a marca, o BROTO é o de sempre")
	Robots.force_new = ["broto_novo"]
	var plan: Dictionary = Robots.recipe(3)
	check(String(plan.parts.head) == "broton_head" and String(plan.parts.gun) == "broton_gun" and String(plan.key) == "cast3n",
		"com a marca, o BROTO veste as peças broton_* com uma chave própria")
	check(String(Robots.recipe(0).parts.head) == "bit2_head", "a marca do BROTO não mexe no BIT")
	for i in range(Robots.cast().size()):
		if int(Robots.cast()[i].get("base", -1)) == 3:
			check(String(Robots.recipe(i).parts.head) == "broto2_head", "o BROTO difícil (%d) não muda" % i)
	var screens := 0
	for item in Robots.part("broton_head"):
		if String(item[1]) == "screen":
			screens += 1
	check(screens == 1, "a cabeça tem um só ecrã")
	for side in ["l", "r"]:
		var leg := "broton_leg_" + String(side)
		check(Robots.KNEES.data.has(leg) and Robots.ANKLES.data.has(leg) and Robots.TOES.data.has(leg), "as juntas da perna " + leg + " estão nas tabelas")

	var view := FakeView.new()
	root.add_child(view)
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, 3, Color("00caff"))
	for path in ["Head", "LegL/Knee/Ankle/Toe", "LegR/Knee/Ankle/Toe", "Arm/RForearm/RRotor/RPalm/RFingers0/RFingers1/RFingers2",
			"Arm/RForearm/RRingF/RPetal4", "Arm/RForearm/RRingT/RPetal0", "Arm/RForearm/RShellF/RFunnel2"]:
		check(body.get_node_or_null(path) != null, "o BROTO montado tem " + path)
	check(int(Robots._face(body).get_shader_parameter("style")) == Robots.EYES.find("sweet"), "a cara é a simpática")

	var fore: Node3D = body.get_node("Arm/RForearm")
	var flash: Node3D = body.get_node("Gun/Flash")
	var loose: Array = ["RShellF", "RShellT", "RRingF", "RRingT", "RRotor"]
	var state := func(t: float) -> void:
		body.set_meta("deploy", t)
		Robots.pose_rig(body, t)
		Robots.carry_gun(body)
	state.call(1.0)
	check(fore.get_node("RArmed").visible and not fore.get_node("RRelaxed").visible and loose.all(func(n): return not fore.get_node(n).visible),
		"armado, o braço é uma malha só")
	var muzzle: Vector3 = body.global_transform.affine_inverse() * flash.global_position
	check(muzzle.distance_to(plan.muzzle) < 0.02, "o clarão sai da boca do semeador (%s)" % str(muzzle))
	var seen: Array = measure(body)
	check(absf((seen[0] as AABB).position.y) < 0.02, "os pés assentam no chão (%.3f)" % (seen[0] as AABB).position.y)
	check((seen[0] as AABB).end.y < 1.7, "é baixinho: %.2f m até à ponta do rebento" % (seen[0] as AABB).end.y)
	check(int(seen[1]) < 90000, "cabe no orçamento do S23: %d triângulos" % int(seen[1]))
	state.call(0.5)
	check(loose.all(func(n): return fore.get_node(n).visible) and not fore.get_node("RArmed").visible and not fore.get_node("RRelaxed").visible,
		"a meio, as peças mexem-se uma a uma")
	state.call(0.0)
	check(fore.get_node("RRelaxed").visible and not fore.get_node("RArmed").visible and loose.all(func(n): return not fore.get_node(n).visible),
		"em mão, o braço volta a ser uma malha só")
	var hidden: Vector3 = body.global_transform.affine_inverse() * flash.global_position
	check(hidden.distance_to(plan.muzzle) > 0.25, "e o cano fica recolhido no antebraço (%s)" % str(hidden))
	view.free()
	Robots.force_new = []
	print("BROTO_NOVO OK" if failures == 0 else "BROTO_NOVO: %d falhas" % failures)
	quit(failures)
