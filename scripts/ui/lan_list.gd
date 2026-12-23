extends VBoxContainer
## As partidas abertas na rede Wi-Fi: um cartão por cada uma, com a arena, o robô de quem a criou e o telemóvel dele; toca-se
## e entra-se. Enquanto não há nenhuma, um radar a rodar.
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const MapKey = preload("res://scripts/ui/map_key.gd")
const UiMotion = preload("res://scripts/ui/ui_motion.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const HIGH := 196.0
const OPEN_DUEL := "res://art/ui/entrada/entrada_1.jpg"

signal chosen(found: Dictionary)

var hud
var radar: Control
var words: Label
var cards := {}                        # id da partida -> cartão
var clock := 0.0

func setup(p_hud) -> void:
	hud = p_hud
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	radar = Control.new()
	radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar.custom_minimum_size.y = 250
	radar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	radar.draw.connect(draw_radar)
	add_child(radar)
	words = hud.label("", 19, UiKit.WHITE)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = 300
	add_child(words)
	show_matches([], true)

func show_matches(matches: Array, on_wifi: bool) -> void:
	var here := matches.map(func(found): return String(found.id))
	for id in cards.keys():
		if not here.has(id):
			cards[id].queue_free()
			remove_child(cards[id])
			cards.erase(id)
	for found in matches:
		var id := String(found.id)
		if cards.has(id):
			cards[id].set_meta("found", found)
			cards[id].queue_redraw()
			continue
		var card := make_card(found)
		cards[id] = card
		add_child(card)
		move_child(card, cards.size() - 1)
		UiMotion.enter(card)
	radar.visible = cards.is_empty()
	words.visible = cards.is_empty()
	words.text = "À procura de partidas na tua rede…" if on_wifi else "Liga os dois telemóveis ao mesmo Wi-Fi, ou um ao ponto de acesso do outro."

func make_card(found: Dictionary) -> Button:
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(0, HIGH)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta("found", found)
	# A imagem fica guardada no cartão: carregada só enquanto se desenha, desaparecia antes de chegar ao ecrã.
	# (Num duelo com sala ainda não há robô nem mapa escolhidos: vê-se a cidade e um ponto de interrogação.)
	var scene: String = OPEN_DUEL if int(found.get("room", 0)) == 1 else hud.arena_scene(String(found.arena)) if String(found.arena) != "" else ""
	card.set_meta("picture", load(scene) if scene != "" and ResourceLoader.exists(scene) else null)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	MapKey.icon_filter(card)
	card.draw.connect(draw_card.bind(card))
	card.pressed.connect(func(): chosen.emit(card.get_meta("found")))
	return card

func draw_card(card: Button) -> void:
	var found: Dictionary = card.get_meta("found")
	var skin := clampi(int(found.skin), 0, Skins.in_game - 1)
	var secret: bool = int(found.get("room", 0)) == 1
	var face := Rect2(Vector2(3, 0), card.size - Vector2(6, 0)).grow(-3.0 if card.button_pressed else 0.0)
	UiKit.slab(card, face, UiKit.CARD_HI, 22.0)
	UiKit.cover_slab(card, card.get_meta("picture"), face, 22.0, 0.42, Color(0.66, 0.68, 0.74))
	# O robô de quem a criou, da cintura para cima, por cima da arena dele.
	var art: Texture2D = hud.robot_art.get(skin)
	if art == null:
		art = hud.robot_portrait(skin, false)
	var x := face.position.x + 30.0
	if secret:
		var mark := UiKit.title_font()
		card.draw_string_outline(mark, Vector2(x + 26.0, face.get_center().y + 56.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 156, 12, Color(UiKit.NIGHT, 0.75))
		card.draw_string(mark, Vector2(x + 26.0, face.get_center().y + 56.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 156, UiKit.WHITE)
		x += face.size.x * 0.40 - 32.0
	elif art != null:
		var wide := face.size.x * 0.40
		var region := Rect2(0, 0, art.get_width(), minf(art.get_height(), art.get_width() * (face.size.y + 18.0) / wide))
		card.draw_texture_rect_region(art, Rect2(face.position.x + 6.0, face.position.y - 18.0, wide, face.size.y + 18.0), region)
		x += wide - 8.0
	var hue := Color(String(UiKit.ROBOT_SUNS[skin % UiKit.ROBOT_SUNS.size()])) if not secret else UiKit.SUN
	var foot := Rect2(face.position.x, face.end.y - 6.0, face.size.x - 22.0, 6.0)
	UiKit.fill(card, foot, hue)
	var y := face.get_center().y
	var room := face.end.x - x - 96.0
	shaded(card, UiKit.key_font(), Vector2(x, y - 4.0), tr("DUELO ABERTO") if secret else String(Skins.CATALOG[skin].name), room, 28, UiKit.WHITE)
	var place := tr("Robôs e mapa em segredo") if secret else tr(String(hud.arena_title(String(found.arena))))
	shaded(card, UiKit.label_font(), Vector2(x, y + 24.0), place, room, 19, UiKit.WHITE)
	if String(found.phone) != "":
		shaded(card, UiKit.label_font(), Vector2(x, y + 48.0), String(found.phone), room, 16, Color(UiKit.WHITE, 0.72))
	var go := Vector2(face.end.x - 52.0, y)
	UiKit.slab(card, Rect2(go - Vector2(34, 34), Vector2(68, 68)), UiKit.SUN, 13.0)
	MapKey.draw_glyph(card, go, "direita", UiKit.ON_SUN, 1.15)

func shaded(card: Button, font: Font, at: Vector2, text: String, room: float, big: int, ink: Color) -> void:
	while big > 13 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > room:
		big -= 1
	card.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, room, big, 7, Color(UiKit.NIGHT, 0.75))
	card.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, room, big, ink)

func draw_radar() -> void:
	var c := radar.size * 0.5
	var r := minf(radar.size.x, radar.size.y) * 0.44
	for k in range(3):
		radar.draw_arc(c, r * (k + 1) / 3.0, 0, TAU, 72, Color(UiKit.WHITE, 0.16), 3.0, true)
	# O feixe: um leque que se apaga para trás.
	var turn := clock * 2.1
	var fan := PackedVector2Array([c])
	var glow := PackedColorArray([Color(UiKit.SUN, 0.22)])
	for k in range(25):
		fan.append(c + Vector2.from_angle(turn - k * 0.05) * r)
		glow.append(Color(UiKit.SUN, 0.42 * pow(1.0 - k / 24.0, 1.4)))
	radar.draw_polygon(fan, glow)
	radar.draw_line(c, c + Vector2.from_angle(turn) * r, UiKit.SUN, 4.0, true)
	var ring := fmod(clock * 0.55, 1.0)
	radar.draw_arc(c, r * ring, 0, TAU, 72, Color(UiKit.SUN, 0.6 * (1.0 - ring)), 3.0, true)
	# No meio, o teu robô.
	var mine: int = hud.skins_progress.selected if hud.skins_progress != null else 0
	var face: Texture2D = hud.robot_portrait(mine, false)
	var disc := r * 0.30
	radar.draw_circle(c, disc, UiKit.CARD_HI)
	if face != null:
		UiKit.disc_portrait(radar, face, c, disc - 4.0, Rect2(c - Vector2(disc, disc * 1.22), Vector2(disc, disc) * 2.0))
	radar.draw_arc(c, disc, 0, TAU, 64, UiKit.SUN, 5.0, true)

func _process(dt: float) -> void:
	if radar != null and radar.is_visible_in_tree():
		clock += dt
		radar.queue_redraw()
