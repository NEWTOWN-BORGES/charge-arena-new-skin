extends CanvasLayer
## HUD do Castle Siege. Mostra a integridade dos dois castelos, a vida, as munições, a
## carga da ultimate e o fim de jogo. Cria os botões de toque e liga-os ao jogador/jogo.

const Config = preload("res://scripts/castle_siege/siege_config.gd")

var game: Node
var player: Node

var _integ_blue: Label
var _integ_red: Label
var _timer_label: Label
var _hp_bar: ProgressBar
var _hp_label: Label
var _ammo_label: Label
var _ult_button: Button
var _respawn_label: Label
var _banner: Label
var _stats_label: Label
var _restart_button: Button

func setup(p_game: Node, p_player: Node) -> void:
	game = p_game
	player = p_player
	_build()

func _build() -> void:
	# Mira central
	var ch := ColorRect.new()
	ch.color = Color(1, 1, 1, 0.85)
	ch.size = Vector2(4, 4)
	ch.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ch.position -= Vector2(2, 2)
	add_child(ch)

	# Topo: integridade dos castelos + cronómetro
	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 40)
	add_child(top)

	_integ_blue = _mk_label("AZUL 100%", Config.COLOR_BLUE, 18)
	top.add_child(_integ_blue)
	_timer_label = _mk_label("0:00", Config.COLOR_WHITE, 18)
	top.add_child(_timer_label)
	_integ_red = _mk_label("VERMELHO 100%", Config.COLOR_RED, 18)
	top.add_child(_integ_red)

	# Fundo-esquerda: vida e munições
	var bl := VBoxContainer.new()
	bl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bl.position = Vector2(26, -104)
	add_child(bl)
	_hp_label = _mk_label("VIDA 100", Config.COLOR_WHITE, 16)
	bl.add_child(_hp_label)
	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(240, 20)
	_hp_bar.max_value = Config.PLAYER_MAX_HP
	_hp_bar.value = Config.PLAYER_MAX_HP
	_hp_bar.show_percentage = false
	bl.add_child(_hp_bar)
	_ammo_label = _mk_label("30 / 30", Config.COLOR_GOLD, 16)
	bl.add_child(_ammo_label)

	# Fundo-direita: botões de toque
	_build_touch_buttons()

	# Respawn (centro)
	_respawn_label = _mk_label("", Config.COLOR_RED, 26)
	_respawn_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_respawn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_respawn_label)

	# Fim de jogo
	_banner = _mk_label("", Config.COLOR_WHITE, 40)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.position.y = -80
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_banner)
	_stats_label = _mk_label("", Config.COLOR_WHITE, 18)
	_stats_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_stats_label)

	_restart_button = Button.new()
	_restart_button.text = "JOGAR OUTRA VEZ"
	_restart_button.custom_minimum_size = Vector2(220, 52)
	_restart_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_restart_button.position.y = 70
	_restart_button.visible = false
	_restart_button.pressed.connect(func(): game.restart_match())
	add_child(_restart_button)

	# Sair
	var exit_btn := Button.new()
	exit_btn.text = "SAIR"
	exit_btn.custom_minimum_size = Vector2(80, 38)
	exit_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	exit_btn.position = Vector2(-96, 10)
	exit_btn.pressed.connect(func():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file("res://scenes/main.tscn"))
	add_child(exit_btn)

func _build_touch_buttons() -> void:
	var fire := _mk_button("FOGO", Vector2(96, 96), Vector2(-120, -124))
	fire.button_down.connect(func(): player.set_fire(true))
	fire.button_up.connect(func(): player.set_fire(false))
	add_child(fire)

	var jump := _mk_button("SALTO", Vector2(72, 72), Vector2(-224, -138))
	jump.pressed.connect(func(): player.do_jump())
	add_child(jump)

	var run := _mk_button("CORRER", Vector2(72, 72), Vector2(-224, -58))
	run.button_down.connect(func(): player.set_run(true))
	run.button_up.connect(func(): player.set_run(false))
	add_child(run)

	var reload := _mk_button("RECARGA", Vector2(80, 50), Vector2(-120, -210))
	reload.pressed.connect(func(): player.try_reload())
	add_child(reload)

	_ult_button = _mk_button("ULTIMATE", Vector2(120, 56), Vector2(-150, -280))
	_ult_button.disabled = true
	_ult_button.pressed.connect(func(): player.try_ultimate())
	add_child(_ult_button)

func _mk_button(txt: String, size: Vector2, offset: Vector2) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = size
	b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	b.position = offset
	b.add_theme_font_size_override("font_size", 16)
	return b

func _mk_label(txt: String, color: Color, size: int) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	return l

func update_live(d: Dictionary) -> void:
	_integ_blue.text = "AZUL %d%% (%d)" % [d.blue_pct, d.blue_bricks]
	_integ_red.text = "VERMELHO %d%% (%d)" % [d.red_pct, d.red_bricks]
	var secs: int = int(d.elapsed)
	_timer_label.text = "%d:%02d" % [secs / 60, secs % 60]
	_hp_bar.value = d.hp
	_hp_label.text = "VIDA %d" % int(d.hp)
	if d.reloading:
		_ammo_label.text = "A RECARREGAR…"
	else:
		_ammo_label.text = "%d / %d" % [d.ammo, Config.MAG_SIZE]
	_ult_button.disabled = not d.ult_ready
	_ult_button.text = "ULTIMATE ✓" if d.ult_ready else "ULT %d%%" % int(d.ult_frac * 100.0)

func show_respawn(seconds: float) -> void:
	_respawn_label.text = "DESTRUÍDO!\nRENASCES EM %d s" % int(ceilf(seconds))

func clear_respawn() -> void:
	_respawn_label.text = ""

func show_end(won: bool, stats: Dictionary) -> void:
	_banner.text = "🏆 VITÓRIA!" if won else "💀 DERROTA!"
	_banner.add_theme_color_override("font_color", Config.COLOR_BLUE if won else Config.COLOR_RED)
	_stats_label.text = "Tijolos destruídos: %d   Eliminações: %d   Reparações: %d\nDano a estruturas: %d   Dano a jogadores: %d" % [
		stats.get("bricks", 0), stats.get("kills", 0), stats.get("repairs", 0),
		int(stats.get("struct_dmg", 0)), int(stats.get("player_dmg", 0))]
	_restart_button.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func clear_end() -> void:
	_banner.text = ""
	_stats_label.text = ""
	_restart_button.visible = false
