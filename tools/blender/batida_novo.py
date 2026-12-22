"""BATIDA nova: a médica atenciosa do circuito, amiga do BIT, com o esqueleto construído pelas regras dele.

    python3 tools/blender/batida_novo.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

Esguia (1,69 m), de costas direitas e rosto meigo: a cabeça é redonda, com o visor em forma de coração, os
olhos grandes com pestanas e o cabelo vermelho apanhado num carrapito, preso com um termómetro; por cima do
cabelo, uma bandelete larga de médica, com a cruz e o espelho redondo; o pescoço é fino, de vértebras. O tronco é uma cápsula de comprimido, vermelha em cima e branca em baixo com a linha do
batimento; leva o estetoscópio ao pescoço e a mochila médica com os dois frascos acesos. Por cima da cápsula
veste a bata branca, aberta, com a lapela, o crachá, as canetas e um ursinho no bolso.

As ancas são só dela: duas próteses da anca, com a bola de titânio na taça, o colo inclinado e a haste,
como no corpo humano; veem-se nas aberturas da bata.

A Seringa de Choque: a mão fecha-se, roda e parte-se ao meio; cada metade, com os seus dois dedos, abre
para um lado e fazem as asas da seringa. O antebraço abre-se como uma mala de primeiros socorros, a ampola
acesa avança entre as asas e a agulha sai. Na mão esquerda leva a prancheta dos doentes.

Coordenadas do Godot, como no kit: Y para cima, frente em -Z, direita do robô em +X.
"""
import math
import sys
from contextlib import contextmanager
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import broto_novo as br  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from bigorna_novo import mtube, ram  # noqa: E402
from bit_novo import S, T, ball, bolt, dome, hose, limb, mirror  # noqa: E402
from broto_novo import Body, ease, lerp, on_body, oval, ring_tube, round_edge, shell, skin, solid, stem  # noqa: E402
from mech_kit import at, frame, lathe, mbox, mring, rod, sub  # noqa: E402

NAME = "BATIDA"
HEIGHT = 1.74
PALETTE = {
    "shell": "eef2f4", "trim": "e23a4e", "dark": "26303c", "metal": "aeb9c4", "rubber": "1a2028", "screen": "07121a",
    "glow": "4ff2c8", "team": "72ddc6", "hazard": "d8a24a", "label": "bfe8dc", "rust": "a8744a",
}
FINISH = {"metal": (0.22, 0.95), "shell": (0.42, 0.0), "trim": (0.36, 0.0), "label": (0.5, 0.0), "hazard": (0.28, 0.9), "rust": (0.75, 0.0)}

HIP = Vector((0.116, 0.832, 0.010))
KNEE = Vector((0.120, 0.466, -0.018))
ANKLE = Vector((0.124, 0.108, 0.020))
SHOULDER = Vector((0.206, 1.288, 0.010))
ELBOW = Vector((0.256, 1.052, 0.034))
WRIST = Vector((0.286, 0.826, -0.016))
TOE_OUT = 7.0
HAND = 0.98
ID = Matrix.Identity(4)
LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}


def cross(p, m, r, role="trim", thick=0.0050):
    """A cruz, de braços iguais (`m`: Z para fora)."""
    a, b = r, r * 0.36
    poly = [(-b, -a), (b, -a), (b, -b), (a, -b), (a, b), (b, b), (b, a), (-b, a), (-b, b), (-a, b), (-a, -b), (-b, -b)]
    bn.prism(p, role, m, poly, thick, 0.0010)


def facing(q, n, up=(0, 1, 0)):
    """Referencial em `q` a olhar para `n`, com o Y o mais a prumo possível."""
    n = Vector(n).normalized()
    y = Vector(up) - n * n.dot(Vector(up))
    return frame(q, y, n)


def beat(x):
    """A linha do batimento: altura (de -1 a 1) para x de 0 a 1 (uma batida: P, QRS e T)."""
    out = 0.0
    for c, w, h in ((0.22, 0.045, 0.16), (0.36, 0.018, -0.22), (0.42, 0.022, 1.0), (0.48, 0.020, -0.42), (0.68, 0.060, 0.26)):
        out += h * math.exp(-((x - c) / w) ** 2)
    return out


# ======================================================================================
# Ancas (só dela): as próteses
# ======================================================================================
CUP = Vector((-0.72, 0.68, 0.0)).normalized()       # para onde olha o fundo da taça direita


def pelvis(p):
    mbox(p, "dark", T(0, 0.874, 0.010), (0.092, 0.074, 0.088), 0.020, 3)
    front = lambda x, y: Vector((0.050 * x * (1 - 0.30 * max(0.0, -y)), 0.862 + 0.044 * y, -0.040 - 0.014 * (1 - x * x)))
    oval(p, "shell", ID, front, (0, 0, -1), round_edge(3.0), 0.010, 0.0040, 36, 5)
    oval(p, "shell", ID, lambda x, y: Vector((0.052 * x * (1 - 0.25 * max(0.0, -y)), 0.862 + 0.046 * y, 0.062 + 0.016 * (1 - x * x))), (0, 0, 1),
         round_edge(3.0), 0.010, 0.0040, 36, 5)
    mtube(p, "metal", T(0, 0.912, 0.012), 0.0500, 0.014, 32, bevel=0.003)
    for s in (-1, 1):
        d = Vector((CUP.x * s, CUP.y, 0))
        c = Vector((s * HIP.x, HIP.y, HIP.z))
        m = frame(c, d)
        # A taça (acetábulo): a concha branca, o forro de titânio e três parafusos; e o osso que a prende.
        lathe(p, "shell", m, [(0.0500, -0.004), (0.0500, 0.010), (0.0440, 0.030), (0.0290, 0.044), (0.0, 0.0500)], 30)
        lathe(p, "metal", m, [(0.0500, -0.004), (0.0400, -0.006), (0.0385, 0.004), (0.0330, 0.020), (0.0200, 0.032), (0.0, 0.0380)], 30)
        mring(p, "trim", sub(m, 0, 0.0040, 0), 0.0505, 0.0030, 32, 7)
        rod(p, "dark", c + d * 0.040, Vector((s * 0.030, 0.884, 0.010)), 0.0220, 18)
        for a in (-50, 0, 50):
            q = m.to_3x3() @ Vector((math.sin(math.radians(a)) * 0.040, 0.034, math.cos(math.radians(a)) * 0.040 * (1 if s > 0 else 1)))
            bolt(p, c + q, q, 0.0052, washer=False)


# ======================================================================================
# Tronco: a cápsula e a bata
# ======================================================================================
def rounded(rows, front=0.97, back=0.88, n=2.1):
    return Body([(y, 0, z, r, r * front, r * back) for y, z, r in rows], n)


CAPS = rounded([(0.962, 0.012, 0.028), (0.976, 0.011, 0.060), (1.000, 0.009, 0.086), (1.040, 0.006, 0.104), (1.100, 0.001, 0.116),
                (1.170, -0.003, 0.124), (1.240, -0.002, 0.125), (1.295, 0.003, 0.114), (1.335, 0.008, 0.086), (1.356, 0.010, 0.046)])
COAT = rounded([(0.948, 0.012, 0.094), (1.000, 0.009, 0.102), (1.060, 0.004, 0.116), (1.130, -0.001, 0.131), (1.200, -0.004, 0.139),
                (1.262, -0.002, 0.139), (1.315, 0.004, 0.124), (1.346, 0.009, 0.098), (1.364, 0.012, 0.070)], 0.99, 0.92)
SEAM = 1.128


def opening(y):
    """Meia abertura da bata à frente, em graus: o decote em cima, quase fechada ao peito, aberta em baixo."""
    return br._hermite([0.940, 1.020, 1.120, 1.200, 1.290, 1.364], [44.0, 36.0, 23.0, 27.0, 40.0, 56.0], y)


def torso(p):
    solid(p, "dark", ID, CAPS, lift=-0.0060, nu=40, nv=16)
    for a, b in ((-179.6, -0.4), (0.4, 179.6)):
        shell(p, "trim", ID, CAPS, (a, b), (SEAM + 0.007, 1.3500), 0.0, 0.007, 0.0030, 24, 10)
        shell(p, "shell", ID, CAPS, (a, b), (0.9640, SEAM - 0.007), 0.0, 0.007, 0.0030, 24, 10)
    ring_tube(p, "metal", [CAPS.point(d, SEAM, -0.0010) for d in range(0, 360, 9)], 0.0062, 8)
    # A cruz e a linha do batimento, que dá a volta à cápsula.
    q = CAPS.point(-90, 1.2220, 0.0010)
    cross(p, facing(q, CAPS.normal(-90, 1.2220)), 0.0290, "shell", 0.0060)
    pts = []
    for k in range(65):
        x = k / 64
        pts.append(CAPS.point(-90 + 46 * (2 * x - 1), 1.0480 + 0.0400 * beat(x), 0.0012))
    hose(p, pts, 0.0030, "glow", 7, 0.004)
    coat(p)
    stethoscope(p)


def coat(p):
    """A bata: as frentes com a lapela, as costas com a meia-cinta, os botões, o bolso e o crachá."""
    y0, y1 = 0.9520, 1.3580
    for s in (-1, 1):
        side = lambda y, a, s=s: -90 + s * a
        piece = lambda a, b, lift, s=s: (lambda u, v: COAT.point(-90 + s * (a(lerp(y0, y1, v)) + (b(lerp(y0, y1, v)) - a(lerp(y0, y1, v))) * u), lerp(y0, y1, v), lift))
        inside = Vector((0, 1.150, 0))
        skin(p, "shell", ID, piece(opening, lambda y: 92.0, 0.0), inside, 0.0060, 0.0026, 14, 22)
        skin(p, "shell", ID, piece(lambda y: 93.2, lambda y: 178.6 if y > 1.0 else 178.6 - (1.0 - y) * 60, 0.0), inside, 0.0060, 0.0026, 14, 22)
        # O debrum vermelho ao longo da abertura e a lapela dobrada, com o bico.
        hose(p, [COAT.point(-90 + s * (opening(y) + 0.6), y, 0.0010) for y in [lerp(y0, 1.1400, k / 8) for k in range(9)]], 0.0026, "trim", 6)

        def lapel(u, v, s=s):
            y = lerp(1.1300, 1.3560, v)
            wide = 25.0 * math.sin(math.pi * min(1.0, 0.10 + v * 0.80)) ** 0.8 * (1.0 if v < 0.66 else 0.78) + 1.0
            return COAT.point(-90 + s * (opening(y) + wide * u), y, 0.0042 + 0.0050 * math.sin(math.pi * u))
        skin(p, "shell", ID, lapel, inside, 0.0040, 0.0014, 6, 16)
        hose(p, [lapel(1.0, k / 12) + Vector((0, 0, 0)) for k in range(13)], 0.0018, "trim", 6)
        for k in range(3):          # os botões, só do lado direito dela
            if s > 0:
                y = 1.1160 - 0.044 * k
                q, n = on_body(ID, COAT, -90 + s * (opening(y) + 6.5), y, 0.0004)
                mtube(p, "metal", frame(q, n), 0.0074, 0.0050, 18, bevel=0.0012)
    # O bolso do peito, à esquerda dela, com duas canetas e o crachá.
    q, n = COAT.point(-90 - 52, 1.1900, 0.0012), COAT.normal(-90 - 52, 1.1900)
    m = facing(q, n)
    mbox(p, "shell", m, (0.050, 0.046, 0.0070), 0.0030, 2)
    mbox(p, "trim", sub(m, 0, 0.0200, 0.0030), (0.050, 0.0060, 0.0040), 0.0010, 1)
    for u, role in ((-0.0130, "trim"), (-0.0020, "glow")):
        rod(p, role, at(m, u, 0.012, 0.0030), at(m, u, 0.0420, 0.0030), 0.0038, 10)
        rod(p, "metal", at(m, u, 0.0240, 0.0072), at(m, u, 0.0400, 0.0072), 0.0012, 6)
    b = sub(m, 0.0150, -0.0140, 0.0062, rot=(0, 0, -6))
    mbox(p, "label", b, (0.0300, 0.0420, 0.0030), 0.0020, 2)
    mbox(p, "dark", sub(b, -0.0050, 0.0080, 0.0018), (0.0140, 0.0150, 0.0010), 0.0004, 1)
    cross(p, sub(b, 0.0080, 0.0090, 0.0020), 0.0050, "trim", 0.0012)
    for k in range(2):
        mbox(p, "dark", sub(b, 0, -0.0060 - 0.0070 * k, 0.0018), (0.0200, 0.0022, 0.0008), 0.0002, 1)
    # A meia-cinta atrás, com dois botões, e a linha do batimento bordada.
    for a, z in ((56, 0), (124, 0)):
        q, n = on_body(ID, COAT, a, 1.0300, 0.0040)
        mtube(p, "metal", frame(q, n), 0.0080, 0.0050, 18, bevel=0.0012)
    skin(p, "shell", ID, lambda u, v: COAT.point(lerp(48, 132, u), lerp(1.0190, 1.0410, v), 0.0030), Vector((0, 1.030, 0)), 0.0050, 0.0016, 12, 2)


def stethoscope(p):
    """O estetoscópio à volta do pescoço: de um lado o auscultador, do outro as olivas."""
    ring = [COAT.point(d, 1.3520 if abs(d - 90) < 60 else 1.3440, 0.0110) for d in (-32, 10, 50, 90, 130, 170, 212)]
    left = [COAT.point(-150, 1.3160, 0.0120), COAT.point(-134, 1.2500, 0.0130), COAT.point(-124, 1.1700, 0.0130), COAT.point(-118, 1.1180, 0.0130)]
    right = [COAT.point(-46, 1.2300, 0.0130), COAT.point(-30, 1.3160, 0.0120)]
    hose(p, right + ring + left, 0.0062, "dark", 10)
    q, n = COAT.point(-117, 1.0980, 0.0120), COAT.normal(-117, 1.0980)
    m = frame(q, n)
    mtube(p, "metal", m, 0.0230, 0.0110, 28, bevel=0.003)
    mtube(p, "label", sub(m, 0, 0.0056, 0), 0.0180, 0.0022, 26)
    mring(p, "trim", sub(m, 0, 0.0050, 0), 0.0205, 0.0022, 26, 6)
    a = COAT.point(-46, 1.2300, 0.0130)
    for s in (-1, 1):
        tip = a + Vector((0.0180 * s, -0.0900, -0.0120))
        stem(p, "metal", [a, a + Vector((0.0170 * s, -0.030, -0.006)), a + Vector((0.0220 * s, -0.062, -0.0110)), tip], 0.0034, 0.0034, 8)
        ball(p, "dark", tip, 0.0066, 10)


def waist(p):
    """A cintura fina: as vértebras brancas com os discos escuros e dois tubos de soro."""
    pts = [Vector((0, 0.916, 0.012)), Vector((0, 0.940, 0.013)), Vector((0, 0.968, 0.012))]
    for k in range(4):
        y = 0.921 + 0.0135 * k
        mtube(p, "shell" if k % 2 == 0 else "dark", T(0, y, 0.0125), 0.0420 if k % 2 == 0 else 0.0350, 0.0115, 28, bevel=0.003)
    del pts
    for s in (-1, 1):
        hose(p, [Vector((s * 0.034, 0.900, 0.050)), Vector((s * 0.052, 0.930, 0.040)), Vector((s * 0.056, 0.966, 0.030))], 0.0070, "glow" if s > 0 else "dark", 9)
    skirt(p)


TAILS = Body([(0.690, 0, 0.026, 0.176, 0.150, 0.176), (0.760, 0, 0.022, 0.160, 0.138, 0.158), (0.840, 0, 0.016, 0.136, 0.122, 0.128),
              (0.910, 0, 0.012, 0.110, 0.104, 0.102), (0.946, 0, 0.012, 0.096, 0.094, 0.090)], 2.2)


def skirt(p):
    """As abas da bata: curtas à frente, compridas atrás, abertas dos lados (onde se veem as ancas)."""
    for s in (-1, 1):
        for a0, a1, low in ((50, 79, 0.800), (108, 176, 0.696)):
            hem = lambda d, low=low, a0=a0, a1=a1: low + (0.018 * math.sin(math.pi * (d - a0) / (a1 - a0)) if low > 0.75 else -0.010 * math.sin(math.pi * (d - a0) / (a1 - a0)))
            panel = lambda u, v, s=s, a0=a0, a1=a1, hem=hem: TAILS.point(-90 + s * lerp(a0, a1, u), lerp(hem(lerp(a0, a1, u)), 0.9420, v), 0.0)
            inside = Vector((0, 0.850, 0.012))
            skin(p, "shell", ID, panel, inside, 0.0060, 0.0024, 12, 10)
            skin(p, "trim", ID, lambda u, v, panel=panel: panel(u, 0.022 + 0.060 * v), inside + Vector((0, 0, 0)), 0.0064, 0.0008, 12, 1)
            hose(p, [panel(u, 0.0) for u in (0, 0.25, 0.5, 0.75, 1.0)], 0.0032, "shell", 6)
    # O bolso da frente, à esquerda dela, com o ursinho.
    q, n = TAILS.point(-90 - 65, 0.8640, 0.0020), TAILS.normal(-90 - 65, 0.8640)
    m = facing(q, n)
    mbox(p, "shell", m, (0.050, 0.044, 0.0100), 0.0040, 2)
    mbox(p, "trim", sub(m, 0, 0.0200, 0.0030), (0.050, 0.0050, 0.0070), 0.0010, 1)
    bear = at(m, 0.0, 0.0400, 0.0060)
    R = m.to_3x3()
    ball(p, "rust", bear, 0.0165, 16)
    ball(p, "label", bear + R @ Vector((0, -0.0040, 0.0125)), 0.0075, 12)
    for s in (-1, 1):
        ball(p, "rust", bear + R @ Vector((s * 0.0125, 0.0125, 0)), 0.0068, 12)
        ball(p, "rubber", bear + R @ Vector((s * 0.0058, 0.0040, 0.0148)), 0.0019, 8)
    ball(p, "rubber", bear + R @ Vector((0, -0.0025, 0.0195)), 0.0022, 8)


def back(p):
    """A mochila médica: branca, com a cruz, a tampa vermelha e os dois frascos acesos a espreitar."""
    box = T(0, 1.180, 0.182)
    for s in (-1, 1):       # as alças
        hose(p, [Vector((s * 0.070, 1.270, 0.150)), COAT.point(90 - s * 52, 1.3400, 0.0060), COAT.point(-90 + s * 74, 1.3180, 0.0080), COAT.point(-90 + s * 78, 1.2200, 0.0060),
                 COAT.point(-90 + s * 96, 1.1200, 0.0060), Vector((s * 0.076, 1.100, 0.146))], 0.0070, "dark", 8)
    mbox(p, "shell", box, (0.176, 0.196, 0.086), 0.022, 3)
    mbox(p, "trim", T(0, 1.2720, 0.182), (0.184, 0.024, 0.094), 0.010, 3)
    mbox(p, "trim", T(0, 1.0880, 0.182), (0.180, 0.016, 0.090), 0.007, 2)
    cross(p, frame((0, 1.176, 0.2262), (0, 1, 0), (0, 0, 1)), 0.0420, "trim", 0.0060)
    for s in (-1, 1):
        v = T(s * 0.052, 1.310, 0.182)
        mtube(p, "metal", sub(v, 0, -0.018, 0), 0.0260, 0.014, 24, bevel=0.003)
        mtube(p, "glow", sub(v, 0, 0.018, 0), 0.0210, 0.062, 24, bevel=0.004)
        for y in (0.004, 0.030):
            mring(p, "metal", sub(v, 0, y, 0), 0.0218, 0.0022, 24, 6)
        mtube(p, "shell", sub(v, 0, 0.056, 0), 0.0240, 0.014, 24, bevel=0.004)
        mbox(p, "metal", T(s * 0.066, 1.2560, 0.2260), (0.018, 0.026, 0.006), 0.002, 1)
        hose(p, [at(v, 0, 0.064, 0), at(v, s * 0.010, 0.088, 0.004), at(v, s * 0.040, 0.082, -0.010), at(v, s * 0.066, 0.040, -0.030), Vector((s * 0.118, 1.300, 0.110))], 0.0052, "glow", 8)
    # O rolo de ligadura por baixo.
    roll = frame((0, 1.0560, 0.184), (1, 0, 0), (0, 1, 0))
    mtube(p, "label", roll, 0.0240, 0.110, 24, bevel=0.004)
    for s in (-1, 1):
        mring(p, "shell", sub(roll, 0, s * 0.0550, 0), 0.0120, 0.0024, 18, 5)
        mtube(p, "trim", sub(roll, 0, s * 0.0340, 0), 0.0256, 0.010, 24, bevel=0.002)


# ======================================================================================
# Cabeça: o rosto redondo, com o visor em coração e o cabelo apanhado
# ======================================================================================
HZ = -0.006
SKULL = Body([(1.4240, 0, HZ - 0.026, 0.026, 0.028, 0.026), (1.4340, 0, HZ - 0.022, 0.050, 0.052, 0.048), (1.4600, 0, HZ - 0.014, 0.078, 0.078, 0.078),
              (1.5000, 0, HZ - 0.006, 0.0980, 0.0940, 0.0980), (1.5500, 0, HZ, 0.1080, 0.1000, 0.1080), (1.6000, 0, HZ, 0.1060, 0.0980, 0.1080),
              (1.6420, 0, HZ + 0.002, 0.0880, 0.0830, 0.0930), (1.6700, 0, HZ + 0.003, 0.0580, 0.0560, 0.0630), (1.6850, 0, HZ + 0.003, 0.0240, 0.0230, 0.0260)], 2.15)
FACE_Y, FACE_W, FACE_H = 1.5460, 0.1800, 0.1460


def front(x, y, lift=0.0):
    """A frente do rosto em (x, y)."""
    _cx, cz, a, bf, _bb = SKULL.row(y)
    return Vector((x, y, cz - bf * max(0.0, 1 - (abs(x) / a) ** SKULL.n) ** (1 / SKULL.n) - lift))


def heart(k=1.0, count=72):
    """O contorno do visor: um coração de cantos macios, com o bico de viúva em cima e o queixo redondo."""
    out = []
    for i in range(count):
        a = math.tau * i / count
        c, s = math.cos(a), math.sin(a)
        e = 2 / 2.5
        x, y = math.copysign(abs(c) ** e, c), math.copysign(abs(s) ** e, s)
        if y > 0:
            y -= 0.25 * math.exp(-((x / 0.30) ** 2)) * y
        else:
            x *= 1 - 0.40 * y * y
        out.append((x * k * FACE_W / 2, FACE_Y + y * k * FACE_H / 2))
    return out


def screen(p, role="face"):
    pts = heart()
    n, rings = len(pts), 7
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    where, rows = {}, []
    for j in range(rings):
        k = 1 - j / rings
        row = []
        for x, y in pts:
            q = (x * k, FACE_Y + (y - FACE_Y) * k)
            v = bm.verts.new(front(q[0], q[1], 0.0040 + 0.0030 * (1 - k * k)))
            where[v] = q
            row.append(v)
        rows.append(row)
    mid = bm.verts.new(front(0, FACE_Y, 0.0070))
    where[mid] = (0.0, FACE_Y)
    for a, b in zip(rows, rows[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    for k in range(n):
        bm.faces.new((rows[-1][k], rows[-1][(k + 1) % n], mid))
    for f in bm.faces:
        for loop in f.loops:
            x, y = where[loop.vert]
            loop[uv].uv = (0.5 - x / FACE_W, 0.5 + (y - FACE_Y) / FACE_H)
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    if bm.faces[0].normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    p.add(role, bm, ID)
    ring_tube(p, "metal", [front(x, y, 0.0042) for x, y in heart(1.030)], 0.0042, 8)
    ring_tube(p, "shell", [front(x, y, 0.0020) for x, y in heart(1.095)], 0.0070, 10)


def preview_face(p):
    """Só para os renders: os olhos meigos, as sobrancelhas, as pestanas e o sorriso (no jogo é o shader)."""
    for s in (-1, 1):
        cx, cy = s * 0.0390, FACE_Y + 0.0060
        eye = [(0.0140 * math.cos(a), min(0.0215 * math.sin(a), 0.0150)) for a in (k / 24 * math.tau for k in range(24))]
        bn.prism(p, "glow", T(*front(cx, cy, 0.0072)), eye, 0.0012, 0.0)
        for a, b in (((0.0135, 0.0110), (0.0215, 0.0165)), ((0.0155, 0.0045), (0.0235, 0.0072))):
            rod(p, "glow", front(cx + s * a[0], cy + a[1], 0.0066), front(cx + s * b[0], cy + b[1], 0.0062), 0.0014, 6)
        hose(p, [front(cx + s * (-0.0130 + 0.0280 * u), cy + 0.0330 + 0.0050 * math.sin(math.pi * u) - 0.0060 * u, 0.0068) for u in (0, 0.25, 0.5, 0.75, 1)], 0.0014, "glow", 5)
        bn.prism(p, "trim", T(*front(s * 0.0560, FACE_Y - 0.0200, 0.0062)), [(0.0080 * math.cos(a), 0.0040 * math.sin(a)) for a in (k / 16 * math.tau for k in range(16))], 0.0010, 0.0)
    hose(p, [front(0.0150 * math.cos(math.radians(d)), FACE_Y - 0.0190 + 0.0110 * math.sin(math.radians(d)), 0.0074) for d in range(200, 345, 20)], 0.0017, "glow", 6)


def lock(p, role, points, normals, width, thick, taper=0.18, sides=8):
    """Uma madeixa: fita grossa em forma de lente ao longo dos pontos, larga a meio e afiada na ponta."""
    pts = [Vector(q) for q in points]
    ext = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]
    ns = [Vector(n).normalized() for n in normals]
    path = []
    steps = max(3, bn._lod(6, 3))
    for i in range(len(pts) - 1):
        for k in range(steps):
            u = k / steps
            path.append((bn._catmull(ext[i], ext[i + 1], ext[i + 2], ext[i + 3], u), ns[i].lerp(ns[i + 1], u)))
    path.append((pts[-1], ns[-1]))
    sides = max(6, bn._lod(sides, 6))
    bm = bmesh.new()
    rings = []
    for i, (c, n) in enumerate(path):
        t = (path[min(len(path) - 1, i + 1)][0] - path[max(0, i - 1)][0]).normalized()
        n = (n - t * n.dot(t)).normalized()
        side = t.cross(n)
        u = i / (len(path) - 1)
        grow = min(1.0, 0.62 + 1.9 * u) * (1.0 if u < 0.55 else lerp(1.0, taper, ((u - 0.55) / 0.45) ** 1.6))
        rings.append([bm.verts.new(c + side * (math.cos(a) * width / 2 * grow) + n * (math.sin(a) * thick * (1.0 if math.sin(a) > 0 else 0.45) * max(grow, 0.4)))
                      for a in (math.tau * k / sides for k in range(sides))])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


BUN = Vector((0.0, 1.6240, HZ + 0.1280))


def hair(p):
    """O cabelo vermelho, de madeixas puxadas da risca para trás, apanhado num carrapito com um termómetro."""
    on = lambda d, y, lift: (SKULL.point(d, y, lift), SKULL.normal(d, y))
    # A calota por baixo das madeixas, das orelhas para trás e por cima da testa.
    shell(p, "trim", ID, SKULL, (-24, 204), (lambda d: 1.5000 + 0.026 * math.exp(-((d - 90) / 40.0) ** 2) - 0.008 * math.cos(math.radians(2 * d)), 1.6780), 0.0030, 0.006, 0.0024, 30, 12)
    shell(p, "trim", ID, SKULL, (-157, -23), (lambda d: 1.6280 + 0.012 * math.cos(math.radians((d + 90) * 1.3)) - 0.030 * (abs(d + 90) / 67.0) ** 2.4, 1.6780), 0.0060, 0.008, 0.0024, 20, 6)
    # As madeixas de cada lado: da risca (à direita dela) à nuca.
    for s in (-1, 1):
        rows = ((1.6780, 1.6600, 1.6440), (1.6660, 1.6400, 1.6300), (1.6480, 1.6140, 1.6120), (1.6280, 1.5860, 1.5940), (1.6060, 1.5560, 1.5760))
        for k, (ya, yb, yc) in enumerate(rows):
            d0 = -90 + s * (10 + 16 * k)
            seq = [(d0, ya), (-90 + s * (46 + 9 * k), (ya + yb) / 2 + 0.004), (-90 + s * (92 + 4 * k), yb), (-90 + s * 142, (yb + yc) / 2), (-90 + s * 176, yc)]
            pts = [on(d, y, 0.0085) for d, y in seq]
            lock(p, "trim", [q for q, _n in pts], [n for _q, n in pts], 0.0400, 0.0085, 0.55)
        # A madeixa solta à frente da orelha, a enrolar para o queixo.
        seq = [(-90 + s * 52, 1.6280), (-90 + s * 64, 1.5880), (-90 + s * 68, 1.5400), (-90 + s * 66, 1.4960), (-90 + s * 56, 1.4640)]
        pts = [on(d, y, 0.0090 + 0.004 * (i == 4)) for i, (d, y) in enumerate(seq)]
        lock(p, "trim", [q for q, _n in pts], [n for _q, n in pts], 0.0260, 0.0080, 0.10)
    # A franja, varrida para o lado esquerdo dela.
    for d0, d1, y1, w in ((-70, -128, 1.6120, 0.0360), (-74, -112, 1.6260, 0.0320), (-66, -42, 1.6160, 0.0300)):
        seq = [(d0, 1.6720), (lerp(d0, d1, 0.36), 1.6540), (lerp(d0, d1, 0.72), lerp(1.6540, y1, 0.62)), (d1, y1)]
        pts = [on(d, y, 0.0150) for d, y in seq]
        lock(p, "trim", [q for q, _n in pts], [n for _q, n in pts], w, 0.0090, 0.14)
    # O carrapito: três voltas à roda de uma bola, o elástico e o termómetro atravessado.
    m = frame(BUN, (0, 0.55, 1), (1, 0, 0))
    mtube(p, "shell", sub(m, 0, -0.0230, 0), 0.0270, 0.014, 26, bevel=0.004)
    ball(p, "trim", at(m, 0, 0.006, 0), 0.0330, 22)
    for k, (r, h, tilt) in enumerate(((0.0330, -0.004, 0), (0.0290, 0.0130, 14), (0.0170, 0.0280, -10))):
        mring(p, "trim", sub(m, 0, h, 0, rot=(tilt, 0, tilt * 0.5)), r, 0.0125 - 0.0014 * k, 26, 9)
    a, b = at(m, -0.0640, 0.0220, -0.0200), at(m, 0.0660, 0.0040, 0.0240)
    rod(p, "shell", a, b, 0.0056, 12)
    rod(p, "glow", a.lerp(b, 0.10), a.lerp(b, 0.24), 0.0062, 12)
    ball(p, "metal", b, 0.0072, 12)
    mtube(p, "metal", frame(a, a - b), 0.0068, 0.0080, 12)


BAND_AT, BAND_TILT = Vector((0, 1.5450, HZ + 0.0480)), math.radians(40.0)     # de trás das orelhas à raiz da franja


def band_arc(deg, lift):
    """O arco da bandelete: ponto e normal a `deg` da orelha direita (90 = ao alto da testa)."""
    a = math.radians(deg)
    d = Vector((math.cos(a), math.sin(a) * math.cos(BAND_TILT), -math.sin(a) * math.sin(BAND_TILT)))

    def inside(r):
        q = BAND_AT + d * r
        if not SKULL.ys[0] < q.y < SKULL.ys[-1]:
            return False
        cx, cz, w, bf, bb = SKULL.row(q.y)
        return abs((q.x - cx) / w) ** SKULL.n + abs((q.z - cz) / (bf if q.z < cz else bb)) ** SKULL.n < 1.0
    lo, hi = 0.04, 0.20
    for _ in range(26):
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if inside(mid) else (lo, mid)
    return BAND_AT + d * (lo + lift), d


def headband(p):
    """A bandelete de médica: larga, branca, debruada a vermelho, com a cruz à frente e o espelho redondo."""
    count = bn._lod(44, 22)
    a0, a1 = -4.0, 184.0
    path = [band_arc(lerp(a0, a1, i / count), 0.0200) for i in range(count + 1)]
    across = Vector((0, math.sin(BAND_TILT), math.cos(BAND_TILT)))          # a largura: da testa para a nuca
    rows, edges = [], ([], [])
    bm = bmesh.new()
    for i, (c, d) in enumerate(path):
        t = (path[min(count, i + 1)][0] - path[max(0, i - 1)][0]).normalized()
        n = across.cross(t)
        n = (n if n.dot(d) > 0 else -n).normalized()
        k = math.sin(math.pi * i / count)
        w = lerp(0.0110, 0.0300, k ** 0.8)                                   # meia largura
        rows.append([bm.verts.new(c + across * (x * w) + n * y) for x, y in
                     ((-1.0, -0.0040), (-1.0, 0.0010), (-0.82, 0.0044), (-0.40, 0.0060), (0.0, 0.0066), (0.40, 0.0060), (0.82, 0.0044), (1.0, 0.0010), (1.0, -0.0040))])
        for e, s in zip(edges, (-1, 1)):
            e.append(c + across * (s * w) + n * 0.0006)
    m = len(rows[0])
    for a, b in zip(rows, rows[1:]):
        for k in range(m):
            bm.faces.new((a[k], a[(k + 1) % m], b[(k + 1) % m], b[k]))
    bm.faces.new(rows[0])
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add("shell", bm, ID)
    for e in edges:
        hose(p, e[::2] if len(e) > 24 else e, 0.0046, "trim", 8)
    for i in (0, -1):                                                        # as pontas, atrás das orelhas
        ball(p, "trim", path[i][0], 0.0125, 14)
    # A cruz, num botão branco ao alto da testa, virado para quem olha.
    c, d = band_arc(90, 0.0300)
    m = facing(c, Vector((0, 0.42, -0.91)))
    disc = m @ Matrix.Rotation(math.radians(90), 4, "X")
    lathe(p, "shell", disc, [(0.0, -0.0140), (0.0240, -0.0140), (0.0285, -0.0060), (0.0285, 0.0000), (0.0255, 0.0036), (0.0, 0.0050)], 34)
    mring(p, "glow", sub(disc, 0, 0.0016, 0), 0.0272, 0.0022, 34, 6)
    cross(p, sub(m, 0, 0, 0.0050), 0.0185, "trim", 0.0050)
    # O espelho de médico, à direita dela, na sua rótula e virado para cima.
    c, d = band_arc(54, 0.0250)
    hub = c + d * 0.0100
    n = Vector((0.30, 0.34, -0.89)).normalized()
    eye = hub + Vector((0.0080, 0.0200, -0.0140))
    ball(p, "dark", c, 0.0100, 14)
    rod(p, "metal", c, eye - n * 0.0040, 0.0046, 10)
    q = facing(eye, n) @ Matrix.Rotation(math.radians(90), 4, "X")
    lathe(p, "metal", q, [(0.0, -0.0090), (0.0200, -0.0070), (0.0320, 0.0010), (0.0345, 0.0050), (0.0325, 0.0062), (0.0300, 0.0030), (0.0190, -0.0018), (0.0068, -0.0040)], 36)
    lathe(p, "dark", q, [(0.0068, -0.0040), (0.0, -0.0042)], 18)
    mring(p, "trim", sub(q, 0, 0.0048, 0), 0.0345, 0.0024, 36, 6)


def head(p, face_role="face"):
    solid(p, "shell", ID, SKULL, nu=52, nv=18)
    if face_role == "face":
        preview_face(p)
    screen(p, face_role)
    # A linha do maxilar e o queixo.
    for s in (-1, 1):
        hose(p, [SKULL.point(-90 + s * a, y, 0.0004) for a, y in ((84, 1.5040), (66, 1.4720), (44, 1.4520), (24, 1.4440))], 0.0020, "dark", 6)
        # Os ouvidos: o auricular branco com o aro menta e a cruz.
        ear = frame(Vector((s * 0.1090, 1.5420, HZ + 0.004)), (s, 0, -0.06), (0, 1, 0))
        mtube(p, "dark", ear, 0.0300, 0.016, 30, bevel=0.003)
        mtube(p, "shell", sub(ear, 0, 0.0100, 0), 0.0270, 0.012, 30, bevel=0.004)
        mring(p, "glow", sub(ear, 0, 0.0160, 0), 0.0205, 0.0022, 28, 6)
        cross(p, frame(at(ear, 0, 0.0166, 0), (0, 1, 0), (s, 0, 0)), 0.0110, "trim", 0.0030)
    hair(p)
    headband(p)
    # O gancho com a cruz, na franja.
    q, n = SKULL.point(-127, 1.6200, 0.0240), SKULL.normal(-127, 1.6200)
    m = facing(q, n)
    cross(p, sub(m, 0, 0, 0, rot=(0, 0, 12)), 0.0145, "shell", 0.0060)


def neck(p):
    """O pescoço fino: vértebras brancas com os discos escuros, a inclinar-se para a frente, e dois tubos."""
    a, b = Vector((0, 1.3620, 0.0120)), Vector((0, 1.4440, -0.0080))
    axis = b - a
    rod(p, "dark", a, b + axis * 0.10, 0.0225, 22)
    for k in range(4):
        q = a.lerp(b, 0.10 + 0.25 * k)
        mtube(p, "shell", frame(q, axis), 0.0330 - 0.0016 * k, 0.0125, 30, bevel=0.0040)
    mtube(p, "metal", frame(a.lerp(b, -0.02), axis), 0.0360, 0.008, 30, bevel=0.002)
    for s in (-1, 1):
        hose(p, [Vector((s * 0.050, 1.3560, 0.050)), Vector((s * 0.040, 1.3960, 0.040)), Vector((s * 0.034, 1.4500, 0.030))], 0.0052, "glow" if s > 0 else "dark", 8)


# ======================================================================================
# Ombros e braços: as mangas da bata
# ======================================================================================
CAP = Body([(1.2300, 0.219, 0.010, 0.0460, 0.0540, 0.0520), (1.2420, 0.219, 0.010, 0.0510, 0.0600, 0.0580), (1.2820, 0.213, 0.010, 0.0520, 0.0610, 0.0590),
            (1.3180, 0.198, 0.010, 0.0440, 0.0500, 0.0490), (1.3380, 0.182, 0.010, 0.0240, 0.0280, 0.0270)], 2.2)
SLEEVE = Body([(-0.196, 0, 0, 0.0360, 0.0370, 0.0370), (-0.150, 0, 0, 0.0400, 0.0410, 0.0410), (-0.090, 0, 0, 0.0420, 0.0430, 0.0440), (-0.030, 0, 0, 0.0400, 0.0410, 0.0420)], 2.1)


def shoulder(p, side):
    """O ombro da bata: a manga redonda, com a cruz vermelha por cima."""
    M = ID if side > 0 else S
    solid(p, "shell", M, CAP, nu=34, nv=9)
    ring_tube(p, "trim", [M @ CAP.point(d, 1.2330, 0.0010) for d in range(0, 360, 12)], 0.0042, 7)
    q, n = on_body(M, CAP, -28, 1.3120, 0.0010)
    cross(p, facing(q, n, (0, 1, 0)), 0.0200, "trim", 0.0050)
    drum = frame((side * 0.158, SHOULDER.y, SHOULDER.z), (1, 0, 0))
    mtube(p, "dark", drum, 0.0330, 0.050, 26, bevel=0.004)


def upper_arm(p, side):
    F = limb(SHOULDER, ELBOW, side)
    ln = (SHOULDER - ELBOW).length
    R = F.to_3x3()
    ball(p, "dark", at(F, 0, 0, 0), 0.0380, 20)
    rod(p, "dark", at(F, 0, -0.010, 0), at(F, 0, -ln + 0.020, 0), 0.0240, 20)
    for a, b in ((-176, -4), (4, 176)):
        shell(p, "shell", F, SLEEVE, (a, b), (-0.1880, -0.0340), 0.0, 0.007, 0.0028, 14, 8)
    ring_tube(p, "trim", [(F @ Vector((*SLEEVE.point(d, -0.1880, 0.0004), 1))).to_3d() for d in range(0, 360, 15)], 0.0032, 6)
    if side < 0:        # a braçadeira da tensão, com o manómetro e a pera
        for a, b in ((-178, -2), (2, 178)):
            shell(p, "team", F, SLEEVE, (a, b), (-0.1500, -0.0780), 0.0050, 0.007, 0.0024, 14, 4)
        q, n = on_body(F, SLEEVE, -28, -0.114, 0.0060)
        m = frame(q, n, R @ Vector((0, 1, 0)))
        mtube(p, "metal", m, 0.0200, 0.0120, 24, bevel=0.002)
        mtube(p, "label", sub(m, 0, 0.0064, 0), 0.0160, 0.0016, 22)
        rod(p, "trim", at(m, 0, 0.0082, 0), at(m, 0.0080, 0.0082, 0.0100), 0.0012, 6)
        hose(p, [(F @ Vector((*SLEEVE.point(d, v, 0.0090), 1))).to_3d() for d, v in ((-50, -0.146), (-62, -0.165), (-84, -0.150), (-96, -0.110))], 0.0040, "dark", 7)
    else:               # a cruz da manga e o tubo do soro, que vem da mochila para a seringa
        hose(p, [at(F, 0.010, -0.020, 0.052), at(F, 0.006, -0.090, 0.056), at(F, 0.004, -0.170, 0.050), at(F, 0, -ln + 0.010, 0.040)], 0.0056, "glow", 8)


def elbow(p, F):
    ax = sub(F, 0, 0, 0, rot=(0, 0, 90))
    mtube(p, "dark", ax, 0.0330, 0.056, 28, bevel=0.004)
    R = F.to_3x3()
    for s in (-1, 1):
        f = frame(at(F, s * 0.0290, 0, 0), R @ Vector((s, 0, 0)))
        mtube(p, "metal", f, 0.0270, 0.0080, 26, bevel=0.002)
        mtube(p, "trim", sub(f, 0, 0.0056, 0), 0.0170, 0.0060, 22, bevel=0.0018)


CUFF = Body([(-0.206, 0, 0, 0.0420, 0.0430, 0.0430), (-0.180, 0, 0, 0.0430, 0.0440, 0.0440), (-0.110, 0, 0, 0.0410, 0.0420, 0.0430), (-0.036, 0, 0, 0.0370, 0.0380, 0.0390)], 2.1)


def left_forearm(p, F):
    """A manga esquerda: o punho dobrado, com a lanterninha das pupilas presa."""
    R = F.to_3x3()
    rod(p, "dark", at(F, 0, -0.014, 0), at(F, 0, -0.216, 0), 0.0260, 20)
    for a, b in ((-176, -4), (4, 176)):
        shell(p, "shell", F, CUFF, (a, b), (-0.2020, -0.0400), 0.0, 0.007, 0.0028, 14, 8)
        shell(p, "shell", F, CUFF, (a, b), (-0.2020, -0.1640), 0.0060, 0.006, 0.0024, 14, 3)
    for v in (-0.1640, -0.2030):
        ring_tube(p, "trim", [(F @ Vector((*CUFF.point(d, v, 0.0064), 1))).to_3d() for d in range(0, 360, 15)], 0.0026, 6)
    a, b = on_body(F, CUFF, 20, -0.0800, 0.0060)[0], on_body(F, CUFF, 20, -0.1480, 0.0060)[0]
    rod(p, "metal", a, b, 0.0062, 12)
    ball(p, "glow", b, 0.0058, 10)
    mbox(p, "trim", frame(a.lerp(b, 0.30), b - a, R @ Vector((1, 0, 0))), (0.0160, 0.0100, 0.0150), 0.002, 1)
    mtube(p, "metal", sub(F, 0, -0.2160, 0), 0.0290, 0.012, 24, bevel=0.002)


# ---- o antebraço direito: a Seringa de Choque ----
# No referencial do antebraço (u para fora, v para o cotovelo, w para trás; com a arma em frente, w fica
# para baixo). `arm_motion(t)` leva da mão (0) à seringa (1).
LN = (ELBOW - WRIST).length
PORT_V = -0.2060
VIAL, NEEDLE = 0.2000, 0.0820         # quanto avança a ampola, e a agulha para lá dela
VIAL_IN, NEEDLE_IN = 0.0300, 0.1000    # recolhidas para dentro da boca
WING, WING_X = 100.0, 0.0420
DOOR_W = 0.0420                 # as charneiras das abas, por baixo do antebraço
OPEN, AJAR = 62.0, 16.0


def forearm(model, side, sfx):
    F = limb(ELBOW, WRIST, side)
    p = model.part("antebraco" + sfx, "antebraco" + sfx)
    elbow(p, F)
    if side < 0:
        left_forearm(p, F)
        return
    R = F.to_3x3()
    rod(p, "dark", at(F, 0, -0.010, 0), at(F, 0, -0.050, 0), 0.0280, 20)
    mbox(p, "dark", sub(F, 0, -0.1230, 0.0060), (0.074, 0.158, 0.078), 0.016, 3)
    for v in (-0.0480, -0.1980):
        mtube(p, "trim", sub(F, 0, v, 0), 0.0490, 0.014, 32, bevel=0.004)
    # A régua de cima: a cruz e os três níveis da dose. Dentro das abas, duas barras acesas.
    mbox(p, "shell", sub(F, 0, -0.1230, -0.0410), (0.046, 0.132, 0.014), 0.006, 2)
    cross(p, frame(at(F, 0, -0.0880, -0.0482), R @ Vector((0, 1, 0)), R @ Vector((0, 0, -1))), 0.0170, "trim", 0.0040)
    for k in range(3):
        mbox(p, "glow", sub(F, 0, -0.1300 - 0.0180 * k, -0.0484), (0.026, 0.0090, 0.0030), 0.001, 1)
    for s in (-1, 1):
        for w in (-0.012, 0.016):
            mbox(p, "glow", sub(F, s * 0.0380, -0.1230, w), (0.0040, 0.120, 0.0090), 0.0014, 1)
        rod(p, "metal", at(F, s * 0.0300, -0.0540, DOOR_W), at(F, s * 0.0300, -0.1920, DOOR_W), 0.0060, 12)
    ring = sub(F, 0, PORT_V + 0.0010, 0)
    mtube(p, "metal", ring, 0.0440, 0.010, 32, bevel=0.002)
    mtube(p, "rubber", sub(ring, 0, -0.0056, 0), 0.0360, 0.0014, 28)
    for s in (-1, 1):       # as orelhas onde as metades da mão abrem
        mbox(p, "metal", sub(F, s * WING_X, -0.2200, 0), (0.0070, 0.0300, 0.0200), 0.0020, 1)
        rod(p, "dark", at(F, s * WING_X, -LN + 0.0040, -0.0140), at(F, s * WING_X, -LN + 0.0040, 0.0140), 0.0052, 12)


def syringe(model, side, sfx):
    """As peças que se mexem: as duas abas, a ampola e a agulha."""
    if side < 0:
        return
    F = limb(ELBOW, WRIST, side)
    R = F.to_3x3()
    bone = "antebraco" + sfx
    for i, s in enumerate((1, -1)):
        p = model.part(f"aba{i}{sfx}", bone)

        def door(a, b, s=s):
            ang = math.radians(lerp(112, -58, a))       # de baixo (a charneira) para cima
            r = 0.0520 + 0.0040 * math.sin(math.pi * b)
            return Vector((s * (r * math.cos(ang) if abs(math.cos(ang)) > 0 else 0), lerp(-0.1900, -0.0560, b), r * math.sin(ang)))
        skin(p, "shell", F, door, Vector((0, -0.1230, 0)), 0.0060, 0.0026, 12, 7)
        skin(p, "trim", F, lambda a, b, door=door: door(lerp(0.30, 0.62, a), lerp(0.10, 0.90, b)) * 1.0 + Vector((s * 0.0016, 0, 0)), Vector((0, -0.1230, 0)), 0.0040, 0.0014, 5, 5)
        q = (F @ Vector((*(door(0.46, 0.5) + Vector((s * 0.0030, 0, 0))), 1))).to_3d()
        cross(p, frame(q, R @ Vector((0, 1, 0)), R @ Vector((s, 0, 0))), 0.0150, "shell", 0.0040)
    p = model.part("pulso" + sfx, bone)          # o pulso, que recolhe para a ampola passar
    mtube(p, "dark", sub(F, 0, -0.2180, 0), 0.0240, 0.050, 24, bevel=0.003)
    mtube(p, "metal", sub(F, 0, -0.2160, 0), 0.0260, 0.010, 24, bevel=0.002)
    p = model.part("ampola" + sfx, bone)
    j = sub(F, 0, PORT_V + VIAL_IN, 0)
    mtube(p, "glow", sub(j, 0, 0.0720, 0), 0.0285, 0.124, 28)
    for k in range(4):
        mring(p, "shell", sub(j, 0, 0.0320 + 0.0270 * k, 0), 0.0292, 0.0030, 28, 7)
    mtube(p, "shell", sub(j, 0, 0.0060, 0), 0.0330, 0.018, 30, bevel=0.004)
    mtube(p, "metal", sub(j, 0, 0.1360, 0), 0.0320, 0.014, 28, bevel=0.003)
    for s in (-1, 1):           # os dois elétrodos do choque
        rod(p, "hazard", at(j, 0, 0.0040, s * 0.0300), at(j, 0, -0.0240, s * 0.0360), 0.0040, 10)
        ball(p, "glow", at(j, 0, -0.0270, s * 0.0366), 0.0066, 12)
    p = model.part("agulha" + sfx, bone)
    j = sub(F, 0, PORT_V + NEEDLE_IN, 0)
    lathe(p, "trim", j, [(0.0, 0.0140), (0.0250, 0.0140), (0.0270, 0.0090), (0.0270, 0.0020), (0.0150, -0.0160), (0.0110, -0.0260), (0.0, -0.0260)], 26)
    rod(p, "metal", at(j, 0, -0.0240, 0), at(j, 0, -0.0760, 0), 0.0052, 12)
    lathe(p, "metal", sub(j, 0, -0.0760, 0), [(0.0050, 0.0), (0.0030, -0.012), (0.0, -0.020)], 12)


# ---- as mãos: luvas de exame; a direita parte-se ao meio ----
PRONATION = 24.0        # as costas da mão direita para fora, com o polegar à vista de quem está à frente
POSES = dict(br.HAND)
LOOSE = ((-0.0040, -0.0420, -0.0370), (-0.0100, -0.0640, -0.0570), (-0.0180, -0.0880, -0.0660), (-0.0250, -0.1100, -0.0680))     # o polegar solto, ao lado do indicador
HOLD = -22.0        # quanto a mão da prancheta roda no pulso: as costas para fora, o polegar para a frente
PINCH = ((-0.0040, -0.0430, -0.0370), (-0.0100, -0.0640, -0.0590), (-0.0165, -0.0890, -0.0672), (-0.0195, -0.1125, -0.0666))


def hand_frame(side, pronation=PRONATION):
    return limb(WRIST, WRIST - (ELBOW - WRIST), side) @ Matrix.Rotation(math.radians(pronation), 4, "Y") @ Matrix.Scale(HAND, 4)


def mix_pose(a, b, t):
    (fa, ta, ka), (fb, tb, kb) = POSES[a], POSES[b]
    return tuple(lerp(x, y, t) for x, y in zip(fa, fb)), tuple(lerp(x, y, t) for x, y in zip(ta, tb)), lerp(ka, kb, t)


def thumb(points, nail):
    """As três peças do polegar pelos pontos das juntas, com a unha virada para `nail` (referencial da mão)."""
    pts, out = [Vector(q) for q in points], []
    for a, b in zip(pts, pts[1:]):
        y = (a - b).normalized()
        out.append(frame(a, y, Vector(nail).cross(y)))
    return out


def hand_shape(H, pose):
    """A mão numa pose, como no BROTO, mas com o polegar solto à frente do indicador; no punho dobra-se
    por cima dos dedos."""
    out, fist = br.hand_matrices(H, pose), br.hand_matrices(ID, POSES["punho"])
    for k, loose in enumerate(thumb(LOOSE, (0.35, 0, -1))):
        tight = fist[f"polegar{k}"]
        m = loose.to_quaternion().slerp(tight.to_quaternion(), pose[2]).to_matrix().to_4x4()
        m.translation = loose.translation.lerp(tight.translation, pose[2])
        out[f"polegar{k}"] = H @ m
    return out


def hand_rest(side, pose):
    """A mão em repouso. Na pose "prancha" os dedos ficam enrolados por trás da tábua e o polegar
    estende-se por cima da mola, à frente."""
    if pose != "prancha":
        return hand_shape(hand_frame(side), POSES[pose])
    H = hand_frame(side, HOLD)
    out = br.hand_matrices(H, ((42, 66, 34), (0, 0), 0.0))
    for k, m in enumerate(thumb(PINCH, (0, 0, -1))):
        out[f"polegar{k}"] = H @ m
    return out


def phalanx(p, m, length, width, height, last):
    mtube(p, "metal", sub(m, rot=(90, 0, 0)), height * 0.38, width * 1.03, 12)
    c = sub(m, 0, -length / 2, 0)
    mbox(p, "label", c, (height * 0.96, length * 0.96, width * 0.96), 0.0070 if last else 0.0056, 3)
    if not last:
        mbox(p, "shell", sub(c, height * 0.34, 0.0004, 0), (height * 0.42, length * 0.70, width * 0.84), 0.0042, 2)


def palm_half(p, H, s):
    """Meia palma: a de `s` = -1 leva o indicador e o médio, a outra o anelar e o mindinho."""
    palm = sub(H, 0, -0.056, 0)
    mbox(p, "label", sub(palm, 0, 0, s * 0.0215), (0.034, 0.074, 0.0420), 0.0110, 3)
    mbox(p, "shell", sub(palm, 0.0150, 0.004, s * 0.0205), (0.0120, 0.054, 0.0350), 0.0056, 3)
    mbox(p, "metal", sub(palm, 0, 0.004, s * 0.0016), (0.0240, 0.050, 0.0022), 0.0006, 1)          # a face do corte, com o encaixe
    mbox(p, "trim", sub(palm, 0.0214, 0.004, s * 0.0110), (0.0030, 0.0110, 0.0170), 0.0006, 1)       # meia cruz em cada metade
    mbox(p, "trim", sub(palm, 0.0214, 0.004, s * 0.0055), (0.0030, 0.0340, 0.0060), 0.0006, 1)
    mbox(p, "dark", sub(H, 0, -0.0100, s * 0.0160), (0.0300, 0.0240, 0.0250), 0.0050, 2)


def hand(model, side, sfx, pose="solta"):
    bone = "mao" + sfx
    rest = hand_rest(side, pose)
    H = rest["palma"]
    if side > 0:
        for i, s in enumerate((-1, 1)):
            palm_half(model.part(f"meia{i}{sfx}", bone), H, s)
    else:
        p = model.part("palma" + sfx, bone)
        for s in (-1, 1):
            palm_half(p, H, s)
        mtube(p, "dark", sub(H, 0, 0.002, 0), 0.0220, 0.034, 20, bevel=0.003)
    for i, lengths in enumerate(br.DIGITS):
        for k, length in enumerate(lengths):
            phalanx(model.part(f"dedo{i}{k}{sfx}", bone), rest[f"dedo{i}{k}"], length, 0.0184, 0.0180, k == 2)
    p = model.part("polegar0" + sfx, bone)
    base = rest["polegar0"]
    mbox(p, "label", sub(base, 0, -0.015, 0), (0.0190, 0.034, 0.0210), 0.0075, 3)
    for k, length in enumerate(br.THUMB):
        phalanx(model.part(f"polegar{k + 1}{sfx}", bone), rest[f"polegar{k + 1}"], length, 0.0196, 0.0186, k == 1)


def clipboard(p, side=-1):
    """A prancheta dos doentes: a mão esquerda segura-a pela mola, com o polegar à frente e os dedos
    atrás, e a folha virada para quem olha."""
    H = hand_frame(side, HOLD)
    n = (H.to_3x3() @ Vector((0, 0, -1))).normalized()
    m = facing(at(H, -0.0190, -0.1080, -0.0452), n) @ T(0, -0.0830, 0)
    mbox(p, "rust", m, (0.140, 0.198, 0.0070), 0.0030, 2)
    mbox(p, "shell", sub(m, 0, -0.0060, 0.0042), (0.122, 0.172, 0.0016), 0.0004, 1)
    mbox(p, "metal", sub(m, 0, 0.0860, 0.0070), (0.054, 0.020, 0.0080), 0.002, 1)
    cross(p, sub(m, -0.0420, 0.0500, 0.0056), 0.0100, "trim", 0.0012)
    for k in range(3):
        mbox(p, "dark", sub(m, 0.0140, 0.0560 - 0.0120 * k, 0.0054), (0.074, 0.0030, 0.0008), 0.0002, 1)
    hose(p, [at(m, lerp(-0.052, 0.052, k / 48), -0.0060 + 0.0260 * beat(k / 48), 0.0054) for k in range(49)], 0.0014, "trim", 5, 0.004)
    for k in range(3):
        mbox(p, "dark", sub(m, -0.0060, -0.0480 - 0.0120 * k, 0.0054), (0.092 - 0.020 * (k == 2), 0.0030, 0.0008), 0.0002, 1)


def about(q, turn):
    return T(*q) @ turn @ T(*-Vector(q))


def wing(i, a):
    """A metade `i` da mão a abrir para o seu lado, `a` graus (referencial do antebraço)."""
    s = -1 if i == 0 else 1
    return about((s * WING_X, -LN + 0.0020, 0), Matrix.Rotation(math.radians(s * a), 4, "Z"))


def arm_motion(t, side=1, pose="solta", fire=0.0):
    """A transformação do braço direito: {peça: deslocação}, em coordenadas do corpo em repouso."""
    F = limb(ELBOW, WRIST, side)
    Fi = F.inverted()
    fist, split = ease(t, 0.00, 0.13), ease(t, 0.14, 0.36)
    doors = OPEN * ease(t, 0.28, 0.46) - (OPEN - AJAR) * ease(t, 0.70, 0.90)
    out = {
        "pulso": F @ T(0, 0.0560 * ease(t, 0.14, 0.36), 0) @ Fi,
        "ampola": F @ T(0, -VIAL * ease(t, 0.40, 0.66), 0) @ Fi,
        "agulha": F @ T(0, -(VIAL + NEEDLE) * ease(t, 0.44, 0.82) + 0.020 * fire, 0) @ Fi,
    }
    for i, s in enumerate((1, -1)):
        out[f"aba{i}"] = F @ about((s * 0.0300, 0, DOOR_W), Matrix.Rotation(math.radians(-s * doors), 4, "Y")) @ Fi
    turn = PRONATION + (90.0 - PRONATION) * fist
    H = T(0, -LN, 0) @ Matrix.Rotation(math.radians(turn), 4, "Y") @ Matrix.Scale(HAND, 4)
    shape = mix_pose(pose, "punho", fist * 0.92)
    rest = hand_rest(side, "solta")
    for i in (0, 1):
        now = hand_shape(F @ wing(i, WING * split) @ H, shape)
        out[f"meia{i}"] = now["palma"] @ rest["palma"].inverted()
        for k in (0, 1) if i == 0 else (2, 3):
            for j in range(3):
                out[f"dedo{k}{j}"] = now[f"dedo{k}{j}"] @ rest[f"dedo{k}{j}"].inverted()
        if i == 0:
            for j in range(3):
                out[f"polegar{j}"] = now[f"polegar{j}"] @ rest[f"polegar{j}"].inverted()
    return out


# ======================================================================================
# Pernas
# ======================================================================================
THIGH = Body([(-0.334, 0, 0, 0.0380, 0.0420, 0.0400), (-0.290, 0, 0, 0.0440, 0.0480, 0.0470), (-0.190, 0.002, 0, 0.0520, 0.0560, 0.0550),
              (-0.110, 0.005, 0, 0.0550, 0.0580, 0.0600), (-0.076, 0.008, 0, 0.0500, 0.0520, 0.0540), (-0.062, 0.010, 0, 0.0400, 0.0420, 0.0430)], 2.2)
SHIN = Body([(-0.322, 0, 0, 0.0300, 0.0310, 0.0320), (-0.270, 0, 0, 0.0330, 0.0340, 0.0380), (-0.180, 0, 0, 0.0400, 0.0400, 0.0540),
             (-0.100, 0, 0, 0.0420, 0.0420, 0.0580), (-0.050, 0, 0, 0.0380, 0.0390, 0.0460)], 2.2)


def thigh(p, side):
    """A coxa: a bola de titânio no centro da anca, o colo inclinado e a haste, e as chapas esguias."""
    F = limb(HIP, KNEE, side)
    ln = (HIP - KNEE).length
    R = F.to_3x3()
    ball(p, "metal", at(F, 0, 0, 0), 0.0345, 26)
    neck_ = at(F, 0.0300, -0.0400, 0)
    lathe(p, "metal", frame(at(F, 0.0100, -0.0135, 0), neck_ - at(F, 0, 0, 0)), [(0.0190, 0.0), (0.0140, 0.010), (0.0130, 0.022), (0.0180, 0.036)], 20)
    mbox(p, "metal", sub(F, 0.0290, -0.0480, 0), (0.030, 0.034, 0.040), 0.010, 3)
    for w in (-0.012, 0.012):
        bolt(p, at(F, 0.0440, -0.0470, w), R @ Vector((1, 0, 0)), 0.0055, washer=False)
    solid(p, "dark", F, THIGH, lift=-0.0060, nu=28, nv=10)
    for a, b in ((-168, -14), (12, 166)):
        shell(p, "shell", F, THIGH, (a, b), (-0.3200, -0.0700), 0.0, 0.007, 0.0030, 16, 10)
    # A risca vermelha ao comprido, por fora, com a luz menta.
    skin(p, "trim", F, lambda u, v: THIGH.point(lerp(-10, 9, u), lerp(-0.3000, -0.0880, v), -0.0010), Vector((0, -0.2, 0)), 0.0060, 0.0016, 3, 10)
    skin(p, "glow", F, lambda u, v: THIGH.point(lerp(-3.4, 2.4, u), lerp(-0.2100, -0.1500, v), 0.0006), Vector((0, -0.18, 0)), 0.0030, 0.0008, 2, 3)
    for u in (-0.030, 0.030):
        mbox(p, "dark", sub(F, u, -ln + 0.012, 0), (0.0110, 0.056, 0.044), 0.005, 3)


def shin(p, side):
    F = limb(KNEE, ANKLE, side)
    ln = (KNEE - ANKLE).length
    R = F.to_3x3()
    mtube(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0330, 0.054, 28, bevel=0.004)
    for s in (-1, 1):
        f = frame(at(F, s * 0.0370, 0, 0), R @ Vector((s, 0, 0)))
        mtube(p, "metal", f, 0.0260, 0.0070, 26, bevel=0.002)
        mtube(p, "trim", sub(f, 0, 0.0050, 0), 0.0150, 0.0060, 20, bevel=0.0016)
    # A joelheira redonda, com a cruz.
    cap = lambda x, y: Vector((0.0400 * math.sin(math.radians(72 * x)) / math.sin(math.radians(72)), 0.0420 * y,
                               -0.0180 - 0.0300 * math.cos(math.radians(72 * x)) * (1 - 0.40 * abs(y) ** 2.2)))
    oval(p, "trim", F, cap, Vector((0, 0, 0)), round_edge(2.3), 0.010, 0.0040, 36, 6)
    q = (F @ Vector((*cap(0, 0), 1))).to_3d()
    cross(p, frame(q, R @ Vector((0, 1, 0)), R @ Vector((0, 0, -1))), 0.0150, "shell", 0.0050)
    solid(p, "dark", F, SHIN, lift=-0.0060, nu=26, nv=10)
    for a, b in ((-172, -8), (8, 172)):
        shell(p, "shell", F, SHIN, (a, b), (-0.2860, -0.0540), 0.0, 0.007, 0.0030, 16, 10)
    skin(p, "glow", F, lambda u, v: SHIN.point(lerp(-93, -87, u), lerp(-0.2100, -0.1100, v), 0.0006), Vector((0, -0.16, 0)), 0.0030, 0.0008, 2, 4)
    for a, b in ((-179, -1), (1, 179)):        # a meia
        shell(p, "trim", F, SHIN, (a, b), (-0.3120, -0.2920), 0.0020, 0.006, 0.0020, 14, 2)
    mtube(p, "metal", sub(F, 0, -ln + 0.022, 0), 0.0210, 0.044, 22)


BOOT = tuple((w * 0.98, a * 0.90, h * 0.86) for w, a, h in br.BOOT)
G = -ANKLE.y
SOLE_V = G + 0.034
TOE_HINGE = (G + 0.040, -0.0980)
BOOT_NAMES = ("BOOT", "G", "SOLE_V", "TOE_HINGE")


@contextmanager
def boots():
    saved = {n: getattr(br, n) for n in BOOT_NAMES}
    for n in BOOT_NAMES:
        setattr(br, n, globals()[n])
    try:
        yield
    finally:
        for n, v in saved.items():
            setattr(br, n, v)


def foot(p, side):
    """Os ténis brancos de quem anda o dia todo: sola grossa, risca vermelha e atacadores."""
    with boots():
        F = bn.foot_frame(side, LEG)
        hv, hw = TOE_HINGE
        end = BOOT[-1][0]
        br.sole(p, F, hw + 0.002, end + 0.004, G, G + 0.016, "rubber", 0.004)
        br.sole(p, F, hw + 0.002, end + 0.004, G + 0.016, SOLE_V + 0.004, "label", 0.005)
        bn.hull(p, "dark", F, [br.boot(d, w, -0.008) for w in (hw + 0.012, -0.034, 0.0, 0.034, 0.066) for d in (2, 40, 90, 140, 178)])
        br.boot_part(p, "shell", F, hw + 0.003, -0.0230, 0.0, 0.010, 0.0036, nv=7)
        br.boot_part(p, "shell", F, 0.0190, end - 0.0002, 0.0, 0.010, 0.0036, nv=10)
        for a, b in ((3, 46), (134, 177)):
            skin(p, "trim", F, lambda s, t, a=a, b=b: br.boot(lerp(a, b, s), lerp(0.0280 + 0.02 * s, 0.0460 + 0.02 * s, t), 0.0014), Vector((0, SOLE_V, 0.04)), 0.0040, 0.0010, 6, 2)
        for w in (hw + 0.020, hw + 0.042):
            hose(p, [(F @ Vector((*br.boot(d, w, 0.0026), 1))).to_3d() for d in (60, 80, 100, 120)], 0.0036, "trim", 7)
        mbox(p, "dark", sub(F, 0, -0.012, 0), (0.054, 0.054, 0.036), 0.010, 3)
        ax = sub(F, 0, 0, 0, rot=(0, 0, 90))
        mtube(p, "dark", ax, 0.0260, 0.060, 24, bevel=0.003)
        for s in (-1, 1):
            mtube(p, "metal", frame(at(F, s * 0.0330, 0, 0), F.to_3x3() @ Vector((s, 0, 0))), 0.0200, 0.0070, 22, bevel=0.002)


def toe(p, side):
    with boots():
        F = bn.foot_frame(side, LEG)
        hv, hw = TOE_HINGE
        tip = BOOT[0][0]
        br.sole(p, F, tip - 0.002, hw - 0.002, G, G + 0.016, "rubber", 0.004)
        br.sole(p, F, tip - 0.002, hw - 0.002, G + 0.016, SOLE_V + 0.004, "label", 0.005)
        skin(p, "trim", F, lambda s, t: br.boot(lerp(1, 179, s), lerp(tip + 0.0002, -0.1620, t), 0.0020), Vector((0, SOLE_V, -0.175)), 0.010, 0.0034, 24, 7)
        skin(p, "shell", F, lambda s, t: br.boot(lerp(1, 179, s), lerp(-0.1605, hw - 0.0030, t)), Vector((0, SOLE_V, -0.13)), 0.010, 0.0034, 22, 6)
        mtube(p, "metal", sub(F, 0, hv, hw, rot=(0, 0, 90)), 0.0070, 0.128, 14)


# ======================================================================================
# O modelo inteiro
# ======================================================================================
def build_body(model, face_role="face"):
    head(model.part("cabeca", "cabeca"), face_role)
    neck(model.part("pescoco", "pescoco"))
    torso(model.part("peito", "peito"))
    back(model.part("costas", "peito"))
    waist(model.part("cintura", "bacia"))
    pelvis(model.part("bacia", "bacia"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model, side, sfx)
        syringe(model, side, sfx)
        hand(model, side, sfx, "solta" if side > 0 else "prancha")
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)
    clipboard(model.part("prancheta", "mao.L"))


def bones():
    out = [
        ("bacia", None, Vector((0, 0.832, 0.010)), Vector((0, 0.914, 0.012))),
        ("peito", "bacia", Vector((0, 0.914, 0.012)), Vector((0, 1.352, 0.020))),
        ("pescoco", "peito", Vector((0, 1.362, 0.012)), Vector((0, 1.444, -0.008))),
        ("cabeca", "pescoco", Vector((0, 1.444, -0.008)), Vector((0, 1.680, 0.0))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = bn.foot_frame(side, LEG)
        hinge = at(fm, 0, *TOE_HINGE)
        out += [("braco" + sfx, "peito", sh, el), ("antebraco" + sfx, "braco" + sfx, el, wr),
                ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.14),
                ("coxa" + sfx, "bacia", hp, kn), ("canela" + sfx, "coxa" + sfx, kn, an),
                ("pe" + sfx, "canela" + sfx, an, hinge), ("dedos" + sfx, "pe" + sfx, hinge, at(fm, 0, G + 0.04, -0.205))]
    return out


ARM_PIECES = ("antebraco", "aba", "pulso", "ampola", "agulha", "meia", "dedo", "polegar")
CLOSE_UPS = (
    ("cara", (0.0, 1.520, -0.04), (-0.34, 0.05, -0.94), 1.55), ("frente", (0.0, 1.520, -0.04), (0.0, 0.02, -1.0), 1.55),
    ("nuca", (0.0, 1.520, 0.02), (0.72, 0.16, 0.68), 1.75), ("perfil", (0.0, 1.520, 0.02), (-1.0, 0.03, -0.06), 1.60), ("peito", (0.0, 1.150, 0.0), (-0.36, 0.10, -0.92), 2.00),
    ("ancas", (0.0, 0.830, 0.0), (-0.66, 0.06, -0.76), 1.70), ("costas", (0.0, 1.280, 0.10), (0.56, 0.16, 0.82), 2.60),
    ("mao", (-0.290, 0.700, -0.02), (-0.80, 0.06, -0.60), 1.70), ("maod", (0.300, 0.745, -0.02), (0.30, 0.05, -0.95), 1.15), ("maoe", (-0.296, 0.700, -0.05), (-0.12, 0.06, -0.99), 1.35), ("perna", (-0.122, 0.300, 0.0), (-0.70, 0.08, -0.72), 2.10),
)

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
