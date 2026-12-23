extends ColorRect
## O ecrã do RANQUEADO: o emblema do teu escalão em grande (rank_emblem.gd), o escalão e a divisão, as marcas (ou os pontos, de
## Mestre para cima), a série de promoção, a barra de Firmeza com o escudo, as vitórias e as derrotas, e o botão de jogar contra
## bots (online em breve). Por baixo, a escada dos escalões: toca-se num e o emblema transforma-se nele. Numa subida, como no
## Wild Rift, o emblema antigo recolhe-se peça a peça e abre-se no novo, com um clarão.
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiMotion = preload("res://scripts/ui/ui_motion.gd")
const Ranked = preload("res://scripts/progression/ranked.gd")
const RankEmblem = preload("res://scripts/ui/rank_emblem.gd")
const PEEK := 2.4                      # quanto se vê um escalão em que se tocou na escada

signal play_offline
signal sound(name: String)

var hud
var ranked
var panel: PanelContainer
var title_label: Label
var event_label: Label
var info: Control
var emblem: RankEmblem
var icons: Dictionary = {}
var ladder: GridContainer
var two := false                      # em duas colunas (num ecrã deitado)
var busy := false
var change_shown: Dictionary = {}      # a subida (ou a descida) que se está a ver
var peek_left := 0.0

func setup(hud_ref, ranked_ref) -> void:
	hud = hud_ref
	ranked = ranked_ref
	color = UiKit.NIGHT
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page: Dictionary = hud.make_page(self, "RANQUEADA", "1 contra 1 no jogo original · de Ferro a Soberano", func(): close())
	panel = page.panel
	page.body.add_theme_constant_override("separation", 10)
	# Num ecrã deitado: à esquerda o emblema, a encher a página; à direita o resto.
	var sides: Array = hud.halves(page.body, 1.0)
	var list: VBoxContainer = sides[1]
	two = sides[0] != sides[1]
	if two:
		list.alignment = BoxContainer.ALIGNMENT_CENTER
	emblem = RankEmblem.new()
	emblem.custom_minimum_size = Vector2(0, 300)
	emblem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	emblem.turned.connect(_turned)
	emblem.settled.connect(_settled)
	sides[0].add_child(emblem)
	title_label = hud.label("", 32, UiKit.WHITE, true)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(title_label)
	event_label = hud.caption("", 20, UiKit.SUN)
	event_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(event_label)
	info = Control.new()
	info.custom_minimum_size = Vector2(0, 112)
	info.draw.connect(_draw_info)
	list.add_child(info)
	var online: Label = hud.caption("ONLINE · EM BREVE", 17)
	online.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	online.tooltip_text = "O ranqueado online chega numa próxima versão."
	# A escada dos escalões, em duas filas: Ferro a Esmeralda, e Diamante a Soberano.
	ladder = GridContainer.new()
	ladder.columns = 6
	ladder.add_theme_constant_override("h_separation", 0)
	ladder.add_theme_constant_override("v_separation", 8)
	ladder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	list.add_child(ladder)
	for i in Ranked.TIERS.size():
		var rung := Control.new()
		rung.custom_minimum_size = Vector2(96, 112)
		var index := i
		rung.draw.connect(func(): _draw_rung(rung, index))
		rung.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
				peek(index))
		ladder.add_child(rung)
	list.add_child(online)
	var play: Button = hud.dock_key(page.dock, "JOGAR CONTRA BOTS")
	play.pressed.connect(func():
		if busy:
			return
		close()
		play_offline.emit())
	resized.connect(_layout)
	hide()

## A moldura é a dos outros ecrãs (hud.make_page); aqui só se mede a escada.
func _layout() -> void:
	if panel == null or hud == null:
		return
	var room: float = hud.page_rect().size.x * (0.5 if two else 1.0)
	var rung_w := floorf(minf(84.0 if two else 128.0, room / float(ladder.columns)))
	for rung in ladder.get_children():
		rung.custom_minimum_size = Vector2(rung_w, rung_w + 22.0)
	# No fim: a página só encolhe depois de o que está dentro dela encolher.
	hud.layout_pages()

# ======================================================================================
# Abrir, fechar e atualizar
# ======================================================================================
func open() -> void:
	hud.reset_touch()
	emblem.show_tier(ranked.tier)
	refresh()
	show()
	_layout()
	UiMotion.enter(panel)

## force: fecha mesmo a meio da animação (quando começa uma partida).
func close(force := false) -> void:
	if busy and not force:
		return
	busy = false
	change_shown = {}
	peek_left = 0.0
	hide()
	# As peças só ficam na memória com o ecrã aberto.
	emblem.clear()
	icons.clear()

func refresh() -> void:
	_name(ranked.title(), ranked.tier)
	if not busy:
		event_label.text = ""
	info.queue_redraw()
	for rung in ladder.get_children():
		rung.queue_redraw()

func _name(text: String, tier: int) -> void:
	title_label.text = text
	title_label.add_theme_color_override("font_color", RankEmblem.tone_of(tier).lerp(Color.WHITE, 0.25))

func _pop() -> void:
	title_label.pivot_offset = title_label.size * 0.5
	var pop := create_tween()
	pop.tween_property(title_label, "scale", Vector2.ONE * 1.18, 0.14).set_trans(Tween.TRANS_QUAD)
	pop.tween_property(title_label, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)

## Um toque num degrau da escada: o emblema transforma-se nele e, daí a pouco, volta ao teu.
func peek(index: int) -> void:
	if busy or emblem.busy() or index == emblem.tier:
		return
	peek_left = PEEK
	emblem.morph_to(index)

func _process(delta: float) -> void:
	if not visible or busy or emblem.busy() or emblem.tier < 0 or emblem.tier == ranked.tier:
		return
	peek_left -= delta
	if peek_left <= 0.0:
		emblem.morph_to(ranked.tier)

# ======================================================================================
# A subida (e a descida) de escalão
# ======================================================================================
func celebrate(change: Dictionary) -> void:
	open()
	var before: int = int(change.before.tier)
	event_label.text = event_text(change)
	if before == ranked.tier:
		_pulse()
		return
	busy = true
	change_shown = change
	# Até o escudo virar, o ecrã mostra o escalão antigo.
	emblem.show_tier(before)
	_name(ranked.title_of(change.before), before)
	event_label.text = ""
	await get_tree().create_timer(0.8).timeout
	if not busy or not visible:
		return
	sound.emit("shatter")
	emblem.morph_to(ranked.tier, 0.66, 1.0 if ranked.tier > before else 0.25)

func _turned(index: int) -> void:
	_name(ranked.title() if index == ranked.tier else tr(String(Ranked.TIERS[index].name)), index)
	if busy:
		sound.emit("assemble")
	_pop()

func _settled(_index: int) -> void:
	if not busy:
		return
	busy = false
	sound.emit("promoted" if ranked.tier > int(change_shown.before.tier) else "demoted")
	refresh()
	event_label.text = event_text(change_shown)
	change_shown = {}

func _pulse() -> void:
	emblem.pivot_offset = emblem.size * 0.5
	var pop := create_tween()
	pop.tween_property(emblem, "scale", Vector2.ONE * 1.10, 0.15).set_trans(Tween.TRANS_QUAD)
	pop.tween_property(emblem, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK)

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
	var f := UiKit.label_font()
	if ranked.by_points():
		var next_points := -1
		for i in range(ranked.tier + 1, Ranked.TIERS.size()):
			next_points = int(Ranked.TIERS[i].points)
			break
		var text := tr("%d PONTOS DE VITÓRIA") % ranked.points
		if next_points > 0:
			text += " · " + tr("%d PARA SUBIR") % (next_points - ranked.points)
		c.draw_string(f, Vector2(0, 26), text, HORIZONTAL_ALIGNMENT_CENTER, w, 21, UiKit.WHITE)
	elif not ranked.series.is_empty():
		c.draw_string(f, Vector2(0, 22), tr("SÉRIE DE PROMOÇÃO"), HORIZONTAL_ALIGNMENT_CENTER, w, 18, UiKit.SUN)
		for k in 3:
			var at := Vector2(w * 0.5 + (k - 1) * 44, 44)
			var won: int = int(ranked.series.get("wins", 0))
			var lost: int = int(ranked.series.get("losses", 0))
			var fill := UiKit.MINT if k < won else (UiKit.DANGER if k < won + lost else UiKit.CARD_HI)
			UiKit.slab(c, Rect2(at - Vector2(19, 13), Vector2(38, 26)), fill, 6.0)
	else:
		var need: int = ranked.marks_needed()
		for k in need:
			var at := Vector2(w * 0.5 + (k - (need - 1) * 0.5) * 40, 30)
			UiKit.slab(c, Rect2(at - Vector2(19, 13), Vector2(38, 26)), tone if k < ranked.marks else UiKit.CARD_HI, 6.0)
	# A barra de Firmeza e o escudo.
	var bar := Rect2(w * 0.12, 70, w * 0.64, 6)
	UiKit.fill(c, bar, UiKit.CARD_HI)
	UiKit.fill(c, Rect2(bar.position, Vector2(bar.size.x * ranked.fortitude / float(Ranked.FORTITUDE_MAX), bar.size.y)), UiKit.WHITE)
	c.draw_string(f, Vector2(bar.position.x, bar.position.y - 4), tr("FIRMEZA"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.MUTED)
	var shield := Vector2(bar.end.x + 26, bar.get_center().y)
	var outline := PackedVector2Array([shield + Vector2(-11, -12), shield + Vector2(11, -12), shield + Vector2(11, 2), shield + Vector2(0, 13), shield + Vector2(-11, 2)])
	c.draw_colored_polygon(outline, UiKit.WHITE if ranked.shields > 0 else UiKit.CARD_HI)
	c.draw_string(f, Vector2(0, 106), tr("%d VITÓRIAS · %d DERROTAS · BOT A %d%%") % [ranked.wins, ranked.losses, int(round(ranked.difficulty() * 100.0))],
		HORIZONTAL_ALIGNMENT_CENTER, w, 17, UiKit.MUTED)

func _icon(tier: int) -> Texture2D:
	if not icons.has(tier):
		icons[tier] = RankEmblem.icon(tier)
	return icons[tier]

func _draw_rung(c: Control, tier: int) -> void:
	var reached: bool = tier <= maxi(ranked.tier, ranked.best)
	var current: bool = tier == ranked.tier
	var face := Rect2(Vector2(10, 4), Vector2(c.size.x - 20, c.size.x - 20))
	if current:
		UiKit.slab(c, Rect2(Vector2.ZERO, c.size), UiKit.CARD_HI, 10.0, Color(String(ranked.tier_info().color)), 4)
	var tex := _icon(tier)
	if tex != null:
		c.draw_texture_rect(tex, face, false, Color.WHITE if reached else Color(0.25, 0.27, 0.33, 0.9))
	c.draw_string(UiKit.label_font(), Vector2(0, c.size.y - 10), tr(String(Ranked.TIERS[tier].name)), HORIZONTAL_ALIGNMENT_CENTER, c.size.x - 6.0, 15,
		UiKit.WHITE if current else (UiKit.MUTED if reached else Color(UiKit.MUTED, 0.5)))
