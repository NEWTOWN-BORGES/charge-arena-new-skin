extends SceneTree
## O guião do Modo história (scripts/story/story_script.gd) e o ritmo das falas
## (scripts/story/story_talk.gd): todas as falas têm um falante que existe, cabem na caixa,
## estão traduzidas nas cinco línguas, os cenários existem, e as falas escrevem-se devagar, com
## pausas na pontuação e uma espera antes de avançar.
const Story = preload("res://scripts/story/story_script.gd")
const Talk = preload("res://scripts/story/story_talk.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const CSV = "res://localization/translations.csv"
const MAX_CHARS = 150

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func every_line() -> Array:
	var out: Array = []
	for block in [Story.INTRO, Story.TRAINING_WON, Story.TRAINING_LOST, Story.TRAINING_AFTER, Story.OPENING, Story.S2_INTRO, Story.S2_AFTER_MAGNUS]:
		out += block
	for table in [Story.LINES, Story.S2_LINES]:
		for boss in table:
			for moment in table[boss]:
				out += table[boss][moment]
	for episode in Story.FILLERS + Story.city_episodes():
		for moment in ["intro", "won", "lost"]:
			out += Story.episode_lines(episode, moment)
	return out

func translations() -> Dictionary:
	# The keys of the CSV and whether every language column is filled.
	var rows := {}
	var file := FileAccess.open(CSV, FileAccess.READ)
	file.get_csv_line()
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() >= 6 and row[0] != "":
			var full := true
			for i in range(1, 6):
				full = full and row[i].strip_edges() != ""
			rows[row[0]] = full
	return rows

func check_phone_call(book: Dictionary) -> void:
	# Uma fala pode ocupar vários balões consecutivos. Mantemos a voz e o original
	# em cada um, mas contamos apenas uma vez ao comparar com o guião.
	var expected := []
	var in_call := false
	for line in Story.INTRO:
		if line[0] == Story.SCENE:
			if in_call:
				break
			in_call = line[1] == "UMA CHAMADA"
		elif in_call:
			var phone: bool = line.size() > 2 and bool(line[2].get("phone", false))
			expected.append([line[0], line[1], phone])
	var actual := []
	var speakers := {"BIT": Story.BIT, "BATIDA": Story.BATIDA}
	for panel in book.quadros:
		for balloon in panel.baloes:
			var speech := [speakers.get(balloon.quem), balloon.original, balloon.telefone]
			if actual.is_empty() or actual.back() != speech:
				actual.append(speech)
	check(not expected.is_empty() and expected == actual, "UMA CHAMADA segue as falas do guião e mantém a BATIDA ao telefone")

func check_comic(known: Dictionary) -> void:
	for chapter in ["T1-C00", "T1-C01", "T1-C02", "T1-C03", "T1-C03-D"]:
		var path := "res://scripts/story/comic/%s.json" % chapter
		var book = JSON.parse_string(FileAccess.get_file_as_string(path))
		check(book is Dictionary and not book.get("quadros", []).is_empty(), path)
		if not book is Dictionary:
			continue
		if chapter == "T1-C02":
			check_phone_call(book)
		var ids := {}
		for panel in book.quadros:
			var id := str(panel.id)
			check(not ids.has(id) and id.begins_with(chapter + "-P"), id)
			ids[id] = true
			var art := "res://art/story/comic/%s/%s.webp" % [chapter, id]
			var image := Image.new()
			check(panel.desenho == art and image.load_webp_from_buffer(FileAccess.get_file_as_bytes(art)) == OK, art)
			for balloon in panel.baloes:
				check(known.get(balloon.chave, false) and not balloon.original.is_empty(), id + " · " + balloon.chave)

func run() -> void:
	var lines := every_line()
	check(lines.size() > 300, "o guião tem as duas temporadas inteiras (%d falas)" % lines.size())
	var speakers := [Story.NARRADOR, Story.AGENTE, Story.LOCUTOR, Story.SCENE, Story.VERSUS, Story.PAGE]
	var bad_speaker := []
	var too_long := []
	var untranslated := []
	var no_scene := []
	var known := translations()
	check_comic(known)
	var pages = []
	var panels := {}
	var page_issues := []
	for line in lines:
		var who := int(line[0])
		if not (who in speakers or (who >= 0 and who < Skins.CATALOG.size())):
			bad_speaker.append(line)
		var text := String(line[1])
		if text.length() > MAX_CHARS:
			too_long.append(text)
		if text != "" and not bool(known.get(text, false)):
			untranslated.append(text)
		var options: Dictionary = line[2] if line.size() > 2 and line[2] is Dictionary else {}
		for key in ["chapter", "place"]:
			var value := String(options.get(key, ""))
			if value != "" and not bool(known.get(value, false)):
				untranslated.append(value)
		if who == Story.PAGE:
			pages.append(line)
			if options.panels.size() != options.captions.size() or options.panels.size() not in [2, 3]:
				page_issues.append(line)
			for key in options.panels:
				if panels.has(key) or not ResourceLoader.exists("res://art/story/panels/%s.jpg" % key):
					page_issues.append(key)
				panels[key] = true
			for words in options.captions:
				if not known.get(words, false):
					untranslated.append(words)
		if who == Story.SCENE:
			var bg := String(options.get("bg", "estadio"))
			if not ResourceLoader.exists("res://art/story/scenes/%s.png" % bg):
				no_scene.append(bg)
	check(pages.size() == 20 and page_issues.is_empty(), "20 páginas com vinhetas únicas e legendas %s" % [page_issues])
	check(bad_speaker.is_empty(), "todas as falas têm um falante que existe %s" % [bad_speaker])
	check(too_long.is_empty(), "nenhuma fala passa de %d letras %s" % [MAX_CHARS, too_long])
	check(untranslated.is_empty(), "tudo traduzido nas cinco línguas %s" % [untranslated])
	check(no_scene.is_empty(), "todos os cenários existem %s" % [no_scene])
	# Os momentos que o jogo pede: antes, ganhou e perdeu para cada rival, e a lição do HÉLIO.
	var holes := []
	for boss in Story.ORDER:
		for moment in ["before", "won", "lost"]:
			if Story.lines(boss, moment).is_empty():
				holes.append("%d/%s" % [boss, moment])
	check(holes.is_empty() and not Story.lines(Story.TEACHER, "teach").is_empty(), "cada rival da Temporada 1 tem as suas falas %s" % [holes])
	holes = []
	for boss in Story.ORDER_HARD:
		if boss != Story.MAGNUS and (Story.hard_lines(boss, "before").is_empty() or Story.hard_lines(boss, "won").is_empty()):
			holes.append(boss)
	check(holes.is_empty(), "cada rival da Temporada 2 tem as suas falas %s" % [holes])
	# Vencido, o rival diz a primeira fala atordoado, sem perder as outras opções.
	var won: Array = Story.lines(Story.ROSCA, "won")
	check(won[0].size() == 3 and String(won[0][2].get("mood", "")) == "hit", "o vencido fala atordoado")
	var again: Array = Story.lines(Story.ROSCA, "won")
	check(again[0].size() == 3, "as falas do guião não mudam de uma leitura para a outra")
	# O prólogo: dois vultos ainda na sombra.
	var shadows := 0
	for line in Story.INTRO:
		if line.size() > 2 and line[2] is Dictionary and bool(line[2].get("shadow", false)):
			shadows += 1
	check(shadows >= 4, "o prólogo abre com vultos na sombra (%d falas)" % shadows)
	# O ritmo: mais devagar do que antes (40 letras por segundo), com pausas e a espera antes de avançar.
	check(Talk.TYPE_SPEED <= 26.0, "as falas escrevem-se devagar (%.0f letras/s)" % Talk.TYPE_SPEED)
	check(Talk.PAUSE_LONG > Talk.PAUSE_SHORT and Talk.PAUSE_SHORT > 0.0, "pausas maiores nos pontos do que nas vírgulas")
	check(Talk.SETTLE_SECONDS >= 0.3, "uma espera curta antes de a fala seguinte poder entrar")
	check(Talk.TITLE_SECONDS >= 3.0, "o cartão de capítulo fica o tempo de se ler")
	# A fala no ecrã: o primeiro toque mostra a fala inteira; o segundo, logo a seguir, não salta.
	var talk = Talk.new()
	root.add_child(talk)
	await process_frame
	var page_ok = true
	for page in pages:
		talk.start([page])
		page_ok = page_ok and talk.state == "page" and talk.revealed == 1
		for i in page[2].panels.size():
			page_ok = page_ok and talk.revealed == i + 1
			talk.advance()
		page_ok = page_ok and talk.panels.is_empty() and not talk.visible
	check(page_ok, "cada toque revela uma vinheta e a saída liberta as imagens")
	talk.start([pages[0]])
	talk.close(true)
	check(talk.panels.is_empty(), "saltar a página liberta as imagens")
	# No synth voices in the test: a syllable still playing at exit would hold its stream.
	for key in ["0", "8"]:
		for n in 6:
			talk.voices[Talk.VOICES % [key, n]] = null
	talk.start([[Story.BIT, "Uma fala comprida, com uma vírgula. E um ponto final, para ver as pausas."], [Story.BATIDA, "A seguinte."]])
	await process_frame
	talk.advance()
	check(talk.index == 0 and talk.typed >= talk.text.get_total_character_count(), "o primeiro toque mostra a fala inteira")
	talk.advance()
	check(talk.index == 0, "um segundo toque logo a seguir não salta a fala")
	talk.state_time += Talk.SETTLE_SECONDS + 0.05
	talk.advance()
	check(talk.index == 1, "depois da espera, o toque passa à fala seguinte")
	# A escrita pára na pontuação.
	talk.start([[Story.BIT, "Sim, claro. Depois."]])
	await process_frame
	for i in 30:
		talk.type_line(0.05)
		if talk.hold > 0.0:
			break
	check(talk.hold > 0.0 and talk.text.text.substr(int(talk.typed) - 1, 1) == ",", "a escrita respira na vírgula")
	# The synth voice may still be playing a syllable: stop it so nothing holds the stream.
	talk.voice.stop()
	talk.voice.stream = null
	talk.textures.clear()
	talk.voices.clear()
	talk.queue_free()
	for i in 3:
		await process_frame
	# The interface kit keeps its theme and fonts in static caches: let them go before quitting.
	UiKit._theme = null
	UiKit._fonts.clear()
	UiKit._symbols = null
	UiKit._atlas = null
	await process_frame
	if failures > 0:
		push_error("FAILURES: %d" % failures)
		quit(1)
		return
	print("ALL PASSED")
	quit(0)
