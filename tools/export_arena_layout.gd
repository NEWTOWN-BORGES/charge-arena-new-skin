extends SceneTree
# O que o Blender precisa de saber de cada arena da história, para a modelar à volta do campo (tools/blender/arenas.py):
#   xvfb-run godot --rendering-driver opengl3 -s tools/export_arena_layout.gd      # escreve tools/blender/arenas.json
# O contorno do campo, os obstáculos, as muralhas e a câmara da partida num telemóvel ao alto, nas unidades do jogo.
const Campaign = preload("res://scripts/progression/campaign.gd")
const Rules = preload("res://scripts/gameplay/arena_rules.gd")

func _initialize() -> void: call_deferred("run")

func flat(p: Vector2) -> Array: return [snappedf(p.x, 0.001), snappedf(p.y, 0.001)]
func room(p: Vector3) -> Array: return [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)]

func run() -> void:
	root.size = Vector2i(360, 780)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 4: await process_frame
	game.configure_test_access(true)
	var out := {}
	for i in Campaign.LEVELS.size():
		var level: Dictionary = Campaign.LEVELS[i]
		# O MAGNUS não tem nível de chefe: joga em casa no último posto do ECLIPSE (main.gd, story_level_of).
		var magnus: bool = String(level.map.id) == "posto_05"
		if level.get("minor", false) and not magnus:
			continue
		game.start_level(i)
		for k in 2: await process_frame
		game.rules.phase = "play"
		for k in 40: game.arena.update_state(game.rules, game.local_team, 1.0 / 60.0, 1.0)
		var a = game.arena
		var spots: Array = []
		for spec in Rules.map_obstacles(a.map): spots.append(flat(spec.get("center", Vector2.ZERO)) + [spec.get("radius", Rules.OBSTACLE_RADIUS)])
		var cam: Camera3D = a.camera
		out[String(a.map.id)] = {"nivel": i, "chefe": 11 if magnus else int(level.boss), "nome": level.name, "contorno": a.walls.map(flat), "obstaculos": spots, "aceleradores": Rules.booster_pads(a.map).map(func(q): return flat(q.p)),
			"camara": {"em": room(cam.global_position), "para": room(-cam.global_basis.z), "fov": cam.fov, "altura": cam.keep_aspect == Camera3D.KEEP_HEIGHT, "plana": cam.projection == Camera3D.PROJECTION_ORTHOGONAL, "tamanho": cam.size}}
		if i == 0:
			var box := AABB()
			for m in a.units[1].find_children("*", "MeshInstance3D", true, false):
				if m.is_visible_in_tree(): box = box.merge(m.global_transform * m.get_aabb()) if box.has_volume() else m.global_transform * m.get_aabb()
			print("ROBÔ ", box)
	var f := FileAccess.open("res://tools/blender/arenas.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	print("ARENAS ", out.size())
	quit()
