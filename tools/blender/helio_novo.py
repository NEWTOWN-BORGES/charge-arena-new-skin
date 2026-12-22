"""HÉLIO novo: o cavaleiro do sol, o mais alto de todos, com o esqueleto construído pelas regras do BIT novo.

    python3 tools/blender/helio_novo.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

É o campeão e o líder da equipa Raio Solar; foi ele que ensinou o BIT e o MAGNUS: um herói respeitado, e um amigo. Tem
2,2 m, é esguio, de ombros largos e cintura fina. É da família do MAGNUS solar, em marfim e ouro, mas a armadura dele é
de um deus do sol: os campos são de esmalte azul, da cor do céu, e atravessam-nos raios de ouro que saem do sol do peito.

- o elmo é o de um comandante: um diadema com a gema do sol, o sobrolho em V por cima de um visor aberto, de olhos bons,
  um penacho de penas azuis da testa à nuca e três penas a subir de cada lado;
- atrás da cabeça flutua a auréola: um aro de luz e raios de ouro, sem nada que os segure;
- as asas são de anjo: ossos de marfim, coberturas de ouro, penas brancas e, nas pontas, penas azuis debruadas a ouro;
- as ancas são só dele: dois relógios de sol, com as horas em ouro sobre o azul e o ponteiro a fazer sombra;
- no braço esquerdo, o escudo com o sol a nascer para todos os lados.

A Espada Solar: a lâmina vem deitada no antebraço direito, com a ponta para trás do cotovelo. O punho recolhe para
dentro da manga; a lâmina abre-se em duas, como uma tesoura, cada metade dá meia volta (uma por cima, outra por baixo)
e fecham-se à frente; o eixo corre para o meio, a ponta de luz sai de entre elas e os oito raios do punho, que vinham
deitados, abrem-se em sol e fazem a guarda.

Coordenadas do Godot, como no kit: Y para cima, frente em -Z, direita do robô em +X.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import broto_novo as br  # noqa: E402
import batida_novo as bt  # noqa: E402  (a mão)
import robo_novo_cena as cena  # noqa: E402
from batida_novo import about, facing  # noqa: E402
from bigorna_novo import mtube, nut  # noqa: E402
from bit_novo import S, T, dome, hose, limb, mirror  # noqa: E402
from broto_novo import Body, ease, lerp, oval, shell, skin, solid, stem  # noqa: E402
from faisca_novo import both, gem  # noqa: E402
from magnus_novo import hoop, mirrored, slab  # noqa: E402
from magnus_solar import FLAT  # noqa: E402
from mech_kit import at, frame, lathe, mring, plane, serial, sub  # noqa: E402

NAME = "HELIO"
HEIGHT = 2.24
PALETTE = {
    "shell": "f0e4cb", "trim": "c48b2d", "dark": "211f2b", "metal": "babbc4", "rubber": "131217", "screen": "06060b",
    "glow": "ffcf48", "team": "72ddc6", "hazard": "1b409f", "label": "e9dfc8", "rust": "8c6322",
}
FINISH = {"metal": (0.28, 0.92), "shell": (0.34, 0.0), "trim": (0.26, 0.92), "hazard": (0.30, 0.25), "label": (0.45, 0.0), "rust": (0.40, 0.85), "dark": (0.50, 0.15), "rubber": (0.80, 0.0)}

HIP = Vector((0.138, 1.150, 0.010))
KNEE = Vector((0.157, 0.655, -0.012))
ANKLE = Vector((0.172, 0.140, 0.036))
SHOULDER = Vector((0.368, 1.650, 0.020))
ELBOW = Vector((0.432, 1.322, 0.050))
WRIST = Vector((0.468, 0.998, -0.006))
TOE_OUT = 9.0


def finish(mats):
    """Nos renders: luz de sol, quente."""
    bsdf = mats["glow"].node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.90, 0.48, 0.04, 1)
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.60, 0.06, 1)
    bsdf.inputs["Emission Strength"].default_value = 1.25


HAND = 1.14
ID = Matrix.Identity(4)
LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


# ======================================================================================
# Esmalte, raios de ouro e penas
# ======================================================================================
def ccw(poly):
    return list(poly) if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, poly[1:] + poly[:1])) > 0 else list(reversed(poly))


def within(poly):
    """A função que corta um polígono pelo contorno convexo `poly`."""
    cuts = [((a[1] - b[1], b[0] - a[0]), (a[1] - b[1]) * a[0] + (b[0] - a[0]) * a[1]) for a, b in zip(poly, poly[1:] + poly[:1])]

    def cut(q):
        for n, c in cuts:
            if len(q) < 3:
                return []
            q = bn.clip(q, n, c)
        out = []
        for a in q:
            if not out or math.dist(a, out[-1]) > 1e-4:
                out.append(a)
        return out if len(out) < 2 or math.dist(out[0], out[-1]) > 1e-4 else out[:-1]
    return cut


def turned(f, x, y, lift):
    """Se as faces desenhadas sobre f ao contrário dos ponteiros do relógio olham para dentro."""
    e, c = 1e-3, f(x, y, lift)
    return (f(x + e, y, lift) - c).cross(f(x, y + e, lift) - c).dot(f(x, y, lift + 0.01) - c) < 0


def enamel(p, f, poly, lift=0.0, step=0.034, role="hazard"):
    """Um campo de esmalte sobre a superfície f(x, y, altura), dentro do contorno convexo `poly`."""
    poly = ccw(poly)
    cut = within(poly)
    x0, x1 = min(q[0] for q in poly), max(q[0] for q in poly)
    y0, y1 = min(q[1] for q in poly), max(q[1] for q in poly)
    n, m = max(1, math.ceil((x1 - x0) / step)), max(1, math.ceil((y1 - y0) / step))
    flip = turned(f, (x0 + x1) / 2, (y0 + y1) / 2, lift)
    bm = bmesh.new()
    for i in range(n):
        for j in range(m):
            a, b, u, v = lerp(x0, x1, i / n), lerp(y0, y1, j / m), lerp(x0, x1, (i + 1) / n), lerp(y0, y1, (j + 1) / m)
            q = cut([(a, b), (u, b), (u, v), (a, v)])
            if len(q) > 2:
                vs = [bm.verts.new(f(x, y, lift)) for x, y in q]
                bm.faces.new(vs[::-1] if flip else vs)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=2e-4)
    p.add(role, bm, ID)


def inlay(p, f, a, b, w0, w1, lift, high=0.0026, role="trim", step=0.030):
    """Um friso em aresta sobre a superfície f, do ponto `a` ao ponto `b`, com a meia largura de `w0` a `w1`."""
    ln = math.dist(a, b)
    n = max(1, math.ceil(ln / step))
    nx, ny = -(b[1] - a[1]) / ln, (b[0] - a[0]) / ln
    flip = turned(f, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, lift)
    bm = bmesh.new()
    rows = []
    for k in range(n + 1):
        x, y, w = lerp(a[0], b[0], k / n), lerp(a[1], b[1], k / n), lerp(w0, w1, k / n)
        rows.append([bm.verts.new(f(x + nx * d, y + ny * d, lift + h)) for d, h in ((w, 0.0), (0.0, high * max(0.3, w / max(w0, w1))), (-w, 0.0))])
    for q, u in zip(rows, rows[1:]):
        for k in range(2):
            face = (q[k], q[k + 1], u[k + 1], u[k])
            bm.faces.new(face[::-1] if flip else face)
    p.add(role, bm, ID)


def beams(p, f, poly, centre, degs, near, w0, lift, w1=0.0006, high=0.0028, far=9.0):
    """Os raios de ouro embutidos no esmalte: saem de `centre` e morrem na moldura (ou à distância `far`)."""
    poly = ccw(poly)
    cuts = [((a[1] - b[1], b[0] - a[0]), (a[1] - b[1]) * a[0] + (b[0] - a[0]) * a[1]) for a, b in zip(poly, poly[1:] + poly[:1])]
    for deg in degs:
        c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        hit = [d for d in (near + 0.003 * k for k in range(260)) if d <= far and all(n[0] * (centre[0] + d * c) + n[1] * (centre[1] + d * s) >= g for n, g in cuts)]
        if len(hit) > 5:
            inlay(p, f, (centre[0] + hit[0] * c, centre[1] + hit[0] * s), (centre[0] + hit[-1] * c, centre[1] + hit[-1] * s), w0, w1, lift, high)


def border(p, role, f, poly, width, lift, thick, step=0.05, cut=0.0014):
    """A moldura de um campo: uma tira à volta de `poly`, para fora, com as arestas quebradas."""
    poly = ccw(poly)
    outer = bn.inset(poly, -width)
    count = [max(1, math.ceil(math.dist(a, b) / step)) for a, b in zip(outer, outer[1:] + outer[:1])]

    def loop(q):
        return [(lerp(a[0], b[0], k / n), lerp(a[1], b[1], k / n)) for a, b, n in zip(q, q[1:] + q[:1], count) for k in range(n)]
    rows = [(outer, lift - thick), (outer, lift - cut), (bn.inset(outer, cut), lift), (bn.inset(poly, -cut), lift), (poly, lift - cut), (poly, lift - thick)]
    bm = bmesh.new()
    rings = [[bm.verts.new(f(x, y, h)) for x, y in loop(q)] for q, h in rows]
    for a, b in zip(rings, rings[1:] + rings[:1]):
        for k in range(len(a)):
            t = (k + 1) % len(a)
            bm.faces.new((a[k], a[t], b[t], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


def scutcheon(p, m, poly, centre, degs, near=0.0, width=0.0080, depth=0.0120, w0=0.0050):
    """Uma placa plana de esmalte (`m`: Z para fora), com a moldura e os raios de ouro."""
    f = lambda x, y, h: at(m, x, y, h)
    bn.prism(p, "dark", m, bn.inset(ccw(poly), -0.0010), depth * 0.55)
    border(p, "trim", f, poly, width, depth / 2, depth, 9.0)
    enamel(p, f, poly, depth * 0.275 + 0.0006, 9.0)
    beams(p, f, poly, centre, degs, near, w0, depth * 0.275 + 0.0004)


SPINE = "trim"                      # a cor da nervura das penas
VANE = ((-0.34, 0.0), (-0.90, 0.24), (-1.0, 0.60), (-0.66, 0.86), (0.10, 1.0), (0.72, 0.80), (0.94, 0.52), (0.86, 0.22), (0.34, 0.0))


def feather(p, m, length, width, role, thick=0.0060, rim=0.0042, flip=1, spine=True):
    """Uma pena de armadura (`m`: Y ao comprido, Z para a face): uma lâmina em aresta, debruada a ouro."""
    def blade(grow, edge, t):
        w, ln = width / 2 + grow, length + grow * 2.4
        return [(x * w * flip, y * ln, z) for x, y in VANE for z in (-edge, edge)] + [(0.0, 0.02 * ln, z) for z in (-t, t)] + [(0.0, 0.58 * ln, z) for z in (-t, t)] + [(0.05 * w * flip, 0.90 * ln, z) for z in (-t * 0.5, t * 0.5)]
    if rim:
        gem(p, "trim", m, blade(rim, 0.0007, thick * 0.52), 0.0)
    gem(p, role, m, blade(0.0, 0.0017, thick), 0.0)
    if spine:
        gem(p, SPINE, m, [(x, 0.02 * length, z) for x in (-0.0028, 0.0028) for z in (-thick, thick)] + [(0, y * length, z * (thick * k + 0.0016)) for y, k in ((0.02, 1.0), (0.58, 1.0), (0.90, 0.5)) for z in (-1, 1)]
            + [(x, 0.58 * length, z) for x in (-0.0020, 0.0020) for z in (-thick, thick)], 0.0)


def rays(p, role, m, r0, long, short, count, half, depth):
    """Os raios de um sol (`m`: Z para fora): lâminas em aresta, compridas e curtas à vez."""
    bm = bmesh.new()
    for k in range(count):
        a, h, far = math.tau * k / count, math.radians(half), long if k % 2 == 0 else short
        left, right, tip, top = (bm.verts.new((r_ * math.cos(b), r_ * math.sin(b), z)) for r_, b, z in ((r0, a - h, 0.0), (r0, a + h, 0.0), (far, a, depth * 0.15), (r0, a, depth)))
        for f in ((left, tip, top), (tip, right, top), (left, top, right), (left, right, tip)):
            bm.faces.new(f)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, m)


def ram(p, a, b, r_, out=0.42, role="dark"):
    """Um cilindro: a camisa sai de `a` e a haste de aço acaba em `b`, com o bucim a meio e um olhal em cada ponta."""
    a, b = Vector(a), Vector(b)
    d, q = b - a, a.lerp(b, 1 - out)
    mtube(p, role, frame(a.lerp(q, 0.5), d), r_, (q - a).length, 16)
    mtube(p, "metal", frame(q, d), r_ * 1.16, r_ * 0.7, 16)
    mtube(p, "metal", frame(q.lerp(b, 0.5), d), r_ * 0.54, (b - q).length, 12)
    for c in (a, b):
        mtube(p, "dark", frame(c, d), r_ * 1.02, r_ * 1.5, 12)


def sun(p, m, r_, count=12, long=0.62, short=0.34, role="trim", depth=None, lens=True):
    """Um sol em relevo (`m`: Z para fora): a lente acesa, o aro e os raios, compridos e curtos à vez."""
    d = depth or r_ * 0.24
    rays(p, role, m, r_ * 0.96, r_ * (1 + long), r_ * (1 + short), count, 360 / count * 0.36, d * 1.2)
    segs = 34 if r_ > 0.040 else 22
    lathe(p, role, m @ FLAT, [(r_ * 1.01, 0.0), (r_ * 1.01, d * 0.8), (r_ * 0.90, d * 1.3), (r_ * 0.72, d * 1.2), (r_ * 0.68, d * 0.6)], segs)
    if lens:
        lathe(p, "glow", sub(m, 0, 0, d * 0.4) @ FLAT, [(r_ * 0.70, 0.0), (r_ * 0.58, d * 0.62), (r_ * 0.32, d * 0.98), (0.0, d * 1.1)], segs - 4)
    else:
        lathe(p, "dark", m @ FLAT, [(r_ * 0.70, d * 0.6), (0.0, d * 0.7)], segs - 4)


def ahead(body, x, y, lift=0.0):
    """A frente de um `Body` em (x, y), com o x em metros, levantada `lift` pela normal."""
    a = body.row(y)[2]
    d = math.degrees(math.acos(min(1.0, abs(x) / a) ** (body.n / 2)))
    return body.point(-d if x >= 0 else d - 180, y, lift)


# ======================================================================================
# Tronco
# ======================================================================================
TRUNK = Body([
    (1.290, 0, 0.010, 0.120, 0.102, 0.092), (1.350, 0, 0.004, 0.146, 0.120, 0.106), (1.430, 0, -0.006, 0.206, 0.150, 0.128),
    (1.520, 0, -0.012, 0.264, 0.176, 0.146), (1.610, 0, -0.008, 0.290, 0.178, 0.154), (1.690, 0, 0.004, 0.276, 0.150, 0.150),
    (1.750, 0, 0.016, 0.212, 0.108, 0.124), (1.790, 0, 0.022, 0.134, 0.074, 0.090), (1.805, 0, 0.024, 0.090, 0.052, 0.066)], 2.7)
SUN_Y, SUN_R = 1.5820, 0.0640


def chest(x, y, lift=0.0):
    return ahead(TRUNK, x, y, lift)


def torso(p):
    solid(p, "dark", ID, TRUNK, lift=-0.0180, nu=44, nv=16)
    plack = lambda d: 1.5400 - 0.0036 * abs(d + 90)
    for s in (1, -1):
        turn = mirrored(s)
        out = lambda d: d if s > 0 else 180 - d
        # O peitoral de marfim, com o céu de esmalte atravessado pelos raios do sol do peito.
        shell(p, "shell", ID, TRUNK, turn(-89.98, -12), (lambda d: 1.4920 + 0.0007 * (out(d) + 88), lambda d: 1.7360 - 0.0003 * (out(d) + 88)), 0.0080, 0.0240, 0.0070, 16, 9)
        field = [(s * x, y) for x, y in ((0.0780, 1.7120), (0.2120, 1.7020), (0.2560, 1.6300), (0.2400, 1.5400), (0.1500, 1.5080), (0.0900, 1.5120), (0.0780, 1.5300))]
        enamel(p, chest, field, 0.0124, 0.026)
        border(p, "trim", chest, field, 0.0080, 0.0170, 0.0120, 0.03)
        beams(p, chest, field, (0.0, SUN_Y), [d if s > 0 else 180 - d for d in (-30, -17, -4, 9, 22, 35, 48, 61)], 0.0980, 0.0052, 0.0122)
        shell(p, "shell", ID, TRUNK, turn(34, 87), (1.4400, 1.7300), 0.0040, 0.0200, 0.0060, 10, 8)
        shell(p, "shell", ID, TRUNK, turn(-84, 86), (1.7440, 1.7980), 0.0040, 0.0160, 0.0050, 18, 4)
        hose(p, [TRUNK.point(d if s > 0 else 180 - d, 1.7460, 0.0060) for d in (-83, -60, -36, -12, 14, 40, 64, 85)], 0.0034, "trim", 6)
        # Debaixo do braço, as costelas de aço à vista.
        for k in range(5):
            y = 1.3900 + 0.0440 * k
            hose(p, [TRUNK.point(d if s > 0 else 180 - d, y + 0.0200 * math.sin(math.radians(max(0, d + 20))), 0.0010) for d in (-48, -26, -4, 18, 40)], 0.0085, "metal", 8)
        ram(p, TRUNK.point(8 if s > 0 else 172, 1.3500, 0.0160), TRUNK.point(10 if s > 0 else 170, 1.5600, 0.0060), 0.0150, 0.45, "dark")
        hose(p, [TRUNK.point(d if s > 0 else 180 - d, plack(d) + 0.0010, 0.0190) for d in (-89.5, -78, -66, -56, -48)], 0.0062, "trim", 8)
    shell(p, "shell", ID, TRUNK, (-90 - 43, -90 + 43), (1.3500, plack), 0.0170, 0.0180, 0.0060, 18, 7)      # a ponta do ventre
    for k in range(3):                    # as caneluras, a abrir para cima
        for s in (-1, 1):
            hose(p, [TRUNK.point(-90 + s * d, y, 0.0170) for d, y in ((3 + 4.5 * k, 1.3660), (6 + 7.0 * k, 1.4200), (9 + 9.0 * k, 1.4860 - 0.0230 * k))], 0.0026, "trim", 6)
    a, b, n = TRUNK.point(-90, SUN_Y + 0.0840, 0.0100), TRUNK.point(-90, 1.7480, 0.0100), TRUNK.normal(-90, 1.7000)            # a quilha do peito
    gem(p, "trim", frame(a, b - a, n), [(x, v, z) for v in (0.0, (b - a).length) for x, z in ((-0.0085, -0.0060), (0.0085, -0.0060), (0.0, 0.0070))], 0.0010)
    emblem(p)
    growths(p, "peito")


def emblem(p):
    """O sol da equipa: a lente do coração, o aro e os raios."""
    m = facing(TRUNK.point(-90, SUN_Y, 0.0160), TRUNK.normal(-90, SUN_Y))
    mtube(p, "rust", sub(m, 0, 0, -0.0060) @ FLAT, SUN_R * 1.16, 0.0240, 40, bevel=0.003)
    sun(p, sub(m, 0, 0, 0.0050), SUN_R, 16, 0.62, 0.40, depth=0.0120)
    rays(p, "trim", sub(m, 0, 0, 0.0200), 0.0230, 0.0440, 0.0360, 8, 13.0, 0.0050)


def waist(p):
    """A cintura: uma coluna de anéis à vista entre quatro cilindros, com três lâminas de armadura à frente."""
    for k in range(6):
        mtube(p, "rubber" if k % 2 else "dark", T(0, 1.2240 + 0.0190 * k, 0.0080), 0.0720 if k % 2 else 0.0800, 0.0200, 28, bevel=0.004)
    for s in (-1, 1):
        ram(p, (s * 0.0940, 1.2080, -0.0420), (s * 0.1060, 1.3560, -0.0480), 0.0130, 0.45, "dark")
        ram(p, (s * 0.0860, 1.2080, 0.0740), (s * 0.0960, 1.3560, 0.0720), 0.0130, 0.45, "dark")
    lame = Body([(1.2000, 0, 0.004, 0.1120, 0.1060, 0.09), (1.2800, 0, 0.004, 0.1080, 0.1000, 0.09), (1.3600, 0, 0.004, 0.1200, 0.1080, 0.10)], 2.4)
    for k, (y0, y1) in enumerate(((1.2280, 1.2720), (1.2640, 1.3080), (1.3000, 1.3480))):
        w = 38 + 4 * k
        dip = lambda d, y=y0: y - 0.0140 * (1 - abs(d + 90) / 46)
        shell(p, "shell", ID, lame, (-90 - w, -90 + w), (dip, y1), 0.0060 + 0.0035 * k, 0.0100, 0.0030, 14, 3)
        hose(p, [lame.point(-90 + w * u, dip(-90 + w * u) + 0.0030, 0.0072 + 0.0035 * k) for u in (-0.94, -0.5, 0, 0.5, 0.94)], 0.0030, "trim", 6)


# ======================================================================================
# Costas: a roda do sol, as asas de anjo e a auréola
# ======================================================================================
HUB = Vector((0, 1.5800, 0.1800))


def back(p):
    gem(p, "shell", ID, both([(0.1200, 1.4600, 0.1300), (0.1700, 1.5600, 0.1350), (0.1500, 1.7000, 0.1350), (0.0600, 1.7460, 0.1300), (0.0800, 1.4400, 0.1300),
                              (0.0900, 1.4900, 0.1780), (0.1240, 1.5700, 0.1840), (0.1040, 1.6700, 0.1820), (0.0500, 1.7100, 0.1700)]), 0.0070)
    mtube(p, "dark", sub(facing(HUB, (0, 0.02, 1)), 0, 0, 0.0060) @ FLAT, 0.0800, 0.0400, 40, bevel=0.005)
    for s in (-1, 1):                    # os encaixes das asas e, por baixo, as duas reservas de luz
        q = WING_AT(s)
        mtube(p, "dark", facing(q, (s * 0.35, 0, 1)) @ FLAT, 0.0460, 0.0560, 28, bevel=0.006)
        mring(p, "trim", facing(q + Vector((s * 0.0100, 0, 0.0260)), (s * 0.35, 0, 1)) @ FLAT, 0.0400, 0.0060, 28, 8)
        c = frame(Vector((s * 0.0640, 1.3980, 0.1480)), Vector((s * 0.10, 1, 0.06)), (0, 0, 1))
        mtube(p, "shell", c, 0.0320, 0.1300, 26, bevel=0.004)
        for v in (-0.0660, 0.0660):
            mtube(p, "trim", sub(c, 0, v, 0), 0.0350, 0.0200, 26, bevel=0.005)
        for k in range(3):
            slab(p, "glow", sub(c, 0, -0.0300 + 0.0300 * k, 0.0300), (0.0130, 0.0220, 0.0080), 0.0030)
        hose(p, [at(c, 0, 0.0760, 0), at(c, 0, 0.0960, 0.0040), Vector((s * 0.0560, 1.5000, 0.1860)), Vector((s * 0.0460, 1.5200, 0.1960))], 0.0070, "rubber", 8)
        hose(p, [at(c, 0, -0.0760, 0), at(c, 0, -0.0960, 0.0020), Vector((s * 0.0380, 1.2860, 0.1240)), Vector((s * 0.0300, 1.2560, 0.1000))], 0.0070, "rubber", 8)


def wheel(p):
    """A roda do sol, ao meio das costas: no jogo anda à roda."""
    m = facing(HUB, (0, 0.02, 1))
    br.gear(p, "trim", sub(m, 0, 0, 0.0220) @ FLAT, 0.0860, 24, 0.0160)
    mtube(p, "hazard", sub(m, 0, 0, 0.0320) @ FLAT, 0.0700, 0.0100, 36, bevel=0.003)
    sun(p, sub(m, 0, 0, 0.0350), 0.0340, 16, 0.86, 0.54, depth=0.0090)


WING_AT = lambda s: Vector((s * 0.1150, 1.6250, 0.1720))
SWEEP = 26.0                                                    # graus a que a asa foge para trás
WRIST_A, ELBOW_A = Vector((0.4300, 0.4200)), Vector((0.2000, 0.3000))        # as juntas da asa, no plano dela
# As penas compridas (azuis): (onde nascem, do cotovelo ao pulso, ângulo em repouso, ângulo abertas, comprimento).
LONG = ((1.00, 118, 48, 0.520), (0.93, 126, 62, 0.560), (0.85, 134, 76, 0.580), (0.76, 142, 90, 0.570), (0.67, 149, 103, 0.540), (0.57, 156, 116, 0.500), (0.46, 163, 128, 0.460))
SHORT = ((0.98, 168, 141, 0.430), (0.84, 172, 151, 0.410), (0.68, 176, 160, 0.380), (0.52, 180, 168, 0.340), (0.36, 184, 175, 0.290))          # as brancas, do ombro ao cotovelo
OPEN = 0.0                                                      # 0 = em repouso, 1 = abertas


def wing_plane(side):
    """O plano da asa: X para fora, Y para cima e Z para a frente do robô."""
    b = math.radians(SWEEP)
    x, y = Vector((side * math.cos(b), 0, math.sin(b))), Vector((0, 1, 0))
    m = Matrix((x, y, Vector((side * math.sin(b), 0, -math.cos(b))))).transposed().to_4x4()
    m.translation = WING_AT(side) + Vector((side * 0.0100, 0, 0.0300))
    return m


def quill(M, root, deg, w=0.0):
    """Onde nasce uma pena: Y ao comprido, à `deg` graus do cimo (para fora)."""
    return M @ T(root.x, root.y, w) @ Matrix.Rotation(math.radians(-deg), 4, "Z")


def long_quill(k, side, wide=None):
    t, rest, spread, _ln = LONG[k]
    return quill(wing_plane(side), ELBOW_A.lerp(WRIST_A, t), lerp(rest, spread, OPEN if wide is None else wide), 0.0030 * (k - 3))


def long_feather(p, k, side):
    """Uma pena azul da ponta da asa, com a pena branca e a escama de ouro que lhe cobrem a raiz."""
    m = long_quill(k, side)
    feather(p, m, LONG[k][3], 0.0960, "hazard", flip=side)
    feather(p, m @ T(0, 0, 0.0020 * (k % 2) - 0.0010), 0.2150, 0.0820, "shell", 0.0170, 0.0040, side)
    feather(p, m @ T(0, 0, 0.0020 * (k % 2) - 0.0010) @ Matrix.Rotation(math.radians(5), 4, "Z"), 0.1250, 0.0720, "trim", 0.0230, 0.0, side, False)


def wing(p, side):
    """A asa: os ossos de marfim com o seu cilindro, as coberturas de ouro e as penas brancas."""
    M = wing_plane(side)
    q = lambda v, w=0.0: at(M, v.x, v.y, w)
    zero = Vector((0.0, 0.0))
    for a, b, r0, r1 in ((zero, ELBOW_A, 0.0230, 0.0190), (ELBOW_A, WRIST_A, 0.0190, 0.0150)):
        stem(p, "metal", [q(a), q(a.lerp(b, 0.5)), q(b)], r0 * 0.72, r1 * 0.72, 12)
        d = b - a
        m = M @ T(a.x, a.y, 0) @ Matrix.Rotation(-math.atan2(d.x, d.y), 4, "Z")
        gem(p, "shell", m, [(x * w, v * d.length, z) for v, w, h in ((0.13, 0.0200, 0.0200), (0.50, 0.0300, 0.0260), (0.87, 0.0180, 0.0180)) for x, z in ((-1, -h * 0.5), (-1, h * 0.5), (1, -h * 0.5), (1, h * 0.5), (0, -h), (0, h))], 0.0030)
        slab(p, "trim", m @ T(0, d.length * 0.50, 0), (0.0640, 0.0140, 0.0560), 0.0050)
    ram(p, q(Vector((0.0500, 0.0060)), -0.0340), q(Vector((0.1980, 0.2300)), -0.0300), 0.0100, 0.45, "dark")
    for v, r_ in ((ELBOW_A, 0.0330), (WRIST_A, 0.0290)):
        mtube(p, "dark", M @ T(v.x, v.y, 0) @ FLAT, r_, 0.0620, 26, bevel=0.005)
        for z in (-1, 1):
            sun(p, M @ T(v.x, v.y, 0.0310 * z) @ (ID if z > 0 else Matrix.Rotation(math.pi, 4, "Y")), r_ * 0.56, 10, 0.60, 0.36, depth=0.0050)
    for k, (t, rest, spread, ln) in enumerate(SHORT):
        feather(p, quill(M, zero.lerp(ELBOW_A, t), lerp(rest, spread, OPEN), 0.0032 * (k - 2) - 0.0060), ln, 0.0860, "shell", flip=-1)
    # As coberturas: uma fila de escamas de ouro por cima da raiz das penas.
    for k in range(6):
        t = lerp(1.0, 0.24, k / 5)
        feather(p, quill(M, zero.lerp(ELBOW_A, t), lerp(lerp(168, 184, k / 5), lerp(142, 176, k / 5), OPEN), 0.0030 * (k % 2) - 0.0015), 0.1600, 0.0720, "trim", 0.0210, 0.0, flip=-1, spine=False)
    for k in range(3):
        feather(p, quill(M, ELBOW_A.lerp(WRIST_A, lerp(0.34, 0.02, k / 2)), lerp(lerp(166, 172, k / 2), lerp(134, 142, k / 2), OPEN), -0.0010), 0.1300, 0.0700, "trim", 0.0220, 0.0, spine=False)


HALO, HALO_R = Vector((0, 2.0400, 0.2150)), 0.2150


def halo(p):
    """A auréola: um aro de luz e, à volta, raios de ouro que flutuam sem nada que os segure. No jogo anda à roda."""
    m = facing(HALO, (0, 0.06, -1))
    lathe(p, "trim", m @ FLAT, [(HALO_R - 0.0080, -0.0070), (HALO_R + 0.0080, -0.0070), (HALO_R + 0.0110, 0.0), (HALO_R + 0.0080, 0.0070), (HALO_R - 0.0080, 0.0070), (HALO_R - 0.0110, 0.0), (HALO_R - 0.0080, -0.0070)], 72)
    mring(p, "glow", m @ FLAT, HALO_R - 0.0150, 0.0052, 72, 8)
    for k in range(20):
        a = 18 * k
        long = k % 2 == 1
        q, r0, ln, w = m @ Matrix.Rotation(math.radians(a - 90), 4, "Z"), HALO_R + 0.0260, 0.1360 if long else 0.0760, 0.0165 if long else 0.0120
        gem(p, "trim", q, [(0, r0, 0), (-w, r0 + ln * 0.30, 0), (w, r0 + ln * 0.30, 0), (0, r0 + ln * 0.30, -0.0080), (0, r0 + ln * 0.30, 0.0080), (0, r0 + ln, 0)], 0.0008)


# ======================================================================================
# Pescoço e cabeça
# ======================================================================================
SKULL = Body([
    (1.8460, 0, -0.1040, 0.0320, 0.0640, 0.0500), (1.8660, 0, -0.0920, 0.0620, 0.0920, 0.0700), (1.9000, 0, -0.0780, 0.0900, 0.1120, 0.1000),
    (1.9500, 0, -0.0660, 0.1110, 0.1240, 0.1260), (2.0000, 0, -0.0600, 0.1210, 0.1300, 0.1380), (2.0600, 0, -0.0540, 0.1190, 0.1240, 0.1380),
    (2.1100, 0, -0.0480, 0.1000, 0.1000, 0.1160), (2.1400, 0, -0.0440, 0.0700, 0.0680, 0.0820), (2.1540, 0, -0.0420, 0.0360, 0.0340, 0.0420)], 2.5)
FACE_Y, FACE_W, FACE_H = 1.9820, 0.2160, 0.0880


def front(x, y, lift=0.0):
    return ahead(SKULL, x, y, lift)


def eyelid(x):
    """O limite de cima do visor: o sobrolho em V, firme mas aberto, com o nasal ao meio."""
    return 1.9980 + 0.0280 * (abs(x) / (FACE_W / 2)) ** 0.9 - 0.0240 * max(0.0, 1 - abs(x) / 0.0150)


def cheek(x):
    """O limite de baixo do visor, a subir para os lados."""
    return 1.9400 + 0.0200 * (abs(x) / (FACE_W / 2)) ** 2


def neck(p):
    base, top = Vector((0, 1.7800, 0.0040)), Vector((0, 1.8820, -0.0440))
    d = top - base
    for k in range(6):
        mtube(p, "rubber" if k % 2 else "dark", frame(base.lerp(top, (k + 0.5) / 6), d), 0.0580 if k % 2 else 0.0660, d.length / 6 + 0.002, 26, bevel=0.004)
    for s in (-1, 1):
        ram(p, (s * 0.0860, 1.7760, -0.0240), (s * 0.0660, 1.8680, -0.0660), 0.0115, 0.45, "dark")
    gorget = Body([(1.7620, 0, 0.012, 0.1420, 0.1120, 0.1100), (1.7960, 0, 0.004, 0.1120, 0.0960, 0.0940), (1.8260, 0, -0.004, 0.1000, 0.0900, 0.0880)], 2.4)
    hoop(p, "shell", ID, gorget, 1.7660, 1.8120, 0.0040, 0.0160, 0.0040, 44)
    hoop(p, "trim", ID, gorget, 1.8100, 1.8230, 0.0070, 0.0160, 0.0040, 44)


def visor(p, role="face"):
    """O ecrã da cara: uma faixa aberta, com o sobrolho em V por cima."""
    nx, ny = bn._lod(28, 16), 4
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    grid = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            x = (i / nx - 0.5) * FACE_W * 0.995
            row.append(bm.verts.new(front(x, lerp(cheek(x), eyelid(x), j / ny), 0.0030)))
        grid.append(row)
    for a, b in zip(grid, grid[1:]):
        for i in range(nx):
            f = bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
            for loop in f.loops:
                c = loop.vert.co
                loop[uv].uv = (0.5 - c.x / FACE_W, 0.5 + (c.y - FACE_Y) / FACE_H)
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    if bm.faces[nx // 2].normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


def preview_face(p):
    """Só para os renders: os olhos do HÉLIO de sempre, dois sóis com o seu aro, debaixo do sobrolho (no jogo é o shader)."""
    for side in (-1, 1):
        for rad, role, lift in ((0.0225, "glow", 0.0046), (0.0168, "screen", 0.0052), (0.0118, "glow", 0.0058)):
            lid = lambda a, rad=rad: (math.cos(a), min(math.sin(a), (0.0135 + 0.26 * rad * math.cos(a)) / rad))
            oval(p, role, ID, lambda x, y, side=side, rad=rad, lift=lift: front(side * (0.0510 + rad * x), 1.9720 + rad * y, lift), (0, 0, -1), lid, 0.0030, 0.0003, 40, 3)


side_x = lambda d: abs(SKULL.flat(d, 2.0).x)
lid = lambda d: eyelid(side_x(d)) - 0.0010                                                # o diadema: por baixo…
rise = lambda d: 1.9980 + 0.0280 * (side_x(d) / (FACE_W / 2)) ** 0.9 + 0.0180 + 0.0520 * max(0.0, 1 - side_x(d) / 0.0400) ** 0.85      # …e por cima
jaw = lambda d: 1.8460 + 0.0600 * min(1.0, abs((d + 270) % 360 - 180) / 82) ** 1.2


def laurels(p, s):
    """Os louros do campeão, da gema às têmporas."""
    for k in range(5):
        d = -90 + (9.0, 21, 34, 48, 63)[k]
        d, step = (d, 6) if s > 0 else (180 - d, -6)
        a, b = SKULL.point(d, rise(d) + 0.0010, 0.0100), SKULL.point(d + step, rise(d + step) + 0.0010, 0.0100)
        along, n, y = (b - a).normalized(), SKULL.normal(d, rise(d)), rise(d)
        up = (SKULL.point(d, y + 0.010) - SKULL.point(d, y)).normalized()
        for lean, ln in ((52, 0.0470), (12, 0.0400)):
            feather(p, frame(a, along * math.cos(math.radians(lean)) + up * math.sin(math.radians(lean)) + n * 0.10, n), ln, 0.0200, "trim", 0.0042, 0.0, spine=False)


def fins(p, s, ear):
    """As três penas de cada lado do elmo, a subir para trás."""
    for lean, ln, wide in ((66, 0.1000, 0.0360), (44, 0.1240, 0.0400), (22, 0.1440, 0.0420)):
        feather(p, sub(ear, 0, 0, 0.0060 + 0.0001 * (66 - lean)) @ Matrix.Rotation(math.radians(s * lean), 4, "Z") @ T(0, 0.0140, 0) @ Matrix.Rotation(math.radians(-5), 4, "X"), ln, wide, "shell", 0.0085, 0.0040, -s)


def growths(p, where):
    """O que cresceu na armadura do corrompido (helio_poente.py); aqui, nada."""


def head(p, face_role="face"):
    solid(p, "dark", ID, SKULL, lift=-0.0060, nu=44, nv=16)
    visor(p, face_role)
    if face_role == "face":
        preview_face(p)
    # O diadema: o sobrolho de ouro, com o nasal entre os olhos e o bico da gema na testa.
    shell(p, "trim", ID, SKULL, (-90 - 84, -90 + 84), (lid, rise), 0.0165, 0.0230, 0.0036, 52, 3)
    g = facing(front(0, 2.0380, 0.0170), front(0, 2.0380, 0.02) - front(0, 2.0380, 0.0))
    sun(p, sub(g, 0, 0, 0.0), 0.0140, 10, 0.70, 0.44, depth=0.0050)
    for s in (1, -1):
        turn = mirrored(s)
        out = lambda d: d if s > 0 else 180 - d
        dome_low = lambda d: rise(d) - 0.0080 if out(d) < -6 else lerp(2.0360, 1.9560, min(1.0, (out(d) + 6) / 30))
        shell(p, "shell", ID, SKULL, turn(-89.9, 89.9), (dome_low, 2.1510), 0.0080, 0.0160, 0.0050, 34, 9)                   # a calote
        laurels(p, s)
        # As duas guardas das faces, em bico, com a fresta ao meio.
        shell(p, "shell", ID, SKULL, turn(-86.0, -8), (jaw, lambda d: cheek(side_x(d)) - 0.0020), 0.0120, 0.0180, 0.0040, 20, 6)
        edge = [SKULL.point(out(d), y, 0.0126) for d, y in ((-10, cheek(0.1180) - 0.0060), (-30, cheek(0.1000) - 0.0050), (-56, cheek(0.0640) - 0.0050), (-78, cheek(0.0300) - 0.0050), (-84.5, 1.9320), (-85.2, 1.9100), (-85.2, 1.8800), (-84.0, 1.8530))]
        hose(p, edge + [SKULL.point(out(d), jaw(d) + 0.0050, 0.0126) for d in (-74, -58, -40, -22, -10)], 0.0036, "trim", 8)
        ear = facing((s * 0.1230, 1.9900, -0.0480), (s, 0, 0))
        mtube(p, "dark", sub(ear, 0, 0, 0.0020) @ FLAT, 0.0400, 0.0220, 28, bevel=0.004)
        fins(p, s, ear)
        mtube(p, "trim", sub(ear, 0, 0, 0.0160) @ FLAT, 0.0320, 0.0110, 28, bevel=0.003)
        sun(p, sub(ear, 0, 0, 0.0205), 0.0170, 10, 0.60, 0.36, depth=0.0050)
    gem(p, "trim", ID, [front(x, y, h) for y, w in ((1.9300, 0.0050), (1.8620, 0.0050)) for x, h in ((-w, -0.0060), (w, -0.0060), (-w, 0.0010), (w, 0.0010), (0, 0.0050))], 0.0008)
    plume(p)
    nape(p)
    growths(p, "cabeca")


def plume(p):
    """O penacho do comandante: uma lâmina alta de esmalte, da testa à nuca, com a calha, a borda e os veios de ouro."""
    cy, cz, ry, rz = 2.0300, -0.0560, 0.1300, 0.1420

    def on(deg, h):                                      # (para a frente, para cima), a `h` da calote
        a = math.radians(deg)
        n = Vector((math.cos(a) / rz, math.sin(a) / ry)).normalized()
        return (-cz + rz * math.cos(a) + n.x * h, cy + ry * math.sin(a) + n.y * h)
    m = Matrix.Rotation(math.radians(90), 4, "Y")        # X local para a frente, Y para cima
    count = 15
    tall = lambda t: 0.0340 + 0.0700 * math.sin(math.pi * min(1.0, 0.14 + 0.76 * t)) ** 0.9
    low, high = (lambda t: lerp(33, 200, t)), (lambda t: lerp(41, 214, t))
    inner = [on(low(1 - k / 24), -0.0060) for k in range(25)]
    comb = lambda grow: [on(high((k + u) / count), tall((k + u) / count) * (1.0 + 0.075 * v) + grow) for k in range(count) for u, v in ((0.0, 0.0), (0.90, 1.0))]
    soft = bn.rk.DETAIL >= 1                             # no jogo, os cantos do penacho vão vivos
    bn.prism(p, "trim", m, comb(0.0040) + inner, 0.0150, 0.0010 * soft)
    bn.prism(p, "hazard", m, comb(-0.0030) + inner, 0.0270, 0.0030 * soft)
    for side in (-1, 1):
        f = lambda x, y, h, side=side: Vector((side * (0.0132 + h), y, -x))
        for k in range(1, count):
            inlay(p, f, on(low(k / count), 0.0100), on(high(k / count), tall(k / count) - 0.0060), 0.0016, 0.0010, 0.0, 0.0016, step=9.0)
    hose(p, [Vector((0, on(a, 0.0040)[1], -on(a, 0.0040)[0])) for a in range(32, 206, 14)], 0.0165, "trim", 10)


def nape(p):
    """A guarda da nuca: três lâminas a abrir para baixo."""
    tail = Body([(1.8060, 0, -0.0200, 0.1540, 0.12, 0.1700), (1.8800, 0, -0.0440, 0.1360, 0.12, 0.1500), (1.9560, 0, -0.0560, 0.1260, 0.12, 0.1420)], 2.4)
    for k, (y0, y1) in enumerate(((1.9040, 1.9560), (1.8600, 1.9120), (1.8160, 1.8680))):
        dip = lambda d, y=y0: y - 0.0100 * (1 - abs(d - 90) / 74)
        shell(p, "shell", ID, tail, (18 + 5 * k, 162 - 5 * k), (dip, y1), 0.0040 + 0.0030 * k, 0.0080, 0.0026, 18, 3)
        hose(p, [tail.point(90 + (72 - 5 * k) * u, dip(90 + (72 - 5 * k) * u) + 0.0026, 0.0066 + 0.0030 * k) for u in (-0.96, -0.72, -0.48, -0.24, 0, 0.24, 0.48, 0.72, 0.96)], 0.0032, "trim", 6)


# ======================================================================================
# Ancas (só dele): dois relógios de sol
# ======================================================================================
def pelvis(p):
    gem(p, "dark", ID, both([(0.0760, 1.2180, -0.0760), (0.0760, 1.2180, 0.0860), (0.0880, 1.1500, -0.0700), (0.0880, 1.1500, 0.0800), (0.0440, 1.0500, -0.0560), (0.0440, 1.0500, 0.0660)]), 0.0080)
    belt = Body([(1.1880, 0, 0.006, 0.1200, 0.1120, 0.1020), (1.2320, 0, 0.006, 0.1160, 0.1100, 0.1000)], 2.6)
    hoop(p, "trim", ID, belt, 1.1920, 1.2280, 0.0060, 0.0240, 0.0060, 48)
    for d in (-140, -40, 20, 50, 90, 130, 160):
        mtube(p, "metal", frame(belt.point(d, 1.2100, 0.0070), belt.normal(d, 1.2100)), 0.0070, 0.0080, 12)
    sun(p, facing((0, 1.2100, -0.1160), (0, 0, -1)), 0.0230, 12, 0.60, 0.36, depth=0.0080)
    # A banda da frente, com o sol da equipa, e a guarda de trás, com o número um do líder.
    b = facing((0, 1.1900, -0.1260), (0, 0.06, -1))
    scutcheon(p, b, [(-0.0420, 0.0), (0.0420, 0.0), (0.0460, -0.2100), (0.0, -0.2750), (-0.0460, -0.2100)], (0, -0.0780), (-90, -76, -104, -60, -120, -42, -138, 90, 60, 120), 0.0360, 0.0064, 0.0100, 0.0034)
    sun(p, sub(b, 0, -0.0780, 0.0040), 0.0190, 12, 0.66, 0.40, depth=0.0060)
    gem(p, "shell", ID, both([(0.0500, 1.1900, 0.1040), (0.0560, 1.1200, 0.1120), (0.0, 1.0000, 0.1040), (0.0420, 1.1820, 0.1180), (0.0460, 1.1240, 0.1260), (0.0, 1.0240, 0.1180)]), 0.0040)
    serial(p, plane((-0.0210, 1.1260, 0.1262), (0, 0.10, 1), (1, 0, 0)), "01", 0.0320, "trim", 0.0026)
    for s in (-1, 1):
        dial(p, s)


def dial(p, s):
    """A anca: o eixo da perna gira atrás do mostrador; o ponteiro de ouro faz sombra nas horas."""
    c = Vector((s * HIP.x, HIP.y, HIP.z))
    mtube(p, "metal", frame(c, X), 0.0300, 0.1700, 24)
    m = facing(c + Vector((s * 0.0860, 0.0060, -0.0060)), (s * 0.94, 0.16, -0.30))
    # O braço que o segura ao cinto.
    stem(p, "metal", [Vector((s * 0.0900, 1.2080, 0.0100)), Vector((s * 0.1560, 1.2180, 0.0080)), at(m, 0, 0.0560, -0.0140)], 0.0150, 0.0130, 14)
    mtube(p, "dark", sub(m, 0, 0, -0.0100) @ FLAT, 0.0700, 0.0220, 36, bevel=0.004)
    lathe(p, "trim", m @ FLAT, [(0.0860, -0.0100), (0.0880, 0.0000), (0.0850, 0.0060), (0.0760, 0.0060), (0.0720, 0.0020)], 36)
    lathe(p, "hazard", m @ FLAT, [(0.0730, 0.0010), (0.0720, 0.0030), (0.0, 0.0030)], 36)
    for k in range(12):
        a = math.radians(30 * k)
        q = sub(m, 0, 0, 0.0036) @ Matrix.Rotation(a, 4, "Z")
        gem(p, "trim", q, [(-0.0032, 0.0700, 0), (0.0032, 0.0700, 0), (0, 0.0700, 0.0024), (0, 0.0520 if k % 3 else 0.0360, 0.0)], 0.0)
    slab(p, "glow", sub(m, 0, 0, 0.0036) @ Matrix.Rotation(math.radians(-38 * s), 4, "Z") @ T(0, 0.0280, 0), (0.0044, 0.0420, 0.0018), 0.0004)       # a sombra, que nele é luz
    g = m @ Matrix.Rotation(math.radians(90), 4, "Y")               # o ponteiro: Z local vira para o lado
    gem(p, "trim", g, [(0, -0.0300, x) for x in (-0.0050, 0.0050)] + [(0, 0.0540, x) for x in (-0.0050, 0.0050)] + [(-0.0460, 0.0500, x) for x in (-0.0030, 0.0030)] + [(-0.0060, -0.0300, 0.0)], 0.0014)
    mtube(p, "metal", sub(m, 0, -0.0060, 0.0060) @ FLAT, 0.0110, 0.0080, 18, bevel=0.002)


# ======================================================================================
# Ombros e braços
# ======================================================================================
PAULDRON = Body([
    (-0.1020, 0.0220, 0, 0.1280, 0.1460, 0.1460), (-0.0300, 0.0160, 0, 0.1460, 0.1640, 0.1640), (0.0400, 0.0060, 0, 0.1400, 0.1570, 0.1570),
    (0.0920, -0.0100, 0, 0.1120, 0.1260, 0.1260), (0.1200, -0.0220, 0, 0.0700, 0.0800, 0.0800), (0.1290, -0.0260, 0, 0.0340, 0.0400, 0.0400)], 2.5)
ARC, FIELD_AT = 57.3 / 0.1550, -20.0                 # graus por metro à volta da ombreira, e para onde olha o esmalte


def shoulder(p, side):
    """A ombreira: a cúpula com o sol a nascer no esmalte, debruada a ouro, e duas lâminas em bico por baixo."""
    M = T(SHOULDER.x * side, SHOULDER.y, SHOULDER.z) @ (ID if side > 0 else S)
    solid(p, "dark", M, PAULDRON, -0.0700, 0.1200, lift=-0.0160, nu=34, nv=8)
    low = lambda d: -0.0940 + 0.0420 * min(1.0, abs(d) / 104) ** 1.4
    shell(p, "shell", M, PAULDRON, (-104, 104), (low, 0.1270), 0.0, 0.0200, 0.0060, 28, 10)
    for a, b in ((110, 172), (-172, -110)):
        shell(p, "shell", M, PAULDRON, (a, b), (-0.0100, 0.1270), 0.0, 0.0180, 0.0060, 8, 6)
    skin(p, "trim", M, lambda s, t: PAULDRON.point(lerp(-104, 104, s), low(lerp(-104, 104, s)) + lerp(-0.0040, 0.0120, t), 0.0070), Vector((0.014, -0.08, 0)), 0.0160, 0.0040, 30, 1)
    f = lambda x, y, h: M @ PAULDRON.point(FIELD_AT + x * ARC, y, h)
    field = [(-0.1080, -0.0340), (0.0, -0.0600), (0.1080, -0.0340), (0.0960, 0.0440), (0.0560, 0.0860), (-0.0560, 0.0860), (-0.0960, 0.0440)]
    enamel(p, f, field, 0.0034, 0.024)
    border(p, "trim", f, field, 0.0075, 0.0078, 0.0098, 0.025)
    beams(p, f, field, (0.0, -0.0760), (18, 34, 50, 66, 82, 98, 114, 130, 146, 162), 0.0360, 0.0048, 0.0032)       # o sol a nascer da borda
    oval(p, "trim", M, lambda x, y: PAULDRON.point(FIELD_AT + 0.0250 * x * ARC, -0.0560 + 0.0250 * y, 0.0060), Vector((0.0140, -0.05, 0)), lambda a: (math.cos(a), max(0.0, math.sin(a)) - 0.10 * max(0.0, -math.sin(a))), 0.0070, 0.0020, 28, 3)
    for k, (y0, y1, wide) in enumerate(((-0.1560, -0.0860, 72), (-0.2060, -0.1400, 60))):
        lame = Body([(y0 - 0.02, 0.0360 + 0.012 * k, 0, 0.1000 - 0.016 * k, 0.1200 - 0.018 * k, 0.1200 - 0.018 * k), (y1, 0.0240 + 0.012 * k, 0, 0.1140 - 0.012 * k, 0.1340 - 0.014 * k, 0.1340 - 0.014 * k)], 2.4)
        tip = lambda d, y0=y0, wide=wide: y0 + 0.0260 * (abs(d) / wide)
        shell(p, "shell", M, lame, (-wide, wide), (tip, y1), 0.0, 0.0120, 0.0040, 18, 4)
        hose(p, [M @ lame.point(wide * u, tip(wide * u) + 0.0030, 0.0012) for u in (-0.96, -0.5, 0, 0.5, 0.96)], 0.0032, "trim", 6)
    mtube(p, "trim", M @ frame((-0.0260, 0.1290, 0), Y), 0.0400, 0.0120, 28, bevel=0.004)          # o botão do cimo
    mtube(p, "hazard", M @ frame((-0.0260, 0.1350, 0), Y), 0.0260, 0.0080, 24, bevel=0.002)
    for a in (118, 130, 142):
        slab(p, "team", M @ facing(PAULDRON.point(a, 0.0400, 0.0020), PAULDRON.normal(a, 0.0400)), (0.0110, 0.0200, 0.0050), 0.0016)
    growths(p, "ombro.R" if side > 0 else "ombro.L")


UPPER = Body([(-0.3000, 0, 0, 0.0420, 0.0460, 0.0460), (-0.2200, 0, 0, 0.0540, 0.0580, 0.0580), (-0.0700, 0, 0, 0.0500, 0.0540, 0.0540)], 2.5)


def upper_arm(p, side):
    F = limb(SHOULDER, ELBOW, side)
    ln = (SHOULDER - ELBOW).length
    mtube(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0600, 0.1500, 28, bevel=0.008)
    solid(p, "dark", F, UPPER, nu=26, nv=7)
    shell(p, "shell", F, UPPER, (-158, -34), (-0.2760, -0.1500), 0.0100, 0.0140, 0.0050, 12, 5)
    shell(p, "shell", F, UPPER, (-26, 72), (-0.2760, -0.1500), 0.0080, 0.0140, 0.0050, 10, 5)
    hoop(p, "trim", F, UPPER, -0.2920, -0.2760, 0.0120, 0.0200, 0.0040, 32)
    ram(p, at(F, 0, -0.0600, 0.0640), at(F, 0, -ln + 0.0320, 0.0540), 0.0150, 0.42, "dark")
    for w in (-0.0300, 0.0300):
        slab(p, "dark", sub(F, 0, -ln + 0.0040, w), (0.0400, 0.0720, 0.0160), 0.0060)


# ---- o antebraço ----
# No referencial do antebraço (u para fora, v para o cotovelo, w para trás; com a arma em frente, w fica para baixo).
LN = (ELBOW - WRIST).length
FORE = Body([(-0.3200, 0, 0, 0.0600, 0.0620, 0.0620), (-0.2400, 0, 0, 0.0610, 0.0640, 0.0640), (-0.1400, 0, 0, 0.0660, 0.0700, 0.0700), (-0.0700, 0, 0, 0.0640, 0.0680, 0.0680), (-0.0300, 0, 0, 0.0520, 0.0560, 0.0560)], 2.5)
RING_V, RAY_R, RAY_LEAN = -0.3060, 0.0660, 7.0       # o aro do punho, onde os raios se agarram, e quanto se afastam deitados
RAY_LONG = 0.1500
PIVOT = Vector((0.1040, -0.3360, 0.0))               # o eixo da lâmina, por fora do punho
BLADE = 0.5200


def block(p, F):
    """O antebraço: a cotoveleira em bico, três chapas e o aro do punho."""
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0420, 0.1000, 26, bevel=0.006)
    for s in (-1, 1):
        mtube(p, "metal", sub(F, s * 0.0540, 0, 0, rot=(0, 0, 90)), 0.0340, 0.0120, 26, bevel=0.004)
        nut(p, "trim", sub(F, s * 0.0620, 0, 0, rot=(0, 0, 90)), 0.0170, 0.0090)
    gem(p, "shell", F, both([(0.0, 0.0140, 0.1040), (0.0360, 0.0560, 0.0560), (0.0360, -0.0500, 0.0620), (0.0, 0.0700, 0.0680), (0.0, -0.0600, 0.0780), (0.0420, 0.0, 0.0480), (0.0300, 0.0400, 0.0420), (0.0300, -0.0400, 0.0460)]), 0.0050)
    solid(p, "dark", F, FORE, -0.3180, -0.0320, lift=-0.0080, nu=30, nv=8)
    for a, b in ((-152, -28), (-20, 86), (94, 200)):
        shell(p, "shell", F, FORE, (a, b), (-0.2960, -0.0560), 0.0, 0.0140, 0.0050, 12, 8)
    hoop(p, "trim", F, FORE, RING_V - 0.0140, RING_V + 0.0100, 0.0100, 0.0200, 0.0050, 36)


def ray_frame(F, k, lean=RAY_LEAN):
    """Um raio do punho: Y ao comprido (deitado, aponta para o cotovelo) e X para fora."""
    return F @ T(0, RING_V, 0) @ Matrix.Rotation(math.radians(22.5 + 45 * k), 4, "Y") @ T(RAY_R, 0, 0) @ Matrix.Rotation(math.radians(-lean), 4, "Z")


def cuff_ray(p, F, k):
    """Um raio do punho: deitado, é uma canelura da manopla; aberto, é um raio da guarda."""
    m = ray_frame(F, k)
    long = RAY_LONG if k % 2 else RAY_LONG * 0.80
    gem(p, "trim", m, [(x, 0.0, z) for x in (-0.0010, 0.0060) for z in (-0.0200, 0.0200)] + [(0.0110, 0.0, 0.0)] + [(x, long * 0.52, z) for x in (0.0, 0.0050) for z in (-0.0215, 0.0215)] + [(0.0120, long * 0.52, 0.0), (0.0030, long, 0.0)], 0.0014)
    mtube(p, "metal", sub(m, 0.0020, 0, 0) @ FLAT, 0.0068, 0.0420, 12)


def half_blade(p, F, s):
    """Metade da lâmina (`s`: para que lado de w): aço, com a nervura de ouro e o fio de luz por dentro."""
    m = F @ T(*PIVOT)
    edge = ((0.0260, 0.0330), (0.0620, 0.0450), (0.3400, 0.0390), (BLADE, 0.0060))
    pts = []
    for v, w in edge:
        pts += [(u, v, s * 0.0030) for u in (-0.0080, 0.0080)] + [(u, v, s * min(w, 0.0170)) for u in (-0.0070, 0.0070)] + [(0.0, v, s * w)]
    gem(p, "metal", m, pts, 0.0008)
    gem(p, "trim", m, [(u, v, s * w) for u in (-0.0105, 0.0105) for v, w0, w1 in ((0.0200, 0.0030, 0.0190), (0.3600, 0.0030, 0.0120), (BLADE * 0.86, 0.0030, 0.0050)) for w in (w0, w1)], 0.0012)
    slab(p, "glow", sub(m, 0, (0.0300 + BLADE * 0.90) / 2, s * 0.0016), (0.0150, BLADE * 0.90 - 0.0300, 0.0030), 0.0004)
    dome_ = [(math.cos(math.pi * k / 10) * 0.0290, s * math.sin(math.pi * k / 10) * 0.0290) for k in range(11)]
    bn.prism(p, "trim", m @ Matrix.Rotation(math.radians(90), 4, "Y") @ Matrix.Rotation(math.radians(90), 4, "Z"), [(a, -b) for a, b in dome_], 0.0200, 0.0020)


def forearm(model, side, sfx):
    F = limb(ELBOW, WRIST, side)
    p = model.part("antebraco" + sfx, "antebraco" + sfx)
    block(p, F)
    if side < 0:
        for k in range(8):
            cuff_ray(p, F, k)
        shield(model.part("escudo" + sfx, "antebraco" + sfx), F)


def sword(model, side, sfx):
    """As peças que se mexem no braço direito."""
    if side < 0:
        return
    F = limb(ELBOW, WRIST, side)
    part = lambda name: model.part(name + sfx, "antebraco" + sfx)
    for k in range(8):
        cuff_ray(part(f"raio{k}"), F, k)
    for s, name in ((1, "lamina0"), (-1, "lamina1")):
        half_blade(part(name), F, s)
    p = part("eixo")                                    # o eixo da tesoura, com o sol da equipa por fora
    m = F @ T(*PIVOT) @ Matrix.Rotation(math.radians(90), 4, "Y")
    mtube(p, "dark", m @ FLAT, 0.0170, 0.0340, 24, bevel=0.003)
    sun(p, sub(m, 0, 0, 0.0130), 0.0170, 10, 0.66, 0.40, depth=0.0060)
    slab(p, "dark", F @ T(0.0800, -0.3260, 0), (0.0340, 0.0300, 0.0300), 0.0060)
    light_tip(part("ponta"), F @ T(PIVOT.x, PIVOT.y, 0))


def light_tip(p, m):
    """A ponta de luz, guardada entre as duas metades da lâmina."""
    gem(p, "glow", m, [(u, -v, w) for v, half, thick in ((0.1600, 0.0170, 0.0050), (0.4600, 0.0150, 0.0050), (0.5400, 0.0090, 0.0036)) for u in (-thick, thick) for w in (-half, half)] + [(0, -0.6000, 0)], 0.0006)


def shield(p, F):
    """O escudo: um brasão curvo de esmalte, com o sol ao meio e os raios até à moldura de ouro."""
    turn = F @ T(0.0980, -0.1500, -0.0100) @ Matrix.Rotation(math.radians(24), 4, "Y")       # um pouco virado para a frente
    R = 0.4200

    def f(x, y, h):                     # X ao largo (para trás), Y ao alto, a altura para fora
        a = x / R
        return at(turn, R * (math.cos(a) - 1) + h * math.cos(a), y, (R + h) * math.sin(a))
    shape = [(-0.1720, 0.2350), (0.1720, 0.2350), (0.1720, 0.0100), (0.1420, -0.1100), (0.0780, -0.2200), (0.0, -0.2950), (-0.0780, -0.2200), (-0.1420, -0.1100), (-0.1720, 0.0100)]
    inner = bn.inset(ccw(shape), 0.0120)
    enamel(p, f, inner, 0.0100, 0.040)
    border(p, "trim", f, inner, 0.0180, 0.0190, 0.0260, 0.035, 0.0040)
    border(p, "shell", f, bn.inset(inner, 0.0160), 0.0100, 0.0130, 0.0050, 0.035, 0.0010)
    beams(p, f, bn.inset(inner, 0.0180), (0, 0.0200), [90 + 15 * k for k in range(24)], 0.0800, 0.0062, 0.0098)
    lining = within(ccw(shape))                          # o forro, do lado de dentro
    bm = bmesh.new()
    for i in range(8):
        for j in range(8):
            a, b = -0.1720 + 0.0430 * i, -0.2950 + 0.06625 * j
            q = lining([(a, b), (a + 0.0430, b), (a + 0.0430, b + 0.06625), (a, b + 0.06625)])
            if len(q) > 2:
                bm.faces.new([bm.verts.new(f(x, y, -0.0060)) for x, y in q])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    p.add("dark", bm, ID)
    c = f(0, 0.0200, 0.0120)
    m = facing(c, f(0, 0.0200, 0.03) - c, F.to_3x3() @ Y)
    mtube(p, "shell", sub(m, 0, 0, 0.0) @ FLAT, 0.0760, 0.0160, 40, bevel=0.004)
    sun(p, sub(m, 0, 0, 0.0080), 0.0440, 16, 0.78, 0.50, depth=0.0110)
    for v in (-0.0700, 0.0700):                         # os dois braços que o prendem
        slab(p, "metal", sub(F, 0.0800, -0.1500 + v, 0), (0.0600, 0.0260, 0.0400), 0.0060)


# ---- as mãos ----
PRONATION = 34.0


def hand_frame(side, pronation=PRONATION):
    return limb(WRIST, WRIST - (ELBOW - WRIST), side) @ Matrix.Rotation(math.radians(pronation), 4, "Y") @ Matrix.Scale(HAND, 4)


def hand_rest(side, pose="solta"):
    return bt.hand_shape(hand_frame(side), bt.POSES[pose])


def phalanx(p, m, length, width, height, last):
    mtube(p, "metal", sub(m, rot=(90, 0, 0)), height * 0.42, width * 1.04, 14)
    c = sub(m, 0, -length / 2, 0)
    slab(p, "dark", c, (height * 0.90, length * 0.94, width * 0.88), 0.0040)
    slab(p, "trim" if last else "shell", sub(c, height * 0.34, 0, 0), (height * 0.50, length * (0.84 if last else 0.76), width * 0.90), 0.0030)


def hand(model, side, sfx, pose="solta"):
    """A manopla: dedos compridos, com uma lâmina de marfim em cada osso e a ponta de ouro."""
    bone = "mao" + sfx
    rest = hand_rest(side, pose)
    H = rest["palma"]
    p = model.part("palma" + sfx, bone)
    mtube(p, "metal", sub(H, 0, 0.0100, 0), 0.0240, 0.0480, 22, bevel=0.003)
    for k in range(3):
        mtube(p, "rubber" if k % 2 else "dark", sub(H, 0, -0.0140 + 0.0100 * k, 0), 0.0320 - 0.0030 * (k % 2), 0.0104, 24, bevel=0.003)
    palm = sub(H, 0, -0.056, 0)
    slab(p, "dark", palm, (0.0360, 0.0760, 0.0860), 0.0120)
    slab(p, "shell", sub(palm, 0.0170, 0.0060, 0), (0.0160, 0.0560, 0.0780), 0.0066)
    slab(p, "trim", sub(palm, 0.0200, -0.0320, 0), (0.0160, 0.0140, 0.0860), 0.0050)
    for i, lengths in enumerate(br.DIGITS):
        for k, length in enumerate(lengths):
            phalanx(model.part(f"dedo{i}{k}{sfx}", bone), rest[f"dedo{i}{k}"], length, 0.0186, 0.0186, k == 2)
    p = model.part("polegar0" + sfx, bone)
    slab(p, "dark", sub(rest["polegar0"], 0, -0.015, 0), (0.0200, 0.0360, 0.0220), 0.0066)
    for k, length in enumerate(br.THUMB):
        phalanx(model.part(f"polegar{k + 1}{sfx}", bone), rest[f"polegar{k + 1}"], length, 0.0200, 0.0194, k == 1)


# Os instantes da transformação (0 = mão, 1 = espada).
FIST_AT, SWALLOW_AT = (0.0, 0.10), (0.10, 0.28)
SWING_AT, CENTRE_AT, TIP_AT = (0.24, 0.58), (0.54, 0.68), (0.66, 0.84)
RAYS_AT, RAYS_STEP = (0.58, 0.76), 0.022
SWALLOW, TIP_OUT, RAY_OPEN = 0.1900, 0.2600, 98.0
SHOW = {"ponta": 0.62}
HIDE = {"palma.R": 0.27, "dedo": 0.27, "polegar": 0.27}


def arm_motion(t, side=1, pose="solta", fire=0.0):
    """A transformação do braço direito: {peça: deslocação}, em coordenadas do corpo em repouso."""
    F = limb(ELBOW, WRIST, side)
    Fi = F.inverted()
    out = {}
    for k in range(8):
        a = ease(t, RAYS_AT[0] + RAYS_STEP * k, RAYS_AT[1] + RAYS_STEP * k, 0.06)
        out[f"raio{k}"] = ray_frame(F, k, lerp(RAY_LEAN, RAY_OPEN, a)) @ ray_frame(F, k).inverted()
    home = T(-PIVOT.x * ease(t, *CENTRE_AT), -0.0060 * ease(t, *CENTRE_AT), 0)
    for s, name in ((1, "lamina0"), (-1, "lamina1")):
        out[name] = F @ home @ about(PIVOT, Matrix.Rotation(math.radians(s * 180 * ease(t, *SWING_AT, 0.04)), 4, "X")) @ Fi
    out["eixo"] = F @ home @ Fi
    out["ponta"] = F @ home @ T(0, -TIP_OUT * ease(t, *TIP_AT) * (1 - 0.5 * fire), 0) @ Fi
    fist = ease(t, *FIST_AT)
    H = F @ T(0, SWALLOW * ease(t, *SWALLOW_AT), 0) @ T(0, -LN, 0) @ Matrix.Rotation(math.radians(lerp(PRONATION, 0.0, fist)), 4, "Y") @ Matrix.Scale(HAND, 4)
    now, rest = bt.hand_shape(H, bt.mix_pose(pose, "punho", fist)), hand_rest(side)
    for name in rest:
        out[name] = now[name] @ rest[name].inverted()
    return out


# ======================================================================================
# Pernas
# ======================================================================================
THIGH = Body([(-0.4400, 0, 0, 0.0620, 0.0680, 0.0640), (-0.3400, 0, 0, 0.0800, 0.0880, 0.0820), (-0.2000, 0, 0, 0.0960, 0.1040, 0.0980), (-0.0900, 0, 0, 0.0880, 0.0960, 0.0920), (-0.0500, 0, 0, 0.0700, 0.0760, 0.0740)], 2.5)
SHIN = Body([(-0.4500, 0, 0.002, 0.0540, 0.0580, 0.0540), (-0.3400, 0, 0.004, 0.0680, 0.0720, 0.0760), (-0.2000, 0, 0.008, 0.0880, 0.0880, 0.1020), (-0.1100, 0, 0.006, 0.0860, 0.0880, 0.0960), (-0.0600, 0, 0, 0.0680, 0.0720, 0.0740)], 2.5)


def thigh(p, side):
    """A coxa: comprida, com a cuja de marfim e, por cima, o fraldão de esmalte que cai do cinto."""
    F = limb(HIP, KNEE, side)
    ln = (HIP - KNEE).length
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0520, 0.1160, 28, bevel=0.007)
    solid(p, "dark", F, THIGH, lift=-0.0080, nu=30, nv=9)
    shell(p, "shell", F, THIGH, (-164, -16), (lambda d: -0.4260 + 0.0140 * abs(d + 90) / 74, -0.1000), 0.0, 0.0160, 0.0060, 16, 9)
    shell(p, "shell", F, THIGH, (-8, 76), (-0.4100, -0.1000), 0.0, 0.0160, 0.0060, 10, 8)
    shell(p, "shell", F, THIGH, (104, 188), (-0.3900, -0.1400), -0.0020, 0.0140, 0.0050, 10, 7)
    hose(p, [F @ THIGH.point(-90, v, 0.0014) for v in (-0.4180, -0.3400, -0.2500, -0.1700)], 0.0044, "trim", 8)
    hose(p, [F @ THIGH.point(d, -0.4240 + 0.0140 * abs(d + 90) / 74 + 0.0040, 0.0012) for d in (-160, -125, -90, -55, -20)], 0.0036, "trim", 6)
    ram(p, at(F, 0.0, -0.1200, 0.0920), at(F, 0, -ln + 0.0300, 0.0700), 0.0180, 0.42, "dark")
    # O fraldão de trás, de marfim, e o da frente, de esmalte: mexem-se com a coxa.
    q = F @ facing((0.0060, 0.0360, 0.1080), (0.14, 0.10, 1))
    gem(p, "shell", q, [(x, y, z) for x, y in ((-0.0560, 0.0), (0.0560, 0.0), (0.0600, -0.0980), (0.0, -0.1500), (-0.0600, -0.0980)) for z in (-0.0060, 0.0040)], 0.0030)
    hose(p, [at(q, x, y, 0.0050) for x, y in ((-0.0570, -0.0960), (-0.0290, -0.1210), (0.0, -0.1460), (0.0290, -0.1210), (0.0570, -0.0960))], 0.0034, "trim", 6)
    slab(p, "trim", sub(q, 0, 0.0060, 0), (0.1180, 0.0160, 0.0170), 0.0046)
    m = F @ facing((0.0040, 0.0480, -0.1140), (0.10, 0.12, -1))
    scutcheon(p, m, [(-0.0600, 0.0), (0.0600, 0.0), (0.0640, -0.1500), (0.0, -0.2250), (-0.0640, -0.1500)], (0, 0.0060), (-90, -76, -104, -62, -118, -46, -134, -28, -152), 0.0340)
    lathe(p, "trim", sub(m, 0, -0.0010, 0.0040) @ FLAT, [(0.0260, 0.0), (0.0260, 0.0030), (0.0200, 0.0060), (0.0, 0.0070)], 20, arc=(180.0, 360.0))
    slab(p, "trim", sub(m, 0, 0.0100, 0), (0.1300, 0.0180, 0.0200), 0.0050)
    for u in (-0.0440, 0.0440):
        mtube(p, "metal", sub(m, u, 0.0100, 0, rot=(0, 0, 90)), 0.0115, 0.0200, 16, bevel=0.002)


def knee(p, F):
    """O joelho: a joelheira em bico com um sol de lado, como a asa da joelheira dos cavaleiros."""
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0500, 0.1200, 28, bevel=0.008)
    for s in (-1, 1):
        q = F @ facing((s * 0.0640, 0, 0), (s, 0, 0))
        mtube(p, "dark", q @ FLAT, 0.0420, 0.0140, 28, bevel=0.003)
        sun(p, sub(q, 0, 0, 0.0060), 0.0230, 12, 0.70, 0.42, depth=0.0070, lens=s > 0)
    gem(p, "shell", F, both([(0.0440, 0.0640, -0.0600), (0.0600, 0.0, -0.0440), (0.0440, -0.0660, -0.0600), (0.0240, 0.0520, -0.0900), (0.0320, 0.0, -0.0920), (0.0240, -0.0540, -0.0900), (0.0, 0.0820, -0.0800), (0.0, 0.0, -0.1120), (0.0, -0.0860, -0.0780)]), 0.0050)
    hose(p, [at(F, 0, v, w) for v, w in ((0.0780, -0.0830), (0.0400, -0.1000), (0.0, -0.1120), (-0.0420, -0.1000), (-0.0820, -0.0810))], 0.0044, "trim", 8)


def shin(p, side):
    """A canela: a greva de marfim com a aresta de ouro; atrás, a barriga da perna e os cilindros do tornozelo."""
    F = limb(KNEE, ANKLE, side)
    ln = (KNEE - ANKLE).length
    knee(p, F)
    solid(p, "dark", F, SHIN, lift=-0.0080, nu=30, nv=9)
    foot_line = lambda d: -0.4400 + 0.0300 * abs(d + 90) / 74
    shell(p, "shell", F, SHIN, (-164, -16), (foot_line, -0.0900), 0.0, 0.0160, 0.0060, 16, 9)
    hose(p, [F @ SHIN.point(-90, v, 0.0016) for v in (-0.4340, -0.3400, -0.2300, -0.1200)], 0.0050, "trim", 8)
    hose(p, [F @ SHIN.point(d, foot_line(d) + 0.0040, 0.0012) for d in (-160, -125, -90, -55, -20)], 0.0036, "trim", 6)
    for s in (-1, 1):
        turn = mirrored(s)
        shell(p, "shell", F, SHIN, turn(4, 84), (-0.3300, -0.1000), 0.0, 0.0140, 0.0050, 10, 7)
        ram(p, at(F, s * 0.0260, -0.3000, 0.0640), at(F, s * 0.0320, -ln + 0.0120, 0.0560), 0.0125, 0.45, "dark")
        for k in range(2):                              # as caneluras da greva
            hose(p, [F @ SHIN.point(-90 + s * d, v, 0.0008) for d, v in ((22 + 16 * k, -0.1160), (18 + 13 * k, -0.2300), (13 + 9 * k, -0.3500 + 0.0300 * k))], 0.0024, "trim", 6)


GROUND = -ANKLE.y
TOE_HINGE = (GROUND + 0.0340, -0.1180)


def foot_frame(side):
    return bn.foot_frame(side, LEG)


def foot(p, side):
    """O sapato de ferro, comprido e em bico: a sola, o calcanhar com a espora e três lâminas no peito do pé."""
    F = foot_frame(side)
    v, w = TOE_HINGE
    flat = Matrix.Rotation(math.radians(90), 4, "X")
    bn.prism(p, "rubber", F @ T(0, GROUND + 0.0110, 0) @ flat, [(-0.0440, 0.1060), (0.0440, 0.1060), (0.0600, 0.0600), (0.0640, w + 0.004), (-0.0640, w + 0.004), (-0.0600, 0.0600)], 0.0220, 0.0040)
    gem(p, "shell", F, both([(0.0420, GROUND + 0.0220, 0.1040), (0.0580, GROUND + 0.0220, 0.0560), (0.0600, GROUND + 0.0220, w + 0.006), (0.0360, GROUND + 0.0900, 0.0900), (0.0480, GROUND + 0.0940, 0.0500), (0.0500, GROUND + 0.0640, w + 0.008), (0.0440, GROUND + 0.1060, -0.0100)]), 0.0070)
    for k in range(3):                                  # as lâminas do peito do pé
        a = k / 3
        z = lerp(-0.0360, w + 0.0160, a)
        h = lerp(0.1220, 0.0800, a)
        gem(p, "trim" if k == 1 else "shell", F, both([(0.0500 - 0.001 * k, GROUND + h - 0.0340, z), (0.0360, GROUND + h - 0.0040, z), (0.0, GROUND + h + 0.0040, z), (0.0520 - 0.001 * k, GROUND + h - 0.0460, z - 0.0360), (0.0380, GROUND + h - 0.0180, z - 0.0380), (0.0, GROUND + h - 0.0090, z - 0.0420)]), 0.0026)
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0380, 0.1100, 26, bevel=0.006)
    for s in (-1, 1):
        mtube(p, "metal", sub(F, s * 0.0600, 0, 0, rot=(0, 0, 90)), 0.0300, 0.0130, 24, bevel=0.004)
        nut(p, "trim", sub(F, s * 0.0690, 0, 0, rot=(0, 0, 90)), 0.0150, 0.0080)
    gem(p, "trim", F, [(x, GROUND + 0.0600 + y, 0.0980) for x in (-0.0120, 0.0120) for y in (-0.0120, 0.0120)] + [(0, GROUND + 0.0700, 0.1500)], 0.0020)


def toe(p, side):
    """A ponta do pé: uma lâmina de marfim e o bico de ouro."""
    F = foot_frame(side)
    v, w = TOE_HINGE
    mtube(p, "metal", sub(F, 0, v, w, rot=(0, 0, 90)), 0.0110, 0.1240, 16)
    flat = Matrix.Rotation(math.radians(90), 4, "X")
    bn.prism(p, "rubber", F @ T(0, GROUND + 0.0110, 0) @ flat, [(-0.0630, w - 0.004), (0.0630, w - 0.004), (0.0500, w - 0.0760), (0.0140, w - 0.1360), (-0.0140, w - 0.1360), (-0.0500, w - 0.0760)], 0.0220, 0.0040)
    gem(p, "shell", F, both([(0.0600, GROUND + 0.0220, w - 0.004), (0.0500, GROUND + 0.0600, w - 0.004), (0.0, GROUND + 0.0740, w - 0.004), (0.0500, GROUND + 0.0220, w - 0.0720), (0.0360, GROUND + 0.0480, w - 0.0660), (0.0, GROUND + 0.0600, w - 0.0640)]), 0.0040)
    gem(p, "trim", F, both([(0.0490, GROUND + 0.0180, w - 0.0700), (0.0350, GROUND + 0.0460, w - 0.0660), (0.0, GROUND + 0.0570, w - 0.0640), (0.0120, GROUND + 0.0180, w - 0.1420), (0.0, GROUND + 0.0300, w - 0.1440)]), 0.0030)


# ======================================================================================
# O modelo inteiro
# ======================================================================================
def build_body(model, face_role="face"):
    head(model.part("cabeca", "cabeca"), face_role)
    neck(model.part("pescoco", "pescoco"))
    torso(model.part("peito", "peito"))
    back(model.part("costas", "peito"))
    halo(model.part("aureola", "peito"))
    wheel(model.part("roda", "peito"))
    waist(model.part("cintura", "bacia"))
    pelvis(model.part("bacia", "bacia"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        wing(model.part("asa" + sfx, "peito"), side)
        for k in range(len(LONG)):
            long_feather(model.part(f"pena{k}{sfx}", "peito"), k, side)
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model, side, sfx)
        sword(model, side, sfx)
        hand(model, side, sfx)
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)


def bones():
    out = [
        ("bacia", None, Vector((0, HIP.y, 0.010)), Vector((0, 1.300, 0.008))),
        ("peito", "bacia", Vector((0, 1.300, 0.008)), Vector((0, 1.760, 0.0))),
        ("pescoco", "peito", Vector((0, 1.770, 0.004)), Vector((0, 1.870, -0.040))),
        ("cabeca", "pescoco", Vector((0, 1.870, -0.040)), Vector((0, 2.140, -0.044))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = foot_frame(side)
        hinge = at(fm, 0, *TOE_HINGE)
        out += [("braco" + sfx, "peito", sh, el), ("antebraco" + sfx, "braco" + sfx, el, wr),
                ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.16),
                ("coxa" + sfx, "bacia", hp, kn), ("canela" + sfx, "coxa" + sfx, kn, an),
                ("pe" + sfx, "canela" + sfx, an, hinge), ("dedos" + sfx, "pe" + sfx, hinge, at(fm, 0, TOE_HINGE[0] - 0.01, -0.250))]
    return out


def acao(outdir, me=None):
    """Um render em guarda: a espada feita, o escudo à frente e as asas abertas."""
    global OPEN
    out = cena.folder(outdir)
    me = me or sys.modules[__name__]
    OPEN = 1.0
    objs, arm, _mats = cena.scene(me)
    br.apply_motion(objs, arm_motion(1.0), ".R")
    cena.reveal(me, objs, 1.0)
    rots = {"peito": [((0, 1, 0), 10)], "cabeca": [((0, 1, 0), -8)]}
    posed = bn.pose(arm, rots)
    aims = {}
    for sfx, ankle, yaw in ((".L", Vector((-0.230, 0.1400, -0.1500)), -0.20), (".R", Vector((0.250, 0.1400, 0.1500)), 0.42)):
        hip = bn.b2g(posed["coxa" + sfx].translation)
        joint = bn.two_bone(hip, ankle, (HIP - KNEE).length, (KNEE - ANKLE).length, Vector((yaw, 0, -1)))
        aims["coxa" + sfx], aims["canela" + sfx] = joint - hip, ankle - joint
        aims["pe" + sfx], aims["dedos" + sfx] = Vector((yaw, TOE_HINGE[0] / -TOE_HINGE[1], -1)), Vector((yaw, -0.076, -1))
    aims["braco.R"], aims["antebraco.R"] = Vector((0.66, -0.70, -0.28)), Vector((0.34, 0.82, -0.46))
    aims["braco.L"], aims["antebraco.L"] = Vector((-0.34, -0.90, -0.26)), Vector((0.62, 0.06, -0.78))
    bn.pose(arm, rots, aims, rolls={"antebraco.R": SWORD_ROLL, "antebraco.L": SHIELD_ROLL})
    cam = br.stage(900, 1200)
    bn.aim(cam, (0.06, 1.24, 0.0), (-0.34, 0.06, -0.94), dist=9.4)
    bn.shot(out / "estudio-acao.png")


SWORD_ROLL, SHIELD_ROLL = 70.0, 0.0
COMMANDS = {"acao": acao}
ARM_LOOK, ARM_FROM, ARM_FAR = 1.35, (0.92, 0.10, -0.38), 13.0           # o enquadramento de `braco`
ARM_PIECES = ("antebraco", "raio", "lamina", "eixo", "ponta", "palma", "dedo", "polegar")
CLOSE_UPS = (
    ("cara", (0.0, 2.000, -0.08), (-0.40, 0.14, -0.90), 2.40), ("frente", (0.0, 2.000, -0.08), (0.0, 0.02, -1.0), 2.40),
    ("peito", (0.0, 1.560, 0.0), (-0.24, 0.10, -0.96), 3.00), ("ancas", (0.0, 1.150, 0.0), (-0.52, 0.06, -0.84), 2.60), ("costas", (0.0, 1.560, 0.10), (0.36, 0.20, 0.90), 3.40),
    ("ombro", (-0.360, 1.640, 0.0), (-0.76, 0.22, -0.60), 2.40), ("escudo", (-0.480, 1.160, 0.0), (-0.86, 0.10, -0.50), 3.00), ("maod", (0.430, 1.080, 0.0), (0.80, 0.10, -0.60), 3.00),
    ("perna", (-0.150, 0.480, 0.0), (-0.62, 0.10, -0.78), 3.80), ("pes", (0.0, 0.120, -0.06), (-0.40, 0.30, -0.86), 2.60),
)

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
