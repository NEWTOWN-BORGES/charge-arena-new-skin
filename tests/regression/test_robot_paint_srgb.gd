extends SceneTree
## As cores dos robôs como nos renders do Blender. O renderizador Compatibility (o dos telemóveis)
## lê o ALBEDO e o EMISSION como sRGB e converte-os ele próprio para luz linear; a tinta dos robôs
## é calculada em luz linear (as cores dos vértices são lineares), por isso os dois shaders têm de
## a entregar em sRGB, senão cada cor é convertida duas vezes (escura e saturada demais).
## E o hangar acende o estúdio do Blender: as três luzes do design_sheet com a força P / (π² r²).
const HUD = preload("res://scripts/ui/game_hud.gd")

var failures := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func run() -> void:
	for path in ["res://shaders/robot_paint.gdshader", "res://shaders/robot_paint_low.gdshader"]:
		var code: String = (load(path) as Shader).code
		check(code.contains("#if CURRENT_RENDERER == RENDERER_COMPATIBILITY"), path.get_file() + ": só no renderizador Compatibility")
		check(code.contains("ALBEDO = to_srgb(ALBEDO);"), path.get_file() + ": a tinta sai em sRGB")
		check(code.contains("1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055"), path.get_file() + ": a conversão sRGB padrão")
	var lit: String = (load("res://shaders/robot_paint.gdshader") as Shader).code
	check(lit.contains("EMISSION = to_srgb(EMISSION);"), "robot_paint: as luzes (néon) também saem em sRGB")
	# O estúdio do Blender (design_sheet.studio): 900, 420 e 700 W apontadas ao peito (0, 1, 0).
	var blender := [[Vector3(-3.5, 5.5, -4.5), 900.0], [Vector3(4.5, 3.0, -2.0), 420.0], [Vector3(0.5, 3.5, 5.0), 700.0]]
	var rig: Array = HUD.STUDIO_RIG
	check(rig.size() == 3, "o hangar tem as três luzes do estúdio")
	var turn := Basis(Vector3.UP, deg_to_rad(-145.5))
	for i in mini(rig.size(), 3):
		var spot: Vector3 = blender[i][0]
		var r2: float = (spot - Vector3(0, 1, 0)).length_squared()
		var energy: float = float(blender[i][1]) / (PI * PI * r2)
		check(absf(float(rig[i][1]) - energy) < 0.03, "luz %d com a força do Blender (%.2f ≈ %.2f)" % [i, float(rig[i][1]), energy])
		check((Vector3(rig[i][0]) - turn * spot).length() < 0.01, "luz %d no lugar do Blender, rodada para a câmara do hangar" % i)
	print("ROBOT_PAINT_SRGB OK" if failures == 0 else "ROBOT_PAINT_SRGB: %d falhas" % failures)
	quit(failures)
