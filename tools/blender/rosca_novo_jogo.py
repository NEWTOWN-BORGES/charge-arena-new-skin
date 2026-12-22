"""ROSCA novo no jogo: as peças do kit (prefixo roscan_) feitas com a geometria do modelo do Blender
(tools/blender/rosca_novo.py), pela receita dos robôs novos (robo_novo_jogo.py).

    python3 tools/blender/rosca_novo_jogo.py

Escreve art/robots/roscanovo.glb e atualiza a cabeça no roster, as juntas das pernas e o rig "roscan".
O roster usa estas peças na entrada "alt"."rosca_novo", que só se veste com a marca "rosca_novo".

A arma pronta é uma peça só (`roscan_gun`: os canos, a boca e as cunhas), que roda a cada tiro
("gun_spin" no roster); enquanto se transforma, veem-se os canos soltos.
"""
import robo_novo_jogo as jogo
import robot_kit as kit
import broto_novo as br
import rosca_novo as rn
from mathutils import Vector

PREFIX = "roscan_"
FINE, FINE_HEAD, FINE_SENTRY = 0.42, 0.50, 0.40
HIP = Vector(rn.HIP)
THIGH, SHIN = 0.398, 0.390            # as pernas direitas: a anca fica à mesma altura do chão

ARM = jogo.Arm(PREFIX, rn, (rn.forearm, rn.barrels, rn.hand), (0.300, 1.098, 0.052))
REST_HAND = br.hand_matrices(rn.hand_frame(1), rn.POSES["solta"])
AXIS = ARM.spot(v=-0.080)
SCREW = (0.40, 0.68)

for k in range(3):
    a = -90 + 120 * k
    d = Vector((rn.math.cos(rn.math.radians(a)), 0, rn.math.sin(rn.math.radians(a))))
    ARM.moving.append((f"RShell{k}", "RForearm", [f"casca{k}"], f"casca{k}", ARM.rest @ (Vector((0, -0.060, 0)) + d * 0.070), (0.09, 0.24, 0.80, 0.94)))
ARM.moving += [("RRing", "RForearm", ["aro"], "aro", AXIS, SCREW), ("RScrew", "RForearm", ["fuso"], "fuso", AXIS, SCREW)]
for k in range(6):
    ARM.moving.append((f"RWedge{k}", "RRing", [f"cunha{k}"], f"cunha{k}", AXIS, (0.09, 0.24, 0.68, 0.82)))
    ARM.moving.append((f"RBarrel{k}", "RScrew", [f"cano{k}"], f"cano{k}", AXIS, (0.09, 0.24, 0.40, 0.68, 0.82)))
ARM.moving += [
    ("RMuzzle", "RScrew", ["boca"], "boca", AXIS, (0.40, 0.68, 0.83, 0.97), {"show": [jogo.at_t(0.80), jogo.STILL[1]]}),
    ("RPalm", "RForearm", ["palma"], "palma", ARM.spot(v=-rn.LN), (0.0, 0.12, 0.22, 0.42)),
    ("RThumb", "RPalm", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, (0.0, 0.12)),
]
for k in range(3):
    ARM.moving.append((f"RFingers{k}", f"RFingers{k - 1}" if k else "RPalm", [f"dedo{i}{k}" for i in range(4)], f"dedo1{k}",
                       REST_HAND[f"dedo1{k}"].translation, (0.0, 0.12)))
CLUSTER = [f"cano{k}" for k in range(6)] + [f"cunha{k}" for k in range(6)] + ["fuso", "boca"]
ARM.gun = ("Gun", "RForearm", CLUSTER, "fuso", AXIS, (1.0,), {"show": [jogo.STILL[1], 1.01]})


def rig():
    return ARM.rig(rn.BARREL[0] - rn.ADVANCE - rn.TELESCOPE - 0.024, 3.0, 0.30)


def head_part(p):
    rn.head(jogo.Placed(p), "visor")
    kit.HEADS[PREFIX + "head"] = {"top": round(rn.HAT.y + rn.HAT_H, 3), "center": round(rn.LENS.y, 3), "aspect": round(rn.FACE_W / rn.FACE_H, 3)}


def torso_part(p):
    q = jogo.Placed(p)
    for build in (rn.torso, rn.backpack, rn.neck, rn.waist, rn.pelvis):
        build(q)


def shoulders_part(p):
    for side in (-1, 1):
        rn.shoulder(jogo.Placed(p), side)


def arm_part(p):
    """A junta Arm: os dois braços de cima, o antebraço esquerdo e a mão com a chave inglesa."""
    rn.upper_arm(jogo.Placed(p), -1)
    rn.upper_arm(jogo.Placed(p, ARM.upper), 1)
    whole = jogo.Everything(p, ("boca", "fuso"))
    rn.forearm(whole, -1, "")
    rn.barrels(whole, -1, "")
    rn.hand(whole, -1, "", "cabo")
    rn.wrench(jogo.Placed(p))


if __name__ == "__main__":
    solid = [name for _n, _p, names, *_ in ARM.moving for name in names if name not in ("fuso", "boca")]
    parts = {"head": head_part, "torso": torso_part, "shoulders": shoulders_part, "arm": arm_part}
    parts.update(ARM.parts(["casca0", "casca1", "casca2", "aro", "palma"], solid))
    parts["gun"] = lambda p: ARM.place(p, CLUSTER, ARM.posed(1.0))
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(rn, side, THIGH, SHIN, rn.TOE_HINGE)
    # A ultimate: a sentinela de minigun, em peças que o jogo desdobra (arena_view.gd, new_sentry).
    for name in ("base", "leg", "body", "gun"):
        parts["sentry_" + name] = lambda p, build=getattr(rn, "sentry_" + name): build(jogo.Placed(p))
    jogo.export("roscanovo.glb", PREFIX, "roscan", HIP, parts, rig,
                lambda name: FINE_HEAD if name == "head" else FINE_SENTRY if name.startswith("sentry") else FINE)
