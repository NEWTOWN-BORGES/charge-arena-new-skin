extends RefCounted
## O que sai da arma de cada robô. Só dispara rajadas quem traz uma arma que dispara; quem traz uma lâmina corta o ar, e é o corte
## que voa, em C; os outros atiram o que têm no braço. O desenho de cada forma está em shaders/laser.gdshader (a ordem é a mesma),
## o golpe em robot_motion.gd (cut) e o que se vê ao atirar em arena_view.gd (shot_feedback).
const Skins = preload("res://scripts/progression/skins.gd")

enum {BURST, CUT, DRILL, NEEDLE, HOOK, ARROW, LEAF, SCYTHE, SPEAR, NIGHT, KATANA}
const NAMES := ["rajada", "corte", "broca", "seringa", "arpéu", "virote", "folha", "corte de foice", "corte de lança", "corte do eclipse", "corte de catana"]
# BROTO, BIGORNA, ECLIPSE, FAÍSCA, BATIDA, GANCHO, HÉLIO; o ECLIPSE RUBRO e o POENTE trazem outra lâmina. Os corrompidos atiram o
# mesmo que o robô de onde vêm.
const OF := {3: LEAF, 4: DRILL, 5: NIGHT, 7: KATANA, 8: NEEDLE, 9: HOOK, 10: CUT, 16: SCYTHE, 21: SPEAR}
# De cada forma: [tamanho (o raio do C, ou a escala da coisa), comprimento da carta (de um C; ou da coisa, sem escala), do rasto].
const SIZE := {CUT: [0.62, 1.55, 0.0], DRILL: [2.05, 0.64, 1.30], NEEDLE: [1.80, 0.72, 1.90], HOOK: [1.70, 0.68, 1.90], ARROW: [1.70, 0.82, 1.90],
	LEAF: [2.00, 0.68, 1.60], SCYTHE: [0.72, 1.75, 0.0], SPEAR: [0.62, 1.65, 0.0], NIGHT: [0.66, 1.60, 0.0], KATANA: [0.56, 1.45, 0.0]}
# E de cada tipo de disparo (as abilidades mudam-no): quanto maior ou mais pequena vai.
const KIND := [1.0, 1.32, 0.68, 0.74, 1.12, 0.66, 1.0, 0.50]
# Um corte em C sai grande e grosso e vai apertando: quantas vezes o tamanho acima ao sair, ao fim, e a que distância (m) chega ao fim.
const FIRST := 1.55
const LAST := 0.58
const REACHED := 12.0
# Até onde chega a lâmina de quem corta, a contar do meio do corpo.
const REACH := {CUT: 1.42, SCYTHE: 1.75, SPEAR: 1.50, NIGHT: 1.48, KATANA: 1.50}

static func of(skin: int) -> int:
	return OF.get(skin, OF.get(Skins.base_of(skin), BURST))

static func blade(form: int) -> bool:
	return form == CUT or form >= SCYTHE

# O que voa de cada golpe: a katana (FAÍSCA) solta a flecha de raio no meio; os cortes abrem-se aos lados, em leque.
static func flies(form: int) -> int:
	return ARROW if form == KATANA else form
