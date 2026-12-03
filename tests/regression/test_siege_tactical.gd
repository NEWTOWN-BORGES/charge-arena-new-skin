extends SceneTree

const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")
const Config = preload("res://scripts/castle_siege/siege_config.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok:
		failures += 1

func run() -> void:
	var cs = CastleSiege.new()
	cs.map_id = "tatico"
	cs.objective = "sobrecarga"
	cs.team_size = 3
	cs.spectator = true
	cs.open_shop_at_start = false
	root.add_child(cs)
	for bot in cs.bots:
		bot.active = false
	for i in 90:
		await physics_frame
	var map = cs.map
	check(map.NAME == "POSTO TÁTICO", "o mapa tático está selecionado")
	var ov = cs.overload
	check(ov._snapped, "a Carga e os núcleos estão na malha de navegação")
	for team in 2:
		var core: Vector3 = ov.cores[team]
		check(cs.nav.closest(core).distance_to(core) < 2.0, "núcleo %d acessível" % team)
		var box: AABB = cs.footprints[team]
		check(not box.has_point(core), "núcleo %d fora da base" % team)
	var space = cs.get_world_3d().direct_space_state
	var left: Vector3 = cs.castles[Config.TEAM_BLUE].front_point() + Vector3.UP * 1.5
	var right: Vector3 = cs.castles[Config.TEAM_RED].front_point() + Vector3.UP * 1.5
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(left, right, 1))
	check(not hit.is_empty(), "há estrutura a bloquear visão entre castelos")
	for z in map.LANES_Z:
		var a: Vector3 = cs.nav.closest(Vector3(-48, 0, z))
		var b: Vector3 = cs.nav.closest(Vector3(48, 0, z))
		var route: PackedVector3Array = cs.nav.path(a, b)
		check(route.size() > 1 and route[0].distance_to(a) < 2.0 and route[-1].distance_to(b) < 2.0, "corredor %.0f liga os dois lados" % z)
	for team in 2:
		for slot in 3:
			# Testa a posição real de nascimento dos robôs dessa equipa.
			var members: Array = cs.robots.filter(func(r): return r.team == team)
			var spawn: Vector3 = members[slot]._spawn
			var query := PhysicsRayQueryParameters3D.create(right if team == 0 else left, spawn + Vector3.UP, 1)
			check(not space.intersect_ray(query).is_empty(), "spawn %d/%d protegido da linha de visão" % [team, slot])
	check(ov.stations.size() == 3 and ov.sites[0].size() == 3 and ov.sites[1].size() == 3, "três estações e três núcleos por equipa")
	for team in 2:
		for site in 3:
			var point: Vector3 = ov.sites[team][site]
			check(cs.nav.closest(point).distance_to(point) < 1.0, "núcleo %d/%d fica na malha" % [team, site])
			for station in ov.stations:
				var path: PackedVector3Array = cs.nav.path(station - Vector3.UP * ov.HOVER, point)
				check(path.size() > 1 and path[-1].distance_to(point) < 2.0, "núcleo %d/%d alcançável da estação %s" % [team, site, station])
	for team in 2:
		var attacker = cs.robots.filter(func(r): return r.team != team)[0]
		for site in 2:
			ov.shield[team] = 0.0
			ov.state = ov.HOME
			attacker.teleport(ov.sites[team][site], 0.0)
			ov.pick(attacker)
			ov._carry()
			check(ov.state == ov.PLUGGED and ov.active_site == site and ov.plugged == team, "núcleo %d/%d aceita a Carga" % [team, site])
			var old_station: int = ov.station_index
			ov._boom(team)
			check(not ov.site_alive[team][site] and ov.station_index == (old_station + 1) % 3, "a explosão destrói o núcleo e muda a estação")
	ov.shield[0] = 0.0
	var attacker = cs.robots.filter(func(r): return r.team == 1)[0]
	attacker.teleport(ov.sites[0][0], 0.0)
	ov.pick(attacker)
	ov._carry()
	check(ov.state == ov.CARRIED, "núcleo destruído não aceita outra Carga")
	attacker.teleport(ov.sites[0][2], 0.0)
	ov._carry()
	ov._boom(0)
	check(cs.winner == 1, "três núcleos destruídos decidem a vitória")
	cs.queue_free()
	await process_frame
	print("FAILURES: %d" % failures)
	quit(1 if failures else 0)
