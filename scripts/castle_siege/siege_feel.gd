extends Node
## A sensação de levar e de ser destruído, à maneira dos shooters da Bungie: com pouca vida
## ouve-se o coração (mais depressa quanto menos vida) e o som do mundo fica abafado; ao ser
## destruído, o tempo abranda um instante, ouve-se o robô a apagar-se e um zumbido nos ouvidos,
## a cor foge do ecrã e a câmara vira-se para quem o destruiu (fps_player.gd), com
## "ELIMINADO POR …" (siege_controls.gd). Ao renascer, tudo volta ao normal.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")

const SLOW_SCALE := 0.35     # o tempo, no instante da destruição
const SLOW_TIME := 0.45      # quanto dura (em tempo real)
const DEAD_SATURATION := 0.25

var view
var env: Environment
var _beat := 0.0
var _was_alive := true
var _saturation := 1.0       # a cor normal do mapa (a da versão sombria, se for o caso)
var _ult_full := false

func setup(v, environment: Environment) -> void:
	view = v
	env = environment
	if env != null:
		if not env.adjustment_enabled:
			env.adjustment_enabled = true
			env.adjustment_saturation = 1.0
			env.adjustment_contrast = 1.0
			env.adjustment_brightness = 1.0
		_saturation = env.adjustment_saturation

func _process(dt: float) -> void:
	var p = view.get("player") if view != null else null
	if p == null or view.audio == null:
		return
	var alive: bool = bool(p.alive)
	var frac: float = clampf(float(p.health) / float(p.max_health()), 0.0, 1.0)
	var low: bool = alive and frac < Config.LOW_HEALTH
	# O som abafado: com pouca vida (mais, quanto menos) e de todo ao ser destruído.
	view.audio.muffle = 1.0 if not alive else ((0.25 + 0.5 * (1.0 - frac / Config.LOW_HEALTH)) if low else 0.0)
	# O coração.
	if low:
		_beat -= dt
		if _beat <= 0.0:
			view.audio.play("cs_heart", lerpf(-4.0, -12.0, frac / Config.LOW_HEALTH))
			_beat = lerpf(0.55, 0.95, frac / Config.LOW_HEALTH)
	else:
		_beat = 0.0
	# A ultimate fica pronta: um toque curto a subir (Music Jingles do Kenney, CC0).
	var full: bool = p.kit != null and float(p.kit.ult_charge) >= SiegePowers.ULTIMATE_FULL
	if full and not _ult_full:
		view.audio.play("k:jingles_HIT13", -8.0)
	_ult_full = full
	if _was_alive and not alive:
		_destroyed()
	_was_alive = alive
	# A cor foge enquanto destruído e volta ao renascer.
	if env != null:
		var want: float = _saturation if alive else DEAD_SATURATION
		env.adjustment_saturation = move_toward(env.adjustment_saturation, want, dt * (3.0 if alive else 1.6))

func _destroyed() -> void:
	view.audio.play("cs_down", -2.0)
	view.audio.play("cs_ring", -14.0)
	# O tempo abranda um instante (só com ecrã: os testes correm sem ele).
	# Na rede não: o anfitrião faz a partida dos dois (abrandava o tempo do outro também).
	var net = view.get("net")
	if DisplayServer.get_name() != "headless" and (net == null or not bool(net.in_match)):
		Engine.time_scale = SLOW_SCALE
		get_tree().create_timer(SLOW_TIME, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)

func _exit_tree() -> void:
	Engine.time_scale = 1.0
