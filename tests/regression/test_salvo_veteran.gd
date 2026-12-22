extends SceneTree
## SALVO v3, o veterano: o braço direito transforma-se (mão ↔ metralhadora pesada, pista "deploy"),
## o casulo de mísseis do ombro abre na rajada (pista "volley") e fecha depois, as pernas têm
## joelho, tornozelo e dedos, e as duas paletas (verde-tropa e deserto) estão no roster e nas skins.
const Robots = preload("res://scripts/presentation/robots.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const FpsPlayer = preload("res://scripts/castle_siege/fps_player.gd")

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

func _index(name: String) -> int:
	var cast: Array = Robots.cast()
	for i in cast.size():
		if String(cast[i].get("name", "")) == name:
			return i
	return -1

func _catalog(name: String) -> Dictionary:
	for entry in Skins.CATALOG:
		if String(entry.get("name", "")) == name:
			return entry
	return {}

func run() -> void:
	# O rig: as duas pistas, a boca do casulo e as peças que se mexem.
	var rig: Dictionary = Robots.RIGS.data.get("salvo2", {})
	check(not rig.is_empty(), "rigs.json tem o rig salvo2")
	var tracks := {}
	var names := []
	for node in rig.get("nodes", []):
		tracks[String(node.get("track", rig.get("track", "deploy")))] = true
		names.append(String(node.get("name", "")))
	check(tracks.has("deploy") and tracks.has("volley"), "o rig do SALVO tem as pistas deploy (mão ↔ metralhadora) e volley (casulo)")
	for piece in ["RForearm", "RHand", "RFist", "Gun", "PodLid", "PodRack"]:
		check(names.has(piece), "o rig do SALVO tem a peça %s" % piece)
	check((rig.get("pod_mouth", []) as Array).size() == 3, "o rig do SALVO diz onde fica a boca do casulo")
	# As pernas: joelho, tornozelo e dedos nas duas.
	for leg in ["salvo2_leg_l", "salvo2_leg_r"]:
		check(Robots.KNEES.data.has(leg) and Robots.ANKLES.data.has(leg) and Robots.TOES.data.has(leg), "a perna %s tem joelho, tornozelo e dedos" % leg)
	# As paletas: verde-tropa no SALVO, deserto no BLINDADO, e o mesmo nas skins.
	var salvo := _index("SALVO")
	var blindado := _index("SALVO BLINDADO")
	check(salvo >= 0 and blindado >= 0, "o SALVO e o SALVO BLINDADO estão no roster")
	var cast: Array = Robots.cast()
	var pal_s: Dictionary = cast[salvo].get("palette", {})
	var pal_b: Dictionary = cast[blindado].get("palette", {})
	check(String(pal_s.get("shell", "")) == "76824a" and pal_s.has("rust"), "o SALVO é verde-tropa e tem ferrugem")
	check(String(pal_b.get("shell", "")) == "c4a66e" and pal_b.has("rust"), "o SALVO BLINDADO é camuflado de deserto")
	var skin_s := _catalog("SALVO")
	var skin_b := _catalog("SALVO BLINDADO")
	check(String(skin_s.get("body", "")) == "76824a" and String(skin_b.get("body", "")) == "24271f", "as skins têm as cores dos robôs novos (verde-tropa e preto-azeitona)")
	check(String(skin_s.get("weapon", "")) == "Metralhadora Pesada", "a arma do SALVO é a metralhadora pesada")
	# O BLINDADO distingue-se: o antigo, pelo néon verde e a metralhadora rotativa no braço; o corrompido novo, pelo vermelho.
	check(String(pal_b.get("glow", "")) == "4dff6a", "o néon do BLINDADO antigo é verde de visão noturna")
	check(String(skin_b.get("shot", "")) == "ff4a34" and String(skin_b.get("weapon", "")) == "Metralhadora Pesada", "o corrompido novo dispara a vermelho, com a metralhadora do SALVO")
	var add_b: Dictionary = cast[blindado].get("parts_add", {})
	check(String(add_b.get("gun", "")) == "salvox_gun" and String((add_b.get("rig_parts", {}) as Dictionary).get("salvo2_rjacket", "")) == "salvox_rjacket" and bool(add_b.get("gun_spin", false)),
		"o BLINDADO troca o cano e a camisa pela metralhadora rotativa")
	# No corpo: o casulo começa fechado, abre na rajada e fecha depois.
	var view := FakeView.new()
	root.add_child(view)
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, salvo, Color("00caff"))
	var body_tracks: Array = body.get_meta("rig_tracks", [])
	check(body.has_meta("rig") and body_tracks.has("deploy") and body_tracks.has("volley"), "o corpo do SALVO monta o rig com as duas pistas")
	check(is_zero_approx(float(body.get_meta("volley", -1.0))), "o casulo começa fechado")
	var mouth: Vector3 = body.get_meta("pod_mouth", Vector3.ZERO)
	check(mouth.x > 0.3 and mouth.y > 1.3 and mouth.z < 0.0, "a boca do casulo fica no ombro direito, virada para a frente")
	Robots.open_pod(body, 0.2)
	await create_timer(0.45).timeout
	check(float(body.get_meta("volley", 0.0)) > 0.95, "na rajada o casulo abre")
	await create_timer(0.8).timeout
	check(float(body.get_meta("volley", 1.0)) < 0.05, "depois da rajada o casulo fecha")
	# Só dispara com a metralhadora pronta (como o BIT): a meio da transformação ainda não.
	var player = FpsPlayer.new()
	player.robot = body
	player.deploy = 0.4
	check(not player.ready_to_fire(), "a meio da transformação o SALVO ainda não dispara")
	player.deploy = 1.0
	check(player.ready_to_fire(), "com a metralhadora pronta o SALVO dispara")
	player.free()
	# O BLINDADO: os seis canos vão num Rotor que roda a cada tiro e para pouco depois; o cano em
	# si não roda (recua ao longo de si, como os outros).
	var armored := Node3D.new()
	view.add_child(armored)
	Robots.build(view, armored, blindado, Color("00caff"))
	var gun: Node3D = armored.get_node_or_null("Gun")
	var rotor: Node3D = gun.get_node_or_null("Rotor") if gun != null else null
	check(rotor != null and rotor.get_child_count() > 0, "a metralhadora rotativa do BLINDADO tem os canos num Rotor")
	check(body.get_node("Gun").get_node_or_null("Rotor") == null, "o SALVO normal não tem rotor (fica a metralhadora pesada)")
	if rotor != null:
		var gun_basis: Basis = gun.transform.basis
		gun.set_meta("kick", 0.08)
		Robots.carry_gun(armored)
		var spun := false
		for i in 6:
			await process_frame
			Robots.carry_gun(armored)
			spun = spun or not rotor.transform.basis.is_equal_approx(Basis.IDENTITY)
		check(spun, "a cada tiro os canos rodam")
		check(gun.transform.basis.is_equal_approx(gun_basis), "o cano em si não roda (só o Rotor)")
		gun.set_meta("kick", 0.0)
		# Como no jogo: o cano é posto a cada frame (o passo de tempo de cada chamada é curto).
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 1400:
			await process_frame
			Robots.carry_gun(armored)
		var still: Basis = rotor.transform.basis
		await create_timer(0.1).timeout
		Robots.carry_gun(armored)
		check(rotor.transform.basis.is_equal_approx(still), "depois dos tiros os canos param")
	view.free()
	print("SALVO OK" if failures == 0 else "SALVO: %d falhas" % failures)
	quit(failures)
