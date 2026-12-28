extends Control
## O véu que cobre o ecrã enquanto uma coisa grande abre (o mapa de Voltara): a mesma arte da entrada do jogo, com a barra a
## andar. Quem o usa diz o que se está a fazer (words) e quanto já está (part).
const LoadingArt = preload("res://scripts/ui/loading_art.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")

var words := ""
var part := 0.0
var art := LoadingArt.new()
var picture: Texture2D
var shown := 0.0                                  # o que a barra mostra: anda atrás de `part`
var clock := 0.0

func _init(what: String = "") -> void:
	name = "LoadingVeil"
	words = what
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var path: String = LoadingArt.PICTURES[0]
	if ResourceLoader.exists(path):
		picture = load(path)

func _process(dt: float) -> void:
	# (Um fotograma preso a carregar não faz saltar as fichas.)
	clock += minf(dt, 0.05)
	shown = move_toward(shown, part, dt * 2.5)
	queue_redraw()

func _draw() -> void:
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), UiKit.NIGHT)
	if picture != null:
		UiKit.cover(self, picture, Rect2(Vector2.ZERO, s), LoadingArt.focus(picture, s), Color.WHITE, 1.0 + 0.012 * minf(clock, 8.0))
	var k := clampf(minf(s.x / 720.0, s.y / 1100.0), 0.6, 1.6)
	var safe := UiKit.safe_margins(s)
	var wide := minf(s.x - 48.0 * k, 660.0 * k)
	var foot := Rect2(s.x * 0.5 - wide * 0.5, s.y - safe.w - 34.0 * k - 64.0 * k, wide, 64.0 * k)
	var card := Rect2(foot.position.x, foot.position.y - 24.0 * k - 96.0 * k, wide, 96.0 * k)
	LoadingArt.shade(self, s, card.position.y)
	art.card(self, card, k, clock, 1.0)
	LoadingArt.bar(self, foot, k, tr(words), shown, 1.0)
