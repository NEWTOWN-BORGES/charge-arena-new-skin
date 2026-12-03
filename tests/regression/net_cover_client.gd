extends SceneTree
const SiegeNet = preload("res://scripts/castle_siege/siege_net.gd")
var output := {}
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var net = SiegeNet.ensure(self)
	for i in 100:
		if net.connected:
			break
		if not net.is_on():
			net.join("127.0.0.1")
		await create_timer(0.25).timeout
	if not net.connected:
		quit(1)
		return
	var cs = load("res://scenes/castle_siege/castle_siege.tscn").instantiate()
	root.add_child(cs)
	await create_timer(0.5).timeout
	net.set_pick(3, ["gancho", "bolha"], true)
	for i in 400:
		if cs.player != null and cs.loading == null:
			break
		await create_timer(0.25).timeout
	output["started"] = cs.player != null and cs.tactical_cover != null
	if not output.started:
		save()
		quit(1)
		return
	var cover = cs.tactical_cover
	var seen_down := false
	var seen_up := false
	var sentry_seen := false
	var sentry_dead := false
	var sentry_id := -1
	for i in 200:
		if not cover.alive[0]:
			seen_down = true
		if seen_down and cover.alive[0]:
			seen_up = true
		if not sentry_seen and cs.abilities.sentries.size() == 3:
			sentry_seen = true
			var sentry = cs.abilities.sentries[0]
			sentry_id = sentry.id
			var spot: Vector3 = sentry.body.global_position
			var from: Vector3 = spot + Vector3(3, 0.1, 0)
			cs.player.teleport(from, PI * 0.5)
			await create_timer(0.6).timeout
			for shot in 12:
				var direction: Vector3 = (spot + Vector3.UP * 0.8 - cs.player.eye()).normalized()
				cs.player.pitch = asin(direction.y)
				cs.player.yaw = atan2(-direction.x, -direction.z)
				cs.player.weapon.fire()
				await create_timer(0.13).timeout
		if sentry_seen and cs.abilities.sentries.all(func(s): return int(s.id) != sentry_id):
			sentry_dead = true
		if seen_up and sentry_dead:
			break
		await create_timer(0.1).timeout
	output["cover_down"] = seen_down
	output["cover_up"] = seen_up
	output["sentry_seen"] = sentry_seen
	output["sentry_dead"] = sentry_dead
	output["sentry_id"] = sentry_id
	save()
	await create_timer(0.3).timeout
	quit(0)

func save() -> void:
	var f := FileAccess.open("user://net_cover_result.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(output))
