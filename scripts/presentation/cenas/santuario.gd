extends "res://scripts/presentation/cenario.gd"
## ECLIPSE no santuário: abre a mão e as pedras sobem, os cristais dançam-lhe à volta dos dedos; fecha-a e o céu treme.

const SHARDS := 3
var stones: Array = []
var shards: Array = []
var arcs := ImmediateMesh.new()
var flames: Array = []
var lamp: OmniLight3D
var power := 0.0
var clench := 0.0
var hand := Vector3(0.45, 1.35, 0.35)
var tick := 0.0

func build() -> void:
	for k in 6:
		var stone: Node3D = parts["pedra_%d" % k]
		stones.append([stone, stone.position])
	for k in SHARDS:
		shards.append(parts["estilhaco_%d" % k])
	for s in [-1.0, 1.0]:
		flames.append(flame(Vector3(0.66 * s, 0.76, -0.98), Vector2(0.34, 0.56), "a24dff", "f0c8ff", 4.0 + 3.0 * s))
	thing(arcs, glow(fx_color("c88aff")))
	grains(Vector3(0, 0.9, -0.2), 34, 6.0, Vector3(1.0, 0.8, 1.0), Color(fx_color("c88aff"), 0.70), 0.014, Vector3(0, 1, 0), 0.14, -0.02, true, 25.0)
	lamp = spark_light(Vector3(0.45, 1.4, 0.7), fx_color("b06aff"), 2.6)

func live(dt: float) -> void:
	if weight <= 0.001:
		power = move_toward(power, 0.0, dt)
		clench = move_toward(clench, 0.0, dt * 2.0)
	for k in stones.size():
		var rest: Vector3 = stones[k][1]
		var node: Node3D = stones[k][0]
		var shake: float = 0.010 * clench * sin(clock * 47.0 + k * 2.0)
		node.position = rest + Vector3(0.04 * sin(clock * 0.31 + k * 1.7) + shake, 0.06 * sin(clock * 0.55 + k * 2.1) + 0.16 * power, 0.04 * cos(clock * 0.27 + k))
		node.rotation = Vector3(0.25 * sin(clock * 0.21 + k), clock * (0.10 + 0.05 * (k % 3)) * (1.0 if k % 2 == 0 else -1.0) + 0.9 * power, 0.2 * sin(clock * 0.27 + k * 1.3))
	for k in SHARDS:
		var a: float = clock * lerpf(1.6, 5.5, clench) + TAU * k / SHARDS
		var r: float = lerpf(0.21, 0.13, clench)
		var node: Node3D = shards[k]
		var size: float = _ease(clampf(power * 1.4, 0.0, 1.0))
		node.position = hand + Vector3(cos(a) * r, 0.10 + 0.05 * sin(clock * 1.9 + k * 2.0), sin(a) * r)
		node.rotation = Vector3(0.45 * cos(a), a * 1.3, -0.45 * cos(a))
		node.scale = Vector3.ONE * maxf(size, 0.001)
	for node in flames:
		(node.material_override as ShaderMaterial).set_shader_parameter("forca", 1.0 + 0.55 * power + 0.35 * clench)
	mat.set_shader_parameter("pulso", 0.80 + 0.12 * sin(clock * 1.7) + 0.55 * power * (0.8 + 0.2 * sin(clock * 9.0)) + 0.5 * clench)
	sky.set_shader_parameter("clarao", 0.40 * clench * (0.6 + 0.4 * sin(clock * 37.0)))
	lamp.light_energy = 1.7 * power + 1.5 * clench
	lamp.position = hand + Vector3(0, 0.12, 0.10)
	tick -= dt
	if tick <= 0.0:
		tick = 0.05
		arcs.clear_surfaces()
		if clench > 0.25:
			for k in 3:
				bolt(arcs, hand, (stones[(k * 2 + randi() % 2) % stones.size()][0] as Node3D).position, 0.008, 0.10)

func act(p, dt: float, mover, w: float) -> void:
	var t: float = fmod(act_t, 14.0)
	var call: float = span(t, 1.0, 10.4, 1.4) * w
	power = move_toward(power, call, dt * 0.9)
	clench = move_toward(clench, span(t, 6.6, 8.6, 0.35) * w, dt * 4.0)
	hand = to_local(mover.arm_point(0, global_basis * Vector3(0.42, 0.10 + 0.34 * clench, 0.85), 0.80 + 0.10 * clench))
	mover.grab_l = at(hand)
	mover.grab_l_w = call
	hand = to_local(mover.palm()).lerp(hand, 0.5) if call > 0.5 else to_local(mover.palm())
	mover.gaze = at(hand + Vector3(0, 0.1, 0))
	mover.gaze_w = 0.55 * call * (1.0 - clench)
	p.chest = p.chest.lerp(Vector3(0.07 + 0.06 * clench, 0.10, 0.0), call)
	p.head = p.head.lerp(Vector3(-0.10 - 0.06 * clench, 0.0, 0.0), call * clench)
	p.at.y += 0.012 * sin(clock * 41.0) * clench * w
	# Depois olha em frente, devagar, por cima de quem o vê.
	var stare: float = span(t, 10.8, 13.6, 0.8) * w
	p.head = p.head.lerp(Vector3(-0.06, 0.45 * sin((t - 10.8) * 1.1), 0.0), stare)
	p.chest = p.chest.lerp(Vector3(0.05, 0.12 * sin((t - 10.8) * 1.1), 0.0), stare)
