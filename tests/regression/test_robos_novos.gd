extends SceneTree
## Os robôs redesenhados que só se vestem com a sua marca de exportação (Robots.NEW_ROBOTS; aqui
## pedidas com Robots.force_new): o BROTO (tools/blender/broto_novo_jogo.py), baixinho e simpático, e o
## ROSCA (rosca_novo_jogo.py), velho e quase da altura do BIT. Assentam os pés no chão, têm a cara deles
## no ecrã, e a mão direita transforma-se em arma peça a peça; parado, o braço é uma malha só.
## (O BIT novo tem o seu teste: test_bit_novo.)
const Robots = preload("res://scripts/presentation/robots.gd")
const FakeView = preload("res://tests/support/fake_view.gd")
const ArenaView = preload("res://scripts/presentation/arena_view.gd")
const CASES := [
	{"skin": 3, "mark": "broto_novo", "prefix": "broton_", "old": "broto2_head", "face": "sweet", "tall": [1.4, 1.7],
		"loose": ["RShellF", "RShellT", "RRingF", "RRingT", "RRotor"],
		"paths": ["RRotor/RPalm/RFingers0/RFingers1/RFingers2", "RRingF/RPetal4", "RRingT/RPetal0", "RShellF/RFunnel2"]},
	{"skin": 6, "mark": "rosca_novo", "prefix": "roscan_", "old": "rosca13_head", "face": "grandpa", "tall": [1.8, 2.0],
		"loose": ["RShell0", "RShell1", "RShell2", "RRing", "RScrew", "RPalm"],
		"paths": ["RScrew/RBarrel5", "RScrew/RMuzzle", "RRing/RWedge0", "RPalm/RFingers0/RFingers1/RFingers2", "RPalm/RThumb"]},
]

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
	for case in CASES:
		one(case)
	await sentry()
	Robots.force_new = []
	print("ROBOS_NOVOS OK" if failures == 0 else "ROBOS_NOVOS: %d falhas" % failures)
	quit(failures)

## A ultimate do ROSCA: a sentinela é uma minigun que se desdobra e cujos canos rodam a cada tiro.
func sentry() -> void:
	var view := ArenaView.new()
	root.add_child(view)
	Robots.force_new = []
	var old: Node3D = view.build_sentry(0)
	check(old.has_node("Drum/Gun/Flash") and not old.has_node("Drum/Gun/Pitch"), "sem a marca, a sentinela é a de sempre")
	Robots.force_new = ["rosca_novo"]
	var node: Node3D = view.build_sentry(0)
	for path in ["Base/Leg0/Hinge", "Base/Leg2/Hinge", "Drum/Gun/Flash", "Drum/Gun/Pitch/Rotor", "Pip0", "Pip4"]:
		check(node.has_node(path), "a sentinela nova tem " + path)
	var pitch: Node3D = node.get_node("Drum/Gun/Pitch")
	var hinge: Node3D = node.get_node("Base/Leg1/Hinge")
	check(pitch.rotation.x < -1.0 and hinge.rotation.x < -1.0, "chega dobrada: os canos para cima e as pernas recolhidas")
	await create_timer(0.9).timeout
	check(absf(pitch.rotation.x) < 0.01 and absf(hinge.rotation.x) < 0.01 and absf((node.get_node("Drum") as Node3D).position.y) < 0.01,
		"e desdobra-se: as pernas no chão e os canos em frente")
	var gun: Node3D = node.get_node("Drum/Gun")
	var rotor: Node3D = node.get_node("Drum/Gun/Pitch/Rotor")
	gun.set_meta("spin", 0.0)
	var before: float = rotor.rotation.z
	view.spin_sentry(gun, 0.05)
	check(is_equal_approx(rotor.rotation.z, before), "parada, os canos não rodam")
	gun.position.z = -0.16
	view.spin_sentry(gun, 0.05)
	check(not is_equal_approx(rotor.rotation.z, before), "a disparar, os canos rodam")
	view.free()

func one(case: Dictionary) -> void:
	var skin := int(case.skin)
	var who := String(Robots.cast()[skin].name)
	Robots.force_new = []
	check(String(Robots.recipe(skin).parts.head) == String(case.old) and String(Robots.recipe(skin).key) == "cast%d" % skin, "sem a marca, o %s é o de sempre" % who)
	Robots.force_new = [case.mark]
	var plan: Dictionary = Robots.recipe(skin)
	check(String(plan.parts.head) == String(case.prefix) + "head" and String(plan.parts.gun) == String(case.prefix) + "gun" and String(plan.key) == "cast%dn" % skin,
		"com a marca, o %s veste as peças novas com uma chave própria" % who)
	check(String(Robots.recipe(0).parts.head) == "bit2_head", "a marca do %s não mexe no BIT" % who)
	for i in range(Robots.cast().size()):
		if int(Robots.cast()[i].get("base", -1)) == skin:
			check(String(Robots.recipe(i).parts.head) == String(case.old), "a versão difícil (%d) não muda" % i)
	var screens := 0
	for item in Robots.part(String(case.prefix) + "head"):
		if String(item[1]) == "screen":
			screens += 1
	check(screens == 1, "a cabeça do %s tem um só ecrã" % who)
	for side in ["l", "r"]:
		var leg := String(case.prefix) + "leg_" + String(side)
		check(Robots.KNEES.data.has(leg) and Robots.ANKLES.data.has(leg) and Robots.TOES.data.has(leg), "as juntas da perna " + leg + " estão nas tabelas")

	var view := FakeView.new()
	root.add_child(view)
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, skin, Color("00caff"))
	for path in ["Head", "LegL/Knee/Ankle/Toe", "LegR/Knee/Ankle/Toe"] + Array(case.paths).map(func(p): return "Arm/RForearm/" + String(p)):
		check(body.get_node_or_null(path) != null, "o %s montado tem %s" % [who, path])
	check(int(Robots._face(body).get_shader_parameter("style")) == Robots.EYES.find(String(case.face)), "a cara do %s é a dele" % who)

	var fore: Node3D = body.get_node("Arm/RForearm")
	var gun: Node3D = body.get_node("Gun")
	var flash: Node3D = body.get_node("Gun/Flash")
	var loose: Array = case.loose
	var state := func(t: float) -> void:
		body.set_meta("deploy", t)
		Robots.pose_rig(body, t)
		Robots.carry_gun(body)
	var barrel := func() -> bool:
		return gun.get_children().any(func(n): return n is Node3D and n.name != "Flash" and n.visible)
	state.call(1.0)
	check(fore.get_node("RArmed").visible and not fore.get_node("RRelaxed").visible and loose.all(func(n): return not fore.get_node(n).visible) and barrel.call(),
		"armado, o braço do %s é uma malha só, com a arma de fora" % who)
	var muzzle: Vector3 = body.global_transform.affine_inverse() * flash.global_position
	check(muzzle.distance_to(plan.muzzle) < 0.02, "o clarão sai da boca da arma (%s)" % str(muzzle))
	var seen: Array = measure(body)
	var box: AABB = seen[0]
	check(absf(box.position.y) < 0.02, "os pés assentam no chão (%.3f)" % box.position.y)
	check(box.end.y > float(case.tall[0]) and box.end.y < float(case.tall[1]), "a altura do %s: %.2f m" % [who, box.end.y])
	check(int(seen[1]) < 90000, "cabe no orçamento do S23: %d triângulos" % int(seen[1]))
	state.call(0.5)
	check(loose.all(func(n): return fore.get_node(n).visible) and not fore.get_node("RArmed").visible and not fore.get_node("RRelaxed").visible,
		"a meio, as peças mexem-se uma a uma")
	if gun.has_meta("rig_show"):
		check(not barrel.call(), "a meio, a arma pronta não se vê (veem-se os canos soltos)")
	state.call(0.0)
	check(fore.get_node("RRelaxed").visible and not fore.get_node("RArmed").visible and loose.all(func(n): return not fore.get_node(n).visible),
		"em mão, o braço volta a ser uma malha só")
	var hidden: Vector3 = body.global_transform.affine_inverse() * flash.global_position
	check(hidden.distance_to(plan.muzzle) > 0.25, "e a boca desce com o antebraço (%s)" % str(hidden))
	view.free()
