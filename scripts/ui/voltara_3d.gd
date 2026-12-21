extends "res://scripts/ui/voltara_menu.gd"
## Voltara em 3D: a cidade do Blender (tools/blender/voltara_jogo.py → art/voltara/), com a luz
## cozida nas cores, os rivais em miniatura nos seus sítios e as nuvens a passar. Tem a mesma
## interface do mapa 2D (scripts/ui/voltara.gd): setup, play, choose, point, magnify, zoom e as
## listas da base comum. Vai no S23 e no PC; os outros telemóveis ficam com o mapa 2D.
const VideoSettings = preload("res://scripts/settings/video_settings.gd")
const Lobby = preload("res://scripts/ui/lobby.gd")
const Campaign = preload("res://scripts/progression/campaign.gd")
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
# Com o mundo à volta da ilha (mundo.glb: serras, mar, ilhas), o fundo é o céu no horizonte e a
# neblina ao longe tem a mesma cor: as serras e o mar perdem-se nele, sem vazio escuro.
const DAY_SKY := Color("a3bcd8")
const NIGHT_SKY := Color("0b1324")
# As árvores de perto (as formas <nome>_perto, com a copa mais redonda) a partir deste zoom, numa
# grelha de CELLS x CELLS para o Godot só desenhar as células que se veem; de longe, as leves.
const NEAR_ZOOM := 0.45
const CELLS := 6
# O sol do Blender (voltara_mapa.setup_light: 42° de altura, a sudoeste): as sombras caem para
# nordeste, 1,11 m de lado por cada metro de altura.
const SHADOW_DIR := Vector3(0.5, 0.0, -0.866)
const SHADOW_RUN := 1.11
const SHADOW_KINDS := ["arvore", "pinheiro", "arbusto", "palmeira"]
# O mapa é a entrada do jogo: cada sítio tem o seu modo (o id da arena no mapa.json, ou o nome
# do lugar) e o que esse modo recebe (o mapa do Castle Siege, o mundo do jogo rápido, e o
# mundo escuro da Temporada 2).
const MODE_SPOTS := [
	{"arena": "ferro_velho", "modo": "matamata"},
	{"arena": "siege_floresta", "modo": "castle_siege", "arg": "floresta"},
	{"arena": "siege_ilhas", "modo": "castle_siege", "arg": "ilhas"},
	{"arena": "siege_submarina", "modo": "castle_siege", "arg": "submarina"},
	{"arena": "siege_espaco", "modo": "castle_siege", "arg": "espaco"},
	{"arena": "nexus", "modo": "castle_siege", "arg": "nexus"},
	{"arena": "siege_treino", "modo": "castle_siege", "arg": "treino"},
	{"arena": "tatico", "modo": "castle_siege", "arg": "tatico"},
	{"arena": "siege_arena", "modo": "castle_siege", "arg": "arena"},
	{"arena": "aurora", "modo": "quick", "arg": "aurora", "noite": "aurora_sombria"},
	{"arena": "cidade", "modo": "quick", "arg": "cidade", "noite": "cidade_negra"},
	{"arena": "terra", "modo": "quick", "arg": "terra", "noite": "vale_corrompido"},
	{"arena": "orbita", "modo": "quick", "arg": "orbita", "noite": "eclipse_orbital"},
	{"lugar": "Porto", "modo": "quick", "arg": "oceano", "noite": "abismo_neon"},
	{"lugar": "Estádio de Voltara", "modo": "ranked"},
	{"lugar": "Praça do Sol", "modo": "pvp"},
	{"lugar": "Circuito Aurora", "modo": "marathon"},
	{"lugar": "Universidade de Voltara", "modo": "test"},
]
const MODE_COLORS := {"castle_siege": Color("37d0ff"), "matamata": Color("ff8a3d"), "quick": Color("ffcf4a"),
	"ranked": Color("c79bff"), "pvp": Color("ff5d7a"), "marathon": Color("7ff0c4"), "test": Color("b6c2d9")}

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
var spots: Array = []
var spot_names := {}
var spot_card: PanelContainer
var spot_open := {}
var spot_title: Label
var spot_mode: Label
var spot_about: Label
var spot_picture: TextureRect
var spot_free: Button
# A zona segura (a barra do mapa em cima, a navegação do Android em baixo), dita pelo HUD.
var safe_top := 0.0
var safe_bottom := 0.0
var level := 2
var saved_fps := -1
var outer_world := false
var drifting: Array = []
var rival_at := {}
var fingers := {}
var down := Vector2.ZERO
var moved := false
var velocity := Vector2.ZERO
var heights := PackedFloat32Array()
var height_n := 0
var height_step := 20.0

## O mapa 3D vai para todos os aparelhos: é a entrada do jogo. O 2D fica de reserva, se o
## mapa 3D não estiver no pacote.
static func wanted(_features: Array = []) -> bool:
	return ResourceLoader.exists(DIR + "mapa.glb")

## O pormenor do mapa: 2 no S23 e no PC; 1 no A15; 0 no 15C e nos telemóveis fracos (só as
## árvores de longe, sem as sombras das nuvens nem das árvores, sem antialiasing, menos nuvens,
## o ecrã do mapa a 75% ou 60% e 30 FPS enquanto está aberto).
static func detail(features: Array = []) -> int:
	# As capturas dos perfis do A15 e do 15C no PC (tests/capture_voltara_3d.gd) forçam o nível.
	if features.is_empty() and Engine.has_meta("voltara_detail"):
		return int(Engine.get_meta("voltara_detail"))
	if features.is_empty():
		if VideoSettings.is_s23_build() or not OS.has_feature("mobile"):
			return 2
		if VideoSettings.is_a15_build():
			return 1
		return 0 if VideoSettings.is_budget_phone() else 1
	if features.has("s23") or not features.has("mobile"):
		return 2
	return 1 if features.has("a15") else 0

func _ready():
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	holder = SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(holder)
	level = detail()
	view = SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = VideoSettings.antialiasing(2) if level >= 2 else Viewport.MSAA_DISABLED
	if level < 2:
		# O ecrã do mapa com menos píxeis no A15 (75%) e no 15C (60%).
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		view.scaling_3d_scale = 0.75 if level == 1 else 0.6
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
	visibility_changed.connect(cap_fps)

# ------------------------------------------------------------------------------------
# Os dados e o mundo
# ------------------------------------------------------------------------------------
## 30 FPS no A15 e no 15C enquanto o mapa está aberto (é um ecrã de menu); ao fechar, volta o
## ritmo das opções.
func cap_fps() -> void:
	if level >= 2:
		return
	if is_visible_in_tree():
		if saved_fps < 0:
			saved_fps = Engine.max_fps
		Engine.max_fps = 30
	elif saved_fps >= 0:
		Engine.max_fps = saved_fps
		saved_fps = -1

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
	build_spots()

## Os sítios dos modos, com a posição e o nome que vêm do mapa.json.
func build_spots() -> void:
	spots.clear()
	spot_names.clear()
	var arenas: Dictionary = data.get("arenas", {})
	var places := {}
	for place in data.get("lugares", []):
		places[String(place.nome)] = place
	for entry in MODE_SPOTS:
		# A arena de teste é só da versão LAB (como no lobby).
		if entry.modo == "test" and not (OS.has_feature("open_test") or OS.has_feature("editor")):
			continue
		var spot: Dictionary = entry.duplicate()
		if entry.has("arena"):
			if not arenas.has(entry.arena):
				continue
			spot.pos = vec(arenas[entry.arena].pos)
			spot.nome = String(arenas[entry.arena].nome)
		else:
			if not places.has(entry.lugar):
				continue
			spot.pos = vec(places[entry.lugar].pos)
			spot.nome = String(entry.lugar)
		spot_names[spot.nome] = true
		spots.append(spot)

func spot_mode_entry(id: String) -> Dictionary:
	for entry in Lobby.MODES:
		if entry.id == id:
			return entry
	return {"id": id, "name": id.to_upper(), "about": ""}

func spot_at(pos: Vector2, reach: float) -> Dictionary:
	var best := {}
	var best_d := reach
	for spot in spots:
		var p: Vector3 = spot.pos + Vector3(0, 10, 0)
		if not visible_at(p):
			continue
		var d := point(p).distance_to(pos)
		if d < best_d:
			best_d = d
			best = spot
	return best

## O cartão do sítio: o nome, o modo, a frase e a imagem do modo, e JOGAR.
func open_spot(spot: Dictionary) -> void:
	if spot_card == null:
		build_spot_card()
	spot_open = spot
	var story_step: bool = spot.modo == "story_step"
	var mode := spot_mode_entry("bosses" if story_step else String(spot.modo))
	var colour: Color = MODE_COLORS.get(spot.modo, UiKit.SUN)
	spot_title.text = tr(String(spot.nome))
	spot_mode.text = tr(String(mode.name))
	spot_mode.add_theme_color_override("font_color", colour)
	spot_about.text = tr(String(mode.get("about", "")))
	if story_step:
		var step: int = int(spot.step)
		spot_mode.text = tr("MODO HISTÓRIA") + " · " + tr("PASSO %d") % (step + 1) + " · ✓"
		spot_about.text = tr(String(entries[step].get("arena", ""))) + " — " + tr("Joga a história outra vez, ou a arena em jogo livre.")
	var free := free_level(int(entries[int(spot.step)].skin)) if story_step else -1
	spot_free.visible = free >= 0
	spot_free.set_meta("level", free)
	var textures: Dictionary = hud.lobby.mode_textures if hud != null and hud.lobby != null else {}
	if hud != null and hud.lobby != null:
		hud.lobby.load_mode_pictures()
	spot_picture.texture = textures.get("bosses" if story_step else String(spot.modo))
	spot_picture.visible = spot_picture.texture != null
	spot_card.show()
	arrange_spot_card()
	# A câmara aproxima-se do sítio (que fica por cima do cartão).
	focus = Vector2(spot.pos.x, spot.pos.z + 40.0)
	zoom = maxf(zoom, 0.52)
	sync()

## O nível de jogo livre (o modo ARENAS) do chefe desta pele, se já estiver aberto.
func free_level(skin: int) -> int:
	if hud == null or hud.campaign_state == null:
		return -1
	for k in Campaign.LEVELS.size():
		if int(Campaign.LEVELS[k].get("boss", -1)) == skin and hud.campaign_state.is_unlocked(k):
			return k
	return -1

func close_spot() -> void:
	spot_open = {}
	if spot_card != null:
		spot_card.hide()

func build_spot_card() -> void:
	spot_card = PanelContainer.new()
	spot_card.add_theme_stylebox_override("panel", UiKit.panel_style(Color(UiKit.PANEL, 0.97), Color(UiKit.SUN, 0.4), 22))
	add_child(spot_card)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	spot_card.add_child(column)
	spot_picture = TextureRect.new()
	spot_picture.custom_minimum_size = Vector2(0, 120)
	spot_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spot_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	spot_picture.clip_contents = true
	column.add_child(spot_picture)
	spot_mode = hud.label("", 15, UiKit.SUN, true)
	column.add_child(spot_mode)
	spot_title = hud.label("", 26, UiKit.WHITE, true)
	spot_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(spot_title)
	spot_about = hud.label("", 15, UiKit.MUTED)
	spot_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(spot_about)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	var back = hud.make_button("VOLTAR", false)
	back.custom_minimum_size = Vector2(0, 72)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(close_spot)
	row.add_child(back)
	var go = hud.make_button("JOGAR", true)
	go.custom_minimum_size = Vector2(0, 72)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.size_flags_stretch_ratio = 1.6
	go.add_theme_font_size_override("font_size", 30)
	spot_free = hud.make_button("ARENA LIVRE", false)
	spot_free.custom_minimum_size = Vector2(0, 72)
	spot_free.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spot_free.pressed.connect(func():
		var level := int(spot_free.get_meta("level", -1))
		close_spot()
		if level >= 0 and hud != null and hud.has_method("play_free_level"):
			hud.play_free_level(level))
	row.add_child(spot_free)
	go.pressed.connect(func():
		var spot := spot_open
		close_spot()
		if spot.get("modo", "") == "story_step":
			play(int(spot.step))
		elif hud != null and hud.has_method("play_place"):
			hud.play_place(spot))
	row.add_child(go)
	spot_card.hide()

func arrange_spot_card() -> void:
	if spot_card == null or not spot_card.visible:
		return
	# Preso ao fundo e a crescer para cima: o Godot dá a largura às linhas com quebra e a altura
	# do cartão segue o texto (medida à mão, as linhas sem largura davam um cartão do ecrã todo).
	var side := maxf(12.0, (size.x - 640.0) * 0.5)
	spot_card.anchor_left = 0.0
	spot_card.anchor_right = 1.0
	spot_card.anchor_top = 1.0
	spot_card.anchor_bottom = 1.0
	spot_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	spot_card.offset_left = side
	spot_card.offset_right = -side
	spot_card.offset_bottom = -(safe_bottom + 14.0)
	spot_card.offset_top = spot_card.offset_bottom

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
	baked.set_shader_parameter("cloud_shadow", 0.2 if level >= 2 else 0.0)
	dark = baked.duplicate()
	dark.set_shader_parameter("silhouette", 1.0)
	water = ShaderMaterial.new()
	water.shader = preload("res://shaders/voltara_water.gdshader")
	# A água antes das nuvens (as duas são transparentes; as nuvens ficam sempre por cima).
	water.render_priority = -1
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
	build_outer_world()
	var robots = load(DIR + "robos.glb") as PackedScene
	if robots != null:
		var tmp: Node = robots.instantiate()
		for node in tmp.find_children("robo_*", "MeshInstance3D", true, false):
			robot_meshes[int(String(node.name).trim_prefix("robo_"))] = (node as MeshInstance3D).mesh
		tmp.free()
	build_instances()
	build_clouds()

## O mundo à volta da ilha (tools/blender/voltara_mundo.py): o anel de serras, terra e mar até
## 5 km, com ilhas, barcos, farol e aldeias, e o mar de fora. O bloco de água do mapa deixa de
## mostrar as paredes do corte (o mar continua para lá da borda).
func build_outer_world() -> void:
	var scene = load(DIR + "mundo.glb") as PackedScene
	if scene == null:
		return
	var ring: Node3D = scene.instantiate()
	ring.name = "mundo"
	world.add_child(ring)
	for node in ring.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = water if String(mi.name).begins_with("mar") else baked
	water.set_shader_parameter("walls", 0.0)
	outer_world = true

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
	# No A15 e no 15C ficam só as árvores de longe.
	if level >= 2:
		for key in near:
			var node := instance_group(protos[String(key).get_slice("@", 0)], near[key])
			node.visible = false
			near_trees.append(node)
	build_outer_trees(protos)
	near_shown = false
	if not blobs.is_empty() and level >= 1:
		var quad := PlaneMesh.new()
		quad.size = Vector2(2.0, 2.0)
		var shadows := instance_group(quad, blobs)
		shadows.material_override = blob_mat

## A floresta continua para lá da borda do mapa (sempre as árvores de longe; metade no A15 e no
## 15C), num grupo por lado, para só se desenhar o lado que se vê.
func build_outer_trees(protos: Dictionary) -> void:
	var lists: Dictionary = data.get("instancias_fora", {}) if outer_world else {}
	var half: float = float(data.get("meia", 600.0))
	for kind in lists:
		var mesh: Mesh = protos.get(String(kind) + "_0")
		if mesh == null:
			continue
		var sides := {}
		for k in range(0, lists[kind].size(), 1 if level >= 2 else 2):
			var item: Array = lists[kind][k]
			var at := Vector3(float(item[0]), float(item[1]), float(item[2]))
			var side := "norte" if at.z < -half else ("leste" if at.x > 0.0 else "oeste")
			if not sides.has(side):
				sides[side] = []
			sides[side].append(Transform3D(Basis(Vector3.UP, float(item[3])).scaled(Vector3.ONE * float(item[4])), at))
		for side in sides:
			instance_group(mesh, sides[side])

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
	for k in (16 if level >= 1 else 8):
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
	var sky := (NIGHT_SKY if hard else DAY_SKY) if outer_world else (NIGHT_BG if hard else DAY_BG)
	env.background_color = sky
	for m in [baked, dark, water]:
		if m != null:
			m.set_shader_parameter("haze_color", Vector3(sky.r, sky.g, sky.b))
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
	# A neblina começa depois do sítio para onde se olha e cobre tudo a 4,8 km dele (as serras
	# de fora ficam azuladas; a borda do mundo, a 5 km, nunca se vê).
	for m in [baked, dark, water]:
		if m != null:
			m.set_shader_parameter("haze_near", d + 500.0)
			m.set_shader_parameter("haze_far", d + 4800.0)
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
	arrange_spot_card()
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
	if baked != null and not spots.is_empty() and level >= 2:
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
	if not spot_open.is_empty():
		close_spot()
		return
	if zoom < OVERVIEW:
		# De longe: um sítio de jogo abre o seu cartão; o resto aproxima (como no mapa 2D).
		var far_spot := spot_at(pos, 30.0)
		if not far_spot.is_empty():
			open_spot(far_spot)
			return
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
			if entries[i].beaten and not hud.story_lab:
				# Já vencido: a História outra vez, ou a arena em jogo livre (o modo ARENAS).
				open_spot({"modo": "story_step", "step": i, "pos": ROAD[i], "nome": String(entries[i].name)})
			else:
				play(i)
			return
	for i in rival_at:
		if entries[i].open and (point(rival_at[i]).distance_to(pos) < 44 or point(head(rival_at[i])).distance_to(pos) < 44):
			play(i)
			return
	var spot := spot_at(pos, 44.0)
	if not spot.is_empty():
		open_spot(spot)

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
		paint_spots(true)
		return
	if zoom > 0.42:
		for place in data.get("lugares", []):
			var at := vec(place.pos)
			if visible_at(at) and not spot_names.has(String(place.nome)):
				plaque(point(at) + Vector2(0, 18), tr(place.nome), UiKit.WHITE, 12)
		var arenas: Dictionary = data.get("arenas", {})
		for id in arenas:
			var a: Dictionary = arenas[id]
			var at := vec(a.pos)
			if not a.get("jogavel", false) and visible_at(at) and not spot_names.has(String(a.nome)):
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
	paint_spots(false)

## As insígnias dos sítios de jogo: de longe um ponto com a cor do modo; de perto o ícone do
## modo (o do lobby), o nome do modo e, mais perto, o do sítio.
func paint_spots(far: bool) -> void:
	for spot in spots:
		var p: Vector3 = spot.pos + Vector3(0, 10, 0)
		if not visible_at(p):
			continue
		var at := point(p)
		var colour: Color = MODE_COLORS.get(spot.modo, UiKit.SUN)
		if far:
			ink.draw_circle(at, 11, UiKit.NIGHT)
			ink.draw_circle(at, 8, colour)
			continue
		if hud != null and hud.lobby != null:
			hud.lobby.mode_glyph(ink, at, String(spot.modo), colour)
		else:
			ink.draw_circle(at, 24, colour)
		plaque(at + Vector2(0, 38), tr(String(spot_mode_entry(String(spot.modo)).name)), colour, 12)
		if zoom > 0.42:
			plaque(at + Vector2(0, 62), tr(String(spot.nome)), UiKit.WHITE, 11)
