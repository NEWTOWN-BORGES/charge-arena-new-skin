"""BIGORNA novo no jogo: as peças do kit (prefixo bigornan_) feitas com a geometria do modelo do Blender
(tools/blender/bigorna_novo.py), pela receita dos robôs novos (robo_novo_jogo.py).

    python3 tools/blender/bigorna_novo_jogo.py

Escreve art/robots/bigornanovo.glb e atualiza a cabeça no roster, as juntas das pernas e o rig "bigornan".
O roster usa estas peças na entrada "alt"."bigorna_novo", que só se veste com a marca "bigorna_novo".

A broca pronta é uma peça só (`bigornan_gun`: a coroa, os cinco gomos fechados e o trado), que roda a cada
tiro ("gun_spin" no roster); enquanto se transforma, veem-se os gomos soltos.
"""
import robo_novo_jogo as jogo
import robot_kit as kit
import broto_novo as br
import bigorna_novo as bg
from mathutils import Vector

PREFIX = "bigornan_"
FINE, FINE_HEAD = 0.42, 0.50
HIP = Vector(bg.HIP)
THIGH, SHIN = 0.325, 0.307            # as pernas direitas: a anca fica à mesma altura do chão

ARM = jogo.Arm(PREFIX, bg, (bg.forearm, bg.collar, bg.drill, bg.hand), (0.436, 1.092, 0.044))
REST_HAND = br.hand_matrices(bg.hand_frame(1), bg.POSES["solta"])
AXIS = ARM.spot(v=bg.HINGE_V)

ARM.moving += [
    ("RCollar", "RForearm", ["colar"], "colar", ARM.spot(v=-0.030), (0.86, 0.97)),
    ("RHub", "RForearm", ["coroa"], "coroa", AXIS, (0.52, 0.90)),
    ("RAuger", "RHub", ["trado"], "trado", AXIS, (0.40, 0.58)),
]
for k in range(bg.TINES):
    late = 0.018 * k
    hinge = (bg.tine_frame(ARM.rest, k) @ Vector((bg.HINGE_R, 0, 0, 1))).to_3d()
    ARM.moving.append((f"RTine{k}", "RHub", [f"gomo{k}"], f"gomo{k}", hinge, (0.06 + late, 0.27 + late, 0.56 + late, 0.86 + late)))
ARM.moving += [
    ("RPalm", "RForearm", ["palma"], "palma", ARM.spot(v=-bg.LN), (0.0, 0.12, 0.26, 0.46)),
    ("RThumb", "RPalm", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, (0.0, 0.12)),
]
for k in range(3):
    ARM.moving.append((f"RFingers{k}", f"RFingers{k - 1}" if k else "RPalm", [f"dedo{i}{k}" for i in range(4)], f"dedo1{k}",
                       REST_HAND[f"dedo1{k}"].translation, (0.0, 0.12)))
DRILL = [f"gomo{k}" for k in range(bg.TINES)] + ["coroa", "trado"]
ARM.gun = ("Gun", "RForearm", DRILL, "coroa", AXIS, (1.0,), {"show": [jogo.STILL[1], 1.01]})


def rig():
    return ARM.rig(bg.HINGE_V - 0.030 - 0.338, 3.0, 0.34)


def head_part(p):
    bg.head(bg.Through(jogo.Placed(p), bg.HEAD_M), "visor")
    at = lambda y: round((bg.HEAD_M @ Vector((0, y, 0))).y, 3)
    kit.HEADS[PREFIX + "head"] = {"top": at(1.870), "center": at(bg.GLASS_Y), "aspect": round(bg.FACE_W / bg.FACE_H, 3)}


def torso_part(p):
    q = jogo.Placed(p)
    for build in (bg.torso, bg.back, bg.neck, bg.pelvis):
        build(q)


def shoulders_part(p):
    for side in (-1, 1):
        bg.shoulder(jogo.Placed(p), side)


def arm_part(p):
    """A junta Arm: os dois braços de cima, o antebraço esquerdo e a mão com a bigorna."""
    bg.upper_arm(jogo.Placed(p), -1)
    bg.upper_arm(jogo.Placed(p, ARM.upper), 1)
    whole = jogo.Everything(p, ("trado",))
    for build in (bg.forearm, bg.collar, bg.drill):
        build(whole, -1, "")
    bg.hand(whole, -1, "", "cabo")
    bg.anvil(jogo.Placed(p))


if __name__ == "__main__":
    loose = [name for _n, _p, names, *_ in ARM.moving for name in names if name != "trado"]
    parts = {"head": head_part, "torso": torso_part, "shoulders": shoulders_part, "arm": arm_part}
    parts.update(ARM.parts(["colar"], loose))
    parts["gun"] = lambda p: ARM.place(p, DRILL, ARM.posed(1.0))
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(bg, side, THIGH, SHIN, bg.TOE_HINGE)
    # A ultimate: a armadura que desce sobre cada tijolo (arena_view.gd, make_brick).
    parts["plate"] = lambda p: bg.plate(jogo.Placed(p))
    jogo.export("bigornanovo.glb", PREFIX, "bigornan", HIP, parts, rig, lambda name: FINE_HEAD if name == "head" else FINE)
