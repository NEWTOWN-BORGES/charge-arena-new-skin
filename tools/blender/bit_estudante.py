"""BIT, segunda volta: o robô que serviu de base aos outros, agora construído com o que eles lhe ensinaram.

    python3 tools/blender/bit_estudante.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

É o herói da história: um robô de série, estudante de engenharia, que faz as contas aos ressaltos («é só geometria»), anda
de mota voadora e arranja o próprio canhão à bancada. Continua esguio, com a curva do peito e das costas, a cara de ecrã com
dois traços e um sorriso, a câmara do lado direito, a antena do esquerdo, o núcleo ao peito, o «01» e os joelhos de cor. O
que muda:

- a cabeça é pequena: um ecrã de queixo estreito metido numa concha arredondada, com auscultadores (a câmara sai de um, a
  antena do outro) e os óculos da mota na testa;
- veste o blusão da universidade, aberto, com capuz, cordões, punhos canelados e o emblema;
- às costas, a mochila-jato que ele montou: duas turbinas, os tubos com as plantas e o compasso de fora;
- as ancas são só dele: dois transferidores, com o ponteiro preso à coxa a marcar o ângulo da perna;
- no pulso esquerdo, o computador com a trajetória calculada; ao cinto, a bolsa das ferramentas e a fita métrica.

O canhão de bobinas: o punho recolhe; as quatro chapas do antebraço abrem-se como um bico; o cano sai em dois andares; três
bobinas correm por ele fora, a rodar e a crescer, cada uma para o seu lugar; a boca abre as quatro aletas; e levanta-se a
mira, um transferidor de luz.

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
from batida_novo import facing  # noqa: E402
from bigorna_novo import mtube, nut  # noqa: E402
from bit_novo import S, T, bolt, hose, limb, mirror  # noqa: E402
from broto_novo import Body, ease, lerp, oval, round_edge, shell, skin, solid, stem  # noqa: E402
from eclipse_novo import loft  # noqa: E402
from faisca_novo import both, gem  # noqa: E402
from helio_novo import FLAT, ram  # noqa: E402
from magnus_novo import hoop, mirrored, slab  # noqa: E402
from mech_kit import at, frame, lathe, mring, plane, serial, sub  # noqa: E402

NAME = "BIT"
HEIGHT = 2.04
PALETTE = {
    "shell": "f1ebde", "trim": "14998a", "dark": "20242b", "metal": "b3bac2", "rubber": "0e1013", "screen": "05070a",
    "glow": "7dffe6", "team": "72ddc6", "hazard": "ff8330", "label": "2c3b4b", "rust": "0c4f4d",
}
FINISH = {"metal": (0.26, 0.94), "shell": (0.30, 0.0), "trim": (0.30, 0.15), "hazard": (0.36, 0.0), "label": (0.72, 0.0), "rust": (0.70, 0.0), "dark": (0.46, 0.20), "rubber": (0.80, 0.0)}

HIP = Vector((0.118, 1.062, 0.006))
KNEE = Vector((0.134, 0.612, -0.014))
ANKLE = Vector((0.148, 0.130, 0.036))
SHOULDER = Vector((0.300, 1.536, 0.014))
ELBOW = Vector((0.356, 1.250, 0.042))
WRIST = Vector((0.390, 0.956, -0.008))
TOE_OUT = 9.0
HAND = 1.10
ID = Matrix.Identity(4)
LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def finish(mats):
    """Nos renders: a luz menta do BIT."""
    bsdf = mats["glow"].node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.10, 0.70, 0.56, 1)
    bsdf.inputs["Emission Color"].default_value = (0.10, 1.0, 0.74, 1)
    bsdf.inputs["Emission Strength"].default_value = 1.15


# ======================================================================================
# Peças de uso geral
# ======================================================================================
def ahead(body, x, y, lift=0.0):
    """A frente de um `Body` em (x, y), com o x em metros, levantada `lift` pela normal."""
    d = side_angle(body, x, y)
    return body.point(d if x >= 0 else -180 - d, y, lift)


def side_angle(body, x, y):
    """O ângulo (à direita, -90 = frente) em que a frente do `Body` está a |x| metros do meio."""
    return -math.degrees(math.acos(min(1.0, abs(x) / body.row(y)[2]) ** (body.n / 2)))


def ribbon(p, role, pts, normals, width, thick):
    """Uma correia pelos pontos, deitada sobre as normais."""
    pts, rings = [Vector(q) for q in pts], []
    for i, (q, n) in enumerate(zip(pts, normals)):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n = (Vector(n) - d * d.dot(Vector(n))).normalized()
        u = d.cross(n)
        c = thick * 0.30
        rings.append([q + u * a + n * b for a, b in ((-width / 2, c), (-width / 2 + c, thick), (width / 2 - c, thick), (width / 2, c), (width / 2 - c, 0.0), (-width / 2 + c, 0.0))])
    loft(p, role, ID, rings)


def fan(p, m, r_, blades=7, role="metal"):
    """Uma hélice (`m`: Y para fora): o cubo e as pás torcidas."""
    lathe(p, role, m, [(r_ * 0.30, -r_ * 0.20), (r_ * 0.30, 0.0), (r_ * 0.20, r_ * 0.16), (0.0, r_ * 0.24)], 18)
    for k in range(blades):
        a = math.tau * k / blades
        q = m @ Matrix.Rotation(a, 4, "Y") @ T(r_ * 0.62, 0, 0) @ Matrix.Rotation(math.radians(32), 4, "X")
        slab(p, role, q, (r_ * 0.70, r_ * 0.06, r_ * 0.34), 0.0010)


def vee(p, m, size, role="trim", thick=0.0040):
    """O V da Universidade de Voltara (`m`: Z para fora)."""
    for s in (-1, 1):
        slab(p, role, m @ T(s * size * 0.19, 0, 0) @ Matrix.Rotation(math.radians(-s * 21), 4, "Z"), (size * 0.24, size * 0.86, thick), 0.0010)


def crest(p, m, r_):
    """O emblema: uma roda dentada com o V ao meio (`m`: Z para fora)."""
    br.gear(p, "shell", m @ FLAT, r_, 12, 0.0060)
    mtube(p, "label", sub(m, 0, 0, 0.0030) @ FLAT, r_ * 0.74, 0.0040, 28)
    vee(p, sub(m, 0, -r_ * 0.02, 0.0056), r_ * 0.86, "shell", 0.0030)


# ======================================================================================
# Cabeça: pequena, um ecrã de queixo estreito numa concha arredondada
# ======================================================================================
SKULL = Body([
    (1.7540, 0, -0.0100, 0.0500, 0.0700, 0.0620), (1.7720, 0, -0.0110, 0.0760, 0.0940, 0.0860), (1.8080, 0, -0.0120, 0.0950, 0.1100, 0.1040),
    (1.8600, 0, -0.0120, 0.1100, 0.1160, 0.1180), (1.9100, 0, -0.0100, 0.1160, 0.1140, 0.1240), (1.9480, 0, -0.0060, 0.1080, 0.1020, 0.1180),
    (1.9760, 0, -0.0020, 0.0860, 0.0780, 0.0960), (1.9910, 0, 0.0020, 0.0520, 0.0450, 0.0590), (1.9960, 0, 0.0030, 0.0230, 0.0190, 0.0270)], 3.0)
FACE_Y, FACE_W, FACE_H = 1.8560, 0.1900, 0.1240
EAR = Vector((0.1240, 1.8660, 0.0040))


def front(x, y, lift=0.0):
    return ahead(SKULL, x, y, lift)


def face_edge(a, grow=0.0):
    """O contorno do ecrã no ângulo `a`: um retângulo redondo que estreita para o queixo."""
    ex, ey = round_edge(4.6)(a)
    y = FACE_Y + ey * (FACE_H / 2 + grow)
    return ex * (FACE_W / 2 + grow) * lerp(0.80, 1.0, min(1.0, (ey + 1) / 1.35)), y


def visor(p, role="face"):
    """O ecrã, em anéis à volta do meio."""
    segs, rings = bn._lod(48, 26), 5
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    grid = []
    for j in range(1, rings + 1):
        row = []
        for i in range(segs):
            x, y = face_edge(math.tau * i / segs)
            row.append(bm.verts.new(front(x * j / rings, lerp(FACE_Y, y, j / rings), 0.0040)))
        grid.append(row)
    mid = bm.verts.new(front(0.0, FACE_Y, 0.0040))
    faces = [bm.faces.new((mid, grid[0][i], grid[0][(i + 1) % segs])) for i in range(segs)]
    faces += [bm.faces.new((a[i], b[i], b[(i + 1) % segs], a[(i + 1) % segs])) for a, b in zip(grid, grid[1:]) for i in range(segs)]
    for f in faces:
        for loop in f.loops:
            c = loop.vert.co
            loop[uv].uv = (0.5 - c.x / FACE_W, 0.5 + (c.y - FACE_Y) / FACE_H)
    bm.normal_update()
    if faces[0].normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


def bezel(p, role, prof, segs=52):
    """Um caixilho à volta do ecrã: `prof` são (quanto cresce, altura)."""
    segs = bn._lod(segs, 26)
    bm = bmesh.new()
    rows = [[bm.verts.new(front(*face_edge(math.tau * i / segs, g), h)) for g, h in prof] for i in range(segs)]
    for i in range(segs):
        a, b = rows[i], rows[(i + 1) % segs]
        for k in range(len(prof)):
            j = (k + 1) % len(prof)
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


def preview_face(p):
    """Só para os renders: os dois traços e o sorriso (no jogo é o shader)."""
    for s in (-1, 1):
        oval(p, "glow", ID, lambda a, b, s=s: front(s * 0.0390 + a * 0.0088, 1.8680 + b * 0.0290, 0.0058), (0, 0, -1), round_edge(3.4), 0.0030, 0.0006, 24, 3)
    hose(p, [front(0.0150 * u, 1.8230 + 0.0068 * u * u, 0.0062) for u in (-1, -0.66, -0.33, 0, 0.33, 0.66, 1)], 0.0026, "glow", 8, 0.003)


def head(p, face_role="face"):
    solid(p, "dark", ID, SKULL, lift=-0.0060, nu=44, nv=18)
    visor(p, face_role)
    if face_role == "face":
        preview_face(p)
    bezel(p, "dark", [(0.0100, -0.0060), (0.0105, 0.0060), (0.0070, 0.0110), (0.0020, 0.0100), (-0.0010, 0.0030), (-0.0010, -0.0060)])
    bezel(p, "glow", [(0.0140, -0.0040), (0.0142, 0.0052), (0.0110, 0.0060), (0.0100, -0.0040)])
    for s in (1, -1):
        w = lambda d, s=s: d if s > 0 else 180 - d
        turn = mirrored(s)
        # A concha: em cima, da testa à nuca; em baixo, a face e o queixo.
        brow = lambda d: lerp(1.9360, 1.8860, max(0.0, min(1.0, (w(d) + 62) / 40)) ** 1.4) if w(d) < 40 else lerp(1.8860, 1.8080, min(1.0, (w(d) - 40) / 36))
        shell(p, "shell", ID, SKULL, turn(-80.5, 81), (brow, 1.9900), 0.0060, 0.0140, 0.0050, 28, 9)
        jaw = lambda d: 1.8720 if w(d) < 40 else lerp(1.8720, 1.7940, min(1.0, (w(d) - 40) / 36))
        shell(p, "shell", ID, SKULL, turn(-34, 81), (lambda d: 1.7760 + 0.0100 * max(0.0, (-w(d) - 4) / 30), jaw), 0.0045, 0.0130, 0.0045, 18, 7)
        ear(p, s)
    gem(p, "shell", ID, both([(0.0300, 1.7690, -0.0960), (0.0360, 1.7820, -0.1120), (0.0280, 1.7560, -0.0840), (0.0220, 1.7760, -0.1200), (0.0480, 1.7740, -0.0820)]), 0.0030)       # o queixo
    # A risca de cor, da testa à nuca.
    spine = [SKULL.point(-90, 1.9900), Vector((0, 1.9965, 0.0030))] + [SKULL.point(90, y) for y in (1.9910, 1.9760, 1.9500, 1.9100, 1.8600, 1.8120)]
    out = [Vector((0, 1, -0.35)), Y, Vector((0, 1, 0.25)), Vector((0, 1, 0.7)), Vector((0, 0.6, 1)), Vector((0, 0.2, 1)), Z, Vector((0, -0.12, 1))]
    ribbon(p, "trim", spine, out, 0.0400, 0.0100)
    for k in range(3):                                  # as fendas da nuca
        q = facing(SKULL.point(90, 1.7900 + 0.0001, 0.0) + Vector((0, 0.0130 * (k - 1), 0.0030)), (0, -0.2, 1))
        slab(p, "glow" if k == 1 else "metal", q, (0.0620 - 0.0060 * abs(k - 1), 0.0052, 0.0080), 0.0014)
    goggles(p)


def ear(p, s):
    """O auscultador: a almofada, a concha e o arco por cima da cabeça. À direita sai a câmara; à esquerda, a antena."""
    c = Vector((s * EAR.x, EAR.y, EAR.z))
    m = frame(c, (s, 0, 0), (0, 0, -1))                 # Y para fora
    mtube(p, "rubber", sub(m, 0, -0.0060, 0), 0.0480, 0.0220, 36, bevel=0.006)
    lathe(p, "trim", m, [(0.0460, 0.0040), (0.0460, 0.0120), (0.0400, 0.0190), (0.0330, 0.0200)], 36)
    lathe(p, "shell", m, [(0.0340, 0.0060), (0.0340, 0.0210), (0.0290, 0.0260), (0.0, 0.0270)], 34)
    mring(p, "glow", sub(m, 0, 0.0262, 0), 0.0215, 0.0020, 32, 6)
    band = [Vector((s * lerp(0.1300, 0.0, 1 - math.cos(math.radians(a))), 1.9020 + 0.1060 * math.sin(math.radians(a)), 0.0120)) for a in (0, 14, 28, 42, 56, 70, 82, 90)]
    ribbon(p, "label", band, [Vector((s * math.cos(math.radians(a)), math.sin(math.radians(a)), 0)) for a in (0, 14, 28, 42, 56, 70, 82, 90)], 0.0280, 0.0100)
    slab(p, "metal", T(s * 0.1300, 1.9100, 0.0120), (0.0100, 0.0420, 0.0180), 0.0026)
    if s > 0:                                           # a câmara
        k = frame(c + Vector((0.0220, 0.0100, -0.0100)), (0, 0.02, -1), (0, 1, 0))
        mtube(p, "dark", sub(k, 0, 0.0120, 0), 0.0215, 0.0560, 28, bevel=0.003)
        mtube(p, "shell", sub(k, 0, 0.0040, 0), 0.0238, 0.0200, 28, bevel=0.003)
        lathe(p, "metal", k, [(0.0236, 0.0400), (0.0250, 0.0440), (0.0250, 0.0560), (0.0200, 0.0600), (0.0170, 0.0500)], 30)
        mring(p, "glow", sub(k, 0, 0.0520, 0), 0.0165, 0.0018, 26, 6)
        lathe(p, "screen", k, [(0.0165, 0.0440), (0.0150, 0.0530), (0.0090, 0.0580), (0.0, 0.0600)], 24)
    else:                                               # a antena, deitada para trás
        a, b = c + Vector((-0.0160, 0.0360, 0.0060)), c + Vector((-0.0300, 0.2560, 0.0700))
        d = b - a
        mtube(p, "metal", frame(a, d), 0.0100, 0.0240, 18, bevel=0.002)
        for k in range(4):
            mring(p, "dark", frame(a.lerp(b, 0.07 + 0.022 * k), d), 0.0060, 0.0024, 16, 6)
        stem(p, "metal", [a, a.lerp(b, 0.5), b], 0.0036, 0.0026, 10)
        bn.ball(p, "glow", b, 0.0135, 16)
        mring(p, "trim", frame(b - d.normalized() * 0.0130, d), 0.0060, 0.0024, 16, 6)


def goggles(p):
    """Os óculos da mota, puxados para a testa."""
    n = lambda s: Vector((s * 0.30, 0.66, -0.88)).normalized()
    for s in (-1, 1):
        q = Vector((s * 0.0445, 1.9720, -0.0800))
        m = facing(q, n(s))
        lathe(p, "dark", m @ FLAT, [(0.0330, -0.0140), (0.0360, 0.0000), (0.0350, 0.0140), (0.0290, 0.0190), (0.0255, 0.0140)], 32)
        mring(p, "metal", sub(m, 0, 0, 0.0165) @ FLAT, 0.0298, 0.0030, 32, 8)
        lathe(p, "hazard", m @ FLAT, [(0.0272, 0.0100), (0.0200, 0.0165), (0.0100, 0.0195), (0.0, 0.0205)], 30)
        strap = [q + Vector((s * 0.0300, -0.0040, 0.0060))] + [SKULL.point(d if s > 0 else 180 - d, 1.9560 - 0.0090 * k, 0.0085) for k, d in enumerate((-26, 4, 34, 60, 82))]
        ribbon(p, "label", strap, [Vector((s, 0.5, -0.6))] + [SKULL.normal(d if s > 0 else 180 - d, 1.9500) for d in (-26, 4, 34, 60, 82)], 0.0200, 0.0060)
    slab(p, "dark", facing((0, 1.9740, -0.0950), (0, 0.66, -0.88)), (0.0340, 0.0140, 0.0160), 0.0040)


def neck(p):
    base, top = Vector((0, 1.6500, 0.0140)), Vector((0, 1.7660, -0.0100))
    d = top - base
    for k in range(7):
        mtube(p, "rubber" if k % 2 else "dark", frame(base.lerp(top, (k + 0.5) / 7), d), 0.0400 if k % 2 else 0.0460, d.length / 7 + 0.002, 26, bevel=0.004)
    for s in (-1, 1):
        ram(p, (s * 0.0600, 1.6540, 0.0220), (s * 0.0500, 1.7600, 0.0060), 0.0100, 0.45, "dark")
        hose(p, [Vector((s * 0.0340, 1.6500, -0.0420)), Vector((s * 0.0480, 1.6900, -0.0560)), Vector((s * 0.0400, 1.7380, -0.0520)), Vector((s * 0.0300, 1.7700, -0.0400))], 0.0048, "trim" if s > 0 else "rubber", 8)


# ======================================================================================
# Tronco e blusão
# ======================================================================================
TRUNK = Body([
    (1.1980, 0, 0.0140, 0.1080, 0.0940, 0.0880), (1.2500, 0, 0.0060, 0.1290, 0.1080, 0.1020), (1.3300, 0, -0.0050, 0.1650, 0.1300, 0.1190),
    (1.4200, 0, -0.0120, 0.2060, 0.1540, 0.1360), (1.5000, 0, -0.0090, 0.2300, 0.1580, 0.1440), (1.5700, 0, 0.0020, 0.2220, 0.1360, 0.1400),
    (1.6200, 0, 0.0140, 0.1780, 0.1000, 0.1180), (1.6500, 0, 0.0200, 0.1180, 0.0700, 0.0880), (1.6620, 0, 0.0220, 0.0800, 0.0500, 0.0640)], 2.5)
CORE = 1.4720                                           # a altura do núcleo


def chest(x, y, lift=0.0):
    return ahead(TRUNK, x, y, lift)


def lapel(y):
    """Meia abertura do blusão à altura `y`: quase fechado em baixo, a abrir para o pescoço."""
    return lerp(0.0260, 0.0980, max(0.0, min(1.0, (y - 1.2560) / 0.3640)) ** 1.15)


def torso(p):
    solid(p, "dark", ID, TRUNK, lift=-0.0160, nu=44, nv=16)
    for s in (1, -1):
        w = lambda d, s=s: d if s > 0 else 180 - d
        y_at = lambda t: lerp(1.2500, 1.6340, t)
        # O blusão: uma folha de cada lado, em dois tons com a risca clara a meio, e o debrum canelado.
        side_ = lambda y, dx=0.0: side_angle(TRUNK, lapel(y) + dx, y)

        def sheet(role, y0, y1, lift, thick, nv):
            def f(a, t):
                y = lerp(y0(a), y1(a), t)
                return TRUNK.point(w(lerp(side_(y, 0.0140), 70, a)), y, lift)
            skin(p, role, ID, f, Vector((0, 1.4400, 0)), thick, 0.0045, 26, nv)
        split = lambda a: 1.3560 + 0.0460 * a ** 0.8
        sheet("rust", lambda a: 1.2500, lambda a: split(a) - 0.0010, 0.0095, 0.0190, 6)
        sheet("trim", lambda a: split(a) + 0.0190, lambda a: 1.6340, 0.0110, 0.0200, 11)
        sheet("shell", split, lambda a: split(a) + 0.0180, 0.0125, 0.0180, 2)
        edge = lambda t, dx=0.0: side_(y_at(t), dx)
        skin(p, "shell", ID, lambda a, t: TRUNK.point(w(lerp(edge(t), edge(t, 0.0125), a)), y_at(t), 0.0140), Vector((0, 1.4400, 0)), 0.0240, 0.0040, 3, 16)
        hose(p, [TRUNK.point(w(edge(t, -0.0020)), y_at(t), 0.0060) for t in (0.0, 0.14, 0.28, 0.42, 0.56, 0.70, 0.84, 0.97)], 0.0034, "metal", 6)        # o fecho
        # A costura do ombro, o bolso e, por dentro, os cabos.
        hose(p, [TRUNK.point(w(d), y, 0.0112) for d, y in ((-50, 1.6260), (-30, 1.5880), (-14, 1.5300), (-4, 1.4500))], 0.0030, "shell", 7)
        a, b = chest(s * 0.0860, 1.2820, 0.0110), chest(s * 0.1300, 1.3440, 0.0110)
        ribbon(p, "shell", [a, a.lerp(b, 0.5) + (chest(s * 0.1080, 1.3130, 0.0110) - a.lerp(b, 0.5)), b], [TRUNK.normal(w(-50), 1.3200)] * 3, 0.0080, 0.0050)
        hose(p, [chest(s * 0.0180, 1.2600, -0.0120), chest(s * 0.0260, 1.3300, -0.0080), chest(s * 0.0300, 1.4000, -0.0080), chest(s * 0.0460, 1.4300, -0.0060)], 0.0052, "rubber", 8)
        hose(p, [chest(s * 0.0460, 1.5160, -0.0060), chest(s * 0.0480, 1.5600, -0.0070), chest(s * 0.0340, 1.6100, -0.0080)], 0.0052, "rubber", 8)
    shell(p, "trim", ID, TRUNK, (71, 109), (1.4210, 1.6300), 0.0110, 0.0200, 0.0050, 8, 8)
    shell(p, "shell", ID, TRUNK, (71, 109), (1.4020, 1.4200), 0.0125, 0.0180, 0.0045, 8, 2)
    shell(p, "rust", ID, TRUNK, (71, 109), (1.2500, 1.4010), 0.0095, 0.0190, 0.0045, 8, 5)
    for k in range(3):                                  # três luzes de estado por baixo do núcleo
        slab(p, "glow" if k else "hazard", facing(chest(0, 1.3560 - 0.0240 * k, -0.0110), (0, 0.15, -1)), (0.0150, 0.0110, 0.0060), 0.0020)
    # A cintura do blusão, canelada, com as duas riscas e o fecho.
    hoop(p, "rust", ID, TRUNK, 1.2060, 1.2560, 0.0130, 0.0260, 0.0060, 56)
    for y in (1.2200, 1.2360):
        hoop(p, "shell", ID, TRUNK, y, y + 0.0080, 0.0150, 0.0100, 0.0016, 56)
    slab(p, "metal", facing(chest(0, 1.2520, 0.0140), (0, 0, -1)), (0.0150, 0.0220, 0.0090), 0.0028)
    slab(p, "hazard", facing(chest(0, 1.2300, 0.0190), (0, 0.1, -1)), (0.0100, 0.0300, 0.0040), 0.0016)
    # O «01» e o emblema.
    q, n = chest(-0.1290, 1.5140, 0.0114), TRUNK.normal(180 - side_angle(TRUNK, 0.1290, 1.5140), 1.5140)
    n = Vector((-abs(n.x), n.y, -abs(n.z)))
    serial(p, plane(q, n, Vector((-1, 0, 0)) - n * Vector((-1, 0, 0)).dot(n)), "01", 0.0480, "shell", 0.0030)
    n = TRUNK.normal(side_angle(TRUNK, 0.1290, 1.5140), 1.5140)
    crest(p, facing(chest(0.1290, 1.5140, 0.0130), n), 0.0310)
    core(p)


def core(p):
    """O núcleo: a lente escura com o aro aceso, como sempre teve, agora num caixilho aparafusado."""
    m = facing(TRUNK.point(-90, CORE, -0.0080), TRUNK.normal(-90, CORE))
    lathe(p, "metal", m @ FLAT, [(0.0520, -0.0120), (0.0540, 0.0060), (0.0500, 0.0140), (0.0430, 0.0150), (0.0400, 0.0060)], 44)
    for k in range(6):
        a = math.tau * k / 6
        bolt(p, at(m, math.cos(a) * 0.0470, math.sin(a) * 0.0470, 0.0146), m.to_3x3() @ Z, 0.0046, washer=False)
    mring(p, "glow", sub(m, 0, 0, 0.0100) @ FLAT, 0.0360, 0.0048, 44, 8)
    lathe(p, "screen", m @ FLAT, [(0.0400, 0.0020), (0.0320, 0.0100), (0.0200, 0.0160), (0.0, 0.0190)], 36)
    mring(p, "trim", sub(m, 0, 0, 0.0170) @ FLAT, 0.0150, 0.0020, 26, 6)


def hood(p):
    """O capuz caído à volta do pescoço, o forro e os dois cordões."""
    def roll(role, dr, dy, k):
        rings = []
        for i in range(27):
            u = i / 26
            a = math.radians(lerp(-61, 241, u))
            back = max(0.0, math.sin(a)) ** 1.2         # quanto já está para trás
            tip = min(1.0, min(u, 1 - u) / 0.16)
            ra, rb = lerp(0.0290, 0.0540, back) * lerp(0.42, 1.0, tip) * k, lerp(0.0370, 0.0580, back) * lerp(0.42, 1.0, tip) * k
            reach = lerp(0.1080, 0.1240, back) + dr
            c = Vector((math.cos(a) * reach, lerp(lerp(1.6200, 1.6620, tip), 1.6600, back) + dy, 0.0100 + math.sin(a) * (reach + 0.0120 * back)))
            r_ = Vector((math.cos(a), 0, math.sin(a)))
            rings.append([c + r_ * (math.cos(b) * ra) + Y * (math.sin(b) * rb) for b in (math.tau * j / 14 for j in range(14))])
        loft(p, role, ID, rings)
    roll("shell", 0.0, 0.0, 1.0)
    roll("rust", -0.0150, 0.0130, 0.82)
    for s in (-1, 1):
        top = chest(s * 0.0600, 1.6120, 0.0260)
        cord = [top, chest(s * 0.0700, 1.5800, 0.0240), chest(s * 0.0720, 1.5400, 0.0220), chest(s * (0.0700 + 0.004 * s), 1.4960 - 0.012 * s, 0.0210)]
        mtube(p, "metal", facing(top, (0, 0.2, -1)) @ FLAT, 0.0070, 0.0060, 16)
        hose(p, cord, 0.0040, "shell", 8)
        d = (cord[-1] - cord[-2]).normalized()
        mtube(p, "metal", frame(cord[-1] + d * 0.0080, d), 0.0052, 0.0240, 14, bevel=0.001)
        mtube(p, "hazard", frame(cord[-1] - d * 0.0040, d), 0.0060, 0.0060, 14)


def straps(p):
    """As alças da mochila: por cima dos ombros e pelo peito abaixo, com a fivela, a luz e a caneta."""
    for s in (-1, 1):
        w = lambda d, s=s: d if s > 0 else 180 - d
        way = [(-50, 1.6150), (-44, 1.5900), (-35, 1.5500), (-26, 1.5050), (-19, 1.4550), (-13, 1.4000), (-4, 1.3480), (10, 1.3080), (28, 1.2900)]
        pts = [Vector((s * 0.1300, 1.5900, 0.1600)), Vector((s * 0.1360, 1.6300, 0.1120)), Vector((s * 0.1400, 1.6480, 0.0480)), Vector((s * 0.1400, 1.6400, -0.0120))]
        nor = [Vector((0, 0.6, 1)), Vector((s * 0.2, 1, 0.5)), Vector((s * 0.25, 1, 0)), Vector((s * 0.2, 1, -0.6))]
        pts += [TRUNK.point(w(d), y, 0.0135) for d, y in way]
        nor += [TRUNK.normal(w(d), y) for d, y in way]
        ribbon(p, "label", pts, nor, 0.0420, 0.0110)
        q, n = TRUNK.point(w(-27), 1.5080, 0.0240), TRUNK.normal(w(-27), 1.5080)
        d = (TRUNK.point(w(-19), 1.4550) - TRUNK.point(w(-35), 1.5500)).normalized()
        m = Matrix((d.cross(n), d, n)).transposed().to_4x4()
        m.translation = TRUNK.point(w(-16), 1.4260, 0.0250)
        slab(p, "metal", m, (0.0540, 0.0240, 0.0070), 0.0026)
        slab(p, "dark", sub(m, 0, 0, 0.0022), (0.0360, 0.0110, 0.0070), 0.0016)
        k = m.copy()
        k.translation = q
        if s < 0:
            slab(p, "dark", k, (0.0300, 0.0300, 0.0080), 0.0026)
            slab(p, "glow", sub(k, 0, 0, 0.0040), (0.0180, 0.0180, 0.0060), 0.0030)
        else:                                           # a caneta
            mtube(p, "hazard", sub(k, 0.0040, 0.0040, 0.0060), 0.0062, 0.0640, 14, bevel=0.001)
            lathe(p, "metal", sub(k, 0.0040, 0.0360, 0.0060), [(0.0060, 0.0), (0.0040, 0.0090), (0.0012, 0.0150), (0.0, 0.0155)], 14)
            slab(p, "metal", sub(k, 0.0040, -0.0120, 0.0130), (0.0036, 0.0300, 0.0020), 0.0006)


def waist(p):
    """A cintura: o fole de sempre, com quatro cilindros à volta."""
    for k in range(6):
        mtube(p, "rubber" if k % 2 else "dark", T(0, 1.1160 + 0.0170 * k, 0.0100), 0.0660 if k % 2 else 0.0760, 0.0180, 30, bevel=0.005)
    for s in (-1, 1):
        ram(p, (s * 0.0820, 1.1020, -0.0420), (s * 0.0880, 1.2180, -0.0460), 0.0120, 0.45, "dark")
        ram(p, (s * 0.0760, 1.1020, 0.0660), (s * 0.0840, 1.2180, 0.0620), 0.0120, 0.45, "dark")
        hose(p, [Vector((s * 0.0300, 1.1080, -0.0820)), Vector((s * 0.0440, 1.1400, -0.0980)), Vector((s * 0.0420, 1.1800, -0.0960)), Vector((s * 0.0300, 1.2120, -0.0860))], 0.0050, "trim" if s < 0 else "rubber", 8)


# ======================================================================================
# Costas: a mochila-jato, as plantas e o compasso
# ======================================================================================
PACK = Body([(1.2860, 0, 0.2060, 0.0820, 0.0440, 0.0400), (1.3040, 0, 0.2080, 0.1060, 0.0580, 0.0520), (1.4200, 0, 0.2100, 0.1180, 0.0640, 0.0600),
             (1.5300, 0, 0.2060, 0.1120, 0.0620, 0.0540), (1.5820, 0, 0.2020, 0.0960, 0.0540, 0.0440), (1.6000, 0, 0.1980, 0.0660, 0.0380, 0.0300)], 4.2)
JET = Vector((0.1820, 1.5360, 0.2420))                  # o meio da turbina
JET_D = Vector((0.20, -1.0, 0.16)).normalized()         # para onde sopra
FAN = Vector((0.0, 1.3900, 0.2700))                     # a ventoinha do meio


def jet_frame(s):
    d = Vector((s * JET_D.x, JET_D.y, JET_D.z))
    return frame(Vector((s * JET.x, JET.y, JET.z)), -d, (0, 0, 1)) @ Matrix.Scale(1.20, 4)                 # Y para a entrada de ar


def backpack(p):
    solid(p, "label", ID, PACK, nu=48, nv=14)
    shell(p, "shell", ID, PACK, (28, 152), (1.3060, 1.4740), 0.0070, 0.0140, 0.0050, 18, 8)
    shell(p, "trim", ID, PACK, (8, 172), (lambda d: 1.4900 - 0.0160 * (1 - abs(d - 90) / 82), 1.5920), 0.0090, 0.0150, 0.0050, 24, 6)          # a tampa
    for s in (-1, 1):
        q = facing(PACK.point(90 - s * 34, 1.4840, 0.0130), PACK.normal(90 - s * 34, 1.4840))
        slab(p, "label", sub(q, 0, 0.0100, 0), (0.0220, 0.0900, 0.0060), 0.0016)
        slab(p, "metal", sub(q, 0, 0, 0.0030), (0.0300, 0.0240, 0.0070), 0.0024)
        slab(p, "hazard", sub(q, 0, -0.0420, 0.0010), (0.0200, 0.0120, 0.0050), 0.0014)
    # A entrada de ar do meio: o aro, a grelha e a luz.
    m = frame(FAN, (0, 0.06, 1), (0, 1, 0))
    lathe(p, "metal", m, [(0.0600, -0.0100), (0.0600, 0.0060), (0.0540, 0.0130), (0.0480, 0.0100), (0.0470, -0.0060)], 40)
    lathe(p, "rubber", m, [(0.0480, -0.0060), (0.0, -0.0050)], 36)
    mring(p, "glow", sub(m, 0, 0.0040, 0), 0.0440, 0.0026, 38, 6)
    crest(p, facing(PACK.point(90, 1.5400, 0.0120), (0, 0.12, 1)), 0.0260)
    for s in (-1, 1):
        jet(p, s)
    plans(p)
    compass(p)


def fan_mid(p):
    fan(p, frame(FAN + Vector((0, 0, 0.0020)), (0, 0.06, 1), (0, 1, 0)), 0.0420, 9)


def fan_jet(p, s):
    fan(p, sub(jet_frame(s), 0, 0.0900, 0), 0.0370, 7)


def winglet(p, s, m):
    """A asinha da turbina."""
    for y0, y1, far, role, z in ((0.0420, -0.0640, 0.1240, "trim", 0.0040), (0.0100, -0.0760, 0.1300, "hazard", 0.0022)):
        gem(p, role, m, [(s * x, y, k * z) for k in (-1, 1) for x, y in ((0.0440, y0), (0.0440, y1), (far, y1 - 0.0260), (far, lerp(y0, y1, 0.62)))], 0.0)


def jet(p, s):
    """Uma turbina: o lábio de aço, o corpo claro com a cinta de cor, e o bocal com o jato aceso; presa por um braço."""
    m = jet_frame(s)
    lathe(p, "metal", m, [(0.0380, 0.0820), (0.0450, 0.0880), (0.0480, 0.1000), (0.0440, 0.1080), (0.0390, 0.1040), (0.0380, 0.0820)], 34)
    lathe(p, "shell", m, [(0.0400, -0.0560), (0.0500, -0.0200), (0.0520, 0.0300), (0.0480, 0.0880)], 36, cap_bottom=True)
    lathe(p, "rubber", m, [(0.0390, 0.0860), (0.0, 0.0820)], 30)
    lathe(p, "trim", m, [(0.0518, -0.0040), (0.0545, -0.0020), (0.0550, 0.0180), (0.0528, 0.0200)], 36)
    lathe(p, "dark", m, [(0.0300, -0.1060), (0.0340, -0.1040), (0.0400, -0.0560), (0.0420, -0.0480)], 32, cap_bottom=False)
    lathe(p, "metal", m, [(0.0310, -0.1080), (0.0350, -0.1060), (0.0360, -0.0940), (0.0330, -0.0920)], 32)
    lathe(p, "glow", m, [(0.0, -0.0920), (0.0290, -0.0980)], 28)
    for k in range(3):                                  # as aletas do bocal
        a = math.tau * k / 3 + 0.5
        slab(p, "dark", m @ Matrix.Rotation(a, 4, "Y") @ T(0.0420, -0.0760, 0), (0.0200, 0.0440, 0.0060), 0.0020)
    winglet(p, s, m)
    a, b = Vector((s * 0.1000, 1.4700, 0.2100)), at(m, 0, -0.0100, 0)
    stem(p, "metal", [a, a.lerp(b, 0.5) + Vector((0, 0.0100, 0)), b], 0.0150, 0.0130, 14)
    mtube(p, "dark", frame(a.lerp(b, 0.30), (0, 0, 1)), 0.0200, 0.0400, 20, bevel=0.003)
    hose(p, [Vector((s * 0.1040, 1.3600, 0.2200)), Vector((s * 0.1400, 1.3500, 0.2360)), at(m, -s * 0.0300, -0.0700, 0.0200)], 0.0060, "rubber", 8)


def plans(p):
    """As plantas enroladas: dois tubos e um rolo, a sair da mochila por trás do ombro esquerdo."""
    for x0, x1, top, r_, body, cap in ((-0.0300, -0.0760, 1.8000, 0.0200, "shell", "trim"), (-0.0660, -0.1180, 1.7600, 0.0180, "label", "hazard")):
        a, b = Vector((x0, 1.5400, 0.2080)), Vector((x1, top, 0.2160))
        d = b - a
        mtube(p, body, frame(a.lerp(b, 0.5), d), r_, d.length, 24)
        mtube(p, cap, frame(b, d), r_ * 1.14, 0.0320, 24, bevel=0.004)
        mring(p, "metal", frame(a.lerp(b, 0.72), d), r_ * 1.02, 0.0024, 24, 6)
    a, b = Vector((0.0080, 1.5400, 0.1860)), Vector((-0.0080, 1.7300, 0.1900))         # o rolo de papel
    d = b - a
    m = frame(b, d, (0, 0, -1))
    mtube(p, "shell", frame(a.lerp(b, 0.5), d), 0.0170, d.length, 22)
    hose(p, [at(m, math.cos(t) * r_, 0.0008, math.sin(t) * r_) for t, r_ in ((k * 0.62, 0.0030 + 0.0009 * k) for k in range(15))], 0.0009, "dark", 5, 0.004)
    mring(p, "hazard", frame(a.lerp(b, 0.62), d), 0.0172, 0.0020, 22, 6)


def compass(p):
    """O compasso, com o arco graduado, do lado direito."""
    m = facing((0.1020, 1.8080, 0.1980), (0, 0, -1)) @ Matrix.Rotation(math.radians(8), 4, "Z")          # Y para cima, a olhar para a frente
    for s in (-1, 1):
        leg = m @ Matrix.Rotation(math.radians(s * 13), 4, "Z")
        slab(p, "hazard", leg @ T(0, -0.1400, 0), (0.0190, 0.2700, 0.0110), 0.0034)
        slab(p, "shell", leg @ T(0, -0.0900, 0), (0.0100, 0.1300, 0.0126), 0.0024)
        mtube(p, "metal", leg @ T(0, -0.1700, 0), 0.0125, 0.0160, 18, bevel=0.002)
    mtube(p, "metal", m @ FLAT, 0.0210, 0.0200, 28, bevel=0.003)
    mtube(p, "hazard", m @ FLAT, 0.0120, 0.0240, 22, bevel=0.002)
    mtube(p, "dark", m @ T(0, 0.0340, 0), 0.0070, 0.0340, 16, bevel=0.002)
    hose(p, [at(m, math.sin(math.radians(a)) * 0.1500, -math.cos(math.radians(a)) * 0.1500, 0) for a in (-15, -8, 0, 8, 15)], 0.0030, "metal", 8)


# ======================================================================================
# Bacia e ancas: os transferidores
# ======================================================================================
PELV = Body([(1.1080, 0, 0.0080, 0.1060, 0.0940, 0.0900), (1.0620, 0, 0.0080, 0.1160, 0.1000, 0.0980), (1.0120, 0, 0.0080, 0.0980, 0.0920, 0.0940),
             (0.9700, 0, 0.0100, 0.0600, 0.0700, 0.0760), (0.9460, 0, 0.0120, 0.0300, 0.0420, 0.0480)], 2.7)


def pelvis(p):
    solid(p, "dark", ID, PELV, lift=-0.0040, nu=40, nv=12)
    drop = lambda d: 0.9560 + 0.0640 * min(1.0, abs(abs(d) - 90) / 46) ** 1.5
    shell(p, "shell", ID, PELV, (-138, -42), (drop, 1.0700), 0.0080, 0.0160, 0.0050, 18, 8)
    shell(p, "shell", ID, PELV, (42, 138), (drop, 1.0700), 0.0080, 0.0160, 0.0050, 18, 8)
    skin(p, "trim", ID, lambda a, t: PELV.point(-90 + lerp(-13, 13, a) * lerp(0.4, 1.0, t), lerp(0.9760, 1.0620, t), 0.0120), Vector((0, 1.02, 0)), 0.0060, 0.0020, 6, 6)
    hoop(p, "label", ID, PELV, 1.0700, 1.1080, 0.0110, 0.0240, 0.0040, 52)               # o cinto
    b = facing((0, 1.0890, -0.1050), (0, 0, -1))
    slab(p, "metal", b, (0.0620, 0.0480, 0.0120), 0.0060)
    slab(p, "dark", sub(b, 0, 0, 0.0040), (0.0460, 0.0320, 0.0090), 0.0040)
    slab(p, "glow", sub(b, 0, 0, 0.0070), (0.0300, 0.0070, 0.0070), 0.0024)
    belongings(p)
    for s in (-1, 1):
        socket(p, s)


def belongings(p):
    """O que leva ao cinto."""
    pouch(p)
    tape(p)


def pouch(p):
    """A bolsa das ferramentas, do lado direito: a chave de bocas e duas chaves de fendas."""
    m = facing((0.0840, 1.0420, -0.0880), (0.62, 0, -0.80))
    slab(p, "label", m, (0.0720, 0.0860, 0.0380), 0.0090)
    slab(p, "rust", sub(m, 0, -0.0060, 0.0170), (0.0560, 0.0500, 0.0100), 0.0040)
    slab(p, "metal", sub(m, 0, 0.0180, 0.0230), (0.0140, 0.0100, 0.0050), 0.0018)
    w = sub(m, -0.0180, 0.0640, 0.0020)                 # a chave de bocas
    slab(p, "metal", sub(w, 0, -0.0100, 0), (0.0110, 0.0500, 0.0060), 0.0018)
    for s in (-1, 1):
        slab(p, "metal", w @ T(s * 0.0090, 0.0240, 0) @ Matrix.Rotation(math.radians(-s * 16), 4, "Z"), (0.0080, 0.0260, 0.0070), 0.0020)
    slab(p, "metal", sub(w, 0, 0.0110, 0), (0.0240, 0.0110, 0.0068), 0.0020)
    for x, role, h in ((0.0060, "hazard", 0.0), (0.0230, "trim", -0.0070)):
        mtube(p, role, sub(m, x, 0.0620 + h, 0.0020), 0.0072, 0.0360, 14, bevel=0.002)
        mring(p, "dark", sub(m, x, 0.0500 + h, 0.0020), 0.0070, 0.0016, 14, 6)


def tape(p):
    """A fita métrica, do lado esquerdo, com a ponta de fora."""
    m = facing((-0.0860, 1.0460, -0.0860), (-0.62, 0, -0.80))
    mtube(p, "hazard", m @ FLAT, 0.0310, 0.0260, 30, bevel=0.005)
    mtube(p, "dark", sub(m, 0, 0, 0.0130) @ FLAT, 0.0210, 0.0040, 26)
    vee(p, sub(m, 0, -0.0010, 0.0160), 0.0240, "shell", 0.0024)
    slab(p, "shell", sub(m, -0.0230, -0.0420, 0), (0.0120, 0.0420, 0.0020), 0.0006)
    slab(p, "metal", sub(m, -0.0230, -0.0640, 0.0020), (0.0150, 0.0040, 0.0070), 0.0010)


DIAL = 0.0560                                           # quanto o transferidor fica para fora do eixo da anca


def socket(p, s):
    """A anca: o motor e, por fora dele, o transferidor, com um traço de 15 em 15 graus."""
    c = Vector((s * HIP.x, HIP.y, HIP.z))
    mtube(p, "dark", frame(c + X * (s * 0.0060), (1, 0, 0)), 0.0460, 0.0840, 32, bevel=0.006)
    m = facing(c + X * (s * DIAL), (s, 0, 0))
    lathe(p, "metal", m @ FLAT, [(0.0500, -0.0140), (0.0660, -0.0080), (0.0660, 0.0010), (0.0620, 0.0040)], 44)
    lathe(p, "shell", m @ FLAT, [(0.0630, 0.0), (0.0620, 0.0046), (0.0, 0.0050)], 44)
    mring(p, "trim", sub(m, 0, 0, 0.0030) @ FLAT, 0.0640, 0.0036, 44, 8)
    for k in range(24):
        long_ = k % 6 == 0
        slab(p, "dark", m @ Matrix.Rotation(math.tau * k / 24, 4, "Z") @ T(0, 0.0560 - (0.0040 if long_ else 0.0), 0.0052), (0.0030 if long_ else 0.0019, 0.0150 if long_ else 0.0080, 0.0014), 0.0004)
    mring(p, "dark", sub(m, 0, 0, 0.0050) @ FLAT, 0.0330, 0.0010, 32, 5)
    stem(p, "metal", [Vector((s * 0.0980, 1.1060, 0.0080)), Vector((s * 0.1440, 1.1180, 0.0080)), at(m, 0, 0.0580, -0.0080)], 0.0130, 0.0110, 12)


# ======================================================================================
# Braços: as mangas do blusão
# ======================================================================================
SLEEVE = Body([(-0.0880, 0.0120, 0, 0.0680, 0.0760, 0.0760), (-0.0560, 0.0110, 0, 0.0860, 0.0960, 0.0960), (-0.0140, 0.0070, 0, 0.0960, 0.1070, 0.1070), (0.0280, 0.0000, 0, 0.0940, 0.1040, 0.1040),
               (0.0660, -0.0110, 0, 0.0760, 0.0850, 0.0850), (0.0900, -0.0200, 0, 0.0480, 0.0540, 0.0540), (0.1010, -0.0250, 0, 0.0200, 0.0220, 0.0220)], 2.3)


def shoulder(p, side):
    """O ombro do blusão: a cúpula clara, as duas riscas e a orla; à esquerda, o emblema."""
    M = T(SHOULDER.x * side, SHOULDER.y, SHOULDER.z) @ (ID if side > 0 else S)
    solid(p, "dark", M, SLEEVE, -0.0760, 0.0960, lift=-0.0120, nu=36, nv=10)
    solid(p, "shell", M, SLEEVE, 0.0080, 0.1005, nu=40, nv=9)
    hoop(p, "trim", M, SLEEVE, -0.0280, 0.0060, 0.0020, 0.0180, 0.0050, 48)
    hoop(p, "shell", M, SLEEVE, -0.0160, -0.0060, 0.0040, 0.0100, 0.0020, 48)
    hoop(p, "shell", M, SLEEVE, -0.0840, -0.0310, 0.0005, 0.0180, 0.0050, 48)
    for a in (118, 130, 142):
        slab(p, "team", M @ facing(SLEEVE.point(a, 0.0300, 0.0030), SLEEVE.normal(a, 0.0300)), (0.0110, 0.0190, 0.0050), 0.0016)
    if side < 0:
        crest(p, M @ facing(SLEEVE.point(-26, 0.0380, 0.0030), SLEEVE.normal(-26, 0.0380)), 0.0250)
    else:
        for k in range(3):
            slab(p, "hazard" if k == 0 else "trim", M @ facing(SLEEVE.point(-22 + 11 * k, 0.0360, 0.0030), SLEEVE.normal(-22 + 11 * k, 0.0360)) @ Matrix.Rotation(math.radians(-24), 4, "Z"), (0.0070, 0.0340, 0.0040), 0.0012)


UPPER = Body([(-0.2620, 0, 0, 0.0430, 0.0470, 0.0470), (-0.2000, 0, 0, 0.0500, 0.0550, 0.0550), (-0.1100, 0, 0, 0.0560, 0.0620, 0.0620), (-0.0500, 0, 0, 0.0540, 0.0600, 0.0600)], 2.3)


def sleeve_pocket(p, F):
    """O bolso do piloto, com a fita."""
    q = F @ facing(UPPER.point(-34, -0.1420, 0.0030), UPPER.normal(-34, -0.1420))
    slab(p, "shell", q, (0.0560, 0.0760, 0.0120), 0.0040)
    slab(p, "metal", sub(q, 0, 0.0220, 0.0060), (0.0440, 0.0044, 0.0050), 0.0012)
    slab(p, "hazard", sub(q, -0.0150, -0.0060, 0.0078), (0.0110, 0.0500, 0.0030), 0.0010)
    slab(p, "shell", sub(q, -0.0150, -0.0120, 0.0092), (0.0050, 0.0240, 0.0014), 0.0004)


def upper_arm(p, side):
    F = limb(SHOULDER, ELBOW, side)
    ln = (SHOULDER - ELBOW).length
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0500, 0.1200, 28, bevel=0.008)
    solid(p, "dark", F, UPPER, lift=-0.0080, nu=26, nv=8)
    # A manga: duas folhas com a costura, as pregas e o punho canelado, arregaçada por cima do cotovelo.
    for a, b in ((-176, -4), (4, 176)):
        shell(p, "shell", F, UPPER, (a, b), (-0.2160, -0.0620), 0.0, 0.0120, 0.0045, 16, 8)
    if side < 0:
        sleeve_pocket(p, F)
    hoop(p, "rust", F, UPPER, -0.2540, -0.2200, 0.0030, 0.0180, 0.0060, 40)
    hoop(p, "shell", F, UPPER, -0.2400, -0.2330, 0.0046, 0.0100, 0.0016, 40)
    for w in (-0.0270, 0.0270):
        slab(p, "dark", sub(F, 0, -ln + 0.0060, w), (0.0340, 0.0700, 0.0150), 0.0060)


# ---- o antebraço ----
LN = (ELBOW - WRIST).length
FORE = Body([(-0.2920, 0, 0, 0.0420, 0.0460, 0.0460), (-0.2300, 0, 0, 0.0480, 0.0530, 0.0530), (-0.1400, 0, 0, 0.0540, 0.0600, 0.0600), (-0.0700, 0, 0, 0.0520, 0.0580, 0.0580), (-0.0360, 0, 0, 0.0430, 0.0480, 0.0480)], 2.5)
CUFF_V = -0.2780
LEAVES = (45, 135, -135, -45)                           # o meio de cada chapa do antebraço
LEAF = 37                                               # e para onde vai, para cada lado


def elbow(p, F):
    """O cotovelo: o eixo com as porcas e, atrás, a cotoveleira."""
    R = F.to_3x3()
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0400, 0.0900, 30, bevel=0.006)
    for s in (-1, 1):
        q = frame(at(F, s * 0.0480, 0, 0), R @ Vector((s, 0, 0)))
        mtube(p, "metal", q, 0.0300, 0.0100, 28, bevel=0.003)
        nut(p, "metal", sub(q, 0, 0.0070, 0), 0.0130, 0.0070)
    pad = lambda x, y: Vector((0.0440 * x, 0.0560 * y - 0.0060, 0.0420 + 0.0180 * (1 - 0.7 * x * x - 0.5 * y * y)))
    oval(p, "trim", F, pad, Vector((0, 0, 0)), round_edge(2.8), 0.0120, 0.0045, 32, 5)
    oval(p, "shell", F, lambda x, y: pad(x * 0.62, y * 0.62) + Vector((0, 0, 0.0030)), Vector((0, 0, 0)), round_edge(2.8), 0.0050, 0.0016, 28, 4)


def leaf(p, F, k):
    """Uma das quatro chapas do antebraço, com a risca de cor e um parafuso em cada ponta."""
    c = LEAVES[k]
    shell(p, "shell", F, FORE, (c - LEAF, c + LEAF), (-0.2660, -0.0560), 0.0020, 0.0120, 0.0045, 9, 10)
    skin(p, "trim", F, lambda a, t: FORE.point(c + lerp(-9, 9, a), lerp(-0.2300, -0.1040, t), 0.0030), Vector((0, -0.16, 0)), 0.0050, 0.0014, 4, 6)
    for v in (-0.2480, -0.0760):
        bolt(p, F @ FORE.point(c, v, 0.0018), F.to_3x3() @ FORE.normal(c, v), 0.0048, washer=False)


def forearm(model, side, sfx):
    F = limb(ELBOW, WRIST, side)
    p = model.part("antebraco" + sfx, "antebraco" + sfx)
    elbow(p, F)
    solid(p, "dark", F, FORE, -0.2900, -0.0360, lift=-0.0120, nu=28, nv=8)
    for a in (0, 90, 180, -90):                         # as linhas de luz entre as chapas
        hose(p, [F @ FORE.point(a, v, -0.0060) for v in (-0.0700, -0.1300, -0.1900, -0.2520)], 0.0040, "glow", 6)
    hoop(p, "metal", F, FORE, -0.2920, -0.2720, 0.0010, 0.0160, 0.0040, 40)
    if side < 0:
        for k in range(4):
            leaf(p, F, k)
        computer(p, F)


def computer(p, F):
    """O computador de pulso: no ecrã, a bola a ressaltar três vezes até à baliza."""
    m = F @ facing((0.0440, -0.1720, -0.0480), (0.66, 0.02, -0.75))
    slab(p, "dark", m, (0.0760, 0.1080, 0.0240), 0.0080)
    slab(p, "shell", sub(m, 0, 0, 0.0060), (0.0680, 0.1000, 0.0180), 0.0070)
    slab(p, "screen", sub(m, 0, 0.0100, 0.0130), (0.0560, 0.0700, 0.0100), 0.0040)
    z = 0.0186
    way = [(-0.0220, -0.0160), (0.0200, 0.0020), (-0.0200, 0.0200), (0.0100, 0.0360)]
    hose(p, [at(m, x, y, z) for a, b in zip(way, way[1:]) for x, y in (a, tuple((u + v) / 2 for u, v in zip(a, b)))] + [at(m, *way[-1], z)], 0.0012, "glow", 5, 0.05)
    for x, y in way[1:3]:
        mtube(p, "hazard", sub(m, x, y, z) @ FLAT, 0.0030, 0.0016, 12)
    slab(p, "glow", sub(m, 0.0100, 0.0390, z), (0.0180, 0.0022, 0.0010), 0.0003)
    for k, role in enumerate(("hazard", "trim", "trim")):
        slab(p, role, sub(m, -0.0180 + 0.0180 * k, -0.0390, 0.0150), (0.0120, 0.0090, 0.0060), 0.0020)
    for v in (-0.0360, 0.0360):                         # as braçadeiras
        hoop(p, "label", F, FORE, -0.1720 + v - 0.0080, -0.1720 + v + 0.0080, 0.0050, 0.0120, 0.0030, 40)


# ---- o canhão de bobinas ----
BARREL, INNER = 0.0270, 0.0205                          # os raios dos dois andares do cano
STAGE_1, STAGE_2 = 0.2700, 0.4300                       # quanto sai cada um
COILS = ((-0.3560, 1.62), (-0.4260, 1.42), (-0.4960, 1.22))                  # o lugar de cada bobina no cano e quanto cresce
NEST = (-0.2060, -0.2280, -0.2500)                      # e onde vêm guardadas
TIP_V = -0.7350
FINS = 4                                                # as aletas da boca
SIGHT = (-0.1500, -0.0560)                              # (v, w) da charneira da mira


def coil(p, m):
    """Uma bobina: o enrolamento de luz entre duas flanges de aço, com seis garras."""
    r_ = 0.0360
    for v in (-0.0080, 0.0080):
        lathe(p, "metal", sub(m, 0, v, 0), [(BARREL + 0.0010, -0.0026), (r_ + 0.0020, -0.0026), (r_ + 0.0030, 0.0), (r_ + 0.0020, 0.0026), (BARREL + 0.0010, 0.0026)], 34)
    for v in (-0.0036, 0.0, 0.0036):
        mring(p, "glow", sub(m, 0, v, 0), r_ - 0.0024, 0.0022, 34, 6)
    for k in range(6):
        slab(p, "trim" if k % 2 else "shell", m @ Matrix.Rotation(math.tau * k / 6, 4, "Y") @ T(r_ + 0.0010, 0, 0), (0.0070, 0.0240, 0.0130), 0.0024)


def cannon(model, side, sfx):
    """As peças que se mexem no braço direito, guardadas dentro dele."""
    if side < 0:
        return
    F = limb(ELBOW, WRIST, 1)
    part = lambda name: model.part(name + sfx, "antebraco" + sfx)
    for k in range(4):
        leaf(part(f"chapa{k}"), F, k)
    p = part("cano0")
    lathe(p, "dark", F, [(BARREL - 0.0030, -0.2850), (BARREL, -0.2820), (BARREL, -0.0360)], 32, cap_top=True)
    lathe(p, "metal", F, [(INNER, -0.2900), (BARREL + 0.0018, -0.2900), (BARREL + 0.0026, -0.2760), (BARREL + 0.0010, -0.2720)], 32)
    for a in (0, 120, 240):                             # as três calhas por onde correm as bobinas
        slab(p, "trim", F @ Matrix.Rotation(math.radians(a), 4, "Y") @ T(BARREL + 0.0004, -0.1580, 0), (0.0040, 0.2200, 0.0080), 0.0012)
    p = part("cano1")
    lathe(p, "metal", F, [(INNER, -0.2850), (INNER, -0.1000)], 28, cap_top=True)
    for k in range(4):
        mtube(p, "dark" if k % 2 else "shell", sub(F, 0, -0.2600 + 0.0260 * k, 0), INNER + 0.0016, 0.0200, 28, bevel=0.002)
    for k in range(len(COILS)):
        coil(part(f"bobina{k}"), F @ T(0, NEST[k], 0))
    # A boca, com as aletas de sempre.
    p = part("boca")
    c = F @ T(0, -0.2850, 0)
    lathe(p, "trim", c, [(0.0170, -0.0260), (0.0290, -0.0260), (0.0310, -0.0200), (0.0310, 0.0100), (0.0260, 0.0160), (INNER, 0.0180)], 34)
    lathe(p, "rubber", c, [(0.0172, -0.0250), (0.0140, -0.0040), (0.0, -0.0020)], 24)
    mring(p, "glow", sub(c, 0, -0.0262, 0), 0.0225, 0.0032, 32, 8)
    for k in range(FINS):
        q = c @ Matrix.Rotation(math.radians(45 + 360 / FINS * k), 4, "Y") @ T(0.0300, 0.0, 0) @ Matrix.Rotation(math.radians(-28), 4, "Z")
        gem(p, "metal", q, [(0.0, y, z) for y in (-0.0140, 0.0120) for z in (-0.0110, 0.0110)] + [(0.0520, y, z) for y in (-0.0110, 0.0060) for z in (-0.0150, 0.0150)] + [(0.0600, -0.0060, z) for z in (-0.0080, 0.0080)], 0.0016)
        slab(p, "hazard", q @ T(0.0470, -0.0020, 0), (0.0080, 0.0200, 0.0250), 0.0010)
    # A mira: meio transferidor de luz, deitado ao comprido do braço.
    v, w = SIGHT
    slab(part("calha"), "dark", sub(F, 0, v, w - 0.0040), (0.0200, 0.0900, 0.0120), 0.0030)
    p = part("mira")
    m = F @ T(0, v, w - 0.0110) @ Matrix.Rotation(math.radians(-90), 4, "X")            # deitada: Z para fora
    m = F @ T(0, v, w - 0.0120)                         # X ao largo, Y para o cotovelo (deitada); Z para dentro
    slab(p, "metal", m, (0.0300, 0.0080, 0.0070), 0.0020)
    hose(p, [at(m, math.cos(math.radians(a)) * 0.0400, math.sin(math.radians(a)) * 0.0400, 0) for a in range(0, 181, 15)], 0.0026, "metal", 8, 0.02)
    hose(p, [at(m, math.cos(math.radians(a)) * 0.0350, math.sin(math.radians(a)) * 0.0350, 0) for a in range(0, 181, 15)], 0.0016, "glow", 6, 0.02)
    hose(p, [at(m, -0.0400, 0, 0), at(m, 0, 0, 0), at(m, 0.0400, 0, 0)], 0.0026, "metal", 8, 0.03)
    for k in range(1, 12):
        a = math.radians(15 * k)
        r_ = 0.0270 if k % 3 == 0 else 0.0305
        slab(p, "glow", m @ Matrix.Rotation(a - math.pi / 2, 4, "Z") @ T(0, (r_ + 0.0350) / 2, 0), (0.0014, 0.0350 - r_, 0.0014), 0.0004)
    bn.ball(p, "glow", at(m, 0, 0.0100, 0), 0.0028, 10)


# ---- as mãos ----
PRONATION = 34.0


def hand_frame(side, pronation=PRONATION):
    F = limb(ELBOW, WRIST, side)
    return F @ T(0, -LN, 0) @ Matrix.Rotation(math.radians(pronation), 4, "Y") @ Matrix.Scale(HAND, 4)


def hand_rest(side, pose="solta"):
    return bt.hand_shape(hand_frame(side), bt.POSES[pose])


def phalanx(p, m, length, width, height, last):
    """Uma falange: a borracha, a chapa clara nas costas e, na ponta, a cor."""
    mtube(p, "metal", sub(m, rot=(90, 0, 0)), height * 0.40, width * 1.02, 14)
    c = sub(m, 0, -length / 2, 0)
    slab(p, "dark", c, (height * 0.92, length * 0.96, width * 0.92), 0.0050)
    slab(p, "trim" if last else "shell", sub(c, height * 0.32, 0, 0), (height * 0.46, length * 0.74, width * 0.82), 0.0036)


def hand(model, side, sfx, pose="solta"):
    """A mão: luva sem dedos, da cor do blusão, com o emblema nas costas."""
    bone = "mao" + sfx
    rest = hand_rest(side, pose)
    H = rest["palma"]
    p = model.part("palma" + sfx, bone)
    mtube(p, "metal", sub(H, 0, 0.0100, 0), 0.0230, 0.0480, 22, bevel=0.003)
    for k in range(3):
        mtube(p, "rubber" if k % 2 else "dark", sub(H, 0, -0.0140 + 0.0100 * k, 0), 0.0300 - 0.0030 * (k % 2), 0.0104, 24, bevel=0.003)
    palm = sub(H, 0, -0.056, 0)
    slab(p, "dark", palm, (0.0330, 0.0760, 0.0820), 0.0120)
    slab(p, "label", sub(palm, 0.0100, 0.0040, 0), (0.0200, 0.0660, 0.0780), 0.0080)
    slab(p, "shell", sub(palm, 0.0170, 0.0020, 0), (0.0130, 0.0480, 0.0600), 0.0060)
    slab(p, "trim", sub(palm, 0.0222, 0.0020, 0), (0.0060, 0.0100, 0.0480), 0.0020)
    for i, lengths in enumerate(br.DIGITS):
        for k, length in enumerate(lengths):
            phalanx(model.part(f"dedo{i}{k}{sfx}", bone), rest[f"dedo{i}{k}"], length, 0.0184, 0.0182, k == 2)
    p = model.part("polegar0" + sfx, bone)
    slab(p, "label", sub(rest["polegar0"], 0, -0.015, 0), (0.0200, 0.0360, 0.0215), 0.0070)
    for k, length in enumerate(br.THUMB):
        phalanx(model.part(f"polegar{k + 1}{sfx}", bone), rest[f"polegar{k + 1}"], length, 0.0196, 0.0188, k == 1)


# Os instantes da transformação (0 = mão, 1 = canhão).
FIST_AT, SWALLOW_AT = (0.0, 0.10), (0.08, 0.24)
LEAF_AT, SETTLE_AT = (0.14, 0.34), (0.80, 0.98)
STAGE_AT = ((0.24, 0.50), (0.36, 0.64))
COIL_AT = tuple((0.36 + 0.09 * k, 0.62 + 0.09 * k) for k in range(3))        # a da frente primeiro
MOUTH_AT, SIGHT_AT = (0.42, 0.74), (0.74, 0.92)
SWALLOW, WIDE_LEAF, HELD_LEAF = 0.1700, 25.0, 13.0
SHOW = {"cano0": 0.24, "cano1": 0.34, "boca": 0.30, "bobina": 0.24}
HIDE = {"palma.R": 0.23, "dedo": 0.23, "polegar": 0.23}


def arm_motion(t, side=1, pose="solta", fire=0.0):
    """A transformação do braço direito: {peça: deslocação}, em coordenadas do corpo em repouso."""
    F = limb(ELBOW, WRIST, side)
    Fi = F.inverted()
    out = {}
    spread = WIDE_LEAF * ease(t, *LEAF_AT) - (WIDE_LEAF - HELD_LEAF) * ease(t, *SETTLE_AT)
    ahead_ = 0.0300 * ease(t, *LEAF_AT)
    for k, c in enumerate(LEAVES):                      # cada chapa abre pela charneira, junto ao cotovelo
        q, n = FORE.point(c, -0.0640), FORE.normal(c, -0.0640)
        axis = Y.cross(Vector((n.x, 0, n.z)).normalized())
        out[f"chapa{k}"] = F @ T(0, -ahead_, 0) @ T(*q) @ Matrix.Rotation(math.radians(-spread), 4, axis) @ T(*-q) @ Fi
    one, two = (STAGE_1 * ease(t, *STAGE_AT[0]), STAGE_2 * ease(t, *STAGE_AT[1]))
    out["cano0"] = F @ T(0, -one + 0.0300 * fire, 0) @ Fi
    out["cano1"] = F @ T(0, -max(one, two) + 0.0400 * fire, 0) @ Fi
    grow = lerp(0.62, 1.0, ease(t, *MOUTH_AT))
    out["boca"] = F @ T(0, -max(one, two) + 0.0400 * fire, 0) @ T(0, -0.2850, 0) @ Matrix.Rotation(math.radians(90 * (1 - ease(t, *MOUTH_AT))), 4, "Y") @ Matrix.Scale(grow, 4) @ T(0, 0.2850, 0) @ Fi
    for k in range(len(COILS)):
        a = ease(t, *COIL_AT[len(COILS) - 1 - k])
        v, size = lerp(NEST[k], COILS[k][0], a), lerp(1.0, COILS[k][1], a)
        out[f"bobina{k}"] = F @ T(0, v, 0) @ Matrix.Rotation(math.radians((180 if k % 2 else -180) * (1 - a)), 4, "Y") @ Matrix.Scale(size, 4) @ T(0, -NEST[k], 0) @ Fi
    up = ease(t, *SIGHT_AT)
    v, w = SIGHT
    out["calha"] = F @ Fi
    out["mira"] = F @ T(0, v, w - 0.0120) @ Matrix.Rotation(math.radians(-90 * up), 4, "X") @ T(0, -v, -w + 0.0120) @ Fi
    fist = ease(t, *FIST_AT)
    H = F @ T(0, SWALLOW * ease(t, *SWALLOW_AT), 0) @ T(0, -LN, 0) @ Matrix.Rotation(math.radians(lerp(PRONATION, 0.0, fist)), 4, "Y") @ Matrix.Scale(HAND, 4)
    now, rest = bt.hand_shape(H, bt.mix_pose(pose, "punho", fist)), hand_rest(1)
    for name in rest:
        out[name] = now[name] @ rest[name].inverted()
    return out


# ======================================================================================
# Pernas
# ======================================================================================
THIGH = Body([(-0.4080, 0, 0, 0.0470, 0.0510, 0.0490), (-0.3300, 0, 0.001, 0.0570, 0.0640, 0.0600), (-0.2100, 0, 0, 0.0690, 0.0780, 0.0730), (-0.1300, 0, 0, 0.0700, 0.0770, 0.0740),
              (-0.0880, 0, 0, 0.0590, 0.0640, 0.0620), (-0.0700, 0, 0, 0.0400, 0.0440, 0.0420)], 2.4)
SHIN = Body([(-0.4100, 0, 0.002, 0.0420, 0.0450, 0.0450), (-0.3300, 0, 0.004, 0.0490, 0.0520, 0.0580), (-0.2000, 0, 0.008, 0.0620, 0.0620, 0.0820), (-0.1200, 0, 0.006, 0.0630, 0.0620, 0.0800), (-0.0640, 0, 0, 0.0500, 0.0520, 0.0580)], 2.4)


def pocket(p, F):
    """O bolso de lado das calças."""
    q = F @ facing(THIGH.point(4, -0.2320, 0.0060), THIGH.normal(4, -0.2320))
    slab(p, "label", q, (0.0740, 0.0900, 0.0260), 0.0070)
    slab(p, "rust", sub(q, 0, 0.0320, 0.0060), (0.0790, 0.0320, 0.0220), 0.0060)
    slab(p, "metal", sub(q, 0, 0.0240, 0.0172), (0.0120, 0.0120, 0.0040), 0.0016)


def thigh(p, side):
    """A coxa: o ponteiro do transferidor em cima, o músculo em duas chapas e a risca do fato de treino por fora."""
    F = limb(HIP, KNEE, side)
    ln = (HIP - KNEE).length
    R = F.to_3x3()
    lathe(p, "metal", F, [(0.0420, -0.0800), (0.0360, -0.0640), (0.0300, -0.0400)], 26, cap_top=True)
    q = DIAL + 0.0080                                   # o ponteiro
    gem(p, "hazard", F, [(q, 0.0100, 0.0050), (q, 0.0100, -0.0050), (q + 0.0036, 0.0060, 0.0), (q, -0.0540, 0.0008), (q, -0.0540, -0.0008), (q - 0.0010, -0.0100, 0.0055), (q - 0.0010, -0.0100, -0.0055)], 0.0)
    mtube(p, "metal", frame(at(F, q + 0.0010, 0, 0), R @ X), 0.0110, 0.0080, 20, bevel=0.002)
    solid(p, "dark", F, THIGH, lift=-0.0080, nu=30, nv=10)
    low = lambda d: -0.3780 + 0.0240 * abs(math.cos(math.radians(d)))
    shell(p, "label", F, THIGH, (-168, -12), (low, -0.0820), 0.0, 0.0120, 0.0045, 18, 11)
    shell(p, "label", F, THIGH, (12, 168), (low, -0.0820), 0.0, 0.0120, 0.0045, 16, 11)
    skin(p, "trim", F, lambda u, v: THIGH.point(lerp(-10, 10, u), lerp(-0.3560, -0.0840, v), 0.0010), Vector((0, -0.22, 0)), 0.0080, 0.0020, 4, 11)
    skin(p, "shell", F, lambda u, v: THIGH.point(lerp(-2.6, 2.6, u), lerp(-0.3440, -0.0980, v), 0.0028), Vector((0, -0.22, 0)), 0.0040, 0.0008, 2, 11)
    skin(p, "dark", F, lambda u, v: THIGH.point(180 + lerp(-10, 10, u), lerp(-0.3560, -0.0840, v), -0.0040), Vector((0, -0.22, 0)), 0.0060, 0.0014, 3, 8)
    # A chapa da frente: segue o músculo, com o corte em V, a luz e dois parafusos.
    skin(p, "shell", F, lambda u, v: THIGH.point(-90 + lerp(-54, 54, u) * lerp(0.60, 1.0, v ** 0.8), lerp(-0.3400 - 0.0160 * (1 - abs(2 * u - 1)), -0.0960, v), 0.0080), Vector((0, -0.2, 0)), 0.0120, 0.0055, 16, 11)
    for k in range(2):
        hose(p, [F @ THIGH.point(-90 + 40 * u, -0.1280 - 0.0160 * k - 0.0300 * (1 - abs(u)), 0.0086) for u in (-1, -0.5, 0, 0.5, 1)], 0.0032, "trim" if k == 0 else "dark", 6)
    skin(p, "glow", F, lambda u, v: THIGH.point(-90 + lerp(-3.4, 3.4, u), lerp(-0.3160, -0.2560, v), 0.0088), Vector((0, -0.28, 0)), 0.0030, 0.0008, 2, 3)
    for d in (-116, -64):
        bolt(p, F @ THIGH.point(d, -0.2300, 0.0080), R @ THIGH.normal(d, -0.2300), 0.0054, washer=False)
    pocket(p, F)
    ram(p, at(F, 0.0, -0.2000, 0.0800), at(F, 0, -ln + 0.0260, 0.0560), 0.0130, 0.42, "dark")
    for u in (-0.0360, 0.0360):
        slab(p, "dark", sub(F, u, -ln + 0.0060, 0), (0.0140, 0.0700, 0.0560), 0.0060)


def knee(p, F):
    """O joelho: o eixo com as porcas e a joelheira de cor, aparafusada."""
    R = F.to_3x3()
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0430, 0.0980, 30, bevel=0.006)
    for s in (-1, 1):
        q = frame(at(F, s * 0.0520, 0, 0), R @ Vector((s, 0, 0)))
        mtube(p, "metal", q, 0.0340, 0.0110, 30, bevel=0.003)
        mring(p, "trim", sub(q, 0, 0.0050, 0), 0.0250, 0.0030, 28, 8)
        nut(p, "metal", sub(q, 0, 0.0080, 0), 0.0140, 0.0080)
    cap = lambda x, y: Vector((0.0560 * x * (1 - 0.10 * y), 0.0680 * y - 0.0040, -0.0440 - 0.0260 * (1 - 0.75 * x * x - 0.42 * y * y)))
    oval(p, "trim", F, cap, Vector((0, 0, 0)), round_edge(3.4), 0.0160, 0.0060, 40, 6)
    oval(p, "shell", F, lambda x, y: cap(x * 0.60, y * 0.36 - 0.06) + Vector((0, 0, -0.0034)), Vector((0, 0, 0)), round_edge(3.4), 0.0060, 0.0022, 30, 4)
    for s in (-1, 1):
        for y in (-0.70, 0.66):
            bolt(p, F @ (cap(s * 0.62, y) + Vector((0, 0, -0.0008))), R @ Vector((s * 0.3, y * 0.4, -1)), 0.0056, washer=False)
        hose(p, [F @ (cap(s * 0.96, 0.10) + Vector((0, 0, 0.0080))), at(F, s * 0.0640, 0.0100, 0.0), at(F, s * 0.0460, 0.0160, 0.0460), at(F, 0, 0.0180, 0.0560)], 0.0056, "label", 8)


def shin(p, side):
    """A canela: a greva com a quilha, e na barriga da perna os respiradouros dos propulsores."""
    F = limb(KNEE, ANKLE, side)
    ln = (KNEE - ANKLE).length
    knee(p, F)
    solid(p, "dark", F, SHIN, lift=-0.0080, nu=30, nv=10)
    shell(p, "shell", F, SHIN, (-172, -8), (lambda d: -0.3760 + 0.0200 * abs(math.cos(math.radians(d))), lambda d: -0.0880 + 0.0140 * abs(math.cos(math.radians(d)))), 0.0, 0.0120, 0.0045, 22, 11)
    skin(p, "shell", F, lambda u, v: SHIN.point(-90 + lerp(-46, 46, u) * lerp(0.42, 1.0, v ** 0.7), lerp(-0.3300, -0.1080, v), 0.0085), Vector((0, -0.2, 0)), 0.0110, 0.0055, 14, 10)
    for k in range(3):
        hose(p, [F @ SHIN.point(-90 + 34 * u, -0.1400 - 0.0170 * k - 0.0260 * (1 - abs(u)), 0.0090) for u in (-1, -0.5, 0, 0.5, 1)], 0.0034, ("trim", "trim", "hazard")[k], 6)
    skin(p, "glow", F, lambda u, v: SHIN.point(-90 + lerp(-3.4, 3.4, u), lerp(-0.3020, -0.2400, v), 0.0093), Vector((0, -0.27, 0)), 0.0030, 0.0008, 2, 3)
    for s in (-1, 1):
        c = 8 if s > 0 else 172
        d = 66 if s > 0 else 114
        shell(p, "shell", F, SHIN, tuple(sorted((c, d))), (-0.3500, -0.0860), 0.0, 0.0120, 0.0045, 9, 11)
        ram(p, at(F, s * 0.0240, -0.3000, 0.0560), at(F, s * 0.0300, -ln + 0.0160, 0.0480), 0.0110, 0.45, "dark")
    skin(p, "trim", F, lambda u, v: SHIN.point(lerp(-8, 8, u) if side > 0 else lerp(-8, 8, u), lerp(-0.3500, -0.0900, v), -0.0010), Vector((0, -0.22, 0)), 0.0060, 0.0014, 3, 9)
    for k in range(4):                                  # as fendas do propulsor
        q = F @ facing(SHIN.point(90, -0.1300 - 0.0360 * k, -0.0010), SHIN.normal(90, -0.1300 - 0.0360 * k))
        slab(p, "metal", q @ Matrix.Rotation(math.radians(-24), 4, "X"), (0.0480 - 0.0040 * k, 0.0050, 0.0200), 0.0016)
        slab(p, "glow", sub(q, 0, -0.0150, -0.0040), (0.0380 - 0.0040 * k, 0.0080, 0.0060), 0.0016)
    hoop(p, "rust", F, SHIN, -0.4180, -0.3820, 0.0030, 0.0180, 0.0060, 40)             # a meia, canelada
    hoop(p, "shell", F, SHIN, -0.4040, -0.3970, 0.0046, 0.0100, 0.0016, 40)
    mtube(p, "metal", sub(F, 0, -ln + 0.0360, 0), 0.0240, 0.0720, 24)


# ---- os ténis ----
BOOT = tuple((w * 0.98, a * 0.90, h * 0.90) for w, a, h in br.BOOT)
GROUND = -ANKLE.y
SOLE_V = GROUND + 0.0400
TOE_HINGE = (GROUND + 0.0440, -0.0980)
SHOE = {"BOOT": BOOT, "G": GROUND, "SOLE_V": SOLE_V, "TOE_HINGE": TOE_HINGE}


class shoes:
    """As funções da bota do BROTO, com as medidas dos ténis do BIT."""

    def __enter__(self):
        self.saved = {n: getattr(br, n) for n in SHOE}
        for n, v in SHOE.items():
            setattr(br, n, v)

    def __exit__(self, *_):
        for n, v in self.saved.items():
            setattr(br, n, v)


def foot_frame(side):
    return bn.foot_frame(side, LEG)


def soles(p, F, w0, w1):
    """A sola em três andares: a borracha, a linha de luz do propulsor e a entressola."""
    br.sole(p, F, w0, w1, GROUND, GROUND + 0.0120, "rubber", 0.0050)
    br.sole(p, F, w0, w1, GROUND + 0.0120, GROUND + 0.0190, "glow", 0.0020, 0.0016)
    br.sole(p, F, w0, w1, GROUND + 0.0190, SOLE_V + 0.0050, "shell", 0.0060)


def foot(p, side):
    """Os ténis de cano alto: biqueira clara, lados da cor do blusão, atacadores laranja."""
    with shoes():
        F = foot_frame(side)
        hv, hw = TOE_HINGE
        end = BOOT[-1][0]
        soles(p, F, hw + 0.0020, end + 0.0040)
        bn.hull(p, "dark", F, [br.boot(d, w, -0.0080) for w in (hw + 0.0120, -0.0360, 0.0, 0.0360, 0.0720) for d in (2, 40, 90, 140, 178)])
        for a, b in ((1, 62), (118, 179)):
            br.boot_part(p, "trim", F, hw + 0.0040, 0.0280, 0.0, 0.0110, 0.0040, (a, b), 10, 9)
        br.boot_part(p, "shell", F, 0.0310, end - 0.0002, 0.0010, 0.0110, 0.0040, nv=9)              # o calcanhar
        br.boot_part(p, "label", F, hw + 0.0060, -0.0060, -0.0030, 0.0080, 0.0030, (65, 115), 8, 7)          # a língua
        for k in range(4):
            w = hw + 0.0180 + 0.0200 * k
            hose(p, [(F @ Vector((*br.boot(d, w + (0.0060 if d in (74, 106) else 0.0), 0.0040), 1))).to_3d() for d in (56, 74, 90, 106, 124)], 0.0038, "hazard", 7)
        for s in (-1, 1):                               # a risca de lado
            d0, d1 = ((14, 44) if s > 0 else (136, 166))
            skin(p, "shell", F, lambda u, v: br.boot(lerp(d0, d1, u), lerp(-0.0560, -0.0380, v) + 0.0360 * (u if s > 0 else 1 - u), 0.0018), Vector((0, SOLE_V, -0.04)), 0.0040, 0.0010, 6, 2)
        ankle = Body([(-0.0360, 0, 0.006, 0.0560, 0.0600, 0.0640), (0.0120, 0, 0.006, 0.0500, 0.0540, 0.0580), (0.0400, 0, 0.004, 0.0540, 0.0580, 0.0620)], 2.4)
        solid(p, "dark", F, ankle, -0.0360, 0.0380, lift=-0.0080, nu=28, nv=5)
        for a, b in ((-62, 88), (92, 242)):             # o cano alto
            shell(p, "trim", F, ankle, (a, b), (-0.0360, 0.0360), 0.0, 0.0110, 0.0040, 14, 6)
        hoop(p, "rust", F, ankle, 0.0320, 0.0500, 0.0010, 0.0180, 0.0060, 36)
        for s in (-1, 1):
            q = frame(at(F, s * 0.0520, 0.0, 0.0040), F.to_3x3() @ Vector((s, 0, 0)))
            mtube(p, "shell", q, 0.0210, 0.0100, 26, bevel=0.003)
            mring(p, "glow", sub(q, 0, 0.0050, 0), 0.0130, 0.0018, 22, 6)


def toe(p, side):
    with shoes():
        F = foot_frame(side)
        hv, hw = TOE_HINGE
        tip = BOOT[0][0]
        soles(p, F, tip - 0.0020, hw - 0.0020)
        skin(p, "shell", F, lambda s, t: br.boot(lerp(1, 179, s), lerp(tip + 0.0002, -0.1520, t), 0.0030), Vector((0, SOLE_V, -0.17)), 0.0110, 0.0040, 26, 8)
        skin(p, "trim", F, lambda s, t: br.boot(lerp(1, 179, s), lerp(-0.1505, hw - 0.0040, t)), Vector((0, SOLE_V, -0.125)), 0.0110, 0.0036, 24, 6)
        for k in range(3):                              # os furos da biqueira
            for d in (72, 90, 108):
                bn.ball(p, "dark", (F @ Vector((*br.boot(d, -0.1340 + 0.0090 * (k - 1), 0.0002), 1))).to_3d(), 0.0022, 6)
        mtube(p, "metal", sub(F, 0, hv, hw, rot=(0, 0, 90)), 0.0080, 0.1160, 14)


# ======================================================================================
# O modelo inteiro
# ======================================================================================
def build_body(model, face_role="face"):
    head(model.part("cabeca", "cabeca"), face_role)
    neck(model.part("pescoco", "pescoco"))
    torso(model.part("peito", "peito"))
    hood(model.part("capuz", "peito"))
    straps(model.part("alcas", "peito"))
    backpack(model.part("mochila", "peito"))
    fan_mid(model.part("ventoinha", "peito"))
    waist(model.part("cintura", "bacia"))
    pelvis(model.part("bacia", "bacia"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        fan_jet(model.part("helice" + sfx, "peito"), side)
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model, side, sfx)
        cannon(model, side, sfx)
        hand(model, side, sfx)
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)


def bones():
    out = [
        ("bacia", None, Vector((0, HIP.y, 0.0100)), Vector((0, 1.2000, 0.0100))),
        ("peito", "bacia", Vector((0, 1.2000, 0.0100)), Vector((0, 1.6400, 0.0))),
        ("pescoco", "peito", Vector((0, 1.6500, 0.0140)), Vector((0, 1.7600, -0.0080))),
        ("cabeca", "pescoco", Vector((0, 1.7600, -0.0080)), Vector((0, 1.9900, -0.0080))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = foot_frame(side)
        hinge = at(fm, 0, *TOE_HINGE)
        out += [("braco" + sfx, "peito", sh, el), ("antebraco" + sfx, "braco" + sfx, el, wr),
                ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.16),
                ("coxa" + sfx, "bacia", hp, kn), ("canela" + sfx, "coxa" + sfx, kn, an),
                ("pe" + sfx, "canela" + sfx, an, hinge), ("dedos" + sfx, "pe" + sfx, hinge, at(fm, 0, TOE_HINGE[0] - 0.01, -0.2300))]
    return out


def acao(outdir, me=None):
    """Um render em ação: o canhão apontado para o lado e a mão esquerda ao peito."""
    out = cena.folder(outdir)
    me = me or sys.modules[__name__]
    objs, arm, _mats = cena.scene(me)
    br.apply_motion(objs, arm_motion(1.0), ".R")
    cena.reveal(me, objs, 1.0)
    rots = {"peito": [((0, 1, 0), -14)], "cabeca": [((0, 1, 0), -10), ((0, 0, 1), 4)]}
    off = Vector((0, -0.030, 0))
    posed = bn.pose(arm, rots, offset=off)
    aims = {}
    for sfx, ankle, yaw in ((".L", Vector((-0.2300, 0.1300, 0.0700)), -0.36), (".R", Vector((0.2300, 0.1300, -0.1300)), 0.34)):
        hip = bn.b2g(posed["coxa" + sfx].translation)
        joint = bn.two_bone(hip, ankle, (HIP - KNEE).length, (KNEE - ANKLE).length, Vector((yaw, 0, -1)))
        aims["coxa" + sfx], aims["canela" + sfx] = joint - hip, ankle - joint
        aims["pe" + sfx], aims["dedos" + sfx] = Vector((yaw, TOE_HINGE[0] / -TOE_HINGE[1], -1)), Vector((yaw, -0.10, -1))
    aims["braco.R"], aims["antebraco.R"] = Vector((0.84, -0.46, -0.28)), Vector((0.88, 0.20, -0.42))
    aims["braco.L"], aims["antebraco.L"] = Vector((-0.50, -0.84, 0.06)), Vector((0.60, 0.40, -0.70))
    bn.pose(arm, rots, aims, off, rolls={"antebraco.R": 0.0, "antebraco.L": 0.0})
    look = {"look": (0.30, 1.08, 0.0), "dist": HEIGHT * 4.0, "frame": (900, 1200), **getattr(me, "GUARD", {})}
    cam = br.stage(*look["frame"])
    bn.aim(cam, look["look"], (-0.12, 0.04, -0.99), dist=look["dist"])
    bn.shot(out / "estudio-acao.png")


COMMANDS = {"acao": acao}
ARM_LOOK, ARM_FROM, ARM_FAR = 1.10, (0.86, 0.10, -0.50), 11.0           # o enquadramento de `braco`
ARM_PIECES = ("antebraco", "chapa", "cano", "bobina", "boca", "calha", "mira", "palma", "dedo", "polegar")
CLOSE_UPS = (
    ("cara", (0.0, 1.850, -0.02), (-0.40, 0.06, -0.92), 2.10), ("frente", (0.0, 1.850, -0.02), (0.0, 0.0, -1.0), 2.10), ("perfil", (0.0, 1.850, 0.0), (1.0, 0.06, -0.20), 2.20),
    ("peito", (0.0, 1.460, 0.0), (-0.24, 0.10, -0.96), 2.70), ("ancas", (0.0, 1.060, 0.0), (-0.72, 0.06, -0.68), 2.20), ("costas", (0.0, 1.500, 0.10), (0.42, 0.20, 0.88), 3.40),
    ("ombro", (-0.340, 1.560, 0.0), (-0.76, 0.22, -0.60), 2.10), ("pulso", (-0.390, 1.080, -0.02), (-0.72, 0.10, -0.68), 1.80), ("maod", (0.390, 0.900, -0.02), (0.70, 0.06, -0.70), 1.80),
    ("perna", (-0.140, 0.560, 0.0), (-0.66, 0.10, -0.74), 3.00), ("pes", (0.0, 0.100, -0.06), (-0.46, 0.34, -0.82), 2.20),
)

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
