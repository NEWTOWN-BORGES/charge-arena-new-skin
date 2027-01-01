extends Node
## O ecrã do Galaxy A15 anda a 90 Hz, e 60 imagens por segundo num ecrã de 90 duram ora uma volta, ora duas: tremem mesmo quando
## não falta nenhuma. Pede-se então ao Android que ponha o ecrã a 60 enquanto o jogo lá está. O Godot não tem como, por isso
## fala-se com a superfície onde ele desenha (Surface.setFrameRate, Android 11). Se o pedido não pega, fica tudo como estava.
const WANTED := 60.0
static var answer := ""             # por onde o pedido seguiu, para o contador de FPS dizer
static var over := false            # o ecrã dizia 60 e saíram mais: afinal é preciso o travão

static func screen_hz() -> float:
	return DisplayServer.screen_get_refresh_rate()

static func at_sixty() -> bool:
	var hz := screen_hz()
	return hz > 57.0 and hz < 63.0

## O travão das imagens por segundo: com o ecrã a 60 é ele que marca o passo (os dois juntos desencontram-se de vez em quando).
static func limit(wanted: int) -> int:
	return 0 if wanted == 60 and at_sixty() and not over else wanted

## Volta a pedir (ao abrir, e sempre que se volta ao jogo: a superfície é outra).
static func ask(rate: float = WANTED) -> void:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return
	var activity = Engine.get_singleton("AndroidRuntime").getActivity()
	if activity == null or not activity.has_java_method("getWindow"):
		return
	var window = activity.getWindow()
	if window == null or not window.has_java_method("getDecorView"):
		return
	var glass = _surface(window.getDecorView(), 0)
	if glass == null:
		answer = "sem superfície"
		return
	var holder = glass.getHolder()
	if holder != null and holder.has_java_method("getSurface"):
		var surface = holder.getSurface()
		if surface != null and surface.has_java_method("setFrameRate"):
			if surface.has_java_method("isValid") and not surface.isValid():
				return
			surface.setFrameRate(rate, 0)
			answer = "superfície"
			return
	if glass.has_java_method("setRequestedFrameRate"):      # Android 15
		glass.setRequestedFrameRate(rate)
		answer = "vista"

## A vista onde o Godot desenha, à procura dela na árvore do Android.
static func _surface(view, depth: int):
	if view == null or depth > 8:
		return null
	if view.has_java_method("getHolder"):
		return view
	if view.has_java_method("getChildCount") and view.has_java_method("getChildAt"):
		for k in int(view.getChildCount()):
			var found = _surface(view.getChildAt(k), depth + 1)
			if found != null:
				return found
	return null

## Nas cenas sem o menu principal, repetir o pedido quando o Android recria a superfície.
var requested := WANTED

func _ready() -> void:
	ask(requested)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_inside_tree():
		get_tree().create_timer(0.6).timeout.connect(_ready_surface)

func _ready_surface() -> void:
	if is_inside_tree():
		ask(requested)
