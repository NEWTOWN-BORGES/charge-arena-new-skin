extends ColorRect

const Skins = preload("res://scripts/progression/skins.gd")
const Story = preload("res://scripts/story/story_script.gd")
const Arena = preload("res://scripts/presentation/arena_view.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")

var hud
var column: VBoxContainer
var pages: Array
var trophy := false

static func band_name(band: String) -> String:
	if band == "gancho":
		return "A TRIPULAÇÃO DO GANCHO"
	if band == "eclipse":
		return "O BANDO DO ECLIPSE"
	return Story.DISTRICTS[band][2]

func open(owner_hud, prizes: Array, platinum: bool):
	hud = owner_hud
	pages = prizes.duplicate()
	trophy = platinum
	color = UiKit.NIGHT
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin = MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, int(UiKit.SIDE) + int(hud.safe_top if edge == "top" else hud.safe_bottom if edge == "bottom" else 0))
	var stack = VBoxContainer.new()
	margin.add_child(stack)
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	stack.add_child(scroll)
	column = VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	scroll.add_child(column)
	# Voltar, no canto de sempre, e a tecla que passa ao prémio seguinte.
	var dock = hud.make_dock(func(): get_parent().queue_free())
	stack.add_child(dock)
	hud.dock_key(dock, "OK").pressed.connect(next)
	if not pages.is_empty() or trophy:
		next()
	else:
		book()

func line(text: String, pixels: int, ink: Color):
	var l = hud.label(text, pixels, ink, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(l)

func book():
	var progress = hud.skins_progress
	line(tr("CADERNETA") + "   %d / %d" % [progress.unlocked_count(), Skins.in_game], 28, UiKit.WHITE)
	line(tr("PLATINA · Vence todos os robôs."), 17, UiKit.MUTED)
	var groups := {}
	for i in range(24, Skins.in_game):
		var band = Skins.CATALOG[i].band
		if not groups.has(band):
			groups[band] = []
		groups[band].append(i)
	for band in groups:
		var ids: Array = groups[band]
		var count = ids.filter(func(i): return progress.is_unlocked(i)).size()
		line(tr(band_name(band)) + "   %d/%d" % [count, ids.size()], 21, UiKit.SUN if count == ids.size() else UiKit.WHITE)
		var location = "Porto de Voltara" if band == "gancho" else "Oficinas do Circuito" if band == "eclipse" else Story.DISTRICTS[band][1]
		line(tr(location), 17, UiKit.MUTED)
		var grid = HFlowContainer.new()
		grid.alignment = FlowContainer.ALIGNMENT_CENTER
		column.add_child(grid)
		for i in ids:
			var unlocked = progress.is_unlocked(i)
			var card = Button.new()
			card.custom_minimum_size = Vector2(118, 150)
			card.icon = hud.robot_art.get(i) if unlocked else hud.robot_dark_art.get(i)
			card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			card.expand_icon = true
			card.text = Skins.CATALOG[i].name if unlocked else "???"
			card.add_theme_font_override("font", UiKit.label_font())
			card.add_theme_font_size_override("font_size", 15)
			card.disabled = not unlocked
			card.pressed.connect(func():
				hud.show_relics([i]))
			grid.add_child(card)

func next():
	for node in column.get_children():
		node.queue_free()
	column.get_parent().scroll_vertical = 0
	if not pages.is_empty():
		var i = pages.pop_front()
		var entry: Dictionary = Skins.CATALOG[i]
		line(tr(band_name(entry.band)), 20, UiKit.MUTED)
		show_robot(i)
		line(entry.name, 32, Color(entry.light))
		line(tr(entry.about), 18, UiKit.WHITE)
		if hud.skins_progress.complete_band(entry.band):
			line(tr("TÍTULO") + " · " + tr(band_name(entry.band)), 20, UiKit.SUN)
	elif trophy:
		trophy = false
		line("★   %d / %d   ★" % [Skins.in_game, Skins.in_game], 34, UiKit.SUN)
		line("PLATINA", 48, UiKit.WHITE)
		show_robot(0, hud.Cosmetics.paint_entry("platina").palette)
		line(tr("Pintura Platina na Oficina e título no perfil."), 20, UiKit.WHITE)
	else:
		get_parent().queue_free()

func show_robot(i: int, paint := {}):
	var box = SubViewportContainer.new()
	box.custom_minimum_size.y = minf(340, hud.size.y * 0.43)
	box.stretch = true
	box.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(box)
	var vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	box.add_child(vp)
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.2
	vp.add_child(camera)
	camera.position = Vector3(3, 2.4, -6)
	camera.look_at(Vector3(0,1.1,0))
	var light = DirectionalLight3D.new()
	vp.add_child(light)
	light.rotation_degrees = Vector3(-35, 155, 0)
	var view = Arena.new()
	vp.add_child(view)
	var body = Node3D.new()
	vp.add_child(body)
	preload("res://scripts/presentation/robots.gd").build(view, body, i, UiKit.CYAN, false, paint)
	var order = 0
	for part in body.get_children():
		var at = part.position
		part.position += Vector3((-1 if order % 2 else 1) * 3, 2 - order % 5, 0)
		var tween = part.create_tween()
		tween.tween_property(part, "position", at, 0.42).set_delay(0.055 * order).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		order += 1
	vp.get_tree().create_timer(1.6).timeout.connect(func():
		if is_instance_valid(vp):
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED)
