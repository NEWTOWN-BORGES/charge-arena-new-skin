extends SceneTree
# BIT DE ELITE, "Asas de luz" (equipa Raio Solar do HÉLIO): sem a coroa de antes; asas de luz às
# costas, uma crista estreita na cabeça, néon dourado e o sol da equipa no peito.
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
	# The part's meshes are modelled in place, in the body's space: their boxes are the part's.
	var box := AABB()
	var first := true
	for item in Robots.part(part):
		if role != "" and String(item[1]) != role:
			continue
		var b: AABB = (item[0] as Mesh).get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

func run() -> void:
	var roster: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/robots/roster.json"))
	var elite: Dictionary = {}
	for entry in roster.cast:
		if String(entry.name) == "BIT DE ELITE":
			elite = entry
	var add: Dictionary = elite.get("parts_add", {})
	check(String(add.get("extra", "")) == "bit_x_extra" and String(add.get("hat", "")) == "bit_x_hat", "o BIT DE ELITE veste bit_x_extra e bit_x_hat")
	# As asas abrem para lá dos ombros (o BIT tem 1,31 m de ombro a ombro) e ficam às costas.
	var extra := bounds("bit_x_extra")
	check(extra.size.x > 1.6, "as asas abrem %.2f m de ponta a ponta" % extra.size.x)
	var gold := bounds("bit_x_extra", "metal")
	check(gold.end.z > 0.5, "as asas de ouro ficam às costas (até z = %.2f)" % gold.end.z)
	# A crista é uma lâmina só, ao meio do tampo: estreita (a coroa tinha 0,4 m de largura) e baixa.
	var hat := bounds("bit_x_hat")
	check(hat.size.x < 0.1, "a crista é estreita (%.2f m), não é uma coroa" % hat.size.x)
	check(hat.end.y < 2.35, "a crista não passa dos 2,35 m (%.2f)" % hat.end.y)
	# Néon dourado: na crista, nas asas de ponta a ponta e à frente do peito (o sol da equipa).
	check(bounds("bit_x_hat", "glow").has_volume(), "a crista tem néon")
	var neon := bounds("bit_x_extra", "glow")
	check(neon.size.x > 1.4, "as asas têm néon de ponta a ponta (%.2f m)" % neon.size.x)
	check(neon.position.z < -0.26, "o aro do sol brilha à frente do peito (z = %.2f)" % neon.position.z)
	var hue := Color(String(elite.palette.glow)).h
	check(hue > 0.09 and hue < 0.18, "o néon é dourado (matiz %.3f)" % hue)
	# O texto do hangar conta o mesmo.
	for skin in Skins.CATALOG:
		if String(skin.name) == "BIT DE ELITE":
			var about := String(skin.about)
			check(about.contains("asas de lâminas acesas") and about.contains("Raio Solar") and not about.contains("coroa"), "a descrição fala das asas acesas e da equipa Raio Solar, sem coroa")
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
