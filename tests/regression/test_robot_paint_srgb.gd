extends SceneTree
## As cores dos robôs como nos renders do Blender. O renderizador Compatibility (o dos telemóveis)
## lê o ALBEDO e o EMISSION como sRGB e converte-os ele próprio para luz linear; a tinta dos robôs
## é calculada em luz linear (as cores dos vértices são lineares), por isso os dois shaders têm de
## a entregar em sRGB, senão cada cor é convertida duas vezes (escura e saturada demais).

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
	print("ROBOT_PAINT_SRGB OK" if failures == 0 else "ROBOT_PAINT_SRGB: %d falhas" % failures)
	quit(failures)
