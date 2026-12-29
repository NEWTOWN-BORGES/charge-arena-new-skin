extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var robots = load("res://scripts/presentation/robots.gd")
	robots.force_new = robots.NEW_ROBOTS.values()
	var game = load("res://scenes/fps_tactic.tscn").instantiate()
	root.add_child(game)
	for i in 6:
		await physics_frame
	game.start(1, 1)
	game.phase = "joga"
	game.frozen = false
	var powers = game.abilities
	powers.release(game.my_id, "salva", game.me.global_position + Vector3.FORWARD * 12.0, 42)
	powers.look.tick(0.06)
	game.me.hurt(999.0, Vector3.ZERO, null, "body")
	for i in 5:
		powers.look.tick(0.1)
	# Os avisos no chão são malhas. Cada míssil em voo tem um nó de suporte próprio.
	var flights: Array = powers.look._acts.filter(func(a): return a.node.get_class() == "Node3D" and a.life == 1.25)
	var ok: bool = not game.me.alive and powers.strikes.size() == 5 and flights.size() == 5
	powers.look.tick(1.8)
	ok = ok and flights.all(func(a): return a.node.is_queued_for_deletion())
	print("TACTIC_SALVA flights=%d ok=%s" % [flights.size(), ok])
	game.queue_free()
	quit(0 if ok else 1)
