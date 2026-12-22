"""BIT novo: o modelo feito peça a peça a partir da ficha de personagem (docs/modelos/bit_novo/ficha.jpg).

    python3 tools/blender/bit_novo.py vistas <prefixo>      # frente, lado esquerdo e costas, ortográficas
                                                             # a 250 px/m, para sobrepor à ficha
    python3 tools/blender/bit_novo.py blend <saída.blend>   # o modelo com esqueleto, poses e a mota
    python3 tools/blender/bit_novo.py folha <pasta>         # as imagens da folha, no estilo da ficha
    python3 tools/blender/bit_novo.py estudio <pasta>       # renders de estúdio (Cycles)
    python3 tools/blender/bit_novo.py perto <pasta> [nomes] # grandes planos dos fios, ligações e
                                                             # anilhas (PERTO_PX: lado da imagem)

Escala: o topo da cabeça a 2,0 m, como o BIT do jogo. A ficha mede 885 px do chão ao topo da
cabeça na vista de frente, ou seja, 1 px = 2,26 mm; as funções fy/fx/sz/bx passam os píxeis da
ficha a metros.

Coordenadas do Godot, como no kit: Y para cima, frente em -Z, direita do robô em +X. O Blender
recebe-as pela conversão do kit (robot_kit.CONVERT), por isso o robô olha para +Y no Blender.
Do lado direito do robô (+X) fica a câmara redonda da cabeça; do esquerdo, as fendas, a antena e
o «01» do peito.

As peças vivem no referencial do osso que as leva (anca, joelho, tornozelo, ombro, cotovelo,
pulso): o esqueleto do .blend dobra o robô sem desfazer nada. Os membros são desenhados do lado
direito e espelhados para o esquerdo.
"""
import math
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import robot_kit as rk  # noqa: E402
from mech_kit import at, frame, lathe, mbox, mring, mtube, rod, sub  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]

# ======================================================================================
# Medidas tiradas da ficha
# ======================================================================================
K = 2.0 / 885.0     # metros por píxel da ficha


def fy(y):
    """Altura de uma linha da ficha (o chão está na linha 1000)."""
    return (1000.0 - y) * K


def fx(x):
    """X do robô a partir da vista de frente: a direita do robô fica à esquerda de quem vê."""
    return (236.0 - x) * K


def sz(x):
    """Z do robô a partir da vista de lado (lado esquerdo, a frente à esquerda de quem vê)."""
    return (x - 640.0) * K


def bx(x):
    """X do robô a partir da vista de costas."""
    return (x - 1015.5) * K


PALETTE = {
    "shell": "efe5d4",    # creme da carcaça
    "trim": "9fd3c5",     # menta das faixas, do tampo e das joelheiras
    "dark": "2a2d33",     # grafite da estrutura
    "metal": "a9afb6",    # aço das hastes, pistões e tampas
    "rubber": "232528",   # o fole da cintura e as solas
    "screen": "0e1418",   # o vidro do ecrã e a lente
    "glow": "8ff8ea",     # olhos, anel do peito e luzes
    "label": "1b1d21",    # o «01» em stencil
}

# Juntas do lado direito, na pose da ficha (braços e pernas ligeiramente abertos).
SHOULDER = Vector((0.255, 1.60, 0.017))
ELBOW = Vector((0.295, 1.345, 0.034))
WRIST = Vector((0.346, 1.04, -0.005))
HIP = Vector((0.14, 1.12, -0.02))
KNEE = Vector((0.166, 0.695, 0.025))
ANKLE = Vector((0.198, 0.14, 0.056))
TOE_OUT = 14.0      # graus: as pontas dos pés viradas para fora
PRONATION = 45.0    # graus: as mãos rodadas, com a palma meio virada para trás
HAND_SCALE = 1.15
GROUND_V = -0.14    # o chão no referencial do pé: o tornozelo fica a 0,14 m do chão
# O papel das lentes e dos miolos de vidro escuro. No jogo, "screen" é só o ecrã da cara (o
# shader desenha-lhe os olhos), por isso a versão do jogo troca-o (bit_novo_jogo.py).
GLASS = "screen"
# As juntas de cada membro: as da ficha; a versão do jogo passa as suas (pernas direitas no
# espaço da perna, braço do canhão com o antebraço em frente).
SHEET_ARM = {"shoulder": SHOULDER, "elbow": ELBOW, "wrist": WRIST}
SHEET_LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}
HEAD_CX = -0.01     # a cabeça está 1 cm para o lado esquerdo (vê-se na frente e nas costas)

S = Matrix.Diagonal((-1.0, 1.0, 1.0, 1.0))   # espelho: lado direito -> lado esquerdo


def T(x, y, z):
    return Matrix.Translation((x, y, z))


def mirror(v, side):
    return Vector((v.x * side, v.y, v.z))


def limb(joint, child, side):
    """Referencial de um segmento: origem na junta, Y a subir pelo membro (do filho para a
    junta), Z para trás e X para fora; do lado esquerdo, espelhado."""
    m = frame(mirror(joint, side), mirror(joint, side) - mirror(child, side), (0, 0, 1))
    return m @ S if side < 0 else m


# ======================================================================================
# Primitivas
# ======================================================================================
def hull(p, role, m, points):
    """Invólucro convexo dos pontos (no referencial `m`), com as faces planas juntas."""
    bm = bmesh.new()
    for q in points:
        bm.verts.new(Vector(q))
    res = bmesh.ops.convex_hull(bm, input=list(bm.verts))
    junk = list({id(g): g for g in res["geom_interior"] + res["geom_unused"]
                 if isinstance(g, bmesh.types.BMVert) and g.is_valid}.values())
    if junk:
        bmesh.ops.delete(bm, geom=junk, context="VERTS")
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(0.6), verts=list(bm.verts), edges=list(bm.edges))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, m)


def chbox(p, role, m, size, cut=0.01, taper=(1.0, 1.0)):
    """Caixa de arestas chanfradas (invólucro de três caixas). `cut` é um valor ou
    (x-, x+, y-, y+, z-, z+): o chanfro de cada face; `taper` = (kx, kz) encolhe o topo (+Y)."""
    a, b, c = (s / 2 for s in size)
    xn, xp, yn, yp, zn, zp = (cut,) * 6 if isinstance(cut, (int, float)) else cut
    pts = []
    for (x0, x1), (y0, y1), (z0, z1) in (((-a, a), (-b + yn, b - yp), (-c + zn, c - zp)),
                                         ((-a + xn, a - xp), (-b, b), (-c + zn, c - zp)),
                                         ((-a + xn, a - xp), (-b + yn, b - yp), (-c, c))):
        for x in (x0, x1):
            for y in (y0, y1):
                for z in (z0, z1):
                    t = (y + b) / (2 * b)
                    pts.append((x * (1 + (taper[0] - 1) * t), y, z * (1 + (taper[1] - 1) * t)))
    hull(p, role, m, pts)


def inset(poly, d):
    """Polígono convexo encolhido `d` para dentro (cada aresta recua paralela a si mesma)."""
    n = len(poly)
    area = sum(poly[i][0] * poly[(i + 1) % n][1] - poly[(i + 1) % n][0] * poly[i][1] for i in range(n))
    s = 1.0 if area > 0 else -1.0
    lines = []
    for i in range(n):
        (x0, y0), (x1, y1) = poly[i], poly[(i + 1) % n]
        dx, dy = x1 - x0, y1 - y0
        ln = math.hypot(dx, dy)
        nx, ny = -dy / ln * s, dx / ln * s
        lines.append(((x0 + nx * d, y0 + ny * d), (dx, dy)))
    out = []
    for i in range(n):
        (p0, d0), (p1, d1) = lines[i - 1], lines[i]
        den = d0[0] * d1[1] - d0[1] * d1[0]
        if abs(den) < 1e-12:
            out.append(p1)
            continue
        t = ((p1[0] - p0[0]) * d1[1] - (p1[1] - p0[1]) * d1[0]) / den
        out.append((p0[0] + t * d0[0], p0[1] + t * d0[1]))
    return out


def clip(poly, n, c):
    """A parte de um polígono convexo com n·p >= c."""
    out = []
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        da = n[0] * a[0] + n[1] * a[1] - c
        db = n[0] * b[0] + n[1] * b[1] - c
        if da >= 0:
            out.append(a)
        if (da >= 0) != (db >= 0):
            t = da / (da - db)
            out.append((a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])))
    return out


def refine(poly, levels):
    """Acrescenta vértices onde as arestas cruzam as alturas (2.ª coordenada) dadas."""
    out = []
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        out.append(a)
        cuts = []
        for lv in levels:
            if (a[1] - lv) * (b[1] - lv) < 0:
                t = (lv - a[1]) / (b[1] - a[1])
                cuts.append((t, (a[0] + t * (b[0] - a[0]), lv)))
        out += [q for _, q in sorted(cuts)]
    return out


def chprism(p, role, m, poly, depth, cut=0.008):
    """Prisma de um polígono convexo (u, v), extrudido em w, com todas as arestas chanfradas."""
    small = inset(poly, cut)
    h = depth / 2
    pts = [(u, v, -h + cut) for u, v in poly] + [(u, v, h - cut) for u, v in poly]
    pts += [(u, v, -h) for u, v in small] + [(u, v, h) for u, v in small]
    hull(p, role, m, pts)


def prism(p, role, m, poly, depth, bevel=0.0):
    """Prisma de um polígono qualquer (u, v), extrudido em w, com chanfro opcional."""
    bm = bmesh.new()
    h = depth / 2
    lo = [bm.verts.new((u, v, -h)) for u, v in poly]
    hi = [bm.verts.new((u, v, h)) for u, v in poly]
    bm.faces.new(lo)
    bm.faces.new(hi)
    for i in range(len(poly)):
        j = (i + 1) % len(poly)
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, profile=0.5,
                        affect="EDGES", clamp_overlap=True)
    p.add(role, bm, m)


def loft(p, role, m, sections, cut=0.008):
    """Sólido convexo por secções (v, u0, u1, w0, w1), de cima (v maior) para baixo: cada secção
    é um retângulo de cantos chanfrados; as das pontas encolhem para chanfrar também as tampas."""
    pts = []
    last = len(sections) - 1
    for k, (v, u0, u1, w0, w1) in enumerate(sections):
        def octo(c, vv, a0=u0, a1=u1, b0=w0, b1=w1):
            return [(a0 + c, vv, b0), (a1 - c, vv, b0), (a1, vv, b0 + c), (a1, vv, b1 - c),
                    (a1 - c, vv, b1), (a0 + c, vv, b1), (a0, vv, b1 - c), (a0, vv, b0 + c)]
        if k in (0, last):
            step = -cut if k == 0 else cut
            pts += octo(cut, v + step)
            pts += octo(cut * 2, v, u0 + cut, u1 - cut, w0 + cut, w1 - cut)
        else:
            pts += octo(cut, v)
    hull(p, role, m, pts)


def strip(p, role, a, b, n, width=0.003, thick=0.0016):
    """Risca (junta ou fenda) de `a` a `b` assente na superfície de normal `n`."""
    a, b = Vector(a), Vector(b)
    m = frame((a + b) / 2, b - a, front=n)
    mbox(p, role, sub(m, 0, 0, thick / 2), (width, (b - a).length, thick), 0.0, 1)


def patch(p, role, points, n, thick=0.0015, lift=0.0):
    """Placa fina convexa (pintura ou chapa) assente na superfície de normal `n`."""
    n = Vector(n).normalized()
    base = [Vector(q) + n * lift for q in points]
    hull(p, role, Matrix.Identity(4), base + [q + n * thick for q in base])


def bolt(p, pos, n, radius=0.0065, washer=True):
    """Parafuso sextavado sobre uma anilha. Nas versões leves do jogo vai sem a anilha, e os
    parafusinhos (menos de 4,5 mm) nem vão: no telemóvel não se veem."""
    if rk.DETAIL < 1 and radius < 0.0045:
        return
    n = Vector(n).normalized()
    base = Vector(pos)
    if washer and rk.DETAIL >= 1:
        mtube(p, "metal", frame(base + n * 0.0004, n), radius * 1.3, 0.0016, 8)
        base = base + n * 0.0012
    mtube(p, "metal", frame(base + n * 0.00175, n), radius * 0.9, 0.0035, 6)


def ball(p, role, centre, radius, detail=12):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=detail, v_segments=max(4, detail // 2), radius=radius)
    p.add(role, bm, T(*centre))


def dome(p, role, m, radius, height, detail=20):
    prof = [(radius, 0.0)] + [(radius * math.cos(math.radians(a)), height * math.sin(math.radians(a)))
                              for a in (22.5, 45, 67.5)] + [(0.0, height)]
    lathe(p, role, m, prof, detail, cap_bottom=True)


# ======================================================================================
# Pormenores: fios, fichas, braçadeiras, anilhas e porcas
# ======================================================================================
# Regra dos fios: cada fio fica todo numa só peça (que no .blend e no jogo se mexe inteira) e
# nunca atravessa uma junta; entra e sai das peças por fichas ou por anilhas de passagem.
def _lod(n, least):
    """Segmentos a meio nas versões leves do jogo: o kit do jogo corre com rk.DETAIL = 0,5."""
    return max(least, int(round(n * rk.DETAIL)))


def _catmull(p0, p1, p2, p3, t):
    return 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t +
                  (3 * p1 - p0 - 3 * p2 + p3) * t * t * t)


def hose(p, points, radius=0.004, role="rubber", sides=10, step=0.02):
    """Fio liso pelos pontos (curva Catmull-Rom), com o círculo levado ao longo dela sem torção.
    Com 10 lados as arestas ficam a 36°, abaixo do ângulo das arestas vivas (40°): lê-se redondo."""
    pts = [Vector(q) for q in points]
    sides = _lod(sides, 6)
    ext = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]
    path = []
    for i in range(1, len(ext) - 2):
        n = _lod(int(math.ceil((ext[i + 1] - ext[i]).length / step)), 2)
        path += [_catmull(ext[i - 1], ext[i], ext[i + 1], ext[i + 2], k / n) for k in range(n)]
    path.append(pts[-1])
    tangents = []
    for i in range(len(path)):
        a, b = path[max(0, i - 1)], path[min(len(path) - 1, i + 1)]
        tangents.append((b - a).normalized())
    normal = tangents[0].orthogonal().normalized()
    bm = bmesh.new()
    rings = []
    for i, (c, t) in enumerate(zip(path, tangents)):
        if i:
            normal = tangents[i - 1].rotation_difference(t) @ normal
            normal = (normal - t * normal.dot(t)).normalized()
        side = t.cross(normal)
        rings.append([bm.verts.new(c + (normal * math.cos(a) + side * math.sin(a)) * radius)
                      for a in (k / sides * math.tau for k in range(sides))])
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, Matrix.Identity(4))


def plug(p, pos, d, radius=0.004):
    """Ficha na ponta de um fio, a sair da peça em `pos` na direção `d`: anel menta, ponteira de
    aço e manga escura. Devolve o ponto onde o fio começa."""
    d = Vector(d).normalized()
    m = frame(pos, d)
    mtube(p, "trim", sub(m, 0, 0.003, 0), radius * 1.9, 0.006, 10)
    mtube(p, "metal", sub(m, 0, 0.0095, 0), radius * 1.45, 0.007, 10)
    mtube(p, "dark", sub(m, 0, 0.018, 0), radius * 1.3, 0.01, 10, radius2=radius * 1.08)
    return Vector(pos) + d * 0.022


def grommet(p, pos, n, radius=0.004):
    """Anilha de passagem: o aro de aço por onde o fio entra numa peça (`n`: a normal da face)."""
    n = Vector(n).normalized()
    mtube(p, "metal", frame(Vector(pos) + n * 0.0008, n), radius * 1.6, 0.0024, 10)


def clamp(p, centre, along, n, radius=0.004):
    """Braçadeira de aço com um parafuso, a prender o fio (em `centre`, na direção `along`) à face
    de normal `n` por baixo dele. Nas versões leves do jogo não há."""
    if rk.DETAIL < 1:
        return
    m = frame(centre, along, front=n)
    mtube(p, "metal", m, radius * 1.4, 0.006, 10)
    mbox(p, "metal", sub(m, radius * 1.6, 0, -radius + 0.0008), (radius * 2.2, 0.006, 0.0016), 0.0, 1)
    mtube(p, "metal", sub(m, radius * 2.1, 0, -radius + 0.0022, rot=(90, 0, 0)), 0.0022, 0.0016, 6)


def axle_end(p, m, radius, washer=None, tip=True):
    """Ponta de um eixo: anilha, porca sextavada e a ponta do pino (`m`: Y local a sair da face).
    Nas versões leves do jogo fica só a porca."""
    fine = rk.DETAIL >= 1
    if fine:
        mtube(p, "metal", sub(m, 0, 0.0004, 0), washer or radius * 1.45, 0.0016, 10)
    mtube(p, "metal", sub(m, 0, 0.0037 if fine else 0.0025, 0), radius, 0.005, 6)
    if fine and tip:
        mtube(p, "dark", sub(m, 0, 0.0074, 0), radius * 0.5, 0.0028, 6)


def screen_plate(p, centre, size, radius, role="face"):
    """Ecrã de cantos redondos virado para a frente (-Z), com UV 0-1 como quem o vê: a esquerda
    da imagem fica à esquerda de quem olha para o robô (o lado +X)."""
    w, h = size
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    pts = []
    for cx, cy, a0 in ((w / 2 - radius, h / 2 - radius, 0), (-w / 2 + radius, h / 2 - radius, 90),
                       (-w / 2 + radius, -h / 2 + radius, 180), (w / 2 - radius, -h / 2 + radius, 270)):
        for i in range(7):
            a = math.radians(a0 + i * 15)
            pts.append((cx + radius * math.cos(a), cy + radius * math.sin(a)))
    face = bm.faces.new([bm.verts.new((x, y, 0.0)) for x, y in pts])
    for loop in face.loops:
        loop[uv].uv = (0.5 - loop.vert.co.x / w, 0.5 + loop.vert.co.y / h)
    bm.normal_update()
    if face.normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=[face])
    p.add(role, bm, T(*centre))


# ======================================================================================
# Cabeça
# ======================================================================================
HEAD_Y = (1.767, 1.993)
HEAD_Z = (-0.176, 0.170)
HEAD_W = 0.48
SCREEN = (0.395, 0.163)
SCREEN_C = Vector((-0.003, 1.871, HEAD_Z[0] - 0.003))


def head(p, game=False):
    """A cabeça. `game`: o ecrã sai como o do jogo (papel "screen", com as UV do kit, onde o
    shader do jogo desenha os olhos e as emoções)."""
    cx, w = HEAD_CX, HEAD_W
    y0, y1 = HEAD_Y
    z0, z1 = HEAD_Z
    d, zc = z1 - z0, (z0 + z1) / 2
    # Núcleo escuro: vê-se nas juntas entre o tampo, o corpo e a base.
    chbox(p, "dark", T(cx, (y0 + y1) / 2, zc), (w - 0.02, y1 - y0 - 0.01, d - 0.02), 0.02)
    # Tampo menta: o topo e os chanfros, que de frente e de costas se leem como uma faixa (o da
    # frente é mais largo e desce em rampa sobre o ecrã).
    cap = 0.04
    chbox(p, "trim", T(cx, y1 - cap / 2, zc), (w, cap, d), (0.034, 0.034, 0.0, 0.027, 0.07, 0.034))
    # Corpo creme, com as arestas verticais chanfradas.
    top, bot = y1 - cap - 0.002, y0 + 0.022
    chbox(p, "shell", T(cx, (top + bot) / 2, zc), (w, top - bot, d), (0.034, 0.034, 0.0, 0.0, 0.07, 0.034))
    # Base: o lábio creme por baixo do ecrã e o chanfro de baixo.
    chbox(p, "shell", T(cx, (y0 + bot - 0.002) / 2, zc), (w - 0.004, bot - 0.002 - y0, d - 0.004),
          (0.036, 0.036, 0.016, 0.0, 0.072, 0.036))
    # Atrás, em baixo, uma faixa menta (vê-se de costas).
    mbox(p, "trim", T(cx, bot + 0.012, z1 + 0.0005), (w - 0.08, 0.022, 0.004), 0.001, 1)
    # Ecrã: vidro escuro de cantos redondos, com um aro preto à volta.
    if game:
        p.screen((SCREEN_C.x, SCREEN_C.y, SCREEN_C.z), SCREEN, bulge=0.003)
    else:
        screen_plate(p, SCREEN_C, SCREEN, 0.018)
    rim = T(SCREEN_C.x, SCREEN_C.y, z0 - 0.0012)
    chbox(p, "dark", rim, (SCREEN[0] + 0.012, SCREEN[1] + 0.004, 0.0024), (0.006, 0.006, 0.002, 0.002, 0.0, 0.0))
    # Câmara do lado direito: corpo escuro ao longo da cabeça, aro de aço e lente a olhar em frente.
    ex, ey = 0.26, 1.888
    mtube(p, "dark", frame((ex, ey, -0.012), (0, 0, 1)), 0.052, 0.29, 24, bevel=0.006)
    dome(p, "dark", frame((ex, ey, 0.133), (0, 0, 1)), 0.05, 0.026)
    mtube(p, "metal", frame((ex, ey, -0.1625), (0, 0, 1)), 0.055, 0.015, 24, bevel=0.003)
    mring(p, "metal", frame((ex, ey, -0.170), (0, 0, 1)), 0.048, 0.006, 24, 6)
    mtube(p, GLASS, frame((ex, ey, -0.171), (0, 0, 1)), 0.040, 0.004, 24)
    mring(p, "metal", frame((ex, ey, -0.1735), (0, 0, 1)), 0.022, 0.0028, 18, 4)
    dome(p, GLASS, frame((ex, ey, -0.173), (0, 0, -1)), 0.017, 0.006, 16)
    # Lado esquerdo: as três fendas e a junta vertical a meio.
    xs = cx - w / 2
    for yv in (1.910, 1.885, 1.860):
        mbox(p, "dark", T(xs - 0.0008, yv, 0.071), (0.004, 0.011, 0.07), 0.003, 1)
    strip(p, "dark", (xs - 0.0004, 1.79, 0.004), (xs - 0.0004, 1.95, 0.004), (-1, 0, 0), 0.003, 0.0012)
    # Antena atrás, à esquerda: base escura, haste fina e bola menta acesa.
    ax, az = -0.159, 0.091
    mtube(p, "dark", T(ax, y1 + 0.03, az), 0.014, 0.06, 12, bevel=0.003)
    rod(p, "dark", (ax, y1 + 0.055, az), (ax, 2.168, az), 0.0055, 8)
    ball(p, "glow", (ax, 2.19, az), 0.0226, 14)
    # Pormenores: anilha e porca na antena, parafusos nos cantos dos lados e de trás e o fio da
    # câmara, que sai por baixo dela e entra na face direita da cabeça por uma ficha.
    mtube(p, "metal", T(ax, y1 + 0.0004, az), 0.021, 0.0016, 12)
    mtube(p, "metal", T(ax, y1 + 0.0625, az), 0.0105, 0.005, 6)
    for yv in (1.80, 1.94):
        for zv in (-0.09, 0.12):
            bolt(p, (xs, yv, zv), (-1, 0, 0), 0.004, washer=False)
    for xv in (cx - w / 2 + 0.05, cx + w / 2 - 0.05):
        for yv in (1.825, 1.938):
            bolt(p, (xv, yv, z1), (0, 0, 1), 0.004, washer=False)
    start = plug(p, (cx + w / 2 + 0.0005, 1.80, 0.085), (1, 0, 0), 0.0038)
    hose(p, [start, (0.268, 1.806, 0.08), (0.271, 1.822, 0.071), (0.265, 1.836, 0.064),
             (0.262, 1.848, 0.062)], 0.0038)
    grommet(p, (0.2625, 1.8375, 0.0625), (0, -1, 0), 0.0038)


def neck(p):
    """Pescoço: coluna escura de anéis entre duas flanges de aço."""
    zc = 0.01
    mtube(p, "metal", T(0, 1.707, zc), 0.056, 0.012, 20, bevel=0.002)
    y0, y1, n = 1.713, 1.757, 5
    prof = []
    for i in range(n * 6 + 1):
        t = i / (n * 6)
        prof.append((0.043 + 0.005 * math.cos(t * n * math.tau), y0 + (y1 - y0) * t))
    lathe(p, "dark", T(0, 0, zc), prof, 20, cap_bottom=True, cap_top=True)
    mtube(p, "metal", T(0, 1.761, zc), 0.05, 0.009, 20, bevel=0.002)
    # Dois fios atrás, de flange a flange (as duas são do pescoço), a abrir um pouco a meio.
    for sgn in (-1, 1):
        a = math.radians(40 * sgn)
        ring = lambda y, r: (math.sin(a) * r, y, zc + math.cos(a) * r)
        hose(p, [ring(1.709, 0.05), ring(1.716, 0.0525), ring(1.735, 0.057), ring(1.752, 0.0505),
                 ring(1.7595, 0.046)], 0.0034, step=0.01)
        for y, r in ((1.7128, 0.0505), (1.7558, 0.0455)):
            mtube(p, "metal", T(*ring(y, r)), 0.0052, 0.0026, 10)


# ======================================================================================
# Peito
# ======================================================================================
CHEST_SIDE = [(611, 252), (701, 252), (722, 307), (699, 389), (585, 392), (563, 360), (585, 259)]


def chest_profile():
    """O perfil do peito visto de lado, em (Z, Y)."""
    return [(sz(x), fy(y)) for x, y in CHEST_SIDE]


def _edge_point(chain, y):
    """Ponto (Z, Y) e normal (nZ, nY) de uma cadeia de vértices ordenada por Y."""
    for (za, ya), (zb, yb) in zip(chain, chain[1:]):
        if ya <= y <= yb:
            t = (y - ya) / (yb - ya)
            dz, dy = zb - za, yb - ya
            ln = math.hypot(dz, dy)
            return za + t * dz, (dy / ln, -dz / ln)
    raise ValueError(y)


FRONT_CHAIN = [(sz(585), fy(392)), (sz(563), fy(360)), (sz(585), fy(259)), (sz(611), fy(252))]
BACK_CHAIN = [(sz(699), fy(389)), (sz(722), fy(307)), (sz(701), fy(252))]


def chest_front(xp, yp, lift=0.0):
    """Ponto da frente do peito sob o píxel (xp, yp) da vista de frente, e a normal."""
    y = fy(yp)
    z, (nz, ny) = _edge_point(FRONT_CHAIN, y)
    n = Vector((0.0, -ny, -nz)) if nz > 0 else Vector((0.0, ny, nz))
    if n.z > 0:
        n = -n
    return Vector((fx(xp), y, z)) + n * lift, n


def chest_back(x, y, lift=0.0):
    """Ponto das costas do peito em (X, Y) metros, e a normal."""
    z, (nz, ny) = _edge_point(BACK_CHAIN, y)
    n = Vector((0.0, ny, nz))
    if n.z < 0:
        n = -n
    return Vector((x, y, z)) + n * lift, n


def side_hull(p, role, poly, half, cut=0.008):
    """Sólido de um perfil lateral (Z, Y) convexo, com meia largura `half(Y)` e as arestas dos
    lados chanfradas."""
    small = inset(poly, cut)
    pts = []
    for z, y in poly:
        h = half(y) - cut
        pts += [(-h, y, z), (h, y, z)]
    for z, y in small:
        h = half(y)
        pts += [(-h, y, z), (h, y, z)]
    hull(p, role, Matrix.Identity(4), pts)


def _upper_half(y):
    """Peito de cima: 0,376 m de largura, a estreitar em rampa para os ombros."""
    if y >= 1.684:
        return 0.168
    if y <= 1.618:
        return 0.188
    return 0.188 - (y - 1.618) / (1.684 - 1.618) * 0.020


def _band_half(y):
    """Faixa menta de baixo: um pouco mais estreita, com os cantos de baixo chanfrados."""
    if y <= 1.378:
        return 0.150
    if y <= 1.392:
        return 0.150 + (y - 1.378) / 0.014 * 0.015
    return min(0.174, 0.165 + (y - 1.392) / 0.08 * 0.009)


def chest(p):
    prof = refine(chest_profile(), (1.618, 1.392))
    # A faixa menta começa mais acima atrás do que à frente: o corte é um plano inclinado.
    pf, pb = Vector((sz(565.4), fy(349))), Vector((sz(716.1), fy(328)))
    d = pb - pf
    n = Vector((-d.y, d.x)).normalized()
    c = n.dot(pf)
    upper = clip(prof, n, c + 0.0015)
    lower = clip(prof, -n, -(c - 0.0015))
    side_hull(p, "dark", inset(chest_profile(), 0.012), lambda y: 0.168)
    side_hull(p, "shell", upper, _upper_half)
    side_hull(p, "trim", lower, _band_half)
    # Juntas: a do meio (em cima do anel e na faixa), a de cima à esquerda e as das costas.
    for a, b in ((258, 300), (351, 359), (361, 386)):
        strip(p, "dark", chest_front(236, a, 0.0004)[0], chest_front(236, b, 0.0004)[0], chest_front(236, a)[1])
    q0, nn = chest_front(153, 284, 0.0004)
    strip(p, "dark", q0, chest_front(206, 284, 0.0004)[0], nn)
    for x in (bx(987), bx(1044)):
        a, na = chest_back(x, 1.39, 0.0004)
        b, _ = chest_back(x, 1.512, 0.0004)
        strip(p, "dark", a, b, na)
    for y0, y1 in ((1.522, 1.566), (1.566, 1.684)):
        a, na = chest_back(0.0, y0 + 0.001, 0.0004)
        b, _ = chest_back(0.0, y1 - 0.001, 0.0004)
        strip(p, "dark", a, b, na)
    # Parafusos dos cantos, à frente e atrás.
    for xp, yp in ((165, 265), (304, 265), (164, 342), (305, 342)):
        q, nn = chest_front(xp, yp)
        bolt(p, q, nn)
    for x, y in ((bx(947), 1.65), (bx(1084), 1.65), (bx(957), 1.406), (bx(1074), 1.406)):
        q, nn = chest_back(x, y)
        bolt(p, q, nn)
    # Risca menta na diagonal, do canto de cima até ao anel (lado direito do robô).
    pts = [chest_front(x, y, 0.0006)[0] for x, y in ((182, 284), (206, 284), (225, 305), (212, 318))]
    patch(p, "trim", pts, chest_front(200, 300)[1], 0.0012)
    # Chapa do «01» (lado esquerdo do robô), levantada, com o canto de dentro cortado.
    plate = [(254, 306), (264, 284), (318, 284), (318, 342), (254, 342)]
    nn = chest_front(286, 313)[1]
    patch(p, "shell", [chest_front(x, y)[0] for x, y in plate], nn, 0.003)
    # O «01» em stencil: dois parênteses retos fazem o zero, e o um tem a bandeira em cima.
    bars = [(267, 291, 273, 330), (267, 291, 276, 297), (267, 324, 276, 330),
            (281, 291, 287, 330), (278, 291, 287, 297), (278, 324, 287, 330),
            (298, 291, 304, 330), (292, 291, 298, 298)]
    for x0, y0_, x1, y1_ in bars:
        quad = [chest_front(x, y, 0.003)[0] for x, y in ((x0, y0_), (x1, y0_), (x1, y1_), (x0, y1_))]
        patch(p, "label", quad, nn, 0.0012)
    # Anel de luz no meio: flange de aço, aro escuro, anel menta aceso e o miolo escuro.
    q, nn = chest_front(235, 326)
    m = frame(q, nn, front=(0, 1, 0))
    mtube(p, "metal", sub(m, 0, 0.006, 0), 0.054, 0.012, 32, bevel=0.003)
    mtube(p, "dark", sub(m, 0, 0.0125, 0), 0.041, 0.003, 32)
    mtube(p, "glow", sub(m, 0, 0.0145, 0), 0.037, 0.003, 32)
    mtube(p, GLASS, sub(m, 0, 0.016, 0), 0.026, 0.003, 28)
    # Em cima: a gola escura à volta do pescoço e as duas tampas creme junto aos ombros.
    chbox(p, "dark", T(0, 1.694, 0.01), (0.16, 0.02, 0.15), 0.006)
    mtube(p, "metal", T(0, 1.703, 0.01), 0.062, 0.006, 24)
    for side in (-1, 1):
        chbox(p, "dark", T(side * 0.135, 1.69, 0.01), (0.07, 0.014, 0.12), 0.004)
        chbox(p, "shell", T(side * 0.135, 1.703, 0.01), (0.055, 0.03, 0.1), 0.008)


def shoulder(p, side):
    """Ombreira em L (tampa por cima e placa por fora) sobre o tambor escuro do ombro."""
    m = T(0, 0, 0.0285) if side > 0 else T(0, 0, 0.0285) @ S
    poly = [(0.196, 1.650), (0.199, 1.690), (0.318, 1.695), (0.323, 1.688), (0.323, 1.545),
            (0.318, 1.541), (0.273, 1.541), (0.273, 1.650)]
    prism(p, "shell", m, poly, 0.147, 0.006)
    for v in (1.56, 1.67):
        for w in (-0.06, 0.06):
            bolt(p, (side * 0.3235, v, 0.0285 + w), (side, 0, 0), 0.0055)
    for u in (0.22, 0.30):
        bolt(p, (side * u, 1.6955, 0.0285), (0, 1, 0), 0.0055)
    # Tambor do ombro, com as rodas dentadas de aço.
    drum = frame((side * 0.231, SHOULDER.y, SHOULDER.z), (1, 0, 0))
    mtube(p, "dark", drum, 0.042, 0.085, 20, bevel=0.004)
    for u in (-0.03, 0.03):
        mtube(p, "metal", sub(drum, 0, u, 0), 0.046, 0.006, 20)


# ======================================================================================
# Cintura e bacia
# ======================================================================================
def bellows(p):
    """Fole de borracha preta, cinco gomos."""
    y0, y1, n = 1.226, 1.38, 5
    prof = []
    for i in range(n * 8 + 1):
        t = i / (n * 8)
        prof.append((0.087 + 0.008 * math.cos(t * n * math.tau), y0 + (y1 - y0) * t))
    lathe(p, "rubber", T(0, 0, -0.012), prof, 28, cap_bottom=True, cap_top=True)
    # Dois fios de cada lado do fole, um pouco atrás, do fundo do peito às asas da bacia, com
    # fichas nas duas pontas. Estão perto do eixo em que a cintura dobra, por isso quase não se
    # soltam quando o .blend a dobra (vão com o fole, que é a peça que dobra).
    for sgn in (-1, 1):
        top = plug(p, (sgn * 0.1, 1.3745, 0.035), (0, -1, 0), 0.0048)
        bottom = plug(p, (sgn * 0.1, 1.2285, 0.035), (0, 1, 0), 0.0048)
        hose(p, [top, (sgn * 0.105, 1.332, 0.039), (sgn * 0.108, 1.303, 0.042),
                 (sgn * 0.105, 1.274, 0.039), bottom], 0.0048)


def pelvis(p):
    # Chassis escuro com as articulações das ancas: tambor grosso ao longo de X e tampa de fora.
    chbox(p, "dark", T(0, 1.16, -0.02), (0.2, 0.13, 0.16), 0.02)
    for side in (-1, 1):
        drum = frame((side * 0.133, 1.112, HIP.z), (1, 0, 0))
        mtube(p, "dark", drum, 0.048, 0.068, 24, bevel=0.008)
        mtube(p, "metal", sub(drum, 0, side * 0.036, 0), 0.03, 0.006, 20)
        mtube(p, "dark", frame((side * 0.183, 1.112, HIP.z), (1, 0, 0)), 0.04, 0.03, 20, bevel=0.006)
        mtube(p, "metal", frame((side * 0.200, 1.112, HIP.z), (1, 0, 0)), 0.022, 0.006, 16)
        # A tampa da anca aparafusada: seis parafusos à volta e a porca do eixo com anilha.
        axle_end(p, frame((side * 0.203, 1.112, HIP.z), (side, 0, 0)), 0.0115, 0.017)
        for k in range(6):
            a = math.radians(30 + 60 * k)
            bolt(p, (side * 0.198, 1.112 + 0.029 * math.cos(a), HIP.z + 0.029 * math.sin(a)), (side, 0, 0), 0.003)
    # Peça da frente, em bico (larga em cima, a estreitar para baixo), a recuar em baixo.
    m = T(0, 1.229, -0.106) @ Matrix.Rotation(math.radians(-8.6), 4, "X") @ T(0, -1.229, 0)
    chprism(p, "shell", m, [(-0.085, 1.229), (0.085, 1.229), (0.05, 1.037), (-0.05, 1.037)], 0.07, 0.01)
    # Asas finas de cada lado, a descer para o meio.
    for side in (-1, 1):
        wing = [(0.084, 1.229), (0.172, 1.229), (0.171, 1.200), (0.086, 1.180)]
        ms = T(0, 0, -0.025) if side > 0 else T(0, 0, -0.025) @ S
        chprism(p, "shell", ms, wing, 0.19, 0.008)
    # Placa de trás: trapézio largo em cima e curto.
    mb = T(0, 1.229, 0.062) @ Matrix.Rotation(math.radians(6), 4, "X") @ T(0, -1.229, 0)
    chprism(p, "shell", mb, [(-0.168, 1.229), (0.168, 1.229), (0.065, 1.092), (-0.065, 1.092)], 0.06, 0.009)


# ======================================================================================
# Braços e mãos
# ======================================================================================
def upper_arm(p, side, arm=None):
    j = arm or SHEET_ARM
    F = limb(j["shoulder"], j["elbow"], side)
    ln = (j["shoulder"] - j["elbow"]).length
    mbox(p, "dark", sub(F, 0.0, -0.035, 0.0), (0.05, 0.05, 0.075), 0.01)
    mtube(p, "metal", sub(F, 0.012, -ln / 2, 0.0), 0.019, ln - 0.09, 14, bevel=0.003)
    for w in (-0.032, 0.032):
        mtube(p, "metal", sub(F, 0.0, -ln / 2, w), 0.0075, ln - 0.08, 8)
    mtube(p, "dark", sub(F, -0.026, -0.095, 0.0), 0.012, 0.11, 10, bevel=0.002)
    mtube(p, "metal", sub(F, -0.026, -0.185, 0.0), 0.006, 0.09, 8)
    for v in (-0.062, -ln + 0.06):
        mtube(p, "dark", sub(F, 0.012, v, 0.0), 0.026, 0.016, 14, bevel=0.002)
    mbox(p, "dark", sub(F, 0.0, -ln + 0.035, 0.0), (0.06, 0.04, 0.075), 0.01)
    # Fio pelas costas do braço, da caixa do ombro à do cotovelo, com uma ficha em cada ponta.
    R = F.to_3x3()
    top = plug(p, at(F, 0.004, -0.042, 0.0375), R @ Vector((0, -1, 1)), 0.004)
    bottom = plug(p, at(F, 0.004, -ln + 0.042, 0.0375), R @ Vector((0, 1, 1)), 0.004)
    hose(p, [top, at(F, 0.004, -0.078, 0.0495), at(F, 0.004, -ln / 2 - 0.02, 0.0475),
             at(F, 0.004, -ln + 0.078, 0.0495), bottom], 0.004)


def elbow(p, F):
    """Cotovelo: dois roletes escuros no eixo, com as tampas de aço e o pino."""
    for u in (-0.024, 0.024):
        mtube(p, "dark", sub(F, u, 0, 0, rot=(0, 0, 90)), 0.034, 0.03, 18, bevel=0.004)
        mtube(p, "metal", sub(F, u * 1.66, 0, 0, rot=(0, 0, 90)), 0.018, 0.006, 12)
    mtube(p, "metal", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.01, 0.09, 8)
    for s in (-1, 1):
        axle_end(p, sub(F, s * 0.0428, 0, 0, rot=(0, 0, -90 * s)), 0.0105, 0.015)


FOREARM = (-0.035, -0.285)


def forearm(p, side, arm=None):
    """Antebraço: concha creme por fora e à frente e atrás só na metade de fora; a de dentro
    fica aberta e mostra os pistões, com duas pontes junto ao cotovelo e ao pulso. As faixas
    menta curtas junto ao cotovelo e o punho menta no pulso (a tampa que fecha a janela quando
    o braço direito vira canhão é outra peça: window_cover)."""
    j = arm or SHEET_ARM
    F = limb(j["elbow"], j["wrist"], side)
    elbow(p, F)
    v0, v1 = FOREARM
    ln, vc = v0 - v1, (v0 + v1) / 2
    chbox(p, "shell", sub(F, 0.0475, vc, 0), (0.015, ln, 0.104), 0.006)
    for w in (-0.0445, 0.0445):
        chbox(p, "shell", sub(F, 0.0265, vc, w), (0.057, ln, 0.015), 0.006)
    for va, vb in ((v0, -0.092), (-0.248, v1)):
        chbox(p, "shell", sub(F, -0.026, (va + vb) / 2, 0), (0.044, va - vb, 0.104), 0.006)
    mbox(p, "trim", sub(F, 0.0558, -0.088, 0), (0.003, 0.09, 0.036), 0.001, 1)
    mbox(p, "trim", sub(F, 0.027, -0.095, -0.0522), (0.036, 0.1, 0.002), 0.0008, 1)
    chbox(p, "trim", sub(F, 0.0035, v1 - 0.007, 0), (0.111, 0.016, 0.112), 0.005)
    # Por dentro: dois pistões (cilindro escuro e haste de aço) e o osso central.
    for w in (-0.02, 0.02):
        mtube(p, "dark", sub(F, -0.022, -0.105, w), 0.013, 0.08, 10, bevel=0.002)
        mtube(p, "metal", sub(F, -0.022, -0.19, w), 0.0085, 0.13, 10)
        # Ligações dos pistões: os casquilhos de aço onde entram nas pontes e o vedante da haste.
        mtube(p, "metal", sub(F, -0.022, -0.094, w), 0.0145, 0.004, 10)
        if rk.DETAIL >= 1:
            mtube(p, "metal", sub(F, -0.022, -0.1435, w), 0.0136, 0.003, 10)
        mtube(p, "metal", sub(F, -0.022, -0.246, w), 0.0112, 0.004, 10)
    mtube(p, "dark", sub(F, 0.006, -0.16, 0), 0.016, 0.24, 12)
    return F


HAND_POSES = {
    "solta": ((14, 22, 14), (12, 18)),
    "aberta": ((4, 6, 4), (6, 8)),
    "punho": ((80, 95, 70), (40, 50)),
    "guiador": ((58, 72, 48), (30, 40)),
}
FINGERS = ((0.042, 0.031, 0.025), (0.046, 0.034, 0.026), (0.044, 0.032, 0.025), (0.036, 0.026, 0.021))


def finger(p, m, lengths, bends, width, height, plates=2):
    """Dedo ao longo de -Y local, a dobrar para a palma (-X local) em cada junta: pino de aço,
    falange escura e, nas primeiras, a placa creme nas costas."""
    cur = m
    for i, (length, bend) in enumerate(zip(lengths, bends)):
        cur = sub(cur, rot=(0, 0, -bend))
        mtube(p, "metal", sub(cur, rot=(90, 0, 0)), height * 0.42, width * 1.12, 8)
        seg = sub(cur, 0, -length / 2, 0)
        mbox(p, "dark", seg, (height, length * 0.86, width), 0.004, 1)
        if i < plates:
            chbox(p, "shell", sub(seg, height * 0.5, 0.001, 0), (0.006, length * 0.66, width * 0.86), 0.0018)
        cur = sub(cur, 0, -length, 0)


def hand_frame(side, arm=None):
    """O referencial da mão: no pulso, a continuar o antebraço, rodada (palma meio para trás)."""
    j = arm or SHEET_ARM
    return (limb(j["wrist"], j["wrist"] - (j["elbow"] - j["wrist"]), side)
            @ Matrix.Rotation(math.radians(PRONATION), 4, "Y") @ Matrix.Scale(HAND_SCALE, 4))


def hand(p, side, pose="solta", F=None, arm=None):
    """Mão de cinco dedos pendurada do pulso: a palma para dentro (-X local), as costas creme
    aparafusadas para fora, o polegar à frente (-Z local)."""
    if F is None:
        F = hand_frame(side, arm)
    bends, thumb = HAND_POSES[pose]
    mtube(p, "dark", sub(F, 0, -0.004, 0), 0.028, 0.03, 14, bevel=0.003)
    mtube(p, "metal", sub(F, 0, -0.004, 0), 0.031, 0.008, 14)
    palm = sub(F, 0, -0.07, 0)
    mbox(p, "dark", palm, (0.036, 0.086, 0.09), 0.008, 1)
    back = sub(palm, 0.021, 0.004, 0)
    chbox(p, "shell", back, (0.012, 0.072, 0.08), 0.004)
    for v in (-1, 1):
        for w in (-1, 1):
            mtube(p, "metal", sub(back, 0.0065, v * 0.024, w * 0.029, rot=(0, 0, 90)), 0.0042, 0.003, 6)
    chbox(p, "shell", sub(palm, 0.019, -0.047, 0), (0.016, 0.014, 0.088), 0.004)
    for i, lengths in enumerate(FINGERS):
        w = -0.0315 + i * 0.021
        finger(p, sub(palm, 0, -0.046, w), lengths, [b + i * 3 for b in bends], 0.017, 0.016)
    # Polegar: base que roda, metacarpo e duas falanges, a sair à frente e a curvar para a palma.
    base = sub(palm, -0.006, 0.018, -0.044, rot=(-32, 0, -22))
    mtube(p, "dark", sub(base, rot=(90, 0, 0)), 0.014, 0.022, 10)
    mbox(p, "dark", sub(base, 0, -0.018, 0), (0.016, 0.036, 0.019), 0.004, 1)
    finger(p, sub(base, 0, -0.036, 0), (0.032, 0.026), thumb, 0.019, 0.017, 1)


# ======================================================================================
# Pernas e pés
# ======================================================================================
def thigh(p, side, leg=None):
    j = leg or SHEET_LEG
    F = limb(j["hip"], j["knee"], side)
    ln = (j["hip"] - j["knee"]).length
    mbox(p, "dark", sub(F, 0, -0.04, -0.005), (0.07, 0.08, 0.09), 0.012)
    # Coxa creme, por baixo da articulação, a afinar para o joelho; do lado de dentro, a fenda
    # escura com o varão.
    loft(p, "shell", F, [(-0.05, -0.0685, 0.0665, -0.083, 0.067), (-0.323, -0.0695, 0.0455, -0.088, 0.022)], 0.012)
    mbox(p, "dark", sub(F, -0.0775, -0.18, -0.012), (0.014, 0.28, 0.07), 0.004)
    rod(p, "metal", (F @ Vector((-0.0775, -0.05, -0.04, 1))).to_3d(), (F @ Vector((-0.0775, -0.31, -0.04, 1))).to_3d(), 0.006, 8)
    # Garfo escuro do joelho: bloco por baixo da coxa e as duas orelhas até ao eixo.
    mbox(p, "dark", sub(F, -0.01, -0.355, -0.012), (0.075, 0.06, 0.07), 0.01)
    for u in (-0.068, 0.068):
        mbox(p, "dark", sub(F, u, -ln + 0.045, 0.005), (0.012, 0.11, 0.075), 0.004)
    # Fio na fenda de dentro, atrás do varão: sai e entra por anilhas de passagem nas pontas da
    # fenda e vai preso por duas braçadeiras.
    R = F.to_3x3()
    inward, down = R @ Vector((-1, 0, 0)), R @ Vector((0, -1, 0))
    u, w, r = -0.0889, -0.012, 0.0042
    hose(p, [at(F, -0.075, -0.05, w), at(F, u, -0.072, w), at(F, -0.0888, -0.18, w),
             at(F, u, -0.288, w), at(F, -0.075, -0.31, w)], r)
    for v in (-0.0635, -0.2965):
        grommet(p, at(F, -0.0845, v, w), inward, r)
    clamp(p, at(F, u, -0.18, w), down, inward, r)


def knee(p, F):
    """Joelho: eixo escuro com aros menta e tampas de aço, a joelheira sextavada menta com quatro
    parafusos e a patilha menta por baixo."""
    ax = sub(F, 0, 0, 0, rot=(0, 0, 90))
    mtube(p, "dark", ax, 0.042, 0.15, 24, bevel=0.004)
    for u in (-0.073, 0.073):
        mtube(p, "trim", sub(ax, 0, u, 0), 0.0435, 0.009, 24)
        mtube(p, "metal", sub(ax, 0, u * 1.06, 0), 0.031, 0.008, 20, bevel=0.002)
    # O eixo apertado dos dois lados (anilha e porca) e a tampa de fora com quatro parafusos.
    for s in (-1, 1):
        axle_end(p, sub(F, s * 0.0814, 0, 0, rot=(0, 0, -90 * s)), 0.0115, 0.016)
    out = F.to_3x3() @ Vector((1, 0, 0))
    for k in range(4):
        a = math.radians(45 + 90 * k)
        bolt(p, at(F, 0.0814, 0.022 * math.cos(a), 0.022 * math.sin(a)), out, 0.0032, washer=False)
    back = [(-0.062, -0.062), (0.062, -0.062), (0.062, 0.069), (-0.062, 0.069)]
    face = [(-0.048, -0.034), (-0.034, -0.048), (0.034, -0.048), (0.048, -0.034),
            (0.048, 0.041), (0.034, 0.055), (-0.034, 0.055), (-0.048, 0.041)]
    pts = [(u, v, -0.025) for u, v in back] + [(u, v, -0.088) for u, v in back]
    pts += [(u, v, -0.10) for u, v in face]
    hull(p, "trim", F, pts)
    for u, v in ((-0.038, -0.038), (0.038, -0.038), (-0.038, 0.045), (0.038, 0.045)):
        mtube(p, "metal", sub(F, u, v, -0.1005, rot=(90, 0, 0)), 0.0045, 0.003, 6)
    chbox(p, "trim", sub(F, 0.0, -0.098, -0.062), (0.068, 0.045, 0.012), 0.004)


def shin(p, side, leg=None):
    """Canela com o joelho (o eixo, a joelheira e a patilha) e o mecanismo do tornozelo."""
    j = leg or SHEET_LEG
    F = limb(j["knee"], j["ankle"], side)
    knee(p, F)
    loft(p, "dark", F, [(-0.06, -0.05, 0.05, -0.045, 0.07), (-0.41, -0.045, 0.035, -0.04, 0.03)], 0.01)
    loft(p, "shell", F, [(-0.067, -0.06, 0.07, -0.056, 0.088), (-0.20, -0.056, 0.064, -0.054, 0.08),
                         (-0.40, -0.057, 0.039, -0.05, 0.038)], 0.012)
    # Placa de fora, saliente, com a patilha menta em cima e a fenda escura atrás.
    loft(p, "shell", F, [(-0.12, 0.062, 0.082, -0.046, 0.074), (-0.33, 0.044, 0.062, -0.043, 0.056)], 0.006)
    chbox(p, "trim", sub(F, 0.075, -0.126, -0.038), (0.014, 0.02, 0.016), 0.003)
    mbox(p, "dark", sub(F, 0.0706, -0.255, 0.034, rot=(0, 0, -5.4)), (0.004, 0.2, 0.03), 0.012, 3)
    # Pistão do lado de dentro, à vista na frente.
    a = (F @ Vector((-0.062, -0.10, -0.035, 1))).to_3d()
    b = (F @ Vector((-0.058, -0.385, -0.035, 1))).to_3d()
    rod(p, "dark", a, a.lerp(b, 0.55), 0.0095, 10)
    rod(p, "metal", a.lerp(b, 0.55), b, 0.0055, 8)
    # Tornozelo: cilindro de aço ao meio com anéis, dois pistões dos lados e o de trás.
    ln = (j["knee"] - j["ankle"]).length
    mtube(p, "metal", sub(F, 0, -0.46, 0.008), 0.028, 0.125, 16, bevel=0.003)
    for v in (-0.425, -0.49):
        mtube(p, "dark", sub(F, 0, v, 0.008), 0.032, 0.012, 16, bevel=0.002)
    for u in (-0.045, 0.045):
        mtube(p, "dark", sub(F, u, -0.43, 0.0), 0.0125, 0.075, 10, bevel=0.002)
        mtube(p, "metal", sub(F, u, -0.505, 0.0), 0.0075, 0.08, 8)
    mtube(p, "dark", sub(F, 0, -0.37, 0.05), 0.011, 0.09, 10, bevel=0.002)
    mtube(p, "metal", sub(F, 0, -0.47, 0.052), 0.0065, 0.12, 8)
    # Ligações: os vedantes das hastes dos pistões dos lados do tornozelo e os casquilhos do
    # pistão de dentro, onde ele entra e sai da canela.
    for u in (-0.045, 0.045):
        mtube(p, "metal", sub(F, u, -0.4665, 0.0), 0.0138, 0.003, 10)
    pa = (F @ Vector((-0.062, -0.10, -0.035, 1))).to_3d()
    pb = (F @ Vector((-0.058, -0.385, -0.035, 1))).to_3d()
    for t0, rr in ((0.0, 0.0125), (1.0, 0.0082)):
        mtube(p, "metal", frame(pa.lerp(pb, t0), pb - pa), rr, 0.004, 10)
    # Fio pelas costas da canela, de lado para não bater no pistão de trás: sai por baixo do
    # joelho e volta a entrar por cima do tornozelo, preso por duas braçadeiras.
    R = F.to_3x3()
    back = R @ Vector((0, 0, 1))
    u, r = 0.026, 0.0042
    face = lambda v: 0.088 - 0.008 * (-0.067 - v) / 0.133 if v > -0.2 else 0.08 - 0.042 * (-0.2 - v) / 0.2
    pts = [at(F, u, -0.085, face(-0.085) - 0.01)]
    pts += [at(F, u, v, face(v) + r) for v in (-0.1, -0.16, -0.22, -0.28, -0.33)]
    pts += [at(F, u, -0.355, face(-0.355) - 0.008)]
    hose(p, pts, r)
    for v in (-0.0915, -0.343):
        grommet(p, at(F, u, v, face(v)), back, r)
    for v in (-0.21,):
        along = at(F, u, v - 0.01, face(v - 0.01)) - at(F, u, v + 0.01, face(v + 0.01))
        clamp(p, at(F, u, v, face(v) + r), along, back, r)
    return ln


def foot_frame(side, leg=None):
    j = leg or SHEET_LEG
    a = math.radians(j["toe_out"])
    back = Vector((-math.sin(a) * side, 0.0, math.cos(a)))
    m = frame(mirror(j["ankle"], side), (0, 1, 0), back)
    return m @ S if side < 0 else m


TOE_HINGE = (-0.10, -0.133)    # (v, w) da charneira dos dedos, no referencial do pé


def foot(p, side, leg=None):
    """Bota: sola preta grossa (mais alta no calcanhar), o peito do pé estreito com a tampa
    inclinada por cima, o calcanhar creme de costas em rampa e, entre os dois, o tornozelo com
    os discos de aço dos lados. Os dedos (a cunha larga da frente) são outra peça."""
    F = foot_frame(side, leg)
    g = GROUND_V
    hv, hw = TOE_HINGE
    chbox(p, "rubber", sub(F, 0, g + 0.02, (hw + 0.002 - 0.029) / 2), (0.205, 0.04, -0.029 - hw - 0.002),
          (0.006, 0.006, 0.004, 0.004, 0.0, 0.0))
    chbox(p, "rubber", sub(F, 0, g + 0.025, (0.123 - 0.029) / 2), (0.205, 0.05, 0.123 + 0.029),
          (0.006, 0.006, 0.004, 0.004, 0.0, 0.012))
    # Peito do pé e a tampa inclinada.
    hull(p, "shell", F, [(u, v, w) for u in (-0.06, 0.06) for v, w in
                         ((-0.10, hw + 0.002), (-0.10, -0.031), (0.016, -0.031), (-0.022, hw + 0.002))])
    m = frame((F @ Vector((0, -0.003, -0.083, 1))).to_3d(), F.to_3x3() @ Vector((0, 0.038, 0.102)),
              F.to_3x3() @ Vector((0, 1, 0)))
    chbox(p, "shell", sub(m, 0, -0.004, 0.006), (0.116, 0.122, 0.012), 0.004)
    # Tornozelo: caixa escura, eixo e os discos de aço dos dois lados.
    chbox(p, "dark", sub(F, 0, -0.055, -0.005), (0.1, 0.075, 0.05), 0.008)
    ax = sub(F, 0, 0, 0, rot=(0, 0, 90))
    mtube(p, "dark", ax, 0.022, 0.15, 14)
    for u in (-0.07, 0.07):
        mtube(p, "dark", sub(ax, 0, u, 0), 0.031, 0.012, 18, bevel=0.002)
        mtube(p, "metal", sub(ax, 0, u * 1.12, 0), 0.026, 0.006, 18, bevel=0.002)
    for s in (-1, 1):
        axle_end(p, sub(F, s * 0.0814, 0, 0, rot=(0, 0, -90 * s)), 0.0095, 0.0135, tip=False)
    # Calcanhar: as costas descem em rampa para fora.
    hull(p, "shell", F, [(u, -0.09, w) for u in (-0.065, 0.065) for w in (0.019, 0.118)] +
         [(u, 0.024, w) for u in (-0.058, 0.058) for w in (0.03, 0.083)] +
         [(u, 0.012, w) for u in (-0.065, 0.065) for w in (0.021, 0.095)])
    return F


def toe(p, side, leg=None):
    F = foot_frame(side, leg)
    g = GROUND_V
    hv, hw = TOE_HINGE
    chbox(p, "rubber", sub(F, 0, g + 0.02, (hw - 0.002 - 0.268) / 2), (0.205, 0.04, 0.268 + hw - 0.002 + 0.0),
          (0.006, 0.006, 0.004, 0.004, 0.018, 0.0))
    # Cunha dos dedos: larga em baixo, a estreitar para trás e para cima.
    hull(p, "shell", F, [(u, -0.10, w) for u in (-0.10, 0.10) for w in (hw - 0.002, -0.252)] +
         [(u, -0.029, hw - 0.002) for u in (-0.059, 0.059)] +
         [(u, -0.088, -0.25) for u in (-0.092, 0.092)])
    mtube(p, "metal", sub(F, 0, hv + 0.002, hw - 0.001, rot=(0, 0, 90)), 0.008, 0.19, 10)


# ======================================================================================
# Braço direito em canhão
# ======================================================================================
CANNON_LENGTH = 0.2765     # do fim do punho à boca do cano
FIN_AT = 0.236             # onde estão as aletas, a partir do fim do punho


def cannon_axis(side=1, arm=None):
    """O eixo do cano (Y local, a sair do punho) e a distância do cotovelo ao fim do punho."""
    j = arm or SHEET_ARM
    return sub(limb(j["elbow"], j["wrist"], side), 0.0035, 0, 0), FOREARM[1] - 0.014


def cannon(p, side=1, arm=None, which="tudo"):
    """O canhão que sai do punho do antebraço direito: cano preto com três aros creme, colar
    escuro, anel de aço, faixa menta na boca e as cinco aletas de aço em estrela. `which`:
    "tudo", "cano" (sem as aletas) ou "aletas" (no jogo são peças à parte)."""
    ax, v0 = cannon_axis(side, arm)
    if which in ("tudo", "cano"):
        mtube(p, "dark", sub(ax, 0, v0 - 0.006, 0), 0.037, 0.02, 24, bevel=0.003)
        mtube(p, "rubber", sub(ax, 0, v0 - 0.12, 0), 0.033, 0.26, 28, bevel=0.002)
        for dv in (0.04, 0.10, 0.16):
            mtube(p, "shell", sub(ax, 0, v0 - dv, 0), 0.0375, 0.028, 28, bevel=0.003)
        mtube(p, "dark", sub(ax, 0, v0 - 0.222, 0), 0.04, 0.03, 28, bevel=0.003)
        mtube(p, "metal", sub(ax, 0, v0 - 0.247, 0), 0.046, 0.022, 28, bevel=0.003)
        mtube(p, "trim", sub(ax, 0, v0 - 0.266, 0), 0.047, 0.016, 28, bevel=0.002)
        mtube(p, GLASS, sub(ax, 0, v0 - CANNON_LENGTH + 0.002, 0), 0.027, 0.002, 24)
        mring(p, "metal", sub(ax, 0, v0 - CANNON_LENGTH + 0.002, 0), 0.031, 0.003, 24, 6)
    if which in ("tudo", "aletas"):
        for k in range(5):
            fin = sub(ax, 0, v0 - FIN_AT, 0, rot=(0, 90 + 72 * k, 0))
            mbox(p, "metal", sub(fin, 0.083, 0, 0, rot=(0, 0, 12)), (0.075, 0.036, 0.008), 0.006, 2)
            mbox(p, "dark", sub(fin, 0.046, 0, 0), (0.016, 0.03, 0.012), 0.003, 1)


def window_cover(p, side=1, arm=None):
    """A tampa que fecha a janela do antebraço quando ele vira canhão."""
    j = arm or SHEET_ARM
    F = limb(j["elbow"], j["wrist"], side)
    chbox(p, "shell", sub(F, -0.041, -0.17, 0), (0.014, 0.156, 0.074), 0.004)


# ======================================================================================
# As seis expressões do ecrã
# ======================================================================================
MOODS = ("calmo", "contente", "zangado", "assustado", "triste", "determinado")
FACE_PX = (512, 212)
EYE_X = 0.096


def face_pixels(mood):
    """Os olhos e a boca da ficha, desenhados em campos de distância (em metros do ecrã, x para a
    direita de quem vê). Devolve a imagem RGBA em sRGB, com as linhas de baixo para cima."""
    import numpy as np
    w, h = FACE_PX
    sx, sy = SCREEN
    X, Y = np.meshgrid((np.arange(w) + 0.5) / w * sx - sx / 2, (np.arange(h) + 0.5) / h * sy - sy / 2)

    def seg(a, b, r):
        vx, vy = b[0] - a[0], b[1] - a[1]
        t = np.clip(((X - a[0]) * vx + (Y - a[1]) * vy) / (vx * vx + vy * vy), 0.0, 1.0)
        return np.hypot(X - a[0] - t * vx, Y - a[1] - t * vy) - r

    def poly(points, r):
        return np.minimum.reduce([seg(a, b, r) for a, b in zip(points, points[1:])])

    def arc(c, rad, a0, a1, r):
        ang = np.degrees(np.arctan2(Y - c[1], X - c[0])) % 360.0
        inside = ((ang - a0) % 360.0) <= ((a1 - a0) % 360.0)
        ends = [(c[0] + rad * math.cos(math.radians(a)), c[1] + rad * math.sin(math.radians(a))) for a in (a0, a1)]
        tip = np.minimum.reduce([np.hypot(X - e[0], Y - e[1]) for e in ends]) - r
        return np.where(inside, np.abs(np.hypot(X - c[0], Y - c[1]) - rad) - r, tip)

    d = []
    for s in (-1, 1):
        ex, ey = s * EYE_X, 0.007
        if mood == "calmo":            # | |
            d.append(seg((ex, ey - 0.041), (ex, ey + 0.041), 0.0145))
        elif mood == "contente":       # ^ ^
            d.append(arc((ex, ey - 0.014), 0.031, 20, 160, 0.009))
        elif mood == "zangado":        # > <: o vértice aponta para o meio
            d.append(poly([(s * 0.122, 0.032), (s * 0.058, -0.010), (s * 0.110, -0.033)], 0.012))
        elif mood == "assustado":      # O O
            d.append(np.abs(np.hypot(X - ex, Y - ey) - 0.03) - 0.0085)
        elif mood == "triste":         # os dois olhos em «ㄥ», como na ficha
            x0 = ex - 0.048
            d.append(poly([(x0 + 0.053, 0.025), (x0, -0.0116), (x0 + 0.097, -0.0116), (x0 + 0.105, -0.002)], 0.0095))
        elif mood == "determinado":    # — —
            d.append(seg((ex - 0.036, 0.008), (ex + 0.036, 0.008), 0.011))
    if mood != "zangado":
        d.append(arc((0.003, -0.033), 0.015, 200, 340, 0.0038))
    dist = np.minimum.reduce(d)
    core = np.clip(0.5 - dist / (sx / w), 0.0, 1.0)
    halo = np.exp(-np.maximum(dist, 0.0) / 0.006) * 0.45
    glow = np.array([int(PALETTE["glow"][i:i + 2], 16) / 255 for i in (0, 2, 4)])
    base = np.array((0.035, 0.045, 0.055))
    # Reflexo do vidro: duas riscas ténues na diagonal, como se desenha um ecrã.
    u = (X / sx + 0.5) + (Y / sy + 0.5) * 0.55
    streak = (((u > 0.70) & (u < 0.76)) | ((u > 0.80) & (u < 0.815))) * 0.05
    light = np.maximum(core, halo * (1.0 - core))[..., None]
    out = np.ones((h, w, 4), dtype=np.float32)
    out[..., :3] = np.clip(base + streak[..., None] + glow * light, 0.0, 1.0)
    return out


def face_image(mood):
    name = "cara_" + mood
    img = bpy.data.images.get(name)
    if img is None:
        img = bpy.data.images.new(name, FACE_PX[0], FACE_PX[1], alpha=False)
        img.pixels.foreach_set(face_pixels(mood).ravel())
        img.pack()
    return img


# ======================================================================================
# Mota voadora
# ======================================================================================
BIKE_PALETTE = dict(PALETTE, glass="141b22")


def bike(p):
    """A mota do BIT (frente em -Z): carenagem creme em cunha com duas faixas menta na diagonal,
    quilha e entrada de ar pretas, para-brisas fumado, banco preto em dois degraus, traseira
    levantada com a grelha de lado, guiador com punhos e manetes, os apoios dos pés e os dois
    propulsores por baixo, com o anel menta aceso. Paira: a base dos propulsores a 0,30 m."""
    cowl = [(-1.02, 0.50), (-1.00, 0.61), (-0.80, 0.86), (-0.55, 0.99), (-0.36, 0.97), (-0.30, 0.74),
            (-0.36, 0.47), (-0.96, 0.45)]
    mid = [(-0.40, 0.46), (-0.40, 0.72), (0.40, 0.765), (0.42, 0.50)]
    rear = [(0.30, 0.50), (0.30, 0.78), (0.95, 0.97), (1.02, 0.93), (1.00, 0.80), (0.85, 0.66)]

    def cowl_half(y):
        return 0.23 - (y - 0.45) * 0.08

    side_hull(p, "shell", cowl, cowl_half, 0.018)
    side_hull(p, "shell", mid, lambda y: 0.20, 0.014)
    side_hull(p, "shell", rear, lambda y: 0.205 - max(0.0, y - 0.8) * 0.15, 0.016)
    # Quilha preta por baixo, de ponta a ponta, e a entrada de ar no nariz.
    side_hull(p, "dark", [(-0.96, 0.41), (-0.97, 0.52), (0.96, 0.68), (0.96, 0.56)], lambda y: 0.175, 0.01)
    # A faixa preta de baixo, que se vê de lado ao longo da carenagem.
    side_hull(p, "dark", [(-0.985, 0.45), (-0.99, 0.52), (-0.36, 0.52), (-0.37, 0.45)], lambda y: 0.234, 0.006)
    side_hull(p, "dark", [(-0.36, 0.455), (-0.36, 0.515), (0.40, 0.515), (0.40, 0.475)], lambda y: 0.204, 0.006)
    chbox(p, "dark", T(0, 0.565, -1.0), (0.34, 0.07, 0.03), 0.008)
    chbox(p, "rubber", T(0, 0.565, -1.012), (0.3, 0.045, 0.01), 0.003)
    # Para-brisas fumado na rampa de cima.
    a, b = Vector((0, 0.865, -0.79)), Vector((0, 0.992, -0.56))
    m = frame((a + b) / 2, b - a, front=(0, 1, 0.25))
    chbox(p, "glass", sub(m, 0, 0, 0.008), (0.34, (b - a).length, 0.014), 0.005)
    # Faixas menta: uma larga na carenagem da frente, outra na ilharga, por baixo do banco.
    for s in (-1, 1):
        q = [(-0.92, 0.52), (-0.76, 0.52), (-0.48, 0.93), (-0.62, 0.93)]
        patch(p, "trim", [(s * (cowl_half(y) + 0.0008), y, z) for z, y in q], (s, 0, 0), 0.0015)
        q = [(0.02, 0.50), (0.17, 0.50), (0.30, 0.74), (0.15, 0.74)]
        patch(p, "trim", [(s * 0.2008, y, z) for z, y in q], (s, 0, 0), 0.0015)
        # Grelha escura da traseira e o apoio dos pés.
        for i in range(3):
            mbox(p, "dark", T(s * 0.206, 0.852 + i * 0.016, 0.74 + i * 0.03), (0.006, 0.009, 0.2), 0.002, 1)
        chbox(p, "shell", T(s * 0.232, 0.56, 0.66), (0.065, 0.12, 0.34), 0.012)
        chbox(p, "dark", T(s * 0.233, 0.497, 0.66), (0.055, 0.02, 0.3), 0.005)
        chbox(p, "dark", T(s * 0.25, 0.47, 0.18), (0.1, 0.025, 0.13), 0.006)
        rod(p, "dark", (s * 0.16, 0.48, 0.18), (s * 0.21, 0.47, 0.18), 0.012, 8)
    # Banco: o do condutor e o de trás, mais alto.
    chbox(p, "rubber", T(0, 0.792, 0.05), (0.30, 0.07, 0.62), (0.02, 0.02, 0.0, 0.025, 0.04, 0.02))
    side_hull(p, "rubber", [(0.40, 0.80), (0.40, 0.88), (0.88, 0.985), (0.92, 0.94)], lambda y: 0.14, 0.012)
    # Guiador: coluna, mesa, barra recuada, punhos de borracha e manetes de aço.
    rod(p, "dark", (0, 0.98, -0.47), (0, 1.13, -0.44), 0.022, 12)
    chbox(p, "dark", T(0, 1.14, -0.44), (0.09, 0.04, 0.06), 0.008)
    for s in (-1, 1):
        rod(p, "dark", (0, 1.14, -0.44), (s * 0.28, 1.155, -0.39), 0.014, 10)
        mtube(p, "rubber", frame((s * 0.33, 1.157, -0.385), (s, 0.04, 0.1)), 0.022, 0.11, 14, bevel=0.004)
        rod(p, "metal", (s * 0.23, 1.158, -0.40), (s * 0.33, 1.135, -0.45), 0.005, 6)
    # Propulsores: corpo escuro, aros de aço, anel menta aceso por baixo e o miolo escuro.
    for zc in (-0.62, 0.58):
        chbox(p, "dark", T(0, 0.47, zc), (0.14, 0.09, 0.22), 0.01)
        mtube(p, "dark", T(0, 0.372, zc), 0.17, 0.14, 40, bevel=0.02)
        mring(p, "metal", T(0, 0.437, zc), 0.163, 0.012, 40, 8)
        mring(p, "metal", T(0, 0.31, zc), 0.158, 0.011, 40, 8)
        mring(p, "glow", T(0, 0.302, zc), 0.12, 0.011, 40, 8)
        mtube(p, "glow", T(0, 0.335, zc), 0.1725, 0.014, 40)
        mtube(p, "screen", T(0, 0.301, zc), 0.105, 0.004, 32)


# ======================================================================================
# O modelo: peças, ossos e materiais
# ======================================================================================
class Model:
    """As peças do robô: cada uma é um Part do kit (geometria por papel de material) presa a um osso."""

    def __init__(self):
        self.pieces = []

    def part(self, name, bone):
        p = rk.Part(name)
        self.pieces.append((name, bone, p))
        return p


def build_body(model, hands=("solta",)):
    """O BIT inteiro. `hands`: as poses de mão a construir (a primeira fica à vista; as outras
    ficam escondidas, para as poses que as pedem, como o guiador da mota)."""
    head(model.part("cabeca", "cabeca"))
    neck(model.part("pescoco", "pescoco"))
    chest(model.part("peito", "peito"))
    bellows(model.part("cintura", "cintura"))
    pelvis(model.part("bacia", "bacia"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model.part("antebraco" + sfx, "antebraco" + sfx), side)
        for pose in hands:
            hand(model.part(f"mao_{pose}{sfx}", "mao" + sfx), side, pose)
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)
    cannon(model.part("canhao.R", "antebraco.R"))
    window_cover(model.part("tampa.R", "antebraco.R"))


def set_state(objects, hand="solta", gun=False):
    """Mostra a mão pedida (e esconde as outras) e o braço direito em mão ou em canhão."""
    for ob in objects:
        name = ob.name.split("__")[0]
        hide = False
        if name.startswith("mao_"):
            pose = name[4:].rsplit(".", 1)[0]
            hide = pose != hand or (gun and name.endswith(".R"))
        elif name in ("canhao.R", "tampa.R"):
            hide = not gun
        ob.hide_render = ob.hide_viewport = hide


def bones():
    """Os ossos (nome, pai, cabeça, cauda), em coordenadas do Godot, pais antes dos filhos."""
    out = [
        ("bacia", None, Vector((0, 1.12, -0.02)), Vector((0, 1.24, -0.02))),
        ("cintura", "bacia", Vector((0, 1.24, -0.012)), Vector((0, 1.376, -0.012))),
        ("peito", "cintura", Vector((0, 1.376, 0.0)), Vector((0, 1.70, 0.01))),
        ("pescoco", "peito", Vector((0, 1.70, 0.01)), Vector((0, 1.765, 0.0))),
        ("cabeca", "pescoco", Vector((0, 1.765, 0.0)), Vector((0, 2.0, 0.0))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = foot_frame(side)
        hinge = (fm @ Vector((0, TOE_HINGE[0], TOE_HINGE[1], 1))).to_3d()
        tip = (fm @ Vector((0, -0.1, -0.27, 1))).to_3d()
        out += [
            ("braco" + sfx, "peito", sh, el),
            ("antebraco" + sfx, "braco" + sfx, el, wr),
            ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.2),
            ("coxa" + sfx, "bacia", hp, kn),
            ("canela" + sfx, "coxa" + sfx, kn, an),
            ("pe" + sfx, "canela" + sfx, an, hinge),
            ("dedos" + sfx, "pe" + sfx, hinge, tip),
        ]
    return out


def g2b(v):
    """Godot -> Blender."""
    return Vector((v[0], -v[2], v[1]))


def make_rig(spec):
    data = bpy.data.armatures.new("BIT_esqueleto")
    arm = bpy.data.objects.new("BIT_esqueleto", data)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head_, tail in spec:
        eb = data.edit_bones.new(name)
        eb.head, eb.tail = g2b(head_), g2b(tail)
        if parent:
            eb.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    arm.show_in_front = True
    return arm


INK = (0.04, 0.035, 0.05)
SHADE = (0.80, 0.78, 0.88)          # a sombra de manga a cores: suave, um pouco fria
KEY = Vector((-0.5, 0.6, -0.62))    # a luz desenhada, em relação à câmara (o Z do Cycles aponta para
                                    # a cena): de cima e da esquerda de quem vê


def toon_material(name, colour, emissive=False):
    """Cor chapada em três tons, como na ficha: luz, sombra fria e brilho, decididos pela normal
    virada para a luz desenhada (sem sombras projetadas). O traço de dentro sai na cor escura
    da própria peça."""
    mat = bpy.data.materials.new(name + "_ficha")
    mat.use_nodes = True
    base = Vector(colour)
    mat.line_color = (*(base * 0.3 + Vector(INK) * 0.6), 1.0)
    mat.diffuse_color = (*colour, 1.0)
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    if emissive:
        emit.inputs["Color"].default_value = (*colour, 1)
        return mat

    def math_node(op, a, b):
        n = nt.nodes.new("ShaderNodeMath")
        n.operation = op
        nt.links.new(a, n.inputs[0])
        n.inputs[1].default_value = b
        return n.outputs["Value"]

    def mix(factor, a, b):
        n = nt.nodes.new("ShaderNodeMix")
        n.data_type = "RGBA"
        nt.links.new(factor, n.inputs["Factor"])
        for slot, v in (("A", a), ("B", b)):
            if isinstance(v, tuple):
                n.inputs[slot].default_value = (*v, 1)
            else:
                nt.links.new(v, n.inputs[slot])
        return n.outputs["Result"]

    geometry = nt.nodes.new("ShaderNodeNewGeometry")
    to_cam = nt.nodes.new("ShaderNodeVectorTransform")
    to_cam.vector_type = "NORMAL"
    to_cam.convert_from, to_cam.convert_to = "WORLD", "CAMERA"
    nt.links.new(geometry.outputs["Normal"], to_cam.inputs["Vector"])
    facing = nt.nodes.new("ShaderNodeVectorMath")
    facing.operation = "DOT_PRODUCT"
    facing.inputs[1].default_value = KEY.normalized()
    nt.links.new(to_cam.outputs["Vector"], facing.inputs[0])
    lit = facing.outputs["Value"]
    shade = tuple(base[i] * SHADE[i] for i in range(3))
    glint = tuple(base[i] + (1.0 - base[i]) * 0.35 for i in range(3))
    colour_out = mix(math_node("LESS_THAN", lit, 0.05), tuple(colour), shade)
    colour_out = mix(math_node("GREATER_THAN", lit, 0.88), colour_out, glint)
    nt.links.new(colour_out, emit.inputs["Color"])
    return mat


def face_material(mood, style):
    """O vidro do ecrã com a expressão (textura de emissão nas UV do ecrã)."""
    mat = bpy.data.materials.new(f"cara_{mood}_{style}")
    mat.use_nodes = True
    nt = mat.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = face_image(mood)
    tex.interpolation = "Cubic"
    if style == "ficha":
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        emit = nt.nodes.new("ShaderNodeEmission")
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = face_image(mood)
        nt.links.new(tex.outputs["Color"], emit.inputs["Color"])
        nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
        mat.line_color = (*INK, 1.0)
    else:
        bsdf = nt.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = (0.004, 0.005, 0.006, 1)
        bsdf.inputs["Roughness"].default_value = 0.1
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.6
    return mat


def materials(style="estudio", mood="calmo", palette=PALETTE):
    """Um material por papel de cor, no estilo pedido: "estudio" (Cycles, físico) ou "ficha"
    (cor chapada para o traço Freestyle). O papel "face" é o ecrã com a expressão."""
    mats = {}
    for role, value in palette.items():
        rgb = rk.hex_rgb(value)
        if style == "ficha":
            mats[role] = toon_material(role, rgb, emissive=role == "glow")
            continue
        mat = bpy.data.materials.new(role)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = (*rgb, 1)
        bsdf.inputs["Roughness"].default_value = {"metal": 0.38, "screen": 0.08, "rubber": 0.75,
                                                  "label": 0.7, "dark": 0.5, "glass": 0.05}.get(role, 0.42)
        bsdf.inputs["Metallic"].default_value = 0.55 if role == "metal" else 0.0
        if role == "glow":
            bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
            bsdf.inputs["Emission Strength"].default_value = 1.2
        mats[role] = mat
    mats["face"] = face_material(mood, style)
    return mats


def make_objects(model, mats, arm=None, collection=None):
    made = []
    coll = collection or bpy.context.collection
    for name, bone, p in model.pieces:
        for role, me in p.meshes.items():
            me.set_sharp_from_angle(angle=math.radians(40))   # o mesmo ângulo do kit do jogo
            me.materials.append(mats[role])
            ob = bpy.data.objects.new(f"{name}__{role}", me)
            coll.objects.link(ob)
            if arm is not None:
                b = arm.data.bones[bone]
                ob.parent = arm
                ob.parent_type = "BONE"
                ob.parent_bone = bone
                ob.matrix_parent_inverse = (arm.matrix_world @ b.matrix_local @
                                            Matrix.Translation((0, b.length, 0))).inverted()
            made.append(ob)
    return made


# ======================================================================================
# Renders
# ======================================================================================
def studio_world(strength=0.45, colour=(0.62, 0.64, 0.67)):
    scene = bpy.context.scene
    world = bpy.data.worlds.new("Mundo")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (*colour, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = strength
    scene.world = world
    for loc, power in (((-3, 5, 6), 420), ((4, 3, 3), 160), ((0, -5, 4), 160)):
        light = bpy.data.objects.new("Luz", bpy.data.lights.new("Luz", "AREA"))
        light.data.energy = power
        light.data.size = 5
        light.location = loc
        light.rotation_euler = (Vector((0, 0, 1.0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        bpy.context.collection.objects.link(light)


def cycles(width, height, samples=24, transparent=True):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = transparent
    scene.view_settings.view_transform = "AgX"


def render_views(prefix, scale=2):
    """Frente, lado esquerdo e costas, ortográficas a 250 px por metro (vezes `scale`), com o
    chão na última linha da imagem: põem-se por cima das vistas da ficha à mesma escala."""
    scene = bpy.context.scene
    cycles(320 * scale, 600 * scale, 32)
    studio_world()
    cam = bpy.data.objects.new("Camara", bpy.data.cameras.new("Camara"))
    bpy.context.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.sensor_fit = "VERTICAL"
    cam.data.ortho_scale = 2.4
    scene.camera = cam
    views = {"frente": ((0, 8, 1.2), (90, 0, 180)), "lado": ((-8, 0, 1.2), (90, 0, -90)),
             "costas": ((0, -8, 1.2), (90, 0, 0))}
    for name, (loc, rot) in views.items():
        cam.location = loc
        cam.rotation_euler = tuple(math.radians(a) for a in rot)
        scene.render.filepath = f"{prefix}-{name}.png"
        bpy.ops.render.render(write_still=True)
        print("VISTA", scene.render.filepath)


# ======================================================================================
# Poses
# ======================================================================================
def b2g(v):
    """Blender -> Godot."""
    return Vector((v[0], v[2], -v[1]))


def pose(arm, rotations=None, aims=None, offset=None, rolls=None):
    """Põe o esqueleto numa pose. `rotations`: {osso: [(eixo, graus), ...]} à volta da cabeça do
    osso, em eixos do mundo (Godot) do repouso; `aims`: {osso: direção (Godot)} para onde o osso
    fica a apontar, depois de os pais se mexerem (sem torcer); `offset`: deslocação da bacia;
    `rolls`: {osso: graus} torce à volta da sua direção um osso que está em `aims`."""
    rotations, aims, rolls = rotations or {}, aims or {}, rolls or {}
    posed = {}
    for b in arm.data.bones:
        rest = b.matrix_local
        head_ = rest.translation.copy()
        delta = posed[b.parent.name] @ b.parent.matrix_local.inverted() if b.parent else Matrix.Identity(4)
        if b.parent is None and offset is not None:
            delta = Matrix.Translation(g2b(offset)) @ delta
        r = Matrix.Identity(3)
        for axis, deg in rotations.get(b.name, ()):
            r = Matrix.Rotation(math.radians(deg), 3, g2b(axis)) @ r
        if b.name in aims:
            rest_dir = (b.tail_local - b.head_local).normalized()
            want = (delta.to_3x3().inverted() @ g2b(aims[b.name])).normalized()
            r = Matrix.Rotation(math.radians(rolls.get(b.name, 0)), 3, want) @ rest_dir.rotation_difference(want).to_matrix()
        posed[b.name] = delta @ Matrix.Translation(head_) @ r.to_4x4() @ Matrix.Translation(-head_) @ rest
        arm.pose.bones[b.name].matrix = posed[b.name]
        bpy.context.view_layer.update()
    return posed


def two_bone(a, c, l1, l2, pole):
    """A junta do meio (joelho, cotovelo) de uma cadeia de dois ossos de `a` a `c`, a dobrar para `pole`."""
    a, c, pole = Vector(a), Vector(c), Vector(pole)
    d = min((c - a).length, l1 + l2 - 1e-4)
    n = (c - a).normalized()
    x = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    h = math.sqrt(max(l1 * l1 - x * x, 0.0))
    m = (pole - n * pole.dot(n)).normalized()
    return a + n * x + m * h


SEAT = Vector((0.0, 0.905, 0.10))               # a anca do BIT sentado na mota
GRIP = Vector((0.33, 1.157, -0.385))            # o punho direito do guiador
PEG = Vector((0.27, 0.62, 0.20))                # o tornozelo direito com o pé no apoio


def riding_pose(arm):
    """O BIT montado: sentado no banco, inclinado para a frente, a cabeça levantada, as mãos nos
    punhos do guiador e os pés nos apoios."""
    off = SEAT - Vector((0.0, 1.12, -0.02))
    rots = {"cintura": [((1, 0, 0), -16)], "pescoco": [((1, 0, 0), 12)]}
    posed = pose(arm, rots, offset=off)
    aims = {}
    for side, sfx in ((1, ".R"), (-1, ".L")):
        hip = b2g(posed["coxa" + sfx].translation)
        ankle = mirror(PEG, side)
        knee = two_bone(hip, ankle, (HIP - KNEE).length, (KNEE - ANKLE).length, Vector((side * 0.9, 0.3, -1.0)))
        aims["coxa" + sfx] = knee - hip
        aims["canela" + sfx] = ankle - knee
        for name in ("pe", "dedos"):
            b = arm.data.bones[name + sfx]
            aims[name + sfx] = b2g(b.tail_local - b.head_local)
        sh = b2g(posed["braco" + sfx].translation)
        grip = mirror(GRIP, side)
        wrist = grip + Vector((0.0, 0.035, 0.075))
        elbow = two_bone(sh, wrist, (SHOULDER - ELBOW).length, (ELBOW - WRIST).length, Vector((side * 0.7, -0.5, 0.5)))
        aims["braco" + sfx] = elbow - sh
        aims["antebraco" + sfx] = wrist - elbow
        aims["mao" + sfx] = grip - wrist + Vector((0.0, -0.02, 0.0))
    pose(arm, rots, aims, offset=off)


# ======================================================================================
# Folha no estilo da ficha (cor chapada + traço Freestyle) e renders de estúdio
# ======================================================================================
def inks(scene, outer=2.6, inner=1.2):
    """Dois traços: o contorno de fora, grosso e caligráfico, e o de dentro, fino, na cor escura
    de cada peça."""
    scene.render.use_freestyle = True
    scene.render.line_thickness_mode = "ABSOLUTE"
    scene.render.line_thickness = 1.0
    settings = scene.view_layers[0].freestyle_settings
    settings.crease_angle = math.radians(142)
    settings.use_smoothness = True
    sets = settings.linesets
    while len(sets) < 2:
        sets.new("traço")
    flags = ("select_silhouette", "select_border", "select_crease", "select_contour", "select_external_contour")
    for k, ls in enumerate(sets[:2]):
        ls.show_render = True
        ls.select_by_visibility = True
        ls.select_by_edge_types = True
        for flag in flags:
            setattr(ls, flag, False)
        style = bpy.data.linestyles.new("fora" if k == 0 else "dentro")
        ls.linestyle = style
        style.color = INK
        style.chaining = "PLAIN"
    sets[0].select_external_contour = True
    for flag in flags[:4]:
        setattr(sets[1], flag, True)
    fora, dentro = sets[0].linestyle, sets[1].linestyle
    fora.thickness = outer
    pen = fora.thickness_modifiers.new("pena", "CALLIGRAPHY")
    pen.orientation = math.radians(50)
    pen.thickness_min, pen.thickness_max = outer * 0.55, outer
    dentro.thickness = inner
    try:
        tint = dentro.color_modifiers.new("tinta da peça", "MATERIAL")
        tint.material_attribute = "LINE"
    except (TypeError, AttributeError, RuntimeError):
        pass


def toon_stage(width, height, outer=2.6, inner=1.2):
    scene = bpy.context.scene
    cycles(width, height, 6)
    scene.cycles.max_bounces = 0
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    inks(scene, outer, inner)


def camera(ortho=None, lens=50.0):
    cam = bpy.data.objects.new("Camara", bpy.data.cameras.new("Camara"))
    bpy.context.collection.objects.link(cam)
    if ortho:
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = ortho
    else:
        cam.data.lens = lens
    cam.data.sensor_fit = "VERTICAL"
    cam.data.clip_end = 100.0
    bpy.context.scene.camera = cam
    return cam


def aim(cam, target, direction, dist=8.0, up=(0, 1, 0), roll=0.0):
    """Câmara a olhar para `target` vinda de `direction` (Godot), com `up` para cima e rodada
    `roll` graus no próprio eixo."""
    t, d = g2b(target), g2b(direction).normalized()
    cam.location = t + d * dist
    upb = g2b(up)
    y = (upb - d * upb.dot(d)).normalized()
    x = y.cross(d)
    rot = Matrix((x, y, d)).transposed()
    if roll:
        rot = rot @ Matrix.Rotation(math.radians(roll), 3, "Z")
    cam.rotation_euler = rot.to_euler()


def shot(path):
    bpy.context.scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    print("RENDER", path)


def show(objects, keep):
    """Esconde nos renders tudo o que não passa no filtro `keep(nome)` (sem mexer nas mãos e no
    canhão escondidos pelo estado)."""
    for ob in objects:
        if not keep(ob.name.split("__")[0]):
            ob.hide_render = True


def compose(entries, size, path):
    """Junta os renders (ficheiro, x, y a partir de cima) numa folha branca."""
    import numpy as np
    w, h = size
    canvas = np.ones((h, w, 4), dtype=np.float32)
    for file, x, y in entries:
        img = bpy.data.images.load(str(file))
        iw, ih = img.size
        px = np.empty(iw * ih * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape(ih, iw, 4)
        y0 = h - y - ih
        region = canvas[y0:y0 + ih, x:x + iw]
        a = px[..., 3:4]
        region[..., :3] = region[..., :3] * (1.0 - a) + px[..., :3] * a
        bpy.data.images.remove(img)
    out = bpy.data.images.new("folha", w, h, alpha=False)
    out.pixels.foreach_set(canvas.ravel())
    out.filepath_raw = str(path)
    out.file_format = "PNG"
    out.save()
    print("FOLHA", path)


def build_scene(style, mood="calmo"):
    """O BIT (com esqueleto, as três mãos e o canhão) e a mota, no estilo pedido."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    model = Model()
    build_body(model, hands=("solta", "aberta", "guiador"))
    mats = materials(style, mood)
    arm = make_rig(bones())
    objs = make_objects(model, mats, arm)
    set_state(objs, "solta")
    bm = Model()
    bike(bm.part("mota", None))
    bike_objs = make_objects(bm, materials(style, mood, BIKE_PALETTE))
    return objs, bike_objs, arm, mats


def set_mood(mats, mood):
    for node in mats["face"].node_tree.nodes:
        if node.type == "TEX_IMAGE":
            node.image = face_image(mood)


def reset_visibility(objs, bike_objs, hand="solta", gun=False, bike_on=False, bot_on=True):
    set_state(objs, hand, gun)
    for ob in objs:
        if not bot_on:
            ob.hide_render = True
    for ob in bike_objs:
        ob.hide_render = not bike_on


VIEWS = {"frente": (0, 0, -1), "lado": (-1, 0, 0), "costas": (0, 0, 1), "tres_quartos": (-0.6, 0.0, -0.8)}


def folha(outdir):
    """As imagens da folha no estilo da ficha (frente, lado, costas, 3/4, as seis expressões,
    o antebraço em mão e em canhão e a mota) e a folha montada, com a disposição da ficha."""
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    objs, bike_objs, arm, mats = build_scene("ficha")
    entries = []
    # As quatro vistas, ortográficas, à escala da ficha (cerca de 435 px por metro).
    toon_stage(380, 980)
    cam = camera(ortho=2.25)
    reset_visibility(objs, bike_objs)
    for i, (name, d) in enumerate(VIEWS.items()):
        aim(cam, (0, 1.11, 0), d)
        shot(out / f"vista-{name}.png")
        entries.append((out / f"vista-{name}.png", 30 + i * 402, 20))
    # As seis expressões: a cabeça de frente, com o pescoço e o cimo do peito.
    toon_stage(260, 300, 2.0, 1.0)
    cam.data.ortho_scale = 0.70
    for i, mood in enumerate(MOODS):
        set_mood(mats, mood)
        aim(cam, (-0.005, 1.865, 0), (0, 0, -1))
        shot(out / f"cara-{mood}.png")
        entries.append((out / f"cara-{mood}.png", 18 + i * 267, 1050))
    set_mood(mats, "calmo")
    # O antebraço direito sozinho, na diagonal: com a mão aberta e em canhão.
    toon_stage(390, 560, 2.4, 1.1)
    cam.data.ortho_scale = 0.72
    axis = ELBOW - WRIST
    pose(arm, {"mao.R": [(tuple(axis), 95)]})       # as costas da mão viradas para quem vê
    for i, gun in enumerate((False, True)):
        reset_visibility(objs, bike_objs, "aberta", gun)
        show(objs, lambda n: n.startswith(("antebraco.R", "mao_aberta.R", "canhao.R", "tampa.R")))
        aim(cam, WRIST + axis.normalized() * 0.03, (-0.72, -0.3, -0.62), up=axis, roll=40)
        name = "antebraco-canhao" if gun else "antebraco-mao"
        shot(out / f"{name}.png")
        entries.append((out / f"{name}.png", 10 + i * 390, 1430))
    pose(arm)
    # A mota, a três quartos pela frente e pela esquerda.
    reset_visibility(objs, bike_objs, bike_on=True, bot_on=False)
    toon_stage(820, 540, 2.4, 1.1)
    cam = camera(lens=50)
    aim(cam, (0, 0.70, 0.0), (-0.86, 0.24, -0.46), dist=3.7)
    shot(out / "mota.png")
    entries.append((out / "mota.png", 800, 1450))
    compose(entries, (1632, 2048), out / "folha.png")
    # E o BIT montado na mota (não está na ficha: mostra que as medidas servem).
    reset_visibility(objs, bike_objs, "guiador", bike_on=True)
    riding_pose(arm)
    toon_stage(1000, 800, 2.4, 1.1)
    aim(cam, (0, 0.98, 0.0), (-0.84, 0.26, -0.48), dist=5.6)
    shot(out / "montado.png")


def estudio(outdir):
    """Renders de estúdio (Cycles): o BIT a 3/4 pela frente e por trás, a mota e o BIT montado."""
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    objs, bike_objs, arm, mats = build_scene("estudio")
    scene = bpy.context.scene
    cycles(900, 1200, 96, transparent=False)
    scene.cycles.use_denoising = True
    scene.view_settings.look = "AgX - Medium High Contrast"
    studio_world(0.55, (0.86, 0.87, 0.88))
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
    floor = bpy.context.active_object
    fm = bpy.data.materials.new("chao")
    fm.use_nodes = True
    fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.82, 0.83, 0.84, 1)
    floor.data.materials.append(fm)
    floor.is_shadow_catcher = True
    cam = camera(lens=70)
    reset_visibility(objs, bike_objs)
    for name, d in (("frente", (-0.55, 0.12, -0.83)), ("costas", (0.6, 0.15, 0.78))):
        aim(cam, (0, 1.08, 0), d, dist=7.6)
        shot(out / f"estudio-{name}.png")
    scene.render.resolution_x, scene.render.resolution_y = 1400, 900
    reset_visibility(objs, bike_objs, bike_on=True, bot_on=False)
    aim(cam, (0, 0.66, 0.02), (-0.8, 0.3, -0.52), dist=7.0)
    shot(out / "estudio-mota.png")
    reset_visibility(objs, bike_objs, "guiador", bike_on=True)
    riding_pose(arm)
    aim(cam, (0, 1.0, -0.05), (-0.82, 0.28, -0.5), dist=8.6)
    shot(out / "estudio-montado.png")


# Grandes planos dos pormenores: (nome, alvo, direção de onde se olha, distância, canhão à vista).
CLOSE_UPS = (
    ("cabeca", (0.24, 1.84, 0.05), (0.85, 0.05, 0.52), 0.85, False),
    ("pescoco", (0.0, 1.735, 0.03), (0.5, 0.1, 0.86), 0.85, False),
    ("cintura", (0.0, 1.30, 0.0), (0.62, 0.12, 0.78), 1.25, False),
    ("anca", (0.19, 1.11, -0.02), (0.72, 0.15, -0.68), 0.85, False),
    ("ombro", (0.28, 1.47, 0.02), (0.78, 0.18, -0.6), 1.15, False),
    ("antebraco", (-0.31, 1.19, 0.015), (0.5, 0.12, -0.86), 0.95, False),
    ("canhao", (0.31, 1.19, -0.01), (-0.45, 0.15, -0.88), 1.05, True),
    ("anca_joelho", (0.15, 0.9, 0.0), (-0.3, 0.1, -0.95), 1.55, False),
    ("joelho_costas", (0.17, 0.52, 0.05), (0.42, 0.15, 0.9), 1.45, False),
    ("tornozelo", (0.2, 0.17, 0.0), (0.62, 0.25, -0.74), 0.95, False),
)


def perto(outdir, names=(), size=900, samples=64):
    """Grandes planos (Cycles) dos fios, das ligações e das anilhas."""
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    objs, bike_objs, arm, mats = build_scene("estudio")
    scene = bpy.context.scene
    cycles(size, size, samples, transparent=False)
    scene.cycles.use_denoising = True
    scene.view_settings.look = "AgX - Medium High Contrast"
    studio_world(0.55, (0.86, 0.87, 0.88))
    cam = camera(lens=70)
    for name, target, direction, dist, gun in CLOSE_UPS:
        if names and name not in names:
            continue
        reset_visibility(objs, bike_objs, gun=gun)
        aim(cam, target, direction, dist=dist)
        shot(out / f"perto-{name}.png")


def save_blend(path):
    """O modelo para abrir no Blender: o BIT com o esqueleto na pose da ficha (as outras mãos e
    o canhão escondidos, prontos a mostrar) e a mota ao lado."""
    objs, bike_objs, arm, mats = build_scene("estudio")
    for ob in bike_objs:
        ob.location.x += 1.6
    for ob in objs + bike_objs:
        ob.hide_viewport = ob.hide_render
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(path).resolve()), compress=True)
    print("BLEND", path)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    cmd = args[0] if args else "vistas"
    if cmd == "vistas":
        build_scene("estudio")
        for ob in bpy.data.objects:
            if ob.name.startswith("mota"):
                ob.hide_render = True
        render_views(args[1])
    elif cmd == "folha":
        folha(args[1])
    elif cmd == "estudio":
        estudio(args[1])
    elif cmd == "blend":
        save_blend(args[1])
    elif cmd == "perto":
        perto(args[1], args[2:], int(os.environ.get("PERTO_PX", "900")))
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
