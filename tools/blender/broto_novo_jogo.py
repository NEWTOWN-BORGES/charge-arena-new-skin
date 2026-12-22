"""BROTO novo no jogo: as peças do kit (prefixo broton_) feitas com a geometria do modelo do Blender
(tools/blender/broto_novo.py), postas nas convenções do jogo, como as do BIT novo (bit_novo_jogo.py).

    python3 tools/blender/broto_novo_jogo.py

Escreve art/robots/brotonovo.glb (com a sombra de contacto cozida) e atualiza a cabeça no roster, as
juntas das pernas (knees.json, ankles.json, toes.json) e o rig "broton" (rigs.json). O roster usa
estas peças na entrada "alt"."broto_novo", que só se veste com a marca de exportação "broto_novo".

A pose do jogo: pernas direitas por baixo da anca; braço esquerdo pendurado; antebraço direito em
frente com o semeador armado (o descanso do rig). As chaves do rig saem de `broto_novo.arm_motion`,
o movimento do modelo: primeiro o antebraço sobe e depois a mão transforma-se, peça a peça.

O braço parado desenha-se com uma só malha: `broton_armed` (semeador) ou `broton_relaxed` (mão). As
peças soltas só aparecem enquanto se transforma.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401  (traz o mathutils)
from mathutils import Matrix, Vector  # noqa: E402

import robot_kit as kit  # noqa: E402
import mech_parts  # noqa: E402
import bit_novo as bn  # noqa: E402
import bit_novo_jogo as bj  # noqa: E402  (as convenções do jogo e a escrita dos ficheiros)
import broto_novo as br  # noqa: E402
from mech_kit import mtube  # noqa: E402

PREFIX = "broton_"
FINE = 0.42             # os segmentos das curvas em relação ao modelo do Blender
FINE_HEAD = 0.55        # (a cabeça vê-se de perto no hangar)
INSIDE = ("rotor", "cano", "miolo")       # no braço esquerdo não se transformam: quase não se veem
HIP = Vector(br.HIP)
THIGH, SHIN = 0.1912, 0.1968          # as pernas direitas: a anca fica à mesma altura do chão

R_ELBOW = Vector((0.262, 0.7155, 0.030))
AIM = Vector((0.0, -0.05, -1.0)).normalized()
SIDE = Vector((1, 0, 0))
BACK = SIDE.cross(-AIM)
FORE_GAME = Matrix((SIDE, -AIM, BACK)).transposed().to_4x4()
FORE_GAME.translation = R_ELBOW
FORE_REST = br.limb(br.ELBOW, br.WRIST, 1)
A = FORE_GAME @ FORE_REST.inverted()          # do antebraço do modelo para o do jogo
DOWN = A.to_3x3().inverted()                  # o antebraço pendurado, como no modelo em repouso
UPPER = br.limb(br.SHOULDER, R_ELBOW, 1) @ br.limb(br.SHOULDER, br.ELBOW, 1).inverted()

RAISED = 0.30           # o antebraço chega à frente
START = 0.14            # e a transformação começa
STILL = (0.012, 0.988)  # antes e depois destes instantes o braço é uma malha só
at_t = lambda u: START + (1.0 - START) * u
ROLES = {"screen": "rubber", "face": "screen"}      # no jogo, "screen" é só o ecrã da cara


class Placed:
    """Uma peça do kit vista através de uma matriz, com os papéis do jogo."""

    def __init__(self, p, m=None):
        self.p, self.m = p, m or Matrix.Identity(4)

    def add(self, role, bm, matrix):
        self.p.add(ROLES.get(role, role), bm, self.m @ matrix)


class Everything:
    """Um modelo em que todas as peças vão para a mesma peça do kit (o braço esquerdo), menos as que
    ficam escondidas lá dentro."""

    def __init__(self, p):
        self.p = Placed(p)

    def part(self, name, _bone):
        return Nothing() if name in INSIDE else self.p


class Nothing:
    def add(self, _role, bm, _matrix):
        bm.free()


class Pieces:
    """A geometria das peças do braço direito, em repouso: {nome: [(papel, bmesh, matriz)]}."""
    cache = {}

    def __init__(self):
        self.items = {}
        for build in (br.forearm, br.ring_halves, br.rotor, br.hand):
            build(self, 1, "")

    def part(self, name, _bone):
        got = self.items.setdefault(name, [])

        class Record:
            def add(self, role, bm, matrix):
                got.append((role, bm, matrix.copy()))
        return Record()

    @classmethod
    def now(cls):
        if kit.DETAIL not in cls.cache:
            cls.cache[kit.DETAIL] = cls()
        return cls.cache[kit.DETAIL]


MOTION = {}


def moved(u, name):
    """Onde está a peça `name` no instante `u` da transformação (0 = mão, 1 = semeador)."""
    if u not in MOTION:
        MOTION[u] = br.arm_motion(u)
    return MOTION[u].get(name, Matrix.Identity(4))


def place(p, names, matrix):
    for name in names:
        for role, bm, m in Pieces.now().items[name]:
            Placed(p, matrix(name)).add(role, bm.copy(), m)


# Os nós que se transformam: nome, pai, peças, a peça que dá o movimento, a charneira (no antebraço em
# repouso, ou a da peça) e os instantes das chaves.
F0 = FORE_REST
spot = lambda v, w=0.0, u=0.0: F0 @ Vector((u, v, w))
REST_HAND = br.hand_matrices(br.hand_frame(1), br.HAND["solta"])
SPIN = (0.29, 0.60)
MOVING = [
    ("RShellF", "RForearm", ["casca_f"], "casca_f", spot(-0.040), (0.15, 0.30, 0.58, 0.72)),
    ("RShellT", "RForearm", ["casca_t"], "casca_t", spot(-0.040), (0.15, 0.30, 0.58, 0.72)),
    ("RRingF", "RForearm", ["anel_f"], "anel_f", spot(-0.040), (0.15, 0.30, 0.58, 0.68, 0.86)),
    ("RRingT", "RForearm", ["anel_t"], "anel_t", spot(-0.040), (0.15, 0.30, 0.58, 0.68, 0.86)),
]
for k in range(br.PETALS):
    radial = br.petal_axes(k)[0]
    MOVING.append((f"RPetal{k}", "RRingT" if radial.z > 0 else "RRingF", [f"petala{k}"], f"petala{k}",
                   F0 @ (Vector((0, br.RING_V - 0.0050, 0)) + radial * 0.0460), (0.06, 0.20, 0.66, 0.74, 0.80, 0.94)))
MOVING += [(f"RFunnel{k}", "RShellF", [f"funil{k}"], f"funil{k}", spot(br.HATCH_V, -0.06), (0.76 + 0.03 * k, 0.90 + 0.03 * k)) for k in range(3)]
MOVING += [
    ("RRotor", "RForearm", ["rotor"], "rotor", spot(br.PIVOT), SPIN),
    ("RPalm", "RRotor", ["palma"], "palma", spot(-br.LN), (0.0, 0.13)),
    ("RThumb", "RPalm", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, (0.0, 0.13)),
]
for k in range(3):
    MOVING.append((f"RFingers{k}", f"RFingers{k - 1}" if k else "RPalm", [f"dedo{i}{k}" for i in range(4)], f"dedo1{k}",
                   REST_HAND[f"dedo1{k}"].translation, (0.0, 0.13)))
GUN = ("Gun", "RForearm", ["cano", "miolo"], "cano", spot(br.PIVOT), (0.29, 0.60, 0.68, 0.86))
SOLID = [name for _n, _p, names, *_ in MOVING for name in names]
FINGERS = [name for name in SOLID if name.startswith(("dedo", "polegar"))]


def shift(u, ref):
    """A deslocação da peça em relação ao semeador armado, no corpo com o antebraço em frente."""
    return A @ moved(u, ref) @ moved(1.0, ref).inverted() @ A.inverted()


def rest_place(ref):
    """Põe cada peça de um nó no sítio do semeador armado. O nó segue a peça `ref`; as outras vão
    presas a ela como estão na mão aberta, que é o que se vê durante mais tempo."""
    return lambda name: A @ moved(1.0, ref) @ moved(0.0, ref).inverted() @ moved(0.0, name)


def rig():
    nodes = [{"name": "RForearm", "part": PREFIX + "rforearm", "parent": "Arm", "pivot": bj.vec(R_ELBOW),
              "keys": [[0.0, bj.ZERO, bj.quat(DOWN)], [RAISED, bj.ZERO, bj.IDENT]]}]
    for part, show in (("armed", [STILL[1], 1.01]), ("relaxed", [-1.0, STILL[0]])):
        nodes.append({"name": "R" + part.capitalize(), "part": PREFIX + part, "parent": "RForearm", "pivot": bj.vec(R_ELBOW),
                      "keys": [[0.0, bj.ZERO, bj.IDENT]], "show": show})
    refs = {"RForearm": None}
    for name, parent, _names, ref, hinge, times in MOVING + [GUN]:
        refs[name] = ref
        up = refs[parent]
        pivot = A @ moved(1.0, ref) @ hinge
        keys = []
        for u in times:
            local = (shift(u, up).inverted() if up else Matrix.Identity(4)) @ shift(u, ref)
            if ref in ("rotor", "cano") and u <= SPIN[0]:
                # Meia volta certa deixava o sentido ao acaso: falta-lhe meio grau.
                local = T_about(pivot, Matrix.Rotation(math.radians(-0.5), 3, BACK)) @ local
            keys.append([round(at_t(u), 4), bj.vec(local @ pivot - pivot), bj.quat(local.to_3x3())])
        entry = {"name": name, "parent": parent, "pivot": bj.vec(pivot), "keys": keys}
        if name != "Gun":
            entry.update(part=PREFIX + name.lower(), show=list(STILL))
        nodes.append(entry)
    mouth = FORE_GAME @ Vector((0, 2 * br.PIVOT - br.SLEEVE[1] - br.TUBE_OUT - 0.030, 0))
    return {"nodes": nodes, "rest": 1.0, "barrel_dir": bj.vec(AIM), "screen_face": True, "show_seconds": 2.8, "kick": 0.45}, mouth


def T_about(centre, m):
    return Matrix.Translation(centre) @ m.to_4x4() @ Matrix.Translation(-Vector(centre))


def head_part(p):
    q = Placed(p)
    br.head(q)
    for side in (-1, 1):
        br.ear(q, side)
    kit.HEADS[PREFIX + "head"] = {"top": round(br.HEAD.ys[1] + 0.01, 3), "center": round(br.HC.y, 3),
                                  "aspect": round(br.VISOR[0] / br.VISOR[1], 3)}


def torso_part(p):
    q = Placed(p)
    br.chest(q)
    br.straps(q)
    br.pot(q, q)
    br.neck(q)
    br.waist(q)
    br.pelvis(q)


def shoulders_part(p):
    for side in (-1, 1):
        br.shoulder(Placed(p), side)


def arm_part(p):
    """A junta Arm: os dois braços de cima, e o antebraço e a mão do lado esquerdo."""
    br.upper_arm(Placed(p), -1)
    br.upper_arm(Placed(p, UPPER), 1)
    for build in (br.forearm, br.ring_halves, br.rotor, br.hand):
        build(Everything(p), -1, "")
    mtube(Placed(p), "dark", br.sub(br.limb(br.ELBOW, br.WRIST, -1), 0, -0.112, 0), 0.0300, 0.130, 16)      # o miolo, à vista na janela


def leg_part(side):
    def build(p):
        q = Placed(p)
        saved = br.HIP, br.KNEE, br.ANKLE, br.TOE_OUT, br.LEG
        br.HIP, br.KNEE, br.ANKLE, br.TOE_OUT = Vector((0, 0, 0)), Vector((0, -THIGH, 0)), Vector((0, -THIGH - SHIN, 0)), 0.0
        br.LEG = {"hip": br.HIP, "knee": br.KNEE, "ankle": br.ANKLE, "toe_out": 0.0}
        for zone, fn in (("_thigh", br.thigh), ("_shin", br.shin), ("_foot", br.foot), ("_toe", br.toe)):
            p.zone = zone
            fn(q, side)
        p.zone = None
        mech_parts.LAST_KNEE, mech_parts.LAST_ANKLE = br.KNEE.y, br.ANKLE.y
        mech_parts.LAST_TOE = (br.ANKLE.y + br.TOE_HINGE[0], br.TOE_HINGE[1])
        br.HIP, br.KNEE, br.ANKLE, br.TOE_OUT, br.LEG = saved
    return build


def fine(fn, k=FINE):
    def build(p):
        kit.DETAIL *= k
        fn(p)
    return build


def define():
    kit.PARTS.clear()
    kit.LOW_DETAIL[:] = []
    steady = [n for n in SOLID if n not in FINGERS]
    parts = {"head": head_part, "torso": torso_part, "shoulders": shoulders_part, "arm": arm_part,
             "rforearm": lambda p: place(p, ["antebraco"], lambda n: A),
             "armed": lambda p: place(p, steady, lambda n: A @ moved(1.0, n)),
             "relaxed": lambda p: place(p, SOLID, lambda n: A @ moved(0.0, n)),
             "gun": lambda p: place(p, GUN[2], rest_place(GUN[3]))}
    for name, _parent, names, ref, *_ in MOVING:
        parts[name.lower()] = lambda p, names=names, ref=ref: place(p, names, rest_place(ref))
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = leg_part(side)
    for name, fn in parts.items():
        kit.part(PREFIX + name)(fine(fn, FINE_HEAD if name == "head" else FINE))


if __name__ == "__main__":
    bj.OUTPUT, bj.PREFIX, bj.RIG_NAME, bj.HIP = kit.ROOT / "art" / "robots" / "brotonovo.glb", PREFIX, "broton", HIP
    bj.define, bj.rig = define, rig
    bj.build()
