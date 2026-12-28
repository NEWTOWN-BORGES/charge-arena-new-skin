"""O BONECO da sala de treino no jogo: as peças do kit (prefixo boneco_) feitas com o modelo do Blender (boneco_treino.py),
pela receita dos robôs novos (robo_novo_jogo.py).

    python3 tools/blender/boneco_treino_jogo.py

Escreve art/robots/boneco.glb e atualiza a cabeça no roster, as juntas das pernas e o rig "boneco". Tem o esqueleto dos outros
robôs, para levar os mesmos golpes, mas o braço direito não se transforma: não tem arma. O jogo pede sempre uma peça para o
cano, por isso leva um eixo pequeno que nunca se mostra.
"""
import robo_novo_jogo as jogo
import robot_kit as kit
import boneco_treino as bo
from mathutils import Vector

PREFIX = jogo.prefix("boneco_")
FINE, FINE_HEAD = 0.50, 0.62
HIP = Vector(bo.HIP)
THIGH, SHIN = 0.4490, 0.4830          # as pernas do BIT

REST_HAND = bo.hand_rest(1)
ARM = jogo.Arm(PREFIX, bo, (bo.forearm, bo.cannon, bo.hand), (0.346, 1.252, 0.038))
ARM.gun = ("Gun", "RForearm", ["cano"], "cano", ARM.spot(v=-0.1600), (1.0,), {"show": [2.0, 3.0]})
LIMBS, JOINTS = jogo.limbs(ARM, (0, 1.160, 0.010), (bo.waist, bo.pelvis), lambda p: bo.forearm(jogo.Everything(p), -1, ""), lambda p: bo.hand(jogo.Everything(p), -1, ""))


def head_part(p):
    bo.head(jogo.Placed(p), "visor")
    kit.HEADS[PREFIX + "head"] = {"top": 2.07, "center": round(bo.FACE_Y, 3), "aspect": round(bo.FACE_W / bo.FACE_H, 3), "pivot": [0.0, 1.742, -0.003]}


def torso_part(p):
    for build in (bo.torso, bo.neck):
        build(jogo.Placed(p))


if __name__ == "__main__":
    parts = {"head": head_part, "torso": torso_part, **LIMBS, **ARM.parts(list(REST_HAND), list(REST_HAND))}
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(bo, side, THIGH, SHIN, bo.TOE_HINGE)
    jogo.export("boneco.glb", PREFIX, "boneco", HIP, parts, lambda: ARM.rig(-bo.LN, 1.0, 0.0, viewmodel=[0.78, -0.02], limbs=JOINTS), lambda name: FINE_HEAD if name == "head" else FINE)
