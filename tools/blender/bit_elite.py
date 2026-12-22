"""BIT DE ELITE: o mesmo estudante, depois de o HÉLIO lhe ensinar o RAIO DE ELITE.

    python3 tools/blender/bit_elite.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

É o BIT da equipa Raio Solar, a versão da história difícil. O mesmo esqueleto e a mesma cabeça pequena do BIT novo
(bit_estudante.py), de blusão azul-petróleo com néon dourado, ouro e marfim. Não traz coroa nenhuma. Coisas só dele:

- o núcleo virou o sol da equipa, com os raios de néon a correr pelo blusão; o sol volta nas ombreiras, na fivela e nos
  joelhos;
- as asas de luz: das duas turbinas da mochila saem braços de ouro, e à volta deles flutuam sete lâminas acesas de cada
  lado, que se abrem com a ultimate; ao meio das costas roda um sol;
- o escudo-transferidor: um círculo de luz com a escala dos ângulos, a flutuar por fora do braço esquerdo;
- asinhas de luz nos auscultadores e nos tornozelos; as abas compridas do blusão, em cauda de cometa;
- à cintura, preso por uma corrente, o chip do ECLIPSE que lhe sabotou o canhão;
- o Canhão de Elite: quatro bobinas em vez de três, e a boca abre-se num sol de oito aletas.
"""
import math
import sys
from contextlib import contextmanager
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import bit_estudante as be  # noqa: E402
import broto_novo as br  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from batida_novo import facing  # noqa: E402
from bigorna_novo import mtube  # noqa: E402
from bit_estudante import (ANKLE, ARM_FROM, ARM_PIECES, CORE, ELBOW, FACE_H, FACE_W, FACE_Y, HAND, HIDE, HIP, ID, KNEE, LN,  # noqa: E402,F401
                           SHOULDER, SHOW, SLEEVE, TRUNK, UPPER, WRIST, X, Y, Z, chest, loft)
from bit_novo import S, T, hose, limb  # noqa: E402
from broto_novo import lerp, stem  # noqa: E402
from eclipse_novo import plate  # noqa: E402
from faisca_novo import gem  # noqa: E402
from helio_novo import FLAT, rays, sun  # noqa: E402
from magnus_novo import hoop, slab  # noqa: E402
from mech_kit import at, frame, lathe, mring, sub  # noqa: E402

NAME = "BIT_ELITE"
HEIGHT = 2.46                                          # (com as asas; a cabeça acaba onde acaba a do BIT)
PALETTE = {
    "shell": "f8f0df", "trim": "d59b2b", "dark": "1b1c25", "metal": "d3cfc6", "rubber": "0e0e13", "screen": "05060a",
    "glow": "ffd23e", "team": "72ddc6", "hazard": "ffb52a", "label": "132c38", "rust": "1b5663",
}
FINISH = {"metal": (0.26, 0.94), "shell": (0.28, 0.0), "trim": (0.24, 0.92), "hazard": (0.26, 0.30), "label": (0.50, 0.05), "rust": (0.36, 0.15), "dark": (0.46, 0.20), "rubber": (0.80, 0.0)}


def finish(mats):
    """Nos renders: néon dourado."""
    bsdf = mats["glow"].node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.30, 0.19, 0.0, 1)
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.60, 0.0, 1)
    bsdf.inputs["Emission Strength"].default_value = 0.92


OLD = {name: getattr(be, name) for name in ("goggles", "ear", "head", "torso", "core", "straps", "backpack", "jet", "shoulder", "upper_arm", "forearm", "pelvis", "pouch", "socket", "thigh", "knee", "foot", "toe",
                                            "arm_motion", "build_body")}


class Dyed:
    """Uma peça com os papéis de cor trocados."""

    def __init__(self, p, **swap):
        self.p, self.swap = p, swap

    def add(self, role, bm, matrix):
        self.p.add(self.swap.get(role, role), bm, matrix)


def plain(p):
    """A peça sem as trocas."""
    while isinstance(p, Dyed):
        p = p.p
    return p


# ======================================================================================
# Lâminas de luz
# ======================================================================================
LEAF = ((-0.34, 0.0), (-0.74, 0.08), (-1.0, 0.66), (-0.70, 0.86), (0.30, 1.0), (0.86, 0.70), (1.0, 0.24), (0.62, 0.0))


def blade(p, m, length, width, flip=1):
    """Uma lâmina de luz (`m`: Y ao comprido, Z para a face): o gume de néon e, por dentro, o ouro em aresta."""
    w = width / 2 * flip
    gem(p, "glow", m, [(x * w, y * length, z) for x, y in LEAF for z in (-0.0016, 0.0016)], 0.0)
    inner = [(x * w * 0.64, lerp(0.07, 0.84, y) * length) for x, y in LEAF]
    gem(p, "trim", m, [(x, y, z) for x, y in inner for z in (-0.0026, 0.0026)] + [(0.0, lerp(0.07, 0.84, y) * length, z) for y in (0.10, 0.62) for z in (-0.0074, 0.0074)], 0.0)
    gem(p, "glow", m, [(x, y * length, z) for y, h in ((0.12, 0.0080), (0.56, 0.0086)) for x in (-0.0022, 0.0022) for z in (-h, h)] + [(0.0, 0.74 * length, z) for z in (-0.0040, 0.0040)], 0.0)


# ---- as asas ----
ROOT = Vector((0.2300, 1.5900, 0.2700))                 # onde o braço da asa sai da turbina
SWEEP = 24.0                                            # graus a que a asa foge para trás
ELBOW_W, TIP_W = Vector((0.1500, 0.1500)), Vector((0.3300, 0.2300))          # as juntas, no plano da asa
# As lâminas: (onde nascem, da raiz à ponta, ângulo em repouso, ângulo abertas, comprimento); 0 graus = para cima.
BLADES = ((1.00, 78, 36, 0.520), (0.88, 92, 54, 0.560), (0.75, 106, 72, 0.560), (0.61, 120, 90, 0.520), (0.47, 134, 108, 0.450), (0.33, 148, 126, 0.360), (0.18, 162, 144, 0.270))
OPEN = 0.0                                              # 0 = em repouso, 1 = abertas


def wing_plane(side):
    """O plano da asa: X para fora, Y para cima."""
    b = math.radians(SWEEP)
    x, y = Vector((side * math.cos(b), 0, math.sin(b))), Vector((0, 1, 0))
    m = Matrix((x, y, Vector((side * math.sin(b), 0, -math.cos(b))))).transposed().to_4x4()
    m.translation = Vector((side * ROOT.x, ROOT.y, ROOT.z))
    return m


def along(t):
    """Um ponto do braço da asa, da raiz (0) à ponta (1)."""
    return Vector((0.0, 0.0)).lerp(ELBOW_W, t / 0.45) if t < 0.45 else ELBOW_W.lerp(TIP_W, (t - 0.45) / 0.55)


def blade_frame(k, side, wide=None):
    """Onde está a lâmina `k`: Y ao comprido, a flutuar a três dedos do braço."""
    t, rest, spread, _ln = BLADES[k]
    q = along(t)
    return wing_plane(side) @ T(q.x, q.y, 0.0060 * (k % 2) - 0.0030) @ Matrix.Rotation(math.radians(-lerp(rest, spread, OPEN if wide is None else wide)), 4, "Z") @ T(0, 0.0420, 0)


def wing_blade(p, k, side):
    blade(p, blade_frame(k, side), BLADES[k][3], 0.0860 - 0.0040 * k, side)


def wing_arm(p, side):
    """O braço da asa: dois ossos de ouro com o néon, e as juntas em sol."""
    M = wing_plane(side)
    q = lambda v, w=0.0: at(M, v.x, v.y, w)
    zero = Vector((0.0, 0.0))
    stem(p, "metal", [Vector((side * 0.1960, 1.5700, 0.2480)), Vector((side * 0.2140, 1.5840, 0.2620)), q(zero)], 0.0200, 0.0180, 14)
    for a, b, r_ in ((zero, ELBOW_W, 0.0200), (ELBOW_W, TIP_W, 0.0160)):
        d = b - a
        m = M @ T(a.x, a.y, 0) @ Matrix.Rotation(-math.atan2(d.x, d.y), 4, "Z")
        gem(p, "trim", m, [(x * w, v * d.length, z) for v, w, h in ((0.04, r_ * 0.8, r_ * 0.8), (0.45, r_ * 1.35, r_ * 1.1), (0.96, r_ * 0.7, r_ * 0.7)) for x, z in ((-1, -h * 0.5), (-1, h * 0.5), (1, -h * 0.5), (1, h * 0.5), (0, -h), (0, h))], 0.0026)
        for z in (-1, 1):
            hose(p, [at(m, 0, v * d.length, z * r_ * h) for v, h in ((0.14, 0.94), (0.45, 1.12), (0.84, 0.84))], 0.0026, "glow", 6)
    for v, r_ in ((zero, 0.0300), (ELBOW_W, 0.0280), (TIP_W, 0.0210)):
        mtube(p, "dark", M @ T(v.x, v.y, 0) @ FLAT, r_, 0.0500, 26, bevel=0.004)
        for z in (-1, 1):
            sun(p, M @ T(v.x, v.y, 0.0250 * z) @ (ID if z > 0 else Matrix.Rotation(math.pi, 4, "Y")), r_ * 0.58, 10, 0.60, 0.36, depth=0.0050)


# ======================================================================================
# Cabeça
# ======================================================================================
def goggles(p):
    """Os óculos da mota, em ouro."""
    OLD["goggles"](Dyed(p, dark="trim", metal="shell"))


def ear(p, s):
    """O auscultador, com três asinhas de luz deitadas para trás."""
    OLD["ear"](p, s)
    c = Vector((s * be.EAR.x, be.EAR.y, be.EAR.z))
    for k in range(3):
        d = Vector((s * 0.20, 0.56 - 0.34 * k, 0.96)).normalized()
        blade(p, frame(c + Vector((s * 0.0120, 0.0180 - 0.0170 * k, 0.0200)), d, (s, 0, -0.2)), 0.1420 - 0.0260 * k, 0.0320 - 0.0030 * k, s)


def head(p, face_role="face"):
    OLD["head"](p, face_role)
    spine = [be.SKULL.point(90, y, 0.0110) for y in (1.9860, 1.9500, 1.9000, 1.8500)]
    hose(p, spine, 0.0026, "glow", 6)


# ======================================================================================
# Tronco
# ======================================================================================
def torso(p):
    OLD["torso"](Dyed(p, trim="rust", rust="label", shell="trim"))
    # Os raios de néon, do sol do peito para o blusão fora.
    for s in (-1, 1):
        for deg, far in ((-16, 0.1960), (4, 0.2160), (24, 0.2260), (44, 0.1900)):
            a = math.radians(deg)
            way = [(math.cos(a) * r_, CORE + math.sin(a) * r_) for r_ in (lerp(0.1040, far, k / 5) for k in range(6))]
            if deg in (4, 24):                          # (o emblema e o número ficam no meio destes)
                way = [q for q in way if not 0.0900 < q[0] < 0.1750]
            if len(way) > 2:
                hose(p, [chest(s * x, y, 0.0126) for x, y in way], 0.0026, "glow", 6)
        hose(p, [TRUNK.point(d if s > 0 else 180 - d, y, 0.0128) for d, y in ((-50, 1.6240), (-30, 1.5860), (-14, 1.5280), (-4, 1.4480))], 0.0024, "glow", 6)


def core(p):
    """O sol da equipa, com o núcleo do BIT ao meio."""
    p = plain(p)
    m = facing(TRUNK.point(-90, CORE, 0.0140), TRUNK.normal(-90, CORE))
    mtube(p, "dark", sub(m, 0, 0, -0.0120) @ FLAT, 0.0540, 0.0260, 40, bevel=0.003)
    sun(p, sub(m, 0, 0, 0.0020), 0.0460, 16, 0.74, 0.44, depth=0.0110)
    rays(p, "trim", sub(m, 0, 0, 0.0150), 0.0150, 0.0300, 0.0240, 8, 13.0, 0.0040)


def straps(p):
    OLD["straps"](Dyed(p, metal="trim", hazard="trim"))


TAIL = ((1.2380, 0.0660, 0.1060, 0.1240), (1.1500, 0.0780, 0.1420, 0.1300), (1.0400, 0.0960, 0.1720, 0.1200), (0.9200, 0.1180, 0.1940, 0.0960), (0.8000, 0.1400, 0.2080, 0.0620), (0.6900, 0.1600, 0.2160, 0.0060))


def tails(p):
    """As abas do blusão: uma cauda de cometa de cada lado, debruada a néon. (altura, x, z e largura de cada corte)"""
    for s in (-1, 1):
        out = Vector((s * 0.34, 0, 1)).normalized()     # para onde olha
        wide = Vector((s * out.z, 0, -abs(out.x)))      # ao largo
        rows = lambda grow, lift, thick, ridge: [
            [Vector((s * x, y, z)) + wide * (u * (w / 2 + grow)) + out * (lift + h + ridge * (1 - abs(u)) + 0.0160 * (abs(u) ** 2) * -1) for u, h in ((-1, 0.0), (-0.5, thick), (0, thick), (0.5, thick), (1, 0.0), (0.5, -thick), (0, -thick), (-0.5, -thick))]
            for y, x, z, w in TAIL]
        loft(p, "glow", ID, rows(0.0040, 0.0, 0.0012, 0.0180))
        loft(p, "rust", ID, rows(-0.0010, 0.0, 0.0050, 0.0180))
        hose(p, [Vector((s * x, y, z)) + out * 0.0250 for y, x, z, _w in TAIL[1:5]], 0.0032, "trim", 6)
        hose(p, [Vector((s * x, y, z)) + out * 0.0110 for y, x, z, _w in TAIL[1:5]], 0.0032, "glow", 6)


# ======================================================================================
# Costas
# ======================================================================================
def nothing(*_args):
    """O que o de elite não leva."""


def backpack(p):
    OLD["backpack"](Dyed(p, trim="rust", hazard="trim", metal="trim"))


def jet(p, s):
    p = plain(p)
    OLD["jet"](Dyed(p, metal="trim"), s)
    m = be.jet_frame(s)
    mring(p, "glow", sub(m, 0, 0.0420, 0), 0.0505, 0.0026, 36, 6)


def fan_mid(p):
    """O sol das costas: no jogo anda à roda."""
    m = facing(be.FAN + Vector((0, 0, 0.0040)), (0, 0.06, 1))
    br.gear(p, "trim", m @ FLAT, 0.0440, 20, 0.0100)
    sun(p, sub(m, 0, 0, 0.0060), 0.0250, 12, 0.90, 0.50, depth=0.0080)


# ======================================================================================
# Ombros, braços e o escudo-transferidor
# ======================================================================================
def shoulder(p, side):
    """A ombreira: por cima da manga, uma chapa de marfim em escudo, debruada a ouro, com o sol da equipa."""
    OLD["shoulder"](Dyed(p, hazard="glow"), side)
    M = T(SHOULDER.x * side, SHOULDER.y, SHOULDER.z) @ (ID if side > 0 else S)
    f = lambda x, y, h: M @ SLEEVE.point(-16 + x * 570, y, h + 0.0050)
    plate(p, f, [(-0.0720, 0.0720), (0.0720, 0.0720), (0.0980, 0.0140), (0.0640, -0.0520), (0.0, -0.0960), (-0.0640, -0.0520), (-0.0980, 0.0140)], 0.0170, 0.0070, 0.0130, cuts=6)
    m = M @ facing(SLEEVE.point(-16, 0.0040, 0.0250), SLEEVE.normal(-16, 0.0040))
    sun(p, m, 0.0270, 14, 0.80, 0.46, depth=0.0080)
    for u in (-1, 1):                                   # os frisos de néon
        hose(p, [f(u * x, y, 0.0125) for x, y in ((0.0620, 0.0500), (0.0780, 0.0100), (0.0520, -0.0420))], 0.0022, "glow", 6)


def upper_arm(p, side):
    OLD["upper_arm"](Dyed(p, rust="label"), side)
    F = limb(SHOULDER, ELBOW, side)
    hoop(p, "trim", F, UPPER, -0.1620, -0.1220, 0.0030, 0.0140, 0.0040, 40)
    hoop(p, "glow", F, UPPER, -0.1460, -0.1380, 0.0046, 0.0100, 0.0014, 40)


SHIELD = (0.1060, -0.1700, 0.0060)                      # o meio do escudo, no referencial do antebraço esquerdo


def shield_frame():
    F = limb(ELBOW, WRIST, -1)
    return F @ facing(SHIELD, (1, 0.05, -0.22))


def shield(p):
    """O escudo-transferidor: dois aros de luz, a escala dos ângulos e doze pontas de sol, sem nada que os segure."""
    m = shield_frame()
    for r_, thin in ((0.1560, 0.0042), (0.1240, 0.0024), (0.0520, 0.0024)):
        mring(p, "glow", m @ FLAT, r_, thin, 60, 8)
    for k in range(36):
        long_ = k % 3 == 0
        slab(p, "glow", m @ Matrix.Rotation(math.tau * k / 36, 4, "Z") @ T(0, 0.1400 - (0.0 if long_ else -0.0050), 0), (0.0034 if long_ else 0.0022, 0.0280 if long_ else 0.0160, 0.0030), 0.0006)
    for k in range(12):
        q = m @ Matrix.Rotation(math.tau * (k + 0.5) / 12, 4, "Z") @ T(0, 0.1700, 0)
        far = 0.0540 if k % 2 else 0.0380
        gem(p, "trim", q, [(-0.0130, 0, 0), (0.0130, 0, 0), (0, far, 0), (0, 0.0060, 0.0050), (0, 0.0060, -0.0050)], 0.0)
    for k in range(4):                                  # os braços da cruz, do aro de dentro ao de fora
        slab(p, "trim", m @ Matrix.Rotation(math.radians(45 + 90 * k), 4, "Z") @ T(0, 0.0880, 0), (0.0050, 0.0660, 0.0040), 0.0014)
    sun(p, sub(m, 0, 0, -0.0010), 0.0210, 12, 0.60, 0.36, depth=0.0070)


# ======================================================================================
# Bacia e pernas
# ======================================================================================
def chip(p):
    """O chip do ECLIPSE: um círculo negro com um aro claro, preso ao cinto por uma corrente."""
    c = Vector((-0.0820, 1.0660, -0.1080))
    for k in range(5):
        mring(p, "trim", frame(c + Vector((-0.0010 * k, -0.0150 * k, -0.0030 * k)), X if k % 2 else Z), 0.0100, 0.0024, 16, 6)
    m = facing(c + Vector((-0.0060, -0.1020, -0.0160)), (-0.3, 0, -1))
    lathe(p, "rubber", m @ FLAT, [(0.0270, -0.0050), (0.0280, 0.0), (0.0270, 0.0050), (0.0, 0.0056)], 32, cap_bottom=True)
    mring(p, "metal", sub(m, 0, 0, 0.0050) @ FLAT, 0.0190, 0.0026, 30, 6)
    for k in range(8):
        slab(p, "trim", m @ Matrix.Rotation(math.tau * k / 8, 4, "Z") @ T(0, 0.0290, 0), (0.0050, 0.0080, 0.0050), 0.0010)


def belongings(p):
    OLD["pouch"](Dyed(p, metal="trim"))
    chip(p)


def pelvis(p):
    OLD["pelvis"](p)
    sun(p, facing((0, 1.0890, -0.1180), (0, 0, -1)), 0.0180, 12, 0.66, 0.38, depth=0.0060)


def socket(p, s):
    """A anca: o transferidor em ouro, com os raios de um relógio de sol."""
    OLD["socket"](p, s)
    m = facing(Vector((s * (HIP.x + be.DIAL), HIP.y, HIP.z)), (s, 0, 0))
    rays(p, "trim", sub(m, 0, 0, -0.0050), 0.0660, 0.0900, 0.0790, 24, 5.4, 0.0070)
    mring(p, "glow", sub(m, 0, 0, 0.0062) @ FLAT, 0.0440, 0.0018, 36, 6)


def thigh(p, side):
    OLD["thigh"](p, side)


def knee(p, F):
    OLD["knee"](p, F)
    sun(p, F @ facing((0, -0.0090, -0.0770), (0, 0, -1)), 0.0150, 10, 0.70, 0.42, depth=0.0060)


def foot(p, side):
    """As botas: petróleo e ouro, com três asinhas de luz no tornozelo."""
    OLD["foot"](Dyed(p, trim="rust", hazard="trim", rust="label"), side)
    F = be.foot_frame(side)
    R = F.to_3x3()
    for k in range(3):
        d = R @ Vector((0.30, 0.86 - 0.40 * k, 0.80)).normalized()
        blade(p, frame(at(F, 0.0640, 0.0200 - 0.0150 * k, 0.0180), d, R @ X), 0.1700 - 0.0340 * k, 0.0400 - 0.0040 * k, 1)


def toe(p, side):
    OLD["toe"](Dyed(p, trim="rust"), side)


# ======================================================================================
# O modelo inteiro
# ======================================================================================
STAGE_2 = 0.4500
COILS = ((-0.3420, 1.74), (-0.4060, 1.56), (-0.4680, 1.38), (-0.5280, 1.22))
NEST = (-0.1980, -0.2160, -0.2340, -0.2520)
COIL_AT = tuple((0.34 + 0.07 * k, 0.60 + 0.07 * k) for k in range(4))
FINS = 8
TIP_V = -0.7550
CHANGED = ("goggles", "ear", "head", "torso", "core", "straps", "backpack", "jet", "fan_mid", "shoulder", "upper_arm", "pelvis", "belongings", "socket", "thigh", "knee", "foot", "toe",
           "STAGE_2", "COILS", "NEST", "COIL_AT", "FINS", "TIP_V")
WITHOUT = ("plans", "compass", "winglet", "pocket", "sleeve_pocket")


@contextmanager
def dressed():
    """O BIT novo com as peças e as medidas desta versão no lugar das de antes."""
    saved = {name: getattr(be, name) for name in CHANGED + WITHOUT}
    for name in CHANGED:
        setattr(be, name, globals()[name])
    for name in WITHOUT:
        setattr(be, name, nothing)
    try:
        yield be
    finally:
        for name, value in saved.items():
            setattr(be, name, value)


def build_body(model, face_role="face"):
    with dressed():
        OLD["build_body"](model, face_role)
    tails(model.part("abas", "peito"))
    shield(model.part("escudo", "antebraco.L"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        wing_arm(model.part("asa" + sfx, "peito"), side)
        for k in range(len(BLADES)):
            wing_blade(model.part(f"lamina{k}{sfx}", "peito"), k, side)


def bones():
    return be.bones()


def arm_motion(t, side=1, pose="solta", fire=0.0):
    with dressed():
        return OLD["arm_motion"](t, side, pose, fire)


GUARD = {"look": (0.24, 1.13, 0.0), "dist": 7.7, "frame": (1200, 1080)}


def acao(outdir):
    """Em ação, com as asas abertas."""
    global OPEN
    OPEN = 1.0
    try:
        with dressed():
            be.acao(outdir, sys.modules[__name__])
    finally:
        OPEN = 0.0


COMMANDS = {"acao": acao}
ARM_LOOK, ARM_FAR = 1.15, 12.0
CLOSE_UPS = tuple((name, q, d, dist * (1.25 if name == "costas" else 1.0)) for name, q, d, dist in be.CLOSE_UPS)

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
