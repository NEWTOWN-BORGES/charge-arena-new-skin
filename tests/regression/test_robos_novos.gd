extends SceneTree
## Os robôs redesenhados que só se vestem com a sua marca de exportação (Robots.NEW_ROBOTS; aqui
## pedidas com Robots.force_new): o BROTO (tools/blender/broto_novo_jogo.py), baixinho e simpático, o
## ROSCA (rosca_novo_jogo.py), velho e quase da altura do BIT, o BIGORNA (bigorna_novo_jogo.py), forte e
## robusto, o SALVO (salvo_novo_jogo.py), o sargento baixo e largo, a BATIDA (batida_novo_jogo.py), a médica
## atenciosa, o GANCHO (gancho_novo_jogo.py), o rapaz que sonha ser capitão, a ÓRBITA (orbita_novo_jogo.py), um
## fato espacial com um robozinho lá dentro, o FAÍSCA (faisca_novo_jogo.py), o caçador ninja, o MAGNUS
## (magnus_novo_jogo.py), o vilão que já foi herói, com a sua forma verdadeira, o IMPERADOR, e o HÉLIO
## (helio_novo_jogo.py), o cavaleiro do sol, com o corrompido, o HÉLIO POENTE, e o ECLIPSE (eclipse_novo_jogo.py), o
## grande vilão. Assentam os pés no chão, têm a cara deles no ecrã, e a mão direita transforma-se em arma peça a peça; parado, o braço é uma malha só.
## (O BIT novo tem o seu teste: test_bit_novo.)
const Robots = preload("res://scripts/presentation/robots.gd")
const FakeView = preload("res://tests/support/fake_view.gd")
const ArenaView = preload("res://scripts/presentation/arena_view.gd")
const SiegeFx = preload("res://scripts/castle_siege/siege_game_fx.gd")
const AnchorShot = preload("res://scripts/presentation/anchor_shot.gd")
const StarChart = preload("res://scripts/presentation/star_chart.gd")
const Floater = preload("res://scripts/presentation/floater.gd")
const Wings = preload("res://scripts/presentation/wings.gd")
const Shards = preload("res://scripts/presentation/shards.gd")
const CASES := [
	{"skin": 3, "mark": "broto_novo", "prefix": "broton_", "old": "broto2_head", "face": "sweet", "tall": [1.4, 1.7],
		"loose": ["RShellF", "RShellT", "RRingF", "RRingT", "RRotor"],
		"paths": ["RRotor/RPalm/RFingers0/RFingers1/RFingers2", "RRingF/RPetal4", "RRingT/RPetal0", "RShellF/RFunnel2"]},
	{"skin": 6, "mark": "rosca_novo", "prefix": "roscan_", "old": "rosca13_head", "face": "grandpa", "tall": [1.8, 2.0],
		"loose": ["RShell0", "RShell1", "RShell2", "RRing", "RScrew", "RPalm"],
		"paths": ["RScrew/RBarrel5", "RScrew/RMuzzle", "RRing/RWedge0", "RPalm/RFingers0/RFingers1/RFingers2", "RPalm/RThumb"]},
	{"skin": 4, "mark": "bigorna_novo", "prefix": "bigornan_", "old": "", "face": "cabin", "tall": [1.8, 2.0],
		"loose": ["RCollar", "RHub", "RPalm"],
		"paths": ["RHub/RTine0", "RHub/RTine4", "RHub/RAuger", "RPalm/RFingers0/RFingers1/RFingers2", "RPalm/RThumb"]},
	{"skin": 1, "mark": "salvo_novo", "prefix": "salvon_", "old": "", "face": "veteran", "tall": [1.6, 1.85],
		"loose": ["RDoor", "RJacket", "RShield0", "RShield1", "RPan", "RSight", "RCharge", "RPalm"],
		"paths": ["RJacket/RTube", "RPalm/RFingers0/RFingers1/RFingers2", "RPalm/RThumb"]},
	{"skin": 8, "mark": "batida_novo", "prefix": "batidan_", "old": "batida13_head", "face": "doctor", "tall": [1.6, 1.85],
		"loose": ["RDoor0", "RDoor1", "RWrist", "RVial", "RHalf0", "RHalf1"],
		"paths": ["RHalf0/RFingersA0/RFingersA1/RFingersA2", "RHalf1/RFingersB0/RFingersB1/RFingersB2", "RHalf0/RThumb"]},
	{"skin": 2, "mark": "orbita_novo", "prefix": "orbitan_", "old": "orbita9_head", "face": "astro", "tall": [1.6, 1.8],
		"loose": ["RDoor0", "RDoor1", "RWrist", "RTube0", "RTube1", "RSight"],
		"paths": ["RWrist/RPalm/RFingers0/RFingers1/RFingers2", "RWrist/RPalm/RThumb"]},
	{"skin": 7, "mark": "faisca_novo", "prefix": "faiscan_", "old": "faisca9_head", "face": "ninja", "tall": [2.05, 2.3],
		"loose": ["RPalm"],
		"paths": ["RKatana", "RPalm/RFingers0/RFingers1/RFingers2", "RPalm/RThumb"]},
	{"skin": 11, "mark": "magnus_novo", "prefix": "magnusn_", "old": "", "face": "broken", "tall": [1.85, 2.05],
		"loose": ["RSleeve", "RTube", "RRocket", "RVent0", "RVent1", "RSight", "RPalm", "RPlate0", "RPlate3"],
		"paths": ["RSleeve/RCollar", "RPalm/RFingers0/RFingers1/RFingers2", "RPalm/RThumb"]},
	{"skin": 10, "mark": "helio_novo", "prefix": "helion_", "old": "helio7_head", "face": "hero", "tall": [2.3, 2.55],
		"loose": ["RHinge", "RRay0", "RRay7"],
		"paths": ["RHinge/RBlade0", "RHinge/RBlade1", "RHinge/RSpike", "RPalm/RFingers0/RFingers1/RFingers2", "RPalm/RThumb"]},
	{"skin": 5, "mark": "eclipse_novo", "prefix": "eclipsen_", "old": "eclipse7_head", "face": "void", "tall": [2.4, 2.75],
		"loose": ["RMoon0", "RMoon1", "RKnot", "RBeam", "RDrill/RSplinter0", "RDrill/RSplinter4"],
		"paths": ["RPalm/RFingers0/RFingers1/RFingers2", "RPalm/RThumb", "RDrill/RSplinter2", "RDrill/RSplinter3"]},
	{"skin": 9, "mark": "gancho_novo", "prefix": "ganchon_", "old": "", "face": "single", "tall": [1.35, 1.6],
		"loose": ["RCuff0", "RCuff3", "RPalm"],
		"paths": ["RPalm/RFingers0/RFingers1/RFingers2", "RPalm/RThumb"]},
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
	plating()
	siege_plating()
	pods()
	hands()
	overload()
	cuff()
	anchor()
	await suit()
	await storm()
	emperor()
	wings()
	shards()
	corrupted()
	rubro()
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

## A ultimate do BIGORNA: cada tijolo leva uma armação de aço e cristal, que desce por um cabo, do meio da
## muralha para as pontas, e é içada no fim. Enquanto ninguém a usa não custa desenho nenhum.
func plating() -> void:
	var view := ArenaView.new()
	root.add_child(view)
	var wall := func() -> void:
		for team in 2:
			for x in 3:
				view.brick_nodes.append(view.make_brick(view, {"team": team, "p": Vector2(x * 0.7 - 0.7, 3.0 - 6.0 * team), "rotation": 0.0}, -1))
		view.batch_bricks()
	Robots.force_new = []
	wall.call()
	check(view.brick_nodes[0].get_node("Plate") is MeshInstance3D and view.plate_batches.is_empty(), "sem a marca, a couraça é a de sempre")
	for brick in view.brick_nodes:
		brick.free()
	view.brick_nodes.clear()
	view.brick_instances.clear()
	Robots.force_new = ["bigorna_novo"]
	wall.call()
	var plates: Array = view.brick_nodes.map(func(b): return b.get_node("Plate"))
	var drawn := func() -> bool: return view.plate_batches.all(func(b): return b.visible)
	check(view.plate_batches.size() == 4 and not drawn.call() and plates.all(func(p): return not p.visible), "a armação, o cristal e o cabo só se desenham com a couraça")
	view.plated[0] = true
	view.crane_plating(0, true)
	var tween: Tween = view.plate_tweens[0]
	tween.pause()
	tween.custom_step(0.25)
	check(drawn.call() and plates[1].visible and plates[1].position.y > 0.0 and not plates[0].visible, "desce primeiro a do meio")
	tween.custom_step(1.0)
	check(plates.slice(0, 3).all(func(p): return p.visible and p.position.y == 0.0 and not p.get_node("Cable").visible), "pousam todas e o cabo solta-se")
	check(plates.slice(3).all(func(p): return not p.visible), "a muralha do rival fica como estava")
	view.plated[0] = false
	view.crane_plating(0, false)
	tween = view.plate_tweens[0]
	tween.pause()
	tween.custom_step(1.0)
	check(plates.all(func(p): return not p.visible) and view.plate_batches.all(func(b): return not b.visible), "no fim são içadas e deixam de se desenhar")
	view.map = {"squad": true}
	check(not view.steel_plating(), "na arena 3 contra 3, de seiscentos tijolos, fica a couraça leve")
	view.free()

class Castle extends RefCounted:
	var team := 0
	var color := Color("00caff")
	var front := Vector3.FORWARD
	var positions := PackedVector3Array()
	var alive_count := 0
	var gone := {}

	func count() -> int:
		return positions.size()

	func is_alive(i: int) -> bool:
		return not gone.has(i)

func siege_plating() -> void:
	var gfx := SiegeFx.new()
	root.add_child(gfx)
	var castle := Castle.new()
	for x in 4:
		for y in 3:
			castle.positions.append(Vector3(x * 0.92, 0.45 + y * 0.9, 0))
	castle.alive_count = castle.positions.size()
	Robots.force_new = []
	check(not gfx.siege_frames(castle, 2.0), "no Castle Siege sem a marca, ficam os cristais")
	Robots.force_new = ["bigorna_novo"]
	check(gfx.siege_frames(castle, 2.0), "com a marca, descem as armações")
	var holder: Node3D = gfx._frames[0]
	var batches: Array = holder.get_children().filter(func(n): return n is MultiMeshInstance3D)
	check(batches.size() == 2 and batches.all(func(b): return b.multimesh.instance_count == 4), "uma por ameia: quatro torres, quatro armações")
	gfx.free()

## A ultimate do SALVO: em repouso, o segundo casulo está em pé atrás do primeiro; na rajada sobe das
## costas, deita-se por cima dele com as bocas para a frente e as pontas dos mísseis saem.
func pods() -> void:
	Robots.force_new = ["salvo_novo"]
	var view := FakeView.new()
	root.add_child(view)
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, 1, Color("00caff"))
	var where := func(path: String) -> Vector3:
		for node in body.get_node(path).get_children():
			if node is MeshInstance3D:
				return body.global_transform.affine_inverse() * node.global_transform * node.mesh.get_aabb().get_center()
		return Vector3.ZERO
	var at := func(v: float) -> Array:
		body.set_meta("volley", v)
		Robots.pose_rig(body, 1.0)
		return [where.call("PodLift"), where.call("PodLift/PodFlip"), where.call("PodLift/PodFlip/PodTips2")]
	var shut: Array = at.call(0.0)
	check(shut[1].z > shut[0].z + 0.15 and shut[1].y < shut[0].y, "em repouso, o segundo casulo do SALVO está atrás do primeiro")
	var open: Array = at.call(1.0)
	check(open[1].y > open[0].y + 0.12 and absf(open[1].z - open[0].z) < 0.1, "na rajada, deita-se por cima dele")
	check(open[2].z < open[1].z - 0.05, "e os mísseis saem para a frente")
	var mouth: Vector3 = body.get_meta("pod_mouth")
	check(mouth.z < open[0].z - 0.1 and mouth.y > open[0].y and mouth.y < open[1].y, "a rajada parte das bocas dos casulos (%s)" % str(mouth))
	view.free()

## A mão direita da BATIDA está do lado certo (o polegar para a frente e para dentro) e parte-se ao meio: na
## seringa, cada metade abre para o seu lado do antebraço.
func hands() -> void:
	Robots.force_new = ["batida_novo"]
	var view := FakeView.new()
	root.add_child(view)
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, 8, Color("00caff"))
	var where := func(path: String) -> Vector3:
		for node in body.get_node("Arm/RForearm/" + path).get_children():
			if node is MeshInstance3D:
				return body.global_transform.affine_inverse() * node.global_transform * node.mesh.get_aabb().get_center()
		return Vector3.ZERO
	Robots.pose_rig(body, 0.0)
	var thumb: Vector3 = where.call("RHalf0/RThumb")
	var palm: Vector3 = (where.call("RHalf0") + where.call("RHalf1")) * 0.5
	check(thumb.z < palm.z - 0.02 and thumb.x < palm.x, "o polegar da BATIDA fica à frente e para dentro (%s)" % str(thumb - palm))
	check((where.call("RHalf0") as Vector3).distance_to(where.call("RHalf1")) < 0.06, "em mão, as duas metades estão juntas")
	Robots.pose_rig(body, 1.0)
	check((where.call("RHalf0") as Vector3).distance_to(where.call("RHalf1")) > 0.1, "na seringa, abrem para os lados e fazem as asas")
	view.free()

## A ultimate da BATIDA: o batimento do coração corre à volta dela, numa fita que fecha, com cruzes a subir.
func overload() -> void:
	var view := ArenaView.new()
	root.add_child(view)
	view.effect_limit = 200
	Robots.force_new = []
	view.surge_flash(Vector2.ZERO)
	var ribbon := func() -> Array: return view.shapes.keys().filter(func(k): return String(k).begins_with("heart"))
	check(not view.effects.is_empty() and ribbon.call().is_empty(), "sem a marca, a SOBRECARGA é a de sempre")
	var before: int = view.effects.size()
	Robots.force_new = ["batida_novo"]
	view.surge_flash(Vector2(1.0, 2.0))
	var born: Array = view.effects.slice(before)
	check(ribbon.call().size() == 1 and born.size() == 12 and born.filter(func(e): return e.has("mark")).size() == 2, "com a marca, dois anéis, o batimento, a coluna, seis cruzes e duas marcas no chão (%d)" % born.size())
	check(born.all(func(e): return Vector2(e.node.position.x - 1.0, e.node.position.z - 2.0).length() < 1.0), "à volta dela")
	var lace: Mesh = view.shapes[ribbon.call()[0]]
	var box: AABB = lace.get_aabb()
	check(box.size.y > 0.5 and box.size.y < 0.75 and absf(box.get_center().x) < 0.1 and absf(box.get_center().z) < 0.1, "a fita tem um batimento bem marcado (%s)" % str(box.size))
	check(ArenaView.heart_beat(0.42) > 0.7 and absf(ArenaView.heart_beat(0.0) - ArenaView.heart_beat(1.0)) < 0.01, "e as pontas da linha juntam-se")
	var pilot := Node3D.new()
	view.add_child(pilot)
	view.heart_aura(pilot)
	check(pilot.get_child_count() == 5, "enquanto dura, leva a fita, o aro menta e três cruzes")
	view.free()

func gancho(mark: bool) -> Node3D:
	Robots.force_new = ["gancho_novo"] if mark else []
	var view := FakeView.new()
	root.add_child(view)
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, 9, Color("00caff"))
	return body

func pose(body: Node3D, deploy: float, anchor_at: float) -> void:
	body.set_meta("deploy", deploy)
	body.set_meta("anchor", anchor_at)
	Robots.pose_rig(body, deploy)
	Robots.carry_gun(body)

## A caixa das malhas à vista por baixo de `node`, em coordenadas do corpo.
func spread(body: Node3D, node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in node.find_children("Robot_*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree():
			var one: AABB = body.global_transform.affine_inverse() * m.global_transform * m.mesh.get_aabb()
			out = one if first else out.merge(one)
			first = false
	return out

## A mão do GANCHO faz-se âncora: a mão recolhe, o canhão da manga abre-se em seis chapas, a âncora sai fechada e
## abre-se, de braços a prumo; pronta, é uma malha só, com um terço da altura dele.
func cuff() -> void:
	var body: Node3D = gancho(true)
	var gun: Node3D = body.get_node("Gun")
	var whole: Node3D = gun.get_node("RWhole")
	var plates: Array = range(6).map(func(k): return body.get_node("Arm/RForearm/RCuff%d" % k))
	var loose: Array = ["RCrown", "RShank", "RStockA", "RStockB", "RArmA", "RArmB"].map(func(n): return gun.get_node(n))
	var wide := func() -> float:
		return plates.map(func(p): return spread(body, p).get_center().distance_to(Vector3(gun.position.x, gun.position.y, spread(body, p).get_center().z))).min()
	pose(body, 0.0, 0.0)
	check(not whole.visible and loose.all(func(n): return not n.visible), "em mão, a âncora está guardada na manga")
	pose(body, 0.02, 0.0)
	var shut: float = wide.call()
	pose(body, 0.44, 0.0)
	check(not gun.get_node("RCrown").visible and gun.get_node("RArmA").visible, "a meio, a coroa ainda não chegou à boca da manga")
	pose(body, 0.6, 0.0)
	check(plates.all(func(p): return p.visible) and wide.call() > shut + 0.02, "as seis chapas abrem-se para a deixar passar")
	check(loose.all(func(n): return n.visible) and spread(body, gun).size.y < 0.3, "e ela sai fechada, com os braços ainda deitados")
	pose(body, 1.0, 0.0)
	check(whole.visible and loose.all(func(n): return not n.visible) and plates.all(func(p): return not p.visible), "pronta, é uma malha só e a manga voltou a dobrar-se")
	var open: AABB = spread(body, whole)
	check(open.size.y > 0.42 and open.size.y < 0.56, "tem um terço da altura dele (%.2f m)" % open.size.y)
	check(open.size.x > 0.25 and open.size.x < open.size.y, "com os braços a prumo e o cepo atravessado (%.2f m)" % open.size.x)
	check(open.position.y > 0.5, "e a ponta de baixo fica pela anca, longe do chão (%.2f m)" % open.position.y)
	check(absf(open.position.z - (gun.position + gun.get_node("Flash").position).z) < 0.03, "dispara pela ponta da coroa")
	body.get_parent().free()

## A ultimate do GANCHO: a âncora voa inteira, do mesmo tamanho, e volta; antes, o molinete e a roda do leme rodam.
func anchor() -> void:
	var old: Node3D = gancho(false)
	check(AnchorShot.supports(old), "o GANCHO de sempre continua a lançar a âncora")
	old.get_parent().free()
	var body: Node3D = gancho(true)
	check(AnchorShot.supports(body), "o novo também")
	pose(body, 1.0, 0.0)
	var gun: Node3D = body.get_node("Gun")
	var size: Vector3 = spread(body, gun).size
	var helm: Node3D = body.get_node("RHelm")
	var world := Node3D.new()
	root.add_child(world)
	var shot = AnchorShot.new()
	shot.chain = true
	shot.start(world, body, 0.3)
	shot.set_process(false)
	var goal := Vector3(0.0, 0.8, -8.0)
	var hits := [0, 0]
	shot.fire(goal, 0.4, 0.1, 0.4, func() -> void: hits[0] += 1, func() -> void: hits[1] += 1)
	var step := func(seconds: float) -> void:
		for i in int(round(seconds * 60.0)):
			Robots.pose_rig(body, 1.0)
			shot._process(1.0 / 60.0)
	step.call(0.15)
	check(shot.phase == "form" and gun.visible and absf(helm.rotation.z) > 0.2, "a roda do leme dá folga à amarra")
	step.call(0.35)
	check(shot.phase == "out" and not gun.visible and is_instance_valid(shot._flyer), "a voar: a âncora sai do braço")
	step.call(0.3)
	check(shot.phase == "hold" and hits[0] == 1 and shot._tip().distance_to(goal) < 0.02, "crava-se com a ponta no alvo")
	check(absf(spread(world, shot._flyer).size.y - size.y) < 0.08, "do mesmo tamanho (%.2f m)" % spread(world, shot._flyer).size.y)
	step.call(0.6)
	check(shot.phase == "unform" and hits[1] == 1 and gun.visible, "e volta ao braço")
	for i in 60:
		if not is_instance_valid(shot) or shot.is_queued_for_deletion():
			break
		Robots.pose_rig(body, 1.0)
		shot._process(1.0 / 60.0)
	check(float(body.get_meta("anchor")) == 0.0 and not bool(body.get_meta("anchor_busy")), "pronta para outra vez")
	world.free()
	body.get_parent().free()

## O fato da ÓRBITA: o robozinho vê-se através da bolha de vidro, a cabeça mexe-se lá dentro sem lhe tocar, e o anel
## de planeta gira sozinho, sem roçar nos braços.
func suit() -> void:
	Robots.force_new = ["orbita_novo"]
	var view := FakeView.new()
	root.add_child(view)
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, 2, Color("00caff"))
	var glass: MeshInstance3D = body.get_node_or_null("Robot_glass")
	check(glass != null and glass.material_override is ShaderMaterial and glass.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "a bolha é de vidro e não faz sombra")
	var head: Node3D = body.get_node("Head")
	check(head.get_node_or_null("Robot_glass") == null and head.get_node_or_null("Robot_screen") != null, "a cara é a do robozinho, por dentro do vidro")
	if glass != null:
		var points: PackedVector3Array = glass.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var top := -1.0
		for q in points:
			top = maxf(top, q.y)
		var centre := Vector3(0, top - 0.192, 0.003)
		var worst := 0.0
		for tilt in [Vector3.ZERO, Vector3(0.5, 0.0, 0.0), Vector3(-0.4, 0.0, 0.3), Vector3(0.0, 0.8, 0.0), Vector3(0.4, 0.5, -0.3)]:
			head.rotation = tilt
			for m in head.find_children("Robot_paint", "MeshInstance3D", true, false):
				for q in (m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var at: Vector3 = body.global_transform.affine_inverse() * m.global_transform * q
					if at.y > 1.36:
						worst = maxf(worst, at.distance_to(centre))
		head.rotation = Vector3.ZERO
		check(worst < 0.19, "a cabeça mexe-se sem bater no vidro (%.3f de 0.192 m)" % worst)
	var ring: Node3D = body.get_node_or_null("Pelvis/RRing")
	check(ring != null and ring.has_method("_process"), "o anel de planeta gira sozinho, à volta da bacia")
	if ring != null:
		var before := ring.basis
		ring._process(1.0)
		check(ring.basis.get_rotation_quaternion().angle_to(before.get_rotation_quaternion()) > 0.4, "e roda à volta do seu eixo")
		var reach := 0.0
		for q in (ring.find_children("Robot_paint", "MeshInstance3D", true, false)[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			reach = maxf(reach, Vector2(q.x - ring.position.x, q.z - ring.position.z).length())
		check(reach < 0.25, "sem chegar aos braços (%.3f m)" % reach)
	view.free()
	# A CHUVA DE METEOROS: o mapa do céu abre-se do tamanho pedido e apaga-se sozinho.
	var stage := Node3D.new()
	root.add_child(stage)
	var chart: MeshInstance3D = StarChart.open(stage, Vector3(0, 1.3, -4), 5.0, 0.2)
	var size: Vector3 = chart.mesh.get_aabb().size
	check(absf(size.x - 2.0) < 0.05 and size.y < 0.001 and chart.mesh.surface_get_array_len(0) < 4000, "o mapa do céu é um disco leve (%d vértices)" % chart.mesh.surface_get_array_len(0))
	await create_timer(0.36).timeout
	check(is_instance_valid(chart) and chart.scale.x > 4.5, "abre-se sobre a zona dos meteoros")
	await create_timer(0.5).timeout
	check(not is_instance_valid(chart), "e apaga-se sozinho")
	stage.free()

## O FAÍSCA: a crista e os raios são eletricidade, os seis tambores flutuam atrás dele sem nada a segurá-los, e a
## TROVOADA acende-os um a um enquanto carrega; cada raio que cai é uma batida.
func storm() -> void:
	Robots.force_new = ["faisca_novo"]
	var view := ArenaView.new()
	root.add_child(view)
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, 7, Color("00caff"))
	var crest: MeshInstance3D = body.get_node_or_null("Head/Robot_spark")
	check(crest != null and crest.material_override is ShaderMaterial and crest.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "a crista é eletricidade: anda com a cabeça e não faz sombra")
	var tail := Vector3.ZERO
	for q in (crest.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
		var at: Vector3 = body.global_transform.affine_inverse() * crest.global_transform * q
		if at.z > tail.z:
			tail = at
	check(tail.z > 0.4 and tail.y < 1.75, "vai do capuz quase até às costas (%s)" % str(tail))
	# A catana: embainhada às costas com o braço em mão; armada, na mão direita e já não nas costas.
	for want in [0.0, 1.0]:
		body.set_meta("deploy", want)
		Robots.pose_rig(body, want)
		Robots.carry_gun(body)
		var blade_out: bool = body.get_node("Gun").get_children().any(func(n): return n is Node3D and n.name != "Flash" and n.visible)
		check(body.get_node("RSheathed").visible == (want == 0.0) and blade_out == (want == 1.0), "a catana está %s" % ("na bainha" if want == 0.0 else "na mão"))
	var drums: Array = Floater.drums(body)
	var bolts: MeshInstance3D = body.get_node_or_null("RStorm/Robot_spark")
	check(drums.size() == 6 and bolts != null and bolts.visible, "seis tambores, com raios entre eles")
	check(drums.all(func(d): return not d.get_node("Robot_spark").visible), "apagados enquanto não troveja")
	var core: PackedVector3Array = (body.get_node("Robot_paint") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var near := 9.0
	for drum in drums:
		var at: Vector3 = body.global_transform.affine_inverse() * drum.global_position
		for q in core:
			near = minf(near, at.distance_to(q))
	check(near > 0.075, "nada os segura: o corpo mais perto está a %.3f m do meio de um tambor" % near)
	var rest: Array = drums.map(func(d): return d.position.y)
	var most := 0.0
	for i in 12:
		for d in drums.size():
			drums[d]._process(0.3)
			most = maxf(most, absf(drums[d].position.y - drums[d].rest.y))
	check(most > 0.008 and most < 0.02 and rest.size() == 6, "sobem e descem devagar (%.3f m)" % most)
	var group: Node3D = body.get_node("RStorm")
	group._process(0.016)
	body.position += Vector3(2, 0, 0)
	group._process(0.016)
	check(group.position.distance_to(group.rest) > 0.05 and group.position.distance_to(group.rest) < 0.0901, "atrasam-se um pouco quando ele se mexe (%.3f m)" % group.position.distance_to(group.rest))
	for i in 60:
		group._process(0.016)
	check(group.position.distance_to(group.rest) < 0.002, "e voltam ao sítio")
	var lit := func() -> int: return drums.filter(func(d): return d.lit).size()
	var seen: Array = []
	for wind in [0.001, 0.12, 0.28, 0.44, 0.6, 0.75, 1.0]:
		view.roll_drums(0, body, wind)
		seen.append(lit.call())
	check(seen == [0, 1, 2, 3, 4, 5, 6], "a TROVOADA acende-os um a um enquanto carrega (%s)" % str(seen))
	view.roll_drums(0, null, 0.0)
	check(lit.call() == 0 and view.rolling.is_empty(), "e, ao cair, batem os seis")
	await create_timer(0.6).timeout
	check(drums.all(func(d): return not d.get_node("Robot_spark").visible), "depois apagam-se")
	Floater.beat(body)
	check(drums.filter(func(d): return d.get_node("Robot_spark").visible).size() == 1, "cada raio é uma batida, num tambor de cada vez")
	view.free()

## O MAGNUS IMPERADOR, a surpresa que abre a história difícil: a forma verdadeira do MAGNUS veste-se com a marca dele,
## é o mesmo corpo (as mesmas pernas e o mesmo braço que se faz bazuca) e tem a cara, a cabeça e o tronco próprios.
func emperor() -> void:
	Robots.force_new = []
	check(String(Robots.recipe(23).key) == "cast23" and String(Robots.recipe(23).parts.legs) == "magnus10_leg", "sem a marca, o IMPERADOR é o de sempre")
	Robots.force_new = ["magnus_novo"]
	var dark: Dictionary = Robots.recipe(11)
	var sun: Dictionary = Robots.recipe(23)
	check(String(sun.key) == "cast23n" and String(sun.parts.head) == "magnuss_head" and String(sun.parts.torso) == "magnuss_torso", "com a marca, veste a versão solar")
	check(String(sun.parts.legs) == String(dark.parts.legs) and String(sun.parts.gun) == String(dark.parts.gun), "as pernas e a bazuca são as do MAGNUS: é o mesmo corpo")
	check(not bool(sun.get("hard", false)), "livre da corrupção, não tem emoções malévolas")
	var view := ArenaView.new()
	root.add_child(view)
	var tall: Array = []
	for skin in [11, 23]:
		var body := Node3D.new()
		view.add_child(body)
		Robots.build(view, body, skin, Color("00caff"))
		var seen: Array = measure(body)
		var box: AABB = seen[0]
		tall.append(box.end.y)
		check(absf(box.position.y) < 0.02 and int(seen[1]) < 90000 and box.size.x > 1.4, "%s: %.2f m de altura, %.2f de largura, %d triângulos" % [Robots.cast()[skin].name, box.end.y, box.size.x, int(seen[1])])
		check(int(Robots._face(body).get_shader_parameter("style")) == Robots.EYES.find("broken" if skin == 11 else "noble"), "e a cara é a dele")
		check(body.get_node_or_null("Arm/RForearm/RVent0") != null, "o braço que se faz bazuca vai com ele")
	check(absf(tall[0] - tall[1]) < 0.06, "são da mesma altura")
	var skins = load("res://scripts/progression/skins.gd").CATALOG
	check(skins[23].has("secret") and not String(skins[11].about).contains("Raio Solar") and not String(skins[22].about).contains("MAGNUS"), "e o hangar não estraga a surpresa")
	view.free()

## O HÉLIO e o corrompido, o HÉLIO POENTE: o mesmo corpo, cada um com as suas peças. As asas respiram em repouso,
## levantam-se em guarda e abrem-se em leque com a ultimate; no POENTE, as labaredas do sol negro andam à roda.
func wings() -> void:
	Robots.force_new = []
	check(String(Robots.recipe(21).key) == "cast21" and String(Robots.recipe(21).parts.head) == "helio7_head", "sem a marca, o HÉLIO POENTE é o de sempre")
	Robots.force_new = ["helio_novo"]
	var bright: Dictionary = Robots.recipe(10)
	var dusk: Dictionary = Robots.recipe(21)
	check(String(dusk.key) == "cast21n" and String(dusk.parts.head) == "heliop_head" and bool(dusk.hard) and not bool(bright.hard), "com a marca, o corrompido veste as peças dele")
	check(dusk.muzzle == bright.muzzle and dusk.hip == bright.hip, "é o mesmo corpo, com a mesma lâmina")
	var view := ArenaView.new()
	root.add_child(view)
	var turn := func(node: Node, times: int) -> void:
		for i in times:
			node._process(0.05)
	for skin in [10, 21]:
		var who := String(Robots.cast()[skin].name)
		var body := Node3D.new()
		view.add_child(body)
		Robots.build(view, body, skin, Color("00caff"))
		check(int(Robots._face(body).get_shader_parameter("style")) == Robots.EYES.find("hero" if skin == 10 else "dusk"), "a cara do %s é a dele" % who)
		var pair: Array = Wings.of(body)
		check(pair.size() == 2 and pair.all(func(w): return w.quills.size() == 7), "%s: duas asas, com sete penas compridas cada uma" % who)
		var tip := func() -> float:                       # até onde sobe a primeira pena
			var mesh: MeshInstance3D = body.get_node("RWing0/RQuill00/Robot_paint")
			return (body.global_transform.affine_inverse() * mesh.global_transform * mesh.mesh.get_aabb()).end.y
		body.set_meta("deploy", 0.0)
		for w in pair:
			turn.call(w, 80)
		var rest: float = tip.call()
		check(pair.all(func(w): return w.open < 0.02), "em repouso, fechadas")
		body.set_meta("deploy", 1.0)
		for w in pair:
			turn.call(w, 80)
		check(pair.all(func(w): return absf(w.open - Wings.GUARD) < 0.02), "com a arma feita, em guarda")
		view.spread_wings(0, body, true)
		view.spread_wings(0, body, true)
		for w in pair:
			turn.call(w, 80)
		var high: float = tip.call()
		check(pair.all(func(w): return w.open > 0.98) and high > rest + 0.3, "com a ultimate abrem-se em leque (%.2f para %.2f m)" % [rest, high])
		view.spread_wings(0, body, false)
		for w in pair:
			turn.call(w, 80)
		check(pair.all(func(w): return not w.called and w.open < 0.35) and view.winged.get(0) == null, "e, no fim, voltam à guarda")
		var seen: Array = measure(body)
		var box: AABB = seen[0]
		check(int(seen[1]) < 90000, "%s: %.2f m até ao cimo, %d triângulos" % [who, box.end.y, int(seen[1])])
		for turning in ["RHalo", "RHub"]:
			var circle: Node3D = body.get_node(turning)
			var was: Basis = circle.basis
			circle._process(1.0)
			check(circle.basis.is_equal_approx(was) == (turning == "RHalo" and skin == 21), "%s: %s" % [who, "a auréola partida não gira" if turning == "RHalo" and skin == 21 else "o círculo %s das costas anda à roda" % turning])
		var flames: Node3D = body.get_node_or_null("RFlames")
		check((flames != null) == (skin == 21), "o sol negro é só do corrompido")
		if flames != null:
			var before: Basis = flames.basis
			flames._process(0.5)
			check(not flames.basis.is_equal_approx(before) and absf(flames.basis.z.z - 1.0) < 0.001, "e as labaredas andam à roda dele")
			check(box.end.y > 2.45 and box.end.z > 0.55, "enorme, às costas (%.2f m de alto)" % box.end.y)
		body.free()
	view.free()

## O ECLIPSE: à volta dele nada pesa. As dez lâminas flutuam atrás dos ombros, o disco negro entre os cornos e a
## singularidade por cima da garra; quando a chama, as lâminas fazem uma coroa a girar, e com ela aberta na arena já não
## a tem na mão. A ultimate acaba na onda de choque, com as lâminas a correr na frente dela. As lascas da espada crescem
## enquanto voam do antebraço.
func shards() -> void:
	Robots.force_new = ["eclipse_novo"]
	var view := ArenaView.new()
	root.add_child(view)
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, 5, Color("00caff"))
	for path in ["RWheel", "RWheel/RRing", "Head/RDisc", "Arm/UpperL/ForeL/HandL/ROrb/ROrbit"]:
		check(body.get_node_or_null(path) != null, "o ECLIPSE tem " + path)
	var wheel: Node = Shards.of(body)
	var orb: Node3D = body.get_node("Arm/UpperL/ForeL/HandL/ROrb")
	check(wheel.blades.size() == 10, "dez lâminas a flutuar")
	for path in ["RWheel/RRing", "RCrest"]:
		var ring: Node3D = body.get_node(path)
		var was: Basis = ring.basis
		ring._process(1.0)
		check(not ring.basis.is_equal_approx(was) and ring.position.is_equal_approx(ring.get_meta("rig_rest")), "nas costas, %s anda sempre à roda no mesmo sítio" % path)
	var run := func(steps: int) -> void:
		for i in steps:
			wheel._process(0.05)
	var where := func() -> Array:                         # o ângulo de cada lâmina à volta do anel, em graus
		var out: Array = []
		for blade in wheel.blades:
			var mesh: MeshInstance3D = blade[0].get_node("Robot_paint")
			var at: Vector3 = wheel.global_transform.affine_inverse() * mesh.global_transform * mesh.mesh.get_aabb().get_center()
			out.append(fposmod(rad_to_deg(atan2(at.y, at.x)), 360.0))
		out.sort()
		return out
	var widest := func() -> float:                        # a maior falha entre duas lâminas seguidas
		var all: Array = where.call()
		var gap: float = 360.0 - all[-1] + all[0]
		for i in range(1, all.size()):
			gap = maxf(gap, all[i] - all[i - 1])
		return gap
	run.call(60)
	check(widest.call() > 100.0 and wheel.turned == 0.0, "em repouso são asas: em baixo não há nenhuma (falha de %.0f graus)" % widest.call())
	view.spread_wings(0, body, true)
	run.call(60)
	check(wheel.stage == Shards.CALLED and widest.call() < 45.0 and wheel.turned > 0.0, "a chamar a singularidade, fazem a coroa toda (falha de %.0f graus) e giram" % widest.call())
	check(orb.visible and orb.scale.x > 1.4, "e o vazio cresce por cima da garra")
	view.build_power_effects()
	var vortex: Node3D = view.power_nodes[0].get_node("Vortex")
	var rim := func() -> Color: return vortex.get_node("Rim").material_override.get_shader_parameter("tint")
	var usual: Color = rim.call()
	view.tint_vortex(vortex, body)
	check(rim.call() != usual, "a singularidade dele é violeta, como a anomalia do mapa")
	view.tint_vortex(vortex, null)
	check(rim.call() == usual, "e a dos outros é a de sempre")
	view.spread_wings(0, body, true, true)
	run.call(20)
	check(wheel.stage == Shards.THROWN and not orb.visible, "com ela aberta na arena, já não a tem na mão")
	view.effect_limit = 200
	view.shock_wave(Vector2(1.0, 2.0), [], 1)                # o núcleo larga a onda de choque
	var moving: Array = view.effects.filter(func(e): return e.get("keep", false) and Vector2(e.v.x, e.v.z).length() > ArenaView.SHOCK_SPEED)
	var walls: Array = view.effects.filter(func(e): return e.has("expand") and e.node.material_override is ShaderMaterial and e.node.material_override.shader == ArenaView.VOID_WAVE)
	check(moving.size() == 10 and walls.size() == 2, "a onda de choque sai com a muralha, o chão a estalar e as dez lâminas na frente (%d, %d)" % [moving.size(), walls.size()])
	check(moving.all(func(e): return (e.node.position - Vector3(1.0, 0.0, 2.0)).normalized().dot(e.v.normalized()) > 0.99), "cada lâmina corre para fora, a partir dele")
	run.call(4)
	check(wheel.blades.all(func(b): return not b[0].visible), "e às costas dele não fica nenhuma")
	view.spread_wings(0, body, false)
	run.call(200)
	check(wheel.blades.all(func(b): return b[0].visible and absf(b[0].scale.x - 1.0) < 0.01), "depois voltam a formar-se")
	check(wheel.stage == Shards.REST and wheel.turned == 0.0 and wheel.crown < 0.02 and orb.visible and absf(orb.scale.x - 1.0) < 0.02 and widest.call() > 100.0,
		"no fim, volta tudo ao sítio")
	sword(body)
	view.free()

## A espada do ECLIPSE sai do pulso a enroscar-se: as lascas giram à volta do antebraço, sempre para o mesmo lado, e a lâmina
## cresce da boca do pulso com a ponta primeiro, sem nunca se separar do braço.
func sword(body: Node3D) -> void:
	const LENGTHS := [0.200, 0.150, 0.146, 0.142, 0.230]
	const MOUTH := 0.026                 # a boca do pulso, à frente do pivô da broca
	var drill: Node3D = body.get_node("Arm/RForearm/RDrill")
	var pieces: Array = range(5).map(func(k): return drill.get_node("RSplinter%d" % k))
	Robots.pose_rig(body, 0.0)
	check(pieces.all(func(n): return absf(n.scale.x - 0.62) < 0.01), "no antebraço, as lascas são pequenas")
	check(drill.get_children().all(func(n): return n in pieces), "a broca não é uma peça: só leva as lascas")
	var turned := 0.0
	var backwards := 0.0
	var order: Array = []
	var gap := 0.0
	var tip := -INF
	var retreat := 0.0
	var was: Basis = drill.basis
	for i in 401:
		Robots.pose_rig(body, i / 400.0)
		var step: Quaternion = (was.inverse() * drill.basis).get_rotation_quaternion()
		var angle: float = wrapf(step.get_angle(), -PI, PI) * signf(step.get_axis().dot(Vector3(0, 0.05, 1)))
		turned += angle
		backwards = maxf(backwards, -angle)
		was = drill.basis
		# Cada lasca que já saiu começa onde acaba a de trás; a última, na boca do pulso.
		var out: Array = range(5).filter(func(k): return -(pieces[k] as Node3D).position.z > MOUTH + 0.001)
		for k in range(4, -1, -1):
			if k in out and not k in order:
				order.append(k)
		for k in out:
			var half: float = LENGTHS[k] * (pieces[k] as Node3D).scale.x / 2.0
			var root: float = -(pieces[k] as Node3D).position.z - half
			var before: float = MOUTH
			if (k - 1) in out:
				before = -(pieces[k - 1] as Node3D).position.z + LENGTHS[k - 1] * (pieces[k - 1] as Node3D).scale.x / 2.0
			gap = maxf(gap, absf(root - before))
		var now: float = -(pieces[4] as Node3D).position.z
		retreat = maxf(retreat, tip - now)
		tip = now
	check(absf(turned - 2.0 * TAU) < 0.02 and backwards < 0.001, "as lascas e a lâmina dão duas voltas, sempre para o mesmo lado (%.2f)" % (turned / TAU))
	check(order == [4, 3, 2, 1, 0], "a ponta sai primeiro e a raiz no fim (%s)" % str(order))
	check(gap < 0.025, "a lâmina sai sempre pegada ao braço (%.3f m de folga)" % gap)
	check(retreat < 0.001 and pieces.all(func(n): return absf(n.scale.x - 1.0) < 0.001), "e cresce sem recuar, até ao tamanho da espada")

## Os corrompidos que faltavam: cada um é o seu robô de origem, vestido com a marca dele, com as peças próprias, a mesma
## arma, a cara má e os acessórios que mexem sozinhos.
const CORRUPTED := [
	{"skin": 12, "mark": "salvo_novo", "prefix": "salvoz_", "more": []},
	{"skin": 13, "mark": "orbita_novo", "prefix": "orbitad_", "more": ["RHole", "Pelvis/RRing"]},
	{"skin": 14, "mark": "broto_novo", "prefix": "brotos_", "more": ["RTrap0", "RTrap1", "RTrap2"]},
	{"skin": 15, "mark": "bigorna_novo", "prefix": "bigornaf_", "more": ["RFire0", "RFire1", "RFire2"]},
	{"skin": 17, "mark": "rosca_novo", "prefix": "roscat_", "more": ["RFan", "RSaw0", "RSaw1"]},
	{"skin": 18, "mark": "faisca_novo", "prefix": "faiscat_", "more": ["RStorm/RDrum0", "RStorm/RDrum5"]},
	{"skin": 19, "mark": "batida_novo", "prefix": "batidax_", "more": []},
	{"skin": 20, "mark": "gancho_novo", "prefix": "ganchoz_", "more": ["RParrot", "RKraken0", "RKraken3", "RKraken5"]},
]

func corrupted() -> void:
	for case in CORRUPTED:
		var skin := int(case.skin)
		var who := String(Robots.cast()[skin].name)
		var origin := int(Robots.cast()[skin].base)
		Robots.force_new = [case.mark]
		var plan: Dictionary = Robots.recipe(skin)
		var source: Dictionary = Robots.recipe(origin)
		check(String(plan.key) == "cast%dn" % skin and String(plan.parts.head) == String(case.prefix) + "head" and bool(plan.hard), "com a marca do %s, o %s veste as peças dele" % [Robots.cast()[origin].name, who])
		check(plan.muzzle == source.muzzle and plan.hip == source.hip and plan.eye_style == source.eye_style, "é o mesmo corpo por baixo")
		var view := FakeView.new()
		root.add_child(view)
		var body := Node3D.new()
		view.add_child(body)
		Robots.build(view, body, skin, Color("00caff"))
		var seen: Array = measure(body)
		var box: AABB = seen[0]
		check(absf(box.position.y) < 0.02 and int(seen[1]) < 150000, "%s: assenta no chão, %.2f m, %d triângulos" % [who, box.end.y, int(seen[1])])
		check(float(Robots._face(body).get_shader_parameter("evil")) > 0.5, "a cara é a de um corrompido")
		for path in case.more:
			var node: Node3D = body.get_node_or_null(path)
			if node == null:
				check(false, "falta ao %s o nó %s" % [who, path])
				continue
			var was: Transform3D = node.transform
			node._process(0.4)
			check(not node.transform.is_equal_approx(was), "%s mexe-se sozinho" % path)
		view.free()

## O ECLIPSE RUBRO: a mesma coroa de lâminas, a foice montada na espada (sete lascas) e a ultimate cor de sangue.
func rubro() -> void:
	Robots.force_new = ["eclipse_novo"]
	var plan: Dictionary = Robots.recipe(16)
	check(String(plan.key) == "cast16n" and String(plan.parts.gun) == "eclipser_gun" and plan.muzzle.z < Robots.recipe(5).muzzle.z - 0.3, "o RUBRO veste as peças dele e chega mais longe com a foice")
	var view := ArenaView.new()
	root.add_child(view)
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, 16, Color("00caff"))
	Robots.carry_gun(body)
	var seen: Array = measure(body)
	var box: AABB = seen[0]
	check(absf(box.position.y) < 0.02 and box.end.y > 2.5 and box.size.x > 1.8 and int(seen[1]) < 90000, "é maior do que o ECLIPSE: %.2f m de alto e %.2f de largo, %d triângulos" % [box.end.y, box.size.x, int(seen[1])])
	check(Shards.of(body) != null and Shards.of(body).blades.size() == 10 and body.has_node("Arm/RForearm/RDrill/RSplinter6"), "dez lâminas a flutuar e sete lascas para a foice")
	view.build_power_effects()
	var vortex: Node3D = view.power_nodes[0].get_node("Vortex")
	view.tint_vortex(vortex, body)
	var ring: Color = vortex.get_node("Disc/Ring0").material_override.get_shader_parameter("tint")
	check(ring.r > 0.9 and ring.b < 0.4, "a singularidade dele é cor de sangue (%s)" % ring.to_html(false))
	view.effect_limit = 200
	view.void_wave(body, Vector3.ZERO, 10.0, 0.5, 3.4, 3.2)
	var walls: Array = view.effects.filter(func(e): return e.has("expand"))
	check(walls.size() == 2 and walls.all(func(e): return (e.node.material_override.get_shader_parameter("tint") as Color).b < 0.4), "e a onda de choque também")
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
		if int(Robots.cast()[i].get("base", -1)) == skin and not Robots.NEW_ROBOTS.has(i):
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
