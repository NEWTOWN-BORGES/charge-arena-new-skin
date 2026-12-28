extends "res://scripts/fight/forms/form.gd"
## REI DOS MARES, o pirata que o GANCHO sempre quis ser: o tridente na mão direita, o gancho de ouro na esquerda, a perna de pau que faz o
## mar saltar. Cada golpe que entra sobe a maré (o leme que traz às costas roda mais depressa); com ela cheia, sai uma baleia debaixo do
## rival. Defende-se dentro de uma bolha, investe em cima de uma onda, e a ultimate é o navio dele, inteiro.

const Rules = preload("res://scripts/fight/fight_rules.gd")
const Fight = preload("res://scripts/fight/fight_clips.gd")
const BUBBLE := preload("res://shaders/fight_bolha.gdshader")
const SEA := [Color("fbffff"), Color("a8f4ff"), Color("22a8ea"), Color("1f5ed2")]
const GOLD := Color("ffcb52")
const FOAM := Color("eafcff")
const FULL := 8                        # os golpes que enchem a maré
const WHALE := 34.0                    # o que a baleia tira
const WARN := 0.36                     # o aviso no chão antes de ela saltar
const LONG := 3.13                     # o tridente, como vem do Blender
const SIZE := 0.76
# Como segura o tridente: 0 de pé, como um ceptro; 1 ao comprido do braço. O resto sai do golpe.
const AIM := {"energia_mare": 1.0, "lock_lamina": 0.85, "bloqueia_mare": 0.0, "mar_desperta": 0.0, "mar_remate": 0.0, "mar_vigia": 0.0, "heroi": 0.0, "ergue": 1.0}

var _spears := {}                      # quem -> {node, k, way, butt}
var _surf := {}                        # quem -> a onda em cima da qual investe
var _shields := {}
var _tide := {}                        # quem -> os golpes que já entraram (com fração: uma rajada vale menos)
var _set: Array = []                   # o que as cenas põem no campo: o navio, as ondas que o fecham

func warm() -> void:
	for what in ["tridente0", "onda0", "tromba0"]:
		var node := _thing(what)
		node.material_override.set_shader_parameter("cresce", 0.0)
		node.position = Vector3(0, 0.6, 0)
		game.look.act(node, 0.4)
	var ball := _ball()
	ball.scale = Vector3.ONE * 0.02
	ball.position = Vector3(0, 0.6, 0)
	game.look.act(ball, 0.4)

func clear() -> void:
	for all in [_spears, _shields]:
		for id in all:
			all[id].node.queue_free()
		all.clear()
	for id in _surf:
		_surf[id].node.queue_free()
	_surf.clear()
	_tide.clear()
	hush()

func begin(f) -> void:
	_tide[f.id] = 0.0

func finish(f) -> void:
	_tide.erase(f.id)

func _thing(what: String) -> MeshInstance3D:
	var node: MeshInstance3D = game.forms.world.piece(9, what)
	add_child(node)
	return node

# ---- a água: o que todos os golpes usam

## Uma onda que se levanta em `at`, corre para `way` e se desfaz.
func _wave(at: Vector3, way: Vector3, run: float, size: float, life: float, what := "onda0") -> void:
	var node := _thing(what)
	var turn := Basis.looking_at(-way)
	game.look.act(node, life, func(n: Node3D, k: float, _d: float) -> void:
		var up := smoothstep(0.0, 0.24, k) * (1.0 - smoothstep(0.62, 1.0, k))
		n.global_transform = Transform3D(turn * Basis.from_scale(Vector3(size * (0.7 + 0.3 * up), maxf(size * up, 0.02), size * (0.7 + 0.3 * up))), at + way * run * (1.0 - pow(1.0 - k, 1.8)) + Vector3(0, -0.20 * size, 0)))

## Um jacto de água de um sítio a outro, às voltas sobre si.
func _jet(from: Vector3, to: Vector3, wide: float, life: float) -> void:
	var way := to - from
	var long := maxf(way.length(), 0.1)
	way /= long
	var x := way.cross(Vector3.UP)
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	var z := x.cross(way)
	var node := _thing("tromba0")
	game.look.act(node, life, func(n: Node3D, k: float, _d: float) -> void:
		var out := 1.0 - pow(1.0 - minf(k / 0.34, 1.0), 3.0)
		var r := maxf(wide / 0.46 * (1.0 - smoothstep(0.45, 1.0, k)), 0.02)
		n.global_transform = Transform3D(Basis(way, k * 11.0) * Basis(x * r, way * maxf(long * out / 1.18, 0.02), z * r), from + way * long * 0.30 * smoothstep(0.45, 1.0, k)))

## Uma tromba de água de pé, que sai do chão.
func _spout(at: Vector3, wide: float, tall: float, life: float) -> void:
	var node := _thing("tromba0")
	game.look.act(node, life, func(n: Node3D, k: float, _d: float) -> void:
		var up := (1.0 - pow(1.0 - minf(k / 0.22, 1.0), 3.0)) * (1.0 - smoothstep(0.62, 1.0, k))
		var r := maxf(wide / 0.46 * (0.45 + 0.55 * up) * (1.0 - smoothstep(0.7, 1.0, k)), 0.02)
		n.global_transform = Transform3D(Basis(Vector3.UP, k * life * 13.0) * Basis.from_scale(Vector3(r, maxf(tall * up / 1.18, 0.02), r)), at + Vector3(0, -0.12, 0)))
	_froth(at, wide * 1.9, life * 0.9)
	game.fx.smoke(at + Vector3(0, 0.3, 0), FOAM, 8, wide, 0.8, wide, 0.9)

## A espuma que a água levanta onde bate: abre-se em colar e desfaz-se.
func _froth(at: Vector3, wide: float, life: float) -> void:
	var node := _thing("espuma0")
	var turn := Basis(Vector3.UP, randf() * TAU)
	var high := lerpf(1.4, 0.62, clampf(wide - 0.8, 0.0, 1.0))      # as grandes abrem-se mais do que sobem: não tapam ninguém
	game.look.act(node, life, func(n: Node3D, k: float, _d: float) -> void:
		var out := 1.0 - pow(1.0 - k, 2.6)
		var r := maxf(wide * lerpf(0.45, 1.25, out), 0.02)
		n.global_transform = Transform3D(turn * Basis.from_scale(Vector3(r, maxf(r * high * sin(PI * pow(k, 0.55)), 0.02), r)), at + Vector3(0, -0.12 * r, 0)))

## Salpicos: gotas brancas e azuis que sobem e caem.
func _spray(at: Vector3, way: Vector3, many: int, speed: float, size := 0.09) -> void:
	game.fx.embers(at, FOAM, many, speed, size, 0.55, way, 48.0, -11.0)
	game.fx.embers(at, SEA[1], int(many * 0.6), speed * 0.75, size * 1.25, 0.65, way, 60.0, -11.0)

## A coroa: ondas que fogem para todos os lados (menos para o da câmara, se `eye` o disser) e a espuma que salta ao meio.
func _crown(at: Vector3, wide: float, size: float, many := 6, eye := Vector3.ZERO) -> void:
	var turn := randf() * TAU
	var near := _eye(at)
	for k in many:
		var out := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * k / many)
		if out.dot(eye) > 0.55 or out.dot(near) > 0.80:
			continue
		_wave(at + out * 0.35, out, wide, size * (0.62 if k % 2 == 0 else 0.50), 0.62 + 0.06 * (k % 3), "onda0" if k % 2 == 0 else "onda1")
	_froth(at, wide * 0.55, 0.70)
	_spray(at + Vector3(0, 0.25, 0), Vector3.UP, 20, 8.5, 0.11)
	game.fx.smoke(at + Vector3(0, 0.3, 0), FOAM, 10, 1.2 * size, 0.8, wide * 0.6, 0.9)
	game.look.ring(at + Vector3(0, 0.08, 0), 0.4, wide * 1.7, 0.10, SEA[1], 0.42)

## Peixes a saltar da água, em arco.
func _fish(at: Vector3, many: int, high: float) -> void:
	for k in many:
		var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		var node := _thing("peixe%d" % (k % 2))
		var size := randf_range(0.55, 0.85)
		var tall := high * randf_range(0.7, 1.0)
		game.look.act(node, randf_range(0.75, 1.0), func(n: Node3D, x: float, _d: float) -> void:
			var fall := (out * 1.5 + Vector3(0, tall * cos(PI * x) * 3.0, 0)).normalized()
			var side := Vector3.UP.cross(out)
			n.global_transform = Transform3D(Basis(side, fall.cross(side), fall) * Basis.from_scale(Vector3.ONE * maxf(size * sin(PI * minf(x * 1.15, 1.0)), 0.02)), at + out * (0.5 + 1.5 * x) + Vector3(0, tall * sin(PI * x), 0)))

## A baleia sai do chão, dá a volta no ar e mergulha.
func _leap(at: Vector3, way: Vector3, size: float, life: float) -> void:
	var node := _thing("baleia0")
	node.material_override.set_shader_parameter("nada", -1.0)
	var side := Vector3.UP.cross(way).normalized()
	game.look.act(node, life, func(n: Node3D, k: float, _d: float) -> void:
		var a := lerpf(-0.25, PI + 0.35, k)
		var nose := (way * sin(a) + Vector3.UP * cos(a)).normalized()
		n.global_transform = Transform3D(Basis(side, nose.cross(side), nose) * Basis.from_scale(Vector3.ONE * size), at + way * size * lerpf(-0.18, 0.62, k) + Vector3(0, size * (1.15 * sin(PI * k) - 0.62), 0)))

func _under(att, vic, way: Vector3, got: String) -> Vector3:
	return (vic.position if got != "" else game.map.near(att.position + way * 2.2)) * Vector3(1, 0, 1)

func _stand(way: Vector3) -> Basis:
	return Basis.looking_at(way) * Basis(Vector3.RIGHT, PI * 0.5)

## No mar o chão não parte: salta.
func _racha(at: Vector3, radius: float) -> void:
	_froth(at, clampf(radius * 1.15, 0.5, 2.4), 0.60)
	_spray(at + Vector3(0, 0.15, 0), Vector3.UP, 10, 6.5)
	game.look.ring(at + Vector3(0, 0.08, 0), 0.3, radius * 1.9, 0.08, SEA[1], 0.42)
	game.sound.at("agua_bate", at, clampf(radius * 0.55, 0.6, 1.0), clampf(1.5 / maxf(radius, 0.5), 0.75, 1.15))

# ---- a maré

func landed(att, vic, h: Dictionary, at: Vector3, way: Vector3, big: bool) -> void:
	_spray(at, (way + Vector3(0, 0.7, 0)).normalized(), 9 if big else 5, 8.0 if big else 5.5)
	if big:
		game.forms.world.pulse(vic.position, 1.0)
	if h.get("mare", false) or game.phase != "luta":
		return
	var was := float(_tide.get(att.id, 0.0))
	var now := was + maxf(1.0 / float(h.get("vezes", 1)), 0.34)
	_tide[att.id] = now
	_helm(att, now / FULL)
	if int(now + 0.01) > int(was + 0.01):
		game.sound.at("bolha", att.chest(), 0.55, 0.75 + 0.07 * now)
	if now + 0.01 >= FULL:
		_tide[att.id] = 0.0
		_flood(att, vic)

## O leme roda tanto mais quanto mais cheia vai a maré.
func _helm(f, much: float) -> void:
	for n in f.robot.find_children("RHelm*", "Node3D", true, false):
		if n.has_method("whirl"):
			n.whirl(3.0 + 16.0 * much, 0.5 + 0.8 * much)

func _flood(att, vic) -> void:
	var spot := {"at": vic.position * Vector3(1, 0, 1)}
	var way: Vector3 = att.ahead()
	var seal: Node3D = game.look.mark(spot.at, 3.8, game.look.Light.Mark.SHOCK, SEA[2], WARN + 0.35, 0.8)
	game.look.ring(spot.at + Vector3(0, 0.1, 0), 2.8, 0.4, 0.08, SEA[1], WARN)
	game.grand.vortex(spot.at, 2.1, SEA, WARN + 0.5)
	game.grand.omen(func() -> Vector3: return vic.chest() + Vector3(0, 2.4, 0), SEA[1], 1.0, WARN)
	game.sound.at("baleia", vic.chest(), 1.1)
	game.arts.later(WARN, func() -> void:
		_helm(att, 0.0)
		if game.phase != "luta" or att != game.leader(att.team) or vic != game.leader(vic.team):
			return
		# Quem ainda está preso no combo leva com ela onde estiver; quem se escapou só se lá ficou.
		if vic.state in ["atingido", "voa"]:
			spot.at = vic.position * Vector3(1, 0, 1)
		if is_instance_valid(seal):
			seal.position = spot.at + Vector3(0, 0.05, 0)
		_leap(spot.at, way, 4.6, 1.15)
		_crown(spot.at, 2.1, 1.5)
		_spout(spot.at, 0.9, 3.4, 0.55)
		game.look.later(0.85, func() -> void:
			var down: Vector3 = spot.at + way * 2.5
			_spray(down + Vector3(0, 0.2, 0), Vector3.UP, 16, 8.0, 0.11)
			game.look.ring(down + Vector3(0, 0.08, 0), 0.4, 2.8, 0.09, SEA[1], 0.4)
			game.sound.at("agua_bate", down, 1.0, 0.7))
		game.sound.at("onda_mar", spot.at, 1.2)
		game.sound.at("agua_bate", spot.at, 1.2, 0.8)
		game.quake(spot.at, 0.9)
		game.forms.world.pulse(spot.at, 1.0)
		if Vector2(vic.position.x - spot.at.x, vic.position.z - spot.at.z).length() < 1.8:
			game.strike(att, vic, {"dano": WHALE, "tipo": "lanca", "tom": SEA[2], "para": 0.12, "forte": true, "mare": true, "de_longe": true, "atordoa": 0.7}, spot.at - way * 0.4))

# ---- o tridente e a onda da investida: põem-se no sítio com o corpo já desenhado

func carry(dt: float) -> void:
	for f in game.pilots:
		if f.base == 9:
			_hold(f, dt)
			_ride(f, dt)

func _aim(f) -> float:
	if AIM.has(f.clip):
		return AIM[f.clip]
	if f.state in ["ataque", "ult", "abilidade", "apoio"] and Fight.CLIPS.has(f.clip):
		return 1.0 if String(Fight.CLIPS[f.clip].get("arm", "r")) in ["r", "both"] else 0.0
	if f.state in ["atingido", "voa", "preso", "chao"]:
		return 0.35
	return 1.0 if f.state == "disparo" else 0.0

func _hold(f, dt: float) -> void:
	var there: bool = f.awake and f.visible and not f.broken and f.state != "fora" and f._deploy < 0.35
	if not _spears.has(f.id):
		if not there:
			return
		_spears[f.id] = {"node": _thing("tridente0"), "k": 0.0, "way": Vector3.UP, "butt": 1.0}
	var o: Dictionary = _spears[f.id]
	o.k = move_toward(float(o.k), 1.0 if there else 0.0, dt * (7.0 if there else 11.0))
	o.node.visible = f.visible and float(o.k) > 0.01
	if not o.node.visible:
		return
	var fore: Node3D = f.motion._fore_r
	var along: Vector3 = (fore.global_transform.basis * f.motion._barrel).normalized()
	var fist: Vector3 = f.limb_ends("r")[0]
	var frame: Basis = f.pivot.global_transform.basis.orthonormalized()
	var fast := smoothstep(3.0, 8.0, Vector2(f.vel.x, f.vel.z).length()) if f.state in ["livre", "investida"] else 0.0
	var want: Vector3 = (frame * Vector3(0.05, 0.98, -0.16).lerp(Vector3(0.04, 0.22, -0.97), fast)).normalized()
	var aim := _aim(f)
	want = want.slerp(along, aim) if absf(want.dot(along)) < 0.995 else want
	var now: Vector3 = (o.way as Vector3).lerp(want, 1.0 - exp(-dt * (46.0 if aim > 0.5 else 17.0)))
	o.way = now.normalized() if now.length() > 0.1 else want.normalized()
	var size: float = SIZE * f.big
	# De pé, o cabo assenta no chão; em estocada, segura-se perto da ponta de trás.
	var rest := clampf((fist.y - f.global_position.y) / maxf(o.way.y, 0.55), 0.55, 1.25)
	o.butt = lerpf(float(o.butt), lerpf(rest, 0.72 * f.big, maxf(aim, fast)), 1.0 - exp(-dt * 20.0))
	var side: Vector3 = frame * Vector3.RIGHT
	side -= o.way * side.dot(o.way)
	side = side.normalized() if side.length() > 0.05 else (o.way as Vector3).cross(Vector3.FORWARD).normalized()
	o.node.global_transform = Transform3D(Basis(side, o.way, side.cross(o.way)) * Basis.from_scale(Vector3.ONE * maxf(size * float(o.k), 0.02)), fist - o.way * float(o.butt))

func _ride(f, dt: float) -> void:
	var on: bool = f.awake and f.visible and f.state == "investida" and f.position.y < 1.2
	if not _surf.has(f.id):
		if not on:
			return
		_surf[f.id] = {"node": _thing("onda1"), "k": 0.0, "way": f.ahead(), "drop": 0.0}
		game.sound.at("onda_mar", f.chest(), 0.7, 1.35)
	var o: Dictionary = _surf[f.id]
	o.k = move_toward(float(o.k), 1.0 if on else 0.0, dt * (9.0 if on else 4.5))
	if on and Vector2(f.vel.x, f.vel.z).length() > 1.0:
		o.way = (o.way as Vector3).lerp(Vector3(f.vel.x, 0, f.vel.z).normalized(), 0.4).normalized()
		o.at = f.position
	if float(o.k) <= 0.0:
		o.node.queue_free()
		_surf.erase(f.id)
		return
	var size := 0.95 * float(o.k)
	o.node.global_transform = Transform3D(Basis.looking_at(-(o.way as Vector3)) * Basis.from_scale(Vector3(maxf(size, 0.02), maxf(size * 0.72, 0.02), maxf(size, 0.02))), Vector3(o.get("at", f.position)) * Vector3(1, 0, 1) - o.way * 0.35 + Vector3(0, -0.08, 0))
	o.drop -= dt
	if o.drop <= 0.0 and on:
		o.drop = 0.05
		_spray(f.position * Vector3(1, 0, 1) - o.way * 0.6 + Vector3(0, 0.25, 0), (Vector3.UP - o.way * 0.6).normalized(), 3, 4.5)

# ---- a defesa: a bolha

func _ball() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 40
	ball.rings = 22
	node.mesh = ball
	var mat := ShaderMaterial.new()
	mat.shader = BUBBLE
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func shield(f, on: bool) -> void:
	if not on:
		if _shields.has(f.id):
			_shields[f.id].on = false
		return
	if _shields.has(f.id):
		_shields[f.id].on = true
		return
	_shields[f.id] = {"f": f, "node": _ball(), "k": 0.0, "v": 0.0, "on": true, "hit": Vector4(0, 0, 1, 9), "old": Vector4(0, 0, 1, 9), "drop": 0.0, "pop": 0.0}
	game.sound.at("bolha_abre", f.chest(), 0.9)
	_swell(_shields[f.id], 0.0)

func _swell(o: Dictionary, dt: float) -> void:
	var f = o.f
	# Incha como uma bola de sabão: passa um pouco da conta e volta.
	o.v += ((1.0 if o.on else 0.0) - float(o.k)) * 420.0 * dt
	o.v *= exp(-dt * 15.0)
	o.k = maxf(float(o.k) + float(o.v) * dt, 0.0)
	o.pop = maxf(float(o.pop) - dt * 4.0, 0.0)
	for what in ["hit", "old"]:
		o[what].w += dt
	var wide: float = 1.18 * f.big * (float(o.k) + 0.45 * float(o.pop))
	o.node.global_transform = Transform3D(Basis.from_scale(Vector3(wide, wide * 1.12, wide) if wide > 0.02 else Vector3.ONE * 0.02), f.global_position + Vector3(0, 1.06 * f.big * minf(float(o.k), 1.0), 0))
	var mat: ShaderMaterial = o.node.material_override
	mat.set_shader_parameter("toque", o.hit)
	mat.set_shader_parameter("antes", o.old)
	mat.set_shader_parameter("abre", clampf(float(o.k) * 1.4 - 0.2, 0.0, 1.0))
	o.drop -= dt
	if o.on and o.drop <= 0.0:
		o.drop = 0.10
		var a := randf() * TAU
		game.fx.embers(f.position + Vector3(cos(a) * wide * 0.8, 0.15, sin(a) * wide * 0.8), SEA[1], 1, 0.9, 0.08, 1.0, Vector3.UP, 12.0, 0.8)

func shield_hit(f, at: Vector3, _way: Vector3) -> void:
	if not _shields.has(f.id):
		return
	var o: Dictionary = _shields[f.id]
	var out: Vector3 = (at - (f.global_position + Vector3(0, 1.06 * f.big, 0))).normalized()
	o.old = o.hit
	o.hit = Vector4(out.x, out.y, out.z, 0.0)
	o.v -= 2.4
	game.sound.at("bolha", at, 1.0, 0.85 + 0.10 * f.pricks)
	game.look.ring(at, 0.12, 0.9, 0.05, SEA[1], 0.24).basis = _stand(f.ahead())
	_spray(at, (out + Vector3(0, 0.4, 0)).normalized(), 7, 5.0)

## Rebenta: a água toda que estava à volta dele vai para cima de quem lhe batia.
func shield_burst(f, att) -> void:
	var low: Vector3 = f.position * Vector3(1, 0, 1)
	var way: Vector3 = f.ahead()
	if _shields.has(f.id):
		_shields[f.id].pop = 1.0
	for k in 3:
		_wave(low + way * 0.5, way.rotated(Vector3.UP, 0.42 * (k - 1)), 3.0, 0.95 if k == 1 else 0.75, 0.70, "onda0" if k == 1 else "onda1")
	_jet(f.chest() + way * 0.4, att.chest() + way * 0.8, 0.42, 0.30)
	_spray(f.chest() + way * 0.8, way, 22, 9.0, 0.11)
	game.sound.at("agua_bate", f.chest(), 1.2, 0.9)
	game.sound.at("onda_mar", f.chest(), 0.8, 1.2)
	game.forms.world.pulse(low, 0.9)

func tick(dt: float) -> void:
	for id in _shields.keys():
		var o: Dictionary = _shields[id]
		_swell(o, dt)
		if not o.on and float(o.k) <= 0.02:
			_spray(o.f.chest(), Vector3.UP, 8, 4.0)
			o.node.queue_free()
			_shields.erase(id)

## A cada salto, a água empurra-o para cima.
func jumped(f) -> void:
	var low: Vector3 = f.position * Vector3(1, 0, 1)
	if f.jumps < 2:
		_wave(low, f.ahead(), 0.5, 0.75, 0.50, "onda1")
	_spout(f.position + Vector3(0, -0.1, 0), 0.42, 1.5, 0.38)
	_spray(f.position + Vector3(0, 0.1, 0), Vector3.UP, 7, 4.0)
	game.sound.at("agua_corte", f.position, 0.6, 1.25)

# ---- as artes dos golpes

## A estocada: um jacto sai da ponta do tridente e passa para lá do rival.
func _mar_jato(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var tip: Vector3 = att.limb_ends("r")[1]
	var to: Vector3 = (vic.chest() if got != "" else tip + way * 1.4) + way * 1.0
	_jet(tip - way * 0.6, to, 0.36, 0.30)
	_spray(to - way * 0.4, way, 9, 8.0)
	game.look.ring(to - way * 0.7, 0.15, 1.05, 0.05, SEA[1], 0.24).basis = _stand(way)
	game.sound.at("jato", tip, 0.8, randf_range(0.95, 1.12))

## O gancho rasga de um lado ao outro e traz o rival com ele.
func _mar_rasga(att, vic, way: Vector3, got: String, _h: Dictionary, n: int) -> void:
	var at: Vector3 = vic.chest() if got != "" else att.chest() + way * 1.3
	var side := way.cross(Vector3.UP) * (1.0 if n % 2 == 0 else -1.0)
	var run := (side + Vector3(0, randf_range(-0.40, -0.15), 0)).normalized()
	game.steel.gash(at, run, [Color.WHITE, GOLD.lightened(0.35), GOLD], 2.5, 0.20, 0.10)
	game.look.later(0.05, func() -> void: game.steel.gash(at + Vector3(0, -0.20, 0) - way * 0.1, run, [Color.WHITE, SEA[1], SEA[2]], 2.0, 0.18, 0.08))
	_spray(at, (run + Vector3(0, 0.5, 0)).normalized(), 7, 6.0)
	game.sound.at("agua_corte", at, 0.9, randf_range(0.95, 1.1))

## A volta inteira com o tridente: um crescente de água deitado.
func _mar_lua(att, _vic, way: Vector3, _got: String, h: Dictionary, n: int) -> void:
	var run: Vector3 = att.edge_way()
	if run.length() < 0.1:
		run = way.cross(Vector3.UP) * (1.0 if n % 2 == 0 else -1.0)
	var end: bool = n == int(h.get("vezes", 1)) - 1
	game.grand.moon(att.chest() + way * 0.25 + Vector3(0, -0.12, 0), run, way, 2.35 if end else 1.95, SEA, {"vida": 0.34, "grosso": 0.40, "abertura": 5.0, "onda": 0.6})
	_spray(att.chest() + way * 1.4, (run.normalized() + way * 0.4 + Vector3(0, 0.4, 0)).normalized(), 9, 7.0)
	game.sound.at("agua_corte", att.chest(), 0.9, 1.05 - 0.10 * n)

## A perna de pau bate no chão e o mar salta: uma onda corre para o rival, com duas mais pequenas ao lado.
func _mar_onda(att, _vic, way: Vector3, _got: String, _h: Dictionary, _n: int) -> void:
	var foot: Vector3 = att.limb_ends("leg_l")[1] * Vector3(1, 0, 1)
	for k in 3:
		_wave(foot + way * 0.3, way.rotated(Vector3.UP, 0.34 * (k - 1)), 3.6, 1.05 if k == 1 else 0.72, 0.74, "onda0" if k == 1 else "onda1")
	game.look.ring(foot + Vector3(0, 0.08, 0), 0.2, 2.2, 0.09, SEA[1], 0.34)
	_spray(foot + Vector3(0, 0.1, 0), Vector3.UP, 12, 6.0)
	game.sound.at("perna_pau", foot, 1.2)
	game.sound.at("onda_mar", foot, 0.8, 1.15)
	game.quake(foot + way * 1.2, 0.5)
	game.forms.world.pulse(foot, 0.9)

## Uma estocada da rajada: um jacto fino, cada um em seu sítio.
func _mar_ponta(att, vic, way: Vector3, got: String, h: Dictionary, n: int) -> void:
	var at: Vector3 = vic.chest() if got != "" else att.chest() + way * 1.8
	var off := way.cross(Vector3.UP) * randf_range(-0.30, 0.30) + Vector3(0, randf_range(-0.45, 0.35), 0)
	var tip: Vector3 = att.limb_ends("r")[1]
	var end: bool = n == int(h.get("vezes", 1)) - 1
	_jet(tip - way * 0.5, at + off + way * (1.3 if end else 0.6), 0.36 if end else 0.17, 0.30 if end else 0.17)
	game.steel.gash(at + off - way * 0.2, way + off * 0.22, [Color.WHITE, SEA[1], SEA[2]], 2.9 if end else 2.0, 0.15 if end else 0.10, 0.08 if end else 0.05)
	game.sound.at("jato" if end else "agua_corte", at, 0.8 if end else 0.45, 1.0 if end else 1.35 + 0.05 * n)
	if end:
		_spray(at, way, 12, 8.0)

## Mexe o mar com o tridente e o rival fica no meio do redemoinho, com os peixes às voltas dele.
func _mar_ralo(att, vic, way: Vector3, got: String, _h: Dictionary, n: int) -> void:
	var at := _under(att, vic, way, got)
	game.sound.at("agua_corte", at, 0.9, 0.80 + 0.14 * n)
	_spray(at + Vector3(0, 0.6, 0), Vector3.UP, 6, 5.0)
	if n > 0:
		return
	game.grand.vortex(at, 2.3, SEA, 1.05)
	game.sound.at("onda_mar", at, 0.9, 0.95)
	game.forms.world.pulse(at, 0.8)
	for k in 7:
		var fish := k >= 4
		var node := _thing("onda1" if not fish else "peixe%d" % (k % 2))
		var from := TAU * k / (4.0 if not fish else 3.0)
		game.look.act(node, 0.95, func(m: Node3D, x: float, _d: float) -> void:
			var a := from + x * (7.5 if not fish else 10.0)
			var out := Vector3(cos(a), 0, sin(a))
			var run := Vector3(-sin(a), 0, cos(a))
			var up := smoothstep(0.0, 0.2, x) * (1.0 - smoothstep(0.7, 1.0, x))
			var r := lerpf(1.9, 1.1, x)
			var size := (0.62 if not fish else 0.60) * maxf(up, 0.03)
			m.global_transform = Transform3D(Basis.looking_at(-run) * Basis.from_scale(Vector3.ONE * size), at + out * (r if not fish else r * 0.85) + Vector3(0, -0.05 if not fish else 0.8 + 0.5 * x + 0.3 * (k - 4), 0)))

## Para onde está a câmara, visto de `at`. Só para o que se vê: nunca para o que conta.
func _eye(at: Vector3) -> Vector3:
	var way: Vector3 = (game.camera.global_position - at) * Vector3(1, 0, 1)
	return way.normalized() if way.length() > 0.1 else Vector3.ZERO

## O tridente ao céu e a maré a subir atrás dele e do lado de lá; quando o baixa, passa-lhe por cima e vai com ele.
func _mar_cresce(att, _h: Dictionary, seconds: float) -> void:
	var blow: int = att.blows
	game.sound.at("onda_mar", att.chest(), 1.1, 0.8)
	game.grand.glint(func() -> Vector3: return att.limb_ends("r")[1], SEA[1], 1.3, seconds * 0.9)
	game.look.mark(att.position * Vector3(1, 0, 1), 4.2, game.look.Light.Mark.SHOCK, SEA[2], seconds + 0.3, 0.8)
	var life := seconds + 0.62
	for k in 2:
		var node := _thing("onda2")
		var was := {"at": att.position, "way": att.ahead(), "far": 1.0}
		game.look.act(node, life, func(n: Node3D, x: float, _d: float) -> void:
			var t := x * life
			if t < seconds and is_instance_valid(att):
				was.at = att.position
				was.way = att.ahead()
				was.far = -1.0 if was.way.cross(Vector3.UP).dot(_eye(was.at)) > 0.0 else 1.0
			var gone: bool = is_instance_valid(att) and att.blows == blow and not att.state in ["ataque", "ult"] and t < seconds
			var side: Vector3 = was.way.cross(Vector3.UP) * float(was.far)
			var up := smoothstep(0.0, seconds, t) * (1.0 - smoothstep(seconds + 0.18, life, t)) * (0.0 if gone else 1.0)
			var go := clampf((t - seconds) / 0.26, 0.0, 1.0)
			var face: Vector3 = was.way if k == 0 else (was.way * lerpf(0.5, 1.2, go) - side * lerpf(1.0, 0.55, go)).normalized()
			var spot: Vector3 = side * 1.0 + was.way * lerpf(-1.7, 2.5, go) if k == 0 else side * lerpf(2.8, 1.5, go) + was.way * lerpf(0.4, 2.6, go)
			n.global_transform = Transform3D(Basis.looking_at(-face) * Basis.from_scale(Vector3(maxf(1.15 * up, 0.02), maxf((2.35 if k == 0 else 1.7) * up, 0.02), maxf(1.15 * up, 0.02))), (was.at as Vector3) * Vector3(1, 0, 1) + spot + Vector3(0, -0.15, 0)))

## E cai-lhe tudo em cima.
func _mar_quebra(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at := _under(att, vic, way, got)
	game.grand.moon(att.chest() + way * 0.7, Vector3(0, -1, 0) + way * 0.15, way, 2.5, SEA, {"vida": 0.42, "grosso": 0.42, "abertura": 3.9})
	_crown(at, 2.6, 1.8, 7)
	_spout(at, 1.15, 4.4, 0.75)
	_fish(at, 3, 3.0)
	game.look.mark(at, 6.2, game.look.Light.Mark.SHOCK, SEA[2], 0.8)
	game.look.ring(at + Vector3(0, 0.1, 0), 0.6, 4.8, 0.13, SEA[1], 0.44)
	game.sound.at("onda_mar", at, 1.2, 0.85)
	game.sound.at("agua_bate", at, 1.2, 0.75)
	game.quake(at, 1.0)
	game.forms.world.pulse(at, 1.0)

## Uma tromba de água leva-o para o ar.
func _mar_tromba(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at := _under(att, vic, way, got)
	_spout(at, 0.95, 5.6, 0.80)
	_crown(at, 1.3, 0.9, 4)
	_fish(at, 2, 3.6)
	game.sound.at("jato", at, 1.1, 0.8)
	game.sound.at("agua_bate", at, 0.9)
	game.forms.world.pulse(at, 0.9)

## Cai com o tridente para baixo.
func _mar_queda(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at := _under(att, vic, way, got)
	_crown(at, 2.2, 1.4)
	_spout(at, 0.75, 2.6, 0.50)
	game.sound.at("agua_bate", at, 1.2, 0.85)
	game.sound.at("onda_mar", at, 0.7, 1.2)
	game.quake(at, 0.8)
	game.forms.world.pulse(at, 1.0)

## Passa pelo rival em cima de uma onda, com o gancho de fora.
func _mar_desliza(att, vic, way: Vector3, got: String, h: Dictionary, n: int) -> void:
	_mar_rasga(att, vic, way, got, h, n)
	if n == 0:
		_wave(att.position * Vector3(1, 0, 1) - way * 1.6, way, 3.4, 1.0, 0.62, "onda1")
		game.sound.at("onda_mar", att.chest(), 0.8, 1.25)

## O fim da investida: a onda rebenta-lhe aos pés.
func _mar_estoura(_att, vic, _way: Vector3, _got: String, _h: Dictionary, _n: int) -> void:
	var at: Vector3 = vic.position * Vector3(1, 0, 1)
	_crown(at, 1.8, 1.2)
	_spout(at, 0.7, 3.4, 0.55)
	game.sound.at("agua_bate", at, 1.1)
	game.forms.world.pulse(at, 0.9)

# ---- a cena em que desperta

func hush() -> void:
	for o in _set:
		for one in [o.node, o.hold]:
			if is_instance_valid(one):
				one.queue_free()
	_set.clear()

## Sete ondas levantam-se à roda dele, a correr em círculo umas atrás das outras, cada vez mais altas e mais perto, até o tapar.
func _bud(at: Vector3) -> void:
	for n in 7:
		var node := _thing("onda%d" % (n % 2))
		var o := {"node": node, "t": -0.04 * (n % 3), "open": false, "gone": 0.0}
		_set.append(o)
		o.hold = game.look.act(Node3D.new(), 3.0, func(_n: Node3D, _k: float, d: float) -> void:
			if not is_instance_valid(node):
				return
			o.t += d
			o.gone = minf(float(o.gone) + (d / 0.30 if o.open else 0.0), 1.0)
			var up := smoothstep(0.0, 0.62, float(o.t))
			var tall := (lerpf(0.35, 2.0 if n % 2 == 0 else 2.6, up) + 0.10 * sin(float(o.t) * 11.0 + n)) * (1.0 - float(o.gone)) * smoothstep(-0.02, 0.10, float(o.t))
			var a := TAU * n / 7.0 + 0.3 + _swirl(float(o.t))
			var out := Vector3(sin(a), 0, cos(a))
			node.visible = tall > 0.05
			# De frente para onde corre, um pouco virada para dentro: vê-se-lhe a crista de todos os lados.
			node.global_transform = Transform3D(Basis.looking_at(-(Vector3(cos(a), 0, -sin(a)) - out * 0.35).normalized()) * Basis.from_scale(Vector3(lerpf(0.55, 0.80, up), maxf(tall, 0.02), lerpf(0.8, 1.05, up))), at + out * (lerpf(3.1, 1.45, up) + 2.0 * float(o.gone)) + Vector3(0, -0.15, 0)))

static func _swirl(t: float) -> float:
	return 2.2 * t + 2.6 * t * t

## De noite, sozinho no convés, de mão na aba do chapéu. Toca o sino; a água chega-lhe às botas. Ergue o braço, o mar levanta-se à roda
## dele e fecha-se... silêncio... e abre-se num estrondo: está lá o rei, mais alto, de tridente na mão, e uma baleia salta-lhe atrás.
func scene(c) -> Array:
	var f = c._f
	var ahead: Vector3 = f.ahead()
	var side: Vector3 = ahead.cross(Vector3.UP) * c._side
	var low: Vector3 = f.position * Vector3(1, 0, 1)
	var up := Vector3.UP
	var beats := [[0.0, func():
		f.play("mar_vigia", 1.0, 0.10)
		game.sound.duck(18.0)
		game.sound.at("sino_navio", f.chest(), 1.1)
		game.fx.smoke(low + ahead * 0.8 + up * 0.15, Color("9fc4dc"), 12, 2.6, 1.5, 0.5, 0.05)
		c._shot(low - ahead * 2.6 + side * 1.2 + up * 0.95, low - ahead * 2.0 + side * 0.8 + up * 1.20, c._of(f, 1.15), c._of(f, 1.30), 0.66, 46.0)],
	[0.66, func():
		# As botas: vêm as primeiras ondas, pequenas, e passam-lhe por cima.
		game.sound.at("onda_mar", low, 0.7, 1.35)
		for n in 4:
			_wave(low - ahead * (2.4 - 0.25 * n) + side * (0.9 * n - 1.35), ahead.rotated(up, 0.12 * (n - 1.5)), 3.6, 0.42, 1.05, "onda1")
		_fish(low - ahead * 0.6, 2, 0.45)
		c._shot(low + side * 2.0 + ahead * 0.9 + up * 0.28, low + side * 1.6 + ahead * 1.3 + up * 0.34, low + up * 0.30, low + up * 0.42, 0.56, 50.0)],
	[1.22, func():
		game.mood(f, 3)
		game.sound.at("sino_navio", f.chest(), 1.0, 0.92)
		c._shot(low + ahead * 1.75 - side * 0.45 + up * 1.10, low + ahead * 1.30 - side * 0.28 + up * 1.28, c._of(f, 1.38), c._of(f, 1.44), 0.46, 38.0)],
	[1.68, func():
		# O braço ao céu: a câmara fica no chão e o mar sobe à frente dela.
		f.play("mar_ergue", 1.0, 0.08)
		game.sound.at("ergue", f.chest(), 0.9)
		game.sound.at("mar_abre", f.chest(), 1.2)
		_bud(low)
		game.grand.vortex(low, 2.2, SEA, 0.9)
		c._shot(low + ahead * 3.9 + side * 1.6 + up * 0.35, low + ahead * 4.5 + side * 2.0 + up * 0.55, low + up * 1.4, low + up * 1.9, 0.72, 56.0)],
	[2.16, func(): game.sound.hush(0.24)],
	[2.40, func():
		c._flash(FOAM, 1.0)
		game.map.night(false)
		for o in _set:
			o.open = true
		game.awoken(f)
		c._tone = f.shot
		f.enter("ult")
		f.play("mar_desperta", 1.0, 0.03)
		game.mood(f, 1)
		_crown(low, 3.6, 2.0, 9, (ahead * 2.9 + side * 0.9).normalized())
		for n in 5:
			_spout(low - ahead.rotated(up, 0.62 * (n - 2)) * 3.3, 0.42, 3.0 + 1.3 * (n % 2), 0.95 + 0.06 * n)
		_fish(low, 5, 1.8)
		game.look.ring(low + up * 0.10, 0.6, 8.0, 0.16, SEA[1], 0.6)
		game.sound.at("onda_mar", low, 1.3, 0.8)
		game.sound.at("agua_bate", low, 1.3, 0.7)
		game.sound.at("desperta", f.chest(), 1.0)
		game.shake(1.0)
		game.map.board(tr(Rules.FORMS[f.skin].nome), GOLD, 1.9)
		game.hud.flash_word(f.team, tr(Rules.FORMS[f.skin].nome))
		game.map.cheer(1.0)
		c._shove(ahead)
		c._shot(low + ahead * 2.9 + side * 0.7 + up * 0.55, low + ahead * 3.7 + side * 1.3 + up * 0.50, c._of(f, 1.10), c._of(f, 1.18), 1.02, 50.0)],
	[2.74, func():
		_leap(low - ahead * 3.4 - side * 2.6, side, 5.6, 1.45)
		game.sound.at("baleia", low - ahead * 3.0, 1.1)],
	[2.80, func(): _helm(f, 1.0)],
	[3.42, func(): f.play(game.marks.SIGN[f.kit.escola], 1.0, 0.10)],
	[3.66, func():
		# A câmara passa-lhe para trás e recua: o mar todo, com a gente dele a saltar.
		_fish(low + ahead * 2.6, 5, 1.6)
		_leap(low + ahead * 5.2 - side * 2.4, side, 4.6, 1.30)
		c._shot(low - ahead * 2.4 + side * 1.0 + up * 1.05, low - ahead * 5.0 + side * 1.9 + up * 1.7, c._of(f, 1.15), low + ahead * 2.4 + up * 1.4, 1.28, 56.0)],
	[3.86, func():
		game.sound.at("perna_pau", f.position, 1.2)
		game.look.ring(low + up * 0.08, 0.4, 5.0, 0.09, SEA[1], 0.5)
		game.forms.world.pulse(low, 1.0)]]
	return [beats, 4.95]

# ---- a ultimate: a armada do rei

const DECK := Vector3(0, 0.72, 1.24)   # a proa, onde ele vai de pé
const HULL := 2.25

## Chama o mar; o navio dele rebenta do chão com ele à proa, abalroa o rival e manda-o ao ar; vira de lado e dá-lhe com a bateria toda;
## silêncio, e o rei salta lá de cima de tridente às duas mãos. As contas são as do SAQUE: 60 + 6 x 13 + 100.
func ultimate(c) -> Array:
	var f = c._f
	var v = c._v
	var way: Vector3 = c._way()
	var side: Vector3 = way.cross(Vector3.UP) * c._side
	var mid: Vector3 = (f.position + v.position) * 0.5 * Vector3(1, 0, 1)
	var up := Vector3.UP
	var spot := func(x: float, y: float, z: float) -> Vector3: return mid + side * x + up * y - way * z
	var ship := {"node": null, "hold": null, "t": 0.0, "ride": true}
	return [[[0.0, func():
		f.position = spot.call(0.0, 0.0, 5.4)
		f.face(v.position)
		f.play("mar_ergue", 1.35, 0.05)
		_helm(f, 1.0)
		game.sound.at("sino_navio", f.chest(), 1.2)
		game.sound.at("mar_abre", f.chest(), 1.2)
		game.grand.vortex(f.position, 2.4, SEA, 0.9)
		for n in 3:
			var out := (-way).rotated(up, (n - 1) * 0.80)      # atrás dele: a câmara está à frente
			_wave(f.position + out * 2.1, out.rotated(up, PI * 0.5), 1.4, 0.95, 0.62, "onda1")
		c._shot(spot.call(1.3, 0.35, 3.1), spot.call(0.9, 0.30, 2.8), c._of(f, 1.0), c._of(f, 1.75), 0.55, 50.0)],
	[0.55, func():
		ship.node = _thing("navio0")
		_set.append(ship)
		_sail(ship, f, v, spot, way, side)
		_crown(spot.call(0.0, 0.0, 5.6), 3.2, 2.1, 9, (side * 3.6 + way * 5.5).normalized())
		_spray(spot.call(0.0, 0.6, 3.6), up, 26, 11.0, 0.13)
		f.play("mar_ergue", 1.0, 0.10)
		game.sound.at("onda_mar", f.chest(), 1.3, 0.8)
		game.sound.at("agua_bate", f.chest(), 1.3, 0.65)
		game.shake(0.8)
		game.map.cheer(0.8)
		c._shot(spot.call(3.4, 0.45, 0.2), spot.call(4.4, 1.0, -0.8), c._of(f, 0.4), c._of(f, 0.9), 0.52, 62.0)],
	[1.07, func():
		f.play("mar_fura", 0.55, 0.06)
		game.sound.at("sino_navio", f.chest(), 1.0, 1.12)
		c._shot(spot.call(-1.5, 0.45, -3.5), spot.call(-1.9, 0.60, -3.9), spot.call(0.0, 1.7, 1.2), spot.call(0.0, 1.9, 0.0), 0.42, 62.0)],
	[1.34, func():
		v.play("voa", 1.0, 0.03)
		c._bite(60.0)
		c._lift(2.7, 0.42)
		_crown(v.position * Vector3(1, 0, 1), 2.2, 1.3)
		_spray(v.chest(), (way + up).normalized(), 24, 10.0, 0.12)
		game.look.explosion(v.chest(), 1.6, SEA[2], true)
		game.sound.at("placa", v.chest(), 1.2, 0.8)
		game.sound.at("agua_bate", v.chest(), 1.2, 0.8)
		game.shake(1.0)],
	[1.52, func():
		f.play("mar_ergue", 1.3, 0.06)
		c._shot(spot.call(5.0, 1.9, -2.0), spot.call(5.6, 2.5, -1.1), spot.call(0.0, 2.3, 1.4), spot.call(0.0, 2.5, 1.0), 0.62, 62.0)],
	[1.62, func(): _broadside(c, ship, v, 0)], [1.70, func(): _broadside(c, ship, v, 1)], [1.78, func(): _broadside(c, ship, v, 2)],
	[1.86, func(): _broadside(c, ship, v, 3)], [1.94, func(): _broadside(c, ship, v, 4)], [2.02, func(): _broadside(c, ship, v, 5)],
	[2.14, func():
		game.sound.hush(0.36)
		ship.ride = false
		f.play("mar_crava", 0.72, 0.05)
		var from: Vector3 = f.position
		var down: Vector3 = v.position * Vector3(1, 0, 1) - way * 1.10
		var node := Node3D.new()
		c.add_child(node)
		game.look.act(node, 0.36, func(_n: Node3D, k: float, _d: float) -> void:
			if is_instance_valid(f) and c._kind == "ult":
				f.position = from.lerp(down, smoothstep(0.0, 1.0, k)) + up * (5.0 * sin(PI * minf(k * 1.12, 1.0)) * (1.0 - 0.35 * k))
				f.position.y = maxf(f.position.y, 0.0))
		c._shot(spot.call(2.7, 0.45, 0.7), spot.call(2.4, 0.35, 0.3), c._of(f, 1.2), c._of(f, 1.0), 0.36, 58.0)],
	[2.36, func():
		c._slam(0.14)
		game.grand.hole(0.24, f, v)],
	[2.50, func():
		f.position = v.position * Vector3(1, 0, 1) - way * 1.10
		v.position.y = 0.0
		ship.node.visible = false                # a câmara fica do lado dele: já foi ao fundo
		v.play("chao", 1.0, 0.03)
		c._flash(FOAM, 0.8)
		var at: Vector3 = v.position
		c._bite(100.0, true)
		c._boom(at + way * 0.7, 3.2)
		_crown(at, 3.6, 2.1, 9, (side * 0.6 - way).normalized())
		_spout(at + way * 0.5, 1.1, 6.4, 0.95)
		_fish(at, 5, 2.2)
		_leap(at + side * 0.6 + way * 4.0, side, 5.0, 1.40)
		_leap(at - side * 2.6 + way * 2.6, -side, 4.4, 1.30)
		game.sound.at("baleia", at, 1.1, 1.1)
		game.sound.at("onda_mar", at, 1.3, 0.75)
		c._shot(spot.call(2.4, 0.75, 2.6), spot.call(3.3, 1.35, 3.6), spot.call(0.0, 1.0, -0.9), spot.call(0.0, 1.7, -0.9), 0.85, 56.0)]], 3.30]

## O navio, desde que rebenta do chão: sobe de proa ao céu, arranca, abalroa, vira de lado e, no fim, afunda-se.
func _sail(ship: Dictionary, f, v, spot: Callable, way: Vector3, side: Vector3) -> void:
	var node: MeshInstance3D = ship.node
	node.material_override.set_shader_parameter("nada", 0.0)
	ship.hold = game.look.act(Node3D.new(), 3.4, func(_n: Node3D, _k: float, d: float) -> void:
		if not is_instance_valid(node):
			return
		ship.t += d
		var t: float = ship.t
		var rise := 1.0 - pow(1.0 - clampf(t / 0.40, 0.0, 1.0), 3.0)
		var go := pow(clampf((t - 0.50) / 0.29, 0.0, 1.0), 2.0)
		var turn := smoothstep(0.86, 1.12, t)
		var sink := smoothstep(2.05, 3.0, t)
		var yaw := Basis.looking_at(-way.rotated(Vector3.UP, PI * 0.5 * turn))
		var pitch := lerpf(-0.95, 0.0, rise) - 0.10 * sin(clampf((t - 0.40) / 0.4, 0.0, 1.0) * PI) - 0.5 * sink
		var at: Vector3 = spot.call(0.0, lerpf(-6.0, 0.30, rise) - 7.0 * sink, lerpf(8.0, 3.7, go) + 1.5 * turn)
		node.global_transform = Transform3D(yaw * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, 0.05 * sin(t * 5.0) + 0.16 * sin(PI * turn)) * Basis.from_scale(Vector3.ONE * HULL), at)
		if ship.ride and is_instance_valid(f):
			f.position = node.global_transform * DECK
			f.face(v.position)
		if go > 0.0 and go < 1.0:
			_spray(at + way * 4.6 + side * randf_range(-1.0, 1.0) + Vector3(0, 0.3, 0), (Vector3.UP - way * 0.3).normalized(), 3, 7.0, 0.12))

## Um canhão da bateria: clarão, fumo, a bala e o rebentamento no rival.
func _broadside(c, ship: Dictionary, v, n: int) -> void:
	if not is_instance_valid(ship.node):
		return
	var hull: Transform3D = ship.node.global_transform
	var flank := 0.5 if (hull * Vector3(1, 0, 0)).distance_to(v.position) < (hull * Vector3(-1, 0, 0)).distance_to(v.position) else -0.5
	var from: Vector3 = hull * Vector3(flank * 1.16, 0.16, -0.62 + 0.335 * (n * 2 % 5))
	var to: Vector3 = v.chest() + Vector3(randf_range(-0.3, 0.3), randf_range(-0.4, 0.4), randf_range(-0.3, 0.3))
	game.fx.muzzle(from, (to - from).normalized(), Color("ffc870"), 0.16, 8, 1.6)
	game.fx.smoke(from, Color("e8f2f6"), 6, 0.5, 0.9, 1.8, 0.4)
	game.look.beam(from, to, 0.07, Color("ffe6a8"), 0.12)
	game.look.explosion(to, 0.95, Color("ffb45a"))
	v.play("leva_%s" % ["a", "b"][n % 2], 1.3, 0.02)
	game.sound.at("canhao", from, 1.0, 0.86 + 0.05 * n)
	game.shake(0.35)
	c._bite(13.0)
