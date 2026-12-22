"""ECLIPSE RUBRO: o ECLIPSE que já não segura a singularidade; é ela que o segura a ele.

    python3 tools/blender/eclipse_rubro.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

É a versão da história difícil. O mesmo esqueleto do ECLIPSE novo (eclipse_novo.py), com o corpo um pouco mais largo e
pesado: ombros mais afastados, braços, mãos e pernas mais grossos. É um eclipse de sangue, e traz coisas só dele:

- o peito rebentou para fora: a singularidade está lá dentro, à vista, e as veias acesas correm-lhe pelo corpo todo;
- entre os cornos, mais grossos e com espinhos, a lua de sangue, com uma coroa de espigões; e dois chifres de touro, à
  frente;
- atrás da cabeça, o sol negro, com lâminas em foice à volta;
- o ombro e o braço esquerdos cobertos de cristais da singularidade; a capa feita em tiras queimadas;
- ao cinto, um cadeado do MAGNUS, partido: já não o prende;
- a Foice do Eclipse: as três primeiras lascas enrolam-se e fazem o cabo, as duas últimas a lâmina.
"""
import math
import random
import sys
from contextlib import contextmanager
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import eclipse_novo as ec  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from batida_novo import facing  # noqa: E402
from bigorna_novo import mtube  # noqa: E402
from bit_novo import S, T, hose, limb  # noqa: E402
from broto_novo import Body, lerp, skin, stem  # noqa: E402
from eclipse_novo import (ANKLE, ARM_FROM, ARM_LOOK, ARM_PIECES, CORE, FLAT, HIDE, HIP, ID, KNEE, MOON, SHOW, WHEEL, X, Y, Z,  # noqa: E402,F401
                          fang, loft, moon)
from faisca_novo import gem  # noqa: E402
from helio_novo import ahead  # noqa: E402
from helio_poente import broken_line, fissure, shard  # noqa: E402
from mech_kit import at, frame, lathe, mring, sub  # noqa: E402

NAME = "ECLIPSE_RUBRO"
HEIGHT = 2.42
PALETTE = {
    "shell": "560713", "trim": "b8a49c", "dark": "0e0708", "metal": "70565a", "rubber": "070405", "screen": "030102",
    "glow": "ff1a2c", "team": "72ddc6", "hazard": "12080b", "label": "5e0714", "rust": "17060a",
    "eye": "ffdcb8",
}
FINISH = {"metal": (0.32, 0.90), "shell": (0.30, 0.42), "trim": (0.26, 0.92), "hazard": (0.10, 0.35), "label": (0.85, 0.0), "rust": (0.80, 0.0), "dark": (0.50, 0.15), "rubber": (0.80, 0.0)}


def finish(mats):
    """Nos renders: o sangue aceso, e os olhos em brasa branca."""
    for role, base, light, power in (("glow", (0.50, 0.004, 0.010, 1), (1.0, 0.0, 0.004, 1), 0.62), ("eye", (0.60, 0.25, 0.10, 1), (1.0, 0.50, 0.20, 1), 3.0)):
        bsdf = mats[role].node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = base
        bsdf.inputs["Emission Color"].default_value = light
        bsdf.inputs["Emission Strength"].default_value = power


# ======================================================================================
# O corpo mais largo
# ======================================================================================
OUT = 0.0620                                            # quanto cada ombro se afasta
SHOULDER, ELBOW, WRIST, HELD = (q + Vector((OUT, 0, 0)) for q in (ec.SHOULDER, ec.ELBOW, ec.WRIST, ec.HELD))
HAND = 1.52
FOOT = 1.18
TOE_HINGE = (ec.TOE_HINGE[0], ec.TOE_HINGE[1] * FOOT)
OLD = {name: getattr(ec, name) for name in ("upper_arm", "block", "cuff", "shoulder", "thigh", "shin", "foot", "toe", "waist", "neck", "pelvis", "torso", "blade_piece", "blade_done", "arm_motion", "bones", "build_body")}


def grown(body, side, front, back):
    cx, cz, a, bf, bb = body.cols
    return Body([(y, cx[i], cz[i], a[i] * side, bf[i] * front, bb[i] * back) for i, y in enumerate(body.ys)], body.n)


TRUNK = grown(ec.TRUNK, 1.20, 1.22, 1.12)
CORE_R = 0.0980


def chest(x, y, lift=0.0):
    return ahead(TRUNK, x * 1.18, y, lift)


class Swollen:
    """Uma peça vista através de uma matriz."""

    def __init__(self, p, m):
        self.p, self.m = p, m

    def add(self, role, bm, matrix):
        self.p.add(role, bm, self.m @ matrix)


def thick(F, k):
    """Engrossa à volta do comprido do membro, sem o esticar."""
    return F @ Matrix.Diagonal((k, 1, k, 1)) @ F.inverted()


def upper_arm(p, side):
    F = limb(ec.SHOULDER, ec.ELBOW, side)
    OLD["upper_arm"](Swollen(p, thick(F, 1.52)), side)
    if side < 0:
        for v, a, ln in ((-0.1500, 200, 0.0900), (-0.2200, 170, 0.0700)):
            crystal(p, F @ Vector((math.cos(math.radians(a)) * 0.0680, v, math.sin(math.radians(a)) * 0.0680)), F.to_3x3() @ Vector((math.cos(math.radians(a)), 0.5, math.sin(math.radians(a)))), ln, 0.0170)


def block(p, F):
    OLD["block"](Swollen(p, thick(F, 1.42)), F)
    R = F.to_3x3()
    for a, v, w0 in ((-90, -0.1700, 0), (90, -0.1900, 0)):     # uma veia em cada face
        f = lambda x, y, h, a=a: thick(F, 1.42) @ F @ ec.FORE.point(a + x * 900, y, h)
        fissure(p, f, broken_line((0.0060, v + 0.0700), (-0.0060, v - 0.0900), random.Random(int(a) + 7), 0.0120, 6), 0.0042, 0.0008, 0.0215)
    if F.determinant() < 0:                             # o braço esquerdo, tomado pelos cristais
        for a, v, ln, r_ in ((196, -0.0900, 0.1250, 0.0210), (176, -0.1700, 0.1500, 0.0230), (206, -0.2300, 0.1050, 0.0190), (160, -0.2700, 0.0850, 0.0160), (222, -0.1400, 0.0800, 0.0150)):
            d = Vector((math.cos(math.radians(a)), 0.55, math.sin(math.radians(a))))
            crystal(p, F @ Vector((d.x * 0.0700, v, d.z * 0.0700)), R @ d, ln, r_)


def cuff(p, F, s):
    OLD["cuff"](Swollen(p, thick(F, 1.30)), F, s)


def crystal(p, base, d, ln, r_):
    """Um cristal da singularidade, com uma aresta em brasa."""
    base, d = Vector(base), Vector(d).normalized()
    shard(p, base, d, ln * 1.55, r_ * 1.45)
    m = frame(base, d)
    gem(p, "glow", m, [(r_ * 1.30, 0.02, 0), (r_ * 1.52, ln * 0.65, 0.0016), (r_ * 1.52, ln * 0.65, -0.0016), (r_ * 0.30, ln * 1.54, 0), (r_ * 1.2, ln * 0.65, 0)], 0.0)


def vein(p, f, a, b, seed, wide=0.0068, bend=0.0110):
    """Uma veia: grossa onde nasce, a morrer na ponta, com um ramo."""
    dice = random.Random(seed)
    pts = broken_line(a, b, dice, bend, 6)
    fissure(p, f, pts, wide, 0.0010, VEIN)
    q, d = pts[3], (b[0] - a[0], b[1] - a[1])
    turn = 0.75 if seed % 2 else -0.75
    end = (q[0] + (d[0] * math.cos(turn) - d[1] * math.sin(turn)) * 0.42, q[1] + (d[0] * math.sin(turn) + d[1] * math.cos(turn)) * 0.42)
    fissure(p, f, broken_line(q, end, dice, bend * 0.6, 4), wide * 0.55, 0.0008, VEIN)


VEIN = 0.0262


def shoulder(p, side):
    c = Vector((ec.SHOULDER.x * side, ec.SHOULDER.y, ec.SHOULDER.z))
    big = T(*c) @ Matrix.Scale(1.27, 4) @ T(*(-c))
    OLD["shoulder"](Swollen(p, big), side)
    M = T(*c) @ (ID if side > 0 else S)
    f = lambda x, y, h: big @ M @ ec.PAULDRON.point(x * 400, y, h)
    for x0, x1, seed in ((-0.0700, -0.1300, 3), (0.0500, 0.1500, 5), (-0.0100, 0.0300, 8)):       # as veias
        fissure(p, f, broken_line((x0, 0.0900), (x1, -0.0100), random.Random(seed), 0.0180, 6), 0.0044, 0.0008, 0.0225)
    if side < 0:                                        # os cristais, a nascer por baixo dos chifres
        for x, y, z, d, ln, r_ in ((0.0900, 0.1100, -0.1000, (0.8, 0.7, -0.9), 0.1700, 0.0260), (0.1300, 0.0800, 0.0300, (1.0, 0.45, 0.2), 0.1500, 0.0240),
                                  (0.0500, 0.1250, 0.1000, (0.4, 0.9, 0.7), 0.1300, 0.0210), (0.1450, 0.0100, -0.0600, (1.0, -0.1, -0.4), 0.1050, 0.0190)):
            crystal(p, big @ M @ Vector((x, y, z)), M.to_3x3() @ Vector(d), ln, r_)


def thigh(p, side):
    F = limb(ec.HIP, ec.KNEE, side)
    OLD["thigh"](Swollen(p, thick(F, 1.28)), side)
    f = lambda x, y, h: thick(F, 1.28) @ F @ ec.THIGH.point(20 + x * 660, y, h)
    fissure(p, f, broken_line((0.0100, -0.1400), (-0.0160, -0.3300), random.Random(31), 0.0160, 7), 0.0046, 0.0008, 0.0175)


def shin(p, side):
    F = limb(ec.KNEE, ec.ANKLE, side)
    OLD["shin"](Swollen(p, thick(F, 1.26)), side)
    R = F.to_3x3()
    for s in (-1, 1):                                   # dois espigões de cada lado do joelho
        fang(p, "trim", F @ Vector((s * 0.0800, 0.0100, 0.0)), R @ Vector((s, 0.75, 0.25)), 0.1000, 0.0200, R @ Z, 0.6)


def foot(p, side):
    F = ec.foot_frame(side)
    OLD["foot"](Swollen(p, thick(F, FOOT)), side)


def toe(p, side):
    F = ec.foot_frame(side)
    OLD["toe"](Swollen(p, thick(F, FOOT)), side)


def waist(p):
    OLD["waist"](Swollen(p, thick(T(0, 0, 0.0100), 1.55)))


def neck(p):
    OLD["neck"](Swollen(p, thick(T(0, 0, -0.0200), 1.38)))


def pelvis(p):
    OLD["pelvis"](Swollen(p, thick(T(0, 0, 0.0060), 1.07)))


# ======================================================================================
# O que é só dele
# ======================================================================================
def core(p):
    """O peito rebentado: as chapas viradas para fora, a singularidade lá dentro e as veias a sair dela."""
    m = facing(TRUNK.point(-90, CORE.y, 0.0060), TRUNK.normal(-90, CORE.y))
    R, r_ = m.to_3x3(), CORE_R
    dice = random.Random(12)
    lathe(p, "rubber", m @ FLAT, [(r_ * 1.10, 0.0120), (r_ * 0.98, 0.0040), (r_ * 0.62, -0.0200), (0.0, -0.0260)], 36)
    for k in range(13):                                 # a couraça aberta em pétalas tortas
        a = math.tau * (k + dice.uniform(-0.2, 0.2)) / 13
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        ln, wide, up = r_ * dice.uniform(0.70, 1.25), r_ * dice.uniform(0.26, 0.34), dice.uniform(0.60, 1.00)
        tip = d * (r_ * 1.02 + ln * 0.62) + Vector((0, 0, ln * up))
        root = [d * r_ * 0.96 + side * w * wide + Vector((0, 0, z)) for w in (-1, 1) for z in (0.0040, 0.0160)]
        gem(p, "trim" if k % 3 == 0 else "shell", m, root + [tip, d * (r_ * 1.05 + ln * 0.30) + side * wide * 0.5 + Vector((0, 0, ln * up * 0.40))], 0.0)
    mring(p, "glow", sub(m, 0, 0, 0.0100) @ FLAT, r_ * 0.94, 0.0070, 40, 8)
    bn.ball(p, "hazard", at(m, 0, 0, 0.0260), r_ * 0.50, 22)
    for tilt, turn, wide, thin in ((66, -24, 0.80, 0.0056), (72, 40, 0.98, 0.0034)):
        mring(p, "glow", sub(m, 0, 0, 0.0280) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(tilt), 4, "X") @ FLAT, r_ * wide, thin, 40, 8)
    for s in (-1, 1):
        for k, (a, b) in enumerate((((0.0980, 1.6440), (0.2480, 1.7120)), ((0.1080, 1.5960), (0.2560, 1.6060)), ((0.0480, 1.6900), (0.1080, 1.7420)))):
            vein(p, chest, (s * a[0], a[1]), (s * b[0], b[1]), 2 * k + (s > 0) + 5)


def horns(p):
    """Os cornos: os mesmos, mais grossos e cheios de espinhos; e os chifres de touro, à frente."""
    for s in (-1, 1):
        pts = [Vector((s * x, y, z)) for x, y, z in ((0.0880, 2.0580, -0.0500), (0.1720, 2.1040, -0.0480), (0.2380, 2.2060, -0.0400), (0.2440, 2.3260, -0.0280), (0.1960, 2.4360, -0.0140), (0.1160, 2.5080, 0.0020))]
        stem(p, "hazard", pts, 0.0430, 0.0024, 14, 0.02)
        for t, a, b in ((0.0, 0, 1), (0.60, 0, 1), (0.40, 1, 2)):
            q, d = pts[a].lerp(pts[b], t), pts[b] - pts[a]
            mring(p, "trim", frame(q, d), 0.0440 - 0.0050 * (a + t), 0.0066, 20, 6)
        for a, b, t, ln in ((1, 2, 0.75, 0.0760), (2, 3, 0.45, 0.0860), (3, 4, 0.10, 0.0760), (3, 4, 0.80, 0.0560)):
            q, d = pts[a].lerp(pts[b], t), (pts[b] - pts[a]).normalized()
            away = (q - MOON).normalized()
            fang(p, "hazard", q + away * 0.0160, away + d * 0.9, ln, 0.0170, Z, 0.8)
        inner = [q + (MOON + Vector((0, 0.02, 0)) - q).normalized() * (0.0380 - 0.0070 * i) for i, q in enumerate(pts[1:], 1)]
        stem(p, "glow", inner, 0.0050, 0.0010, 6, 0.02)
        bull = [Vector((s * x, y, z)) for x, y, z in ((0.0980, 2.0200, -0.0840), (0.1720, 2.0180, -0.1300), (0.2060, 2.0640, -0.2060), (0.1820, 2.1500, -0.2680))]
        stem(p, "hazard", bull, 0.0270, 0.0016, 12, 0.02)
        mring(p, "trim", frame(bull[0].lerp(bull[1], 0.25), bull[1] - bull[0]), 0.0280, 0.0056, 18, 6)


def black_moon(p):
    """A lua de sangue: um disco negro rachado em brasa, com a coroa de espigões."""
    m = facing(MOON + Vector((0, 0.0300, 0)), (0, 0.10, -1))
    r_ = 0.1080
    lathe(p, "hazard", m @ FLAT, [(0.0, -0.0240), (r_ * 0.6, -0.0190), (r_ * 0.94, -0.0080), (r_, 0.0), (r_ * 0.94, 0.0080), (r_ * 0.6, 0.0190), (0.0, 0.0240)], 44)
    mring(p, "glow", m @ FLAT, r_ * 1.05, 0.0120, 48, 8)
    face = lambda x, y, h: at(m, x, y, 0.0200 * (1 - ((x * x + y * y) / (r_ * r_)) ** 1.4) + h)
    dice = random.Random(21)
    for k in range(6):
        a = math.tau * k / 6 + dice.uniform(-0.3, 0.3)
        fissure(p, face, broken_line((math.cos(a) * r_ * 0.92, math.sin(a) * r_ * 0.92), (math.cos(a + 0.6) * r_ * 0.16, math.sin(a + 0.6) * r_ * 0.16), dice, 0.0120, 6), 0.0050, 0.0008, 0.0040)
    for k in range(18):
        a = math.tau * k / 18
        d = Vector((math.cos(a), math.sin(a), 0))
        ln = (0.0820 if k % 3 == 0 else 0.0480) * (0.55 if 200 < math.degrees(a) < 340 else 1.0)
        fang(p, "trim" if k % 3 == 0 else "glow", at(m, *(d * r_ * 1.12)), m.to_3x3() @ d, ln, 0.0120, m.to_3x3() @ Z, 0.6)


# As lâminas em foice à volta do sol negro: (graus a partir do cimo, distância ao meio, comprimento, largura, torção)
SHARDS = ((17, 0.4000, 0.5600, 0.1500, 4), (45, 0.4400, 0.5900, 0.1600, -6), (73, 0.4500, 0.5400, 0.1550, 8), (101, 0.4300, 0.4600, 0.1400, -5), (128, 0.4000, 0.3700, 0.1200, 10))


def floating(p, k, side):
    """Uma lâmina em foice: larga ao meio, curva, com o gume aceso."""
    _deg, _far, ln, wide, _twist = SHARDS[k]
    m = ec.shard_frame(k, side)
    dice = random.Random(40 + k * 3 + (side > 0))
    bend = -side * wide * dice.uniform(0.95, 1.25)

    def ring(t, grow, depth):
        w = (wide / 2) * math.sin(math.pi * min(1.0, 0.16 + 0.84 * t)) ** 0.75 * (1.0 if t < 0.55 else 1 - 0.55 * ((t - 0.55) / 0.45)) + grow + 0.0016
        x = bend * (max(0.0, t) ** 1.9 - 0.30 * t)
        d = depth * min(1.0, w / 0.05)
        ridge = -side * 0.30 * w
        return [Vector((x + q, t * ln - 0.04 * ln, z)) for q, z in ((-w, 0.0016), (ridge, d), (w, 0.0016), (w, -0.0016), (ridge, -d), (-w, -0.0016))]
    steps = [i / 9 for i in range(10)]
    loft(p, "hazard", m, [ring(t, 0.0, 0.0260) for t in steps])
    loft(p, "glow", m, [ring(lerp(-0.01, 1.02, t), 0.0056, 0.0018) for t in steps])
    for t in (0.34, 0.56):                              # as farpas, do lado de fora da curva
        x = bend * (t ** 1.9 - 0.30 * t) + side * wide * 0.40
        gem(p, "hazard", m, [(x, t * ln - 0.035, 0.0), (x, t * ln + 0.035, 0.0), (x + side * wide * 0.42, t * ln + 0.055, 0.0), (x, t * ln, 0.0100), (x, t * ln, -0.0100)], 0.0)


def light_ring(p):
    """O sol negro: um disco grande atrás da cabeça, com a coroa em brasa."""
    m = facing(WHEEL, (0, 0, -1))
    r_ = 0.2900
    lathe(p, "hazard", m @ FLAT, [(0.0, -0.0160), (r_ * 0.80, -0.0140), (r_, -0.0020), (r_, 0.0040), (r_ * 0.80, 0.0140), (r_ * 0.30, 0.0060), (0.0, 0.0060)], 60)
    mring(p, "glow", m @ FLAT, r_ * 1.02, 0.0110, 64, 8)
    mring(p, "trim", m @ FLAT, r_ * 1.20, 0.0070, 64, 6)
    back = lambda x, y, h: at(m, x, y, -0.0154 + 0.0020 * ((x * x + y * y) / (r_ * r_)) - h)
    for k in range(7):
        a = math.tau * k / 7 + 0.3
        vein(p, back, (math.cos(a) * r_ * 0.92, math.sin(a) * r_ * 0.92), (math.cos(a + 0.35) * r_ * 0.24, math.sin(a + 0.35) * r_ * 0.24), 50 + k, 0.0120, 0.0260)
    for k in range(30):                                 # as chamas entre o disco e o aro
        a = math.tau * k / 30
        d, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        ln = r_ * (0.30 if k % 2 else 0.46)
        gem(p, "glow" if k % 2 else "trim", m, [d * r_ * 1.02 + side * w * r_ * 0.070 + Vector((0, 0, z)) for w in (-1, 1) for z in (-0.0040, 0.0040)] + [d * (r_ * 1.02 + ln) + side * r_ * 0.10], 0.0)


def cape(p):
    """A capa: cinco tiras de sangue, queimadas nas pontas."""
    top = 1.7450
    strips = ((0.00, 0.19, 0.7200), (0.20, 0.39, 0.3400), (0.40, 0.60, 0.1700), (0.61, 0.80, 0.3000), (0.81, 1.00, 0.6400))

    def cloth(s, t, tail, q, lift):
        y = lerp(top, tail + 0.2600 * abs(2 * q - 1) ** 1.5, t)
        wide = (top - y) / (top - 0.17)
        half = lerp(0.3400, 0.5200, max(0.0, wide) ** 0.8)
        u = 2 * s - 1
        fold = 0.0280 * math.sin(math.pi * 5.0 * s + 0.6) * (0.20 + 0.80 * wide)
        return Vector((u * half, y - 0.0300 * u * u, 0.2200 - 0.0900 * u * u + 0.1700 * wide ** 1.3 + fold + lift))
    for s0, s1, tail in strips:
        f = lambda q, t, lift, s0=s0, s1=s1, tail=tail: cloth(lerp(s0, s1, q), t, tail, q, lift)
        skin(p, "label", ID, lambda q, t: f(q, t, 0.0060), (0, 0, 1), 0.0040, 0.0006, 16, 14)
        skin(p, "rust", ID, lambda q, t: f(q, t, 0.0), (0, 0, -1), 0.0030, 0.0006, 16, 14)
        hose(p, [f(k / 24, 1.0, 0.0034) for k in range(25)], 0.0046, "glow", 5, 0.05)
    big = lambda x, y, h: cloth(0.5 + x / 0.92, (top - 1.2100 - y) / (top - 0.1700), 0.1700, 0.5, 0.0070 + h)      # o eclipse, na tira do meio
    for r0, r1, role in ((0.0780, 0.0900, "trim"), (0.0640, 0.0710, "glow")):
        skin(p, role, ID, lambda a, b, r0=r0, r1=r1: big(lerp(r0, r1, b) * math.cos(math.tau * a), lerp(r0, r1, b) * math.sin(math.tau * a), 0.0), (0, 0, 1), 0.0030, 0.0006, 40, 1)
    for s in (-1, 1):                                   # presa aos ombros por duas luas
        moon(p, "trim", facing(Vector((s * 0.3100, 1.7260, 0.1540)), (s * 0.3, 0.2, 1)), 0.0500, 0.0180, turn=90)


def crest(_p):
    """Nas costas já tem o sol negro: a capa dele não leva coroa."""


def keys(p):
    """O cadeado do MAGNUS, partido, ao fim de quatro elos: já não o prende."""
    c = Vector((-0.0980, 1.1480, -0.1240))
    for k in range(4):
        mring(p, "metal", frame(c + Vector((0, -0.0230 * k, -0.0030 * k)), X if k % 2 else Z), 0.0150, 0.0036, 18, 6)
    m = facing(c + Vector((0, -0.1440, -0.0160)), (0, 0, -1))
    moon(p, "trim", m, 0.0400, 0.0240, turn=90)
    bn.ball(p, "glow", at(m, 0, -0.0060, 0.0080), 0.0090, 10)
    stem(p, "metal", [at(m, *q) for q in ((-0.0240, 0.0180, 0), (-0.0250, 0.0440, 0), (-0.0120, 0.0620, 0), (0.0080, 0.0600, 0))], 0.0060, 0.0060, 8)
    stem(p, "metal", [at(m, *q) for q in ((0.0260, 0.0140, 0), (0.0340, 0.0300, 0), (0.0330, 0.0420, 0))], 0.0060, 0.0010, 8)


# ======================================================================================
# A Foice do Eclipse
# ======================================================================================
PARTS = ((0.1040, 0.1900), (0.0980, 0.1800), (0.0920, 0.1700), (0.0, 0.0), (0.0, 0.0))       # o cabo enrolado; e as duas da lâmina
OUTLINE, _v = [], ec.SWORD_V
for _w, _l in PARTS[:3]:
    OUTLINE.append((_v, _w, _l))
    _v -= _l + ec.FISSURE
NECK_V = _v                                             # onde a lâmina se prende ao cabo
CENTRE, ROUND = Vector((0, NECK_V + 0.4200, 0.1300)), 0.5600             # o arco da foice, no plano v-w do antebraço (w fica para baixo com ela em riste)
ARCS = ((-40.0, 16.0), (18.5, 84.0))                    # os graus de cada metade
TIP_V = NECK_V - 0.2700
BLADES = ((-58, -0.2050), (62, -0.1900), (178, -0.2150), (-122, -0.1750), (118, -0.2000))


def arc_point(deg, off=0.0, u=0.0):
    a = math.radians(deg)
    return CENTRE + Vector((u, -math.cos(a) * (ROUND + off), math.sin(a) * (ROUND + off)))


def blade_done(k):
    if k < 3:
        v0, _w, ln = OUTLINE[k]
        return T(0, v0 - ln / 2, 0) @ Matrix.Rotation(math.radians(90) + ec.TWIST * (ec.SWORD_V - v0 + ln / 2), 4, "Y")
    a0, a1 = ARCS[k - 3]
    mid = (a0 + a1) / 2
    y = (arc_point(mid - 1) - arc_point(mid + 1)).normalized()             # Y para o lado do calcanhar
    m = Matrix((y.cross(X), y, X)).transposed().to_4x4()
    m.translation = arc_point(mid)
    return m


def blade_rest(k):
    a, v = BLADES[k]
    q, n = ec.FORE.point(a, v, 0.0760), ec.FORE.normal(a, v)
    return frame(q, Y, n) @ Matrix.Scale(0.62 if k < 3 else 0.52, 4)


def blade_piece(p, k):
    if k < 3:
        OLD["blade_piece"](p, k)
        return
    here = ec.MOVED[0] @ blade_done(k).inverted()
    a0, a1 = ARCS[k - 3]
    whole = (ARCS[0][0], ARCS[1][1])

    def ring(deg, grow, thickness):
        """O corte da foice: o gume por dentro da curva, as costas grossas por fora."""
        t = (deg - whole[0]) / (whole[1] - whole[0])
        w = 0.0860 * math.sin(math.pi * min(1.0, max(0.0, t)) ** 0.72) ** 0.80 + 0.0020 + grow
        d = thickness * min(1.0, w / 0.045)
        return [arc_point(deg, off, u) for off, u in ((-w, 0.0014), (w * 0.30, d), (w, d * 0.45), (w, -d * 0.45), (w * 0.30, -d), (-w, -0.0014))]
    steps = [lerp(a0, a1, i / 9) for i in range(10)]
    loft(p, "hazard", here, [ring(a, 0.0, 0.0240) for a in steps])
    loft(p, "glow", here, [ring(a, 0.0060, 0.0016) for a in steps])
    if k == 3:                                          # o colar da lâmina e a ponta de lança por cima dele
        for v, r_ in ((NECK_V + 0.0100, 0.0420), (NECK_V - 0.0500, 0.0360)):
            mring(p, "trim", here @ T(0, v, 0), r_, 0.0080, 22, 6)
        gem(p, "trim", here, [(x, NECK_V - 0.0700, z) for x, z in ((0.0200, 0), (-0.0200, 0), (0, 0.0460), (0, -0.0460))] + [(0, TIP_V, 0), (0, NECK_V - 0.0200, 0.0260), (0, NECK_V - 0.0200, -0.0260)], 0.0)
        for deg in (-14, 6):                            # os dentes das costas
            q, d = arc_point(deg, 0.0600), (arc_point(deg, 1.0) - arc_point(deg)).normalized()
            fang(p, "hazard", here @ q, here.to_3x3() @ (d + Vector((0, 0.35, 0))), 0.0900, 0.0200, here.to_3x3() @ X, 0.5)


def preview_face(p):
    """Só para os renders: os mesmos olhos, mais abertos."""
    for s in (-1, 1):
        def f(a, b, s=s):
            x = lerp(0.0110, 0.0930, a)
            lo, hi = ec.lower(x) + 0.0030, ec.upper(x) - 0.0024
            t = 0.5 + (b - 0.5) * (1 - 0.80 * a ** 1.8) * min(1.0, 0.35 + a * 6)
            return ec.front(s * x, lerp(lo, hi, t), 0.0048)
        skin(p, "eye", ID, f, (0, 0, -1), 0.0030, 0.0004, 12, 2)


CHANGED = ("SHOULDER", "ELBOW", "WRIST", "HELD", "HAND", "TRUNK", "CORE_R", "SHARDS", "PARTS", "OUTLINE", "TIP_V", "BLADES", "TOE_HINGE", "chest", "upper_arm", "block", "cuff", "shoulder", "thigh", "shin", "foot", "toe",
           "waist", "neck", "pelvis", "core", "horns", "black_moon", "floating", "light_ring", "cape", "crest", "keys", "blade_done", "blade_rest", "blade_piece", "preview_face")


@contextmanager
def dressed():
    """O ECLIPSE com as peças e as medidas desta versão no lugar das de antes."""
    saved = {name: getattr(ec, name) for name in CHANGED}
    for name in CHANGED:
        setattr(ec, name, globals()[name])
    try:
        yield ec
    finally:
        for name, value in saved.items():
            setattr(ec, name, value)


def build_body(model, face_role="face"):
    with dressed():
        OLD["build_body"](model, face_role)


def bones():
    with dressed():
        return OLD["bones"]()


def arm_motion(t, side=1, pose="solta", fire=0.0):
    with dressed():
        return OLD["arm_motion"](t, side, pose, fire)


def acao(outdir):
    with dressed():
        ec.acao(outdir, sys.modules[__name__])


# Em guarda: a foice em baixo, com a lâmina virada para fora.
GUARD = {"braco.R": Vector((0.50, -0.86, 0.02)), "antebraco.R": Vector((0.10, -0.92, -0.38)), "roll": -96.0, "look": (0.17, 1.27, 0.0), "dist": 9.9}


COMMANDS = {"acao": acao}
ARM_FAR = 16.0
CLOSE_UPS = tuple((name, (q[0] * (1.10 if name in ("ombro", "garra", "maod") else 1.0), *q[1:]), d, dist * 1.06) for name, q, d, dist in ec.CLOSE_UPS)

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
