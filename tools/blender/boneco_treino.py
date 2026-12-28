"""O BONECO da sala de treino da LUTA: um boneco de testes de colisão, feito para levar pancada.

    python3 tools/blender/boneco_treino.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

Tem o esqueleto do BIT (para lhe servirem os mesmos golpes e quedas), mas é um manequim: formas lisas e redondas, amarelo, com
as marcas preto e branco dos ensaios nas têmporas, nos ombros, nas ancas e nos joelhos, réguas nos braços e nas canelas, e um
alvo no peito. A cintura é uma mola de aço, por isso abana e volta. Às costas, a caixa preta que grava as pancadas e o olhal
por onde o penduram no cabide. Na testa, um penso.

Coordenadas do Godot, como no kit: Y para cima, frente em -Z, direita do robô em +X.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import bit_estudante as be  # noqa: E402  (o esqueleto, a mão e o sapato)
import broto_novo as br  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from batida_novo import facing  # noqa: E402
from bigorna_novo import mtube, nut  # noqa: E402
from bit_novo import S, T, bolt, hose, limb  # noqa: E402
from broto_novo import Body, lerp, oval, round_edge, shell, skin, solid  # noqa: E402
from helio_novo import FLAT, ram  # noqa: E402
from magnus_novo import hoop, slab  # noqa: E402
from mech_kit import at, frame, lathe, mring, plane, serial, sub  # noqa: E402

NAME = "BONECO"
HEIGHT = 2.05
PALETTE = {
    "shell": "ffc42a", "trim": "e23f2e", "label": "f6f2e6", "dark": "22242b", "metal": "b9c0c8", "rubber": "101215", "screen": "05070a",
    "glow": "9df1ff", "team": "e23f2e", "hazard": "ff8a2a", "rust": "c98a12",
}
FINISH = {"metal": (0.26, 0.94), "shell": (0.38, 0.0), "trim": (0.42, 0.0), "hazard": (0.40, 0.0), "label": (0.52, 0.0), "rust": (0.60, 0.0), "dark": (0.52, 0.10), "rubber": (0.80, 0.0)}

HIP, KNEE, ANKLE, SHOULDER, ELBOW, WRIST = be.HIP, be.KNEE, be.ANKLE, be.SHOULDER, be.ELBOW, be.WRIST
TOE_OUT, LEG, LN, FORE = be.TOE_OUT, be.LEG, be.LN, be.FORE
TOE_HINGE, hand_rest = be.TOE_HINGE, be.hand_rest
ID = Matrix.Identity(4)
X = Vector((1, 0, 0))


def foot_frame(side):
    return bn.foot_frame(side, LEG)


def finish(mats):
    """Nos renders: a luz azul dos olhos."""
    bsdf = mats["glow"].node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Emission Color"].default_value = (0.35, 0.90, 1.0, 1)
    bsdf.inputs["Emission Strength"].default_value = 1.2


class Paint:
    """Uma peça que troca de cores à passagem, para reaproveitar as do BIT."""

    def __init__(self, p, roles):
        self.p, self.roles = p, roles

    def add(self, role, bm, matrix):
        self.p.add(self.roles.get(role, role), bm, matrix)


class Painted:
    def __init__(self, model, roles):
        self.model, self.roles = model, roles

    def part(self, name, bone):
        return Paint(self.model.part(name, bone), self.roles)


# ======================================================================================
# As marcas dos ensaios
# ======================================================================================
def quadrant(p, m, r_, thick=0.0060, rim=True):
    """O disco dos testes de colisão, em quartos pretos e brancos (`m`: Z para fora)."""
    n = bn._lod(9, 4)
    for k in range(4):
        a0 = math.pi / 2 * k
        arc = [(r_ * math.cos(a0 + math.pi / 2 * i / n), r_ * math.sin(a0 + math.pi / 2 * i / n)) for i in range(n + 1)]
        bn.prism(p, "dark" if k % 2 else "label", m, [(0.0, 0.0)] + arc, thick, 0.0)
    if rim:
        mring(p, "metal", m @ FLAT, r_, thick * 0.62, 34, 8)


def target(p, m, f, sizes):
    """Um alvo assente numa superfície f(x, y): [(raio, cor)], de fora para dentro."""
    for k, (r_, role) in enumerate(sizes):
        g = lambda x, y, r_=r_, k=k: f(x * r_, y * r_, 0.0060 + 0.0016 * k)
        oval(p, role, m, g, (0, 0, -1), round_edge(2.0), 0.0080 if k == 0 else 0.0030, 0.0012, 48 - 4 * k, 4)


def ruler(p, F, body, deg, v0, v1, width=16.0, ticks=9):
    """Uma régua ao comprido de um membro: a fita branca e os riscos, um comprido em cada quatro."""
    c = body.row((v0 + v1) / 2)
    inside = Vector((c[0], (v0 + v1) / 2, c[1]))
    skin(p, "label", F, lambda a, t: body.point(deg + lerp(-width, width, a), lerp(v0, v1, t), 0.0024), inside, 0.0050, 0.0012, 5, 7)
    for k in range(ticks):
        v = lerp(v0, v1, (k + 0.7) / (ticks + 0.4))
        far = width * (0.10 if k % 4 == 0 else 0.45)
        skin(p, "dark", F, lambda a, t, v=v, far=far: body.point(deg + lerp(-width * 0.9, -width * 0.9 + (width * 0.9 - far) * 2, a), v + lerp(-0.0017, 0.0017, t), 0.0032), inside, 0.0020, 0.0003, 3, 1)


def bandage(p, m, size):
    """Um penso (`m`: Z para fora): a fita, a almofada e os furinhos."""
    slab(p, "hazard", m, (size, size * 0.34, 0.0050), 0.0022)
    slab(p, "label", sub(m, 0, 0, 0.0022), (size * 0.34, size * 0.30, 0.0034), 0.0014)
    for s in (-1, 1):
        for y in (-1, 1):
            mtube(p, "rust", sub(m, s * size * 0.34, y * size * 0.07, 0.0026) @ FLAT, size * 0.018, 0.0012, 6)


# ======================================================================================
# Cabeça: um ovo liso com a viseira
# ======================================================================================
SKULL = Body([
    (1.7420, 0, -0.0040, 0.0420, 0.0480, 0.0480), (1.7580, 0, -0.0060, 0.0720, 0.0800, 0.0760), (1.7920, 0, -0.0080, 0.0990, 0.1090, 0.1050),
    (1.8500, 0, -0.0080, 0.1210, 0.1270, 0.1260), (1.9080, 0, -0.0060, 0.1270, 0.1260, 0.1320), (1.9620, 0, -0.0020, 0.1140, 0.1090, 0.1200),
    (1.9980, 0, 0.0020, 0.0840, 0.0780, 0.0900), (2.0190, 0, 0.0040, 0.0480, 0.0440, 0.0520), (2.0260, 0, 0.0040, 0.0200, 0.0180, 0.0220)], 2.25)
FACE_Y, FACE_W, FACE_H = 1.8680, 0.2040, 0.1080
EYE = (0.0430, 1.8700)


def front(x, y, lift=0.0):
    return be.ahead(SKULL, x, y, lift)


class face:
    """As funções do ecrã do BIT com a cabeça e as medidas deste."""
    OWN = {"SKULL": SKULL, "FACE_Y": FACE_Y, "FACE_W": FACE_W, "FACE_H": FACE_H}

    def __enter__(self):
        self.saved = {n: getattr(be, n) for n in (*self.OWN, "face_edge")}
        for n, v in self.OWN.items():
            setattr(be, n, v)
        be.face_edge = lambda a, grow=0.0: (lambda e: (e[0] * (FACE_W / 2 + grow), FACE_Y + e[1] * (FACE_H / 2 + grow)))(round_edge(3.0)(a))

    def __exit__(self, *_):
        for n, v in self.saved.items():
            setattr(be, n, v)


def preview_face(p):
    """Só para os renders: dois olhos redondos (no jogo é o shader)."""
    for s in (-1, 1):
        oval(p, "glow", ID, lambda a, b, s=s: front(s * EYE[0] + a * 0.0150, EYE[1] + b * 0.0190, 0.0058), (0, 0, -1), round_edge(2.0), 0.0030, 0.0006, 26, 3)
    hose(p, [front(0.0130 * u, 1.8350, 0.0062) for u in (-1, 0, 1)], 0.0024, "glow", 8, 0.004)


def head(p, face_role="face"):
    solid(p, "dark", ID, SKULL, lift=-0.0070, nu=44, nv=18)
    with face():
        be.visor(p, face_role)
        be.bezel(p, "dark", [(0.0120, -0.0060), (0.0125, 0.0070), (0.0080, 0.0120), (0.0020, 0.0105), (-0.0010, 0.0030), (-0.0010, -0.0060)])
    if face_role == "face":
        preview_face(p)
    # A casca, em quatro: a testa, o queixo e as duas metades da nuca, com a junta escura entre elas.
    over = lambda d: 1.9360 if abs(d + 90) < 58 else lerp(1.9360, 1.8620, min(1.0, (abs(d + 90) - 58) / 22))
    under = lambda d: 1.8030 if abs(d + 90) < 58 else lerp(1.8030, 1.8580, min(1.0, (abs(d + 90) - 58) / 22))
    shell(p, "shell", ID, SKULL, (-172, -8), (over, 2.0180), 0.0050, 0.0130, 0.0045, 30, 9)
    shell(p, "shell", ID, SKULL, (-172, -8), (1.7560, under), 0.0050, 0.0130, 0.0045, 30, 7)
    for a, b in ((-6, 88.5), (91.5, 186)):
        shell(p, "shell", ID, SKULL, (a, b), (1.7560, 2.0180), 0.0050, 0.0130, 0.0045, 16, 14)
    hoop(p, "rust", ID, SKULL, 1.7440, 1.7540, 0.0040, 0.0160, 0.0030, 40)
    for s in (-1, 1):                                   # as marcas das têmporas, que são também as dobradiças da viseira
        m = facing((s * 0.1330, 1.8720, 0.0100), (s, 0.05, 0.0))
        mtube(p, "dark", sub(m, 0, 0, -0.0050) @ FLAT, 0.0520, 0.0200, 34, bevel=0.004)
        quadrant(p, sub(m, 0, 0, 0.0065), 0.0450)
        nut(p, "metal", sub(m, 0, 0, 0.0100) @ FLAT, 0.0085, 0.0070)
    # O olhal do cabide.
    mtube(p, "dark", T(0, 2.0270, 0.0040), 0.0260, 0.0140, 26, bevel=0.004)
    mtube(p, "metal", T(0, 2.0380, 0.0040), 0.0110, 0.0140, 16)
    mring(p, "metal", T(0, 2.0560, 0.0040) @ Matrix.Rotation(math.pi / 2, 4, "X"), 0.0160, 0.0050, 24, 8)
    q = SKULL.point(-62, 1.9560, 0.0062)
    bandage(p, facing(q, SKULL.normal(-62, 1.9560)) @ Matrix.Rotation(math.radians(32), 4, "Z"), 0.0560)
    serial(p, plane(SKULL.point(90, 1.8900, 0.0056), (0, 0.05, 1), (1, 0, 0)), "07", 0.0420, "dark", 0.0030)


def neck(p):
    """O pescoço: anilhas de borracha apertadas entre dois pratos, com quatro cabos de aço."""
    mtube(p, "metal", T(0, 1.6920, 0.0020), 0.0300, 0.1100, 20)
    for k in range(5):
        mtube(p, "rubber", T(0, 1.6600 + 0.0165 * k, 0.0040 - 0.0016 * k), 0.0540 - 0.0016 * k, 0.0130, 30, bevel=0.0045)
    mtube(p, "metal", T(0, 1.7420, -0.0030), 0.0520, 0.0080, 28, bevel=0.002)
    for a in (45, 135, 225, 315):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        hose(p, [Vector((0.0640 * c, 1.6400, 0.0040 + 0.0600 * s)), Vector((0.0610 * c, 1.6900, 0.0010 + 0.0590 * s)), Vector((0.0470 * c, 1.7440, -0.0030 + 0.0470 * s))], 0.0034, "metal", 6)


# ======================================================================================
# Tronco: a caixa do peito com o alvo, a caixa preta às costas e a cintura de mola
# ======================================================================================
TRUNK = Body([
    (1.2380, 0, 0.0040, 0.1080, 0.0920, 0.0900), (1.2720, 0, 0.0020, 0.1360, 0.1130, 0.1070), (1.3400, 0, -0.0020, 0.1620, 0.1340, 0.1220), (1.4300, 0, -0.0040, 0.1820, 0.1480, 0.1320),
    (1.5200, 0, -0.0020, 0.1880, 0.1430, 0.1320), (1.5880, 0, 0.0020, 0.1660, 0.1190, 0.1180), (1.6280, 0, 0.0050, 0.1240, 0.0880, 0.0920), (1.6500, 0, 0.0060, 0.0780, 0.0600, 0.0640)], 2.45)
BULLSEYE = 1.4600


def chest(x, y, lift=0.0):
    return be.ahead(TRUNK, x, y, lift)


def torso(p):
    solid(p, "dark", ID, TRUNK, lift=-0.0090, nu=44, nv=16)
    low = lambda d: 1.2960 - 0.0160 * abs(math.cos(math.radians(d)))
    for a, b in ((-168, -12), (12, 88.6), (91.4, 168)):
        shell(p, "shell", ID, TRUNK, (a, b), (low, 1.6360), 0.0, 0.0140, 0.0050, 34 if a < 0 else 16, 14)
    for s in (0, 180):                                  # os flancos: a borracha com as sondas
        skin(p, "rubber", ID, lambda u, v, s=s: TRUNK.point(s + lerp(-10, 10, u), lerp(1.2900, 1.5700, v), -0.0050), Vector((0, 1.44, 0)), 0.0060, 0.0014, 4, 9)
        for k in range(4):
            y = 1.3260 + 0.0540 * k
            q = facing(TRUNK.point(s, y, -0.0040), TRUNK.normal(s, y))
            mtube(p, "metal", q @ FLAT, 0.0110, 0.0090, 18, bevel=0.002)
            mtube(p, "glow", sub(q, 0, 0, 0.0050) @ FLAT, 0.0055, 0.0030, 12)
    hoop(p, "rubber", ID, TRUNK, 1.2620, 1.2800, 0.0010, 0.0200, 0.0060, 46)
    hoop(p, "metal", ID, TRUNK, 1.2380, 1.2560, 0.0020, 0.0200, 0.0040, 46)
    target(p, ID, lambda x, y, up: chest(x, BULLSEYE + y, up), [(0.1060, "dark"), (0.1000, "label"), (0.0790, "trim"), (0.0570, "label"), (0.0350, "trim"), (0.0130, "label")])
    # As sondas do peito, com os fios a subir para o pescoço, e o parafuso de cada ombro.
    for s in (-1, 1):
        q = chest(s * 0.1160, 1.5660, 0.0010)
        m = facing(q, TRUNK.normal(-90 + s * 46, 1.5660))
        mtube(p, "label", m @ FLAT, 0.0190, 0.0070, 24, bevel=0.002)
        mtube(p, "metal", sub(m, 0, 0, 0.0040) @ FLAT, 0.0085, 0.0060, 14, bevel=0.0015)
        hose(p, [at(m, 0, 0, 0.0070), Vector((s * 0.0960, 1.6120, -0.1120)), Vector((s * 0.0740, 1.6500, -0.0720)), Vector((s * 0.0580, 1.6700, -0.0300))], 0.0036, "dark", 8)
        bolt(p, TRUNK.point(-90 + s * 62, 1.3260, 0.0010), TRUNK.normal(-90 + s * 62, 1.3260), 0.0080)
    serial(p, plane(TRUNK.point(-124, 1.3420, 0.0014), TRUNK.normal(-124, 1.3420), (-1, 0, 0.4)), "07", 0.0300, "dark", 0.0024)
    recorder(p)


def recorder(p):
    """A caixa preta: a tampa laranja, as luzes das pancadas gravadas, a antena e a pega."""
    c = Vector((0, 1.4480, 0.1560))
    slab(p, "dark", T(*c), (0.1900, 0.2100, 0.0700), 0.0160)
    slab(p, "hazard", T(0, 1.4480, 0.1760), (0.1660, 0.1860, 0.0440), 0.0140)
    slab(p, "dark", T(0, 1.5060, 0.1960), (0.1240, 0.0360, 0.0100), 0.0040)
    for k in range(6):
        slab(p, "glow" if k < 4 else "trim", T(-0.0440 + 0.0176 * k, 1.5060, 0.2010), (0.0110, 0.0200, 0.0040), 0.0014)
    for k in range(4):
        slab(p, "dark", T(0, 1.4560 - 0.0200 * k, 0.1965), (0.1100, 0.0070, 0.0060), 0.0020)
    for x in (-1, 1):
        for y in (-1, 1):
            bolt(p, Vector((x * 0.0690, 1.4480 + y * 0.0790, 0.1980)), (0, 0, 1), 0.0060)
        hose(p, [Vector((x * 0.0800, 1.3700, 0.1500)), Vector((x * 0.1040, 1.3300, 0.1540)), Vector((x * 0.0980, 1.2600, 0.1260)), Vector((x * 0.0820, 1.1500, 0.0960))], 0.0070, "rubber", 9)
    hose(p, [Vector((-0.0500, 1.5500, 0.1600)), Vector((-0.0460, 1.5820, 0.1680)), Vector((0.0460, 1.5820, 0.1680)), Vector((0.0500, 1.5500, 0.1600))], 0.0060, "metal", 9)
    a = Vector((0.0740, 1.5500, 0.1620))
    mtube(p, "metal", frame(a, (0.10, 1, 0.12)), 0.0080, 0.0260, 14)
    hose(p, [a, a + Vector((0.0120, 0.1100, 0.0160)), a + Vector((0.0260, 0.2200, 0.0380))], 0.0026, "rubber", 6)
    bn.ball(p, "trim", a + Vector((0.0260, 0.2240, 0.0380)), 0.0110, 14)


def waist(p):
    """A mola, à volta de uma coluna de borracha."""
    mtube(p, "rubber", T(0, 1.1900, 0.0040), 0.0440, 0.1240, 26)
    turns, n = 3.4, 58
    hose(p, [Vector((0.0780 * math.cos(math.tau * turns * k / n), 1.1390 + 0.1000 * k / n, 0.0040 + 0.0700 * math.sin(math.tau * turns * k / n))) for k in range(n + 1)], 0.0098, "metal", 9, 0.016)
    for y in (1.1330, 1.2440):
        mtube(p, "metal", T(0, y, 0.0040), 0.0920, 0.0100, 38, bevel=0.003)


PELV = Body([(1.1320, 0, 0.0060, 0.1000, 0.0880, 0.0880), (1.1040, 0, 0.0060, 0.1160, 0.0990, 0.0990), (1.0500, 0, 0.0060, 0.1200, 0.1000, 0.1040), (1.0000, 0, 0.0080, 0.0960, 0.0850, 0.0940),
             (0.9640, 0, 0.0080, 0.0580, 0.0560, 0.0640), (0.9500, 0, 0.0080, 0.0320, 0.0320, 0.0380)], 2.4)


def pelvis(p):
    solid(p, "dark", ID, PELV, lift=-0.0060, nu=40, nv=12)
    for a, b in ((-150, -30), (30, 150)):
        shell(p, "shell", ID, PELV, (a, b), (lambda d: 0.9720 + 0.0700 * abs(math.cos(math.radians(d))) ** 2, 1.0950), 0.0020, 0.0130, 0.0050, 18, 8)
    hoop(p, "label", ID, PELV, 1.1020, 1.1260, 0.0050, 0.0180, 0.0030, 46)
    for k in range(18):                                 # o cinto de riscas
        a = 20 * k
        skin(p, "dark", ID, lambda s, t, a=a: PELV.point(a + 10 * s + 9 * (t - 0.5), lerp(1.1034, 1.1246, t), 0.0058), Vector((0, 1.11, 0.006)), 0.0020, 0.0003, 2, 1)
    for s in (-1, 1):                                   # as ancas: o copo, o disco das marcas e a porca
        m = facing((s * (HIP.x + 0.0420), HIP.y, HIP.z), (s, 0, 0))
        mtube(p, "rubber", sub(m, 0, 0, -0.0200) @ FLAT, 0.0560, 0.0560, 34, bevel=0.006)
        quadrant(p, sub(m, 0, 0, 0.0100), 0.0440)
        nut(p, "metal", sub(m, 0, 0, 0.0140) @ FLAT, 0.0100, 0.0080)
    bolt(p, PELV.point(-90, 1.0400, 0.0030), PELV.normal(-90, 1.0400), 0.0100)


# ======================================================================================
# Braços
# ======================================================================================
BALL = Body([(-0.0860, 0.0120, 0, 0.0640, 0.0720, 0.0720), (-0.0500, 0.0110, 0, 0.0860, 0.0940, 0.0940), (-0.0060, 0.0080, 0, 0.0960, 0.1040, 0.1040), (0.0380, 0.0010, 0, 0.0900, 0.0980, 0.0980),
             (0.0740, -0.0100, 0, 0.0680, 0.0760, 0.0760), (0.0940, -0.0180, 0, 0.0400, 0.0450, 0.0450), (0.1010, -0.0220, 0, 0.0160, 0.0180, 0.0180)], 2.1)


def shoulder(p, side):
    """O ombro: uma bola lisa com a marca do ensaio por fora."""
    M = T(SHOULDER.x * side, SHOULDER.y, SHOULDER.z) @ (ID if side > 0 else S)
    solid(p, "dark", M, BALL, -0.0800, 0.0960, lift=-0.0110, nu=36, nv=10)
    shell(p, "shell", M, BALL, (-179, 0.0), (-0.0600, 0.1000), 0.0, 0.0120, 0.0045, 26, 12)
    shell(p, "shell", M, BALL, (1.0, 180), (-0.0600, 0.1000), 0.0, 0.0120, 0.0045, 26, 12)
    hoop(p, "rubber", M, BALL, -0.0860, -0.0640, 0.0010, 0.0180, 0.0060, 44)
    m = M @ facing(BALL.point(0, 0.0060, -0.0010), (1, 0.06, 0))
    mtube(p, "dark", m @ FLAT, 0.0500, 0.0120, 34, bevel=0.003)
    quadrant(p, sub(m, 0, 0, 0.0070), 0.0440)
    nut(p, "metal", sub(m, 0, 0, 0.0100) @ FLAT, 0.0085, 0.0070)


UPPER = be.UPPER


def upper_arm(p, side):
    F = limb(SHOULDER, ELBOW, side)
    ln = (SHOULDER - ELBOW).length
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0500, 0.1200, 28, bevel=0.008)
    solid(p, "dark", F, UPPER, lift=-0.0080, nu=26, nv=8)
    for a, b in ((-178, -2), (2, 178)):
        shell(p, "shell", F, UPPER, (a, b), (-0.2360, -0.0640), 0.0, 0.0120, 0.0045, 16, 8)
    hoop(p, "dark", F, UPPER, -0.1820, -0.1360, 0.0030, 0.0140, 0.0030, 40)
    hoop(p, "label", F, UPPER, -0.1650, -0.1530, 0.0046, 0.0120, 0.0012, 40)
    hoop(p, "rubber", F, UPPER, -0.2580, -0.2400, 0.0010, 0.0160, 0.0050, 40)
    for w in (-0.0270, 0.0270):
        slab(p, "dark", sub(F, 0, -ln + 0.0060, w), (0.0340, 0.0700, 0.0150), 0.0060)


def forearm(model, side, sfx):
    F = limb(ELBOW, WRIST, side)
    p = model.part("antebraco" + sfx, "antebraco" + sfx)
    be.elbow(Paint(p, {"trim": "rubber", "shell": "dark"}), F)
    solid(p, "dark", F, FORE, -0.2900, -0.0360, lift=-0.0110, nu=28, nv=8)
    for a, b in ((-178, -2), (2, 178)):
        shell(p, "shell", F, FORE, (a, b), (-0.2560, -0.0520), 0.0010, 0.0120, 0.0045, 16, 9)
    ruler(p, F, FORE, 0, -0.2440, -0.0660)
    hoop(p, "rubber", F, FORE, -0.2900, -0.2620, 0.0020, 0.0160, 0.0050, 40)
    hoop(p, "metal", F, FORE, -0.2800, -0.2720, 0.0034, 0.0100, 0.0012, 40)


def cannon(model, _side, _sfx):
    """Não tem arma: só o eixo de aço dentro do antebraço (o jogo pede sempre uma peça para o cano)."""
    mtube(model.part("cano", "antebraco.R"), "metal", sub(limb(ELBOW, WRIST, 1), 0, -0.1600, 0), 0.0160, 0.0600, 10)


def hand(model, side, sfx, pose="solta"):
    be.hand(Painted(model, {"label": "rubber", "trim": "label"}), side, sfx, pose)


def arm_motion(_t, side=1, pose="solta", fire=0.0):
    """O braço dele não se transforma."""
    return {name: ID for name in (*hand_rest(side, pose), "cano")}


# ======================================================================================
# Pernas
# ======================================================================================
THIGH, SHIN = be.THIGH, be.SHIN
HOLD = {"trim": "rubber", "shell": "dark", "label": "dark"}


def thigh(p, side):
    F = limb(HIP, KNEE, side)
    ln = (HIP - KNEE).length
    lathe(p, "metal", F, [(0.0420, -0.0800), (0.0360, -0.0640), (0.0300, -0.0400)], 26, cap_top=True)
    solid(p, "dark", F, THIGH, lift=-0.0080, nu=30, nv=10)
    for a, b in ((-178.5, -1.5), (1.5, 178.5)):
        shell(p, "shell", F, THIGH, (a, b), (-0.3780, -0.0800), 0.0, 0.0120, 0.0050, 20, 12)
    hoop(p, "dark", F, THIGH, -0.2500, -0.1900, 0.0030, 0.0140, 0.0030, 42)
    hoop(p, "label", F, THIGH, -0.2290, -0.2110, 0.0046, 0.0120, 0.0014, 42)
    hoop(p, "rubber", F, THIGH, -0.4020, -0.3820, 0.0010, 0.0160, 0.0050, 40)
    ram(p, at(F, 0.0, -0.2000, 0.0800), at(F, 0, -ln + 0.0260, 0.0560), 0.0130, 0.42, "dark")
    for u in (-0.0360, 0.0360):
        slab(p, "dark", sub(F, u, -ln + 0.0060, 0), (0.0140, 0.0700, 0.0560), 0.0060)


def shin(p, side):
    F = limb(KNEE, ANKLE, side)
    ln = (KNEE - ANKLE).length
    be.knee(Paint(p, HOLD), F)
    for s in (-1, 1):                                   # as marcas dos joelhos
        q = facing(at(F, s * 0.0600, 0, 0), F.to_3x3() @ Vector((s, 0, 0)))
        quadrant(p, sub(q, 0, 0, 0.0070), 0.0330)
    solid(p, "dark", F, SHIN, lift=-0.0080, nu=30, nv=10)
    for a, b in ((-178.5, -1.5), (1.5, 178.5)):
        shell(p, "shell", F, SHIN, (a, b), (-0.3800, lambda d: -0.0900 + 0.0100 * abs(math.cos(math.radians(d)))), 0.0, 0.0120, 0.0050, 20, 12)
    ruler(p, F, SHIN, -90, -0.3560, -0.1240, 18.0, 13)
    hoop(p, "rubber", F, SHIN, -0.4180, -0.3860, 0.0020, 0.0180, 0.0060, 40)
    if side < 0:                                        # remendado com fita
        for y in (-0.2560, -0.2360):
            hoop(p, "metal", F, SHIN, y - 0.0120, y + 0.0120, 0.0030, 0.0080, 0.0010, 42)
    mtube(p, "metal", sub(F, 0, -ln + 0.0360, 0), 0.0240, 0.0720, 24)


def soles(p, F, w0, w1):
    br.sole(p, F, w0, w1, be.GROUND, be.GROUND + 0.0180, "rubber", 0.0060)
    br.sole(p, F, w0, w1, be.GROUND + 0.0180, be.SOLE_V + 0.0050, "label", 0.0050)


def foot(p, side):
    with be.shoes():
        F = foot_frame(side)
        hv, hw = TOE_HINGE
        end = be.BOOT[-1][0]
        soles(p, F, hw + 0.0020, end + 0.0040)
        br.boot_part(p, "dark", F, hw + 0.0040, end - 0.0002, 0.0, 0.0110, 0.0040, nv=16)
        for a, b in ((10, 60), (120, 170)):
            br.boot_part(p, "shell", F, -0.0500, 0.0180, 0.0050, 0.0070, 0.0030, (a, b), 9, 6)
        ankle = Body([(-0.0360, 0, 0.006, 0.0560, 0.0600, 0.0640), (0.0120, 0, 0.006, 0.0500, 0.0540, 0.0580), (0.0400, 0, 0.004, 0.0540, 0.0580, 0.0620)], 2.3)
        solid(p, "dark", F, ankle, -0.0360, 0.0380, nu=28, nv=5)
        hoop(p, "rubber", F, ankle, 0.0280, 0.0480, 0.0040, 0.0180, 0.0060, 36)
        for s in (-1, 1):
            q = frame(at(F, s * 0.0540, 0.0, 0.0040), F.to_3x3() @ Vector((s, 0, 0)))
            mtube(p, "metal", q, 0.0200, 0.0100, 24, bevel=0.003)


def toe(p, side):
    with be.shoes():
        F = foot_frame(side)
        hv, hw = TOE_HINGE
        tip = be.BOOT[0][0]
        soles(p, F, tip - 0.0020, hw - 0.0020)
        skin(p, "shell", F, lambda s, t: br.boot(lerp(1, 179, s), lerp(tip + 0.0002, -0.1420, t), 0.0030), Vector((0, be.SOLE_V, -0.17)), 0.0110, 0.0040, 26, 9)
        skin(p, "dark", F, lambda s, t: br.boot(lerp(1, 179, s), lerp(-0.1405, hw - 0.0040, t)), Vector((0, be.SOLE_V, -0.12)), 0.0110, 0.0036, 24, 5)
        mtube(p, "metal", sub(F, 0, hv, hw, rot=(0, 0, 90)), 0.0080, 0.1160, 14)


# ======================================================================================
# O modelo inteiro
# ======================================================================================
def build_body(model, face_role="face"):
    head(model.part("cabeca", "cabeca"), face_role)
    neck(model.part("pescoco", "pescoco"))
    torso(model.part("peito", "peito"))
    waist(model.part("cintura", "bacia"))
    pelvis(model.part("bacia", "bacia"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model, side, sfx)
        cannon(model, side, sfx)
        hand(model, side, sfx)
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)


bones = be.bones
SHOW, HIDE = {}, {}
COMMANDS = {}
ARM_LOOK, ARM_FROM, ARM_FAR = be.ARM_LOOK, be.ARM_FROM, be.ARM_FAR
ARM_PIECES = ("antebraco", "palma", "dedo", "polegar")
CLOSE_UPS = (
    ("cara", (0.0, 1.870, -0.02), (-0.40, 0.06, -0.92), 2.20), ("peito", (0.0, 1.460, 0.0), (-0.24, 0.10, -0.96), 2.80), ("costas", (0.0, 1.480, 0.10), (0.42, 0.20, 0.88), 3.40),
    ("ancas", (0.0, 1.100, 0.0), (-0.72, 0.06, -0.68), 2.40), ("perna", (-0.140, 0.560, 0.0), (-0.66, 0.10, -0.74), 3.00), ("pes", (0.0, 0.100, -0.06), (-0.46, 0.34, -0.82), 2.20),
)

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
