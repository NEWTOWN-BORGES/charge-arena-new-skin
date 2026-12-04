extends RefCounted
## Intelligence is sampled from the carrier's own field of view, in physics ticks.
## Only the last confirmed position survives loss of visual contact.
const HALF := Vector2(90, 65)
const FLOOR_Y := [-5.5, 0.0, 5.5]
const FLOORS := ["SUBTERRÂNEO", "PRINCIPAL", "SUPERIOR"]
const PLAN_SIZE := Vector2i(360, 260)
const PAPER := Color("10252b")
const WALL := Color("52686b")
const LANE := Color("253c42")
const SIGNAL := Color("ffcb5b")

var plans: Array[ImageTexture] = []
var contacts := {}
var path := PackedVector3Array()
var show_route := true
var scan_after := 0.0
var route_after := 0.0

static func floor_index(y: float) -> int:
	return 0 if y < -2.75 else (2 if y > 3.2 else 1)

static func bounds(s: Vector2) -> Rect2:
	var width := minf(224.0, minf(s.x * 0.19, s.y * 0.32))
	return Rect2(12, s.y * 0.27, width, width * HALF.y / HALF.x + 23)

func release() -> void:
	contacts.clear()
	path.clear()
	scan_after = 0.0
	route_after = 0.0

func update(view, player, dt: float, clock: float) -> void:
	if plans.is_empty():
		prepare(view.nexus_layout)
	scan_after -= dt
	if scan_after <= 0.0:
		scan_after = 0.25
		for id in contacts.keys():
			if contacts[id].expires < clock:
				contacts.erase(id)
		for target in view.robots:
			if target.team != player.team and target.alive:
				_observe(view, player, target, target.eye(), false, clock)
		for gun in view.abilities.sentries:
			if gun.team != player.team and is_instance_valid(gun.body):
				_observe(view, player, gun.body, gun.body.global_position + Vector3.UP * 0.65, true, clock)
	route_after -= dt
	if show_route and route_after <= 0 and view.nav != null and view.nav.done:
		route_after = 1.0
		var goal: Vector3 = view.overload.target_core(1 - player.team, player.global_position)
		path = view.nav.path(player.global_position, goal)
		if not path.is_empty() and path[-1].distance_to(goal) > 2.0:
			path.clear()

func _observe(view, player, target, point: Vector3, turret: bool, clock: float) -> void:
	if not player.camera.is_position_in_frustum(point):
		return
	var origin: Vector3 = player.eye()
	var delta := point - origin
	var ray: Dictionary = view.combat.trace(player, origin, delta.normalized(), delta.length() + 0.5)
	if ray.get("sentry" if turret else "robot") == target:
		contacts[target.get_instance_id()] = {"pos": point - Vector3.UP * 0.8, "turret": turret, "expires": clock + 1.5}

func prepare(layout: Dictionary) -> void:
	plans.clear()
	for y: float in FLOOR_Y:
		var plan := Image.create_empty(PLAN_SIZE.x, PLAN_SIZE.y, false, Image.FORMAT_RGBA8)
		plan.fill(PAPER)
		# Paint the walkable slabs before the wall section at eye level.
		for hull in layout.boxes:
			var top: float = hull.p[1] + hull.s[1] * 0.5
			if absf(top - y) < 0.2 and hull.s[1] <= 0.6:
				_paint(plan, hull, hull.p[1], LANE)
		if y == 0.0:
			for room in layout.rooms:
				_paint(plan, room, y + 1.0, Color("2c484d"))
		for item in layout.get("boxes", []):
			_paint(plan, item, y + 1.0, WALL)
		for ramp in layout.ramps:
			var a := Vector3(ramp.a[0], ramp.a[1], ramp.a[2])
			var b := Vector3(ramp.b[0], ramp.b[1], ramp.b[2])
			if minf(a.y, b.y) <= y + 0.2 and y - 0.2 <= maxf(a.y, b.y):
				var axis := Vector2(b.x - a.x, b.z - a.z)
				var middle := (a + b) * 0.5
				_paint(plan, {"p":[middle.x, y, middle.z], "s":[axis.length(), 0.2, ramp.width], "yaw":-rad_to_deg(axis.angle())}, y, Color("537c77"))
		plans.append(ImageTexture.create_from_image(plan))

func _paint(plan: Image, item: Dictionary, height: float, color: Color) -> void:
	var p: Array = item.p
	var s: Array = item.s
	if absf(float(p[1]) - height) > float(s[1]) * 0.5:
		return
	var center := (Vector2(p[0], p[2]) + HALF) * 2.0
	var half := Vector2(s[0], s[2])
	var yaw := deg_to_rad(float(item.get("yaw", 0.0)))
	var ext := half.x * Vector2(cos(yaw), sin(yaw)).abs() + half.y * Vector2(sin(yaw), cos(yaw)).abs()
	var lo := Vector2i((center - ext).floor()).clamp(Vector2i.ZERO, PLAN_SIZE)
	var hi := Vector2i((center + ext).ceil()).clamp(Vector2i.ZERO, PLAN_SIZE)
	if absf(yaw) < 0.001:
		plan.fill_rect(Rect2i(lo, hi - lo), color)
		return
	for x in range(lo.x, hi.x):
		for z in range(lo.y, hi.y):
			var local := (Vector2(x + 0.5, z + 0.5) - center).rotated(yaw).abs()
			if local.x <= half.x and local.y <= half.y:
				plan.set_pixel(x, z, color)

static func project(p: Vector3, rect: Rect2) -> Vector2:
	return rect.position + (Vector2(p.x, p.z) + HALF) * rect.size / (HALF * 2.0)

func draw(panel: Control, size: Vector2, font: Font, view, player) -> void:
	if plans.is_empty():
		return
	var frame := bounds(size)
	var rect := Rect2(frame.position + Vector2(0, 23), frame.size - Vector2(0, 23))
	var level := floor_index(player.global_position.y)
	panel.draw_rect(frame, Color("101b21"))
	panel.draw_texture_rect(plans[level], rect, false)
	panel.draw_rect(frame, Color("6b949a"), false)
	panel.draw_string(font, frame.position + Vector2(5, 16), FLOORS[level], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	panel.draw_string(font, frame.position + Vector2(0, 16), "ROTA " + ("✓" if show_route else "–"), HORIZONTAL_ALIGNMENT_RIGHT, frame.size.x - 5, 12, SIGNAL)
	if show_route:
		for i in range(1, path.size()):
			if floor_index(path[i].y) == level and floor_index(path[i-1].y) == level:
				panel.draw_line(project(path[i-1], rect), project(path[i], rect), Color("7ac9a7"), 1.5)
	if level == 1:
		for gate in view.nexus.gates:
			var pos := project(gate.body.position, rect)
			var length := Vector2(0, maxf(2, gate.bounds.size.z * rect.size.y / (HALF.y * 4.0)))
			panel.draw_line(pos - length, pos + length, Color("66d7a4") if gate.open else Color("e58b60"), 2)
	var cover = view.tactical_cover
	if cover != null and level == 1:
		for i in cover.positions.size():
			var point := project(cover.positions[i], rect)
			panel.draw_line(point - Vector2(0, 2.5), point + Vector2(0, 2.5), WALL if cover.alive[i] else SIGNAL, 2)
	for team in 2:
		for k in view.overload.sites[team].size():
			var point := project(view.overload.sites[team][k], rect)
			var color := Color("77d9ee") if team == player.team else SIGNAL
			if not view.overload.site_alive[team][k]:
				color = Color("849094")
			panel.draw_string(font, point + Vector2(-4, 4), ["A", "B", "C"][k], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
			if not view.overload.site_alive[team][k]:
				panel.draw_line(point - Vector2(5, -4), point + Vector2(5, -4), color, 1)
	for robot in view.robots:
		if robot.team == player.team and robot.alive:
			var same := floor_index(robot.global_position.y) == level
			panel.draw_circle(project(robot.global_position, rect), 3.4 if robot == player else 2.5, SIGNAL if robot == player else Color("75e4ef"), same, -1.0)
	for id in contacts:
		var contact: Dictionary = contacts[id]
		if floor_index(contact.pos.y) == level:
			var point := project(contact.pos, rect)
			if contact.turret:
				panel.draw_rect(Rect2(point - Vector2(2, 2), Vector2(4, 4)), Color("ff7566"))
			else:
				panel.draw_circle(point, 2.5, Color("ff7566"))
