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
const SiegeIslands = preload("res://scripts/castle_siege/siege_islands.gd")
const SiegeForest = preload("res://scripts/castle_siege/siege_forest.gd")
const SiegeSea = preload("res://scripts/castle_siege/siege_sea.gd")
const SiegeSpace = preload("res://scripts/castle_siege/siege_space.gd")
const SiegeTraining = preload("res://scripts/castle_siege/siege_training.gd")
const SiegeTactical = preload("res://scripts/castle_siege/siege_tactical.gd")
const MAPS := {"arena": SiegeMap, "ilhas": SiegeIslands, "floresta": SiegeForest, "submarina": SiegeSea, "espaco": SiegeSpace, "treino": SiegeTraining, "tatico": SiegeTactical, "nexus": preload("res://scripts/castle_siege/siege_nexus.gd")}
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
const SiegeNav = preload("res://scripts/castle_siege/siege_nav.gd")
const SiegeBot = preload("res://scripts/castle_siege/siege_bot.gd")
const SiegePick = preload("res://scripts/castle_siege/siege_pick.gd")
const SiegeCourt = preload("res://scripts/castle_siege/siege_court.gd")
const SiegeAir = preload("res://scripts/castle_siege/siege_air.gd")
const SiegeSteps = preload("res://scripts/castle_siege/siege_steps.gd")
const SiegeFeel = preload("res://scripts/castle_siege/siege_feel.gd")
const ArtStyle = preload("res://scripts/presentation/art_style.gd")
const SiegeLoading = preload("res://scripts/castle_siege/siege_loading.gd")
const SiegeScore = preload("res://scripts/castle_siege/siege_score.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const VideoSettings = preload("res://scripts/settings/video_settings.gd")
const SiegeNet = preload("res://scripts/castle_siege/siege_net.gd")
const SiegeGear = preload("res://scripts/castle_siege/siege_gear.gd")
const SiegeOverload = preload("res://scripts/castle_siege/siege_overload.gd")
const SiegeSpectator = preload("res://scripts/castle_siege/siege_spectator.gd")
const BARRIER_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.0, 0.8, 1.0, 1.0);
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// Só se vê de perto (quem lhe bate), em grelha a correr.
	float near = 1.0 - smoothstep(1.2, 5.5, length(VERTEX));
	vec2 g = fract(vec2(world.x + world.z, world.y) * 1.4 + vec2(0.0, TIME * 0.4));
	float line = step(0.9, g.x) + step(0.9, g.y);
	ALBEDO = tint.rgb * (0.05 + line * 0.35) * near;
}
"""

const MATCH_TIME := 600.0  # CERCO: 10 minutos; no fim ganha quem partiu mais do castelo inimigo (a SOBRECARGA tem 5)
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
var gear                             # o equipamento em campo: granadas, minas, armadilhas (siege_gear.gd)
var shop: SiegeShop
var brick_tiers: Dictionary = {}     # os níveis de detalhe dos tijolos de cada cor (feitos uma vez)
var open_shop_at_start := true       # sem o ecrã de escolha, a loja abre ao nascer na base
@export var intro := false           # o ecrã de escolha e o de carregamento (a cena do jogo liga-o)
@export var team_size := 1           # robôs por equipa (a cena do jogo: 3 — tu e dois bots contra 3)
@export var map_id := "arena"        # o mapa (no jogo escolhe-se no ecrã de escolha)
@export var twin := false            # o gémeo do mapa: o mesmo mapa, outra hora e outro ambiente
@export var free_mode := false       # MODO LIVRE: só tu no mapa, sem tempo nem vitória, castelos abertos, a voar se quiseres
## O objetivo: "sobrecarga" (levar a Carga ao núcleo inimigo: siege_overload.gd) ou "cerco"
## (partir o castelo inimigo todo). No jogo escolhe-se no ecrã de escolha (por omissão, a
## SOBRECARGA); sem ele (os testes e as cenas antigas), o CERCO.
var nexus_minutes := 10
@export var objective := "cerco"
var overload = null                  # a SOBRECARGA em jogo (SiegeOverload), quando é esse o objetivo
var tactical_cover = null
var nexus = null
var nexus_layout: Dictionary = {}
var map = SiegeMap                   # o script do mapa: constrói-o e diz onde ficam os castelos e as rotas
var _models: Dictionary = {}         # modelos do Kenney já lidos (malhas e caixa)
var lineup: Array = []               # quem joga em cada equipa (para os cartões e para nascer)
var robots: Array = []               # os robôs da partida (quem joga e os bots)
var bots: Array = []                 # as cabeças dos bots (SiegeBot)
var nav: SiegeNav                    # os caminhos dos bots
var score: SiegeScore
var loading: SiegeLoading
var winner: int = -1                 # a equipa que ganhou (DRAW = empate)
var footprints: Dictionary = {}      # equipa → AABB do castelo (barreira e zona protegida)
var time_left: float = MATCH_TIME
var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}
var _sphere_mesh: SphereMesh
var _leaving := false
var _quit_on_back := true
var _brick_sound := 0
# Telemóveis fracos (ex.: Galaxy A15, Redmi 15C): sem sombras do sol, menos partículas e a
# resolução 3D a ajustar-se sozinha para manter a fluidez. Repõe-se ao sair do modo.
var weak_device := false
var net = null                       # PvP na rede local (siege_net.gd), quando há
@export var training := false        # SALA DE TREINO (APK de teste): um robô contra um bot, no hangar
@export var training_skin := 0        # o robô da sala de treino (0 = BIT, 9 = GANCHO)
@export var training_bot_skin := -1   # …e o do bot (-1 = ao acaso); no treino pode repetir
@export var spectator := false       # MODO ESPECTADOR: seis bots jogam 3 contra 3 e tu só vês
var spectate = null                  # a câmara e os botões do espectador (siege_spectator.gd)
var _net_started := false
var _net_was_host := false
var world_environment: Environment   # o ambiente do mapa (o céu, a névoa, a cor)
var _scale_before := 1.0
var _frames := 0
var _frame_time := 0.0
var _good_time := 0.0
var video_fps := 60                  # o limite escolhido nas Opções (a poupança de bateria põe 30)
var show_fps := false                # "mostrar FPS" das Opções: o contador no canto
var _adapt := {}                     # a adaptação da imagem no telemóvel (VideoSettings.adapt_match)
var _rated := false                  # a partida já está no seu ritmo (a escolha, antes, não conta)
var _fps_label: Label

func _ready() -> void:
	# O "voltar" do Android regressa ao menu (não fecha o jogo); repõe-se ao sair do modo.
	_quit_on_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	_prepare_device()
	if intro:
		# A escolha faz-se ao alto, como os menus (também ao voltar de uma partida com JOGAR
		# OUTRA VEZ); o telemóvel só roda para deitado quando o carregamento começa.
		_rotate_portrait()
		# Primeiro escolhe-se o robô e as abilidades iniciais (e mudam-se os botões, se se quiser).
		var pick := SiegePick.new()
		add_child(pick)
		pick.back.connect(leave)
		pick.confirmed.connect(func(skin: int, picks: Array) -> void:
			free_mode = bool(pick.free)
			spectator = bool(pick.spectate)
			pick.queue_free()
			_start(skin, picks))
		# Uma sala da rede ainda aberta (jogar outra vez): volta-se à sala.
		var open_net = SiegeNet.find(get_tree())
		if open_net != null:
			use_net(open_net)
		return
	_rotate_landscape()
	if training:
		map_id = "treino"
		team_size = 1
		open_shop_at_start = false
		_start(training_skin, [])
		return
	var skins := Skins.new()
	skins.load_preferences()
	_start(int(skins.selected), [])

## PvP na rede: liga este jogo à sala (o ecrã de escolha chama-o quando se abre ou se entra numa).
func use_net(n) -> void:
	if net == n:
		return
	net = n
	net.both_ready.connect(_net_begin_host)
	net.start.connect(_net_launch)
	net.lost.connect(_net_lost)

## (anfitrião) os dois carregaram JOGAR: as equipas (tu e dois bots contra o P2 e dois bots), o
## mapa da sala, e vai.
func _net_begin_host() -> void:
	if _net_started or not is_inside_tree():
		return
	var config := {"minutes": net.room.get("minutes", 10), "map": String(net.room.map), "twin": bool(net.room.twin), "objective": String(net.room.get("objective", "sobrecarga")), "teams": int(net.room.get("teams", 3)),
		"lineup": _make_net_lineup(net.me, net.other)}
	net.send_start(config)
	_net_launch(config)

## A partida da rede começa neste telemóvel (o anfitrião ou o P2), com o que o anfitrião decidiu.
func _net_launch(config: Dictionary) -> void:
	if _net_started:
		return
	_net_started = true
	_net_was_host = net.is_host()
	var pick = get_node_or_null("Escolha")
	if pick != null:
		pick.queue_free()
	free_mode = false
	team_size = teams_for(String(config.get("map", "arena")), int(config.get("teams", 3)))
	nexus_minutes = SiegeOverload.duration_option(config.get("minutes", 10))
	map_id = String(config.get("map", "arena"))
	twin = bool(config.get("twin", false))
	objective = String(config.get("objective", "cerco"))
	map = MAPS.get(map_id, SiegeMap)
	var mine: String = "host" if net.is_host() else "client"
	lineup = []
	for e in config.get("lineup", []):
		var d: Dictionary = (e as Dictionary).duplicate()
		var who: String = String(d.get("net", "bot"))
		d["local"] = who == mine
		if who != "bot":
			d["who"] = "TU" if d.local else ("P2" if who == "client" else "P1")
		lineup.append(d)
	_rotate_landscape()
	loading = SiegeLoading.new()
	loading.setup(lineup)
	loading.objective = objective
	loading.nexus = map_id == "nexus"
	add_child(loading)
	_build()

## As equipas da rede: o anfitrião no lugar 0 dos azuis, o P2 no lugar 0 dos vermelhos e os bots.
func _make_net_lineup(a: Dictionary, b: Dictionary) -> Array:
	team_size = teams_for(String(net.room.map), int(net.room.get("teams", 3))) if net != null else 3
	# O P2 nunca com a personagem do P1: a escolha já não deixa; isto é a última rede (os dois
	# a escolher a mesma ao mesmo tempo), e o P2 fica com outra ao acaso.
	var b_skin: int = int(b.skin)
	if b_skin < 0 or b_skin >= Skins.CATALOG.size() or SiegePowers.character_of(b_skin) == SiegePowers.character_of(int(a.skin)):
		var pool: Array = range(Skins.CATALOG.size())
		pool.shuffle()
		b_skin = free_skin(pool, [SiegePowers.character_of(int(a.skin))])
	var out: Array = _make_lineup(int(a.skin), Array(a.picks), [b_skin])
	out[0]["net"] = "host"
	for i in out.size():
		var e: Dictionary = out[i]
		if int(e.team) == Config.TEAM_RED and int(e.slot) == 0:
			var skin: int = b_skin
			var picks: Array = Array(b.picks) if Array(b.picks).size() == 2 else SiegePowers.STARTER.duplicate()
			out[i] = {"team": Config.TEAM_RED, "skin": skin, "who": "P2", "local": false, "slot": 0, "net": "client",
				"abilities": picks, "ultimate": SiegePowers.ultimate_for_skin(skin)}
	for e in out:
		if not (e as Dictionary).has("net"):
			e["net"] = "bot"
	return out

## O outro telemóvel saiu a meio: no anfitrião, um bot fica no lugar do P2; no P2, acabou.
func _net_lost() -> void:
	if winner >= 0 or not _net_started:
		return
	if _net_was_host:
		var r = robots[net.other_idx] if net.other_idx >= 0 and net.other_idx < robots.size() else null
		net.detach()
		if r != null and is_instance_valid(r):
			r.remote = false
			r.net = null
			var bot := SiegeBot.new()
			bot.setup(r, self, 1, [])
			r.add_child(bot)
			bots.append(bot)
		if controls != null:
			controls.toast("O P2 saiu: um bot joga por ele")
	else:
		if controls != null:
			controls.toast("O anfitrião saiu da partida")
		get_tree().create_timer(3.0, true, false, true).timeout.connect(leave)

## (P2) o anfitrião diz que acabou.
func net_finish(team: int, timed: bool) -> void:
	_finish(team, timed)

## Monta a partida: as equipas, o ecrã de carregamento (no jogo) e o resto, aos bocados.
func _start(skin: int, picks: Array) -> void:
	if spectator:
		team_size = 3
		free_mode = false
	if intro:
		nexus_minutes = SiegeOverload.duration_option(SiegeControls.load_options().get("nexus_minutes", 10))
		map_id = String(SiegeControls.load_options().get("map", "arena"))
		twin = bool(SiegeControls.load_options().get("gemeo", false))
		objective = String(SiegeControls.load_options().get("objetivo", "sobrecarga"))
		team_size = teams_for(map_id, int(SiegeControls.load_options().get("equipas", 3)))
	map = MAPS.get(map_id, SiegeMap)
	lineup = _make_lineup(skin, picks)
	if intro:
		_rotate_landscape()
		loading = SiegeLoading.new()
		loading.setup(lineup)
		loading.nexus = map_id == "nexus"
		loading.objective = objective
		add_child(loading)
	_build()

## Robôs por equipa: 5 contra 5 só no NEXUS (quando escolhido); nos outros mapas, 3 contra 3.
static func teams_for(map_name: String, teams: int) -> int:
	return 5 if map_name == "nexus" and teams == 5 else 3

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
	map.build(self)
	if map_id in ["tatico", "nexus"]:
		tactical_cover = load("res://scripts/castle_siege/tactical_cover.gd").new()
		tactical_cover.name = "CoberturasFrageis"
		add_child(tactical_cover)
		if nexus != null:
			tactical_cover.setup(nexus.cover_positions, map.COVER_SIZE)
		else:
			tactical_cover.setup(map.COVER_POSITIONS, map.COVER_SIZE)
		tactical_cover.robots = robots
		tactical_cover.remote = net != null and net.is_client()
	# O ar e os sons presos a sítios do mapa (siege_air.gd).
	var air := SiegeAir.new()
	air.name = "Ar"
	add_child(air)
	air.setup(self, map_id, weak_device)
	await _step(0.18)
	castles[Config.TEAM_BLUE] = Fortress.build(self, Config.TEAM_BLUE, Vector3(-castle_x(), 0, 0), 1.0, Config.COLOR_BLUE)
	castles[Config.TEAM_RED] = Fortress.build(self, Config.TEAM_RED, Vector3(castle_x(), 0, 0), -1.0, Config.COLOR_RED)
	SiegeCourt.build(self, _court_key(), weak_device)
	world.commit()
	for team in castles:
		_add_barrier(team, 1.0 if team == Config.TEAM_BLUE else -1.0)
	await _step(0.36)
	fx = SiegeFx.new()
	fx.weak = weak_device
	fx.name = "Efeitos"
	add_child(fx)
	audio = SiegeAudio.new()
	audio.name = "Sons"
	add_child(audio)
	audio.set_space(map_id)
	gfx = SiegeGameFx.new()
	add_child(gfx)
	gfx.setup_siege([], null)
	if weak_device:
		# Nos telemóveis fracos os efeitos das abilidades e das ultimates veem-se todos (a
		# qualidade "leve" escondia discos e brilhos importantes); poupa-se nas luzes deles,
		# nas sombras e na resolução.
		gfx.lamps = false
		gfx.effect_limit = 120
	combat = SiegeCombat.new()
	combat.setup(self, gfx, audio)
	add_child(combat)
	abilities = SiegeAbilities.new()
	abilities.setup(self, combat)
	add_child(abilities)
	gear = SiegeGear.new()
	add_child(gear)
	gear.setup(self)
	for team in castles:
		watch_field(castles[team])
		combat.fields.append(castles[team])
	await _step(0.46)
	for e in lineup:
		var r = _spawn_robot(e)
		if bool(e.local):
			player = r
		await _step(0.46 + 0.3 * float(robots.size()) / float(lineup.size()))
	if spectator:
		# Ninguém joga: o "jogador" dos sistemas é um dos bots azuis, e a câmara é a do espectador.
		player = robots[0]
		spectate = SiegeSpectator.new()
		spectate.name = "Espectador"
		spectate.setup(self)
		add_child(spectate)
	gfx.set_robots(robots)
	gfx.camera = spectate.camera if spectate != null else player.camera
	if objective == "sobrecarga" and not free_mode and not training:
		# SOBRECARGA: a Carga no meio e um núcleo à frente de cada castelo; 5 minutos.
		overload = SiegeOverload.new()
		add_child(overload)
		overload.setup(self)
		if spectate != null:
			overload.castle_collapsing.connect(spectate.show_collapse)
		overload.remote = net != null and net.is_client()
		time_left = float(nexus_minutes * 60) if map_id == "nexus" else SiegeOverload.MATCH_TIME
	aim = SiegeAim.new()
	aim.setup(player, abilities)
	add_child(aim)
	shop = SiegeShop.new()
	shop.setup(player)
	add_child(shop)
	controls = SiegeControls.new()
	controls.name = "Controlos"
	controls.free_mode = free_mode
	controls.spectator = spectator
	controls.feed = not spectator
	controls.setup(player)
	controls.shop = shop
	controls.aim = aim
	controls.exit_requested.connect(leave)
	controls.overload = overload
	add_child(controls)
	if overload != null:
		overload.event.connect(controls.objective_event)
	score = SiegeScore.new()
	score.castles = castles
	score.overload = overload
	score.my_team = int(player.team)
	score.spectator = spectator
	score.again.connect(func() -> void:
		if nexus != null and nav != null:
			await nav.drain()
		Engine.time_scale = 1.0
		get_tree().reload_current_scene())
	score.leave.connect(leave)
	add_child(score)
	abilities.notice.connect(func(caster, text: String) -> void:
		if caster == player and not spectator and (net == null or not net.is_client()):
			controls.toast(text))
	if not bots.is_empty() or (map_id == "nexus" and overload != null):
		# Os caminhos dos bots: numa thread no jogo (a barra espera por eles), já nos testes.
		nav = SiegeNav.new()
		add_child(nav)
		nav.build(self, loading == null)
		if not nav.done:
			await _step(0.85)
			await nav.baked
	# Os passos dos robôs e a sensação de levar e de ser destruído.
	var steps := SiegeSteps.new()
	steps.name = "Passos"
	add_child(steps)
	steps.setup(self)
	if not spectator:   # no MODO ESPECTADOR não há sensação (tremer, vinheta, câmara lenta): ninguém joga
		var feel := SiegeFeel.new()
		feel.name = "Sensacao"
		add_child(feel)
		feel.setup(self, world_environment)
	await _step(1.0)
	if net != null and net.in_match:
		# Na rede: liga tudo e espera que o outro telemóvel também tenha o mapa montado.
		net.attach(self)
		for b in bots:
			b.active = false
		net.loaded_here()
		if not net.went:
			await net.go
		for b in bots:
			b.active = true
	if loading != null:
		# Os cartões das equipas ficam à vista pelo menos uns segundos.
		while loading.shown() < 2.6:
			await get_tree().process_frame
		loading.close()
		loading = null
	elif open_shop_at_start:
		shop.open(true)
	# A partida começa: o toque de entrada (Music Jingles do Kenney, CC0).
	if not free_mode:
		audio.play("k:jingles_HIT15", -6.0)

## As duas equipas: tu (com o robô e as abilidades escolhidas) e os bots, com robôs ao acaso,
## sem repetir personagens (nem a tua, nem as de `taken`: o P2 na rede).
func _make_lineup(skin: int, picks: Array, taken: Array = []) -> Array:
	var start: Array = picks if picks.size() == 2 else SiegePowers.STARTER.duplicate()
	var out: Array = [{"team": Config.TEAM_BLUE, "skin": skin, "who": "TU", "local": true, "slot": 0,
		"abilities": start, "ultimate": SiegePowers.ultimate_for_skin(skin)}]
	if spectator:
		out.clear()      # no MODO ESPECTADOR os seis são bots
	elif (team_size <= 1 and not training) or free_mode:
		return out
	var used: Array = [] if spectator else [SiegePowers.character_of(skin)]
	for t in taken:
		used.append(SiegePowers.character_of(int(t)))
	var pool: Array = range(Skins.CATALOG.size())
	pool.shuffle()
	var lists: Array = SiegeBot.WISHLISTS.duplicate()
	if objective == "sobrecarga" and not training and not free_mode:
		lists.append(["jato", "gancho", "ariete", "bolha"])
	lists.shuffle()
	var blue_routes: Array = [1, 0, 2] if spectator or team_size > 3 else [0, 2]
	blue_routes.shuffle()
	var red_routes: Array = [1, 0, 2]
	red_routes.shuffle()
	var n := 0
	for team in [Config.TEAM_BLUE, Config.TEAM_RED]:
		for slot in range(1 if team == Config.TEAM_BLUE and not spectator else 0, team_size):
			var bot_skin: int = training_bot_skin if training and training_bot_skin >= 0 else free_skin(pool, used)
			used.append(SiegePowers.character_of(bot_skin))
			var wants: Array = lists[n % lists.size()]
			out.append({"team": team, "skin": bot_skin, "who": "BOT", "local": false, "slot": slot,
				"abilities": wants.slice(0, 2), "wants": wants.slice(2),
				"route": (blue_routes[slot % 3] if spectator else blue_routes[(slot - 1) % blue_routes.size()]) if team == Config.TEAM_BLUE else red_routes[slot % 3],
				"ultimate": SiegePowers.ultimate_for_skin(bot_skin)})
			n += 1
	return out

## Um robô de `pool` cuja personagem ainda não está em `used` (há 12 personagens para 6 robôs).
static func free_skin(pool: Array, used: Array) -> int:
	for i in pool:
		if not used.has(SiegePowers.character_of(int(i))):
			return int(i)
	return int(pool[0])

## A barreira do castelo de `team`: só trava a equipa contrária (não entra) e, lá dentro, a
## equipa não leva dano (não se mata quem acabou de nascer).
func _add_barrier(team: int, facing: float) -> void:
	var box: AABB = Fortress.footprint(Vector3(-castle_x() if team == Config.TEAM_BLUE else castle_x(), 0, 0), facing)
	footprints[team] = box
	var body := StaticBody3D.new()
	body.name = "Barreira%s" % ("Azul" if team == Config.TEAM_BLUE else "Vermelha")
	body.collision_layer = Config.barrier_bit(team)
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = box.size
	shape.shape = b
	body.add_child(shape)
	add_child(body)
	body.global_position = box.get_center()
	if not weak_device:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = box.size - Vector3(0, 1.0, 0)
		mi.mesh = mesh
		var mat := ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = BARRIER_SHADER
		mat.shader = shader
		mat.set_shader_parameter("tint", Config.team_color(team))
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.y = 0.5
		body.add_child(mi)

## Está dentro do seu castelo? (lá dentro, a equipa contrária não lhe faz dano)
func in_own_castle(r) -> bool:
	if r == null or not footprints.has(int(r.team)):
		return false
	var box: AABB = footprints[int(r.team)]
	var p: Vector3 = r.global_position
	return p.x > box.position.x and p.x < box.end.x and p.z > box.position.z and p.z < box.end.z

## O castelo de `team` caiu (já não tem tijolos de pé): a equipa contrária ganha.
func _castle_down(team: int) -> void:
	if winner >= 0:
		return
	var at: Vector3 = castles[team].center + Vector3(0, 2.0, 0)
	var color: Color = Config.team_color(team)
	gfx.shake_focus = 1.0
	for k in 4:
		get_tree().create_timer(0.05 + 0.25 * k, true, false, true).timeout.connect(func() -> void:
			if is_instance_valid(gfx):
				gfx.siege_explosion(at + Vector3(randf_range(-5, 5), randf_range(0.0, 2.5), randf_range(-5, 5)), 3.0, color))
	if net != null and net.is_client():
		return   # na rede, o fim chega do anfitrião
	_finish(1 - team)

## Acabou o tempo: ganha quem partiu mais do castelo inimigo (na SOBRECARGA, quem rebentou mais
## fusíveis, ou a morte súbita).
func _time_up() -> void:
	if overload != null:
		overload.time_up()
		return
	var blue: float = damage_done(Config.TEAM_BLUE)
	var red: float = damage_done(Config.TEAM_RED)
	_finish(DRAW if absf(blue - red) < 0.0001 else (Config.TEAM_BLUE if blue > red else Config.TEAM_RED), true)

## Quanto a equipa `team` já partiu do castelo inimigo (0..1 dos tijolos).
func damage_done(team: int) -> float:
	var enemy = castles[1 - team]
	return 1.0 - float(enemy.alive_count) / maxf(float(enemy.count()), 1.0)

func _finish(team: int, timed: bool = false) -> void:
	if winner >= 0:
		return
	winner = team
	if nexus != null and nav != null:
		nav.stop_updates()
	if net != null:
		if net.is_host():
			net.on_finish(team, timed)
		net.detach()
	audio.play("unleash", 0.0)
	# A música do fim: a subir na vitória, a descer na derrota (Music Jingles do Kenney, CC0).
	var won: bool = spectator or (player != null and team == int(player.team))
	audio.play("k:jingles_STEEL02" if won else "k:jingles_STEEL05", -3.0)
	for b in bots:
		b.active = false
	for r in robots:
		if bool(r.alive):
			r.emote(18 if int(r.team) == team else 5, 999.0)   # troféu (o dobrão do GANCHO) ou lágrima no ecrã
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
## o anel no chão quando um tijolo se parte. Quando o último tijolo cai, a partida acaba.
func watch_field(field) -> void:
	field.brick_hit.connect(func(i: int, pos: Vector3, _left: int) -> void:
		gfx.brick_hit(pos, Vector3.ZERO, field.color)
		_brick_audio("hit_%d" % (i % 3), pos))
	field.brick_broken.connect(func(i: int, pos: Vector3) -> void:
		gfx.brick_break(pos, Vector3.ZERO, field.color)
		_brick_audio("break_%d" % (i % 3), pos)
		if int(field.alive_count) == 0 and not free_mode and overload == null:
			_castle_down(int(field.team)))

## Os abanões dos efeitos do jogo chegam à câmara de quem joga.
func _process(dt: float) -> void:
	_adapt_resolution(dt)
	if (free_mode or training) and player != null and player.kit != null:
		# Para testar: a ultimate sempre carregada (no MODO LIVRE, também moeda à vontade).
		if free_mode:
			player.kit.coins = maxi(int(player.kit.coins), 99999)
		player.kit.ult_charge = SiegePowers.ULTIMATE_FULL
		player.kit.ult_wait = 0.0
	if player != null and loading == null and winner < 0 and score != null and not free_mode and (net == null or not net.is_client()):
		time_left = maxf(time_left - dt, 0.0)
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
	# O tijolo a desfazer-se: baque e estilhaços por cima do som do jogo.
	if sound.begins_with("break_"):
		audio.play_at("cs_crumble_%s" % sound.right(1), pos, -2.0, randf_range(0.9, 1.1))

## Um robô da partida (quem joga ou um bot), no seu lugar à porta da torre de menagem.
func _spawn_robot(e: Dictionary):
	var team: int = int(e.team)
	var color: Color = Config.team_color(team)
	var local: bool = bool(e.local)
	var r = FpsPlayer.new()
	add_child(r)
	r.setup(self, team, int(e.skin), color, local)
	var net_who: String = String(e.get("net", "bot"))
	if not local:
		r.name = "Bot%d_%d" % [team, int(e.slot)] if net_who == "bot" else ("P2" if net_who == "client" else "P1")
	# O kit (moeda, as abilidades iniciais e a ultimate do robô) e o canhão.
	r.kit = SiegeKit.new()
	r.kit.setup(r, abilities, int(e.skin))
	r.add_child(r.kit)
	for id in e.abilities:
		if not r.kit.owned.has(id):
			r.kit.owned.append(id)
	r.kit.slots = Array(e.abilities).duplicate()
	r.kit.gear_effects = gear
	r.weapon = SiegeWeapon.new()
	r.weapon.setup(r, combat)
	r.add_child(r.weapon)
	combat.robots.append(r)
	robots.append(r)
	r.collision_mask = 1 | Config.GUARD_BIT | Config.barrier_bit(1 - team)   # a barreira do castelo inimigo trava (e a guarda das beiras)
	if free_mode:
		r.collision_mask = 1 | Config.GUARD_BIT   # no modo livre os castelos estão abertos
	var blue: bool = team == Config.TEAM_BLUE
	r.spawn_at(Fortress.spawn_point(Vector3(-castle_x() if blue else castle_x(), 0, 0), 1.0 if blue else -1.0, int(e.slot)), -PI * 0.5 if blue else PI * 0.5)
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
	r.died.connect(func(pos: Vector3, _from: Vector3) -> void:
		if controls != null:
			controls.kill_feed(r.killer, r)
		if r.killer != null and is_instance_valid(r.killer) and r.killer.alive:
			r.killer.emote(8, 1.8)   # o ecrã do BIT e do GANCHO: olhos de estrela ao destruir alguém
		fx.robot_burst(pos, color)
		# A explosão e o fumo negro do Kenney, com o estrondo (Sci-fi Sounds, CC0).
		fx.explosion(pos + Vector3(0, 0.9, 0))
		audio.play_at("k:explosionCrunch_%03d" % randi_range(0, 4), pos, -1.0, randf_range(0.92, 1.06)))
	r.respawned.connect(func(pos: Vector3) -> void:
		fx.respawn_beam(pos, color)
		audio.play_at("k:forceField_00%d" % randi_range(0, 1), pos, -7.0))
	if not local:
		if net != null and net.in_match and (net.is_client() or net_who == "client"):
			# Na rede: um robô de outro telemóvel (no P2, todos os outros; no anfitrião, o do P2).
			r.remote = true
			r.net_locked = net.is_client()
			r.kit.net_locked = r.net_locked
		else:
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
	if nexus != null and nav != null:
		await nav.drain()
	if net != null and is_instance_valid(net):
		net.close()
		net.queue_free()
		net = null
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
## A meta é o limite em uso (o das Opções, 60 por omissão; ver _match_rate), não um número fixo:
## a 30 FPS o jogo está a cumprir e a imagem não perde nitidez. Primeiro desce a resolução, até
## ~480 linhas; se mesmo assim não chegar, desce um degrau de FPS (60 → 30) e a imagem volta a
## ficar nítida (VideoSettings.adapt_match). Durante o carregamento não mede.
func _adapt_resolution(dt: float) -> void:
	_update_fps_label()
	if not OS.has_feature("mobile"):
		return
	if not _rated or loading != null:
		_frames = 0
		_frame_time = 0.0
		return
	_frames += 1
	# O tempo real: o abrandar do fim (Engine.time_scale) não pode parecer uma quebra.
	_frame_time += dt / maxf(Engine.time_scale, 0.01)
	if _frame_time < 1.5:
		return
	var fps: float = float(_frames) / _frame_time
	_frames = 0
	_frame_time = 0.0
	var vp := get_viewport()
	if _adapt.is_empty():
		_adapt = {"scale": vp.scaling_3d_scale, "fps": video_fps}
	var screen: Vector2i = DisplayServer.window_get_size()
	_adapt = VideoSettings.adapt_match(_adapt, fps, video_fps, 0.75 if weak_device else 0.9, VideoSettings.scale_floor(mini(screen.x, screen.y)), DisplayServer.screen_get_refresh_rate())
	vp.scaling_3d_scale = float(_adapt.scale)
	if Engine.max_fps != int(_adapt.fps):
		Engine.max_fps = int(_adapt.fps)

## O ritmo da partida. O menu deixa o motor a descansar a 30 imagens por segundo (main.gd,
## IDLE_FPS) e a troca de cena não o repunha: as partidas corriam a 30 e a resolução 3D caía ao
## mínimo. Quando o carregamento começa, passa ao limite das Opções e o ecrã fica ligado; o
## main.gd repõe as duas coisas ao voltar ao menu. Sem ecrã (os testes) o motor corre livre.
func _match_rate(force: bool = false) -> void:
	var video = VideoSettings.new()
	video.load_preferences()
	video_fps = int(video.target_fps())
	show_fps = bool(video.show_fps)
	_adapt = {}
	_rated = true
	if force or DisplayServer.get_name() != "headless":
		Engine.max_fps = video_fps
	DisplayServer.screen_set_keep_on(true)

## "Mostrar FPS" nas Opções: no canto, as imagens por segundo, a resolução 3D e o tempo de cada
## imagem (para se ver o que o telemóvel aguenta).
func _update_fps_label() -> void:
	if not show_fps:
		if _fps_label != null:
			_fps_label.visible = false
		return
	if _fps_label == null:
		var layer := CanvasLayer.new()
		layer.layer = 90
		layer.name = "ContadorFPS"
		add_child(layer)
		_fps_label = Label.new()
		_fps_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_fps_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_fps_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_fps_label.add_theme_font_size_override("font_size", 15)
		_fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_fps_label.add_theme_constant_override("outline_size", 5)
		layer.add_child(_fps_label)
	_fps_label.visible = true
	# Em baixo, ao meio (fora dos botões e do entalhe, que com o telemóvel deitado fica de lado).
	_fps_label.offset_bottom = -4.0
	var fps: float = Engine.get_frames_per_second()
	# A física em uso (a versão do Redmi 15C usa a do Jolt).
	var engine: String = "Jolt" if String(ProjectSettings.get_setting_with_override("physics/3d/physics_engine")) == "Jolt Physics" else "Godot"
	_fps_label.text = "%d FPS · %d%% · %.1f ms · %s" % [roundi(fps), roundi(get_viewport().scaling_3d_scale * 100.0), 1000.0 / maxf(fps, 1.0), engine]

## GPU de telemóvel de gama baixa (Mali-G52/G57 dos Helio e Dimensity de entrada, PowerVR,
## Adreno 5xx e 610/619).
static func is_weak_gpu(adapter: String) -> bool:
	var a := adapter.to_lower()
	for k in ["mali-g5", "mali-g6", "mali-t", "powervr", "adreno (tm) 5", "adreno (tm) 4", "adreno (tm) 610", "adreno (tm) 619", "adreno (tm) 613"]:
		if a.contains(k):
			return true
	return false

## O telemóvel e a imagem 3D: os fracos com menos resolução (o _build e os mapas leem weak_device,
## por isso corre logo no _ready, em todos os caminhos).
func _prepare_device() -> void:
	_scale_before = get_viewport().scaling_3d_scale
	if OS.has_feature("mobile"):
		# (a versão do Samsung A15 é mais bonita: não conta como fraco, mesmo com a Mali-G57)
		weak_device = VideoSettings.weak_match_device(VideoSettings.is_strong_build(), is_weak_gpu(RenderingServer.get_video_adapter_name()), VideoSettings.is_budget_phone())
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		get_viewport().scaling_3d_scale = 0.75 if weak_device else 0.9
	# O S23 (o mais fiel ao Blender): os robôs com o grão da pintura, como no hangar.
	if VideoSettings.is_s23_build():
		quality_level = 2

## Este modo joga-se com o telemóvel de lado (horizontal): roda quando o carregamento começa.
## É também aí que a partida passa ao seu ritmo (_match_rate).
func _rotate_landscape() -> void:
	_match_rate()
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)

## A escolha (e o editor dos botões, de volta) ao alto, como os menus do jogo.
static func _rotate_portrait() -> void:
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(int(ProjectSettings.get_setting("display/window/handheld/orientation", DisplayServer.SCREEN_PORTRAIT)))

## O campo da arena original de que o mapa é gémeo (o chão da área dos castelos); na versão
## sombria, o do gémeo escuro.
func _court_key() -> String:
	var consts: Dictionary = map.get_script_constant_map() if map != null else {}
	if twin and consts.has("COURT_TWIN"):
		return String(consts["COURT_TWIN"])
	return String(consts.get("COURT", "aurora"))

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
	# A cor de todos os mapas: um pouco mais viva e com mais contraste (um mapa pode pedir a sua,
	# e a versão sombria traz a dela).
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.06
	env.adjustment_brightness = 1.04
	if map != null and bool(map.get_script_constant_map().get("SKY", false)):
		map.environment(env, sky_mat)
	# O brilho do que brilha (os néons, os cristais, os motores, as pontes de luz, as janelas),
	# como no jogo: num computador sempre, num telemóvel só no visual que o pede (o neon); nunca
	# nos telemóveis fracos (são várias passagens pelo ecrã todo).
	var grade: Dictionary = ArtStyle.look().get("env", {})
	if not weak_device and (bool(grade.get("glow", false)) or not OS.has_feature("mobile") or VideoSettings.is_s23_build()):
		env.glow_enabled = true
		env.glow_intensity = float(grade.get("glow_intensity", 0.45)) if bool(grade.get("glow", false)) else 0.45
		env.glow_bloom = 0.0
		env.glow_hdr_threshold = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	world_environment = env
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
	var consts: Dictionary = map.get_script_constant_map() if map != null else {}
	if consts.has("KEY"):
		key_light.light_color = consts["KEY"].color
		key_light.light_energy = float(consts["KEY"].energy)
		key_light.rotation_degrees = consts["KEY"].angle
	_ambience(String(consts.get("AMBIENCE", "")))
	if twin and map != null and map.get_script_constant_map().has("TWIN"):
		_twin_mood(env, sky_mat, map.get_script_constant_map()["TWIN"])

## O som de fundo do mapa (vento e pássaros, o fundo do mar…), em ciclo e baixinho.
func _ambience(path: String) -> void:
	if path == "" or not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStreamWAV
	if stream == null:
		return
	stream = stream.duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	var player := AudioStreamPlayer.new()
	player.name = "Ambiente"
	player.stream = stream
	player.volume_db = -13.0
	player.autoplay = true
	add_child(player)

## O gémeo do mapa: o mesmo mapa com outro céu, outra névoa, outro sol e outra cor (como as
## arenas gémeas do jogo: Cidade Negra, Aurora Sombria, Vale Corrompido…).
func _twin_mood(env: Environment, sky: ProceduralSkyMaterial, t: Dictionary) -> void:
	sky.sky_top_color = t.sky_top
	sky.sky_horizon_color = t.sky_horizon
	sky.ground_horizon_color = t.sky_horizon
	sky.ground_bottom_color = t.ground_bottom
	# Um mapa com o seu céu próprio (o ESPAÇO: estrelas e planeta) muda-o pelos mesmos nomes.
	if env.sky != null and env.sky.sky_material is ShaderMaterial:
		var own := env.sky.sky_material as ShaderMaterial
		for key in ["sky_top", "sky_horizon", "ground_bottom", "stars", "nebula", "planet_light", "sun_amount", "ring_color", "panorama_bright"]:
			if t.has(key):
				own.set_shader_parameter(key, t[key])
		if t.has("sky_texture"):
			own.set_shader_parameter("panorama", load(String(t.sky_texture)))
	env.fog_enabled = true
	env.fog_light_color = t.fog
	env.fog_density = float(t.fog_density)
	env.fog_sky_affect = 0.0
	env.ambient_light_color = t.ambient
	env.ambient_light_energy = float(t.ambient_energy)
	env.adjustment_enabled = true
	env.adjustment_saturation = float(t.saturation) * 1.15
	env.adjustment_contrast = float(t.contrast) * 1.05
	key_light.light_color = t.key
	key_light.light_energy = float(t.key_energy)
	key_light.rotation_degrees = t.key_angle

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

func castle_x() -> float:
	return float(map.CASTLE_X)

## Um modelo do Kenney (glb) no mapa: as malhas juntam-se às do mapa (poucas chamadas de
## desenho) e a colisão é a caixa do modelo; `solid` = fração da largura que trava (0 = só se
## vê, como o chão das estradas).
func prop(path: String, pos: Vector3, yaw_deg: float, scale: Vector3, solid: float = 1.0) -> void:
	var info: Dictionary = _model(path)
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var xf := Transform3D(basis * Basis.from_scale(scale), pos)
	for part in info.parts:
		world.add_mesh(part[0], xf * (part[1] as Transform3D))
	if solid > 0.0:
		var box: AABB = info.aabb
		var size: Vector3 = box.size * scale * Vector3(solid, 1.0, solid)
		world.add_shape(world._box_shape(size), Transform3D(basis, xf * box.get_center()))

func _model(path: String) -> Dictionary:
	if _models.has(path):
		return _models[path]
	var root: Node = (load(path) as PackedScene).instantiate()
	var parts: Array = []
	var box := AABB()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != root and n is Node3D:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		parts.append([(mi as MeshInstance3D).mesh, xf])
		var b: AABB = xf * (mi as MeshInstance3D).mesh.get_aabb()
		box = b if parts.size() == 1 else box.merge(b)
	root.free()
	_models[path] = {"parts": parts, "aabb": box}
	return _models[path]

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
