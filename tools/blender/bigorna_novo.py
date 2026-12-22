"""BIGORNA novo: a máquina de carregar e escavar pesos, com o esqueleto construído pelas regras do BIT.

    python3 tools/blender/bigorna_novo.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)
    python3 tools/blender/bigorna_novo.py couraca <pasta>              # a ultimate: a armadura de um tijolo

Forte e robusto: 1,80 m até ao teto da cabine e 1,2 m de largura (o BIT tem 2,0 m e é esguio). Visto de
lado, o peito sai para a frente, a cintura recua e os depósitos fazem o contrapeso atrás, como num
halterofilista. É uma escavadora em forma de homem: a cabeça é a cabine, com o para-brisas a fazer de
visor; os braços são lanças com cilindros hidráulicos; os pés são lagartas.

As ancas são só dele: a coroa giratória de uma escavadora, dentada e aparafusada, onde o tronco assenta,
e um redutor de lagarta de cada lado, com oito parafusos.

A perfuradora: os cinco gomos amarelos que forram o antebraço levantam-se e abrem como uma garra de
sucata; o punho recolhe e sai o trado; os gomos fecham-se à volta dele, agora com o lado de aço para fora,
e formam a broca, que roda. Na mão esquerda carrega uma bigorna de 40 quilos como se nada fosse.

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
from bit_novo import S, T, ball, bolt, clamp, dome, hose, limb, mirror  # noqa: E402
from broto_novo import Body, band, ease, gear, lerp, on_body, oval, ring_tube, round_edge, shell, skin, solid, stem  # noqa: E402
import mech_kit as mk  # noqa: E402
import robot_kit as rk  # noqa: E402
from mech_kit import at, frame, lathe, mbox, mring, plane, rod, serial, sub  # noqa: E402

NAME = "BIGORNA"
HEIGHT = 1.90
PALETTE = {
    "shell": "f2b41a", "trim": "3a3f47", "dark": "22252b", "metal": "a3aab2", "rubber": "141518", "screen": "0a0d10",
    "glow": "ff9f2e", "team": "72ddc6", "hazard": "f2c230", "label": "efe8d8", "rust": "7a4a2c",
}
FINISH = {"metal": (0.34, 0.85), "shell": (0.40, 0.0), "trim": (0.48, 0.25), "rubber": (0.8, 0.0)}

HIP = Vector((0.155, 0.800, 0.004))
KNEE = Vector((0.172, 0.474, -0.022))
ANKLE = Vector((0.184, 0.168, 0.020))
SHOULDER = Vector((0.378, 1.402, 0.020))
ELBOW = Vector((0.446, 1.090, 0.046))
WRIST = Vector((0.476, 0.788, -0.026))
TOE_OUT = 9.0
HAND = 1.42
HEAD_SCALE = 1.12
ID = Matrix.Identity(4)
LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}


# ======================================================================================
# Peças de máquina pesada
# ======================================================================================
def mtube(p, role, m, radius, length, detail=16, radius2=None, bevel=0.0, caps=True):
    """O tubo do kit; no jogo, os pequenos vão sem o canto quebrado, que no telemóvel não se vê."""
    mk.mtube(p, role, m, radius, length, detail, radius2, 0.0 if rk.DETAIL < 1 and radius < 0.050 else bevel, caps)


def ram(p, a, b, r, out=0.42, role="trim"):
    """Cilindro hidráulico: a camisa sai de `a`, a haste cromada acaba em `b`; olhais, bucim e ligação."""
    a, b = Vector(a), Vector(b)
    d = b - a
    q = a.lerp(b, 1 - out)
    rod(p, role, a, q, r, 20)
    mtube(p, "dark", frame(q, d), r * 1.18, r * 0.75, 20, bevel=r * 0.12)
    mtube(p, "dark", frame(a.lerp(b, 0.07), d), r * 1.14, r * 0.70, 20, bevel=r * 0.12)
    rod(p, "metal", q, b, r * 0.54, 16)
    for c in (a, b):
        ball(p, "dark", c, r * 1.02, 14)


def pin(p, q, n, r):
    """A ponta de um pino grosso: anilha, pino, chapa de travamento com dois parafusos e o copo de massa."""
    m = frame(q, n)
    mtube(p, "dark", m, r * 1.42, 0.012, 28, bevel=0.003)
    mtube(p, "metal", sub(m, 0, 0.0100, 0), r, 0.016, 26, bevel=0.003)
    mbox(p, "trim", sub(m, 0, 0.0190, 0, rot=(0, 35, 0)), (r * 1.62, 0.0045, r * 0.50), 0.0015, 1)
    for s in (-1, 1):
        k = sub(m, 0, 0.0200, 0, rot=(0, 35, 0))
        bolt(p, at(k, s * r * 0.58, 0.0010, 0), n, r * 0.17, washer=False)
    ball(p, "shell", at(m, 0, 0.0225, 0), r * 0.15, 8)


def nut(p, role, m, radius, height):
    mtube(p, role, m, radius, height, 6, bevel=min(0.004, height * 0.16))


def stripes(p, m, body, d0, d1, y0, y1, lift, n, slant=10.0, thick=0.008, first=0):
    """Faixa de perigo inclinada sobre um `Body`: `n` riscas amarelas e escuras à vez."""
    step = (d1 - d0) / n
    c = body.row((y0 + y1) / 2)
    inside = Vector((c[0], (y0 + y1) / 2, c[1]))
    for k in range(n):
        a = d0 + step * k
        skin(p, "hazard" if (k + first) % 2 else "dark", m, lambda s, t, a=a: body.point(a + step * s + slant * (t - 0.5), lerp(y0, y1, t), lift), inside,
             thick, 0.0008, 3, 1)


def flat_stripes(p, m, width, height, n, depth=0.003):
    """Riscas escuras inclinadas numa chapa amarela plana (`m`: Z para fora)."""
    w = width / n
    for k in range(n):
        x = -width / 2 + w * (k + 0.5)
        h, q = height / 2, w * 0.28
        bn.prism(p, "dark", sub(m, x, 0, 0), [(-q - h * 0.5, -h), (q - h * 0.5, -h), (q + h * 0.5, h), (-q + h * 0.5, h)], depth, 0.0)


def auger(p, role, m, r0, r1, length, turns, thick=0.006):
    """Trado: a chapa em hélice à volta do Y local, para o -Y; `r1` = (raio no começo, no fim)."""
    n = max(10, int(turns * bn._lod(18, 9)))
    bm = bmesh.new()
    rows = []
    for k in range(n + 1):
        t = k / n
        a, y, r = turns * math.tau * t, -length * t, lerp(r1[0], r1[1], t)
        c, s = math.cos(a), math.sin(a)
        rows.append([bm.verts.new((rr * c, y + h, rr * s)) for rr, h in ((r0, thick / 2), (r, thick * 0.2), (r, -thick * 0.2), (r0, -thick / 2))])
    for a, b in zip(rows, rows[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    bm.faces.new(rows[0])
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, m)


# ======================================================================================
# Ancas (só dele): a coroa giratória e os redutores de lagarta
# ======================================================================================
def pelvis(p):
    ring = T(0, 0.922, 0.022)
    mtube(p, "dark", sub(ring, 0, -0.026, 0), 0.196, 0.020, 44, bevel=0.004)
    gear(p, "metal", ring, 0.214, 36, 0.032)
    mtube(p, "trim", sub(ring, 0, 0.0230, 0), 0.186, 0.018, 44, bevel=0.004)
    for k in range(16):
        a = math.radians(22.5 * k)
        nut(p, "metal", sub(ring, 0.172 * math.cos(a), 0.0350, 0.172 * math.sin(a)), 0.0110, 0.0100)
    # O chassis fundido, com o para-choques à frente e o gancho de reboque.
    mbox(p, "dark", T(0, 0.838, 0.008), (0.250, 0.128, 0.210), 0.034, 3)
    mbox(p, "trim", T(0, 0.800, 0.006), (0.200, 0.090, 0.180), 0.030, 3)
    front = lambda x, y: Vector((0.118 * x, 0.832 + 0.056 * y, -0.118 - 0.016 * (1 - x * x) - 0.010 * y))
    oval(p, "shell", ID, front, (0, 0, -1), round_edge(4.0), 0.016, 0.0050, 44, 5)
    m = frame((0, 0.858, -0.1405), (0, 1, 0), (0, 0.18, -1))
    flat_stripes(p, m, 0.176, 0.026, 7, 0.0030)
    for s in (-1, 1):
        q = Vector((s * 0.088, 0.812, -0.1330))
        mbox(p, "metal", T(*q), (0.012, 0.026, 0.030), 0.003, 1)
        mring(p, "metal", frame(q + Vector((0, -0.0100, -0.0190)), (1, 0, 0)), 0.0190, 0.0085, 22, 10)
    back = lambda x, y: Vector((0.120 * x, 0.838 + 0.060 * y, 0.118 + 0.018 * (1 - x * x)))
    oval(p, "shell", ID, back, (0, 0, 1), round_edge(4.0), 0.016, 0.0050, 44, 5)
    hitch = [Vector((0, 0.806, 0.120)), Vector((0, 0.788, 0.150)), Vector((0, 0.796, 0.184)), Vector((0, 0.822, 0.190)), Vector((0, 0.836, 0.174))]
    mbox(p, "trim", T(0, 0.806, 0.128), (0.052, 0.040, 0.030), 0.008, 2)
    stem(p, "metal", hitch, 0.0120, 0.0075, 12)
    for s in (-1, 1):
        mbox(p, "glow", T(s * 0.076, 0.846, 0.138), (0.034, 0.016, 0.008), 0.003, 1)
        # O redutor: a tampa amarela por fora da coxa, com oito parafusos e o bujão do óleo.
        ax = frame((0, HIP.y, HIP.z), (s, 0, 0))
        mtube(p, "metal", sub(ax, 0, 0.155, 0), 0.0420, 0.170, 24)
        mtube(p, "dark", sub(ax, 0, 0.2210, 0), 0.0900, 0.020, 36, bevel=0.004)
        mtube(p, "shell", sub(ax, 0, 0.2440, 0), 0.0830, 0.032, 36, radius2=0.0700, bevel=0.007)
        for k in range(8):
            a = math.radians(45 * k)
            nut(p, "metal", sub(ax, 0.0590 * math.cos(a), 0.2620, 0.0590 * math.sin(a)), 0.0085, 0.0080)
        mtube(p, "trim", sub(ax, 0, 0.2640, 0), 0.0340, 0.018, 28, bevel=0.004)
        nut(p, "metal", sub(ax, 0, 0.2760, 0), 0.0170, 0.0100)
        # Os cilindros que travam o tronco à bacia, na diagonal.
        ram(p, (s * 0.100, 0.868, -0.105), (s * 0.150, 1.010, -0.128), 0.0190, 0.45)


# ======================================================================================
# Tronco
# ======================================================================================
TRUNK = Body([
    (0.950, 0, 0.040, 0.168, 0.146, 0.122), (1.000, 0, 0.030, 0.198, 0.168, 0.134), (1.070, 0, 0.014, 0.238, 0.200, 0.156),
    (1.160, 0, -0.004, 0.284, 0.232, 0.186), (1.270, 0, -0.012, 0.318, 0.254, 0.206), (1.370, 0, 0.000, 0.326, 0.240, 0.206),
    (1.445, 0, 0.018, 0.300, 0.196, 0.186), (1.492, 0, 0.028, 0.240, 0.142, 0.146), (1.515, 0, 0.032, 0.170, 0.096, 0.104)], 3.0)
NECK = [Vector((0, 1.496, 0.026)), Vector((0, 1.532, -0.004)), Vector((0, 1.592, -0.030))]


def torso(p):
    solid(p, "dark", ID, TRUNK, lift=-0.0110, nu=48, nv=16)
    # Os flancos e as costas em chapa amarela, com a junta a meio altura.
    for s in (1, -1):
        turn = (lambda a, b: (a, b)) if s > 0 else (lambda a, b: (180 - b, 180 - a))
        shell(p, "shell", ID, TRUNK, turn(-26, 52), (1.130, 1.300), 0.0, 0.012, 0.0040, 12, 6)
        shell(p, "shell", ID, TRUNK, turn(-26, 88), (1.308, 1.470), 0.0, 0.012, 0.0040, 16, 7)
        shell(p, "trim", ID, TRUNK, turn(-60, 88), (0.985, 1.120), 0.0, 0.010, 0.0036, 18, 5)
        # O capô do peito, a transbordar, com o puxador, as grelhas e as dobradiças.
        hood = lambda x, y, lift=0.0, s=s: TRUNK.point(-90 + s * (42 + 24 * x), 1.322 + 0.112 * y, 0.0150 + 0.0120 * (1 - x * x) * (1 - y * y) + lift)
        oval(p, "shell", ID, hood, Vector((0, 1.30, 0)), round_edge(4.6), 0.024, 0.0070, 56, 7)
        for k in range(3):
            y = -0.62 + 0.17 * k
            hose(p, [hood(x, y, 0.0010) for x in (-0.52, -0.18, 0.18, 0.52)], 0.0052, "dark", 6)
        a, b = hood(-0.50, 0.42, 0.016), hood(0.10, 0.42, 0.016)
        stem(p, "metal", [hood(-0.50, 0.42), a, b, hood(0.10, 0.42)], 0.0062, 0.0062, 10)
        for y in (-0.55, 0.55):
            q = hood(0.94, y, 0.0040)
            mtube(p, "metal", frame(q, (0, 1, 0)), 0.0105, 0.048, 14, bevel=0.002)
        for x, y in ((-0.76, 0.74), (0.70, 0.80), (-0.76, -0.80), (0.70, -0.82)):
            q = hood(x, y)
            bolt(p, q, (hood(x, y, 0.01) - q).normalized(), 0.0085)
        # A clavícula, da gola ao ombro.
        shell(p, "shell", ID, TRUNK, turn(-79, -27), (1.4500, 1.5020), 0.0010, 0.012, 0.0045, 12, 5)
        for d in (-72, -36):
            q, n = on_body(ID, TRUNK, d if s > 0 else 180 - d, 1.4600, 0.0010)
            bolt(p, q, n, 0.0080)
    core(p)
    number_plate(p)
    weights(p)
    # O colarinho de borracha com a braçadeira, e os olhais de içar em cima.
    collar = frame(NECK[0], NECK[1] - NECK[0], (0, 0, 1))
    mtube(p, "trim", collar, 0.1420, 0.034, 40, radius2=0.1240, bevel=0.006)
    for s in (-1, 1):
        m = T(s * 0.205, 1.482, 0.030)
        mbox(p, "metal", m, (0.022, 0.030, 0.062), 0.004, 2)
        mring(p, "metal", frame((s * 0.205, 1.514, 0.030), (1, 0, 0)), 0.0220, 0.0085, 24, 10)
        ram(p, (s * 0.170, 1.448, 0.150), (s * 0.318, 1.428, 0.118), 0.0220, 0.40)


def chest(x, y, lift=0.0):
    """A frente do peito em (x, y), com o x em metros."""
    _cx, cz, a, bf, _bb = TRUNK.row(y)
    return Vector((x, y, cz - bf * max(0.0, 1 - (abs(x) / a) ** TRUNK.n) ** (1 / TRUNK.n) - lift))


def core(p):
    """O núcleo: a grelha da fornalha, com quatro barras em brasa entre os capôs."""
    f = lambda x, y, lift=0.0: chest(0.0900 * x, 1.292 + 0.098 * y, 0.0100 + lift)
    oval(p, "trim", ID, f, Vector((0, 1.29, 0)), round_edge(5.0), 0.020, 0.0060, 44, 4)
    oval(p, "dark", ID, lambda x, y: f(0.80 * x, 0.80 * y, 0.0024), Vector((0, 1.29, 0)), round_edge(5.0), 0.006, 0.0020, 40, 3)
    for k in range(4):
        x = -0.51 + 0.34 * k
        skin(p, "glow", ID, lambda s, v, x=x: f(x + 0.21 * (s - 0.5), lerp(-0.62, 0.62, v), 0.0075), Vector((0, 1.29, 0)), 0.008, 0.0030, 2, 6)
    for x, y in ((-0.90, 0.90), (0.90, 0.90), (-0.90, -0.90), (0.90, -0.90)):
        bolt(p, f(x * 0.95, y * 0.95), (0, 0, -1), 0.0085)


def number_plate(p):
    """A chapa de matrícula, por cima da grelha."""
    f = lambda x, y, lift=0.0: chest(0.0800 * x, 1.4330 + 0.0290 * y, 0.0080 + lift)
    oval(p, "shell", ID, f, Vector((0, 1.40, 0)), round_edge(6.0), 0.012, 0.0036, 40, 3)
    n = (f(0.1, 0) - f(-0.1, 0)).cross(f(0, 0.2) - f(0, -0.2)).normalized()
    n = n if n.z < 0 else -n
    c = f(0, 0) + n * 0.0014
    serial(p, plane(c, n, (-1, 0, 0)), "03", 0.040, "dark", 0.0032)
    for s in (-1, 1):
        bolt(p, f(s * 0.78, 0), n, 0.0070)


def weights(p):
    """A barriga: três contrapesos de aço empilhados, como os abdominais, com as mangueiras dos lados."""
    for k, y in enumerate((1.142, 1.076, 1.012)):
        c, h = TRUNK.row(y), 0.0275
        z = c[1] - c[3]
        w = lerp(0.142, 0.106, k / 2)
        plate_ = lambda x, v, z=z, y=y, w=w, h=h: Vector((w * x, y + h * v, z - 0.0180 + 0.030 * x * x))
        oval(p, "metal" if k != 1 else "trim", ID, plate_, (0, 0, -1), round_edge(5.5), 0.026, 0.0060, 48, 3)
        for s in (-1, 1):
            q = plate_(s * 0.78, 0)
            nut(p, "dark", frame(q, (s * 0.35, 0, -1)), 0.0130, 0.0100)
    q = Vector((0, 1.142, TRUNK.row(1.142)[1] - TRUNK.row(1.142)[3] - 0.0184))
    serial(p, plane(q, (0, 0, -1), (-1, 0, 0)), "40", 0.030, "dark", 0.0030)
    for s in (-1, 1):
        for d, r in ((0.0, 0.0105), (0.024, 0.0085)):
            hose(p, [Vector((s * (0.150 + d), 0.962, -0.092 + d)), Vector((s * (0.182 + d), 1.030, -0.140 + d)), Vector((s * (0.212 + d), 1.110, -0.160 + d)),
                     Vector((s * (0.236 + d), 1.176, -0.158 + d))], r, "rubber", 10)
            mtube(p, "metal", frame((s * (0.236 + d), 1.180, -0.158 + d), (0.3 * s, 1, 0)), r * 1.45, 0.022, 14, bevel=0.002)


def back(p):
    """As costas: os dois depósitos com cintas, o tubo em U, o contrapeso com as riscas e o escape."""
    mbox(p, "trim", T(0, 1.292, 0.215), (0.350, 0.330, 0.050), 0.018, 3)
    for s in (-1, 1):
        c = T(s * 0.104, 1.300, 0.300)
        lathe(p, "shell", c, [(0.0, -0.176), (0.040, -0.172), (0.068, -0.154), (0.080, -0.124), (0.080, 0.124), (0.068, 0.154), (0.040, 0.172), (0.0, 0.176)], 34)
        for y in (-0.082, 0.082):
            mtube(p, "metal", sub(c, 0, y, 0), 0.0838, 0.024, 34, bevel=0.003)
            mbox(p, "dark", sub(c, 0, y, 0.0850), (0.030, 0.034, 0.018), 0.004, 2)
            bolt(p, at(c, 0, y, 0.0940), (0, 0, 1), 0.0075)
        mtube(p, "dark", sub(c, 0, 0.182, 0), 0.0300, 0.022, 22, bevel=0.004)
        mtube(p, "team", sub(c, 0, 0.198, 0), 0.0250, 0.014, 22, bevel=0.003)
        hose(p, [at(c, 0, -0.166, 0), at(c, 0, -0.196, 0), at(c, -s * 0.040, -0.216, 0), at(c, -s * 0.104, -0.220, 0)], 0.0170, "rubber", 12)
        mtube(p, "metal", sub(c, 0, -0.176, 0), 0.0240, 0.018, 18, bevel=0.003)
    # O contrapeso.
    block = Body([(0.985, 0, 0.150, 0.150, 0.050, 0.120), (1.006, 0, 0.150, 0.176, 0.050, 0.142), (1.060, 0, 0.150, 0.186, 0.050, 0.150),
                  (1.086, 0, 0.150, 0.170, 0.050, 0.136)], 4.0)
    solid(p, "trim", ID, block, nu=44, nv=6)
    shell(p, "shell", ID, block, (6, 174), (1.034, 1.080), 0.0030, 0.010, 0.0040, 26, 3)
    stripes(p, ID, block, 8, 172, 0.994, 1.030, 0.0034, 15, 5.0)
    serial(p, plane(block.point(90, 1.056, 0.0036), (0, 0, 1), (1, 0, 0)), "40", 0.034, "dark", 0.0030)
    # O escape, com a proteção e a tampa que abana.
    x, z = 0.236, 0.236
    mtube(p, "metal", T(x, 1.470, z), 0.0260, 0.300, 22)
    mtube(p, "dark", T(x, 1.450, z), 0.0350, 0.150, 24, bevel=0.004)
    for k in range(4):
        mtube(p, "metal", T(x, 1.396 + 0.036 * k, z), 0.0368, 0.008, 24)
    mtube(p, "dark", T(x, 1.622, z), 0.0300, 0.020, 22, bevel=0.003)
    mtube(p, "trim", T(x, 1.640, z + 0.006) @ Matrix.Rotation(math.radians(-24), 4, "X"), 0.0290, 0.006, 22, bevel=0.001)


def neck(p):
    """O fole de borracha, da gola até dentro da cabine."""
    br.folded(p, "rubber", NECK, 0.1000, 0.0110, 6, 30)


# ======================================================================================
# Cabeça: a cabine
# ======================================================================================
HEAD = Body([
    (1.548, 0, -0.050, 0.120, 0.116, 0.104), (1.566, 0, -0.052, 0.148, 0.146, 0.126), (1.606, 0, -0.054, 0.166, 0.166, 0.144),
    (1.664, 0, -0.054, 0.170, 0.172, 0.150), (1.722, 0, -0.054, 0.164, 0.168, 0.148), (1.762, 0, -0.054, 0.146, 0.150, 0.132),
    (1.782, 0, -0.054, 0.108, 0.112, 0.098)], 3.6)
GLASS_Y, GLASS_H, GLASS_W = 1.6520, 0.0600, 0.1240


def front(x, y, lift=0.0):
    """A frente da cabine em (x, y)."""
    _cx, cz, a, bf, _bb = HEAD.row(y)
    k = max(0.0, 1 - (abs(x) / a) ** HEAD.n) ** (1 / HEAD.n)
    return Vector((x, y, cz - bf * k - lift))


def glass_edge(n=64):
    """O contorno do para-brisas: um trapézio de cantos redondos, mais largo em baixo."""
    out = []
    for k in range(n):
        x, y = round_edge(4.6)(k / n * math.tau)
        out.append((x * (GLASS_W - 0.0100 * y), y * GLASS_H))
    return out


FACE_W, FACE_H = 2 * max(q[0] for q in glass_edge()), 2 * GLASS_H


def windshield(p, role="face"):
    pts = glass_edge()
    n, rings = len(pts), 6
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    where, rows = {}, []
    for j in range(rings):
        f = 1 - j / rings
        row = []
        for x, y in pts:
            v = bm.verts.new(front(x * f, GLASS_Y + y * f, 0.0060 + 0.0070 * (1 - f * f)))
            where[v] = (x * f, y * f)
            row.append(v)
        rows.append(row)
    mid = bm.verts.new(front(0, GLASS_Y, 0.0130))
    where[mid] = (0.0, 0.0)
    faces = [bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])) for a, b in zip(rows, rows[1:]) for k in range(n)]
    faces += [bm.faces.new((rows[-1][k], rows[-1][(k + 1) % n], mid)) for k in range(n)]
    for f in faces:
        for loop in f.loops:
            x, y = where[loop.vert]
            loop[uv].uv = (0.5 - x / FACE_W, 0.5 + y / FACE_H)
    bm.normal_update()
    if faces[0].normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=faces)
    p.add(role, bm, ID)
    loop = lambda k, lift: [front(x * k, GLASS_Y + y * k, lift) for x, y in pts]
    ring_tube(p, "rubber", loop(1.020, 0.0050), 0.0070, 8)
    ring_tube(p, "trim", loop(1.110, 0.0040), 0.0105, 10)


def preview_eyes(p):
    """Só para os renders: os olhos retos e carregados (no jogo desenha-os o shader da cara)."""
    for s in (-1, 1):
        x0 = s * 0.050
        poly = [(-0.021, -0.013), (0.021, -0.013), (0.021, 0.006 + 0.007 * s), (-0.021, 0.006 - 0.007 * s)]
        bn.prism(p, "glow", T(*front(x0, GLASS_Y + 0.006, 0.0140)), poly, 0.0016, 0.0)
    rod(p, "glow", front(-0.022, GLASS_Y - 0.034, 0.0130), front(0.022, GLASS_Y - 0.034, 0.0130), 0.0030, 8)


def head(p, face_role="face"):
    solid(p, "dark", ID, HEAD, lift=-0.0100, nu=44, nv=12)
    # O casco da cabine: os lados com a porta, as costas, o teto e o queixo.
    for a, b in ((-38, 40), (41, 139), (140, 218)):
        shell(p, "shell", ID, HEAD, (a, b), (1.590, 1.760), 0.0, 0.012, 0.0040, 14, 8)
    for a, b in ((-179.5, -90.5), (-89.5, -0.5), (0.5, 179.5)):
        shell(p, "trim", ID, HEAD, (a, b), (1.551, 1.586), 0.0024, 0.012, 0.0040, 14, 3)
    roof = lambda x, y: Vector((0.132 * x, 1.7800 + 0.0140 * (1 - x * x) * (1 - y * y), -0.054 + 0.134 * y))
    oval(p, "shell", ID, roof, (0, 1, 0), round_edge(4.0), 0.020, 0.0060, 48, 5)
    for x in (-0.44, 0.0, 0.44):
        hose(p, [roof(x, y) + Vector((0, 0.0004, 0)) for y in (-0.20, 0.16, 0.52, 0.80)], 0.0070, "shell", 8)
    # A pala, com as riscas de perigo, e as riscas do queixo.
    shell(p, "shell", ID, HEAD, (-150, -30), (1.722, 1.764), 0.0340, 0.040, 0.0060, 22, 4)
    stripes(p, ID, HEAD, -148, -32, 1.7255, 1.7520, 0.0372, 13, 6.0, 0.006)
    stripes(p, ID, HEAD, -132, -48, 1.5570, 1.5810, 0.0056, 9, 7.0, 0.006)
    if face_role == "face":
        preview_eyes(p)
    windshield(p, face_role)
    # O limpa-para-brisas, pousado em baixo, e as barras de proteção dos lados.
    a, b = front(0.012, GLASS_Y - 0.066, 0.0180), front(-0.084, GLASS_Y - 0.044, 0.0200)
    mtube(p, "metal", frame(a, (0, 0, -1)), 0.0095, 0.012, 14, bevel=0.002)
    rod(p, "metal", a, a.lerp(b, 0.62), 0.0034, 8)
    rod(p, "rubber", front(-0.100, GLASS_Y - 0.0480, 0.0180), front(-0.020, GLASS_Y - 0.0480, 0.0190), 0.0036, 8)
    for s in (-1, 1):
        x = s * 0.1500
        rod(p, "metal", front(x, 1.592, 0.0170), front(x, 1.716, 0.0190), 0.0072, 12)
        for y in (1.592, 1.716):
            mtube(p, "dark", frame(front(x, y, 0.0080), (0, 0, -1)), 0.0115, 0.024, 14, bevel=0.002)
        # Os faróis de trabalho em cima da pala e os retrovisores de lado.
        q = Vector((s * 0.1200, 1.7830, -0.2050))
        m = frame(q, (0, -0.05, -1), (0, 1, 0))
        mbox(p, "dark", sub(m, 0, -0.020, 0), (0.052, 0.040, 0.044), 0.009, 2)
        mtube(p, "metal", sub(m, 0, 0.0040, 0), 0.0230, 0.014, 24, bevel=0.003)
        dome(p, "glow", sub(m, 0, 0.0100, 0), 0.0190, 0.007, 22)
        door = HEAD.point(0 if s > 0 else 180, 1.700)
        arm_ = [door, door + Vector((s * 0.040, 0.012, -0.020)), door + Vector((s * 0.066, 0.006, -0.040))]
        stem(p, "metal", arm_, 0.0062, 0.0056, 10)
        m = T(*(arm_[-1] + Vector((s * 0.012, -0.030, 0)))) @ Matrix.Rotation(math.radians(14 * s), 4, "Y")
        mbox(p, "dark", m, (0.046, 0.082, 0.018), 0.008, 3)
        mbox(p, "team", sub(m, 0, 0, 0.0085), (0.036, 0.070, 0.004), 0.004, 2)
        # O puxador da porta e a dobradiça.
        a, b = HEAD.point(-14 if s > 0 else 194, 1.632, 0.010), HEAD.point(-14 if s > 0 else 194, 1.672, 0.010)
        stem(p, "metal", [HEAD.point(-14 if s > 0 else 194, 1.626), a, b, HEAD.point(-14 if s > 0 else 194, 1.678)], 0.0044, 0.0044, 8)
        for y in (1.622, 1.708):
            mtube(p, "metal", frame(HEAD.point(26 if s > 0 else 154, y, 0.0030), (0, 1, 0)), 0.0075, 0.030, 12, bevel=0.0015)
    for k in range(4):
        hose(p, [HEAD.point(d, 1.636 + 0.022 * k, 0.0004) for d in (74, 85, 95, 106)], 0.0046, "dark", 6)
    # O pirilampo, na gaiola.
    m = T(0, 1.7960, -0.030)
    mtube(p, "dark", m, 0.0440, 0.018, 30, bevel=0.004)
    lathe(p, "glow", sub(m, 0, 0.0090, 0), [(0.0310, 0.0), (0.0320, 0.028), (0.0250, 0.046), (0.0110, 0.0545), (0.0, 0.0560)], 28, cap_bottom=True)
    for k in range(4):
        a = math.radians(90 * k + 45)
        stem(p, "metal", [at(m, 0.0390 * math.cos(a), 0.008, 0.0390 * math.sin(a)), at(m, 0.0400 * math.cos(a), 0.042, 0.0400 * math.sin(a)),
                          at(m, 0.0200 * math.cos(a), 0.070, 0.0200 * math.sin(a)), at(m, 0, 0.0740, 0)], 0.0028, 0.0028, 6)


# ======================================================================================
# Ombros e braços: lanças de escavadora
# ======================================================================================
CAP = Body([
    (1.338, 0.414, 0.020, 0.104, 0.120, 0.120), (1.366, 0.416, 0.020, 0.119, 0.138, 0.138), (1.416, 0.412, 0.020, 0.121, 0.140, 0.140),
    (1.464, 0.400, 0.020, 0.108, 0.124, 0.124), (1.500, 0.384, 0.020, 0.080, 0.092, 0.092), (1.518, 0.372, 0.020, 0.036, 0.042, 0.042)], 2.5)


def shoulder(p, side):
    """A cúpula do ombro, baixa e larga, com o rebordo de perigo, o farol e o olhal de içar."""
    M = ID if side > 0 else S
    solid(p, "dark", M, CAP, 1.346, 1.512, -0.010, nu=36, nv=8)
    for a, b in ((-179, -91), (-89, 89), (91, 179)):
        shell(p, "shell", M, CAP, (a, b), (1.3760, 1.5160), 0.0, 0.012, 0.0045, 18, 8)
    stripes(p, M, CAP, -180, 180, 1.3390, 1.3720, 0.0050, 22, 8.0, 0.010)
    for d in (-90, 90):
        hose(p, [M @ CAP.point(d, y, 0.0020) for y in (1.384, 1.420, 1.456, 1.490)], 0.0085, "trim", 8)
    top = frame((side * 0.378, 1.5170, 0.020), (side * 0.12, 1, 0))
    mtube(p, "trim", top, 0.0340, 0.014, 28, bevel=0.004)
    mtube(p, "team", sub(top, 0, 0.0085, 0), 0.0250, 0.006, 26, bevel=0.0015)
    q, n = on_body(M, CAP, -62, 1.424, 0.004)
    m = frame(q, Vector((n.x * 0.4, 0, -1)), (0, 1, 0))
    mtube(p, "dark", m, 0.0330, 0.030, 28, bevel=0.005)
    mtube(p, "metal", sub(m, 0, 0.0130, 0), 0.0290, 0.012, 26, bevel=0.003)
    dome(p, "glow", sub(m, 0, 0.0180, 0), 0.0230, 0.008, 24)
    drum = frame((side * 0.322, SHOULDER.y - 0.012, SHOULDER.z), (1, 0, 0))
    mtube(p, "dark", drum, 0.0640, 0.090, 32, bevel=0.006)
    mtube(p, "metal", sub(drum, 0, -side * 0.020, 0), 0.0720, 0.020, 34, bevel=0.004)


def upper_arm(p, side):
    """A lança: um caixão amarelo entre duas chapas, com o cilindro à frente a fazer de bíceps."""
    F = limb(SHOULDER, ELBOW, side)
    ln = (SHOULDER - ELBOW).length
    R = F.to_3x3()
    mbox(p, "dark", sub(F, 0, -ln / 2 - 0.004, 0.004), (0.094, ln - 0.040, 0.106), 0.016, 3)
    mbox(p, "shell", sub(F, 0, -ln / 2 - 0.012, 0.002), (0.108, ln - 0.150, 0.126), 0.014, 3)
    poly = [(-0.056, -0.030), (0.056, -0.030), (0.080, -0.106), (0.088, -0.176), (0.064, -ln + 0.018), (-0.050, -ln + 0.018), (-0.060, -0.206), (-0.068, -0.106)]
    for s in (-1, 1):
        m = sub(F, s * 0.0650, 0, 0.004) @ Matrix(((0, 0, 1, 0), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1)))
        bn.prism(p, "shell", m, poly, 0.0200, 0.0060)
        for w, v in ((0.004, -0.094), (0.040, -0.236), (-0.026, -0.236)):
            bolt(p, at(F, s * 0.0750, v, 0.004 + w), R @ Vector((s, 0, 0)), 0.0100)
        mbox(p, "dark", sub(F, s * 0.0752, -0.166, 0.010), (0.0030, 0.074, 0.044), 0.0012, 1)
    ram(p, at(F, 0, -0.062, -0.090), at(F, 0, -ln + 0.024, -0.072), 0.0350, 0.40)
    for u in (-0.022, 0.022):
        pts = [at(F, u, -0.056, 0.072), at(F, u, -0.120, 0.094), at(F, u, -0.204, 0.094), at(F, u, -ln + 0.040, 0.070)]
        hose(p, pts, 0.0105, "rubber", 10)
        for q, d in ((pts[0], pts[0] - pts[1]), (pts[-1], pts[-1] - pts[-2])):
            mtube(p, "metal", frame(q, d), 0.0150, 0.022, 14, bevel=0.002)
    clamp(p, at(F, 0.022, -0.160, 0.0960), R @ Vector((0, 1, 0)), R @ Vector((0, 0, 1)), 0.0105)


# ---- o antebraço: os cinco gomos que são armadura, garra e broca ----
# No referencial do antebraço (u para fora, v para o cotovelo, w para trás). A charneira dos gomos é a
# coroa do pulso (v = HINGE_V). Guardados, deitam-se para trás, com o lado amarelo à vista; abertos, são
# uma garra; fechados à frente, com o lado de aço para fora, formam o cone. `arm_motion(t)`: 0 = mão.
LN = (ELBOW - WRIST).length
HINGE_V, HINGE_R = -0.262, 0.1080
CONE_R, CONE_TIP, CONE_L = 0.1160, 0.0130, 0.272
TINES, SECTOR = 5, 72.0
SLOPE = math.degrees(math.atan2(CONE_R - CONE_TIP, CONE_L))
STORED, GRAB = 180.0 + SLOPE + 2.0, 98.0
RETRACT, DRILL_TURN, AUGER = 0.225, 144.0, 0.297
HALF = math.radians(SECTOR / 2 - 1.2)
BARREL = Body([(v, 0, 0, r, r, r) for v, r in ((-0.252, 0.1190), (-0.205, 0.1270), (-0.130, 0.1260), (-0.080, 0.1170), (-0.044, 0.0980), (-0.022, 0.0780))], 2.0)


def tine_frame(F, k):
    """Referencial do gomo `k`: X para fora, Y para o cotovelo, com a origem no eixo da coroa. O
    intervalo entre dois gomos fica à frente, onde o braço de cima passa quando o cotovelo dobra."""
    return F @ T(0, HINGE_V, 0) @ Matrix.Rotation(math.radians(126 + SECTOR * k), 4, "Y")


def swing(deg):
    """A rotação do gomo na charneira: 0 = fechado em cone, STORED = deitado no antebraço."""
    return T(HINGE_R, 0, 0) @ Matrix.Rotation(math.radians(deg), 4, "Z") @ T(-HINGE_R, 0, 0)


def cone_r(t):
    return lerp(CONE_R, CONE_TIP, t)


def cone_point(a, t, lift=0.0):
    r = cone_r(t) + lift
    return Vector((r * math.cos(a), -0.018 - CONE_L * t, -r * math.sin(a)))


def tine(p, m, k):
    """Um gomo, desenhado fechado: por fora o aço com a hélice da broca; por dentro (o que se vê quando
    está guardado) a armadura amarela, com as riscas e os parafusos."""
    skin(p, "metal", m, lambda s, t: cone_point(lerp(-HALF, HALF, s), t), (1, 0, 0), 0.0070, 0.0022, 8, 9)
    edge = lambda t: cone_r(t) * math.cos(HALF)
    flat = lambda s, t, d: Vector((edge(t) - d * (0.25 + 0.75 * cone_r(t) / CONE_R), -0.018 - CONE_L * t, -cone_r(t) * math.sin(lerp(-HALF, HALF, s)) * 0.985))
    skin(p, "dark", m, lambda s, t: flat(s, 0.94 * t + 0.01, 0.006), (-1, 0, 0), 0.010, 0.0016, 4, 5)
    armour = lambda s, t: flat(lerp(0.05, 0.95, s), lerp(0.03, 0.90, t), 0.014 + 0.016 * (1 - (2 * s - 1) ** 2))
    skin(p, "shell", m, armour, (-1, 0, 0), 0.0120, 0.0040, 8, 8)
    point = lambda s, t, d=0.0: (m @ Vector((*(armour(s, t) - Vector((d, 0, 0))), 1))).to_3d()
    inward = m.to_3x3() @ Vector((-1, 0, 0))
    for i in range(4):          # as riscas junto ao pulso
        a = 0.10 + 0.21 * i
        skin(p, "dark", m, lambda s, t, a=a: armour(a + 0.10 * s + 0.09 * t, lerp(0.05, 0.21, t)) - Vector((0.0016, 0, 0)), (-1, 0, 0), 0.003, 0.0004, 2, 2)
    for s, t in ((0.22, 0.32), (0.78, 0.32), (0.5, 0.74)):
        bolt(p, point(s, t), inward, 0.0085)
    stem(p, "trim", [point(0.5, t, 0.0010) for t in (0.30, 0.42, 0.54, 0.64)], 0.0080, 0.0060, 8)
    # A charneira: o olhal no gomo.
    mtube(p, "dark", m @ T(HINGE_R, 0, 0) @ Matrix.Rotation(math.radians(90), 4, "X"), 0.0170, 0.046, 18, bevel=0.003)
    mbox(p, "dark", m @ T(HINGE_R + 0.001, -0.014, 0), (0.018, 0.030, 0.044), 0.003, 1)
    # As três lâminas da hélice, cortadas pelos gomos.
    here = 126 + SECTOR * k
    for b in range(3):
        run = []
        for i in range(0, 95):
            t = 0.03 + i * 0.01
            a = (430.0 * t + 120 * b - here + 180) % 360 - 180
            inside = abs(math.radians(a)) < HALF
            if inside:
                run.append((m @ Vector((*cone_point(math.radians(a), t, 0.0030), 1))).to_3d())
            if (not inside or i == 94) and run:
                if len(run) > 4:
                    stem(p, "trim", run[::3] + ([run[-1]] if (len(run) - 1) % 3 else []), 0.0085, 0.0070, 6)
                run = []


def forearm(model, side, sfx):
    """O antebraço: entre os gomos guardados, cinco chapas fixas em cunha; juntos, fecham um barril."""
    F = limb(ELBOW, WRIST, side)
    R = F.to_3x3()
    bone = "antebraco" + sfx
    p = model.part("antebraco" + sfx, bone)
    # O cotovelo: o tambor com os pinos.
    ax = sub(F, 0, 0, 0, rot=(0, 0, 90))
    mtube(p, "dark", ax, 0.0620, 0.122, 32, bevel=0.006)
    mtube(p, "metal", ax, 0.0680, 0.030, 32, bevel=0.004)
    for s in (-1, 1):
        pin(p, at(F, s * 0.0660, 0, 0), R @ Vector((s, 0, 0)), 0.0310)
    lathe(p, "dark", F, [(0.0560, -0.244), (0.0800, -0.240), (0.0790, -0.190), (0.0760, -0.120), (0.0690, -0.062), (0.0480, -0.030)], 34, cap_bottom=True, cap_top=True)
    for v in (-0.100, -0.172):
        mtube(p, "metal", sub(F, 0, v, 0), 0.0790, 0.012, 34, bevel=0.002)
    for k in range(TINES):
        c = -(162.0 + SECTOR * k)
        half = lambda t: lerp(9.4, 25.5, t)
        face = lambda s, t, d=0.0: BARREL.point(c + (2 * s - 1) * half(t), lerp(-0.2400, -0.0340, t), d)
        inside = Vector((0, -0.130, 0))
        skin(p, "shell", F, face, inside, 0.0130, 0.0040, 6, 8)
        skin(p, "dark", F, lambda s, t: face(lerp(0.06, 0.94, s), lerp(0.02, 0.98, t), -0.0110), inside, 0.0260, 0.0020, 4, 6)
        n = R @ Vector((math.cos(math.radians(c)), 0, math.sin(math.radians(c))))
        for s in (0.16, 0.84):
            bolt(p, (F @ Vector((*face(s, 0.80), 1))).to_3d(), n, 0.0080)
        # O cilindro que mexe os gomos, pousado na chapa.
        a, b = ((F @ Vector((*BARREL.point(c, v, d), 1))).to_3d() for v, d in ((-0.074, 0.0050), (-0.250, 0.0060)))
        ram(p, a, b, 0.0135, 0.42)


def collar(model, side, sfx):
    """A coleira do cotovelo, com seis trincos: roda no fim e tranca a broca."""
    F = limb(ELBOW, WRIST, side)
    p = model.part("colar" + sfx, "antebraco" + sfx)
    mtube(p, "trim", sub(F, 0, -0.0300, 0), 0.0840, 0.020, 34, bevel=0.005)
    for k in range(6):
        m = sub(F, 0, -0.0300, 0, rot=(0, 60 * k + 30, 0))
        mbox(p, "metal", sub(m, 0.0830, 0, 0), (0.016, 0.026, 0.026), 0.004, 2)
        bolt(p, at(m, 0.0905, 0, 0), m.to_3x3() @ Vector((1, 0, 0)), 0.0070, washer=False)


def drill(model, side, sfx):
    """A coroa do pulso, os gomos guardados e o trado recolhido."""
    F = limb(ELBOW, WRIST, side)
    bone = "antebraco" + sfx
    p = model.part("coroa" + sfx, bone)
    mtube(p, "trim", sub(F, 0, HINGE_V + 0.002, 0), 0.0960, 0.034, 40, bevel=0.005)
    mtube(p, "metal", sub(F, 0, HINGE_V - 0.0170, 0), 0.0880, 0.008, 40, bevel=0.002)
    mtube(p, "dark", sub(F, 0, HINGE_V - 0.0210, 0), 0.0640, 0.004, 34)
    for k in range(TINES):
        m = tine_frame(F, k)
        for s in (-1, 1):
            mbox(p, "metal", m @ T(HINGE_R - 0.006, 0, s * 0.0310), (0.034, 0.034, 0.012), 0.004, 2)
        mtube(p, "metal", m @ T(HINGE_R, 0, 0) @ Matrix.Rotation(math.radians(90), 4, "X"), 0.0095, 0.082, 14)
        q = at(m @ Matrix.Rotation(math.radians(SECTOR / 2), 4, "Y"), 0.0760, -0.0215, 0)
        bolt(p, q, F.to_3x3() @ Vector((0, -1, 0)), 0.0085, washer=False)
        tine(model.part(f"gomo{k}{sfx}", bone), m @ swing(STORED), k)
    p = model.part("trado" + sfx, bone)
    m = F @ T(0, HINGE_V - 0.030 + AUGER, 0)
    mtube(p, "metal", sub(m, 0, -0.130, 0), 0.0200, 0.260, 18)
    auger(p, "trim", m, 0.0160, (0.0580, 0.0180), 0.250, 2.4)
    lathe(p, "metal", sub(m, 0, -0.310, 0), [(0.0, -0.028), (0.0060, -0.015), (0.0140, 0.010), (0.0200, 0.046), (0.0210, 0.060)], 20, cap_top=True)
    for k in range(3):
        a = math.radians(120 * k)
        mbox(p, "dark", sub(m, 0.0160 * math.cos(a), -0.290, 0.0160 * math.sin(a), rot=(0, -120 * k, 0)), (0.015, 0.042, 0.008), 0.002, 1)


# ---- a mão: de aço, com dentes de balde nos nós dos dedos ----
POSES = dict(br.HAND, cabo=((56, 78, 44), (26, 40), 0.55))


def hand_frame(side, pronation=br.PRONATION):
    return limb(WRIST, WRIST - (ELBOW - WRIST), side) @ Matrix.Rotation(math.radians(pronation), 4, "Y") @ Matrix.Scale(HAND, 4)


def phalanx(p, m, length, width, height, last):
    mtube(p, "metal", sub(m, rot=(90, 0, 0)), height * 0.44, width * 1.08, 14)
    c = sub(m, 0, -length / 2, 0)
    mbox(p, "dark", c, (height, length * 0.94, width), 0.0050, 3)
    mbox(p, "metal" if last else "shell", sub(c, height * 0.38, -length * 0.02 if last else 0.0005, 0), (height * 0.50, length * (0.86 if last else 0.74), width * 0.94), 0.0042, 2)
    if last:
        mbox(p, "rubber", sub(c, -height * 0.44, 0, 0), (height * 0.30, length * 0.70, width * 0.80), 0.0030, 2)


def hand(model, side, sfx, pose="solta"):
    bone = "mao" + sfx
    rest = br.hand_matrices(hand_frame(side), POSES[pose])
    H = rest["palma"]
    p = model.part("palma" + sfx, bone)
    mtube(p, "metal", sub(H, 0, 0.004, 0), 0.0260, 0.050, 22, bevel=0.003)
    mtube(p, "dark", sub(H, 0, -0.014, 0), 0.0330, 0.012, 24, bevel=0.003)
    palm = sub(H, 0, -0.056, 0)
    mbox(p, "dark", palm, (0.040, 0.076, 0.092), 0.012, 3)
    back_ = sub(palm, 0.0180, 0.003, 0)
    mbox(p, "shell", back_, (0.0180, 0.064, 0.086), 0.0070, 3)
    R = back_.to_3x3() @ Vector((1, 0, 0))
    flat_stripes(p, frame(at(back_, 0.0092, 0.012, 0), back_.to_3x3() @ Vector((0, 1, 0)), R), 0.070, 0.022, 4, 0.0016)
    for w in (-0.032, 0.032):
        bolt(p, at(back_, 0.0085, -0.018, w), R, 0.0048, washer=False)
    mbox(p, "trim", sub(palm, 0.0170, -0.0375, 0), (0.0240, 0.0170, 0.0900), 0.0050, 3)
    for i in range(4):          # os dentes de balde
        m = sub(palm, 0.0300, -0.0400, -0.0318 + i * 0.0212)
        bn.prism(p, "metal", m, [(-0.0060, 0.0110), (0.0050, 0.0110), (0.0080, -0.0020), (0.0050, -0.0170), (-0.0020, -0.0040)], 0.0130, 0.0014)
    for i, lengths in enumerate(br.DIGITS):
        for k, length in enumerate(lengths):
            phalanx(model.part(f"dedo{i}{k}{sfx}", bone), rest[f"dedo{i}{k}"], length, 0.0204, 0.0200, k == 2)
    p = model.part("polegar0" + sfx, bone)
    base = rest["polegar0"]
    mtube(p, "metal", sub(base, rot=(90, 0, 0)), 0.0144, 0.0236, 18, bevel=0.0015)
    mbox(p, "dark", sub(base, 0, -0.015, 0), (0.0210, 0.034, 0.0240), 0.007, 3)
    for k, length in enumerate(br.THUMB):
        phalanx(model.part(f"polegar{k + 1}{sfx}", bone), rest[f"polegar{k + 1}"], length, 0.0218, 0.0208, k == 1)


def anvil(p, side=-1):
    """A bigorna que ele carrega na mão esquerda pela pega, a prumo por baixo do punho."""
    H = hand_frame(side)
    grip = at(H, -0.0290, -0.0970, 0)
    d = H.to_3x3() @ Vector((0, 0, 1))
    d = Vector((d.x, 0, d.z)).normalized()
    d = d if d.z < 0 else -d
    m = frame(grip, (0, 1, 0), -d)          # Z local para trás, a prumo
    stem(p, "metal", [at(m, 0, -0.142, -0.070), at(m, 0, -0.060, -0.074), at(m, 0, -0.010, -0.062), at(m, 0, 0, -0.034), at(m, 0, 0, 0.034),
                      at(m, 0, -0.010, 0.062), at(m, 0, -0.060, 0.074), at(m, 0, -0.142, 0.070)], 0.0125, 0.0125, 14)
    top = sub(m, 0, -0.172, 0)
    mbox(p, "trim", top, (0.108, 0.058, 0.200), 0.010, 3)
    mbox(p, "metal", sub(top, 0, 0.0270, 0.008), (0.098, 0.012, 0.176), 0.003, 2)
    mtube(p, "trim", sub(top, 0, 0.0020, -0.148, rot=(-90, 0, 0)), 0.0440, 0.110, 24, radius2=0.0080, bevel=0.004)
    mbox(p, "trim", sub(top, 0, 0.0060, 0.118), (0.070, 0.036, 0.060), 0.008, 2)
    mbox(p, "trim", sub(top, 0, -0.054, 0), (0.066, 0.062, 0.108), 0.014, 3)
    mbox(p, "trim", sub(top, 0, -0.098, 0), (0.132, 0.040, 0.176), 0.012, 3)
    for s in (-1, 1):
        side_ = sub(top, s * 0.0545, 0.0, 0.010) @ Matrix.Rotation(math.radians(90 * s), 4, "Y")
        mbox(p, "shell", side_, (0.120, 0.034, 0.0030), 0.001, 1)
        q = at(side_, 0, 0, 0.0016)
        n = side_.to_3x3() @ Vector((0, 0, 1))
        serial(p, plane(q, n, side_.to_3x3() @ Vector((1, 0, 0))), "40", 0.026, "dark", 0.0020)
    for z in (-0.060, 0.060):
        for s in (-1, 1):
            bolt(p, at(top, s * 0.050, -0.0780, z), m.to_3x3() @ Vector((0, 1, 0)), 0.0080)


def arm_motion(t, side=1, pose="solta", fire=0.0):
    """A transformação do braço direito: {peça: deslocação}, em coordenadas do corpo em repouso."""
    F = limb(ELBOW, WRIST, side)
    Fi = F.inverted()
    fist, pull, out_ = ease(t, 0.00, 0.12), ease(t, 0.26, 0.46), ease(t, 0.40, 0.58)
    kick = T(0, 0.024 * fire, 0)
    turn = kick @ T(0, HINGE_V, 0) @ Matrix.Rotation(math.radians(DRILL_TURN * ease(t, 0.52, 0.90)), 4, "Y") @ T(0, -HINGE_V, 0)
    lock = Matrix.Rotation(math.radians(30 * ease(t, 0.86, 0.97)), 4, "Y")
    out = {"coroa": F @ turn @ Fi, "trado": F @ turn @ T(0, -AUGER * out_, 0) @ Fi, "colar": F @ kick @ lock @ Fi}
    for k in range(TINES):
        late = 0.018 * k
        a = STORED - (STORED - GRAB) * ease(t, 0.06 + late, 0.27 + late) - GRAB * ease(t, 0.56 + late, 0.86 + late)
        m = tine_frame(F, k)
        out[f"gomo{k}"] = F @ turn @ Fi @ m @ swing(a) @ swing(STORED).inverted() @ m.inverted()
    H = F @ T(0, RETRACT * pull, 0) @ T(0, -LN, 0) @ Matrix.Rotation(math.radians(br.PRONATION * (1 - fist)), 4, "Y") @ Matrix.Scale(HAND, 4)
    now = br.hand_matrices(H, br.mix_pose(pose, "punho", fist))
    rest = br.hand_matrices(hand_frame(side), POSES["solta"])
    for name in rest:
        out[name] = now[name] @ rest[name].inverted()
    return out


# ======================================================================================
# Pernas e lagartas
# ======================================================================================
THIGH = Body([
    (-0.284, 0, 0, 0.0860, 0.0880, 0.0880), (-0.256, 0, 0, 0.1010, 0.1030, 0.1060), (-0.180, 0, 0, 0.1140, 0.1160, 0.1210),
    (-0.110, 0, 0, 0.1140, 0.1160, 0.1190), (-0.070, 0, 0, 0.1010, 0.1030, 0.1060)], 3.0)
SHIN = Body([
    (-0.228, 0, 0, 0.0820, 0.0750, 0.0840), (-0.194, 0, 0, 0.0930, 0.0840, 0.1000), (-0.128, 0, 0, 0.0980, 0.0860, 0.1110),
    (-0.070, 0, 0, 0.0920, 0.0820, 0.1010), (-0.046, 0, 0, 0.0810, 0.0740, 0.0880)], 3.0)


def thigh(p, side):
    """A coxa: o cubo grosso no redutor, as chapas amarelas e, à frente, o cilindro que faz de quadríceps."""
    F = limb(HIP, KNEE, side)
    ln = (HIP - KNEE).length
    R = F.to_3x3()
    hub = sub(F, 0, 0, 0, rot=(0, 0, 90))
    mtube(p, "dark", hub, 0.0780, 0.106, 36, bevel=0.008)
    mtube(p, "metal", hub, 0.0820, 0.024, 36, bevel=0.004)
    mbox(p, "dark", sub(F, 0, -0.058, 0), (0.104, 0.060, 0.112), 0.016, 3)
    solid(p, "dark", F, THIGH, lift=-0.0110, nu=34, nv=8)
    for a, b in ((-62, 88), (92, 242)):
        shell(p, "shell", F, THIGH, (a, b), (-0.2260, -0.0760), 0.0, 0.012, 0.0045, 18, 7)
        shell(p, "trim", F, THIGH, (a, b), (-0.2790, -0.2320), 0.0030, 0.012, 0.0040, 18, 3)
    ram(p, at(F, 0, -0.056, -0.122), at(F, 0, -0.292, -0.094), 0.0300, 0.42)
    for u in (-0.0560, 0.0560):
        for v in (-0.098, -0.204):
            q, n = on_body(F, THIGH, -90 + math.degrees(math.asin(u / 0.078)), v)
            bolt(p, q, n, 0.0085)
    # O degrau de subir, por fora, e a mangueira do cilindro.
    q, n = on_body(F, THIGH, 0, -0.176, 0.002)
    m = frame(q, R @ Vector((0, 1, 0)), n)
    for x in (-0.034, 0.034):
        mbox(p, "metal", sub(m, x, 0, 0.012), (0.010, 0.016, 0.030), 0.002, 1)
    mbox(p, "trim", sub(m, 0, 0, 0.026), (0.092, 0.012, 0.022), 0.003, 1)
    hose(p, [at(F, 0.034, -0.078, -0.128), at(F, 0.066, -0.118, -0.138), at(F, 0.056, -0.166, -0.134), at(F, 0.029, -0.172, -0.122)], 0.0075, "rubber", 8)
    for x in (-0.0640, 0.0640):
        mbox(p, "dark", sub(F, x, -ln + 0.018, 0.004), (0.0180, 0.098, 0.082), 0.0070, 3)


def knee(p, F):
    ax = sub(F, 0, 0, 0, rot=(0, 0, 90))
    mtube(p, "dark", ax, 0.0540, 0.110, 32, bevel=0.005)
    for s in (-1, 1):
        pin(p, at(F, s * 0.0740, 0, 0), F.to_3x3() @ Vector((s, 0, 0)), 0.0270)

    def cap(x, y):
        return Vector((0.0720 * math.sin(math.radians(76 * x)) / math.sin(math.radians(76)), 0.074 * y,
                       -0.040 - 0.052 * math.cos(math.radians(76 * x)) * (1 - 0.36 * abs(y) ** 2.6)))
    mbox(p, "dark", sub(F, 0, 0, -0.040), (0.110, 0.112, 0.052), 0.020, 3)
    oval(p, "shell", F, cap, Vector((0, 0, 0)), round_edge(3.6), 0.016, 0.0055, 44, 6)
    for y in (-0.034, 0.034):       # os batentes de borracha
        mbox(p, "rubber", sub(F, 0, y, -0.0920), (0.078, 0.024, 0.020), 0.007, 3)


def shin(p, side):
    """A canela: a lâmina de bulldozer à frente, com o gume de aço, e dois cilindros a fazer de gémeos."""
    F = limb(KNEE, ANKLE, side)
    ln = (KNEE - ANKLE).length
    knee(p, F)
    solid(p, "dark", F, SHIN, lift=-0.0110, nu=32, nv=8)
    for a, b in ((-40, 88), (92, 220)):
        shell(p, "shell", F, SHIN, (a, b), (-0.2200, -0.0540), 0.0, 0.012, 0.0045, 15, 8)

    def blade(s, t):
        x = 2 * s - 1
        return Vector((0.0980 * x * (1 - 0.10 * t), lerp(-0.236, -0.066, t), -0.1180 + 0.0300 * math.sin(math.pi * t) + 0.0180 * x * x))
    skin(p, "shell", F, blade, (0, 0, -1), 0.0150, 0.0040, 10, 9)
    edge = lambda s, t: blade(s, -0.02 + 0.13 * t) + Vector((0, -0.004, -0.0040))
    skin(p, "metal", F, edge, (0, 0, -1), 0.0080, 0.0020, 10, 2)
    for x in (0.10, 0.37, 0.63, 0.90):
        q = (F @ Vector((*edge(x, 0.5), 1))).to_3d()
        bolt(p, q, F.to_3x3() @ Vector((0, 0, -1)), 0.0085)
    for u in (-0.045, 0.045):
        mbox(p, "dark", sub(F, u, -0.146, -0.0880), (0.022, 0.116, 0.034), 0.004, 1)
        ram(p, at(F, u, -0.116, 0.092), at(F, u * 0.92, -ln + 0.026, 0.058), 0.0230, 0.40)
    mtube(p, "metal", sub(F, 0, -0.256, 0), 0.0440, 0.070, 28, bevel=0.003)
    mtube(p, "dark", sub(F, 0, -0.238, 0), 0.0600, 0.016, 28, bevel=0.003)


BOOT = tuple((w * 1.10, a * 1.30, h * 1.04) for w, a, h in br.BOOT)
G = -ANKLE.y
SOLE_V = G + 0.097
TOE_HINGE = (-0.090, -0.112)
TRACK_R, TRACK_W = 0.0440, 0.238


@contextmanager
def boots():
    names = ("BOOT", "G", "SOLE_V", "TOE_HINGE")
    saved = {n: getattr(br, n) for n in names}
    for n in names:
        setattr(br, n, globals()[n])
    try:
        yield
    finally:
        for n, v in saved.items():
            setattr(br, n, v)


def track(p, F, w0, w1, front_end, back_end):
    """Um troço de lagarta entre `w0` e `w1`: as rodas, a moldura e as sapatas, que dobram na ponta."""
    r = TRACK_R
    mbox(p, "dark", sub(F, 0, G + r + 0.004, (w0 + w1) / 2), (TRACK_W - 0.046, 2 * r - 0.012, w1 - w0 - 0.012), 0.010, 2)
    n = max(1, int((w1 - w0) / 0.074))
    for s in (-1, 1):
        for k in range(n):
            w = lerp(w0 + r, w1 - r, k / max(1, n - 1)) if n > 1 else (w0 + w1) / 2
            m = sub(F, s * (TRACK_W / 2 - 0.016), G + r + 0.004, w, rot=(0, 0, 90))
            mtube(p, "metal", m, 0.0320, 0.020, 24, bevel=0.004)
            mtube(p, "shell", sub(m, 0, -s * 0.0110, 0), 0.0190, 0.007, 20, bevel=0.002)
            nut(p, "metal", sub(m, 0, -s * 0.0160, 0), 0.0080, 0.007)
        mbox(p, "trim", sub(F, s * (TRACK_W / 2 - 0.010), G + 2 * r + 0.0060, (w0 + w1) / 2), (0.018, 0.0140, w1 - w0 - 0.020), 0.003, 1)
    spots = []
    step = 0.0300
    k = max(2, int(round((w1 - w0 - (r if front_end else 0) - (r if back_end else 0)) / step)))
    a, b = w0 + (r if front_end else 0.004), w1 - (r if back_end else 0.004)
    for i in range(k + 1):
        spots.append((lerp(a, b, i / k), G + 0.0070, 0.0))
    for on, w, sign in ((front_end, a, -1), (back_end, b, 1)):
        if on:
            for deg in (42, 84, 126):
                t = math.radians(deg)
                spots.append((w + sign * r * math.sin(t), G + 0.0070 + r - r * math.cos(t), -sign * deg))
    for w, v, deg in spots:
        m = sub(F, 0, v, w, rot=(deg, 0, 0))
        mbox(p, "trim", m, (TRACK_W, 0.0120, step * 0.86), 0.003, 1)
        mbox(p, "metal", sub(m, 0, -0.0068, 0), (TRACK_W * 0.94, 0.0070, 0.0080), 0.0015, 1)


def foot(p, side):
    with boots():
        F = bn.foot_frame(side, LEG)
        hv, hw = TOE_HINGE
        end = BOOT[-1][0]
        track(p, F, hw + 0.006, end + 0.010, False, True)
        bn.hull(p, "dark", F, [br.boot(d, w, -0.012) for w in (hw + 0.014, -0.034, 0.0, 0.034, 0.078) for d in (2, 40, 90, 140, 178)])
        br.boot_part(p, "shell", F, hw + 0.0035, -0.0300, 0.0, 0.014, 0.0045, nv=8)
        br.boot_part(p, "shell", F, 0.0260, end - 0.0002, 0.0, 0.014, 0.0045, nv=12)
        flap = lambda s, t: br.boot(lerp(56, 124, s), lerp(hw + 0.012, -0.034, t), 0.0060)
        skin(p, "trim", F, flap, Vector((0, SOLE_V, -0.06)), 0.010, 0.0035, 8, 6)
        for d in (72, 108):
            for w in (hw + 0.026, -0.046):
                q = br.boot(d, w, 0.0062)
                bolt(p, (F @ Vector((*q, 1))).to_3d(), F.to_3x3() @ (br.boot(d, w, 0.016) - q).normalized(), 0.0080)
        mbox(p, "dark", sub(F, 0, -0.024, 0.000), (0.112, 0.078, 0.050), 0.013, 3)
        ax = sub(F, 0, 0, 0, rot=(0, 0, 90))
        mtube(p, "metal", ax, 0.0200, 0.150, 18)
        for s in (-1, 1):
            mtube(p, "dark", sub(ax, 0, s * 0.0620, 0), 0.0420, 0.014, 28, bevel=0.003)
            pin(p, at(F, s * 0.0700, 0, 0), F.to_3x3() @ Vector((s, 0, 0)), 0.0230)


def toe(p, side):
    with boots():
        F = bn.foot_frame(side, LEG)
        hv, hw = TOE_HINGE
        tip = BOOT[0][0]
        track(p, F, tip - 0.004, hw - 0.004, True, False)
        arc = lambda d: -0.176 - 0.018 * (1 - math.sin(math.radians(d))) ** 1.2
        cap = lambda s_, t: br.boot(lerp(1, 179, s_), lerp(tip + 0.0002, arc(lerp(1, 179, s_)), t), 0.0040)
        skin(p, "metal", F, cap, Vector((0, SOLE_V, -0.19)), 0.013, 0.0045, 26, 10)
        rear = lambda s_, t: br.boot(lerp(1, 179, s_), lerp(arc(lerp(1, 179, s_)) + 0.0012, hw - 0.0030, t))
        skin(p, "shell", F, rear, Vector((0, SOLE_V, -0.15)), 0.013, 0.0040, 24, 6)
        for d in (30, 90, 150):
            q = br.boot(d, arc(d) - 0.0130, 0.0040)
            bolt(p, (F @ Vector((*q, 1))).to_3d(), F.to_3x3() @ (br.boot(d, arc(d) - 0.0130, 0.015) - q).normalized(), 0.0085)
        mtube(p, "metal", sub(F, 0, hv + 0.018, hw, rot=(0, 0, 90)), 0.0110, 0.212, 16)


# ======================================================================================
# A ultimate: a couraça de um tijolo
# ======================================================================================
def plate(p):
    """A armadura que desce sobre cada tijolo: quatro cantoneiras de estaleiro, as cintas de perigo e o
    jugo com o olhal por onde foi içada (o jogo põe-lhe os vidros de cristal). Há uma por tijolo, por
    isso não chega a trezentos triângulos."""
    for sx in (-1, 1):
        for sz in (-1, 1):
            mbox(p, "trim", T(sx * 0.400, 0.300, sz * 0.225), (0.056, 0.600, 0.056), 0.0)
            mbox(p, "shell", T(sx * 0.408, 0.540, sz * 0.233), (0.084, 0.120, 0.084), 0.0, taper=(0.72, 0.72))
    for y in (0.110, 0.440):
        for sz in (-1, 1):
            m = T(0, y, sz * 0.250) @ Matrix.Rotation(0 if sz > 0 else math.pi, 4, "Y")
            mbox(p, "hazard", m, (0.760, 0.076, 0.018), 0.0)
            bm = bmesh.new()
            for k in range(6):
                x = -0.310 + 0.124 * k
                bm.faces.new([bm.verts.new((x + a, b, 0.0104)) for a, b in ((-0.050, -0.038), (0.010, -0.038), (0.050, 0.038), (-0.010, 0.038))])
            p.add("dark", bm, m)
        for sx in (-1, 1):
            mbox(p, "trim", T(sx * 0.426, y, 0), (0.018, 0.060, 0.420), 0.0)
    mbox(p, "trim", T(0, 0.618, 0), (0.800, 0.036, 0.076), 0.0)
    mbox(p, "team", T(0, 0.640, 0), (0.440, 0.012, 0.050), 0.0)
    mring(p, "metal", frame((0, 0.684, 0), (0, 0, 1)), 0.0400, 0.0130, 16, 6)


def couraca(outdir):
    out = cena.folder(outdir)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    model = bn.Model()
    plate(model.part("couraca", None))
    bn.make_objects(model, bn.materials("estudio", "calmo", PALETTE))
    cam = br.stage(700, 700, 40)
    bn.aim(cam, (0, 0.330, 0), (0.55, 0.42, -0.80), dist=2.7)
    bn.shot(out / "couraca.png")


# ======================================================================================
# O modelo inteiro
# ======================================================================================
HEAD_M = T(0, 1.548, -0.050) @ Matrix.Scale(HEAD_SCALE, 4) @ T(0, -1.548, 0.050)


class Through:
    """Uma peça vista através de uma matriz."""

    def __init__(self, p, m):
        self.p, self.m = p, m

    def add(self, role, bm, matrix):
        self.p.add(role, bm, self.m @ matrix)


def build_body(model, face_role="face"):
    head(Through(model.part("cabeca", "cabeca"), HEAD_M), face_role)
    neck(model.part("pescoco", "pescoco"))
    torso(model.part("peito", "peito"))
    back(model.part("costas", "peito"))
    pelvis(model.part("bacia", "bacia"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model, side, sfx)
        collar(model, side, sfx)
        drill(model, side, sfx)
        hand(model, side, sfx, "solta" if side > 0 else "cabo")
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)
    anvil(model.part("bigorna", "mao.L"))


def bones():
    out = [
        ("bacia", None, Vector((0, 0.800, 0.004)), Vector((0, 0.930, 0.022))),
        ("peito", "bacia", Vector((0, 0.930, 0.022)), NECK[0]),
        ("pescoco", "peito", NECK[0], NECK[-1]),
        ("cabeca", "pescoco", NECK[-1], Vector((0, 1.820, -0.050))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = bn.foot_frame(side, LEG)
        hinge = at(fm, 0, *TOE_HINGE)
        out += [("braco" + sfx, "peito", sh, el), ("antebraco" + sfx, "braco" + sfx, el, wr),
                ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.2),
                ("coxa" + sfx, "bacia", hp, kn), ("canela" + sfx, "coxa" + sfx, kn, an),
                ("pe" + sfx, "canela" + sfx, an, hinge), ("dedos" + sfx, "pe" + sfx, hinge, at(fm, 0, -0.100, -0.24))]
    return out


ARM_PIECES = ("antebraco", "colar", "coroa", "gomo", "trado", "palma", "dedo", "polegar")
CLOSE_UPS = (
    ("cara", (0.0, 1.660, -0.10), (-0.30, 0.04, -0.95), 2.30), ("peito", (0.0, 1.250, 0.0), (-0.42, 0.12, -0.90), 3.00),
    ("ancas", (0.0, 0.860, 0.0), (-0.44, 0.10, -0.90), 2.30), ("costas", (0.0, 1.260, 0.16), (0.44, 0.18, 0.88), 3.30),
    ("mao", (-0.440, 0.560, -0.03), (-0.78, 0.06, -0.62), 2.40), ("braco", (0.440, 0.980, 0.0), (0.70, 0.10, -0.70), 2.60),
    ("perna", (-0.180, 0.420, 0.0), (-0.72, 0.10, -0.70), 2.60), ("lagarta", (-0.190, 0.100, -0.04), (-0.72, 0.28, -0.64), 1.80),
)
COMMANDS = {"couraca": couraca}

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
