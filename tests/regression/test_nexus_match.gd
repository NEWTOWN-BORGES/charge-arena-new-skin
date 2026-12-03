extends SceneTree

const Game = preload("res://scripts/castle_siege/castle_siege.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + message)

func run() -> void:
	var game = Game.new()
	game.map_id = "nexus"
	game.objective = "sobrecarga"
	game.open_shop_at_start = false
	game.team_size = 3
	root.add_child(game)
	for bot in game.bots:
		bot.active = false
	for i in 180:
		await physics_frame
		if game.nav.done and not game.nav.path(Vector3.ZERO, Vector3(3,0,1)).is_empty():
			break
	var ov = game.overload
	check(game.nexus_layout.rooms.size() == 30, "30 salas da planta do Blender")
	check(game.tactical_cover.positions.size() == 14, "14 painéis frágeis")
	var anim = game.nexus.find_children("*", "AnimationPlayer", true, false)
	check(anim.size() > 0 and anim[0].is_playing(), "animação industrial ativa")
	check(game.time_left <= 600 and game.time_left > 580 and ov.unplug_seconds == 4, "relógio e desativação")
	for team in 2:
		for site: Vector3 in ov.sites[team]:
			for station: Vector3 in ov.stations:
				var path: PackedVector3Array = game.nav.path(station - Vector3.UP * ov.HOVER, site)
				check(path.size() >= 2 and path[-1].distance_to(site) < 1.5, "estação ligada ao objetivo %s" % site)
	for robot in game.robots:
		for exit_point: Vector3 in game.map.spawn_exits(robot.team):
			var escape: PackedVector3Array = game.nav.path(robot._spawn, exit_point)
			check(escape.size() >= 2 and escape[-1].distance_to(exit_point) < 1.5, "saída da base acessível")
	var service := Vector3(-48, -5.5, -45.5)
	var dest := Vector3(48, -5.5, -45.5)
	var route: PackedVector3Array = game.nav.path(service, dest)
	check(route.size() >= 2 and route[0].distance_to(service) < 1 and route[-1].distance_to(dest) < 1, "galeria subterrânea atravessável")
	for site: Vector3 in ov.sites[0]:
		route = game.nav.path(service, site)
		check(route.size() >= 2 and route[-1].distance_to(site) < 1, "escada subterrânea ligada ao piso principal")
	var balcony: Vector3 = game.nav.closest(Vector3(47, 5.5, -35))
	route = game.nav.path(ov.sites[1][0], balcony)
	check(balcony.y > 4 and route.size() >= 2 and route[-1].distance_to(balcony) < 1, "passadiço do gerador acessível")
	game.player.global_position = ov.home
	ov.pick(game.player)
	for i in 4:
		await physics_frame
	check(game.controls._has_nexus_map() and game.controls.nexus_radar.plans.size() == 3, "planta estratificada entregue ao portador")
	ov.drop(game.player)
	check(not game.controls._has_nexus_map(), "planta oculta ao largar a Carga")
	for site in [2, 0, 1]:
		ov.active_site = site
		ov._boom(1)
		game.nexus._physics_process(1.0)
		check(not ov.site_alive[1][site], "setor destruído na ordem C-A-B")
	check(game.winner == 0, "terceira instalação decide a partida")
	game.queue_free()
	await process_frame
	print("FAILURES: %d" % failures)
	quit(1 if failures else 0)
