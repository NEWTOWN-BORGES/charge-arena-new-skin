extends RefCounted
## O jeito de cada robô e os gestos: o que o animador (robot_motion.gd) põe por cima do andar e do estar parado.
##
## CLIPS: {nome: {"len": segundos, "tracks": {campo da pose: [[t, valor], ...]}}}. Só mexe nos campos que lá estão; o resto do
## corpo continua como estava. Mais: "hand" (precisa da mão direita livre: a arma recolhe-se), "loop" (pode repetir-se),
## "snap" (aos esticões, de robô), "moving" (pode-se fazer a andar).

const V0 := Vector3.ZERO

const CLIPS := {
	# ---- manias, quando ninguém lhes liga ----
	"olhar": {"len": 3.6, "tracks": {
		"head": [[0.0, V0], [0.5, Vector3(0.02, 0.85, 0)], [1.5, Vector3(0.05, 0.85, 0.04)], [2.0, Vector3(0.0, -0.80, 0)], [3.0, Vector3(0.08, -0.85, -0.04)], [3.6, V0]],
		"chest": [[0.0, V0], [0.6, Vector3(0, 0.30, 0)], [1.5, Vector3(0, 0.30, 0)], [2.1, Vector3(0, -0.28, 0)], [3.0, Vector3(0, -0.28, 0)], [3.6, V0]]}},
	"alongar": {"len": 3.4, "hand": true, "tracks": {
		"arm_l": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.9, Vector3(2.95, 0.0, 0.32)], [2.3, Vector3(3.10, 0.0, 0.22)], [3.4, Vector3(0.1, 0.2, 0.1)]],
		"arm_r": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.9, Vector3(2.95, 0.0, 0.32)], [2.3, Vector3(3.10, 0.0, 0.22)], [3.4, Vector3(0.1, 0.2, 0.1)]],
		"bend_l": [[0.0, 0.3], [0.9, 0.55], [2.3, 0.12], [3.4, 0.3]], "bend_r": [[0.0, 0.3], [0.9, 0.55], [2.3, 0.12], [3.4, 0.3]],
		"chest": [[0.0, V0], [1.0, Vector3(0.16, 0, 0.05)], [1.7, Vector3(0.20, 0, 0.14)], [2.4, Vector3(0.20, 0, -0.12)], [3.4, V0]],
		"head": [[0.0, V0], [1.0, Vector3(0.42, 0, 0)], [2.4, Vector3(0.45, 0, 0)], [3.4, V0]]}},
	"cocar": {"len": 3.0, "hand": true, "tracks": {
		"arm_r": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.6, Vector3(2.10, 0.35, 0.40)], [2.4, Vector3(2.10, 0.35, 0.40)], [3.0, Vector3(0.1, 0.2, 0.1)]],
		"bend_r": [[0.0, 0.3], [0.6, 2.15], [0.85, 2.00], [1.05, 2.22], [1.25, 2.00], [1.45, 2.22], [1.65, 2.00], [1.85, 2.22], [2.4, 2.10], [3.0, 0.3]],
		"head": [[0.0, V0], [0.7, Vector3(-0.10, -0.12, 0.26)], [2.3, Vector3(0.06, 0.20, 0.22)], [3.0, V0]]}},
	"ajeitar": {"len": 2.6, "hand": true, "tracks": {
		"arm_r": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.6, Vector3(1.42, 0.62, 0.16)], [1.9, Vector3(1.46, 0.62, 0.14)], [2.6, Vector3(0.1, 0.2, 0.1)]],
		"bend_r": [[0.0, 0.3], [0.6, 2.18], [1.0, 2.05], [1.3, 2.20], [1.9, 2.18], [2.6, 0.3]],
		"head": [[0.0, V0], [0.6, Vector3(-0.18, 0.05, 0)], [1.0, Vector3(-0.05, 0.05, 0)], [1.3, Vector3(-0.14, 0.05, 0)], [1.9, Vector3(0.06, 0, 0)], [2.6, V0]]}},
	"sacudir": {"len": 2.6, "hand": true, "tracks": {
		"arm_r": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.5, Vector3(1.20, 0.95, -0.22)], [2.0, Vector3(1.20, 0.95, -0.22)], [2.6, Vector3(0.1, 0.2, 0.1)]],
		"bend_r": [[0.0, 0.3], [0.5, 1.95], [0.7, 1.65], [0.9, 1.98], [1.1, 1.65], [1.3, 1.98], [1.5, 1.65], [2.0, 1.90], [2.6, 0.3]],
		"head": [[0.0, V0], [0.5, Vector3(-0.28, 0.55, 0.10)], [1.9, Vector3(-0.28, 0.55, 0.10)], [2.6, V0]]}},
	"arma": {"len": 3.2, "tracks": {
		"arm_r": [[0.0, Vector3(0.1, 0.16, 0.14)], [0.6, Vector3(0.72, 0.62, 0.10)], [1.4, Vector3(0.80, 0.30, 0.26)], [2.4, Vector3(0.74, 0.66, 0.08)], [3.2, Vector3(0.1, 0.16, 0.14)]],
		"bend_r": [[0.0, 1.3], [0.6, 1.62], [2.4, 1.66], [3.2, 1.3]],
		"head": [[0.0, V0], [0.6, Vector3(-0.36, -0.42, 0.05)], [1.4, Vector3(-0.30, -0.55, 0.14)], [2.4, Vector3(-0.38, -0.36, 0)], [3.2, V0]]}},
	"pe": {"len": 3.0, "hand": true, "tracks": {
		"arm_l": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.5, Vector3(-0.32, 0.95, 0.62)], [2.5, Vector3(-0.32, 0.95, 0.62)], [3.0, Vector3(0.1, 0.2, 0.1)]],
		"arm_r": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.5, Vector3(-0.32, 0.95, 0.62)], [2.5, Vector3(-0.32, 0.95, 0.62)], [3.0, Vector3(0.1, 0.2, 0.1)]],
		"bend_l": [[0.0, 0.3], [0.5, 1.55], [2.5, 1.55], [3.0, 0.3]], "bend_r": [[0.0, 0.3], [0.5, 1.55], [2.5, 1.55], [3.0, 0.3]],
		"sole_r": [[0.0, Vector3(0, 0.24, 0)], [0.7, Vector3(0.30, 0.30, 0)], [0.85, Vector3(0, 0.30, 0)], [1.05, Vector3(0.30, 0.30, 0)], [1.2, Vector3(0, 0.30, 0)], [1.4, Vector3(0.30, 0.30, 0)], [1.55, Vector3(0, 0.30, 0)], [1.75, Vector3(0.30, 0.30, 0)], [1.9, Vector3(0, 0.30, 0)], [3.0, Vector3(0, 0.24, 0)]],
		"head": [[0.0, V0], [0.6, Vector3(-0.05, -0.30, 0.10)], [1.6, Vector3(0.02, 0.35, -0.06)], [2.6, Vector3(-0.12, 0, 0)], [3.0, V0]]}},
	"continencia": {"len": 2.4, "hand": true, "tracks": {
		"arm_r": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.35, Vector3(1.10, 0.75, 0.92)], [1.8, Vector3(1.10, 0.75, 0.92)], [2.4, Vector3(0.05, 0.1, 0.05)]],
		"bend_r": [[0.0, 0.3], [0.35, 2.12], [1.8, 2.12], [2.4, 0.2]],
		"arm_l": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.35, Vector3(0.0, 0.0, 0.03)], [1.8, Vector3(0.0, 0.0, 0.03)], [2.4, Vector3(0.1, 0.2, 0.1)]],
		"chest": [[0.0, V0], [0.35, Vector3(0.09, 0, 0)], [1.8, Vector3(0.09, 0, 0)], [2.4, V0]], "head": [[0.0, V0], [0.35, Vector3(0.05, 0, 0)], [1.8, Vector3(0.05, 0, 0)], [2.4, V0]]}},
	"pescoco": {"len": 2.6, "tracks": {
		"head": [[0.0, V0], [0.5, Vector3(0, 0.10, 0.52)], [0.8, Vector3(0, 0.12, 0.60)], [1.4, Vector3(0, -0.10, -0.52)], [1.7, Vector3(0, -0.12, -0.60)], [2.2, Vector3(-0.22, 0, 0)], [2.6, V0]],
		"chest": [[0.0, V0], [0.6, Vector3(0.03, 0, -0.06)], [1.5, Vector3(0.03, 0, 0.06)], [2.6, V0]]}},
	"flutuar": {"len": 4.2, "tracks": {
		"at": [[0.0, Vector3(0, -0.02, 0)], [1.1, Vector3(0, 0.24, 0)], [2.0, Vector3(0.03, 0.20, 0)], [3.0, Vector3(-0.03, 0.25, 0)], [4.2, Vector3(0, -0.02, 0)]],
		"foot_l": [[0.0, Vector3(-0.03, 0, -0.06)], [1.1, Vector3(-0.05, 0.26, 0.02)], [3.0, Vector3(-0.05, 0.27, 0.10)], [4.1, Vector3(-0.03, 0, -0.06)]],
		"foot_r": [[0.0, Vector3(0.03, 0, 0.05)], [1.1, Vector3(0.05, 0.30, 0.10)], [3.0, Vector3(0.05, 0.31, 0.02)], [4.1, Vector3(0.03, 0, 0.05)]],
		"sole_l": [[0.0, V0], [1.0, Vector3(-0.62, 0.1, 0)], [3.2, Vector3(-0.62, 0.1, 0)], [4.1, V0]], "sole_r": [[0.0, V0], [1.0, Vector3(-0.55, 0.1, 0)], [3.2, Vector3(-0.55, 0.1, 0)], [4.1, V0]],
		"arm_l": [[0.0, Vector3(0.1, 0.2, 0.1)], [1.2, Vector3(0.35, 0, 0.75)], [3.0, Vector3(0.20, 0, 0.85)], [4.2, Vector3(0.1, 0.2, 0.1)]],
		"chest": [[0.0, V0], [1.4, Vector3(0.08, 0.10, 0.05)], [2.8, Vector3(0.05, -0.10, -0.05)], [4.2, V0]]}},
	"ginga": {"len": 3.2, "tracks": {
		"at": [[0.0, Vector3(0, -0.02, 0)], [0.6, Vector3(0.09, -0.05, 0)], [1.4, Vector3(-0.09, -0.05, 0)], [2.2, Vector3(0.09, -0.05, 0)], [3.2, Vector3(0, -0.02, 0)]],
		"hips": [[0.0, V0], [0.6, Vector3(0, 0.1, 0.13)], [1.4, Vector3(0, -0.1, -0.13)], [2.2, Vector3(0, 0.1, 0.13)], [3.2, V0]],
		"chest": [[0.0, V0], [0.6, Vector3(0.02, 0.05, -0.12)], [1.4, Vector3(0.02, -0.05, 0.12)], [2.2, Vector3(0.02, 0.05, -0.12)], [3.2, V0]],
		"arm_l": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.7, Vector3(-0.30, 0.95, 0.60)], [2.6, Vector3(-0.30, 0.95, 0.60)], [3.2, Vector3(0.1, 0.2, 0.1)]], "bend_l": [[0.0, 0.3], [0.7, 1.5], [2.6, 1.5], [3.2, 0.3]]}},
	"meditar": {"len": 4.0, "hand": true, "tracks": {
		"arm_l": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.8, Vector3(0.72, 0.98, 0.16)], [3.2, Vector3(0.74, 0.98, 0.16)], [4.0, Vector3(0.1, 0.2, 0.1)]],
		"arm_r": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.8, Vector3(0.72, 0.98, 0.16)], [3.2, Vector3(0.74, 0.98, 0.16)], [4.0, Vector3(0.1, 0.2, 0.1)]],
		"bend_l": [[0.0, 0.3], [0.8, 1.72], [3.2, 1.76], [4.0, 0.3]], "bend_r": [[0.0, 0.3], [0.8, 1.72], [3.2, 1.76], [4.0, 0.3]],
		"head": [[0.0, V0], [0.9, Vector3(-0.36, 0, 0)], [3.1, Vector3(-0.36, 0, 0)], [3.4, Vector3(0.10, 0, 0)], [4.0, V0]]}},
	"heroi": {"len": 4.0, "hand": true, "tracks": {
		"arm_l": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.6, Vector3(-0.30, 0.98, 0.70)], [3.4, Vector3(-0.30, 0.98, 0.70)], [4.0, Vector3(0.1, 0.2, 0.1)]],
		"arm_r": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.6, Vector3(-0.30, 0.98, 0.70)], [3.4, Vector3(-0.30, 0.98, 0.70)], [4.0, Vector3(0.1, 0.2, 0.1)]],
		"bend_l": [[0.0, 0.3], [0.6, 1.62], [3.4, 1.62], [4.0, 0.3]], "bend_r": [[0.0, 0.3], [0.6, 1.62], [3.4, 1.62], [4.0, 0.3]],
		"chest": [[0.0, V0], [0.7, Vector3(0.13, 0.12, 0)], [3.3, Vector3(0.15, 0.12, 0)], [4.0, V0]], "head": [[0.0, V0], [0.8, Vector3(0.16, 0.40, 0)], [3.2, Vector3(0.18, 0.40, 0)], [4.0, V0]]}},
	"punho": {"len": 3.4, "hand": true, "tracks": {
		"arm_r": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.9, Vector3(0.86, 0.30, 0.18)], [2.7, Vector3(0.95, 0.30, 0.18)], [3.4, Vector3(0.1, 0.2, 0.1)]],
		"bend_r": [[0.0, 0.3], [0.9, 1.92], [1.3, 1.98], [1.6, 2.08], [2.7, 2.05], [3.4, 0.3]],
		"head": [[0.0, V0], [0.9, Vector3(-0.22, -0.32, 0)], [2.0, Vector3(-0.20, -0.32, 0)], [2.4, Vector3(0.05, 0, 0)], [3.4, V0]], "chest": [[0.0, V0], [1.0, Vector3(-0.05, -0.08, 0)], [2.6, Vector3(0.05, 0, 0)], [3.4, V0]]}},
	"rugir": {"len": 3.0, "tracks": {
		"arm_l": [[0.0, Vector3(0.1, 0.2, 0.2)], [0.6, Vector3(0.55, 0.4, 0.55)], [1.1, Vector3(-0.35, 0, 1.05)], [2.2, Vector3(-0.30, 0, 1.00)], [3.0, Vector3(0.1, 0.2, 0.2)]],
		"arm_r": [[0.0, Vector3(0.1, 0.2, 0.2)], [0.6, Vector3(0.55, 0.4, 0.55)], [1.1, Vector3(-0.35, 0, 1.05)], [2.2, Vector3(-0.30, 0, 1.00)], [3.0, Vector3(0.1, 0.2, 0.2)]],
		"bend_l": [[0.0, 0.3], [0.6, 1.7], [1.1, 0.95], [2.2, 1.0], [3.0, 0.3]], "bend_r": [[0.0, 0.3], [0.6, 1.7], [1.1, 0.95], [2.2, 1.0], [3.0, 0.3]],
		"chest": [[0.0, V0], [0.6, Vector3(-0.28, 0, 0)], [1.1, Vector3(0.20, 0, 0)], [1.3, Vector3(0.18, 0.04, 0)], [1.5, Vector3(0.20, -0.04, 0)], [1.7, Vector3(0.18, 0.04, 0)], [2.2, Vector3(0.18, 0, 0)], [3.0, V0]],
		"head": [[0.0, V0], [0.6, Vector3(-0.30, 0, 0)], [1.1, Vector3(0.42, 0, 0)], [2.2, Vector3(0.38, 0, 0)], [3.0, V0]], "at": [[0.0, Vector3(0, -0.02, 0)], [0.6, Vector3(0, -0.12, 0)], [1.1, Vector3(0, -0.05, 0)], [3.0, Vector3(0, -0.02, 0)]]}},
	"tique": {"len": 2.6, "snap": true, "tracks": {
		"head": [[0.0, V0], [0.10, Vector3(0.05, 0.45, 0.40)], [0.22, Vector3(-0.1, -0.30, -0.45)], [0.34, Vector3(0.1, 0.20, 0.55)], [1.3, Vector3(0.0, 0.25, 0.50)], [1.42, Vector3(-0.2, -0.35, -0.2)], [1.55, Vector3(-0.05, 0, 0.1)], [2.6, V0]],
		"chest": [[0.0, V0], [0.12, Vector3(-0.05, 0.12, 0.08)], [0.30, Vector3(0.02, -0.10, -0.06)], [1.4, Vector3(-0.10, 0.06, 0.05)], [2.6, V0]],
		"arm_l": [[0.0, Vector3(0.1, 0.2, 0.15)], [0.2, Vector3(0.5, 0.2, 0.35)], [0.4, Vector3(0.1, 0.2, 0.2)], [1.45, Vector3(-0.3, 0.2, 0.4)], [2.6, Vector3(0.1, 0.2, 0.15)]]}},
	# ---- gestos que o jogador escolhe ----
	"acenar": {"len": 2.6, "hand": true, "moving": true, "tracks": {
		"arm_r": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.4, Vector3(2.45, 0.10, 0.62)], [2.1, Vector3(2.45, 0.10, 0.62)], [2.6, Vector3(0.1, 0.2, 0.1)]],
		"bend_r": [[0.0, 0.3], [0.4, 0.45], [0.62, 1.05], [0.84, 0.40], [1.06, 1.05], [1.28, 0.40], [1.50, 1.05], [1.72, 0.40], [2.1, 0.7], [2.6, 0.3]],
		"head": [[0.0, V0], [0.4, Vector3(0.08, -0.05, 0.12)], [2.1, Vector3(0.08, 0.05, 0.12)], [2.6, V0]], "chest": [[0.0, V0], [0.5, Vector3(0.02, 0, 0.08)], [2.1, Vector3(0.02, 0, 0.08)], [2.6, V0]]}},
	"festejar": {"len": 2.8, "hand": true, "tracks": {
		"at": [[0.0, Vector3(0, -0.02, 0)], [0.25, Vector3(0, -0.22, 0)], [0.55, Vector3(0, 0.34, 0)], [0.85, Vector3(0, -0.16, 0)], [1.10, Vector3(0, -0.22, 0)], [1.40, Vector3(0, 0.40, 0)], [1.70, Vector3(0, -0.18, 0)], [2.1, Vector3(0, -0.04, 0)], [2.8, Vector3(0, -0.02, 0)]],
		"foot_l": [[0.0, Vector3(-0.03, 0, -0.06)], [0.32, Vector3(-0.06, 0, 0)], [0.55, Vector3(-0.08, 0.36, 0.10)], [0.80, Vector3(-0.06, 0, 0)], [1.17, Vector3(-0.06, 0, 0)], [1.40, Vector3(-0.10, 0.44, 0.16)], [1.66, Vector3(-0.06, 0, 0)], [2.8, Vector3(-0.03, 0, -0.06)]],
		"foot_r": [[0.0, Vector3(0.03, 0, 0.05)], [0.32, Vector3(0.06, 0, 0)], [0.55, Vector3(0.08, 0.40, 0.18)], [0.80, Vector3(0.06, 0, 0)], [1.17, Vector3(0.06, 0, 0)], [1.40, Vector3(0.10, 0.42, 0.06)], [1.66, Vector3(0.06, 0, 0)], [2.8, Vector3(0.03, 0, 0.05)]],
		"sole_l": [[0.0, V0], [0.32, V0], [0.5, Vector3(-0.7, 0, 0)], [0.8, V0], [1.17, V0], [1.36, Vector3(-0.8, 0, 0)], [1.66, V0], [2.8, V0]], "sole_r": [[0.0, V0], [0.32, V0], [0.5, Vector3(-0.8, 0, 0)], [0.8, V0], [1.17, V0], [1.36, Vector3(-0.7, 0, 0)], [1.66, V0], [2.8, V0]],
		"arm_l": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.25, Vector3(-0.5, 0, 0.2)], [0.55, Vector3(2.85, 0, 0.30)], [1.10, Vector3(1.7, 0.2, 0.25)], [1.40, Vector3(2.95, 0, 0.26)], [2.1, Vector3(1.6, 0.4, 0.3)], [2.8, Vector3(0.1, 0.2, 0.1)]],
		"arm_r": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.25, Vector3(-0.5, 0, 0.2)], [0.55, Vector3(2.85, 0, 0.30)], [1.10, Vector3(1.7, 0.2, 0.25)], [1.40, Vector3(2.95, 0, 0.26)], [2.1, Vector3(1.6, 0.4, 0.3)], [2.8, Vector3(0.1, 0.2, 0.1)]],
		"bend_l": [[0.0, 0.3], [0.55, 0.25], [1.10, 1.6], [1.40, 0.2], [2.1, 1.8], [2.8, 0.3]], "bend_r": [[0.0, 0.3], [0.55, 0.25], [1.10, 1.6], [1.40, 0.2], [2.1, 1.8], [2.8, 0.3]],
		"head": [[0.0, V0], [0.55, Vector3(0.35, 0, 0)], [1.10, V0], [1.40, Vector3(0.40, 0, 0)], [2.8, V0]]}},
	"provocar": {"len": 3.0, "hand": true, "tracks": {
		"arm_r": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.45, Vector3(1.48, 0.05, 0.10)], [2.4, Vector3(1.42, 0.05, 0.10)], [3.0, Vector3(0.1, 0.2, 0.1)]],
		"bend_r": [[0.0, 0.3], [0.45, 0.10], [0.95, 0.10], [1.20, 0.95], [1.40, 0.25], [1.60, 0.95], [1.80, 0.25], [2.00, 0.95], [2.4, 0.4], [3.0, 0.3]],
		"arm_l": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.5, Vector3(-0.30, 0.95, 0.60)], [2.5, Vector3(-0.30, 0.95, 0.60)], [3.0, Vector3(0.1, 0.2, 0.1)]], "bend_l": [[0.0, 0.3], [0.5, 1.5], [2.5, 1.5], [3.0, 0.3]],
		"hips": [[0.0, V0], [0.6, Vector3(0, 0, 0.12)], [2.4, Vector3(0, 0, 0.12)], [3.0, V0]], "head": [[0.0, V0], [0.5, Vector3(0.10, 0, 0.16)], [2.4, Vector3(0.12, 0, 0.16)], [3.0, V0]]}},
	"danca_robo": {"len": 4.0, "hand": true, "loop": true, "snap": true, "tracks": {
		"arm_l": [[0.0, Vector3(1.55, 0.0, 0.05)], [0.5, Vector3(0.0, 0.0, 1.50)], [1.0, Vector3(0.0, 0.0, 1.50)], [1.5, Vector3(1.55, 0.9, 0.05)], [2.0, Vector3(0.1, 0.2, 0.1)], [2.5, Vector3(0.0, 0.0, 1.50)], [3.0, Vector3(1.55, 0.0, 0.05)], [3.5, Vector3(0.0, 0.9, 1.45)], [4.0, Vector3(1.55, 0.0, 0.05)]],
		"arm_r": [[0.0, Vector3(0.1, 0.2, 0.1)], [0.5, Vector3(0.0, 0.0, 1.50)], [1.0, Vector3(1.55, 0.0, 0.05)], [1.5, Vector3(1.55, 0.9, 0.05)], [2.0, Vector3(1.55, 0.0, 0.05)], [2.5, Vector3(0.0, 0.0, 1.50)], [3.0, Vector3(0.1, 0.2, 0.1)], [3.5, Vector3(0.0, 0.9, 1.45)], [4.0, Vector3(0.1, 0.2, 0.1)]],
		"bend_l": [[0.0, 1.57], [0.5, 1.57], [1.0, 0.0], [1.5, 1.57], [2.0, 0.1], [2.5, 1.57], [3.0, 0.0], [3.5, 1.57], [4.0, 1.57]], "bend_r": [[0.0, 0.1], [0.5, 0.0], [1.0, 1.57], [1.5, 1.57], [2.0, 0.0], [2.5, 1.57], [3.0, 0.1], [3.5, 1.57], [4.0, 0.1]],
		"chest": [[0.0, Vector3(0, 0.35, 0)], [0.5, V0], [1.0, Vector3(0, -0.35, 0)], [1.5, Vector3(-0.35, 0, 0)], [2.0, Vector3(0, -0.4, 0)], [2.5, V0], [3.0, Vector3(0, 0.4, 0)], [3.5, Vector3(-0.2, 0, 0)], [4.0, Vector3(0, 0.35, 0)]],
		"head": [[0.0, Vector3(0, -0.7, 0)], [0.5, V0], [1.0, Vector3(0, 0.7, 0)], [1.5, Vector3(-0.3, 0, 0)], [2.0, Vector3(0, 0.8, 0)], [2.5, Vector3(0, 0, 0.35)], [3.0, Vector3(0, -0.8, 0)], [3.5, Vector3(0, 0, -0.35)], [4.0, Vector3(0, -0.7, 0)]],
		"at": [[0.0, Vector3(0.05, -0.05, 0)], [0.5, Vector3(0, -0.02, 0)], [1.0, Vector3(-0.05, -0.05, 0)], [1.5, Vector3(0, -0.16, 0)], [2.0, Vector3(-0.05, -0.05, 0)], [2.5, Vector3(0, -0.02, 0)], [3.0, Vector3(0.05, -0.05, 0)], [3.5, Vector3(0, -0.12, 0)], [4.0, Vector3(0.05, -0.05, 0)]]}},
	"danca_passo": {"len": 2.4, "hand": true, "loop": true, "tracks": {
		"at": [[0.0, Vector3(-0.12, -0.10, 0)], [0.3, Vector3(0, -0.03, 0)], [0.6, Vector3(0.12, -0.10, 0)], [0.9, Vector3(0, -0.03, 0)], [1.2, Vector3(-0.12, -0.10, 0)], [1.5, Vector3(0, -0.03, 0)], [1.8, Vector3(0.12, -0.10, 0)], [2.1, Vector3(0, -0.03, 0)], [2.4, Vector3(-0.12, -0.10, 0)]],
		"hips": [[0.0, Vector3(0, 0.25, -0.12)], [0.6, Vector3(0, -0.25, 0.12)], [1.2, Vector3(0, 0.25, -0.12)], [1.8, Vector3(0, -0.25, 0.12)], [2.4, Vector3(0, 0.25, -0.12)]],
		"chest": [[0.0, Vector3(-0.08, -0.30, 0.10)], [0.6, Vector3(-0.08, 0.30, -0.10)], [1.2, Vector3(-0.08, -0.30, 0.10)], [1.8, Vector3(-0.08, 0.30, -0.10)], [2.4, Vector3(-0.08, -0.30, 0.10)]],
		"foot_l": [[0.0, Vector3(-0.16, 0, 0)], [0.3, Vector3(-0.10, 0.12, 0)], [0.6, Vector3(0.02, 0.02, 0.06)], [0.9, Vector3(-0.10, 0.10, 0)], [1.2, Vector3(-0.16, 0, 0)], [1.5, Vector3(-0.10, 0.12, 0)], [1.8, Vector3(0.02, 0.02, 0.06)], [2.1, Vector3(-0.10, 0.10, 0)], [2.4, Vector3(-0.16, 0, 0)]],
		"foot_r": [[0.0, Vector3(-0.02, 0.02, 0.06)], [0.3, Vector3(0.10, 0.10, 0)], [0.6, Vector3(0.16, 0, 0)], [0.9, Vector3(0.10, 0.12, 0)], [1.2, Vector3(-0.02, 0.02, 0.06)], [1.5, Vector3(0.10, 0.10, 0)], [1.8, Vector3(0.16, 0, 0)], [2.1, Vector3(0.10, 0.12, 0)], [2.4, Vector3(-0.02, 0.02, 0.06)]],
		"arm_l": [[0.0, Vector3(1.25, 0.5, 0.35)], [0.6, Vector3(-0.35, 0.3, 0.45)], [1.2, Vector3(1.25, 0.5, 0.35)], [1.8, Vector3(-0.35, 0.3, 0.45)], [2.4, Vector3(1.25, 0.5, 0.35)]],
		"arm_r": [[0.0, Vector3(-0.35, 0.3, 0.45)], [0.6, Vector3(1.25, 0.5, 0.35)], [1.2, Vector3(-0.35, 0.3, 0.45)], [1.8, Vector3(1.25, 0.5, 0.35)], [2.4, Vector3(-0.35, 0.3, 0.45)]],
		"bend_l": [[0.0, 1.55], [0.6, 1.25], [1.2, 1.55], [1.8, 1.25], [2.4, 1.55]], "bend_r": [[0.0, 1.25], [0.6, 1.55], [1.2, 1.25], [1.8, 1.55], [2.4, 1.25]],
		"head": [[0.0, Vector3(-0.10, 0.10, -0.14)], [0.3, Vector3(0.10, 0, 0)], [0.6, Vector3(-0.10, -0.10, 0.14)], [0.9, Vector3(0.10, 0, 0)], [1.2, Vector3(-0.10, 0.10, -0.14)], [1.5, Vector3(0.10, 0, 0)], [1.8, Vector3(-0.10, -0.10, 0.14)], [2.1, Vector3(0.10, 0, 0)], [2.4, Vector3(-0.10, 0.10, -0.14)]]}},
	"danca_gira": {"len": 3.2, "hand": true, "loop": true, "tracks": {
		"whirl": [[0.0, 0.0], [0.8, 0.0], [2.0, TAU], [3.2, TAU]],
		"at": [[0.0, Vector3(0, -0.03, 0)], [0.4, Vector3(0, -0.20, 0)], [0.8, Vector3(0, -0.24, 0)], [1.1, Vector3(0, 0.02, 0)], [1.7, Vector3(0, 0.02, 0)], [2.0, Vector3(0, -0.10, 0)], [2.4, Vector3(0, -0.02, 0)], [2.8, Vector3(0, -0.12, 0)], [3.2, Vector3(0, -0.03, 0)]],
		"foot_r": [[0.0, Vector3(0.03, 0, 0.05)], [0.8, Vector3(0.10, 0, 0.05)], [1.1, Vector3(-0.02, 0.34, -0.05)], [1.7, Vector3(-0.02, 0.34, -0.05)], [2.0, Vector3(0.12, 0, 0.02)], [3.2, Vector3(0.03, 0, 0.05)]],
		"sole_r": [[0.0, V0], [0.9, V0], [1.1, Vector3(-0.8, 0, 0)], [1.7, Vector3(-0.8, 0, 0)], [2.0, V0], [3.2, V0]],
		"arm_l": [[0.0, Vector3(0.4, 0.4, 0.3)], [0.8, Vector3(0.6, 0.9, 0.9)], [1.1, Vector3(1.0, 0.8, 0.1)], [1.8, Vector3(1.0, 0.8, 0.1)], [2.0, Vector3(0, 0, 1.45)], [2.7, Vector3(0, 0, 1.45)], [3.2, Vector3(0.4, 0.4, 0.3)]],
		"arm_r": [[0.0, Vector3(0.4, 0.4, 0.3)], [0.8, Vector3(0.6, 0.0, 1.2)], [1.1, Vector3(1.0, 0.8, 0.1)], [1.8, Vector3(1.0, 0.8, 0.1)], [2.0, Vector3(2.9, 0, 0.25)], [2.7, Vector3(2.9, 0, 0.25)], [3.2, Vector3(0.4, 0.4, 0.3)]],
		"bend_l": [[0.0, 1.2], [0.8, 0.8], [1.1, 1.9], [1.8, 1.9], [2.0, 0.1], [2.7, 0.1], [3.2, 1.2]], "bend_r": [[0.0, 1.2], [0.8, 0.4], [1.1, 1.9], [1.8, 1.9], [2.0, 0.1], [2.7, 0.1], [3.2, 1.2]],
		"head": [[0.0, V0], [0.8, Vector3(0, -0.5, 0)], [2.0, Vector3(0.25, 0, 0)], [2.7, Vector3(0.25, 0, 0)], [3.2, V0]]}},
	"sentar": {"len": 6.0, "hand": true, "loop": true, "tracks": {
		"at": [[0.0, Vector3(0, -0.80, 0.10)], [3.0, Vector3(0, -0.795, 0.10)], [6.0, Vector3(0, -0.80, 0.10)]], "hips": [[0.0, Vector3(0.18, 0, 0)], [6.0, Vector3(0.18, 0, 0)]],
		"foot_l": [[0.0, Vector3(-0.10, 0.0, -0.62)], [6.0, Vector3(-0.10, 0.0, -0.62)]], "foot_r": [[0.0, Vector3(0.12, 0.0, -0.40)], [6.0, Vector3(0.12, 0.0, -0.40)]],
		"chest": [[0.0, Vector3(0.05, 0, 0)], [2.0, Vector3(0.07, 0.05, 0.02)], [4.0, Vector3(0.05, -0.05, -0.02)], [6.0, Vector3(0.05, 0, 0)]],
		"arm_l": [[0.0, Vector3(-0.55, 0, 0.30)], [6.0, Vector3(-0.55, 0, 0.30)]], "bend_l": [[0.0, 0.05], [6.0, 0.05]], "arm_r": [[0.0, Vector3(0.75, 0.35, 0.08)], [6.0, Vector3(0.75, 0.35, 0.08)]], "bend_r": [[0.0, 0.55], [6.0, 0.55]],
		"head": [[0.0, Vector3(0.05, 0.2, 0)], [2.2, Vector3(0.15, -0.3, 0.05)], [4.2, Vector3(0, 0.4, 0)], [6.0, Vector3(0.05, 0.2, 0)]]}},
}

## Os gestos que se podem pedir (o hangar mostra-os todos).
const EMOTES := ["acenar", "festejar", "provocar", "danca_robo", "danca_passo", "danca_gira", "sentar"]

# O robô de origem de cada skin (12 a 23: as versões difíceis e as de elite).
const BASE := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 0, 11]
const CORRUPTED := [12, 13, 14, 15, 17, 18, 19, 20]

## O jeito de cada um. "calm": o ritmo de estar parado; "sway": quanto ginga; "stance": pés mais afastados; "arms": braços
## afastados do corpo; "hunch": curvado (negativo = para a frente); "bounce": quanto saltita; "pads": quanto as ombreiras
## vão atrás dos braços; "lean": quanto mais se deita a correr a fundo; "run": o jeito de correr; "guard": quanto o braço
## esquerdo se fecha à frente do peito ao disparar (menos em quem traz lá uma bigorna ou uma prancheta); "brace": dispara a
## duas mãos, com a esquerda a amparar a arma; "blade": traz uma lâmina, e em vez de levar o coice corta (robot_motion.gd, cut).
const STYLES := [
	{"calm": 1.15, "bounce": 1.15, "brace": 1.0, "habits": ["olhar", "ajeitar", "arma", "cocar"]},                                                        # BIT: curioso
	{"calm": 0.85, "sway": 0.6, "stance": 0.03, "arms": 0.20, "bounce": 0.7, "pads": 0.0, "recoil": 1.6, "habits": ["continencia", "pescoco", "arma"]},   # SALVO: marcial e pesado
	{"calm": 0.75, "sway": 1.2, "bounce": 1.5, "cadence": 0.85, "brace": 1.0, "habits": ["flutuar", "olhar", "ajeitar"]},                              # ÓRBITA: quase sem peso
	{"calm": 1.3, "sway": 1.4, "bounce": 1.6, "arms": 0.18, "habits": ["cocar", "olhar", "ginga"]},                                       # BROTO: aos pulinhos
	{"calm": 0.7, "sway": 0.8, "stance": 0.05, "arms": 0.26, "hunch": -0.05, "bounce": 0.8, "cadence": 0.85, "pads": 0.22, "guard": 0.25, "habits": ["pescoco", "rugir", "sacudir"]},      # BIGORNA: uma máquina
	{"calm": 0.55, "sway": 0.5, "arms": 0.16, "hunch": 0.03, "bounce": 0.5, "blade": 1.0, "habits": ["punho", "pescoco"]},                            # ECLIPSE: nada o apressa
	{"calm": 0.8, "sway": 0.9, "hunch": -0.13, "arms": 0.13, "bounce": 0.8, "habits": ["pe", "ajeitar", "arma"]},                       # ROSCA: velho e impaciente
	{"calm": 0.9, "sway": 0.5, "stance": 0.03, "hunch": -0.07, "run": "ninja", "lean": -0.26, "cadence": 1.12, "blade": 1.0, "habits": ["meditar", "olhar"]},                              # FAÍSCA: ninja
	{"calm": 1.0, "sway": 1.35, "stance": -0.01, "arms": 0.08, "guard": 0.35, "habits": ["ajeitar", "olhar", "ginga"]},                                 # BATIDA: leve
	{"calm": 1.0, "sway": 1.9, "arms": 0.20, "bounce": 1.3, "habits": ["ginga", "cocar", "sacudir"]},                                     # GANCHO: com o balanço do mar
	{"calm": 0.8, "sway": 0.7, "hunch": 0.06, "arms": 0.17, "blade": 1.0, "habits": ["heroi", "olhar", "punho"]},                                     # HÉLIO: peito feito
	{"calm": 0.6, "sway": 0.9, "stance": 0.05, "arms": 0.24, "hunch": -0.10, "bounce": 0.7, "cadence": 0.85, "pads": 0.2, "recoil": 1.6, "habits": ["rugir", "punho", "pescoco"]},          # MAGNUS: um colosso
]

static func style_of(skin: int) -> Dictionary:
	var s: Dictionary = (STYLES[BASE[skin]] if skin >= 0 and skin < BASE.size() else {}).duplicate()
	if CORRUPTED.has(skin):          # perderam a memória: curvados, trémulos, a cabeça a saltar
		s["glitch"] = 1.0
		s["hunch"] = float(s.get("hunch", 0.0)) - 0.07
		s["arms"] = float(s.get("arms", 0.10)) + 0.07
		s["habits"] = ["tique", "rugir", "tique", "pescoco"]
	elif skin == 21:
		s["glitch"] = 0.25
		s["habits"] = ["punho", "rugir"]
	elif skin == 16:                 # a foice é maior do que ele: parado, leva-a erguida
		s["carry"] = 0.95
		s["habits"] = ["rugir", "punho"]
	return s

## Põe um gesto por cima da pose: cada campo da pista, no instante `t`, com o peso `w`.
static func lay(p, tracks: Dictionary, t: float, w: float, snap: bool = false) -> void:
	for field in tracks:
		var keys: Array = tracks[field]
		var value = keys[0][1]
		for i in range(keys.size() - 1, -1, -1):
			if t >= float(keys[i][0]):
				value = keys[i][1]
				if i + 1 < keys.size():
					var x: float = (t - float(keys[i][0])) / maxf(float(keys[i + 1][0]) - float(keys[i][0]), 0.001)
					x = smoothstep(0.0, 0.34, x) if snap else x * x * (3.0 - 2.0 * x)
					value = keys[i][1] + (keys[i + 1][1] - keys[i][1]) * x
				break
		p.set(field, lerp(p.get(field), value, w))
