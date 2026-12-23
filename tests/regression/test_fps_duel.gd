extends SceneTree
# O duelo em 1.ª pessoa (scripts/fps): cada movimento faz o que diz, na DOCA 7, e uma ronda acaba com um vencedor.
const Rules = preload("res://scripts/fps/fps_rules.gd")
const Grenade = preload("res://scripts/fps/fps_grenade.gd")
var failures := 0
var d
var me

func check(ok: bool, description: String) -> void:
	if ok:
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("run")

func ticks(n: int) -> void:
	for k in n:
		await physics_frame

func put(at: Vector3, degrees: float) -> void:
	me.place(Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), at))
	me.wish.clear()
	await ticks(12)

func run() -> void:
	d = load("res://scenes/fps_duel.tscn").instantiate()
	root.add_child(d)
	await ticks(4)
	check(d.phase == "menu" and d.hud._menu != null, "It opens on its menu")
	d.hud._drop(d.hud._menu)
	d.start(0, 1)
	me = d.me
	check(d.phase == "conta" and d.frozen, "A round starts with a count")
	me.wish.move = Vector2(0, 1)
	await ticks(20)
	check(me.flat_speed() < 0.1, "Nobody moves while it counts")
	d.bot.set_physics_process(false)
	d.phase = "joga"
	d.frozen = false
	# Andar, correr, agachar.
	await put(Vector3(-16, 0.05, 8.3), -90)
	me.wish.move = Vector2(0, 1)
	await ticks(30)
	check(absf(me.flat_speed() - Rules.WALK) < 0.2, "Walks at %.1f m/s" % me.flat_speed())
	me.wish.run = true
	await ticks(30)
	check(absf(me.flat_speed() - Rules.RUN) < 0.2 and me.running, "Runs at %.1f m/s" % me.flat_speed())
	var from: Vector3 = me.global_position
	me.wish.duck()
	await ticks(6)
	check(me.sliding and me.crouched and me.flat_speed() > Rules.RUN, "Ducking at a run slides, faster than the run (%.1f)" % me.flat_speed())
	await ticks(70)
	check(not me.sliding and me.global_position.distance_to(from) > 4.5, "The slide carries %.1f m and ends" % me.global_position.distance_to(from))
	me.wish.move = Vector2.ZERO
	me.wish.run = false
	await ticks(20)
	check(me.flat_speed() < 0.05, "It stops at once")
	me.wish.low = true
	await ticks(20)
	check(me.crouched and me._shape.height < 1.2 and me.eye().y - me.global_position.y < 1.3, "Crouches")
	me.wish.low = false
	await ticks(20)
	check(not me.crouched and me._shape.height > 1.7, "And stands again")
	# Saltar.
	var top := 0.0
	me.wish.jump_held = true
	me.wish.jump()
	for k in 50:
		await physics_frame
		top = maxf(top, me.global_position.y)
	check(top > 0.95 and top < 1.35, "Jumps %.2f m" % top)
	# Espreitar: os olhos saem para o lado, os pés não.
	from = me.global_position
	var eye: Vector3 = me.eye()
	me.wish.lean = 1.0
	await ticks(24)
	check(me.eye().distance_to(eye) > 0.35 and me.global_position.distance_to(from) < 0.02, "Leans %.2f m to the side without moving its feet" % me.eye().distance_to(eye))
	me.wish.lean = 0.0
	# Trepar a um caixote de 1,2 m e dele ao telhado de um contentor.
	await put(Vector3(-3.6, 0.05, -3.35), -90)
	me.wish.move = Vector2(0, 1)
	me.wish.jump()
	await ticks(60)
	check(me.global_position.y > 1.1 and me.moves.subidas > 0, "Climbs a crate (%.2f)" % me.global_position.y)
	me.wish.jump()
	await ticks(34)
	check(me.global_position.y > 2.4, "And from it the container's roof (%.2f)" % me.global_position.y)
	# As duas vistas: por cima do ombro vê-se o robô, e o tiro vai para o que está ao centro do ecrã.
	me.wish.clear()
	d.change_view()
	await create_timer(0.5).timeout
	check(me._out > 0.9 and me.robot.visible and not me.hand.visible and me.camera.global_position.distance_to(me.eye()) > 1.0, "Over the shoulder the camera steps back")
	d.change_view()
	await create_timer(0.5).timeout
	check(me._out < 0.05 and me.hand.visible, "And comes back to the eyes")
	# As escadas do armazém e a janela do andar de cima.
	await put(Vector3(-12.2, 0.05, -10.95), -90)
	me.wish.move = Vector2(0, 1)
	await ticks(110)
	check(me.global_position.y > 3.0, "Walks up the warehouse stairs (%.2f)" % me.global_position.y)
	# O portão a meia altura: em pé não se passa, a deslizar sim.
	await put(Vector3(0.6, 0.05, -3.6 - 8.6), 180)
	await put(Vector3(1.6, 0.05, -10.6), 180)
	me.wish.move = Vector2(0, 1)
	await ticks(70)
	check(me.global_position.z < -7.4, "The shutter stops who stands (%.1f)" % me.global_position.z)
	await put(Vector3(1.6, 0.05, -12.4), 180)
	me.wish.move = Vector2(0, 1)
	me.wish.run = true
	await ticks(28)
	me.wish.duck()
	me.wish.low = true
	await ticks(60)
	check(me.global_position.z > -6.4, "Sliding goes under it (%.1f)" % me.global_position.z)
	me.wish.clear()
	me.wish.low = false
	# A vala.
	await put(Vector3(-15.0, 0.05, 12.0), -90)
	me.wish.move = Vector2(0, 1)
	await ticks(90)
	check(me.global_position.y < -1.3, "The trench is down a ramp (%.2f)" % me.global_position.y)
	# A arma: recarrega, acerta mais na cabeça, perde força ao longe.
	await put(Vector3(-16, 0.05, 8.3), -90)
	d.rival.place(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-9, 0.05, 8.3)))
	await ticks(6)
	var to: Vector3 = d.rival.chest() - me.eye()
	me.yaw = atan2(-to.x, -to.z)
	me.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	me.wish.aim = true
	await ticks(20)
	me.wish.fire = true
	await ticks(24)
	me.wish.fire = false
	check(d.rival.health < 100.0 and me.gun.ammo < Rules.MAG and me.gun.ammo >= Rules.MAG - 5, "A burst hits (%d left, %d shots)" % [d.rival.health, me.gun.shots])
	check(Rules.damage_at(5, "head") > Rules.damage_at(5, "body") and Rules.damage_at(60, "body") < Rules.damage_at(5, "body"), "The head hurts more, the distance less")
	me.wish.reload()
	await ticks(int(Rules.RELOAD * 60.0) + 12)
	check(me.gun.ammo == Rules.MAG, "Reloads")
	# As granadas.
	d.rival.health = 100.0
	d.explode(d.rival.global_position + Vector3(1.4, 0.1, 0), me)
	check(d.rival.health < 60.0, "A blast near hurts (%d left)" % d.rival.health)
	d.rival.health = 100.0
	d.explode(Vector3(0, 0.1, -14.0), me)
	check(d.rival.health == 100.0, "And not through a wall")
	check(d.map.clear(me.eye(), d.rival.chest()), "One sees the other")
	d.pour_smoke((me.global_position + d.rival.global_position) * 0.5)
	await ticks(110)
	check(not d.map.clear(me.eye(), d.rival.chest()), "Until the smoke is between them")
	var held: int = me.frags
	me.wish.throwing = "frag"
	await ticks(20)
	check(me.held == "frag" and Grenade.path(d.map, me.throw_start(), me.throw_speed()).size() > 6, "Holding shows where it will go")
	me.wish.throwing = ""
	await ticks(40)
	check(me.frags == held - 1, "Letting go throws it")
	# Uma ronda acaba, e o duelo também.
	d.rival.hurt(200.0, me.global_position, me, "head")
	check(d.phase == "ronda" and d.score == [1, 0] and not d.rival.alive, "Taking the rival down wins the round")
	Engine.time_scale = 1.0
	d.clock = 0.0
	await ticks(8)
	check(d.phase == "conta" and d.round_no == 2 and d.rival.alive, "And the next one starts, from the other side")
	check(me.global_position.x > 15.0, "Each starts where the other did")
	d.score = [4, 0]
	d.phase = "joga"
	d.frozen = false
	d.rival.hurt(200.0, me.global_position, me, "body")
	Engine.time_scale = 1.0
	d._slow = 0.0
	d.clock = 0.0
	await ticks(8)
	check(d.phase == "fim" and d.hud._pause != null, "Five rounds win the duel")
	# O rival sabe o caminho e dá luta.
	d.hud._drop(d.hud._pause)
	d.start(1, 2)
	me = d.me
	d.phase = "joga"
	d.frozen = false
	var start: Vector3 = d.rival.global_position
	var shot := 0
	for k in 60 * 40:
		await physics_frame
		me.health = 100.0
		shot = maxi(shot, d.rival.gun.shots)
		if shot > 3 and d.rival.global_position.distance_to(start) > 8.0:
			break
	check(d.rival.global_position.distance_to(start) > 6.0 and shot > 3, "The rival comes looking and opens fire (%.0f m, %d shots)" % [d.rival.global_position.distance_to(start), shot])
	Engine.time_scale = 1.0
	me = null
	d.queue_free()
	d = null
	await create_timer(0.4).timeout
	print("RESULT failures=%d" % failures)
	quit(1 if failures else 0)
