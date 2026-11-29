extends SceneTree
## Castle Siege, MODO LIVRE: só tu no mapa (sem bots), sem relógio nem vitória, os castelos
## abertos, moeda à vontade e a ultimate sempre carregada, e a voar (saltar sobe, agachar
## desce). Os tijolos são retângulos 3D simples.
const Config = preload("res://scripts/castle_siege/siege_config.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")

var failures := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func frames(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame

func run() -> void:
	var cs = CastleSiege.new()
	cs.team_size = 2
	cs.free_mode = true
	cs.map_id = "ilhas"
	cs.open_shop_at_start = false
	root.add_child(cs)
	var p = cs.player
	cs.controls.touch_mode = true   # como no telemóvel (o teclado não se sobrepõe aos botões)
	check(cs.robots.size() == 1 and cs.bots.is_empty(), "no modo livre estás sozinho no mapa")
	await frames(30)
	check(cs.controls._buttons.any(func(b): return String(b.id) == "fly"), "há o botão VOAR")
	check(cs.time_left == CastleSiege.MATCH_TIME, "o relógio não anda")
	check(p.kit.coins >= 99999 and p.kit.ult_charge >= 99.0, "moeda à vontade e a ultimate carregada")
	check((p.collision_mask & (Config.barrier_bit(0) | Config.barrier_bit(1))) == 0, "os castelos estão abertos")
	# A voar (fora do castelo, que a torre tem teto): saltar sobe, agachar desce.
	p.teleport(Vector3(-49.0, 0.1, 0.0), -PI * 0.5)
	await frames(90)
	cs.controls._press("fly")
	check(bool(p.flying), "VOAR liga o voo")
	var y0: float = p.global_position.y
	cs.controls._press("jump")
	await frames(60)
	cs.controls._release("jump")
	check(p.global_position.y > y0 + 4.0, "a voar, saltar sobe (%.1f → %.1f)" % [y0, p.global_position.y])
	var y1: float = p.global_position.y
	await frames(60)
	check(p.global_position.y >= y1 - 0.2, "a voar não se cai (pára no ar)")
	y1 = p.global_position.y
	cs.controls._press("crouch")
	await frames(30)
	cs.controls._release("crouch")
	check(p.global_position.y < y1 - 1.5, "a voar, agachar desce")
	# Partir o castelo todo não acaba nada.
	var red = cs.castles[Config.TEAM_RED]
	for i in red.count():
		red.hit(i, 3)
	await frames(10)
	check(red.alive_count == 0 and cs.winner < 0, "partir o castelo todo não acaba o modo livre")
	# Os tijolos: retângulos 3D simples (12 triângulos), sem almofada nem pinos.
	check(int(red.tier_triangles[0]) == 12, "o tijolo é um retângulo 3D (%d triângulos)" % int(red.tier_triangles[0]))
	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
