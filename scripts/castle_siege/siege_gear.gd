extends Node3D
## O equipamento em campo (siege_arsenal.gd): as GRANADAS (atiradas em arco, ressaltam e
## rebentam ao fim de pouco, ou logo se baterem num robô inimigo), as do LANÇA-GRANADAS (rebentam
## ao bater), as MINAS (no chão, armam-se e rebentam quando um inimigo passa) e as ARMADILHAS DE
## CHOQUE (atordoam quem as pisa).
##
## Sem rede, ou no anfitrião, rebentam a sério (dano e tijolos pelo combate). No P2 (`visual_only`)
## só se veem: o anfitrião manda onde e quando rebentaram (boom).

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const SiegeArsenal = preload("res://scripts/castle_siege/siege_arsenal.gd")
const GameFeel = preload("res://scripts/settings/game_feel.gd")

signal spawned(caster, kind: String, target: Dictionary, id: int)
signal boomed(id: int, pos: Vector3)

const GRAVITY := 20.0
const LAUNCHER := {"radius": 2.6, "damage": 45.0, "levels": 2}

var view
var combat
var gfx
var audio
var visual_only := false
var items: Array = []        # {id, kind, owner, node, light, pos, vel, age, armed, life, ...}
var _next_id := 1

func setup(p_view) -> void:
	view = p_view
	combat = view.combat
	gfx = view.gfx
	audio = view.audio
	name = "Equipamento"

## Para onde vai o equipamento `kind` se for usado agora.
func aim(c, kind: String) -> Dictionary:
	if kind == "granada":
		var dir: Vector3 = c.aim_dir(0.0)
		return {"from": c.eye() + dir * 0.7, "vel": dir * 17.0 + Vector3(0, 5.0, 0)}
	var p: Vector3 = c.global_position + c.forward() * 1.8
	var g: float = combat.ground(p + Vector3(0, 1.6, 0), 4.0)
	p.y = g if g > -999.0 else c.global_position.y
	return {"point": p}

## Atira a granada, põe a mina ou a armadilha. `id` vem do anfitrião (no P2).
func throw(c, kind: String, t: Dictionary, id: int = -1) -> bool:
	if c == null or not is_instance_valid(c):
		return false
	if id < 0:
		id = _next_id
		_next_id += 1
	var d: Dictionary = SiegeArsenal.gear(kind)
	var color: Color = Config.team_color(int(c.team))
	var it := {"id": id, "kind": kind, "owner": c, "team": int(c.team), "age": 0.0, "armed": false, "done": false}
	match kind:
		"granada", "lanca":
			it.pos = t.get("from", c.eye())
			it.vel = t.get("vel", Vector3.ZERO)
			it.fuse = float(d.get("fuse", 1.7)) if kind == "granada" else 6.0
			it.node = _ball(color, 0.16 if kind == "granada" else 0.13)
		"mina", "choque":
			it.pos = t.get("point", c.global_position)
			it.life = float(d.get("life", 40.0))
			it.node = _plate(kind, color)
		_:
			return false
	add_child(it.node)
	(it.node as Node3D).global_position = it.pos
	items.append(it)
	spawned.emit(c, kind, t, id)
	if kind != "lanca":
		_sound("click_002" if kind != "granada" else "", it.pos)
	return true

## O LANÇA-GRANADAS: uma granada que sai de `from` com a velocidade `vel`.
func lob(c, from: Vector3, vel: Vector3, id: int = -1) -> bool:
	return throw(c, "lanca", {"from": from, "vel": vel}, id)

## (P2) o anfitrião diz que o equipamento `id` rebentou em `pos`.
func boom(id: int, pos: Vector3) -> void:
	for it in items:
		if int(it.id) == id:
			if not bool(it.done):
				if String(it.kind) == "choque":
					it.done = true
					_zap(pos)
				else:
					_explode(it, pos, true)
			return

func _physics_process(dt: float) -> void:
	for it in items.duplicate():
		if bool(it.done):
			continue
		it.age = float(it.age) + dt
		match String(it.kind):
			"granada", "lanca":
				_fly(it, dt)
			"mina", "choque":
				_watch(it, dt)
	for it in items.duplicate():
		if bool(it.done):
			items.erase(it)
			if is_instance_valid(it.node):
				(it.node as Node).queue_free()

## A granada em arco: cai, ressalta no mapa (a de mão) ou rebenta ao bater (a do lança-granadas).
func _fly(it: Dictionary, dt: float) -> void:
	var pos: Vector3 = it.pos
	var vel: Vector3 = it.vel
	vel.y -= GRAVITY * dt
	if absf(vel.y) < 2.0 and float(it.age) > 0.3:
		# A rolar no chão: trava aos poucos.
		var flat := Vector2(vel.x, vel.z) * maxf(0.0, 1.0 - 2.5 * dt)
		vel.x = flat.x
		vel.z = flat.y
	var to: Vector3 = pos + vel * dt
	var hit: Dictionary = combat.trace(it.owner if is_instance_valid(it.owner) else null, pos, (to - pos).normalized(), pos.distance_to(to) + 0.12)
	if bool(hit.hit):
		var enemy: bool = hit.robot != null and int(hit.robot.team) != int(it.team)
		if String(it.kind) == "lanca" or enemy or (hit.field != null and int(hit.field.team) != int(it.team) and String(it.kind) == "lanca"):
			_explode(it, hit.pos + (hit.normal as Vector3) * 0.2)
			return
		# Ressalta (perde força: nas paredes quase toda) e rola.
		var n: Vector3 = hit.normal
		vel = vel.bounce(n) * (0.45 if n.y > 0.6 else 0.22)
		to = hit.pos + n * 0.12
		if vel.length() < 1.2:
			vel = Vector3.ZERO
	it.pos = to
	it.vel = vel
	(it.node as Node3D).global_position = to
	(it.node as Node3D).rotate_object_local(Vector3(1, 0, 0), dt * 9.0)
	var blink: MeshInstance3D = (it.node as Node3D).get_node_or_null("Luz")
	if blink != null:
		blink.visible = int(float(it.age) * (8.0 if float(it.age) > float(it.fuse) - 0.6 else 4.0)) % 2 == 0
	if float(it.age) >= float(it.fuse) or to.y < -60.0:
		_explode(it, to)

## A mina e a armadilha: armam-se, esperam por um inimigo por perto e acabam ao fim de um tempo.
func _watch(it: Dictionary, dt: float) -> void:
	var node: Node3D = it.node
	if not bool(it.armed) and float(it.age) > 0.9:
		it.armed = true
	var blink: MeshInstance3D = node.get_node_or_null("Luz")
	if blink != null:
		blink.visible = bool(it.armed) and int(float(it.age) * 2.5) % 2 == 0
	if float(it.age) > float(it.life):
		it.done = true
		if gfx != null:
			gfx.dust(it.pos, Color("8a8580"), 4, 0.5, 0.8, 0.4)
		return
	if visual_only or not bool(it.armed):
		return
	var d: Dictionary = SiegeArsenal.gear(String(it.kind))
	var reach: float = 1.6 if String(it.kind) == "mina" else 1.4
	for r in combat.enemy_robots(int(it.team)):
		var rel: Vector3 = r.global_position - (it.pos as Vector3)
		if Vector2(rel.x, rel.z).length() < reach and absf(rel.y) < 1.6:
			if String(it.kind) == "mina":
				_explode(it, (it.pos as Vector3) + Vector3(0, 0.3, 0))
			else:
				_shock(it, d)
			return

## Rebenta: no anfitrião faz dano e parte tijolos; no P2 só se vê (até o anfitrião dizer).
func _explode(it: Dictionary, at: Vector3, from_host: bool = false) -> void:
	if bool(it.done):
		return
	if visual_only and not from_host and String(it.kind) == "mina":
		return
	it.done = true
	var kind: String = it.kind
	var d: Dictionary = LAUNCHER if kind == "lanca" else SiegeArsenal.gear(kind)
	var owner = it.owner if is_instance_valid(it.owner) else null
	var color: Color = SiegeArsenal.color("granadas" if kind == "lanca" else kind)
	if owner != null:
		combat.explode(owner, at, float(d.get("radius", 3.0)), int(d.get("levels", 2)), "power", float(d.get("damage", 50.0)), color, "blast")
	elif gfx != null:
		gfx.siege_explosion(at, float(d.get("radius", 3.0)), color)
	if gfx != null:
		gfx.shake_level(GameFeel.Level.POWER)
	if not visual_only:
		boomed.emit(int(it.id), at)

## A armadilha de choque: atordoa e tira um pouco de vida a quem a pisou.
func _shock(it: Dictionary, d: Dictionary) -> void:
	it.done = true
	var owner = it.owner if is_instance_valid(it.owner) else null
	var at: Vector3 = it.pos
	for r in combat.enemy_robots(int(it.team)):
		var rel: Vector3 = r.global_position - at
		if Vector2(rel.x, rel.z).length() < float(d.get("radius", 2.4)) and absf(rel.y) < 1.8:
			if owner != null:
				combat.strike_robot(owner, r, float(d.get("damage", 15.0)), at + Vector3(0, 0.3, 0))
			r.stun(float(d.get("stun", 2.4)))
	_zap(at)
	boomed.emit(int(it.id), at)

func _zap(at: Vector3) -> void:
	if gfx != null and gfx.fx != null:
		for k in 14:
			var a: float = TAU * k / 14.0
			gfx.fx.emit("glow", at + Vector3(cos(a) * 0.6, 0.3, sin(a) * 0.6), Vector3(cos(a) * 3.0, 4.0, sin(a) * 3.0), Color(1.0, 0.92, 0.35, 0.95), 0.45, 0.05, 0.35)
	_sound("stun", at)

func _sound(sound: String, at: Vector3) -> void:
	if sound == "" or audio == null:
		return
	if sound.begins_with("click"):
		audio.play_at("k:" + sound, at, -6.0)
	else:
		audio.play_at(sound, at, -2.0)

# ---------------------------------------------------------------- o desenho

func _ball(color: Color, radius: float) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.18, 0.2)
	mat.metallic = 0.6
	mat.roughness = 0.35
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	root.add_child(_light(color, radius * 0.55, Vector3(0, radius * 0.75, 0)))
	return root

func _plate(kind: String, color: Color) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.34 if kind == "mina" else 0.5
	mesh.bottom_radius = mesh.top_radius + 0.04
	mesh.height = 0.08
	mesh.radial_segments = 16
	mi.mesh = mesh
	mi.position.y = 0.04
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.13, 0.14, 0.16) if kind == "mina" else Color(0.22, 0.2, 0.1)
	mat.metallic = 0.5
	mat.roughness = 0.4
	mat.emission_enabled = kind == "choque"
	mat.emission = Color(1.0, 0.85, 0.2) * 0.35
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	root.add_child(_light(color if kind == "mina" else Color(1.0, 0.9, 0.3), 0.07, Vector3(0, 0.11, 0)))
	return root

func _light(color: Color, radius: float, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Luz"
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color.lerp(Color.WHITE, 0.3)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	return mi
