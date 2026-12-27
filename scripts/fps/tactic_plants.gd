extends RefCounted
## As peças vivas da ESTUFA (tactic_map.gd), feitas em código: folhas, fetos, palmeiras, bananeiras, sebes, flores, catos, pedras,
## lianas, nenúfares, vasos e os bichos (borboletas, pássaros, peixes, rãs, uma tartaruga). Cor nos vértices; nas folhas, o alfa
## diz quanto cada ponta abana ao vento (shaders/tactic_leaf.gdshader).

const GREENS := [Color("4f8f3a"), Color("74ad44"), Color("3c7a3c"), Color("8cc457")]
const TRUNK := Color("9a7650")
const TRUNK_DARK := Color("7a5a3a")
const STONE := Color("c9c2b0")
const CLAY := Color("d8754a")

static func start() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, wa := 0.0, wb := 0.0, wc := 0.0) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	var ink := col.srgb_to_linear()
	st.set_normal(n)
	st.set_color(Color(ink, wa))
	st.add_vertex(a)
	st.set_normal(n)
	st.set_color(Color(ink, wb))
	st.add_vertex(b)
	st.set_normal(n)
	st.set_color(Color(ink, wc))
	st.add_vertex(c)

static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, sway := 0.0) -> void:
	tri(st, a, b, c, col, sway, sway, sway)
	tri(st, a, c, d, col, sway, sway, sway)

static func leaf(st: SurfaceTool, base: Vector3, tip: Vector3, wide: float, col: Color, sway: float) -> void:
	var dir := tip - base
	var side := dir.cross(Vector3.UP)
	if side.length_squared() < 1e-8:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized() * wide * 0.5
	var mid := base + dir * 0.45
	tri(st, base, mid + side, tip, col, sway * 0.2, sway * 0.6, sway)
	tri(st, base, tip, mid - side, col.darkened(0.12), sway * 0.2, sway, sway * 0.6)

static func tube(st: SurfaceTool, from: Vector3, to: Vector3, r0: float, r1: float, sides: int, col: Color, col2: Color, sway := 0.0) -> void:
	var axis := (to - from).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var v := axis.cross(u)
	for k in sides:
		var a := TAU * k / sides
		var b := TAU * (k + 1) / sides
		var p0 := from + (u * cos(a) + v * sin(a)) * r0
		var p1 := from + (u * cos(b) + v * sin(b)) * r0
		var p2 := to + (u * cos(b) + v * sin(b)) * r1
		var p3 := to + (u * cos(a) + v * sin(a)) * r1
		quad(st, p0, p1, p2, p3, col if k % 2 == 0 else col2, sway)

static func _dice(seed_value: int) -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	return dice

## Uma folha de palmeira ou de feto: a haste em arco e os folíolos dos dois lados.
static func frond(st: SurfaceTool, top: Vector3, yaw: float, ln: float, rise: float, drop: float, leaflet: float, steps: int, col: Color, alt: Color, sway: float) -> void:
	var d := Vector3(cos(yaw), 0, sin(yaw))
	var side := Vector3(-d.z, 0, d.x)
	var spine := func(v: float) -> Vector3: return top + d * (ln * v * (1.0 - 0.15 * v)) + Vector3(0, ln * (rise * v - drop * v * v), 0)
	var prev: Vector3 = top
	for i in steps:
		var v := (i + 1.0) / steps
		var q: Vector3 = spine.call(v)
		var w := 0.022 * (1.0 - v * 0.6)
		tri(st, prev - side * w, prev + side * w, q, col.darkened(0.25), sway * v * 0.5, sway * v * 0.5, sway * v)
		var size: float = ln * leaflet * sin(PI * minf(1.0, 0.12 + v * 0.86))
		var fwd: Vector3 = (spine.call(minf(1.0, v + 0.05)) - prev).normalized()
		for s in [-1.0, 1.0]:
			var out: Vector3 = (side * s + fwd * 0.65 + Vector3(0, -0.25, 0)).normalized()
			leaf(st, q, q + out * size, size * 0.36, col if i % 2 == 0 else alt, sway * v)
		prev = q

static func palm(height: float, seed_value: int) -> ArrayMesh:
	var dice := _dice(seed_value)
	var st := start()
	var bend := Vector3(dice.randf_range(-0.4, 0.4), 0, dice.randf_range(-0.4, 0.4))
	var at := Vector3.ZERO
	var n := int(height / 0.42)
	for k in n:
		var t := float(k + 1) / n
		var next := Vector3(bend.x * t * t, height * t, bend.z * t * t)
		tube(st, at, next, 0.19 - 0.06 * t + 0.02, 0.19 - 0.06 * t, 7, TRUNK, TRUNK_DARK)
		at = next
	for k in 9:
		var yaw := TAU * k / 9.0 + dice.randf_range(-0.2, 0.2)
		frond(st, at, yaw, dice.randf_range(1.9, 2.6), dice.randf_range(0.55, 1.0), dice.randf_range(1.0, 1.4), 0.38, 8, GREENS[k % 4], GREENS[(k + 1) % 4], 1.0)
	for k in 3:
		var a := TAU * k / 3.0
		_blob(st, at + Vector3(cos(a) * 0.14, -0.14, sin(a) * 0.14), 0.11, Color("8a6a2e"), 0.1)
	return st.commit()

static func fern(seed_value: int) -> ArrayMesh:
	var dice := _dice(seed_value)
	var st := start()
	for k in 8:
		var yaw := TAU * k / 8.0 + dice.randf_range(-0.3, 0.3)
		frond(st, Vector3(0, 0.04, 0), yaw, dice.randf_range(0.42, 0.68), dice.randf_range(0.9, 1.3), dice.randf_range(1.0, 1.3), 0.24, 6, GREENS[k % 4], GREENS[(k + 2) % 4], 0.6)
	return st.commit()

## Bananeira: folhas grandes e largas.
static func broadleaf(seed_value: int) -> ArrayMesh:
	var dice := _dice(seed_value)
	var st := start()
	tube(st, Vector3.ZERO, Vector3(0, 0.8, 0), 0.11, 0.07, 6, Color("6a8a44"), Color("5a7a38"))
	for k in 7:
		var yaw := TAU * k / 7.0 + dice.randf_range(-0.3, 0.3)
		var d := Vector3(cos(yaw), 0, sin(yaw))
		var side := Vector3(-d.z, 0, d.x)
		var ln := dice.randf_range(1.1, 1.7)
		var rise := dice.randf_range(1.0, 1.5)
		var col: Color = GREENS[k % 4].lightened(0.06)
		var prev := Vector3(0, 0.75, 0)
		var prev_w := 0.03
		for i in 6:
			var v := (i + 1.0) / 6.0
			var p := Vector3(0, 0.75, 0) + d * ln * v + Vector3(0, ln * (rise * v - 1.15 * v * v), 0)
			var w: float = 0.30 * ln * sin(PI * (0.08 + 0.9 * v))
			var fold := Vector3(0, w * 0.25, 0)
			quad(st, prev - side * prev_w + Vector3(0, prev_w * 0.25, 0), prev, p, p - side * w + fold, col, v)
			quad(st, prev, prev + side * prev_w + Vector3(0, prev_w * 0.25, 0), p + side * w + fold, p, col.darkened(0.1), v)
			prev = p
			prev_w = w
	return st.commit()

## Uma bola de folhas (buxo ou copa).
static func bush(seed_value: int, r: float, tone := 0) -> ArrayMesh:
	var dice := _dice(seed_value)
	var st := start()
	var c := Vector3(0, r * 0.8, 0)
	_blob(st, c, r * 0.55, GREENS[tone % 4], 0.0)
	var big := clampf(r * 0.24, 0.13, 0.44)         # as copas grandes têm folhas maiores
	for k in int(150 * r):
		var h := dice.randf_range(-0.3, 1.0)
		var a := dice.randf() * TAU
		var dir := Vector3(cos(a) * sqrt(1.0 - h * h), h, sin(a) * sqrt(1.0 - h * h))
		var p := c + dir * r * dice.randf_range(0.88, 1.08)
		var t := dir.cross(Vector3(dice.randf_range(-1, 1), dice.randf_range(-1, 1), dice.randf_range(-1, 1))).normalized()
		leaf(st, p - t * big * 0.7, p + t * big + dir * big * 0.4, big, GREENS[(k + tone) % 4], 0.45)
	return st.commit()

## Um tufo de folhas de parede (virado para +Z), para as sebes.
static func cluster(seed_value: int) -> ArrayMesh:
	var dice := _dice(seed_value)
	var st := start()
	for k in 24:
		var c := Vector3(dice.randf_range(-0.55, 0.55), dice.randf_range(-0.5, 0.5), dice.randf_range(0.0, 0.16))
		var dir := Vector3(dice.randf_range(-1, 1), dice.randf_range(-1, 0.6), dice.randf_range(0.1, 0.5)).normalized()
		leaf(st, c - dir * 0.11, c + dir * 0.15, 0.16, GREENS[k % 4], 0.35)
	return st.commit()

static func tuft(seed_value: int) -> ArrayMesh:
	var dice := _dice(seed_value)
	var st := start()
	for k in 11:
		var base := Vector3(dice.randf_range(-0.18, 0.18), 0, dice.randf_range(-0.18, 0.18))
		var tip := base + Vector3(dice.randf_range(-0.12, 0.12), dice.randf_range(0.16, 0.38), dice.randf_range(-0.12, 0.12))
		var side := Vector3(tip.z - base.z + 0.02, 0, base.x - tip.x).normalized() * 0.022
		tri(st, base - side, base + side, tip, GREENS[(k % 2) * 2 + 1], 0.0, 0.0, 0.7)
	return st.commit()

static func flowers(seed_value: int, petal: Color) -> ArrayMesh:
	var dice := _dice(seed_value)
	var st := start()
	for k in 6:
		var base := Vector3(dice.randf_range(-0.26, 0.26), 0, dice.randf_range(-0.26, 0.26))
		var top := base + Vector3(dice.randf_range(-0.05, 0.05), dice.randf_range(0.18, 0.40), dice.randf_range(-0.05, 0.05))
		tri(st, base + Vector3(-0.012, 0, 0), base + Vector3(0.012, 0, 0), top, GREENS[0], 0.0, 0.0, 0.5)
		leaf(st, base, base + Vector3(dice.randf_range(-0.14, 0.14), 0.07, dice.randf_range(-0.14, 0.14)), 0.07, GREENS[1], 0.3)
		for p in 5:
			var a := TAU * p / 5.0
			var out := Vector3(cos(a), 0, sin(a))
			var across := Vector3(-out.z, 0, out.x) * 0.035
			var tip := top + out * 0.085 + Vector3(0, 0.025, 0)
			tri(st, top, top + out * 0.05 + across, tip, petal, 0.5, 0.5, 0.5)
			tri(st, top, tip, top + out * 0.05 - across, petal.lightened(0.15), 0.5, 0.5, 0.5)
		_blob(st, top + Vector3(0, 0.02, 0), 0.028, Color("ffd84a"), 0.5)
	return st.commit()

static func cactus(seed_value: int) -> ArrayMesh:
	var dice := _dice(seed_value)
	var st := start()
	var h := dice.randf_range(0.9, 1.5)
	var green := Color("74b466")
	var dark := Color("5f9e54")
	tube(st, Vector3.ZERO, Vector3(0, h, 0), 0.19, 0.17, 10, green, dark)
	tube(st, Vector3(0, h, 0), Vector3(0, h + 0.11, 0), 0.17, 0.02, 10, green, dark)
	for arm in dice.randi_range(1, 2):
		var a := dice.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var y := h * dice.randf_range(0.4, 0.65)
		tube(st, Vector3(0, y, 0) + out * 0.12, Vector3(0, y + 0.05, 0) + out * 0.36, 0.09, 0.09, 8, green, dark)
		tube(st, Vector3(0, y + 0.02, 0) + out * 0.34, Vector3(0, y + 0.45, 0) + out * 0.36, 0.09, 0.06, 8, green, dark)
	for p in 6:
		var a := TAU * p / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		leaf(st, Vector3(0, h + 0.11, 0), Vector3(0, h + 0.17, 0) + out * 0.09, 0.07, Color("ff6fa5"), 0.0)
	return st.commit()

## Uma suculenta: rosetas baixas.
static func succulent(seed_value: int) -> ArrayMesh:
	var dice := _dice(seed_value)
	var st := start()
	var col: Color = [Color("8fb89a"), Color("a7c29a"), Color("7fa6a0")][seed_value % 3]
	for ring in 3:
		var n := 9 - ring * 2
		for k in n:
			var a := TAU * k / n + ring * 0.4 + dice.randf_range(-0.1, 0.1)
			var out := Vector3(cos(a), 0, sin(a))
			var reach := 0.26 - ring * 0.07
			leaf(st, Vector3(0, 0.02 + ring * 0.03, 0), Vector3(0, 0.06 + ring * 0.08, 0) + out * reach, reach * 0.42, col.lerp(Color("c46a7a"), 0.25 if ring == 0 else 0.0), 0.0)
	return st.commit()

static func _blob(st: SurfaceTool, c: Vector3, r: float, col: Color, sway: float) -> void:
	var t := c + Vector3(0, r, 0)
	var b := c - Vector3(0, r, 0)
	var ring: Array = []
	for k in 6:
		var a := TAU * k / 6.0
		ring.append(c + Vector3(cos(a), 0, sin(a)) * r)
	for k in 6:
		tri(st, t, ring[k], ring[(k + 1) % 6], col.lightened(0.1), sway, sway, sway)
		tri(st, b, ring[(k + 1) % 6], ring[k], col.darkened(0.15), sway, sway, sway)

static func rock(seed_value: int) -> ArrayMesh:
	var dice := _dice(seed_value)
	var st := start()
	var t := (1.0 + sqrt(5.0)) / 2.0
	var base: Array = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var pts: Array = []
	for p in base:
		var q: Vector3 = (p as Vector3).normalized() * dice.randf_range(0.7, 1.15) * 0.5
		q.y = q.y * 0.7 if q.y > 0.0 else q.y * 0.25
		pts.append(q + Vector3(0, 0.12, 0))
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for f in faces:
		var col := STONE.darkened(dice.randf() * 0.18)
		if (pts[f[0]].y + pts[f[1]].y + pts[f[2]].y) > 0.75 and dice.randf() < 0.6:
			col = Color("8aa862")          # musgo no cimo
		tri(st, pts[f[0]], pts[f[1]], pts[f[2]], col)
	return st.commit()

## Uma liana a cair (do ponto de cima para baixo).
static func vine(seed_value: int) -> ArrayMesh:
	var dice := _dice(seed_value)
	var st := start()
	var at := Vector3.ZERO
	var long := dice.randi_range(14, 22)
	for k in long:
		var next := at + Vector3(dice.randf_range(-0.05, 0.05), -0.095, dice.randf_range(-0.03, 0.03))
		var w := 0.012
		var sway := float(k) / long
		tri(st, at + Vector3(-w, 0, 0), at + Vector3(w, 0, 0), next, GREENS[2].darkened(0.2), sway, sway, sway)
		var side := 1.0 if k % 2 == 0 else -1.0
		leaf(st, next, next + Vector3(side * dice.randf_range(0.07, 0.15), dice.randf_range(-0.09, 0.0), dice.randf_range(0.02, 0.1)), 0.10, GREENS[k % 4], sway)
		at = next
	return st.commit()

static func lily(seed_value: int, bloom: bool) -> ArrayMesh:
	var dice := _dice(seed_value)
	var st := start()
	var turn := dice.randf() * TAU
	for k in 10:
		var a := turn + TAU * k / 11.0
		var b := turn + TAU * (k + 1) / 11.0
		tri(st, Vector3.ZERO, Vector3(cos(a), 0, sin(a)) * 0.3, Vector3(cos(b), 0, sin(b)) * 0.3, Color("5f9a48") if k % 2 == 0 else Color("6fa852"))
	if bloom:
		for p in 8:
			var a := TAU * p / 8.0
			leaf(st, Vector3(0, 0.02, 0), Vector3(cos(a) * 0.13, 0.09, sin(a) * 0.13), 0.07, Color("ff9ac2"), 0.0)
		_blob(st, Vector3(0, 0.05, 0), 0.035, Color("ffd84a"), 0.0)
	return st.commit()

static func pot(seed_value: int) -> ArrayMesh:
	var dice := _dice(seed_value)
	var st := start()
	var col := CLAY.darkened(dice.randf() * 0.14)
	tube(st, Vector3.ZERO, Vector3(0, 0.42, 0), 0.17, 0.25, 10, col, col.darkened(0.06))
	tube(st, Vector3(0, 0.40, 0), Vector3(0, 0.48, 0), 0.28, 0.28, 10, col.lightened(0.08), col)
	for k in 10:
		var a := TAU * k / 10.0
		var b := TAU * (k + 1) / 10.0
		tri(st, Vector3(0, 0.45, 0), Vector3(cos(a) * 0.26, 0.45, sin(a) * 0.26), Vector3(cos(b) * 0.26, 0.45, sin(b) * 0.26), Color("5a3d29"))
	return st.commit()

static func frog() -> ArrayMesh:
	var st := start()
	_blob(st, Vector3(0, 0.07, 0), 0.10, Color("6cc24a"), 0.0)
	_blob(st, Vector3(0, 0.12, -0.07), 0.065, Color("7fd35a"), 0.0)
	for s in [-1.0, 1.0]:
		_blob(st, Vector3(s * 0.04, 0.18, -0.09), 0.028, Color("fff2a8"), 0.0)
		_blob(st, Vector3(s * 0.04, 0.19, -0.112), 0.012, Color("1c2416"), 0.0)
		_blob(st, Vector3(s * 0.11, 0.035, 0.03), 0.045, Color("5aa83e"), 0.0)
	return st.commit()

static func turtle() -> ArrayMesh:
	var st := start()
	for k in 10:
		var a := TAU * k / 10.0
		var b := TAU * (k + 1) / 10.0
		var mid_a := Vector3(cos(a) * 0.24, 0.20, sin(a) * 0.3)
		var mid_b := Vector3(cos(b) * 0.24, 0.20, sin(b) * 0.3)
		tri(st, Vector3(0, 0.30, 0), mid_a, mid_b, Color("8a7a3c") if k % 2 == 0 else Color("9d8c48"))
		quad(st, Vector3(cos(a) * 0.3, 0.09, sin(a) * 0.38), mid_a, mid_b, Vector3(cos(b) * 0.3, 0.09, sin(b) * 0.38), Color("6e5f2e"))
	_blob(st, Vector3(0, 0.15, -0.42), 0.10, Color("7fae58"), 0.0)
	for s in [-1.0, 1.0]:
		_blob(st, Vector3(s * 0.25, 0.06, -0.2), 0.08, Color("7fae58"), 0.0)
		_blob(st, Vector3(s * 0.25, 0.06, 0.24), 0.08, Color("7fae58"), 0.0)
		_blob(st, Vector3(s * 0.045, 0.19, -0.5), 0.015, Color("1c2416"), 0.0)
	return st.commit()

# ---- os bichos que se mexem (shaders/tactic_fauna.gdshader): x é a distância ao corpo (bate as asas)

static func butterfly(col: Color) -> ArrayMesh:
	var st := start()
	for s in [-1.0, 1.0]:
		quad(st, Vector3(0, 0, -0.02), Vector3(s * 0.10, 0, -0.085), Vector3(s * 0.13, 0, -0.005), Vector3(0, 0, 0.012), col)
		quad(st, Vector3(0, 0, 0.012), Vector3(s * 0.085, 0, 0.012), Vector3(s * 0.065, 0, 0.078), Vector3(0, 0, 0.032), col.darkened(0.12))
		tri(st, Vector3(s * 0.06, 0.002, -0.045), Vector3(s * 0.095, 0.002, -0.06), Vector3(s * 0.085, 0.002, -0.02), Color.WHITE)
	quad(st, Vector3(-0.008, 0.004, -0.045), Vector3(0.008, 0.004, -0.045), Vector3(0.008, 0.004, 0.06), Vector3(-0.008, 0.004, 0.06), Color("2b2430"))
	return st.commit()

static func bird(col: Color) -> ArrayMesh:
	var st := start()
	var nose := Vector3(0, 0, -0.18)
	var tail := Vector3(0, 0.01, 0.12)
	for side in [Vector3(0.05, 0, 0), Vector3(-0.05, 0, 0), Vector3(0, 0.055, 0), Vector3(0, -0.05, 0)]:
		var next: Vector3 = Vector3(-side.y, side.x, 0)
		tri(st, nose, side, next, col)
		tri(st, tail, next, side, col.darkened(0.15))
	tri(st, tail, Vector3(0.07, 0.02, 0.24), Vector3(-0.07, 0.02, 0.24), col.darkened(0.2))
	tri(st, nose, Vector3(0.012, -0.01, -0.21), Vector3(-0.012, -0.01, -0.21), Color("ffb63a"))
	for s in [-1.0, 1.0]:
		tri(st, Vector3(s * 0.03, 0.02, -0.07), Vector3(s * 0.38, 0.02, 0.03), Vector3(s * 0.03, 0.02, 0.07), col.lightened(0.12))
	return st.commit()

static func fish(col: Color) -> ArrayMesh:
	var st := start()
	var nose := Vector3(0, 0, -0.17)
	var tail := Vector3(0, 0, 0.11)
	for s in [-1.0, 1.0]:
		tri(st, nose, Vector3(s * 0.055, 0, -0.03), tail, col if s > 0 else col.darkened(0.08))
		tri(st, nose, tail, Vector3(0, 0.035, -0.02), col.lightened(0.1))
	tri(st, tail, Vector3(0.07, 0, 0.20), Vector3(-0.07, 0, 0.20), Color.WHITE.lerp(col, 0.35))
	_blob(st, Vector3(0, 0.025, -0.05), 0.03, Color.WHITE, 0.0)
	return st.commit()

static func mote() -> ArrayMesh:
	var st := start()
	quad(st, Vector3(-0.014, 0, 0), Vector3(0, 0.014, 0), Vector3(0.014, 0, 0), Vector3(0, -0.014, 0), Color("fff6c8"))
	return st.commit()
