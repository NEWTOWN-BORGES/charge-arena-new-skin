"""MAGNUS novo: o vilão que já foi herói, com o esqueleto construído pelas regras do BIT novo.

    python3 tools/blender/magnus_novo.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

Foi da equipa Raio Solar. O ECLIPSE corrompeu-o, fechou-o numa armadura preta e apagou-lhe a memória. É o mais forte e
o mais robusto de todos: 1,72 m até ao alto do elmo e metro e meio de largura, com os punhos à altura dos joelhos.

Lê-se nele o que lhe fizeram:
- no peito, o sol dourado da equipa está tapado por um eclipse: um disco negro preso por quatro garras, com a coroa
  vermelha à volta e os raios partidos de fora;
- atrás da cabeça resta metade da auréola solar, partida;
- na cabeça, a gaveta da memória está aberta e vazia, com os fios arrancados; uma garra do ECLIPSE agarra-lhe o crânio;
- às costas, a armadura fecha-se com três cadeados de lua, e as correntes seguram-na aos ombros;
- onde a tinta preta estalou vê-se o ouro antigo, e à cintura traz um farrapo da bandeira, sem saber porquê.

As ancas são só dele: cada perna pende de uma manilha de guindaste, um arco de aço da grossura de um pulso com o pino
atravessado.

A Bazuca: o antebraço engole o punho; os quatro pilares dos cantos disparam para a frente, dois a dois, e levam o
punho da armadura, que passa a ser a boca; sai o colar de aço, a rodar, e o foguete carrega; por baixo do cotovelo
saltam os dois escapes.

Coordenadas do Godot, como no kit: Y para cima, frente em -Z, direita do robô em +X.
"""
import math
import random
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
from bigorna_novo import mtube, nut, pin, ram  # noqa: E402  (a hidráulica pesada)
from bit_novo import S, T, ball, bolt, chbox, dome, hose, limb, mirror  # noqa: E402
from broto_novo import Body, ease, lerp, oval, shell, skin, solid, stem  # noqa: E402
from faisca_novo import both, gem  # noqa: E402
from mech_kit import at, frame, lathe, mbox, mring, plane, serial, sub  # noqa: E402

NAME = "MAGNUS"
HEIGHT = 1.86
PALETTE = {
    "shell": "343641", "trim": "5e1c2c", "dark": "121319", "metal": "848a98", "rubber": "08090b", "screen": "080405",
    "glow": "ff2b3a", "team": "72ddc6", "hazard": "c9973c", "label": "b3a482", "rust": "7d5b28",
}
FINISH = {"metal": (0.34, 0.85), "shell": (0.40, 0.35), "trim": (0.42, 0.25), "hazard": (0.34, 0.85), "rust": (0.46, 0.80), "dark": (0.50, 0.15), "rubber": (0.80, 0.0)}

HIP = Vector((0.205, 0.745, 0.010))
KNEE = Vector((0.232, 0.442, -0.018))
ANKLE = Vector((0.246, 0.172, 0.022))
SHOULDER = Vector((0.500, 1.345, 0.030))
ELBOW = Vector((0.592, 1.020, 0.066))
WRIST = Vector((0.626, 0.688, -0.030))
TOE_OUT = 10.0


def finish(mats):
    """Nos renders: o vermelho do ECLIPSE, carregado."""
    bsdf = mats["glow"].node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.30, 0.0, 0.004, 1)
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.006, 0.012, 1)
    bsdf.inputs["Emission Strength"].default_value = 1.0


HAND = 1.92
NUMBER = "label"                    # a cor do número na guarda da frente
ID = Matrix.Identity(4)
LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


# ======================================================================================
# Peças de uso geral
# ======================================================================================
def mirrored(s):
    """Ângulos de um `Body` do lado `s`: contam-se da frente (-90) para o lado (0) e para trás (90)."""
    return (lambda a, b: (a, b)) if s > 0 else (lambda a, b: (180 - b, 180 - a))


def slab(p, role, m, size, cut=0.012, taper=(1.0, 1.0)):
    chbox(p, role, m, size, min(cut, min(size) * 0.42), taper)


def hexa(p, role, m, r_, length):
    mtube(p, role, m, r_, length, 6)


def slash(p, body, a, b, width, role="hazard", lift=0.0014):
    """Um risco fundo na armadura, de (grau, altura) `a` a `b`: largo no meio e a morrer nas pontas."""
    def f(s, t):
        d, y = lerp(a[0], b[0], t), lerp(a[1], b[1], t)
        k = (s - 0.5) * width * max(0.04, math.sin(math.pi * t)) ** 0.7
        return body.point(d + k * 140, y + k * 0.7, lift)
    cx, cz = body.row((a[1] + b[1]) / 2)[:2]
    skin(p, role, ID, f, Vector((cx, (a[1] + b[1]) / 2, cz)), 0.0040, 0.0006, 3, 9)


def crescent(r_, c=0.42, k=0.78, n=14):
    """O contorno de uma lua (a marca do ECLIPSE), com a abertura para +X."""
    x = (1 - k * k + c * c) / (2 * c)
    a, b = math.acos(x), math.acos((x - c) / k)
    out = [(r_ * math.cos(t), r_ * math.sin(t)) for t in (lerp(a, math.tau - a, i / n) for i in range(n + 1))]
    return out + [(r_ * (c + k * math.cos(t)), r_ * k * math.sin(t)) for t in (lerp(math.tau - b, b, i / n) for i in range(1, n))]


def arc_bar(r0, r1, a0, a1, n=30, jag=(0, 0)):
    """O contorno de um arco chato entre dois raios; `jag` parte as pontas (graus)."""
    A = [math.radians(lerp(a0, a1, i / n)) for i in range(n + 1)]
    mid = (r0 + r1) / 2
    end, start = math.radians(a1 + jag[1]), math.radians(a0 - jag[0])
    out = [(r1 * math.cos(t), r1 * math.sin(t)) for t in A]
    out += [(mid * math.cos(end), mid * math.sin(end))] if jag[1] else []
    out += [(r0 * math.cos(t), r0 * math.sin(t)) for t in reversed(A)]
    return out + ([(mid * math.cos(start), mid * math.sin(start))] if jag[0] else [])


def ray(a, half, r0, r1, broken=False, seed=0):
    """O contorno de um raio de sol ao ângulo `a` (graus); partido, acaba a meio, em bico."""
    P = lambda r_, d: (r_ * math.cos(math.radians(a + d)), r_ * math.sin(math.radians(a + d)))
    if not broken:
        return [P(r0, -half), P(r1, 0), P(r0, half)]
    dice = random.Random(seed)
    m = lerp(r0, r1, 0.42)
    return [P(r0, -half), P(m * (1 + dice.uniform(-0.02, 0.05)), -half * 0.55), P(m * 0.93, -half * 0.10), P(m * (1 + dice.uniform(0.0, 0.06)), half * 0.30), P(r0, half)]


def octo(half, cut):
    """Um quadrado de cantos quebrados."""
    h, c = half, half - cut
    return [(h, -c), (h, c), (c, h), (-c, h), (-h, c), (-h, -c), (-c, -h), (c, -h)]


def ring8(p, role, m, outer, inner, height, bevel=0.004):
    """Um anel entre dois contornos de oito cantos, ao longo do Y de `m`."""
    bm = bmesh.new()
    loops = [[bm.verts.new((x, y, z)) for x, z in pts] for pts in (outer, inner) for y in (-height / 2, height / 2)]
    ob, ot, ib, it = loops
    for i in range(8):
        j = (i + 1) % 8
        for a, b in ((ob, ot), (ot, it), (it, ib), (ib, ob)):
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    if bevel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
    p.add(role, bm, m)


def hoop(p, role, m, body, y0, y1, lift, thick, cut=0.006, nu=48):
    """Um aro grosso à volta de um `Body`, entre duas alturas, com as arestas quebradas."""
    nu = bn._lod(nu, 16)
    prof = [(lift - thick, y0), (lift - cut, y0), (lift, y0 + cut), (lift, y1 - cut), (lift - cut, y1), (lift - thick, y1)]
    bm = bmesh.new()
    rows = [[bm.verts.new(body.flat(360 * i / nu, y, l_)) for l_, y in prof] for i in range(nu)]
    for i in range(nu):
        a, b = rows[i], rows[(i + 1) % nu]
        for k in range(len(prof)):
            j = (k + 1) % len(prof)
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, m)


def path_points(points, step):
    """Pontos a passo certo ao longo da curva pelos `points`."""
    pts = [Vector(q) for q in points]
    ext = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]
    fine = [bn._catmull(ext[i - 1], ext[i], ext[i + 1], ext[i + 2], k / 24) for i in range(1, len(ext) - 2) for k in range(24)] + [pts[-1]]
    out, left = [fine[0]], step
    for a, b in zip(fine, fine[1:]):
        ln = (b - a).length
        while ln > 1e-9 and left <= ln:
            a = a + (b - a) * (left / ln)
            out.append(a)
            ln = (b - a).length
            left = step
        left -= ln
    return out


def chain(p, points, size=0.0150, normal=(0, 0, 1), role="metal", turn=0):
    """Uma corrente de elos compridos, um ao alto e outro deitado."""
    pts = path_points(points, size * 2.35)
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        d = (b - a).normalized()
        n = Vector(normal)
        n = (n - d * n.dot(d)).normalized()
        n = n if (i + turn) % 2 else d.cross(n)
        mring(p, role, frame(a.lerp(b, 0.5), n, d) @ Matrix.Diagonal((1, 1, 1.52, 1)), size, size * 0.34, 14, 6)


def padlock(p, m, s=1.0):
    """Um cadeado do ECLIPSE (`m`: Z para fora, Y para cima): a buraca da chave é uma lua acesa."""
    m = m @ Matrix.Scale(s, 4)
    stem(p, "metal", [at(m, x, y, 0.0240) for x, y in ((-0.0320, 0.0), (-0.0320, 0.0360), (-0.0190, 0.0580), (0, 0.0650), (0.0190, 0.0580), (0.0320, 0.0360), (0.0320, 0.0))], 0.0100 * s, 0.0100 * s, 10)
    slab(p, "dark", sub(m, 0, -0.0360, 0.0240), (0.1080, 0.0880, 0.0480), 0.0120)
    slab(p, "shell", sub(m, 0, -0.0360, 0.0480), (0.0860, 0.0660, 0.0080), 0.0034)
    bn.prism(p, "glow", sub(m, 0, -0.0360, 0.0530), crescent(0.0210), 0.0040)
    for x in (-0.0350, 0.0350):
        bolt(p, at(m, x, -0.0610, 0.0520), m.to_3x3().normalized() @ Z, 0.0050 * s, washer=False)


# ======================================================================================
# Tronco
# ======================================================================================
TRUNK = Body([
    (0.880, 0, 0.020, 0.190, 0.165, 0.150), (0.960, 0, 0.010, 0.232, 0.205, 0.180), (1.060, 0, -0.006, 0.300, 0.258, 0.215),
    (1.180, 0, -0.018, 0.378, 0.300, 0.250), (1.300, 0, -0.010, 0.420, 0.306, 0.278), (1.400, 0, 0.020, 0.420, 0.262, 0.286),
    (1.480, 0, 0.060, 0.372, 0.196, 0.256), (1.550, 0, 0.100, 0.280, 0.130, 0.196), (1.590, 0, 0.120, 0.180, 0.080, 0.120)], 3.0)


def chest(x, y, lift=0.0):
    """A frente do tronco em (x, y), com o x em metros."""
    _cx, cz, a, bf, _bb = TRUNK.row(y)
    return Vector((x, y, cz - bf * max(0.0, 1 - (abs(x) / a) ** TRUNK.n) ** (1 / TRUNK.n) - lift))


def torso(p):
    solid(p, "dark", ID, TRUNK, lift=-0.0240, nu=48, nv=16)
    for s in (1, -1):
        turn = mirrored(s)
        out = lambda d: d if s > 0 else 180 - d                # o ângulo contado do lado direito
        # O peitoral: uma chapa fundida de cada lado, com a borda de baixo a subir para fora.
        low = lambda d: 1.1500 + 0.0011 * max(0.0, out(d) + 78)
        shell(p, "shell", ID, TRUNK, turn(-87.5, -24), (low, lambda d: 1.4700 - 0.0004 * (out(d) + 87)), 0.0100, 0.0360, 0.0120, 14, 8)
        shell(p, "trim", ID, TRUNK, turn(-22, 32), (1.1400, 1.4500), 0.0, 0.0280, 0.0080, 10, 7)
        shell(p, "shell", ID, TRUNK, turn(34, 87.5), (1.0700, 1.4900), 0.0060, 0.0320, 0.0100, 12, 9)
        shell(p, "shell", ID, TRUNK, turn(-74, 87), (1.4960, 1.5720), 0.0040, 0.0260, 0.0080, 16, 5)      # os trapézios
        shell(p, "dark", ID, TRUNK, turn(-24, 87), (0.9100, 1.1300), 0.0, 0.0180, 0.0050, 14, 6)           # os rins
        for k in range(3):                  # as grelhas dos rins, com o lume lá dentro
            hose(p, [TRUNK.point(d if s > 0 else 180 - d, 0.9650 + 0.0400 * k, 0.0010) for d in (6, 18, 30, 42)], 0.0060, "glow", 6)
            hose(p, [TRUNK.point(d if s > 0 else 180 - d, 0.9790 + 0.0400 * k, 0.0060) for d in (2, 16, 32, 46)], 0.0090, "shell", 6)
        for d, y in ((-80, 1.4400), (-52, 1.4400), (-30, 1.4300), (-29, 1.2300), (-52, 1.1980), (40, 1.4600), (80, 1.4600), (40, 1.1100), (80, 1.1100)):
            q = d if s > 0 else 180 - d
            mtube(p, "metal", frame(TRUNK.point(q, y, 0.0120 if d < 0 else 0.0080), TRUNK.normal(q, y)), 0.0120, 0.0080, 14, bevel=0.0030)
    # O ventre: três bandas grossas que se encavalitam.
    for k, (y0, y1, role) in enumerate(((0.9000, 0.9900, "shell"), (0.9820, 1.0720, "trim"), (1.0640, 1.1520, "shell"))):
        shell(p, role, ID, TRUNK, (-90 - 62, -90 + 62), (y0, y1), 0.0020 + 0.0070 * k, 0.0240, 0.0080, 18, 4)
    for s in (-1, 1):               # as costuras do peitoral e a grelha debaixo do braço
        br.seam(p, ID, TRUNK, -90 + s * 30, 1.4660, -90 + s * 34, 1.3560, 0.0060)
        br.seam(p, ID, TRUNK, -90 + s * 34, 1.3560, -90 + s * 66, 1.3440, 0.0060)
    scars(p)
    emblem(p)


def scars(p):
    """Os riscos: por baixo do preto ainda há ouro."""
    for k in range(3):
        slash(p, TRUNK, (-113 - 6.5 * k, 1.4620 - 0.004 * k), (-130 - 6.5 * k, 1.3300 + 0.012 * k), 0.0260, lift=0.0118)
    slash(p, TRUNK, (-44, 1.3200), (-62, 1.2050), 0.0200, lift=0.0118)
    slash(p, TRUNK, (-50, 1.4300), (-40, 1.3700), 0.0160, lift=0.0118)


def emblem(p):
    """O sol da equipa Raio Solar, tapado pelo eclipse."""
    y = 1.2900
    q, n = TRUNK.point(-90, y, 0.0140), TRUNK.normal(-90, y)
    m = facing(q, n)
    flat = Matrix.Rotation(math.radians(90), 4, "X")                # discos: o eixo ao longo do Z
    mtube(p, "rust", sub(m, 0, 0, 0.0020) @ flat, 0.1420, 0.0240, 40, bevel=0.004)
    mtube(p, "hazard", sub(m, 0, 0, 0.0140) @ flat, 0.1340, 0.0120, 40, bevel=0.003)
    for k in range(14):
        a = 360 / 14 * k + 8
        bn.prism(p, "hazard", sub(m, 0, 0, 0.0080), ray(a, 9.4, 0.1360, 0.2080 if k % 2 else 0.1880, k in (2, 3, 8), k), 0.0140, 0.0024)
    e = sub(m, 0.0150, 0.0110, 0.0200)
    mring(p, "glow", e @ flat, 0.1165, 0.0062, 44, 8)
    lathe(p, "dark", e @ flat, [(0.1140, -0.0060), (0.1140, 0.0100), (0.1040, 0.0180), (0.0700, 0.0240), (0.0340, 0.0268), (0.0, 0.0275)], 40)
    bn.prism(p, "glow", sub(e, -0.0040, 0, 0.0270) @ Matrix.Rotation(math.radians(24), 4, "Z"), crescent(0.0380), 0.0040)
    for a in (38, 142, 218, 322):               # as garras que o prendem ao peito
        g = m @ Matrix.Rotation(math.radians(a), 4, "Z")
        gem(p, "shell", g, [(0.0780, y_, z) for y_ in (-0.0120, 0.0120) for z in (0.0440, 0.0560)] + [(0.1300, y_, z) for y_ in (-0.0220, 0.0220) for z in (0.0360, 0.0600)]
            + [(0.1860, y_, z) for y_ in (-0.0260, 0.0260) for z in (0.0040, 0.0320)], 0.0040)
        nut(p, "metal", sub(g, 0.1560, 0, 0.0480) @ Matrix.Rotation(math.radians(62), 4, "X") @ Matrix.Rotation(math.radians(28), 4, "X"), 0.0120, 0.0140)


def mark(p, m, size):
    """A marca do dono na fivela: a lua do ECLIPSE."""
    bn.prism(p, "glow", m, crescent(size), 0.0040)


def rag(p):
    """O farrapo da bandeira do Raio Solar, preso ao cinto do lado esquerdo: meio sol dourado, a bainha queimada."""
    ox, top, oz, wide = -0.1060, 0.8640, -0.2260, 0.1760
    torn = ((0.0, 0.250), (0.10, 0.205), (0.22, 0.275), (0.34, 0.190), (0.46, 0.315), (0.58, 0.265), (0.68, 0.335), (0.80, 0.215), (0.90, 0.290), (1.0, 0.240))

    def length(s):
        for (a, x), (b, y) in zip(torn, torn[1:]):
            if s <= b:
                return lerp(x, y, (s - a) / (b - a))
        return torn[-1][1]

    def cloth(s, v, lift=0.0):
        """O pano: `s` ao largo, `v` a distância ao cinto."""
        t = v / 0.32
        fold = 0.0070 * math.sin(math.tau * 2.4 * s + 0.8) * (0.35 + t)
        return Vector((ox + (s - 0.5) * wide * (1 - 0.06 * t), top - v, oz - 0.034 * t - fold - lift))
    skin(p, "label", ID, lambda s, t: cloth(s, length(s) * t), (0, 0, -1), 0.0050, 0.0008, 60, 10)
    skin(p, "rust", ID, lambda s, t: cloth(s, length(s) * lerp(0.93, 1.0, t), 0.0012), (0, 0, -1), 0.0026, 0.0005, 60, 1)
    skin(p, "hazard", ID, lambda s, t: cloth(s, lerp(0.0340, 0.0430, t), 0.0012), (0, 0, -1), 0.0026, 0.0005, 24, 1)
    polar = lambda r_, a: cloth(0.5 + r_ * math.cos(a) / wide, 0.1420 - r_ * math.sin(a), 0.0012)
    skin(p, "hazard", ID, lambda s, t: polar(lerp(0.0020, 0.0300, t), math.pi * s), (0, 0, -1), 0.0026, 0.0004, 14, 2)
    for k in range(7):
        a = math.pi * (k + 0.5) / 7
        skin(p, "hazard", ID, lambda s, t, a=a: polar(lerp(0.0370, 0.0600, t), a + (s - 0.5) * 0.26 * (1 - 0.92 * t)), (0, 0, -1), 0.0026, 0.0003, 2, 3)
    slab(p, "metal", T(ox, top + 0.0040, oz + 0.0020), (wide + 0.0200, 0.0240, 0.0320), 0.0060)


# ======================================================================================
# Costas: a couraça fechada à chave, as correntes e o que resta da auréola
# ======================================================================================
def back(p):
    hump = [(0.1000, 1.1000, 0.2100), (0.2300, 1.1600, 0.2000), (0.2700, 1.3400, 0.2100), (0.2200, 1.5000, 0.2200), (0.0900, 1.5700, 0.2200),
            (0.0700, 1.1400, 0.3300), (0.1700, 1.2000, 0.3300), (0.2000, 1.3400, 0.3500), (0.1500, 1.4600, 0.3400), (0.0600, 1.5100, 0.3200)]
    gem(p, "shell", ID, both(hump), 0.0120)
    for s in (-1, 1):                   # os respiradouros da fornalha
        for k in range(4):
            q = Vector((s * 0.1280, 1.2300 + 0.0360 * k, 0.3400 + 0.0030 * k))
            slab(p, "glow", T(*q), (0.0720, 0.0090, 0.0060), 0.0020)
            slab(p, "dark", T(q.x, q.y + 0.0170, q.z + 0.0030) @ Matrix.Rotation(math.radians(24), 4, "X"), (0.0900, 0.0220, 0.0100), 0.0030)
    slab(p, "dark", T(0, 1.3150, 0.3380), (0.0360, 0.3600, 0.0300), 0.0080)             # a junta por onde a armadura se fechou
    locks(p)
    halo(p)


def locks(p):
    """Os três cadeados do ECLIPSE e as correntes que lhe seguram a armadura aos ombros."""
    for k, y in enumerate((1.4460, 1.3200, 1.1940)):
        padlock(p, facing((0, y, 0.3480 + (0.004 if k == 1 else -0.004)), (0, 0.06, 1)) @ Matrix.Rotation(math.radians((5, -4, 3)[k]), 4, "Z"), 0.86)
    for s in (-1, 1):
        chain(p, [(s * 0.0420, 1.4540, 0.3640), (s * 0.1500, 1.4560, 0.3700), (s * 0.2600, 1.4800, 0.3100), (s * 0.3500, 1.5160, 0.2100), (s * 0.4300, 1.5560, 0.1100)], 0.0160)
        chain(p, [(s * 0.0420, 1.2000, 0.3660), (s * 0.1400, 1.1720, 0.3500), (s * 0.2500, 1.1560, 0.2760), (s * 0.3400, 1.1760, 0.1800)], 0.0160)


HALO, HALO_R = Vector((0, 1.5950, 0.1950)), 0.2500


def halo(p):
    """Metade da auréola solar da equipa; a outra metade foi arrancada."""
    m = facing(HALO, (0, 0.10, -1))
    bn.prism(p, "hazard", m, arc_bar(HALO_R - 0.0170, HALO_R + 0.0170, -14, 128, 34, (5, 4)), 0.0260, 0.0040)
    bn.prism(p, "rust", sub(m, 0, 0, -0.0100), arc_bar(HALO_R - 0.0290, HALO_R + 0.0050, -10, 124, 34), 0.0140, 0.0020)
    bn.prism(p, "hazard", sub(m, 0.0060, -0.0060, 0) @ Matrix.Rotation(math.radians(6), 4, "Z"), arc_bar(HALO_R - 0.0170, HALO_R + 0.0170, 152, 186, 10, (4, 6)), 0.0260, 0.0040)
    for k, a in enumerate((-4, 20, 44, 68, 92, 116, 166)):
        bn.prism(p, "hazard", m, ray(a, 6.0, HALO_R + 0.0120, HALO_R + (0.1000 if k % 2 == 0 else 0.0700), k in (3, 6), k), 0.0160, 0.0030)
    for s in (-1, 1):                    # os dois braços que a seguravam
        a = Vector((s * 0.0900, 1.5400, 0.2400))
        b = at(m, -s * HALO_R * math.cos(math.radians(24)), HALO_R * math.sin(math.radians(24)), -0.0200) if s < 0 else Vector((0.1700, 1.6400, 0.2250))
        stem(p, "metal", [a, a.lerp(b, 0.5) + Vector((0, 0.010, 0.030)), b], 0.0130, 0.0100, 10)
    q = Vector((0.1700, 1.6400, 0.2250))                 # do lado partido, o coto da soldadura
    gem(p, "rust", T(*q), [(-0.018, -0.016, -0.014), (0.016, -0.018, -0.012), (0.020, 0.006, 0.012), (-0.014, 0.010, 0.014), (0.004, 0.030, 0.0), (0.012, 0.018, -0.012)], 0.0020)


# ======================================================================================
# Pescoço e cabeça
# ======================================================================================
def neck(p):
    base, top = Vector((0, 1.4200, -0.0700)), Vector((0, 1.4900, -0.1500))
    d = top - base
    for k in range(4):
        mtube(p, "rubber" if k % 2 else "dark", frame(base.lerp(top, (k + 0.5) / 4), d), 0.1080 if k % 2 else 0.1180, d.length / 4 + 0.002, 26, bevel=0.006)
    for s in (-1, 1):
        ram(p, (s * 0.1500, 1.4700, -0.0500), (s * 0.1000, 1.5000, -0.1500), 0.0180, 0.45, "dark")
        # Os cabos com que a garra se liga à fornalha.
        hose(p, [Vector((s * 0.0300, 1.6000, 0.0060)), Vector((s * 0.0620, 1.5900, 0.0800)), Vector((s * 0.0900, 1.5300, 0.1600)), Vector((s * 0.1000, 1.4700, 0.2600))], 0.0130, "rubber", 10)


SKULL = Body([
    (1.4700, 0, -0.2050, 0.1000, 0.1050, 0.0900), (1.5000, 0, -0.2080, 0.1360, 0.1420, 0.1200), (1.5500, 0, -0.2060, 0.1560, 0.1560, 0.1380),
    (1.6200, 0, -0.2000, 0.1580, 0.1520, 0.1450), (1.6700, 0, -0.1920, 0.1420, 0.1260, 0.1320), (1.7050, 0, -0.1820, 0.1080, 0.0820, 0.0960), (1.7180, 0, -0.1780, 0.0640, 0.0460, 0.0560)], 3.2)
FACE_Y, FACE_W, FACE_H = 1.5760, 0.2700, 0.0860


def front(x, y, lift=0.0):
    """A frente da cabeça em (x, y)."""
    _cx, cz, a, bf, _bb = SKULL.row(y)
    return Vector((x, y, cz - bf * max(0.0, 1 - (abs(x) / a) ** SKULL.n) ** (1 / SKULL.n) - lift))


def slit(x):
    """Os limites do ecrã em x: em cima, a pala carregada sobre o meio; em baixo, direito, com os cantos a subir."""
    k = min(1.0, abs(x) / (FACE_W / 2))
    return 1.5340 + 0.0300 * max(0.0, k - 0.72) / 0.28, 1.5960 + 0.0220 * k - 0.0240 * max(0.0, k - 0.86) / 0.14


def visor(p, role="face"):
    nx, ny = bn._lod(26, 14), 4
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    grid = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            x = (i / nx - 0.5) * FACE_W * 0.985
            lo, hi = slit(x)
            row.append(bm.verts.new(front(x, lerp(lo, hi, j / ny), 0.0030)))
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
    """Só para os renders: dois olhos carregados, um deles aos cortes, e a racha no vidro (no jogo é o shader)."""
    def eye(side, t0, t1, dx=0.0):
        def f(s, t):
            v = lerp(t0, t1, t)
            return front(side * (lerp(0.0220, 0.1040, s) + dx), lerp(1.5460 + 0.0080 * s, 1.5720 + 0.0290 * s, v), 0.0046)
        skin(p, "glow", ID, f, (0, 0, -1), 0.0030, 0.0004, 8, 2)
    eye(1, 0.0, 1.0)
    for t0, t1, dx in ((0.0, 0.20, 0.0), (0.27, 0.47, 0.0110), (0.54, 0.74, -0.0070), (0.81, 1.0, 0.0040)):          # este perde o sinal
        eye(-1, t0, t1, dx)
    crack = ((-0.118, 1.6060), (-0.092, 1.5920), (-0.098, 1.5760), (-0.062, 1.5640), (-0.068, 1.5480), (-0.044, 1.5340))
    for pts in (crack, ((-0.098, 1.5760), (-0.122, 1.5680)), ((-0.062, 1.5640), (-0.030, 1.5720), (-0.012, 1.5660))):
        for a, b in zip(pts, pts[1:]):
            hose(p, [front(*a, 0.0066), front((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0.0066), front(*b, 0.0066)], 0.0011, "metal", 6)


def head(p, face_role="face"):
    solid(p, "dark", ID, SKULL, lift=-0.0060, nu=44, nv=14)
    visor(p, face_role)
    if face_role == "face":
        preview_face(p)
    edge = [front(x, slit(x)[1], 0.0040) for x in (-0.1330, -0.1160, -0.0800, -0.0400, 0, 0.0400, 0.0800, 0.1160, 0.1330)]
    low = [front(x, slit(x)[0], 0.0040) for x in (0.1330, 0.0980, 0.0600, 0, -0.0600, -0.0980, -0.1330)]
    hose(p, edge + low + [edge[0]], 0.0070, "rubber", 8)
    for s in (1, -1):
        turn = mirrored(s)
        # A calote, em duas chapas com a costura ao meio, e as faces.
        shell(p, "shell", ID, SKULL, turn(-87, 88), (1.6440, 1.7140), 0.0080, 0.0200, 0.0060, 18, 6)
        shell(p, "shell", ID, SKULL, turn(-26, 86), (1.5120, 1.6380), 0.0080, 0.0180, 0.0060, 14, 6)
        # A pala: um sobrolho de aço, carregado para o meio.
        gem(p, "shell", ID if s > 0 else S, [(0.0, 1.5900, -0.3850), (0.0, 1.6340, -0.3700), (0.0, 1.6500, -0.3380), (0.0, 1.5960, -0.3400), (0.1060, 1.6180, -0.3580), (0.1060, 1.6480, -0.3420), (0.1000, 1.6620, -0.3060),
                                             (0.1640, 1.6240, -0.2700), (0.1640, 1.6480, -0.2600), (0.1560, 1.6160, -0.2300), (0.1500, 1.6500, -0.2300)], 0.0060)
        # O queixo de fora, com as duas presas.
        gem(p, "trim", ID if s > 0 else S, [(0.0, 1.5260, -0.3920), (0.0, 1.4660, -0.3820), (0.0, 1.4480, -0.3300), (0.0, 1.5260, -0.3400), (0.0900, 1.5280, -0.3780), (0.0820, 1.4640, -0.3640), (0.0760, 1.4480, -0.3000),
                                            (0.1420, 1.5340, -0.2900), (0.1300, 1.4760, -0.2700), (0.1360, 1.5320, -0.2300), (0.1200, 1.4760, -0.2300)], 0.0070)
        ear = frame((s * 0.1580, 1.5700, -0.1950), (s, 0, 0))
        mtube(p, "metal", ear, 0.0420, 0.0240, 24, bevel=0.004)
        mtube(p, "dark", sub(ear, 0, 0.0130, 0), 0.0320, 0.0100, 24, bevel=0.003)
        nut(p, "metal", sub(ear, 0, 0.0200, 0), 0.0130, 0.0100)
    slab(p, "trim", frame((0, 1.7160, -0.1900), (0, 0.10, 1)), (0.0300, 0.1900, 0.0240), 0.0080)            # a costura do elmo
    mouth(p)
    memory(p)
    grip(p)


def mouth(p):
    """A grelha da boca, com o lume lá dentro, e as duas presas."""
    for s in (-1, 1):
        for k in range(3):
            slab(p, "glow", T(s * (0.0130 + 0.0220 * k), 1.4960, -0.3920 + 0.0035 * k), (0.0070, 0.0340, 0.0080), 0.0020)
        gem(p, "metal", T(s * 0.1080, 1.5230, -0.3600), [(x, 0, z) for x in (-0.0120, 0.0120) for z in (-0.0100, 0.0100)] + [(x + s * 0.002, 0.0160, z) for x in (-0.0090, 0.0090) for z in (-0.0080, 0.0080)] + [(s * 0.008, 0.0340, 0.0020)], 0.0014)


def memory(p):
    """A gaveta da memória, do lado esquerdo do elmo: aberta, vazia e com os fios arrancados."""
    n = Vector((-0.42, 1, -0.12)).normalized()
    m = frame((-0.0830, 1.7060, -0.2100), n, (0, 0, -1))         # Y para fora, Z para a frente
    slab(p, "metal", sub(m, 0, 0.0040, 0), (0.0800, 0.0220, 0.1040), 0.0060)
    slab(p, "rubber", sub(m, 0, 0.0136, 0), (0.0600, 0.0060, 0.0840), 0.0020)
    for i in range(2):
        for k in range(4):
            slab(p, "hazard", sub(m, -0.0140 + 0.0280 * i, 0.0170, -0.0300 + 0.0200 * k), (0.0170, 0.0024, 0.0060), 0.0006)
    lid = sub(m, 0.0430, 0.0130, 0) @ Matrix.Rotation(math.radians(-14), 4, "Z") @ T(0.0370, 0.0, 0)
    slab(p, "shell", lid, (0.0680, 0.0090, 0.0960), 0.0040)
    slab(p, "dark", sub(lid, 0, 0.0050, 0), (0.0520, 0.0030, 0.0780), 0.0010)
    mtube(p, "metal", sub(m, 0.0430, 0.0130, 0, rot=(90, 0, 0)), 0.0070, 0.0960, 10)
    for (x, z), tip, role in (((0.0120, -0.0220), (0.0340, 0.0560, -0.0460), "trim"), ((-0.0060, 0.0060), (0.0060, 0.0660, 0.0100), "rubber"), ((0.0160, 0.0260), (0.0420, 0.0420, 0.0420), "trim")):
        a, b = Vector((x, 0.0150, z)), Vector(tip)
        pts = [at(m, *a), at(m, *(a.lerp(b, 0.4) + Vector((-0.010, 0.012, 0)))), at(m, *(a.lerp(b, 0.75) + Vector((0.006, 0.010, 0)))), at(m, *b)]
        hose(p, pts, 0.0036, role, 8)
        stem(p, "hazard", [pts[-2].lerp(pts[-1], 0.9), pts[-1] + (pts[-1] - pts[-2]) * 0.25], 0.0024, 0.0006, 6, 0.004)


def grip(p):
    """A garra do ECLIPSE: um disco na nuca com quatro dedos que apertam o elmo."""
    hub = facing((0, 1.6020, -0.0500), (0, 0.05, 1))
    flat = Matrix.Rotation(math.radians(90), 4, "X")
    mtube(p, "dark", sub(hub, 0, 0, 0.0100) @ flat, 0.0760, 0.0360, 30, bevel=0.006)
    mring(p, "glow", sub(hub, 0, 0, 0.0280) @ flat, 0.0560, 0.0050, 30, 8)
    bn.prism(p, "glow", sub(hub, 0, 0, 0.0300), crescent(0.0260), 0.0040)
    fingers = []
    for s in (-1, 1):
        fingers.append([Vector((s * 0.0500, 1.6500, -0.0400)), Vector((s * 0.0660, 1.7340, -0.1000)), Vector((s * 0.0640, 1.7480, -0.2300)), Vector((s * 0.0600, 1.7000, -0.3340)), Vector((s * 0.0560, 1.6460, -0.3700))])
        fingers.append([Vector((s * 0.0660, 1.6000, -0.0400)), Vector((s * 0.1480, 1.6100, -0.0700)), Vector((s * 0.1860, 1.6060, -0.1700)), Vector((s * 0.1840, 1.5960, -0.2700)), Vector((s * 0.1560, 1.5860, -0.3180))])
    centre = Vector((0, 1.6100, -0.1950))
    for pts in fingers:
        for k, (a, b) in enumerate(zip(pts, pts[1:])):
            d = b - a
            out = (a.lerp(b, 0.5) - centre).normalized()
            m = frame(a, d, out)
            w0, w1 = 0.0170 - 0.0026 * k, 0.0144 - 0.0026 * k
            if k < 3:
                gem(p, "dark", m, [(x * w0, 0.004, z) for x in (-1, 1) for z in (-0.0070, 0.0090)] + [(x * w1, d.length - 0.004, z) for x in (-1, 1) for z in (-0.0070, 0.0080)] + [(0, d.length * 0.5, 0.0150)], 0.0024)
                hexa(p, "metal", frame(b, m.to_3x3() @ X), 0.0080, w1 * 2.3)
            else:
                gem(p, "metal", m, [(x * w0, 0.004, z) for x in (-1, 1) for z in (-0.0060, 0.0080)] + [(0, d.length + 0.0060, -0.0040)], 0.0016)


# ======================================================================================
# Ancas (só dele): cada perna pende de uma manilha de guindaste
# ======================================================================================
def pelvis(p):
    gem(p, "dark", ID, both([(0.1500, 0.9080, -0.1300), (0.1500, 0.9080, 0.1400), (0.0800, 0.9080, -0.1660), (0.0800, 0.9080, 0.1660), (0.1560, 0.8300, -0.1200), (0.1560, 0.8300, 0.1300), (0.0700, 0.7000, -0.1200), (0.0700, 0.7000, 0.1300), (0.0400, 0.6700, -0.0900), (0.0400, 0.6700, 0.1000)]), 0.0120)
    # O cinto grosso, com a fivela.
    belt = Body([(0.8500, 0, 0.012, 0.2060, 0.1900, 0.1720), (0.9120, 0, 0.012, 0.2140, 0.1980, 0.1780)], 3.0)
    solid(p, "trim", ID, belt, nu=44, nv=2)
    for k in range(10):
        a = 36 * k + 18
        if abs((a + 90 + 180) % 360 - 180) > 30:
            mtube(p, "metal", frame(belt.point(a, 0.8810, 0.0010), belt.normal(a, 0.8810)), 0.0130, 0.0120, 14, bevel=0.003)
    b = facing(belt.point(-90, 0.8810, 0.0060), (0, 0, -1))
    gem(p, "metal", b, [(x, y, z) for x, y, z in ((-0.0700, -0.0300, 0), (0.0700, -0.0300, 0), (-0.0800, 0.0100, 0), (0.0800, 0.0100, 0), (-0.0600, 0.0420, 0), (0.0600, 0.0420, 0), (0, -0.0560, 0),
                                                   (-0.0580, -0.0220, 0.0200), (0.0580, -0.0220, 0.0200), (-0.0660, 0.0080, 0.0200), (0.0660, 0.0080, 0.0200), (-0.0500, 0.0320, 0.0200), (0.0500, 0.0320, 0.0200), (0, -0.0420, 0.0200))], 0.0030)
    mark(p, sub(b, 0, -0.0020, 0.0214), 0.0230)
    # A guarda da frente, em escudo, com o número já meio apagado, e a de trás.
    gem(p, "shell", ID, both([(0.0760, 0.8400, -0.1880), (0.0840, 0.7700, -0.1900), (0.0, 0.6480, -0.1780), (0.0640, 0.8300, -0.2080), (0.0680, 0.7740, -0.2100), (0.0, 0.6700, -0.2000)]), 0.0060)
    serial(p, plane((0.0300, 0.7860, -0.2094), (0, 0, -1), (-1, 0, 0)), "10", 0.0400, NUMBER, 0.0024)
    gem(p, "shell", ID, both([(0.1100, 0.8400, 0.1720), (0.1160, 0.7600, 0.1800), (0.0600, 0.6700, 0.1760), (0.0960, 0.8260, 0.1960), (0.1000, 0.7660, 0.2020), (0.0500, 0.6900, 0.1960)]), 0.0060)
    rag(p)
    for s in (-1, 1):
        c = Vector((s * HIP.x, HIP.y, HIP.z))
        lug = c + Vector((0, 0.0900, 0))
        # O olhal da bacia, por onde passa o arco.
        mtube(p, "dark", frame(lug - Vector((0, 0.0060, 0)), Z), 0.0440, 0.1280, 24, bevel=0.006)
        for z in (-0.0580, 0.0580):
            mtube(p, "metal", frame(lug + Vector((0, -0.0060, z)), Z), 0.0520, 0.0180, 26, bevel=0.005)
        slab(p, "dark", T(s * (HIP.x - 0.0600), lug.y - 0.004, HIP.z), (0.1000, 0.0760, 0.1060), 0.0120)
        # O arco e o pino.
        w = 0.0980
        arch = [c + Vector((x * w, y, 0)) for x, y in ((-1, -0.0300), (-1, 0.0100), (-1.02, 0.0600), (-0.82, 0.1140), (-0.42, 0.1420), (0, 0.1500), (0.42, 0.1420), (0.82, 0.1140), (1.02, 0.0600), (1, 0.0100), (1, -0.0300))]
        stem(p, "metal", arch, 0.0270, 0.0270, 16, 0.012)
        for x in (-1, 1):
            mtube(p, "metal", frame(c + Vector((x * w, 0, 0)), X), 0.0540, 0.0420, 28, bevel=0.008)
        ax = frame(c, (s, 0, 0))
        mtube(p, "dark", ax, 0.0330, w * 2 + 0.0900, 22)
        nut(p, "trim", sub(ax, 0, w + 0.0360, 0), 0.0500, 0.0300)
        mtube(p, "metal", sub(ax, 0, w + 0.0560, 0), 0.0220, 0.0160, 18, bevel=0.004)


# ======================================================================================
# Ombros e braços
# ======================================================================================
PAULDRON = Body([
    (-0.1700, 0.0440, 0, 0.1680, 0.2020, 0.2020), (-0.0700, 0.0300, 0, 0.1900, 0.2240, 0.2240), (0.0500, 0.0100, 0, 0.1800, 0.2120, 0.2120),
    (0.1300, -0.0120, 0, 0.1460, 0.1700, 0.1700), (0.1760, -0.0300, 0, 0.0920, 0.1080, 0.1080), (0.1900, -0.0360, 0, 0.0440, 0.0520, 0.0520)], 3.0)


def shoulder(p, side):
    """A ombreira: uma cúpula quadrada, com o aro cravejado e uma segunda aba por baixo."""
    M = T(SHOULDER.x * side, SHOULDER.y + 0.0220, SHOULDER.z) @ (ID if side > 0 else S)
    solid(p, "dark", M, PAULDRON, -0.1200, 0.1880, lift=-0.0200, nu=36, nv=8)
    shell(p, "shell", M, PAULDRON, (-172, -92), (-0.0600, 0.1880), 0.0, 0.0240, 0.0090, 10, 8)
    shell(p, "shell", M, PAULDRON, (-88, 88), (-0.1300, 0.1880), 0.0, 0.0260, 0.0090, 20, 10)
    shell(p, "shell", M, PAULDRON, (92, 172), (-0.0600, 0.1880), 0.0, 0.0240, 0.0090, 10, 8)
    shell(p, "trim", M, PAULDRON, (-104, 104), (-0.1680, -0.1120), 0.0140, 0.0300, 0.0100, 24, 3)
    for a in (-88, -60, -30, 0, 30, 60, 88):
        mtube(p, "metal", M @ frame(PAULDRON.point(a, -0.1400, 0.0150), PAULDRON.normal(a, -0.1400)), 0.0125, 0.0120, 14, bevel=0.004)
    low = Body([(-0.2900, 0.0600, 0, 0.1420, 0.1680, 0.1680), (-0.1600, 0.0460, 0, 0.1640, 0.1960, 0.1960)], 3.0)
    shell(p, "shell", M, low, (-74, 74), (-0.2860, -0.1660), 0.0, 0.0220, 0.0080, 16, 4)
    # Uma fila de luzes da equipa, atrás, e a crista de aço por cima.
    for a in (56, 66, 76):
        slab(p, "team", M @ facing(PAULDRON.point(a, 0.0100, 0.0020), PAULDRON.normal(a, 0.0100)), (0.0160, 0.0300, 0.0060), 0.0020)
    ridge = [M @ PAULDRON.point(a, y, 0.0020) for a, y in ((0, -0.0900), (0, 0.0000), (0, 0.0800), (0, 0.1400), (0, 0.1760))]
    for a, b in zip(ridge, ridge[1:]):
        n = (a.lerp(b, 0.5) - at(M, -0.02, -0.02, 0)).normalized()
        slab(p, "trim", frame(a.lerp(b, 0.5), b - a, n), (0.0460, (b - a).length + 0.010, 0.0240), 0.0070)
    chips(p, M, side)


def chips(p, M, side):
    """O que a armadura já levou: de um lado a tinta estalou, do outro três golpes; por baixo está o ouro."""
    if side < 0:
        dice = random.Random(5)
        rough = [1 + dice.uniform(-0.34, 0.20) for _ in range(22)]
        jag = lambda a: (math.cos(a) * rough[int(a / math.tau * 22) % 22], math.sin(a) * rough[int(a / math.tau * 22) % 22])
        oval(p, "hazard", M, lambda x, y: PAULDRON.point(-46 + 19 * x, 0.0200 + 0.0520 * y, 0.0016), Vector((0.02, 0, 0)), jag, 0.0040, 0.0008, 22, 4)
        for a_, y_, r_ in ((-70, 0.0560, 0.26), (-24, 0.0860, 0.20), (-30, -0.0480, 0.24), (-62, -0.0300, 0.16)):
            oval(p, "hazard", M, lambda x, y, a_=a_, y_=y_, r_=r_: PAULDRON.point(a_ + 19 * r_ * x, y_ + 0.0520 * r_ * y, 0.0012), Vector((0.02, 0, 0)), jag, 0.0030, 0.0006, 12, 2)
        for a, b in (((-60, 0.0900), (-72, 0.1300)), ((-30, 0.0500), (-16, 0.0700)), ((-56, -0.0360), (-66, -0.0800))):
            pts = [M @ PAULDRON.point(lerp(a[0], b[0], t) + 2.0 * math.sin(9 * t), lerp(a[1], b[1], t), 0.0004) for t in (0, 0.35, 0.7, 1.0)]
            stem(p, "hazard", pts, 0.0036, 0.0008, 6, 0.01)
    else:
        for k in range(3):
            pts = [M @ PAULDRON.point(-70 + 16 * t + 4 * k, 0.0900 - 0.1300 * t - 0.012 * k, 0.0006) for t in (0, 0.33, 0.66, 1.0)]
            stem(p, "hazard", pts, 0.0048 - 0.0008 * k, 0.0010, 6, 0.01)


def upper_arm(p, side):
    """O braço: o núcleo entre dois cilindros da grossura de um punho, com a chapa do bíceps à frente."""
    F = limb(SHOULDER, ELBOW, side)
    ln = (SHOULDER - ELBOW).length
    mtube(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0880, 0.1900, 28, bevel=0.010)
    core = Body([(-ln + 0.0300, 0, 0, 0.0680, 0.0760, 0.0760), (-0.2000, 0, 0, 0.0860, 0.0920, 0.0920), (-0.0600, 0, 0, 0.0800, 0.0880, 0.0880)], 3.2)
    solid(p, "dark", F, core, nu=24, nv=6)
    shell(p, "shell", F, core, (-150, -30), (-0.2820, -0.1200), 0.0140, 0.0220, 0.0080, 10, 5)
    shell(p, "trim", F, core, (-24, 60), (-0.2760, -0.1200), 0.0100, 0.0180, 0.0060, 8, 5)
    R = F.to_3x3()
    for w in (-1, 1):
        ram(p, at(F, 0.0200, -0.0700, w * 0.1080), at(F, 0.0100, -ln + 0.0300, w * 0.0900), 0.0290, 0.40, "dark")
    for w in (-0.0520, 0.0520):
        slab(p, "dark", sub(F, 0, -ln + 0.0100, w * 1.60), (0.0800, 0.1100, 0.0340), 0.0100)
    pin(p, at(F, 0.0990, 0, 0), R @ X, 0.0400)


# ---- o antebraço: um bloco de quatro pilares ----
# No referencial do antebraço (u para fora, v para o cotovelo, w para trás; com a arma em frente, w fica para baixo).
LN = (ELBOW - WRIST).length
TOP_V, END_V = -0.0560, -0.3160
FORE = Body([(-0.3700, 0, 0, 0.1560, 0.1560, 0.1560), (-0.3000, 0, 0, 0.1560, 0.1560, 0.1560), (-0.2000, 0, 0, 0.1500, 0.1500, 0.1500),
             (-0.1200, 0, 0, 0.1320, 0.1320, 0.1320), (-0.0560, 0, 0, 0.1060, 0.1060, 0.1060), (-0.0300, 0, 0, 0.0900, 0.0900, 0.0900)], 4.0)
CORNERS = (45, -45, -135, 135)
CUFF_V, CUFF_H = -0.3220, 0.0640
SLIDE, COLLAR_OUT, SWALLOW = 0.1700, 0.0440, 0.1650
ROCKET = 0.3560                     # quanto avança o foguete
VENT_OUT = 0.1500
SIGHT = Vector((0.0, -0.1300, -0.1300))


def pillar(p, F, i):
    """Uma das quatro chapas dos cantos, com a calha de aço por dentro."""
    a = CORNERS[i]
    shell(p, "shell", F, FORE, (a - 32, a + 32), (END_V, TOP_V), 0.0, 0.0340, 0.0110, 10, 8)
    u, w = math.copysign(1, math.cos(math.radians(a))), math.copysign(1, math.sin(math.radians(a)))
    slab(p, "metal", sub(F, u * 0.0800, -0.2100, w * 0.0800), (0.0260, 0.1900, 0.0260), 0.0040)
    for d, v in ((a - 24, -0.2900), (a + 24, -0.2900), (a - 23, -0.0900), (a + 23, -0.0900)):
        mtube(p, "metal", F @ frame(FORE.point(d, v, 0.0010), FORE.normal(d, v)), 0.0105, 0.0090, 14, bevel=0.0028)


def block(p, F, pillars=True):
    """O bloco fixo: a armação do cotovelo e, entre as chapas, os quatro painéis fundos com a frincha acesa."""
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0700, 0.1500, 28, bevel=0.010)
    for s in (-1, 1):
        mtube(p, "metal", sub(F, s * 0.0820, 0, 0, rot=(0, 0, 90)), 0.0560, 0.0200, 28, bevel=0.006)
        nut(p, "trim", sub(F, s * 0.0960, 0, 0, rot=(0, 0, 90)), 0.0300, 0.0140)
    solid(p, "dark", F, FORE, -0.2900, -0.0340, lift=-0.0360, nu=28, nv=6)
    for a in (0, -90, 180, 90):
        shell(p, "trim", F, FORE, (a - 17, a + 17), (-0.2960, -0.0700), -0.0150, 0.0220, 0.0060, 6, 7)
        n = lambda v, a=a: FORE.normal(a, v)
        for v0, v1 in ((-0.2760, -0.1880), (-0.1760, -0.1000)):
            q0, q1 = FORE.point(a, v0, -0.0130), FORE.point(a, v1, -0.0130)
            slab(p, "glow", F @ frame(q0.lerp(q1, 0.5), q1 - q0, n((v0 + v1) / 2)), (0.0170, (q1 - q0).length, 0.0060), 0.0024)
        for v in (-0.2820, -0.1820, -0.0920):
            slab(p, "metal", F @ frame(FORE.point(a, v, -0.0120), Vector((0, 1, 0)) - n(v) * n(v).y, n(v)), (0.0760, 0.0150, 0.0120), 0.0040)
    if pillars:
        for i in range(4):
            pillar(p, F, i)
        cuff(p, F)


def cuff(p, F):
    """A manga da armadura, que na bazuca passa a ser a boca."""
    y0, y1 = CUFF_V - CUFF_H / 2, CUFF_V + CUFF_H / 2
    hoop(p, "shell", F, FORE, y0, y1, 0.0150, 0.0620, 0.0110)
    hoop(p, "metal", F, FORE, y0 - 0.0100, y0 + 0.0060, 0.0020, 0.0420, 0.0050)
    for a in (0, -90, 180, 90):
        shell(p, "trim", F, FORE, (a - 20, a + 20), (y0 + 0.0130, y1 - 0.0130), 0.0220, 0.0120, 0.0040, 6, 2)


def forearm(model, side, sfx):
    F = limb(ELBOW, WRIST, side)
    p = model.part("antebraco" + sfx, "antebraco" + sfx)
    block(p, F, pillars=side < 0)
    if side < 0:
        shackle(p, F)


def shackle(p, F):
    """A grilheta que lhe ficou no pulso esquerdo, com a corrente partida."""
    v = CUFF_V + 0.0660
    hoop(p, "metal", F, FORE, v - 0.0160, v + 0.0160, 0.0160, 0.0240, 0.0060)
    q = at(F, 0.1720, v, -0.0300)
    slab(p, "metal", frame(q, F.to_3x3() @ X, F.to_3x3() @ Y), (0.0460, 0.0360, 0.0340), 0.0080)
    hang = q + (F.to_3x3() @ X) * 0.0260
    chain(p, [hang, hang + Vector((-0.010, -0.050, -0.006)), hang + Vector((-0.004, -0.110, -0.012)), hang + Vector((0.002, -0.175, -0.010))], 0.0170, (0, 0, 1))
    end = hang + Vector((0.002, -0.196, -0.010))                # o último elo, aberto
    stem(p, "metal", [end + Vector(q_) for q_ in ((0.012, 0.004, 0), (0.017, -0.012, 0), (0.010, -0.030, 0), (-0.006, -0.034, 0), (-0.017, -0.022, 0))], 0.0062, 0.0050, 8, 0.006)


def bazooka(model, side, sfx):
    """As peças que se mexem no braço direito."""
    if side < 0:
        return
    F = limb(ELBOW, WRIST, side)
    part = lambda name: model.part(name + sfx, "antebraco" + sfx)
    for i in range(4):
        pillar(part(f"pilar{i}"), F, i)
    cuff(part("manga"), F)
    p = part("cano")                                    # o tubo, escondido no bloco
    mtube(p, "dark", sub(F, 0, -0.2020, 0), 0.0830, 0.2200, 32)
    for v in (-0.1300, -0.2020, -0.2740):
        mtube(p, "metal", sub(F, 0, v, 0), 0.0880, 0.0160, 32, bevel=0.004)
    p = part("colar")                                   # o colar de aço da boca
    m = sub(F, 0, CUFF_V + 0.0020, 0)
    ring8(p, "metal", m, octo(0.0980, 0.0300), octo(0.0780, 0.0240), 0.0600, 0.0050)
    ring8(p, "glow", sub(m, 0, -0.0230, 0), octo(0.0800, 0.0246), octo(0.0750, 0.0230), 0.0100, 0.0010)
    p = part("foguete")
    m = sub(F, 0, -0.1000, 0) @ Matrix.Rotation(math.pi, 4, "X")
    lathe(p, "trim", m, [(0.0660, 0.0), (0.0680, 0.0300), (0.0660, 0.0640), (0.0540, 0.0980), (0.0340, 0.1240), (0.0220, 0.1340)], 28, cap_bottom=True, cap_top=True)
    mtube(p, "hazard", sub(m, 0, 0.0400, 0), 0.0692, 0.0140, 28, bevel=0.002)
    lathe(p, "glow", m, [(0.0215, 0.1330), (0.0200, 0.1450), (0.0120, 0.1560), (0.0, 0.1600)], 20)
    for s, name in ((-1, "escape0"), (1, "escape1")):    # os escapes, por baixo do cotovelo
        p = part(name)
        m = sub(F, s * 0.0420, -0.1300, 0.0960)
        mtube(p, "dark", sub(m, 0, -0.0300, 0), 0.0250, 0.0700, 20)
        lathe(p, "metal", m, [(0.0270, 0.0), (0.0300, 0.0140), (0.0290, 0.0300), (0.0360, 0.0560), (0.0400, 0.0720), (0.0360, 0.0720), (0.0290, 0.0500)], 22)
        mtube(p, "glow", sub(m, 0, 0.0480, 0), 0.0290, 0.0050, 20)
    p = part("mira")                                    # a mira, deitada na chapa de cima
    m = sub(F, *SIGHT)
    mtube(p, "metal", sub(m, rot=(0, 0, 90)), 0.0080, 0.0560, 12)
    ring8(p, "dark", sub(m, 0, -0.0420, -0.0040, rot=(90, 0, 0)), octo(0.0300, 0.0090), octo(0.0230, 0.0070), 0.0120, 0.0016)
    slab(p, "glow", sub(m, 0, -0.0420, -0.0040), (0.0020, 0.0440, 0.0030), 0.0004)
    slab(p, "glow", sub(m, 0, -0.0420, -0.0040), (0.0440, 0.0020, 0.0030), 0.0004)


# ---- as mãos ----
PRONATION = 34.0


def hand_frame(side, pronation=PRONATION):
    return limb(WRIST, WRIST - (ELBOW - WRIST), side) @ Matrix.Rotation(math.radians(pronation), 4, "Y") @ Matrix.Scale(HAND, 4)


def hand_rest(side, pose="solta"):
    return bt.hand_shape(hand_frame(side), bt.POSES[pose])


def phalanx(p, m, length, width, height, last):
    mtube(p, "metal", sub(m, rot=(90, 0, 0)), height * 0.44, width * 1.06, 14)
    c = sub(m, 0, -length / 2, 0)
    slab(p, "dark", c, (height, length * 0.94, width), 0.0046)
    slab(p, "metal" if last else "shell", sub(c, height * 0.36, 0, 0), (height * 0.52, length * (0.86 if last else 0.74), width * 0.92), 0.0036)


def hand(model, side, sfx, pose="solta"):
    """A mão, do tamanho de uma cabeça: aço escuro, com a barra dos nós dos dedos cravejada."""
    bone = "mao" + sfx
    rest = hand_rest(side, pose)
    H = rest["palma"]
    p = model.part("palma" + sfx, bone)
    mtube(p, "metal", sub(H, 0, 0.0160, 0), 0.0280, 0.0600, 22, bevel=0.003)
    for k in range(3):
        mtube(p, "rubber" if k % 2 else "dark", sub(H, 0, -0.0140 + 0.0100 * k, 0), 0.0360 - 0.0030 * (k % 2), 0.0104, 24, bevel=0.003)
    palm = sub(H, 0, -0.056, 0)
    slab(p, "dark", palm, (0.0420, 0.0780, 0.0940), 0.0130)
    slab(p, "shell", sub(palm, 0.0200, 0.0040, 0), (0.0200, 0.0620, 0.0860), 0.0074)
    slab(p, "trim", sub(palm, 0.0230, -0.0340, 0), (0.0240, 0.0200, 0.0940), 0.0066)
    R = palm.to_3x3().normalized()
    for i in range(4):
        q = at(palm, 0.0350, -0.0340, -0.0330 + 0.0220 * i)
        mtube(p, "metal", frame(q, R @ X), 0.0110, 0.0100, 14, radius2=0.0050)
    for i, lengths in enumerate(br.DIGITS):
        for k, length in enumerate(lengths):
            phalanx(model.part(f"dedo{i}{k}{sfx}", bone), rest[f"dedo{i}{k}"], length, 0.0206, 0.0206, k == 2)
    p = model.part("polegar0" + sfx, bone)
    slab(p, "dark", sub(rest["polegar0"], 0, -0.015, 0), (0.0220, 0.0360, 0.0246), 0.0070)
    for k, length in enumerate(br.THUMB):
        phalanx(model.part(f"polegar{k + 1}{sfx}", bone), rest[f"polegar{k + 1}"], length, 0.0222, 0.0214, k == 1)


# Os instantes da transformação (0 = mão, 1 = bazuca).
FIST_AT, SWALLOW_AT = (0.0, 0.12), (0.12, 0.32)
PILLARS_AT = ((0.30, 0.48), (0.38, 0.56))         # os dois pares em diagonal
COLLAR_AT, ROCKET_AT, VENTS_AT, SIGHT_AT = (0.56, 0.74), (0.68, 0.88), (0.62, 0.78), (0.80, 0.94)


def arm_motion(t, side=1, pose="solta", fire=0.0):
    """A transformação do braço direito: {peça: deslocação}, em coordenadas do corpo em repouso."""
    F = limb(ELBOW, WRIST, side)
    Fi = F.inverted()
    kick = T(0, 0.030 * fire, 0)
    out = {}
    go = [ease(t, *PILLARS_AT[k], 0.05) for k in (0, 1)]
    for i in range(4):
        out[f"pilar{i}"] = F @ kick @ T(0, -SLIDE * go[i % 2], 0) @ Fi
    out["manga"] = out["cano"] = F @ kick @ T(0, -SLIDE * go[0], 0) @ Fi
    turn = ease(t, *COLLAR_AT)
    out["colar"] = F @ kick @ T(0, -SLIDE * go[0] - COLLAR_OUT * turn, 0) @ Matrix.Rotation(math.radians(90 * turn), 4, "Y") @ Fi
    out["foguete"] = F @ kick @ T(0, -ROCKET * ease(t, *ROCKET_AT) * (1 - fire), 0) @ Fi
    for name in ("escape0", "escape1"):
        out[name] = F @ T(0, VENT_OUT * ease(t, *VENTS_AT, 0.06), 0) @ Fi
    out["mira"] = F @ about(SIGHT, Matrix.Rotation(math.radians(90 * ease(t, *SIGHT_AT, 0.08)), 4, "X")) @ Fi
    fist = ease(t, *FIST_AT)
    H = F @ T(0, SWALLOW * ease(t, *SWALLOW_AT), 0) @ T(0, -LN, 0) @ Matrix.Rotation(math.radians(lerp(PRONATION, 0.0, fist)), 4, "Y") @ Matrix.Scale(HAND, 4)
    now, rest = bt.hand_shape(H, bt.mix_pose(pose, "punho", fist)), hand_rest(side)
    for name in rest:
        out[name] = now[name] @ rest[name].inverted()
    return out


# ======================================================================================
# Pernas
# ======================================================================================
THIGH = Body([(-0.2640, 0, 0, 0.0980, 0.1040, 0.1040), (-0.2000, 0, 0, 0.1200, 0.1280, 0.1240), (-0.1200, 0, 0, 0.1280, 0.1360, 0.1320), (-0.0640, 0, 0, 0.1060, 0.1160, 0.1160)], 3.0)
SHIN = Body([(-0.2300, 0, 0.004, 0.1420, 0.1560, 0.1380), (-0.1600, 0, 0.004, 0.1400, 0.1500, 0.1360), (-0.0800, 0, 0.002, 0.1240, 0.1300, 0.1240), (-0.0400, 0, 0, 0.1060, 0.1120, 0.1120)], 3.0)


def thigh(p, side):
    """A coxa: curta e grossa, pendurada no pino da manilha."""
    F = limb(HIP, KNEE, side)
    ln = (HIP - KNEE).length
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0600, 0.1340, 28, bevel=0.008)
    slab(p, "dark", sub(F, 0, -0.0520, 0), (0.1300, 0.0700, 0.1300), 0.0200)
    solid(p, "dark", F, THIGH, lift=-0.0140, nu=30, nv=7)
    shell(p, "shell", F, THIGH, (-162, -18), (-0.2560, -0.0760), 0.0, 0.0240, 0.0090, 14, 6)
    shell(p, "trim", F, THIGH, (-12, 74), (-0.2520, -0.0800), 0.0, 0.0200, 0.0080, 10, 6)
    shell(p, "shell", F, THIGH, (102, 192), (-0.2520, -0.0800), -0.0040, 0.0180, 0.0060, 10, 6)
    for d, v in ((-150, -0.1040), (-30, -0.1040), (-150, -0.2300), (-30, -0.2300)):
        mtube(p, "metal", F @ frame(THIGH.point(d, v, 0.0020), THIGH.normal(d, v)), 0.0110, 0.0090, 14, bevel=0.003)
    ram(p, at(F, 0.0, -0.0700, 0.1240), at(F, 0, -ln + 0.0100, 0.1000), 0.0230, 0.42, "dark")


def knee(p, F):
    """O joelho: uma cunha de aço que bate primeiro."""
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0780, 0.1900, 28, bevel=0.010)
    R = F.to_3x3()
    for s in (-1, 1):
        pin(p, at(F, s * 0.0990, 0, 0), R @ (X * s), 0.0380)
    gem(p, "shell", F, both([(0.0560, 0.0880, -0.0980), (0.0980, 0.0300, -0.0800), (0.0980, -0.0360, -0.0800), (0.0560, -0.0900, -0.0980), (0.0360, 0.0620, -0.1400), (0.0600, 0.0200, -0.1360), (0.0600, -0.0260, -0.1360), (0.0360, -0.0640, -0.1400), (0.0, 0.0, -0.1580)]), 0.0070)
    slab(p, "trim", sub(F, 0, 0, -0.1540), (0.0300, 0.0900, 0.0180), 0.0060)


def shin(p, side):
    """A canela, a alargar para o pé como a pata de um elefante."""
    F = limb(KNEE, ANKLE, side)
    knee(p, F)
    solid(p, "dark", F, SHIN, lift=-0.0160, nu=32, nv=7)
    shell(p, "shell", F, SHIN, (-158, -22), (-0.2280, -0.0760), 0.0, 0.0260, 0.0100, 14, 6)
    for s in (-1, 1):
        turn = mirrored(s)
        shell(p, "trim", F, SHIN, turn(-16, 70), (-0.2240, -0.0800), 0.0, 0.0220, 0.0080, 10, 6)
        for k in range(3):
            v = -0.1240 - 0.0280 * k
            q = F @ SHIN.point(4 if s > 0 else 176, v, 0.0016)
            slab(p, "glow", facing(q, F.to_3x3() @ SHIN.normal(4 if s > 0 else 176, v)), (0.0700, 0.0080, 0.0060), 0.0020)
        ram(p, at(F, s * 0.0460, -0.0300, 0.1080), at(F, s * 0.0500, -0.2300, 0.1160), 0.0200, 0.40, "dark")
    shell(p, "shell", F, SHIN, (76, 104), (-0.2200, -0.0700), 0.0060, 0.0200, 0.0060, 5, 6)
    for d in (-146, -118, -62, -34):
        mtube(p, "metal", F @ frame(SHIN.point(d, -0.2080, 0.0020), SHIN.normal(d, -0.2080)), 0.0110, 0.0090, 14, bevel=0.003)


GROUND = -ANKLE.y
TOE_HINGE = (GROUND + 0.0420, -0.1360)


def foot_frame(side):
    return bn.foot_frame(side, LEG)


def foot(p, side):
    """O pé: uma bigorna de aço com sola de borracha."""
    F = foot_frame(side)
    v, w = TOE_HINGE
    bn.prism(p, "rubber", F @ T(0, GROUND + 0.0160, 0) @ Matrix.Rotation(math.radians(90), 4, "X"), [(-0.1200, 0.1500), (0.1200, 0.1500), (0.1460, 0.1000), (0.1460, w + 0.006), (-0.1460, w + 0.006), (-0.1460, 0.1000)], 0.0320, 0.0060)
    gem(p, "shell", F, both([(0.1100, GROUND + 0.0320, 0.1440), (0.1400, GROUND + 0.0320, 0.0900), (0.1400, GROUND + 0.0320, w + 0.008), (0.0900, GROUND + 0.1100, 0.1260), (0.1180, GROUND + 0.1160, 0.0800), (0.1200, GROUND + 0.0860, w + 0.012), (0.0960, GROUND + 0.1500, 0.0400), (0.0960, GROUND + 0.1500, -0.0500)]), 0.0100)
    gem(p, "trim", F, both([(0.0840, GROUND + 0.1520, -0.0400), (0.0980, GROUND + 0.0940, w + 0.002), (0.0840, GROUND + 0.1360, -0.0300), (0.0980, GROUND + 0.0700, w + 0.004), (0.0700, GROUND + 0.1660, -0.0520), (0.0800, GROUND + 0.1120, w + 0.0040)]), 0.0050)
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0640, 0.2300, 28, bevel=0.008)
    for s in (-1, 1):
        mtube(p, "metal", sub(F, s * 0.1200, 0, 0, rot=(0, 0, 90)), 0.0480, 0.0160, 26, bevel=0.005)
        nut(p, "trim", sub(F, s * 0.1320, 0, 0, rot=(0, 0, 90)), 0.0260, 0.0120)
    slab(p, "metal", sub(F, 0, GROUND + 0.0760, 0.1460), (0.1200, 0.0300, 0.0200), 0.0060)


def toe(p, side):
    """Três dedos em cunha, com a ponta de aço."""
    F = foot_frame(side)
    v, w = TOE_HINGE
    mtube(p, "metal", sub(F, 0, v, w, rot=(0, 0, 90)), 0.0160, 0.2700, 16)
    for k, (u, wide, ln) in enumerate(((-0.0960, 0.0840, 0.1180), (0.0, 0.0900, 0.1420), (0.0960, 0.0840, 0.1120))):
        a, h = wide / 2, w - 0.006
        slab(p, "rubber", sub(F, u, GROUND + 0.0160, h - ln * 0.44), (wide, 0.0320, ln * 0.92), 0.0060)
        gem(p, "shell", F, [(u + x * a, GROUND + 0.0320, h) for x in (-1, 1)] + [(u + x * a * 0.88, GROUND + 0.0880, h) for x in (-1, 1)] + [(u + x * a * 0.92, GROUND + 0.0320, h - ln * 0.74) for x in (-1, 1)] + [(u + x * a * 0.72, GROUND + 0.0660, h - ln * 0.60) for x in (-1, 1)], 0.0070)
        gem(p, "metal", F, [(u + x * a * 0.90, GROUND + 0.0120, h - ln * 0.70) for x in (-1, 1)] + [(u + x * a * 0.70, GROUND + 0.0620, h - ln * 0.66) for x in (-1, 1)] + [(u + x * a * 0.56, GROUND + 0.0100, h - ln) for x in (-1, 1)] + [(u + x * a * 0.46, GROUND + 0.0360, h - ln * 0.97) for x in (-1, 1)], 0.0050)


# ======================================================================================
# O modelo inteiro
# ======================================================================================
def build_body(model, face_role="face"):
    head(model.part("cabeca", "cabeca"), face_role)
    neck(model.part("pescoco", "pescoco"))
    torso(model.part("peito", "peito"))
    back(model.part("costas", "peito"))
    pelvis(model.part("bacia", "bacia"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model, side, sfx)
        bazooka(model, side, sfx)
        hand(model, side, sfx)
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)


def bones():
    out = [
        ("bacia", None, Vector((0, HIP.y, 0.010)), Vector((0, 0.900, 0.010))),
        ("peito", "bacia", Vector((0, 0.900, 0.010)), Vector((0, 1.440, 0.0))),
        ("pescoco", "peito", Vector((0, 1.440, -0.070)), Vector((0, 1.500, -0.160))),
        ("cabeca", "pescoco", Vector((0, 1.500, -0.160)), Vector((0, 1.720, -0.180))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = foot_frame(side)
        hinge = at(fm, 0, *TOE_HINGE)
        out += [("braco" + sfx, "peito", sh, el), ("antebraco" + sfx, "braco" + sfx, el, wr),
                ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.20),
                ("coxa" + sfx, "bacia", hp, kn), ("canela" + sfx, "coxa" + sfx, kn, an),
                ("pe" + sfx, "canela" + sfx, an, hinge), ("dedos" + sfx, "pe" + sfx, hinge, at(fm, 0, TOE_HINGE[0] - 0.01, -0.260))]
    return out


ARM_LOOK = 0.95
ARM_PIECES = ("antebraco", "pilar", "manga", "cano", "colar", "foguete", "escape", "mira", "palma", "dedo", "polegar")
CLOSE_UPS = (
    ("cara", (0.0, 1.600, -0.20), (-0.40, 0.16, -0.90), 2.60), ("frente", (0.0, 1.590, -0.20), (0.0, 0.02, -1.0), 2.60), ("topo", (-0.02, 1.680, -0.16), (-0.52, 0.62, -0.58), 2.50),
    ("peito", (0.0, 1.260, 0.0), (-0.24, 0.10, -0.96), 3.60), ("ancas", (0.0, 0.790, 0.0), (-0.36, 0.04, -0.92), 3.20), ("costas", (0.0, 1.360, 0.10), (0.40, 0.22, 0.88), 4.20),
    ("ombro", (-0.500, 1.340, 0.0), (-0.76, 0.22, -0.60), 3.20), ("maoe", (-0.620, 0.640, -0.02), (-0.80, 0.10, -0.60), 3.00), ("perna", (-0.240, 0.360, 0.0), (-0.62, 0.10, -0.78), 3.60),
)

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
