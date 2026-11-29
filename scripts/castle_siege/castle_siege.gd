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
const SiegeCore = preload("res://scripts/castle_siege/siege_core.gd")
const SiegeNav = preload("res://scripts/castle_siege/siege_nav.gd")
const SiegeBot = preload("res://scripts/castle_siege/siege_bot.gd")
const SiegePick = preload("res://scripts/castle_siege/siege_pick.gd")
const SiegeLoading = preload("res://scripts/castle_siege/siege_loading.gd")
const SiegeScore = preload("res://scripts/castle_siege/siege_score.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const Skins = preload("res://scripts/progression/skins.gd")

const CASTLE_X := 47.0   # centro de cada castelo: azul em -X, vermelho em +X
const MATCH_TIME := 600.0  # 10 minutos; no fim ganha quem partiu mais do castelo inimigo
const DRAW := 2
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
var open_shop_at_start := true       # sem o ecrã de escolha, a loja abre ao nascer na base
@export var intro := false           # o ecrã de escolha e o de carregamento (a cena do jogo liga-o)
@export var team_size := 1           # robôs por equipa (a cena do jogo: 2 — tu e um bot contra 2)
var lineup: Array = []               # quem joga em cada equipa (para os cartões e para nascer)
var robots: Array = []               # os robôs da partida (quem joga e os bots)
var bots: Array = []                 # as cabeças dos bots (SiegeBot)
var hearts: Dictionary = {}          # equipa → coração do castelo (SiegeCore)
var nav: SiegeNav                    # os caminhos dos bots
var score: SiegeScore
var loading: SiegeLoading
var winner: int = -1                 # a equipa que ganhou (DRAW = empate)
var time_left: float = MATCH_TIME
var _heart_told := 0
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
	if intro:
		# Primeiro escolhe-se o robô e as abilidades iniciais (e mudam-se os botões, se se quiser).
		var pick := SiegePick.new()
		add_child(pick)
		pick.back.connect(leave)
		pick.confirmed.connect(func(skin: int, picks: Array) -> void:
			pick.queue_free()
			_start(skin, picks))
		return
	var skins := Skins.new()
	skins.load_preferences()
	_start(int(skins.selected), [])

## Monta a partida: as equipas, o ecrã de carregamento (no jogo) e o resto, aos bocados.
func _start(skin: int, picks: Array) -> void:
	lineup = _make_lineup(skin, picks)
	if intro:
		loading = SiegeLoading.new()
		loading.setup(lineup)
		add_child(loading)
	_build()

## Com o ecrã de carregamento, cada passo deixa desenhar uma imagem (a barra avança); sem ele
## (os testes), tudo fica pronto de uma vez.
func _step(p: float) -> void:
	if loading != null:
		loading.progress = p
		await get_tree().process_frame

func _build() -> void:
	_setup_environment()
	await _step(0.06)
	world = StaticWorld.new()
	add_child(world)
	SiegeMap.build(self)
	await _step(0.18)
	castles[Config.TEAM_BLUE] = Fortress.build(self, Config.TEAM_BLUE, Vector3(-CASTLE_X, 0, 0), 1.0, Config.COLOR_BLUE)
	castles[Config.TEAM_RED] = Fortress.build(self, Config.TEAM_RED, Vector3(CASTLE_X, 0, 0), -1.0, Config.COLOR_RED)
	world.commit()
	await _step(0.36)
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
		_add_heart(team)
	await _step(0.46)
	for e in lineup:
		var r = _spawn_robot(e)
		if bool(e.local):
			player = r
		await _step(0.46 + 0.3 * float(robots.size()) / float(lineup.size()))
	gfx.set_robots(robots)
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
	score = SiegeScore.new()
	score.hearts = hearts
	score.my_team = int(player.team)
	score.again.connect(func() -> void:
		Engine.time_scale = 1.0
		get_tree().reload_current_scene())
	score.leave.connect(leave)
	add_child(score)
	abilities.notice.connect(func(caster, text: String) -> void:
		if caster == player:
			controls.toast(text))
	if not bots.is_empty():
		# Os caminhos dos bots: numa thread no jogo (a barra espera por eles), já nos testes.
		nav = SiegeNav.new()
		add_child(nav)
		nav.build(self, loading == null)
		if not nav.done:
			await _step(0.85)
			await nav.baked
	await _step(1.0)
	if loading != null:
		# Os cartões das equipas ficam à vista pelo menos uns segundos.
		while loading.shown() < 2.6:
			await get_tree().process_frame
		loading.close()
		loading = null
	elif open_shop_at_start:
		shop.open(true)

## As duas equipas: tu (com o robô e as abilidades escolhidas) e os bots, com robôs ao acaso.
func _make_lineup(skin: int, picks: Array) -> Array:
	var start: Array = picks if picks.size() == 2 else SiegePowers.STARTER.duplicate()
	var out: Array = [{"team": Config.TEAM_BLUE, "skin": skin, "who": "TU", "local": true, "slot": 0,
		"abilities": start, "ultimate": SiegePowers.ultimate_for_skin(skin)}]
	if team_size <= 1:
		return out
	var pool: Array = range(Skins.CATALOG.size()).filter(func(i): return i != skin)
	pool.shuffle()
	var lists: Array = SiegeBot.WISHLISTS.duplicate()
	lists.shuffle()
	var blue_routes: Array = [0, 2]
	blue_routes.shuffle()
	var red_routes: Array = [1, 0, 2]
	red_routes.shuffle()
	var n := 0
	for team in [Config.TEAM_BLUE, Config.TEAM_RED]:
		for slot in range(1 if team == Config.TEAM_BLUE else 0, team_size):
			var bot_skin: int = pool[n % pool.size()]
			var wants: Array = lists[n % lists.size()]
			out.append({"team": team, "skin": bot_skin, "who": "BOT", "local": false, "slot": slot,
				"abilities": wants.slice(0, 2), "wants": wants.slice(2),
				"route": blue_routes[(slot - 1) % 2] if team == Config.TEAM_BLUE else red_routes[slot % 3],
				"ultimate": SiegePowers.ultimate_for_skin(bot_skin)})
			n += 1
	return out

## O coração do castelo de `team`, na torre de menagem.
func _add_heart(team: int) -> void:
	var h := SiegeCore.new()
	h.setup(team, Config.team_color(team))
	add_child(h)
	h.global_position = castles[team].heart
	h.ignore = robots
	h.field = castles[team]
	hearts[team] = h
	combat.robots.append(h)
	h.destroyed.connect(func(_by) -> void: _heart_down(team))
	h.damaged.connect(func(_amount: float, _from: Vector3) -> void:
		if player != null and int(player.team) == team and controls != null and Time.get_ticks_msec() > _heart_told:
			_heart_told = Time.get_ticks_msec() + 9000
			controls.toast("O TEU CORAÇÃO ESTÁ A SER ATACADO!"))

## Um coração caiu: rebenta (e a torre de menagem com ele), a partida acaba devagar e aparece
## quem ganhou.
func _heart_down(team: int) -> void:
	if winner >= 0:
		return
	var at: Vector3 = hearts[team].center()
	var color: Color = Config.team_color(team)
	gfx.shake_focus = 1.0
	gfx.siege_explosion(at, 3.6, color)
	for k in 3:
		get_tree().create_timer(0.25 + 0.3 * k, true, false, true).timeout.connect(func() -> void:
			if is_instance_valid(gfx):
				gfx.siege_explosion(at + Vector3(randf_range(-2, 2), randf_range(0.5, 3.0), randf_range(-2, 2)), 2.4, color))
	var field = castles[team]
	for i in field.alive_within(at, 3.3):
		field.hit_levels(i, 3, "ultimate")
	_finish(1 - team)

## Acabou o tempo: ganha quem partiu mais do castelo inimigo (os tijolos e, depois, o coração).
func _time_up() -> void:
	var blue: float = damage_done(Config.TEAM_BLUE)
	var red: float = damage_done(Config.TEAM_RED)
	_finish(DRAW if absf(blue - red) < 0.0001 else (Config.TEAM_BLUE if blue > red else Config.TEAM_RED), true)

## Quanto a equipa `team` já partiu do castelo inimigo: 0..1 dos tijolos, mais 0..1 do coração.
func damage_done(team: int) -> float:
	var enemy = castles[1 - team]
	var bricks: float = 1.0 - float(enemy.alive_count) / maxf(float(enemy.count()), 1.0)
	return bricks + (1.0 - hearts[1 - team].fraction())

func _finish(team: int, timed: bool = false) -> void:
	if winner >= 0:
		return
	winner = team
	audio.play("unleash", 0.0)
	for b in bots:
		b.active = false
	if player != null:
		player.intent.release_all()
	if controls != null:
		controls.process_mode = Node.PROCESS_MODE_DISABLED
	if aim != null:
		aim.hide_aim()
	Engine.time_scale = 0.35
	get_tree().create_timer(1.1, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)
	score.show_winner(winner, timed)

## Efeitos e sons de um castelo, como no jogo: o clarão na face a cada golpe; o clarão branco e
## o anel no chão quando um tijolo se parte. Quando já não há tijolos, avisa-se: o coração está à mercê.
func watch_field(field) -> void:
	field.brick_hit.connect(func(i: int, pos: Vector3, _left: int) -> void:
		gfx.brick_hit(pos, Vector3.ZERO, field.color)
		_brick_audio("hit_%d" % (i % 3), pos))
	field.brick_broken.connect(func(i: int, pos: Vector3) -> void:
		gfx.brick_break(pos, Vector3.ZERO, field.color)
		_brick_audio("break_%d" % (i % 3), pos)
		if int(field.alive_count) == 0 and controls != null:
			controls.toast("O CASTELO %s CAIU: O CORAÇÃO ESTÁ À MERCÊ!" % ("AZUL" if int(field.team) == Config.TEAM_BLUE else "VERMELHO")))

## Os abanões dos efeitos do jogo chegam à câmara de quem joga.
func _process(dt: float) -> void:
	_adapt_resolution(dt)
	if player != null and loading == null and winner < 0 and not hearts.is_empty():
		time_left -= dt
		score.time_left = time_left
		if time_left <= 0.0:
			_time_up()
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

## Um robô da partida (quem joga ou um bot), no seu lugar à porta da torre de menagem.
func _spawn_robot(e: Dictionary):
	var team: int = int(e.team)
	var color: Color = Config.team_color(team)
	var local: bool = bool(e.local)
	var r = FpsPlayer.new()
	add_child(r)
	r.setup(self, team, int(e.skin), color, local)
	if not local:
		r.name = "Bot%d_%d" % [team, int(e.slot)]
	# O kit (moeda, as abilidades iniciais e a ultimate do robô) e o canhão.
	r.kit = SiegeKit.new()
	r.kit.setup(r, abilities, int(e.skin))
	r.add_child(r.kit)
	for id in e.abilities:
		if not r.kit.owned.has(id):
			r.kit.owned.append(id)
	r.kit.slots = Array(e.abilities).duplicate()
	r.weapon = SiegeWeapon.new()
	r.weapon.setup(r, combat)
	r.add_child(r.weapon)
	combat.robots.append(r)
	robots.append(r)
	var blue: bool = team == Config.TEAM_BLUE
	r.spawn_at(Fortress.spawn_point(Vector3(-CASTLE_X if blue else CASTLE_X, 0, 0), 1.0 if blue else -1.0, int(e.slot)), -PI * 0.5 if blue else PI * 0.5)
	r.stepped.connect(fx.step_dust)
	r.landed.connect(fx.land)
	r.jumped.connect(fx.jump_puff)
	r.slide_started.connect(func(pos: Vector3) -> void: fx.slide_burst(pos, r))
	r.mantled.connect(func(pos: Vector3, _height: float) -> void: fx.jump_puff(pos))
	r.rolled.connect(func(pos: Vector3) -> void: fx.land(pos, 0.5))
	# Dano, destruição e renascimento.
	r.damaged.connect(func(_amount: float, from: Vector3) -> void:
		var chest: Vector3 = r.global_position + Vector3(0, 1.1, 0)
		fx.hit_sparks(chest + (from - chest).normalized() * 0.35, color))
	r.died.connect(func(pos: Vector3, _from: Vector3) -> void: fx.robot_burst(pos, color))
	r.respawned.connect(func(pos: Vector3) -> void: fx.respawn_beam(pos, color))
	if not local:
		var bot := SiegeBot.new()
		bot.setup(r, self, int(e.route), Array(e.wants))
		r.add_child(bot)
		bots.append(bot)
	return r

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
	Engine.time_scale = 1.0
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
