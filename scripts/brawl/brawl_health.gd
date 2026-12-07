extends Node3D
## Os PONTOS DE VIDA do MATA-MATA: caixas de reparação verdes, espalhadas pelo mapa (COUNT_HALF de um
## lado da diagonal e o seu espelho, como a planta). Passar por cima de uma com a vida incompleta dá
## HEAL da vida máxima; a caixa volta passado RESPAWN segundos. Os bots com pouca vida vão buscá-las
## (brawl_bot); quem joga vê "+N VIDA".
## A CAIXA-SURPRESA (brawl_powers) é uma destas, falsa: igual às outras, rebenta no primeiro inimigo de
## quem a pousou que lhe tocar e desaparece (ou some passados uns segundos).

const BrawlMap = preload("res://scripts/brawl/brawl_map.gd")

const COUNT_HALF := 6            # de um lado da diagonal (o espelho dá os outros)
const HEAL := 0.45               # da vida máxima
const RESPAWN := 25.0
const REACH := 1.4               # a esta distância (no chão) apanha-se
const GREEN := Color("4ade80")

var game
var spots: Array = []            # {pos, node, kit, ready, left} (as falsas: mais trap, until, damage)
var _clock := 0.0

func setup(p_game) -> void:
	game = p_game
	name = "PontosDeVida"
	for p in pick_points(BrawlMap.trail_points(), BrawlMap.spawns(), BrawlMap.layout()):
		_make(p)

## Os sítios: pontos das trilhas espalhados (cada um o mais longe possível dos outros), longe dos
## nascimentos, dos covis e dos fossos; os de um lado da diagonal e o seu espelho (x, z) -> (z, x).
static func pick_points(trails: Array, spawns: Array, layout: Dictionary) -> Array:
	var avoid: Array = []
	for sp in spawns:
		avoid.append([Vector2(sp.x, sp.z), 9.0])
	for c in layout.get("camps", []):
		avoid.append([Vector2(float(c.at[0]), float(c.at[1])), 8.0])
	for o in layout.get("objectives", []):
		avoid.append([Vector2(float(o.at[0]), float(o.at[1])), float(o.radius) + 6.0])
	var cands: Array = []
	for p in trails:
		var q := Vector2(p.x, p.z)
		if q.x <= q.y + 6.0 or BrawlMap.in_bush(Vector3(q.x, 0.0, q.y)):
			continue
		var ok := true
		for a in avoid:
			if q.distance_to(a[0]) < float(a[1]):
				ok = false
				break
		if ok:
			cands.append(q)
	if cands.is_empty():
		return []
	# O primeiro: o mais afastado de tudo o que se evita; os outros, cada um o mais longe dos já escolhidos.
	var chosen: Array = []
	var first: Vector2 = cands[0]
	var first_d := -1.0
	for q in cands:
		var d := INF
		for a in avoid:
			d = minf(d, (q as Vector2).distance_to(a[0]))
		if d > first_d:
			first_d = d
			first = q
	chosen.append(first)
	while chosen.size() < COUNT_HALF and chosen.size() < cands.size():
		var best: Vector2 = cands[0]
		var best_d := -1.0
		for q in cands:
			var d := INF
			for c in chosen:
				d = minf(d, minf((q as Vector2).distance_to(c), (q as Vector2).distance_to(Vector2(c.y, c.x))))
			if d > best_d:
				best_d = d
				best = q
		chosen.append(best)
	var out: Array = []
	for q in chosen:
		out.append(Vector3(q.x, 0.0, q.y))
		out.append(Vector3(q.y, 0.0, q.x))
	return out

func _make(p: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.name = "Vida"
	add_child(root)
	root.position = p
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(GREEN, 0.85)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 1.02
	torus.rings = 20
	torus.ring_segments = 4
	ring.mesh = torus
	ring.material_override = glow
	ring.position.y = 0.06
	ring.scale = Vector3(1.0, 0.25, 1.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	var kit := Node3D.new()
	kit.position.y = 1.35            # acima dos arbustos (vê-se de cima)
	root.add_child(kit)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color("22a35a")
	body_mat.emission_enabled = true
	body_mat.emission = GREEN
	body_mat.emission_energy_multiplier = 1.0
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 0.5, 0.8)
	box.mesh = bm
	box.material_override = body_mat
	kit.add_child(box)
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color.WHITE
	for size in [Vector3(0.6, 0.06, 0.18), Vector3(0.18, 0.06, 0.6)]:
		var bar := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = size
		bar.mesh = b
		bar.material_override = white
		bar.position.y = 0.28
		kit.add_child(bar)
	var spot := {"pos": p, "node": root, "kit": kit, "ready": true, "left": 0.0}
	spots.append(spot)
	return spot

## A CAIXA-SURPRESA de `owner`: igual às outras; rebenta (`damage`) no primeiro inimigo que lhe toca e
## atordoa-o 1 s; some passados `seconds` segundos.
func add_trap(p: Vector3, owner, seconds: float, damage: float) -> void:
	var spot: Dictionary = _make(p)
	spot["trap"] = owner
	spot["until"] = _clock + seconds
	spot["damage"] = damage

func _remove(spot: Dictionary) -> void:
	(spot.node as Node3D).queue_free()
	spots.erase(spot)

## Alguém que não é de quem a pousou tocou na caixa falsa: rebenta.
func _spring(spot: Dictionary, victim) -> void:
	var owner = spot.trap
	var at: Vector3 = (spot.pos as Vector3) + Vector3(0, 0.8, 0)
	if owner != null and is_instance_valid(owner) and game.combat != null:
		game.combat.explode(owner, at, 2.5, 0, "power", float(spot.damage), Color("ff4757"), "blast")
	else:
		victim.take_damage(float(spot.damage), at, null)
	if victim.has_method("stun"):
		victim.stun(1.0)
	if game.fx != null:
		game.fx.explosion(at)
	if victim == game.player and not bool(game.get("spectator")) and game.pad != null:
		game.pad.toast("CAIXA-SURPRESA!")
	_remove(spot)

func _process(dt: float) -> void:
	_clock += dt
	for s in spots:
		if bool(s.ready):
			var kit: Node3D = s.kit
			kit.rotation.y = _clock * 1.6
			kit.position.y = 1.35 + sin(_clock * 2.4 + float(s.pos.x)) * 0.12

func _physics_process(dt: float) -> void:
	if game == null:
		return
	# As caixas falsas (CAIXA-SURPRESA): rebentam no primeiro inimigo de quem as pousou; somem com o tempo.
	for t in spots.duplicate():
		if t.get("trap") == null:
			continue
		if _clock > float(t.until):
			_remove(t)
			continue
		var owner = t.trap
		for r in game.robots:
			if not is_instance_valid(r) or not bool(r.alive) or r == owner or (owner != null and is_instance_valid(owner) and int(r.team) == int(owner.team)):
				continue
			if Vector2(r.global_position.x - t.pos.x, r.global_position.z - t.pos.z).length() <= REACH:
				_spring(t, r)
				break
	for s in spots:
		if s.get("trap") != null:
			continue
		if not bool(s.ready):
			s.left = float(s.left) - dt
			if float(s.left) <= 0.0:
				s.ready = true
				(s.node as Node3D).visible = true
				if game.fx != null:
					game.fx.respawn_beam(s.pos, GREEN)
			continue
		for r in game.robots:
			if not is_instance_valid(r) or not bool(r.alive):
				continue
			if float(r.health) >= float(r.max_health()) - 0.5:
				continue
			var flat := Vector2(r.global_position.x - s.pos.x, r.global_position.z - s.pos.z)
			if flat.length() > REACH:
				continue
			var amount: float = float(r.max_health()) * HEAL
			r.heal(amount)
			s.ready = false
			s.left = RESPAWN
			(s.node as Node3D).visible = false
			if game.fx != null:
				game.fx.hit_sparks(s.pos + Vector3(0, 1.0, 0), GREEN)
			if game.audio != null:
				game.audio.play_at("k:forceField_001", s.pos, -4.0, 1.3)
			if r == game.player and not bool(game.get("spectator")) and game.pad != null:
				game.pad.toast("+%d VIDA" % roundi(amount))
			break

## Para os bots: o ponto de vida pronto mais perto (até `reach` m), ou nada. As caixas falsas contam
## (é para isso que servem), menos as do próprio `for_robot`.
func nearest_ready(from: Vector3, reach: float, for_robot = null):
	var best = null
	var best_d: float = reach
	for s in spots:
		if not bool(s.ready) or (for_robot != null and s.get("trap") == for_robot):
			continue
		var d: float = from.distance_to(s.pos)
		if d < best_d:
			best_d = d
			best = s.pos
	return best
