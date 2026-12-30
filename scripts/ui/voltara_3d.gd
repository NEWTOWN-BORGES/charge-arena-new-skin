extends "res://scripts/ui/voltara_menu.gd"
## Voltara em 3D: a cidade do Blender (tools/blender/voltara_jogo.py → art/voltara/), com a luz
## cozida nas cores, os rivais em miniatura nos seus sítios e as nuvens a passar. Tem a mesma
## interface do mapa 2D (scripts/ui/voltara.gd): setup, play, choose, point, magnify, zoom e as
## listas da base comum. Vai no S23 e no PC; os outros telemóveis ficam com o mapa 2D.
const VideoSettings = preload("res://scripts/settings/video_settings.gd")
const PcLook = preload("res://scripts/presentation/pc_look.gd")
const Lobby = preload("res://scripts/ui/lobby.gd")
const Campaign = preload("res://scripts/progression/campaign.gd")
const MapKey = preload("res://scripts/ui/map_key.gd")
const ArenaRules = preload("res://scripts/gameplay/arena_rules.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const RivalStage = preload("res://scripts/ui/rival_stage.gd")
const RankStage = preload("res://scripts/ui/rank_stage.gd")
const Skins = preload("res://scripts/progression/skins.gd")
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
# De onde se vê o mapa ao abrir em MODOS.
const OPENING_ZOOM := 0.04
const OPENING_FOCUS := Vector2(-70, 170)
# A partir de que zoom se leem os nomes: primeiro os dos modos, e só de perto os dos lugares (de
# longe, a imagem do mapa fica limpa, só com os ícones).
const NAME_ZOOM := 0.34
const PLACE_ZOOM := 0.60
const CELLS := 6
# O sol do Blender (voltara_mapa.setup_light: 42° de altura, a sudoeste): as sombras caem para
# nordeste, 1,11 m de lado por cada metro de altura.
const SHADOW_DIR := Vector3(0.5, 0.0, -0.866)
const SHADOW_RUN := 1.11
const SHADOW_KINDS := ["arvore", "pinheiro", "arbusto", "palmeira"]
# O chão das arenas em miniatura (voltara_court.gdshader), pelo mundo de cada uma: a cor das placas
# e a das juntas que brilham, de dia e na Temporada 2.
const COURTS := {
	"cidade": [Color("33427f"), Color("6fd8ff"), Color("2a2150"), Color("b46bff")],
	"oceano": [Color("1a7d92"), Color("9dfff0"), Color("0c3a48"), Color("3fffd0")],
	"terra": [Color("b9804a"), Color("ffe3a8"), Color("4d2f3a"), Color("ff4f7a")],
	"orbita": [Color("5a4a9c"), Color("9fe6ff"), Color("241740"), Color("ff3a74")],
	"aurora": [Color("4a86bd"), Color("d8f6ff"), Color("353a60"), Color("4ff2ff")],
	"jardim": [Color("4c9a66"), Color("eaffc8"), Color("2b5a48"), Color("9dffb0")],
}
# O mapa é a entrada do jogo. Em MODOS, cada modo tem o seu sítio (um lugar do mapa.json) e cada uma das doze arenas também: o
# JOGO RÁPIDO sorteia uma delas; para jogar numa em especial vai-se ao sítio dela.
const MODE_SPOTS := [
	{"lugar": "Casa do BIT", "modo": "quick", "nome": "Arena ao acaso"},
	{"lugar": "Estádio de Voltara", "modo": "ranked"},
	{"lugar": "Praça do Sol", "modo": "pvp"},
	{"lugar": "Praia de Voltara", "modo": "marathon"},
	{"lugar": "Estufa", "modo": "tatico"},
	{"lugar": "Avenida", "modo": "luta"},
]
# As arenas estão na sua miniatura; estas duas não têm uma, e ficam num lugar.
const ARENA_PLACES := {"treino": "Circuito Aurora", "posto_05": "Posto Eclipse"}
# As miniaturas das primeiras arenas, que saíram do jogo: em MODOS não se veem.
const GONE := ["aurora", "cidade", "terra", "jardim", "orbita"]
# As marcas das arenas: o marco de cada uma, de dia e na Temporada 2 (tools/art/arena_badges.py), pela ordem de Campaign.ARENAS.
const PLATES := preload("res://art/ui/icones/arenas.png")
const PLATE := 192.0
const PLATES_A_ROW := 6
const MODE_COLORS := {"quick": Color("ffcf4a"), "arena": Color("ffffff"),
	"ranked": Color("c79bff"), "pvp": Color("ff5d7a"), "marathon": Color("7ff0c4"), "tatico": Color("ff8a3a"), "luta": Color("ffd23f")}

var data := {}
var BRANCHES := {}
var ROAD: Array = []
var zoom := 0.5
var focus := Vector2.ZERO
var holder: SubViewportContainer
var density := 1.0
var view: SubViewport
var world: Node3D
var cam: Camera3D
var env: Environment
var ink: Control
var pin_root: Node3D
var baked: ShaderMaterial
# Os robôs em miniatura: a mesma luz, sem a matéria do chão e das paredes. E as árvores.
var plain: ShaderMaterial
var leafy: ShaderMaterial
var dark: ShaderMaterial
var water: ShaderMaterial
var court: ShaderMaterial
var court_mesh: MultiMesh
var court_names: Array = []
var courts_in_play := 0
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
# A zona segura (a barra do mapa em cima, a navegação do Android em baixo), dita pelo HUD.
var safe_top := 0.0
var safe_bottom := 0.0
var level := 2
var saved_fps := -1
var outer_world := false
# O que o mapa mostra: "modos" (os sítios de jogo) ou "historia" (a linha do tempo, os rivais e
# as missões). As setas do ecrã andam por stops(): stop é o sítio onde se está.
var lens := "modos"
var stop := -1
var glide_tween: Tween
var spot_skip: Button
var spot_go: Button
var spot_gap: Control
var spot_words: Array[Label] = []
var rival_stage: Control
var rank_stage: RankStage              # na RANQUEADA, os emblemas dos escalões
# As placas de cada desenho: juntam-se, e só depois se desenham, sem se taparem.
var tags: Array = []
var taken: Array[Rect2] = []
var badge_at := {}
var badge_box := {}        # onde está a placa de cada marca, para lhe tocar
var badge_glow := {}       # quanto cada uma está acesa (0 a 1)
var badge_clock := 0
# As mesmas três coisas para as marcas das batalhas da História, pelo passo.
var face_at := {}
var face_box := {}
var face_glow := {}
# Os botões do mapa (os ícones, as setas): nenhuma placa passa por baixo deles.
var reserved: Array[Rect2] = []
var drifting: Array = []
var rival_at := {}
var fingers := {}
var down := Vector2.ZERO
var moved := false
var velocity := Vector2.ZERO
var pulse := 0.0
var dragged_ms := 0
var road_lines := {}       # a linha do tempo no mundo, de batalha em batalha (só a projeção muda com a câmara)
var dot_art: Texture2D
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
	add_child(holder)
	level = detail()
	view = SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = VideoSettings.map_antialiasing() if level >= 2 else Viewport.MSAA_DISABLED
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
	PcLook.window(view)
	if PcLook.on():
		sun = DirectionalLight3D.new()
		sun.look_at_from_position(Vector3.ZERO, Vector3(0.3716, -0.6691, -0.6436), Vector3.UP)
		PcLook.sun(sun, 2000.0)
		sun.light_angular_distance = 0.6
		sun.directional_shadow_pancake_size = 400.0
		sun.shadow_bias = 0.1
		sun.shadow_normal_bias = 1.5
		world.add_child(sun)
	pin_root = Node3D.new()
	world.add_child(pin_root)
	ink = Control.new()
	MapKey.icon_filter(ink)
	ink.mouse_filter = MOUSE_FILTER_IGNORE
	ink.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ink.draw.connect(paint)
	add_child(ink)
	load_data()
	build_world()
	resized.connect(sync)
	visibility_changed.connect(cap_fps)
	fit_view()

# ------------------------------------------------------------------------------------
# Os dados e o mundo
# ------------------------------------------------------------------------------------
## O mapa desenha-se nos píxeis do ecrã, e não nos 720 de largura dos menus (UiKit.sharpen).
func fit_view() -> void:
	density = UiKit.sharpen(holder, size, 2.0 if level >= 2 else 1.0)

## A janela 3D não se desenhou (o telemóvel não conseguiu criá-la): vem vazia ou de uma cor só. Lê-se uma vez, ao abrir.
func blank() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	var shot: Image = view.get_texture().get_image()
	if shot == null or shot.is_empty() or shot.get_width() < 8:
		return true
	var first := shot.get_pixel(shot.get_width() / 2, shot.get_height() / 2)
	for i in 64:
		var other := shot.get_pixel(int((i % 8 + 0.5) / 8.0 * shot.get_width()), int((i / 8 + 0.5) / 8.0 * shot.get_height()))
		if not other.is_equal_approx(first):
			return false
	return true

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

## Os sítios dos modos e das arenas, com a posição e o nome que vêm do mapa.json.
func build_spots() -> void:
	spots.clear()
	spot_names.clear()
	var arenas: Dictionary = data.get("arenas", {})
	var places := {}
	for place in data.get("lugares", []):
		places[String(place.nome)] = place
	for entry in MODE_SPOTS:
		if places.has(entry.lugar):
			var spot: Dictionary = entry.duplicate()
			spot.pos = vec(places[entry.lugar].pos)
			spot.nome = String(entry.get("nome", entry.lugar))
			spots.append(spot)
	for id in Campaign.ARENAS:
		var at: Dictionary = places.get(ARENA_PLACES[id], {}) if ARENA_PLACES.has(id) else arenas.get(id, {})
		if not at.is_empty():
			spots.append({"modo": "arena", "arg": id, "pos": vec(at.pos), "nome": String(at.nome)})
	for spot in spots:
		spot_names[spot.nome] = true
	# Da esquerda para a direita do mapa: as setas do ecrã andam para o lado que mostram.
	spots.sort_custom(func(a, b): return a.pos.x < b.pos.x)

func spot_mode_entry(id: String) -> Dictionary:
	for entry in Lobby.MODES:
		if entry.id == id:
			return entry
	return {"id": id, "name": id.to_upper(), "about": ""}

func spot_at(pos: Vector2, reach: float) -> Dictionary:
	# Tocar na placa de uma marca; a acesa, que está por cima, primeiro.
	var plates: Array = badge_box.keys().filter(func(k): return (badge_box[k] as Rect2).grow(10.0).has_point(pos))
	if not plates.is_empty():
		plates.sort_custom(func(a, b): return float(badge_glow.get(a, 0.0)) > float(badge_glow.get(b, 0.0)))
		return spots[plates[0]]
	var best := {}
	var best_d := reach
	for k in spots.size():
		var p: Vector3 = spots[k].pos + Vector3(0, 10, 0)
		if not visible_at(p):
			continue
		# A insígnia pode estar um pouco ao lado, para não tapar a vizinha.
		var d: float = Vector2(badge_at.get(k, point(p))).distance_to(pos)
		if d < best_d:
			best_d = d
			best = spots[k]
	return best

## Troca entre os modos e a História: os robôs, as nuvens dos sítios fechados e a linha do tempo
## são da História; as insígnias dos sítios de jogo são dos modos.
func set_lens(which: String) -> void:
	lens = which
	stop = -1
	close_spot()
	close_list()
	if pin_root != null:
		pin_root.visible = lens == "historia"
	badge_at.clear()
	face_at.clear()
	face_box.clear()
	show_minis()
	if lens == "historia" and zoom == OPENING_ZOOM and focus == OPENING_FOCUS and not ROAD.is_empty():
		# Do alto dos MODOS, a HISTÓRIA abre como sempre: de perto, na batalha em que se vai.
		zoom = 0.5
		focus = Vector2(ROAD[current].x, ROAD[current].z)
	sync()
	if lens == "modos" and not spots.is_empty():
		look_at_spot()

## As miniaturas das arenas: a de dia ou a da Temporada 2; em MODOS, só as das arenas que se jogam.
func show_minis() -> void:
	for name in arena_nodes:
		var id := String(name).trim_prefix("arena_")
		var shown := true
		if id.ends_with("_noite"):
			shown = hard
		elif arena_nodes.has(String(name) + "_noite"):
			shown = not hard
		arena_nodes[name].visible = shown and not (lens == "modos" and GONE.has(id.trim_suffix("_noite")))
	if court_mesh != null:
		court_mesh.visible_instance_count = courts_in_play if lens == "modos" else -1

## MODOS visto de cima: todos os sítios de uma vez, com o JOGO RÁPIDO ao meio.
func overview() -> void:
	if glide_tween != null:
		glide_tween.kill()
	zoom = OPENING_ZOOM
	focus = OPENING_FOCUS
	sync()

## Ao passar para os MODOS, há sempre um sítio de jogo à frente: se não há nenhum perto do meio do ecrã, a câmara vai ao
## mais próximo.
func look_at_spot() -> void:
	var middle := size * Vector2(0.5, 0.45)
	var best: Dictionary = spots[0]
	for spot in spots:
		var p: Vector3 = spot.pos + Vector3(0, 10, 0)
		if visible_at(p) and point(p).distance_to(middle) < minf(size.x, size.y) * 0.45:
			return
		if aim_at(spot.pos, zoom).distance_to(focus) < aim_at(best.pos, zoom).distance_to(focus):
			best = spot
	glide(aim_at(best.pos, zoom), zoom)

## Para onde a câmara olha para pôr um sítio um pouco acima do meio do ecrã. O que está no alto de uma torre, ou a flutuar,
## vê-se para lá do chão que tem por baixo.
func aim_at(p: Vector3, at_zoom: float) -> Vector2:
	var pitch := deg_to_rad(lerpf(64.0, 44.0, at_zoom))
	var aim := Vector2(p.x, p.z + 40.0)
	for i in 3:
		aim.y = p.z + 40.0 - maxf(p.y - ground_y(aim.x, aim.y), 0.0) / tan(pitch)
	return aim

## Os sítios por onde andam as setas: os de jogo, ou as batalhas abertas por ordem.
func stops() -> Array:
	if lens == "modos":
		return spots
	var out: Array = []
	for i in ROAD.size():
		if entries[i].open:
			out.append(step_spot(i))
	return out

func step_spot(i: int, retry: bool = false) -> Dictionary:
	return {"modo": "story_step", "step": i, "pos": ROAD[i] if i < ROAD.size() else rival_at.get(i, Vector3(focus.x, 0, focus.y)),
		"nome": String(entries[i].name), "retry": retry}

func same_stop(a: Dictionary, b: Dictionary) -> bool:
	return a.modo == b.modo and a.get("step", -1) == b.get("step", -1) and a.nome == b.nome

## Uma seta do ecrã: o sítio (ou a batalha) seguinte ou anterior. A primeira vez abre o que está
## mais perto; na História, a batalha em que se vai.
func step_by(dir: int) -> void:
	var list := stops()
	if list.is_empty():
		return
	if stop < 0 or stop >= list.size():
		stop = 0
		var best := INF
		for k in list.size():
			var d := Vector2(list[k].pos.x, list[k].pos.z).distance_to(focus)
			if lens == "historia":
				d = absf(int(list[k].step) - current)
			if d < best:
				best = d
				stop = k
	else:
		stop = wrapi(stop + dir, 0, list.size())
	open_spot(list[stop])

## De volta de uma batalha: a câmara segue a linha do tempo até ao passo e abre o cartão.
func arrive(step: int, retry: bool) -> void:
	if step >= 0 and step < entries.size():
		open_spot(step_spot(step, retry), 1.2)

func pick(index: int) -> void:
	open_spot(step_spot(index))

## A câmara desliza até ao sítio (de longe, sobe um pouco a meio do caminho).
func glide(to: Vector2, to_zoom: float, seconds: float = 0.55) -> void:
	velocity = Vector2.ZERO
	if glide_tween != null:
		glide_tween.kill()
	var from := focus
	var from_zoom := zoom
	var lift := clampf(from.distance_to(to) / 900.0, 0.0, 0.3)
	glide_tween = create_tween()
	glide_tween.tween_method(func(t: float):
		focus = from.lerp(to, t)
		zoom = clampf(lerpf(from_zoom, to_zoom, t) - lift * sin(PI * t), 0.0, 1.0)
		sync(), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## O cartão do sítio: o nome, o modo, a frase e a imagem do modo, e JOGAR. Numa arena, o dono dela, que é quem lá espera; nas
## batalhas da História, o rival, e no LAB também SALTAR BATALHA.
func open_spot(spot: Dictionary, seconds: float = 0.55) -> void:
	if spot_card == null:
		build_spot_card()
	spot_open = spot
	var story_step: bool = spot.modo == "story_step"
	var arena: String = String(spot.get("arg", "")) if spot.modo == "arena" else ""
	var list := stops()
	for k in list.size():
		if same_stop(list[k], spot):
			stop = k
	var mode := spot_mode_entry("bosses" if story_step else String(spot.modo))
	var colour: Color = MODE_COLORS.get(spot.modo, UiKit.SUN) if arena == "" else ArenaTheme.THEMES[arena].accent
	spot_title.text = tr(String(spot.nome)).to_upper()
	spot_mode.text = tr(String(mode.name))
	spot_mode.add_theme_color_override("font_color", colour)
	spot_about.text = tr(String(mode.get("about", "")))
	spot_go.text = "JOGAR"
	var textures: Dictionary = hud.lobby.mode_textures if hud != null and hud.lobby != null else {}
	if hud != null and hud.lobby != null:
		hud.lobby.load_mode_pictures()
	spot_picture.texture = textures.get("bosses" if story_step else String(spot.modo))
	rival_wanted = ["", ""]
	if arena != "":
		var boss: int = Campaign.owner_of(arena)
		var wear: int = arena_rival(boss)
		spot_mode.text = owner_line(arena)
		spot_about.text = tr(String(Campaign.arena_level(arena).challenge))
		rival_stage.show_rival(wear, {"tag": tr("ARENA"), "title": spot_title.text, "place": tr(String(Skins.CATALOG[wear].name)), "note": spot_about.text})
		show_rival_pictures(hud.arena_scene(arena, hard), wear)
	if story_step:
		var step := int(spot.step)
		var e: Dictionary = entries[step]
		var main: bool = step < ROAD.size()
		var retry: bool = spot.get("retry", false)
		spot_mode.text = (tr("BATALHA %d/%d") % [step + 1, ROAD.size()] if main else tr("MISSÃO")) + (" · ✓" if e.beaten else "")
		if retry:
			spot_go.text = "TENTAR DE NOVO"
		rival_stage.show_rival(int(e.skin), {"tag": tr("BATALHA %d/%d") % [step + 1, ROAD.size()] if main else tr("MISSÃO"), "number": step + 1, "beaten": entries.slice(0, ROAD.size()).map(func(one): return bool(one.beaten)), "retry": retry,
			"title": spot_title.text, "place": tr(String(e.get("arena", ""))).to_upper(),
			"note": tr("Foi por pouco. Tenta outra vez!") if retry else "" if e.beaten else tr("Lê a BD, joga a batalha e vê como acaba.")})
		var foe: int = int((Story.ORDER_HARD if hard else Story.ORDER)[step]) if main else int(e.skin)
		show_rival_pictures(RivalStage.SCENE % ("arena_%s%d" % ["s2_" if hard else "", foe]), int(e.skin))
	spot_picture.custom_minimum_size.y = 250
	# Onde há um rival manda a imagem dele, com as palavras por cima; nos outros sítios, a do modo.
	var faced: bool = story_step or arena != ""
	rival_stage.visible = faced
	# Na RANQUEADA, os emblemas dos escalões a transformarem-se uns nos outros.
	var ladder: bool = String(spot.modo) == "ranked" and hud != null and hud.ranked != null
	rank_stage.visible = ladder
	if ladder:
		rank_stage.start(hud, spot_picture.texture, spot_title.text)
		faced = true
	else:
		rank_stage.stop()
	for words in spot_words:
		words.visible = not faced
	spot_skip.visible = story_step and hud != null and hud.story_can_skip
	spot_gap.visible = not faced
	spot_picture.visible = not faced and spot_picture.texture != null
	spot_card.show()
	arrange_spot_card()
	# A câmara aproxima-se do sítio (que fica por cima do cartão).
	var closer := maxf(zoom, 0.52)
	glide(aim_at(spot.pos, closer), closer, seconds)

func owner_line(arena: String) -> String:
	return tr("ARENA") + " · " + String(Skins.CATALOG[Campaign.owner_of(arena)].name)

## Quem espera numa arena: o dono dela e, na Temporada 2, como ela o deixou.
func arena_rival(boss: int) -> int:
	if not hard or boss == Story.MAGNUS:
		return boss
	return maxi(boss, Skins.hard_of_boss(boss))

## As imagens de um rival (a arena e ele) vêm do disco noutra thread, para o mapa não parar a meio do caminho, e entram no
## cartão quando chegam.
var rival_wanted := ["", ""]
var pictures_coming: Array[String] = []

func show_rival_pictures(scene: String, skin: int) -> void:
	rival_wanted = [scene, RivalStage.ART % skin]
	for path in rival_wanted:
		if ResourceLoader.exists(path) and not pictures_coming.has(path) and ResourceLoader.load_threaded_request(path) == OK:
			pictures_coming.append(path)
	if not ResourceLoader.exists(rival_wanted[1]) and hud != null:
		rival_stage.fighter_ready(hud.robot_art.get(skin))

func receive_pictures() -> void:
	for path in pictures_coming.duplicate():
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		pictures_coming.erase(path)
		var picture: Texture2D = ResourceLoader.load_threaded_get(path)          # (a que já não se quer larga-se aqui)
		if path == rival_wanted[0]:
			rival_stage.scene_ready(picture)
		elif path == rival_wanted[1]:
			rival_stage.fighter_ready(picture)

func _exit_tree() -> void:
	# O mapa pode ser substituído enquanto a imagem de um rival ainda vem do disco.
	for path in pictures_coming:
		ResourceLoader.load_threaded_get(path)
	pictures_coming.clear()

func close_spot() -> void:
	spot_open = {}
	rival_wanted = ["", ""]
	if spot_card != null:
		spot_card.hide()
		spot_picture.texture = null
		rival_stage.clear_pictures()
		rank_stage.stop()

func build_spot_card() -> void:
	spot_card = PanelContainer.new()
	var face: StyleBoxFlat = UiKit.panel_style(UiKit.PANEL, Color.TRANSPARENT, 30).duplicate()
	face.corner_radius_top_left = 0          # a imagem enche o cartão até à borda
	face.set_content_margin_all(0)
	face.content_margin_bottom = 16
	spot_card.add_theme_stylebox_override("panel", face)
	add_child(spot_card)
	var sheet = VBoxContainer.new()
	sheet.add_theme_constant_override("separation", 12)
	spot_card.add_child(sheet)
	spot_picture = TextureRect.new()
	spot_picture.custom_minimum_size = Vector2(0, 120)
	spot_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spot_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	spot_picture.clip_contents = true
	sheet.add_child(spot_picture)
	rival_stage = RivalStage.new()
	sheet.add_child(rival_stage)
	rank_stage = RankStage.new()
	sheet.add_child(rank_stage)
	var inside = MarginContainer.new()
	for edge in ["margin_left", "margin_right"]:
		inside.add_theme_constant_override(edge, 20)
	sheet.add_child(inside)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	inside.add_child(column)
	spot_mode = hud.caption("", 19)
	column.add_child(spot_mode)
	spot_title = hud.label("", 27, UiKit.WHITE, true)
	spot_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(spot_title)
	spot_about = hud.label("", 17, UiKit.MUTED)
	spot_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(spot_about)
	spot_words.assign([spot_mode, spot_title, spot_about])
	spot_skip = hud.make_button("SALTAR BATALHA", false)
	spot_skip.custom_minimum_size = Vector2(0, UiKit.DOCK)
	spot_skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spot_skip.pressed.connect(func():
		var step := int(spot_open.get("step", -1))
		close_spot()
		if step >= 0:
			skip(step))
	spot_gap = Control.new()
	spot_gap.custom_minimum_size.y = 10
	column.add_child(spot_gap)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	# (Fecha-se com o voltar da barra do mapa, ou tocando no mapa.)
	column.add_child(row)
	row.add_child(spot_skip)
	var go = hud.make_button("JOGAR", true)
	spot_go = go
	go.custom_minimum_size = Vector2(0, UiKit.DOCK)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.size_flags_stretch_ratio = 1.6
	go.add_theme_font_size_override("font_size", 30)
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
	var side := maxf(UiKit.SIDE, (size.x - 760.0) * 0.5)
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
	plain = ShaderMaterial.new()
	plain.shader = preload("res://shaders/voltara_baked.gdshader")
	dark = plain.duplicate()
	dark.set_shader_parameter("silhouette", 1.0)
	baked = plain
	leafy = plain
	water = ShaderMaterial.new()
	water.shader = preload("res://shaders/voltara_water.gdshader")
	if level >= 2:
		# No S23 e no PC, as superfícies têm matéria (relva, asfalto, lajes, areia, rocha, telhas,
		# vidro) e a água sabe a profundidade.
		var noise: Texture2D = load(DIR + "ruido.png")
		baked = ShaderMaterial.new()
		baked.shader = preload("res://shaders/voltara_baked_hd.gdshader") if not PcLook.on() else load(PcLook.CITY)
		baked.set_shader_parameter("ruido", noise)
		leafy = baked.duplicate()
		leafy.set_shader_parameter("foliage", 1.0)
		water.shader = preload("res://shaders/voltara_water_hd.gdshader")
		water.set_shader_parameter("ruido", noise)
		water.set_shader_parameter("fundo", load(DIR + "fundo.res"))
		var lagoons: Array = []
		for id in data.get("arenas", {}):
			var at := vec(data.arenas[id].pos)
			if at.y < -2.0 and lagoons.size() < 6:
				lagoons.append(Vector4(at.x, at.z, 62.0 if String(id).begins_with("siege") else 40.0, 0.0))
		water.set_shader_parameter("lagoons", lagoons)
		water.set_shader_parameter("lagoon_count", lagoons.size())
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
	build_courts()
	# Na versão compacta este ficheiro só contém os amigos da cidade.
	if ResourceLoader.exists(DIR + "robos.glb"):
		var tmp: Node = (load(DIR + "robos.glb") as PackedScene).instantiate()
		for node in tmp.find_children("robo_*", "MeshInstance3D", true, false):
			robot_meshes[int(String(node.name).trim_prefix("robo_"))] = (node as MeshInstance3D).mesh
		tmp.free()
	# No S23 e no PC, quem está redesenhado no jogo também o está no mapa.
	if (level >= 2 or not robot_meshes.has(0)) and ResourceLoader.exists(DIR + "robos_novos.glb"):
		var fresh: Node = (load(DIR + "robos_novos.glb") as PackedScene).instantiate()
		for node in fresh.find_children("robo_*", "MeshInstance3D", true, false):
			var skin := int(String(node.name).get_slice("_", 1))
			if not robot_meshes.has(skin) or Robots.use_new(String(Robots.NEW_ROBOTS.get(skin, ""))):
				robot_meshes[skin] = (node as MeshInstance3D).mesh
		fresh.free()
	build_instances()
	build_clouds()
	if sun != null:
		# Na versão para PC, o que a luz do Cycles pintou faz também sombra verdadeira: prédios, árvores e serras.
		for node in world.find_children("*", "GeometryInstance3D", true, false):
			if node.material_override == baked or node.material_override == leafy:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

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

## O chão das arenas do jogo original: um octógono (o recorte da arena "torre") por arena, com as
## placas, as linhas e o escudo da arena a sério. Uma só chamada de desenho para todos.
func build_courts() -> void:
	var arenas: Dictionary = data.get("arenas", {})
	for id in arenas:
		if COURTS.has(String(arenas[id].get("mundo", ""))) and not GONE.has(id):
			court_names.append(id)
	# As que saíram do jogo no fim da lista: em MODOS desenham-se só as outras.
	courts_in_play = court_names.size()
	for id in GONE:
		if COURTS.has(String(arenas.get(id, {}).get("mundo", ""))):
			court_names.append(id)
	if level < 2 or court_names.is_empty():
		return
	court = ShaderMaterial.new()
	court.shader = preload("res://shaders/voltara_court.gdshader")
	court.set_shader_parameter("ruido", load(DIR + "ruido.png"))
	var rim: Array = ArenaRules.outline_points("torre")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in rim.size():
		var a: Vector2 = rim[k]
		var b: Vector2 = rim[(k + 1) % rim.size()]
		for corner in [[Vector2.ZERO, 0.0], [a, 0.0], [b, 0.0], [a, 0.0], [a, -0.5], [b, -0.5], [a, 0.0], [b, -0.5], [b, 0.0]]:
			st.set_uv(corner[0])
			st.add_vertex(Vector3(corner[0].x, corner[1], corner[0].y))
	court_mesh = MultiMesh.new()
	court_mesh.transform_format = MultiMesh.TRANSFORM_3D
	court_mesh.use_colors = true
	court_mesh.use_custom_data = true
	court_mesh.mesh = st.commit()
	court_mesh.instance_count = court_names.size()
	for k in court_names.size():
		var a: Dictionary = arenas[court_names[k]]
		var s := float(a.get("escala", 1.0))
		var lift := 0.17 if a.mundo == "jardim" else 0.05
		court_mesh.set_instance_transform(k, Transform3D(Basis(Vector3.UP, deg_to_rad(float(a.get("rot", 0.0)))).scaled(Vector3.ONE * s), vec(a.pos) + Vector3(0, lift * s, 0)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = court_mesh
	node.material_override = court
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(node)

## As cores do chão das arenas, de dia ou na Temporada 2.
func paint_courts() -> void:
	if court_mesh == null:
		return
	for k in court_names.size():
		var tones: Array = COURTS[data.arenas[court_names[k]].mundo]
		court_mesh.set_instance_custom_data(k, tones[2 if hard else 0])
		court_mesh.set_instance_color(k, tones[3 if hard else 1])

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
			node.material_override = leafy
			far_trees.append(node)
	# No A15 e no 15C ficam só as árvores de longe.
	if level >= 2:
		for key in near:
			var node := instance_group(protos[String(key).get_slice("@", 0)], near[key])
			node.visible = false
			node.material_override = leafy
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
			instance_group(mesh, sides[side]).material_override = leafy

## O assento de uma árvore no chão: um tom leve mesmo debaixo da copa.
func tree_shadow(mesh: Mesh, t: Transform3D) -> Transform3D:
	var box := mesh.get_aabb()
	var s := t.basis.get_scale().x
	var radius := maxf(box.size.x, box.size.z) * 0.5 * s
	# As árvores do mato estão 0,2 m enterradas (voltara_mapa.scatter_all): a mancha fica um
	# pouco acima do chão, também onde o terreno sobe para o lado da sombra.
	var at := t.origin + SHADOW_DIR * radius * 0.25
	at.y = maxf(t.origin.y, ground_y(at.x, at.z)) + 0.45
	var side := Vector3(-SHADOW_DIR.z, 0.0, SHADOW_DIR.x)
	return Transform3D(Basis(SHADOW_DIR * radius * 1.1, Vector3.UP, side * radius * 1.05), at)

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
	road_lines.clear()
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
		bot.material_override = dark if shadow else plain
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
	for m in [baked, plain, leafy, dark, water, court, drift_mat, fog_mat, blob_mat]:
		if m != null:
			m.set_shader_parameter("night", n)
	var sky := (NIGHT_SKY if hard else DAY_SKY) if outer_world else (NIGHT_BG if hard else DAY_BG)
	env.background_color = sky
	paint_courts()
	for m in [baked, plain, leafy, dark, water, court]:
		if m != null:
			m.set_shader_parameter("haze_color", Vector3(sky.r, sky.g, sky.b))
	show_minis()

# ------------------------------------------------------------------------------------
# A câmara
# ------------------------------------------------------------------------------------
var sun: DirectionalLight3D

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
	var margin := lerpf(half * 0.4, 0.0, zoom)          # à volta da ilha há mais mundo: pode-se chegar à borda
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
	if sun != null:
		# O mapa de sombras cobre o que se vê, e não mais: ao aproximar, ficam mais finas.
		sun.directional_shadow_max_distance = d * 1.9 + 150.0
	# As nuvens a passar ficam em silhueta quando se aproxima (nunca desaparecem de todo);
	# as que tapam os sítios fechados ficam mais cheias.
	update_trees()
	# A neblina começa depois do sítio para onde se olha e cobre tudo a 4,8 km dele (as serras
	# de fora ficam azuladas; a borda do mundo, a 5 km, nunca se vê).
	for m in [baked, plain, leafy, dark, water, court]:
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
	var o := cam.project_ray_origin(pos * density)
	var dir := cam.project_ray_normal(pos * density)
	if absf(dir.y) < 1e-4:
		return Vector3(focus.x, y, focus.y)
	return o + dir * ((y - o.y) / dir.y)

func point(p) -> Vector2:
	if cam == null or not cam.is_inside_tree():
		return Vector2.ZERO
	var at: Vector3 = p if p is Vector3 else Vector3(p.x, 0.0, p.y)
	return cam.unproject_position(at) / density

func sync():
	fit_view()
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
	if not pictures_coming.is_empty():
		receive_pictures()
	if not is_visible_in_tree():
		return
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
	if lens == "historia" and level >= 2 and ink != null:
		# A linha até à próxima batalha brilha: 15 vezes por segundo chegam (a mexer, o sync já desenha a cada imagem).
		pulse += delta
		if pulse >= 1.0 / 15.0:
			pulse = 0.0
			ink.queue_redraw()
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
			if glide_tween != null:
				glide_tween.kill()
			down = pos
			moved = not fingers.is_empty()
			fingers[id] = pos
			velocity = Vector2.ZERO
			dragged_ms = Time.get_ticks_msec()
		elif fingers.has(id):
			fingers.erase(id)
			if Time.get_ticks_msec() - dragged_ms > 90:
				velocity = Vector2.ZERO    # o dedo já estava parado: o mapa fica onde ele o deixou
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
			var now := Time.get_ticks_msec()
			velocity = velocity.lerp(shift / clampf((now - dragged_ms) / 1000.0, 1.0 / 120.0, 0.1), 0.45)
			dragged_ms = now
			sync()
	accept_event()

func choose(pos: Vector2):
	if is_instance_valid(menu):
		close_list()
		return
	if not spot_open.is_empty():
		close_spot()
		return
	var near: float = 30.0 if zoom < OVERVIEW else 58.0
	if lens == "historia":
		# A marca de uma batalha; a acesa, que está por cima, primeiro.
		var plates: Array = face_box.keys().filter(func(i): return entries[i].open and (face_box[i] as Rect2).grow(10.0).has_point(pos))
		if not plates.is_empty():
			plates.sort_custom(func(a, b): return float(face_glow.get(a, 0.0)) > float(face_glow.get(b, 0.0)))
			pick(plates[0])
			return
		if zoom >= OVERVIEW:
			for band in active:
				if BRANCHES.has(band) and point(BRANCHES[band]).distance_to(pos) < 62:
					list_band(band)
					return
		for i in ROAD.size():
			if entries[i].open and (point(ROAD[i]).distance_to(pos) < near or point(head(ROAD[i])).distance_to(pos) < near):
				pick(i)
				return
		if zoom >= OVERVIEW:
			for i in rival_at:
				if entries[i].open and (point(rival_at[i]).distance_to(pos) < 44 or point(head(rival_at[i])).distance_to(pos) < 44):
					pick(i)
					return
	else:
		var spot := spot_at(pos, 30.0 if zoom < OVERVIEW else 44.0)
		if not spot.is_empty():
			open_spot(spot)
			return
	if zoom < OVERVIEW:
		# De longe, um toque no mapa aproxima (como no mapa 2D).
		var g := ground_point(pos)
		glide(Vector2(g.x, g.z), 0.5, 0.35)

func head(at: Vector3) -> Vector3:
	return at + Vector3(0, 1.8 + ROBOT_SCALE * 2.2, 0)

# ------------------------------------------------------------------------------------
# As placas por cima do 3D
# ------------------------------------------------------------------------------------
func visible_at(p: Vector3) -> bool:
	return cam != null and cam.is_inside_tree() and not cam.is_position_behind(p) and Rect2(Vector2(-60, -60), size + Vector2(120, 120)).has_point(point(p))

## Uma placa: junta-se às outras, e flush_tags desenha-as por ordem de importância. As que se
## tocam (modos, rivais e bandos) vão numa pílula de vidro, como os botões do mapa; os nomes dos
## sítios e das zonas são só texto, para não encher o mapa de caixas.
func plaque(at: Vector2, text: String, color: Color, px: int = 15, weight: int = 1):
	tags.append([weight, at, text, color, px])

## Desenha as placas sem se taparem: a mais importante fica no sítio; a que não couber desce ou
## sobe um pouco, e só sai se nem assim houver lugar. Nenhuma fica por baixo da barra do mapa.
func flush_tags() -> void:
	var order := range(tags.size())
	order.sort_custom(func(a, b): return tags[a][0] > tags[b][0] or (tags[a][0] == tags[b][0] and a < b))
	var font = UiKit.label_font()
	for k in order:
		var tag: Array = tags[k]
		var solid: bool = tag[0] >= 4
		var high := 24.0 if solid else 18.0
		var big: int = tag[4] + 3
		var w: float = font.get_string_size(tag[2], HORIZONTAL_ALIGNMENT_LEFT, -1, big).x + (26.0 if solid else 6.0)
		var box := Rect2(tag[1] - Vector2(w / 2, high * 0.5), Vector2(w, high))
		if box.end.x < 0.0 or box.position.x > size.x:
			continue
		box.position.x = clampf(box.position.x, 4.0, maxf(4.0, size.x - w - 4.0))
		for shift in [0.0, 27.0, -27.0, 54.0]:
			var spot := Rect2(box.position + Vector2(0, shift), box.size)
			if spot.position.y < safe_top or taken.any(func(t: Rect2): return t.intersects(spot)):
				continue
			taken.append(spot)
			if solid:
				UiKit.slab(ink, spot, UiKit.GLASS, 5.0)
				ink.draw_string(font, spot.position + Vector2(13, 18), tag[2], HORIZONTAL_ALIGNMENT_LEFT, -1, big, tag[3])
			else:
				var at := spot.position + Vector2(3, 14)
				ink.draw_string_outline(font, at, tag[2], HORIZONTAL_ALIGNMENT_LEFT, -1, big, 6, Color(UiKit.NIGHT, 0.75))
				ink.draw_string(font, at, tag[2], HORIZONTAL_ALIGNMENT_LEFT, -1, big, tag[3])
			break
	tags.clear()

## A linha do tempo: um caminho pelo ar de batalha em batalha. Dourado no que já passou, a
## correr até à próxima e apagado no resto.
func paint_road() -> void:
	var dots := PackedVector2Array()
	var screen := Rect2(Vector2.ZERO, size).grow(8.0)
	for i in ROAD.size() - 1:
		var done: bool = entries[i].beaten and entries[i + 1].beaten
		var next: bool = entries[i].beaten and not entries[i + 1].beaten
		var line := PackedVector2Array()
		for p in road_line(i):
			if cam.is_position_behind(p):
				break
			line.append(point(p))
		if line.size() < 2:
			continue
		if done or next:
			ink.draw_polyline(line, Color(UiKit.NIGHT, 0.75), 11.0, true)
			ink.draw_polyline(line, UiKit.SUN if done else Color(UiKit.SUN, 0.35), 6.0, true)
		if next:
			var run := fmod(Time.get_ticks_msec() / 900.0, 1.0) if level >= 2 else 0.5
			for k in 5:
				var at := (k + run) / 5.0 * (line.size() - 1)
				var n := mini(int(at), line.size() - 2)
				ink.draw_circle(line[n].lerp(line[n + 1], at - n), 6.5, UiKit.SUN)
		elif not done:
			var walk := 0.0
			for k in line.size() - 1:
				var piece := line[k].distance_to(line[k + 1])
				# Um troço todo fora do ecrã não tem pontos (de perto são milhares).
				if not screen.intersects(Rect2(line[k], Vector2.ZERO).expand(line[k + 1]).grow(1.0)):
					walk = fposmod(walk - piece, 17.0)
					continue
				while walk < piece:
					var at := line[k].lerp(line[k + 1], walk / maxf(piece, 0.01))
					if screen.has_point(at):
						dots.append(at)
					walk += 17.0
				walk -= piece
	draw_dots(dots, 4.6, Color(UiKit.NIGHT, 0.6))
	draw_dots(dots, 3.0, Color(UiKit.WHITE, 0.9))

## A curva da batalha i à seguinte, no mundo.
func road_line(i: int) -> PackedVector3Array:
	if not road_lines.has(i):
		var a: Vector3 = ROAD[i] + Vector3(0, 4, 0)
		var b: Vector3 = ROAD[i + 1] + Vector3(0, 4, 0)
		var side := Vector3(b.z - a.z, 0, a.x - b.x) * (0.14 if i % 2 == 0 else -0.14)
		var bend := (a + b) * 0.5 + side + Vector3(0, minf(60.0, a.distance_to(b) * 0.16), 0)
		var way := PackedVector3Array()
		for k in 29:
			var t := k / 28.0
			var p := a.lerp(bend, t).lerp(bend.lerp(b, t), t)
			p.y = maxf(p.y, ground_y(p.x, p.z) + 4.0)
			way.append(p)
		road_lines[i] = way
	return road_lines[i]

## Muitos pontos iguais numa só chamada de desenho (um draw_circle por ponto dava milhares).
func draw_dots(at: PackedVector2Array, r: float, colour: Color) -> void:
	if at.is_empty():
		return
	var points := PackedVector2Array()
	var indices := PackedInt32Array()
	for p in at:
		var first := points.size()
		for k in 8:
			points.append(p + Vector2.from_angle(TAU * k / 8.0) * r)
		for k in range(1, 7):
			indices.append_array([first, first + k, first + k + 1])
	var colours := PackedColorArray()
	colours.resize(points.size())
	colours.fill(colour)
	RenderingServer.canvas_item_add_triangle_array(ink.get_canvas_item(), indices, points, colours)

func paint():
	if entries.is_empty() or cam == null or not cam.is_inside_tree():
		return
	taken.assign(reserved)
	tags.clear()
	if lens == "historia":
		paint_road()
	if zoom < OVERVIEW:
		if lens == "historia":
			paint_faces(true)
			for band in active:
				if BRANCHES.has(band) and visible_at(BRANCHES[band]):
					ink.draw_circle(point(BRANCHES[band]), 8, UiKit.NIGHT)
					ink.draw_circle(point(BRANCHES[band]), 5, UiKit.CYAN)
		else:
			paint_spots(true)
		for region in data.get("regioes", []):
			var at := vec(region.pos)
			if visible_at(at):
				plaque(point(at), tr(region.nome), Color(UiKit.WHITE, 0.8), 12)
		flush_tags()
		return
	if lens == "historia":
		paint_story()
	else:
		paint_spots(false)
	if zoom > PLACE_ZOOM:
		# O nome de um bando já diz o lugar: não se repete.
		var said := {}
		for tag in tags:
			said[tag[2]] = true
		for place in data.get("lugares", []):
			var at := vec(place.pos)
			if visible_at(at) and not said.has(tr(place.nome)) and not (lens == "modos" and spot_names.has(String(place.nome))):
				plaque(point(at) + Vector2(0, 18), tr(place.nome), UiKit.WHITE, 12)
		var arenas: Dictionary = data.get("arenas", {})
		for id in arenas:
			var a: Dictionary = arenas[id]
			var at := vec(a.pos)
			if not a.get("jogavel", false) and visible_at(at) and not (lens == "modos" and GONE.has(id)):
				plaque(point(at) + Vector2(0, 18), tr(a.nome), Color("ffe3a0"), 12)
	flush_tags()

## As marcas das batalhas, na linha do tempo: a cara de cada rival, com o número. As vencidas têm a cor da ação e o visto; a
## próxima é maior e pulsa; as fechadas ficam às escuras, com o cadeado. A escolhida (ou, sem cartão aberto, a que está mais
## perto do meio do ecrã) cresce, acende e diz quem é e onde, como as dos sítios de jogo.
func paint_faces(far: bool) -> void:
	face_at.clear()
	face_box.clear()
	var big := {}
	for i in ROAD.size():
		var open: bool = entries[i].open
		if not far and not open and (i == 0 or not entries[i - 1].open):
			continue          # de perto, um sítio fechado é só nuvens
		var p: Vector3 = ROAD[i] + Vector3(0, 10, 0) if far else head(ROAD[i])
		if visible_at(p):
			face_at[i] = point(p)
			big[i] = 0.84 if not open else 1.2 if is_next(i) else 1.0
	spread(face_at, 78.0 if far else 124.0, big)
	var lit := lit_face()
	var now := Time.get_ticks_msec()
	var step: float = clampf((now - badge_clock) / 1000.0, 0.0, 0.1) * 6.0
	badge_clock = now
	var moving := false
	var order: Array = face_at.keys()
	order.sort_custom(func(a, b): return float(face_glow.get(a, 0.0)) < float(face_glow.get(b, 0.0)))
	for i in order:
		var aim := 1.0 if i == lit else 0.0
		var glow: float = move_toward(float(face_glow.get(i, 0.0)), aim, step)
		face_glow[i] = glow
		moving = moving or not is_equal_approx(glow, aim)
		paint_face(i, face_at[i], far, snappedf(glow * glow * (3.0 - 2.0 * glow), 0.05), float(big[i]))
	if moving:
		ink.queue_redraw.call_deferred()

## A batalha em que se vai: aberta, por vencer, e com a anterior vencida.
func is_next(i: int) -> bool:
	return entries[i].open and not entries[i].beaten and (i == 0 or entries[i - 1].beaten)

## A batalha em destaque: a do cartão aberto; sem ele, a aberta mais perto do meio do ecrã. -1 se não há nenhuma à vista.
func lit_face() -> int:
	if not spot_open.is_empty():
		return int(spot_open.get("step", -1))
	return middle_one(face_at, func(i): return entries[i].open)

## De entre o que está no ecrã, o que fica mais perto do meio (-1 se não há nada).
func middle_one(at: Dictionary, fits: Callable) -> int:
	var middle := Vector2(size.x * 0.5, size.y * 0.45)
	var best := -1
	var near := INF
	var screen := Rect2(Vector2(40.0, 120.0), size - Vector2(80.0, 240.0))
	for k in at:
		var d: float = at[k].distance_to(middle)
		if d < near and screen.has_point(at[k]) and fits.call(k):
			near = d
			best = k
	return best

func paint_face(i: int, at: Vector2, far: bool, lit: float, grown: float) -> void:
	var e: Dictionary = entries[i]
	var next := is_next(i)
	var high: float = lerpf((58.0 if far else 80.0) * grown, 108.0 if far else 132.0, lit)
	var box := Rect2(at - Vector2(high * 0.58, high + 14.0), Vector2(high * 1.16, high))
	var cut := high * 0.16
	if next and lit < 0.5:
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0) if level >= 2 else 0.6
		UiKit.slab(ink, box.grow(5.0 + 4.0 * beat), Color(UiKit.SUN, snappedf(0.75 - 0.4 * beat, 0.05)), cut * 1.1)
	var rim: Color = UiKit.NIGHT.lerp(UiKit.SUN, lit) if not e.beaten else UiKit.SUN
	if next:
		rim = UiKit.WHITE.lerp(UiKit.SUN, lit)
	ink.draw_colored_polygon(PackedVector2Array([Vector2(at.x - 10.0, box.end.y - 1.0), Vector2(at.x + 10.0, box.end.y - 1.0), at]), rim)
	UiKit.slab(ink, box, rim, cut)
	paint_plate(box, cut, lerpf(3.5, 5.0, lit), int(e.skin), FACES, Color.WHITE if e.open else Color(0.20, 0.22, 0.30))
	if not e.open:
		MapKey.draw_glyph(ink, box.get_center(), "cadeado", Color(UiKit.WHITE, 0.85), high / 34.0 * 0.42)
	# O número, no canto de cima; vencida, o visto no de baixo.
	var tab := Vector2(maxf(30.0, high * 0.40), maxf(24.0, high * 0.30))
	var corner := Rect2(box.position + Vector2(cut - tab.x * 0.35, -tab.y * 0.30), tab)
	UiKit.slab(ink, corner, rim, tab.y * 0.16)
	var type := int(tab.y * 0.80)
	ink.draw_string(UiKit.key_font(), corner.position + Vector2(0, tab.y * 0.5 + type * 0.40), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, tab.x, type,
		UiKit.INK if next and lit < 0.5 else UiKit.ON_SUN if e.beaten or lit >= 0.5 else UiKit.WHITE)
	if e.beaten:
		var seal := Rect2(box.end - Vector2(cut + tab.x * 0.62, tab.y * 0.72), tab)
		UiKit.slab(ink, seal, UiKit.SUN, tab.y * 0.16)
		MapKey.draw_glyph(ink, seal.get_center(), "visto", UiKit.ON_SUN, tab.y / 34.0 * 0.86)
	face_box[i] = box
	taken.append(Rect2(box.position - Vector2(6, 10), box.size + Vector2(12, 24)))
	var title: String = tr(String(e.name))
	if lit < 0.3:
		if not far and e.open:
			plaque(Vector2(at.x, box.position.y - 20.0), title, UiKit.WHITE, 12, 3)
		return
	paint_sign(at, box.position.y - tab.y * 0.30, title, tr(String(e.get("arena", ""))), lit)

## A placa de quem está aceso: o nome e, por baixo, o sítio.
func paint_sign(at: Vector2, top: float, title: String, place: String, lit: float) -> void:
	var wide: float = maxf(UiKit.key_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x, UiKit.label_font().get_string_size(place, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x) + 44.0
	var sign := Rect2(Vector2(clampf(at.x - wide * 0.5, 8.0, maxf(8.0, size.x - wide - 8.0)), top - 72.0), Vector2(wide, 62.0))
	UiKit.slab(ink, sign, Color(UiKit.NIGHT, snappedf(0.92 * lit, 0.1)), 10.0)
	ink.draw_string(UiKit.key_font(), Vector2(sign.position.x, sign.position.y + 30.0), title, HORIZONTAL_ALIGNMENT_CENTER, wide, 24, Color(UiKit.WHITE, lit))
	ink.draw_string(UiKit.label_font(), Vector2(sign.position.x, sign.position.y + 52.0), place, HORIZONTAL_ALIGNMENT_CENTER, wide, 17, Color(UiKit.MUTED, lit))
	taken.append(sign)

func paint_story() -> void:
	paint_faces(false)
	for i in ROAD.size():
		if zoom > 0.55 and entries[i].open and visible_at(ROAD[i]) and int(spot_open.get("step", -1)) != i:
			plaque(point(ROAD[i]) + Vector2(0, 22), tr(entries[i].arena), UiKit.WHITE, 13, 3)
	for band in active:
		if not BRANCHES.has(band) or not visible_at(BRANCHES[band]):
			continue
		var at := point(BRANCHES[band] + Vector3(0, 4, 0))
		var district = Story.DISTRICTS.get(band, [])
		var title = tr(district[1]) if district else tr("FILLER") + (" · GANCHO" if band == "gancho" else " · ECLIPSE")
		var n = pins[band].filter(func(i): return entries[i].beaten).size()
		UiKit.slab(ink, Rect2(at - Vector2(28, 22), Vector2(56, 44)), UiKit.GLASS, 8.0, UiKit.CYAN)
		ink.draw_string(UiKit.key_font(), at + Vector2(-24, 7), "%d/%d" % [n, pins[band].size()], HORIZONTAL_ALIGNMENT_CENTER, 48, 17, UiKit.WHITE)
		taken.append(Rect2(at - Vector2(26, 26), Vector2(52, 52)))
		plaque(at + Vector2(0, 40), title, UiKit.CYAN, 15, 4)

## Afasta os pontos que ficam a menos de gap uns dos outros (`size`: o tamanho dos que não são do tamanho normal).
func spread(at: Dictionary, gap: float, size := {}) -> void:
	for pass_ in 6:
		for a in at:
			for b in at:
				if a >= b:
					continue
				var way: Vector2 = at[b] - at[a]
				var room: float = gap * (float(size.get(a, 1.0)) + float(size.get(b, 1.0))) * 0.5
				if way.length() < room:
					var push := (way.normalized() if way.length() > 0.5 else Vector2.RIGHT) * (room - way.length()) * 0.5
					at[a] -= push
					at[b] += push

## As marcas dos sítios de jogo, espetadas no sítio: a de um modo é uma placa escura com o símbolo dele; a de uma arena é a
## imagem do marco dela, mais pequena. A escolhida (ou, sem cartão aberto, a que está mais perto do meio do ecrã, que é para
## onde se olha) cresce, acende na cor da ação e diz o nome.
func paint_spots(far: bool) -> void:
	badge_at.clear()
	badge_box.clear()
	var small := {}
	for k in spots.size():
		var p: Vector3 = spots[k].pos + Vector3(0, 10, 0)
		if visible_at(p):
			badge_at[k] = point(p)
			if spots[k].modo == "arena":
				small[k] = 0.88
	spread(badge_at, 76.0 if far else 124.0, small)
	var lit := lit_spot()
	var now := Time.get_ticks_msec()
	var step: float = clampf((now - badge_clock) / 1000.0, 0.0, 0.1) * 6.0
	badge_clock = now
	var moving := false
	# As apagadas primeiro: a acesa fica por cima.
	var order: Array = badge_at.keys()
	order.sort_custom(func(a, b): return float(badge_glow.get(a, 0.0)) < float(badge_glow.get(b, 0.0)))
	for k in order:
		var aim := 1.0 if k == lit else 0.0
		var glow: float = move_toward(float(badge_glow.get(k, 0.0)), aim, step)
		badge_glow[k] = glow
		moving = moving or not is_equal_approx(glow, aim)
		paint_badge(k, badge_at[k], far, snappedf(glow * glow * (3.0 - 2.0 * glow), 0.05))
	if moving:
		ink.queue_redraw.call_deferred()

## O sítio em destaque: o do cartão aberto; sem ele, o mais perto do meio do ecrã. -1 se não há nenhum à vista.
func lit_spot() -> int:
	if not spot_open.is_empty():
		for k in spots.size():
			if same_stop(spots[k], spot_open):
				return k
		return -1
	return middle_one(badge_at, func(_k): return true)

func paint_badge(k: int, at: Vector2, far: bool, lit: float) -> void:
	var spot: Dictionary = spots[k]
	var arena: String = String(spot.arg) if spot.modo == "arena" else ""
	var big: float = lerpf(60.0 if far else 82.0, 100.0 if far else 122.0, lit)
	if arena != "":
		big = lerpf(56.0 if far else 74.0, 108.0 if far else 132.0, lit)
	var box := Rect2(at - Vector2(big * 0.58, big + 14.0), Vector2(big * 1.16, big))
	var face: Color = UiKit.NIGHT.lerp(UiKit.SUN, lit)
	ink.draw_colored_polygon(PackedVector2Array([Vector2(at.x - 10.0, box.end.y - 1.0), Vector2(at.x + 10.0, box.end.y - 1.0), at]), face)
	if arena != "":
		UiKit.slab(ink, box, face, big * 0.16)
		paint_plate(box, big * 0.16, lerpf(3.0, 5.0, lit), Campaign.ARENAS.find(arena) + (Campaign.ARENAS.size() if hard else 0))
	else:
		UiKit.slab(ink, box, Color(face, 0.95), big * 0.16, MODE_COLORS.get(spot.modo, UiKit.SUN) if lit < 0.5 else Color.TRANSPARENT, 5)
		MapKey.draw_glyph(ink, box.get_center() - Vector2(0, 2.0 * (1.0 - lit)), String(spot.modo), UiKit.WHITE.lerp(UiKit.ON_SUN, lit), big / 34.0 * 0.66)
	badge_box[k] = box
	taken.append(Rect2(box.position, box.size + Vector2(0, 14)))
	# O nome em grande, e por baixo o sítio (ou de quem é a arena).
	var title: String = tr(String(spot_mode_entry(String(spot.modo)).name)) if arena == "" else tr(String(spot.nome)).to_upper()
	if lit < 0.3:
		if not far and zoom > NAME_ZOOM:
			plaque(Vector2(at.x, box.position.y - 12.0), title, UiKit.WHITE, 14 if arena == "" else 12, 3)
		return
	var place: String = tr(String(spot.nome)) if arena == "" else owner_line(arena)
	paint_sign(at, box.position.y, title, place, lit)

## A imagem de uma arena (ou a cara de um rival) dentro da sua placa, com `rim` de margem a toda a volta.
func paint_plate(box: Rect2, cut: float, rim: float, cell: int, sheet: Texture2D = PLATES, tint := Color.WHITE) -> void:
	var lean: float = cut * rim / box.size.y
	var inner := box.grow_individual(-rim - lean, -rim, -rim - lean, -rim)
	var fit: float = (PLATE - 8.0) / inner.size.x
	var corner := Vector2(cell % PLATES_A_ROW, cell / PLATES_A_ROW) * PLATE + Vector2(4.0, 4.0 + (PLATE - 8.0 - inner.size.y * fit) * 0.5)
	var points := UiKit.slab_points(inner, cut - 2.0 * lean)
	var uvs := PackedVector2Array()
	for p in points:
		uvs.append((corner + (p - inner.position) * fit) / sheet.get_size())
	ink.draw_polygon(points, PackedColorArray([tint]), uvs, sheet)
