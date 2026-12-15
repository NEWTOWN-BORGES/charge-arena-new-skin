extends SceneTree
## ECLIPSE v4, o cavaleiro negro (tools/blender/eclipse_knight.py): o peito de sempre, o elmo com as
## lâminas das faces e a coroa do eclipse (o chapéu), a capa, o tabardo, as correntes e as esporas;
## a mão direita transforma-se na espada grande (rig "eclipse7"). O ECLIPSE RUBRO troca a coroa pela
## de espigões, veste o sol negro e as veias e luta com a Foice do Eclipse (rig "eclipse7x").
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
	var eclipse := entry("ECLIPSE")
	var parts: Dictionary = eclipse.get("parts", {})
	check(String(parts.get("head", "")) == "eclipse7_head" and String(parts.get("arm", "")) == "eclipse7_arm" and String(parts.get("gun", "")) == "eclipse7_gun", "o ECLIPSE veste as peças eclipse7_*")
	check(String(parts.get("hat", "")) == "eclipse7_hat" and String(parts.get("back", "")) == "eclipse7_back", "a coroa do eclipse vai no chapéu e a capa às costas")
	check(is_equal_approx(float(eclipse.hip[0]), 0.18), "as pernas mais juntas (anca a 0,18 m)")
	var add: Dictionary = entry("ECLIPSE RUBRO").get("parts_add", {})
	check(String(add.get("hat", "")) == "eclipse7x_hat" and String(add.get("extra", "")) == "eclipse7x_extra", "o RUBRO troca a coroa pela de espigões e veste o sol negro")
	check(String(add.get("arm", "")) == "eclipse7x_arm" and String(add.get("gun", "")) == "eclipse7x_gun", "o RUBRO tem o braço e a foice dele")
	# O corpo: a coroa atrás e acima do elmo, a capa às costas, o tabardo à frente.
	var crown := bounds("eclipse7_hat")
	check(crown.end.z > 0.2 and crown.end.y > 2.15, "a coroa do eclipse fica atrás e acima do elmo (z %.2f, topo %.2f)" % [crown.end.z, crown.end.y])
	check(bounds("eclipse7_back").end.z > 0.35, "a capa fica às costas")
	var torso := bounds("eclipse7_torso")
	check(torso.position.z < -0.22 and torso.position.y < 0.55, "o tabardo cai à frente até aos joelhos (z %.2f, y %.2f)" % [torso.position.z, torso.position.y])
	check(bounds("eclipse7x_extra").end.z > 0.55, "o sol negro do RUBRO fica por cima da capa (z %.2f)" % bounds("eclipse7x_extra").end.z)
	check(bounds("eclipse7x_hat").end.y > 2.1, "os espigões da coroa do RUBRO sobem acima do elmo")
	for leg in ["eclipse7_leg_l", "eclipse7_leg_r"]:
		check(Robots.KNEES.data.has(leg) and Robots.ANKLES.data.has(leg) and Robots.TOES.data.has(leg), "a perna %s tem joelho, tornozelo e dedos" % leg)
	# A espada grande e a foice.
	var rig: Dictionary = Robots.RIGS.data.get("eclipse7", {})
	check(not rig.is_empty() and float(rig.get("rest", 0.0)) == 1.0, "rigs.json tem o rig eclipse7, que repousa com a espada fora")
	for piece in ["RForearm", "RHand", "RFist", "RBladeA", "RBladeB", "RBladeC", "Gun", "RFlare0"]:
		check(node_names(rig).has(piece), "o rig da espada tem a peça %s" % piece)
	check(bounds("eclipse7_gun").position.z < -1.5, "a ponta da espada grande chega a z = %.2f" % bounds("eclipse7_gun").position.z)
	var scythe: Dictionary = Robots.RIGS.data.get("eclipse7x", {})
	for piece in ["RForearm", "Gun", "RScythe"]:
		check(node_names(scythe).has(piece), "o rig da foice tem a peça %s" % piece)
	# Os textos do hangar.
	for skin in Skins.CATALOG:
		if String(skin.name) == "ECLIPSE":
			check(String(skin.weapon) == "Espada do Eclipse", "o ECLIPSE luta com a Espada do Eclipse")
		elif String(skin.name) == "ECLIPSE RUBRO":
			check(String(skin.weapon) == "Foice do Eclipse", "o RUBRO luta com a Foice do Eclipse")
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
