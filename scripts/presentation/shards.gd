extends Node3D
## O que não pesa à volta do ECLIPSE novo: dez lâminas de obsidiana que flutuam atrás dos ombros dele, sem nada que as
## segure, ao longo de um anel de luz. Com a arma feita afastam-se, em guarda.
##
## Quando ele chama a SINGULARIDADE repartem-se pelo anel todo e fazem uma coroa negra a girar, enquanto o vazio lhe
## cresce por cima da garra. Com ela aberta, já não a tem na mão, e a coroa aperta-se com tudo o que ele puxa. No fim o
## núcleo larga a onda de choque, e as lâminas vão na frente dela, de pé como barbatanas, a varrer a arena toda; às
## costas dele voltam a formar-se uma a uma.

enum { REST, CALLED, THROWN }
const VOID := "9b5cff"                    # a cor da anomalia do mapa: a singularidade dele é a mesma
const BLOOD := "ff2447"                   # a do ECLIPSE RUBRO, o fim da corrupção
const RUBRO := 16
const SPAN := 1.08                        # do meio do robô à ponta das lâminas, vista de perto (para o enquadrar no hangar)
const GUARD := 0.035                      # quanto as lâminas se afastam com a arma feita (m)
const OUT := [0.0, 0.13, -0.09]           # e em cada ponto da ultimate: abre-se a chamar, aperta-se a puxar
const SPIN := [0.0, 3.4, 9.0]             # a coroa a girar (radianos por segundo)
const HELD := [1.0, 1.5, 0.0]             # o tamanho do vazio na garra
var stage: int = REST
var axis := Vector3.BACK
var blades: Array = []                    # [nó, ângulo no anel em repouso, na coroa, distância da raiz ao meio]
var gone := -1.0                          # há quanto tempo foram com a onda (-1: estão todas com ele)
var crown := 0.0                          # 0 = asas, 1 = a coroa toda
var turned := 0.0
var out := 0.0
var held := 1.0
var _rest := Vector3.ZERO
var _trail := 0.0
var _speed := 0.0
var _clock := 0.0
var _seen := Vector3.INF

func setup(values: Array) -> void:
	axis = Vector3(values[0], values[1], values[2]).normalized()
	_trail = float(values[3])
	_rest = position

func hold(blade: Node3D, values: Array) -> void:
	blades.append([blade, float(values[0]), float(values[1]), float(values[2])])

func _process(dt: float) -> void:
	_clock += dt
	var on: bool = stage != REST
	crown = lerpf(crown, 1.0 if on else 0.0, 1.0 - exp(-dt * (5.0 if on else 2.6)))
	out = lerpf(out, GUARD * float(get_parent().get_meta("deploy", 1.0)) + float(OUT[stage]), 1.0 - exp(-dt * (2.0 if stage == THROWN else 5.0)))
	if gone >= 0.0:
		gone += dt
		if gone > 1.7:
			gone = -1.0
	if on:
		_speed = lerpf(_speed, SPIN[stage], 1.0 - exp(-dt * 4.0))
		turned = fposmod(turned + _speed * dt, TAU)
	elif turned > 0.0:      # acaba a volta e para no sítio
		_speed = maxf(_speed * exp(-dt * 1.6), 0.8)
		turned += minf(_speed, (TAU - turned) * 3.0 + 0.05) * dt
		if turned >= TAU - 0.004:
			turned = 0.0
			_speed = 0.0
	basis = Basis(axis, turned)
	for i in blades.size():
		var shift: float = lerpf(0.0, blades[i][2] - blades[i][1], crown) + 0.022 * sin(_clock * 0.9 + 1.9 * i) * (1.0 - crown)
		var at: float = blades[i][1] + shift
		var blade: Node3D = blades[i][0]
		var back: float = clampf((gone - 0.55 - 0.07 * i) / 0.35, 0.0, 1.0) if gone >= 0.0 else 1.0
		blade.visible = back > 0.0
		blade.basis = Basis(axis, shift).scaled(Vector3.ONE * maxf(back * (2.0 - back), 0.01))
		blade.position = Vector3(cos(at), sin(at), 0.0) * (out + 0.012 * sin(_clock * 1.3 + 1.3 * i))
	_drift(dt)
	var orb: Node3D = _orb()
	if orb != null:
		held = lerpf(held, HELD[stage], 1.0 - exp(-dt * (14.0 if stage == THROWN else 4.0)))
		orb.visible = held > 0.03
		orb.scale = Vector3.ONE * maxf(held, 0.03)

## Atrasa-se um pouco quando ele se mexe, como quem não está preso.
func _drift(dt: float) -> void:
	var home: Transform3D = (get_parent() as Node3D).global_transform
	var goal: Vector3 = home * _rest
	_seen = _seen.lerp(goal, 1.0 - exp(-dt * 11.0)) if _seen.is_finite() else goal
	position = _rest + (home.affine_inverse() * _seen - _rest).limit_length(_trail)
	_seen = home * position

func _orb() -> Node3D:
	return get_parent().get_node_or_null("Arm/UpperL/ForeL/HandL/ROrb") as Node3D

static func of(robot: Node) -> Node:
	if robot == null or not is_instance_valid(robot):
		return null
	return robot.find_child("RWheel", true, false)

## A onda de choque sai: as lâminas vão na frente dela, em coroa, a `speed` metros por segundo durante `life` segundos.
static func ride(view, robot: Node, at: Vector3, speed: float, life: float, size: float) -> void:
	var wheel := of(robot)
	if wheel == null or not wheel.has_method("_drift"):
		return
	wheel.gone = 0.0
	for i in wheel.blades.size():
		var blade: Array = wheel.blades[i]
		var mesh: MeshInstance3D = blade[0].get_node_or_null("Robot_paint")
		if mesh == null or view.effects.size() + 1 >= view.effect_limit:
			break
		var way: float = TAU * (i + 0.5) / wheel.blades.size()
		var away := Vector3(cos(way), 0, sin(way))
		var across := Vector3.UP.cross(away)
		var lean := (away * 0.62 + Vector3.UP * 0.78).normalized()
		var fin := Node3D.new()
		view.add_child(fin)
		fin.transform = Transform3D(Basis(lean, across.cross(lean), across).scaled(Vector3.ONE * size), at + away * 0.6)
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		copy.material_override = mesh.material_override
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fin.add_child(copy)
		var flat := Basis(wheel.axis, -blade[1])           # deitada ao longo do X, com a raiz na origem
		copy.transform = Transform3D(flat, flat * (mesh.position - Vector3(cos(blade[1]), sin(blade[1]), 0.0) * blade[3]))
		view.effects.append({"node": fin, "v": away * speed, "ttl": life, "life": life, "gravity": false, "base": fin.scale, "keep": true, "energy": []})

## A cor do vazio deste robô: violeta no ECLIPSE, sangue no RUBRO.
static func tone_of(robot: Node) -> Color:
	return Color(BLOOD if robot != null and is_instance_valid(robot) and int(robot.get_meta("robot_skin", 0)) == RUBRO else VOID)

static func stage_of(robot: Node) -> int:
	var wheel := of(robot)
	return wheel.stage if wheel != null else REST

## Em que ponto está a ultimate do robô, se ele for o ECLIPSE novo.
static func summon(robot: Node, now: int) -> void:
	var wheel := of(robot)
	if wheel == null or not wheel.has_method("_drift") or wheel.stage == now:
		return
	wheel.stage = now
	var orbit: Node = robot.find_child("ROrbit", true, false)
	if now == CALLED and orbit != null:
		orbit.whirl(8.0, 1.6)
