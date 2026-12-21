extends "res://scripts/ui/voltara_menu.gd"
## Voltara em 3D: a cidade do Blender (tools/blender/voltara_jogo.py → art/voltara/), com a luz
## cozida nas cores, os rivais em miniatura nos seus sítios e as nuvens a passar. Tem a mesma
## interface do mapa 2D (scripts/ui/voltara.gd): setup, play, choose, point, magnify, zoom e as
## listas da base comum. Vai no S23 e no PC; os outros telemóveis ficam com o mapa 2D.
const VideoSettings = preload("res://scripts/settings/video_settings.gd")
const DIR := "res://art/voltara/"
const ROBOT_SCALE := 5.0
const NEAR := 85.0
const FAR := 1650.0
const OVERVIEW := 0.22
const BOSS := Color("ffb020")
const MISSION := Color("ff4d3d")
const FRIEND := Color("37d0ff")
const BEATEN := Color("7ff0c4")
const DAY_BG := Color("16223a")
const NIGHT_BG := Color("070b16")
# As árvores de perto (as formas <nome>_perto, com a copa mais redonda) a partir deste zoom, numa
# grelha de CELLS x CELLS para o Godot só desenhar as células que se veem; de longe, as leves.
const NEAR_ZOOM := 0.45
const CELLS := 6
# O sol do Blender (voltara_mapa.setup_light: 42° de altura, a sudoeste): as sombras caem para
# nordeste, 1,11 m de lado por cada metro de altura.
const SHADOW_DIR := Vector3(0.5, 0.0, -0.866)
const SHADOW_RUN := 1.11
const SHADOW_KINDS := ["arvore", "pinheiro", "arbusto", "palmeira"]

var data := {}
var BRANCHES := {}
var ROAD: Array = []
var zoom := 0.5
var focus := Vector2.ZERO
var holder: SubViewportContainer
var view: SubViewport
var world: Node3D
var cam: Camera3D
var env: Environment
var ink: Control
var pin_root: Node3D
var baked: ShaderMaterial
var dark: ShaderMaterial
var water: ShaderMaterial
var drift_mat: ShaderMaterial
var fog_mat: ShaderMaterial
var pedestal_mat: StandardMaterial3D
var ring_mat: StandardMaterial3D
var pedestal_mesh: CylinderMesh
var ring_mesh: TorusMesh
# Os pedestais, os anéis e as nuvens dos sítios fechados juntam-se em MultiMesh (poucas
# chamadas de desenho); só os robôs vão um a um.
var batch := {}
var robot_meshes := {}
var arena_nodes := {}
var cloud_meshes: Array = []
var far_trees: Array = []
var blob_mat: ShaderMaterial
var near_trees: Array = []
var near_shown := false
var drifting: Array = []
var rival_at := {}
var fingers := {}
var down := Vector2.ZERO
var moved := false
var velocity := Vector2.ZERO
var heights := PackedFloat32Array()
var height_n := 0
var height_step := 20.0

## Em que aparelhos vai o mapa 3D: o S23 e o PC (onde correm os testes). Os outros telemóveis
## (o A15, o 15C) ficam com o mapa 2D de hoje.
static func wanted(features: Array = []) -> bool:
	if features.is_empty():
		return VideoSettings.is_s23_build() or not OS.has_feature("mobile")
	return features.has("s23") or not features.has("mobile")

func _ready():
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	holder = SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(holder)
	view = SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = VideoSettings.antialiasing(2)
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	holder.add_child(view)
	world = Node3D.new()
	view.add_child(world)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = DAY_BG
	var sky = WorldEnvironment.new()
	sky.environment = env
	world.add_child(sky)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 46.0
	cam.near = 2.0
	cam.far = 6000.0
	world.add_child(cam)
	cam.current = true
	pin_root = Node3D.new()
	world.add_child(pin_root)
	ink = Control.new()
	ink.mouse_filter = MOUSE_FILTER_IGNORE
	ink.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ink.draw.connect(paint)
	add_child(ink)
	load_data()
	build_world()
	resized.connect(sync)

# ------------------------------------------------------------------------------------
# Os dados e o mundo
# ------------------------------------------------------------------------------------
func load_data() -> void:
	var res = load(DIR + "mapa.json")
	if res is JSON and res.data is Dictionary:
		data = res.data
	var alt: Dictionary = data.get("alturas", {})
	height_n = int(alt.get("n", 0))
	height_step = float(alt.get("passo", 20.0))
	heights = PackedFloat32Array(alt.get("h", []))
	var bands: Dictionary = data.get("bandos", {})
	for band in bands:
		BRANCHES[band] = vec(bands[band])

static func vec(a) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and a.size() >= 3 else Vector3.ZERO

func cloud_material(alpha: float) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/voltara_cloud.gdshader")
	m.set_shader_parameter("alpha", alpha)
	return m

func build_world() -> void:
	baked = ShaderMaterial.new()
	baked.shader = preload("res://shaders/voltara_baked.gdshader")
	baked.set_shader_parameter("cloud_shadow", 0.2)
	dark = baked.duplicate()
	dark.set_shader_parameter("silhouette", 1.0)
	water = ShaderMaterial.new()
	water.shader = preload("res://shaders/voltara_water.gdshader")
	drift_mat = cloud_material(0.92)
	blob_mat = ShaderMaterial.new()
	blob_mat.shader = preload("res://shaders/voltara_blob.gdshader")
	fog_mat = cloud_material(0.96)
	pedestal_mat = StandardMaterial3D.new()
	pedestal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pedestal_mat.albedo_color = Color("2a2e35")
	ring_mat = StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.vertex_color_use_as_albedo = true
	pedestal_mesh = CylinderMesh.new()
	pedestal_mesh.top_radius = 4.5
	pedestal_mesh.bottom_radius = 4.7
	pedestal_mesh.height = 1.8
	pedestal_mesh.radial_segments = 24
	pedestal_mesh.rings = 1
	ring_mesh = TorusMesh.new()
	ring_mesh.inner_radius = 4.25
	ring_mesh.outer_radius = 4.95
	ring_mesh.rings = 32
	ring_mesh.ring_segments = 6
	var scene = load(DIR + "mapa.glb") as PackedScene
	if scene != null:
		var map: Node3D = scene.instantiate()
		world.add_child(map)
		for node in map.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			var name := String(mi.name)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.material_override = water if name in ["mar", "rio"] else baked
			if name.begins_with("arena_"):
				arena_nodes[name] = mi
	var robots = load(DIR + "robos.glb") as PackedScene
	if robots != null:
		var tmp: Node = robots.instantiate()
		for node in tmp.find_children("robo_*", "MeshInstance3D", true, false):
			robot_meshes[int(String(node.name).trim_prefix("robo_"))] = (node as MeshInstance3D).mesh
		tmp.free()
	build_instances()
	build_clouds()

func build_instances() -> void:
	var scene = load(DIR + "instancias.glb") as PackedScene
	if scene == null:
		return
	var tmp: Node = scene.instantiate()
	var protos := {}
	for node in tmp.find_children("*", "MeshInstance3D", true, false):
		protos[String(node.name)] = (node as MeshInstance3D).mesh
	tmp.free()
	var groups := {}
	var near := {}
	var blobs: Array = []
	var half: float = float(data.get("meia", 600.0))
	var cell_size := 2.0 * half / CELLS
	var inst: Dictionary = data.get("instancias", {})
	for kind in inst:
		var names: Array = protos.keys().filter(func(k): return String(k).begins_with(kind + "_") and not String(k).ends_with("_perto"))
		names.sort()
		if names.is_empty():
			continue
		var items: Array = inst[kind]
		for k in items.size():
			var item: Array = items[k]
			var proto: String = names[k % names.size()]
			if kind == "carro":
				var colour := int(item[5])
				proto = "carro_%d" % (names.size() - 1 if (k * 7919) % 100 < 5 else colour % maxi(1, names.size() - 1))
				if not protos.has(proto):
					proto = names[0]
			var t := Transform3D(Basis(Vector3.UP, float(item[3])).scaled(Vector3.ONE * float(item[4])), Vector3(float(item[0]), float(item[1]), float(item[2])))
			if not groups.has(proto):
				groups[proto] = []
			groups[proto].append(t)
			if kind in SHADOW_KINDS:
				blobs.append(tree_shadow(protos[proto], t))
			if protos.has(proto + "_perto"):
				var cx := clampi(int((t.origin.x + half) / cell_size), 0, CELLS - 1)
				var cz := clampi(int((t.origin.z + half) / cell_size), 0, CELLS - 1)
				var key := "%s_perto@%d" % [proto, cz * CELLS + cx]
				if not near.has(key):
					near[key] = []
				near[key].append(t)
	for proto in groups:
		var node := instance_group(protos[proto], groups[proto])
		if protos.has(proto + "_perto"):
			far_trees.append(node)
	for key in near:
		var node := instance_group(protos[String(key).get_slice("@", 0)], near[key])
		node.visible = false
		near_trees.append(node)
	near_shown = false
	if not blobs.is_empty():
		var quad := PlaneMesh.new()
		quad.size = Vector2(2.0, 2.0)
		var shadows := instance_group(quad, blobs)
		shadows.material_override = blob_mat

## A sombra de uma árvore no chão, como no render: uma mancha macia debaixo da copa, puxada
## para o lado contrário ao sol (a altura da copa diz quanto).
func tree_shadow(mesh: Mesh, t: Transform3D) -> Transform3D:
	var box := mesh.get_aabb()
	var s := t.basis.get_scale().x
	var crown := (box.position.y + box.size.y * 0.62) * s
	var radius := maxf(box.size.x, box.size.z) * 0.5 * s
	var along := radius * 1.15 + crown * 0.3
	var across := radius * 1.0
	# As árvores do mato estão 0,2 m enterradas (voltara_mapa.scatter_all): a mancha fica um
	# pouco acima do chão, também onde o terreno sobe para o lado da sombra.
	var at := t.origin + SHADOW_DIR * crown * SHADOW_RUN * 0.7
	at.y = maxf(t.origin.y, ground_y(at.x, at.z)) + 0.45
	var side := Vector3(-SHADOW_DIR.z, 0.0, SHADOW_DIR.x)
	return Transform3D(Basis(SHADOW_DIR * along, Vector3.UP, side * across), at)

func instance_group(mesh: Mesh, list: Array) -> MultiMeshInstance3D:
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var node = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = baked
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(node)
	return node

## As árvores de perto ou de longe, conforme o zoom (com folga, para não trocarem a piscar).
func update_trees() -> void:
	var want: bool = (zoom >= NEAR_ZOOM - 0.03) if near_shown else (zoom >= NEAR_ZOOM + 0.03)
	if want == near_shown or near_trees.is_empty():
		return
	near_shown = want
	for node in near_trees:
		node.visible = want
	for node in far_trees:
		node.visible = not want

func build_clouds() -> void:
	var scene = load(DIR + "nuvens.glb") as PackedScene
	if scene == null:
		return
	var tmp: Node = scene.instantiate()
	for node in tmp.find_children("*", "MeshInstance3D", true, false):
		cloud_meshes.append((node as MeshInstance3D).mesh)
	tmp.free()
	if cloud_meshes.is_empty():
		return
	var rng = RandomNumberGenerator.new()
	rng.seed = 7
	# Uma MultiMesh por forma de nuvem (4 chamadas de desenho para as 16 nuvens a passar).
	var groups := {}
	for k in 16:
		var which := k % cloud_meshes.size()
		var s := rng.randf_range(9.0, 16.0)
		var size := Vector3(s, s * rng.randf_range(0.7, 0.9), s)
		var at := Vector3(rng.randf_range(-650, 650), rng.randf_range(105, 140), rng.randf_range(-640, 560))
		var t := Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(size), at)
		if not groups.has(which):
			groups[which] = []
		var box: AABB = cloud_meshes[which].get_aabb()
		var radius := (box.size.x * size.x + box.size.z * size.z) * 0.25 * 0.85
		groups[which].append([t, rng.randf_range(2.5, 5.0), radius])
	for which in groups:
		var items: Array = groups[which]
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cloud_meshes[which]
		mm.instance_count = items.size()
		for i in items.size():
			mm.set_instance_transform(i, items[i][0])
		var node = MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = drift_mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(node)
		drifting.append([mm, items])

# ------------------------------------------------------------------------------------
# Os passos, os rivais e as nuvens dos sítios fechados
# ------------------------------------------------------------------------------------
func setup(owner_hud, items: Array, season: bool):
	hud = owner_hud
	entries = items
	hard = season
	fingers.clear()
	velocity = Vector2.ZERO
	close_list()
	gather_bands()
	var order: Array = Story.ORDER_HARD if hard else Story.ORDER
	ROAD.clear()
	current = 0
	for i in range(mini(order.size(), entries.size())):
		ROAD.append(step_place(int(order[i])))
		if entries[i].open and (i == 0 or entries[i - 1].passed):
			current = i
	rebuild_pins()
	apply_season()
	if not ROAD.is_empty():
		var at: Vector3 = ROAD[current]
		focus = Vector2(at.x, at.z)
	sync()

## Onde está o chefe de um passo: na arena dele (na Coroa Solar há o lugar do MAGNUS e o do
## HÉLIO); na Temporada 2 o MAGNUS anda à solta na cidade, na Cidade Alta.
func step_place(boss: int) -> Vector3:
	var arenas: Dictionary = data.get("arenas", {})
	if hard and boss == Story.MAGNUS and arenas.has("cidade"):
		return vec(arenas.cidade.lugares[0])
	for id in arenas:
		var a: Dictionary = arenas[id]
		var bosses: Array = a.get("chefes", []).map(func(b): return int(b))
		var k := bosses.find(boss)
		if k >= 0:
			var slots: Array = a.get("lugares", [])
			return vec(slots[mini(k, slots.size() - 1)])
	return Vector3.ZERO

func rebuild_pins() -> void:
	for child in pin_root.get_children():
		child.free()
	rival_at.clear()
	batch = {"base": [], "ring": [], "fog": {}}
	var shown_locked := false
	for i in ROAD.size():
		var e: Dictionary = entries[i]
		if e.open:
			add_pin(ROAD[i], int(e.skin), BEATEN if e.beaten else BOSS, false)
		elif not shown_locked and (i == 0 or entries[i - 1].open):
			# O próximo passo ainda fechado: em silhueta, como o retrato escuro do mapa 2D.
			shown_locked = true
			add_pin(ROAD[i], int(e.skin), Color.BLACK, true)
		else:
			add_fog(ROAD[i])
	var rivals: Dictionary = data.get("rivais", {})
	for i in range(Story.ORDER.size(), entries.size()):
		var e: Dictionary = entries[i]
		var key := str(int(e.skin))
		if not rivals.has(key):
			continue
		var at := vec(rivals[key])
		rival_at[i] = at
		if e.open:
			add_pin(at, int(e.skin), BEATEN if e.beaten else MISSION, false)
	for band in pins:
		if not active.has(band) and BRANCHES.has(band):
			add_fog(BRANCHES[band])
	var friends: Dictionary = data.get("amigos", {}).get("noite" if hard else "dia", {})
	for key in friends:
		add_pin(vec(friends[key]), int(key), FRIEND, false)
	flush_batch()

func multimesh(mesh: Mesh, material: Material, items: Array, colours: bool) -> void:
	if items.is_empty():
		return
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colours
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i][0] if colours else items[i])
		if colours:
			mm.set_instance_color(i, items[i][1])
	var node = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pin_root.add_child(node)

func flush_batch() -> void:
	multimesh(pedestal_mesh, pedestal_mat, batch.base, false)
	multimesh(ring_mesh, ring_mat, batch.ring, true)
	for k in batch.fog:
		multimesh(cloud_meshes[k], fog_mat, batch.fog[k], false)

## Quantas nuvens tapam sítios fechados (os testes contam-nas).
func fog_count() -> int:
	var n := 0
	for node in pin_root.get_children():
		if node is MultiMeshInstance3D and node.material_override == fog_mat:
			n += node.multimesh.instance_count
	return n

func add_pin(at: Vector3, skin: int, ring: Color, shadow: bool) -> void:
	batch.base.append(Transform3D(Basis(), at + Vector3(0, 0.9, 0)))
	if not shadow:
		batch.ring.append([Transform3D(Basis(), at + Vector3(0, 1.85, 0)), ring])
	if robot_meshes.has(skin):
		var bot = MeshInstance3D.new()
		bot.mesh = robot_meshes[skin]
		bot.material_override = dark if shadow else baked
		bot.scale = Vector3.ONE * ROBOT_SCALE
		bot.position = at + Vector3(0, 1.8, 0)
		pin_root.add_child(bot)

func add_fog(at: Vector3) -> void:
	if cloud_meshes.is_empty():
		return
	for k in 3:
		var which := (k + int(absf(at.x))) % cloud_meshes.size()
		var s := 11.0 + 2.0 * k
		var t := Transform3D(Basis(Vector3.UP, 1.3 * k).scaled(Vector3(s, s * 0.8, s)),
			at + Vector3((k - 1) * 13.0, 16.0 + 3.0 * k, (k % 2) * 9.0 - 4.0))
		if not batch.fog.has(which):
			batch.fog[which] = []
		batch.fog[which].append(t)

func apply_season() -> void:
	var n := 1.0 if hard else 0.0
	for m in [baked, dark, water, drift_mat, fog_mat, blob_mat]:
		if m != null:
			m.set_shader_parameter("night", n)
	env.background_color = NIGHT_BG if hard else DAY_BG
	for name in arena_nodes:
		if String(name).ends_with("_noite"):
			arena_nodes[name].visible = hard
		elif arena_nodes.has(String(name) + "_noite"):
			arena_nodes[name].visible = not hard

# ------------------------------------------------------------------------------------
# A câmara
# ------------------------------------------------------------------------------------
func distance() -> float:
	return FAR * pow(NEAR / FAR, zoom)

## A altura do chão (a grelha de 20 m do mapa.json; Godot z = -norte).
func ground_y(x: float, z: float) -> float:
	if height_n < 2 or heights.size() < height_n * height_n:
		return 0.0
	var half: float = float(data.get("meia", 600.0))
	var fx := clampf((x + half) / height_step, 0.0, height_n - 1.001)
	var fy := clampf((-z + half) / height_step, 0.0, height_n - 1.001)
	var i := int(fx)
	var j := int(fy)
	var u := fx - i
	var v := fy - j
	var a := heights[j * height_n + i]
	var b := heights[j * height_n + i + 1]
	var c := heights[(j + 1) * height_n + i]
	var d := heights[(j + 1) * height_n + i + 1]
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), v)

func update_camera() -> void:
	if cam == null:
		return
	var half: float = float(data.get("meia", 600.0))
	var margin := lerpf(half * 0.55, 40.0, zoom)
	focus = focus.clamp(Vector2(-half + margin, -half + margin), Vector2(half - margin, half - margin))
	var d := distance()
	var pitch := deg_to_rad(lerpf(64.0, 44.0, zoom))
	var target := Vector3(focus.x, ground_y(focus.x, focus.y), focus.y)
	var eye := target + Vector3(0, sin(pitch) * d, cos(pitch) * d)
	eye.y = maxf(eye.y, ground_y(eye.x, eye.z) + 25.0)
	if cam.is_inside_tree():
		cam.look_at_from_position(eye, target, Vector3.UP)
	else:
		cam.position = eye
	# As nuvens a passar ficam em silhueta quando se aproxima (nunca desaparecem de todo);
	# as que tapam os sítios fechados ficam mais cheias.
	update_trees()
	if drift_mat != null:
		drift_mat.set_shader_parameter("alpha", lerpf(0.92, 0.2, smoothstep(0.25, 0.85, zoom)))
		fog_mat.set_shader_parameter("alpha", lerpf(0.97, 0.62, smoothstep(0.3, 0.9, zoom)))

func ground_point(pos: Vector2) -> Vector3:
	var y := ground_y(focus.x, focus.y)
	if cam == null or not cam.is_inside_tree():
		return Vector3(focus.x, y, focus.y)
	var o := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	if absf(dir.y) < 1e-4:
		return Vector3(focus.x, y, focus.y)
	return o + dir * ((y - o.y) / dir.y)

func point(p) -> Vector2:
	if cam == null or not cam.is_inside_tree():
		return Vector2.ZERO
	var at: Vector3 = p if p is Vector3 else Vector3(p.x, 0.0, p.y)
	return cam.unproject_position(at)

func sync():
	update_camera()
	if ink != null:
		ink.queue_redraw()

func magnify(at: Vector2, factor: float):
	var before := ground_point(at)
	var d := clampf(distance() / maxf(factor, 0.01), NEAR, FAR)
	zoom = clampf(log(d / FAR) / log(NEAR / FAR), 0.0, 1.0)
	update_camera()
	var after := ground_point(at)
	focus += Vector2(before.x - after.x, before.z - after.z)
	sync()

func focus_step(step: int) -> void:
	if step >= 0 and step < ROAD.size():
		var at: Vector3 = ROAD[step]
		focus = Vector2(at.x, at.z)
		zoom = maxf(zoom, 0.5)
		sync()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var spots: Array = []
	for group in drifting:
		var mm: MultiMesh = group[0]
		var items: Array = group[1]
		for i in items.size():
			var t: Transform3D = items[i][0]
			t.origin.x += float(items[i][1]) * delta
			if t.origin.x > 700.0:
				t.origin.x = -700.0
			items[i][0] = t
			mm.set_instance_transform(i, t)
			# A sombra desta nuvem no chão, para o lado contrário ao sol.
			var ground := t.origin + SHADOW_DIR * t.origin.y * SHADOW_RUN
			spots.append(Vector4(ground.x, ground.z, float(items[i][2]), 0.0))
	if baked != null and not spots.is_empty():
		baked.set_shader_parameter("cloud_spots", spots)
		baked.set_shader_parameter("cloud_count", spots.size())
	if fingers.is_empty() and velocity.length() > 4.0:
		focus += velocity * delta
		velocity *= exp(-5.0 * delta)
		sync()

# ------------------------------------------------------------------------------------
# Os toques
# ------------------------------------------------------------------------------------
func _gui_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		magnify(event.position, 1.18 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.85)
		return
	if event is InputEventMagnifyGesture:
		magnify(event.position, event.factor)
		return
	var touch = event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch and (event.device == InputEvent.DEVICE_ID_EMULATION or not (event is InputEventMouseButton or event is InputEventMouseMotion)):
		return
	var id: int = event.index if touch else -1
	var pos: Vector2 = event.position
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed:
			down = pos
			moved = not fingers.is_empty()
			fingers[id] = pos
			velocity = Vector2.ZERO
		elif fingers.has(id):
			fingers.erase(id)
			if not moved and fingers.is_empty() and down.distance_to(pos) < 12:
				velocity = Vector2.ZERO
				choose(pos)
	elif fingers.has(id):
		var last: Vector2 = fingers[id]
		fingers[id] = pos
		if fingers.size() == 2:
			var ids = fingers.keys()
			var other: Vector2 = fingers[ids[0] if ids[1] == id else ids[1]]
			magnify((pos + other) * 0.5, pos.distance_to(other) / maxf(1, last.distance_to(other)))
		else:
			moved = moved or down.distance_to(pos) >= 12
			var a := ground_point(last)
			var b := ground_point(pos)
			var shift := Vector2(a.x - b.x, a.z - b.z)
			focus += shift
			velocity = shift / maxf(get_process_delta_time(), 1.0 / 120.0)
			sync()
	accept_event()

func choose(pos: Vector2):
	if is_instance_valid(menu):
		close_list()
		return
	if zoom < OVERVIEW:
		# De longe, tocar aproxima (como no mapa 2D).
		var g := ground_point(pos)
		focus = Vector2(g.x, g.z)
		zoom = 0.5
		sync()
		return
	for band in active:
		if BRANCHES.has(band) and point(BRANCHES[band]).distance_to(pos) < 62:
			list_band(band)
			return
	for i in ROAD.size():
		if entries[i].open and (point(ROAD[i]).distance_to(pos) < 58 or point(head(ROAD[i])).distance_to(pos) < 58):
			play(i)
			return
	for i in rival_at:
		if entries[i].open and (point(rival_at[i]).distance_to(pos) < 44 or point(head(rival_at[i])).distance_to(pos) < 44):
			play(i)
			return

func head(at: Vector3) -> Vector3:
	return at + Vector3(0, 1.8 + ROBOT_SCALE * 2.2, 0)

# ------------------------------------------------------------------------------------
# As placas por cima do 3D
# ------------------------------------------------------------------------------------
func visible_at(p: Vector3) -> bool:
	return cam != null and cam.is_inside_tree() and not cam.is_position_behind(p) and Rect2(Vector2(-60, -60), size + Vector2(120, 120)).has_point(point(p))

func plaque(at: Vector2, text: String, color: Color, px: int = 15):
	var font = UiKit.strong_font()
	var w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 18
	UiKit.flat(Color("122538f7"), Color("c69d60"), 7).draw(ink.get_canvas_item(), Rect2(at - Vector2(w / 2, 12), Vector2(w, 24)))
	ink.draw_string(font, at + Vector2(9 - w / 2, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func paint():
	if entries.is_empty() or cam == null or not cam.is_inside_tree():
		return
	if zoom < OVERVIEW:
		for i in ROAD.size():
			if entries[i].open and visible_at(ROAD[i]):
				ink.draw_circle(point(ROAD[i]), 12, UiKit.NIGHT)
				ink.draw_circle(point(ROAD[i]), 8, UiKit.SUN)
		for band in active:
			if BRANCHES.has(band) and visible_at(BRANCHES[band]):
				ink.draw_circle(point(BRANCHES[band]), 8, UiKit.NIGHT)
				ink.draw_circle(point(BRANCHES[band]), 5, UiKit.CYAN)
		for region in data.get("regioes", []):
			var at := vec(region.pos)
			if visible_at(at):
				plaque(point(at), tr(region.nome), UiKit.CYAN, 13)
		return
	if zoom > 0.42:
		for place in data.get("lugares", []):
			var at := vec(place.pos)
			if visible_at(at):
				plaque(point(at) + Vector2(0, 18), tr(place.nome), UiKit.WHITE, 12)
		var arenas: Dictionary = data.get("arenas", {})
		for id in arenas:
			var a: Dictionary = arenas[id]
			var at := vec(a.pos)
			if not a.get("jogavel", false) and visible_at(at):
				plaque(point(at) + Vector2(0, 18), tr(a.nome), UiKit.GOLD, 12)
	for i in ROAD.size():
		if not entries[i].open and (i == 0 or not entries[i - 1].open):
			continue
		var top := head(ROAD[i])
		if not visible_at(top):
			continue
		var tone = UiKit.MINT if entries[i].beaten else UiKit.SUN if entries[i].open else UiKit.MUTED
		plaque(point(top) + Vector2(0, -16), str(i + 1) + " · " + tr(entries[i].name), tone)
		if zoom > 0.55 and entries[i].open:
			plaque(point(ROAD[i]) + Vector2(0, 22), tr(entries[i].arena), UiKit.WHITE, 13)
	for band in active:
		if not BRANCHES.has(band) or not visible_at(BRANCHES[band]):
			continue
		var at := point(BRANCHES[band] + Vector3(0, 4, 0))
		var district = Story.DISTRICTS.get(band, [])
		var title = tr(district[1]) if district else tr("FILLER") + (" · GANCHO" if band == "gancho" else " · ECLIPSE")
		var n = pins[band].filter(func(i): return entries[i].beaten).size()
		ink.draw_circle(at, 26, Color("51331e"))
		ink.draw_circle(at, 24, Color("85e8d5"))
		ink.draw_circle(at, 21, UiKit.NIGHT)
		ink.draw_string(UiKit.title_font(), at + Vector2(-20, 6), "%d/%d" % [n, pins[band].size()], HORIZONTAL_ALIGNMENT_CENTER, 40, 16, UiKit.WHITE)
		plaque(at + Vector2(0, 33), title, UiKit.CYAN)
