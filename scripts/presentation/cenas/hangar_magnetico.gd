extends "res://scripts/presentation/cenario.gd"
## MAGNUS debaixo do grande íman: levanta a mão e a sucata sobe e gira-lhe à volta; fecha-a e tudo se amassa numa bola.

const COUNT := 7
var junk: Array = []
var lift := 0.0
var crush := 0.0
var angle := 0.0
var rings: Array = []
var arcs := ImmediateMesh.new()
var lamp: OmniLight3D
var tick := 0.0
var core := Vector3(0.62, 1.5, 0.55)

func build() -> void:
	for k in COUNT:
		var node: Node3D = parts["sucata_%d" % k]
		junk.append({"node": node, "rest": node.position, "now": node.position, "drop": 0.0, "spin": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)), "turn": Vector3.ZERO})
	# As linhas do campo, a descer das pontas do íman.
	for k in 4:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.985
		ring.outer_radius = 1.0
		ring.rings = 48
		ring.ring_segments = 6
		rings.append(thing(ring, glow(Color(fx_color("a874ff"), 0.0)), Vector3(0, 1.0, 0)))
	thing(arcs, glow(fx_color("c9a0ff")))
	grains(Vector3(0, 1.0, 0.0), 26, 5.0, Vector3(1.0, 0.8, 0.8), Color(fx_color("b48aff"), 0.55), 0.013, Vector3(0, 1, 0), 0.18, -0.03, true, 25.0)
	lamp = spark_light(Vector3(0, 2.1, 0.4), fx_color("a06aff"), 3.6)

func live(dt: float) -> void:
	if weight <= 0.001:
		lift = move_toward(lift, 0.0, dt * 1.4)
		crush = move_toward(crush, 0.0, dt * 3.0)
	angle += dt * lerpf(0.55, 2.6, crush)
	for k in COUNT:
		var one: Dictionary = junk[k]
		var mine: float = _ease(clampf(lift * 1.5 - 0.07 * k, 0.0, 1.0))          # sobem umas atrás das outras
		var a: float = angle + TAU * k / COUNT
		var orbit := Vector3(cos(a) * 0.70, 1.02 + 0.46 * sin(a * 2.0 + k) + 0.05 * sin(clock * 1.7 + k), sin(a) * 0.62)
		var ball: Vector3 = core + Vector3(cos(a * 1.9 + k * 2.0), sin(a * 2.3 + k), sin(a * 1.4 + k * 1.3)) * 0.085
		var goal: Vector3 = (one.rest as Vector3).lerp(orbit.lerp(ball, _ease(crush)), mine)
		if mine < 0.02 and one.now.y > one.rest.y + 0.01:          # largou-as: caem e ressaltam
			one.drop -= 9.8 * dt
			one.now.y += one.drop * dt
			if one.now.y < one.rest.y:
				one.now.y = one.rest.y
				one.drop = -one.drop * 0.28 if one.drop < -1.2 else 0.0
			one.now.x = lerpf(one.now.x, one.rest.x, minf(dt * 5.0, 1.0))
			one.now.z = lerpf(one.now.z, one.rest.z, minf(dt * 5.0, 1.0))
		else:
			one.drop = 0.0
			one.now = (one.now as Vector3).lerp(goal, minf(dt * 9.0, 1.0))
		if mine < 0.02:          # no chão, volta a ficar deitada como estava
			one.turn = (one.turn as Vector3).lerp(Vector3.ZERO, minf(dt * 7.0, 1.0))
		else:
			one.turn = (one.turn as Vector3) + (one.spin as Vector3) * dt * 1.4
		var node: Node3D = one.node
		node.position = one.now
		node.rotation = one.turn
	for k in rings.size():
		var u: float = fposmod(clock * 0.45 + k / float(rings.size()), 1.0)
		var ring: MeshInstance3D = rings[k]
		ring.position = Vector3(0, lerpf(2.10, 0.02, u), lerpf(-1.2, 0.0, u))
		ring.scale = Vector3(1, 0.5, 1) * lerpf(0.35, 0.86, u)
		(ring.material_override as StandardMaterial3D).albedo_color.a = 0.55 * sin(PI * u) * lift
	mat.set_shader_parameter("pulso", 0.85 + 0.55 * lift + 0.10 * sin(clock * 13.0) * lift)
	lamp.light_energy = 2.0 * lift + 1.4 * crush
	tick -= dt
	if tick <= 0.0:
		tick = 0.05
		arcs.clear_surfaces()
		if lift > 0.5 and (crush > 0.2 or randf() < 0.35):
			for k in 1 + int(crush > 0.2) * 2:
				bolt(arcs, Vector3(0.53 if k % 2 == 0 else -0.53, 2.06, -1.75), (junk[randi() % COUNT].node as Node3D).position, 0.008, 0.10)

func act(p, dt: float, mover, w: float) -> void:
	var t: float = fmod(act_t, 14.0)
	var call: float = span(t, 1.2, 9.2, 0.9) * w
	lift = move_toward(lift, float(t > 1.8 and t < 9.0) * w, dt * 0.75) if t < 9.0 else move_toward(lift, 0.0, dt * 8.0)
	crush = move_toward(crush, span(t, 6.2, 9.0, 0.5) * w, dt * 3.0)
	core = to_local(mover.arm_point(0, global_basis * Vector3(0.10, 0.42, 1.0), 1.12))
	if call > 0.0:
		var open: Vector3 = Vector3(0.42, 0.30 + 0.05 * sin(t * 2.0), 0.90).lerp(Vector3(0.22, 0.34, 1.0), crush)
		mover.grab_l = mover.arm_point(0, global_basis * open, lerpf(0.86, 0.80, crush))
		mover.grab_l_w = call
		p.chest = p.chest.lerp(Vector3(0.06, 0.12 + 0.06 * sin(t * 1.1), 0.0), call)
		p.head = p.head.lerp(Vector3(-0.04, 0.30, 0.05), call)
		p.at.y += (0.008 * sin(clock * 47.0) * crush - 0.03) * call
	# Largou tudo: ri-se, de ombros a abanar.
	var laugh: float = span(t, 9.8, 13.0, 0.5) * w
	if laugh > 0.0:
		p.chest = p.chest.lerp(Vector3(0.12 + 0.035 * sin(t * 15.0), 0.0, 0.0), laugh)
		p.head = p.head.lerp(Vector3(0.26 + 0.05 * sin(t * 15.0), 0.0, 0.06), laugh)
		p.arm_l = p.arm_l.lerp(Vector3(-0.10, 0.2, 0.55), laugh)
		p.arm_r = p.arm_r.lerp(Vector3(-0.10, 0.2, 0.55), laugh)
		p.bend_l = lerpf(p.bend_l, 1.0, laugh)
		p.bend_r = lerpf(p.bend_r, 1.0, laugh)
