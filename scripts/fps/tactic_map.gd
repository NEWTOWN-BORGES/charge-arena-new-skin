extends "res://scripts/fps/fps_map.gd"
## O mapa do TÁTICO: três locais (A a poente, B ao meio, C a nascente), os atacantes a sul e os defensores a norte.
## Desenha-se a partir das zonas por onde se anda (o resto é muro) e das coberturas; a luz é pintada no sombreador.

const CELL := 2.0
const BOUNDS := Rect2(-38, -38, 76, 76)       # x, z, largura, fundo
const WALL := 4.6
# Por onde se anda: [x0, x1, z0, z1, zona]
const AREAS := [
	[-14, 14, 24, 36, "atk"], [-36, -14, 24, 32, "a"], [14, 36, 24, 32, "c"],
	[-36, -24, 2, 24, "a"], [24, 36, 2, 24, "c"], [-6, 6, -4, 24, "meio"],
	[-24, -6, 6, 12, "meio"], [6, 24, 6, 12, "meio"],
	[-36, -16, -24, 2, "a"], [16, 36, -24, 2, "c"], [-8, 8, -22, -4, "b"],
	[-16, -8, -16, -10, "b"], [8, 16, -16, -10, "b"],
	[-36, 36, -30, -24, "def"], [-10, 10, -36, -30, "def"], [-4, 4, -24, -22, "b"],
]
# As coberturas: [x, z, largura, fundo, altura, material] (w madeira, m contentor, b betão, p plataforma)
const COVERS := [
	[-29.5, -8, 2.4, 2.4, 1.2, "w"], [-22, -15, 6.0, 2.4, 2.6, "m"], [-33.5, -15, 2.0, 5.0, 1.3, "b"], [-25, -1.5, 3.0, 1.0, 1.2, "b"],
	[-18.5, -5, 1.6, 1.6, 1.6, "w"], [-32, -22.5, 6.0, 3.0, 1.4, "p"],
	[29, -12, 2.4, 6.0, 2.6, "m"], [22, -7, 2.4, 2.4, 1.2, "w"], [23.5, -19, 5.0, 1.2, 1.3, "b"], [33, -21, 4.0, 4.0, 1.4, "p"],
	[33.5, -3, 1.6, 1.6, 1.6, "w"], [18, -18, 1.6, 1.6, 1.2, "w"],
	[0, -14, 2.6, 2.6, 1.3, "w"], [-5, -8, 1.2, 1.2, 4.6, "b"], [5, -8, 1.2, 1.2, 4.6, "b"], [-5, -19, 3.0, 1.2, 1.2, "b"], [5.5, -18, 1.6, 1.6, 2.4, "w"],
	[-3.5, 10, 2.4, 2.4, 1.2, "w"], [4, 1, 1.2, 3.0, 1.6, "b"], [0, 17, 3.0, 1.0, 1.2, "b"],
	[-29, 14, 2.4, 1.2, 1.2, "w"], [-34.5, 6, 2.0, 2.0, 1.6, "w"], [30, 16, 1.2, 3.0, 1.6, "b"], [27, 6, 2.4, 2.4, 1.2, "w"],
	[-11, 26.5, 2.4, 2.4, 1.2, "w"], [11, 26.5, 2.4, 2.4, 1.2, "w"], [-15, 11, 2.0, 1.0, 1.1, "b"], [15, 7, 2.0, 1.0, 1.1, "b"],
	[-13, -27, 1.6, 1.6, 1.3, "w"], [13, -27, 1.6, 1.6, 1.3, "w"],
]
const SITES := {"A": Rect2(-31, -18, 12, 16), "B": Rect2(-6, -19, 12, 12), "C": Rect2(19, -18, 12, 16)}
# Para os bots: onde plantar, onde guardar, para onde olhar quem guarda e onde ficar depois de plantado.
const PLANTS := {"A": [Vector3(-27, 0, -10), Vector3(-24, 0, -5), Vector3(-20, 0, -12)], "B": [Vector3(0, 0, -10), Vector3(-3, 0, -16), Vector3(3, 0, -15)], "C": [Vector3(26, 0, -8), Vector3(23, 0, -13), Vector3(26, 0, -4)]}
const HOLDS := {"A": [Vector3(-33, 0, -10), Vector3(-25, 0, -18), Vector3(-19, 0, -9)], "B": [Vector3(-4, 0, -20.5), Vector3(3, 0, -20.5), Vector3(-6, 0, -12)], "C": [Vector3(33, 0, -9), Vector3(20, 0, -21), Vector3(20, 0, -5)]}
const WATCH := {"A": Vector3(-30, 0, 5), "B": Vector3(0, 0, -1), "C": Vector3(30, 0, 5)}
const POSTS := {"A": [Vector3(-33, 0, -4), Vector3(-19, 0, -20), Vector3(-30, 0, 4), Vector3(-17, 0, -3), Vector3(-25, 0, 0)],
	"B": [Vector3(-6, 0, -5), Vector3(6, 0, -5), Vector3(0, 0, -20), Vector3(-7, 0, -21), Vector3(7, 0, -12)],
	"C": [Vector3(33, 0, -5), Vector3(18, 0, -22), Vector3(30, 0, 4), Vector3(18, 0, -3), Vector3(25, 0, 0)]}
const SPAWN_ATK := 31.5
const SPAWN_DEF := -33.0
const ZONE_TONE := {"atk": Color("7486a6"), "def": Color("8190a2"), "a": Color("c08a5a"), "b": Color("5a9c8a"), "c": Color("8f74ad"), "meio": Color("ab9c7b")}
const SITE_TONE := {"A": Color("ffb347"), "B": Color("4fe0b8"), "C": Color("c48dff")}

var _tool: SurfaceTool
var _floor: SurfaceTool

func build(seen: bool = true) -> void:
	name = "Mapa"
	data = {"dentro": [], "solidos": []}
	_make_solid()
	if seen:
		_make_seen()
	_make_paths()

static func walkable(x: float, z: float) -> bool:
	for a in AREAS:
		if x > a[0] and x < a[1] and z > a[2] and z < a[3]:
			return true
	return false

## Os muros: tudo o que não é chão, em quadrados de CELL juntos em retângulos.
static func walls() -> Array:
	var cols := int(BOUNDS.size.x / CELL)
	var rows := int(BOUNDS.size.y / CELL)
	var solid := {}
	for i in cols:
		for j in rows:
			if not walkable(BOUNDS.position.x + (i + 0.5) * CELL, BOUNDS.position.y + (j + 0.5) * CELL):
				solid[Vector2i(i, j)] = true
	var out := []
	for j in rows:
		for i in cols:
			if not solid.has(Vector2i(i, j)):
				continue
			var w := 1
			while solid.has(Vector2i(i + w, j)):
				w += 1
			var h := 1
			while range(w).all(func(k): return solid.has(Vector2i(i + k, j + h))):
				h += 1
			for dx in w:
				for dy in h:
					solid.erase(Vector2i(i + dx, j + dy))
			out.append(Rect2(BOUNDS.position.x + i * CELL, BOUNDS.position.y + j * CELL, w * CELL, h * CELL))
	return out

func _solid_box(at: Vector3, size: Vector3, sound: String, bodies: Dictionary) -> void:
	if not bodies.has(sound):
		var body := StaticBody3D.new()
		body.name = "Solido_" + sound
		body.collision_layer = Rules.WORLD
		body.collision_mask = 0
		body.set_meta("som", sound)
		add_child(body)
		bodies[sound] = body
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	(bodies[sound] as StaticBody3D).add_child(shape)

func _make_solid() -> void:
	var bodies := {}
	_solid_box(Vector3(0, -0.5, 0), Vector3(BOUNDS.size.x, 1.0, BOUNDS.size.y), "b", bodies)
	for r in walls():
		var c: Vector2 = r.get_center()
		_solid_box(Vector3(c.x, WALL * 0.5, c.y), Vector3(r.size.x, WALL, r.size.y), "b", bodies)
	for c in COVERS:
		_solid_box(Vector3(c[0], c[4] * 0.5, c[1]), Vector3(c[2], c[4], c[3]), {"w": "w", "m": "m", "b": "b", "p": "m"}[c[5]], bodies)

# ---- o que se vê: poucas malhas com a cor nos vértices

func _face(st: SurfaceTool, pts: Array, normal: Vector3, tones: Array) -> void:
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_normal(normal)
		st.set_color((tones[k] as Color).srgb_to_linear())
		st.add_vertex(pts[k])

## Uma caixa sem fundo: os lados escurecem para baixo, o topo leva `top`.
func _block(st: SurfaceTool, c: Vector3, s: Vector3, side: Color, top: Color) -> void:
	var a := c - s * 0.5
	var b := c + s * 0.5
	var low := side.darkened(0.16)
	_face(st, [Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z)], Vector3.BACK, [side, side, low, low])
	_face(st, [Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z)], Vector3.FORWARD, [side, side, low, low])
	_face(st, [Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z)], Vector3.RIGHT, [side, side, low, low])
	_face(st, [Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z), Vector3(a.x, a.y, a.z)], Vector3.LEFT, [side, side, low, low])
	_face(st, [Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)], Vector3.UP, [top, top, top, top])

func _zone_at(x: float, z: float) -> String:
	for a in AREAS:
		if x >= a[0] and x <= a[1] and z >= a[2] and z <= a[3]:
			return a[4]
	return ""

func _make_seen() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for k in AREAS.size():
		var a: Array = AREAS[k]
		var tone: Color = ZONE_TONE[a[4]]
		var y := 0.001 * (k % 5)
		_face(st, [Vector3(a[0], y, a[2]), Vector3(a[1], y, a[2]), Vector3(a[1], y, a[3]), Vector3(a[0], y, a[3])], Vector3.UP, [tone, tone, tone, tone])
	# Os contornos dos locais, pintados no chão.
	for letter in SITES:
		var r: Rect2 = SITES[letter]
		var tone: Color = SITE_TONE[letter]
		for edge in [[r.position.x, r.position.x + r.size.x, r.position.y, r.position.y + 0.18], [r.position.x, r.position.x + r.size.x, r.end.y - 0.18, r.end.y],
				[r.position.x, r.position.x + 0.18, r.position.y, r.end.y], [r.end.x - 0.18, r.end.x, r.position.y, r.end.y]]:
			_face(st, [Vector3(edge[0], 0.012, edge[2]), Vector3(edge[1], 0.012, edge[2]), Vector3(edge[1], 0.012, edge[3]), Vector3(edge[0], 0.012, edge[3])], Vector3.UP, [tone, tone, tone, tone])
	for r in walls():
		var c: Vector2 = r.get_center()
		var near := _zone_at(clampf(c.x, r.position.x - 1.0, r.end.x + 1.0), r.end.y + 1.0)
		for probe in [Vector2(r.position.x - 1.0, c.y), Vector2(r.end.x + 1.0, c.y), Vector2(c.x, r.position.y - 1.0)]:
			if near == "":
				near = _zone_at(probe.x, probe.y)
		var mood: Color = SITE_TONE.get(near.to_upper(), ZONE_TONE.get(near, Color("9a9ca8")))
		var tone := Color("9a9ca8").lerp(mood, 0.24).darkened(dice.randf() * 0.06)
		_block(st, Vector3(c.x, WALL * 0.5, c.y), Vector3(r.size.x, WALL, r.size.y), tone, tone.darkened(0.35))
		_block(st, Vector3(c.x, WALL - 0.55, c.y), Vector3(r.size.x + 0.08, 0.22, r.size.y + 0.08), tone.lerp(mood, 0.75).lightened(0.1), tone)
		_block(st, Vector3(c.x, 0.18, c.y), Vector3(r.size.x + 0.06, 0.36, r.size.y + 0.06), tone.darkened(0.3), tone.darkened(0.3))
	_make_fronts(st, dice)
	for c in COVERS:
		var at := Vector3(c[0], c[4] * 0.5, c[1])
		var size := Vector3(c[2], c[4], c[3])
		var tone: Color
		match c[5]:
			"w":
				tone = Color("b8874e").darkened(dice.randf() * 0.12)
			"m":
				tone = [Color("3f6fa8"), Color("a84d3f"), Color("4d8a5a"), Color("b9913f")][dice.randi() % 4]
			"p":
				tone = Color("6b7282")
			_:
				tone = Color("a3a8b2")
		_block(st, at, size, tone, tone.lightened(0.12))
		if c[5] in ["w", "m"]:
			_block(st, Vector3(at.x, c[4] - 0.08, at.z), Vector3(size.x + 0.04, 0.12, size.z + 0.04), tone.darkened(0.3), tone.darkened(0.2))
			_block(st, Vector3(at.x, 0.1, at.z), Vector3(size.x + 0.05, 0.2, size.z + 0.05), tone.darkened(0.35), tone.darkened(0.35))
	# Ao longe, a cidade: blocos sem colisão à volta do mapa.
	for k in 46:
		var a := TAU * k / 46.0 + dice.randf() * 0.1
		var far := 58.0 + dice.randf() * 30.0
		var h := 8.0 + dice.randf() * 22.0
		var tone := Color("8f86a8").lerp(Color("c7a69b"), dice.randf()).darkened(0.1)
		_block(st, Vector3(cos(a) * far, h * 0.5 - 3.0, sin(a) * far), Vector3(6 + dice.randf() * 8, h, 6 + dice.randf() * 8), tone, tone.lightened(0.1))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/tactic_map.gdshader")
	mat.set_shader_parameter("grain", load("res://art/fps/ruido.png"))
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	# As letras dos locais: no chão e nas paredes por cima.
	var font: Font = load("res://art/fonts/Anton-Regular.ttf") if ResourceLoader.exists("res://art/fonts/Anton-Regular.ttf") else null
	for letter in SITES:
		var r: Rect2 = SITES[letter]
		var mid := r.get_center()
		for spot in [[Vector3(mid.x, 0.03, mid.y + 1.5), Vector3(-90, 0, 0), 0.028], [Vector3(mid.x, 3.3, _north_wall(mid.x, mid.y)), Vector3.ZERO, 0.018]]:
			var text := Label3D.new()
			text.text = letter
			if font != null:
				text.font = font
			text.font_size = 256
			text.pixel_size = spot[2]
			text.modulate = Color(SITE_TONE[letter], 0.9)
			text.outline_modulate = Color(0.08, 0.06, 0.1, 0.9)
			text.outline_size = 36
			text.position = spot[0]
			text.rotation_degrees = spot[1]
			add_child(text)

## As fachadas: em cada troço de muro virado para o chão, janelas (algumas acesas), portas e pilares, para não serem lisas.
func _make_fronts(st: SurfaceTool, dice: RandomNumberGenerator) -> void:
	var cols := int(BOUNDS.size.x / CELL)
	var rows := int(BOUNDS.size.y / CELL)
	for i in cols:
		for j in rows:
			var c := Vector2(BOUNDS.position.x + (i + 0.5) * CELL, BOUNDS.position.y + (j + 0.5) * CELL)
			if walkable(c.x, c.y):
				continue
			for n in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				var out: Vector2 = c + n * CELL
				if not walkable(out.x, out.y):
					continue
				var zone := _zone_at(out.x, out.y)
				var mood: Color = SITE_TONE.get(zone.to_upper(), ZONE_TONE.get(zone, Color("9a9ca8")))
				var tone := Color("9a9ca8").lerp(mood, 0.24)
				var face: Vector2 = c + n * (CELL * 0.5)
				var side := Vector2(-n.y, n.x)
				var along := i if n.y != 0.0 else j
				var roll := dice.randf()
				if along % 4 == 0:
					_panel(st, face + side * (CELL * 0.5 - 0.14), n, side, 0.28, 0.36, WALL - 0.66, 0.07, tone.darkened(0.18))
				if roll < 0.09:
					_panel(st, face, n, side, 1.25, 0.36, 2.45, 0.05, mood.lightened(0.2))
					_panel(st, face, n, side, 1.0, 0.36, 2.32, 0.07, Color("8a6446"))
				elif along % 2 == 1:
					_panel(st, face, n, side, 1.16, 2.5, 3.62, 0.05, tone.lightened(0.28))
					_panel(st, face, n, side, 0.98, 2.6, 3.52, 0.07, Color("ffdf9c") if roll > 0.86 else Color("6d86b8"))
					_panel(st, face, n, side, 0.06, 2.6, 3.52, 0.085, tone.lightened(0.28))

## Uma placa fina encostada a um muro: centro `face`, virada para `n`, de `y0` a `y1`, saliente `out`.
func _panel(st: SurfaceTool, face: Vector2, n: Vector2, side: Vector2, wide: float, y0: float, y1: float, out: float, tone: Color) -> void:
	var mid := Vector3(face.x + n.x * out * 0.5, (y0 + y1) * 0.5, face.y + n.y * out * 0.5)
	var size := Vector3(absf(side.x) * wide + absf(n.x) * out, y1 - y0, absf(side.y) * wide + absf(n.y) * out)
	_block(st, mid, size, tone, tone.lightened(0.1))

## A parede a norte de um ponto (onde a letra do local fica virada para sul).
static func _north_wall(x: float, z: float) -> float:
	var at := z
	while at > BOUNDS.position.y and walkable(x, at - 0.5):
		at -= 0.5
	return at + 0.06

# ---- os caminhos e os esconderijos

func _make_paths() -> void:
	nav = bake_paths()
	_region = NavigationServer3D.region_create()
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, nav.cell_size)
	NavigationServer3D.map_set_cell_height(map, nav.cell_height)
	NavigationServer3D.region_set_map(_region, map)
	NavigationServer3D.region_set_navigation_mesh(_region, nav)
	call_deferred("_find_spots")

func bake_paths() -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.25
	mesh.cell_height = 0.2
	mesh.agent_radius = 0.5
	mesh.agent_height = 1.8
	mesh.agent_max_climb = 0.4
	mesh.region_min_size = 4.0
	mesh.edge_max_error = 1.3
	var source := NavigationMeshSourceGeometryData3D.new()
	for body in get_children():
		if body is StaticBody3D:
			for at in body.get_children():
				source.add_faces(_box_faces((at.shape as BoxShape3D).size), at.transform)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	return mesh

## Os esconderijos dos bots: atrás de cada cobertura, com os lados de onde tapa (agachado e de pé).
func _find_spots() -> void:
	await get_tree().physics_frame
	spots = []
	for c in COVERS:
		for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var at: Vector3 = Vector3(c[0], 0, c[1]) + side * (absf(side.x) * c[2] * 0.5 + absf(side.z) * c[3] * 0.5 + 0.6)
			if not walkable(at.x, at.z) or not ray(at + Vector3(0, 0.5, 0), at + Vector3(0, 1.7, 0)).is_empty():
				continue
			var low := 0
			var high := 0
			for k in 16:
				var way := Vector3(sin(k / 16.0 * TAU), 0, cos(k / 16.0 * TAU))
				if not ray(at + Vector3(0, 0.9, 0), at + Vector3(0, 0.9, 0) + way * 1.8).is_empty():
					low |= 1 << k
				if not ray(at + Vector3(0, 1.6, 0), at + Vector3(0, 1.6, 0) + way * 1.8).is_empty():
					high |= 1 << k
			if low != 0:
				spots.append([at, low, high])

func inside(_at: Vector3) -> bool:
	return false

func flash(_at: Vector3, _color: Color, _reach: float, _power: float, _life: float) -> void:
	pass

## Em que local está um ponto ("" fora deles).
static func site_at(at: Vector3) -> String:
	for letter in SITES:
		if (SITES[letter] as Rect2).has_point(Vector2(at.x, at.z)):
			return letter
	return ""

static func spawn(attacker: bool, slot: int) -> Transform3D:
	var x := -7.0 + 3.5 * slot
	return Transform3D(Basis(Vector3.UP, 0.0 if attacker else PI), Vector3(x, 0.02, SPAWN_ATK if attacker else SPAWN_DEF))
