"""FAÍSCA nova no jogo: as peças do kit (prefixo faiscan_) feitas com a geometria do modelo do Blender
(tools/blender/faisca_novo.py), pela receita dos robôs novos (robo_novo_jogo.py).

    python3 tools/blender/faisca_novo_jogo.py

Escreve art/robots/faiscanovo.glb e atualiza a cabeça no roster, as juntas das pernas e o rig "faiscan".
O roster usa estas peças na entrada "alt"."faisca_novo", que só se veste com a marca "faisca_novo".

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

PREFIX = "faiscan_"
FINE = 1.0                            # tudo são planos: não há curvas a poupar
HIP = Vector(fn.HIP)
THIGH, SHIN = 0.4250, 0.5550          # as pernas direitas: a anca fica à mesma altura do chão

ARM = jogo.Arm(PREFIX, fn, (fn.forearm, fn.crossbow, fn.hand), (0.275, 1.345, 0.030))
REST_HAND = fn.hand_rest(1)
AXIS = ARM.spot(v=fn.PIVOT_V)                                   # o eixo da lâmina do meio
BOW = fn.bow_frame(ARM.rest)
on_bow = lambda x, y: (BOW @ Vector((x, y, 0.0, 1.0))).to_3d()

LIT = jogo.at_t(fn.SPARK_AT)
ARM.moving += [
    ("RFlip", "RForearm", ["lamina"], "lamina", AXIS, fn.FLIP_AT),
    ("RNose", "RFlip", ["cano"], "cano", AXIS, fn.NOSE_AT),
    ("RBolt", "RFlip", ["seta", "corda"], "lamina", AXIS, (1.0,), {"show": [LIT, jogo.STILL[1]]}),
    ("RPalm", "RFlip", ["palma"], "palma", ARM.spot(v=-fn.LN), fn.FIST_AT),
    ("RThumb", "RPalm", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, fn.FIST_AT),
]
for i, s in enumerate((1, -1)):
    ARM.moving.append((f"RLimb{i}", "RFlip", [f"arco{i}"], f"arco{i}", on_bow(s * fn.LIMB_AT.x, fn.LIMB_AT.y), fn.LIMBS_AT))
    # Mais de meia volta: com o instante do meio, o jogo não a dá pelo caminho mais curto.
    ARM.moving.append((f"RTip{i}", f"RLimb{i}", [f"ponta{i}"], f"ponta{i}", on_bow(s * fn.LIMB_AT.x, fn.LIMB_AT.y - fn.LIMB),
                       (fn.TIPS_AT[0], sum(fn.TIPS_AT) / 2, fn.TIPS_AT[1])))
for k in range(3):
    ARM.moving.append((f"RFingers{k}", f"RFingers{k - 1}" if k else "RPalm", [f"dedo{i}{k}" for i in range(4)], f"dedo1{k}",
                       REST_HAND[f"dedo1{k}"].translation, fn.FIST_AT))
# O cano pronto recua a cada tiro; enquanto se transforma, vê-se o que vai na lâmina.
ARM.gun = ("Gun", "RForearm", ["cano"], "cano", AXIS, (1.0,), {"show": [jogo.STILL[1], 1.01]})
ARM.spins = {"lamina": 1}
BOW_PIECES = ["lamina", "arco0", "arco1", "ponta0", "ponta1"]

# Os tambores, de cima para baixo e alternados de um lado e do outro: a ordem em que se acendem.
DRUMS = [(k, side) for k in range(len(fn.DRUMS)) for side in (1, -1)]
SWAY, PACE, TRAIL = 0.0130, 1.5, 0.09


def rig():
    entry, muzzle = ARM.rig(fn.PIVOT_V - (0.1160 + fn.NOSE + 0.0290) * fn.BOW, 3.4, 0.6, viewmodel=[1.00, 0.04])
    still = [[0.0, bj.ZERO, bj.IDENT]]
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
    for build in (fn.torso, fn.back, fn.neck, fn.scarf, fn.waist, fn.pelvis):
        build(q)


def shoulders_part(p):
    for side in (-1, 1):
        fn.shoulder(jogo.Placed(p), side)


def arm_part(p):
    """A junta Arm: os dois braços de cima, o antebraço esquerdo e a mão."""
    fn.upper_arm(jogo.Placed(p), -1)
    fn.upper_arm(jogo.Placed(p, ARM.upper), 1)
    whole = jogo.Everything(p)
    fn.forearm(whole, -1, "")
    fn.hand(whole, -1, "")


if __name__ == "__main__":
    hand = list(REST_HAND)
    parts = {"head": head_part, "torso": torso_part, "shoulders": shoulders_part, "arm": arm_part, "storm": lambda p: fn.thunder(jogo.Placed(p))}
    for n, (k, side) in enumerate(DRUMS):
        parts[f"drum{n}"] = drum_part(k, side)
    parts.update(ARM.parts(BOW_PIECES + ["seta", "corda"] + hand, BOW_PIECES + ["cano"] + hand))
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(fn, side, THIGH, SHIN, fn.TOE_HINGE)
    jogo.export("faiscanovo.glb", PREFIX, "faiscan", HIP, parts, rig, lambda _name: FINE)
