"""BATIDA nova no jogo: as peças do kit (prefixo batidan_) feitas com a geometria do modelo do Blender
(tools/blender/batida_novo.py), pela receita dos robôs novos (robo_novo_jogo.py).

    python3 tools/blender/batida_novo_jogo.py

Escreve art/robots/batidanovo.glb e atualiza a cabeça no roster, as juntas das pernas e o rig "batidan".
O roster usa estas peças na entrada "alt"."batida_novo", que só se veste com a marca "batida_novo".
"""
import robo_novo_jogo as jogo
import robot_kit as kit
import batida_novo as bt
from mathutils import Matrix, Vector

PREFIX = "batidan_"
FINE, FINE_HEAD = 0.80, 0.70
HIP = Vector(bt.HIP)
THIGH, SHIN = 0.3655, 0.3585          # as pernas direitas: a anca fica à mesma altura do chão

ARM = jogo.Arm(PREFIX, bt, (bt.forearm, bt.syringe, bt.hand), (0.252, 1.054, 0.032))
REST_HAND = bt.hand_rest(1, "solta")
PORT = ARM.spot(v=bt.PORT_V)
# As charneiras das metades da mão, no sítio onde estão antes de o punho rodar.
UNTURNED = bt.T(0, -bt.LN, 0) @ Matrix.Rotation(bt.math.radians(bt.PRONATION - 90.0), 4, "Y") @ bt.T(0, bt.LN, 0)

ARM.moving += [
    ("RDoor0", "RForearm", ["aba0"], "aba0", ARM.spot(0.030, -0.123, bt.DOOR_W), (0.28, 0.46, 0.70, 0.90)),
    ("RDoor1", "RForearm", ["aba1"], "aba1", ARM.spot(-0.030, -0.123, bt.DOOR_W), (0.28, 0.46, 0.70, 0.90)),
    ("RWrist", "RForearm", ["pulso"], "pulso", PORT, (0.14, 0.36)),
    ("RVial", "RForearm", ["ampola"], "ampola", PORT, (0.40, 0.66)),
]
for i, (letter, digits) in enumerate((("A", (0, 1)), ("B", (2, 3)))):
    s = -1 if i == 0 else 1
    ARM.moving.append((f"RHalf{i}", "RForearm", [f"meia{i}"], f"meia{i}", ARM.rest @ UNTURNED @ Vector((s * bt.WING_X, -bt.LN + 0.0020, 0)), (0.0, 0.13, 0.14, 0.36)))
    for k in range(3):
        ref = f"dedo{digits[0]}{k}"
        ARM.moving.append((f"RFingers{letter}{k}", f"RFingers{letter}{k - 1}" if k else f"RHalf{i}", [f"dedo{d}{k}" for d in digits], ref,
                           REST_HAND[ref].translation, (0.0, 0.13)))
ARM.moving.append(("RThumb", "RHalf0", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, (0.0, 0.13)))
ARM.gun = ("Gun", "RForearm", ["agulha"], "agulha", PORT, (0.44, 0.82))


def rig():
    return ARM.rig(bt.PORT_V + bt.NEEDLE_IN - 0.092 - bt.VIAL - bt.NEEDLE, 3.0, 0.5, viewmodel=[0.92, 0.02])


def head_part(p):
    bt.head(jogo.Placed(p), "visor")
    kit.HEADS[PREFIX + "head"] = {"top": 1.7, "center": round(bt.FACE_Y, 3), "aspect": round(bt.FACE_W / bt.FACE_H, 3)}


def torso_part(p):
    q = jogo.Placed(p)
    for build in (bt.torso, bt.back, bt.neck, bt.waist, bt.pelvis):
        build(q)


def shoulders_part(p):
    for side in (-1, 1):
        bt.shoulder(jogo.Placed(p), side)


def arm_part(p):
    """A junta Arm: os dois braços de cima, o antebraço esquerdo e a mão com a prancheta."""
    bt.upper_arm(jogo.Placed(p), -1)
    bt.upper_arm(jogo.Placed(p, ARM.upper), 1)
    whole = jogo.Everything(p)
    bt.forearm(whole, -1, "")
    bt.hand(whole, -1, "", "prancha")
    bt.clipboard(jogo.Placed(p))


if __name__ == "__main__":
    hand = ["meia0", "meia1"] + [name for name in REST_HAND if name != "palma"]
    parts = {"head": head_part, "torso": torso_part, "shoulders": shoulders_part, "arm": arm_part}
    parts.update(ARM.parts(["aba0", "aba1", "ampola"] + hand, ["aba0", "aba1", "pulso"] + hand))
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(bt, side, THIGH, SHIN, bt.TOE_HINGE)
    jogo.export("batidanovo.glb", PREFIX, "batidan", HIP, parts, rig, lambda name: FINE_HEAD if name == "head" else FINE)
