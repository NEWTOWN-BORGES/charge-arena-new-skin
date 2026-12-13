extends SceneTree
## O metal dos robôs como nos renders do Blender. No Cycles o latão espelha o estúdio do
## design_sheet: o chão claro, o mundo cinzento e as três luzes de área. No telemóvel não havia nada
## disso para espelhar (a cúpula azul das arenas ou o céu vazio dos cartões) e o latão do GANCHO
## saía escuro, cor de bronze. Os dois shaders levam no metal o estúdio medido numa esfera cromada
## (tools/blender/studio_probe.py), visto da câmara 3/4 das folhas.
const Robots = preload("res://scripts/presentation/robots.gd")

class FakeView extends RefCounted:
	var materials := {}
	var quality_level := 2
	var theme := {}

var failures := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func vec3_const(code: String, name: String) -> Vector3:
	var found := RegEx.create_from_string("const vec3 " + name + " = vec3\\(([^)]*)\\);").search(code)
	if found == null:
		return Vector3(-99, -99, -99)
	var v := found.get_string(1).split(",")
	return Vector3(float(v[0]), float(v[1]), float(v[2]))

func run() -> void:
	# O estúdio do design_sheet: posição, potência (W) e lado (m) de cada luz, apontadas a (0, 1, 0).
	var lamps := [[Vector3(-3.5, 5.5, -4.5), 900.0, 3.5], [Vector3(4.5, 3.0, -2.0), 420.0, 3.0], [Vector3(0.5, 3.5, 5.0), 700.0, 3.0]]
	# A câmara 3/4 das folhas (Godot): as direções vistas dela (x à direita, y para cima, z para a câmara).
	var eye := Basis.looking_at(-Vector3(0.55, 0.32, -0.8).normalized(), Vector3.UP)
	var names := ["STUDIO_KEY", "STUDIO_FILL", "STUDIO_RIM"]
	var shared := ["STUDIO_KEY", "STUDIO_FILL", "STUDIO_RIM", "STUDIO_UP", "STUDIO_SKY", "STUDIO_FLOOR", "STUDIO_PEAK", "STUDIO_SPREAD"]
	var lit: String = (load("res://shaders/robot_paint.gdshader") as Shader).code
	var low: String = (load("res://shaders/robot_paint_low.gdshader") as Shader).code
	for code in [lit, low]:
		var file := "robot_paint.gdshader" if code == lit else "robot_paint_low.gdshader"
		check(code.contains("vec3 studio_env(vec3 r)"), file + ": tem o estúdio do Blender para o metal")
		check(code.contains("uniform float studio_reflection"), file + ": a força do reflexo é ajustável (noite)")
	for name in shared:
		check(vec3_const(lit, name) == vec3_const(low, name) and vec3_const(lit, name).x > -99, "%s igual nos dois shaders" % name)
	check(vec3_const(lit, "STUDIO_UP").distance_to(eye.inverse() * Vector3.UP) < 0.01, "o cima do estúdio visto da câmara")
	var sky := vec3_const(lit, "STUDIO_SKY")
	var floor := vec3_const(lit, "STUDIO_FLOOR")
	check(floor.x > 2.0 * sky.x and floor.y > 2.0 * sky.y, "o chão iluminado é mais claro do que o céu (%s, %s)" % [floor, sky])
	var peak := vec3_const(lit, "STUDIO_PEAK")
	var spread := vec3_const(lit, "STUDIO_SPREAD")
	for i in 3:
		var to_lamp: Vector3 = lamps[i][0] - Vector3(0, 1, 0)
		var dir := eye.inverse() * to_lamp.normalized()
		check(vec3_const(lit, names[i]).distance_to(dir) < 0.01, "%s visto da câmara das folhas (%s ≈ %s)" % [names[i], vec3_const(lit, names[i]), dir])
		# A luz refletida: menos do que a luminância da lâmpada no Cycles (P / (π·A)), que a
		# rugosidade espalha, mas mais de metade dela.
		var radiance: float = float(lamps[i][1]) / (PI * float(lamps[i][2]) * float(lamps[i][2]))
		check(peak[i] < radiance and peak[i] > 0.5 * radiance, "%s: pico %.2f entre metade e o todo de %.2f" % [names[i], peak[i], radiance])
		# E tão larga como a lâmpada vista do robô (o disco da mesma área), um pouco mais.
		var size := atan(float(lamps[i][2]) / sqrt(PI) / to_lamp.length())
		check(spread[i] > size and spread[i] < 1.3 * size, "%s: largura %.3f perto do tamanho da lâmpada %.3f" % [names[i], spread[i], size])
	check(lit.contains("if (metal) {\n\t\t\tRADIANCE = vec4(studio_env(reflect(-VIEW, normalize(NORMAL))) * shade, 1.0);"), "robot_paint: só o metal espelha o estúdio (RADIANCE); a tinta guarda o seu reflexo")
	check(low.contains("vec2 env_brdf(float roughness, float ndotv)"), "robot_paint_low: a fórmula de reflexo do Godot")
	check(low.contains("studio_env(reflect(-view, nv))"), "robot_paint_low: o metal espelha o mesmo estúdio")
	# À noite não há estúdio claro: o reflexo baixa; de dia fica como no Blender.
	var night := FakeView.new()
	night.theme = {"ambient": Color("1a2340")}
	var night_mat: ShaderMaterial = Robots.paint_material(night)
	check(is_equal_approx(float(night_mat.get_shader_parameter("studio_reflection")), 0.3), "à noite o metal espelha menos (0,3)")
	var day := FakeView.new()
	var day_value = Robots.paint_material(day).get_shader_parameter("studio_reflection")
	check(day_value == null or is_equal_approx(float(day_value), 1.0), "de dia o metal espelha o estúdio inteiro")
	print("METAL_STUDIO OK" if failures == 0 else "METAL_STUDIO: %d falhas" % failures)
	quit(failures)
