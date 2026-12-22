extends MeshInstance3D
## O MAPA DO CÉU (a CHUVA DE METEOROS da ÓRBITA nova): um astrolábio de luz que se abre deitado sobre a zona
## onde os meteoros vão cair, com o limbo graduado, a Ursa Maior, a Cassiopeia e o Orionte. Roda devagar
## enquanto chove e apaga-se sozinho.

const LINE := Color(0.72, 0.6, 1.0, 0.55)
const STAR := Color(1.0, 0.95, 0.82, 1.0)
const RIM := Color(0.8, 0.7, 1.0, 0.8)
# As constelações: [centro, tamanho, estrelas, ligações] (no círculo de raio 1).
const SKY := [
	[Vector2(-0.34, -0.36), 0.62, [Vector2(-0.5, -0.12), Vector2(-0.3, -0.2), Vector2(-0.12, -0.14), Vector2(0.06, -0.04), Vector2(0.1, 0.16), Vector2(0.4, 0.14), Vector2(0.46, -0.1)],
		[[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 6], [6, 3]]],
	[Vector2(0.47, -0.42), 0.46, [Vector2(-0.45, -0.18), Vector2(-0.2, 0.16), Vector2(0.02, -0.06), Vector2(0.26, 0.2), Vector2(0.46, -0.14)], [[0, 1], [1, 2], [2, 3], [3, 4]]],
	[Vector2(0.24, 0.48), 0.66, [Vector2(-0.26, -0.42), Vector2(0.2, -0.38), Vector2(-0.08, -0.03), Vector2(0.0, 0.0), Vector2(0.08, 0.03), Vector2(-0.18, 0.4), Vector2(0.28, 0.36)],
		[[0, 1], [0, 2], [1, 4], [2, 3], [3, 4], [2, 5], [4, 6], [5, 6]]],
]

static var _chart: ArrayMesh

## Abre o mapa em `at`, com `radius` metros, durante `seconds`.
static func open(parent: Node, at: Vector3, radius: float, seconds: float) -> MeshInstance3D:
	var chart = new()
	chart.name = "MapaDoCeu"
	chart.mesh = chart_mesh()
	chart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	light.vertex_color_use_as_albedo = true
	light.albedo_color = Color(1, 1, 1, 0)
	chart.material_override = light
	parent.add_child(chart)
	chart.position = at
	chart.scale = Vector3.ONE * radius * 0.2
	var turn: Tween = chart.create_tween().set_parallel(true)
	turn.tween_property(chart, "scale", Vector3.ONE * radius, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	turn.tween_property(light, "albedo_color:a", 1.0, 0.18)
	turn.tween_property(chart, "rotation:y", 0.7, seconds + 0.4)
	turn.tween_property(light, "albedo_color:a", 0.0, 0.4).set_delay(maxf(seconds, 0.2))
	turn.chain().tween_callback(chart.queue_free)
	return chart

static func chart_mesh() -> ArrayMesh:
	if _chart != null:
		return _chart
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in [[1.0, 0.014], [0.92, 0.006], [0.6, 0.004], [0.29, 0.004]]:
		for i in 72:
			var a := TAU * i / 72.0
			var b := TAU * (i + 1) / 72.0
			_quad(tool, Vector2(cos(a), sin(a)) * ring[0], Vector2(cos(b), sin(b)) * ring[0], ring[1], RIM)
	for i in 72:
		var d := Vector2.from_angle(TAU * i / 72.0)
		_quad(tool, d * (0.885 if i % 6 == 0 else 0.95), d * 0.99, 0.008 if i % 6 == 0 else 0.004, RIM)
	_star(tool, Vector2.ZERO, 0.085)          # a Polar, ao meio
	for one in SKY:
		var spots: Array = one[2].map(func(q): return one[0] + q * one[1])
		for pair in one[3]:
			_quad(tool, spots[pair[0]], spots[pair[1]], 0.006, LINE)
		for i in spots.size():
			_star(tool, spots[i], 0.05 if i % 3 == 0 else 0.036)
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	for i in 34:
		_star(tool, Vector2.from_angle(dice.randf() * TAU) * sqrt(dice.randf_range(0.01, 0.74)), dice.randf_range(0.01, 0.022))
	_chart = tool.commit()
	return _chart

static func _quad(tool: SurfaceTool, a: Vector2, b: Vector2, width: float, color: Color) -> void:
	var side := (b - a).normalized().orthogonal() * width * 0.5
	for q in [a - side, b - side, b + side, a - side, b + side, a + side]:
		tool.set_color(color)
		tool.add_vertex(Vector3(q.x, 0.0, q.y))

static func _star(tool: SurfaceTool, at: Vector2, size: float) -> void:
	# Quatro pontas finas: dois losangos cruzados.
	for d in [Vector2(1, 0), Vector2(0, 1)]:
		var o: Vector2 = d.orthogonal() * 0.2
		for q in [d, o, -d, d, -d, -o]:
			tool.set_color(STAR)
			tool.add_vertex(Vector3(at.x + q.x * size, 0.0, at.y + q.y * size))
