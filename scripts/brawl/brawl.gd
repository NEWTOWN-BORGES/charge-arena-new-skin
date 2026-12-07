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
const BrawlRecords = preload("res://scripts/brawl/brawl_records.gd")
const BrawlPowers = preload("res://scripts/brawl/brawl_powers.gd")

const ROBOTS := 10
const BRAWL_TIME := 300.0
const REVEAL := 4.0                 # a esta distância vê-se quem está dentro de um arbusto
const SHOT_REVEAL := 1.2            # quem dispara de dentro de um arbusto fica à vista um bocado
# O que prende: as sequências, os abates seguidos e o prémio na cabeça do líder.
const MULTI_GAP := 4.0              # abates a menos disto um do outro: DUPLO!, TRIPLO!…
const BOUNTY_MIN := 3               # o líder com pelo menos isto (e à frente de todos) leva o prémio na cabeça
const BOUNTY := 150                 # o que ganha quem o destrói
const HIT_STOP := 0.07              # o tempo quase para quando destróis alguém
# A música da partida (uma só, em ciclo) e o som do sítio (o rio, o vento, o fosso do barão).
const MUSIC := {"calma": "res://audio/polished/music_match.ogg", "barao": "res://audio/polished/music_skin_1.ogg"}
const RIVER_SOUND := [Vector3(-48, 0.3, -48), Vector3(-16, 0.3, -16), Vector3(16, 0.3, 16), Vector3(48, 0.3, 48)]
const WIND_SOUND := [Vector3(-50, 3, 50), Vector3(50, 3, -50)]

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
var powers                          # as 15 abilidades do MATA-MATA (BrawlPowers)
# As contas da partida (para as sequências, os anúncios e o resumo do fim).
var streak: Dictionary = {}         # robô -> abates seguidos sem ser destruído
var best_streak: Dictionary = {}
var deaths: Dictionary = {}
var mob_kills: Dictionary = {}      # robô -> bichos destruídos
var damage_by: Dictionary = {}    # robô -> dano feito (a robôs e a bichos)
var first_blood := false
var bounty = null                   # o líder com o prémio na cabeça
var _multi: Dictionary = {}         # robô -> [abates seguidos, quando foi o último]
var _nemesis: Dictionary = {}       # robô -> quem o destruiu por último (para a VINGANÇA)
var _bounty_paid: Dictionary = {}   # robô -> os abates que tinha quando lhe tiraram o prémio (só volta com mais)
var _clock := 0.0
var records_path: String = BrawlRecords.PATH
var summary: Dictionary = {}        # o resumo do fim (as tuas contas e os recordes)
var music: AudioStreamPlayer
var music_key := ""
var _music_streams: Dictionary = {}
var _music_db := -15.0
var _sonar: AudioStreamPlayer3D     # o zumbido do fosso do barão vivo mais perto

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
	# No MATA-MATA só há as abilidades de lá (SiegePowers.BRAWL).
	var start: Array = picks if picks.size() == 2 and SiegePowers.BRAWL.has(String(picks[0])) and SiegePowers.BRAWL.has(String(picks[1])) else SiegePowers.BRAWL_STARTER.duplicate()
	var out: Array = [{"team": 0, "skin": skin, "who": "TU", "local": true, "slot": 0,
		"abilities": start, "ultimate": field_ultimate(SiegePowers.ultimate_for_skin(skin))}]
	var used: Array = [SiegePowers.character_of(skin)]
	var pool: Array = range(Skins.CATALOG.size())
	pool.shuffle()
	for t in range(1, ROBOTS):
		var bot_skin: int = free_skin(pool, used)
		used.append(SiegePowers.character_of(bot_skin))
		# Cada bot leva duas das 15 ao calhas e quer comprar as outras (pela ordem em que lhe saíram).
		var wants: Array = SiegePowers.BRAWL.duplicate()
		wants.shuffle()
		out.append({"team": t, "skin": bot_skin, "who": "BOT", "local": false, "slot": t,
			"abilities": wants.slice(0, 2), "wants": wants.slice(2), "route": t % 3,
			"ultimate": field_ultimate(SiegePowers.ultimate_for_skin(bot_skin))})
	if spectator:
		# MODO ESPECTADOR: o teu lugar também é de um bot (com o robô que escolheste); tu só vês.
		var wants0: Array = SiegePowers.BRAWL.duplicate()
		wants0.shuffle()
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
	shop.catalog = SiegePowers.brawl_list()      # só as do MATA-MATA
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
	# As 15 abilidades do MATA-MATA (o que deixam no mapa, os iscos, os bichos domados…).
	powers = BrawlPowers.new()
	add_child(powers)
	powers.setup(self)
	var steps := SiegeSteps.new()
	steps.name = "Passos"
	add_child(steps)
	steps.setup(self)
	combat.dealt.connect(func(caster, _target, amount: float) -> void:
		if caster != null and robots.has(caster):
			damage_by[caster] = float(damage_by.get(caster, 0.0)) + amount)
	_start_sound()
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
	r.kit.cards_on = false          # sem cartas de melhoria no MATA-MATA (por agora)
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
		if powers != null:
			# Um bicho domado dá o abate ao dono; marcado (MARCA DO CAÇADOR), dá o prémio a quem marcou.
			killer = powers.credit(killer)
			powers.mark_bonus(r)
		# (quem destrói pode ser um monstro: esse abate não conta para ninguém)
		if killer != null and is_instance_valid(killer) and killer != r and robots.has(killer) and winner < 0:
			kills[killer] = int(kills.get(killer, 0)) + 1
			if killer.alive:
				killer.emote(8, 1.8)
		if pad != null:
			pad.kill_feed(killer, r)
		_on_kill(r, killer)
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

## Um robô destruído: as contas (a sequência dele acaba; a de quem o destruiu cresce), as moedas a
## mais (PRIMEIRO SANGUE, FIM DA SEQUÊNCIA, VINGANÇA, SEQUÊNCIA ×3, IMPARÁVEL, o PRÉMIO na cabeça) — os
## bots também as ganham —, as letras grandes para quem joga (no espectador, para o seguido), o toque,
## a vibração e o hit-stop.
func _on_kill(victim, killer) -> void:
	deaths[victim] = int(deaths.get(victim, 0)) + 1
	var ended: int = int(streak.get(victim, 0))
	streak[victim] = 0
	var viewer = pad.watch if spectator and pad != null else player
	var by_robot: bool = killer != null and is_instance_valid(killer) and killer != victim and robots.has(killer) and winner < 0
	if victim == player and pad != null and not spectator:
		pad.killed_by = pad._name_of(killer) if killer != null and is_instance_valid(killer) and killer != victim else ""
	if not by_robot:
		_update_bounty()
		return
	streak[killer] = int(streak.get(killer, 0)) + 1
	var st: int = int(streak[killer])
	best_streak[killer] = maxi(int(best_streak.get(killer, 0)), st)
	var rec: Array = _multi.get(killer, [0, -99.0])
	var multi: int = (int(rec[0]) + 1) if _clock - float(rec[1]) < MULTI_GAP else 1
	_multi[killer] = [multi, _clock]
	# Do menos ao mais importante: as letras grandes mostram o último que se juntar.
	var bonus := 0
	var big := ""
	var color := Color("ffd23f")
	var sound := ""
	var news := ""                  # o que os outros ficam a saber (no aviso)
	var who: String = pad._name_of(killer) if pad != null else ""
	if not first_blood:
		first_blood = true
		bonus += 50
		big = "PRIMEIRO SANGUE"
		color = Color("ff4d5e")
		sound = "goal"
		news = "PRIMEIRO SANGUE: %s" % who
	if ended >= 3:
		bonus += 50
		big = "FIM DA SEQUÊNCIA"
		color = Color("7dd3fc")
		sound = "k:jingles_HIT15"
		news = "%s ACABOU COM A SEQUÊNCIA DE %d" % [who, ended]
	if _nemesis.get(killer) == victim:
		bonus += 50
		big = "VINGANÇA!"
		color = Color("c084fc")
		sound = "k:jingles_HIT15"
	_nemesis.erase(killer)
	_nemesis[victim] = killer
	if st == 3:
		bonus += 50
		big = "SEQUÊNCIA ×3"
		color = Color("ffd23f")
		sound = "power"
	elif st >= 5 and st % 2 == 1:
		bonus += 100
		big = "IMPARÁVEL ×%d" % st
		color = Color("ff8a2a")
		sound = "power"
		news = "%s ESTÁ IMPARÁVEL (×%d)!" % [who, st]
	if multi >= 2:
		big = ["DUPLO!", "TRIPLO!", "QUÁDRUPLO!"][multi - 2] if multi <= 4 else "MASSACRE!"
		color = Color("ffd23f") if multi == 2 else Color("ff8a2a")
		sound = "surge" if multi == 2 else "unleash"
	if victim == bounty:
		_bounty_paid[victim] = int(kills.get(victim, 0))
		bonus += BOUNTY
		big = "PRÉMIO!"
		color = Color("ffd23f")
		sound = "k:jingles_STEEL02"
		news = "%s GANHOU O PRÉMIO (+%d)" % [who, BOUNTY]
	if bonus > 0 and killer.kit != null:
		killer.kit.earn(bonus)
		if combat != null:
			combat.show_coins(killer, killer.global_position + Vector3(0, 2.4, 0), bonus)
	if pad != null:
		if killer == viewer:
			var gain: int = bonus + (SiegePowers.COINS_PER_KILL if not spectator else 0)
			var line: String = ("DESTRUÍSTE O %s" % pad._name_of(victim)) if not spectator else ("%s DESTRUIU O %s" % [who, pad._name_of(victim)])
			if gain > 0:
				line += " · +%d" % gain
			pad.banner(big if big != "" else "ABATE!", line, color)
			if sound != "":
				audio.play(sound, -4.0)
			if killer == player and not spectator:
				pad.buzz(110 if multi >= 2 else 60, 1.0 if multi >= 2 else 0.75)
				_hit_stop()
		elif news != "":
			pad.toast(news)
	_update_bounty()

## O prémio na cabeça: o líder com pelo menos BOUNTY_MIN abates e à frente de todos leva uma coroa;
## quem o destrói ganha BOUNTY moedas.
func _update_bounty() -> void:
	var order: Array = ranking()
	var lead = null
	if not order.is_empty():
		var top: int = int(kills.get(order[0], 0))
		if top >= BOUNTY_MIN and (order.size() < 2 or top > int(kills.get(order[1], 0))) and top > int(_bounty_paid.get(order[0], -1)):
			lead = order[0]
	if lead == bounty:
		return
	bounty = lead
	if pad == null:
		return
	pad.bounty = lead
	pad.bounty_coins = BOUNTY
	if lead != null:
		if lead == player and not spectator:
			pad.toast("TENS UM PRÉMIO NA CABEÇA! (+%d PARA QUEM TE DESTRUIR)" % BOUNTY)
		else:
			pad.toast("PRÉMIO NA CABEÇA DE %s: +%d" % [pad._name_of(lead), BOUNTY])

## O hit-stop: o tempo quase para um instante quando destróis alguém (sem ecrã, não).
func _hit_stop() -> void:
	if DisplayServer.get_name() == "headless" or winner >= 0 or not is_inside_tree():
		return
	Engine.time_scale = 0.05
	get_tree().create_timer(HIT_STOP, true, false, true).timeout.connect(func() -> void:
		if winner < 0 and Engine.time_scale < 0.5:
			Engine.time_scale = 1.0)

## O chão debaixo de um ponto (os passos, siege_steps): a água rasa do rio e dos lagos (o fundo está
## abaixo do chão), o metal dos hexágonos (os nascimentos e os fossos dos barões), a areia das trilhas e
## dos covis e a relva no resto.
func step_surface(at: Vector3) -> String:
	if at.y < -0.22:
		return "river"
	var q := Vector2(at.x, at.z)
	for sp in spawn_points:
		if q.distance_to(Vector2(sp.x, sp.z)) < 3.2:
			return "metal"
	var lay: Dictionary = BrawlMap.layout()
	for o in lay.get("objectives", []):
		if q.distance_to(Vector2(float(o.at[0]), float(o.at[1]))) < float(o.radius):
			return "metal"
	for c in lay.get("camps", []):
		if q.distance_to(Vector2(float(c.at[0]), float(c.at[1]))) < 5.5:
			return "sand"
	for p in trail_points:
		if q.distance_to(Vector2(p.x, p.z)) < 2.2:
			return "sand"
	return "grass"

## A música e o som do sítio. A música segue as Opções (ligada e o volume).
func _start_sound() -> void:
	for p in RIVER_SOUND:
		_ambient("pt_rio", p, -6.0, 6.0, 30.0)
	for p in WIND_SOUND:
		_ambient("pt_vento", p, -9.0, 10.0, 42.0)
	_sonar = _ambient("pt_sonar", Vector3(0, 1, 0), -9.0, 7.0, 32.0)
	_sonar.stop()
	var cfg := ConfigFile.new()
	var on := true
	var vol := 0.8
	if cfg.load("user://audio_settings.cfg") == OK:
		on = bool(cfg.get_value("music", "enabled", true))
		vol = float(cfg.get_value("music", "volume", 0.8))
	if not on:
		return
	_music_db = linear_to_db(maxf(vol * vol, 0.00001)) - 11.0
	for key in MUSIC:
		_music_streams[key] = SiegeAir.looped(String(MUSIC[key]))
	music = AudioStreamPlayer.new()
	music.name = "Musica"
	music.volume_db = -40.0
	add_child(music)

func _ambient(file: String, at: Vector3, db: float, unit: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = "Som_" + file
	p.stream = SiegeAir.looped("res://audio/sfx/siege/%s.wav" % file)
	p.volume_db = db
	p.unit_size = unit
	p.max_distance = far
	p.bus = SiegeAudio.WORLD_BUS
	add_child(p)
	p.position = at
	p.play()
	return p

## A música: a calma; com um barão vivo ou no último minuto, a intensa; no fim, cala-se (tocam os
## toques da vitória). Troca a descer até se calar e a subir de novo.
func _update_sound(dt: float) -> void:
	var boss = _nearest_boss()
	if _sonar != null:
		if boss != null:
			_sonar.global_position = boss.global_position + Vector3(0, 1.0, 0)
			if not _sonar.playing:
				_sonar.play()
		elif _sonar.playing:
			_sonar.stop()
	if music == null:
		return
	var want: String = ""
	if winner < 0 and loading == null:
		want = "barao" if boss != null or time_left <= 60.0 else "calma"
	if want != music_key:
		music.volume_db = move_toward(music.volume_db, -40.0, 30.0 * dt)
		if music.volume_db <= -39.0 or not music.playing:
			music_key = want
			if want == "":
				music.stop()
			else:
				music.stream = _music_streams[want]
				music.volume_db = -40.0
				music.play()
	elif music.playing:
		music.volume_db = move_toward(music.volume_db, _music_db, 12.0 * dt)

## O barão vivo mais perto de quem ouve (ou nenhum).
func _nearest_boss():
	if mobs == null:
		return null
	var ears = top_cam.target if top_cam != null and top_cam.target != null else player
	var best = null
	var best_d := INF
	for id in mobs.bosses:
		var m = mobs.bosses[id]
		if not is_instance_valid(m) or not bool(m.alive):
			continue
		var d: float = m.global_position.distance_to(ears.global_position) if ears != null and is_instance_valid(ears) else 0.0
		if d < best_d:
			best_d = d
			best = m
	return best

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
	# O RADAR e a MARCA DO CAÇADOR mostram-no; o ARBUSTO DE BOLSO esconde como os do mapa.
	if powers != null and powers.is_revealed(r):
		return false
	if not BrawlMap.in_bush(r.global_position) and (powers == null or not powers.in_bush(r.global_position)):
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
	_clock += dt
	if player != null:
		_update_sound(dt)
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
	# O resumo e os recordes (no MODO ESPECTADOR não se guardam: ninguém jogou).
	summary = {}
	if not spectator and player != null:
		var stats := {"kills": int(kills.get(player, 0)), "deaths": int(deaths.get(player, 0)),
			"streak": int(best_streak.get(player, 0)), "mobs": int(mob_kills.get(player, 0)),
			"coins": int(player.kit.earned) if player.kit != null else 0,
			"damage": roundi(float(damage_by.get(player, 0.0))), "place": order.find(player) + 1}
		var saved: Dictionary = BrawlRecords.submit(stats, records_path)
		summary = {"stats": stats, "records": saved.records, "beaten": saved.beaten}
		if not (saved.beaten as Array).is_empty():
			get_tree().create_timer(1.4, true, false, true).timeout.connect(func() -> void:
				if is_instance_valid(audio):
					audio.play("k:jingles_HIT13", -4.0))
	board.show_podium(order, kills, null if spectator else player, summary)

func _exit_tree() -> void:
	# Nada fica a tocar ao sair (a música e os sons do sítio largam o ficheiro).
	if music != null:
		music.stop()
		music.stream = null
	for c in get_children():
		if c is AudioStreamPlayer3D:
			(c as AudioStreamPlayer3D).stop()
			(c as AudioStreamPlayer3D).stream = null
	super._exit_tree()
