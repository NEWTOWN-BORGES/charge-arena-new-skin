"""FAÍSCA nova no jogo: as peças do kit (prefixo faiscan_) feitas com a geometria do modelo do Blender
(tools/blender/faisca_novo.py), pela receita dos robôs novos (robo_novo_jogo.py).

    python3 tools/blender/faisca_novo_jogo.py

Escreve art/robots/faiscanovo.glb e atualiza a cabeça no roster, as juntas das pernas e o rig "faiscan".
O roster usa estas peças na entrada "alt"."faisca_novo", que só se veste com a marca "faisca_novo".

A catana anda embainhada às costas (nó "RSheathed"); ao transformar-se, sai da bainha e passa para a mão direita.
A crista e os raios vão no papel "spark", que o jogo desenha a tremer (shaders/robot_spark.gdshader). Os seis tambores
do trovão são nós que flutuam sozinhos ("float" no rig: quanto sobem e descem, a que passo, em que ponto começam e
quanto se podem atrasar), presos ao dos raios; cada um traz as peles acesas, que só se veem quando troveja.
"""
import math

import robo_novo_jogo as jogo
import robot_kit as kit
import bit_novo_jogo as bj
import faisca_novo as fn
from mathutils import Matrix, Vector

PREFIX = jogo.prefix("faiscan_")
FINE = 1.0                            # tudo são planos: não há curvas a poupar
HIP = Vector(fn.HIP)
THIGH, SHIN = 0.4250, 0.5550          # as pernas direitas: a anca fica à mesma altura do chão

ARM = jogo.Arm(PREFIX, fn, (fn.forearm, fn.katana, fn.hand), (0.275, 1.345, 0.030))
REST_HAND = fn.hand_rest(1)
GRIP = ARM.spot(*fn.GRIP)                                       # o meio do punho da catana

ARM.moving += [
    ("RPalm", "RForearm", ["palma"], "palma", ARM.spot(v=-fn.LN), fn.FIST_AT),
    ("RThumb", "RPalm", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, fn.FIST_AT),
    ("RKatana", "RForearm", ["catana"], "catana", GRIP, (1.0,), {"show": [jogo.at_t(fn.HOLD_AT), jogo.STILL[1]]}),
]
for k in range(3):
    ARM.moving.append((f"RFingers{k}", f"RFingers{k - 1}" if k else "RPalm", [f"dedo{i}{k}" for i in range(4)], f"dedo1{k}",
                       REST_HAND[f"dedo1{k}"].translation, fn.FIST_AT))
# Na mão, a catana é o "cano": recua um pouco a cada corte.
ARM.gun = ("Gun", "RForearm", ["catana"], "catana", GRIP, (1.0,), {"show": [jogo.STILL[1], 1.01]})


def sheathed_node():
    """A catana embainhada às costas: desliza para fora da bainha e, já fora, passa para a mão."""
    u, _n = fn.sheath_line()
    along = fn.TRUNK.to_3x3() @ u
    a, b = fn.SAQUE_AT
    keys = [[0.0, bj.ZERO, bj.IDENT]]
    for t in (a, (a + b) / 2, b):
        keys.append([round(jogo.at_t(t), 4), bj.vec(along * (-fn.DRAW * fn.ease(t, a, b))), bj.IDENT])
    return {"name": "RSheathed", "part": PREFIX + "sheathed", "parent": "Body", "pivot": bj.vec((fn.TRUNK @ fn.sheath_frame()).translation),
            "keys": keys, "show": [-1.0, jogo.at_t(fn.HOLD_AT)]}

# Os tambores, de cima para baixo e alternados de um lado e do outro: a ordem em que se acendem.
DRUMS = [(k, side) for k in range(len(fn.DRUMS)) for side in (1, -1)]
SWAY, PACE, TRAIL = 0.0130, 1.5, 0.09


def rig():
    entry, muzzle = ARM.rig(-(fn.LN + 0.40), 3.4, 0.6, viewmodel=[1.00, 0.04], limbs=JOINTS, sheath=True)
    still = [[0.0, bj.ZERO, bj.IDENT]]
    entry["nodes"].append(sheathed_node())
    entry["nodes"].append({"name": "RStorm", "part": PREFIX + "storm", "parent": "Body", "pivot": bj.vec(fn.STORM), "keys": still,
                           "float": [0.0, 1.0, 0.0, TRAIL]})
    for n, (k, side) in enumerate(DRUMS):
        entry["nodes"].append({"name": f"RDrum{n}", "part": f"{PREFIX}drum{n}", "parent": "RStorm", "pivot": bj.vec(fn.drum_frame(k, side).translation),
                               "keys": still, "float": [SWAY, PACE + 0.17 * k, 1.9 * n, 0.0]})
    return entry, muzzle


def drum_part(k, side):
    """Um tambor e, por cima das peles, as que se acendem quando lhe batem."""
    def build(p):
        m = fn.drum_frame(k, side)
        q = fn.Flat(jogo.Placed(p))
        fn.drum(q, m)
        for s in (-1, 1):
            f = m if s > 0 else m @ Matrix.Rotation(math.pi, 4, "X")
            fn.hexa(q, "spark", fn.sub(f, 0, 0.0338, 0), 0.0545, 0.0014)      # rente: o raio fica escuro por cima
    return build


def head_part(p):
    q = jogo.Placed(p)
    fn.head(q, "visor")
    fn.crest(q)
    y = lambda v: (fn.HEAD @ Vector((0, v, 0, 1))).y
    kit.HEADS[PREFIX + "head"] = {"top": round(y(1.7180), 3), "center": round(y(fn.FACE_Y), 3),
                                  "aspect": round(fn.FACE_W * fn.HEAD[0][0] / (fn.FACE_H * fn.HEAD[1][1]), 3),
                                  "pivot": [0.0, 1.772, -0.006]}      # no pescoço: a cauda da crista enganava a conta


def torso_part(p):
    q = jogo.Placed(p)
    for build in (fn.torso, fn.back, fn.neck, fn.scarf):
        build(q)


LIMBS, JOINTS = jogo.limbs(ARM, (0, 1.300, -0.020), (fn.waist, fn.pelvis), lambda p: fn.forearm(jogo.Everything(p), -1, ""), lambda p: fn.hand(jogo.Everything(p), -1, ""))


if __name__ == "__main__":
    hand = list(REST_HAND)
    parts = {"head": head_part, "torso": torso_part, **LIMBS, "storm": lambda p: fn.thunder(jogo.Placed(p))}
    for n, (k, side) in enumerate(DRUMS):
        parts[f"drum{n}"] = drum_part(k, side)
    parts.update(ARM.parts(hand, hand))
    parts["sheathed"] = lambda p: fn.back_hilt(jogo.Placed(p))
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(fn, side, THIGH, SHIN, fn.TOE_HINGE)
    jogo.export("faiscanovo.glb", PREFIX, "faiscan", HIP, parts, rig, lambda _name: FINE)
