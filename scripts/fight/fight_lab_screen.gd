extends "res://scripts/fight/fight_screen.gd"
## Os ecrãs da sala de treino: quantos golpes tem o combo, quanto doeu ao todo e o melhor até agora.

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), Color("081a26"))
	for k in 17:                                          # o quadriculado de um aparelho de medir
		draw_line(Vector2(w * k / 16.0, 0), Vector2(w * k / 16.0, h), Color(0.35, 0.85, 1.0, 0.08), 1.0)
	for k in 7:
		draw_line(Vector2(0, h * k / 6.0), Vector2(w, h * k / 6.0), Color(0.35, 0.85, 1.0, 0.08), 1.0)
	if word != "":
		draw_rect(Rect2(0, h * 0.18, w, h * 0.64), Color(tone, 0.16))
		_text(word, size * 0.5, h * 0.46, tone, w * 0.92)
		return
	if game == null or game.sides.is_empty():
		_text(tr("SALA DE TREINO"), size * 0.5, h * 0.40, Color("9fe8ff"), w * 0.90)
		return
	var log: Dictionary = game.tally
	var share: float = log.dano / log.melhor if log.melhor > 0.0 else 0.0
	for k in 3:
		var mid := w * (0.16 + 0.34 * k)
		_text(str([int(log.golpes), roundi(log.dano), roundi(log.melhor)][k]), Vector2(mid, h * 0.40), h * 0.44, [Color("ffcf48"), Color.WHITE, Color("7df0c8")][k], w * 0.30)
		_text([tr("GOLPES"), tr("DANO"), tr("MELHOR")][k], Vector2(mid, h * 0.72), h * 0.13, Color("9fc4d4"), w * 0.30)
	# A barra de baixo: quanto falta para bater o melhor.
	draw_rect(Rect2(w * 0.04, h * 0.87, w * 0.92, h * 0.045), Color(0.35, 0.85, 1.0, 0.16))
	draw_rect(Rect2(w * 0.04, h * 0.87, w * 0.92 * clampf(share, 0.0, 1.0), h * 0.045), Color("7df0c8") if share >= 1.0 else Color("ffcf48"))
