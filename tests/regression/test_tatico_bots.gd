extends SceneTree

const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var cs = CastleSiege.new()
	cs.team_size = 3
	cs.map_id = "tatico"
	cs.objective = "sobrecarga"
	cs.spectator = true
	cs.open_shop_at_start = false
	root.add_child(cs)
	Engine.time_scale = 3.0
	var plugs := [0]
	var booms := [0]
	var lanes := {}
	cs.overload.event.connect(func(kind: String, _team: int, _who):
		if kind == "pick" or kind == "plug" or kind == "boom":
			print("Evento da Carga: ", kind)
		if kind == "plug":
			plugs[0] += 1
		elif kind == "boom":
			booms[0] += 1)
	var elapsed := 0.0
	while elapsed < 300.0 and (cs.overload.picks == 0 or plugs[0] == 0 or booms[0] == 0):
		await create_timer(2.0).timeout
		elapsed += 2.0
		for r in cs.robots:
			if absf(r.global_position.z) > 25.0:
				lanes[signf(r.global_position.z)] = true
	print("Mapa: ", cs.map_id, " | malha: ", cs.nav.done, " | capturas: ", cs.overload.picks, " | ligações: ", plugs[0], " | explosões: ", booms[0], " | flancos: ", lanes, " | segundos: ", elapsed)
	if cs.map_id != "tatico" or not cs.nav.done or cs.overload.picks == 0 or plugs[0] == 0 or booms[0] == 0 or lanes.size() < 2:
		failures += 1
		push_error("Os bots não concluíram o percurso até ao núcleo no mapa tático")
	cs.queue_free()
	Engine.time_scale = 1.0
	await process_frame
	print("FAILURES: ", failures)
	quit(failures)
