extends SceneTree
## Castle Siege: o mapa e os dois castelos montam-se, os castelos são iguais (jogo justo),
## cada tijolo tem 3 vidas, e tudo vai em lote: poucas malhas e nenhum nó por tijolo, com o
## tijolo do jogo ao perto e versões mais leves ao longe. Um raio diz que tijolo atingiu.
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

func run() -> void:
	var started := Time.get_ticks_msec()
	var cs = CastleSiege.new()
	root.add_child(cs)   # _ready monta o mapa, os castelos e o jogador
	var built_ms := Time.get_ticks_msec() - started
	var blue = cs.castles[Config.TEAM_BLUE]
	var red = cs.castles[Config.TEAM_RED]
	check(blue.count() > 500, "o castelo azul tem tijolos")
	check(blue.count() == red.count(), "os dois castelos têm o mesmo número de tijolos")
	# Em lote: um punhado de blocos por castelo (3 níveis de detalhe + sombra), nenhum nó por tijolo.
	check(blue.chunk_count() <= 30, "os tijolos vão em blocos")
	check(blue.get_child_count() == blue.chunk_count() * 5, "só os MultiMesh de cada bloco (3 detalhes, sombra e couraça)")
	var tri: Array = blue.tier_triangles
	check(tri[0] > tri[1] and tri[1] >= tri[2], "ao longe, tijolos mais leves")
	check(tri[2] <= 24, "o mais leve é um bloco simples")
	# O mapa fixo: uma malha por material, um só corpo estático.
	check(cs.world.mesh_count() <= 8, "o mapa é bloco puro, uma malha por cor")
	check(cs.world.box_count > 100, "o mapa tem os blocos todos")

	# 3 vidas: dois golpes encolhem, o terceiro parte.
	check(red.lives[0] == Config.BRICK_LIVES, "cada tijolo nasce com 3 vidas")
	check(not red.hit(0), "1.º tiro não parte")
	check(not red.hit(0), "2.º tiro não parte")
	check(red.hit(0), "3.º tiro parte o tijolo")
	check(not red.is_alive(0) and red.alive_count == red.count() - 1, "o tijolo partido sai do castelo")

	# Um raio de cima para o tijolo mais alto acerta nele; partido, já não.
	await physics_frame
	await physics_frame
	var top := 0
	for i in red.count():
		if red.positions[i].y > red.positions[top].y:
			top = i
	var space: PhysicsDirectSpaceState3D = cs.get_world_3d().direct_space_state
	var target: Vector3 = red.positions[top]
	var query := PhysicsRayQueryParameters3D.create(target + Vector3(0, 6, 0), target)
	var hit: Dictionary = space.intersect_ray(query)
	check(red.brick_from_hit(hit) == top, "o raio diz que tijolo atingiu")
	for k in 3:
		red.hit(top)
	await physics_frame
	hit = space.intersect_ray(query)
	check(red.brick_from_hit(hit) != top, "um tijolo partido já não trava tiros")
	print("CASTLE SIEGE MAPA OK: ", blue.count(), " + ", red.count(), " tijolos em ", blue.chunk_count(), " + ", red.chunk_count(),
		" blocos; triângulos por tijolo ", tri, "; mapa em ", cs.world.mesh_count(), " malhas; montado em ", built_ms, " ms")
	cs.free()
	# O servidor de som larga os sons que ainda tocavam no frame seguinte.
	for k in 3:
		await process_frame
	quit(failures)
