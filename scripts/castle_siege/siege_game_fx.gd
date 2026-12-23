extends "res://scripts/presentation/arena_view.gd"
## Os efeitos do jogo no Castle Siege. Este script estende o ArenaView, o desenho do modo
## principal: os mesmos meteoros, trovões, raio de sol, laser, mísseis do SALVO, bazuca do
## MAGNUS, sentinelas do ROSCA, ondas e vórtice da SINGULARIDADE, a preparação da ultimate (o
## selo que se fecha sobre o robô), explosões, faíscas, estilhaços, marcas no chão e o abanar
## da câmara — sem a arena: aqui só se desenham os efeitos, no mapa do Castle Siege.
##
## Onde no jogo um efeito vive sobre os tijolos da arena (reconstruir, soldar, florescer,
## couraça, pilhagem), aqui recebe as posições dos tijolos dos castelos, em 3D. Os raios caem de
## mais alto (os castelos são mais altos do que a arena) e a onda da singularidade vem de tão
## longe que varre o mapa todo.

const SIEGE_BOLT_TOP := 16.0
const SIEGE_SKY := 14.0

var _sun: Node3D
var _beam: Node3D
var _vortex: Node3D
var _windup: Node3D
var _sun_state: Dictionary = {}
var _laser_path: Array = []
var _vortex_state: Dictionary = {}
var _windup_state: Dictionary = {}
var _tidy := 0
var _laser_owner = null
var shake_focus: float = 1.0       # longe de quem joga, os abanões quase não se sentem
var lamps: bool = true             # nos telemóveis fracos os efeitos não acendem luzes (veem-se todos na mesma)

func light_cap() -> int:
	return super() if lamps else 0

## Os efeitos do jogo desenham-se no chão do estádio (a 0 m). Aqui o chão tem alturas (as ilhas,
## os patamares, a varanda do castelo): `at_height(y, fn)` sobe tudo o que `fn` criar — os nós
## e as partículas — para o chão a `y`, senão ficavam escondidos dentro do bloco.
func cast_origin(at: Vector2, pilot: int = -1) -> Vector3:
	# Este ponto já vem à altura do robô: dentro de at_height não sobe outra vez.
	return super(at, pilot) - Vector3(0.0, fx.lift if fx != null else 0.0, 0.0)

func at_height(y: float, fn: Callable) -> void:
	if absf(y) < 0.05:
		fn.call()
		return
	var first: int = get_child_count()
	fx.lift = y
	lasers.lift = y
	fn.call()
	fx.lift = 0.0
	lasers.lift = 0.0
	for i in range(first, get_child_count()):
		var node := get_child(i) as Node3D
		if node != null:
			node.position.y += y

## players: os robôs em jogo (FpsPlayer); camera: a de quem joga neste ecrã.
func setup_siege(players: Array, p_camera: Camera3D) -> void:
	name = "EfeitosDoJogo"
	quality_level = 1 if OS.has_feature("mobile") else 2
	theme = {"block_alt": CREAM, "frame": DARK}
	effect_limit = 160
	camera = p_camera
	fx = Fx.new()
	fx.quality = quality_level
	add_child(fx)
	# Os raios e os fios de luz dos poderes são riscos do mesmo lote dos disparos do jogo.
	lasers = LaserBolts.new()
	add_child(lasers)
	set_robots(players)
	_build_standing()

func set_robots(players: Array) -> void:
	units = players.duplicate()

## Diz ao desenho do jogo quem lança (a equipa e o robô): devolve a equipa para as chamadas.
func as_caster(caster) -> int:
	var team: int = clampi(int(caster.team), 0, 1)
	var index: int = units.find(caster)
	if index < 0:
		units.append(caster)
		index = units.size() - 1
	casters[team] = index
	unit_skins[team] = int(caster.skin)
	shake_focus = 1.0 if bool(caster.get("is_local")) else _focus(caster.global_position)
	return team

## Quanto se sente um abanão que acontece em `at` (perto de quem joga: tudo; a 40 m: quase nada).
func _focus(at: Vector3) -> float:
	if camera == null or not is_instance_valid(camera):
		return 1.0
	return clampf(1.15 - camera.global_position.distance_to(at) / 40.0, 0.12, 1.0)

func shake_event(strength: float, life: float, hz: float, direction: Vector3 = Vector3.ZERO) -> void:
	super.shake_event(strength * shake_focus, life, hz, direction)

## A boca da arma de quem lança (a da mão em 1ª pessoa, a do robô em 3ª).
func muzzle_of(team: int) -> Vector3:
	if team >= 0 and team < units.size() and is_instance_valid(units[team]) and units[team].has_method("muzzle_position"):
		return units[team].muzzle_position()
	return Vector3(0, 1.2, 0)

static func flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

# ---------------------------------------------------------------- cada frame

func _process(dt: float) -> void:
	step(dt)

func step(dt: float) -> void:
	clock += dt
	advance_fx_clock(dt)
	if fx != null:
		fx.tick(fx_clock)
	for job in pending:
		job.time -= dt
	var ready: Array = []
	var job_index := 0
	while job_index < pending.size() and ready.size() < 6:
		if pending[job_index].time <= 0:
			ready.append(pending[job_index].call)
			pending.remove_at(job_index)
		else:
			job_index += 1
	for callback in ready:
		callback.call()
	step_flights(dt)
	_step_sun(dt)
	_step_laser(dt)
	_step_vortex(dt)
	_step_windup(dt)
	_step_effects(dt)
	lasers.settle(dt)
	_tidy += 1
	if _tidy % 240 == 0:
		soft_disc_nodes = soft_disc_nodes.filter(func(n): return is_instance_valid(n))

## O mesmo passo dos efeitos do jogo (ArenaView.update_state), sem a arena.
func _step_effects(dt: float) -> void:
	for effect_index in range(effects.size() - 1, -1, -1):
		var effect: Dictionary = effects[effect_index]
		effect.ttl -= dt
		if not is_instance_valid(effect.node):
			effects.remove_at(effect_index)
			continue
		if effect.gravity:
			effect.v.y -= dt * 6
		effect.node.position += effect.v * dt
		var remaining = clampf(effect.ttl / effect.life, 0.001, 1)
		if not effect.has("energy") and not effect.get("pooled", false) and effect.get("lamp", 0.0) <= 0.0:
			effect.energy = energize(effect.node)
		for glow_material in effect.get("energy", []):
			glow_material.set_shader_parameter("fade", remaining if effect.get("grow", false) or effect.get("keep", false) else 1.0)
		if effect.has("mark"):
			effect.mark.set_shader_parameter("progress", 1.0 - remaining)
			effect.mark.set_shader_parameter("fade", minf(remaining * 3.0, 1.0))
		if effect.get("lamp", 0.0) > 0.0:
			effect.node.light_energy = effect.lamp * remaining * remaining
		elif effect.has("expand"):
			var opened = 1.0 - remaining
			var radius = lerpf(0.6, effect.expand, opened)
			var tall = effect.height * clampf(remaining * 1.8, 0.0, 1.0) * (0.5 + 0.5 * minf(opened * 6.0, 1.0))
			effect.node.scale = Vector3(radius, maxf(tall, 0.01), radius)
		elif effect.get("keep", false):
			pass
		elif effect.get("grow", false):
			effect.node.scale = effect.base * lerpf(0.25, 1.0, 1.0 - remaining)
			if effect.has("shield"):
				effect.node.material_override.set_shader_parameter("strength", effect.shield * remaining)
			elif effect.energy.is_empty():
				effect.node.material_override = material(Color(effect.tint, snappedf(remaining, 0.1) * 0.9), true)
		else:
			effect.node.scale = effect.base * remaining
		if effect.gravity:
			effect.node.rotate_x(dt * 4)
			effect.node.rotate_z(dt * 2)
		if effect.get("spin", false):
			effect.node.rotate_x(dt * 7.5)
			effect.node.rotate_z(dt * 5.5)
		if effect.get("spin_y", false):
			effect.node.rotate_y(dt * 3.0)
		if effect.has("trail") and fx != null:
			if Engine.get_process_frames() % 2 == 0:
				fx.smoke(effect.node.position, Color("4a433e"), 1, 0.5, 1.4, 0.05, 0.6)
			var back: Vector3 = -effect.v.normalized() if effect.v.length() > 0.01 else Vector3.UP
			fx.emit("glow", effect.node.position, back * 1.0, Color(effect.trail, 0.95), 0.8 * float(effect.get("trail_size", 1.0)), 0.15, 0.3)
			fx.emit("spark", effect.node.position, back * 2.0, Color(effect.trail).lightened(0.2), 0.2, 0.03, 0.45, -2.0, 1.0, 0.12)
		if effect.get("blink", false):
			effect.node.visible = fmod(effect.ttl, 0.07) > 0.025
		if effect.ttl <= 0:
			if effect.get("light_pool", false):
				effect.node.hide()
				light_pool.append(effect.node)
				active_lights -= 1
			else:
				effect.node.queue_free()
			effects.remove_at(effect_index)

## Quanto a câmara de quem joga abana agora (os abanões dos efeitos do jogo).
func camera_shake(dt: float) -> Vector3:
	return shake_offset(dt)

# ---------------------------------------------------------------- explosões e golpes, em 3D

## A explosão do jogo (bola de fogo, estilhaços, clarão, marca no chão e abanão), onde
## rebenta — também no alto de uma muralha.
func siege_explosion(at: Vector3, radius: float, color: Color) -> void:
	shake_focus = _focus(at)
	if fx != null:
		fx.blast(at, color, radius)
		fx.debris(at, [theme.get("block_alt", CREAM), color, DARK], 8, 5.0, 0.13, 1.1)
	flash(at + Vector3(0, 0.5, 0), color, 4.0, 0.25, 6.0)
	scorch(Vector2(at.x, at.z), radius * 1.4, color, 0.65)
	shake(0.12)

## Um tiro (ou uma dentada) num tijolo, como no jogo: um clarão na face.
func brick_hit(at: Vector3, heading: Vector3, color: Color) -> void:
	if fx != null:
		fx.impact(at, heading, color, "brick", feel.count("impact_particle_amount", quality_level), feel.get_value("impact_flash_size"))

## Um tijolo partido, como no jogo: o clarão branco e o anel no chão.
func brick_break(at: Vector3, heading: Vector3, color: Color) -> void:
	if fx != null:
		fx.impact(at, heading, color, "brick", feel.count("impact_particle_amount", quality_level), feel.get_value("impact_flash_size"))
		fx.break_apart(at, heading, [theme.get("block_alt", CREAM), color, color.darkened(0.35)], feel.count("destruction_particle_amount", quality_level))

## Um tiro no mapa (bate e ressalta): o toque seco do jogo.
func wall_hit(at: Vector3, heading: Vector3, color: Color) -> void:
	if fx != null:
		fx.impact(at, heading, color, "wall", 4, 0.6)

## Um robô atingido: o golpe do jogo.
func robot_hit(at: Vector3, color: Color) -> void:
	if fx != null:
		fx.hit(at, color, 0.9)

## O tiro a sair do cano (o mesmo do jogo).
func muzzle_flash(at: Vector3, direction: Vector3, color: Color) -> void:
	if fx != null:
		fx.muzzle(at, direction, color, 0.08, 4, 0.55)

## Uma bomba em voo, como a do MORTEIRO do jogo (casca escura, brilho da cor e rasto de fumo e
## brasas), de `from` a `to` em `seconds`; lob: em arco (cai pela gravidade dos efeitos).
func siege_shell(from: Vector3, to: Vector3, seconds: float, color: Color, size: float = 1.0, lob: bool = false) -> void:
	if effects.size() + 1 >= effect_limit:
		return
	var velocity: Vector3 = (to - from) / maxf(seconds, 0.05)
	if lob:
		velocity.y += 0.5 * 6.0 * seconds
	var shell = Node3D.new()
	add_child(shell)
	shell.position = from
	sphere(shell, Vector3.ZERO, Vector3(0.46, 0.46, 0.62) * size, Color("2d2a2e"))
	sphere(shell, Vector3.ZERO, Vector3.ONE * size, Color(color, 0.7), true)
	sphere(shell, Vector3.ZERO, Vector3.ONE * 0.5 * size, Color("fff0d0", 0.9), true)
	effects.append({"node": shell, "v": velocity, "ttl": seconds, "life": seconds, "gravity": lob, "base": Vector3.ONE, "keep": true, "trail": color, "trail_size": size})

# ---------------------------------------------------------------- abilidades sobre os tijolos, em 3D

## RECONSTRUÇÃO: cada tijolo volta dentro de um anel de luz (o rebuild_flash do jogo, em 3D).
func siege_rebuild(points: Array) -> void:
	var color: Color = Rules.power_color("rebuild")
	for p in points:
		if effects.size() >= effect_limit:
			return
		if fx != null:
			fx.hit(p, color, 0.8)
		var ring = torus(self, p - Vector3(0, 0.03, 0), 0.62, 0.07, Color(color, 0.95), true)
		ring.scale = Vector3(2.0, 1.0, 2.0)
		effects.append({"node": ring, "v": Vector3.ZERO, "ttl": 0.55, "life": 0.55, "gravity": false, "base": Vector3(2.0, 1.0, 2.0), "tint": color})

## SOLDA: um maçarico em cada tijolo (o weld_flash do jogo, em 3D).
func siege_weld(points: Array) -> void:
	var color: Color = Rules.power_color("weld")
	var white := Color("f2fff4")
	var middle := Vector3.ZERO
	for index in range(points.size()):
		var p: Vector3 = points[index]
		middle += p
		if effects.size() + 2 >= effect_limit:
			continue
		var bead = sphere(self, p + Vector3(0, 0.08, 0), Vector3.ONE * 0.26, Color(white, 0.95), true)
		effects.append({"node": bead, "v": Vector3(0, 0.6, 0), "ttl": 0.45, "life": 0.45, "gravity": false, "base": Vector3.ONE, "spin": false})
		var halo = torus(self, p, 0.3, 0.04, Color(color, 0.9), true)
		effects.append({"node": halo, "v": Vector3.ZERO, "ttl": 0.5, "life": 0.5, "gravity": false, "base": Vector3.ONE * 1.6, "grow": true, "tint": color})
		if index % 2 == 0:
			emitter(p + Vector3(0, 0.12, 0), Color("ffe9a8"), 10, 0.55, 3.4, 80.0, 0.16, -8.0, Vector3.UP)
	if not points.is_empty():
		middle /= points.size()
		flash(middle + Vector3(0, 0.6, 0), color, 4.5, 0.5, 12.0)

## FLORESCER: uma onda verde cruza o castelo, pétalas e colunas de luz (o bloom_flash, em 3D).
func siege_bloom(points: Array) -> void:
	var color: Color = Rules.power_color("bloom")
	var pale := Color("e6ffd0")
	if points.is_empty():
		return
	var middle := Vector3.ZERO
	for p in points:
		middle += p
	middle /= points.size()
	var wave = torus(self, Vector3(middle.x, 0.45, middle.z), 1.0, 0.09, Color(pale, 0.9), true)
	effects.append({"node": wave, "v": Vector3.ZERO, "ttl": 0.7, "life": 0.7, "gravity": false, "base": Vector3.ONE * 11.0, "grow": true, "tint": color})
	flash(middle + Vector3(0, 1.2, 0), color, 4.5, 0.55, 12.0)
	for index in range(points.size()):
		var p: Vector3 = points[index]
		if effects.size() + 3 >= effect_limit:
			return
		if index % 3 == 0:
			emitter(p, color, 12, 0.8, 2.4, 42.0, 0.26, -1.4, Vector3.UP)
		var halo = torus(self, p, 0.38, 0.045, Color(color, 0.85), true)
		effects.append({"node": halo, "v": Vector3(0, 1.3, 0), "ttl": 0.55, "life": 0.55, "gravity": false, "base": Vector3.ONE * 1.5, "grow": true, "tint": color})
		if index % 2 == 1 and effects.size() < effect_limit:
			var shaft = cylinder(self, p + Vector3(0, 0.6, 0), 0.2, 2.0, Color(color, 0.55), true, 14)
			effects.append({"node": shaft, "v": Vector3(0, 0.6, 0), "ttl": 0.75, "life": 0.75, "gravity": false, "base": Vector3.ONE, "keep": true})
			if fx != null:
				for k in range(3):
					fx.emit("glow", p + Vector3(randf_range(-0.2, 0.2), 0.1, randf_range(-0.2, 0.2)), Vector3(0, randf_range(1.6, 2.6), 0), Color(pale, 0.9), 0.18, 0.02, 0.8)

## A COURAÇA do BIGORNA novo: armações de aço com faixas de perigo (a peça bigornan_plate) descem por um
## cabo sobre as ameias do castelo (os tijolos sem outro por cima), das da frente para trás, ficam enquanto
## a couraça dura e são içadas no fim; a de um tijolo que se parte desaparece com ele. Sem a marca devolve
## false: ficam os cristais de sempre.
const FRAMES := 120
const FRAME_SCALE := Vector3(1.17, 1.5, 1.95)      # do tijolo da arena para o cubo do castelo
const FRAME_HIGH := 7.0
const FRAME_FALL := 0.55
var _frames: Dictionary = {}

func siege_frames(field, seconds: float) -> bool:
	if not Robots.use_new("bigorna_novo"):
		return false
	var cells: Dictionary = {}
	for i in field.count():
		if field.is_alive(i):
			cells[Vector3i((field.positions[i] * 10.0).round())] = i
	var picks: Array = []
	for cell in cells:
		if not cells.has(cell + Vector3i(0, 9, 0)) and not cells.has(cell + Vector3i(0, 8, 0)) and not cells.has(cell + Vector3i(0, 10, 0)):
			picks.append(cells[cell])
	if picks.is_empty():
		return true
	picks.sort_custom(func(a: int, b: int) -> bool: return field.positions[a].dot(field.front) > field.positions[b].dot(field.front))
	picks.resize(mini(picks.size(), FRAMES))
	if _frames.has(field.team) and is_instance_valid(_frames[field.team]):
		_frames[field.team].queue_free()
	var holder := Node3D.new()
	holder.name = "Armacoes"
	add_child(holder)
	_frames[field.team] = holder
	Robots.prop(self, holder, "bigornan_plate", ["bigornan_plate"], Robots.colors(BIGORNA_SKIN, field.color))
	cylinder(holder, Vector3.ZERO, 0.014, FRAME_HIGH, Color("22252b"), false, 5).name = "Cable"
	var batches: Array = []
	for part in holder.get_children():
		if not part is MeshInstance3D:
			continue
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = MultiMesh.new()
		batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		batch.multimesh.mesh = part.mesh
		batch.multimesh.instance_count = picks.size()
		batch.material_override = part.material_override
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.set_meta("cable", String(part.name) == "Cable")
		holder.add_child(batch)
		batches.append(batch)
		part.queue_free()
	var foot := Vector3(0, -0.45 - 0.02, 0)
	var memo := {"alive": -1}
	var pose := func(t: float) -> void:
		# Pousadas todas, só se mexe nelas quando um tijolo se parte.
		if t > 0.75 + FRAME_FALL and t < seconds:
			if memo.alive == field.alive_count:
				return
			memo.alive = field.alive_count
		for k in picks.size():
			var wait: float = 0.6 * float(k) / picks.size() + 0.12 * Rules.float_scatter(k, 12.9898)
			var fall: float = clampf((t - wait) / FRAME_FALL, 0.0, 1.0)
			var rise: float = clampf((t - seconds - wait * 0.5) / FRAME_FALL, 0.0, 1.0)
			var up: float = FRAME_HIGH * (pow(1.0 - fall, 2.0) + rise * rise)
			var shown: bool = fall > 0.0 and rise < 1.0 and field.is_alive(picks[k])
			var at: Vector3 = field.positions[picks[k]] + foot + Vector3(0, up, 0)
			for batch in batches:
				var basis := Basis.from_scale(Vector3.ONE * 0.000001)
				if batch.get_meta("cable"):
					if shown and up > 0.0:
						basis = Basis.IDENTITY
					batch.multimesh.set_instance_transform(k, Transform3D(basis, at + Vector3(0, 0.72 * FRAME_SCALE.y + FRAME_HIGH * 0.5, 0)))
				else:
					if shown:
						basis = Basis.from_scale(FRAME_SCALE)
					batch.multimesh.set_instance_transform(k, Transform3D(basis, at))
	pose.call(0.0)
	var tween := holder.create_tween()
	tween.tween_method(pose, 0.0, seconds + 1.0, seconds + 1.0)
	tween.tween_callback(holder.queue_free)
	return true

## COURAÇA: o cristal fecha-se sobre o castelo (o plating_flash do jogo, em 3D).
func siege_plating(points: Array, crystals: bool = true) -> void:
	var color: Color = Rules.power_color("plating")
	var pale := Color("e8fbff")
	if points.is_empty():
		return
	var middle := Vector3.ZERO
	for p in points:
		middle += p
	middle /= points.size()
	for index in range(points.size() if crystals else 0):
		if index % 2 != 0 or effects.size() >= effect_limit:
			continue
		var crystal = Node3D.new()
		add_child(crystal)
		crystal.position = points[index] + Vector3(0, 0.75, 0)
		cone(crystal, Vector3(0, 0.14, 0), 0.14, 0.28, Color(color, 0.85), true, 6)
		var under = cone(crystal, Vector3(0, -0.1, 0), 0.14, 0.2, Color(pale, 0.85), true, 6)
		under.rotation.x = PI
		effects.append({"node": crystal, "v": Vector3(0, 0.25, 0), "ttl": 0.9, "life": 0.9, "gravity": false, "base": Vector3.ONE, "keep": true, "spin_y": true})
	var sheet = torus(self, Vector3(middle.x, 0.45, middle.z), 1.0, 0.08, Color(pale, 0.9), true)
	effects.append({"node": sheet, "v": Vector3.ZERO, "ttl": 0.7, "life": 0.7, "gravity": false, "base": Vector3.ONE * 10.0, "grow": true, "tint": color})
	flash(middle + Vector3(0, 1.2, 0), color, 5.0, 0.6, 13.0)

## PILHAGEM: uma cortina de luz atravessa o mapa do castelo inimigo para o teu (o plunder_flash).
func siege_plunder(from: Vector3, to: Vector3) -> void:
	var color: Color = Rules.power_color("plunder")
	var pale := Color("fff0c8")
	var travel: Vector3 = Vector3(to.x - from.x, 0, to.z - from.z)
	var seconds := 1.1
	var curtain = Node3D.new()
	add_child(curtain)
	curtain.position = Vector3(from.x, 0, from.z)
	curtain.rotation.y = atan2(travel.x, travel.z)
	var span := 26.0
	box(curtain, Vector3(0, 1.7, 0), Vector3(span, 3.4, 0.1), Color(color, 0.45), true, 0.02)
	box(curtain, Vector3(0, 1.7, 0), Vector3(span, 3.8, 0.35), Color(color, 0.18), true, 0.02)
	segment(curtain, Vector3(-span * 0.5, 3.44, 0), Vector3(span * 0.5, 3.44, 0), 0.12, 0.12, Color(pale, 0.95), true)
	box(curtain, Vector3(0, 0.05, 0), Vector3(span, 0.04, 1.6), Color(pale, 0.5), true, 0.02)
	effects.append({"node": curtain, "v": travel / seconds, "ttl": seconds, "life": seconds, "gravity": false, "base": Vector3.ONE, "keep": true})
	emitter(from + Vector3(0, 0.6, 0), pale, 22, 0.7, 3.0, 85.0, 0.34, -1.2, Vector3.UP)
	flash(from + Vector3(0, 1.6, 0), color, 6.0, 0.5, 16.0)
	shake(0.4)

## Os tijolos roubados a assentar no castelo (o plunder_land do jogo, em 3D).
func siege_plunder_land(points: Array) -> void:
	var color: Color = Rules.power_color("plunder")
	for index in range(points.size()):
		if effects.size() >= effect_limit:
			break
		var ring = torus(self, points[index] - Vector3(0, 0.35, 0), 0.3, 0.035, Color(color, 0.8), true)
		effects.append({"node": ring, "v": Vector3.ZERO, "ttl": 0.4, "life": 0.4, "gravity": false, "base": Vector3.ONE * 1.6, "grow": true, "tint": color})

## Uma onda da SINGULARIDADE: a frente de choque do jogo, mas tão larga que varre o mapa todo,
## a fechar-se sobre quem a lançou.
func siege_wave(at: Vector3, index: int, seconds: float, reach: float) -> void:
	var color: Color = Rules.power_color("singularity")
	var pale := Color("ffeccb")
	if effects.size() + 3 >= effect_limit:
		return
	var front = Node3D.new()
	add_child(front)
	var band = torus(front, Vector3.ZERO, 1.0, 0.011, Color(pale, 0.95), true)
	var halo = torus(front, Vector3.ZERO, 1.0, 0.03, Color(color, 0.28), true)
	halo.scale = Vector3(1, 1.8, 1)
	var trail = torus(front, Vector3(0, 0.3, 0), 0.93, 0.02, Color(color, 0.2), true)
	trail.scale = Vector3(1, 1.2, 1)
	var skirt = torus(front, Vector3(0, -0.22, 0), 1.0, 0.026, Color(color, 0.5), true)
	skirt.scale = Vector3(1, 2.4, 1)
	var sky: float = 8.0 - index * 1.6
	front.position = Vector3(at.x, sky, at.z)
	front.scale = Vector3(reach, 1.0, reach)
	effects.append({"node": front, "v": Vector3(0, -(sky - 0.45) / seconds, 0), "ttl": seconds, "life": seconds, "gravity": false, "base": Vector3(reach, 1.0, reach)})
	for i in range(6):
		if effects.size() >= effect_limit:
			break
		var angle = i * TAU / 6.0 + index * 0.4
		var edge: Vector3 = at + Vector3(cos(angle), 0, sin(angle)) * minf(reach * 0.35, 30.0)
		var inward: Vector3 = (at - edge).normalized()
		emitter(Vector3(edge.x, 0.3, edge.z), color, 10, 0.75, 6.0, 22.0, 0.3, -1.0, Vector3(inward.x, 0.25, inward.z))
	flash(at + Vector3(0, 2.4, 0), color, 5.0 + index * 1.5, 0.3, 14.0)
	shake(0.3 + index * 0.12)

## O fim da SINGULARIDADE: o núcleo larga a onda de choque do jogo, uma muralha de força que sai de quem a lançou e
## corre até `reach` metros a `speed` metros por segundo. A do ECLIPSE novo é a dele, com as lâminas na frente.
func siege_shock(caster, at: Vector3, reach: float, speed: float) -> void:
	var color: Color = Rules.power_color("singularity")
	var deep: Color = color.darkened(0.55)
	var pale := Color("f1e2ff")
	var life: float = reach / speed
	if caster != null and is_instance_valid(caster) and Shards.of(caster.robot) != null:
		void_wave(caster.robot, at, reach, life, 5.6, 3.4)
	elif effects.size() + 5 < effect_limit:
		for wall in [[deep, 1.03, 5.4], [pale, 1.0, 3.7], [color.lightened(0.35), 1.045, 6.0], [color.lightened(0.15), 0.96, 0.6]]:
			var front = mesh(self, shock_wall_shape(), at, wall[0], true)
			effects.append({"node": front, "v": Vector3.ZERO, "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE, "expand": reach * wall[1], "height": wall[2], "energy": []})
	emitter(at + Vector3.UP * 0.6, pale, 40, 0.9, 16.0, 90.0, 0.4, -4.0, Vector3.UP)
	flash(at + Vector3.UP * 1.6, color.lightened(0.25), 9.0, 0.7, 26.0)
	shake(0.8)

# ---------------------------------------------------------------- trovões mais altos

func thunder_bolt(at: Vector2, radius: float) -> void:
	# O raio do jogo, a cair de mais alto: os castelos são mais altos do que a arena.
	var color = Rules.power_color("thunder")
	var hot = Color("f2fbff")
	if effects.size() + 8 >= effect_limit + NUMBER_ALLOWANCE:
		return
	var mark = torus(self, Vector3(at.x, 0.06, at.y), radius * 1.5, 0.05, Color(hot, 0.85), true)
	mark.scale = Vector3.ONE * 1.6
	effects.append({"node": mark, "v": Vector3.ZERO, "ttl": 0.26, "life": 0.26, "gravity": false, "base": Vector3.ONE * 0.9, "grow": false, "tint": color})
	pending.append({"time": 0.14, "call": func(): thunder_stroke(at, color, hot, 1.0, 0.11)})
	pending.append({"time": 0.27, "call": func(): thunder_stroke(at, color, hot, 0.62, 0.08)})
	pending.append({"time": 0.37, "call": func(): thunder_stroke(at, color, hot, 0.34, 0.06)})
	pending.append({"time": 0.16, "call": func(): thunder_land(at, radius, color, hot)})
	var column = cylinder(self, Vector3(at.x, SIEGE_BOLT_TOP * 0.5, at.y), radius * 0.45, SIEGE_BOLT_TOP, Color(color, 0.45), true, 16)
	effects.append({"node": column, "v": Vector3.ZERO, "ttl": 0.6, "life": 0.6, "gravity": false, "base": Vector3.ONE, "keep": true})

func thunder_stroke(at: Vector2, color: Color, hot: Color, weight: float, life: float) -> void:
	if effects.size() >= effect_limit + NUMBER_ALLOWANCE:
		return
	var bolt = Node3D.new()
	add_child(bolt)
	var widths: Array = [0.62, 0.3, 0.5, 0.2, 0.4, 0.16, 0.3, 0.12]
	var floor_y := 0.12
	var span: float = (SIEGE_BOLT_TOP - floor_y) / float(widths.size())
	for step in range(widths.size()):
		var low := floor_y + step * span
		var wide: float = float(widths[widths.size() - 1 - step]) * weight * 1.6
		var kink = Vector2(0.09 if step % 2 == 0 else -0.09, 0.06 if step % 3 == 0 else -0.04) * weight * 2.0
		cylinder(bolt, Vector3(at.x + kink.x, low + span * 0.5, at.y + kink.y), wide * 0.5, span, Color(color, 0.32), true, 10)
	var core: float = 0.15 * weight * 1.6
	cylinder(bolt, Vector3(at.x, (floor_y + SIEGE_BOLT_TOP) * 0.5, at.y), core * 0.5, SIEGE_BOLT_TOP - floor_y, Color(hot, 1.0), true, 8)
	effects.append({"node": bolt, "v": Vector3.ZERO, "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE, "keep": true})

# ---------------------------------------------------------------- muralha do jogo (blocos de aço)

## A MURALHA do jogo: blocos de aço do kit (fx_wall_block) com a energia da equipa, de
## `a` a `b`, com `height` de altura. Devolve o nó (sobe e desce com o tempo).
func siege_walls(a: Vector3, b: Vector3, height: float, team: int) -> Node3D:
	var walls = Node3D.new()
	walls.name = "Muralha"
	add_child(walls)
	var paint = {"shell": Color("5b6573"), "metal": Color("9aa7b5"), "glow": CYAN if team == 0 else CORAL, "dark": Color("262b36"), "wear": 0.55}
	var span: float = a.distance_to(b)
	var along: Vector3 = (b - a) / maxf(span, 0.001)
	var count: int = maxi(1, int(round(span / 0.5)))
	var probe = Node3D.new()
	Robots.prop(self, probe, "fx_wall_block", ["fx_wall_block"], paint.duplicate())
	var box_size := Vector3(0.5, 0.6, 0.34)
	for child in probe.get_children():
		if child is MeshInstance3D and child.mesh != null:
			box_size = (child.mesh as Mesh).get_aabb().size
			break
	probe.free()
	var tall: float = height / maxf(box_size.y, 0.05)
	for k in range(count):
		var block = Node3D.new()
		walls.add_child(block)
		block.transform = Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)).scaled(Vector3(span / count / maxf(box_size.x, 0.05), tall, 0.5 / maxf(box_size.z, 0.05))), a.lerp(b, (k + 0.5) / count))
		Robots.prop(self, block, "fx_wall_block", ["fx_wall_block"], paint.duplicate())
	return walls

# ---------------------------------------------------------------- efeitos que ficam

## O RAIO DE SOL do jogo (o tubo de luz com a espiral e os anéis), de `from` na direção `dir`.
func start_sun(from: Vector3, dir: Vector3, length: float, seconds: float, thin: bool) -> void:
	_sun_state = {"from": from, "dir": dir.normalized(), "length": length, "left": seconds, "total": seconds, "thin": thin}

## O LASER do jogo: os troços do raio (pontos em 3D, do cano ao fim). Vazio = apagado.
func set_laser(points: Array, owner = null) -> void:
	if points.is_empty() and owner != null and owner != _laser_owner:
		return
	_laser_owner = owner
	_laser_path = points

## O vórtice da SINGULARIDADE sobre quem a lançou.
func start_vortex(at: Vector3, seconds: float) -> void:
	_vortex_state = {"at": at, "left": seconds, "total": seconds}

## O ECLIPSE novo largou a singularidade: já não a tem na garra; volta para ele passados `seconds`.
func hold_void(robot: Node, seconds: float) -> void:
	Shards.summon(robot, Shards.THROWN)
	after(robot, seconds, func(it: Node) -> void: Shards.summon(it, Shards.REST))

## Daqui a `seconds`, chama `call` com o robô, se ele ainda existir (a partida pode ter acabado entretanto).
func after(robot: Node, seconds: float, call: Callable) -> void:
	if not is_instance_valid(robot):
		return
	var id: int = robot.get_instance_id()
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		var it := instance_from_id(id) as Node
		if it != null:
			call.call(it))

## A preparação da ultimate do jogo: o anel com o selo que se fecha sobre o robô.
func start_windup(caster, id: String, seconds: float) -> void:
	_windup_state = {"caster": caster, "id": id, "left": seconds, "total": seconds}
	Wings.spread(caster.robot, true, seconds)      # as asas do HÉLIO novo abrem-se
	Shards.summon(caster.robot, Shards.CALLED)     # as lâminas do ECLIPSE novo fazem-se coroa
	if id == "singularity":
		if Shards.of(caster.robot) != null:
			Rules.color_overrides[id] = Shards.tone_of(caster.robot)
		else:
			Rules.color_overrides.erase(id)
		tint_vortex(_vortex, caster.robot)

func stop_windup(caster = null) -> void:
	var drummer = caster if caster != null else _windup_state.get("caster")
	if drummer != null and is_instance_valid(drummer):
		Floater.roll(drummer.robot, 0.0)      # os tambores do FAÍSCA novo dão a última batida
		after(drummer.robot, 1.6, func(robot: Node) -> void:
			Wings.spread(robot, false)
			if Shards.stage_of(robot) == Shards.CALLED:      # (com a singularidade no ar, é hold_void que a traz de volta)
				Shards.summon(robot, Shards.REST))
	if caster == null or _windup_state.get("caster") == caster:
		_windup_state = {}

func _step_sun(dt: float) -> void:
	var on: bool = not _sun_state.is_empty() and float(_sun_state.left) > 0.0
	_sun.visible = on
	if not on:
		return
	_sun_state.left = float(_sun_state.left) - dt
	var from: Vector3 = _sun_state.from
	var dir: Vector3 = _sun_state.dir
	_sun.position = from
	var level := Vector2(dir.x, dir.z)
	_sun.rotation = Vector3(0, -level.angle(), atan2(dir.y, level.length()))
	var beat = 1.0 + sin(clock * 26.0) * 0.06
	var fade = clampf(float(_sun_state.left) / 0.25, 0.35, 1.0)
	var girth = beat * fade * (0.53 if bool(_sun_state.thin) else 1.0) * 2.6
	_sun.scale = Vector3(float(_sun_state.length), girth, girth)
	_sun.get_node("Spiral").rotation.x = clock * 6.0
	for i in range(4):
		var halo: Node3D = _sun.get_node("Ring%d" % i)
		halo.position.x = fmod(0.1 + i * 0.25 + clock * 0.55, 1.0)
		halo.scale = Vector3.ONE * (1.0 + sin(clock * 9.0 + i) * 0.12)
	if fmod(clock, 0.1) < dt:
		emitter(from, Color("fff4d2"), 10, 0.4, 7.0, 24.0, 0.3, -1.5, dir)
		shake(0.28)

func _step_laser(_dt: float) -> void:
	var legs: int = _laser_path.size() - 1
	_beam.visible = legs > 0
	if legs <= 0:
		return
	var flicker = 1.0 + sin(clock * 30.0) * 0.14
	for leg in range(2):
		var limb: Node3D = _beam.get_node("Leg%d" % leg)
		limb.visible = leg < legs
		if not limb.visible:
			continue
		var a: Vector3 = _laser_path[leg]
		var b: Vector3 = _laser_path[leg + 1]
		var travel := Vector2(b.x - a.x, b.z - a.z)
		var drop: float = b.y - a.y
		limb.position = a
		limb.rotation = Vector3(0.0, -travel.angle(), atan2(drop, travel.length()))
		limb.scale = Vector3(sqrt(travel.length_squared() + drop * drop), flicker * 1.5, flicker * 1.5)
		if leg == legs - 1 and fx != null and fmod(clock, 0.05) < _dt:
			var back = Vector3(-travel.x, 0.6, -travel.y).normalized()
			fx.sparks(b, Color("ffd23f"), 3, 4.5, 0.06, 0.22, back, 70.0, -5.0)
			fx.sparks(b, Color("ff8a3c"), 2, 3.5, 0.05, 0.2, back, 80.0, -5.0)

func _step_vortex(dt: float) -> void:
	var on: bool = not _vortex_state.is_empty() and float(_vortex_state.left) > 0.0
	_vortex.visible = on
	if not on:
		return
	_vortex_state.left = float(_vortex_state.left) - dt
	var at: Vector3 = _vortex_state.at
	var draw_in = clampf(1.0 - float(_vortex_state.left) / float(_vortex_state.total), 0.0, 1.0)
	var glow: Color = Rules.power_color("singularity")
	_vortex.position = at + Vector3(0, 2.2, 0)
	_vortex.scale = Vector3.ONE * lerpf(0.9, 2.0, draw_in) * (1.0 + sin(clock * 24.0) * 0.03)
	_vortex.get_node("Disc").rotation.y = clock * lerpf(2.6, 9.5, draw_in)
	_vortex.get_node("Rim").scale = Vector3.ONE * (1.0 + sin(clock * 17.0) * 0.07)
	_vortex.get_node("Halo").scale = Vector3.ONE * (1.0 + sin(clock * 11.0) * 0.12)
	_vortex.get_node("Core").scale = Vector3.ONE * lerpf(0.8, 1.15, draw_in)
	for i in range(4):
		var lance: Node3D = _vortex.get_node("Lance%d" % i)
		lance.rotation.y = -(i * TAU / 4.0 + clock * lerpf(1.4, 5.0, draw_in))
		lance.position = Vector3(cos(-lance.rotation.y) * 1.05, 0, sin(-lance.rotation.y) * 1.05)
	if fmod(clock, 0.09) < dt and effects.size() + 3 < effect_limit:
		var wave = torus(self, at + Vector3(0, 1.5, 0), 1.0, 0.07, Color(glow, 0.55), true)
		var width = lerpf(5.0, 2.4, draw_in)
		wave.scale = Vector3(width, 0.3, width)
		effects.append({"node": wave, "v": Vector3.ZERO, "ttl": 0.5, "life": 0.5, "gravity": false, "base": Vector3(width, 0.3, width)})
		flash(at + Vector3(0, 1.4, 0), glow, 1.6 + draw_in * 3.0, 0.22, 7.5)
		shake(0.1 + draw_in * 0.22)

func _step_windup(dt: float) -> void:
	var on: bool = not _windup_state.is_empty() and float(_windup_state.left) > 0.0 and is_instance_valid(_windup_state.caster)
	_windup.visible = on
	if not on:
		return
	_windup_state.left = float(_windup_state.left) - dt
	var caster = _windup_state.caster
	var id: String = _windup_state.id
	var pilot: Vector3 = caster.global_position
	_windup.position = pilot
	var wind = clampf(1.0 - float(_windup_state.left) / float(_windup_state.total), 0.0, 1.0)
	_windup.scale = Vector3.ONE * lerpf(2.2, 0.95, smoothstep(0.0, 0.82, wind))
	_windup.rotation.y = clock * lerpf(1.6, 5.2, wind)
	if id == "thunder":
		Floater.roll(caster.robot, maxf(wind, 0.001))      # os tambores do FAÍSCA novo acendem-se um a um
	var glow: Color = Rules.power_color(id)
	var identity: Dictionary = CombatFinish.signature_for(id)
	var seal: MeshInstance3D = _windup.get_node("Seal")
	var seal_mat: ShaderMaterial = seal.material_override
	seal_mat.set_shader_parameter("emblem", float(identity.emblem))
	seal_mat.set_shader_parameter("motif", float(identity.motif))
	seal_mat.set_shader_parameter("rank", identity.rank)
	seal_mat.set_shader_parameter("tint", identity.tint)
	seal_mat.set_shader_parameter("hot", glow.lightened(0.35))
	seal_mat.set_shader_parameter("strength", 0.4 + wind * 0.55)
	seal_mat.set_shader_parameter("detail_quality", 0.0 if quality_level == 0 else 1.0)
	if id.begins_with("b_"):
		glow = glow.lerp(Color("fff4d8"), 0.15)
		_windup.rotation.y = -clock * 5.5
		_windup.scale.y = 1.25 + 0.15 * sin(clock * 18)
	if camera != null and is_instance_valid(camera):
		seal.global_transform = Transform3D(camera.global_basis.scaled(Vector3.ONE * lerpf(1.25, 0.95, wind)), pilot + Vector3(0, 1.1, 0))
	for part in _windup.get_children():
		if part is MeshInstance3D:
			if part.name == "Seal":
				continue
			var energy = part.material_override
			if not (energy is ShaderMaterial and energy.shader == ENERGY):
				energy = ShaderMaterial.new()
				energy.shader = ENERGY
				part.material_override = energy
			energy.set_shader_parameter("tint", glow)
			energy.set_shader_parameter("strength", 0.35 + 0.65 * wind)
			energy.set_shader_parameter("detail_quality", 0.0 if quality_level == 0 else 1.0)
	if fmod(clock, 0.14) < dt:
		var ring_at: Vector3 = pilot + Vector3(cos(clock * 5.0), 0, sin(clock * 5.0)) * lerpf(2.4, 0.8, wind)
		emitter(Vector3(ring_at.x, 0.15, ring_at.z), glow, 4 if quality_level == 0 else 8, 0.45, 1.6 + wind * 2.4, 16.0, 0.20, -2.5, Vector3.UP)
		flash(pilot + Vector3(0, 1.0, 0), glow, 1.2 + wind * 3.5, 0.2, 6.0)

## Os efeitos que ficam, feitos como no jogo (ArenaView.build_power_effects): raio de sol,
## vórtice, preparação da ultimate e laser. Escondidos até serem precisos.
func _build_standing() -> void:
	var root = Node3D.new()
	root.name = "QueFicam"
	add_child(root)
	_sun = Node3D.new()
	_sun.name = "SunRay"
	root.add_child(_sun)
	for layer in [[0.13, Color("fff3c7")], [0.42, Color("ffca0b")], [0.56, Color("ff701a")], [0.66, Color(Color("ff9a3c"), 0.16)]]:
		var tube = cylinder(_sun, Vector3(0.5, 0, 0), float(layer[0]), 1.0, layer[1], true, 20)
		tube.rotation.z = PI * 0.5
	var spiral = Node3D.new()
	spiral.name = "Spiral"
	_sun.add_child(spiral)
	for k in range(36):
		var along = (k + 0.5) / 36.0
		var turn = k * 0.9
		var band = box(spiral, Vector3(along, cos(turn) * 0.6, sin(turn) * 0.6), Vector3(0.022, 0.1, 0.1), Color("fff1c2"), true, 0.01)
		band.rotation.x = turn
	for i in range(4):
		var halo = torus(_sun, Vector3(0.1 + i * 0.25, 0, 0), 0.62, 0.06, Color("ff9a3c"))
		halo.name = "Ring%d" % i
		halo.rotation.z = PI * 0.5
	_sun.hide()
	_vortex = Node3D.new()
	_vortex.name = "Vortex"
	root.add_child(_vortex)
	var core = sphere(_vortex, Vector3.ZERO, Vector3.ONE * 0.74, Color("04050a"), false)
	core.name = "Core"
	sphere(_vortex, Vector3.ZERO, Vector3.ONE * 1.12, Color("05070d", 0.45), false)
	var rim = torus(_vortex, Vector3.ZERO, 0.52, 0.09, Color("fff3d8"), true)
	rim.name = "Rim"
	rim.rotation.x = 0.16
	var rim_glow = torus(_vortex, Vector3.ZERO, 0.6, 0.2, Color("ffc46a", 0.45), true)
	rim_glow.name = "Halo"
	rim_glow.rotation.x = 0.16
	var disc = Node3D.new()
	disc.name = "Disc"
	_vortex.add_child(disc)
	for i in range(3):
		var ring = torus(disc, Vector3(0, -0.04 * i, 0), 0.88 + i * 0.36, 0.075 - i * 0.014, Color(Rules.power_color("singularity"), 0.95 - i * 0.2), true)
		ring.name = "Ring%d" % i
		ring.scale = Vector3(1, 0.18, 1)
		ring.rotation.x = 0.13 + i * 0.05
	for i in range(4):
		var angle = i * TAU / 4.0
		var lance = box(_vortex, Vector3(cos(angle) * 1.05, 0, sin(angle) * 1.05), Vector3(0.9, 0.035, 0.035), Color("ffd79a"), true, 0.01)
		lance.name = "Lance%d" % i
		lance.rotation.y = -angle
	_vortex.hide()
	_windup = Node3D.new()
	_windup.name = "Windup"
	root.add_child(_windup)
	var seal = MeshInstance3D.new()
	seal.name = "Seal"
	var seal_mesh = QuadMesh.new()
	seal_mesh.size = Vector2(1.65, 1.65)
	seal.mesh = seal_mesh
	seal.rotation.x = -PI * 0.5
	seal.position.y = 0.065
	seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var seal_mat = ShaderMaterial.new()
	seal_mat.shader = CombatFinish.FRONT
	seal_mat.set_shader_parameter("age", 0.25)
	seal.material_override = seal_mat
	_windup.add_child(seal)
	torus(_windup, Vector3(0, 0.5, 0), 0.9, 0.05, Color(GOLD, 0.7), true)
	for i in range(4):
		var angle = i * TAU / 4
		cylinder(_windup, Vector3(cos(angle) * 0.9, 0.5, sin(angle) * 0.9), 0.07, 0.5, Color(GOLD, 0.6), true, 10)
	torus(_windup, Vector3(0, 0.055, 0), 1.04, 0.022, Color(GOLD, 0.7), true)
	for spoke in range(8):
		var bearing = spoke * TAU / 8.0
		var mark = box(_windup, Vector3(cos(bearing) * 1.04, 0.06, sin(bearing) * 1.04), Vector3(0.20, 0.025, 0.035), Color(GOLD, 0.7), true, 0.006)
		mark.rotation.y = -bearing
	_windup.hide()
	_beam = Node3D.new()
	_beam.name = "Beam"
	root.add_child(_beam)
	for leg in range(2):
		var limb = Node3D.new()
		limb.name = "Leg%d" % leg
		_beam.add_child(limb)
		var core_tube = cylinder(limb, Vector3(0.5, 0, 0), 0.06, 1.0, Color("fff6ea"), true, 12)
		core_tube.rotation.z = PI * 0.5
		var body_tube = cylinder(limb, Vector3(0.5, 0, 0), 0.12, 1.0, Rules.power_color("laser"), true, 14)
		body_tube.rotation.z = PI * 0.5
		var glow_tube = cylinder(limb, Vector3(0.5, 0, 0), 0.19, 1.0, Color(Rules.power_color("laser").lightened(0.2), 0.3), true, 14)
		glow_tube.rotation.z = PI * 0.5
	_beam.hide()
	for piece in root.get_children():
		energize(piece)
