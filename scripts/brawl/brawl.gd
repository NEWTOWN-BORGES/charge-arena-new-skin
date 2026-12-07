extends "res://scripts/castle_siege/castle_siege.gd"
## O MATA-MATA: 10 robôs, todos contra todos (tu e 9 bots, cada um na sua equipa), no FERRO-VELHO
## visto de cima, ao estilo do Brawl Stars. Ganha quem tiver mais abates ao fim de 5 minutos; quem
## é destruído renasce no nascimento mais longe dos inimigos.
##
## Aproveita as peças do Castle Siege (o robô, as armas, o combate, as abilidades, o dinheiro e os
## buffs, os efeitos, os sons, a navegação e os bots): sem castelos, sem corredores e sem SOBRECARGA.
## A câmara é a de cima (brawl_camera.gd), os controlos são os dois joysticks (brawl_controls.gd),
## os bots caçam todos (brawl_bot.gd) e o fim é o pódio (brawl_score.gd).

const BrawlMap = preload("res://scripts/brawl/brawl_map.gd")
const BrawlBot = preload("res://scripts/brawl/brawl_bot.gd")
const BrawlControls = preload("res://scripts/brawl/brawl_controls.gd")
const BrawlScore = preload("res://scripts/brawl/brawl_score.gd")
const BrawlCamera = preload("res://scripts/brawl/brawl_camera.gd")
const BrawlMonsters = preload("res://scripts/brawl/brawl_monsters.gd")
const BrawlHealth = preload("res://scripts/brawl/brawl_health.gd")

const ROBOTS := 10
const BRAWL_TIME := 300.0
const REVEAL := 4.0                 # a esta distância vê-se quem está dentro de um arbusto
const SHOT_REVEAL := 1.2            # quem dispara de dentro de um arbusto fica à vista um bocado

var top_down := true                # (FpsPlayer: o corpo à vista, sem arma de 1.ª pessoa)
var no_castles := true              # (abilidades: as versões sem castelos)
var trail_points: Array = []
var spawn_points: Array = []
var kills: Dictionary = {}          # robô -> abates
var _shots: Dictionary = {}         # robô -> [tiros, segundos à vista]
var pad                             # os dois joysticks (BrawlControls)
var board                           # o pódio (BrawlScore)
var top_cam                         # a câmara de cima (BrawlCamera)
var mobs                            # os monstros dos covis e os barões (BrawlMonsters)
var monsters: Array = []            # (o combate junta-os aos alvos: explosões e abilidades)
var heal_spots                      # os PONTOS DE VIDA espalhados pelo mapa (BrawlHealth)

func _ready() -> void:
	_quit_on_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	_prepare_device()
	map_id = "ferro_velho"
	map = BrawlMap
	trail_points = BrawlMap.trail_points()
	spawn_points = BrawlMap.spawns()
	team_size = 1
	if intro:
		# A escolha do robô e das abilidades, ao alto como os menus (sem mapa nem objetivo).
		_rotate_portrait()
		var pick := SiegePick.new()
		pick.brawl = true
		add_child(pick)
		pick.back.connect(leave)
		pick.confirmed.connect(func(skin: int, picks: Array) -> void:
			spectator = bool(pick.spectate)
			pick.queue_free()
			_start(skin, picks))
		return
	_rotate_landscape()
	var skins := Skins.new()
	skins.load_preferences()
	_start(int(skins.selected), [])

func _start(skin: int, picks: Array) -> void:
	time_left = BRAWL_TIME
	lineup = _make_lineup(skin, picks)
	if intro:
		_rotate_landscape()
		loading = SiegeLoading.new()
		loading.setup(lineup)
		loading.ffa = true
		add_child(loading)
	_build()

## As ultimates que só servem com castelos (roubar tijolos, florir e blindar o castelo) trocam
## aqui por outras do jogo que servem em campo aberto.
const FIELD_ULTIMATES := {"plunder": "thunder", "bloom": "meteors", "plating": "surge"}

static func field_ultimate(id: String) -> String:
	return String(FIELD_ULTIMATES.get(id, id))

## Tu e 9 bots, cada um na sua equipa (0 a 9), com 10 personagens diferentes.
func _make_lineup(skin: int, picks: Array, _taken: Array = []) -> Array:
	var start: Array = picks if picks.size() == 2 else SiegePowers.STARTER.duplicate()
	var out: Array = [{"team": 0, "skin": skin, "who": "TU", "local": true, "slot": 0,
		"abilities": start, "ultimate": field_ultimate(SiegePowers.ultimate_for_skin(skin))}]
	var used: Array = [SiegePowers.character_of(skin)]
	var pool: Array = range(Skins.CATALOG.size())
	pool.shuffle()
	var lists: Array = SiegeBot.WISHLISTS.duplicate()
	lists.shuffle()
	for t in range(1, ROBOTS):
		var bot_skin: int = free_skin(pool, used)
		used.append(SiegePowers.character_of(bot_skin))
		var wants: Array = (lists[t % lists.size()] as Array).filter(func(id): return BrawlBot.OPEN_FIELD.has(String(id)))
		if wants.size() < 2:
			wants = SiegePowers.STARTER.duplicate() + wants
		out.append({"team": t, "skin": bot_skin, "who": "BOT", "local": false, "slot": t,
			"abilities": wants.slice(0, 2), "wants": wants.slice(2), "route": t % 3,
			"ultimate": field_ultimate(SiegePowers.ultimate_for_skin(bot_skin))})
	if spectator:
		# MODO ESPECTADOR: o teu lugar também é de um bot (com o robô que escolheste); tu só vês.
		var wants0: Array = (lists[0] as Array).filter(func(id): return BrawlBot.OPEN_FIELD.has(String(id)))
		if wants0.size() < 2:
			wants0 = SiegePowers.STARTER.duplicate() + wants0
		out[0] = {"team": 0, "skin": skin, "who": "BOT", "local": false, "slot": 0,
			"abilities": wants0.slice(0, 2), "wants": wants0.slice(2), "route": 0,
			"ultimate": field_ultimate(SiegePowers.ultimate_for_skin(skin))}
	return out

func _build() -> void:
	_setup_environment()
	await _step(0.06)
	world = StaticWorld.new()
	add_child(world)
	map.build(self)
	world.commit()
	await _step(0.3)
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
	await _step(0.4)
	for e in lineup:
		var r = _spawn_robot(e)
		if bool(e.local):
			player = r
		await _step(0.4 + 0.35 * float(robots.size()) / float(lineup.size()))
	if spectator:
		# Ninguém joga: o "jogador" dos sistemas é o primeiro bot; a câmara segue quem o espectador escolher.
		player = robots[0]
	gfx.set_robots(robots)
	# A câmara de cima, e os ouvidos no teu robô (os sons ouvem-se de onde ele está).
	top_cam = BrawlCamera.new()
	top_cam.name = "CamaraDeCima"
	add_child(top_cam)
	top_cam.target = player
	top_cam.snap()
	gfx.camera = top_cam
	var ears := AudioListener3D.new()
	if spectator:
		top_cam.add_child(ears)      # no MODO ESPECTADOR ouve-se de onde a câmara está
	else:
		player.add_child(ears)
		ears.position = Vector3(0, 1.6, 0)
	ears.make_current()
	aim = SiegeAim.new()
	aim.setup(player, abilities)
	add_child(aim)
	shop = SiegeShop.new()
	shop.setup(player)
	add_child(shop)
	pad = BrawlControls.new()
	pad.spectator = spectator
	pad.setup(self, player)
	pad.exit_requested.connect(leave)
	add_child(pad)
	board = BrawlScore.new()
	board.again.connect(func() -> void:
		Engine.time_scale = 1.0
		get_tree().reload_current_scene())
	board.leave.connect(leave)
	add_child(board)
	abilities.notice.connect(func(caster, text: String) -> void:
		if caster == player and not spectator:
			pad.toast(text))
	nav = SiegeNav.new()
	add_child(nav)
	nav.build(self, loading == null)
	if not nav.done:
		await _step(0.85)
		await nav.baked
	# Os robôs de lata nos covis e os barões nos fossos (depois da navmesh: andam por ela).
	mobs = BrawlMonsters.new()
	add_child(mobs)
	mobs.setup(self, BrawlMap.layout())
	monsters = mobs.list
	# Os PONTOS DE VIDA: caixas de reparação espalhadas pelo mapa.
	heal_spots = BrawlHealth.new()
	add_child(heal_spots)
	heal_spots.setup(self)
	var steps := SiegeSteps.new()
	steps.name = "Passos"
	add_child(steps)
	steps.setup(self)
	if not spectator:   # no MODO ESPECTADOR não há sensação (tremer, vinheta): ninguém joga
		var feel := SiegeFeel.new()
		feel.name = "Sensacao"
		add_child(feel)
		feel.setup(self, world_environment)
	await _step(1.0)
	if loading != null:
		while loading.shown() < 2.6:
			await get_tree().process_frame
		loading.close()
		loading = null
	audio.play("k:jingles_HIT15", -6.0)

## Um robô do mata-mata: no seu nascimento, a olhar para o meio; um bot leva a cabeça do mata-mata.
func _spawn_robot(e: Dictionary):
	var team: int = int(e.team)
	var local: bool = bool(e.local)
	# Tu a azul; os outros a vermelho (todos são inimigos), como no Brawl Stars.
	var color: Color = Config.team_color(Config.TEAM_BLUE if local else Config.TEAM_RED)
	var r = FpsPlayer.new()
	add_child(r)
	r.setup(self, team, int(e.skin), color, local)
	if not local:
		r.name = "Bot%d" % team
	r.kit = SiegeKit.new()
	r.kit.setup(r, abilities, int(e.skin))
	r.add_child(r.kit)
	for id in e.abilities:
		if not r.kit.owned.has(id):
			r.kit.owned.append(id)
	r.kit.slots = Array(e.abilities).duplicate()
	r.kit.ultimate = String(e.ultimate)
	r.kit.gear_effects = gear
	r.weapon = SiegeWeapon.new()
	r.weapon.setup(r, combat)
	r.add_child(r.weapon)
	combat.robots.append(r)
	robots.append(r)
	kills[r] = 0
	r.collision_mask = 1 | Config.GUARD_BIT
	var at: Vector3 = spawn_points[int(e.slot) % spawn_points.size()]
	r.spawn_at(at, _facing_center(at))
	r.stepped.connect(fx.step_dust)
	r.landed.connect(fx.land)
	r.jumped.connect(fx.jump_puff)
	r.damaged.connect(func(_amount: float, from: Vector3) -> void:
		var chest: Vector3 = r.global_position + Vector3(0, 1.1, 0)
		fx.hit_sparks(chest + (from - chest).normalized() * 0.35, color))
	r.died.connect(func(pos: Vector3, _from: Vector3) -> void:
		var killer = r.killer
		# (quem destrói pode ser um monstro: esse abate não conta para ninguém)
		if killer != null and is_instance_valid(killer) and killer != r and robots.has(killer) and winner < 0:
			kills[killer] = int(kills.get(killer, 0)) + 1
			if killer.alive:
				killer.emote(8, 1.8)
		if pad != null:
			pad.kill_feed(killer, r)
		fx.robot_burst(pos, color)
		fx.explosion(pos + Vector3(0, 0.9, 0))
		audio.play_at("k:explosionCrunch_%03d" % randi_range(0, 4), pos, -1.0, randf_range(0.92, 1.06))
		# Renasce no nascimento mais longe dos inimigos vivos.
		var spot: Vector3 = respawn_spot(r)
		r._spawn = spot
		r._spawn_yaw = _facing_center(spot))
	r.respawned.connect(func(pos: Vector3) -> void:
		fx.respawn_beam(pos, color)
		audio.play_at("k:forceField_00%d" % randi_range(0, 1), pos, -7.0))
	if not local:
		var bot := BrawlBot.new()
		bot.setup(r, self, int(e.route), Array(e.wants))
		r.add_child(bot)
		bots.append(bot)
	return r

## O nascimento mais longe dos inimigos vivos (o mais seguro para voltar).
func respawn_spot(who) -> Vector3:
	var best: Vector3 = spawn_points[0]
	var best_d := -1.0
	for p in spawn_points:
		var nearest := INF
		for r in robots:
			if r == who or not is_instance_valid(r) or not bool(r.alive):
				continue
			nearest = minf(nearest, (r.global_position - p).length())
		if nearest > best_d:
			best_d = nearest
			best = p
	return best

static func _facing_center(at: Vector3) -> float:
	return atan2(at.x, at.z)

## A classificação: mais abates primeiro.
func ranking() -> Array:
	var order: Array = robots.duplicate()
	order.sort_custom(func(a, b): return int(kills.get(a, 0)) > int(kills.get(b, 0)))
	return order

func in_own_castle(_r) -> bool:
	return false

## Os arbustos escondem: quem lá está não se vê (nem os bots o veem) a mais de REVEAL metros, a
## não ser que tenha disparado há pouco.
## Um ponto dentro da imagem da tua câmara (com uma margem): o que tu vês. Os bots só te veem se tu
## os vês a eles (brawl_bot), e a mira presa só prende o que está no ecrã (brawl_controls).
func on_screen(pos: Vector3, margin: float = 0.03) -> bool:
	if top_cam == null or not is_instance_valid(top_cam) or not top_cam.is_inside_tree() or top_cam.is_position_behind(pos):
		return false
	var size: Vector2 = top_cam.get_viewport().get_visible_rect().size
	var p: Vector2 = top_cam.unproject_position(pos)
	return p.x >= size.x * margin and p.x <= size.x * (1.0 - margin) and p.y >= size.y * margin and p.y <= size.y * (1.0 - margin)

func hidden_from(viewer, r) -> bool:
	if r == viewer or r == null or not bool(r.alive):
		return false
	if float((_shots.get(r, [0, 0.0]) as Array)[1]) > 0.0:
		return false
	if not BrawlMap.in_bush(r.global_position):
		return false
	return viewer == null or viewer.global_position.distance_to(r.global_position) > REVEAL

func _update_bushes(dt: float) -> void:
	for r in robots:
		if not is_instance_valid(r):
			continue
		var rec: Array = _shots.get(r, [0, 0.0])
		var shots: int = int(r.weapon.shots) if r.weapon != null else 0
		if shots != int(rec[0]):
			rec = [shots, SHOT_REVEAL]
		else:
			rec[1] = maxf(float(rec[1]) - dt, 0.0)
		_shots[r] = rec
		# Os arbustos escondem de quem joga (no MODO ESPECTADOR, do robô seguido).
		var viewer = pad.watch if spectator and pad != null and pad.watch != null else player
		if r != viewer:
			r.visible = not hidden_from(viewer, r)
		else:
			r.visible = true

func _process(dt: float) -> void:
	_adapt_resolution(dt)
	if player != null:
		_update_bushes(dt)
		# O DRAGÃO DE FERRO: quem o derrotou regenera.
		for r in robots:
			if is_instance_valid(r) and bool(r.alive) and r.kit != null and float(r.kit.buff("dragon")) > 0.0:
				r.heal(6.0 * dt)
	if player != null and loading == null and winner < 0:
		time_left = maxf(time_left - dt, 0.0)
		if time_left <= 0.0:
			_time_up()
	if top_cam != null and gfx != null:
		var shake: Vector3 = gfx.camera_shake(dt)
		top_cam.h_offset = shake.x
		top_cam.v_offset = shake.y

func _time_up() -> void:
	_finish_brawl()

func _finish(_team: int, _timed: bool = false) -> void:
	_finish_brawl()

func _finish_brawl() -> void:
	if winner >= 0 or robots.is_empty():
		return
	var order: Array = ranking()
	winner = int(order[0].team)
	audio.play("unleash", 0.0)
	audio.play("k:jingles_STEEL02" if order[0] == player and not spectator else "k:jingles_STEEL05", -3.0)
	for b in bots:
		b.active = false
	for i in order.size():
		var r = order[i]
		if bool(r.alive):
			r.emote(18 if i == 0 else 5, 999.0)
	if player != null:
		player.intent.release_all()
	if pad != null:
		pad.process_mode = Node.PROCESS_MODE_DISABLED
		pad.visible = false
	if aim != null:
		aim.hide_aim()
	Engine.time_scale = 0.35
	get_tree().create_timer(1.1, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)
	board.show_podium(order, kills, null if spectator else player)
