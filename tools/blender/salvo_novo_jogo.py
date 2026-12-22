"""SALVO novo no jogo: as peças do kit (prefixo salvon_) feitas com a geometria do modelo do Blender
(tools/blender/salvo_novo.py), pela receita dos robôs novos (robo_novo_jogo.py).

    python3 tools/blender/salvo_novo_jogo.py

Escreve art/robots/salvonovo.glb e atualiza a cabeça no roster, as juntas das pernas e o rig "salvon".
O roster usa estas peças na entrada "alt"."salvo_novo", que só se veste com a marca "salvo_novo".

Além do braço, o rig tem os casulos dos mísseis, presos ao corpo na pista "volley" (robots.gd, open_pod):
fechados em repouso; na ultimate, o segundo sobe das costas e deita-se por cima do primeiro.
"""
import robo_novo_jogo as jogo
import robot_kit as kit
import bit_novo_jogo as bj
import broto_novo as br
import salvo_novo as sn
from mathutils import Matrix, Vector

PREFIX = "salvon_"
FINE, FINE_HEAD = 0.50, 0.58
HIP = Vector(sn.HIP)
THIGH, SHIN = 0.259, 0.257            # as pernas direitas: a anca fica à mesma altura do chão

ARM = jogo.Arm(PREFIX, sn, (sn.forearm, sn.gun_parts, sn.hand), (0.438, 0.904, 0.038))
REST_HAND = br.hand_matrices(sn.hand_frame(1), sn.POSES["solta"])


def spot(u=0.0, v=0.0, w=0.0):
    """Um ponto do antebraço, nas medidas em que ele é desenhado."""
    return sn.fore_frame(1) @ Vector((u, v, w))


PORT = spot(v=sn.PORT_V)
# A charneira do pulso, no sítio da mão onde fica depois de o punho rodar.
TURNED = sn.T(0, -sn.LN, 0) @ Matrix.Rotation(sn.math.radians(br.PRONATION), 4, "Y") @ sn.T(0, sn.LN, 0)

ARM.moving += [
    ("RDoor", "RForearm", ["porta"], "porta", spot(-0.050, sn.PORT_V - 0.0165), (0.28, 0.44)),
    ("RJacket", "RForearm", ["camisa"], "camisa", PORT, (0.42, 0.58)),
    ("RTube", "RJacket", ["cano"], "cano", PORT, (0.52, 0.68)),
    ("RShield0", "RForearm", ["escudo0"], "escudo0", spot(0.0520, sn.SHIELD_V), (0.56, 0.80)),
    ("RShield1", "RForearm", ["escudo1"], "escudo1", spot(-0.0520, sn.SHIELD_V), (0.61, 0.85)),
    ("RPan", "RForearm", ["tambor"], "tambor", spot(0, -0.112, -0.072), (0.72, 0.77, 0.89, 0.94)),
    ("RSight", "RForearm", ["mira"], "mira", spot(0, -0.190, -0.068), (0.82, 0.94)),
    ("RCharge", "RForearm", ["alavanca"], "alavanca", spot(0.054, -0.176, -0.030), (0.84, 0.90, 0.96)),
    ("RPalm", "RForearm", ["palma"], "palma", sn.fore_frame(1) @ TURNED @ sn.WRIST_HINGE, (0.0, 0.12, 0.13, 0.38)),
    ("RThumb", "RPalm", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, (0.0, 0.12)),
]
for k in range(3):
    ARM.moving.append((f"RFingers{k}", f"RFingers{k - 1}" if k else "RPalm", [f"dedo{i}{k}" for i in range(4)], f"dedo1{k}",
                       REST_HAND[f"dedo1{k}"].translation, (0.0, 0.12)))
ARM.gun = ("Gun", "RForearm", ["boca"], "boca", PORT, (0.44, 0.78))        # o jogo leva o cano preso ao antebraço

# Os casulos: (nó, pai, charneira em repouso, instantes, peça do modelo).
PODS = (
    ("PodLift", "Body", sn.LIFT, (0.46, 0.86), "casulo"),
    ("PodTips", "PodLift", sn.POD, (0.70, 0.94), "misseis"),
    ("PodFlip", "PodLift", sn.FLIP - Vector((0, sn.RISE, 0)), (0.02, 0.32, 0.66), "casulo2"),
    ("PodTips2", "PodFlip", sn.FLIP, (0.70, 0.94), "misseis2"),
)


def pod_nodes():
    piece = {name: ref for name, _p, _h, _t, ref in PODS}
    out = []
    for name, parent, hinge, times, ref in PODS:
        hinge = sn.BODY @ Vector(hinge)
        keys = []
        for u in times:
            now = sn.pod_motion(u)
            local = (now[piece[parent]].inverted() if parent in piece else Matrix.Identity(4)) @ now[ref]
            keys.append([u, bj.vec(local @ hinge - hinge), bj.quat(local.to_3x3())])
        out.append({"name": name, "part": PREFIX + name.lower(), "parent": parent, "pivot": bj.vec(hinge), "keys": keys, "track": "volley"})
    return out


def rig():
    mouth = sn.pod_motion(1.0)["casulo"] @ sn.BODY @ (sn.POD + Vector((0, sn.POD_H / 2, -sn.POD_D / 2 - 0.05)))
    entry, muzzle = ARM.rig(sn.FORE * (sn.PORT_V - sn.JACKET - sn.TUBE - sn.MUZZLE + 0.004), 3.0, 1.0, pod_mouth=bj.vec(mouth), viewmodel=[0.72, -0.16])
    entry["nodes"] += pod_nodes()
    return entry, muzzle


def body(p):
    return sn.Through(jogo.Placed(p), sn.BODY)


def head_part(p):
    sn.head(body(p), "visor")
    at = lambda y: round((sn.BODY @ Vector((0, y, 0))).y, 3)
    kit.HEADS[PREFIX + "head"] = {"top": at(1.585), "center": at(sn.FACE_Y), "aspect": round(sn.FACE_W / sn.FACE_H, 3)}


def torso_part(p):
    for build in (sn.torso, sn.back, sn.neck):
        build(body(p))
    for build in (sn.waist, sn.pelvis):
        build(sn.Through(jogo.Placed(p), sn.BASE))


def shoulders_part(p):
    for side in (-1, 1):
        sn.shoulder(body(p), side)


def arm_part(p):
    """A junta Arm: os dois braços de cima, o antebraço esquerdo e a mão."""
    sn.upper_arm(jogo.Placed(p), -1)
    sn.upper_arm(jogo.Placed(p, ARM.upper), 1)
    whole = jogo.Everything(p)
    sn.forearm(whole, -1, "")
    sn.hand(whole, -1, "")


if __name__ == "__main__":
    hand = [name for name in REST_HAND]
    ready = ["porta", "escudo0", "escudo1", "tambor", "mira", "alavanca"] + hand
    parts = {"head": head_part, "torso": torso_part, "shoulders": shoulders_part, "arm": arm_part}
    parts.update(ARM.parts(ready + ["camisa", "cano"], ready))
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(sn, side, THIGH, SHIN, sn.TOE_HINGE)
    still = sn.T(*sn.POD)
    parts["podlift"] = lambda p: sn.pod(body(p), still)
    parts["podtips"] = lambda p: sn.missiles(body(p), still)
    parts["podflip"] = lambda p: sn.pod(body(p), sn.rear_frame(), "40")
    parts["podtips2"] = lambda p: sn.missiles(body(p), sn.rear_frame())
    jogo.export("salvonovo.glb", PREFIX, "salvon", HIP, parts, rig, lambda name: FINE_HEAD if name == "head" else FINE)
