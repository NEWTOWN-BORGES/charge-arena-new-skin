extends SceneTree
## HÉLIO v4, o cavaleiro do sol (tools/blender/helio_knight.py): alto, com as asas de penas e o
## disco de sol atrás do elmo, sem peça a girar e sem a bainha; a mão direita transforma-se na
## Espada Solar (rig "helio7": a mão dobra-se, a lâmina sai em três troços e os raios da guarda
## abrem). O HÉLIO POENTE veste o sol poente, a auréola partida e a Lança do Poente (rig "helio7x").
const Robots = preload("res://scripts/presentation/robots.gd")
const Skins = preload("res://scripts/progression/skins.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func bounds(part: String, role: String = "") -> AABB:
	# As peças estão modeladas no lugar, no espaço do corpo: a caixa das malhas é a da peça.
	var box := AABB()
	var first := true
	for item in Robots.part(part):
		if role != "" and String(item[1]) != role:
			continue
		var b: AABB = (item[0] as Mesh).get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

func entry(name: String) -> Dictionary:
	var roster: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/robots/roster.json"))
	for e in roster.cast:
		if String(e.name) == name:
			return e
	return {}

func node_names(rig: Dictionary) -> Array:
	var names := []
	for node in rig.get("nodes", []):
		names.append(String(node.get("name", "")))
	return names

func run() -> void:
	# O roster: as peças novas, a anca alta e nenhuma peça a girar.
	var helio := entry("HÉLIO")
	var parts: Dictionary = helio.get("parts", {})
	check(String(parts.get("head", "")) == "helio7_head" and String(parts.get("arm", "")) == "helio7_arm" and String(parts.get("gun", "")) == "helio7_gun", "o HÉLIO veste as peças helio7_*")
	check(String(parts.get("back", "")) == "helio7_wings", "as asas de penas vão às costas")
	check(String(parts.get("spin", "")) == "", "o HÉLIO não tem peça a girar")
	check(is_equal_approx(float(helio.hip[1]), 0.9), "a anca fica a 0,9 m (pernas compridas)")
	var add: Dictionary = entry("HÉLIO POENTE").get("parts_add", {})
	check(String(add.get("arm", "")) == "helio7x_arm" and String(add.get("gun", "")) == "helio7x_gun", "o POENTE tem o braço e a lança dele")
	check(String(add.get("extra", "")) == "helio7x_extra" and String(add.get("hat", "")) == "helio7x_hat" and String(add.get("torso", "")) == "helio7x_torso", "o POENTE veste o sol poente, o chapéu e o tronco dele")
	# O corpo: alto, asas abertas, disco atrás do elmo, sem a bainha.
	var head := bounds("helio7_head")
	check(head.end.y > 2.0, "o elmo chega aos %.2f m" % head.end.y)
	var wings := bounds("helio7_wings")
	check(wings.size.x > 1.6, "as asas abrem %.2f m de ponta a ponta" % wings.size.x)
	var torso := bounds("helio7_torso")
	check(torso.end.z > 0.4 and torso.end.y > 2.1, "o disco de sol fica atrás do elmo (z = %.2f, topo %.2f m)" % [torso.end.z, torso.end.y])
	check(torso.position.y > 0.7, "sem a bainha: o tronco acaba nas abas (y = %.2f)" % torso.position.y)
	check(bounds("helio7x_torso").end.z < 0.4, "o tronco do POENTE não tem o disco de marfim")
	check(bounds("helio7x_extra").end.z > 0.55, "o sol poente fica atrás das asas (z = %.2f)" % bounds("helio7x_extra").end.z)
	check(bounds("helio7x_hat", "glow").end.y > 2.1, "a auréola partida acende-se por cima do elmo")
	check(not bounds("helio7x_arm").is_equal_approx(bounds("helio7_arm")), "o POENTE tem a rodela do poente, não o escudo do HÉLIO")
	# As pernas: joelho, tornozelo e dedos.
	for leg in ["helio7_leg_l", "helio7_leg_r"]:
		check(Robots.KNEES.data.has(leg) and Robots.ANKLES.data.has(leg) and Robots.TOES.data.has(leg), "a perna %s tem joelho, tornozelo e dedos" % leg)
	# A espada: a mão transforma-se nela (rig helio7) e a ponta chega longe.
	var rig: Dictionary = Robots.RIGS.data.get("helio7", {})
	check(not rig.is_empty() and float(rig.get("rest", 0.0)) == 1.0, "rigs.json tem o rig helio7, que repousa com a espada fora")
	var names := node_names(rig)
	for piece in ["RForearm", "RHand", "RFist", "RBladeA", "RBladeB", "Gun", "RRay0", "RRay5"]:
		check(names.has(piece), "o rig da espada tem a peça %s" % piece)
	check(bounds("helio7_gun").position.z < -1.5, "a ponta da Espada Solar chega a z = %.2f" % bounds("helio7_gun").position.z)
	var lance: Dictionary = Robots.RIGS.data.get("helio7x", {})
	for piece in ["RForearm", "Gun", "RFlame"]:
		check(node_names(lance).has(piece), "o rig da lança do POENTE tem a peça %s" % piece)
	# Os textos do hangar.
	for skin in Skins.CATALOG:
		if String(skin.name) == "HÉLIO":
			check(String(skin.weapon) == "Espada Solar" and String(skin.about).contains("Espada Solar"), "o HÉLIO luta com a Espada Solar")
		elif String(skin.name) == "HÉLIO POENTE":
			check(String(skin.weapon) == "Lança do Poente" and String(skin.about).contains("auréola partiu-se"), "o POENTE luta com a Lança do Poente")
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
