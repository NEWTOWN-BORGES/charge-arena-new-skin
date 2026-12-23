extends CanvasLayer
## O ecrã VS antes de uma partida: o cartão de versus_card.gd com a arena, os dois robôs, o modo e uma dica. Mostra-se logo ao
## tocar; a partida monta-se por baixo dele (main.gd: with_intro) e depois o cartão abre-se ao meio, com ela já por trás.

const VersusCard = preload("res://scripts/ui/versus_card.gd")

const HOLD := 1.5                   # quanto tempo se vê antes de a partida se montar por baixo
const TIPS := [
	"Parte a muralha do adversário, lá em cima, e mete a bola na baliza dele. Defende a tua muralha, cá em baixo. Ganha quem marcar 2 golos.",
	"Toca e arrasta no campo: o teu robô vira-se e aponta para onde tocas. As setas saltam de alvo em alvo.",
	"Cada tijolo que partes fica guardado. No lobby, em PODERES, trocas os tijolos por habilidades novas: são elas que fazem a diferença contra os chefes.",
]

var info: Dictionary = {}          # you, rival, world, night, title, line, tip; e rival_name para quem não é do elenco
var progress := 0.0
var panel: Control                 # segura os toques enquanto o cartão está no ecrã
var card: Control
var _hud
var _clock := 0.0
var _closing := false

func setup(p_info: Dictionary, hud) -> void:
	info = p_info
	_hud = hud

func _ready() -> void:
	layer = 25
	name = "EcraVS"
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	var tip: String = String(info.get("tip", ""))
	card = card_for(info.merged({"tip": tr(tip) if tip != "" else tr(TIPS[randi() % TIPS.size()])}, true), _hud)
	card.progress = 0.0
	card.opened.connect(queue_free)
	panel.add_child(card)

## O cartão já vestido: a imagem da arena, o retrato de quem não tem pose de combate, o som e as margens do telemóvel. É o mesmo
## antes de uma partida e na sala de um duelo por Wi-Fi (duel_room.gd).
static func card_for(what: Dictionary, hud) -> Control:
	var data := {"you": what.get("you", 0), "rival": what.get("rival", 0), "title": what.get("title", ""), "place": what.get("line", ""), "tip": what.get("tip", "")}
	if what.has("rival_name"):
		data["rival_name"] = what.rival_name
	var made := VersusCard.new()
	if hud != null:
		var scene: String = hud.arena_scene(String(what.get("world", "")), bool(what.get("night", false)))
		if ResourceLoader.exists(scene):
			data["picture"] = load(scene)
		data["art"] = func(skin: int) -> Texture2D:
			var art: Texture2D = hud.robot_art.get(skin)
			return art if art != null else hud.robot_portrait(skin, false)
		made.safe_top = hud.safe_top
		made.safe_bottom = hud.safe_bottom
		made.volume_db = hud.story_voice_db
		made.haptics = hud.story_haptics
	made.setup(data)
	return made

## Acaba: o cartão abre-se ao meio e sai.
func close() -> void:
	if not _closing:
		_closing = true
		progress = 1.0
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.open_doors()

func closing() -> bool:
	return _closing

func _process(dt: float) -> void:
	_clock += dt
	if not _closing:
		progress = maxf(progress, minf(_clock / HOLD, 0.96))
		card.progress = progress
