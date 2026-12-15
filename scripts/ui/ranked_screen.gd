extends ColorRect
## O ecrã do RANQUEADO: o emblema do teu escalão em 3D (as peças de sucata montadas, a baloiçar), o
## escalão e a divisão, as marcas (ou os pontos, de Mestre para cima), a série de promoção, a barra
## de Firmeza com o escudo, as vitórias e as derrotas, e os dois botões: JOGAR OFFLINE (contra bots)
## e ONLINE (em breve). Por baixo, a escada dos escalões. Também faz a subida, como no Wild Rift: o
## emblema antigo desfaz-se em sucata e as peças do novo voam para o lugar, com um clarão.
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiMotion = preload("res://scripts/ui/ui_motion.gd")
const Ranked = preload("res://scripts/progression/ranked.gd")
const EMBLEMS = "res://art/ui/ranked/emblems.glb"
const ICON = "res://art/ui/ranked/emblem_%s.png"

signal play_offline
signal sound(name: String)

var hud
var ranked
var panel: PanelContainer
var title_label: Label
var event_label: Label
var info: Control
var holder: SubViewportContainer
var viewport: SubViewport
var stage: Node3D
var emblems: Node3D
var halo: TextureRect
var icons: Dictionary = {}
var ladder: GridContainer
var shown := -1
var clock := 0.0
var busy := false

func setup(hud_ref, ranked_ref) -> void:
	hud = hud_ref
	ranked = ranked_ref
	color = Color(UiKit.NIGHT, 0.95)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = PanelContainer.new()
	hud.sheet_backdrop(self)
	hud.sheet_style(panel, UiKit.SUN)
	add_child(panel)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	panel.add_child(list)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	list.add_child(bar)
	var back: Button = hud.make_back_button()
	back.pressed.connect(func(): close())
	bar.add_child(back)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	bar.add_child(titles)
	titles.add_child(hud.label("RANQUEADA", 38, UiKit.WHITE, true))
	titles.add_child(hud.label("1 contra 1 no jogo original · de Ferro a Soberano", 15, UiKit.MUTED))
	# O palco: um halo redondo na cor do escalão por trás do emblema 3D (o clarão da subida).
	var box := Control.new()
	box.custom_minimum_size = Vector2(0, 280)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_child(box)
	halo = TextureRect.new()
	var ring := GradientTexture2D.new()
	ring.fill = GradientTexture2D.FILL_RADIAL
	ring.fill_from = Vector2(0.5, 0.5)
	ring.fill_to = Vector2(0.5, 0.0)
	ring.width = 256
	ring.height = 256
	ring.gradient = Gradient.new()
	ring.gradient.set_color(0, Color(1, 1, 1, 0.9))
	ring.gradient.set_color(1, Color(1, 1, 1, 0.0))
	ring.gradient.add_point(0.45, Color(1, 1, 1, 0.35))
	halo.texture = ring
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	halo.modulate = Color(1, 1, 1, 0)
	box.add_child(halo)
	holder = SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(holder)
	viewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	holder.add_child(viewport)
	title_label = hud.label("", 34, UiKit.WHITE, true)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(title_label)
	event_label = hud.label("", 17, UiKit.SUN, true)
	event_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(event_label)
	info = Control.new()
	info.custom_minimum_size = Vector2(0, 112)
	info.draw.connect(_draw_info)
	list.add_child(info)
	var play: Button = hud.make_button("JOGAR OFFLINE · CONTRA BOTS", true)
	play.pressed.connect(func():
		if busy:
			return
		close()
		play_offline.emit())
	list.add_child(play)
	var online: Button = hud.make_button("ONLINE · EM BREVE", false)
	online.disabled = true
	online.tooltip_text = "O ranqueado online chega numa próxima versão."
	list.add_child(online)
	# A escada dos escalões, em duas filas: Ferro a Esmeralda, e Diamante a Soberano.
	ladder = GridContainer.new()
	ladder.columns = 6
	ladder.add_theme_constant_override("h_separation", 8)
	ladder.add_theme_constant_override("v_separation", 6)
	ladder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	list.add_child(ladder)
	for i in Ranked.TIERS.size():
		var rung := Control.new()
		rung.custom_minimum_size = Vector2(96, 112)
		var index := i
		rung.draw.connect(func(): _draw_rung(rung, index))
		ladder.add_child(rung)
	resized.connect(_layout)
	hide()

## O ecrã inteiro, como as outras folhas: a largura toda (até 1100) entre as margens seguras.
func _layout() -> void:
	if panel == null or hud == null:
		return
	var top := float(hud.safe_top)
	var bottom := float(hud.safe_bottom)
	var width := minf(size.x - 32.0, 1100.0)
	panel.size = Vector2(width, size.y - top - bottom - 32.0)
	panel.position = Vector2((size.x - width) * 0.5, top + 16.0)
	var rung_w := floorf(minf(128.0, (width - 56.0 - 5.0 * 8.0) / 6.0))
	for rung in ladder.get_children():
		rung.custom_minimum_size = Vector2(rung_w, rung_w + 20.0)

# ======================================================================================
# O palco 3D do emblema (carregado ao abrir e largado ao fechar: um telemóvel fraco não o guarda)
# ======================================================================================
func _build_stage() -> void:
	if stage != null:
		return
	stage = Node3D.new()
	viewport.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.62, 0.66, 0.76)
	env.environment.ambient_light_energy = 0.8
	stage.add_child(env)
	for spec in [[Vector3(-30, 160, 0), 1.4, Color(1.0, 0.96, 0.9)], [Vector3(-10, 210, 0), 0.6, Color(0.75, 0.85, 1.0)], [Vector3(-60, 20, 0), 0.5, Color(1, 1, 1)]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = spec[0]
		light.light_energy = spec[1]
		light.light_color = spec[2]
		stage.add_child(light)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.0
	cam.position = Vector3(0, 0.02, -6.0)
	cam.rotation_degrees = Vector3(0, 180, 0)
	stage.add_child(cam)
	emblems = (load(EMBLEMS) as PackedScene).instantiate()
	stage.add_child(emblems)
	for root in emblems.get_children():
		root.visible = false
		for piece in root.get_children():
			piece.set_meta("home", piece.transform)
	shown = -1

func _free_stage() -> void:
	if stage != null:
		stage.queue_free()
	stage = null
	emblems = null
	shown = -1
	icons.clear()

func _emblem(tier: int) -> Node3D:
	if emblems == null:
		return null
	return emblems.get_node_or_null("Emblem_%s" % String(Ranked.TIERS[tier].id)) as Node3D

func _show(tier: int) -> void:
	for i in Ranked.TIERS.size():
		var root := _emblem(i)
		if root != null:
			root.visible = i == tier
			for piece in root.get_children():
				piece.transform = piece.get_meta("home", Transform3D.IDENTITY)
	var cam_size := 1.25 + 0.1 * tier
	for child in stage.get_children():
		if child is Camera3D:
			child.size = cam_size
	shown = tier

# ======================================================================================
# Abrir, fechar e atualizar
# ======================================================================================
func open() -> void:
	hud.reset_touch()
	_build_stage()
	refresh()
	show()
	_layout()
	UiMotion.enter(panel)

## force: fecha mesmo a meio da animação (quando começa uma partida).
func close(force := false) -> void:
	if busy and not force:
		return
	busy = false
	hide()
	_free_stage()

func refresh() -> void:
	if emblems != null and shown != ranked.tier:
		_show(ranked.tier)
	title_label.text = ranked.title()
	title_label.add_theme_color_override("font_color", Color(String(ranked.tier_info().color)))
	if not busy:
		halo.modulate = Color(Color(String(ranked.tier_info().color)), 0.22)
	if not busy:
		event_label.text = ""
	info.queue_redraw()
	for rung in ladder.get_children():
		rung.queue_redraw()

func _process(delta: float) -> void:
	if not visible or emblems == null or shown < 0:
		return
	clock += delta
	var root := _emblem(shown)
	if root != null and not busy:
		root.rotation.y = sin(clock * 0.7) * 0.35
		root.position.y = sin(clock * 1.3) * 0.02

# ======================================================================================
# A subida (e a descida) de escalão: a sucata a montar o emblema novo
# ======================================================================================
func celebrate(change: Dictionary) -> void:
	open()
	var before: int = int(change.before.tier)
	var after: int = ranked.tier
	var event := String(change.get("event", ""))
	event_label.text = event_text(change)
	if before == after or _emblem(before) == null or _emblem(after) == null:
		_pulse()
		return
	busy = true
	_show(before)
	# Até o emblema novo estar montado, o ecrã mostra o escalão antigo.
	var old_color := Color(String(Ranked.TIERS[before].color))
	title_label.text = ranked.title_of(change.before)
	title_label.add_theme_color_override("font_color", old_color)
	event_label.text = ""
	halo.modulate = Color(old_color, 0.22)
	var old := _emblem(before)
	old.rotation = Vector3.ZERO
	await get_tree().create_timer(0.7).timeout
	if not is_instance_valid(old):
		busy = false
		return
	sound.emit("shatter")
	var dim := create_tween()
	dim.tween_property(halo, "modulate:a", 0.0, 0.4)
	var burst := create_tween().set_parallel(true)
	for piece in old.get_children():
		var dir := _spread(piece)
		burst.tween_property(piece, "position", dir * 2.2, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		burst.tween_property(piece, "rotation", Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3)), 0.45)
		burst.tween_property(piece, "scale", Vector3.ONE * 0.2, 0.45)
	await burst.finished
	if not is_instance_valid(old):
		busy = false
		return
	old.visible = false
	var fresh := _emblem(after)
	_show(after)
	fresh.rotation = Vector3.ZERO
	var pieces := fresh.get_children()
	for piece in pieces:
		var home: Transform3D = piece.get_meta("home", Transform3D.IDENTITY)
		piece.position = home.origin + _spread(piece) * 2.6 + Vector3(0, randf_range(-0.4, 0.4), 0)
		piece.rotation = Vector3(randf_range(-2.5, 2.5), randf_range(-2.5, 2.5), randf_range(-2.5, 2.5))
		piece.scale = Vector3.ONE * 0.3
	sound.emit("assemble")
	var build := create_tween().set_parallel(true)
	for k in pieces.size():
		var piece: Node3D = pieces[k]
		var home: Transform3D = piece.get_meta("home", Transform3D.IDENTITY)
		var wait := 0.06 * k
		build.tween_property(piece, "position", home.origin, 0.55).set_delay(wait).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		build.tween_property(piece, "rotation", home.basis.get_euler(), 0.5).set_delay(wait).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		build.tween_property(piece, "scale", Vector3.ONE, 0.45).set_delay(wait)
	await build.finished
	if not is_instance_valid(fresh):
		busy = false
		return
	sound.emit("promoted" if after > before else "demoted")
	var tone := Color(String(ranked.tier_info().color))
	halo.modulate = Color(tone, 0.0)
	var glow := create_tween()
	glow.tween_property(halo, "modulate:a", 1.0 if after > before else 0.45, 0.14)
	glow.tween_property(halo, "modulate:a", 0.22, 0.9)
	busy = false
	refresh()
	halo.modulate = Color(tone, halo.modulate.a)
	event_label.text = event_text(change)
	title_label.pivot_offset = title_label.size * 0.5
	var pop := create_tween()
	pop.tween_property(title_label, "scale", Vector2.ONE * 1.18, 0.14).set_trans(Tween.TRANS_QUAD)
	pop.tween_property(title_label, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)

## Para onde voa cada peça: para fora do centro do emblema, a partir do meio dela.
func _spread(piece: Node3D) -> Vector3:
	var center := Vector3.ZERO
	var count := 0
	for mesh in piece.find_children("*", "MeshInstance3D", true, false):
		center += (mesh as MeshInstance3D).get_aabb().get_center()
		count += 1
	if count > 0:
		center /= count
	center.z = 0.0
	if center.length() < 0.05:
		center = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0)
	return center.normalized()

func _pulse() -> void:
	var root := _emblem(ranked.tier)
	if root == null:
		return
	var pop := create_tween()
	pop.tween_property(root, "scale", Vector3.ONE * 1.12, 0.15).set_trans(Tween.TRANS_QUAD)
	pop.tween_property(root, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK)

## O que a partida mudou, numa linha.
func event_text(change: Dictionary) -> String:
	var after: Dictionary = change.get("after", {})
	match String(change.get("event", "")):
		"mark":
			return tr("+1 MARCA")
		"mark2":
			return tr("+2 MARCAS · VITÓRIAS SEGUIDAS")
		"division_up":
			return tr("SOBES A %s") % ranked.title()
		"series_start":
			return tr("SÉRIE DE PROMOÇÃO: GANHA 2 DE 3")
		"series_win":
			return tr("SÉRIE: %d-%d") % [int(after.series.get("wins", 0)), int(after.series.get("losses", 0))]
		"series_loss":
			return tr("SÉRIE: %d-%d") % [int(after.series.get("wins", 0)), int(after.series.get("losses", 0))]
		"promoted":
			return tr("PROMOVIDO A %s!") % ranked.title()
		"series_lost":
			return tr("SÉRIE PERDIDA · TENTA OUTRA VEZ")
		"shield":
			return tr("O ESCUDO DE FIRMEZA GUARDOU A MARCA")
		"mark_lost":
			return tr("-1 MARCA")
		"division_down":
			return tr("DESCES A %s") % ranked.title()
		"demoted":
			return tr("DESCES A %s") % ranked.title()
		"protected":
			return tr("PROTEGIDO: ACABASTE DE SUBIR")
		"points":
			return (tr("+%d PV") if int(change.get("gain", 0)) >= 0 else tr("%d PV")) % int(change.get("gain", 0))
	return ""

# ======================================================================================
# O desenho: as marcas, a série, a Firmeza e a escada
# ======================================================================================
func _draw_info() -> void:
	var c := info
	var w := c.size.x
	var tone := Color(String(ranked.tier_info().color))
	var f := UiKit.strong_font()
	if ranked.by_points():
		var next_points := -1
		for i in range(ranked.tier + 1, Ranked.TIERS.size()):
			next_points = int(Ranked.TIERS[i].points)
			break
		var text := tr("%d PONTOS DE VITÓRIA") % ranked.points
		if next_points > 0:
			text += " · " + tr("%d PARA SUBIR") % (next_points - ranked.points)
		c.draw_string(f, Vector2(0, 26), text, HORIZONTAL_ALIGNMENT_CENTER, w, 18, UiKit.WHITE)
	elif not ranked.series.is_empty():
		c.draw_string(f, Vector2(0, 22), tr("SÉRIE DE PROMOÇÃO"), HORIZONTAL_ALIGNMENT_CENTER, w, 15, UiKit.SUN)
		for k in 3:
			var at := Vector2(w * 0.5 + (k - 1) * 44, 44)
			var won: int = int(ranked.series.get("wins", 0))
			var lost: int = int(ranked.series.get("losses", 0))
			var fill := UiKit.MINT if k < won else (UiKit.DANGER if k < won + lost else UiKit.FIELD)
			UiKit.disc(c, at, 15, fill)
			UiKit.ring(c, at, 15, UiKit.WHITE)
	else:
		var need: int = ranked.marks_needed()
		for k in need:
			var at := Vector2(w * 0.5 + (k - (need - 1) * 0.5) * 40, 30)
			var diamond := PackedVector2Array([at + Vector2(0, -14), at + Vector2(12, 0), at + Vector2(0, 14), at + Vector2(-12, 0)])
			c.draw_colored_polygon(diamond, tone if k < ranked.marks else UiKit.FIELD)
			c.draw_polyline(diamond + PackedVector2Array([diamond[0]]), Color(UiKit.WHITE, 0.85), 2.0, true)
	# A barra de Firmeza e o escudo.
	var bar := Rect2(w * 0.12, 66, w * 0.62, 14)
	UiKit.box(c, bar, UiKit.FIELD, Color(UiKit.WHITE, 0.4))
	UiKit.fill(c, Rect2(bar.position, Vector2(bar.size.x * ranked.fortitude / float(Ranked.FORTITUDE_MAX), bar.size.y)), UiKit.CYAN)
	c.draw_string(f, Vector2(bar.position.x, bar.position.y - 4), tr("FIRMEZA"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.MUTED)
	var shield := Vector2(bar.end.x + 26, bar.get_center().y)
	var outline := PackedVector2Array([shield + Vector2(-11, -12), shield + Vector2(11, -12), shield + Vector2(11, 2), shield + Vector2(0, 13), shield + Vector2(-11, 2)])
	c.draw_colored_polygon(outline, UiKit.CYAN if ranked.shields > 0 else UiKit.FIELD)
	c.draw_polyline(outline + PackedVector2Array([outline[0]]), UiKit.WHITE, 2.0, true)
	c.draw_string(f, Vector2(0, 106), tr("%d VITÓRIAS · %d DERROTAS · BOT A %d%%") % [ranked.wins, ranked.losses, int(round(ranked.difficulty() * 100.0))],
		HORIZONTAL_ALIGNMENT_CENTER, w, 14, UiKit.MUTED)

func _icon(tier: int) -> Texture2D:
	if not icons.has(tier):
		var path := ICON % String(Ranked.TIERS[tier].id)
		icons[tier] = load(path) if ResourceLoader.exists(path) else null
	return icons[tier]

func _draw_rung(c: Control, tier: int) -> void:
	var reached: bool = tier <= maxi(ranked.tier, ranked.best)
	var current: bool = tier == ranked.tier
	var face := Rect2(Vector2(4, 0), Vector2(c.size.x - 8, c.size.x - 8))
	if current:
		UiKit.box(c, face.grow(2), Color(String(ranked.tier_info().color), 0.18), Color(String(ranked.tier_info().color), 0.9))
	var tex := _icon(tier)
	if tex != null:
		c.draw_texture_rect(tex, face, false, Color.WHITE if reached else Color(0.25, 0.27, 0.33, 0.9))
	c.draw_string(UiKit.strong_font(), Vector2(0, c.size.y - 4), tr(String(Ranked.TIERS[tier].name)), HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 11,
		UiKit.WHITE if current else (UiKit.MUTED if reached else Color(UiKit.MUTED, 0.5)))
