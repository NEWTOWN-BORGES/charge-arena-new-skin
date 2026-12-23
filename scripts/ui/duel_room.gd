extends ColorRect
## A sala de um duelo por Wi-Fi, entre a ligação e a partida, janela a janela: cada um escolhe o seu robô, depois as suas duas
## abilidades, sem ver o que o outro escolhe; quando os dois acabam, batem-se no cartão VS de sempre e ficam frente a frente, com o
## que trazem; e o anfitrião escolhe o mapa, com um vídeo de cada um. O convidado vê no seu telemóvel o mapa que está a ser visto.
## main.gd (SALA DO DUELO) diz-lhe o que chega do outro lado e ouve o que aqui se escolhe.
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiMotion = preload("res://scripts/ui/ui_motion.gd")
const MapKey = preload("res://scripts/ui/map_key.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const Powers = preload("res://scripts/gameplay/powers.gd")
const Campaign = preload("res://scripts/progression/campaign.gd")
const Combos = preload("res://scripts/gameplay/combos.gd")
const ComboBook = preload("res://scripts/ui/combo_book.gd")
const MatchIntro = preload("res://scripts/ui/match_intro.gd")
const ART := "res://art/ui/cards/vs/cast_%d.png"
const FILM := "res://art/ui/mapas/%s.ogv"
const YOURS := Color("22c8ff")
const RIVAL := Color("ff3b4f")
## Quanto tempo se veem os dois lado a lado, depois do cartão VS, antes de aparecer o mapa.
const SHOWDOWN := 2.6

signal ready_with(skin: int, kit: Array)
signal place_shown(place: String)
signal start_asked(place: String)
signal left

var hud
var host := false
var step := ""                     # robo, poderes, duelo, mapa
var skin := 0
var kit: Array = ["", ""]
var rival := {}                    # {skin, kit} do outro, só depois de os dois escolherem
var sent := false
var place := ""
var clock := 0.0
var shown := 0.0                   # há quanto tempo os dois estão frente a frente
var clash: Control                 # o cartão VS (versus_card.gd), enquanto está no ecrã
var pages := {}
var pictures := {}
var score: Array = [0, 0]          # os duelos ganhos: os meus, os do rival
var tags: Array = []

var robot_stage: Control
var robot_tiles: Array = []
var power_stage: Control
var power_tiles: Array = []
var power_ready: Button
var power_tabs: Array = []
var power_scroll: ScrollContainer
var combo_book: ComboBook
var duel_card: Control
var map_card: Control
var map_grid: GridContainer
var map_tiles: Array = []
var map_words: Label
var map_go: Button
var film: VideoStreamPlayer

func setup(p_hud) -> void:
	hud = p_hud
	name = "SalaDoDuelo"
	color = UiKit.NIGHT
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()
	build_robots()
	build_powers()
	build_duel()
	build_maps()

func page(id: String, title: String, line: String, back: Callable) -> Dictionary:
	var frame: Dictionary = hud.make_page(self, title, line, back)
	pages[id] = frame.panel
	frame.panel.hide()
	if id != "duelo":
		var tag := canvas(frame.head, draw_score)
		tag.custom_minimum_size = Vector2(196, 62)
		tags.append(tag)
	return frame

## O contador de vitórias, ao canto: as tuas à esquerda, as do rival à direita.
func draw_score(on: Control) -> void:
	var half := on.size.x * 0.5
	for side in 2:
		UiKit.slab(on, Rect2(half * side + 2.0, 0, half - 4.0, on.size.y), [YOURS, RIVAL][side].darkened(0.45), 13.0)
		write(on, UiKit.title_font(), Vector2(half * (side + 0.5), on.size.y * 0.5 + 15.0), str(int(score[side])), half - 16.0, 42, UiKit.WHITE, true)

func show_score(p_score: Array) -> void:
	if p_score.size() == 2:
		score = p_score
	refresh()

## Uma desforra: os mesmos dois, com o que já traziam, direitos ao mapa.
func again(p_rival: Dictionary) -> void:
	rival = p_rival
	sent = true
	shown = SHOWDOWN
	go("mapa")

# --- 1. O robô ---------------------------------------------------------------------------------
func build_robots() -> void:
	var frame := page("robo", "O TEU ROBÔ", "O rival não vê a tua escolha", func(): left.emit())
	var side := halves(frame.body, 0.82)
	robot_stage = canvas(side[0], draw_robot_stage)
	robot_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var grid := grid_in(side[1], 6)
	for index in Skins.in_game:
		var tile := tile_in(grid, 104.0 if side[0] == side[1] else 126.0, draw_robot_tile)
		tile.set_meta("index", index)
		tile.pressed.connect(func():
			if hud.skins_progress.is_unlocked(index):
				skin = index
				refresh())
		robot_tiles.append(tile)
	hud.dock_key(frame.dock, "SEGUINTE").pressed.connect(func(): go("poderes"))

func draw_robot_stage(on: Control) -> void:
	var hue := hue_of(skin)
	var ground := Rect2(Vector2.ZERO, on.size)
	UiKit.slab(on, ground, UiKit.CARD_HI, 26.0)
	UiKit.fill(on, Rect2(0, on.size.y - 8.0, on.size.x - 30.0, 8.0), hue)
	fighter(on, skin, ground, false, UiKit.slab_points(ground, 26.0))
	write(on, UiKit.key_font(), Vector2(26, on.size.y - 62), String(Skins.CATALOG[skin].name), on.size.x * 0.6, 40, UiKit.WHITE)
	var ultimate := String(Skins.CATALOG[skin].ultimate)
	power_plate(on, Vector2(52, on.size.y - 32), ultimate, 20.0, hue)
	write(on, UiKit.label_font(), Vector2(84, on.size.y - 24), power_name(ultimate), on.size.x * 0.5, 20, Color(UiKit.WHITE, 0.86))

func draw_robot_tile(tile: Button) -> void:
	var index: int = tile.get_meta("index")
	var on: bool = index == skin
	var open: bool = hud.skins_progress != null and hud.skins_progress.is_unlocked(index)
	var face := Rect2(Vector2(3, 3), tile.size - Vector2(6, 6))
	UiKit.slab(tile, face, hue_of(index) if on else UiKit.CARD_HI, 12.0)
	var art: Texture2D = hud.robot_art.get(index)
	if art == null:
		art = hud.robot_portrait(index, false)
	if art != null:
		# A cabeça e os ombros.
		var part := Rect2(art.get_width() * 0.16, 0, art.get_width() * 0.68, art.get_width() * 0.68 * face.size.y / face.size.x)
		tile.draw_texture_rect_region(art, face.grow(-3.0), part, Color.WHITE if open else Color(0.10, 0.11, 0.14))
	if on:
		UiKit.slab(tile, face, Color.TRANSPARENT, 12.0, UiKit.SUN, 5)

# --- 2. As abilidades --------------------------------------------------------------------------
func build_powers() -> void:
	var frame := page("poderes", "AS TUAS ABILIDADES", "Escolhe duas; o rival não as vê", func(): go("robo"))
	var side := halves(frame.body, 0.82)
	power_stage = canvas(side[0], draw_power_stage)
	power_stage.custom_minimum_size.y = 262
	if side[0] != side[1]:
		power_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Os separadores da LOJA, com o livro dos combos.
	power_tabs = hud.make_tabs(side[1], ["TODOS", "ATAQUE", "DEFESA", "COMBOS"], filter_powers)
	var scroll := ScrollContainer.new()
	power_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side[1].add_child(scroll)
	var grid := grid_in(scroll, 4)
	for entry in Powers.CATALOG:
		var id := String(entry.id)
		var tile := tile_in(grid, 122.0, draw_power_tile)
		tile.set_meta("id", id)
		tile.pressed.connect(func(): toggle(id))
		power_tiles.append(tile)
	var bag := Bag.new()
	bag.room = self
	bag.power_shop = Shelf.new()
	bag.power_shop.room = self
	combo_book = ComboBook.new(bag)
	combo_book.hide()
	side[1].add_child(combo_book)
	combo_book.carry.connect(carry_combo)
	power_ready = hud.dock_key(frame.dock, "PRONTO")
	power_ready.pressed.connect(send)

func filter_powers(index: int) -> void:
	hud.choose_tab(power_tabs, index)
	power_scroll.visible = index < 3
	combo_book.visible = index == 3
	for k in power_tiles.size():
		power_tiles[k].visible = index == 0 or String(Powers.CATALOG[k].kind) == ["", "ataque", "defesa"][index % 3]
	refresh()

## Um toque num combo leva as abilidades dele: as duas, ou a que faz par com a ultimate deste robô.
func carry_combo(ids: Array) -> void:
	if ids.size() == 2:
		kit = ids.duplicate()
	elif ids.size() == 1 and not kit.has(ids[0]):
		kit = [ids[0], kit[0] if kit[0] != "" else kit[1]]
	refresh()

## Para o livro dos combos, a sala faz de loja: as abilidades que se têm, com a mochila e o robô que aqui se estão a escolher.
class Bag extends RefCounted:
	var room
	var power_shop
	func own_ultimate() -> String:
		return String(Skins.CATALOG[room.skin].ultimate)
	func robot_portrait(index: int, big: bool) -> Texture2D:
		return room.hud.robot_portrait(index, big)

class Shelf extends RefCounted:
	var room
	var kit: Array:
		get: return room.kit
	var bricks:
		get: return room.hud.power_shop.bricks
	var combos_done:
		get: return room.hud.power_shop.combos_done
	var combos_perfect:
		get: return room.hud.power_shop.combos_perfect
	func is_owned(id: String) -> bool:
		return room.hud.power_shop.is_owned(id)

func toggle(id: String) -> void:
	if not hud.power_shop.is_owned(id):
		return
	if kit.has(id):
		kit[kit.find(id)] = ""
	elif kit.has(""):
		kit[kit.find("")] = id
	else:
		# Já há duas: a nova entra no lugar da mais antiga.
		kit = [kit[1], id]
	refresh()

func draw_power_stage(on: Control) -> void:
	var hue := hue_of(skin)
	# Numa coluna alta (o ecrã deitado), o robô em cima e as abilidades por baixo dele; numa faixa, ao lado.
	var tall := on.size.y > on.size.x * 0.7
	UiKit.slab(on, Rect2(Vector2.ZERO, on.size), UiKit.CARD_HI, 26.0)
	if tall:
		fighter(on, skin, Rect2(0, 0, on.size.x, on.size.y * 0.70), false, UiKit.slab_points(Rect2(Vector2.ZERO, on.size), 26.0))
		UiKit.fill(on, Rect2(0, on.size.y * 0.66, on.size.x - 14.0, on.size.y * 0.34), Color(UiKit.NIGHT, 0.55))
	else:
		fighter(on, skin, Rect2(0, 0, on.size.x * 0.40, on.size.y), false, UiKit.slab_points(Rect2(Vector2.ZERO, Vector2(on.size.x * 0.44, on.size.y)), 26.0))
	var from := 0.0 if tall else on.size.x * 0.40
	var gap := (on.size.x - from - 26.0) / 3.0
	var line := on.size.y * (0.77 if tall else 0.44)
	for k in 3:
		var id: String = String(kit[k]) if k < 2 else String(Skins.CATALOG[skin].ultimate)
		var at := Vector2(from + gap * (k + 0.5), line)
		power_plate(on, at, id, 40.0, hue if k == 2 else UiKit.SUN)
		var words := power_name(id) if id != "" else tr("ESCOLHE")
		write(on, UiKit.label_font(), Vector2(at.x, line + (66.0 if tall else 74.0)), words, gap - 8.0, 18, UiKit.WHITE, true)
		if k == 2:
			write(on, UiKit.label_font(), Vector2(at.x, line + (88.0 if tall else 98.0)), tr("ULTIMATE"), gap - 8.0, 15, hue, true)
	# Os combos que dá o que se leva.
	var found: Array = Combos.in_kit([kit[0], kit[1], String(Skins.CATALOG[skin].ultimate)].filter(func(id): return String(id) != ""))
	if not found.is_empty():
		write(on, UiKit.label_font(), Vector2(from + 6.0, on.size.y - 16.0), tr("COMBOS") + ":  " + "  ·  ".join(found.map(func(entry): return tr(String(entry.name)))), on.size.x - from - 40.0, 17, UiKit.SUN)

func draw_power_tile(tile: Button) -> void:
	var id := String(tile.get_meta("id"))
	var on: bool = kit.has(id)
	var open: bool = hud.power_shop != null and hud.power_shop.is_owned(id)
	var face := Rect2(Vector2(3, 3), tile.size - Vector2(6, 6))
	UiKit.slab(tile, face, UiKit.SUN if on else UiKit.CARD_HI, 14.0)
	var ink: Color = UiKit.ON_SUN if on else Color(UiKit.WHITE, 1.0 if open else 0.28)
	MapKey.draw_power(tile, face.get_center() - Vector2(0, 14), id, ink, 58.0)
	write(tile, UiKit.label_font(), Vector2(face.get_center().x, face.end.y - 12), power_name(id), face.size.x - 14.0, 16, ink, true)

func send() -> void:
	if sent or kit.has(""):
		return
	sent = true
	ready_with.emit(skin, kit.duplicate())
	go("duelo")

# --- 3. Frente a frente ------------------------------------------------------------------------
func build_duel() -> void:
	var frame := page("duelo", "DUELO WI-FI", "", func(): left.emit())
	var above := Control.new()
	above.size_flags_vertical = Control.SIZE_EXPAND_FILL
	above.size_flags_stretch_ratio = 0.5
	above.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.body.add_child(above)
	duel_card = canvas(frame.body, draw_duel)
	duel_card.custom_minimum_size.y = 720 if not hud.desk() else 560
	var below: Control = above.duplicate()
	below.size_flags_stretch_ratio = 1.0
	frame.body.add_child(below)

func draw_duel(on: Control) -> void:
	draw_pair(on, Rect2(Vector2.ZERO, on.size), 1.0)

## Os dois lado a lado: tu à esquerda, o rival à direita, com as três abilidades de cada um por baixo. Enquanto o rival não acaba,
## do lado dele só há um ponto de interrogação.
func draw_pair(on: Control, area: Rect2, big: float) -> void:
	var lean := area.size.y * 0.16
	var half := area.size.x * 0.5
	var known := met()
	for side in 2:
		var mine := side == 0
		var hue: Color = YOURS if mine else RIVAL
		var cut := area.position.x + half
		var shape := PackedVector2Array([area.position, Vector2(cut + lean * 0.5 - 5.0, area.position.y), Vector2(cut - lean * 0.5 - 5.0, area.end.y), Vector2(area.position.x, area.end.y)]) if mine else \
			PackedVector2Array([Vector2(cut + lean * 0.5 + 5.0, area.position.y), Vector2(area.end.x, area.position.y), area.end, Vector2(cut - lean * 0.5 + 5.0, area.end.y)])
		shape_in(on, shape, UiKit.CARD_HI.lerp(hue, 0.30))
		var who: int = skin if mine else int(rival.get("skin", 0))
		var foot := area.end.y - 184.0 * big
		# O meio de cada metade, à altura a que se escreve: a racha inclina-se.
		var middle := func(y: float) -> float:
			var edge := cut + lean * (0.5 - (y - area.position.y) / area.size.y)
			return (area.position.x + edge) * 0.5 if mine else (edge + area.end.x) * 0.5
		if mine or known:
			var stand := area.position.y + (area.size.y - 150.0 * big) * 0.62
			fighter(on, who, Rect2(middle.call(stand) - half * 0.5, area.position.y, half, area.size.y - 150.0 * big), not mine, shape)
			var bag: Array = (kit if mine else rival.kit).slice(0, 2) + [String(Skins.CATALOG[who].ultimate)]
			# Por baixo dos dois, uma faixa escura onde se lê.
			var band := Geometry2D.intersect_polygons(shape, PackedVector2Array([Vector2(area.position.x, foot - 18.0 * big), Vector2(area.end.x, foot - 18.0 * big), area.end, Vector2(area.position.x, area.end.y)]))
			for piece in band:
				shape_in(on, piece, Color(UiKit.NIGHT, 0.72))
			write(on, UiKit.key_font(), Vector2(middle.call(foot), foot + 24.0 * big), String(Skins.CATALOG[who].name), half - 56.0, int(38 * big), UiKit.WHITE, true)
			var won := str(int(score[side]))
			write(on, UiKit.title_font(), Vector2(area.position.x + 52.0 * big if mine else area.end.x - 52.0 * big, area.position.y + 92.0 * big), won, 160.0, int(84 * big), UiKit.WHITE, true, 7)
			for k in 3:
				var y := foot + 82.0 * big
				var at := Vector2(middle.call(y) + (k - 1) * 98.0 * big, y)
				power_plate(on, at, String(bag[k]), 33.0 * big, hue_of(who) if k == 2 else UiKit.WHITE)
				write(on, UiKit.label_font(), Vector2(at.x - lean * 0.10, foot + 140.0 * big), power_name(String(bag[k])), 94.0 * big, int(15 * big), Color(UiKit.WHITE, 0.9), true)
		else:
			var beat := 0.55 + 0.25 * sin(clock * 3.0)
			write(on, UiKit.title_font(), Vector2(middle.call(area.get_center().y), area.get_center().y - 10.0), "?", half, int(190 * big), Color(UiKit.WHITE, beat), true)
			write(on, UiKit.label_font(), Vector2(middle.call(foot + 30.0), foot + 60.0 * big), tr("O RIVAL ESTÁ A ESCOLHER"), half - 56.0, int(20 * big), Color(UiKit.WHITE, 0.9), true)
	var line := [Vector2(area.position.x + half + lean * 0.5, area.position.y), Vector2(area.position.x + half - lean * 0.5, area.end.y)]
	on.draw_line(line[0], line[1], UiKit.SUN, 7.0 * big, true)
	write(on, UiKit.title_font(), area.get_center() + Vector2(0, 8.0 * big), "VS", 300.0, int(104 * big), UiKit.SUN, true, 14)

# --- 4. O mapa ---------------------------------------------------------------------------------
func build_maps() -> void:
	var frame := page("mapa", "O MAPA", "", func(): left.emit())
	map_words = hud.caption("")
	frame.head.get_child(0).add_child(map_words)
	var side := halves(frame.body, 1.35)
	map_card = canvas(side[0], draw_map)
	map_card.custom_minimum_size.y = 430
	map_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	film = VideoStreamPlayer.new()
	film.expand = true
	film.loop = true
	film.volume_db = -80.0
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film.show_behind_parent = true
	map_card.add_child(film)
	map_grid = grid_in(side[1], 4 if side[0] == side[1] else 3)
	for id in Campaign.ARENAS:
		var tile := tile_in(map_grid, 112.0 if side[0] == side[1] else 126.0, draw_map_tile)
		tile.set_meta("place", String(id))
		tile.pressed.connect(func(): if host: show_place(String(id)))
		map_tiles.append(tile)
	map_go = hud.dock_key(frame.dock, "COMEÇAR")
	map_go.pressed.connect(func():
		if host and place != "":
			film.stop()
			start_asked.emit(place))

## O mapa que se está a ver: no telemóvel do anfitrião, o que ele tocou; no do convidado, o que chega de lá.
func show_place(id: String) -> void:
	if not Campaign.ARENAS.has(id) or id == place:
		return
	place = id
	picture("mapa:" + id, hud.arena_scene(id))
	roll_film()
	if host:
		place_shown.emit(id)
	refresh()

func roll_film() -> void:
	film.stop()
	film.stream = null
	if step != "mapa" or place == "" or not ResourceLoader.exists(FILM % place):
		return
	film.stream = load(FILM % place)
	film.play()

func draw_map(on: Control) -> void:
	var area := Rect2(Vector2.ZERO, on.size)
	# O vídeo corre por trás; enquanto não há a primeira imagem dele, vê-se a fotografia do sítio.
	if film.stream == null or film.stream_position < 0.05:
		UiKit.cover(on, pictures.get("mapa:" + place), area, 0.45)
	on.draw_rect(Rect2(0, on.size.y - 96.0, on.size.x, 96.0), Color(UiKit.NIGHT, 0.55))
	if place != "":
		write(on, UiKit.key_font(), Vector2(24, on.size.y - 46), tr(hud.arena_title(place)), on.size.x - 48.0, 38, UiKit.WHITE)
		var owner: int = Campaign.owner_of(place)
		write(on, UiKit.label_font(), Vector2(24, on.size.y - 18), tr("A CASA DE %s") % String(Skins.CATALOG[owner].name), on.size.x - 48.0, 19, hue_of(owner))
	UiKit.slab(on, area, Color.TRANSPARENT, 0.0, UiKit.SUN, 4)

func draw_map_tile(tile: Button) -> void:
	var id := String(tile.get_meta("place"))
	var face := Rect2(Vector2(3, 3), tile.size - Vector2(6, 6))
	UiKit.slab(tile, face, UiKit.CARD_HI, 12.0)
	UiKit.cover_slab(tile, picture("mapa:" + id, hud.arena_scene(id)), face, 12.0, 0.45, Color.WHITE if id == place else Color(0.72, 0.74, 0.80))
	write(tile, UiKit.label_font(), Vector2(face.get_center().x, face.end.y - 9), tr(hud.arena_title(id)), face.size.x - 14.0, 15, UiKit.WHITE, true)
	if id == place:
		UiKit.slab(tile, face, Color.TRANSPARENT, 12.0, UiKit.SUN, 5)

# --- A sala ------------------------------------------------------------------------------------
## Abre-se à chegada do outro, com o robô e as abilidades que se tinham.
func open(p_host: bool, p_skin: int, p_kit: Array, first_place: String) -> void:
	host = p_host
	skin = p_skin
	kit = [String(p_kit[0]), String(p_kit[1])]
	end_clash()
	rival = {}
	sent = false
	shown = 0.0
	place = ""
	map_grid.visible = host
	map_go.visible = host
	map_words.text = "Escolhe onde se joga" if host else "O anfitrião está a escolher"
	hud.raise_page(self)
	show()
	step = ""
	go("robo")
	if first_place != "":
		show_place(first_place)

func close() -> void:
	end_clash()
	film.stop()
	film.stream = null
	step = ""
	hide()

func go(id: String) -> void:
	if sent and id in ["robo", "poderes"]:
		return
	step = id
	for key in pages:
		pages[key].visible = key == id
	hud.layout_pages()
	UiMotion.enter(pages[id])
	if id == "mapa":
		roll_film()
	refresh()

## O outro também já escolheu: os dois batem-se no cartão VS, o mesmo de todas as partidas; ele abre-se e ficam lado a lado.
func reveal(p_rival: Dictionary) -> void:
	end_clash()
	rival = p_rival
	shown = 0.0
	var who := int(rival.skin)
	var home := ""
	for id in Campaign.ARENAS:
		if Campaign.owner_of(id) == who:
			home = String(id)
	clash = MatchIntro.card_for({"you": skin, "rival": who, "title": tr("DUELO WI-FI"), "world": home if home != "" else place}, hud)
	clash.opened.connect(end_clash)
	add_child(clash)
	clash.mouse_filter = Control.MOUSE_FILTER_STOP
	refresh()

func end_clash() -> void:
	if is_instance_valid(clash):
		clash.queue_free()
	clash = null

## Já se sabe quem é o outro (e, com o cartão VS a chegar, já foi o embate).
func met() -> bool:
	return not rival.is_empty() and (clash == null or clash.since() > 0.0)

func refresh() -> void:
	power_ready.disabled = kit.has("")
	combo_book.refresh()
	for list in [robot_tiles, power_tiles, map_tiles]:
		for tile in list:
			tile.queue_redraw()
	for sheet in [robot_stage, power_stage, duel_card, map_card] + tags:
		sheet.queue_redraw()

## Há coisas a mexer: a cadência do ecrã sobe (main.gd, idle_frame_rate).
func lively() -> bool:
	return visible and (step == "mapa" or step == "duelo")

func _process(dt: float) -> void:
	if not visible:
		return
	clock += dt
	if step == "duelo":
		if clash != null:
			if clash.clock > MatchIntro.HOLD:
				clash.open_doors()
		elif not rival.is_empty():
			shown += dt
			if shown > SHOWDOWN:
				go("mapa")
				return
		if shown == 0.0:
			duel_card.queue_redraw()
	elif step == "mapa":
		if film.stream != null:
			film.position = Vector2.ZERO
			film.size = map_card.size
			if film.stream_position < 0.4:
				map_card.queue_redraw()

# --- Traços ------------------------------------------------------------------------------------
func canvas(into: Control, painter: Callable) -> Control:
	var sheet := Control.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.clip_contents = true
	MapKey.icon_filter(sheet)
	sheet.draw.connect(painter.bind(sheet))
	into.add_child(sheet)
	return sheet

## Num ecrã deitado (a versão para PC), a página fica em duas colunas: à esquerda o que se está a ver, à direita a escolha.
func halves(body: Control, ratio: float) -> Array:
	if not hud.desk():
		return [body, body]
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	var out: Array = []
	for k in 2:
		var side := VBoxContainer.new()
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.size_flags_vertical = Control.SIZE_EXPAND_FILL
		side.size_flags_stretch_ratio = ratio if k == 0 else 1.0
		side.add_theme_constant_override("separation", 10)
		row.add_child(side)
		out.append(side)
	return out

func grid_in(into: Control, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	into.add_child(grid)
	return grid

func tile_in(grid: GridContainer, high: float, painter: Callable) -> Button:
	var tile := Button.new()
	tile.focus_mode = Control.FOCUS_NONE
	tile.custom_minimum_size.y = high
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		tile.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	MapKey.icon_filter(tile)
	tile.draw.connect(painter.bind(tile))
	grid.add_child(tile)
	return tile

func picture(key: String, path: String) -> Texture2D:
	# A imagem fica guardada na sala: carregada só enquanto se desenha, desaparecia antes de chegar ao ecrã.
	if not pictures.has(key):
		pictures[key] = load(path) if ResourceLoader.exists(path) else null
	return pictures[key]

func hue_of(index: int) -> Color:
	return Color(String(UiKit.ROBOT_SUNS[index % UiKit.ROBOT_SUNS.size()]))

func power_name(id: String) -> String:
	return tr(String(Powers.entry(id).get("short", "")))

## Um lutador do cartão VS, da altura de `room` e cortado por `shape` (o cartão onde está), virado para o meio.
func fighter(on: Control, index: int, room: Rect2, flipped: bool, shape: PackedVector2Array, tint := Color.WHITE) -> void:
	var art: Texture2D = picture("vs:%d" % index, ART % index)
	if art == null:
		art = hud.robot_portrait(index, false)
	if art == null:
		return
	var high := room.size.y
	var wide := high * art.get_width() / art.get_height()
	# O corpo está a 0,553 da largura da imagem.
	var from := Vector2(room.get_center().x - wide * (0.447 if flipped else 0.553), room.end.y - high)
	var sheet := PackedVector2Array([from, from + Vector2(wide, 0), from + Vector2(wide, high), from + Vector2(0, high)])
	for piece in Geometry2D.intersect_polygons(shape, sheet):
		var uvs := PackedVector2Array()
		for point in piece:
			var u: float = (point.x - from.x) / wide
			uvs.append(Vector2(1.0 - u if flipped else u, (point.y - from.y) / high))
		shape_in(on, piece, tint, uvs, art)

## Um pedaço que sobrou de um corte pode não ter área nenhuma: esse não se desenha.
func shape_in(on: Control, points: PackedVector2Array, tint: Color, uvs := PackedVector2Array(), art: Texture2D = null) -> void:
	if points.size() > 2 and not Geometry2D.triangulate_polygon(points).is_empty():
		on.draw_colored_polygon(points, tint, uvs, art)

func power_plate(on: Control, at: Vector2, id: String, half: float, tone: Color) -> void:
	var box := Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0)
	UiKit.slab(on, box, Color(UiKit.NIGHT, 0.82 * tone.a), half * 0.36)
	UiKit.fill(on, Rect2(box.position.x, box.end.y - half * 0.12, box.size.x - half * 0.36, half * 0.12), tone)
	if id != "":
		MapKey.draw_power(on, at, Powers.base_id(id) if MapKey.power_cell(id) < 0 else id, tone, half * 1.45)

func write(on: Control, font: Font, at: Vector2, text: String, room: float, big: int, ink: Color, centred := false, edge := 7) -> void:
	while big > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > room:
		big -= 1
	if centred:
		at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x * 0.5
		if edge > 7:
			at.y += font.get_ascent(big) * 0.36
	on.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, edge, Color(UiKit.NIGHT, 0.8 * ink.a))
	on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, ink)
