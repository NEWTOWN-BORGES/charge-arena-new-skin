"""FAÍSCA nova: um robô caçador de tempestades, com hábitos de ninja, com o esqueleto construído pelas regras do
BIT novo.

    python3 tools/blender/faisca_novo.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

Primeiro é uma máquina: por baixo vê-se a armação, com a coluna de blocos, as barras de aço, os atuadores, os eixos
sextavados e os cabos. A roupa de ninja são chapas direitas aparafusadas por cima, que se encontram em aresta, como a
fuselagem de um avião furtivo: nada nele é redondo. A cabeça é uma cunha baixa e comprida, com a cara numa faixa de
ecrã entre a tampa do capuz e a máscara de aço, que se articula em dois atuadores; o quimono cruza-se em duas chapas, a
esquerda por cima da direita; as mangas e as calças só cobrem por fora, e deixam ver a mecânica por dentro; os pés são
de dedo partido, como as botas tabi. A roupa é grande demais para ele: anda solta à volta de uma armação fina, presa
por espaçadores, e vê-se o ar entre as chapas e a máquina. O lenço são chapas articuladas: a gola e duas pontas de quatro elos. Às costas leva
o sabre direito que lhe serve de para-raios; por trás dele flutuam os seis tambores do trovão, como os de Raijin, sem
nada que os segure a não ser os raios que saltam de um para o outro. Do capuz sai-lhe uma crista elétrica, que cai quase até às costas. Ao cinto traz uma lanterna com um relâmpago preso e três facas em forma de raio.

As ancas são só dele: dois leques de guerra (tessen), de cinco varetas de aço, que abrem no eixo e cobrem a coxa por
fora, como a aba de uma armadura.

A Besta de Relâmpagos: o antebraço é um canivete de borboleta. A mão fecha-se, a lâmina do meio dá meia volta
entre as duas guardas, e a besta que vinha dobrada junto ao cotovelo fica à frente: os braços abrem-se, as pontas
desdobram-se, o cano avança e entre as pontas salta a corda, que é um arco elétrico.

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
from bit_novo import S, T, limb, mirror  # noqa: E402
from broto_novo import ease, lerp  # noqa: E402
from mech_kit import at, frame, mtube, sub  # noqa: E402

NAME = "FAISCA"
HEIGHT = 2.06
PALETTE = {
    "shell": "46598c", "trim": "c9d2de", "dark": "161a24", "metal": "a7b1bf", "rubber": "0c0e14", "screen": "05080f",
    "glow": "7ff4ff", "team": "72ddc6", "hazard": "efb02e", "rust": "2a3553", "spark": "2fb4ff",
}
FINISH = {"metal": (0.30, 0.92), "shell": (0.40, 0.0), "trim": (0.36, 0.0), "hazard": (0.50, 0.0), "rust": (0.44, 0.0), "dark": (0.55, 0.0)}

# As juntas, a altura e as proporções são as do BIT.
HIP, KNEE, ANKLE = Vector(bn.HIP), Vector(bn.KNEE), Vector(bn.ANKLE)
SHOULDER, ELBOW, WRIST = Vector(bn.SHOULDER), Vector(bn.ELBOW), Vector(bn.WRIST)
TOE_OUT = bn.TOE_OUT
HAND = 1.12
ID = Matrix.Identity(4)
LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

# Cada zona desenha-se nas suas próprias medidas e entra no corpo por uma destas transformações.
WIDE = 1.19                                             # quanto o corpo alarga em relação ao desenho


def fit(y0, y1, k, x=WIDE, z=WIDE, cz=0.0):
    """A altura `y0` do desenho vai para `y1`, com a escala `k` ao alto."""
    return Matrix.Translation((0, y1, cz)) @ Matrix.Diagonal((x, k, z, 1)) @ Matrix.Translation((0, -y0, 0))


TRUNK = fit(0.8680, HIP.y, 1.057, cz=-0.0200)           # da anca aos ombros
NECK = fit(1.3940, 1.6760, 1.0000, cz=-0.0140)
HEAD = fit(1.4860, 1.7720, 1.1200, 1.3600, 1.1400, -0.0060)


class Through:
    """Uma peça vista através de uma transformação."""

    def __init__(self, p, m):
        self.p, self.m = p, m

    def add(self, role, bm, m):
        self.p.add(role, bm, self.m @ m)


def stretch(F, joint, child, design, wide=WIDE):
    """O referencial de um membro desenhado com o comprimento `design`, esticado para o verdadeiro."""
    return F @ Matrix.Diagonal((wide, (Vector(joint) - Vector(child)).length / design, wide, 1))

FLASH = ((0.10, 1.00), (-0.42, -0.08), (-0.06, -0.08), (-0.26, -1.00), (0.46, 0.16), (0.08, 0.16), (0.36, 1.00))      # o raio, de -1 a 1


def finish(mats):
    """Nos renders: a crista e os raios, azul elétrico aceso."""
    bsdf = mats["spark"].node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Emission Color"].default_value = (0.012, 0.30, 1.0, 1)
    bsdf.inputs["Emission Strength"].default_value = 1.7


# ======================================================================================
# Chapas: planos direitos, de arestas vivas
# ======================================================================================
class Flat:
    """Uma peça em que cada face fica lisa: as arestas não se arredondam no sombreado."""

    def __init__(self, p):
        self.p = p

    def add(self, role, bm, m):
        bmesh.ops.split_edges(bm, edges=list(bm.edges))
        self.p.add(role, bm, m)


def newell(pts):
    n = Vector()
    for a, b in zip(pts, pts[1:] + pts[:1]):
        n += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
    return n.normalized()


def shrink(pts, n, d):
    """O polígono encolhido `d` para dentro, no seu plano (`n`: a normal, com os pontos ao contrário dos ponteiros)."""
    out = []
    for i, q in enumerate(pts):
        a, b = pts[i - 1], pts[(i + 1) % len(pts)]
        i0, i1 = n.cross((q - a).normalized()), n.cross((b - q).normalized())
        out.append(q + (i0 + i1) * (d / max(1 + i0.dot(i1), 0.35)))
    return out


def plate(p, role, m, pts, inside, thick=0.0060, cut=0.0018, gap=0.0012, lift=0.0):
    """Uma chapa: o polígono `pts`, com a borda chanfrada, a grossura para dentro e uma folga à volta. `inside` é um
    ponto do lado de dentro."""
    pts = [Vector(q) for q in pts]
    n = newell(pts)
    if n.dot(sum(pts, Vector()) / len(pts) - Vector(inside)) < 0:
        pts, n = pts[::-1], -n
    rim, top = shrink(pts, n, gap), shrink(pts, n, gap + cut)
    bm = bmesh.new()
    t = [bm.verts.new(q + n * lift) for q in top]
    r = [bm.verts.new(q + n * (lift - cut)) for q in rim]
    b = [bm.verts.new(q + n * (lift - thick)) for q in rim]
    bm.faces.new(t)
    bm.faces.new(b[::-1])
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((r[i], r[j], t[j], t[i]))
        bm.faces.new((b[i], b[j], r[j], r[i]))
    p.add(role, bm, m)


def ring(y, a, bf, bb, u=0.0, w=0.0, drop=(0, 0, 0, 0, 0)):
    """Uma secção de oito cantos: um bico à frente, dois planos de cada lado e as costas em cunha. `drop` sobe ou desce
    cada canto (frente, lado da frente, lado, lado de trás, trás), para as bainhas saírem inclinadas."""
    half = ((0.0, -bf, drop[0]), (0.64 * a, -0.54 * bf, drop[1]), (a, 0.06 * bb, drop[2]), (0.60 * a, 0.84 * bb, drop[3]), (0.0, bb, drop[4]))
    right = [Vector((u + x, y + d, w + z)) for x, z, d in half]
    return right + [Vector((u - x, y + d, w + z)) for x, z, d in half[3:0:-1]]


def middle(points):
    return sum(points, Vector()) / len(points)


def panels(p, m, rings, roles, **kw):
    """Chapas entre secções seguidas. Cada fila de `roles` é um papel só, ou oito (None = sem chapa); as colunas
    contam-se da frente para a direita."""
    for a, b, row in zip(rings, rings[1:], roles):
        mid = middle(a + b)
        for i in range(8):
            role = row if isinstance(row, str) else row[i]
            if role:
                j = (i + 1) % 8
                plate(p, role, m, (a[i], a[j], b[j], b[i]), mid, **kw)


def level(rings, y, grow=0.0):
    """A secção de umas chapas à altura `y`, afastada `grow` para fora (para as cintas assentarem por cima)."""
    out = []
    for i in range(8):
        for a, b in zip(rings, rings[1:]):
            if min(a[i].y, b[i].y) <= y <= max(a[i].y, b[i].y):
                out.append(a[i].lerp(b[i], (y - a[i].y) / (b[i].y - a[i].y)))
                break
        else:
            q = (rings[0] if abs(rings[0][i].y - y) < abs(rings[-1][i].y - y) else rings[-1])[i]
            out.append(Vector((q.x, y, q.z)))
    c = middle(out)
    return [q + (q - c).normalized() * grow for q in out]


def gem(p, role, m, pts, bevel=0.0018):
    """Um bloco talhado: o invólucro dos pontos, com as arestas quebradas."""
    bm = bmesh.new()
    for q in pts:
        bm.verts.new(Vector(q))
    res = bmesh.ops.convex_hull(bm, input=list(bm.verts))
    junk = list({id(g): g for g in res["geom_interior"] + res["geom_unused"] if isinstance(g, bmesh.types.BMVert) and g.is_valid}.values())
    if junk:
        bmesh.ops.delete(bm, geom=junk, context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(1.5), verts=list(bm.verts), edges=list(bm.edges))
    if bevel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, m)


def both(points):
    """Os pontos e os seus espelhos."""
    return [Vector(q) for q in points] + [Vector((-q[0], q[1], q[2])) for q in points if abs(q[0]) > 1e-6]


def box(p, role, m, size, cut=0.004, taper=(1.0, 1.0)):
    bn.chbox(p, role, m, size, min(cut, min(size) * 0.3), taper)


def hexa(p, role, m, r_, length):
    """Um eixo ou um parafuso: sempre sextavado."""
    mtube(p, role, m, r_, length, 6)


def flash(p, role, m, size, thick=0.004, bevel=0.0006):
    """O raio, a marca da FAÍSCA (`m`: Z para fora)."""
    bn.prism(p, role, m, [(x * size, y * size) for x, y in FLASH], thick, bevel)


def ram(p, a, b, r_, out=0.45, role="dark"):
    """Um atuador: a camisa sai de `a`, a haste de aço acaba em `b`; um olhal quadrado em cada ponta."""
    a, b = Vector(a), Vector(b)
    d = b - a
    mid = a.lerp(b, 1 - out)
    hexa(p, role, frame(a.lerp(mid, 0.5), d), r_, (mid - a).length)
    hexa(p, "metal", frame(mid, d), r_ * 1.16, r_ * 0.7)
    hexa(p, "metal", frame(mid.lerp(b, 0.5), d), r_ * 0.52, (b - mid).length)
    for c in (a, b):
        box(p, "metal", frame(c, d), (r_ * 1.9, r_ * 1.7, r_ * 1.5), r_ * 0.3)


def cable(p, points, r_=0.0036):
    bn.hose(p, points, r_, "rubber", 6)


def screws(p, m, spots, r_=0.0044):
    """Parafusos sextavados nos cantos de uma chapa: (ponto, normal)."""
    for q, n in spots:
        n = (m.to_3x3() @ Vector(n)).normalized()
        hexa(p, "metal", frame((m @ Vector(q).to_4d()).to_3d() + n * 0.0010, n), r_, 0.0040)


def zigzag(p, role, pts, r_, r1=None):
    """Um arco elétrico: um fio quebrado pelos pontos, a afinar até `r1`."""
    bm = bmesh.new()
    rings, normal = [], None
    for i, c in enumerate(pts):
        t = (pts[min(len(pts) - 1, i + 1)] - pts[max(0, i - 1)]).normalized()
        normal = t.orthogonal().normalized() if normal is None else (normal - t * normal.dot(t)).normalized()
        side = t.cross(normal)
        rad = r_ if r1 is None else lerp(r_, r1, i / (len(pts) - 1))
        rings.append([bm.verts.new(c + (normal * math.cos(a) + side * math.sin(a)) * rad) for a in (math.tau * k / 4 for k in range(4))])
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


# ======================================================================================
# O tronco: a caixa do peito com o quimono de chapas, a coluna e a bacia
# ======================================================================================
# O casaco do quimono: largo, aberto em baixo e nas cavas, pendurado no eixo dos ombros.
GI = [ring(1.0980, 0.1660, 0.1760, 0.1480, 0, 0.0040, (-0.050, -0.014, 0.030, -0.004, -0.040)), ring(1.2050, 0.1620, 0.1660, 0.1360, 0, 0.0020, (-0.016, -0.004, 0.004, 0.0, -0.010)),
      ring(1.3180, 0.1580, 0.1540, 0.1220, 0, 0.0, (0.0, 0.0, -0.050, 0.0, 0.0)), ring(1.3760, 0.1440, 0.1200, 0.1080, 0, 0.0040), ring(1.4040, 0.1080, 0.0920, 0.0920, 0, 0.0100)]
IN = Vector((0, 1.2600, 0.0))


def gi(row, col):
    """Um ponto do quimono: `row` de 0 (em baixo) a 4 (pescoço), `col` em oitavos, da frente para a direita."""
    j = min(3, max(0, int(row)))
    i, u = int(math.floor(col)), col - math.floor(col)
    a, b = GI[j][i % 8].lerp(GI[j][(i + 1) % 8], u), GI[j + 1][i % 8].lerp(GI[j + 1][(i + 1) % 8], u)
    return a.lerp(b, row - j)


def strap(p, role, inner, outer, lift, thick=0.0060, cut=0.0016):
    """Uma banda dobrada nas arestas do peito, entre duas linhas de pontos (fila, coluna)."""
    for k in range(len(inner) - 1):
        plate(p, role, ID, [gi(*q) for q in (inner[k], outer[k], outer[k + 1], inner[k + 1])], IN, thick, cut, 0.0, lift)


def ribs(p):
    """O tórax da máquina, fino: o bloco escuro com as costelas de aço, o eixo dos ombros e o núcleo aceso."""
    box(p, "dark", T(0, 1.2620, 0.0060), (0.1080, 0.2000, 0.0860), 0.0140)
    for k in range(5):
        box(p, "metal", T(0, 1.1800 + 0.0400 * k, 0.0060), (0.1360, 0.0090, 0.1040), 0.0030)
    hexa(p, "metal", frame((0, 1.3200, 0.0080), X), 0.0200, 0.3400)
    for s in (-1, 1):
        cable(p, [Vector((s * 0.0500, 1.1700, 0.0400)), Vector((s * 0.0800, 1.2100, 0.0600)), Vector((s * 0.0820, 1.2700, 0.0560)), Vector((s * 0.0560, 1.3300, 0.0440))])
        for y, z0, z1 in ((1.2300, -0.0400, -0.1160), (1.2300, 0.0500, 0.1060), (1.3500, -0.0300, -0.0840), (1.3500, 0.0400, 0.0840)):      # os espaçadores
            hexa(p, "metal", frame((s * 0.0620, y, (z0 + z1) / 2), Z), 0.0060, abs(z1 - z0))
        box(p, "metal", T(s * 0.1080, 1.3480, 0.0080), (0.0160, 0.0480, 0.0260), 0.0040)
    m = facing((0, 1.3060, -0.0400), (0, 0.10, -1))                # o núcleo: um botão sextavado com o raio aceso
    hexa(p, "metal", m @ Matrix.Rotation(math.radians(90), 4, "X"), 0.0300, 0.0220)
    hexa(p, "dark", sub(m, 0, 0, 0.0100) @ Matrix.Rotation(math.radians(90), 4, "X"), 0.0250, 0.0050)
    flash(p, "glow", sub(m, 0, 0, 0.0132), 0.0190, 0.0030)


def torso(p):
    """O casaco: chapas do quimono aparafusadas, com folga à volta do tórax; o V da gola fica aberto e deixa ver o
    núcleo, e as duas bandas cruzam-se, a esquerda por cima."""
    p = Flat(Through(p, TRUNK))
    ribs(p)
    kw = {"thick": 0.0100, "cut": 0.0024, "gap": 0.0014}
    neck_ = ((4.0, 1.20), (3.0, 0.78), (2.0, 0.42), (1.45, 0.0))
    for s in (1, -1):               # à frente, só o que fica de fora do V
        for spots in (((0, 0), (0, 1), (1, 1), (1, 0)), ((1, 0), (1, 1), (2, 1), (2, 0.42), (1.45, 0)), ((2, 0.42), (2, 1), (3, 1), (3, 0.78)), ((3, 0.78), (3, 1), (3.524, 1)), ((3, 1), (3, 2), (4, 2), (4, 1.20), (3.524, 1)),
                      ((2, 1), (2, 1.58), (3, 1.80), (3, 1)), ((2, 3), (2, 2.44), (3, 2.20), (3, 3))):
            plate(p, "shell", ID, [gi(r, s * c) for r, c in spots], IN, **kw)
    rows = [[None if i in (0, 7) else "shell" for i in range(8)], [None if i in (0, 7) else "rust" if i in (2, 5) else "shell" for i in range(8)],
            [None if i in (0, 7, 1, 2, 5, 6) else "shell" for i in range(8)], [None if i in (0, 7, 1, 6) else "rust" for i in range(8)]]
    panels(p, ID, GI, rows, **kw)
    rim = ((4.0, 1.75), (3.0, 1.22), (2.0, 0.84), (1.20, 0.40))
    strap(p, "rust", neck_, rim, 0.0070, 0.0110)
    left, left_out = [(r, -c) for r, c in neck_], [(r, -c) for r, c in rim[:3]] + [(1.00, 0.0)]
    strap(p, "rust", left, left_out, 0.0130, 0.0110)
    strap(p, "rust", [(1.45, 0.0), (0.86, 0.66), (0.02, 1.36)], [(1.00, 0.0), (0.42, 0.56), (0.02, 0.92)], 0.0130)
    for s in (-1, 1):
        M = ID if s > 0 else S
        screws(p, M, [(gi(r, c), gi(r, c) - Vector((0, gi(r, c).y, 0))) for r, c in ((0.24, 1.12), (0.24, 1.84), (0.86, 1.84), (1.12, 1.14), (1.80, 1.14), (0.24, 3.16), (0.86, 3.16), (1.14, 3.16), (1.84, 3.16))])
        hexa(p, "dark", frame((s * 0.1560, 1.3200, 0.0080), (s, 0, 0)), 0.0360, 0.0400)          # o eixo do ombro, na cava
        hexa(p, "metal", frame((s * 0.1700, 1.3200, 0.0080), (s, 0, 0)), 0.0420, 0.0080)


def waist(p):
    """A coluna: blocos escuros entre chapas de aço, dois atuadores à frente e dois cabos atrás."""
    p = Flat(Through(p, TRUNK))
    for k in range(4):
        box(p, "dark", T(0, 1.0560 + 0.0260 * k, 0.0140), (0.0720, 0.0180, 0.0620), 0.0050)
        box(p, "metal", T(0, 1.0430 + 0.0260 * k, 0.0140), (0.0860, 0.0070, 0.0760), 0.0024)
    for s in (-1, 1):
        ram(p, (s * 0.0560, 1.0400, -0.0360), (s * 0.0560, 1.1700, -0.0360), 0.0110)
        cable(p, [Vector((s * 0.0480, 1.0400, 0.0520)), Vector((s * 0.0720, 1.0700, 0.0680)), Vector((s * 0.0760, 1.1200, 0.0660)), Vector((s * 0.0560, 1.1600, 0.0560))])


def lantern(p, m):
    """A lanterna do caçador, sextavada: seis varões entre duas tampas e, lá dentro, um relâmpago preso."""
    for k in range(3):
        box(p, "metal", sub(m, 0, -0.0060 - 0.0110 * k, 0) @ Matrix.Rotation(math.radians(90 * k), 4, "Y"), (0.0110, 0.0130, 0.0040), 0.0010)
    m = sub(m, 0, -0.0900, 0)
    gem(p, "metal", m, [(0.0340 * math.cos(math.radians(60 * k)), y, 0.0340 * math.sin(math.radians(60 * k))) for k in range(6) for y in (0.0340, 0.0400)] + [(0, 0.0580, 0)], 0.0014)
    hexa(p, "metal", sub(m, 0, -0.0380, 0), 0.0350, 0.0090)
    hexa(p, "hazard", sub(m, 0, -0.0310, 0), 0.0240, 0.0060)
    for k in range(6):
        a = math.radians(60 * k)
        box(p, "dark", sub(m, 0.0290 * math.cos(a), 0, 0.0290 * math.sin(a)) @ Matrix.Rotation(-a, 4, "Y"), (0.0050, 0.0720, 0.0070), 0.0010)
    flash(p, "glow", m, 0.0290, 0.0100, 0.0010)
    flash(p, "glow", m @ Matrix.Rotation(math.radians(90), 4, "Y"), 0.0290, 0.0100, 0.0010)


BELT = [ring(0.9880, 0.1200, 0.1180, 0.1060), ring(1.0280, 0.1240, 0.1220, 0.1100)]
SAG = Matrix.Translation((0, 1.0080, 0.0)) @ Matrix.Rotation(math.radians(7.0), 4, "Z") @ Matrix.Rotation(math.radians(-4.0), 4, "X") @ Matrix.Translation((0, -1.0080, 0.0040))


def pelvis(p):
    """A bacia da máquina, estreita, e o cinto, largo demais, descaído para um lado, com a fivela e as abas."""
    raw = Through(p, TRUNK)
    p = Flat(raw)
    gem(p, "dark", ID, both([(0.0760, 1.0340, -0.0400), (0.0760, 1.0340, 0.0540), (0.0500, 1.0340, -0.0600), (0.0500, 1.0340, 0.0700), (0.0720, 0.9800, -0.0400), (0.0720, 0.9800, 0.0500), (0.0480, 0.9800, -0.0600), (0.0480, 0.9800, 0.0660),
                             (0.0380, 0.8900, -0.0380), (0.0380, 0.8900, 0.0500)]), 0.0030)
    for s in (-1, 1):           # as costuras de aço e o garfo que segura o eixo da anca
        M = ID if s > 0 else S
        box(p, "metal", T(s * 0.0300, 0.9500, -0.0560) @ Matrix.Rotation(math.radians(s * -10), 4, "Z"), (0.0080, 0.1200, 0.0100), 0.0020)
        gem(p, "dark", M, [(0.030, 0.930, -0.022), (0.030, 0.930, 0.046), (0.030, 0.840, -0.012), (0.030, 0.840, 0.036), (0.066, 0.898, -0.016), (0.066, 0.898, 0.040), (0.066, 0.842, -0.010), (0.066, 0.842, 0.034)])
        hexa(p, "metal", frame((s * 0.0700, 0.8680, 0.0000), X), 0.0300, 0.0100)
        for z in (-0.0600, 0.0600):         # onde o cinto se pendura
            box(p, "metal", T(s * 0.0800, 1.0120, z * 0.9), (0.0500, 0.0100, 0.0140), 0.0024)
    p = Flat(Through(raw, SAG))
    panels(p, ID, BELT, [["hazard" if i in (0, 3, 4, 7) else "rust" for i in range(8)]], thick=0.0090, cut=0.0022)
    q = middle([BELT[0][0], BELT[1][0]])
    m = facing(q + Vector((0, 0, -0.0010)), (0, 0, -1))
    gem(p, "metal", m, [(-0.036, 0, 0), (0.036, 0, 0), (-0.022, 0.028, 0), (0.022, 0.028, 0), (-0.022, -0.028, 0), (0.022, -0.028, 0), (-0.028, 0, 0.012), (0.028, 0, 0.012), (-0.017, 0.021, 0.012), (0.017, 0.021, 0.012), (-0.017, -0.021, 0.012), (0.017, -0.021, 0.012)], 0.0016)
    flash(p, "hazard", sub(m, 0, 0, 0.0126), 0.0170, 0.0028)
    ins = Vector((0, 0.9000, 0.0))
    for s, lift in ((1, 0.0), (-1, 0.0100)):              # as abas da frente: a esquerda por cima
        plate(p, "shell", ID, [(s * 0.0860, 0.9860, -0.0900), (-s * 0.0060, 0.9860, -0.1240), (-s * 0.0120, 0.8020, -0.1560), (s * 0.0220, 0.7560, -0.1580), (s * 0.0920, 0.8360, -0.1220)], ins, 0.0090, 0.0024, 0.0, lift)
        hexa(p, "metal", frame((s * 0.0420, 0.9860, -0.1130 - lift), (0.92, 0, 0.38 * s)), 0.0064, 0.0500)
    flash(p, "hazard", facing((-0.0400, 0.9000, -0.1500), (-0.30, 0.16, -1)), 0.0460, 0.0060)
    lantern(p, T(-0.1220, 0.9760, -0.0860))
    for k in range(3):              # as facas em raio, penduradas do outro lado
        m = T(0.1180 + 0.0060 * k, 0.9780, -0.0900 + 0.0240 * k) @ Matrix.Rotation(math.radians(58), 4, "Y") @ Matrix.Rotation(math.radians(9 * (k - 1)), 4, "Z")
        hexa(p, "metal", m @ T(0, -0.0060, 0) @ Matrix.Rotation(math.radians(90), 4, "X"), 0.0084, 0.0060)
        box(p, "dark", sub(m, 0, -0.0260, 0), (0.0110, 0.0300, 0.0090), 0.0020)
        flash(p, "metal", sub(m, 0, -0.0800, 0), 0.0440, 0.0060, 0.0022)
    for s, lift in ((1, 0.0), (-1, 0.0100)):              # e as de trás
        plate(p, "shell", ID, [(s * 0.0860, 0.9860, 0.0820), (-s * 0.0060, 0.9860, 0.1120), (-s * 0.0120, 0.8060, 0.1480), (s * 0.0220, 0.7600, 0.1520), (s * 0.0920, 0.8420, 0.1160)], ins, 0.0090, 0.0024, 0.0, lift)
        hexa(p, "metal", frame((s * 0.0420, 0.9860, 0.1010 + lift), (0.92, 0, -0.38 * s)), 0.0064, 0.0500)


# ======================================================================================
# As costas: a caixa da bateria e o sabre de través
# ======================================================================================
SABRE_A, SABRE_B = Vector((-0.1560, 1.0300, 0.2060)), Vector((0.1420, 1.4700, 0.1940))       # a ponta da bainha e a guarda


def back(p):
    """A bateria, com as aletas do ar, e o sabre direito, na bainha de secção quadrada, preso por dois braços; o punho
    sai por cima do ombro direito. É o para-raios dele."""
    p = Flat(Through(p, TRUNK))
    p = Flat(Through(p.p, T(0, 0, 0.0300)))
    gem(p, "rust", ID, both([(0.0700, 1.3400, 0.0800), (0.0840, 1.2000, 0.0800), (0.0560, 1.3300, 0.1260), (0.0680, 1.2100, 0.1300), (0.0500, 1.1500, 0.0800), (0.0420, 1.1640, 0.1160)]), 0.0030)
    for k in range(5):
        for s in (-1, 1):
            box(p, "dark", T(s * 0.0340, 1.2040 + 0.0240 * k, 0.1290) @ Matrix.Rotation(math.radians(s * 14), 4, "Z"), (0.0400, 0.0080, 0.0100), 0.0014)
    p = Flat(p.p.p)
    d = SABRE_B - SABRE_A
    ln = d.length
    m = frame(SABRE_A, d, (0, 0, 1))
    box(p, "dark", sub(m, 0, ln * 0.5, 0), (0.0400, ln - 0.012, 0.0210), 0.0060)
    gem(p, "metal", m, [(x * 0.021, y, z * 0.0115) for x in (-1, 1) for z in (-1, 1) for y in (0.0, 0.026)] + [(-0.012, -0.022, 0), (0.021, -0.006, 0)])
    box(p, "metal", sub(m, 0, ln - 0.016, 0), (0.0440, 0.0200, 0.0260), 0.0040)
    for v in (0.34, 0.66):
        box(p, "hazard", sub(m, 0, ln * v, 0), (0.0436, 0.0150, 0.0246), 0.0030)
        q = at(m, 0, ln * v, 0)
        box(p, "metal", frame((q + Vector((q.x * -0.30, 0, -0.050))).lerp(q, 0.5), Vector((q.x * 0.30, 0, 0.050))), (0.0160, 0.0500, 0.0160), 0.0030)
    g = sub(m, 0, ln + 0.002, 0)                # a guarda
    bn.prism(p, "metal", g @ Matrix.Rotation(math.radians(90), 4, "X"), [(-0.032, -0.020), (0.032, -0.020), (0.038, 0.0), (0.032, 0.020), (-0.032, 0.020), (-0.038, 0.0)], 0.0090, 0.0020)
    h = sub(m, 0, ln + 0.092, 0)
    box(p, "dark", h, (0.0270, 0.1720, 0.0210), 0.0060)
    for k in range(5):                          # o entrançado do punho
        for s in (-1, 1):
            bn.prism(p, "trim", sub(h, 0, -0.064 + 0.032 * k, s * 0.0104), [(0, -0.0130), (0.0110, 0), (0, 0.0130), (-0.0110, 0)], 0.0034, 0.0006)
    gem(p, "metal", sub(h, 0, 0.092, 0), [(x * 0.0150, y, z * 0.0120) for x in (-1, 1) for z in (-1, 1) for y in (-0.008, 0.008)] + [(0, 0.020, 0)])


def leap(a, b, amp, n, seed):
    """O caminho de um raio de `a` a `b`, aos ziguezagues (sempre o mesmo para a mesma `seed`)."""
    dice = random.Random(seed)
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    u = d.cross(Z).normalized()
    return [a] + [a.lerp(b, (k + dice.uniform(-0.2, 0.2)) / n) + u * ((1 if k % 2 else -1) * dice.uniform(0.6, 1.0) * amp) + Z * dice.uniform(-0.3, 0.3) * amp for k in range(1, n)] + [b]


STORM, STORM_R = Vector((0, 1.4900, 0.3300)), 0.4620         # o meio e o raio do arco em que flutuam
DRUMS = (        # (ângulo, para trás, inclinação de lado, inclinação para cima), de cima para baixo, de um lado
    (56.0, 0.0100, 0.42, 0.26), (20.0, -0.0140, 0.22, -0.06), (-16.0, 0.0120, 0.40, -0.24),
)


def drum_frame(k, side):
    """Onde flutua o tambor `k` de um lado (Y ao longo do eixo, para trás)."""
    deg, back_, out, up = DRUMS[k]
    a = math.radians(deg)
    # Do lado esquerdo andam um pouco mais abaixo e rodados, para se ver que não estão presos.
    slip = 0.0 if side > 0 else -0.0180 + 0.0150 * k
    centre = STORM + Vector((side * STORM_R * math.cos(a), STORM_R * math.sin(a) + slip, back_))
    turn = Matrix.Rotation(math.radians((7.0, -9.0, 5.0)[k] * side), 4, "Y")
    return frame(centre, (side * out, up, 1), Y) @ turn


def drum(p, m):
    """Um tambor do trovão, sextavado: o corpo, os aros aparafusados, as peles e o raio (`m`: Y ao longo do eixo)."""
    hexa(p, "rust", m, 0.0640, 0.0520)
    for s in (-1, 1):
        f = m if s > 0 else m @ Matrix.Rotation(math.pi, 4, "X")
        hexa(p, "hazard", sub(f, 0, 0.0250, 0), 0.0710, 0.0120)
        hexa(p, "trim", sub(f, 0, 0.0290, 0), 0.0560, 0.0080)
        flash(p, "shell", sub(f, 0, 0.0335, 0) @ Matrix.Rotation(math.radians(-90), 4, "X"), 0.0370, 0.0040)
        for k in range(6):
            a = math.radians(60 * k + 30)
            hexa(p, "metal", sub(f, 0.0630 * math.cos(a), 0.0315, 0.0630 * math.sin(a)), 0.0054, 0.0040)


def thunder(p):
    """Os raios que ligam os tambores, dois de cada um para o seguinte, e o que salta do de cima para a crista."""
    p = Flat(p)
    for s in (-1, 1):
        centres = [drum_frame(k, s).translation for k in range(len(DRUMS))]
        for k, (a, b) in enumerate(zip(centres, centres[1:])):
            d = (b - a).normalized()
            out = (a.lerp(b, 0.5) - STORM).normalized()
            for j, w in enumerate((0.0300, -0.0160)):
                zigzag(p, "spark", leap(a + d * 0.0640 + out * w, b - d * 0.0640 + out * w, 0.0220, 6, 11 + 7 * k + 3 * j + (s > 0)), 0.0046 - 0.0012 * j, 0.0024)
        a = centres[0]
        d = Vector((-s, 0.20, 0.0)).normalized()
        zigzag(p, "spark", leap(a + d * 0.0660, a + d * 0.1700, 0.0200, 5, 40 + s), 0.0044, 0.0006)


# ======================================================================================
# Pescoço e lenço de chapas
# ======================================================================================
def neck(p):
    """O pescoço: uma coluna quadrada, dois atuadores à frente e dois cabos atrás."""
    p = Flat(Through(p, NECK))
    box(p, "dark", frame((0, 1.4420, 0.0080), (0, 1, -0.10)), (0.0480, 0.1000, 0.0480), 0.0060)
    for k in range(3):
        box(p, "metal", frame((0, 1.4180 + 0.0240 * k, 0.0100 - 0.0024 * k), (0, 1, -0.10)), (0.0580, 0.0060, 0.0580), 0.0020)
    for s in (-1, 1):
        ram(p, (s * 0.0420, 1.3980, -0.0420), (s * 0.0400, 1.4980, -0.0460), 0.0076)
        cable(p, [Vector((s * 0.0320, 1.3960, 0.0500)), Vector((s * 0.0440, 1.4300, 0.0600)), Vector((s * 0.0400, 1.4700, 0.0560)), Vector((s * 0.0300, 1.5000, 0.0480))])


COLLAR = (((0.0400, 1.3920, -0.1060), (0.1060, 1.3960, -0.0400), (0.1360, 1.4540, -0.0520), (0.0680, 1.4380, -0.1360)), ((0.1060, 1.3960, -0.0400), (0.1080, 1.3960, 0.0520), (0.1380, 1.4640, 0.0640), (0.1360, 1.4540, -0.0520)),
          ((0.1080, 1.3960, 0.0520), (0.0, 1.3960, 0.1060), (0.0, 1.4720, 0.1400), (0.1380, 1.4640, 0.0640)))
TAILS = (        # o caminho de cada ponta do lenço: direito para trás, com um vinco em cada charneira
    ((-0.0980, 1.4400, 0.0980), (-0.1320, 1.4320, 0.1900), (-0.1740, 1.3900, 0.2760), (-0.2040, 1.3740, 0.3680), (-0.2540, 1.3140, 0.4740)),
    ((-0.0560, 1.4300, 0.1240), (-0.0760, 1.4020, 0.2080), (-0.1060, 1.3440, 0.2820), (-0.1260, 1.3160, 0.3640), (-0.1600, 1.2380, 0.4500)),
)


def scarf(p):
    """O lenço: a gola levantada, de seis chapas, aberta à frente, e duas pontas de quatro elos com charneiras."""
    p = Flat(Through(p, NECK))
    for M in (ID, S):
        for k, quad in enumerate(COLLAR):
            plate(p, "hazard", M, quad, (0, 1.4200, 0.0), 0.0070, 0.0020, 0.0014)
        screws(p, M, [((0.1220, 1.4280, 0.0060), (1, 0.4, 0))], 0.0050)
    for spots in TAILS:
        pts = [Vector(q) for q in spots]
        for k, (a, b) in enumerate(zip(pts, pts[1:])):
            last = k == len(pts) - 2
            d = (b - a).normalized()
            n = (X.cross(d) + X * -0.55).normalized()
            m = frame(a.lerp(b, 0.5), d, n)
            h, w = (b - a).length / 2 - 0.0026, 0.0450 - 0.0014 * k
            poly = [(-w, -h), (w, -h), (w * 0.30, h * 1.10), (-w * 0.50, h * 0.40)] if last else [(-w, -h), (w, -h), (w, h), (-w, h)]
            bn.prism(p, "hazard", m, poly, 0.0064, 0.0018)
            if k:
                hexa(p, "metal", frame(a, m.to_3x3() @ X), 0.0052, w * 1.5)


# ======================================================================================
# A cabeça: uma cunha com a cara numa faixa
# ======================================================================================
FACE_Y, FACE_W, FACE_H = 1.5780, 0.2360, 0.0680
VISOR = ((0.0, -0.1340), (0.0740, -0.1200), (0.1140, -0.0740), (0.1200, -0.0300))       # a faixa vista de cima (x, z), do meio para fora
BAND = (1.5480, 1.6080)
MID = Vector((0, 1.5860, 0.0))


def front(x, y, lift=0.0):
    """A frente da cara em (x, y): um plano grande de cada lado do vinco e um pequeno no canto."""
    ax = min(abs(x), VISOR[-1][0])
    for (x0, z0), (x1, z1) in zip(VISOR, VISOR[1:]):
        if ax <= x1:
            break
    n = Vector((-(z1 - z0) * -1, 0, -(x1 - x0))).normalized()
    q = Vector((ax, y, lerp(z0, z1, (ax - x0) / (x1 - x0)))) + Vector((abs(n.x), 0, n.z)) * lift
    return Vector((math.copysign(q.x, x), q.y, q.z))


def screen(p, role="face"):
    """O ecrã: uma faixa de vidro escuro, dobrada nos cantos."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    xs = [-x for x, _z in VISOR[:0:-1]] + [x for x, _z in VISOR]
    rows = [[bm.verts.new(front(x, y)) for x in xs] for y in BAND]
    for i in range(len(xs) - 1):
        f = bm.faces.new((rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i]))
        for loop in f.loops:
            c = loop.vert.co
            loop[uv].uv = (0.5 - c.x / FACE_W, 0.5 + (c.y - FACE_Y) / FACE_H)
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    if bm.faces[len(xs) // 2].normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


EYE = ((-0.0230, -0.0080), (0.0150, -0.0140), (0.0260, 0.0020), (0.0260, 0.0140), (-0.0200, 0.0020))


def preview_face(p):
    """Só para os renders: dois olhos de luz, direitos e inclinados (no jogo é o shader)."""
    for s in (-1, 1):
        cx, cy = s * 0.0440, FACE_Y
        bm = bmesh.new()
        top = [bm.verts.new(front(cx + s * x, cy + y, 0.0012)) for x, y in EYE]
        low = [bm.verts.new(front(cx + s * x, cy + y, -0.0020)) for x, y in EYE]
        bm.faces.new(top)
        for k in range(len(top)):
            i = (k + 1) % len(top)
            bm.faces.new((top[k], top[i], low[i], low[k]))
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        p.add("glow", bm, ID)


# A fita da testa e o capuz, vistos de cima (x, z), da frente para trás, do lado direito.
BROW = ((0.0, -0.1390), (0.0750, -0.1250), (0.1160, -0.0780), (0.1240, 0.0160), (0.1040, 0.1080), (0.0, 0.1560))
COWL = [(0, 1.6520, -0.1360), (0.0780, 1.6520, -0.1220), (0.1300, 1.6480, -0.0720), (0.1420, 1.6420, 0.0220), (0.1200, 1.6380, 0.1240), (0, 1.6240, 0.2280),
        (0, 1.7120, -0.0480), (0.0640, 1.6980, -0.0340), (0.0700, 1.7000, 0.0640), (0, 1.7180, 0.0960)]


def head(p, face_role="face"):
    """A cabeça de robô: a caixa escura, a faixa do ecrã, a fita da testa com a placa de aço, o capuz de chapa por cima,
    as abas dos lados e a máscara por baixo, articulada em dois atuadores."""
    raw = Through(p, HEAD)
    p = Flat(raw)
    gem(p, "dark", ID, both([(0, BAND[0], -0.1280), (0.0700, BAND[0], -0.1150), (0.1100, BAND[0], -0.0710), (0.1160, BAND[0], 0.0100), (0.0960, BAND[0], 0.0960), (0, BAND[0], 0.1200),
                             (0, 1.6500, -0.1260), (0.0700, 1.6500, -0.1130), (0.1080, 1.6500, -0.0700), (0.1140, 1.6500, 0.0100), (0.0940, 1.6500, 0.0960), (0, 1.6500, 0.1300),
                             (0.0400, 1.5000, -0.0700), (0.0720, 1.5000, 0.0000), (0.0560, 1.5000, 0.0700)]), 0.0)
    if face_role == "face":
        preview_face(p)
    screen(raw, face_role)
    for y in BAND:              # o caixilho do ecrã
        for (x0, z0), (x1, z1) in zip(VISOR, VISOR[1:]):
            for s in (-1, 1):
                a, b = Vector((s * x0, y, z0 - 0.0020)), Vector((s * x1, y, z1 - 0.0020))
                box(p, "rubber", frame(a.lerp(b, 0.5), b - a, (0, 1, 0)), (0.0080, (b - a).length + 0.002, 0.0070), 0.0016)
    gem(p, "shell", ID, both(COWL), 0.0030)
    for M in (ID, S):
        # A fita da testa: chapas escuras à volta e, à frente, a placa de aço aparafusada.
        for k, ((x0, z0), (x1, z1)) in enumerate(zip(BROW, BROW[1:])):
            quad = [(x0, 1.6460, z0 + 0.0040), (x1, 1.6460, z1 + 0.0040 * (1 if k < 2 else 0)), (x1, 1.6110, z1), (x0, 1.6110, z0)]
            plate(p, "metal" if k == 0 else "rust", M, quad, MID, 0.0090, 0.0020, 0.0 if k == 0 else 0.0008, 0.0050 if k == 0 else 0.0)
        screws(p, M, [((0.0660, 1.6370, -0.1290), (0.18, 0.1, -1)), ((0.0660, 1.6190, -0.1320), (0.18, 0.1, -1))], 0.0036)
        # As abas do capuz: uma de cada lado, que desce até à máscara, e a da nuca, com as grelhas do ar.
        plate(p, "shell", M, [(0.1400, 1.6420, -0.0200), (0.1380, 1.6400, 0.0700), (0.1500, 1.4900, 0.0640), (0.1520, 1.5040, -0.0240)], MID, 0.0090, 0.0024, 0.0, 0.0)
        plate(p, "shell", M, [(0.1300, 1.6360, 0.0900), (0.0040, 1.6260, 0.1900), (0.0040, 1.4820, 0.1900), (0.1240, 1.4860, 0.1000)], MID, 0.0090, 0.0024, 0.0, 0.0)
        for z in (0.0100, 0.0500):          # os espaçadores que afastam as abas da caixa
            hexa(p, "metal", M @ frame((0.1220, 1.6220, z), X), 0.0050, 0.0400)
        for k in range(3):
            q = Vector((0.0600, 1.5300 + 0.0260 * k, 0.1530))
            box(p, "dark", M @ frame(q, (0.82, 0, -0.56), (0.50, 0.1, 0.86)), (0.0070, 0.0420, 0.0060), 0.0012)
        # O eixo da máscara, sextavado, e o atuador que a segura.
        hexa(p, "metal", M @ frame((0.1380, 1.5640, 0.0060), X), 0.0190, 0.0420)
        hexa(p, "hazard", M @ frame((0.1610, 1.5640, 0.0060), X), 0.0090, 0.0060)
        ram(p, M @ Vector((0.1280, 1.5560, -0.0060)), M @ Vector((0.1100, 1.5300, -0.0720)), 0.0066)
        # A máscara.
        plate(p, "trim", M, [(0, 1.5430, -0.1460), (0.0760, 1.5430, -0.1300), (0.0560, 1.4940, -0.1040), (0, 1.4880, -0.1240)], MID, 0.0140, 0.0030, 0.0, 0.0)
        plate(p, "trim", M, [(0.0760, 1.5430, -0.1300), (0.1150, 1.5430, -0.0820), (0.0880, 1.5040, -0.0560), (0.0560, 1.4940, -0.1040)], MID, 0.0120, 0.0026, 0.0010, 0.0)
        for k in range(3):
            a, b = Vector((0.0220 + 0.0170 * k, 1.5310, -0.1420 + 0.0036 * k)), Vector((0.0300 + 0.0150 * k, 1.5040, -0.1190 + 0.0040 * k))
            box(p, "dark", M @ frame(a.lerp(b, 0.5) + Vector((0.0004, 0, -0.0010)), b - a, (0.22, 0.45, -0.87)), (0.0062, 0.0270, 0.0050), 0.0010)
    gem(p, "dark", ID, both([(0.0500, 1.5020, -0.0900), (0.0760, 1.5100, -0.0400), (0.0500, 1.4860, -0.0500), (0.0560, 1.4860, 0.0400), (0.0700, 1.5100, 0.0500), (0, 1.4860, 0.0560)]), 0.0020)
    flash(p, "shell", facing((0, 1.6285, -0.1420), (0, 0.10, -1)), 0.0150, 0.0070)
    # A antena: um raio de chapa amarela a sair do capuz.
    a = Vector((-0.0660, 1.6860, 0.0600))
    box(p, "dark", T(*a), (0.0240, 0.0300, 0.0200), 0.0040)
    hexa(p, "metal", T(a.x, a.y + 0.0200, a.z), 0.0080, 0.0200)
    bn.prism(p, "hazard", T(a.x - 0.0060, a.y + 0.1000, a.z) @ Matrix.Rotation(math.radians(8), 4, "Z") @ Matrix.Rotation(math.pi, 4, "X"), [(x * 0.0400, y * 0.0820) for x, y in FLASH], 0.0080, 0.0022)


# A crista elétrica: a linha onde nasce, vista de lado (z, y) em medidas do corpo, da testa quase até às costas.
SPINE = ((-0.1160, 1.9680), (-0.0610, 2.0240), (0.0200, 2.0340), (0.1030, 2.0300), (0.1840, 1.9860), (0.2680, 1.9240), (0.3480, 1.8480), (0.4060, 1.7600), (0.4360, 1.6640), (0.4360, 1.5700))
TEETH = 10


def spine(u):
    """Um ponto da linha da crista (`u` de 0 a 1) e, no mesmo sítio, para onde segue e para onde cresce."""
    x = min(0.9999, max(0.0, u)) * (len(SPINE) - 1)
    k = int(x)
    ext = [2 * Vector(SPINE[0]) - Vector(SPINE[1])] + [Vector(q) for q in SPINE] + [2 * Vector(SPINE[-1]) - Vector(SPINE[-2])]
    f = lambda v: bn._catmull(ext[k], ext[k + 1], ext[k + 2], ext[k + 3], v)
    q, d = f(x - k), (f(x - k + 0.02) - f(x - k - 0.02)).normalized()
    return Vector((0, q.y, q.x)), Vector((0, d.y, d.x)), Vector((0, d.x, -d.y))


def crest_blade(p, role, lean, tall, wide, first=0.0):
    """Uma lâmina da crista: dentes de serra a varrer para trás, grossos na raiz e com o fio por fora. `lean` deita-a
    para um lado, para a crista se ver também de frente e de costas."""
    rows = []
    for j in range(TEETH):
        for x, k, sweep in ((0.0, 0.30, 0.0), (0.72, 1.0, 0.62), (0.80, 0.52, 0.20)):
            u = lerp(first, 1.0, (j + x) / TEETH)
            q, d, n = spine(u)
            h = tall * (0.42 + 0.58 * math.sin(math.pi * min(1.0, 0.12 + 0.86 * u)) ** 0.8) * k
            out = n * math.cos(math.radians(lean)) + X * math.sin(math.radians(lean))
            rows.append((q - n * 0.0040, q + out * h + d * h * sweep, wide * (1 - 0.72 * u)))
    q, d, _n = spine(1.0)
    rows.append((q, q + d * 0.0700, wide * 0.10))
    bm = bmesh.new()
    vs = [(bm.verts.new(a - X * w), bm.verts.new(a + X * w), bm.verts.new(b)) for a, b, w in rows]
    for (a0, a1, a2), (b0, b1, b2) in zip(vs, vs[1:]):
        bm.faces.new((a0, b0, b2, a2))
        bm.faces.new((a1, a2, b2, b1))
        bm.faces.new((a0, a1, b1, b0))
    bm.faces.new(vs[0])
    bm.faces.new(vs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


def crest(p):
    """A crista elétrica: uma calha de aço no capuz e uma corrente de elos por trás, de onde saem as lâminas de raio."""
    p = Flat(p)
    steps = 15
    for k in range(steps):
        a, b = spine(k / steps)[0], spine((k + 1) / steps)[0]
        _q, d, n = spine((k + 0.5) / steps)
        big = lerp(1.0, 0.42, k / steps)
        box(p, "metal" if k % 2 else "dark", frame(a.lerp(b, 0.5) - n * 0.0080, d, n), (0.0340 * big, (b - a).length * 0.90, 0.0200 * big), 0.0040 * big)
        if k % 2 == 0 and k < 13:               # os elétrodos
            for s in (-1, 1):
                gem(p, "hazard", frame(a.lerp(b, 0.5) + X * (s * 0.0150 * big) - n * 0.0010, n + X * s * 0.5), [(x * 0.0060 * big, 0, z * 0.0060 * big) for x in (-1, 1) for z in (-1, 1)] + [(0, 0.0240 * big, 0)], 0.0)
    crest_blade(p, "spark", 0.0, 0.1500, 0.0120)
    crest_blade(p, "glow", 0.0, 0.0640, 0.0135)
    for s in (-1, 1):
        crest_blade(p, "spark", s * 34.0, 0.1050, 0.0080, 0.05)


# ======================================================================================
# Ombros e braços
# ======================================================================================
def shoulder(p, side):
    """A ombreira: duas cunhas de chapa sobre o eixo, a de cima com a aresta de fora a varrer para trás."""
    p = Flat(p)
    hexa(p, "metal", frame(Vector((SHOULDER.x * side, SHOULDER.y + 0.0560, SHOULDER.z)), Y), 0.0120, 0.0700)      # o pé que a levanta do eixo
    M = (ID if side > 0 else S) @ T(SHOULDER.x + 0.0120, SHOULDER.y + 0.0100, SHOULDER.z) @ Matrix.Scale(1.52, 4) @ T(-0.1960, -1.3220, -0.0120)
    gem(p, "shell", M, [(0.1620, 1.3660, -0.0540), (0.1600, 1.3720, 0.0640), (0.2060, 1.3860, -0.0340), (0.2080, 1.3840, 0.0700), (0.2500, 1.3480, -0.0560), (0.2820, 1.3480, 0.1040), (0.2480, 1.3200, -0.0560), (0.2720, 1.3160, 0.0880),
                        (0.1640, 1.3460, -0.0540), (0.1620, 1.3460, 0.0640)], 0.0030)
    plate(p, "rust", M, [(0.2520, 1.3260, -0.0480), (0.2780, 1.3240, 0.0900), (0.2860, 1.2580, 0.0820), (0.2640, 1.2460, -0.0200), (0.2600, 1.2680, -0.0420)], (0.15, 1.30, 0.0), 0.0080, 0.0024, 0.0, 0.0)
    for z in (-0.0240, 0.0560):
        box(p, "metal", M @ T(0.2560, 1.3240, z), (0.0160, 0.0240, 0.0160), 0.0030)
    flash(p, "hazard", M @ facing((0.2740, 1.2920, 0.0240), (1, -0.10, -0.12)), 0.0230, 0.0050)
    screws(p, M, [((0.2280, 1.3680, -0.0380), (0.5, 0.8, -0.2)), ((0.2440, 1.3680, 0.0660), (0.5, 0.8, 0.1)), ((0.1840, 1.3780, 0.0560), (-0.2, 1, 0))])


SLEEVE = [ring(-0.0420, 0.0580, 0.0660, 0.0640, 0.0080), ring(-0.1200, 0.0800, 0.0880, 0.0880, 0.0180), ring(-0.2020, 0.1000, 0.1080, 0.1180, 0.0280, 0, (0.026, 0.016, 0.0, -0.018, -0.050))]


def upper_arm(p, side):
    """O braço: dois varões de aço e um atuador entre os blocos das juntas; por fora, a manga do quimono."""
    p = Flat(p)
    ln = 0.2400
    F = stretch(limb(SHOULDER, ELBOW, side), SHOULDER, ELBOW, ln)
    box(p, "dark", sub(F, 0, -0.0100, 0), (0.0520, 0.0700, 0.0640), 0.0080)
    hexa(p, "metal", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0220, 0.0600)
    for w in (-0.0240, 0.0240):
        hexa(p, "metal", sub(F, -0.0040, -ln / 2 - 0.004, w), 0.0084, ln - 0.080)
    ram(p, at(F, 0.0120, -0.0460, 0), at(F, 0.0120, -ln + 0.0440, 0), 0.0116)
    box(p, "dark", sub(F, 0, -ln + 0.0360, 0), (0.0480, 0.0300, 0.0640), 0.0060)
    panels(p, F, SLEEVE, [["shell" if i in (0, 1, 2, 3) else "rust" if i in (4, 7) else None for i in range(8)]] * 2, thick=0.0090, cut=0.0022)
    screws(p, F, [((0.0610, -0.0600, -0.0110), (1, 0, -0.45)), ((0.0590, -0.0600, 0.0260), (1, 0, 0.6)), ((0.1120, -0.1780, -0.0160), (1, 0, -0.45))])
    for v, u in ((-0.0700, 0.0640), (-0.1500, 0.0940)):          # os espaçadores: a manga anda solta
        hexa(p, "metal", sub(F, u / 2 + 0.0060, v, 0, rot=(0, 0, 90)), 0.0056, u - 0.0060)
        hexa(p, "metal", sub(F, 0.0060, v, -u * 0.56, rot=(90, 0, 0)), 0.0050, u * 0.80)


def elbow(p, F):
    p, F = Flat(p), F @ Matrix.Scale(WIDE, 4)
    hexa(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0310, 0.0540)
    for s in (-1, 1):
        hexa(p, "metal", frame(at(F, s * 0.0300, 0, 0), F.to_3x3() @ (X * s)), 0.0240, 0.0100)
        hexa(p, "dark", frame(at(F, s * 0.0360, 0, 0), F.to_3x3() @ (X * s)), 0.0110, 0.0060)


KOTE = [ring(-0.0420, 0.0580, 0.0640, 0.0620, 0.0060, 0, (0, 0, 0.034, 0, 0)), ring(-0.1200, 0.0660, 0.0720, 0.0700, 0.0090, 0, (0, 0, 0.010, 0, 0)), ring(-0.2060, 0.0540, 0.0600, 0.0580, 0.0070, 0, (0.008, 0.0, -0.014, 0, 0.008))]


def left_forearm(p, F):
    """O antebraço: dois anéis de chapa com varões e um atuador entre eles; por fora, o punho de armadura (kote)."""
    p, F = Flat(p), stretch(F, ELBOW, WRIST, 0.2360)
    box(p, "dark", sub(F, 0, -0.0320, 0), (0.0560, 0.0260, 0.0560), 0.0060)
    box(p, "dark", sub(F, 0, -0.2120, 0), (0.0520, 0.0200, 0.0520), 0.0060)
    for w in (-0.0200, 0.0200):
        hexa(p, "metal", sub(F, -0.0100, -0.1220, w), 0.0080, 0.1700)
    ram(p, at(F, 0.0100, -0.0440, 0), at(F, 0.0100, -0.2020, 0), 0.0120)
    cable(p, on(F, (-0.0260, -0.0340, 0.0060), (-0.0340, -0.0800, 0.0120), (-0.0320, -0.1500, 0.0080), (-0.0240, -0.2080, 0.0040)))
    panels(p, F, KOTE, [["shell" if i in (1, 2) else "rust" if i in (0, 3, 7) else None for i in range(8)]] * 2, thick=0.0090, cut=0.0022)
    for v in (-0.0780, -0.1680):
        hexa(p, "metal", sub(F, 0.0400, v, 0, rot=(0, 0, 90)), 0.0056, 0.0500)
        hexa(p, "metal", sub(F, 0.0040, v, -0.0380, rot=(90, 0, 0)), 0.0050, 0.0440)
    screws(p, F, [((0.0690, -0.0980, -0.0120), (1, 0, -0.45)), ((0.0600, -0.1840, -0.0100), (1, 0, -0.45))])
    # A lâmina do punho, ao longo da aresta de fora.
    gem(p, "metal", F, [(0.0620, -0.2060, -0.0040), (0.0620, -0.2060, 0.0080), (0.0860, -0.1300, 0.0000), (0.0860, -0.1300, 0.0080), (0.0660, -0.0400, 0.0000), (0.0660, -0.0400, 0.0080), (0.0780, 0.0360, 0.0120)], 0.0016)


def on(F, *points):
    """Pontos de um referencial em coordenadas do corpo."""
    return [(F @ Vector(q).to_4d()).to_3d() for q in points]


# ---- o antebraço direito: a Besta de Relâmpagos ----
# No referencial do antebraço (u para fora, v para o cotovelo, w para trás; com a arma em frente, w fica para
# baixo). `arm_motion(t)` leva da mão (0) à besta (1).
LN = (ELBOW - WRIST).length
BOW = 1.26                          # a escala da besta e das guardas
PIVOT_V = -LN + 0.0440 * BOW        # o eixo da lâmina do meio
GAP = 0.0420                        # meia folga entre as guardas (à escala da besta)
LIMB_AT = Vector((0.0150, 0.1240, 0.0230))      # a charneira de um braço da besta (u, ao longo, para cima)
LIMB, TIP = 0.1120, 0.1020
LIMB_OPEN, TIP_OPEN = 66.0, 206.0
NOSE = 0.0560                       # quanto o cano avança


def flip(deg):
    """A lâmina do meio a rodar no eixo das guardas (referencial do antebraço)."""
    return about((0, PIVOT_V, 0), Matrix.Rotation(math.radians(deg), 4, "X"))


STOW = flip(180.0).inverted()


def bow_frame(F):
    """O referencial onde se desenha a besta: a frente em +Y a partir do eixo, com o Z para cima, recolhida."""
    return F @ STOW @ T(0, PIVOT_V, 0) @ Matrix.Rotation(math.radians(180), 4, "X") @ Matrix.Scale(BOW, 4)


def forearm(model, side, sfx):
    """À direita, as duas guardas do canivete: chapas de aresta, presas em cima, com o eixo da lâmina à vista."""
    F = limb(ELBOW, WRIST, side)
    raw = model.part("antebraco" + sfx, "antebraco" + sfx)
    elbow(raw, F)
    if side < 0:
        left_forearm(raw, F)
        return
    p, F = Flat(raw), F @ Matrix.Scale(BOW, 4)
    R, pivot = F.to_3x3().normalized(), PIVOT_V / BOW
    box(p, "dark", sub(F, 0, -0.0260, 0), (0.0640, 0.0240, 0.0500), 0.0060)
    for s in (-1, 1):
        m = frame(at(F, s * (GAP + 0.0060), 0, 0), R @ Y, R @ (X * s)) @ Matrix.Scale(BOW, 4)
        rail = [(-0.0220, -0.0140), (-0.0300, -0.0600), (-0.0270, -0.1500), (-0.0150, -0.2100), (0.0060, -0.2320), (0.0200, -0.2060), (0.0290, -0.1500), (0.0320, -0.0700), (0.0360, -0.0040), (0.0500, 0.0360), (0.0180, 0.0080)]
        face = [(-0.0150, -0.0260), (-0.0215, -0.0640), (-0.0190, -0.1460), (0.0010, -0.1580), (0.0200, -0.1460), (0.0235, -0.0740), (0.0250, -0.0200)]
        rail, face = [(-s * x, y) for x, y in rail], [(-s * x, y) for x, y in face]
        bn.prism(p, "rust", m, rail, 0.0090, 0.0024)
        bn.prism(p, "shell", sub(m, 0, 0, 0.0034), face, 0.0100, 0.0022)
        screws(p, m, [((-s * -0.0100, -0.0440, 0.0084), Z), ((-s * 0.0130, -0.1340, 0.0084), Z)])
        ax = frame(at(m, 0, pivot, 0.0040), R @ (X * s)) @ Matrix.Scale(BOW, 4)
        hexa(p, "metal", sub(ax, 0, 0.0030, 0), 0.0180, 0.0100)
        hexa(p, "hazard", sub(ax, 0, 0.0090, 0), 0.0090, 0.0050)
    for w in (-0.0200, 0.0200):
        hexa(p, "metal", sub(F, 0, -0.0360, w, rot=(0, 0, 90)), 0.0054, GAP * 2)


def crossbow(model, side, sfx):
    """As peças que se mexem: a lâmina do meio com a coronha, os braços, as pontas, o cano, a seta e a corda."""
    if side < 0:
        return
    F = limb(ELBOW, WRIST, side)
    part = lambda name: Flat(model.part(name + sfx, "antebraco" + sfx))
    B = bow_frame(F)
    p = part("lamina")
    hexa(p, "dark", sub(B, rot=(0, 0, 90)), 0.0180, 2 * GAP - 0.0030)
    hexa(p, "metal", sub(B, rot=(0, 0, 90)), 0.0200, 0.0200)
    box(p, "dark", sub(B, 0, -0.0240, 0), (0.0360, 0.0260, 0.0360), 0.0060)            # o punho, onde a mão assenta
    box(p, "dark", sub(B, 0, 0.0660, 0), (0.0420, 0.1180, 0.0260), 0.0060)
    box(p, "rust", sub(B, 0, 0.0640, -0.0110), (0.0480, 0.1080, 0.0150), 0.0050)
    for k in range(3):
        box(p, "metal", sub(B, 0, 0.0360 + 0.0260 * k, -0.0186), (0.0220, 0.0070, 0.0030), 0.0008)
    box(p, "metal", sub(B, 0, 0.0660, 0.0140), (0.0100, 0.1160, 0.0060), 0.0016)        # a calha da seta
    for s in (-1, 1):
        hexa(p, "metal", sub(B, s * LIMB_AT.x, LIMB_AT.y, 0.0190, rot=(90, 0, 0)), 0.0110, 0.0160)
        hexa(p, "dark", sub(B, s * LIMB_AT.x, LIMB_AT.y, 0.0300, rot=(90, 0, 0)), 0.0060, 0.0020)
    for i, s in enumerate((1, -1)):
        arm_blade(part(f"arco{i}"), B, s)
        tip_blade(part(f"ponta{i}"), B, s)
    nose(part("cano"), B)
    arrow(part("seta"), B)
    string(part("corda"), B)


def arm_blade(p, B, s):
    """Um braço da besta, recolhido para trás ao longo da coronha."""
    q = sub(B, s * LIMB_AT.x, LIMB_AT.y, LIMB_AT.z)
    poly = [(0.0120, 0.0080), (0.0145, -0.0300), (0.0130, -0.0760), (0.0090, -LIMB - 0.0080), (-0.0080, -LIMB - 0.0080), (-0.0110, -0.0700), (-0.0110, 0.0080)]
    poly = [(s * x, y) for x, y in poly]
    bn.prism(p, "metal", q, poly if s > 0 else poly[::-1], 0.0070, 0.0022)
    face = [(0.0080, -0.0100), (0.0100, -0.0320), (0.0085, -0.0740), (0.0050, -0.0980), (-0.0040, -0.0960), (-0.0060, -0.0140)]
    face = [(s * x, y) for x, y in face]
    bn.prism(p, "shell", sub(q, 0, 0, 0.0020), face if s > 0 else face[::-1], 0.0060, 0.0012)
    hexa(p, "dark", sub(q, 0, -LIMB, 0.0, rot=(90, 0, 0)), 0.0084, 0.0130)


def tip_blade(p, B, s):
    """A ponta que se desdobra, com o isolador de onde salta a corda."""
    q = sub(B, s * LIMB_AT.x, LIMB_AT.y - LIMB, LIMB_AT.z - 0.0064)
    poly = [(0.0120, -0.0070), (0.0140, 0.0260), (0.0100, 0.0640), (0.0030, TIP), (-0.0050, TIP - 0.0060), (-0.0100, 0.0560), (-0.0100, -0.0070)]
    poly = [(s * x, y) for x, y in poly]
    bn.prism(p, "metal", q, poly[::-1] if s > 0 else poly, 0.0056, 0.0018)
    gem(p, "hazard", sub(q, -s * 0.0010, TIP - 0.0010, 0), [(x * 0.0070, y, z * 0.0070) for x in (-1, 1) for z in (-1, 1) for y in (-0.006, 0.005)], 0.0014)


def nose(p, B):
    """O cano: sextavado, com três chapas de aço e a boca acesa."""
    m = sub(B, 0, 0.1160, 0.0010)
    hexa(p, "metal", sub(m, 0, -0.0220, 0), 0.0112, 0.0960)
    for k, (y, r_) in enumerate(((0.0040, 0.0200), (0.0140, 0.0184), (0.0230, 0.0168))):
        hexa(p, "dark" if k != 1 else "hazard", sub(m, 0, y, 0), r_, 0.0070)
    hexa(p, "glow", sub(m, 0, 0.0272, 0), 0.0080, 0.0030)


def arrow(p, B):
    """A seta de luz, na calha."""
    m = sub(B, 0, 0, 0.0250)
    zigzag(p, "glow", [at(m, x, y, 0) for x, y in ((0.0, 0.0050), (0.0050, 0.0300), (-0.0050, 0.0480), (0.0040, 0.0760), (-0.0040, 0.0960), (0.0, 0.1360))], 0.0032)
    bn.prism(p, "glow", m, [(-0.0100, 0.1320), (0.0100, 0.1320), (0.0, 0.1700)], 0.0050, 0.0008)


def limb_turn(s, opened, unfolded):
    """Onde ficam o braço e a ponta do lado `s`, no referencial da besta."""
    a = about((s * LIMB_AT.x, LIMB_AT.y, 0), Matrix.Rotation(math.radians(s * LIMB_OPEN * opened), 4, "Z"))
    b = a @ about((s * LIMB_AT.x, LIMB_AT.y - LIMB, 0), Matrix.Rotation(math.radians(-s * TIP_OPEN * unfolded), 4, "Z"))
    return a, b


def string(p, B):
    """A corda: um arco elétrico da ponta de cada braço até à noz, atrás da seta."""
    nock = Vector((0, 0.0040, 0.0250))
    for s in (-1, 1):
        _a, b = limb_turn(s, 1.0, 1.0)
        tip = b @ Vector((s * LIMB_AT.x - s * 0.0010, LIMB_AT.y - LIMB + TIP + 0.0040, LIMB_AT.z - 0.0064))
        side = (tip - nock).normalized().cross(Z)
        pts = [nock.lerp(tip, k / 6) + side * (0.0050 * (1 if k % 2 else -1) if 0 < k < 6 else 0.0) for k in range(7)]
        zigzag(p, "glow", [at(B, *q) for q in pts], 0.0030)


# ---- as mãos ----
PRONATION = 24.0


def hand_frame(side, pronation=PRONATION):
    return limb(WRIST, WRIST - (ELBOW - WRIST), side) @ Matrix.Rotation(math.radians(pronation), 4, "Y") @ Matrix.Scale(HAND, 4)


def hand_rest(side, pose="solta"):
    return bt.hand_shape(hand_frame(side), bt.POSES[pose])


def phalanx(p, m, length, width, height, last):
    """Um dedo de robô: o pino de aço, o corpo de aresta viva e a chapa nas costas."""
    hexa(p, "metal", sub(m, rot=(90, 0, 0)), height * 0.40, width * 1.06)
    c = sub(m, 0, -length / 2, 0)
    box(p, "dark", c, (height * 0.90, length * 0.88, width * 0.90), 0.0040)
    if not last:
        box(p, "metal", sub(c, height * 0.36, 0.0, 0), (height * 0.34, length * 0.56, width * 0.66), 0.0016)


def hand(model, side, sfx, pose="solta"):
    """A mão: escura, de arestas vivas, com a chapa do quimono nas costas."""
    bone = "mao" + sfx
    rest = hand_rest(side, pose)
    H = rest["palma"]
    p = Flat(model.part("palma" + sfx, bone))
    hexa(p, "metal", sub(H, 0, 0.0020, 0), 0.0190, 0.0340)
    hexa(p, "dark", sub(H, 0, -0.0090, 0), 0.0240, 0.0090)
    palm = sub(H, 0, -0.056, 0)
    box(p, "dark", palm, (0.0320, 0.0740, 0.0800), 0.0090)
    bn.prism(p, "rust", palm @ T(0.0170, 0, 0) @ Matrix.Rotation(math.radians(90), 4, "Y"), [(-0.0330, 0.0180), (-0.0200, 0.0320), (0.0200, 0.0320), (0.0330, 0.0180), (0.0330, -0.0240), (-0.0330, -0.0240)], 0.0080, 0.0022)
    for i, lengths in enumerate(br.DIGITS):
        for k, length in enumerate(lengths):
            phalanx(Flat(model.part(f"dedo{i}{k}{sfx}", bone)), rest[f"dedo{i}{k}"], length, 0.0180, 0.0176, k == 2)
    p = Flat(model.part("polegar0" + sfx, bone))
    box(p, "dark", sub(rest["polegar0"], 0, -0.015, 0), (0.0186, 0.034, 0.0206), 0.0050)
    for k, length in enumerate(br.THUMB):
        phalanx(Flat(model.part(f"polegar{k + 1}{sfx}", bone)), rest[f"polegar{k + 1}"], length, 0.0192, 0.0182, k == 1)


# Os instantes da transformação (0 = mão, 1 = besta).
FIST_AT, FLIP_AT = (0.0, 0.14), (0.16, 0.46)
LIMBS_AT, TIPS_AT, NOSE_AT = (0.46, 0.68), (0.58, 0.80), (0.66, 0.86)
SPARK_AT = 0.86                     # quando saltam a seta e a corda
SHOW = {"seta": SPARK_AT, "corda": SPARK_AT}


def arm_motion(t, side=1, pose="solta", fire=0.0):
    """A transformação do braço direito: {peça: deslocação}, em coordenadas do corpo em repouso."""
    F = limb(ELBOW, WRIST, side)
    Fi = F.inverted()
    fist = ease(t, *FIST_AT)
    turn = flip(180.0 * ease(t, *FLIP_AT, 0.10))
    B = bow_frame(F)
    Bi = B.inverted()
    M = F @ turn @ Fi               # tudo o que vai na lâmina
    out = {"lamina": M}
    for i, s in enumerate((1, -1)):
        a, b = limb_turn(s, ease(t, *LIMBS_AT, 0.08) - 0.10 * fire, ease(t, *TIPS_AT, 0.08))
        out[f"arco{i}"], out[f"ponta{i}"] = M @ B @ a @ Bi, M @ B @ b @ Bi
    out["cano"] = M @ B @ T(0, NOSE * ease(t, *NOSE_AT) - 0.016 * fire, 0) @ Bi
    out["seta"], out["corda"] = M, M
    H = F @ turn @ T(0, -LN, 0) @ Matrix.Rotation(math.radians(lerp(PRONATION, 0.0, fist)), 4, "Y") @ Matrix.Scale(HAND, 4)
    now, rest = bt.hand_shape(H, bt.mix_pose(pose, "punho", fist)), hand_rest(side)
    for name in rest:
        out[name] = now[name] @ rest[name].inverted()
    return out



# ======================================================================================
# Pernas
# ======================================================================================
def fan(p, F):
    """A anca: o leque de guerra, cinco varetas largas a abrir do eixo, por fora das calças, inclinado para as deixar cair."""
    lean = F @ T(0.0660, 0, 0) @ Matrix.Rotation(math.radians(19), 4, "Z")
    for k in range(5):
        m = lean @ T(0.0034 * (2 - abs(k - 2)), 0, 0) @ Matrix.Rotation(math.radians(-24 * (k - 2)), 4, "X") @ Matrix.Rotation(math.radians(90), 4, "Y")
        bn.prism(p, "rust", m, [(-0.0100, 0.0120), (0.0100, 0.0120), (0.0340, -0.1300), (0.0070, -0.1700), (-0.0340, -0.1300)], 0.0056, 0.0018)
        bn.prism(p, "metal", m @ T(0.0010, 0, 0.0030), [(-0.0036, 0.0060), (0.0036, 0.0060), (0.0060, -0.1300), (0.0010, -0.1420), (-0.0060, -0.1300)], 0.0040, 0.0010)
    ax = frame(at(F, 0.0720, 0, 0), F.to_3x3() @ X) @ Matrix.Scale(WIDE, 4)
    hexa(p, "dark", ax, 0.0290, 0.0120)
    hexa(p, "metal", sub(ax, 0, 0.0070, 0), 0.0220, 0.0080)
    hexa(p, "hazard", sub(ax, 0, 0.0120, 0), 0.0100, 0.0050)


HAKAMA = [ring(-0.0560, 0.0640, 0.0760, 0.0660, 0.0040, 0, (0.020, 0.0, 0, 0, 0)), ring(-0.1900, 0.0860, 0.1060, 0.0900, 0.0120), ring(-0.3380, 0.1020, 0.1260, 0.1080, 0.0180, 0, (-0.026, -0.006, 0.014, -0.004, -0.030))]


def thigh(p, side):
    """A coxa: a viga e o atuador à vista por trás e por dentro; à frente e por fora, as chapas largas das calças."""
    p, ln = Flat(p), 0.3900
    F = stretch(limb(HIP, KNEE, side), HIP, KNEE, ln)
    hexa(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0360, 0.0900)
    fan(p, F)
    box(p, "dark", sub(F, 0, -0.0520, 0), (0.0600, 0.0500, 0.0640), 0.0080)
    bn.loft(p, "dark", F, [(-0.0700, -0.0240, 0.0240, -0.0280, 0.0280), (-0.3260, -0.0200, 0.0200, -0.0240, 0.0240)], 0.0060)
    for u in (-0.0268, 0.0268):
        box(p, "metal", sub(F, u, -0.2000, 0.0), (0.0060, 0.2200, 0.0160), 0.0014)
    ram(p, at(F, 0, -0.0600, 0.0420), at(F, 0, -0.3300, 0.0400), 0.0136)
    cable(p, on(F, (-0.0280, -0.0600, 0.0200), (-0.0400, -0.1200, 0.0260), (-0.0380, -0.2400, 0.0220), (-0.0260, -0.3200, 0.0160)))
    rows = [["shell" if i in (0, 7, 1) else "rust" if i in (2, 6, 3) else None for i in range(8)]] * 2
    panels(p, F, HAKAMA, rows, thick=0.0100, cut=0.0024)
    for v, r_ in ((-0.1200, 0.0800), (-0.2700, 0.1020)):          # os espaçadores: as calças andam soltas
        hexa(p, "metal", sub(F, 0, v, -0.0200 - r_ * 0.42, rot=(90, 0, 0)), 0.0070, r_ * 0.90)
        hexa(p, "metal", sub(F, 0.0140 + r_ * 0.40, v, 0.0, rot=(0, 0, 90)), 0.0070, r_ * 0.90)
        hexa(p, "metal", sub(F, -0.0140 - r_ * 0.26, v, 0.0, rot=(0, 0, 90)), 0.0060, r_ * 0.60)
    a, b = HAKAMA[0], HAKAMA[2]
    screws(p, F, [(a[1].lerp(b[1], t) + (a[2] - a[1]) * 0.12, (0.75, 0, -0.65)) for t in (0.08, 0.90)] + [(a[1].lerp(b[1], t) + (a[2] - a[1]) * 0.86, (0.95, 0, -0.3)) for t in (0.08, 0.90)])
    for u in (-0.0320, 0.0320):                     # o garfo do joelho
        box(p, "dark", sub(F, u, -ln + 0.0240, 0), (0.0120, 0.0880, 0.0540), 0.0040)


KYAHAN = [ring(-0.0560, 0.0800, 0.1020, 0.0840, 0, 0, (0.052, 0.010, -0.012, 0, 0)), ring(-0.1500, 0.0740, 0.0960, 0.0780), ring(-0.3020, 0.0500, 0.0660, 0.0540, 0, 0, (-0.034, -0.010, 0.016, 0, 0))]


def shin(p, side):
    """A canela: o eixo sextavado do joelho com a chapa em bico, a caneleira de aresta à frente e, atrás, a viga, o
    atuador da barriga da perna e o cabo."""
    p, ln = Flat(p), 0.3750
    real = limb(KNEE, ANKLE, side)
    F = stretch(real, KNEE, ANKLE, ln)
    K = real @ Matrix.Scale(WIDE, 4)                                              # o joelho e o tornozelo, sem esticar
    A = real @ T(0, -(KNEE - ANKLE).length, 0) @ Matrix.Scale(WIDE, 4)
    R = real.to_3x3()
    hexa(p, "dark", sub(K, 0, 0, 0, rot=(0, 0, 90)), 0.0360, 0.0520)
    for s in (-1, 1):
        f = frame(at(K, s * 0.0420, 0, 0), R @ (X * s)) @ Matrix.Scale(WIDE, 4)
        hexa(p, "metal", f, 0.0280, 0.0080)
        hexa(p, "dark", sub(f, 0, 0.0050, 0), 0.0120, 0.0050)
    gem(p, "metal", K, [(0, 0.0680, -0.0580), (-0.0310, 0.0160, -0.0420), (0.0310, 0.0160, -0.0420), (-0.0250, -0.0360, -0.0420), (0.0250, -0.0360, -0.0420), (0, 0.0080, -0.0640), (0, -0.0460, -0.0540), (0, 0.0300, -0.0380), (0, -0.0300, -0.0340)], 0.0022)
    box(p, "dark", sub(K, 0, -0.0500, 0), (0.0500, 0.0440, 0.0580), 0.0070)
    bn.loft(p, "dark", F, [(-0.0600, -0.0210, 0.0210, -0.0260, 0.0220), (-0.2900, -0.0160, 0.0160, -0.0180, 0.0160)], 0.0050)
    ram(p, at(F, 0, -0.0480, 0.0420), at(F, 0, -0.2900, 0.0320), 0.0160)
    for u in (-0.0220, 0.0220):
        box(p, "metal", sub(F, u, -0.1700, 0.0), (0.0060, 0.1900, 0.0140), 0.0014)
    cable(p, on(F, (-0.0220, -0.0600, 0.0220), (-0.0340, -0.1100, 0.0280), (-0.0320, -0.2000, 0.0240), (-0.0180, -0.2800, 0.0180)), 0.0044)
    rows = [["shell" if i in (0, 7) else "rust" if i in (1, 6, 2, 5) else None for i in range(8)]] * 2
    panels(p, F, KYAHAN, rows, thick=0.0100, cut=0.0024)
    for v, r_ in ((-0.1100, 0.0780), (-0.2500, 0.0580)):          # os espaçadores
        hexa(p, "metal", sub(F, 0, v, -0.0200 - r_ * 0.40, rot=(90, 0, 0)), 0.0060, r_ * 0.90)
        for s in (-1, 1):
            hexa(p, "metal", sub(F, s * (0.0140 + r_ * 0.36), v, 0.0, rot=(0, 0, 90)), 0.0056, r_ * 0.76)
    for v in (-0.0920, -0.2160):                    # as duas cintas que atam a caneleira
        rings = [level(KYAHAN, v - 0.0070, 0.0040), level(KYAHAN, v + 0.0070, 0.0040)]
        panels(p, F, rings, ("dark",), thick=0.0050, cut=0.0012, gap=0.0)
        q = middle([rings[0][2], rings[1][2]])
        box(p, "hazard", sub(F, q.x + 0.0010, v, q.z), (0.0080, 0.0160, 0.0200), 0.0016)
    # O tornozelo, como no BIT: a coluna de aço entre dois atuadores.
    box(p, "metal", sub(A, 0, 0.0640, 0), (0.0260, 0.1200, 0.0260), 0.0040)
    for v in (0.0440, 0.0760):
        box(p, "dark", sub(A, 0, v, 0), (0.0320, 0.0060, 0.0320), 0.0016)
    for u in (-0.0250, 0.0250):
        ram(p, at(A, u, 0.1240, -0.0020), at(A, u, 0.0060, -0.0140), 0.0086)


G = -0.1060                     # o chão, nas medidas do desenho do pé
SOLE_V = G + 0.0200
HINGE = (G + 0.0300, -0.0960)
FOOT = (WIDE, ANKLE.y / 0.1060, 1.24)
TOE_HINGE = (HINGE[0] * FOOT[1], HINGE[1] * FOOT[2])


def foot_frame(side):
    return bn.foot_frame(side, LEG) @ Matrix.Diagonal((*FOOT, 1))


def slab(p, role, F, outline, v0, v1, cut=0.0030):
    """Uma sola: o contorno (u, w) entre duas alturas."""
    bn.prism(p, role, F @ T(0, (v0 + v1) / 2, 0) @ Matrix.Rotation(math.radians(90), 4, "X"), outline, v1 - v0, cut)


def foot(p, side):
    """O pé tabi, de blocos: o calcanhar, o peito do pé em cunha com a chapa por cima e a charneira dos dedos."""
    p = Flat(p)
    F = foot_frame(side)
    hv, hw = HINGE
    slab(p, "dark", F, [(-0.0320, 0.0860), (0.0320, 0.0860), (0.0400, 0.0400), (0.0480, hw + 0.004), (-0.0480, hw + 0.004), (-0.0400, 0.0400)], G, SOLE_V)
    gem(p, "rust", F, [(-0.0300, SOLE_V, 0.0800), (0.0300, SOLE_V, 0.0800), (-0.0360, SOLE_V, 0.0280), (0.0360, SOLE_V, 0.0280), (-0.0260, G + 0.0700, 0.0700), (0.0260, G + 0.0700, 0.0700), (-0.0300, G + 0.0800, 0.0300), (0.0300, G + 0.0800, 0.0300)], 0.0030)
    gem(p, "dark", F, [(-0.0420, SOLE_V, hw + 0.004), (0.0420, SOLE_V, hw + 0.004), (-0.0340, SOLE_V, 0.0240), (0.0340, SOLE_V, 0.0240), (-0.0260, G + 0.0860, -0.0060), (0.0260, G + 0.0860, -0.0060), (-0.0300, G + 0.0420, hw + 0.006), (0.0300, G + 0.0420, hw + 0.006), (-0.0260, G + 0.0800, 0.0240), (0.0260, G + 0.0800, 0.0240)], 0.0030)
    inside = Vector((0, G, -0.0300))
    for s in (-1, 1):           # a chapa do peito do pé, em aresta
        plate(p, "shell", F, [(0, G + 0.0960, -0.0180), (s * 0.0300, G + 0.0840, -0.0140), (s * 0.0400, G + 0.0440, hw + 0.008), (0, G + 0.0560, hw + 0.006)], inside, 0.0080, 0.0022, 0.0, 0.0030)
        hexa(p, "metal", frame(at(F, s * 0.0340, 0, 0), F.to_3x3() @ (X * s)), 0.0250, 0.0100)
    hexa(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0240, 0.0640)


TOES = (        # (contorno da sola, blocos): o dedo grande, do lado de dentro, e os outros juntos
    ([(-0.0480, -0.0990), (-0.0060, -0.0990), (-0.0120, -0.1900), (-0.0250, -0.2220), (-0.0380, -0.2120), (-0.0480, -0.1700)],
     [(-0.0460, SOLE_V, -0.0990), (-0.0080, SOLE_V, -0.0990), (-0.0400, G + 0.0470, -0.0990), (-0.0110, G + 0.0510, -0.0990), (-0.0140, SOLE_V, -0.1880), (-0.0260, SOLE_V, -0.2160), (-0.0360, SOLE_V, -0.2080), (-0.0460, SOLE_V, -0.1700), (-0.0180, G + 0.0360, -0.1720), (-0.0360, G + 0.0340, -0.1700)]),
    ([(0.0020, -0.0990), (0.0480, -0.0990), (0.0500, -0.1500), (0.0400, -0.1860), (0.0240, -0.2020), (0.0080, -0.1820)],
     [(0.0030, SOLE_V, -0.0990), (0.0460, SOLE_V, -0.0990), (0.0070, G + 0.0510, -0.0990), (0.0400, G + 0.0440, -0.0990), (0.0480, SOLE_V, -0.1500), (0.0380, SOLE_V, -0.1820), (0.0240, SOLE_V, -0.1970), (0.0100, SOLE_V, -0.1800), (0.0140, G + 0.0360, -0.1600), (0.0360, G + 0.0320, -0.1500)]),
)


def toe(p, side):
    p = Flat(p)
    F = foot_frame(side)
    hv, hw = HINGE
    for outline, block in TOES:
        slab(p, "dark", F, outline, G, SOLE_V)
        gem(p, "shell", F, block, 0.0030)
    hexa(p, "metal", sub(F, 0, hv, hw, rot=(0, 0, 90)), 0.0070, 0.0900)


# ======================================================================================
# O modelo inteiro
# ======================================================================================
def build_body(model, face_role="face"):
    head(model.part("cabeca", "cabeca"), face_role)
    crest(model.part("crista", "cabeca"))
    neck(model.part("pescoco", "pescoco"))
    scarf(model.part("lenco", "peito"))
    torso(model.part("peito", "peito"))
    back(model.part("costas", "peito"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        for k in range(len(DRUMS)):
            drum(Flat(model.part(f"tambor{k}{sfx}", "peito")), drum_frame(k, side))
    thunder(model.part("trovoada", "peito"))
    waist(model.part("cintura", "bacia"))
    pelvis(model.part("bacia", "bacia"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model, side, sfx)
        crossbow(model, side, sfx)
        hand(model, side, sfx)
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)


def bones():
    out = [
        ("bacia", None, Vector((0, HIP.y, -0.0200)), Vector((0, 1.2900, -0.0120))),
        ("peito", "bacia", Vector((0, 1.2900, -0.0120)), Vector((0, 1.6760, 0.0))),
        ("pescoco", "peito", Vector((0, 1.6760, 0.0)), Vector((0, 1.7720, -0.0060))),
        ("cabeca", "pescoco", Vector((0, 1.7720, -0.0060)), Vector((0, 1.9900, 0.0))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = bn.foot_frame(side, LEG)
        hinge = at(fm, 0, *TOE_HINGE)
        out += [("braco" + sfx, "peito", sh, el), ("antebraco" + sfx, "braco" + sfx, el, wr),
                ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.14),
                ("coxa" + sfx, "bacia", hp, kn), ("canela" + sfx, "coxa" + sfx, kn, an),
                ("pe" + sfx, "canela" + sfx, an, hinge), ("dedos" + sfx, "pe" + sfx, hinge, at(fm, 0, TOE_HINGE[0] - 0.01, -0.250))]
    return out


def acao(outdir):
    """Um render em corrida, com a besta apontada."""
    out = cena.folder(outdir)
    objs, arm, _mats = cena.scene(sys.modules[__name__])
    br.apply_motion(objs, arm_motion(1.0), ".R")
    cena.reveal(sys.modules[__name__], objs, 1.0)
    drop = Vector((0, -0.1700, -0.0200))
    rots = {"bacia": [((1, 0, 0), -16)], "peito": [((1, 0, 0), -12), ((0, 1, 0), 16)], "cabeca": [((1, 0, 0), 20), ((0, 1, 0), -14)]}
    posed = bn.pose(arm, rots, offset=drop)
    aims = {}
    for side, sfx, ankle, pole, sole_ in ((-1, ".L", Vector((-0.150, 0.1420, -0.4400)), Vector((-0.2, 0.2, -1)), Vector((0, -0.40, -1))),
                                          (1, ".R", Vector((0.160, 0.2700, 0.5600)), Vector((0.2, -0.2, -1)), Vector((0.1, -1.0, -0.62)))):
        hip = bn.b2g(posed["coxa" + sfx].translation)
        knee = bn.two_bone(hip, ankle, (HIP - KNEE).length, (KNEE - ANKLE).length, pole)
        aims["coxa" + sfx], aims["canela" + sfx] = knee - hip, ankle - knee
        aims["pe" + sfx], aims["dedos" + sfx] = sole_, Vector((0, 0, -1))
    aims["braco.R"], aims["antebraco.R"] = Vector((0.42, -0.62, -0.62)), Vector((-0.10, 0.10, -1.0))
    aims["braco.L"], aims["antebraco.L"] = Vector((-0.52, -0.50, 0.66)), Vector((-0.24, -0.10, 0.96))
    aims["mao.L"] = Vector((-0.20, -0.20, 0.95))
    bn.pose(arm, rots, aims, offset=drop)
    cam = br.stage(1300, 1200)
    bn.aim(cam, (0.0, 0.9800, 0.0200), (0.66, 0.26, -0.72), dist=6.9)
    bn.shot(out / "acao.png")


COMMANDS = {"acao": acao}
ARM_LOOK = 1.00                 # o meio da imagem de `braco`
ARM_PIECES = ("antebraco", "lamina", "arco", "ponta", "cano", "seta", "corda", "palma", "dedo", "polegar")
CLOSE_UPS = (
    ("cara", (0.0, 1.860, -0.04), (-0.36, 0.05, -0.93), 2.10), ("frente", (0.0, 1.860, -0.04), (0.0, 0.02, -1.0), 2.10),
    ("nuca", (0.0, 1.760, 0.14), (0.72, 0.16, 0.68), 3.10), ("perfil", (0.0, 1.760, 0.10), (-1.0, 0.03, -0.06), 3.10), ("peito", (0.0, 1.500, 0.0), (-0.30, 0.10, -0.94), 2.60),
    ("ancas", (0.0, 1.120, 0.0), (-0.66, 0.06, -0.76), 2.30), ("costas", (0.0, 1.500, 0.10), (0.50, 0.18, 0.85), 3.30),
    ("maod", (0.330, 1.080, -0.02), (0.44, 0.05, -0.90), 2.10), ("maoe", (-0.330, 1.080, -0.02), (-0.80, 0.06, -0.60), 2.10), ("perna", (-0.176, 0.420, 0.0), (-0.70, 0.08, -0.72), 3.00),
)

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
