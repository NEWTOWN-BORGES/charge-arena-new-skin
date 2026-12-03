extends SceneTree

const SiegePick = preload("res://scripts/castle_siege/siege_pick.gd")
const SiegeControls = preload("res://scripts/castle_siege/siege_controls.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok:
		failures += 1

func run() -> void:
	var pick = SiegePick.new()
	root.add_child(pick)
	check(pick.MAPS.size() == 7, "sete mapas no ecrã de seleção")
	for k in pick.MAPS.size():
		var card := pick._map_card(k)
		var entry: Array = pick.MAPS[k]
		var title_size: int = pick._map_text_size(pick._title, String(entry[1]), 15, card.size.x - 6.0)
		check(card.end.x <= pick.SHEET.x and pick._title.get_string_size(String(entry[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x <= card.size.x - 6.0, "nome %s cabe no cartão" % entry[1])
		for subtitle in entry.slice(2):
			var size: int = pick._map_text_size(pick._font, String(subtitle), 11, card.size.x - 6.0)
			check(pick._font.get_string_size(String(subtitle), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= card.size.x - 6.0, "descrição %s cabe no cartão" % subtitle)
	pick._hits = [{"rect": pick._map_card(6), "id": "map", "arg": "nexus"}]
	pick._o = Vector2.ZERO
	pick._k = 1.0
	pick.tap(pick._map_card(6).get_center())
	check(pick.map_id == "nexus" and SiegeControls.load_options().get("map") == "nexus", "toque seleciona e guarda o Complexo NEXUS")
	check(CastleSiege.MAPS.has(pick.map_id), "o Castle Siege reconhece a seleção")
	pick.queue_free()
	await process_frame
	var again = SiegePick.new()
	root.add_child(again)
	check(again.map_id == "nexus", "a seleção persiste ao reabrir")
	again.queue_free()
	await process_frame
	print("FAILURES: %d" % failures)
	quit(1 if failures else 0)
