"""BROTO novo no jogo: as peças do kit (prefixo broton_) feitas com a geometria do modelo do Blender
(tools/blender/broto_novo.py), pela receita dos robôs novos (robo_novo_jogo.py).

    python3 tools/blender/broto_novo_jogo.py

Escreve art/robots/brotonovo.glb (com a sombra de contacto cozida) e atualiza a cabeça no roster, as
juntas das pernas (knees.json, ankles.json, toes.json) e o rig "broton" (rigs.json). O roster usa
estas peças na entrada "alt"."broto_novo", que só se veste com a marca de exportação "broto_novo".
"""
import robo_novo_jogo as jogo
import robot_kit as kit
import broto_novo as br
from mathutils import Vector
from mech_kit import mtube, sub

PREFIX = "broton_"
FINE = 0.42             # os segmentos das curvas em relação ao modelo do Blender
FINE_HEAD = 0.55        # (a cabeça vê-se de perto no hangar)
INSIDE = ("rotor", "cano", "miolo")       # no braço esquerdo não se transformam: quase não se veem
HIP = Vector(br.HIP)
THIGH, SHIN = 0.1912, 0.1968          # as pernas direitas: a anca fica à mesma altura do chão

ARM = jogo.Arm(PREFIX, br, (br.forearm, br.ring_halves, br.rotor, br.hand), (0.262, 0.7155, 0.030))
REST_HAND = br.hand_matrices(br.hand_frame(1), br.HAND["solta"])
SPIN = (0.29, 0.60)
DOOR = (0.15, 0.30, 0.58, 0.72)
RING = (0.15, 0.30, 0.58, 0.68, 0.86)

for key in "ft":
    ARM.moving.append(("RShell" + key.upper(), "RForearm", ["casca_" + key], "casca_" + key, ARM.spot(v=-0.040), DOOR))
for key in "ft":
    ARM.moving.append(("RRing" + key.upper(), "RForearm", ["anel_" + key], "anel_" + key, ARM.spot(v=-0.040), RING))
for k in range(br.PETALS):
    radial = br.petal_axes(k)[0]
    ARM.moving.append((f"RPetal{k}", "RRingT" if radial.z > 0 else "RRingF", [f"petala{k}"], f"petala{k}",
                       ARM.rest @ (Vector((0, br.RING_V - 0.0050, 0)) + radial * 0.0460), (0.06, 0.20, 0.66, 0.74, 0.80, 0.94)))
for k in range(3):
    ARM.moving.append((f"RFunnel{k}", "RShellF", [f"funil{k}"], f"funil{k}", ARM.spot(v=br.HATCH_V, w=-0.06), (0.76 + 0.03 * k, 0.90 + 0.03 * k)))
ARM.moving += [
    ("RRotor", "RForearm", ["rotor"], "rotor", ARM.spot(v=br.PIVOT), SPIN),
    ("RPalm", "RRotor", ["palma"], "palma", ARM.spot(v=-br.LN), (0.0, 0.13)),
    ("RThumb", "RPalm", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, (0.0, 0.13)),
]
for k in range(3):
    ARM.moving.append((f"RFingers{k}", f"RFingers{k - 1}" if k else "RPalm", [f"dedo{i}{k}" for i in range(4)], f"dedo1{k}",
                       REST_HAND[f"dedo1{k}"].translation, (0.0, 0.13)))
ARM.gun = ("Gun", "RForearm", ["cano", "miolo"], "cano", ARM.spot(v=br.PIVOT), (0.29, 0.60, 0.68, 0.86))
ARM.spins = {"rotor": 1, "cano": 1}


def rig():
    return ARM.rig(2 * br.PIVOT - br.SLEEVE[1] - br.TUBE_OUT - 0.030, 2.8, 0.45)


def head_part(p):
    q = jogo.Placed(p)
    br.head(q)
    for side in (-1, 1):
        br.ear(q, side)
    kit.HEADS[PREFIX + "head"] = {"top": round(br.HEAD.ys[1] + 0.01, 3), "center": round(br.HC.y, 3),
                                  "aspect": round(br.VISOR[0] / br.VISOR[1], 3)}


def torso_part(p):
    q = jogo.Placed(p)
    br.chest(q)
    br.straps(q)
    br.pot(q, q)
    br.neck(q)
    br.waist(q)
    br.pelvis(q)


def shoulders_part(p):
    for side in (-1, 1):
        br.shoulder(jogo.Placed(p), side)


def arm_part(p):
    """A junta Arm: os dois braços de cima, e o antebraço e a mão do lado esquerdo."""
    br.upper_arm(jogo.Placed(p), -1)
    br.upper_arm(jogo.Placed(p, ARM.upper), 1)
    for build in ARM.builders:
        build(jogo.Everything(p, INSIDE), -1, "")
    mtube(jogo.Placed(p), "dark", sub(br.limb(br.ELBOW, br.WRIST, -1), 0, -0.112, 0), 0.0300, 0.130, 16)      # o miolo, à vista na janela


if __name__ == "__main__":
    solid = [name for _n, _p, names, *_ in ARM.moving for name in names]
    parts = {"head": head_part, "torso": torso_part, "shoulders": shoulders_part, "arm": arm_part}
    parts.update(ARM.parts([n for n in solid if not n.startswith(("dedo", "polegar"))], solid))
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(br, side, THIGH, SHIN, br.TOE_HINGE)
    jogo.export("brotonovo.glb", PREFIX, "broton", HIP, parts, rig, lambda name: FINE_HEAD if name == "head" else FINE)
