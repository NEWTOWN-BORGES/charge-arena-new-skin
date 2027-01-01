extends Node3D
## DUELO EM 1.ª PESSOA, um contra um, na DOCA 7 (demonstração para se experimentar os movimentos).
## Junta tudo: o mapa (fps_map), os dois pilotos (fps_pilot), a arma (fps_gun), as granadas (fps_grenade, fps_smoke), o rival
## (fps_bot), o som (fps_sound) e o ecrã com os comandos (fps_hud). Ganha quem fizer 5 rondas.

const Video = preload("res://scripts/settings/video_settings.gd")
const Rules = preload("res://scripts/fps/fps_rules.gd")
const Map = preload("res://scripts/fps/fps_map.gd")
const Pilot = preload("res://scripts/fps/fps_pilot.gd")
const Gun = preload("res://scripts/fps/fps_gun.gd")
const Grenade = preload("res://scripts/fps/fps_grenade.gd")
const Smoke = preload("res://scripts/fps/fps_smoke.gd")
const Bot = preload("res://scripts/fps/fps_bot.gd")
const Sound = preload("res://scripts/fps/fps_sound.gd")
const Hud = preload("res://scripts/fps/fps_hud.gd")
const Fx = preload("res://scripts/presentation/fx.gd")
const Finish = preload("res://scripts/presentation/arena_finish.gd")
const PcLook = preload("res://scripts/presentation/pc_look.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const BLUE := Color("35bff2")
const RED := Color("f4505f")
const BOLTS := 24
const MARKS := 70
const SAVE := "user://fps_demo.cfg"

# O que os robôs pedem a quem os mostra (robots.gd, view).
var materials := {}
var shapes := {}
var theme := {"sky_low": Color("e9b795"), "sky_mid": Color("b79ab8"), "sky_top": Color("6d8fd2")}
var quality_level := 2
var key_light: DirectionalLight3D

var map
var fx
var sound
var hud
var me
var rival
var bot
var phase := "menu"                    # menu, conta, joga, ronda, fim
var frozen := true
var clock := 0.0
var left := Rules.ROUND_TIME
var score := [0, 0]
var round_no := 0
var level := 1
var skin := 0
var rival_skin := 5
var paused := false
var look_scale := 1.0
var auto_fire := false
var third := false                     # 3.ª pessoa
var upright := false                   # ao alto (no telemóvel escolhe-se: é para isso esta demonstração)
var over_target := false
var _sky: MeshInstance3D
var _bolts: MultiMesh
var _flying: Array = []
var _marks: MultiMesh
var _mark_mat: ShaderMaterial
var _mark_next := 0
var _arc: MultiMeshInstance3D
var _ring: MeshInstance3D
var _slow := 0.0
var _blob: MeshInstance3D
var _heart := 0.0
var _time := 0.0

func _ready() -> void:
	Video.enter_match(self)
	name = "Duelo"
	get_tree().quit_on_go_back = false
	randomize()
	quality_level = 2
	load_choices()
	_make_air()
	map = Map.new()
	add_child(map)
	map.build()
	fx = Fx.new()
	fx.quality = 2 if PcLook.on() else 1
	add_child(fx)
	sound = Sound.new()
	add_child(sound)
	_make_bolts()
	_make_arc()
	hud = Hud.new()
	hud.duel = self
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	layer.add_child(hud)
	turn_screen(upright)
	_wide_camera()

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func load_choices() -> void:
	var saved := ConfigFile.new()
	if saved.load(SAVE) == OK:
		skin = clampi(int(saved.get_value("fps", "skin", 0)), 0, 11)
		level = clampi(int(saved.get_value("fps", "level", 1)), 0, 2)
		look_scale = clampf(float(saved.get_value("fps", "look", 1.0)), 0.3, 3.0)
		auto_fire = bool(saved.get_value("fps", "auto", false))
		upright = bool(saved.get_value("fps", "upright", false))
		third = bool(saved.get_value("fps", "third", false))

func save_choices() -> void:
	var saved := ConfigFile.new()
	for pair in [["skin", skin], ["level", level], ["look", look_scale], ["auto", auto_fire], ["upright", upright], ["third", third]]:
		saved.set_value("fps", pair[0], pair[1])
	saved.save(SAVE)

## Pelos olhos ou por cima do ombro.
func change_view() -> void:
	third = not third
	if me != null:
		me.third = third
	save_choices()

## Ao alto ou deitado.
func turn_screen(up: bool) -> void:
	upright = up
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_PORTRAIT if up else DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	save_choices()

# ---- o ar: luz, céu, mar

func _make_air() -> void:
	var way := Vector3(-0.42, 0.52, 0.74).normalized()
	key_light = DirectionalLight3D.new()
	key_light.basis = Basis.looking_at(-way)
	key_light.light_color = Color("ffd9ae")
	key_light.light_energy = 1.25
	key_light.shadow_enabled = false
	PcLook.sun(key_light, 46.0) if PcLook.on() else null
	add_child(key_light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, 145, 0)
	fill.light_color = Color("c9d6f6")
	fill.light_energy = 0.42
	PcLook.fill(fill)
	add_child(fill)
	var air := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("e3b096")
	Finish.environment(env, quality_level)
	env.ambient_light_color = Color("c9bcc6")
	if PcLook.on():
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.010
		env.volumetric_fog_albedo = Color("ffdcc0")
		env.volumetric_fog_length = 60.0
		env.volumetric_fog_anisotropy = 0.55
		env.volumetric_fog_ambient_inject = 0.0
		env.volumetric_fog_sky_affect = 0.0
		key_light.light_volumetric_fog_energy = 1.4
	air.environment = env
	add_child(air)
	var dome := SphereMesh.new()
	dome.radius = 290.0
	dome.height = 580.0
	dome.radial_segments = 32
	dome.rings = 16
	_sky = MeshInstance3D.new()
	_sky.mesh = dome
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pc/ceu.gdshader")
	for pair in [["alto", Color("5674bd")], ["meio", Color("c39bb4")], ["baixo", Color("f3b98f")], ["abaixo", Color("e3b096")], ["nuvem", Color("ffe3cc")], ["nuvem_sombra", Color("a98199")],
			["sol", way], ["sol_cor", Color("ffc890")], ["nuvens", 0.75], ["ruido", load("res://art/fps/ruido.png")], ["serra", Color("8a7fa8")], ["serra_alta", 0.07]]:
		mat.set_shader_parameter(pair[0], pair[1])
	mat.render_priority = -100
	_sky.material_override = mat
	_sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.custom_aabb = AABB(Vector3.ONE * -290.0, Vector3.ONE * 580.0)
	add_child(_sky)
	var sea := MeshInstance3D.new()
	var flat := PlaneMesh.new()
	flat.size = Vector2(560, 270)
	sea.mesh = flat
	sea.position = Vector3(0, -1.15, 17.3 + 135.0)
	var water := ShaderMaterial.new()
	water.shader = load("res://shaders/fps_mar.gdshader")
	water.set_shader_parameter("ruido", load("res://art/fps/ruido.png"))
	water.set_shader_parameter("sol", way)
	sea.material_override = water
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

func sphere(parent: Node3D, pos: Vector3, scale_value: Vector3, color: Color, luminous: bool = false) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 14
	ball.rings = 7
	out.mesh = ball
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if luminous:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	out.material_override = mat
	out.position = pos
	out.scale = scale_value
	parent.add_child(out)
	return out

func _wide_camera() -> void:
	var view := Camera3D.new()
	view.name = "Vista"
	view.fov = 52.0
	view.far = 320.0
	add_child(view)
	view.look_at_from_position(Vector3(-17.5, 6.5, 11.0), Vector3(4, 0.5, -3.0))
	view.make_current()

# ---- a partida

func start(p_skin: int, p_level: int) -> void:
	skin = p_skin
	level = p_level
	save_choices()
	rival_skin = [5, 11, 9, 7, 2, 1, 6, 4][randi() % 8]
	if rival_skin == skin:
		rival_skin = 10 if skin != 10 else 5
	for old in [me, rival, bot]:
		if old != null:
			old.queue_free()
	me = Pilot.new()
	add_child(me)
	me.setup(self, 0, skin, BLUE, true)
	me.gun = Gun.new(me, self)
	me.third = third
	rival = Pilot.new()
	add_child(rival)
	rival.setup(self, 1, rival_skin, RED, false)
	rival.gun = Gun.new(rival, self)
	bot = Bot.new()
	add_child(bot)
	bot.setup(rival, me, self, level)
	if not PcLook.on():
		rival.add_child(_make_blob())
		_blob = _make_blob()
		me.add_child(_blob)
	score = [0, 0]
	round_no = 0
	paused = false
	next_round()

func next_round() -> void:
	round_no += 1
	var swap: bool = round_no % 2 == 0
	me.place(map.start_of(1 if swap else 0))
	rival.place(map.start_of(0 if swap else 1))
	me._out = 1.0 if third else 0.0
	me._show_body(third)
	rival._show_body(true)
	me.hand.visible = not third
	bot.fresh()
	for thing in get_children():
		if thing.get_script() == Grenade or thing.get_script() == Smoke:
			thing.queue_free()
	map.smokes.clear()
	phase = "conta"
	frozen = true
	clock = Rules.COUNTDOWN
	left = Rules.ROUND_TIME
	hud.say(tr("RONDA %d") % round_no, 1.6)
	_mouse()

func foe_of(who):
	return rival if who == me else me

func quit_match() -> void:
	paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if OS.has_feature("fps_demo") or get_parent() != get_tree().root or not ResourceLoader.exists("res://scenes/main.tscn"):
		phase = "menu"
		for old in [me, rival, bot]:
			if old != null:
				old.queue_free()
		me = null
		rival = null
		bot = null
		_wide_camera()
		hud.open_menu()
	else:
		if OS.has_feature("mobile"):
			DisplayServer.screen_set_orientation(int(ProjectSettings.get_setting("display/window/handheld/orientation", DisplayServer.SCREEN_PORTRAIT)))
		get_tree().change_scene_to_file("res://scenes/main.tscn")

func pause(on: bool) -> void:
	if phase in ["menu", "fim"]:
		return
	paused = on
	get_tree().paused = false
	Engine.time_scale = 0.0 if on else 1.0
	_mouse()
	hud.show_pause(on)

func _mouse() -> void:
	var play: bool = phase in ["conta", "joga", "ronda"] and not paused and not OS.has_feature("mobile")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if play else Input.MOUSE_MODE_VISIBLE

func _process(dt: float) -> void:
	_time += dt
	fx.tick(_time)
	_mark_mat.set_shader_parameter("agora", _time)
	var eyes := get_viewport().get_camera_3d()
	if eyes != null:
		_sky.global_position = eyes.global_position
	_fly_bolts(dt)
	_pace(dt)
	if me == null or paused:
		return
	if _slow > 0.0:
		_slow -= dt / maxf(Engine.time_scale, 0.05)
		Engine.time_scale = 0.32 if _slow > 0.0 else 1.0
	sound.listen(map.inside(me.global_position), dt)
	match phase:
		"conta":
			var before := ceili(clock)
			clock -= dt
			if ceili(clock) != before and clock > 0.0:
				sound.here("vazio", 0.8, 0.8)
			if clock <= 0.0:
				phase = "joga"
				frozen = false
				sound.here("recarrega_b", 0.8)
				hud.say(tr("LUTA!"), 0.7)
		"joga":
			left -= dt
			if left <= 0.0:
				_time_up()
		"ronda":
			clock -= dt
			if clock <= 0.0:
				if maxi(score[0], score[1]) >= Rules.TO_WIN:
					phase = "fim"
					frozen = true
					_mouse()
					hud.show_result()
				else:
					next_round()
	if me.alive and me.health < 35.0:
		_heart -= dt
		if _heart <= 0.0:
			_heart = lerpf(0.55, 1.0, me.health / 35.0)
			sound.here("coracao", 0.9)
	if _blob != null and is_instance_valid(_blob):
		_blob.visible = me._out > 0.4 and me.alive
	_aim_help(dt)
	_draw_arc()

## Num telemóvel que não acompanhe, desenha-se com menos pontos em vez de aos soluços.
var _slow_for := 0.0
var _fast_for := 0.0

func _pace(dt: float) -> void:
	if not OS.has_feature("mobile") or Engine.time_scale < 0.9:
		return
	var view := get_viewport()
	var fps := Engine.get_frames_per_second()
	_slow_for = _slow_for + dt if fps < 52.0 else 0.0
	_fast_for = _fast_for + dt if fps > 58.0 else 0.0
	if _slow_for > 1.2 and view.scaling_3d_scale > 0.56:
		view.scaling_3d_scale = maxf(view.scaling_3d_scale - 0.12, 0.55)
		_slow_for = 0.0
	elif _fast_for > 9.0 and view.scaling_3d_scale < 0.99:
		view.scaling_3d_scale = minf(view.scaling_3d_scale + 0.06, 1.0)
		_fast_for = 0.0

func _buzz(ms: int, force: float) -> void:
	if OS.has_feature("android"):
		Input.vibrate_handheld(ms, force)

func _time_up() -> void:
	# Acabou o tempo: ganha a ronda quem tiver mais vida.
	var side := -1
	if absf(me.health - rival.health) > 1.0:
		side = 0 if me.health > rival.health else 1
	_end_round(side, tr("FIM DO TEMPO"))

func _end_round(side: int, words: String) -> void:
	phase = "ronda"
	clock = Rules.AFTER
	if side >= 0:
		score[side] += 1
	me.wish.fire = false
	hud.say(words, 2.4, BLUE if side == 0 else (RED if side == 1 else Color.WHITE))

# ---- tiros

func struck_by(who, from: Vector3, way: Vector3, reach: float) -> Dictionary:
	return foe_of(who).struck(from, way, reach)

func fire(who, from: Vector3, way: Vector3, _quiet: bool = false) -> void:
	var other = foe_of(who)
	var wall: Dictionary = map.ray(from, from + way * Rules.REACH)
	var reach: float = from.distance_to(wall.position) if not wall.is_empty() else Rules.REACH
	var hit: Dictionary = other.struck(from, way, reach)
	var end: Vector3 = from + way * (float(hit.t) if not hit.is_empty() else reach)
	var tone: Color = Color(Skins.CATALOG[who.skin].shot) if String(Skins.CATALOG[who.skin].shot) != "" else Color("5fe6ff")
	var mouth: Vector3 = who.mouth()
	_bolt(mouth, end, tone, who == me)
	fx.muzzle(mouth, way, tone, 0.05, 2, 0.16 if who == me else 0.42)
	map.flash(mouth, tone.lerp(Color("ffd9a0"), 0.5), 6.5, 0.9, 0.07)
	_lamp(mouth, tone, 1.6, 0.06, 6.0)
	if who == me:
		sound.here("tiro", 0.75)
		_buzz(12, 0.25)
	else:
		sound.at("tiro", mouth, 1.0, 16.0)
		if from.distance_to(me.eye()) > 22.0:
			sound.at("tiro_longe", mouth, 0.8, 30.0)
	if who == me:
		bot.hear(from, 60.0)
	if not hit.is_empty():
		who.gun.hits += 1
		var hurt: float = Rules.damage_at(float(hit.t), hit.part)
		if hit.part == "head":
			who.gun.heads += 1
		fx.sparks(end, Color("ffe6b0"), 7, 4.0, 0.05, 0.3, -way, 70.0)
		fx.glow(end, tone, 0.35, 0.12)
		if who == me:
			hud.hit(hit.part == "head", rival.health - hurt <= 0.0)
			sound.here("cabeca" if hit.part == "head" else "acerta", 0.8)
		other.hurt(hurt, from, who, hit.part)
	else:
		if not wall.is_empty():
			var what: String = wall.collider.get_meta("som", "b")
			fx.impact(end, way, {"b": Color("cfc6ba"), "m": Color("ffd08a"), "w": Color("c99a62")}[what], {"b": "wall", "m": "metal", "w": "brick"}[what], 4, 0.34)
			if what != "m":
				fx.smoke(end + wall.normal * 0.08, Color("b8afa4") if what == "b" else Color("a98860"), 1, 0.22, 0.7, 0.05, 0.3)
			_mark(end, wall.normal)
			sound.at("bate_" + what, end, 0.55, 5.0)
		if other == me and me.alive:
			# Passou rente à cabeça: ouve-se.
			var near := Geometry3D.get_closest_point_to_segment(me.eye(), from, end)
			if near.distance_to(me.eye()) < 1.3 and near.distance_to(from) > 2.0:
				sound.at("passa", near, 1.0, 3.0)

func _make_bolts() -> void:
	_bolts = MultiMesh.new()
	_bolts.transform_format = MultiMesh.TRANSFORM_3D
	_bolts.use_colors = true
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	_bolts.mesh = card
	_bolts.instance_count = BOLTS
	_bolts.custom_aabb = AABB(Vector3(-70, -20, -70), Vector3(140, 60, 140))
	var node := MultiMeshInstance3D.new()
	node.multimesh = _bolts
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fps_raio.gdshader")
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	for k in BOLTS:
		_bolts.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
	_marks = MultiMesh.new()
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.use_custom_data = true
	var spot := QuadMesh.new()
	spot.size = Vector2(0.17, 0.17)
	_marks.mesh = spot
	_marks.instance_count = MARKS
	_marks.custom_aabb = AABB(Vector3(-70, -20, -70), Vector3(140, 60, 140))
	for k in MARKS:
		_marks.set_instance_transform(k, Transform3D(Basis(), Vector3(0, -50, 0)))
	var stain := MultiMeshInstance3D.new()
	stain.multimesh = _marks
	_mark_mat = ShaderMaterial.new()
	_mark_mat.shader = load("res://shaders/fps_marca.gdshader")
	stain.material_override = _mark_mat
	stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stain)

func _bolt(from: Vector3, to: Vector3, color: Color, own: bool) -> void:
	_flying.append({"a": from, "b": to, "go": 0.0, "far": from.distance_to(to), "c": color, "w": 0.075 if own else 0.13})
	if _flying.size() > BOLTS:
		_flying.pop_front()

func _fly_bolts(dt: float) -> void:
	for f in _flying:
		f.go += dt * 190.0
	_flying = _flying.filter(func(f): return f.go - 4.0 < f.far)
	for k in BOLTS:
		if k >= _flying.size():
			_bolts.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
			continue
		var f: Dictionary = _flying[k]
		var way: Vector3 = (f.b - f.a) / maxf(f.far, 0.01)
		var head: float = minf(f.go, f.far)
		var tail: float = clampf(f.go - 4.0, 0.0, f.far)
		var body: Vector3 = way * maxf(head - tail, 0.02)
		_bolts.set_instance_transform(k, Transform3D(Basis(Vector3(f.w, 0, 0), body, Vector3(0, 0, 1)), f.a + way * tail))
		_bolts.set_instance_color(k, f.c)

func _mark(at: Vector3, normal: Vector3) -> void:
	var up := Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT
	_marks.set_instance_transform(_mark_next, Transform3D(Basis.looking_at(-normal, up).rotated(normal, randf() * TAU).scaled_local(Vector3.ONE * randf_range(0.8, 1.2)), at + normal * 0.006))
	_marks.set_instance_custom_data(_mark_next, Color(_time, randf(), 0, 0))
	_mark_next = (_mark_next + 1) % MARKS

## No PC a luz do tiro é uma luz; no telemóvel é o mapa que a pinta (fps_map.gd, flash).
func _lamp(at: Vector3, color: Color, power: float, life: float, reach: float) -> void:
	if not PcLook.on():
		return
	var lamp := OmniLight3D.new()
	lamp.light_color = color.lerp(Color("ffd9a0"), 0.4)
	lamp.light_energy = power
	lamp.omni_range = reach
	add_child(lamp)
	lamp.global_position = at
	var fade := lamp.create_tween()
	fade.tween_property(lamp, "light_energy", 0.0, life)
	fade.tween_callback(lamp.queue_free)

# ---- granadas

func throw_from(who, kind: String) -> void:
	Grenade.launch(self, who, kind, who.throw_start(), who.throw_speed())

func explode(at: Vector3, by) -> void:
	fx.blast(at + Vector3(0, 0.2, 0), Color("ffb05a"), 3.2)
	fx.fire(at + Vector3(0, 0.3, 0), Color("ff8a3c"), 14, 0.9, 0.5, 0.7, 3.2)
	fx.sparks(at + Vector3(0, 0.2, 0), Color("ffd28a"), 34, 12.0, 0.07, 0.7, Vector3.UP, 80.0, -14.0)
	fx.debris(at + Vector3(0, 0.1, 0), [Color("4b4640"), Color("7b7268"), Color("2f2c2a")], 20, 8.5, 0.09, 1.3)
	fx.smoke(at + Vector3(0, 0.6, 0), Color("4d4643"), 9, 1.5, 2.6, 0.9, 0.9)
	map.flash(at + Vector3(0, 0.8, 0), Color("ffa552"), 15.0, 3.2, 0.32)
	_lamp(at + Vector3(0, 0.8, 0), Color("ff9a48"), 9.0, 0.34, 15.0)
	sound.at("explosao", at, 1.0, 26.0)
	var ground: Dictionary = map.ray(at + Vector3(0, 0.2, 0), at + Vector3(0, -1.2, 0))
	if not ground.is_empty():
		for k in 5:
			_mark(ground.position + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)), ground.normal)
	for who in [me, rival]:
		var far: float = who.chest().distance_to(at)
		if who == me:
			me.shake(clampf(1.5 - far / 14.0, 0.0, 1.2))
			if far < 12.0:
				_buzz(140, 0.9)
			if far < 7.0 and me.alive:
				sound.muffled = 2.4 * (1.0 - far / 9.0)
				sound.here("zumbido", 0.5 * (1.0 - far / 8.0))
		if far > Rules.BLAST or not who.alive:
			continue
		if not map.ray(at + Vector3(0, 0.25, 0), who.chest()).is_empty() and not map.ray(at + Vector3(0, 0.25, 0), who.eye()).is_empty():
			continue
		var hurt: float = Rules.BLAST_DAMAGE * pow(1.0 - far / Rules.BLAST, 1.15) * (0.6 if who == by else 1.0)
		who.velocity += (who.chest() - at).normalized() * 5.0 * (1.0 - far / Rules.BLAST)
		if by == me and who == rival:
			hud.hit(false, rival.health - hurt <= 0.0)
		who.hurt(hurt, at, by, "blast")
	bot.hear(at, 40.0)

func pour_smoke(at: Vector3) -> void:
	var cloud := Smoke.new()
	add_child(cloud)
	cloud.start(map, at, PcLook.on())
	sound.at("fumo", at, 0.9, 9.0)

## O arco de onde a granada vai, enquanto se segura.
func _make_arc() -> void:
	var dots := MultiMesh.new()
	dots.transform_format = MultiMesh.TRANSFORM_3D
	var ball := SphereMesh.new()
	ball.radius = 0.035
	ball.height = 0.07
	ball.radial_segments = 8
	ball.rings = 4
	dots.mesh = ball
	dots.instance_count = 44
	dots.custom_aabb = AABB(Vector3(-70, -20, -70), Vector3(140, 60, 140))
	_arc = MultiMeshInstance3D.new()
	_arc.multimesh = dots
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("fff3d0")
	_arc.material_override = mat
	_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arc.visible = false
	add_child(_arc)
	_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.42
	ring.outer_radius = 0.50
	ring.rings = 26
	ring.ring_segments = 5
	_ring.mesh = ring
	_ring.material_override = mat
	_ring.visible = false
	add_child(_ring)

func _draw_arc() -> void:
	var show: bool = me.alive and me.held != ""
	_arc.visible = show
	_ring.visible = show
	if not show:
		return
	var way: PackedVector3Array = Grenade.path(map, me.throw_start(), me.throw_speed())
	for k in _arc.multimesh.instance_count:
		var at: Vector3 = way[k] if k < way.size() else Vector3(0, -50, 0)
		_arc.multimesh.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * (0.55 if k < 3 else 1.0)), at))
	_ring.global_position = way[way.size() - 1]

func _make_blob() -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.5, 1.5)
	out.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.05, 0.04, 0.08, 0.55), Color(0.05, 0.04, 0.08, 0.0)])
	tex.gradient = g
	mat.albedo_texture = tex
	out.material_override = mat
	out.position.y = 0.03
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out

# ---- a ajuda à mira, só com os dedos

func _aim_help(dt: float) -> void:
	over_target = false
	if not me.alive or not rival.alive:
		return
	var to: Vector3 = rival.chest() - me.eye()
	var off: float = me.shoot_way().angle_to(to)
	var wide := atan2(0.42, maxf(to.length(), 0.5))
	if off > wide * 3.5 or not map.clear(me.eye(), rival.chest()):
		me.wish.fire = me.wish.fire and not hud.auto_on
		return
	over_target = not me.duel_struck().is_empty()
	if not hud.touch:
		return
	# Puxa de leve para o rival enquanto se aponta ou dispara.
	if (me.ads > 0.3 or me.wish.fire) and off > wide * 0.25:
		var flat := wrapf(atan2(-to.x, -to.z) - me.yaw, -PI, PI)
		var most := 0.75 * dt
		me.wish.look(Vector2(-clampf(flat * 3.0 * dt, -most, most), 0))

# ---- o que os pilotos avisam

func floor_under(at: Vector3) -> float:
	var hit: Dictionary = map.ray(at + Vector3(0, 0.5, 0), at + Vector3(0, -9, 0))
	return hit.position.y if not hit.is_empty() else at.y

func ground_of(who) -> String:
	var hit: Dictionary = map.ray(who.global_position + Vector3(0, 0.3, 0), who.global_position + Vector3(0, -0.6, 0))
	return hit.collider.get_meta("som", "b") if not hit.is_empty() else "b"

func on_step(who, loud: float) -> void:
	var what := "passo_" + ground_of(who)
	if who == me:
		sound.here(what, 0.32 * loud)
		if loud > 0.8:
			bot.hear(me.global_position, 15.0)
		elif loud > 0.4:
			bot.hear(me.global_position, 6.5)
	else:
		sound.at(what, who.global_position, 1.0 * loud, 8.0)
	if loud > 0.8:
		fx.smoke(who.global_position + Vector3(0, 0.06, 0), Color("b7a995"), 1, 0.28, 0.6, 0.1, 0.2)

func on_slide(who) -> void:
	sound.here("desliza", 0.6) if who == me else sound.at("desliza", who.global_position, 0.9, 8.0)
	fx.smoke(who.global_position + Vector3(0, 0.1, 0), Color("b7a995"), 5, 0.5, 0.9, 0.4, 0.35)

func on_jump(who) -> void:
	sound.here("atira", 0.25, 0.8) if who == me else sound.at("atira", who.global_position, 0.4, 6.0)

func on_land(who, weight: float) -> void:
	var what := "passo_" + ground_of(who)
	sound.here(what, 0.35 + 0.6 * weight, 0.8) if who == me else sound.at(what, who.global_position, 0.6 + weight, 9.0, 0.8)
	if weight > 0.3:
		fx.smoke(who.global_position + Vector3(0, 0.08, 0), Color("b7a995"), 4, 0.45, 0.8, 0.35, 0.3)
	if who == me:
		bot.hear(me.global_position, 6.0 + 10.0 * weight)

func on_climb(who) -> void:
	sound.here("trepa", 0.6) if who == me else sound.at("trepa", who.global_position, 0.8, 7.0)

func on_reload(who) -> void:
	sound.here("recarrega_a", 0.6) if who == me else sound.at("recarrega_a", who.global_position, 0.7, 6.0)

func on_loaded(who) -> void:
	sound.here("recarrega_b", 0.6) if who == me else sound.at("recarrega_b", who.global_position, 0.7, 6.0)

func on_throw(who) -> void:
	sound.here("pino", 0.7) if who == me else sound.at("pino", who.global_position, 0.8, 8.0)
	sound.here("atira", 0.5) if who == me else null

func on_hurt(who, amount: float, from: Vector3, _by, _part: String) -> void:
	if who == me:
		hud.wound(from, amount)
		_buzz(45, 0.6)
		sound.here("levas", clampf(amount / 26.0, 0.4, 1.0))
	else:
		bot.hit_from(from)

func on_down(who, _by, part: String) -> void:
	fx.blast(who.global_position + Vector3(0, 1.0, 0), RED if who == rival else BLUE, 1.6)
	fx.sparks(who.global_position + Vector3(0, 1.0, 0), Color("ffe0a0"), 26, 7.0, 0.06, 0.7)
	sound.at("cai", who.global_position, 1.0, 14.0)
	if phase != "joga":
		return
	if who == rival:
		sound.here("abate", 0.9)
	_slow = 0.75
	_end_round(0 if who == rival else 1, tr("TIRO NA CABEÇA!") if who == rival and part == "head" else (tr("RONDA GANHA") if who == rival else tr("RONDA PERDIDA")))
