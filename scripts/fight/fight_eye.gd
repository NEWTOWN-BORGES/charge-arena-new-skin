extends RefCounted
## O olho da LUTA. Por baixo, o enquadramento: atrás do teu ao longe, de lado ao perto, e cada vez mais perto, mais baixo e a rodar à
## medida que um combo cresce. Dança ao ritmo da luta: cada golpe é um passo, ora para um lado ora para o outro, ora mais baixo ora
## mais alto, e vai deslizando de um para o seguinte sem nunca parar. Por cima, o que cada golpe lhe faz: um zoom que dá e volta, um
## empurrão para onde a pancada vai, o ecrã a inclinar-se e a tremer. As cenas das ultimates têm a sua câmara (fight_cinema.gd), mas
## dançam e tremem da mesma maneira.

const FACE := 0.42                     # segundos do grande plano
const SPIN := 4.0                      # o mais depressa que anda à volta deles (radianos por segundo)
const TURN := 6.6                      # o mais depressa que vira a cara

var game
var axis := 0.0                        # a direção de onde se vê, a perseguir a linha entre os dois
var spot := Vector3(0, 3, 12)
var aim := Vector3(0, 1, 0)
var fov := 56.0

var _clock := 0.0
var _shake := 0.0                      # 0 quieto, 1 a sério
var _jolt := 0.0                       # o pontapé de um golpe final
var _jolt_t := 9.0
var _zoom := 0.0                       # graus a mais ou a menos; negativo = mais perto
var _zoom_v := 0.0
var _lean := 0.0                       # a inclinação do ecrã
var _lean_v := 0.0
var _push := Vector3.ZERO              # para onde a última pancada empurrou a câmara
var _push_v := Vector3.ZERO
var _heat := 0.0                       # 0 sem combo, 1 com um combo dos grandes
# A dança: o passo que está a dar (para onde vai) e onde já vai.
var _foot := 1.0                       # o lado do próximo passo
var _beat_t := 9.0                     # há quanto tempo foi o último
var _tempo := 0.0                      # golpes por segundo, alisado
var _want_turn := 0.0
var _want_bob := 0.0
var _turn := 0.0                       # radianos à volta deles
var _turn_v := 0.0
var _bob := 0.0                        # metros, para cima e para baixo
var _bob_v := 0.0
var _near := 0.0                       # a parte da distância que se chegou
var _near_v := 0.0
var _bank := 0.0                       # inclina-se para onde vai, como uma mota
var _tip := 0.0
var _orbit := 0.0
var _way := 1.0                        # para que lado roda durante este combo
var _last := ""
var _ko_t := 0.0
var _face_t := 0.0                     # quanto falta do grande plano de quem lança a ultimate
# Anda à volta de um ponto, a uma distância e a uma altura: assim nunca passa pelo meio dos dois quando trocam de lado.
var _held := false
var _shoulder := 0.0                   # lado escolhido para o enquadramento, independente dos passos do combo
var _yaw := INF                        # para onde está virada; INF = continua de onde a outra câmara a deixou
var _root := Vector3.ZERO
var _reach := 5.0
var _rise := 1.8
var _fresh := 0.0                      # acabou de vir de outra câmara: chega ao sítio mais depressa
# As velocidades com que anda: arranca devagar e chega devagar, como uma câmara em cima de um carro.
var _root_v := Vector3.ZERO
var _aim_v := Vector3.ZERO
var _reach_v := 0.0
var _rise_v := 0.0
var _fov_v := 0.0
var front := Vector3.ZERO              # para onde é a frente do ecrã, para a alavanca: um plano de cinema não a muda
var _film := {}                        # o plano que está a correr

# ---- os planos: a pancada que fecha uma sequência vê-se como no cinema

## `kind`: longe (por trás de quem bate, a ver o outro ir), lanca (do chão, a olhar para cima), cai (do alto), perfil (de lado, rente).
func film(att, vic, kind: String, seconds: float) -> void:
	if game.phase != "luta":
		return
	var way: Vector3 = (vic.position - att.position) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.1 else att.ahead()
	var side := way.cross(Vector3.UP)
	if side.dot(spot - att.position) < 0.0:
		side = -side                                 # do lado em que a câmara já está: ninguém troca de sítio no ecrã
	_film = {"t": 0.0, "long": seconds, "end": seconds, "kind": kind, "att": att, "vic": vic, "way": way, "side": side}
	game.hud.film(seconds)

## Acaba mais cedo, sem saltos.
func film_ends(seconds: float) -> void:
	if not _film.is_empty():
		# Encurta a saída, sem fazer avançar o movimento para o último fotograma.
		_film.end = minf(_film.end, _film.t + seconds)

func filming() -> bool:
	return not _film.is_empty()

func _shoot(cam: Camera3D, real: float) -> void:
	if _film.is_empty():
		return
	_film.t += real
	if _film.t >= _film.end or game.phase != "luta":
		_film = {}
		return
	var k: float = _film.t / _film.long
	var w: float = smoothstep(0.0, 0.20, _film.t) * (1.0 - smoothstep(_film.end - 0.22, _film.end, _film.t))
	var way: Vector3 = _film.way
	var side: Vector3 = _film.side
	var a: Vector3 = _film.att.position
	var b: Vector3 = _film.vic.position
	var mid := a.lerp(b, 0.5)
	var tall: bool = game.hud.tall()
	var more := 1.0 if not tall else 1.35
	var at: Vector3
	var to: Vector3
	var wide := 40.0
	var roll := 0.05
	match _film.kind:
		"sinal":
			# À frente de quem virou as costas, com o rival e as marcas dele lá atrás.
			var high: float = _film.att.big * (1.34 if int(_film.att.base) in [5, 10, 11] else 1.0) * float(_film.get("wide", 1.0))
			at = a - way * lerpf(2.15, 1.85, k) * more * high + side * lerpf(1.75, 1.95, k) * more * high + Vector3(0, lerpf(0.62, 0.85, k), 0)
			to = a.lerp(b, 0.36) + Vector3(0, 0.98 * lerpf(1.0, high, 0.8), 0)
			wide = 50.0
			roll = lerpf(0.06, 0.02, k)
		"forca":
			# Colados a empurrar: de lado, baixo, cada vez mais perto e a baloiçar com eles.
			at = mid + side * lerpf(2.9, 1.9, k) * more + way * 0.55 * sin(_film.t * 1.3) + Vector3(0, lerpf(0.55, 0.85, k), 0)
			to = mid + Vector3(0, 1.02, 0)
			wide = lerpf(54.0, 44.0, k)
			roll = 0.07 * sin(_film.t * 2.6)
		"longe":
			at = a - way * lerpf(2.0, 1.45, k) * more + side * lerpf(1.05, 1.35, k) * more + Vector3(0, lerpf(1.05, 0.70, k), 0)
			to = a.lerp(b, 0.6) + Vector3(0, 1.0, 0)
			wide = 52.0
			roll = 0.09
		"lanca":
			at = b * Vector3(1, 0, 1) + side * lerpf(2.9, 2.5, k) * more - way * 0.6 + Vector3(0, 0.32, 0)
			to = mid + Vector3(0, 0.95, 0)
			wide = 58.0
		"cai":
			at = b * Vector3(1, 0, 1) + side * 2.1 * more - way * 1.7 * more + Vector3(0, lerpf(3.6, 2.6, k), 0)
			to = b + Vector3(0, 0.55, 0)
			wide = 50.0
			roll = -0.07
		_:
			at = mid + side * lerpf(3.2, 2.75, k) * more + way * lerpf(-0.6, 0.35, k) + Vector3(0, 0.72, 0)
			to = mid + Vector3(0, 1.02, 0)
	var inside: Vector2 = game.map.eye_room(Vector2(at.x, at.z))
	at = Vector3(inside.x, maxf(at.y, 0.28), inside.y)
	if at.distance_to(to) < 0.6:
		return
	cam.transform = cam.transform.interpolate_with(Transform3D(Basis.IDENTITY, at).looking_at(to, Vector3.UP), w)
	# O sentido da inclinação não muda a meio do plano quando a câmara passa de perfil.
	cam.rotate_object_local(Vector3.FORWARD, roll * w * (0.55 if side.dot(way.cross(Vector3.UP)) >= 0.0 else -0.55))
	cam.fov = lerpf(cam.fov, wide + (10.0 if tall else 0.0), w)

## Alguém desapareceu e apareceu noutro sítio: a câmara dá uma chicotada para esse lado.
func whip(way: Vector3) -> void:
	_push_v += way.limit_length(1.0) * 3.5
	_turn_v += 0.85 * _foot

## Vai ter com `to` sem solavancos. Devolve onde fica e a que velocidade vai.
static func _glide(now, speed, to, quick: float, dt: float) -> Array:
	var fall := exp(-quick * dt)
	var gap = now - to
	var carry = (speed + gap * quick) * dt
	return [to + (gap + carry) * fall, (speed - carry * quick) * fall]

## A mesma resposta por segundo a 30, 60 ou 120 imagens, mesmo quando o intervalo entre elas varia.
static func _ease(rate: float, dt: float) -> float:
	return 1.0 - exp(-rate * dt)

# ---- o que o combate lhe faz

## Uma pancada: `way` = para onde vai, `much` = quanto pesa (1 = um golpe normal), `big` = das que fecham uma sequência.
func blow(way: Vector3, much: float, big := false) -> void:
	much = minf(much, 1.7)
	var cam: Camera3D = game.camera
	var side := cam.global_basis.x.dot(way)
	shake((0.30 if big else 0.13) * much)
	pop(-(6.4 if big else 2.3) * much)
	_lean_v += clampf(side * 2.0, -1.0, 1.0) * deg_to_rad(52.0 if big else 18.0) * much
	_push_v += way * (4.0 if big else 1.5) * much
	if much > 0.55 and _beat_t > 0.07:
		_step(way, much, big)

## Um passo de dança: troca de lado e de altura, tanto mais largo quanto mais quente vai o combo. O golpe grande é o passo comprido.
func _step(way: Vector3, much: float, big: bool) -> void:
	_tempo = lerpf(_tempo, clampf(1.0 / maxf(_beat_t, 0.12), 0.0, 6.0), 0.45)
	_beat_t = 0.0
	_foot = -_foot
	_want_turn = _foot * (0.13 + 0.06 * _heat) * minf(much, 1.2)
	_want_bob = (0.10 if _foot > 0.0 else -0.15) * (0.7 + 0.5 * _heat)
	_near_v += 0.5 * much
	if big:
		_want_turn = _foot * 0.28
		_want_bob = -0.24 if way.y < 0.3 else 0.18
		_near_v += 0.65

## O zoom dá um salto de `degrees` (negativo = para perto) e volta sozinho.
func pop(degrees: float) -> void:
	_zoom_v += degrees * 18.0

func tilt(degrees: float) -> void:
	_lean_v += deg_to_rad(degrees) * 16.0

func shake(much: float) -> void:
	_shake = minf(_shake + much, 0.85)

## A pancada de um golpe final: empurra a mola sem mudar a lente num só fotograma.
func slam(much: float) -> void:
	pop(-3.0 * much)
	_jolt = 0.032 * minf(much, 1.25)
	_jolt_t = 0.0

## Uma coisa grande caiu no chão em `at`: treme mais quanto mais perto.
func quake(at: Vector3, force: float) -> void:
	shake(force * 0.55 * clampf(1.4 - at.distance_to(aim) / 18.0, 0.2, 1.0))

## Quem vai lançar a ultimate: a câmara salta-lhe à cara e volta.
func portrait(f) -> void:
	if f.team == game.my_team:
		_face_t = FACE
	else:
		pop(-7.0)
		tilt(4.0)

## O relógio dela, que nunca pára.
func clock() -> float:
	return _clock

func reset() -> void:
	axis = 0.0
	_shoulder = 0.0
	_yaw = INF
	front = Vector3.ZERO
	_shake = 0.0
	_jolt = 0.0
	_tip = 0.0
	_zoom = 0.0
	_zoom_v = 0.0
	_lean = 0.0
	_lean_v = 0.0
	_push = Vector3.ZERO
	_push_v = Vector3.ZERO
	_heat = 0.0
	_orbit = 0.0
	_want_turn = 0.0
	_want_bob = 0.0
	_turn = 0.0
	_turn_v = 0.0
	_bob = 0.0
	_bob_v = 0.0
	_near = 0.0
	_near_v = 0.0
	_bank = 0.0
	_tempo = 0.0
	_beat_t = 9.0
	_face_t = 0.0
	_ko_t = 0.0
	_held = false
	_film = {}

# ---- em cada imagem

func tick(real: float) -> void:
	_clock += real
	var cam: Camera3D = game.camera
	cam.h_offset = 0.0
	_springs(real)
	if game.phase != _last:
		_last = game.phase
		# Uma cena ou um K.O. pode interromper um remate. Não retomar o plano antigo depois.
		if game.phase != "luta":
			_film = {}
			_face_t = 0.0
		_ko_t = 0.0
		_held = false
		if game.phase != "ko":
			_yaw = INF
	if game.phase == "menu" or game.pilots.is_empty():
		_menu(cam, real)
		return
	if game.phase == "cena" and game.cinema.films():
		if not game.cinema.camera(cam):
			return
		_dance(cam, game.cinema.focus())
		spot = cam.position
		# O seguimento continua da lente e do plano de foco da cena que acaba de passar.
		aim = spot - cam.basis.z * spot.distance_to(game.cinema.focus())
		fov = cam.fov
		_held = false
		_yaw = INF
		_layers(cam, 1.0)
		return
	match game.phase:
		"entra":
			_entrance(cam)
		"fim", "ronda":
			_winner(cam, real)
		"ko":
			_ko_t += real
			_knocked(cam, real)
			_layers(cam, 1.0)
		_:
			_follow(cam, real)
			# Mesmo no grande plano de frente a alavanca continua a seguir a luta por trás.
			front = (-cam.global_basis.z * Vector3(1, 0, 1)).normalized()
			if _face_t > 0.0:
				_face_t = maxf(_face_t - real, 0.0)
				_face(cam, game.leader(game.my_team), game.hud.tall())
			_shoot(cam, real)
			_layers(cam, 1.0)

## As molas: o que uma pancada desloca volta ao sítio, com um bocadinho de embalo.
func _springs(real: float) -> void:
	var left := real
	while left > 0.0:
		var dt := minf(left, 0.012)
		left -= dt
		_zoom_v += (-190.0 * _zoom - 17.0 * _zoom_v) * dt
		_zoom += _zoom_v * dt
		_lean_v += (-170.0 * _lean - 16.0 * _lean_v) * dt
		_lean += _lean_v * dt
		_push_v += (-210.0 * _push - 19.0 * _push_v) * dt
		_push += _push_v * dt
		# A dança anda a uma mola mais mole: chega ao passo quando vem o golpe seguinte.
		_turn_v += (72.0 * (_want_turn - _turn) - 14.5 * _turn_v) * dt
		_turn += _turn_v * dt
		_bob_v += (84.0 * (_want_bob - _bob) - 15.0 * _bob_v) * dt
		_bob += _bob_v * dt
		_near_v += (-60.0 * _near - 13.5 * _near_v) * dt
		_near += _near_v * dt
	_beat_t += real
	_tempo = maxf(_tempo - real * 1.2, 0.0)
	# Sem golpes, os passos morrem num embalo lento.
	var rest := _ease(5.0 * smoothstep(0.35, 1.1, _beat_t), real)
	_want_turn = lerpf(_want_turn, 0.05 * sin(_clock * 0.9), rest)
	_want_bob = lerpf(_want_bob, 0.05 * sin(_clock * 1.35), rest)
	_near = clampf(_near, -0.06, 0.11)
	_bank = lerpf(_bank, clampf(-_turn_v * 0.026, -0.045, 0.045), _ease(12.0, real))
	_zoom = clampf(_zoom, -8.0, 8.0)
	_lean = clampf(_lean, -0.085, 0.085)
	_push = _push.limit_length(0.32)
	_shake = maxf(_shake - real * 2.3, 0.0)
	_jolt_t += real
	if _jolt_t > 0.5:
		_jolt = 0.0

## O que se soma à câmara, seja qual for: o empurrão, o tremer (ondas, não saltos ao acaso), a inclinação e o zoom.
func _layers(cam: Camera3D, much: float) -> void:
	var t := _clock
	var k := _shake * _shake * much
	# Abaixo dos 15 Hz para o tremor se ler também a 30 imagens por segundo.
	var x := sin(t * 69.0) * 0.6 + sin(t * 43.0 + 1.7) * 0.4
	var y := sin(t * 59.0 + 0.6) * 0.6 + sin(t * 81.0) * 0.4
	var b := cam.basis
	cam.position += _push + b.x * (x * k * 0.17 + sin(t * 1.3) * 0.012) + b.y * (y * k * 0.15 + sin(t * 1.7 + 0.9) * 0.010)
	if _jolt > 0.001:
		var tall := 2.0 * tan(deg_to_rad(cam.fov) * 0.5) * clampf(cam.position.distance_to(aim), 1.0, 5.0)
		cam.position += b.y * _jolt * tall * exp(-_jolt_t / 0.085) * sin(_jolt_t * TAU * 7.0)
	cam.position.y = maxf(cam.position.y, 0.22)
	cam.rotate_object_local(Vector3.FORWARD, _lean + (x * 0.6 + y * 0.4) * k * 0.030)
	cam.rotate_object_local(Vector3.RIGHT, y * k * 0.010)
	cam.fov = clampf(cam.fov + _zoom, 24.0, 92.0)

## A dança por cima da câmara de uma cena: roda, sobe e chega-se à volta do que ela está a ver.
func _dance(cam: Camera3D, focus: Vector3) -> void:
	var spin := Basis(Vector3.UP, _turn * 0.60)
	var out := (spin * (cam.position - focus)) * (1.0 - _near * 0.7)
	cam.transform = Transform3D(spin * cam.basis, focus + out + Vector3(0, _bob * 0.45, 0))
	cam.rotate_object_local(Vector3.FORWARD, _bank)

## Olha para `aim`, sem nunca dar uma volta de repente.
func _look(cam: Camera3D, real: float) -> void:
	var to := aim - spot
	var out := Vector2(to.x, to.z).length()
	var now := -cam.global_basis.z if _yaw == INF else Vector3(-sin(_yaw), 0, -cos(_yaw))
	_yaw = atan2(-now.x, -now.z)
	if out > 0.05:
		_yaw += clampf(angle_difference(_yaw, atan2(-to.x, -to.z)), -TURN * real, TURN * real)
	cam.look_at_from_position(spot, spot + Vector3(-sin(_yaw), 0, -cos(_yaw)) * maxf(out, 0.6) + Vector3(0, to.y, 0), Vector3.UP)

func _menu(cam: Camera3D, real: float) -> void:
	axis += real * 0.35
	var tall: bool = game.hud.tall()
	var at := Vector3(0.35 * sin(axis), (1.35 if not tall else 2.5) + 0.08 * sin(axis * 0.7), 7.4 if not tall else 9.2)
	# Nos ecrãs verticais mais curtos, abrir o plano antes de o título tapar os pés.
	var compact := 1.0 - smoothstep(1.76, 2.10, game.hud.size.y / maxf(game.hud.size.x, 1.0)) if tall else 0.0
	at.z += compact * 1.2
	cam.fov = 40.0 if not tall else 46.0
	# A equipa fica do lado que o menu deixa livre: à direita, ou em cima.
	cam.look_at_from_position(at, Vector3(0, 1.12 if not tall else -1.05 - compact * 0.95, 0), Vector3.UP)
	cam.h_offset = -1.75 if not tall else 0.0
	for k in game.models.size():
		game.models[k].position.x = move_toward(game.models[k].position.x, [0.0, -1.0, 1.0][k] * (1.45 if not tall else 1.15), real * 3.0)

## A entrada: a câmara passa por uma equipa, pela outra, e assenta atrás da tua.
func _entrance(cam: Camera3D) -> void:
	var k := clampf((game._phase_t + 2.6 - game.entry()) / 2.6, 0.0, 1.0)
	var mine := k > 0.42
	var side := 1.0 if mine else -1.0
	var x := (k - 0.42) / 0.58 if mine else k / 0.42
	var from := Vector3(lerpf(-3.4, 3.0, x), lerpf(0.9, 1.7, x), side * 0.6)
	if mine:
		from = Vector3(lerpf(-3.0, 0.0, minf(x * 2.0, 1.0)), lerpf(0.9, 1.3, x), 0.6)
	if mine and x > 0.5:
		var y := smoothstep(0.5, 1.0, x)
		var turn := lerpf(PI, TAU - 0.26, y)
		var reach := lerpf(4.6, 5.4, y)
		var stand: float = game.apart()
		from = Vector3(-sin(turn) * reach, lerpf(1.3, 2.6, y), stand + cos(turn) * reach)
		cam.look_at_from_position(from, Vector3(0, 1.2, stand).lerp(Vector3(0, 1.1, 0), y * y), Vector3.UP)
	else:
		cam.look_at_from_position(from, Vector3(0, 1.15, side * 6.0), Vector3.UP)
	fov = 52.0
	cam.fov = fov
	spot = cam.position
	aim = Vector3(0, 1.1, 0)
	_yaw = INF

## Quem ganhou, em volta dele.
func _winner(cam: Camera3D, real: float) -> void:
	var w = game.leader(game._winner)
	axis += real * 0.35
	var to: Vector3 = w.position + Vector3(sin(axis) * 4.6, 1.5, cos(axis) * 4.6)
	if game.phase == "fim":
		to = w.position + w.ahead().rotated(Vector3.UP, 0.45 * sin(game._phase_t * 0.35)) * 5.6 + Vector3(0, 1.2, 0)
	spot = spot.lerp(to, _ease(3.0, real))
	aim = aim.lerp(w.position + Vector3(0, 1.15, 0), _ease(5.0, real))
	_look(cam, real)
	cam.fov = lerpf(cam.fov, 50.0, _ease(3.0, real))

## O K.O.: tudo devagar, a câmara desce para junto de quem cai e anda à volta dele.
func _knocked(cam: Camera3D, real: float) -> void:
	var w = game.leader(game._winner)
	var v = game.leader(1 - game._winner)
	var line: Vector3 = (v.position - w.position) * Vector3(1, 0, 1)
	line = line.normalized() if line.length() > 0.1 else w.ahead()
	var mid: Vector3 = w.position.lerp(v.position, 0.62)
	var flat := mid * Vector3(1, 0, 1)
	var back := atan2(-line.x, -line.z)                # das costas de quem ganhou
	if _ko_t <= real:
		axis = atan2(spot.x - flat.x, spot.z - flat.z)
		_reach = clampf(Vector2(spot.x - flat.x, spot.z - flat.z).length(), 3.4, 9.0)
		_rise = spot.y
		_root = flat
		_way = 1.0 if angle_difference(back, axis) >= 0.0 else -1.0
	# Vai à roda deles, e não a direito, para nunca passar pelas costas de um: primeiro de perfil, depois para a frente de quem ganhou.
	_root = _root.lerp(flat, _ease(9.0, real))
	var orbit_to := back + _way * lerpf(1.40, 2.10, smoothstep(0.35, 2.3, _ko_t))
	axis += clampf(angle_difference(axis, orbit_to) * _ease(6.0, real), -SPIN * real, SPIN * real)
	_reach = lerpf(_reach, lerpf(4.7, 4.1, smoothstep(0.4, 1.8, _ko_t)) * (1.0 if not game.hud.tall() else 1.25), _ease(6.0, real))
	_rise = lerpf(_rise, 0.72 + v.position.y * 0.25, _ease(6.0, real))
	spot = Vector3(_root.x + sin(axis) * _reach, _rise, _root.z + cos(axis) * _reach)
	aim = aim.lerp(mid + Vector3(0, 1.0 + v.position.y * 0.5, 0), _ease(9.0, real))
	_look(cam, real)
	fov = lerpf(fov, 44.0 if not game.hud.tall() else 56.0, _ease(3.5, real))
	cam.fov = fov
	cam.rotate_object_local(Vector3.FORWARD, _way * 0.075 * smoothstep(0.0, 0.25, _ko_t))

func _follow(cam: Camera3D, real: float) -> void:
	var a = game.leader(game.my_team)
	var b = game.leader(1 - game.my_team)
	var tall: bool = game.hud.tall()
	var d: Vector3 = b.position - a.position
	var gap := Vector2(d.x, d.z).length()
	var high := maxf(a.position.y, b.position.y)
	# O combo que está a correr, de quem quer que seja.
	var combo := 0
	for side in game.sides:
		if side.combo_t > 0.0:
			combo = maxi(combo, side.combo)
	var hot := smoothstep(2.0, 13.0, float(combo))
	if _heat < 0.02 and hot > 0.0:
		var line_ := atan2(-d.x, -d.z)
		_way = 1.0 if angle_difference(line_, axis) >= 0.0 else -1.0
	_heat = move_toward(_heat, hot, real * (1.9 if hot > _heat else 0.9))
	_orbit = move_toward(_orbit, (0.40 if not tall else 0.16) * _heat * _way, real * (0.45 if hot > 0.0 else 0.6))
	# Ao longe vê-se por trás do teu; ao perto a câmara abre para o lado, para se verem os dois, e fica do lado em que já estava.
	var close := 1.0 - smoothstep(2.4, 9.0, gap)
	var root: Vector3 = a.position.lerp(b.position, 0.5 * close)
	if not _held:
		_held = true
		_shoulder = 0.0
		_fresh = 0.6
		_root_v = Vector3.ZERO
		_aim_v = Vector3.ZERO
		_reach_v = 0.0
		_rise_v = 0.0
		_fov_v = 0.0
		_root = root
		axis = atan2(spot.x - root.x, spot.z - root.z)
		_reach = clampf(Vector2(spot.x - root.x, spot.z - root.z).length(), 2.4, 12.0)
		_rise = spot.y - root.y * 0.40
	_fresh = maxf(_fresh - real, 0.0)
	if gap > 0.6:
		var line := atan2(-d.x, -d.z)
		var swing := lerpf(0.20, 1.02 if not tall else 0.60, close)
		# Quase de frente, pequenos desvios não devem trocar a câmara de ombro a cada imagem.
		var left := absf(angle_difference(axis - _orbit, line + swing))
		var right := absf(angle_difference(axis - _orbit, line - swing))
		if _shoulder == 0.0 or absf(left - right) > 0.14:
			_shoulder = 1.0 if left <= right else -1.0
		var pick := line + swing * _shoulder
		# Quando o FAÍSCA salta de um lado para o outro do rival, a câmara não anda à roda atrás dele: espera que ele pare.
		var calm := 1.0
		for f in [a, b]:
			if f.ninja() and (f.state in ["ataque", "abilidade"] or f._side != 0.0 and f.state == "investida"):
				calm = 0.3
		var rate := lerpf(4.6, 2.0, close) * calm * (1.0 + 1.6 * minf(_fresh * 2.0, 1.0))
		axis += clampf(angle_difference(axis, pick + _orbit) * _ease(rate, real), -SPIN * real, SPIN * real)
	var apart := absf(a.position.y - b.position.y)
	# Com o ecrã ao alto os lados são estreitos: mais longe, e os passos da dança mais curtos.
	var back := lerpf(4.3 if not tall else 6.4, 3.70 if not tall else 6.4, close) + gap * (0.16 if not tall else 0.40) + high * 0.12 + apart * 0.42
	back *= lerpf(1.0, 0.93 if not tall else 0.96, _heat * close)
	var tallness := (1.75 if not tall else 2.4) + gap * 0.085 + high * 0.22
	# O combo aquece: mais baixa. Um deles no ar: olha-se de baixo.
	tallness -= (0.62 * _heat * close + 0.45 * smoothstep(0.8, 2.6, high)) * (1.0 if not tall else 1.2)
	var wide := 54.0 if not tall else 62.0
	var haste := 7.5
	var point: Vector3 = a.position.lerp(b.position, 0.5)
	point.y = 1.06 + (a.position.y + b.position.y) * 0.46 + apart * 0.09       # vai com eles para o ar
	wide -= 2.0 * _heat * close
	match a.state:
		"investida":
			wide += 9.0
		"energia":
			# A carregar: chega-se devagar e o chão treme.
			back *= 0.84
			tallness -= 0.40
			wide -= 5.0
			_shake = maxf(_shake, 0.24 + 0.05 * sin(_clock * 9.0))
			point = point.lerp(a.chest(), 0.35)
		"abilidade", "disparo":
			wide -= 2.0
		"livre":
			# A correr a fundo: mais baixa, mais larga, e a olhar para onde ele vai.
			var rush: float = a.flow.rush * (1.0 - close)
			wide += 8.0 * rush
			back *= 1.0 - 0.10 * rush
			tallness -= 0.34 * rush + 0.02 * rush * sin(a.flow._ph * 2.0)
			point += Vector3(a.vel.x, 0, a.vel.z) * 0.07 * (1.0 - close)
	if b.state == "voa" or a.state == "voa":
		# Alguém vai pelo ar fora: a câmara abre e vai com ele.
		var gone = b if b.state == "voa" else a
		var fast := smoothstep(7.0, 15.0, Vector2(gone.vel.x, gone.vel.z).length())
		wide += 7.0 * fast
		point = point.lerp(gone.position + Vector3(0, 0.9, 0), 0.30 * fast)
		haste += 3.0 * fast
	# Nos lançamentos verticais, incluir os pés de quem ficou em baixo e a cabeça de quem sobe.
	if apart > 1.0:
		var half := apart * 0.5 + 1.35
		wide = maxf(wide, minf(74.0, 2.0 * rad_to_deg(atan2(half, back))))
	var step := _glide(_root, _root_v, root, haste * 2.0, real)
	_root = step[0]
	_root_v = step[1]
	step = _glide(_reach, _reach_v, back, 12.0, real)
	_reach = step[0]
	_reach_v = step[1]
	step = _glide(_rise, _rise_v, maxf(tallness, 0.55), 12.0, real)
	_rise = step[0]
	_rise_v = step[1]
	var dance := close * (1.0 if not tall else 0.6)
	var around := axis + _turn * dance
	var far_ := _reach * (1.0 - _near * dance)
	spot = Vector3(_root.x + sin(around) * far_, _root.y * 0.40 + maxf(_rise + _bob, 0.45), _root.z + cos(around) * far_)
	var flat := Vector2(spot.x, spot.z)
	var inside: Vector2 = game.map.eye_room(flat)
	if inside != flat:
		# Encostada à borda: sobe em vez de sair.
		spot = Vector3(inside.x, spot.y + minf(flat.distance_to(inside) * 0.4, 1.4), inside.y)
	step = _glide(aim, _aim_v, point, maxf(22.0, haste * 2.6), real)
	aim = step[0]
	_aim_v = step[1]
	step = _glide(fov, _fov_v, wide, 12.0, real)
	fov = step[0]
	_fov_v = step[1]
	_look(cam, real)
	cam.fov = fov
	# Deita-se para o lado para onde vai, e com quem investe de lado.
	var slide := clampf(cam.global_basis.x.dot(a.vel) / 24.0, -1.0, 1.0) * (0.075 if a.state in ["investida", "voa"] else 0.02)
	_tip = lerpf(_tip, slide, _ease(8.0, real))
	cam.rotate_object_local(Vector3.FORWARD, _bank + _tip)

## O grande plano de quem vai lançar a ultimate: um corte à cara dele, a chegar-se, com o ecrã de lado.
func _face(cam: Camera3D, f, tall: bool) -> void:
	var k := 1.0 - smoothstep(0.0, FACE, _face_t)
	var ahead: Vector3 = f.ahead()
	var side := ahead.cross(Vector3.UP) * _way
	var at: Vector3 = f.position + ahead * lerpf(2.7, 2.05, k) + side * lerpf(1.25, 0.85, k) + Vector3(0, 0.86 * f.big, 0)
	cam.look_at_from_position(at, f.position + Vector3(0, 1.30 * f.big, 0), Vector3.UP)
	cam.rotate_object_local(Vector3.FORWARD, _way * lerpf(0.07, 0.02, k))
	cam.fov = lerpf(46.0, 42.0, k) + (10.0 if tall else 0.0)
