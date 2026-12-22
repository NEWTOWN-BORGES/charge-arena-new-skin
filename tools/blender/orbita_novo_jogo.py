"""ÓRBITA nova no jogo: as peças do kit (prefixo orbitan_) feitas com a geometria do modelo do Blender
(tools/blender/orbita_novo.py), pela receita dos robôs novos (robo_novo_jogo.py).

    python3 tools/blender/orbita_novo_jogo.py

Escreve art/robots/orbitanovo.glb e atualiza a cabeça no roster, as juntas das pernas e o rig "orbitan".
O roster usa estas peças na entrada "alt"."orbita_novo", que só se veste com a marca "orbita_novo".

O fato é o corpo; a cabeça é a do robozinho que o conduz, e mexe-se dentro da bolha de vidro (o papel "glass",
que o jogo desenha transparente). O anel de planeta é um nó que gira sozinho ("spin" no rig).
"""
import robo_novo_jogo as jogo
import robot_kit as kit
import bit_novo_jogo as bj
import orbita_novo as on
from mathutils import Vector

PREFIX = "orbitan_"
FINE, FINE_HEAD, FINE_LOOSE = 0.50, 0.56, 0.42      # (as peças que só se veem a mexer levam menos)
HIP = Vector(on.HIP)
THIGH, SHIN = 0.3260, 0.3240          # as pernas direitas: a anca fica à mesma altura do chão

ARM = jogo.Arm(PREFIX, on, (on.forearm, on.scope, on.hand), (0.302, 0.978, 0.030))
REST_HAND = on.hand_rest(1)
W = on.WIDE

ARM.moving += [
    ("RDoor0", "RForearm", ["aba0"], "aba0", ARM.spot(on.DOOR[0] * W, -0.114, on.DOOR[1] * W), on.DOORS_AT),
    ("RDoor1", "RForearm", ["aba1"], "aba1", ARM.spot(-on.DOOR[0] * W, -0.114, on.DOOR[1] * W), on.DOORS_AT),
    ("RWrist", "RForearm", ["pulso"], "pulso", ARM.spot(0, on.HINGE.y, on.HINGE.z * W), on.FOLD_AT),
    ("RPalm", "RWrist", ["palma"], "palma", ARM.spot(v=-on.LN), on.FIST_AT),
    ("RThumb", "RPalm", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, on.FIST_AT),
    ("RTube0", "RForearm", ["tubo0"], "tubo0", ARM.spot(v=on.PORT_V), on.TUBES_AT[0]),
    ("RTube1", "RForearm", ["tubo1"], "tubo1", ARM.spot(v=on.PORT_V), on.TUBES_AT[1]),
    ("RSight", "RForearm", ["mira"], "mira", ARM.spot(0, -0.0880, -0.0660 * W), on.SIGHT_AT),
    ("RFocus", "RForearm", ["foco"], "foco", ARM.spot(0, -0.1500, -0.0060 * W), (0.48, 0.57, 0.66, 0.75, 0.84)),
]
for k in range(3):
    ARM.moving.append((f"RFingers{k}", f"RFingers{k - 1}" if k else "RPalm", [f"dedo{i}{k}" for i in range(4)], f"dedo1{k}",
                       REST_HAND[f"dedo1{k}"].translation, on.FIST_AT))
ARM.gun = ("Gun", "RForearm", ["cano"], "cano", ARM.spot(v=on.PORT_V), on.TUBES_AT[2])
ARM.on_gun.append(("RCap", "Gun", ["tampa"], "tampa", ARM.spot(0, on.PORT_V + 0.0020, -0.0290 * W), on.CAP_AT, {"show": [jogo.STILL[0], 1.01]}))
LOOSE = [entry[0].lower() for entry in ARM.moving]


def rig():
    entry, muzzle = ARM.rig(on.PORT_V - on.OUTS[2] + 0.0030, 3.4, 0.7, viewmodel=[0.74, -0.04])
    axis = on.RING_TILT.to_3x3() @ Vector((0, 1, 0))
    entry["nodes"].append({"name": "RRing", "part": PREFIX + "ring", "parent": "Body", "pivot": bj.vec(on.RING_AT),
                           "keys": [[0.0, bj.ZERO, bj.IDENT]], "spin": [*bj.vec(axis), 0.7]})
    return entry, muzzle


def head_part(p):
    on.head(jogo.Placed(p), "visor")
    centre = on.BOT_AT.y + (on.FACE_Y - on.HC.y) * on.BOT_SCALE
    kit.HEADS[PREFIX + "head"] = {"top": round(on.BUBBLE.y + on.BUBBLE_R, 3), "center": round(centre, 3), "aspect": 1.0,
                                  "pivot": bj.vec(on.BOT_AT)}      # roda sobre si, para não bater no vidro


def torso_part(p):
    q = jogo.Placed(p)
    for build in (on.torso, on.back, on.waist, on.pelvis):
        build(q)


def shoulders_part(p):
    for side in (-1, 1):
        on.shoulder(jogo.Placed(p), side)


def arm_part(p):
    """A junta Arm: os dois braços de cima, a manga esquerda e a luva."""
    on.upper_arm(jogo.Placed(p), -1)
    on.upper_arm(jogo.Placed(p, ARM.upper), 1)
    whole = jogo.Everything(p)
    on.forearm(whole, -1, "")
    on.hand(whole, -1, "")


if __name__ == "__main__":
    still = ["aba0", "aba1", "pulso", "mira", "foco"] + list(REST_HAND)
    parts = {"head": head_part, "torso": torso_part, "shoulders": shoulders_part, "arm": arm_part, "ring": lambda p: on.ring(jogo.Placed(p))}
    parts.update(ARM.parts(still + ["tubo0", "tubo1"], still))
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(on, side, THIGH, SHIN, on.TOE_HINGE)
    jogo.export("orbitanovo.glb", PREFIX, "orbitan", HIP, parts, rig, lambda name: FINE_HEAD if name == "head" else FINE_LOOSE if name in LOOSE else FINE)
