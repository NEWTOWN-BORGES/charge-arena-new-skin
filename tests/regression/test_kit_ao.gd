extends SceneTree
## As sombras de contacto cozidas no Blender (robot_kit.bake_ao): cada malha pintada do kit traz a
## oclusão no UV, marcada (oclusão, 1); ao montar um robô ela passa para o UV2 da malha da tinta,
## onde os shaders a usam para escurecer as fendas. O néon (as luzes) não escurece.
const Robots = preload("res://scripts/presentation/robots.gd")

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

func run() -> void:
	# O kit: as malhas pintadas trazem a oclusão (u entre 0 e 1, v = 1), com fendas escuras.
	var marked := 0
	var dark_spots := 0
	for item in Robots.part("salvo2_torso"):
		var arrays: Array = (item[0] as Mesh).surface_get_arrays(0)
		var uv = arrays[Mesh.ARRAY_TEX_UV]
		if uv == null or String(item[1]) == "glow":
			continue
		var uvs: PackedVector2Array = uv
		if uvs.size() > 0 and is_equal_approx(uvs[0].y, 1.0):
			marked += 1
			for q in uvs:
				if q.x < 0.5:
					dark_spots += 1
	check(marked >= 3, "as malhas pintadas do tronco do SALVO trazem a oclusão cozida (%d)" % marked)
	check(dark_spots > 50, "a oclusão tem fendas escuras (%d vértices abaixo de 0,5)" % dark_spots)
	# Um robô montado: a malha da tinta leva o UV2 com a oclusão; as luzes ficam a 1.
	var view := FakeView.new()
	root.add_child(view)
	var body := Node3D.new()
	view.add_child(body)
	Robots.build(view, body, 1, Color("00caff"))
	var paint: MeshInstance3D = null
	for node in body.find_children("Robot_paint", "MeshInstance3D", true, false):
		paint = node
		break
	check(paint != null, "o SALVO montado tem a malha da tinta")
	if paint != null:
		var arrays: Array = paint.mesh.surface_get_arrays(0)
		var shades = arrays[Mesh.ARRAY_TEX_UV2]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		check(shades != null and (shades as PackedVector2Array).size() == colors.size(), "a malha da tinta leva a oclusão no UV2, um valor por vértice")
		if shades != null:
			var lit_dark := 0
			var shaded := 0
			for i in colors.size():
				var s: Vector2 = shades[i]
				if colors[i].a > 0.9 and s.y > 0.5 and s.x < 0.99:
					lit_dark += 1
				if colors[i].a < 0.9 and s.y > 0.5 and s.x < 0.5:
					shaded += 1
			check(shaded > 100, "as fendas da tinta ficam escuras (%d vértices)" % shaded)
			check(lit_dark == 0, "as luzes (néon) não escurecem")
	view.free()
	print("KIT_AO OK" if failures == 0 else "KIT_AO: %d falhas" % failures)
	quit(failures)
