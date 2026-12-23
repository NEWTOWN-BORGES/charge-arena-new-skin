extends "res://scripts/presentation/cenario.gd"
## BIT na garagem: estuda os ricochetes num holograma, dá o piparote certo na bola e festeja quando os tijolos voam.

const HOLO = preload("res://shaders/cenario_holo.gdshader")
const TOP := Vector3(0.52, 1.05, 0.06)          # o meio do holograma, por cima do projetor
const PATH := [Vector3(0.0, 0, 0.135), Vector3(0.135, 0, 0.03), Vector3(-0.135, 0, -0.05), Vector3(-0.02, 0, -0.115)]
var holo: Node3D
var ball: MeshInstance3D
var trail := ImmediateMesh.new()
var bricks: Array = []
var beam: MeshInstance3D
var turn := 0.0
var shot := 0.0          # 0 = por lançar; 1 = chegou aos tijolos
var on := 0.35

func build() -> void:
	var cyan: Color = fx_color("52dcff")
	var amber: Color = fx_color("ffa23a")
	holo = Node3D.new()
	holo.position = TOP
	add_child(holo)
	var m := ShaderMaterial.new()
	m.shader = HOLO
	m.set_shader_parameter("cor", Vector3(cyan.r, cyan.g, cyan.b))
	m.render_priority = -1
	var globe := SphereMesh.new()
	globe.radius = 0.215
	globe.height = 0.43
	thing(globe, m, TOP)
	var line: StandardMaterial3D = glow(Color(cyan, 0.95))
	var soft: StandardMaterial3D = glow(Color(cyan, 0.30))
	# A arena em miniatura: o chão às quadrículas, as paredes e duas filas de tijolos.
	var plate := BoxMesh.new()
	plate.size = Vector3(0.30, 0.003, 0.30)
	thing(plate, soft, Vector3(0, -0.055, 0), holo)
	for k in 7:
		var bar := BoxMesh.new()
		bar.size = Vector3(0.30, 0.0016, 0.0016)
		thing(bar, line, Vector3(0, -0.053, -0.15 + 0.05 * k), holo)
		var post := BoxMesh.new()
		post.size = Vector3(0.0016, 0.0016, 0.30)
		thing(post, line, Vector3(-0.15 + 0.05 * k, -0.053, 0), holo)
	for s in [-1.0, 1.0]:
		var wall := BoxMesh.new()
		wall.size = Vector3(0.004, 0.05, 0.30)
		thing(wall, glow(Color(cyan, 0.30)), Vector3(0.152 * s, -0.028, 0), holo)
	for i in 5:
		for j in 2:
			var brick := BoxMesh.new()
			brick.size = Vector3(0.050, 0.026, 0.024)
			var node: MeshInstance3D = thing(brick, glow(Color(amber if (i + j) % 2 == 0 else cyan, 0.95), false), Vector3(-0.112 + 0.056 * i, -0.038 + 0.030 * j, -0.130), holo)
			bricks.append([node, node.position, Vector3(randf_range(-0.5, 0.5), randf_range(0.5, 1.1), randf_range(-0.2, 0.6))])
	var orb := SphereMesh.new()
	orb.radius = 0.015
	orb.height = 0.030
	ball = thing(orb, glow(amber.lightened(0.45), false), PATH[0], holo)
	thing(trail, glow(Color(1.0, 0.86, 0.55) if not corrupted else amber, false), Vector3.ZERO, holo)
	# O feixe do projetor.
	var cone := CylinderMesh.new()
	cone.bottom_radius = 0.085
	cone.top_radius = 0.17
	cone.height = 0.26
	cone.cap_top = false
	cone.cap_bottom = false
	beam = thing(cone, glow(Color(cyan, 0.055)), TOP + Vector3(0, -0.20, 0))

func _route(k: float) -> Vector3:
	var far: float = clampf(k, 0.0, 1.0) * (PATH.size() - 1)
	var i: int = mini(int(far), PATH.size() - 2)
	return (PATH[i] as Vector3).lerp(PATH[i + 1], far - i) + Vector3(0, -0.036, 0)

func live(dt: float) -> void:
	parts.mota.position = Vector3(0.80, 0.62 + 0.022 * sin(clock * 1.6), -1.72)
	parts.mota.rotation = Vector3(0.018 * sin(clock * 1.1), 0, 0.016 * sin(clock * 1.35))
	if weight <= 0.001:
		shot = 0.0
	turn += dt * 0.25
	holo.rotation = Vector3(0.34, 0, 0)          # visto de cima, como uma mesa de jogo
	holo.rotate_object_local(Vector3.UP, turn)
	on = move_toward(on, 1.0 if weight > 0.3 else 0.55, dt * 1.5)
	holo.scale = Vector3.ONE * (0.90 + 0.14 * on) * (1.0 + 0.012 * sin(clock * 31.0) * float(fmod(clock, 4.0) < 0.12))
	holo.position.y = TOP.y + 0.008 * sin(clock * 2.0)
	var burst: float = maxf(shot - 1.0, 0.0)
	ball.position = _route(shot) if shot <= 1.0 else _route(1.0) + Vector3(0.1, 0.25, 0.5) * burst
	for item in bricks:
		var node: Node3D = item[0]
		var go: Vector3 = item[2]
		node.position = (item[1] as Vector3) + go * burst * 0.45 - Vector3(0, burst * burst * 0.45, 0)
		node.rotation = go * burst * 9.0
		node.scale = Vector3.ONE * clampf(1.0 - burst * 0.85, 0.001, 1.0)
	# O risco da trajetória, à frente e atrás da bola.
	trail.clear_surfaces()
	if shot < 1.0:
		trail.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 21:
			var a: Vector3 = _route(k / 21.0)
			var b: Vector3 = _route((k + 0.55) / 21.0)
			var side: Vector3 = (b - a).cross(Vector3.UP).normalized() * 0.0036
			trail.surface_set_color(Color(1, 1, 1, 0.35 + 0.65 * float(k / 21.0 < shot)))
			for q in [a - side, a + side, b + side, a - side, b + side, b - side]:
				trail.surface_add_vertex(q)
		trail.surface_end()

func act(p, dt: float, mover, w: float) -> void:
	var t: float = fmod(act_t, 13.0)
	var study: float = span(t, 0.4, 7.0, 0.8) * w
	# Passa a mão pelo holograma e ele roda com ela.
	var swipe: float = sin(t * 2.1)
	var flick: float = span(t, 5.3, 6.1, 0.22)
	var hand: Vector3 = TOP + Vector3(-0.12 + 0.12 * swipe, -0.02 + 0.03 * sin(t * 1.3), 0.25)
	hand = hand.lerp(TOP + Vector3(-0.02, -0.02, 0.13 + 0.10 * absf(sin((t - 5.3) * PI / 0.8))), flick)
	mover.grab_l = at(hand)
	mover.grab_l_w = study
	turn += dt * 1.9 * cos(t * 2.1) * study * (1.0 - flick)
	mover.gaze = at(TOP)
	mover.gaze_w = 0.85 * study
	p.chest = p.chest.lerp(Vector3(-0.10, 0.16 + 0.05 * swipe, -0.03), study)
	p.head.z += 0.10 * sin(t * 1.1) * study
	# A mão direita no queixo, a pensar.
	var think: float = span(t, 1.6, 4.9, 0.6) * w
	if think > 0.0:
		var box: float = mover._tall * 0.075
		mover.grab_r = mover._head.global_transform * Vector3(box * 0.42, -box * 0.25, -box * 1.55)
		mover.grab_r_w = minf(think, GESTURE)
	# O piparote: a bola faz as tabelas e rebenta a parede.
	if t < 5.6:
		shot = 0.0
	else:
		shot = minf(shot + dt * 0.95, 3.0)
	# A festa.
	var joy: float = span(t, 7.2, 10.2, 0.35) * w
	if joy > 0.0:
		var hop: float = absf(sin((t - 7.2) * PI / 0.7))
		p.arm_l = p.arm_l.lerp(Vector3(1.15 + 0.35 * hop, 0.0, 0.62), joy)
		p.arm_r = p.arm_r.lerp(Vector3(1.15 + 0.75 * hop, 0.0, 0.55), joy)
		p.bend_l = lerpf(p.bend_l, 2.05, joy)
		p.bend_r = lerpf(p.bend_r, 2.05 - 0.95 * hop, joy)
		p.at.y += (0.10 * hop - 0.03) * joy
		p.foot_l.y += 0.10 * hop * joy
		p.foot_r.y += 0.10 * hop * joy
		p.sole_l.x -= 0.35 * hop * joy
		p.sole_r.x -= 0.35 * hop * joy
		p.head = p.head.lerp(Vector3(0.14, 0.0, 0.10 * sin(t * 9.0)), joy)
