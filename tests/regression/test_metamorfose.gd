extends SceneTree
## A transformação no hangar (scripts/presentation/metamorfose.gd): o botão só aparece em quem a tem; o corpo troca peça a peça, dos pés
## à cabeça, com os adereços no fim; no clarão o hangar dá lugar ao mundo da forma; e tudo volta exatamente ao que era.

const Robots = preload("res://scripts/presentation/robots.gd")
var failures := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, what: String) -> void:
	print("PASS: " if ok else "FAIL: ", what)
	if not ok:
		failures += 1

func parts(robot: Node3D) -> Array:
	return robot.get_node("Body").find_children("*", "MeshInstance3D", true, false).filter(func(n): return n.name != "Flash" and n.mesh != null)

func shape_of(robot: Node3D) -> Array:
	return parts(robot).map(func(n): return [n.transform, n.layers, n.material_overlay])

## Quantas peças do corpo se veem (layers a 0 é escondida).
func shown(robot: Node3D) -> int:
	return parts(robot).filter(func(n): return n.layers != 0).size()

func play(hud, seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		if hud.viewer_form == null:
			return
		hud.animate_viewer(1.0 / 60.0)

func run() -> void:
	Robots.force_new = Robots.NEW_ROBOTS.values()
	root.size = Vector2i(1080, 2340)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 4: await process_frame
	var hud = game.hud
	game.skins.unlock_all = true
	hud.open_skins()
	hud.set_process(false)                       # o tempo daqui é o do teste
	for who in 12:
		hud.open_skin_detail(who)
		check(hud.hangar_keys.forma.visible == (who in Robots.AWAKE), "%s: o botão de transformar %s" % [hud.Skins.CATALOG[who].name, "está lá" if who in Robots.AWAKE else "ainda não aparece"])
	for who: int in Robots.AWAKE:
		hud.open_skin_detail(who)
		var gone := Time.get_ticks_msec() + 9000
		while hud.viewer_near.values().has(null) and Time.get_ticks_msec() < gone:
			hud.collect_neighbours()
			await process_frame
		var called: String = hud.Skins.CATALOG[who].name
		var normal: Node3D = hud.viewer_pilot
		play(hud, 0.2)
		var before := shape_of(normal)
		var name_was: String = hud.hangar_name.text
		var light: Color = hud.viewer_set.env.ambient_light_color
		hud.hangar_keys.forma.pressed.emit()
		var form = hud.viewer_form
		check(form != null and form.state == "vai" and hud.hangar_keys.forma.chosen, called + ": o botão começa a transformação")
		var whole := parts(form.fresh).size()
		check(shown(form.fresh) == 0 and shown(normal) == parts(normal).size(), called + ": ao princípio só se vê o corpo de sempre")
		# Peça a peça: a cada bocado há mais do novo e menos do velho, e os pés vão à frente da cabeça.
		var steps: Array = []
		var feet := -1.0
		var head := -1.0
		while form.state == "vai" and form.t < float(form._scene.auge) - 0.02:
			hud.animate_viewer(1.0 / 60.0)
			steps.append([shown(form.fresh), shown(normal)])
			for g in form._news:
				if g.pecas[0][0].layers != 0:
					if g.faixa == 0 and feet < 0.0: feet = form.t
					if g.faixa == 7 and head < 0.0: head = form.t
		var grows := range(1, steps.size()).all(func(k): return steps[k][0] >= steps[k - 1][0] and steps[k][1] <= steps[k - 1][1])
		var stages := {}
		for one in steps: stages[one[0]] = true
		check(grows and stages.size() >= 12, called + ": troca peça a peça (%d momentos diferentes)" % stages.size())
		check(feet > 0.0 and head > feet + 0.6, called + ": dos pés (%.2f s) à cabeça (%.2f s)" % [feet, head])
		check(steps[-1][0] == whole and steps[-1][1] == 0, called + ": antes do clarão já está todo mudado (%d de %d peças)" % [steps[-1][0], whole])
		check(hud.viewer_set.visible and not form.stage.open, called + ": até aí continua no sítio dele")
		play(hud, 0.1)
		check(form.stage.open and form.stage.visible and not hud.viewer_set.visible, called + ": no clarão entra o mundo da forma")
		check(form.stage.find_children("*", "MeshInstance3D", true, false).size() >= 6, called + ": com céu, terra e o que lá nasce")
		check(hud.hangar_name.text != name_was and game.music.track == "form_%d" % who, called + ": com o nome (%s) e a música dela" % hud.hangar_name.text)
		play(hud, 2.0)
		check(form.state == "esta" and hud.viewer_pilot == form.fresh and not normal.visible, called + ": fica transformado")
		check(parts(form.fresh).all(func(n): return n.layers != 0 and n.material_overlay == null), called + ": sem brilhos esquecidos nas peças")
		var seen: Rect2 = hud.viewer_goal()
		var top: Vector2 = hud.viewer_camera.unproject_position(Vector3(0, hud.viewer_tall, 0))
		var low: Vector2 = hud.viewer_camera.unproject_position(Vector3.ZERO)
		check(top.y > 0.0 and low.y > top.y and low.y < hud.viewer_camera.get_viewport().get_visible_rect().size.y, called + ": cabe no ecrã (%d a %d)" % [top.y, low.y])
		# Um movimento da ficha também se vê no corpo novo.
		hud.show_move("run")
		play(hud, 0.3)
		check(hud.viewer_form == form, called + ": os movimentos também se veem transformado")
		hud.show_move("")
		play(hud, 0.3)
		# E volta atrás.
		hud.hangar_keys.forma.pressed.emit()
		check(form.state == "volta", called + ": o mesmo botão volta atrás")
		play(hud, 1.2)
		check(hud.viewer_form == null and hud.viewer_pilot == normal and normal.visible and hud.viewer_set.visible, called + ": volta o corpo e volta o sítio")
		var after := shape_of(normal)
		check(after.size() == before.size() and range(after.size()).all(func(k): return after[k][0].is_equal_approx(before[k][0]) and after[k][1] == before[k][1] and after[k][2] == before[k][2]), called + ": com as peças exatamente onde estavam")
		check(hud.hangar_name.text == name_was and hud.viewer_set.env.ambient_light_color == light and game.music.track == "skin_%d" % who, called + ": e o nome, a luz e a música")
		await process_frame
		# A meio da cena, outro toque salta para o fim; e mudar de robô larga-a sem deixar nada.
		hud.toggle_form()
		play(hud, 0.5)
		hud.toggle_form()
		play(hud, 0.1)
		check(hud.viewer_form.stage.open and shown(hud.viewer_form.fresh) == whole, called + ": um toque a meio salta para o fim")
		hud.open_skin_detail(0)
		await process_frame
		check(hud.viewer_form == null and hud.viewer_set.visible and hud.viewer.get_children().all(func(n): return not n is ColorRect or n.color.a == 0.0 or n.name != "Clarao"), called + ": mudar de robô larga a transformação")
		check(hud.viewer_stage.find_children("Metamorfose*", "", false, false).all(func(n): return n.is_queued_for_deletion()), called + ": e não fica nada dela no palco")
	hud.open_skin_detail(3)
	hud.toggle_form()
	play(hud, 3.4)
	hud.close_skins()
	await process_frame
	check(hud.viewer_form == null and not game.music.track.begins_with("form_"), "fechar o hangar larga a transformação e a música dela")
	print("RESULT: ", "OK" if failures == 0 else "%d falhas" % failures)
	quit(1 if failures else 0)
