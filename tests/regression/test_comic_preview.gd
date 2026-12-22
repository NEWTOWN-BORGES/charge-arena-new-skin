extends SceneTree
## A prévia da BD em CAPÍTULOS: as 12 páginas aprovadas pela ordem certa, com o capítulo 2
## assinalado como falta, a derrota à parte, o caminho de volta passo a passo e nada gravado.
## E a História jogada, com essas folhas no lugar das vinhetas antigas até ao treino.
const Preview = preload("res://scripts/story/comic_preview.gd")
const Story = preload("res://scripts/story/story_script.gd")
const ComicStory = preload("res://scripts/story/comic_story.gd")
const APPROVED := ["T1-C01-P01", "T1-C01-P02", "T1-C01-P03", "T1-C01-P04",
	"T1-C03-P01", "T1-C03-P02", "T1-C03-P03", "T1-C03-P04", "T1-C03-P05", "T1-C03-P06"]
const DEFEAT := ["T1-C03-D-P01", "T1-C03-D-P02"]
var failures := 0
var game
var hud

func _initialize() -> void: call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + what)

func settle() -> void:
	for i in 4: await process_frame
	# (A primeira folha só aceita toques depois de assentar.)
	while hud != null and is_instance_valid(hud.story_talk) and is_instance_valid(hud.story_talk.comic) and hud.story_talk.comic.visible and hud.story_talk.comic.settling > 0.0:
		await process_frame

func buttons(under: Node) -> Array:
	return under.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree())

func button(under: Node, words: String) -> Button:
	for b in buttons(under):
		# (No mapa novo o botão CAPÍTULOS é um ícone com legenda.)
		if b.text.begins_with(words) or ("caption" in b and b.caption == words): return b
	return null

# Um toque a meio da folha: carregar e largar no mesmo sítio.
func tap(comic, moved := 0.0) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = comic.size * 0.5 + Vector2(0, 0.0 if down else moved)
		comic._gui_input(e)
	await settle()

func back() -> void:
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await settle()

# Tudo o que a leitura não pode mudar: os ficheiros do jogador e o estado do jogo.
func state() -> String:
	var files := []
	for name in DirAccess.get_files_at("user://"):
		files.append(name + FileAccess.get_md5("user://" + name))
	files.sort()
	return str([files, game.mode, game.story_run, game.skins.story_won, game.skins.defeated, game.skins.selected,
		game.campaign.unlocked if "unlocked" in game.campaign else 0, hud.power_shop.bricks, hud.city_map.read_chapters])

func run() -> void:
	root.size = Vector2i(1080, 2340)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await settle()
	hud = game.hud
	if hud.privacy_prompt_open(): hud.answer_privacy(false)
	if hud.tutorial_running(): hud.tutorial.close(true)
	game.configure_test_access(true)
	hud.story_lab = true
	game.open_bosses()
	while not is_instance_valid(hud.city_map): await process_frame
	await settle()
	game.save_skins()
	var before := state()

	# O botão CAPÍTULOS: a prévia por cima e a História de sempre por baixo, inteira.
	button(hud.bosses_overlay, "CAPÍTULOS").pressed.emit()
	await settle()
	var map = hud.city_map
	var listed: int = hud.bosses_entries.chapters[0].size()
	var rows := buttons(map.menu)
	check(rows[0].text == "Prévia da BD" and rows.size() == listed + 2, "A prévia entra por cima dos %d capítulos, sem tirar nenhum" % listed)
	rows[0].pressed.emit()
	await settle()
	var one := button(map.menu, "CAPÍTULO 1 · A MULTA")
	var two := button(map.menu, "CAPÍTULO 2 · UMA CHAMADA")
	var three := button(map.menu, "CAPÍTULO 3 · O TREINO")
	var defeat := button(map.menu, "DERROTA NO TREINO")
	check(one != null and two != null and three != null and defeat != null, "Os capítulos com os números verdadeiros e a derrota à parte")
	check(two.disabled and two.text.contains("AINDA INDISPONÍVEL") and not one.disabled and not three.disabled, "«Uma Chamada» está entre os dois e não se abre")
	check(one.get_index() < two.get_index() and two.get_index() < three.get_index() and three.get_index() + 1 < defeat.get_index(), "A derrota fica separada, depois do seu título")

	# Da multa ao treino: quatro páginas, o cartão do capítulo que falta e seis páginas.
	one.pressed.emit()
	await settle()
	var talk = hud.story_talk
	var comic = talk.comic
	check(comic.visible and comic.previous.disabled and not talk.skip_button.visible, "Abre na primeira página, sem os botões da História")
	var seen := []
	var order := []
	for step in 11:
		order.append(comic.page.id)
		if comic.scroll.visible:
			seen.append(comic.page.id)
			check(comic.paper.texture.get_size() == Vector2(1080, 2340), comic.page.id + " abre inteira")
			check(absf(comic.paper.size.x - talk.size.x) < 1.0 and absf(comic.paper.size.y / comic.paper.size.x - 2340.0 / 1080.0) < 0.01, comic.page.id + " à largura do ecrã")
			check(talk.get_children().filter(func(n): return n.get_script() == comic.get_script()).size() == 1 and comic.sheet.get_child_count() == 1, "Uma folha de cada vez")
			check(comic.scroll.scroll_vertical == 0, comic.page.id + " começa em cima")
			comic.scroll.scroll_vertical = 99999
			await process_frame
			check(comic.paper.get_global_rect().end.y <= comic.strip.get_global_rect().position.y, comic.page.id + " desliza até o fim ficar acima dos botões")
		else:
			check(comic.page.id == "T1-C02" and comic.card_state.text == "AINDA INDISPONÍVEL" and comic.place.text == "CAPÍTULO 2 · UMA CHAMADA", "O capítulo 2 é um aviso, sem quadros")
		check(comic.next.disabled == (step == 10), "SEGUINTE só acaba na última página")
		# Alterna-se o toque na folha com o botão: os dois trazem a seguinte.
		if step == 10: break
		if step % 2 == 0:
			await tap(comic)
		else:
			comic.next.pressed.emit()
			await settle()
	check(seen == APPROVED and order[4] == "T1-C02", "As dez páginas pela ordem, com a falta entre a multa e o treino")
	check(comic.page.id == "T1-C03-P06", "A última página do treino não passa à derrota")
	await tap(comic, 60.0)
	check(talk.visible and comic.page.id == "T1-C03-P06", "Arrastar a folha não a vira")
	for step in 10:
		comic.previous.pressed.emit()
		await settle()
	check(comic.page.id == "T1-C01-P01", "ANTERIOR volta até à primeira")
	comic.back.pressed.emit()
	await settle()
	check(not talk.visible and button(map.menu, "CAPÍTULO 3 · O TREINO") != null, "VOLTAR regressa à lista da prévia")

	# O treino abre na sua página, e recuando encontra-se o capítulo que falta.
	button(map.menu, "CAPÍTULO 3 · O TREINO").pressed.emit()
	await settle()
	check(comic.page.id == "T1-C03-P01", "O capítulo 3 abre na primeira página do treino")
	comic.previous.pressed.emit()
	await settle()
	check(comic.page.id == "T1-C02", "Antes do treino está a falta, não a multa")
	await back()
	check(not talk.visible and is_instance_valid(map.menu), "O voltar do telemóvel fecha a página e fica na lista")

	# O final alternativo, sozinho e com o nome sempre à vista.
	button(map.menu, "DERROTA NO TREINO").pressed.emit()
	await settle()
	var lost := []
	for step in 2:
		lost.append(comic.page.id)
		check(comic.place.text.begins_with("FINAL ALTERNATIVO"), comic.page.id + " diz que é alternativo")
		check(comic.previous.disabled == (step == 0) and comic.next.disabled == (step == 1), "A derrota tem princípio e fim")
		if step == 0: await tap(comic)
	check(lost == DEFEAT and talk.lines.size() == 2, "As duas páginas da derrota, sem se misturarem com a história")

	# De volta, passo a passo, até ao mapa: na última folha, um toque sai (é onde está «Voltar ao mapa»).
	await tap(comic)
	check(not talk.visible, "Na última folha, um toque sai do leitor")
	check(button(map.menu, "CAPÍTULO 1 · A MULTA") != null, "Da página à prévia")
	await back()
	check(buttons(map.menu).size() == listed + 2, "Da prévia aos capítulos")
	check(state() == before, "Ler e fechar não grava nem muda nada")

	# A História original abre e lê-se como sempre.
	buttons(map.menu)[2].pressed.emit()
	await settle()
	check(talk.visible and talk.lines[0][0] == Story.SCENE and not talk.comic.visible and talk.skip_button.visible, "Os capítulos de sempre continuam a abrir no leitor deles")
	talk.close(true)
	await settle()
	game.open_bosses()
	hud.open_chapters()
	await back()
	check(not is_instance_valid(map.menu) and hud.bosses_overlay.visible, "Dos capítulos ao mapa")
	check(game.mode == "menu" and game.story_run.is_empty(), "Nenhuma partida começou")
	await played_story()
	print("COMIC_PREVIEW failures=", failures)
	quit(1 if failures else 0)

func sheets(lines: Array) -> Array:
	return lines.filter(func(l): return l[0] == Story.COMIC).map(func(l): return l[2].id)

# Da multa ao treino jogado, a ganhar e a perder: as folhas novas, uma por toque.
func played_story() -> void:
	hud.story_lab = false
	for won in [true, false]:
		game.skins.story_won.clear()
		game.skins.defeated.clear()
		game.start_story(0, false)
		await settle()
		var talk = hud.story_talk
		var titles: Array = talk.lines.filter(func(l): return l[0] == Story.SCENE).map(func(l): return l[1])
		check(sheets(talk.lines) == APPROVED.slice(0, 6), "A História abre com as folhas da multa e as duas primeiras do treino")
		check(titles == ["NAS SOMBRAS", "A MULTA", "UMA CHAMADA", "O TREINO"], "Os capítulos pela ordem")
		check(talk.lines.any(func(l): return l[0] == Story.BATIDA and l[2].has("phone")) and not talk.lines.any(func(l): return l[0] == Story.AGENTE), "A chamada fica como estava; as falas da multa saem")
		# Dois toques seguidos no título: o primeiro traz a folha, o segundo não a vira.
		talk.turn(talk.lines.find_custom(func(l): return l[0] == Story.COMIC) - 1)
		talk.state = "title"
		talk.state_time = 1.0
		talk.advance()
		var comic = talk.comic
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = comic.size * 0.5
			comic._gui_input(e)
			await process_frame
		check(comic.visible and comic.page.id == "T1-C01-P01", "Dois toques no título não saltam a primeira folha")
		await settle()
		check(comic.visible and comic.page.id == "T1-C01-P01" and comic.previous.disabled and comic.back.text == talk.skip_button.text, "A primeira folha não recua para as falas e tem o SALTAR da História")
		for step in 3: await tap(comic)
		check(comic.page.id == "T1-C01-P04" and not comic.next.disabled, "Um toque, uma folha")
		await tap(comic)
		check(not comic.visible and talk.visible and talk.state == "title" and talk.title_name.text == "UMA CHAMADA", "Depois da multa, a chamada")
		talk.turn(talk.lines.size() - 2)
		await settle()
		check(comic.visible and comic.page.id == "T1-C03-P02" and game.story_run.is_empty(), "A última folha antes do combate é o «Vamos a isso»")
		await tap(comic)
		check(talk.state == "versus" and not comic.visible, "Segue-se o cartão do combate")
		talk.close(false)
		await create_timer(0.3).timeout
		check(bool(game.story_run.get("training", false)), "E o treino joga-se")
		if hud.tutorial_running(): hud.tutorial.close(true)
		game.rules.winner = 0 if won else 1
		game.finish_level()
		await create_timer(1.9).timeout
		await settle()
		check(talk.visible and sheets(talk.lines) == (APPROVED.slice(6) if won else DEFEAT + ["T1-C03-P06"]), "Depois do treino, as folhas de quem " + ("ganhou" if won else "perdeu"))
		check(comic.visible and comic.place.text.begins_with("CAPÍTULO 3 · O TREINO") and comic.place.text.contains("/") == won, "Com o nome do capítulo")
		for step in sheets(talk.lines).size() - 1: await tap(comic)
		check(comic.page.id == "T1-C03-P06" and not comic.next.disabled, "Acaba na inscrição do BIT")
		await tap(comic)
		check(not comic.visible, "E um toque na última continua a História")
		if talk.visible: talk.close(true)
		await create_timer(0.3).timeout
		game.return_to_menu()
		await settle()
	# As folhas só existem em português.
	TranslationServer.set_locale("en")
	check(ComicStory.intro() == Story.INTRO and ComicStory.after_training(true) == Story.TRAINING_WON + Story.TRAINING_AFTER, "Noutra língua corre a História de sempre")
	TranslationServer.set_locale("pt")
