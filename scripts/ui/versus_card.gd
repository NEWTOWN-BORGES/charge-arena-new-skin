extends Control
## O cartão VS, antes de uma partida (match_intro.gd) e de cada batalha da História (story_talk.gd). As duas metades do ecrã
## batem uma na outra e racham num relâmpago: em cima o rival, na arena; em baixo tu, de arma apontada um ao outro. No embate há
## o clarão, a onda, as faíscas e o VS a cair no meio. Ao acabar, as metades abrem-se e por trás já está a partida.
## Desenhado para 720 de largura; estica com o telemóvel.

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const BACK = preload("res://shaders/vs_fundo.gdshader")
const ROBOT = preload("res://shaders/vs_robo.gdshader")
const BOLT = preload("res://shaders/vs_raio.gdshader")
const LETTERS = preload("res://shaders/vs_letras.gdshader")
const SLAM_SOUND = preload("res://audio/sfx/premium/vs.wav")
const ART := "res://art/ui/cards/vs/cast_%d.png"      # tools/render_vs.gd e tools/art/vs_fighters.py
const YOURS := Color("22c8ff")
const RIVAL := Color("ff3b4f")
const LEAN := -0.235                 # a inclinação da racha
const LEAN_WIDE := PI * 0.5 + 0.24   # num ecrã deitado racha-se de alto a baixo: tu à esquerda, o rival à direita
const SLAM := 0.20                   # quando as metades se batem
const OPEN_SECONDS := 0.36
const ART_BODY := 0.553              # onde está o corpo do lutador na largura da imagem
const ART_SHAPE := 1.5               # largura por altura da imagem
const UNSEEN := 0.012                # o que só aparece no embate já se desenha antes, sem se ver, para não haver um soluço nesse instante

signal opened

var info: Dictionary = {}            # you, rival, picture, title, place, tip; e rival_name e art (Callable) para quem não tem imagem
var progress := -1.0                 # a barra de baixo (-1 = sem barra)
var safe_top := 0.0
var safe_bottom := 0.0
var volume_db := 0.0
var haptics := false
var clock := 0.0
var opening := -1.0

var stage: Control
var back: ColorRect
var bolt: ColorRect
var fighters: Array[TextureRect] = []      # [rival, tu]
var ink: Control
var letters: Control
var sound: AudioStreamPlayer
var sparks: Array = []                     # [onde, velocidade, vida, vida ao nascer, cor]
var arcs: Array = []                       # os raios curtos à volta do VS: [pontos, vida]
var _arc_in := 0.0
var _spark_in := 0.0
var _slammed := false
var _frames := 0

func setup(data: Dictionary) -> void:
	info = data

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	stage = Control.new()
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(stage)
	back = ColorRect.new()
	back.material = _painted(BACK, {"above": RIVAL, "below": YOURS, "arena": info.get("picture")})
	if info.get("picture") != null:
		back.material.set_shader_parameter("arena_size", (info.picture as Texture2D).get_size())
	stage.add_child(back)
	for side in 2:
		var who: int = int(info.get("rival" if side == 0 else "you", 0))
		var body := TextureRect.new()
		body.texture = picture_of(who)
		body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		body.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if not ResourceLoader.exists(ART % who) else TextureRect.STRETCH_SCALE
		body.flip_h = side == 1
		body.material = _painted(ROBOT, {"tone": RIVAL if side == 0 else YOURS, "cut": 0.0 if side == 0 else -1.0,
			"light": Vector2(-0.30, 0.95) if side == 0 else Vector2(-0.30, -0.95)})
		fighters.append(body)
	stage.add_child(fighters[0])
	bolt = ColorRect.new()
	bolt.material = _painted(BOLT, {"above": RIVAL, "below": YOURS})
	stage.add_child(bolt)
	stage.add_child(fighters[1])
	ink = Control.new()
	ink.draw.connect(_draw_ink)
	stage.add_child(ink)
	letters = Control.new()
	letters.material = _painted(LETTERS, {"left_tone": YOURS, "right_tone": RIVAL, "high": 170.0})
	letters.draw.connect(_draw_letters)
	stage.add_child(letters)
	for part in [back, fighters[0], bolt, fighters[1], ink, letters]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
	sound = AudioStreamPlayer.new()
	sound.stream = SLAM_SOUND
	add_child(sound)
	sound.volume_db = volume_db
	place()

func _painted(shader: Shader, values: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	for key in values:
		mat.set_shader_parameter(key, values[key])
	return mat

## O lutador em pose de combate; quem não tem essa imagem usa a que o jogo tiver dele.
func picture_of(skin: int) -> Texture2D:
	if ResourceLoader.exists(ART % skin):
		return load(ART % skin)
	return info.art.call(skin) if info.has("art") else null

func name_of(side: int) -> String:
	if side == 0 and info.has("rival_name"):
		return String(info.rival_name)
	var skin: int = int(info.get("rival" if side == 0 else "you", 0))
	return tr(String(Skins.CATALOG[skin].name)) if skin >= 0 and skin < Skins.CATALOG.size() else "?"

## As metades abrem-se e o cartão acaba (opened).
func open_doors() -> void:
	if opening < 0.0:
		opening = 0.0
		progress = 1.0 if progress >= 0.0 else progress
		throw_sparks(26)

## Há quanto foi o embate (negativo: ainda não foi).
func since() -> float:
	return clock - SLAM

func wide() -> bool:
	return size.x > size.y

func unit() -> float:
	return minf(size.x / 1480.0, size.y / 830.0) if wide() else minf(size.x / 720.0, size.y / 1480.0)

func middle() -> Vector2:
	return Vector2(size.x * 0.5, size.y * (0.5 if wide() else 0.47))

func lean() -> float:
	return LEAN_WIDE if wide() else LEAN

func along() -> Vector2:
	return Vector2.from_angle(lean())

func down() -> Vector2:
	return Vector2.from_angle(lean() + PI * 0.5)

## Quanto as metades estão afastadas da racha, em píxeis.
func gap() -> float:
	var apart := 0.0
	if opening >= 0.0:
		apart = pow(clampf(opening / OPEN_SECONDS, 0.0, 1.0), 2.2)
	elif clock < SLAM:
		apart = 1.0 - pow(clock / SLAM, 2.6)
	return apart * (size.x * 0.62 if wide() else size.y * 0.66)

func _process(dt: float) -> void:
	clock += minf(dt, 0.05)            # (a partida monta-se por baixo: um solavanco não salta a animação)
	_frames += 1
	if _frames == 2 and volume_db > -60.0:
		sound.play(clock)              # (o primeiro fotograma prepara as imagens e os shaders; o som só parte com o segundo)
	if not _slammed and clock >= SLAM:
		_slammed = true
		throw_sparks(54)
		if haptics and OS.has_feature("android"):
			Input.vibrate_handheld(70, 0.9)
	if opening >= 0.0:
		opening += minf(dt, 0.05)
		if opening >= OPEN_SECONDS:
			set_process(false)
			hide()
			opened.emit()
			return
	_step_sparks(minf(dt, 0.05))
	_arc_in -= dt
	if _arc_in <= 0.0 and since() > 0.0:
		_arc_in = 0.055
		_new_arcs()
	place()

func place() -> void:
	if stage == null:
		return
	var u := unit()
	var c := middle()
	var hit := since()
	var part := gap()
	var knock := exp(-maxf(hit, 0.0) * 8.0) if hit >= 0.0 else 0.0
	stage.position = Vector2(sin(clock * 91.0), cos(clock * 77.0)) * 24.0 * u * knock
	back.position = -Vector2.ONE * 30.0
	back.size = size + Vector2.ONE * 60.0
	_give(back, {"box": back.size, "middle": c - back.position, "along": along(), "gap": part, "clock": clock, "hit": hit})
	# Os lutadores: o do rival cortado pela racha, tu por cima dela; avançam um para o outro no embate e ficam a respirar.
	var tall := 900.0 * u if wide() else 660.0 * u
	var lunge := (54.0 * exp(-maxf(hit, 0.0) * 6.0) * cos(maxf(hit, 0.0) * 17.0) if hit >= 0.0 else 70.0) * u
	for side in 2:
		var body := fighters[side]
		var grow := 1.0 + 0.018 * clampf(hit, 0.0, 3.0)
		body.size = Vector2(tall * ART_SHAPE, tall)
		var pivot_x := ART_BODY if side == 0 else 1.0 - ART_BODY
		body.pivot_offset = body.size * Vector2(pivot_x, 0.5)
		body.rotation = LEAN * 0.62
		body.scale = Vector2.ONE * grow
		var at_x := (104.0 if side == 0 else -112.0) * u
		var seam := at_x * tan(LEAN)
		var at := c + Vector2(at_x, seam + (-tall * 0.5 + 34.0 * u if side == 0 else tall * 0.5 + 52.0 * u))
		if wide():
			at = c + Vector2(size.x * (0.255 if side == 0 else -0.255), 46.0 * u)
			at += down() * part * (-1.0 if side == 0 else 1.0) + Vector2(lunge * (1.0 if side == 0 else -1.0), 0.0)
		else:
			at += down() * part * (-1.0 if side == 0 else 1.0) + along() * lunge * (-1.0 if side == 0 else 1.0)
		body.position = at - body.pivot_offset
		_give(body, {"clock": clock + side * 3.0, "flash": exp(-hit * 12.0) if hit >= 0.0 else 0.0, "middle": c + stage.position, "down": down(), "sink": size.y + 30.0 * u if wide() else size.y - 60.0 * u + part})
	_give(fighters[0], {"cut": part})
	bolt.size = Vector2(size.length() * 1.1, 420.0 * u)
	bolt.pivot_offset = bolt.size * 0.5
	bolt.rotation = lean()
	bolt.position = c - bolt.size * 0.5
	_give(bolt, {"box": bolt.size, "clock": clock, "hit": hit, "power": (1.0 + knock) * (1.0 - clampf(opening / OPEN_SECONDS * 1.4, 0.0, 1.0))})
	ink.size = size
	ink.queue_redraw()
	letters.position = c
	letters.rotation = LEAN * 0.62
	letters.scale = Vector2.ONE * u * (1.0 + 2.3 * exp(-maxf(hit, 0.0) * 17.0) * cos(maxf(hit, 0.0) * 20.0) + 0.010 * sin(clock * 41.0)) * (1.0 + maxf(opening, 0.0) * 2.0)
	letters.modulate.a = 1.0 - clampf(opening / OPEN_SECONDS * 1.6, 0.0, 1.0) if hit >= 0.0 else UNSEEN
	_give(letters, {"clock": clock})
	letters.queue_redraw()

func _give(node: CanvasItem, values: Dictionary) -> void:
	for key in values:
		(node.material as ShaderMaterial).set_shader_parameter(key, values[key])

# --- as faíscas e os raios curtos -----------------------------------------------------------
func throw_sparks(count: int) -> void:
	for i in count:
		var up: bool = randf() < 0.5
		var speed := down() * randf_range(220.0, 1050.0) * (-1.0 if up else 1.0) + along() * randf_range(-620.0, 620.0)
		var life := randf_range(0.35, 1.0)
		sparks.append([middle() + along() * randf_range(-0.52, 0.52) * minf(size.x, size.y * 1.05), speed * unit(), life, life, RIVAL if up else YOURS])

func _step_sparks(dt: float) -> void:
	_spark_in -= dt
	if _spark_in <= 0.0 and since() > 0.1 and opening < 0.0:
		_spark_in = 0.05
		throw_sparks(2)
	for k in range(sparks.size() - 1, -1, -1):
		var s: Array = sparks[k]
		s[2] -= dt
		if s[2] <= 0.0:
			sparks.remove_at(k)
			continue
		s[1] = (s[1] as Vector2) * exp(-1.6 * dt) + Vector2(0, 900.0 * unit() * dt)
		s[0] += s[1] * dt

func _new_arcs() -> void:
	arcs.clear()
	var c := middle()
	for i in 3 if since() > 0.35 else 7:
		var way := Vector2.from_angle(randf() * TAU)
		var from := c + way * randf_range(70.0, 120.0) * unit()
		arcs.append(jagged(from, from + way.rotated(randf_range(-0.5, 0.5)) * randf_range(120.0, 330.0) * unit()))

func jagged(from: Vector2, to: Vector2) -> PackedVector2Array:
	var line := PackedVector2Array([from])
	var across := (to - from).orthogonal() * 0.16
	for k in range(1, 7):
		line.append(from.lerp(to, k / 7.0) + across * randf_range(-1.0, 1.0))
	line.append(to)
	return line

# --- o que está escrito ---------------------------------------------------------------------
func _draw_ink() -> void:
	var u := unit()
	var hit := since()
	for s in sparks:
		var fade: float = clampf(s[2] / s[3], 0.0, 1.0)
		var v: Vector2 = s[1]
		ink.draw_line(s[0], s[0] - v * 0.045, Color((s[4] as Color).lerp(Color.WHITE, 0.55), fade), 3.6 * u * fade + 0.6)
	for line in arcs:
		var seen := randf_range(0.45, 1.0) * (1.0 - clampf(opening / OPEN_SECONDS * 2.0, 0.0, 1.0))
		var mine: bool = (line[line.size() - 1] - middle()).dot(down()) > 0.0
		ink.draw_polyline(line, Color((YOURS if mine else RIVAL).lerp(Color.WHITE, 0.12), 0.50 * seen), 15.0 * u)
		ink.draw_polyline(line, Color((YOURS if mine else RIVAL).lerp(Color.WHITE, 0.55), 0.80 * seen), 7.0 * u)
		ink.draw_polyline(line, Color(1, 1, 1, 0.95 * seen), 3.0 * u)
	var gone := 1.0 - clampf(opening / OPEN_SECONDS * 3.0, 0.0, 1.0) if hit >= 0.0 else UNSEEN
	var c := middle()
	# Em cima, o modo e a arena.
	var enter := maxf(_eased((hit - 0.10) / 0.22), UNSEEN)
	var top := safe_top + 62.0 * u
	var x := 34.0 * u - (1.0 - enter) * 260.0 * u
	_write(Vector2(x, top), String(info.get("title", "")), UiKit.label_font(), 25.0 * u, Color(UiKit.SUN, enter * gone), size.x - 60.0 * u)
	_write(Vector2(x, top + 50.0 * u), String(info.get("place", "")), UiKit.title_font(), 47.0 * u, Color(UiKit.WHITE, enter * gone), size.x - 60.0 * u)
	# Os nomes: o do rival à esquerda, por cima da arma dele; o teu à direita, por baixo da tua.
	var push := down() * gap()
	for side in 2:
		var slide := _eased((hit - 0.06 - side * 0.06) / 0.20)
		var tone := RIVAL if side == 0 else YOURS
		var words: PackedStringArray = name_of(side).split(" ", false)
		if words.size() > 2:
			words = PackedStringArray([" ".join(words.slice(0, words.size() - 1)), words[words.size() - 1]])
		var room := size.x * 0.47
		var big := 76.0 * u
		for word in words:
			big = minf(big, _fitted(UiKit.title_font(), word, big, room))
		var base := Vector2(34.0 * u - (1.0 - slide) * 420.0 * u, c.y - 508.0 * u) - push if side == 0 else Vector2(size.x - 34.0 * u + (1.0 - slide) * 420.0 * u, c.y + 372.0 * u) + push
		# Quem fica encostado à esquerda e quem à direita: deitado, é ao contrário.
		var left_hand: bool = (side == 0) != wide()
		if wide():
			room = size.x * 0.30
			big = minf(big, 88.0 * u)
			base = Vector2(48.0 * u - (1.0 - slide) * 420.0 * u, c.y + 196.0 * u) + push if side == 1 else Vector2(size.x - 48.0 * u + (1.0 - slide) * 420.0 * u, c.y + 196.0 * u) - push
		var tag := tr("RIVAL") if side == 0 else tr("TU")
		var tag_wide := UiKit.key_font().get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, int(23.0 * u)).x + 34.0 * u
		var plate := Rect2(base + Vector2(0.0 if left_hand else -tag_wide, 0.0), Vector2(tag_wide, 36.0 * u))
		UiKit.slab(ink, plate, Color(tone, snappedf(gone, 0.1)), 9.0 * u)
		ink.draw_string(UiKit.key_font(), plate.position + Vector2(0.0, 27.0 * u), tag, HORIZONTAL_ALIGNMENT_CENTER, tag_wide, int(23.0 * u), Color("0a0d14", gone))
		var y := plate.end.y + big * 0.98
		for word in words:
			var span := UiKit.title_font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big)).x
			var at := Vector2(base.x if left_hand else base.x - span, y)
			ink.draw_string_outline(UiKit.title_font(), at + Vector2(0, 3.0 * u), word, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big), int(17.0 * u), Color(0.02, 0.03, 0.06, 0.92 * gone))
			ink.draw_string(UiKit.title_font(), at + Vector2(3.5, 3.5) * u, word, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big), Color(tone, gone))
			ink.draw_string(UiKit.title_font(), at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big), Color(1, 1, 1, gone))
			y += big * 1.02
		var skin: int = int(info.get("rival" if side == 0 else "you", 0))
		if skin >= 0 and skin < Skins.CATALOG.size():
			var arm := tr(String(Skins.CATALOG[skin].weapon)).to_upper()
			var small := _fitted(UiKit.label_font(), arm, 23.0 * u, room)
			var arm_wide := UiKit.label_font().get_string_size(arm, HORIZONTAL_ALIGNMENT_LEFT, -1, int(small)).x
			_write(Vector2(base.x if left_hand else base.x - arm_wide, y - big * 1.02 + 34.0 * u), arm, UiKit.label_font(), small, Color(tone.lerp(Color.WHITE, 0.82), gone), room + 8.0)
	# Em baixo, a dica e a barra.
	var foot := size.y - safe_bottom - 40.0 * u
	if progress >= 0.0:
		var bar := Rect2(Vector2(34.0 * u, foot), Vector2(size.x - 68.0 * u, 8.0 * u))
		UiKit.fill(ink, bar, Color(1, 1, 1, 0.16 * gone))
		var full := Rect2(bar.position, Vector2(bar.size.x * clampf(progress, 0.0, 1.0), bar.size.y))
		UiKit.fill(ink, full, Color(UiKit.SUN, gone))
		ink.draw_circle(Vector2(full.end.x, full.get_center().y), (7.0 + 2.5 * sin(clock * 30.0)) * u, Color(1, 1, 1, 0.9 * gone))
	var tip := String(info.get("tip", ""))
	if tip != "":
		var px := int(18.0 * u)
		var lines := UiKit.body_font().get_multiline_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, size.x - 90.0 * u, px).y
		ink.draw_multiline_string(UiKit.body_font(), Vector2(45.0 * u, foot - 18.0 * u - lines + px), tip, HORIZONTAL_ALIGNMENT_CENTER, size.x - 90.0 * u, px, 3, Color(UiKit.WHITE, 0.72 * enter * gone))

func _draw_letters() -> void:
	# O V um pouco abaixo e o S um pouco acima da racha, com a sombra, o contorno e o enchimento (que o shader pinta).
	var font := UiKit.title_font()
	var word := tr("VS")
	var px := 210
	var wide := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := -wide * 0.5
	for pass_ in 3:
		var at_x := x
		for k in word.length():
			var letter := word.substr(k, 1)
			var at := Vector2(at_x, 82.0 + (9.0 if k == 0 else -9.0))
			match pass_:
				0: letters.draw_string_outline(font, at + Vector2(0, 7), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 46, Color("05070d"))
				1: letters.draw_string_outline(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 20, Color("ffd23f"))
				2: letters.draw_string(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
			at_x += font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

func _eased(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)

func _fitted(font: Font, text: String, px: float, width: float) -> float:
	var s := px
	while s > 10.0 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(s)).x > width:
		s -= 1.0
	return s

func _write(at: Vector2, text: String, font: Font, px: float, color: Color, width: float) -> void:
	if text == "":
		return
	var s := int(_fitted(font, text, px, width))
	ink.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, int(maxf(8.0, s * 0.34)), Color(0.02, 0.03, 0.06, 0.88 * color.a))
	ink.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, color)
