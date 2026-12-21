extends RefCounted
## A rede de segurança do mapa 3D: antes de o abrir fica um sinal no disco, que só se apaga quando
## o mapa já se desenhou (ou quando o jogo vai para segundo plano: um telemóvel preso não chega
## lá). Se o sinal ainda lá estiver ao abrir o mapa, da outra vez o telemóvel prendeu, e abre-se
## o mapa 2D. Só nos telemóveis; os testes ligam-na com a meta "voltara_guard".
const PATH := "user://voltara_3d.aberto"

static func active() -> bool:
	return OS.has_feature("mobile") or Engine.has_meta("voltara_guard")

static func tripped() -> bool:
	return active() and FileAccess.file_exists(PATH)

static func arm() -> void:
	if not active():
		return
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file != null:
		file.store_string("1")
		file.close()

static func clear() -> void:
	if active() and FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
