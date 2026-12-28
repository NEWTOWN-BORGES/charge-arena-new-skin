extends Node
## O BRAÇO DE FERRO: os dois lançaram-se um ao outro ao mesmo tempo e ninguém recua. Ficam colados a empurrar, com as lâminas ou os
## punhos a deitar faíscas, e ganha quem carregar mais depressa no ATAQUE: o outro perde o pé e fica aberto a um combo.

const Rules = preload("res://scripts/fight/fight_rules.gd")
const LONG := 2.3                      # segundos, no máximo
const EACH := 0.13                     # quanto cada toque a mais empurra
const REST := 14.0                     # até poder haver outro
const RATES := [4.2, 5.6, 7.0]         # toques por segundo do computador, em cada nível

var game
var a = null                           # o da equipa 0 e o da equipa 1
var b = null
var t := 0.0
var lean := 0.0                        # de -1 (ganha a equipa 1) a 1 (ganha a 0)
var taps := [0, 0]
var _wait := 5.0
var _ai := [0.0, 0.0]
var _mid := Vector3.ZERO
var _way := Vector3.FORWARD
var _apart := 1.5
var _spark := 0.0

func _init(p_game) -> void:
	game = p_game
	name = "Forca"

func on() -> bool:
	return a != null

func clear() -> void:
	a = null
	b = null
	_wait = 5.0

## Encontraram-se: dá um braço de ferro? (Se não der, segue tudo como dantes.)
func meet(one, two) -> bool:
	if _wait > 0.0 or on() or game.phase != "luta" or one.skin == Rules.DUMMY or two.skin == Rules.DUMMY or absf(one.position.y - two.position.y) > 0.8:
		return false
	a = one if one.team == 0 else two
	b = two if one.team == 0 else one
	t = 0.0
	lean = 0.0
	taps = [0, 0]
	_ai = [0.25, 0.25]
	_spark = 0.0
	_apart = 0.70 * (a.big + b.big)
	_way = (b.position - a.position) * Vector3(1, 0, 1)
	_way = _way.normalized() if _way.length() > 0.05 else a.ahead()
	_mid = ((a.position + b.position) * 0.5 * Vector3(1, 0, 1)).limit_length(game.map.radius - 2.6)
	for f in [a, b]:
		f.forget()
		f.vel = Vector3.ZERO
		f.enter("ult")
		f.play("lock_lamina" if f.blade() else "lock_mao", 1.0, 0.06)
		game.mood(f, 2)
	_place()
	var at := _touch()
	game.impact(at, _way, Color("fff2b8"), 1.7, 0.16)
	game.look.mark(at * Vector3(1, 0, 1), 6.0, game.look.Light.Mark.SHOCK, Color("fff2b8"), 0.6)
	game.props.crack(at * Vector3(1, 0, 1), 1.5, LONG)
	game.sound.at("embate", at, 1.0)
	game.sound.duck(7.0)
	game.eye.film(a, b, "forca", LONG + 0.3)
	game.hud.lock_starts()
	return true

func tap(team: int) -> void:
	if on() and t > 0.12:
		taps[team] += 1
		_spark = 0.0

func _touch() -> Vector3:
	return (a.position + b.position) * 0.5 + Vector3(0, 1.12 * minf(a.big, b.big), 0)

func _place() -> void:
	var mid := _mid + _way * lean * 1.5
	a.position = mid - _way * _apart * 0.5
	b.position = mid + _way * _apart * 0.5
	a.face(b.position)
	b.face(a.position)

func tick(dt: float) -> void:
	_wait = maxf(_wait - dt, 0.0)
	if not on():
		return
	if game.phase != "luta" or a.state != "ult" or b.state != "ult":
		clear()
		return
	t += dt
	for team in 2:
		if game.brain_of(team) != null:
			_ai[team] -= dt
			if _ai[team] <= 0.0:
				tap(team)
				_ai[team] = game.dice.randf_range(0.65, 1.35) / float(RATES[clampi(game.level, 0, 2)])
	var want := clampf((taps[0] - taps[1]) * EACH, -1.0, 1.0)
	lean = lerpf(lean, want, 1.0 - exp(-dt * 8.0))
	_place()
	_spark -= dt
	if _spark <= 0.0:
		_spark = 0.09
		var at := _touch()
		var out: Vector3 = _way.cross(Vector3.UP)
		game.fx.sparks(at, Color("ffe9b0"), 7, 8.0, 0.06, 0.30, out * (1.0 if randf() < 0.5 else -1.0) + Vector3(0, 0.7, 0), 50.0, -10.0)
		game.fx.glow(at, Color("fff6dc"), 0.9 + 0.5 * randf(), 0.10)
		game.shake(0.10 + 0.12 * t)
		game.sound.at("aco" if a.blade() or b.blade() else "ferro", at, 0.55, randf_range(0.9, 1.25) + 0.12 * t)
		for f in [a, b]:
			game.fx.smoke(f.position - f.ahead() * 0.4 + Vector3(0, 0.12, 0), Color("e6dfd2"), 2, 0.6, 0.5, 1.6, 0.3)
	if t >= LONG or absf(want) >= 1.0 and t > 0.6:
		_end()

func _end() -> void:
	var one = a
	var two = b
	var gap: int = taps[0] - taps[1]
	clear()
	_wait = REST
	game.eye.film_ends(0.22)
	if gap == 0:
		one.loose()
		two.loose()
		game.clash(one, two)                  # ninguém cedeu: saltam os dois para trás
		return
	var win = one if gap > 0 else two
	var out = two if gap > 0 else one
	win.loose()
	out.loose()
	out.safe = 0.0
	out.guarding = false
	var way: Vector3 = (out.position - win.position).normalized()
	game.sides[win.team].energy = minf(game.sides[win.team].energy + 20.0, Rules.ENERGY)
	game.strike(win, out, {"dano": 34.0, "tipo": "medio", "forte": true, "para": 0.16, "atordoa": 1.75, "empurra": 1.1, "tom": win.shot})
	game.look.shock(out.position * Vector3(1, 0, 1), 3.0, win.shot)
	game.look.ring(out.chest(), 0.3, 2.6, 0.16, win.shot, 0.35)
	game.sound.at("embate", out.chest(), 1.0, 1.15)
	game.slow_motion(0.35, 0.30)
	game.eye.slam(0.5)
	game.hud.flash_word(win.team, tr("GANHOU O EMBATE!"))
	win.vel = way * 1.5
