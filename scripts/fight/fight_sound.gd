extends Node
## O som da LUTA. As gravações são de verdade e já trazem o volume certo (tools/compose_fight_real.py, com a lista em
## art/fight/sons.json); aqui faz-se a mistura: quem se ouve quando toca tudo ao mesmo tempo, o eco de cada campo, a música que sobe
## com a luta e se baixa para os golpes grandes, a câmara lenta que também se ouve, a bancada, a tripulação e o locutor.
## Respeita os volumes das Opções.

const LIST := "res://art/fight/sons.json"
const DIR := "res://audio/sfx/fight/%s.%s"
const P := "res://audio/sfx/premium/%s.wav"
## Os sons do jogo original de que a LUTA ainda precisa; os das abilidades da loja chegam como "ability_<ícone>".
const OLD := {"disparo": "shot_0_0", "meteoros": "meteors", "vortice": "singularity", "flor": "bloom", "salva": "volley", "sentinela": "sentry", "sentinelas": "sentries", "saque": "plunder", "sol_tique": "sun_tick", "laser_tique": "laser_tick",
	"cristal": "plating", "forja": "b_forge", "onda": "void_wave", "poder": "power"}
## O que cada campo dá ao som: o tamanho da sala, quanto ela abafa, quanto se ouve dela, o ambiente, a música e o chão.
const PLACES := {
	"estadio": {"room": 0.80, "damp": 0.45, "wet": 0.13, "gap": 42.0, "air": "ar_estadio", "air_db": -5.0, "music": "musica_estadio", "step": "passo", "crowd": ["aclama", "ohh", 1.0]},
	"navio": {"room": 0.26, "damp": 0.85, "wet": 0.04, "gap": 14.0, "air": "ar_navio", "air_db": -3.0, "music": "musica_navio", "step": "passo_madeira", "crowd": ["tripulacao", "tripulacao", 0.75]},
	"treino": {"room": 0.42, "damp": 0.62, "wet": 0.07, "gap": 20.0, "air": "", "air_db": -20.0, "music": "musica_estadio", "step": "passo", "crowd": []},
}
const LAST_TUNE := "musica_final"      # a música da ronda que decide
const MUSIC_DB := -6.5
## Quem cala quem quando as vozes se acabam: 0 é o que ninguém dá por falta, 3 o que nunca pode faltar. Sem estar aqui, 1.
const RANK := {
	"passo": 0, "passo_madeira": 0, "servo": 0, "capsula": 0, "salto": 0, "folhas": 0, "range": 0, "gaivota": 0, "gira": 0, "lamina": 0, "sol_tique": 0, "laser_tique": 0,
	"soco": 2, "corta": 2, "talho": 2, "defende": 2, "aco": 2, "ferro": 2, "lua": 2, "madeira": 2, "folha": 2, "raiz": 2, "tronco": 2, "zas": 2, "kunai": 2, "explode": 2, "trovao": 2, "meteoro": 2, "abilidade": 2, "troca": 2, "suporte": 2, "barreira": 2, "agua_corte": 2, "agua_bate": 2, "jato": 2, "bolha": 2,
	"soco_forte": 3, "ferro_forte": 3, "lua_forte": 3, "corta_forte": 3, "talho_forte": 3, "zas_forte": 3, "madeira_forte": 3, "folha_forte": 3, "perfeita": 3, "quebra": 3, "embate": 3, "explode_grande": 3, "trovao_grande": 3, "feixe": 3, "colapso": 3, "aspira": 3, "abalo": 3,
	"bigorna": 3, "ancora": 3, "arvore": 3, "canhao": 3, "sol": 3, "chama": 3, "solta": 3, "carrega": 3, "desperta": 3, "cartao": 3, "vs": 3, "ko": 3, "estoira": 3, "inspira": 3, "lider": 3, "vitoria": 3, "derrota": 3, "salva_navio": 3, "onda_mar": 3, "baleia": 3, "sino_navio": 3, "mar_abre": 3, "bolha_abre": 3, "perna_pau": 3,
}
## Quantas vezes o mesmo som pode estar a tocar ao mesmo tempo (sem estar aqui, 4).
const MOST := {"passo": 3, "passo_madeira": 3, "servo": 2, "capsula": 3, "metralha": 3, "missil": 3, "explode": 3, "trovao": 3, "aclama": 1, "ohh": 1, "tripulacao": 2, "carrega": 2, "coracao": 1, "folhas": 2, "corrente": 2, "baleia": 2, "onda_mar": 3}
const FAR := 22                        # vozes no sítio onde as coisas acontecem
const NEAR := 9                        # vozes largas, de cinema
const TOP := "Luta"
const HITS := "LutaGolpes"
const AIR := "LutaAr"
const MUSIC := "LutaMusica"

static var _open := 0                  # quantas lutas usam os canais (ao mudar de cena podem ser duas um instante)

var game                               # fight_match.gd; sem ele toca-se tudo a direito
var volume := 1.0
var _music_db := 0.0
var _air_db := 0.0
var _place: Dictionary = PLACES.navio
var _list := {}                        # nome -> [caminhos]
var _broad := {}                       # os que enchem os dois lados
var _bag := {}                         # nome -> as versões que ainda faltam tocar
var _tapes := {}                       # caminho -> som
var _todo: Array = []                  # os que ainda não foram à memória
var _far: Array = []                   # {p, what, rank, born, pitch}
var _near: Array = []
var _last := {}
var _heat := 0.0
var _duck := 0.0                       # quantos dB a música e o ambiente estão em baixo
var _hush := 0.0                       # segundos de vazio antes do golpe final
var _low := 0.0                        # 0 som inteiro .. 1 câmara lenta
var _tunes: Array = []                 # as duas músicas que se trocam
var _tune := 0
var _open_air: AudioStreamPlayer
var _talk: AudioStreamPlayer           # o locutor
var _lines: Array = []                 # [segundos que faltam, frase]
var _said := {}
var _beat := 0.0                       # o coração
var _gulls := 6.0
var _creak := 3.0
var _cheer_t := 0.0
var _clock := 0.0

func _ready() -> void:
	name = "Som"
	var saved := ConfigFile.new()
	var music := 0.8
	var place := 0.5
	if saved.load("user://game_settings.cfg") == OK:
		volume = clampf(float(saved.get_value("game", "sfx_volume", 0.85)), 0.0, 1.0)
		place = clampf(float(saved.get_value("game", "place_volume", 0.5)), 0.0, 1.0)
	if saved.load("user://music.cfg") == OK or saved.has_section("music"):
		music = clampf(float(saved.get_value("music", "volume", 0.8)), 0.0, 1.0) if bool(saved.get_value("music", "enabled", true)) else 0.0
	_music_db = linear_to_db(maxf(music, 0.0001))
	_air_db = linear_to_db(maxf(place * 2.0, 0.0001))
	_read_list()
	_make_buses()
	for k in FAR:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 16.0
		p.max_distance = 140.0
		p.attenuation_filter_cutoff_hz = 20500.0
		p.bus = HITS
		add_child(p)
		_far.append({"p": p, "what": "", "rank": 0, "born": 0.0, "pitch": 1.0})
	for k in NEAR:
		_near.append({"p": _player(TOP), "what": "", "rank": 0, "born": 0.0, "pitch": 1.0})
	for k in 2:
		_tunes.append(_player(MUSIC))
		_tunes[k].volume_db = -80.0
	_open_air = _player(AIR)
	_talk = _player(TOP)

func _exit_tree() -> void:
	for v in _far + _near:
		v.p.stop()
		v.p.stream = null
	for p in _tunes + [_open_air, _talk]:
		p.stop()
		p.stream = null
	_tapes.clear()
	_open -= 1
	if _open <= 0:
		_open = 0
		for bus in [HITS, AIR, MUSIC, TOP]:
			var index := AudioServer.get_bus_index(bus)
			if index > 0:
				AudioServer.remove_bus(index)

func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p

## Os canais da luta: os golpes passam pela sala e pelo filtro da câmara lenta, a música e o ambiente têm o seu, e no fim um travão que
## não deixa nada estalar por mais coisas que rebentem ao mesmo tempo.
func _make_buses() -> void:
	_open += 1
	for bus in [TOP, HITS, AIR, MUSIC]:
		if AudioServer.get_bus_index(bus) >= 0:
			continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, "Master" if bus == TOP else TOP)
		if bus == TOP:
			var stop := AudioEffectHardLimiter.new()
			stop.ceiling_db = -0.6
			stop.release = 0.12
			AudioServer.add_bus_effect(index, stop)
			continue
		var cut := AudioEffectLowPassFilter.new()
		cut.cutoff_hz = 20500.0
		cut.resonance = 0.35
		AudioServer.add_bus_effect(index, cut)
		if bus == HITS:
			AudioServer.add_bus_effect(index, AudioEffectReverb.new())

func _read_list() -> void:
	var raw = JSON.parse_string(FileAccess.get_file_as_string(LIST)) if FileAccess.file_exists(LIST) else null
	if raw is Dictionary:
		for what in raw:
			var many := int(raw[what][0])
			var kinds: PackedStringArray = String(raw[what][1]).split(",")
			var paths: Array = []
			for k in many:
				paths.append(DIR % [what if many == 1 else "%s_%d" % [what, k], kinds[mini(k, kinds.size() - 1)]])
			_list[what] = paths
			_broad[what] = int(raw[what][2]) == 2
	for what in OLD:
		if not _list.has(what):
			_list[what] = [P % OLD[what]]
	for what in _list:
		if not String(what).begins_with("musica_"):
			_todo.append_array(_list[what])

func has(what: String) -> bool:
	return _list.has(what)

func names() -> Array:
	return _list.keys()

func paths_of(what: String) -> Array:
	return _list.get(what, [])

# ---- o campo

## O som de cada campo de batalha: a sala, o ambiente e a música.
func settle(place: String) -> void:
	_place = PLACES.get(place, PLACES.navio)
	var index := AudioServer.get_bus_index(HITS)
	if index >= 0:
		var room := AudioServer.get_bus_effect(index, 1) as AudioEffectReverb
		room.room_size = _place.room
		room.damping = _place.damp
		room.wet = _place.wet
		room.dry = 1.0
		room.hipass = 0.18
		room.spread = 1.0
		room.predelay_msec = _place.gap
		room.predelay_feedback = 0.0
	_loop(_open_air, _place.air)
	_gulls = randf_range(4.0, 9.0)
	_creak = randf_range(2.0, 5.0)
	tune(_place.music)

func _loop(p: AudioStreamPlayer, what: String) -> void:
	p.stop()
	var tape := _load(String(_list[what][0])) if _list.has(what) else null
	if tape is AudioStreamOggVorbis:
		tape = tape.duplicate()
		tape.loop = true
	p.stream = tape
	if tape != null:
		p.play()

## De volta à música deste campo.
func rest() -> void:
	tune(_place.music)

## Muda de música com uma passagem: a de antes desce enquanto a nova sobe. `now` corta de uma vez: a nova entra já no volume dela.
func tune(what: String, now := false) -> void:
	if String(_tunes[_tune].get_meta("what", "")) == what:
		return
	_tune = 1 - _tune
	_loop(_tunes[_tune], what)
	_tunes[_tune].set_meta("what", what)
	if now:
		_tunes[_tune].volume_db = 0.0
		_tunes[1 - _tune].volume_db = -14.0

# ---- tocar

func _load(path: String) -> AudioStream:
	if not _tapes.has(path):
		_tapes[path] = load(path) if ResourceLoader.exists(path) else null
	return _tapes[path]

## Uma das versões do som, sem repetir nenhuma antes de as outras tocarem e nunca a mesma duas vezes seguidas.
func _tape(what: String) -> AudioStream:
	if what.begins_with("res://"):
		return _load(what)
	if not _list.has(what):
		return _load(P % what)
	var all: Array = _list[what]
	if all.size() == 1:
		return _load(all[0])
	var bag: Array = _bag.get(what, [])
	if bag.is_empty():
		bag = all.duplicate()
		bag.shuffle()
		if bag[-1] == _last.get("tape_" + what, ""):
			bag.push_front(bag.pop_back())
	var path: String = bag.pop_back()
	_bag[what] = bag
	_last["tape_" + what] = path
	return _load(path)

## Uma voz para um som: uma livre; senão a que menos falta faz, se não valer mais do que este som.
func _voice(pool: Array, what: String, rank: int) -> Dictionary:
	var same := 0
	var oldest := {}
	var least := {}
	for v in pool:
		if not v.p.playing:
			v.what = ""
			v.rank = -1
			v.born = 0.0
		elif v.what == what:
			same += 1
			if oldest.is_empty() or v.born < oldest.born:
				oldest = v
		if least.is_empty() or v.rank < least.rank or (v.rank == least.rank and v.born < least.born):
			least = v
	if same >= int(MOST.get(what, 4)):
		return oldest
	return least if int(least.rank) <= rank else {}

func _start(pool: Array, what: String, tape: AudioStream, db: float, pitch: float, where := Vector3.INF) -> void:
	# O mesmo som duas vezes no mesmo instante só faz mais barulho.
	if _clock - float(_last.get(what, -1.0)) < 0.025:
		return
	_last[what] = _clock
	var rank := int(RANK.get(what, 1))
	var v := _voice(pool, what, rank)
	if v.is_empty():
		return
	v.what = what
	v.rank = rank
	v.born = _clock
	v.pitch = clampf(pitch * randf_range(0.97, 1.03), 0.3, 3.0)
	v.p.stream = tape
	v.p.volume_db = db + linear_to_db(maxf(volume, 0.0001))
	v.p.pitch_scale = v.pitch * (_slow_pitch() if where != Vector3.INF else 1.0)
	if where != Vector3.INF:
		v.p.global_position = where
	v.p.play()

## Um som no sítio onde a coisa acontece. Os de dois lados (os grandes) enchem o ecrã em vez de virem de um ponto.
func at(what: String, where: Vector3, loud := 1.0, pitch := 1.0) -> void:
	if what.ends_with("_forte") and not _list.has(what):      # sem versão forte, a de sempre mais grossa
		what = what.trim_suffix("_forte")
		pitch *= 0.85
	var tape := _tape(what)
	if tape == null or loud <= 0.002:
		return
	if _broad.get(what, false):
		_start(_near, what, tape, linear_to_db(loud), pitch)
	else:
		_start(_far, what, tape, linear_to_db(loud) - 3.0, pitch, where)

## Um som sem sítio: o do ecrã, o dos momentos grandes.
func here(what: String, loud := 1.0, pitch := 1.0) -> void:
	var tape := _tape(what)
	if tape != null and loud > 0.002:
		_start(_near, what, tape, linear_to_db(loud), pitch)

# ---- os lutadores

## Um passo no chão deste campo: os pesados pisam mais fundo. De vez em quando ouve-se um servo da perna.
func step(f) -> void:
	at(_place.step, f.position, 1.0, _tone(f))
	if randf() < 0.3:
		at("servo", f.position + Vector3(0, 0.5, 0), 0.6, 0.85 * _tone(f))

## A voz de um robô que leva: não se queixa sempre, e os grandes queixam-se mais grosso.
func moan(f, big: bool) -> void:
	if big or randf() < 0.28:
		at("queixa", f.chest(), 1.0 if big else 0.7, _tone(f) * randf_range(0.92, 1.08))

func _tone(f) -> float:
	return clampf(1.0 / maxf(f.big, 0.2), 0.72, 1.35)

# ---- a mistura

## Os golpes grandes abrem caminho: a música e o ambiente baixam tantos dB e voltam sozinhos.
func duck(db: float) -> void:
	_duck = maxf(_duck, db)

## O vazio antes do golpe final: cala-se tudo e o ar é sugado.
func hush(seconds: float) -> void:
	_hush = seconds
	here("inspira", 1.0, clampf(0.48 / maxf(seconds, 0.1), 0.8, 1.6))

func _slow_pitch() -> float:
	return lerpf(1.0, 0.62, _low)

## A bancada (ou a tripulação) aquece com os golpes grandes e acalma sozinha.
func heat(much: float) -> void:
	_heat = minf(_heat + much * 0.4, 1.0)
	var crowd: Array = _place.crowd
	if _cheer_t > 0.0 or much < 0.45 or crowd.is_empty():
		return
	if much > 0.8:
		_cheer_t = 2.6
		here(crowd[0], crowd[2])
	elif randf() < 0.3:
		_cheer_t = 3.2
		here(crowd[1], 0.8 * float(crowd[2]))

# ---- o locutor

## Uma frase do locutor daqui a `wait` segundos. Uma de cada vez; a que chega com pressa cala a de antes.
func say(line: String, wait := 0.0, rest := 0.0) -> void:
	if rest > 0.0 and _clock - float(_said.get(line, -100.0)) < rest:
		return
	_said[line] = _clock
	_lines.append([wait, line])

func quiet() -> void:
	_lines.clear()

func _speak(dt: float) -> void:
	for k in range(_lines.size() - 1, -1, -1):
		_lines[k][0] -= dt
		if _lines[k][0] <= 0.0:
			_talk.stream = _tape(_lines[k][1])
			_talk.volume_db = linear_to_db(maxf(volume, 0.0001)) + 1.0
			_lines.remove_at(k)
			if _talk.stream != null:
				_talk.play()
	if _talk.playing and _talk.get_playback_position() < 1.1:
		duck(6.0)

# ---- a cada imagem

func _process(dt: float) -> void:
	_clock += dt
	for k in mini(5, _todo.size()):              # os sons vão à memória aos poucos, no menu, e na luta já lá estão todos
		_load(_todo.pop_back())
	var phase: String = game.phase if game != null else "luta"
	var paused: bool = game != null and game.paused
	_heat = maxf(_heat - dt * 0.09, 0.0)
	_cheer_t = maxf(_cheer_t - dt, 0.0)
	_duck = move_toward(_duck, 0.0, dt * (26.0 if _duck > 3.0 else 12.0))
	_hush = maxf(_hush - dt, 0.0)
	var slow: float = clampf((1.0 - game._drag) * 1.3, 0.0, 1.0) if game != null and game._drag_left > 0.0 and not paused else 0.0
	_low = move_toward(_low, slow, dt * (14.0 if slow > _low else 3.2))
	_speak(dt)
	_heartbeat(dt, phase, paused)
	_scenery(dt, paused)
	for v in _far:
		if v.p.playing:
			v.p.pitch_scale = v.pitch * _slow_pitch()
	var quiet_db := 42.0 if _hush > 0.0 else 0.0
	_turn(HITS, -16.0 if _hush > 0.0 else -1.5, lerpf(20500.0, 2600.0, sqrt(_low)), dt)
	_turn(AIR, _air_db + float(_place.air_db) + 6.0 * _heat - _duck - quiet_db - (8.0 if phase == "menu" else 0.0), 900.0 if paused else lerpf(20500.0, 1500.0, _low), dt)
	# A música: no menu vem de longe; na luta abre-se com o calor dela; nas pausas fica do outro lado da parede.
	var level: float = {"menu": 0.12, "entra": 0.55, "luta": 0.62 + 0.38 * _heat, "cena": 1.0, "ko": 0.25, "ronda": 0.35, "fim": 0.2}.get(phase, 0.6)
	if paused:
		level = 0.05
	_turn(MUSIC, _music_db + MUSIC_DB + lerpf(-7.0, 1.5, level) - _duck - quiet_db, lerpf(700.0, 20500.0, level * level), dt)
	for k in 2:
		var on := k == _tune
		var p: AudioStreamPlayer = _tunes[k]
		p.volume_db = linear_to_db(maxf(move_toward(db_to_linear(p.volume_db), 1.0 if on else 0.0, dt * 1.6), 0.0001))
		if not on and p.playing and p.volume_db < -60.0:
			p.stop()
			p.stream = null
			p.set_meta("what", "")

## O volume e o filtro de um canal, sem saltos.
func _turn(bus: String, db: float, cut: float, dt: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	var is_db := AudioServer.get_bus_volume_db(index)
	AudioServer.set_bus_volume_db(index, lerpf(is_db, maxf(db, -80.0), 1.0 - exp(-dt * (34.0 if db < is_db else 7.0))))
	var filter := AudioServer.get_bus_effect(index, 0) as AudioEffectLowPassFilter
	var want := clampf(cut, 200.0, 20500.0)
	if absf(filter.cutoff_hz - want) > 5.0:
		filter.cutoff_hz = lerpf(filter.cutoff_hz, want, 1.0 - exp(-dt * 9.0))

## Com pouca vida ouve-se o coração do robô, cada vez mais depressa.
func _heartbeat(dt: float, phase: String, paused: bool) -> void:
	if phase != "luta" or paused or game == null or game.sides.is_empty():
		return
	var life: float = game.sides[game.my_team].life / game.Rules.LIFE
	if life > 0.26:
		_beat = 0.0
		return
	_beat -= dt
	if _beat <= 0.0:
		_beat = lerpf(0.52, 0.95, life / 0.26)
		here("coracao", lerpf(1.0, 0.5, life / 0.26))

## No navio, a madeira a ranger e as gaivotas; no estádio basta a bancada.
func _scenery(dt: float, paused: bool) -> void:
	if paused or _place.step != "passo_madeira":
		return
	var loud := db_to_linear(_air_db)
	_gulls -= dt
	_creak -= dt
	if _gulls <= 0.0:
		_gulls = randf_range(8.0, 19.0)
		var a := randf() * TAU
		at("gaivota", Vector3(sin(a) * 15.0, 8.0, cos(a) * 15.0), loud, randf_range(0.92, 1.1))
	if _creak <= 0.0:
		_creak = randf_range(4.0, 10.0)
		var b := randf() * TAU
		at("range", Vector3(sin(b) * 9.0, randf_range(0.0, 5.0), cos(b) * 9.0), loud, randf_range(0.8, 1.05))
