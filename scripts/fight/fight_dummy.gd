extends RefCounted
## O boneco de testes da sala de treino. Está na marca, a meio do ringue, e não se queixa: PARADO deixa-se bater, DEFENDE anda de
## guarda posta e volta a pô-la, ATACA vem ter contigo com golpes curtos e fracos para treinares a defesa, a troca e os contra-ataques.
## Quando ninguém lhe bate volta para a marca; a um combo comprido bate palmas. Visto de fora é um fight_brain.gd como os outros.

const Rules = preload("res://scripts/fight/fight_rules.gd")
const HABITS := ["PARADO", "DEFENDE", "ATACA"]
const CALM := 1.4                      # segundos sem levar até ir para o sítio
const ENCORE := 12                     # com tantos golpes seguidos, merece palmas
const PAUSE := 1.5                     # entre dois ataques dele

var game
var team := 1
var level := 0
var _rest := 1.2
var _more := 0                         # os golpes que ainda faltam deste ataque
var _blow := -1
var _run := 0                          # o maior combo que está a levar

func setup(p_game, p_team: int, _p_level: int) -> void:
	game = p_game
	team = p_team

func think(dt: float) -> void:
	var f = game.leader(team)
	var his: Dictionary = game.sides[1 - team]
	f.go = Vector3.ZERO
	f.lean = Vector2.ZERO
	f.charging = false
	f.guarding = false
	f.kit.escola = "punhos" if game.habit == 2 else "boneco"
	_run = maxi(_run, his.combo)
	if f.state == "vence":
		if f.t > 1.5:
			f.loose()
		return
	if f.state == "ataque":
		_go_on(f)
		return
	if f.busy():
		return
	if _run > 0 and his.combo_t <= 0.0 and f.grounded():
		var much := _run
		_run = 0
		if much >= ENCORE and game.habit != 2:
			f.enter("vence")
			f.play("festejar", 1.0, 0.15)
			game.mood(f, 1)
			return
	var home := (game.map.near(Vector3.ZERO) - f.position) as Vector3
	home.y = 0.0
	match game.habit:
		0:
			_walk_home(f, home)
		1:
			# De guarda sempre que tens como lhe chegar; só passeia até à marca quando te afastas.
			if home.length() > 0.5 and f.hurt_age > CALM and f.far() > 5.0:
				_walk_home(f, home)
			else:
				f.guarding = true
		2:
			_attack(f, dt)

func _walk_home(f, home: Vector3) -> void:
	if home.length() > 0.35 and f.hurt_age > CALM:
		f.go = home.normalized() * clampf(home.length() * 0.9, 0.35, 0.8)

func _attack(f, dt: float) -> void:
	_rest -= dt
	var to: Vector3 = f.foe().position - f.position
	to.y = 0.0
	if to.length() > f.reach() * 0.86:
		f.go = to.normalized() * 0.78
	elif _rest <= 0.0:
		_rest = PAUSE
		_more = 1 + randi() % 2
		_blow = -1
		f.press("ataque")

## A meio de um ataque: mais um ou dois, e chega.
func _go_on(f) -> void:
	if _more > 0 and f.blows != _blow and f.clip_t > f.hit_at() + 0.02:
		_blow = f.blows
		_more -= 1
		f.press("ataque")
