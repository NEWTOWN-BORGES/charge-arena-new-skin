extends SceneTree
## O RANQUEADO (scripts/progression/ranked.gd): marcas, divisões, série de promoção, Firmeza e
## escudo, proteção a seguir a uma subida, pontos de Mestre para cima, gravação assinada e a
## dificuldade do bot a subir com o escalão.
const Ranked = preload("res://scripts/progression/ranked.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func run() -> void:
	# Os títulos vêm traduzidos: o teste lê-os em português, seja qual for a língua gravada.
	TranslationServer.set_locale("pt")
	var r = Ranked.new()
	r.path = "user://test_ranked.cfg"
	check(r.title() == "FERRO IV" and r.marks_needed() == 2, "começa em Ferro IV, com 2 marcas por divisão")
	# Ferro IV: duas vitórias enchem as marcas, a terceira sobe para Ferro III.
	check(r.record(true).event == "mark", "uma vitória dá uma marca")
	r.streak = 0
	r.record(true)
	r.streak = 0
	check(r.marks == 2, "as marcas enchem")
	var up = r.record(true)
	check(up.event == "division_up" and r.title() == "FERRO III" and r.marks == 0, "com as marcas cheias, a vitória sobe de divisão (%s)" % r.title())
	# A terceira vitória seguida vale duas marcas.
	r.streak = 2
	r.marks = 0
	check(r.record(true).event == "mark2" and r.marks == 2, "a terceira vitória seguida vale duas marcas")
	# Derrotas: tira uma marca; sem marcas desce de divisão.
	r.streak = 0
	r.shields = 0
	r.fortitude = 0
	r.marks = 1
	check(r.record(false).event == "mark_lost" and r.marks == 0, "uma derrota tira uma marca")
	check(r.record(false).event == "division_down" and r.title() == "FERRO IV", "sem marcas, a derrota desce de divisão")
	check(r.marks == r.marks_needed() - 1, "quem desce de divisão fica com as marcas quase cheias")
	r.marks = 0
	check(r.record(false).event == "floor" and r.title() == "FERRO IV", "Ferro IV é o chão")
	# Firmeza: quatro vitórias enchem a barra e dão o escudo, que guarda uma marca.
	r.fortitude = 0
	r.shields = 0
	for i in 4:
		r.streak = 0
		r.record(true)
	check(r.shields == 1 and r.fortitude == 0, "a barra de Firmeza cheia dá um escudo")
	var marks_before: int = r.marks
	check(r.record(false).event == "shield" and r.marks == marks_before and r.shields == 0, "o escudo guarda a marca numa derrota")
	# Série de promoção: na divisão I, encher as marcas abre a série; duas vitórias sobem de escalão.
	r.tier = 2
	r.division = 1
	r.marks = r.marks_needed() - 1
	r.streak = 0
	check(r.record(true).event == "series_start" and not r.series.is_empty(), "encher a divisão I abre a série de promoção")
	check(r.record(true).event == "series_win", "a primeira vitória da série")
	var promo = r.record(true)
	check(promo.event == "promoted" and r.title() == "OURO IV" and r.protect == Ranked.PROTECT_GAMES, "duas vitórias na série sobem a Ouro IV, com jogos protegidos")
	# Proteção: logo a seguir a subir, perder sem marcas não desce de escalão.
	r.shields = 0
	check(r.record(false).event == "protected" and r.tier == 3, "os jogos a seguir à subida estão protegidos")
	# Série perdida: duas derrotas acabam com ela e deixam as marcas quase cheias.
	r.tier = 4
	r.division = 1
	r.series = {"wins": 0, "losses": 0}
	r.shields = 0
	r.protect = 0
	check(r.record(false).event == "series_loss" and not r.series.is_empty(), "uma derrota na série ainda não a perde")
	check(r.record(false).event == "series_lost" and r.series.is_empty() and r.marks == r.marks_needed() - 1, "duas derrotas perdem a série")
	# De Mestre para cima, pontos de vitória.
	r.tier = Ranked.MASTER - 1
	r.division = 1
	r.series = {"wins": 1, "losses": 0}
	check(r.record(true).event == "promoted" and r.title() == "MESTRE · 0 PV", "do Diamante I a série sobe a Mestre")
	r.protect = 0
	check(r.record(true).event == "points" and r.points == Ranked.POINTS_WIN, "em Mestre uma vitória dá pontos")
	r.points = 140
	check(r.record(true).event == "promoted" and r.tier == Ranked.MASTER + 1, "os pontos sobem a Grão-Mestre")
	r.tier = Ranked.MASTER
	r.points = 0
	r.protect = 0
	check(r.record(false).event == "demoted" and r.title() == "DIAMANTE I", "Mestre sem pontos que perde volta a Diamante I")
	# A dificuldade sobe sempre com a posição.
	var last := -1.0
	var rising := true
	var fire_falls := true
	var last_fire := 99.0
	for s in range(0, 35):
		var d: float = clampf(s / Ranked.TOP_STEP, 0.0, 1.0)
		var p: Dictionary = Ranked.ai_profile_for(d)
		if d < last:
			rising = false
		if float(p.fire_gap) > last_fire + 0.0001:
			fire_falls = false
		last = d
		last_fire = float(p.fire_gap)
	check(rising and fire_falls, "quanto mais alto o escalão, mais depressa o bot dispara")
	var top: Dictionary = Ranked.ai_profile_for(1.0)
	check(float(top.fire_gap) == 0.0 and bool(top.dodge) and float(top.ultimate_gap) < 9.0, "no Soberano o bot é mais duro do que o nível DIFÍCIL")
	# O rival nunca é o teu robô; do Diamante para cima vem das versões difíceis.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	r.tier = 6
	var hard_only := true
	for i in 40:
		var rival: int = r.rival(12, rng)
		if rival < 12 or rival == 12:
			hard_only = false
	check(hard_only, "do Diamante para cima o rival é uma versão difícil (e nunca o teu robô)")
	# Gravação assinada.
	r.tier = 5
	r.division = 2
	r.marks = 3
	r.points = 0
	r.wins = 12
	r.save_progress()
	var again = Ranked.new()
	again.path = r.path
	again.load_progress()
	check(again.title() == "ESMERALDA II" and again.marks == 3 and again.wins == 12, "o progresso grava e volta (%s)" % again.title())
	var cfg := ConfigFile.new()
	cfg.load(r.path)
	cfg.set_value("ranked", "tier", 10)
	cfg.save(r.path)
	var forged = Ranked.new()
	forged.path = r.path
	forged.load_progress()
	check(forged.tier == 0, "um ficheiro adulterado é ignorado")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(r.path))
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
