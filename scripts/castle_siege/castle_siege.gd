extends Node3D
## Castle Siege — arena FPS em blockout (estilo Kenney Prototype) com 3 rotas (cima, centro,
## baixo), vários níveis ligados por escadas, e um castelo de tijolos do jogo em cada base.
## Joga-se na horizontal, na 1ª pessoa, com o robô escolhido no jogo.
##
## Desempenho: o mapa fixo é "bloco puro" (uma malha por material e um só corpo estático);
## os tijolos dos castelos vão em lote (MultiMesh com níveis de detalhe e colisão direta no
## servidor de física). O detalhe fica no jogador, nos castelos e nos efeitos.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Fortress = preload("res://scripts/castle_siege/fortress.gd")
const SiegeMap = preload("res://scripts/castle_siege/siege_map.gd")
const StaticWorld = preload("res://scripts/castle_siege/static_world.gd")
const FpsPlayer = preload("res://scripts/castle_siege/fps_player.gd")
const SiegeControls = preload("res://scripts/castle_siege/siege_controls.gd")
const SiegeFx = preload("res://scripts/castle_siege/siege_fx.gd")
const SiegeAudio = preload("res://scripts/castle_siege/siege_audio.gd")
const SiegeCombat = preload("res://scripts/castle_siege/siege_combat.gd")
const SiegeAbilities = preload("res://scripts/castle_siege/siege_abilities.gd")
const SiegeKit = preload("res://scripts/castle_siege/siege_kit.gd")
const SiegeWeapon = preload("res://scripts/castle_siege/siege_weapon.gd")
const SiegeShop = preload("res://scripts/castle_siege/siege_shop.gd")
const SiegeGameFx = preload("res://scripts/castle_siege/siege_game_fx.gd")
const SiegeAim = preload("res://scripts/castle_siege/siege_aim.gd")
const Skins = preload("res://scripts/progression/skins.gd")

const CASTLE_X := 47.0   # centro de cada castelo: azul em -X, vermelho em +X
const MAIN_SCENE := "res://scenes/main.tscn"

# Contexto para o Robots (o orquestrador faz de "view", como o arena_view).
var materials: Dictionary = {}
var quality_level: int = 1
var theme: Dictionary = {}
var key_light: DirectionalLight3D

var world: StaticWorld
var castles: Dictionary = {}
var player: FpsPlayer
var controls: SiegeControls
var fx: SiegeFx
var audio: SiegeAudio
var gfx: SiegeGameFx                 # os efeitos do jogo (o mesmo desenho do modo principal)
var aim: SiegeAim                    # a mira das abilidades no chão (círculo, linha, leque)
var combat: SiegeCombat
var abilities: SiegeAbilities
var shop: SiegeShop
var brick_tiers: Dictionary = {}     # os níveis de detalhe dos tijolos de cada cor (feitos uma vez)
var open_shop_at_start := true       # a loja abre ao nascer na base (para comprar antes de sair)
var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}
var _sphere_mesh: SphereMesh
var _leaving := false
var _quit_on_back := true
var _brick_sound := 0
# Telemóveis fracos (ex.: Galaxy A15, Redmi 15C): sem sombras do sol, menos partículas e a
# resolução 3D a ajustar-se sozinha para manter a fluidez. Repõe-se ao sair do modo.
var weak_device := false
var _scale_before := 1.0
var _frames := 0
var _frame_time := 0.0
var _good_time := 0.0

func _ready() -> void:
	# O "voltar" do Android regressa ao menu (não fecha o jogo); repõe-se ao sair do modo.
	_quit_on_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	_set_landscape()
	_setup_environment()
	world = StaticWorld.new()
	add_child(world)
	SiegeMap.build(self)
	castles[Config.TEAM_BLUE] = Fortress.build(self, Config.TEAM_BLUE, Vector3(-CASTLE_X, 0, 0), 1.0, Config.COLOR_BLUE)
	castles[Config.TEAM_RED] = Fortress.build(self, Config.TEAM_RED, Vector3(CASTLE_X, 0, 0), -1.0, Config.COLOR_RED)
	world.commit()
	fx = SiegeFx.new()
	fx.name = "Efeitos"
	add_child(fx)
	audio = SiegeAudio.new()
	audio.name = "Sons"
	add_child(audio)
	gfx = SiegeGameFx.new()
	add_child(gfx)
	gfx.setup_siege([], null)
	if weak_device:
		gfx.quality_level = 0
		gfx.fx.quality = 0
	combat = SiegeCombat.new()
	combat.setup(self, gfx, audio)
	add_child(combat)
	abilities = SiegeAbilities.new()
	abilities.setup(self, combat)
	add_child(abilities)
	for team in castles:
		watch_field(castles[team])
		combat.fields.append(castles[team])
	_spawn_player()
	gfx.set_robots([player])
	gfx.camera = player.camera
	aim = SiegeAim.new()
	aim.setup(player, abilities)
	add_child(aim)
	shop = SiegeShop.new()
	shop.setup(player)
	add_child(shop)
	controls = SiegeControls.new()
	controls.name = "Controlos"
	controls.setup(player)
	controls.shop = shop
	controls.aim = aim
	controls.exit_requested.connect(leave)
	add_child(controls)
	abilities.notice.connect(func(caster, text: String) -> void:
		if caster == player:
			controls.toast(text))
	if open_shop_at_start:
		shop.open(true)

## Efeitos e sons de um castelo, como no jogo: o clarão na face a cada golpe; o clarão branco e
## o anel no chão quando um tijolo se parte.
func watch_field(field) -> void:
	field.brick_hit.connect(func(i: int, pos: Vector3, _left: int) -> void:
		gfx.brick_hit(pos, Vector3.ZERO, field.color)
		_brick_audio("hit_%d" % (i % 3), pos))
	field.brick_broken.connect(func(i: int, pos: Vector3) -> void:
		gfx.brick_break(pos, Vector3.ZERO, field.color)
		_brick_audio("break_%d" % (i % 3), pos))

## Os abanões dos efeitos do jogo chegam à câmara de quem joga.
func _process(dt: float) -> void:
	_adapt_resolution(dt)
	if player != null and gfx != null:
		var shake: Vector3 = gfx.camera_shake(dt)
		player.camera.h_offset = shake.x
		player.camera.v_offset = shake.y

## Muitos tijolos de uma vez (uma explosão) soam como um só estrondo, não como cem.
func _brick_audio(sound: String, pos: Vector3) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _brick_sound < 45:
		return
	_brick_sound = now
	audio.play_at(sound, pos, -3.0, randf_range(0.93, 1.07))

func _spawn_player() -> void:
	var skins := Skins.new()
	skins.load_preferences()
	player = FpsPlayer.new()
	add_child(player)
	player.setup(self, Config.TEAM_BLUE, int(skins.selected), Config.COLOR_BLUE)
	# O kit (moeda, abilidades e a ultimate do robô) e o canhão.
	player.kit = SiegeKit.new()
	player.kit.setup(player, abilities, int(skins.selected))
	player.add_child(player.kit)
	player.weapon = SiegeWeapon.new()
	player.weapon.setup(player, combat)
	player.add_child(player.weapon)
	combat.robots.append(player)
	# Nasce na torre de menagem azul, virado para a porta (o campo fica em +X).
	player.spawn_at(Fortress.spawn_point(Vector3(-CASTLE_X, 0, 0), 1.0), -PI * 0.5)
	player.stepped.connect(fx.step_dust)
	player.landed.connect(fx.land)
	player.jumped.connect(fx.jump_puff)
	player.slide_started.connect(func(pos: Vector3) -> void: fx.slide_burst(pos, player))
	player.mantled.connect(func(pos: Vector3, _height: float) -> void: fx.jump_puff(pos))
	player.rolled.connect(func(pos: Vector3) -> void: fx.land(pos, 0.5))
	# Dano, destruição e renascimento.
	player.damaged.connect(func(_amount: float, from: Vector3) -> void:
		var chest: Vector3 = player.global_position + Vector3(0, 1.1, 0)
		fx.hit_sparks(chest + (from - chest).normalized() * 0.35, Config.COLOR_BLUE))
	player.died.connect(func(pos: Vector3, _from: Vector3) -> void: fx.robot_burst(pos, Config.COLOR_BLUE))
	player.respawned.connect(func(pos: Vector3) -> void: fx.respawn_beam(pos, Config.COLOR_BLUE))

## Volta ao menu principal do jogo (e ao telemóvel na vertical).
func leave() -> void:
	if _leaving:
		return
	_leaving = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(int(ProjectSettings.get_setting("display/window/handheld/orientation", DisplayServer.SCREEN_PORTRAIT)))
	get_tree().change_scene_to_file(MAIN_SCENE)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		leave()

func _exit_tree() -> void:
	get_tree().quit_on_go_back = _quit_on_back
	get_viewport().scaling_3d_scale = _scale_before

## No telemóvel: a resolução 3D desce quando o jogo não aguenta ~50 imagens por segundo e volta
## a subir quando sobra folga (a interface fica sempre nítida).
func _adapt_resolution(dt: float) -> void:
	if not OS.has_feature("mobile"):
		return
	_frames += 1
	_frame_time += dt
	if _frame_time < 1.5:
		return
	var fps: float = float(_frames) / _frame_time
	_frames = 0
	_frame_time = 0.0
	var vp := get_viewport()
	if fps < 48.0 and vp.scaling_3d_scale > 0.56:
		vp.scaling_3d_scale = maxf(vp.scaling_3d_scale - 0.1, 0.55)
		_good_time = 0.0
	elif fps > 57.0:
		_good_time += 1.5
		if _good_time >= 6.0 and vp.scaling_3d_scale < (0.75 if weak_device else 0.9):
			vp.scaling_3d_scale = minf(vp.scaling_3d_scale + 0.05, 0.75 if weak_device else 0.9)
			_good_time = 0.0
	else:
		_good_time = 0.0

## GPU de telemóvel de gama baixa (Mali-G52/G57 dos Helio e Dimensity de entrada, PowerVR,
## Adreno 5xx e 610/619).
static func is_weak_gpu(adapter: String) -> bool:
	var a := adapter.to_lower()
	for k in ["mali-g5", "mali-g6", "mali-t", "powervr", "adreno (tm) 5", "adreno (tm) 4", "adreno (tm) 610", "adreno (tm) 619", "adreno (tm) 613"]:
		if a.contains(k):
			return true
	return false

func _set_landscape() -> void:
	# Este modo joga-se com o telemóvel de lado (horizontal).
	_scale_before = get_viewport().scaling_3d_scale
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
		weak_device = is_weak_gpu(RenderingServer.get_video_adapter_name())
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		get_viewport().scaling_3d_scale = 0.75 if weak_device else 0.9

func _setup_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("6f86b8")
	sky_mat.sky_horizon_color = Color("c3cde4")
	sky_mat.ground_bottom_color = Color("2a2f3a")
	sky_mat.ground_horizon_color = Color("c3cde4")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("aab4cc")
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	key_light = DirectionalLight3D.new()
	key_light.name = "Sol"
	key_light.light_color = Color("fff3e0")
	key_light.light_energy = 1.15
	key_light.rotation_degrees = Vector3(-55, -35, 0)
	key_light.shadow_enabled = not weak_device
	# Sombras só onde contam (à volta de quem joga): no telemóvel, um só mapa de sombras.
	key_light.directional_shadow_max_distance = 45.0 if OS.has_feature("mobile") else 70.0
	key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if OS.has_feature("mobile") else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(key_light)

# ---------------------------------------------------------------- contexto do Robots

## Esfera simples (o clarão da arma dos robôs).
func sphere(parent: Node3D, pos: Vector3, scale_value: Vector3, color: Color, luminous: bool = false) -> MeshInstance3D:
	if _sphere_mesh == null:
		_sphere_mesh = SphereMesh.new()
		_sphere_mesh.radius = 0.5
		_sphere_mesh.height = 1.0
		_sphere_mesh.radial_segments = 12
		_sphere_mesh.rings = 6
	var key := "sphere:" + color.to_html() + ("L" if luminous else "")
	if not _mat_cache.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		if luminous:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_cache[key] = mat
	var node := MeshInstance3D.new()
	node.mesh = _sphere_mesh
	node.material_override = _mat_cache[key]
	node.position = pos
	node.scale = scale_value
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

# ---------------------------------------------------------------- blockout

## Textura de grelha gerada (sem ficheiros): cor base + linhas claras, como as
## "dev textures" do Kenney. Em espaço-mundo, 1 quadrado grande = 1 metro.
func grid_texture(base: Color) -> ImageTexture:
	var key := base.to_html()
	if _tex_cache.has(key):
		return _tex_cache[key]
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(base)
	var major: Color = base.lerp(Color.WHITE, 0.32)
	var minor: Color = base.lerp(Color.WHITE, 0.10)
	for i in range(s):
		for j in range(s):
			if i % 64 < 2 or j % 64 < 2:
				img.set_pixel(i, j, major)
			elif i % 16 == 0 or j % 16 == 0:
				img.set_pixel(i, j, minor)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

func _grid_material(base: Color, lit: bool) -> StandardMaterial3D:
	var key := base.to_html() + ("L" if lit else "")
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = grid_texture(base)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	mat.roughness = 0.85
	if lit:
		mat.emission_enabled = true
		mat.emission = base
		mat.emission_energy_multiplier = 0.3
	_mat_cache[key] = mat
	return mat

## Bloco sólido do mapa (colisão + grelha), junto à malha da sua cor.
func tbox(pos: Vector3, size: Vector3, base: Color, lit: bool = false) -> void:
	world.add_box(pos, size, _grid_material(base, lit), true)

## Bloco só visual (sem colisão): os caminhos pintados no chão.
func tmesh(pos: Vector3, size: Vector3, base: Color, lit: bool = false) -> void:
	world.add_box(pos, size, _grid_material(base, lit), false)

## Cunha de colisão (prisma) de a (em baixo) a b (em cima): as escadas do mapa sobem-se a andar.
func wedge(a: Vector3, b: Vector3, width: float, across: Vector3) -> void:
	var half: Vector3 = across.normalized() * width * 0.5
	var bb := Vector3(b.x, a.y, b.z)
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([a - half, a + half, b - half, b + half, bb - half, bb + half])
	world.add_shape(shape, Transform3D.IDENTITY)

## Rampa fina de colisão de a a b (por cima das escadas de tijolos do castelo).
func ramp(a: Vector3, b: Vector3, width: float) -> void:
	var dir: Vector3 = b - a
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.12, dir.length())
	world.add_shape(shape, Transform3D(Basis.looking_at(dir.normalized(), Vector3.UP), (a + b) * 0.5))
