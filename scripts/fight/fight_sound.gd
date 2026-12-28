extends Node
## O som da LUTA: os golpes feitos para ela (tools/compose_fight_sfx.py), as abilidades e as ultimates do jogo original, a bancada do
## estádio e a música da Taça. Respeita os volumes das Opções.

const F := "res://audio/sfx/fight/%s.wav"
const P := "res://audio/sfx/premium/%s.wav"
const KIT := {
	"soco": [F % "soco_%d", 3], "soco_forte": [F % "soco_forte_%d", 2], "corta": [F % "corta_%d", 3], "corta_forte": [F % "corta_forte_%d", 2], "gira": [F % "gira_%d", 3], "gira_forte": [F % "gira_forte_%d", 2], "lamina": [F % "lamina_%d", 3],
	"defende": [F % "defende", 1], "perfeita": [F % "perfeita", 1], "quebra": [F % "quebra", 1], "investida": [F % "investida", 1], "troca": [F % "troca", 1], "cai": [F % "cai", 1], "barreira": [F % "barreira", 1], "embate": [F % "embate", 1],
	# o ninja (FAÍSCA): cortes finos, kunais, o ar a fechar-se onde ele estava
	"talho": [F % "talho_%d", 3], "talho_forte": [F % "talho_forte_%d", 2], "kunai": [F % "kunai_%d", 2], "crava": [F % "crava_%d", 2], "crava_forte": [F % "crava_0", 1], "some": [F % "some_%d", 2],
	# o choque de uma lâmina e o rival que rebenta (fight_steel.gd)
	"zas": [F % "zas_%d", 3], "zas_forte": [F % "zas_forte_%d", 2], "estoira": [F % "estoira", 1],
	"fumo": [F % "fumo", 1], "aco": [F % "aco_%d", 2], "embainha": [F % "embainha", 1],
	# as plantas do BROTO
	"madeira": [F % "madeira_%d", 3], "madeira_forte": [F % "madeira_forte_%d", 2], "raiz": [F % "raiz_%d", 3], "tronco": [F % "tronco_%d", 2], "arvore": [F % "arvore", 1], "folha": [F % "folha_%d", 3], "folha_forte": [F % "folha_forte_%d", 2],
	"folhas": [F % "folhas_%d", 2], "chicote": [F % "chicote_%d", 2], "flor_abre": [F % "flor_abre", 1], "botao": [F % "botao", 1], "surfa": [F % "surfa", 1], "tora": [F % "tora", 1],
	"ko": [F % "ko", 1], "salva_navio": [F % "salva_navio", 1], "salto": [F % "salto", 1], "passo": [F % "passo", 1], "suporte": [F % "suporte", 1], "lider": [F % "lider", 1], "aclama": [F % "aclama", 1],
	"carrega": [P % "charging", 1], "abilidade": [P % "ready", 1], "disparo": [P % "shot_0_%d", 3], "solta": [P % "unleash", 1], "cartao": [P % "ult_card", 1], "vs": [P % "vs", 1], "vitoria": [P % "goal", 1], "derrota": [P % "beat_miss", 1],
	"desperta": [P % "surge", 1], "explode": [P % "blast", 1], "meteoro": [P % "meteor", 1], "meteoros": [P % "meteors", 1], "trovao": [P % "thunder", 1], "vortice": [P % "singularity", 1], "vortice_fim": [P % "void_burst", 1],
	"flor": [P % "bloom", 1], "salva": [P % "volley", 1], "sentinela": [P % "sentry", 1], "sentinelas": [P % "sentries", 1], "saque": [P % "plunder", 1], "sol": [P % "sun_ray", 1], "sol_tique": [P % "sun_tick", 1], "laser_tique": [P % "laser_tick", 1],
	"cristal": [P % "plating", 1], "forja": [P % "b_forge", 1], "onda": [P % "void_wave", 1], "poder": [P % "power", 1],
}
const TURNS := 20

var volume := 1.0
var _tapes := {}
var _far: Array = []
var _next := 0
var _crowd: AudioStreamPlayer
var _air: AudioStreamPlayer            # o que se ouve à volta do campo: no navio, o mar e a madeira
var _air_db := 0.0
var _gulls := 6.0
var _music: AudioStreamPlayer
var _heat := 0.0

func _ready() -> void:
	name = "Som"
	var saved := ConfigFile.new()
	var music := 0.8
	var place := 0.5
	if saved.load("user://game_settings.cfg") == OK:
		volume = clampf(float(saved.get_value("game", "sfx_volume", 0.85)), 0.0, 1.0)
		place = clampf(float(saved.get_value("game", "place_volume", 0.5)), 0.0, 1.0)
	if saved.load("user://music.cfg") == OK or saved.has_section("music"):
		music = float(saved.get_value("music", "volume", 0.8)) if bool(saved.get_value("music", "enabled", true)) else 0.0
	for k in TURNS:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 16.0
		p.max_distance = 120.0
		p.attenuation_filter_cutoff_hz = 20500.0
		add_child(p)
		_far.append(p)
	_air_db = linear_to_db(maxf(place * 2.0, 0.001))
	_crowd = _loop("res://audio/sfx/fight/bancada.wav", -30.0 + _air_db)
	_music = _loop("res://audio/music_cup.ogg", -15.0 + linear_to_db(maxf(music, 0.001)))

func _exit_tree() -> void:
	for p in _far + [_crowd, _music] + ([_air] if _air != null else []):
		p.stop()
		p.stream = null
	_tapes.clear()

func _loop(path: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var tape: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if tape is AudioStreamWAV:
		tape = tape.duplicate()
		tape.loop_mode = AudioStreamWAV.LOOP_FORWARD
		tape.loop_end = int(tape.get_length() * tape.mix_rate)
	elif tape is AudioStreamOggVorbis:
		tape = tape.duplicate()
		tape.loop = true
	p.stream = tape
	p.volume_db = db
	p.set_meta("db", db)
	add_child(p)
	if tape != null:
		p.play()
	return p

## O som de cada campo de batalha. No navio, o mar e a madeira a ranger; a tripulação é menos gente do que a bancada.
func settle(place: String) -> void:
	if _air != null:
		_air.stop()
		_air.queue_free()
		_air = null
	_crowd.set_meta("db", (-36.0 if place == "navio" else -30.0) + _air_db)
	if place == "navio":
		_air = _loop("res://audio/arenas/recife.ogg", -19.0 + _air_db)

## O nome de um som: um dos da lista, ou "ability_<ícone>" para as abilidades da loja.
func _tape(what: String) -> AudioStream:
	var path := what if what.begins_with("res://") else P % what
	if KIT.has(what):
		var e: Array = KIT[what]
		path = String(e[0]) % (randi() % int(e[1])) if int(e[1]) > 1 else String(e[0])
	if not _tapes.has(path):
		_tapes[path] = load(path) if ResourceLoader.exists(path) else null
	return _tapes[path]

func at(what: String, where: Vector3, loud := 1.0, pitch := 1.0) -> void:
	var tape := _tape(what)
	if tape == null:
		return
	var p: AudioStreamPlayer3D = _far[_next]
	_next = (_next + 1) % _far.size()
	p.stream = tape
	p.global_position = where
	p.volume_db = linear_to_db(maxf(loud * volume, 0.001)) - 3.0
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.play()

func here(what: String, loud := 1.0, pitch := 1.0) -> void:
	var cam := get_viewport().get_camera_3d()
	at(what, cam.global_position - cam.global_basis.z * 3.0 if cam != null else Vector3.ZERO, loud, pitch)

## A bancada aquece com os golpes grandes e acalma sozinha.
func heat(much: float) -> void:
	if much > 0.8 and _heat < 0.7:
		here("aclama", 0.55)
	_heat = minf(_heat + much * 0.4, 1.0)

func _process(dt: float) -> void:
	_heat = maxf(_heat - dt * 0.10, 0.0)
	if _crowd != null:
		_crowd.volume_db = float(_crowd.get_meta("db")) + 9.0 * _heat
	if _air != null:
		# De vez em quando, uma gaivota, o sino ou o cordame.
		_gulls -= dt
		if _gulls <= 0.0:
			_gulls = randf_range(9.0, 20.0)
			var a := randf() * TAU
			at("res://audio/arenas/recife_%d.ogg" % (randi() % 3), Vector3(sin(a) * 14.0, 7.0, cos(a) * 14.0), db_to_linear(_air_db - 13.0))
