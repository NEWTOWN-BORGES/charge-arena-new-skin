"""FAÍSCA CELESTE: a transformação do FAÍSCA na LUTA, sobre o corpo do FAÍSCA novo (faisca_novo.py).

    python3 tools/blender/faisca_celeste.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

Não é o corrompido (esse é o FAÍSCA TEMPESTADE): é ele próprio feito deus do trovão. Marfim, ouro e azul do céu.

- os seis tambores são oito e fecham um anel inteiro atrás dele, com um aro de ouro e raios de um para o outro;
- a crista cresceu até meio das costas: uma juba de relâmpagos dourados;
- na testa, dois raios de ouro abertos em V; a máscara é de ouro, com borlas;
- o lenço passou a faixas do céu, que atravessam o anel e ficam a flutuar;
- ombreiras de samurai em três chapas, manoplas com asas de raio, saia de papéis brancos em ziguezague pendurados de uma corda de ouro;
- a catana tem ramos, como um relâmpago; e anda com nuvens nos pés.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bmesh  # noqa: E402
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import corrupcao as cor  # noqa: E402
import faisca_novo as base  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from batida_novo import facing  # noqa: E402
from bit_novo import S, T, hose  # noqa: E402
from broto_novo import lerp  # noqa: E402
from faisca_novo import (ANKLE, ARM_LOOK, ARM_PIECES, CLOSE_UPS, COLLAR, ELBOW, FLASH, HEAD, HIDE, HIP, ID, KNEE, NECK, SHOULDER, SHOW, TRUNK, WRIST, X, Y, Z,  # noqa: E402,F401
                         Flat, Through, arm_motion, bones, box, flash, gem, gi, hexa, leap, limb, middle, plate, strap, stretch, zigzag)
from mech_kit import at, frame, mring, mtube, sub  # noqa: E402

NAME = "FAISCA_CELESTE"
HEIGHT = base.HEIGHT + 0.10
PALETTE = {
    "shell": "f6f1e6", "trim": "ffcf56", "dark": "17214f", "metal": "e6ebf5", "rubber": "0d1434", "screen": "070a1c",
    "glow": "fff2a6", "team": "ffd23c", "hazard": "f0a925", "rust": "2b7be0", "spark": "ffcb2e",
}
FINISH = {"metal": (0.24, 0.92), "shell": (0.30, 0.0), "trim": (0.22, 0.85), "hazard": (0.26, 0.80), "rust": (0.36, 0.0), "dark": (0.5, 0.1)}


def finish(mats):
    cor.neon_look(mats, (1.0, 0.74, 0.22), 0.9, extra=(("spark", (1.0, 0.50, 0.04), 1.5),))


# ======================================================================================
# Os motivos: o caracol de nuvem, a vírgula do trovão, o papel em ziguezague e a corda
# ======================================================================================
def curl(p, role, m, size, turns=1.30, wide=0.30, thick=0.0090, hand=1, steps=15, start=-60.0):
    """Um caracol de nuvem: uma fita chata que se enrola e afina para dentro (`m`: Z para fora)."""
    out, inn = [], []
    for k in range(steps + 1):
        t = k / steps
        a, r = math.radians(start) + math.tau * turns * t, size * (1.0 - 0.76 * t)
        w = size * wide * (1.0 - 0.60 * t)
        out.append((hand * r * math.cos(a), r * math.sin(a)))
        inn.append((hand * (r - w) * math.cos(a), (r - w) * math.sin(a)))
    bn.prism(p, role, m, out + inn[::-1], thick, 0.0)


def cloud(p, role, line, m, size, thick=0.0120):
    """Uma nuvem de brasão: os lóbulos em `role`, os caracóis em `line` por cima."""
    for x, y, r_ in ((0.0, 0.10, 0.60), (-0.66, -0.12, 0.44), (0.64, -0.14, 0.46), (-1.16, -0.32, 0.26), (1.14, -0.34, 0.28)):
        mtube(p, role, sub(m, x * size, y * size, 0, rot=(90, 0, 0)), r_ * size, thick, 12)
    box(p, role, sub(m, 0, -0.40 * size, 0), (2.30 * size, 0.34 * size, thick), thick * 0.3)
    for x, y, r_, hand in ((0.0, 0.10, 0.46, 1), (-0.68, -0.12, 0.33, -1), (0.66, -0.14, 0.35, 1)):
        curl(p, line, sub(m, x * size, y * size, thick * 0.55), r_ * size, hand=hand, thick=thick * 0.55)


def comma(p, role, m, size, thick=0.0060, turn=0.0, bend=112.0, steps=9):
    """A vírgula do trovão (tomoe): cabeça redonda e cauda a enrolar-se à volta do centro."""
    out, inn = [], []
    for k in range(steps + 1):
        t = k / steps
        a = math.radians(turn + bend * t)
        w = 0.27 * size * (1.0 - t) ** 0.75 + 0.004 * size
        c = 0.54 * size + 0.34 * size * t
        out.append(((c + w) * math.cos(a), (c + w) * math.sin(a)))
        inn.append(((c - w) * math.cos(a), (c - w) * math.sin(a)))
    head, a0 = [], math.radians(turn)
    mid = Vector((0.54 * size * math.cos(a0), 0.54 * size * math.sin(a0)))
    for k in range(1, 5):                       # a cabeça, do lado de trás
        b = a0 + math.pi + math.pi * k / 5
        head.append((mid.x + 0.27 * size * math.cos(b), mid.y + 0.27 * size * math.sin(b)))
    bn.prism(p, role, m, out + inn[::-1] + head, thick, 0.0)


def triple(p, role, m, size, thick=0.0060, turn=90.0):
    for k in range(3):
        comma(p, role, m, size, thick, turn + 120 * k)


def bolt(p, role, m, size, thick, bevel=0.0016):
    """O raio dele, comprido, com a raiz na origem e a ponta para +Y."""
    pts = [(0.075, 0.0), (0.215, 0.36), (0.085, 0.40), (0.155, 0.70), (0.045, 0.73), (0.10, 1.12), (-0.120, 0.60), (0.0, 0.56), (-0.165, 0.24), (-0.035, 0.21), (-0.09, 0.0)]
    bn.prism(p, role, m, [(x * size, y * size) for x, y in pts], thick, bevel)


def shide(p, q, down, n, size, hand=1):
    """O papel branco em ziguezague que se pendura na corda dos sítios sagrados: quatro dobras."""
    m = frame(q, -Vector(down), n)
    w, h = 0.052 * size, 0.062 * size
    x = 0.0
    for k in range(4):
        lean = 0.020 * size * hand
        poly = [(x - w / 2, -h * k), (x + w / 2, -h * k), (x + w / 2 + lean, -h * (k + 1) - 0.004 * size), (x - w / 2 + lean, -h * (k + 1) - 0.004 * size)]
        bn.prism(p, "shell", m @ T(0, 0, 0.0036 * (k % 2)), poly, 0.0036, 0.0)
        x += lean - 0.030 * size * hand if k % 2 else lean + 0.030 * size * hand


def rope(p, points, r_, strands=(("hazard", 0.0), ("trim", 0.5)), pitch=0.10, closed=True):
    """Uma corda grossa: as pernas enroladas à volta do caminho."""
    pts = [Vector(q) for q in points]
    n = len(pts)
    run, length = [0.0], 0.0
    for k in range(1, n):
        length += (pts[k] - pts[k - 1]).length
        run.append(length)
    for role, phase in strands:
        way = []
        for k in range(n):
            t = (pts[(k + 1) % n if closed else min(n - 1, k + 1)] - pts[(k - 1) % n if closed else max(0, k - 1)]).normalized()
            u = t.cross(Y).normalized()
            v = t.cross(u)
            a = math.tau * (run[k] / pitch + phase)
            way.append(pts[k] + (u * math.cos(a) + v * math.sin(a)) * r_ * 0.52)
        hose(p, way + ([way[0]] if closed else []), r_ * 0.62, role, 7, pitch * 0.17)


# ======================================================================================
# O anel dos tambores
# ======================================================================================
STORM, STORM_R = Vector((0, 1.5000, 0.4400)), 0.6000
DRUMS = ((67.5, 0, 0, 0), (22.5, 0, 0, 0), (-22.5, 0, 0, 0), (-67.5, 0, 0, 0))          # quatro de cada lado: com os do outro, a volta toda


def drum_frame(k, side):
    """O tambor `k` de um lado: todos virados um pouco para fora, para o anel poder rodar inteiro."""
    a = math.radians(DRUMS[k][0])
    out = Vector((side * math.cos(a), math.sin(a), 0))
    return frame(STORM + out * STORM_R, out * 0.34 + Z, out)


def drum(p, m):
    """Um tambor grande: o corpo azul, os aros de ouro com cravos, a pele de marfim e as três vírgulas."""
    hexa(p, "rust", m, 0.0860, 0.0700)
    for s in (-1, 1):
        f = m if s > 0 else m @ Matrix.Rotation(math.pi, 4, "X")
        hexa(p, "hazard", sub(f, 0, 0.0330, 0), 0.0980, 0.0170)
        hexa(p, "shell", sub(f, 0, 0.0390, 0), 0.0780, 0.0110)
        triple(p, "rust", sub(f, 0, 0.0452, 0, rot=(-90, 0, 0)), 0.0560, 0.0030)
        for k in range(6):
            a = math.radians(60 * k + 30)
            hexa(p, "trim", sub(f, 0.0870 * math.cos(a), 0.0420, 0.0870 * math.sin(a)), 0.0070, 0.0050)


def lit(p, k, side):
    """As peles acesas, que só se veem quando troveja."""
    m = drum_frame(k, side)
    for s in (-1, 1):
        f = m if s > 0 else m @ Matrix.Rotation(math.pi, 4, "X")
        hexa(p, "spark", sub(f, 0, 0.0450, 0), 0.0765, 0.0014)


def thunder(p):
    """O aro de ouro, as lâminas de raio viradas para fora, os caracóis e os raios que saltam de um tambor para o outro."""
    m = frame(STORM, Z)
    mring(p, "hazard", m, STORM_R, 0.0125, 48, 6)
    mring(p, "trim", m, STORM_R * 0.845, 0.0060, 48, 5)
    p = Flat(p)
    spot = lambda deg, r_: STORM + Vector((math.cos(math.radians(deg)), math.sin(math.radians(deg)), 0)) * r_
    for k in range(8):
        deg = 45.0 * k
        out = Vector((math.cos(math.radians(deg)), math.sin(math.radians(deg)), 0))
        bolt(p, "trim", frame(spot(deg, STORM_R + 0.006), out, Z), 0.190 if k % 2 == 0 else 0.150, 0.0150)
        curl(p, "hazard", sub(frame(spot(deg, STORM_R * 0.915), out, Z), 0, 0, 0), 0.0520, thick=0.0120)
        a, b = spot(deg - 22.5, STORM_R), spot(deg + 22.5, STORM_R)
        d = (b - a).normalized()
        for j, w in enumerate((0.034, -0.020)):
            zigzag(p, "spark", leap(a + d * 0.080 + out * w, b - d * 0.080 + out * w, 0.034, 7, 11 + 7 * k + 3 * j), 0.0066 - 0.0016 * j, 0.0034)


# ======================================================================================
# A cabeça e a juba
# ======================================================================================
SPINE = ((-0.1160, 1.9680), (-0.0610, 2.0300), (0.0200, 2.0480), (0.1050, 2.0460), (0.1900, 2.0080), (0.2760, 1.9420), (0.3500, 1.8500), (0.4000, 1.7400), (0.4240, 1.6200), (0.4320, 1.4900), (0.4560, 1.3600), (0.5060, 1.2500))
TEETH = 13


def crest(p):
    """A juba: elos de ouro até à nuca e, daí para trás, só relâmpago, em cinco leques."""
    q = Flat(p)
    steps = 20
    for k in range(13):
        a, b = base.spine(k / steps)[0], base.spine((k + 1) / steps)[0]
        _c, d, n = base.spine((k + 0.5) / steps)
        big = lerp(1.15, 0.5, k / 13)
        box(q, "hazard" if k % 2 else "dark", frame(a.lerp(b, 0.5) - n * 0.0080, d, n), (0.0360 * big, (b - a).length * 0.92, 0.0220 * big), 0.0040 * big)
    base.crest_blade(q, "spark", 0.0, 0.2500, 0.0160)
    base.crest_blade(q, "glow", 0.0, 0.1080, 0.0180)
    for s in (-1, 1):
        base.crest_blade(q, "spark", s * 32.0, 0.2000, 0.0120, 0.03)
        base.crest_blade(q, "glow", s * 32.0, 0.0800, 0.0130, 0.03)
        base.crest_blade(q, "spark", s * 66.0, 0.1450, 0.0090, 0.07)


HORN = ((0.006, 0.0), (0.046, -0.010), (0.112, 0.078), (0.086, 0.092), (0.190, 0.262), (0.050, 0.122), (0.078, 0.106), (0.004, 0.036))


def on_head(p, *_a):
    """Os dois raios de ouro da testa, com o sol no meio; as abas viradas, com um caracol; e as borlas da máscara."""
    q = Flat(Through(p, HEAD))
    m = T(0, 1.6520, -0.1500) @ Matrix.Rotation(math.radians(14), 4, "X")
    for s in (-1, 1):
        bn.prism(q, "trim", m, [(s * x, y) for x, y in HORN], 0.0130, 0.0028)
        bn.prism(q, "glow", sub(m, 0, 0, -0.0062), [(s * x, y) for x, y in ((0.034, 0.014), (0.088, 0.080), (0.066, 0.092), (0.126, 0.176), (0.060, 0.114), (0.084, 0.100))], 0.0030, 0.0)
    c = facing((0, 1.6500, -0.1590), (0, 0.16, -1))
    hexa(q, "hazard", sub(c, 0, 0, 0, rot=(90, 0, 0)), 0.0310, 0.0160)
    hexa(q, "glow", sub(c, 0, 0, 0.0080, rot=(90, 0, 0)), 0.0205, 0.0060)
    for s in (-1, 1):
        M = ID if s > 0 else S
        # A aba virada, com a borda de ouro e o caracol.
        wing = [(0.1330, 1.6420, -0.0560), (0.2120, 1.6880, -0.0420), (0.2340, 1.6200, -0.0200), (0.2080, 1.5560, -0.0080), (0.1480, 1.5560, -0.0300)]
        plate(q, "shell", M, wing, (0.16, 1.62, 0.10), 0.0100, 0.0026, 0.0, 0.0)
        for a, b in zip(wing[1:], wing[2:]):
            a, b = M @ Vector(a), M @ Vector(b)
            box(q, "hazard", frame(a.lerp(b, 0.5), b - a), (0.0120, (b - a).length + 0.006, 0.0150), 0.0030)
        curl(q, "rust", M @ facing((0.1850, 1.6240, -0.0420), (0.24, 0.0, -1)), 0.0300, thick=0.0060)
        # A borla.
        a = M @ Vector((0.1500, 1.5480, -0.0480))
        hexa(q, "hazard", frame(a, X), 0.0150, 0.0180)
        hose(p, [HEAD @ (a + Vector((0, -0.0100 - 0.022 * k, -0.002 * k))) for k in range(4)], 0.0050, "hazard", 6)
        tip = a + Vector((0, -0.0860, -0.0060))
        hexa(q, "trim", T(*tip), 0.0110, 0.0130)
        mtube(q, "rust", T(tip.x, tip.y - 0.0360, tip.z), 0.0170, 0.0600, 8, 0.0090)


# ======================================================================================
# As faixas do céu
# ======================================================================================
APART = False           # no jogo, as faixas são peças que baloiçam
SASHES = (          # (o caminho, a largura à nascença e na ponta, a cor): as de cima passam por dentro do anel
    (((0.100, 1.715, 0.120), (0.230, 1.800, 0.270), (0.420, 1.760, 0.460), (0.640, 1.560, 0.600), (0.760, 1.260, 0.660), (0.740, 0.960, 0.780), (0.840, 0.700, 0.880), (0.960, 0.560, 0.860)), 0.092, 0.060, "rust"),
    (((0.080, 1.190, 0.190), (0.200, 1.080, 0.330), (0.300, 0.860, 0.440), (0.330, 0.620, 0.480), (0.420, 0.400, 0.600), (0.540, 0.280, 0.640)), 0.080, 0.050, "shell"),
)


def sash(p, k, side):
    """Uma faixa de chapas finas com a orla de ouro, a acabar em dois raios."""
    spots, w0, w1, role = SASHES[k]
    pts = [Vector((side * q[0], q[1], q[2])) for q in spots]
    ext = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]
    way = []
    for i in range(len(pts) - 1):
        for j in range(4):
            t = j / 4
            way.append(bn._catmull(ext[i], ext[i + 1], ext[i + 2], ext[i + 3], t))
    way.append(pts[-1])
    q = Flat(p)
    n = len(way) - 1
    rows = []
    for i, c in enumerate(way):
        d = (way[min(n, i + 1)] - way[max(0, i - 1)]).normalized()
        flat = (Vector((side * 0.55, 0.30, 0.0)) + Z * 0.5 * math.sin(i * 0.55)).normalized()
        flat = (flat - d * flat.dot(d)).normalized()
        w = lerp(w0, w1, i / n) * (0.55 + 0.45 * min(1.0, i / 4))
        rows.append((c, d, flat, w))
    for kind, a_, b_, thick in ((role, -0.80, 0.80, 0.0052), ("hazard", -1.0, -0.80, 0.0090), ("hazard", 0.80, 1.0, 0.0090)):
        bm = bmesh.new()
        vs = []
        for c, d, flat, w in rows:
            up = d.cross(flat).normalized() * thick / 2
            vs.append([bm.verts.new(c + flat * w / 2 * a_ + up), bm.verts.new(c + flat * w / 2 * b_ + up), bm.verts.new(c + flat * w / 2 * b_ - up), bm.verts.new(c + flat * w / 2 * a_ - up)])
        for a, b in zip(vs, vs[1:]):
            for j in range(4):
                bm.faces.new((a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]))
        bm.faces.new(vs[0])
        bm.faces.new(vs[-1])
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        q.add(kind, bm, ID)
    c, d, flat, w = rows[-1]
    for s in (-1, 1):
        bolt(q, "trim", frame(c + flat * w * 0.25 * s - d * 0.004, d + flat * 0.35 * s, d.cross(flat)), 0.085, 0.0070)


def scarf(p):
    """A gola: a dourada de sempre, sem as pontas, e por trás outra azul, mais alta e aberta."""
    q = Flat(Through(p, NECK))
    for M in (ID, S):
        for k, quad in enumerate(COLLAR):
            plate(q, "hazard", M, quad, (0, 1.4200, 0.0), 0.0080, 0.0022, 0.0014)
            grown = [Vector((v[0] * 1.20, v[1] + (0.046 if j > 1 else 0.0), v[2] * 1.22 + 0.006)) for j, v in enumerate(quad)]
            if k:
                plate(q, "rust", M, grown, (0, 1.4200, 0.0), 0.0080, 0.0022, 0.0014)
                a, b = M @ grown[2], M @ grown[3]
                box(q, "trim", frame(a.lerp(b, 0.5), b - a), (0.0120, (b - a).length, 0.0120), 0.0024)
    if not APART:
        for k in range(len(SASHES)):
            for s in (1, -1):
                sash(p, k, s)


# ======================================================================================
# O tronco
# ======================================================================================
def on_torso(p, *_a):
    """As orlas de ouro do quimono, a medalha com as três vírgulas acesas e duas chapas de peito."""
    q = Flat(Through(p, TRUNK))
    rim = ((4.0, 1.75), (3.0, 1.22), (2.0, 0.84), (1.20, 0.40))
    for s in (1, -1):
        strap(q, "hazard", [(r, s * c) for r, c in rim], [(r, s * (c + (0.13 if r > 1.5 else 0.10))) for r, c in rim], 0.0150, 0.0070)
        strap(q, "hazard", [(0.10, s * c) for c in (0.0, 1.0, 2.0, 3.0, 4.0)], [(-0.0, s * c) for c in (0.0, 1.0, 2.0, 3.0, 4.0)], 0.0090, 0.0060)
        cloud(q, "hazard", "trim", facing(gi(1.55, s * 1.42) + Vector((s * 0.004, 0, -0.016)), (s * 0.62, 0.10, -0.80)), 0.0270, 0.0070)
    c = facing(gi(1.02, 0.0) + Vector((0, 0.004, -0.026)), (0, 0.06, -1))
    hexa(q, "hazard", sub(c, 0, 0, 0, rot=(90, 0, 30)), 0.0640, 0.0180)
    hexa(q, "dark", sub(c, 0, 0, 0.0070, rot=(90, 0, 30)), 0.0530, 0.0100)
    triple(q, "glow", sub(c, 0, 0, 0.0150), 0.0470, 0.0060)
    for k in range(6):
        a = math.radians(60 * k)
        gem(q, "trim", sub(c, 0.0600 * math.cos(a), 0.0600 * math.sin(a), 0.0080, rot=(0, 0, 60 * k - 90)), [(-0.010, 0, 0), (0.010, 0, 0), (0, 0.034, 0), (0, 0.006, 0.008), (0, 0.006, -0.006)], 0.0)


def on_pelvis(p, *_a):
    """A corda de ouro à volta da cintura, com o laço atrás e os papéis em ziguezague; à frente, o pano azul com a marca."""
    p = Through(p, TRUNK)
    q = Flat(p)
    ring_, n = [], 72
    for k in range(n):
        a = math.tau * k / n
        ring_.append(base.SAG @ Vector((0.158 * math.cos(a), 1.0060 + 0.006 * math.sin(2 * a), 0.150 * math.sin(a) - 0.002)))
    rope(p, ring_, 0.0215)
    for deg, size, lift in ((-52, 1.0, 0), (-128, 1.0, 0), (-8, 1.15, 0), (188, 1.15, 0), (38, 1.2, 0), (142, 1.2, 0)):
        a = math.radians(deg)
        out = Vector((math.cos(a), 0, math.sin(a)))
        spot = base.SAG @ Vector((0.170 * out.x, 0.9900, 0.162 * out.z))
        box(q, "hazard", frame(spot + Vector((0, 0.006, 0)), Y, out), (0.0300, 0.0240, 0.0160), 0.0030)
        shide(q, spot + out * 0.006, Vector((out.x * 0.42, -1, out.z * 0.42)), out, size, 1 if math.cos(a) > 0 else -1)
    # O laço das costas: duas argolas e duas pontas.
    knot = base.SAG @ Vector((0, 1.0060, 0.1700))
    gem(q, "trim", T(*knot), [(x * 0.026, y * 0.026, z * 0.022) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], 0.0060)
    for s in (-1, 1):
        loop = [knot + Vector((s * x, y, z)) for x, y, z in ((0.0, 0.0, 0.0), (0.060, 0.050, 0.020), (0.130, 0.060, 0.026), (0.150, 0.010, 0.020), (0.110, -0.030, 0.012), (0.050, -0.016, 0.004), (0.0, 0.0, 0.0))]
        fine = [loop[i].lerp(loop[i + 1], j / 5) for i in range(len(loop) - 1) for j in range(5)]
        rope(p, fine, 0.0150, closed=False)
        tail = [knot + Vector((s * x, y, z)) for x, y, z in ((0.0, -0.010, 0.0), (0.030, -0.090, 0.016), (0.056, -0.180, 0.030), (0.070, -0.270, 0.030))]
        fine = [tail[i].lerp(tail[i + 1], j / 5) for i in range(len(tail) - 1) for j in range(6)]
        rope(p, fine, 0.0130, closed=False)
        end = fine[-1]
        hexa(q, "trim", T(*end), 0.0180, 0.0200)
        mtube(q, "hazard", T(end.x, end.y - 0.0460, end.z), 0.0240, 0.0800, 10, 0.0140)
    # O pano da frente.
    pts = [(-0.0520, 0.9760, -0.1500), (0.0520, 0.9760, -0.1500), (0.0600, 0.7200, -0.1960), (0.0, 0.6700, -0.2060), (-0.0600, 0.7200, -0.1960)]
    ins = (0, 0.85, 0)
    plate(q, "rust", ID, pts, ins, 0.0080, 0.0020, 0.0, 0.0)
    for a, b in zip(pts, pts[1:] + pts[:1]):
        a, b = Vector(a), Vector(b)
        box(q, "hazard", frame(a.lerp(b, 0.5), b - a), (0.0110, (b - a).length + 0.004, 0.0130), 0.0024)
    triple(q, "trim", facing((0, 0.8300, -0.1800), (0, 0.18, -1)), 0.0360, 0.0060)
    flash(q, "shell", facing((0, 0.7480, -0.1950), (0, 0.18, -1)), 0.0300, 0.0060)


# ======================================================================================
# Ombros, braços e catana
# ======================================================================================
def shoulder(p, side):
    """A ombreira de samurai: a cúpula, três chapas a cair umas por cima das outras, com atilhos, e uma nuvem de ouro por cima,
    de onde sai um raio."""
    q = Flat(p)
    hexa(q, "metal", frame(Vector((SHOULDER.x * side, SHOULDER.y + 0.0560, SHOULDER.z)), Y), 0.0130, 0.0800)
    M = (ID if side > 0 else S) @ T(SHOULDER.x, SHOULDER.y, SHOULDER.z)
    gem(q, "shell", M, [(-0.052, 0.078, -0.080), (-0.052, 0.084, 0.092), (0.020, 0.122, -0.074), (0.020, 0.122, 0.088), (0.112, 0.090, -0.104), (0.118, 0.090, 0.120), (0.150, 0.046, -0.106), (0.158, 0.046, 0.124),
                        (-0.046, 0.054, -0.076), (-0.046, 0.054, 0.088), (0.120, 0.030, -0.090), (0.124, 0.030, 0.106)], 0.0050)
    for k in range(3):
        x0, y0, half = 0.146 + 0.022 * k, 0.050 - 0.066 * k, 0.122 - 0.007 * k
        x1, y1 = x0 + 0.032, y0 - 0.082
        ins = (0.0, y0, 0.0)
        plate(q, "shell" if k != 1 else "rust", M, [(x0, y0, -half + 0.008), (x0, y0, half + 0.010), (x1, y1, half + 0.018), (x1, y1, -half)], ins, 0.0130, 0.0032, 0.0, 0.0)
        a, b = M @ Vector((x1, y1 + 0.004, half + 0.018)), M @ Vector((x1, y1 + 0.004, -half))
        box(q, "hazard", frame(a.lerp(b, 0.5), b - a), (0.0170, (b - a).length + 0.004, 0.0170), 0.0034)
        if k < 2:
            for z in (-0.078, -0.030, 0.018, 0.066):                       # os atilhos
                box(q, "hazard" if k else "rust", M @ T(x1 + 0.0060, y1 - 0.0040, z) @ Matrix.Rotation(math.radians(20), 4, "Z"), (0.0080, 0.0340, 0.0150), 0.0020)
    cloud(q, "hazard", "trim", M @ facing((0.1060, 0.1080, 0.0060), (0.56, 0.80, -0.05)), 0.0520, 0.0140)
    bolt(q, "trim", M @ frame((0.060, 0.106, 0.070), (0.62, 0.74, 0.42), (0.3, 0.3, 1)), 0.210, 0.0150, 0.0030)
    bolt(q, "trim", M @ frame((0.110, 0.080, 0.092), (0.92, 0.42, 0.48), (0.3, 0.3, 1)), 0.150, 0.0130, 0.0030)


def on_upper(p, surf, m, side):
    ln = (SHOULDER - ELBOW).length
    for y in (0.52, 0.94):
        got = [surf.round(m, deg, -y * ln, 0.4) for deg in range(0, 360, 30)]
        if all(got):
            hose(p, [g[0] + g[1] * 0.002 for g in got] + [got[0][0] + got[0][1] * 0.002], 0.0075, "hazard", 6)


def on_fore(p, surf, m, side):
    """A manopla: dois raios a sair para trás, um aro de ouro em cada ponta e um caracol por fora."""
    q = Flat(p)
    ln = (ELBOW - WRIST).length
    for deg, y, size, tilt in ((-18, 0.60, 0.230, 0.60), (40, 0.70, 0.185, 0.66)):
        got = surf.round(m, deg, -y * ln, 0.4)
        if got:
            out = got[1]
            up = m.to_3x3() @ Y
            bolt(q, "trim", frame(got[0] - out * 0.006, up + out * tilt, up.cross(out)), size, 0.0130, 0.0028)
    for y in (0.16, 0.93):
        ring_ = [surf.round(m, deg, -y * ln, 0.4) for deg in range(0, 360, 30)]
        if all(ring_):
            hose(p, [g[0] + g[1] * 0.003 for g in ring_] + [ring_[0][0] + ring_[0][1] * 0.003], 0.0085, "hazard", 6)
    got = surf.round(m, -50, -0.44 * ln, 0.4)
    if got:
        curl(q, "hazard", facing(got[0] + got[1] * 0.003, got[1]), 0.0300, thick=0.0080, hand=side)


_sword = base.sword
KATANA, SORI = 0.84, 0.080


def sword(p, G, arcs=True):
    """A catana do céu: mais comprida, com a guarda em caracóis e, desembainhada, quatro ramos como os de um relâmpago."""
    _sword(p, G, arcs)
    for s in (-1, 1):
        curl(p, "hazard", sub(G, 0, 0.046, s * 0.058, rot=(0, 90, 0)), 0.0340, thick=0.0120, hand=s)
    if arcs:
        side = G @ Matrix.Rotation(math.radians(90), 4, "Y")
        half = lambda y: 0.0215 - 0.0050 * (y / KATANA)
        for y, s, size in ((0.200, -1, 1.0), (0.330, 1, 0.95), (0.470, -1, 0.85), (0.600, 1, 0.72)):
            z0 = base.blade_z(y) + s * half(y) * 0.8
            pts = [(z0, y - 0.020), (z0 + s * 0.046 * size, y + 0.004), (z0 + s * 0.066 * size, y + 0.100 * size), (z0 + s * 0.036 * size, y + 0.030), (z0, y + 0.016)]
            bn.prism(p, "metal", side, [(-z, v) for z, v in pts], 0.0095, 0.0014)
            bn.prism(p, "glow", side, [(-z, v) for z, v in ((z0 + s * 0.040 * size, y + 0.006), (z0 + s * 0.068 * size, y + 0.104 * size), (z0 + s * 0.050 * size, y + 0.024))], 0.0118, 0.0)


# ======================================================================================
# As pernas
# ======================================================================================
def on_thigh(p, surf, m, side):
    """A bainha de ouro das calças e uma nuvem em cada perna."""
    q = Flat(p)
    F = stretch(m, HIP, KNEE, 0.3900)
    a, b = base.HAKAMA[1], base.HAKAMA[2]
    low = [v + (v - w) * 0.012 for v, w in zip(b, a)]
    high = [v.lerp(w, 0.11) for v, w in zip(b, a)]
    ctr = middle(b)
    for i in (0, 1, 2, 3, 6, 7):
        j = (i + 1) % 8
        quad = [high[i], high[j], low[j], low[i]]
        plate(q, "hazard", F, quad, ctr, 0.0080, 0.0020, 0.0010, 0.0050)
    i = 1
    quad = [a[i], a[i + 1], b[i + 1], b[i]]
    c = middle(quad)
    n = base.newell(quad)
    n = n if n.dot(c - ctr) > 0 else -n
    cloud(q, "rust", "trim", F @ facing(c.lerp(middle([a[i], a[i + 1]]), 0.20) + n * 0.006, n), 0.0300, 0.0080)


def on_shin(p, surf, m, side):
    """A joelheira de raio e as nuvens dos pés: ele não pisa o chão, pisa nuvens."""
    q = Flat(p)
    ln = (KNEE - ANKLE).length
    got = surf.round(m, -90, -0.030, 0.4)
    if got:
        bolt(q, "trim", frame(got[0] + got[1] * 0.002 - Y * 0.060, Y + got[1] * 0.10, got[1]), 0.140, 0.0130, 0.0028)
    foot = at(m, 0, -ln + 0.030, 0.012)
    for deg, r_, size, y in ((0, 0.085, 0.058, 0.000), (52, 0.090, 0.050, 0.012), (100, 0.094, 0.062, 0.000), (150, 0.086, 0.050, 0.014), (200, 0.084, 0.054, 0.002), (-46, 0.072, 0.040, 0.020), (232, 0.072, 0.040, 0.018)):
        a = math.radians(deg)
        c = foot + Vector((side * math.cos(a) * r_, y, math.sin(a) * r_))
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=size)
        p.add("shell", bm, T(*c) @ Matrix.Diagonal((1.0, 0.74, 1.0, 1.0)))
    for deg, size in ((8, 0.040), (100, 0.044)):
        a = math.radians(deg)
        out = Vector((side * math.cos(a), 0, math.sin(a)))
        curl(q, "hazard", facing(foot + out * 0.150 + Y * 0.004, out), size, thick=0.0090, hand=side)
        curl(q, "hazard", facing(foot + out * 0.146 + Y * 0.004, out), size, thick=0.0090, hand=side)


def patch():
    return {
        "STORM": STORM, "STORM_R": STORM_R, "DRUMS": DRUMS, "SPINE": SPINE, "TEETH": TEETH, "KATANA": KATANA, "SORI": SORI,
        "drum_frame": drum_frame, "drum": drum, "thunder": thunder, "crest": crest, "scarf": scarf, "sword": sword, "shoulder": shoulder,
        "head": cor.grown(base.head, on_head, ("glow", "spark", "glass", "face", "screen")), "torso": cor.grown(base.torso, on_torso), "pelvis": cor.grown(base.pelvis, on_pelvis),
        "forearm": cor.fore(base, on_fore), "upper_arm": cor.limb(base, "upper_arm", "SHOULDER", "ELBOW", on_upper),
        "thigh": cor.limb(base, "thigh", "HIP", "KNEE", on_thigh), "shin": cor.limb(base, "shin", "KNEE", "ANKLE", on_shin),
    }


def dressed():
    return cor.dressed(base, patch())


def build_body(model, face_role="face"):
    with dressed():
        base.build_body(model, face_role)


if __name__ == "__main__":
    cena.run(sys.modules[__name__])
