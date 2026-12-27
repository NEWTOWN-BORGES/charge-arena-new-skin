extends SceneTree
## O movimento dos robôs novos (robot_motion.gd e robot_clips.gd): o corpo em juntas (Robots._build_limbs) e o animador que
## lhes dá os movimentos de um jogo de tiros. Em todos os 24: parados ficam como foram modelados, os pés assentam no chão e
## não escorregam a andar nem a correr, a arma aponta para onde se manda, e agachar, saltar, deslizar, rebolar e escalar
## não partem o corpo. Também os gestos, a faixa de movimentos do hangar e os robôs antigos, que ficam com o andar antigo.
const Robots = preload("res://scripts/presentation/robots.gd")
const Motion = preload("res://scripts/presentation/robot_motion.gd")
const Clips = preload("res://scripts/presentation/robot_clips.gd")
const FakeView = preload("res://tests/support/fake_view.gd")
const Gait = preload("res://scripts/castle_siege/robot_gait.gd")
const DT := 1.0 / 60.0

var failures := 0
var view: Node3D

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func robot(skin: int) -> Node3D:
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, skin, Color("00caff"))
	return body

func ankle(body: Node3D, side: String) -> Vector3:
	return (body.get_node(side + "/Knee/Ankle") as Node3D).global_position

## O ponto mais baixo dos dois pés (as malhas do pé e dos dedos), no mundo. `spread`: um vértice em cada tantos.
func sole(body: Node3D) -> float:
	var low := INF
	for side in ["LegL", "LegR"]:
		for path in ["/Knee/Ankle", "/Knee/Ankle/Toe"]:
			for mesh in body.get_node(side + path).get_children():
				if mesh is MeshInstance3D and String(mesh.name) == "Robot_paint":
					low = minf(low, lowest(mesh))
	return low

var _points: Dictionary = {}

func lowest(mesh: MeshInstance3D) -> float:
	var key := mesh.mesh.get_instance_id()
	if not _points.has(key):
		var all: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var few := PackedVector3Array()
		var box: AABB = mesh.mesh.get_aabb()
		for q in all:           # só a sola: os pontos do terço de baixo
			if q.y < box.position.y + box.size.y * 0.34:
				few.append(q)
		_points[key] = few
	var out := INF
	var place: Transform3D = mesh.global_transform
	for q in (_points[key] as PackedVector3Array):
		out = minf(out, (place * q).y)
	return out

func run() -> void:
	var marks: Array = []
	for mark in Robots.NEW_ROBOTS.values():
		marks.append(mark)
	Robots.force_new = marks
	view = FakeView.new()
	root.add_child(view)
	for skin in 24:
		joints(skin)
	for skin in [0, 3, 5, 7, 9, 11, 14, 16, 20]:
		moves(skin)
	aiming()
	pointing()
	gestures()
	turning()
	corrupted_twitch()
	hangar()
	Robots.force_new = []
	old_robots()
	print("MOVIMENTO OK" if failures == 0 else "MOVIMENTO: %d falhas" % failures)
	quit(failures)

## O corpo em juntas, e a andar e a correr: o pé de apoio fica preso ao chão enquanto o corpo passa por cima dele.
func joints(skin: int) -> void:
	var who := String(Robots.cast()[skin].name)
	var body := robot(skin)
	var whole := ["Head", "Pelvis", "PadL", "PadR", "Arm/UpperL/ForeL/HandL", "Arm/UpperR", "Arm/RForearm", "LegL/Knee/Ankle/Toe", "LegR/Knee/Ankle/Toe"].all(func(path): return body.has_node(path))
	var mover = Motion.of(body)
	check(whole and mover != null and Motion.of(body) == mover, "%s: corpo em juntas, com um animador só seu" % who)
	var limb: float = -(body.get_node("LegL/Knee") as Node3D).position.y - (body.get_node("LegL/Knee/Ankle") as Node3D).position.y
	# parado
	for i in 90:
		mover.update(DT, Vector3.ZERO, true, 0.0, false, 0.0)
	check(absf(sole(body)) < 0.02, "%s: parado, assenta no chão (%.3f)" % [who, sole(body)])
	# a andar e a correr
	mover.snap = false          # a passada contínua; os estalos veem-se em the_snap()
	for pace in [0.45, 1.3]:
		var speed: float = mover.speed_at(pace)
		for i in 100:
			mover.update(DT, Vector3(0, 0, -speed), true, 0.0, false, 0.0)
		var slip := 0.0
		var under := 0.0
		var high := 0.0
		var knees := 0.0
		var planted := 0
		var steps: int = mover.steps
		var before: Array = [touching(mover, 0), touching(mover, 1)]
		for i in 90:
			mover.update(DT, Vector3(0, 0, -speed), true, 0.0, false, 0.0)
			var now: Array = [touching(mover, 0), touching(mover, 1)]
			for k in 2:
				# O sítio em que o pé assenta (o calcanhar ou os dedos) anda para trás à velocidade a que o robô avança.
				if now[k][0] == before[k][0] and maxf(now[k][1].y, before[k][1].y) < 0.004 * limb:
					slip += absf((now[k][1].z - before[k][1].z) / DT - speed) / speed
					planted += 1
				knees = maxf(knees, (body.get_node(["LegL/Knee", "LegR/Knee"][k]) as Node3D).rotation.x)
				high = maxf(high, ankle(body, ["LegL", "LegR"][k]).y - rest_ankle(mover))
			before = now
			if i % 6 == 0:
				under = minf(under, sole(body))
		var how: String = "a andar" if pace < 1.0 else "a correr"
		slip /= maxi(planted, 1)
		check(planted > 12 and slip < 0.10, "%s: %s, o pé de apoio não escorrega (%.1f%% em média, em %d imagens)" % [who, how, slip * 100.0, planted])
		check(under > -0.06 * body.scale.y and knees < 0.01 and high > (0.05 if pace < 1.0 else 0.17) * limb and mover.steps > steps,
			"%s: %s, os pés saem do chão (%.2f m) sem se enterrarem (%.3f) e o joelho só dobra para trás" % [who, how, high, under])
	mover.snap = true
	the_snap(mover, who)
	body.free()

## Onde um pé toca (ou está mais perto de tocar) no chão: [0 = calcanhar, 1 = dedos, o ponto (y = quanto está no ar)].

## A correr, a passada fica presa na pose aberta e salta para a seguinte: os membros desfazem-se só nesse instante, e voltam
## todos quando se para.
func the_snap(mover, who: String) -> void:
	var speed: float = mover.speed_at(1.4)
	for i in 60:
		mover.update(DT, Vector3(0, 0, -speed), true, 0.0, false, 0.0)
	var gone := 0
	var held := 0
	var steps: int = mover.steps
	for i in 120:
		var last: float = mover._shown
		mover.update(DT, Vector3(0, 0, -speed), true, 0.0, false, 0.0)
		if mover.smear.hidden[0] or mover.smear.hidden[1]:
			gone += 1
		if mover._shown - last < 0.06:
			held += 1
	steps = mover.steps - steps
	check(steps >= 4 and gone >= steps - 1 and gone <= steps * 6 and held > 60, "%s: a correr, %d passos em 2 s, preso na pose em %d das 120 imagens e desfeito em %d" % [who, steps, held, gone])
	for i in 60:
		mover.update(DT, Vector3.ZERO, true, 0.0, false, 0.0)
	check(not mover.smear.hidden.has(true) and not mover.smear.node.visible and mover._legs[0].visible and mover._legs[1].visible and (mover._upper[0].visible or (mover.body.get_node_or_null("Arm/UpperRTwin") != null and mover.body.get_node("Arm/UpperRTwin").visible)), "%s: ao parar, tem as pernas e os braços todos" % who)

func touching(mover, k: int) -> Array:
	var foot: Node3D = mover._feet[k]
	var toe: Vector3 = mover._hinge[k]
	var heel: Vector3 = foot.global_transform * Vector3(0, -mover._ankle, 0.055 * mover._long / 0.9)
	var tip: Vector3 = foot.global_transform * toe
	tip.y -= (mover._ankle + toe.y) * mover.body.scale.y
	return [0, heel] if heel.y < tip.y - 0.0005 else [1, tip]

func rest_ankle(mover) -> float:
	return mover._ankle * mover.body.scale.y

## Agachar, saltar, deslizar, rebolar e escalar.
func moves(skin: int) -> void:
	var who := String(Robots.cast()[skin].name)
	var body := robot(skin)
	var mover = Motion.of(body)
	var head: Node3D = body.get_node("Head")
	var run := func(frames: int, v: Vector3, grounded: bool, crouch: float, sliding: bool) -> void:
		for i in frames:
			mover.update(DT, v, grounded, crouch, sliding, 0.0)
	run.call(60, Vector3.ZERO, true, 0.0, false)
	var tall: float = head.global_position.y
	var limb: float = mover._long * body.scale.y
	run.call(60, Vector3.ZERO, true, 1.0, false)
	check(head.global_position.y < tall * 0.88 and sole(body) > -0.06, "%s: agachado, desce de %.2f para %.2f m com os pés no chão (%.3f)" % [who, tall, head.global_position.y, sole(body)])
	run.call(60, Vector3.ZERO, true, 0.0, false)
	run.call(20, Vector3(0, 4.0, 0), false, 0.0, false)
	check(sole(body) > -0.03, "%s: a subir, os pés vão com ele (%.2f m)" % [who, sole(body)])
	run.call(20, Vector3(0, -4.0, 0), false, 0.0, false)
	mover.land(0.7)
	var low := 9.0
	for i in 40:
		mover.update(DT, Vector3.ZERO, true, 0.0, false, 0.0)
		low = minf(low, head.global_position.y)
	check(low < tall - 0.03, "%s: ao aterrar, as pernas amortecem (%.2f m)" % [who, tall - low])
	run.call(40, Vector3(0, 0, -5.0), true, 0.0, true)
	check(head.global_position.y < tall - 0.5 * limb, "%s: a deslizar, vai rente ao chão (%.2f m)" % [who, head.global_position.y])
	run.call(60, Vector3.ZERO, true, 0.0, false)
	var upside := false
	var deep := INF
	for i in 34:
		mover.roll_t = i / 33.0
		mover.update(DT, Vector3(0, 0, -4.0), true, 0.0, false, 0.0)
		if body.global_transform.basis.y.y < -0.5:
			upside = true
		if i > 3:
			for part in mover._hull:      # os cantos das peças do corpo, sem contar com os que são só espetos
				deep = minf(deep, (part[0].global_transform * part[1]).y)
	mover.roll_t = -1.0
	run.call(60, Vector3.ZERO, true, 0.0, false)
	check(upside and deep > 0.0 and body.global_transform.basis.y.y > 0.9, "%s: a cambalhota dá a volta inteira por cima do chão (o meio da peça mais baixa a %.2f m) e acaba de pé" % [who, deep])
	for i in 40:
		mover.mantle_t = i / 39.0
		mover.update(DT, Vector3(0, 1.0, 0), false, 0.0, false, 0.0)
		if i == 8:
			var hand: Vector3 = (body.get_node("Arm/UpperL/ForeL/HandL") as Node3D).global_position
			check(hand.y > body.get_node("Arm/UpperL").global_position.y, "%s: a escalar, as mãos vão acima dos ombros" % who)
	mover.mantle_t = -1.0
	body.free()

## A arma feita aponta a direito para onde se manda, seja como for que o corpo se mexa; a mirar, sobe à altura dos olhos.
func aiming() -> void:
	for skin in [0, 1, 5, 9, 11, 16]:
		var who := String(Robots.cast()[skin].name)
		var body := robot(skin)
		var mover = Motion.of(body)
		var gun: Node3D = body.get_node("Gun")
		var axis: Vector3 = gun.get_meta("rig_axis")
		body.set_meta("deploy", 1.0)
		var worst := 0.0
		var ready := 0.0
		for pitch in [-0.35, 0.4, 0.0]:
			for v in [Vector3.ZERO, Vector3(0, 0, -4.0), Vector3(3.5, 0, 0), Vector3(0, 0, 3.0)]:
				for i in 40:
					mover.kick = 0.02 if i % 8 == 0 else 0.0
					mover.update(DT, v, true, 0.0, false, pitch)
				mover.kick = 0.0
				if pitch == 0.0 and v == Vector3.ZERO:
					ready = (gun.get_node("Flash") as Node3D).global_position.y
				var way: Vector3 = (gun.global_transform.basis * axis).normalized()
				worst = maxf(worst, way.angle_to(Vector3(0, sin(pitch), -cos(pitch))))
		mover.ads = 1.0
		for i in 60:
			mover.update(DT, Vector3.ZERO, true, 0.0, false, 0.0)
		var sight: float = (gun.get_node("Flash") as Node3D).global_position.y
		check(worst < 0.09, "%s: a disparar parado, a correr, de lado e de costas, a arma aponta para onde se manda (%.1f graus no pior)" % [who, rad_to_deg(worst)])
		check(sight > ready - 0.02 and sight > 0.5 * body.get_node("Head").global_position.y, "%s: a mirar, a arma sobe (%.2f para %.2f m)" % [who, ready, sight])
		var rest: Vector3 = body.get_node("Head").global_transform.basis.get_euler()
		mover.hit(Vector2(1, 0), 1.0)
		var shaken := 0.0
		for i in 12:
			mover.update(DT, Vector3.ZERO, true, 0.0, false, 0.0)
			shaken = maxf(shaken, rest.distance_to(body.get_node("Head").global_transform.basis.get_euler()))
		check(shaken > 0.05, "%s: ao levar dano, estremece" % who)
		body.free()

## A disparar, também a correr de lado, o braço da arma estica-se em frente à altura do ombro e a outra mão ampara-a (menos
## em quem a traz ocupada); sem disparar, volta a baixá-lo.
func pointing() -> void:
	var braced: Array = []
	for skin in 24:
		var who := String(Robots.cast()[skin].name)
		var body := robot(skin)
		var mover = Motion.of(body)
		var shoulder: Node3D = body.get_node("Arm/UpperR")
		var fore: Node3D = body.get_node("Arm/RForearm")
		var free: Node3D = body.get_node("Arm/UpperL/ForeL/HandL")
		var arm: float = shoulder.position.distance_to(mover._elbow)
		var far := INF
		var low := INF
		var apart := 0.0
		for i in 120:
			var since: int = i % 24
			mover.kick = maxf(0.0, 0.19 - since * 0.02)      # o recuo do jogo original
			mover.update(DT, Vector3(3.2, 0, 0), true, 0.0, false, 0.0)
			if i > 40:                                        # também no instante do tiro
				far = minf(far, shoulder.global_position.z - fore.global_position.z)
				low = minf(low, fore.global_position.y - shoulder.global_position.y)
				var barrel: Vector3 = fore.global_transform.basis * mover._barrel
				var along: float = clampf((free.global_position - fore.global_position).dot(barrel), 0.0, 0.5)
				apart = maxf(apart, free.global_position.distance_to(fore.global_position + barrel * along))
		check(far > 0.74 * arm and low > -0.60 * arm, "%s: a disparar, estica o braço em frente à altura do ombro (cotovelo %.2f m à frente e %.2f abaixo, num braço de %.2f)" % [who, far, -low, arm])
		if float(mover.style.get("brace", 0.0)) > 0.0:
			check(apart < 0.16, "%s: e a outra mão ampara a arma (%.2f m)" % [who, apart])
			braced.append(skin)
		mover.kick = 0.0
		for i in 300:
			mover.update(DT, Vector3.ZERO, true, 0.0, false, 0.0)
		check(shoulder.global_position.z - fore.global_position.z < 0.75 * arm, "%s: sem disparar, baixa-o" % who)
		body.free()
	check(braced == [0, 2, 13, 22], "disparam a duas mãos os que lhe chegam (a FAÍSCA leva a catana numa só): %s" % str(braced))

## Os gestos e as danças: acabam sozinhos, param quando se anda, e os que usam a mão direita dizem-no.
func gestures() -> void:
	var known := ["at", "hips", "chest", "head", "arm_l", "arm_r", "bend_l", "bend_r", "hand_l", "foot_l", "foot_r", "sole_l", "sole_r", "toe_l", "toe_r", "whirl"]
	var fair := true
	for name in Clips.CLIPS:
		var data: Dictionary = Clips.CLIPS[name]
		for field in data.tracks:
			var keys: Array = data.tracks[field]
			for i in range(1, keys.size()):
				fair = fair and float(keys[i][0]) > float(keys[i - 1][0])
			fair = fair and known.has(field) and is_equal_approx(float(keys[0][0]), 0.0) and float(keys[-1][0]) <= float(data.len) + 0.001
			fair = fair and (not bool(data.get("loop", false)) or field == "whirl" or not (keys[0][1] is Vector3) or (keys[0][1] as Vector3).distance_to(keys[-1][1]) < 0.02 or float(keys[-1][0]) < float(data.len))
	check(fair, "as pistas dos %d gestos estão bem formadas" % Clips.CLIPS.size())
	check(Clips.STYLES.size() == 12 and Clips.BASE.size() == 24, "cada robô tem o seu jeito")
	for skin in 24:
		for habit in Clips.style_of(skin).get("habits", []):
			if not Clips.CLIPS.has(habit):
				check(false, "a mania %s do %d não existe" % [habit, skin])
	var body := robot(0)
	var mover = Motion.of(body)
	for name in Clips.EMOTES:
		body.set_meta("deploy", 0.0)
		mover.play(name)
		check(mover.playing() and mover.wants_hand() == bool(Clips.CLIPS[name].get("hand", false)), "%s: começa" % name)
		var hand: Node3D = body.get_node("Arm/UpperL/ForeL/HandL")
		var still: Vector3 = hand.global_position
		var most := 0.0
		var deep := 0.0
		for i in int(float(Clips.CLIPS[name].len) / DT) + 4:
			mover.update(DT, Vector3.ZERO, true, 0.0, false, 0.0)
			most = maxf(most, still.distance_to(hand.global_position) + still.distance_to(body.get_node("Head").global_position) * 0.0)
			if i % 8 == 0:
				deep = minf(deep, sole(body))
		check(not mover.playing(), "%s: acaba sozinho" % name)
		check(deep > -0.07, "%s: sem se enterrar (%.3f)" % [name, deep])
	mover.play("danca_passo", true)
	for i in 400:
		mover.update(DT, Vector3.ZERO, true, 0.0, false, 0.0)
	check(mover.playing(), "uma dança repete-se enquanto a deixarem")
	for i in 40:
		mover.update(DT, Vector3(0, 0, -4.0), true, 0.0, false, 0.0)
	check(not mover.playing(), "e para assim que se anda")
	mover.play("acenar")
	for i in 40:
		mover.update(DT, Vector3(0, 0, -2.0), true, 0.0, false, 0.0)
	check(mover.playing(), "acenar pode-se fazer a andar")
	var habit := false
	mover.play("")
	for i in 1200:
		mover.update(DT, Vector3.ZERO, true, 0.0, false, 0.0)
		habit = habit or mover.playing()
	check(habit, "parado muito tempo, faz uma das suas manias")
	body.free()

## A rodar no lugar os pés ficam plantados e só depois dão um passinho, um de cada vez.
func turning() -> void:
	var holder := Node3D.new()
	view.add_child(holder)
	var body := Node3D.new()
	holder.add_child(body)
	Robots.build(view, body, 0, Color("00caff"))
	var mover = Motion.of(body)
	for i in 60:
		mover.update(DT, Vector3.ZERO, true, 0.0, false, 0.0)
	var steps: int = mover.steps
	var both := 0
	var slide := 0.0
	var was: Array = [-1.0, -1.0]
	var before: Array = [ankle(body, "LegL"), ankle(body, "LegR")]
	mover.turn_rate = 1.6
	for i in 150:
		holder.rotation.y += 1.6 * DT
		mover.update(DT, Vector3.ZERO, true, 0.0, false, 0.0)
		var now: Array = [ankle(body, "LegL"), ankle(body, "LegR")]
		var moving := 0
		for k in 2:
			var gone: float = Vector2(now[k].x - before[k].x, now[k].z - before[k].z).length() / DT
			if mover._step[k] >= 0.0:
				moving += 1
			elif i > 10 and was[k] < 0.0:
				slide = maxf(slide, gone)
		was = mover._step.duplicate()
		both += int(moving == 2)
		before = now
	check(mover.steps - steps >= 4 and both == 0, "a rodar no lugar dá passinhos, um pé de cada vez (%d)" % (mover.steps - steps))
	check(slide < 0.25, "e o pé que não dá o passo fica plantado (%.2f m/s)" % slide)
	holder.free()

## Quem perdeu a memória tem espasmos; os outros não.
func corrupted_twitch() -> void:
	seed(7)
	var shake := func(skin: int) -> float:
		var body := robot(skin)
		var mover = Motion.of(body)
		mover._next_habit = 999.0
		var most := 0.0
		var was := 0.0
		for i in 600:
			mover.update(DT, Vector3.ZERO, true, 0.0, false, 0.0)
			var now: float = (body.get_node("Head") as Node3D).rotation.z
			if i > 30:
				most = maxf(most, absf(now - was))
			was = now
		body.free()
		return most
	var well: float = shake.call(8)
	var ill: float = shake.call(19)
	check(ill > well * 4.0 and ill > 0.03, "a BATIDA NEON tem espasmos e a BATIDA não (%.3f e %.3f por imagem)" % [ill, well])

## A faixa de movimentos do hangar: um botão por movimento; todos se mostram no pedestal, a 60 e a 12 imagens por segundo, e
## ao parar o robô volta a ficar de pé no sítio.
func hangar() -> void:
	const HUD = preload("res://scripts/ui/game_hud.gd")
	const ArenaView = preload("res://scripts/presentation/arena_view.gd")
	var hud: Control = HUD.new()
	hud.font_title = ThemeDB.fallback_font      # (um HUD fora da árvore não passou pelo _ready)
	hud.viewer_column = VBoxContainer.new()
	hud.add_child(hud.viewer_column)
	hud.build_moves()
	check(hud.viewer_move_keys.size() == HUD.MOVES.size() and HUD.MOVES.size() == 17, "a faixa do hangar tem %d movimentos" % HUD.MOVES.size())
	var known := true
	for item in HUD.MOVES:
		known = known and (Clips.CLIPS.has(item[0]) or ["andar", "correr", "lado", "agachar", "saltar", "deslizar", "rebolar", "escalar", "disparar", "mirar"].has(item[0]))
		known = known and TranslationServer.get_translation_object("en").get_message(item[1]) != ""
	check(known, "todos existem e estão traduzidos")
	var stage := ArenaView.new()
	root.add_child(stage)
	for skin in [0, 20]:
		var pilot: Node3D = stage.build_player(Color("72ddc6"), 0, skin, stage)
		pilot.transform = Transform3D.IDENTITY
		hud.viewer_pilot = pilot
		var body: Node3D = pilot.get_node("Body")
		var mover = Motion.of(body)
		var high := 0.0
		var wrong: Array = []
		for item in HUD.MOVES:
			for dt in [1.0 / 60.0, 1.0 / 12.0]:
				hud.show_move(item[0])
				for i in int(4.0 / dt):
					hud.drive_viewer(mover, body, dt)
					high = maxf(high, body.position.y)
					if not body.transform.is_finite() or body.position.length() > 2.2:
						wrong.append(item[0])
						break
		hud.show_move("")
		for i in 200:
			hud.drive_viewer(mover, body, DT)
		var head: Vector3 = body.get_node("Head").global_position
		check(wrong.is_empty() and high > 0.5, "%s: todos os movimentos se mostram no pedestal (salta %.2f m) %s" % [Robots.cast()[skin].name, high, str(wrong)])
		check(Vector2(head.x, head.z).length() < 0.25 and absf(sole(body)) < 0.03, "%s: ao parar, volta a ficar de pé no sítio (a cabeça a %.2f m do meio, os pés a %.3f)" % [Robots.cast()[skin].name, Vector2(head.x, head.z).length(), sole(body)])
		pilot.free()
	stage.free()
	hud.free()

## Os robôs antigos (A15 e 15C) não têm juntas: o animador recusa-os e o Castle Siege usa o andar de sempre.
func old_robots() -> void:
	var body := robot(0)
	check(not Motion.can(body) and Motion.of(body) == null, "sem a marca, o BIT antigo não tem animador")
	body.free()
	check(Motion.of(null) == null, "e sem robô também não")
