extends Node3D
## A ÂNCORA do GANCHO (a ultimate PILHAGEM, nos dois modos): o braço-canhão transforma-se na
## âncora de um navio de guerra (a pista "anchor" do rig, art/robots/rigs.json), ela voa presa à
## amarra até ao alvo, crava-se, e o molinete puxa-a de volta com o que apanhou; já no braço,
## volta a ser canhão. Quem a usa diz onde é o alvo e o que acontece ao cravar-se e ao chegar.
##
## O que voa é uma cópia do cano ("Gun", com todas as peças da âncora penduradas nele) ou, no GANCHO
## novo, só da âncora que saiu dele ("flyer" do rig); o original fica escondido até a âncora voltar.
## A amarra é uma corrente de elos (MultiMesh) do escovém do antebraço ao arganéu da âncora: bamba a
## ir, esticada a vir.

const Robots = preload("res://scripts/presentation/robots.gd")

const LINK := 0.11           # comprimento de um elo
const MAX_LINKS := 900
const FLIGHT_GROW := 2.7     # a âncora do GANCHO novo cresce a voar: no alvo tem dois metros e meio

var body: Node3D
var form_time := 0.7         # canhão → âncora
var out_time := 0.6          # o voo até ao alvo
var hold_time := 0.25        # cravada
var back_time := 1.0         # puxada de volta
var unform_time := 0.6       # âncora → canhão
var target := Vector3.ZERO
var on_hook: Callable        # cravou-se (uma vez)
var on_back: Callable        # chegou ao braço (uma vez)
var carried: Array = []      # nós que vêm presos à âncora (os tijolos do Castle Siege)
var chain := false           # a amarra (desligada: a âncora voa solta)

var phase := "form"          # form, wait, out, hold, back, unform
var _t := 0.0
var _fire_at := -1.0         # dispara sozinha quando acabar de se formar (jogo original)
var _gun: Node3D             # o que voa
var _size := Vector3.ONE     # e o tamanho a que cresceu
var _big := false            # a âncora grande, de corrente dourada (o GANCHO novo)
var _grown := 1.0            # quanto cresceu a voar, neste instante
var _hawse: Node3D
var _flyer: Node3D
var _ring: Node3D
var _start := Transform3D()
var _aim := Basis()
var _crown := 0.9            # do pivô do cano à ponta da coroa (m, já com a haste esticada)
var _chain: MultiMeshInstance3D
var _carry_offsets: Array = []

## Tem o braço que se faz âncora (o GANCHO)?
static func supports(b: Node3D) -> bool:
	return b != null and is_instance_valid(b) and b.has_meta("anchor") and b.has_meta("rig_hawse") \
		and b.get_node_or_null("Gun") != null and not bool(b.get_meta("anchor_busy", false))

## Começa a transformar o braço de `b` (em `form` segundos). `world`: onde vivem a âncora que voa
## e a amarra (fica no sítio quando o robô se mexe).
func start(world: Node, b: Node3D, form: float = 0.7) -> void:
	name = "Ancora"
	body = b
	form_time = maxf(form, 0.05)
	b.set_meta("anchor_busy", true)
	world.add_child(self)

## Lança a âncora a `point` (se ainda se está a formar, lança-a mal acabe).
func fire(point: Vector3, out_s: float, hold_s: float, back_s: float, hooked: Callable = Callable(), returned: Callable = Callable()) -> void:
	target = point
	out_time = maxf(out_s, 0.1)
	hold_time = maxf(hold_s, 0.0)
	back_time = maxf(back_s, 0.1)
	on_hook = hooked
	on_back = returned
	if phase == "form" and _t < form_time:
		_fire_at = 0.0     # mal acabe de se formar
	else:
		_launch()

## Junta `node` à âncora: vem com ela na volta, à mesma distância da coroa.
func carry(node: Node3D) -> void:
	if _flyer == null or node == null:
		return
	carried.append(node)
	_carry_offsets.append(node.global_position - _tip())

func _ready() -> void:
	_gun = body.get_node_or_null(String(body.get_meta("rig_flyer", "Gun")))
	_hawse = body.get_node_or_null(String(body.get_meta("rig_hawse")))
	# Do pivô do cano à ponta da coroa: a âncora crava-se aí.
	_crown = float(body.get_meta("rig_crown", 0.35))
	_big = body.has_meta("rig_flyer")
	var link_size: float = LINK * (1.5 if _big else 1.0)
	_chain = MultiMeshInstance3D.new()
	_chain.name = "Amarra"
	_chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var link := TorusMesh.new()
	link.inner_radius = link_size * 0.2
	link.outer_radius = link_size * 0.36
	link.rings = 8
	link.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.93, 0.7, 0.32) if _big else Color(0.2, 0.18, 0.17)
	if _big:
		mat.emission_enabled = true      # vê-se bem sobre o chão escuro
		mat.emission = Color(0.55, 0.34, 0.08)
	mat.metallic = 0.8
	mat.roughness = 0.38
	link.material = mat
	mm.mesh = link
	mm.instance_count = MAX_LINKS
	mm.visible_instance_count = 0
	_chain.multimesh = mm
	_chain.custom_aabb = AABB(Vector3(-120, -40, -120), Vector3(240, 80, 240))      # nasce vazia: sem isto não se via no primeiro instante
	add_child(_chain)

func _process(dt: float) -> void:
	if body == null or not is_instance_valid(body):
		_finish()
		return
	_t += dt
	match phase:
		"form":
			body.set_meta("anchor", _ease(_t / form_time))
			if _t >= form_time:
				body.set_meta("anchor", 1.0)
				if _fire_at >= 0.0:
					_launch()
				else:
					phase = "wait"
		"out":
			var x: float = clampf(_t / out_time, 0.0, 1.0)
			_place(x, 0.12 + 0.1 * (1.0 - x))
			if x >= 1.0:
				phase = "hold"
				_t = 0.0
				if on_hook.is_valid():
					on_hook.call()
		"hold":
			_place(1.0, 0.0)
			if _t >= hold_time:
				phase = "back"
				_t = 0.0
		"back":
			var x: float = _ease(clampf(_t / back_time, 0.0, 1.0))
			_place(1.0 - x, 0.0)
			for i in carried.size():
				var n = carried[i]
				if n != null and is_instance_valid(n):
					(n as Node3D).global_position = _tip() + (_carry_offsets[i] as Vector3) * (1.0 - 0.6 * x)
			if _t >= back_time:
				_dock()
		"unform":
			body.set_meta("anchor", 1.0 - _ease(_t / unform_time))
			if _t >= unform_time:
				body.set_meta("anchor", 0.0)
				_finish()
	if chain:
		_draw_chain()

func _launch() -> void:
	if _gun == null:
		_finish()
		return
	_flyer = _gun.duplicate() as Node3D
	_flyer.name = "AncoraAVoar"
	add_child(_flyer)
	_flyer.global_transform = _gun.global_transform
	_ring = _flyer.find_child("Ring", true, false) as Node3D
	var flash: Node3D = _flyer.get_node_or_null("Flash")
	if flash != null:
		flash.visible = false
	_gun.visible = false
	_start = _gun.global_transform
	if _big:
		_size = _start.basis.get_scale()
	_start.basis = _start.basis.orthonormalized()
	# A âncora vai de coroa para a frente: a haste aponta para o alvo.
	var axis: Vector3 = (_gun.global_transform.basis * (body.get_meta("rig_axis_local", Vector3(0, 0, -1)) as Vector3)).normalized()
	var to: Vector3 = (target - _start.origin)
	if to.length() > 0.01:
		var turn := Quaternion(axis, to.normalized())
		_aim = Basis(turn) * _start.basis
	else:
		_aim = _start.basis
	phase = "out"
	_t = 0.0

## A âncora a `x` do caminho (0 = no braço, 1 = cravada no alvo), num arco de altura `arc`
## (fração da distância).
func _place(x: float, arc: float) -> void:
	if _flyer == null:
		return
	var home: Transform3D = _gun.global_transform if _gun != null and is_instance_valid(_gun) else _start
	home.basis = home.basis.orthonormalized()
	var dir: Vector3 = (_aim * (body.get_meta("rig_axis_local", Vector3(0, 0, -1)) as Vector3)).normalized()
	_grown = lerpf(1.0, FLIGHT_GROW, smoothstep(0.0, 0.5, x)) if _big else 1.0
	var end: Vector3 = target - dir * _crown * _grown
	var p: Vector3 = home.origin.lerp(end, x)
	p.y += sin(PI * x) * home.origin.distance_to(end) * arc
	var basis: Basis = home.basis.slerp(_aim, clampf(x * 4.0, 0.0, 1.0)) if phase == "out" else _aim.slerp(home.basis, clampf((1.0 - x) * 4.0 - 3.0, 0.0, 1.0))
	_flyer.global_transform = Transform3D(basis.orthonormalized().scaled(_size * _grown), p)

func _tip() -> Vector3:
	if _flyer == null:
		return target
	var dir: Vector3 = (_flyer.global_transform.basis * (body.get_meta("rig_axis_local", Vector3(0, 0, -1)) as Vector3)).normalized()
	return _flyer.global_position + dir * _crown * _grown

func _dock() -> void:
	for n in carried:
		if n != null and is_instance_valid(n):
			(n as Node3D).visible = false
	if _flyer != null:
		_flyer.queue_free()
		_flyer = null
	if _gun != null and is_instance_valid(_gun):
		_gun.visible = true
	if on_back.is_valid():
		on_back.call()
	phase = "unform"
	_t = 0.0

func _finish() -> void:
	if _flyer != null and is_instance_valid(_flyer):
		_flyer.queue_free()
	if _gun != null and is_instance_valid(_gun):
		_gun.visible = true
	if body != null and is_instance_valid(body):
		body.set_meta("anchor_busy", false)
		if phase != "unform":
			body.set_meta("anchor", 0.0)
	queue_free()

## A amarra: do escovém ao arganéu, em elos alternados; bamba (com barriga) a ir e esticada a vir.
func _draw_chain() -> void:
	var mm: MultiMesh = _chain.multimesh
	if _flyer == null or _hawse == null or not is_instance_valid(_hawse):
		mm.visible_instance_count = 0
		return
	var a: Vector3 = _hawse.global_position
	var b: Vector3 = _ring.global_position if _ring != null else _flyer.global_position
	var d: float = a.distance_to(b)
	var n: int = clampi(int(d / (LINK * (1.5 if _big else 1.0) * 0.78)), 1, MAX_LINKS)
	var slack: float = 0.0
	if phase == "out":
		slack = 0.05 if _big else 0.14
	elif phase == "hold":
		slack = 0.02 if _big else 0.06
	var sag := Vector3(0, -d * slack, 0)
	var inv := global_transform.affine_inverse()
	var prev: Vector3 = a
	for i in n:
		var u: float = (i + 1.0) / n
		var q: Vector3 = a.lerp(b, u) + sag * 4.0 * u * (1.0 - u)
		var along: Vector3 = (q - prev)
		if along.length() < 0.0001:
			along = b - a
		var f: Vector3 = along.normalized()
		var side: Vector3 = f.cross(Vector3.UP)
		if side.length() < 0.01:
			side = f.cross(Vector3.RIGHT)
		side = side.normalized()
		if i % 2 == 1:
			side = f.cross(side).normalized()
		var up: Vector3 = side.cross(f).normalized()
		# O toro fica no plano XZ: o eixo Y é a normal do elo; esticado ao longo da corrente.
		var basis := Basis(f * 1.55, side, up * 1.0)
		var mid: Vector3 = prev.lerp(q, 0.5)
		mm.set_instance_transform(i, inv * Transform3D(basis, mid))
		prev = q
	mm.visible_instance_count = n

static func _ease(x: float) -> float:
	var c: float = clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)
