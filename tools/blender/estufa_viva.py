"""A ESTUFA VIVA, o mapa do TÁTICO (5 contra 5 em 1.ª pessoa), feita de raiz com as peças da arena da Estufa.

    python3 tools/blender/estufa_viva.py -- ver <pasta> <olho> [olho ...]     imagens de prova (os olhos estão em OLHOS)
    python3 tools/blender/estufa_viva.py -- dados                             só art/fps/estufa/estufa.json (sólidos, peças, alturas)
    python3 tools/blender/estufa_viva.py -- cozer pecas|obra|casas|chao [amostras] [lado]    a luz cozida e a malha de cada parte
    python3 tools/blender/estufa_viva.py -- palacio                           a cobertura de ferro e vidro, a água e o chão (sem cozer)

A planta está em estufa_planta.py e as peças que se repetem em estufa_pecas.py. Aqui y é o norte e z a altura; no jogo é x, z, -y."""
import json
import math
import os
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np  # noqa: E402
import bpy  # noqa: E402
import bmesh  # noqa: E402
from bpy_extras import bmesh_utils  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
import arena_base as A  # noqa: E402
import cenario_kit as K  # noqa: E402
import estufa_casas  # noqa: E402
import estufa_pecas as E  # noqa: E402
import estufa_planta as P  # noqa: E402
import fps_doca as D  # noqa: E402
from cenario_kit import ball, box, cyl, lathe, mat, place, prism, sheet, torus, tube  # noqa: E402
from cenarios import ripa, vaso  # noqa: E402

OUT = K.ROOT / "art" / "fps" / "estufa"
PI, TAU = math.pi, math.tau
DICE = random.Random(11)
SOLIDS = D.SOLIDS
POSTAS = {}                                 # peça -> [[x, y, z, volta, sx, sy, sz]]
AGUAS = []                                  # [contorno ou malha, altura, género]
VIDRINHOS = []                              # os vidros transparentes das casas
LETREIROS = []


def r3(*v):
    return [round(float(x), 3) for x in v]


def solido(c, s, m="b", yaw=0.0, l=1):
    D.solid(c, s, m, yaw, l)


def casco(pts, z0, z1, m="b", l=1):
    """Um prisma convexo: contorno (x, y) e as alturas."""
    SOLIDS.append({"h": [r3(x, z, -y) for x, y in pts for z in (z0, z1)], "m": m, "l": l})


def rampa(x0, x1, y0, y1, z0, z1, m="b", fundo=0.5):
    SOLIDS.append({"h": [r3(x, z - t, -y) for x in (x0, x1) for y, z in ((y0, z0), (y1, z1)) for t in (0.0, fundo)], "m": m, "l": 1})


def rampa_x(x0, x1, y0, y1, z0, z1, m="w", fundo=0.5):
    SOLIDS.append({"h": [r3(x, z - t, -y) for y in (y0, y1) for x, z in ((x0, z0), (x1, z1)) for t in (0.0, fundo)], "m": m, "l": 1})


def roda_pts(c, r, n, a0=0.0):
    return [(c[0] + r * math.cos(a0 + TAU * k / n), c[1] + r * math.sin(a0 + TAU * k / n)) for k in range(n)]


# O corpo de cada peça, no seu referencial: (centro, tamanho, som[, camada])
CORPO = {
    "floreira": [((0, 0, 0.55), (2.0, 0.95, 1.10), "w")], "vaso_buxo": [((0, 0, 1.0), (1.32, 1.32, 2.0), "b")], "vaso_flor": [((0, 0, 0.3), (0.78, 0.78, 0.62), "b")],
    "candeeiro": [((0, 0, 1.6), (0.24, 0.24, 3.2), "m")], "pilar": [((0, 0, 0.72), (0.58, 0.58, 1.44), "b")], "bancada": [((0, 0, 0.47), (3.0, 1.12, 0.94), "w")],
    "carrinho": [((0, -0.05, 0.5), (1.25, 1.9, 0.95), "w")], "caixote": [((0, 0, 0.58), (1.15, 1.15, 1.16), "w")], "caixote2": [((0, 0, 0.45), (0.9, 0.9, 0.9), "w")],
    "banco": [((0, 0, 0.24), (2.1, 0.58, 0.48), "w"), ((0, 0.27, 0.72), (2.1, 0.12, 0.5), "w")], "coluna": [((0, 0, 0.3), (0.84, 0.84, 0.6), "b"), ((0, 0, 6.5), (0.36, 0.36, 13.0), "m")],
    "palma_a": [((0.06, 0, 1.4), (0.32, 0.32, 2.8), "w")], "palma_b": [((0.12, 0, 1.6), (0.38, 0.38, 3.2), "w")], "palma_c": [((0.05, 0, 1.7), (0.46, 0.46, 3.4), "w")],
    "banana_a": [((0, 0, 0.7), (0.28, 0.28, 1.4), "w")], "banana_b": [((0, 0, 1.1), (0.30, 0.30, 2.2), "w")], "buxo": [((0, 0, 0.46), (0.86, 0.86, 0.92), "w")],
    "grade": [((0, 0, 0.55), (2.0, 0.12, 1.1), "m", 2)], "pergola": [((-3.0, 0, 1.0), (0.2, 1.1, 2.0), "m"), ((3.0, 0, 1.0), (0.2, 1.1, 2.0), "m")],
}
CORPO["floreira_b"] = CORPO["floreira"]
CORPO["vaso_palma"] = [((0, 0, 0.62), (1.26, 1.26, 1.24), "w"), ((0, 0, 2.2), (0.30, 0.30, 2.0), "w")]
CORPO["placa"] = [((0, 0, 1.3), (0.16, 0.16, 2.6), "m")]


def poe(kind, x, y, z=None, yaw=0.0, s=1.0, sx=None, corpo=True):
    if z is None:
        z = P.chao(x, y)
        z = P.terreno(x, y) if z is None else z
    sx = s if sx is None else sx
    POSTAS.setdefault(kind, []).append([x, y, z, yaw, sx, s, s])
    if corpo and kind == "deposito":
        casco(roda_pts((x, y), 1.14, 10), z, z + 3.1, "m")
        casco(roda_pts((x, y), 1.40, 10), z - 0.2, z + 0.26, "b")
    elif corpo and kind in CORPO:
        m = Matrix.Rotation(yaw, 3, "Z")
        for c, size, som, *l in CORPO[kind]:
            q = m @ Vector((c[0] * sx, c[1] * s, c[2] * s))
            solido((x + q.x, y + q.y, z + q.z), (size[0] * sx, size[1] * s, size[2] * s), som, yaw, l[0] if l else 1)


def virado(para):
    """A volta que põe a frente de uma peça (-y) virada para `para`."""
    return math.atan2(para[0], -para[1])


def fila(kinds, a, b, w, para, z=0.0, corpo=False):
    """Módulos de `w` metros de `a` a `b`, com a frente virada para `para`; `kinds` = nome ou função do número."""
    a, b = Vector(a), Vector(b)
    d = b - a
    n = max(1, round(d.length / w))
    k = d.length / (n * w)
    yaw = virado(para)
    for i in range(n):
        q = a + d * ((i + 0.5) / n)
        name = kinds(i, n, q) if callable(kinds) else kinds
        if name:
            poe(name, q.x, q.y, P.terreno(q.x, q.y) + z if z is None else z, yaw, 1.0, k, corpo)


# ------------------------------------------------------------------------------------------------
# As paredes: o palácio e os talhões
# ------------------------------------------------------------------------------------------------
def palacio():
    pts = P.PALACIO
    for a, b in zip(pts, pts[1:] + pts[:1]):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        n = Vector((-d.y, d.x))
        if n.dot(-(a + b) / 2) < 0:
            n = -n
        mid = (a + b) / 2 - n * 0.45
        solido((mid.x, mid.y, 5.0), ((b - a).length + 1.0, 0.9, 16.0), "b", math.atan2(d.y, d.x))
        meio = {(0, 1): (0.0, None), (0, -1): (0.0, None), (1, 0): (None, 21.0), (-1, 0): (None, 21.0)}.get((round(-n.x), round(-n.y)))
        total = (b - a).length
        mods = round(total / 3.0)
        k = total / (3.0 * mods)
        yaw = virado(n)
        if meio:
            at = Vector((meio[0] if meio[0] is not None else a.x, meio[1] if meio[1] is not None else a.y))
            along = (at - a).dot(d) / (3.0 * k)
            first = round(along - 2.0)
            c = a + d * (first + 2.0) * 3.0 * k
            poe("arco", c.x, c.y, min(0.0, P.terreno(c.x, c.y)), yaw, 1.0, k, False)
        for i in range(mods):
            if meio and first <= i < first + 4:
                continue
            q = a + d * ((i + 0.5) * 3.0 * k)
            inside = q + n * 0.4
            z = P.chao(inside.x, inside.y)
            poe("fachada", q.x, q.y, 0.0, yaw, 1.0, k, False)
            if z is not None and z < -0.1:
                box((3.0 * k + 0.02, 0.5, -z + 0.35), (q.x, q.y, (z - 0.3) / 2), M.muro, rot=(0, 0, yaw), bevel=0)


def _canto_vivo(poly, lados, i):
    """Se o canto `i` de um talhão se vê (dois lados livres e bem dobrados), os dois lados que lá se juntam."""
    par = lados[i - 1] + lados[i]
    if "-" in par:
        return ""
    a, b, c = (Vector(poly[(i + k) % len(poly)]) for k in (-1, 0, 1))
    return par if (b - a).angle(c - b) > 0.87 else ""


def _ao_pe_de_sala(q, longe=8.5):
    return any(math.dist(q, c) < longe for c, _r in P.SALAS.values())


def talhoes():
    for name, poly, lados in P.TALHOES:
        for i, (a, b) in enumerate(zip(poly, poly[1:] + poly[:1])):
            kind = lados[i]
            if kind == "-":
                continue
            a, b = Vector(a), Vector(b)
            d = (b - a).normalized()
            n = Vector((-d.y, d.x))
            m = (a + b) / 2
            if P.dentro((m.x + n.x * 0.05, m.y + n.y * 0.05), poly):
                n = -n
            c = m - n * 0.30
            solido((c.x, c.y, 1.6), ((b - a).length + 0.35, 0.6, 6.4), "b" if kind == "v" else "w", math.atan2(d.y, d.x))
            total = (b - a).length
            mods = max(1, round(total / 2.0))
            k = total / (2.0 * mods)
            for j in range(mods):
                q = a + d * ((j + 0.5) * 2.0 * k)
                f = q + n * 0.5
                z = P.chao(f.x, f.y)
                z = 0.0 if z is None else z
                if kind == "v":
                    poe("vidraca_b" if (j * 7 + i * 3) % 5 in (1, 4) else "vidraca_a", q.x, q.y, z, virado(n), 1.0, k, False)
                else:
                    poe("sebe_b" if (j * 5 + i) % 4 == 1 else "sebe_a", q.x, q.y, z, virado(n), 1.0, k, False)
                    if _ao_pe_de_sala(q, 12.5):       # daqui vê-se por trás
                        p = q - n * 1.17
                        poe("sebe_tras", p.x, p.y, z, virado(-n), 1.0, k, False)
            for ponta, fora, fim, meio in ((i, -d, a, 0.5), ((i + 1) % len(poly), d, b, mods - 0.5)):
                kind == "v" and DICE.random()               # (o sorteio das plantas conta com isto)
                par = _canto_vivo(poly, lados, ponta)
                if not par:
                    if kind == "m" and lados[ponta - 1] + lados[ponta] in ("m-", "-m") and _ao_pe_de_sala(fim):
                        p = fim - n * 0.72
                        poe("sebe_fim", p.x, p.y, 0.0, virado(fora), 1.0, 1.0, False)
                    continue
                f = a + d * (meio * 2.0 * k) + n * 0.5
                z = P.chao(f.x, f.y) or 0.0
                if kind == "m":
                    p = fim - n * 0.72
                    poe("sebe_fim", p.x, p.y, z, virado(fora), 1.0, 1.0, False)
                if fora == d:
                    poe("canto" if par == "mm" else "canto_liso", fim.x, fim.y, z, 0.0, 1.0, 1.0, False)
        # O que se vê por cima dos muros.
        xs, ys = [p[0] for p in poly], [p[1] for p in poly]
        done = []
        area = abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, poly[1:] + poly[:1]))) / 2
        want = int(area / 11.0) + 2
        for _ in range(4000):
            if len(done) >= want:
                break
            q = (DICE.uniform(min(xs), max(xs)), DICE.uniform(min(ys), max(ys)))
            edge = min(P.linha(q, [a, b]) for a, b in zip(poly, poly[1:] + poly[:1]))
            if not P.dentro(q, poly) or edge < 1.3 or any(math.dist(q, r) < 2.9 for r in done):
                continue
            done.append(q)
            r = DICE.random()
            kind = "palma_b" if r < 0.34 else "palma_c" if r < 0.55 else "palma_a" if r < 0.66 else "banana_b"
            poe(kind, q[0], q[1], 1.4 if kind == "banana_b" else 0.6, DICE.uniform(0, TAU), DICE.uniform(0.88, 1.18), None, False)


# ------------------------------------------------------------------------------------------------
# A obra de pedra: patamares, escadas, a ilha da rotunda, o lago, a fonte, o coreto, o estrado e o ribeiro
# ------------------------------------------------------------------------------------------------
def muro_baixo(x0, x1, y, z0, z1, para=-1):
    """O muro de um patamar, virado a sul, com pilastras, capeado e grade por cima."""
    w = x1 - x0
    box((w, 0.5, z1 - z0 + 0.3), ((x0 + x1) / 2, y + 0.25, (z0 + z1 - 0.3) / 2), M.muro, bevel=0)
    box((w, 0.66, 0.12), ((x0 + x1) / 2, y + 0.24, z1 + 0.02), M.branco, bevel=0.02, seg=1)
    box((w, 0.60, 0.16), ((x0 + x1) / 2, y + 0.23, z0 + 0.06), M.pedra, bevel=0.02, seg=1)
    n = max(1, round(w / 2.6))
    for k in range(n + 1):
        box((0.36, 0.14, z1 - z0 - 0.04), (x0 + w * k / n, y - 0.05, (z0 + z1) / 2), M.pedra, bevel=0.02, seg=1)
    if z1 - z0 > 1.4:
        for k in range(n):
            x = x0 + w * (k + 0.5) / n
            E.arcozinho(x, z0 + 0.75, 0.55, y - 0.03, 0.045, M.pedra, 10, 6)
            sheet(lambda u, v, x=x: (x + 0.52 * v * math.cos(PI * u), y - 0.012, z0 + 0.75 + 0.52 * v * math.sin(PI * u)), 10, 1, M.vidro)
    fila("grade", (x0, y + 0.22), (x1, y + 0.22), 2.0, (0, -1), z1 + 0.08, True)


def degraus(eixo, a, b, p, q, z0, z1, m, nariz, alto=0.165):
    """Degraus de `a` a `b` ao longo de `eixo`: só os espelhos e os cobertores que se veem, e o focinho claro de cada um."""
    n = max(2, round(abs(z1 - z0) / alto))
    up = z1 > z0
    bm = bmesh.new()

    def pt(u, v, z):
        return bm.verts.new((v, u, z) if eixo == "y" else (u, v, z))

    def face(quatro, para):
        f = bm.faces.new([pt(*k) for k in quatro])
        f.normal_update()
        if f.normal.dot(Vector(para)) < 0:
            f.normal_flip()
    s = 1 if up else -1
    for i in range(n):
        ua, ub = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
        z = z0 + (z1 - z0) * ((i + 1) / n if up else i / n)
        baixo = z - abs(z1 - z0) / n
        face([(ua, p, z), (ub, p, z), (ub, q, z), (ua, q, z)], (0, 0, 1))
        uu = ua if up else ub
        face([(uu, p, baixo), (uu, q, baixo), (uu, q, z), (uu, p, z)], (0, -s, 0) if eixo == "y" else (-s, 0, 0))
        c = (uu + s * 0.02, (p + q) / 2, z - 0.020)
        size = (0.09, q - p, 0.05)
        box(size if eixo == "x" else (size[1], size[0], size[2]), c if eixo == "x" else (c[1], c[0], c[2]), nariz, bevel=0)
    me = bpy.data.meshes.new("degraus")
    bm.to_mesh(me)
    bm.free()
    me["folha"] = False
    K._dress(me, m, "fixo", 1.1, 0.0, Matrix.Identity(4), None)


def escada(x0, x1, y0, y1, z0, z1, globos=True, guardas=True):
    """Uma escadaria ao longo de y: degraus à vista, rampa para andar."""
    up = z1 > z0
    g = 0.38 if guardas else 0.0
    degraus("y", y0, y1, x0 + g, x1 - g, z0, z1, M.pedra, M.branco)
    rampa(x0, x1, y0, y1, z0, z1)
    if not guardas:
        return
    for s, x in ((-1, x0 + g / 2), (1, x1 - g / 2)):
        def perfil(a, b, h0, h1, w, m):
            bm = bmesh.new()
            v = [bm.verts.new((x + sx * w / 2, y, z)) for sx in (-1, 1) for y, z in ((a[0], a[1] + h0), (b[0], b[1] + h0), (b[0], b[1] + h1), (a[0], a[1] + h1))]
            for q in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (3, 2, 6, 7), (0, 3, 7, 4), (1, 5, 6, 2)):
                bm.faces.new([v[i] for i in q])
            K.from_bm(bm, m, "fixo", 1.0, 0.0, None, None)
        perfil((y0, z0), (y1, z1), -abs(z1 - z0) - 0.3, 0.50, g, M.muro)
        perfil((y0, z0), (y1, z1), 0.50, 0.62, g + 0.12, M.branco)
        SOLIDS.append({"h": [r3(x + sx * g / 2, z + t, -y) for sx in (-1, 1) for y, z in ((y0, z0), (y1, z1)) for t in (-0.4, 0.6)], "m": "b", "l": 1})
        if globos:
            lo = (y0, z0) if up else (y1, z1)
            poe("pilar", x, lo[0] + (-0.30 if up else 0.30), lo[1], 0.0)


def tanque(c, ri, re, h, za, seg=40, fundo=0.12):
    """Um tanque redondo de pedra com água: o anel, o capeado, e o chão logo abaixo da água."""
    lathe([(ri - 0.02, 0.0), (re, 0.0), (re + 0.06, 0.10), (re - 0.02, 0.18), (re - 0.02, h - 0.16), (re + 0.12, h - 0.10), (re + 0.12, h), (ri - 0.10, h), (ri - 0.10, h - 0.08), (ri, h - 0.14), (ri, za - 0.25)], (c[0], c[1], c[2]), M.pedra, seg, pri=1.1)
    casco(roda_pts(c, ri, 16), c[2] - 0.6, c[2] + za - fundo)
    n = 16
    for k in range(n):
        a = TAU * (k + 0.5) / n
        r = (ri + re) / 2
        solido((c[0] + r * math.cos(a), c[1] + r * math.sin(a), c[2] + h / 2), (re - ri + 0.12, TAU * re / n * 1.03, h), "b", a)
    AGUAS.append(("disco", (c[0], c[1], c[2] + za), ri + 0.02))


def obra():
    zb, zv = P.PATAMARES[0][2], P.PATAMARES[1][2]
    solido((0, 26.75, zb / 2 - 0.5), (28.0, 26.5, zb + 1.0))
    casco(P.VARANDA, -1.0, zv)
    x0, x1, y0, y1 = 45.0, 53.0, 14.0, 30.0
    solido(((x0 + x1) / 2, (y0 + y1) / 2, 0.15), (x1 - x0, y1 - y0, 2.3), "w")
    # O muro da varanda, com as aberturas das escadas.
    for a, b, z in ((-46.0, -41.0, 0.0), (-35.0, -25.0, 0.0), (-12.0, -6.0, zb), (6.0, 12.0, zb), (25.0, 35.0, 0.0), (41.0, 46.0, 0.0)):
        muro_baixo(a, b, 40.0, z, zv)
    for e in P.ESCADAS:
        escada(*e, globos=e[0] < 44)
    # A ilha da rotunda: dois degraus de canteiro, com banco de pedra à volta.
    c = (*P.O, 0.0)
    for r, h, z in ((P.ILHA, 1.05, 0.0), (P.ILHA2, P.ILHA2_Z - 0.95, 0.95)):
        lathe([(r - 0.45, z), (r, z), (r + 0.10, z + 0.02), (r + 0.10, z + 0.16), (r, z + 0.20), (r, z + h - 0.16), (r + 0.12, z + h - 0.11), (r + 0.12, z + h), (r - 0.40, z + h), (r - 0.40, z + h - 0.12)], c, M.pedra, 48, pri=1.2)
        n = 16 if r > 4 else 10
        for k in range(n):
            a = TAU * (k + 0.5) / n
            box((0.14, 0.34, h - 0.36), (c[0] + (r + 0.03) * math.cos(a), c[1] + (r + 0.03) * math.sin(a), z + h / 2 + 0.02), M.branco, rot=(0, 0, a), bevel=0.02, seg=1)
            if r > 4:
                a = TAU * k / n
                torus(0.20, 0.025, (c[0] + (r + 0.02) * math.cos(a), c[1] + (r + 0.02) * math.sin(a), z + h / 2 + 0.02), M.latao, rot=(PI / 2, 0, a + PI / 2), seg=16, side=6)
        lathe([(0.0, z + h - 0.13), (r - 0.38, z + h - 0.13)], c, M.terra, 40)
    casco(roda_pts(P.O, P.ILHA + 0.04, 16), -0.5, 1.05)
    casco(roda_pts(P.O, P.ILHA2 + 0.04, 12), 0.5, P.ILHA2_Z)
    solido((P.O[0], P.O[1], 7.0), (1.2, 1.2, 12.0), "w")
    poe("palma_mae", P.O[0], P.O[1], P.ILHA2_Z - 0.14, 0.3, 1.0, None, False)
    # As doze colunas que seguram a cúpula.
    for k in range(12):
        a = TAU * (k + 0.5) / 12
        poe("coluna", P.O[0] + 15.4 * math.cos(a), P.O[1] + 15.4 * math.sin(a), 0.0, a)
    # O lago dos nenúfares, com o pedestal ao meio.
    lx, ly = P.LAGO
    tanque((lx, ly, 0.0), P.LAGO_R - 0.45, P.LAGO_R, 0.56, 0.42, 56)
    lathe([(1.05, 0.0), (1.05, 0.55), (0.92, 0.66), (0.62, 0.78), (0.50, 1.02), (0.46, 1.42), (0.66, 1.60), (0.96, 1.70), (0.96, 1.82), (0.80, 1.82), (0.76, 1.74), (0.0, 1.74)], (lx, ly, 0.0), M.pedra, 26, pri=1.2)
    solido((lx, ly, 0.95), (1.35, 1.35, 1.9), "b")
    poe("agave", lx, ly, 1.74, 0.0, 1.25, None, False)
    poe("flores_rosa", lx + 0.5, ly + 0.3, 1.72, 1.0, 0.8, None, False)
    poe("flores_brancas", lx - 0.45, ly - 0.35, 1.72, 2.0, 0.8, None, False)
    for k in range(11):
        a, r = k * 2.39996 + 0.4, (2.1 + 2.6 * ((k * 0.618) % 1.0))
        x, y, s = lx + r * math.cos(a), ly + r * math.sin(a), 0.72 + 0.42 * ((k * 0.37) % 1.0)
        if any(math.dist((x, y), (q[0], q[1])) < 0.93 * (s + q[4]) for q in POSTAS.get("nenufar", [])):
            continue
        poe("nenufar", x, y, 0.425, a * 1.7, s, None, False)
        casco(roda_pts((x, y), 0.88 * s, 8), 0.2, 0.44, "w")
        if k % 2:
            poe("lotus", x + 0.95 * s * math.cos(a + 1.2), y + 0.95 * s * math.sin(a + 1.2), 0.42, a, 1.1, None, False)
    # A fonte da arena, em grande.
    fx, fy = P.FONTE
    tanque((fx, fy, zb), 3.0, 3.6, 0.82, 0.60, 48)
    lathe([(0.0, 0.35), (0.80, 0.35), (0.80, 0.62), (0.62, 0.72), (0.42, 0.95), (0.34, 1.35), (0.42, 1.62), (1.05, 1.92), (1.52, 2.14), (1.60, 2.26), (1.50, 2.28), (1.36, 2.16), (0.9, 2.06), (0.24, 2.04), (0.20, 2.35), (0.26, 2.55), (0.18, 2.75), (0.42, 2.92), (0.68, 3.04), (0.70, 3.12), (0.62, 3.12), (0.0, 3.0)], (fx, fy, zb), M.pedra, 40, pri=1.3)
    ball(0.17, (fx, fy, zb + 3.26), M.latao, seg=14)
    for k in range(8):
        a = TAU * k / 8
        cyl(0.035, 0.16, (fx + 1.60 * math.cos(a), fy + 1.60 * math.sin(a), zb + 2.20), M.latao, rot=(0, PI / 2, a), seg=8)
    solido((fx, fy, zb + 1.0), (0.95, 0.95, 2.0), "b")
    casco(roda_pts((fx, fy), 1.55, 10), zb + 1.95, zb + 2.28)
    AGUAS.append(("disco", (fx, fy, zb + 2.20), 1.44))
    AGUAS.append(("disco", (fx, fy, zb + 3.09), 0.60))
    for k in range(7):
        a = k * 2.4
        poe("nenufar", fx + 2.35 * math.cos(a), fy + 2.35 * math.sin(a), zb + 0.605, a, 0.30, None, False)
        if k % 3 == 0:
            poe("lotus", fx + 2.0 * math.cos(a + 0.5), fy + 2.0 * math.sin(a + 0.5), zb + 0.60, a, 0.8, None, False)
    coreto()
    estrado(x0, y0, y1)
    ribeiro()


def coreto():
    """O pavilhão do jardim: base, oito colunas finas, grade e telhado redondo."""
    cx, cy = P.CORETO
    r = 2.8
    for q, h in ((r + 0.45, 0.24), (r, 0.48)):
        lathe([(0.0, h), (q, h), (q, 0.0)][::-1], (cx, cy, 0), M.pedra, 8, rot=(0, 0, PI / 8), smooth=None)
        casco(roda_pts((cx, cy), q, 8, PI / 8), -0.3, h)
    lathe([(0.0, 0.485), (r - 0.35, 0.485)], (cx, cy, 0), M.azul, 8, rot=(0, 0, PI / 8), smooth=None)
    lathe([(0.0, 0.492), (r - 0.55, 0.492)], (cx, cy, 0), M.pedra, 8, rot=(0, 0, PI / 8), smooth=None)
    para = math.atan2(P.LAGO[1] - cy, P.LAGO[0] - cx)
    pts = roda_pts((cx, cy), r - 0.22, 8, PI / 8)
    for i, (x, y) in enumerate(pts):
        lathe([(0.0, 0.0), (0.14, 0.0), (0.14, 0.10), (0.075, 0.22), (0.06, 0.4), (0.06, 2.35), (0.11, 2.45), (0.07, 2.52), (0.13, 2.72)], (x, y, 0.48), M.branco, 10)
        torus(0.07, 0.02, (x, y, 1.1), M.latao, seg=10, side=5)
        solido((x, y, 1.8), (0.16, 0.16, 2.8), "m")
        nx, ny = pts[(i + 1) % 8]
        mx, my = (x + nx) / 2, (y + ny) / 2
        ang = math.atan2(my - cy, mx - cx)
        if abs(math.atan2(math.sin(ang - para), math.cos(ang - para))) > 0.45:
            L = math.dist((x, y), (nx, ny))
            poe("grade", mx, my, 0.40, ang + PI / 2, 1.0, L / 2.0)
        d = Vector((nx - x, ny - y, 0)).normalized()
        for s, (px, py) in ((1, (x, y)), (-1, (nx, ny))):
            tube([(px, py, 2.45), (px + s * d.x * 0.35, py + s * d.y * 0.35, 2.95), (px + s * d.x * 0.85, py + s * d.y * 0.85, 3.18)], 0.028, M.branco, seg=5, steps=2)
    # Dois degraus para entrar.
    d = Vector((math.cos(para), math.sin(para)))
    rx, ry = cx + d.x * (r + 0.55), cy + d.y * (r + 0.55)
    n = Vector((-d.y, d.x))
    SOLIDS.append({"h": [r3(cx + d.x * a + n.x * b, z - t, -(cy + d.y * a + n.y * b)) for a, z in ((r - 0.1, 0.48), (r + 1.3, 0.0)) for b in (-1.0, 1.0) for t in (0.0, 0.3)], "m": "b", "l": 1})
    prof = [(3.05, 0.0), (3.05, 0.16), (2.7, 0.30), (2.1, 0.78), (1.35, 1.22), (0.62, 1.52), (0.36, 1.62), (0.30, 1.9), (0.36, 2.0), (0.10, 2.28), (0.0, 2.6)]
    lathe(prof, (cx, cy, 3.2), M.azul, 8, rot=(0, 0, PI / 8), smooth=None)
    lathe([(0.0, 1.30), (1.3, 1.12), (2.05, 0.68), (2.95, 0.02)], (cx, cy, 3.2), M.branco, 8, rot=(0, 0, PI / 8), smooth=None)
    for k in range(8):
        a = PI / 8 + TAU * k / 8
        tube([(cx + q * math.cos(a), cy + q * math.sin(a), 3.22 + z) for q, z in ((3.07, 0.14), (2.7, 0.32), (2.1, 0.80), (1.35, 1.24), (0.62, 1.54))], 0.05, M.branco, seg=6, steps=1)
        ball(0.09, (cx + 3.1 * math.cos(a), cy + 3.1 * math.sin(a), 3.44), M.latao, seg=8)
    ball(0.16, (cx, cy, 5.78), M.latao, seg=12)
    poe("cesto", cx, cy, 2.9, 0.4, 0.9, None, False)
    casco(roda_pts((cx, cy), 3.0, 8, PI / 8), 3.2, 4.5, "m")


def estrado(x0, y0, y1):
    """O estrado de madeira da rega, encostado ao vidro."""
    z = 1.3
    deck = M.tabua
    bm = bmesh.new()
    v = [bm.verts.new(p) for p in ((x0, y0, z), (52.1, y0, z), (52.1, y1, z), (x0, y1, z))]
    bm.faces.new(v)
    K.from_bm(bm, deck, "fixo", 1.1, 0.0, None, None)
    box((0.12, y1 - y0, 1.35), (x0 + 0.06, (y0 + y1) / 2, 0.55), M.branco, bevel=0)
    box((0.24, y1 - y0 + 0.1, 0.12), (x0 + 0.02, (y0 + y1) / 2, z - 0.05), M.mel_y, bevel=0.02, seg=1)
    for k in range(9):
        y = y0 + (y1 - y0) * k / 8
        box((0.16, 0.16, 1.3), (x0 - 0.02, y, 0.6), M.branco, bevel=0.02, seg=1)
        if k < 8:
            for q in range(4):
                a, b = y + 0.25 + q * 0.42, y + 0.25 + (q + 1) * 0.42
                ripa((x0 - 0.01, a, 0.12), (x0 - 0.01, b, 1.12), 0.03, 0.05, M.azul)
                ripa((x0 - 0.02, b, 0.12), (x0 - 0.02, a, 1.12), 0.03, 0.05, M.azul)
    for a, b in ((y0, y0 + 3.0), (y1 - 3.0, y1)):
        fila("grade", (x0 + 0.06, a), (x0 + 0.06, b), 2.0, (-1, 0), z, True)
    # Os canos que ligam os depósitos, por cima e pelo chão.
    def cano(pts, r=0.085):
        tube(pts, r, M.cobre, seg=9, steps=1)
        for a, b in zip(pts, pts[1:]):
            a, b = Vector(a), Vector(b)
            if (b - a).length > 1.6:
                n = int((b - a).length / 2.4) + 1
                for k in range(n):
                    p = a.lerp(b, (k + 0.5) / n)
                    q = (b - a).normalized().to_track_quat("Z", "Y").to_euler()
                    torus(r * 1.25, 0.026, p, M.latao, rot=tuple(q), seg=12, side=5)
    cano([(49.6, 22.0, 4.5), (49.6, 22.0, 5.3), (42.6, 22.0, 5.3), (42.6, 11.6, 5.3), (42.6, 11.6, 3.3)])
    cano([(42.6, 22.0, 5.3), (32.0, 22.0, 5.3), (32.0, 29.4, 5.3), (32.0, 29.4, 3.3)])
    cano([(32.0, 22.0, 5.3), (30.4, 22.0, 5.3), (30.4, 14.2, 5.3), (30.4, 14.2, 3.3)])
    for x, y in ((37.4, 22.0),):
        lathe([(0.0, 0.0), (0.20, 0.0), (0.20, 0.12), (0.08, 0.26), (0.07, 5.15), (0.14, 5.25)], (x, y, 0), M.branco, 10)
        solido((x, y, 2.6), (0.2, 0.2, 5.2), "m")


def ribeiro():
    """A água da baixa: as margens de pedra, as alpondras, o cano de cobre de onde sai e a grade onde se mete."""
    pts = [Vector(p) for p in P.RIBEIRO]
    way = []
    for a, b in zip(pts, pts[1:]):
        n = max(1, int((b - a).length / 0.62))
        way += [a.lerp(b, k / n) for k in range(n)]
    for i, q in enumerate(way):
        d = (way[min(i + 1, len(way) - 1)] - way[max(i - 1, 0)]).normalized()
        nrm = Vector((-d.y, d.x))
        for s in (-1, 1):
            p = q + nrm * s * DICE.uniform(0.92, 1.12)
            if abs(p.x) > 51.4:
                continue
            r = DICE.uniform(0.17, 0.30)
            z = P.terreno(p.x, p.y)
            ball(r, (p.x, p.y, z + r * 0.12), M.pedra, scale=(1.25, 0.95, 0.62), rot=(0, 0, DICE.uniform(0, PI)), seg=8, rough=0.05)
    for k, i in enumerate((14, 16, 18, 20, 22)):
        q = way[min(i, len(way) - 1)]
        ball(0.52, (q.x + (0.12 if k % 2 else -0.12), q.y, P.terreno(q.x, q.y) + 0.17), M.pedra, scale=(1.1, 0.8, 0.30), rot=(0, 0, k), seg=12)
        casco(roda_pts((q.x, q.y), 0.46, 7), P.terreno(q.x, q.y) - 0.2, P.terreno(q.x, q.y) + 0.30)
    AGUAS.append(("fita", [(p.x, p.y, -1.3 - 0.13) for p in pts], 0.95))
    a = P.RIBEIRO[0]
    tube([(52.0, a[1], 0.35), (51.3, a[1], 0.35), (51.05, a[1], 0.28), (50.95, a[1], 0.02)], 0.20, M.cobre, seg=12, steps=3)
    torus(0.24, 0.045, (51.6, a[1], 0.35), M.latao, rot=(0, PI / 2, 0), seg=18, side=6)
    b = P.RIBEIRO[-1]
    for k in range(-3, 4):
        box((0.06, 0.06, 1.0), (51.7, b[1] + k * 0.24, -1.2), M.latao, bevel=0)
    E.arcozinho(0, 0, 0, 0, 0, M.pedra) if False else None


# ------------------------------------------------------------------------------------------------
# O jardim: palmeiras e bananeiras à beira do vidro, canteiros, lancis, cestos e as peças da planta
# ------------------------------------------------------------------------------------------------
def livre(x, y, folga):
    """Há relva livre aqui? (longe das peças com corpo)"""
    for kind in CORPO:
        for q in POSTAS.get(kind, ()):
            if abs(q[0] - x) < 3 and abs(q[1] - y) < 3 and math.hypot(q[0] - x, q[1] - y) < folga + (0.9 if kind in ("vaso_buxo", "bancada", "carrinho", "floreira", "floreira_b", "caixote") else 0.35):
                return False
    return True


def borda(x, y):
    """A distância ao muro mais perto (palácio, talhões, casas, salas)."""
    best = min(P.linha((x, y), [a, b]) for a, b in zip(P.PALACIO, P.PALACIO[1:] + P.PALACIO[:1]))
    for _n, poly, _s in P.TALHOES:
        best = min(best, min(P.linha((x, y), [a, b]) for a, b in zip(poly, poly[1:] + poly[:1])))
    for casa in P.CASAS.values():
        x0, x1, y0, y1 = casa["r"]
        dx, dy = max(x0 - x, 0, x - x1), max(y0 - y, 0, y - y1)
        best = min(best, math.hypot(dx, dy))
    return best


def porta_perto(x, y, folga=1.9):
    for casa in P.CASAS.values():
        x0, x1, y0, y1 = casa["r"]
        for lado, a, b in casa["portas"]:
            p = {"o": (x0, (a + b) / 2), "e": (x1, (a + b) / 2), "s": ((a + b) / 2, y0), "n": ((a + b) / 2, y1)}[lado]
            if math.dist((x, y), p) < folga:
                return True
    return False


def na_casa(x, y, folga=0.0):
    for casa in P.CASAS.values():
        x0, x1, y0, y1 = casa["r"]
        if x0 - folga < x < x1 + folga and y0 - folga < y < y1 + folga:
            return True
    return any(math.dist((x, y), c) < r + 0.6 + folga for c, r in P.SALAS.values())


def na_escada(x, y, folga=0.3):
    return any(x0 - folga < x < x1 + folga and y0 - folga < y < y1 + folga for x0, x1, y0, y1, *_ in P.ESCADAS)


def jardim():
    for kind, x, y, turn in P.PECAS:
        z = P.chao(x, y)
        z = 0.0 if z is None else z
        if kind == "caixote2" and any(math.dist((x, y), (q[1], q[2])) < 0.95 for q in P.PECAS if q[0] == "caixote"):
            z += 1.16
        poe(kind, x, y, z, math.radians(turn))
    for letra, x, y, para in P.PLACAS:
        z = P.chao(x, y) or 0.0
        poe("placa", x, y, z, math.radians(para))
        PLACAS.append([letra, [x, y, z + 2.36], math.radians(para)])
    # Os cestos que pendem da cobertura.
    for x, y in P.CESTOS:
        poe("cesto", x, y, (P.chao(x, y) or 0.0) + 3.2 + 0.5 * math.sin(x * 1.7 + y), x + y, 1.0, None, False)
    # Os arcos com trepadeira das passagens.
    for s in (-1, 1):
        for t in (0.22, 0.52, 0.82):
            x, y = s * (12.4 + (21.6 - 12.4) * t), 0.4 + (9.2 - 0.4) * t
            poe("pergola", x, y, 0.0, s * math.radians(-134) + PI / 2, 1.0)
        poe("pergola", s * 24.5, -37.2, 0.0, 0.0, 0.62)
    for y in (-35.0, -31.0, -27.5):
        poe("cesto", -2.6 if y > -32 else 2.6, y, 4.3, y, 1.0, None, False)
    # As palmeiras e bananeiras à beira do vidro.
    altas = []
    for x, y in [(-10.4, -50.6), (10.4, -50.6), (-17, -50.8), (17, -50.8), (-25, -50.6), (25, -50.6), (-32, -49.6), (32, -49.6), (-39.4, -45.0), (39.4, -45.0), (-45.6, -38.6), (45.6, -38.6),
                 (-50.4, -31), (-50.6, -24), (-50.4, -16.5), (-50.6, -9), (-50.4, 0.6), (-50.4, 8), (50.4, -31.6), (50.6, -21.6), (50.6, -6.6), (50.4, 1.6), (-50.4, 37), (-48.6, 28.6), (-43.6, 37.6), (-27.4, 36.4), (-29.0, 38.4), (27.4, 36.4), (29.0, 38.4), (43.0, 37.8), (50.2, 37.2),
                 (-10.4, 51.0), (10.4, 51.0), (-16.6, 51.1), (16.6, 51.1), (-24.0, 51.0), (24.0, 51.0), (-30.6, 51.0), (30.6, 51.0), (-44.4, 41.8), (44.4, 41.8),
                 (-13.2, 39.0), (13.2, 39.0), (-13.1, 29.0), (13.1, 29.0), (-20.0, -9.6), (20.0, -9.6), (-20.4, -17.4), (20.4, -17.4), (-38.0, -33.6), (38.0, -33.6), (-26.6, 33.0), (26.6, 33.0)]:
        r = (abs(x) * 7 + abs(y) * 3) % 10
        kind = "banana_b" if r < 3 else "palma_b" if r < 6.2 else "palma_a" if r < 8.4 else "palma_c"
        if abs(y) > 50.5 and abs(x) < 11:
            kind = "palma_b"
        if x > 40 and y < 5 and r < 7:
            kind = "banana_b"
        if not livre(x, y, 0.5):
            continue
        altas.append((x, y))
        poe(kind, x, y, None, DICE.uniform(0, TAU), DICE.uniform(0.92, 1.12))
    # Plantas no canteiro da palmeira-mãe.
    for k in range(9):
        a = TAU * k / 9 + 0.2
        poe("banana_a" if k % 3 == 0 else "agave" if k % 3 == 1 else "feto_a", P.O[0] + 2.05 * math.cos(a), P.O[1] + 2.05 * math.sin(a), P.ILHA2_Z - 0.13, a, 0.95, None, False)
    for k in range(26):
        a, r = TAU * k / 26 + DICE.uniform(-0.08, 0.08), DICE.uniform(3.7, 4.7)
        kind = ("feto_b", "flores_rosa", "feto_a", "flores_laranja", "agave", "flores_brancas", "feto_b", "flores_lilas")[k % 8]
        poe(kind, P.O[0] + r * math.cos(a), P.O[1] + r * math.sin(a), 0.92, DICE.uniform(0, TAU), DICE.uniform(0.75, 0.95), None, False)
    # O baixo dos canteiros: manchas de cada espécie, mais altas e cheias junto dos muros, baixas perto dos caminhos.
    done = []
    cel = {}

    def perto(x, y, d):
        i, j = int(x // 1.5), int(y // 1.5)
        return any(math.dist((x, y), q) < d for u in (-1, 0, 1) for v in (-1, 0, 1) for q in cel.get((i + u, j + v), ()))
    for _ in range(52000):
        x, y = DICE.uniform(-51.4, 51.4), DICE.uniform(-51.4, 51.4)
        z = P.chao(x, y)
        if z is None:
            continue
        jard = any(a + 0.25 < x < b - 0.25 and c + 0.2 < y < d - 0.2 for a, b, c, d in P.JARDINS)
        if not jard and (z > 0.95 and x > -30 or any(P.dentro((x, y), poly) for _n, poly, _z in P.PATAMARES)):
            continue
        way = 9.0 if jard else P.caminho(x, y)
        if way < 0.42 or na_casa(x, y, 0.15) or na_escada(x, y) or porta_perto(x, y) or math.dist((x, y), P.CORETO) < 3.6 or P.linha((x, y), P.RIBEIRO) < 1.35:
            continue
        muro = 0.5 if jard else borda(x, y)
        if muro < 0.30:
            continue
        gap = 0.62 if muro < 1.6 else 0.95 if muro < 3.0 else 1.7
        if perto(x, y, gap) or not livre(x, y, 0.45):
            continue
        mancha = math.sin(x * 0.42 + 1.3) + math.sin(y * 0.37 - x * 0.21) + 0.7 * math.sin(x * 0.9 + y * 0.7)
        r = DICE.random()
        if muro < 2.0 and way > 0.9:
            kind = ("feto_a" if r < 0.42 else "agave" if r < 0.58 else "banana_a" if r < 0.66 and way > 1.5 else "feto_b") if mancha > 0.2 else ("flores_" + ("rosa" if mancha > -0.6 else "lilas" if mancha > -1.3 else "laranja") if r < 0.52 else "feto_a" if r < 0.80 else "agave")
        elif way < 1.0:
            kind = "tufo" if r < 0.52 else "flores_" + ("brancas" if mancha > 0.5 else "rosa" if mancha > -0.4 else "laranja") if r < 0.86 else "feto_b"
        else:
            kind = "tufo" if r < 0.60 else "feto_b" if r < 0.80 else "flores_brancas"
        s = DICE.uniform(0.80, 1.15) * (1.0 if muro < 2.0 else 0.8)
        done.append((x, y))
        cel.setdefault((int(x // 1.5), int(y // 1.5)), []).append((x, y))
        poe(kind, x, y, z, DICE.uniform(0, TAU), s, None, kind == "banana_a")
    # Alguns buxos em bola na relva, a marcar as voltas do caminho.
    for x, y in [(-40.0, -35.4), (40.0, -35.4), (-39.6, -31.0), (39.6, -31.0), (-47.6, 4.6), (47.4, 4.0), (-38.4, -2.6), (38.4, -4.4), (-29.8, 9.9), (29.8, 9.9), (-28.8, 34.6), (28.8, 34.6), (-43.4, 37.0), (-18.0, -8.9), (18.0, -8.9), (-18.4, -17.0), (18.4, -17.0)]:
        if livre(x, y, 0.2) and P.caminho(x, y) > 0.5:
            poe("buxo", x, y, None, DICE.uniform(0, TAU), DICE.uniform(0.95, 1.15))
    # Os lancis dos caminhos.
    n = 0
    for pts, w in P.CAMINHOS:
        for a, b in zip(pts, pts[1:]):
            a, b = Vector(a), Vector(b)
            d = b - a
            m = max(1, int(d.length / 0.66))
            nrm = Vector((-d.y, d.x)).normalized()
            for k in range(m):
                for s in (-1, 1):
                    n += lancil(a + d * ((k + 0.5) / m) + nrm * s * (w / 2 + 0.07), math.atan2(d.y, d.x))
    for c, r in P.PRACAS[:2]:
        m = int(TAU * r / 0.66)
        for k in range(m):
            t = TAU * k / m
            n += lancil(Vector((c[0] + (r + 0.07) * math.cos(t), c[1] + (r + 0.07) * math.sin(t))), t + PI / 2)
    K.log("jardim", {k: len(v) for k, v in sorted(POSTAS.items())})


def lancil(q, yaw):
    x, y = q.x, q.y
    z = P.chao(x, y)
    if z is None or P.caminho(x, y) < 0.02 or any(P.dentro((x, y), poly) for _n, poly, _z in P.PATAMARES) or na_casa(x, y, 0.1) or na_escada(x, y, 0.1) or math.dist(q, P.CORETO) < 3.4 or P.linha((x, y), P.RIBEIRO) < 1.1:
        return 0
    poe("lancil", x, y, z, yaw + DICE.uniform(-0.05, 0.05), 1.0, None, False)
    return 1


# ------------------------------------------------------------------------------------------------
# A cobertura: as nervuras sobem das colunas da fachada até ao anel da rotunda, e daí à cúpula
# ------------------------------------------------------------------------------------------------
ANEL, Z_FACHADA, Z_ANEL, Z_TAMBOR, Z_CUPULA = 15.4, 9.02, 13.3, 15.6, 27.0


def nervuras():
    """Os pontos de onde saem as nervuras: um por coluna da fachada."""
    out = []
    for a, b in zip(P.PALACIO, P.PALACIO[1:] + P.PALACIO[:1]):
        a, b = Vector(a), Vector(b)
        n = round((b - a).length / 3.0)
        out += [a.lerp(b, i / n) for i in range(n)]
    return out


def telha(c, s):
    """Um ponto da cobertura: `c` na fachada, `s` de 0 (fachada) a 1 (anel)."""
    o = Vector(P.O)
    d = (c - o).normalized()
    q = c.lerp(o + d * ANEL, s)
    return Vector((q.x, q.y, Z_FACHADA + (Z_ANEL - Z_FACHADA) * math.sin(s * PI / 2) ** 0.92))


def cupula(a, v):
    q = math.cos(v * PI / 2)
    return Vector((P.O[0] + ANEL * q * math.cos(a), P.O[1] + ANEL * q * math.sin(a), Z_TAMBOR + (Z_CUPULA - Z_TAMBOR) * math.sin(v * PI / 2)))


def cobertura():
    """Devolve (vidros, ferros): vidros = [(4 pontos, tom)], ferros = [(a, b, largura, altura)]."""
    cs = nervuras()
    n = len(cs)
    vidros, ferros = [], []
    passos = [0.0, 0.10, 0.21, 0.33, 0.46, 0.60, 0.74, 0.87, 1.0]
    for i in range(n):
        a, b = cs[i], cs[(i + 1) % n]
        for k, (s, t) in enumerate(zip(passos, passos[1:])):
            vidros.append(([telha(a, s), telha(b, s), telha(b, t), telha(a, t)], DICE.random()))
            if s < 0.45 or i % 2 == 0:
                ferros.append((telha(a, s), telha(a, t), 0.13 if i % 2 else 0.24, 0.22 if i % 2 else 0.36))
            if k:
                ferros.append((telha(a, s), telha(b, s), 0.11, 0.15))
    m = 48
    for i in range(m):
        a, b = TAU * i / m, TAU * (i + 1) / m
        p0, p1 = [Vector((P.O[0] + ANEL * math.cos(t), P.O[1] + ANEL * math.sin(t), 0)) for t in (a, b)]
        z = Vector((0, 0, 1))
        for u, v in ((Z_ANEL, (Z_ANEL + Z_TAMBOR) / 2), ((Z_ANEL + Z_TAMBOR) / 2, Z_TAMBOR)):
            vidros.append(([p0 + z * u, p1 + z * u, p1 + z * v, p0 + z * v], DICE.random()))
        ferros += [(p0 + z * Z_ANEL, p1 + z * Z_ANEL, 0.42, 0.50), (p0 + z * Z_TAMBOR, p1 + z * Z_TAMBOR, 0.30, 0.34), (p0 + z * (Z_ANEL + Z_TAMBOR) / 2, p1 + z * (Z_ANEL + Z_TAMBOR) / 2, 0.08, 0.10), (p0 + z * Z_ANEL, p0 + z * Z_TAMBOR, 0.13, 0.13)]
        vs = [0.0, 0.10, 0.21, 0.33, 0.45, 0.57, 0.69, 0.80, 0.90]
        for k, (s, t) in enumerate(zip(vs, vs[1:])):
            vidros.append(([cupula(a, s), cupula(b, s), cupula(b, t), cupula(a, t)], DICE.random()))
            if s < 0.56 or i % 2 == 0:
                ferros.append((cupula(a, s), cupula(a, t), 0.26 if i % 4 == 0 else 0.13, 0.34 if i % 4 == 0 else 0.20))
            ferros.append((cupula(a, t), cupula(b, t), 0.30 if k == 7 else 0.12, 0.42 if k == 7 else 0.15))
    # A lanterna.
    for i in range(12):
        a, b = TAU * i / 12, TAU * (i + 1) / 12
        r = ANEL * math.cos(0.90 * PI / 2)
        z0 = cupula(0, 0.90).z
        p0, p1 = [Vector((P.O[0] + r * math.cos(t), P.O[1] + r * math.sin(t), z0)) for t in (a, b)]
        up = Vector((0, 0, 1.7))
        top = Vector((P.O[0], P.O[1], z0 + 3.2))
        vidros.append(([p0, p1, p1 + up, p0 + up], DICE.random()))
        vidros.append(([p0 + up, p1 + up, top, top], DICE.random()))
        ferros += [(p0, p0 + up, 0.09, 0.09), (p0 + up, p1 + up, 0.13, 0.13), (p0 + up, top, 0.09, 0.09)]
    return vidros, ferros


def viga(bm, a, b, w, h, col=None, tom=1.0):
    """Uma viga retangular de a a b."""
    d = (b - a).normalized()
    side = d.cross(Vector((0, 0, 1)))
    side = side.normalized() if side.length > 0.05 else Vector((1, 0, 0))
    up = side.cross(d).normalized()
    v = [bm.verts.new(p + side * sx * w / 2 + up * sz * h / 2) for p in (a, b) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for q in ((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        f = bm.faces.new([v[i] for i in q])
        if col is not None:
            for l in f.loops:
                l[col] = (tom, tom, tom, 1.0)


# ------------------------------------------------------------------------------------------------
# Imagens de prova
# ------------------------------------------------------------------------------------------------
def unida(name):
    """A peça toda (com as cópias) numa só malha, para se poder repetir na cena."""
    p = E.PECAS[name]
    bm = bmesh.new()
    mats = []

    def soma(me, m):
        base = len(bm.faces)
        tmp = me.copy()
        tmp.transform(m)
        idx = []
        for q in me.materials:
            if q not in mats:
                mats.append(q)
            idx.append(mats.index(q))
        bm.from_mesh(tmp)
        bm.faces.ensure_lookup_table()
        for f in bm.faces[base:]:
            f.material_index = idx[f.material_index] if f.material_index < len(idx) else 0
        bpy.data.meshes.remove(tmp)
    for q in p["partes"]:
        soma(q[0].data, Matrix.Identity(4))
    for o, m in p["copias"]:
        soma(o.data, m)
    me = bpy.data.meshes.new("peca_" + name)
    bm.to_mesh(me)
    bm.free()
    for q in mats:
        me.materials.append(q)
    return me


def matriz(q):
    x, y, z, yaw, sx, sy, sz = q
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Diagonal((sx, sy, sz, 1.0))


def espalha_pecas(sem=()):
    """Todas as peças no seu sítio (malhas partilhadas): para as provas e para fazerem sombra."""
    n = 0
    for name, list_ in POSTAS.items():
        if name in sem or name not in E.PECAS:
            continue
        me = unida(name)
        for q in list_:
            o = bpy.data.objects.new("i_" + name, me)
            o.matrix_world = matriz(q)
            bpy.context.scene.collection.objects.link(o)
            n += 1
    for p in E.PECAS.values():
        for q in p["partes"]:
            q[0].hide_render = True
    K.log("na cena", n, "peças")


def altura(x, y):
    """O chão contínuo (a terra), com um buraco por baixo da casa das máquinas."""
    for name, casa in P.CASAS.items():
        x0, x1, y0, y1 = casa["r"]
        if x0 + 0.1 < x < x1 - 0.1 and y0 + 0.1 < y < y1 - 0.1:
            return -1.7 if name == "maquinas" else -0.4
    return P.terreno(x, y)


def malha_chao():
    """Uma só folha de terra com a colina e a baixa, e por cima os patamares."""
    bm = bmesh.new()
    xs = sorted({round(v, 3) for v in list(np.arange(-53, -36, 0.5)) + list(np.arange(-36, 36.6, 3.0)) + [q for a in (-37, -22, 22, 37, -25, -14, 14, 25) for q in (a, a + 0.15, a - 0.15)] + [-36.9, 36.9] + list(np.arange(36.5, 53.1, 0.4))})
    ys = sorted({round(v, 3) for v in list(np.arange(-53, 9.6, 0.5)) + list(np.arange(9.5, 53.1, 3.0)) + [q for a in (-20, -8, 13.5, 27) for q in (a, a + 0.15, a - 0.15)] + [53.0]})
    grid = [[bm.verts.new((x, y, altura(x, y))) for y in ys] for x in xs]
    for i in range(len(xs) - 1):
        for j in range(len(ys) - 1):
            bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
    for name, poly, z in P.PATAMARES:
        if name == "estrado":
            continue
        bm.faces.new([bm.verts.new((x, y, z)) for x, y in poly])
    bm.normal_update()
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    me = bpy.data.meshes.new("chao")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("chao", me)
    bpy.context.scene.collection.objects.link(o)
    return o


def mat_chao():
    """Só para as provas: a laje, a relva e a terra da arena, misturadas pela imagem do chão."""
    laje = A.lajedo("lajedo", "#d9cbb0", "#b7a488", "#98a068", 0.80, 0.045)
    relva = mat("relvado", "#6fae48", "#4c8a38", rough=0.95, noise=2.2, tint=0.05, spots=("#8cc457", 5.0, 0.42))
    m = bpy.data.materials.new("chao_misto")
    m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    geo = N.new("ShaderNodeNewGeometry")
    mp = N.new("ShaderNodeMapping")
    mp.inputs["Location"].default_value = (0.5, 0.5, 0)
    mp.inputs["Scale"].default_value = (1 / (2 * P.H), 1 / (2 * P.H), 1)
    L.new(geo.outputs["Position"], mp.inputs[0])
    t = N.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(str(OUT / "mistura.png"))
    t.image.colorspace_settings.name = "Non-Color"
    t.image.alpha_mode = "CHANNEL_PACKED"
    L.new(mp.outputs[0], t.inputs[0])
    sep = N.new("ShaderNodeSeparateColor")
    L.new(t.outputs[0], sep.inputs[0])

    def grupo(src):
        """Copia os nós de um material e devolve a cor de base dele."""
        mapa = {}
        for q in src.node_tree.nodes:
            if q.type in ("OUTPUT_MATERIAL",):
                continue
            c = N.new(q.bl_idname)
            for prop in ("feature", "blend_type", "operation", "attribute_name", "interpolation_type", "data_type", "mode"):
                if hasattr(q, prop):
                    try:
                        setattr(c, prop, getattr(q, prop))
                    except Exception:
                        pass
            for a, b in zip(q.inputs, c.inputs):
                if hasattr(a, "default_value"):
                    try:
                        b.default_value = a.default_value
                    except Exception:
                        pass
            mapa[q.name] = c
        for l in src.node_tree.links:
            if l.to_node.name in mapa and l.from_node.name in mapa:
                i = list(l.from_node.outputs).index(l.from_socket)
                j = list(l.to_node.inputs).index(l.to_socket)
                L.new(mapa[l.from_node.name].outputs[i], mapa[l.to_node.name].inputs[j])
        return mapa["Principled BSDF"].outputs[0]
    a, b, c = grupo(laje), grupo(relva), grupo(M.terra)
    mx = N.new("ShaderNodeMixShader")
    L.new(sep.outputs[1], mx.inputs[0])
    L.new(b, mx.inputs[1])
    L.new(c, mx.inputs[2])
    my = N.new("ShaderNodeMixShader")
    L.new(sep.outputs[0], my.inputs[0])
    L.new(mx.outputs[0], my.inputs[1])
    L.new(a, my.inputs[2])
    ouro = N.new("ShaderNodeBsdfPrincipled")
    ouro.inputs["Base Color"].default_value = (*K.rgb("#e0a844"), 1)
    ouro.inputs["Roughness"].default_value = 0.4
    mz = N.new("ShaderNodeMixShader")
    L.new(t.outputs[1], mz.inputs[0])
    L.new(my.outputs[0], mz.inputs[1])
    L.new(ouro.outputs[0], mz.inputs[2])
    L.new(mz.outputs[0], N["Material Output"].inputs[0])
    return m


def camara(eye, to, fov=78):
    sc = bpy.context.scene
    if sc.camera is None:
        c = bpy.data.cameras.new("cam")
        c.clip_start, c.clip_end = 0.05, 600
        o = bpy.data.objects.new("cam", c)
        sc.collection.objects.link(o)
        sc.camera = o
    sc.camera.data.angle = math.radians(fov)
    sc.camera.location = eye
    sc.camera.rotation_euler = (Vector(eye) - Vector(to)).to_track_quat("Z", "Y").to_euler()
    sc.render.resolution_x, sc.render.resolution_y = 960, 460


OLHOS = {
    "entrada": ((0, -49.5, 1.9), (0, -30, 2.6)), "rotunda": ((-7.5, -23.6, 1.7), (3.0, -6, 4.6)), "cupula": ((9.0, -21.0, 1.7), (-3, -6, 13)), "alameda": ((-42.0, -36.0, 1.9), (-44.2, -10, 2.6)),
    "a": ((-30.4, 10.6, 1.8), (-42, 25, 1.9)), "a2": ((-37.6, 38.0, 3.6), (-39, 16, 0.6)), "b": ((3.0, 8.4, 1.9), (0, 40, 4.0)), "b2": ((-10.6, 17.0, 2.7), (6, 34, 2.6)), "varanda": ((-9, 46.0, 3.7), (4, 14, 1.0)),
    "c": ((31.0, 10.4, 1.8), (43, 26, 2.0)), "ribeiro": ((42.4, -33.0, 0.9), (46.6, -14, -0.6)), "cima": ((0, -76, 78), (0, -2, 0)), "passagem": ((-9.4, -1.0, 1.8), (-22, 11, 1.7)),
    "sementes": ((-23.4, -11.0, 1.7), (-33.5, -14.5, 1.9)), "sementes2": ((-35.6, -13.6, 3.3), (-24, -13.0, 1.2)), "maquinas": ((23.4, -11.0, 1.7), (33.5, -15.0, 0.2)), "maquinas2": ((35.8, -14.0, 0.4), (25, -12, 1.0)), "ferramentas": ((-24.2, 19.6, 1.7), (-14.8, 21.6, 1.8)), "viveiro": ((24.2, 19.6, 1.7), (14.8, 21.6, 1.8)),
    "aviario": ((-24.5, -34.4, 1.7), (-24.5, -24, 2.4)), "borboletas": ((24.5, -34.4, 1.7), (24.5, -24, 2.4)),
}


# ------------------------------------------------------------------------------------------------
# Cozer: cada parte abre os seus UV, leva a luz do Cycles para uma imagem e sai numa malha
# ------------------------------------------------------------------------------------------------
def _triangula(me):
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()


def _atributo(me, nome, valor):
    a = me.attributes.get(nome) or me.attributes.new(nome, "FLOAT", "FACE")
    a.data.foreach_set("value", np.full(len(me.polygons), valor, np.float32))


def _abre(ob, side, margem=1.6, forma="CONCAVE"):
    """Os UV: cada ilha com o tamanho que tem, vezes a sua prioridade."""
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.0, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bm = bmesh.from_edit_mesh(ob.data)
    uv = bm.loops.layers.uv.verify()
    prio = bm.faces.layers.float["prio"]
    for island in bmesh_utils.bmesh_linked_uv_islands(bm, uv):
        w = sum(f[prio] for f in island) / len(island)
        if abs(w - 1.0) < 0.01:
            continue
        mid = Vector((0, 0))
        n = 0
        for f in island:
            for l in f.loops:
                mid += l[uv].uv
                n += 1
        mid /= n
        for f in island:
            for l in f.loops:
                l[uv].uv = mid + (l[uv].uv - mid) * w
    bmesh.update_edit_mesh(ob.data)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin=margem / side, margin_method="FRACTION", shape_method=forma)
    bpy.ops.object.mode_set(mode="OBJECT")
    K.log("UV", len(ob.data.polygons), "faces")


def _coze(ob, nome, side, samples):
    sc = bpy.context.scene
    K.QA.mkdir(parents=True, exist_ok=True)
    img = bpy.data.images.new("luz_" + nome, side, side, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    for m in {q for q in ob.data.materials if q}:
        n = m.node_tree.nodes.new("ShaderNodeTexImage")
        n.image = img
        m.node_tree.nodes.active = n
    bpy.ops.object.select_all(action="DESELECT")
    ob.hide_render = False
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    sc.cycles.samples = samples
    sc.cycles.use_denoising = False
    sc.render.bake.margin = 4
    sc.render.bake.margin_type = "EXTEND"
    sc.render.bake.view_from = "ABOVE_SURFACE"
    bpy.ops.object.bake(type="COMBINED")
    K.log("COZIDO", nome, side, samples)
    return _limpa(img, side)


def _limpa(img, side):
    """O tira-grão, aos bocados iguais aos da imagem."""
    K.QA.mkdir(parents=True, exist_ok=True)
    return K._denoise(img, side)


def _guarda(light, nome, side, q=90):
    import subprocess
    light = np.clip(light / K.RANGE, 0.0, 1.0)
    enc = np.where(light <= 0.0031308, light * 12.92, 1.055 * np.power(np.maximum(light, 1e-9), 1 / 2.4) - 0.055)
    raw = K.QA / ("estufa_%s.ppm" % nome)
    raw.write_bytes(b"P6\n%d %d\n255\n" % (side, side) + (enc[::-1] * 255.0 + 0.5).astype(np.uint8).tobytes())
    subprocess.run(["convert", str(raw), "-sampling-factor", "4:4:4", "-quality", str(q), str(OUT / ("%s.jpg" % nome))], check=True)
    raw.unlink()
    K.log("IMAGEM", nome, (OUT / ("%s.jpg" % nome)).stat().st_size // 1024, "KB")


def _malha(nome, verts, uvs, cores):
    """Uma malha de triângulos soltos (3 cantos por face), a soldar no fim."""
    n = len(verts) // 3
    me = bpy.data.meshes.new(nome)
    key = np.round(np.concatenate([verts, uvs * 4, cores], 1) * 4096).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.reshape(-1)
    me.from_pydata(verts[first].tolist(), [], inv.reshape(n, 3).tolist())
    lay = me.uv_layers.new(name="UVMap")
    idx = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", idx)
    lay.data.foreach_set("uv", uvs[first][idx].astype(np.float32).ravel())
    col = me.color_attributes.new("Cor", "BYTE_COLOR", "CORNER")
    col.data.foreach_set("color_srgb", np.concatenate([cores[first][idx], np.ones((len(idx), 1))], 1).astype(np.float32).ravel())
    me.color_attributes.active_color_index = 0
    me.color_attributes.render_color_index = 0
    o = bpy.data.objects.new(nome, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def _exporta(obs, nome):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.export_scene.gltf(filepath=str(OUT / ("%s.glb" % nome)), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_normals=True,
                              export_materials="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_animations=False)
    K.log("MALHA", nome, sum(len(o.data.polygons) for o in obs), "triângulos", (OUT / ("%s.glb" % nome)).stat().st_size // 1024, "KB")


def _cantos(me):
    """Os vértices dos cantos de cada triângulo."""
    co = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    idx = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", idx)
    return co.reshape(-1, 3)[idx], idx


def vira_para_fora(obs, frente=False):
    """As cascas abertas (tubos sem tampa, chapas) nem sempre ficam com a face certa, e a luz coze-se do lado da face: vira-as para
    onde há ar livre. `frente`: numa peça que só se vê de -y, as chapas ficam viradas para lá."""
    bm = bmesh.new()
    for ob in obs:
        bm.from_mesh(ob.data)
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    n = 0
    for ob in obs:
        me = ob.data
        if not len(me.polygons):
            continue
        aberta = bool(me.get("folha", False))
        if not aberta:
            continue
        soma, area = Vector(), 1e-9
        for f in me.polygons:
            soma += f.normal * f.area
            area += f.area
        if soma.length / area > 0.75:                 # uma chapa: só há que saber para que lado se olha
            if frente and soma.y > 0.2 * area:
                me.flip_normals()
                n += 1
            continue
        faces = [me.polygons[int(i)] for i in np.linspace(0, len(me.polygons) - 1, min(14, len(me.polygons)))]
        fora = dentro = 0
        for f in faces:
            c, d = Vector(f.center), Vector(f.normal)
            u = d.orthogonal().normalized()
            w = d.cross(u)
            for a, b in ((0, 0), (0.7, 0), (-0.7, 0), (0, 0.7), (0, -0.7)):
                way = (d + u * a + w * b).normalized()
                fora += tree.ray_cast(c + d * 0.003, way)[0] is None
                way = (-d + u * a + w * b).normalized()
                dentro += tree.ray_cast(c - d * 0.003, way)[0] is None
        if dentro > fora * 1.3 + 2:
            me.flip_normals()
            n += 1
    K.log("viradas", n)


SO_FRENTE = ("fachada", "arco", "vidraca_a", "vidraca_b", "sebe_a", "sebe_b", "sebe_fim", "sebe_tras")
QUANTO = {"fachada": 0.75, "arco": 0.55, "coluna": 0.8, "palma_mae": 0.75, "deposito": 1.15, "floreira": 1.3, "floreira_b": 1.3, "vaso_buxo": 1.2, "caixote": 1.25, "caixote2": 1.2, "bancada": 1.1, "pergola": 0.8, "cesto": 0.9, "lancil": 1.1, "vidraca_a": 1.1, "vidraca_b": 1.1, "sebe_a": 1.1, "sebe_b": 1.1}


def cozer_pecas(samples, side):
    """As peças que se repetem: cada uma sozinha num chão neutro, com a mesma luz."""
    E.faz(M)
    sc = bpy.context.scene
    chao = K.mat("chao_neutro", "#93a06c", rough=0.95)
    bpy.ops.mesh.primitive_plane_add(size=1200)
    bpy.context.object.data.materials.append(chao)
    lugar, x, y = {}, 0.0, 0.0
    for name in E.PECAS:
        alto = max(v.co.z for q in E.PECAS[name]["partes"] for v in q[0].data.vertices)
        passo = math.ceil(max(8.0, alto * 2.2) / 6.0) * 6.0
        lugar[name] = Vector((x + passo / 2 // 1, y, 6.0 if name in ("cesto", "roda_a", "roda_b") else 0.0))
        x += passo
        if x > 110:
            x, y = 0.0, y + 36.0
    partes, uns, outros = [], [], []
    for name, p in E.PECAS.items():
        onde = {}
        vira_para_fora([q[0] for q in p["partes"]], name in SO_FRENTE)
        for q in p["partes"]:
            ob, _g, pri, sway = q
            me = ob.data
            _triangula(me)
            bm = bmesh.new()
            bm.from_mesh(me)
            fora = [f for f in bm.faces if (f.normal.z < -0.9 and f.calc_center_median().z < 0.03) or (name in SO_FRENTE and f.normal.y > 0.35)]
            bmesh.ops.delete(bm, geom=fora, context="FACES")
            bm.to_mesh(me)
            bm.free()
            if not len(me.polygons):
                bpy.data.objects.remove(ob)
                continue
            k = len(partes)
            onde[ob.name] = k
            cantos, _i = _cantos(me)
            eixo = np.hypot(cantos[:, 0], cantos[:, 1])
            base = cantos[np.argmin(eixo + np.abs(cantos[:, 2]) * 0.2)]
            d = np.linalg.norm(cantos - base, axis=1)
            peso = (d / max(d.max(), 1e-3)) ** 1.4 * sway if sway else np.zeros(len(cantos))
            partes.append({"peca": name, "v": cantos, "luz": float(me.materials[0].get("luz", 0.0)), "tipo": float(me.materials[0].get("tipo", 0)) / 10.0, "abana": peso, "copias": []})
            _atributo(me, "parte", k)
            _atributo(me, "prio", pri * QUANTO.get(name, 1.0))
            uns.append(ob)
        for ob, m in p["copias"]:
            try:
                k = onde.get(ob.name)
            except ReferenceError:
                continue
            if k is None:
                continue
            partes[k]["copias"].append(np.array(m))
            o = bpy.data.objects.new("copia", ob.data)
            o.matrix_world = Matrix.Translation(lugar[name]) @ m
            sc.collection.objects.link(o)
            outros.append(o)
        for ob in list(onde):
            bpy.data.objects[ob].location = lugar[name]
    bpy.context.view_layer.update()
    # As cópias ficam com malha própria (senão os UV e a imagem das primeiras baralhavam-se).
    for o in outros:
        o.data = o.data.copy()
    bpy.ops.object.select_all(action="DESELECT")
    for ob in uns:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = uns[0]
    bpy.ops.object.join()
    ob = uns[0]
    K.log("peças", len(E.PECAS), "partes", len(partes), "faces com imagem", len(ob.data.polygons))
    _abre(ob, side)
    _guarda(_coze(ob, "pecas", side, samples), "pecas", side)
    me = ob.data
    de = np.empty(len(me.polygons), np.float32)
    me.attributes["parte"].data.foreach_get("value", de)
    uv = np.empty(len(me.loops) * 2, np.float32)
    me.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 3, 2)
    de = (de + 0.5).astype(int)
    saem = []
    total = 0
    for name in E.PECAS:
        vs, us, cs = [], [], []
        for k, p in enumerate(partes):
            if p["peca"] != name:
                continue
            u = uv[de == k].reshape(-1, 2)
            assert len(u) == len(p["v"]), (name, len(u), len(p["v"]))
            c = np.stack([np.full(len(u), p["luz"]), np.clip(p["abana"], 0, 1), np.full(len(u), p["tipo"])], 1)
            for m in [np.eye(4)] + p["copias"]:
                vs.append(p["v"] @ m[:3, :3].T + m[:3, 3])
                us.append(u)
                cs.append(c)
        o = _malha("p_" + name, np.concatenate(vs), np.concatenate(us), np.concatenate(cs))
        total += len(o.data.polygons)
        saem.append(o)
    _exporta(saem, "pecas")


def olhos():
    """De onde se pode ver: em pé e agachado por todo o chão, e saltos."""
    out = []
    for x in np.arange(-50, 50.1, 2.6):
        for y in np.arange(-50, 50.1, 2.6):
            z = P.chao(x, y)
            if z is not None:
                out += [(x, y, z + 0.6), (x, y, z + 1.65), (x, y, z + 3.2)]
    for x, y, z in ((0, -9, 20), (-30, -14, 7.0), (30, -14, 7.0), (-20, 20, 7.5), (20, 20, 7.5)):
        out.append((x, y, z))
    return np.array(out, float)


def _apaga_o_que_ninguem_ve(ob, grupo):
    """Tira as faces que não se veem de sítio nenhum onde se possa estar: não gastam imagem nem triângulos."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    tree = BVHTree.FromBMesh(bm)
    eyes = olhos()
    sorte = np.random.default_rng(3)
    gone, grandes = [], []

    def livre(q, n, i):
        e = Vector(eyes[i])
        return tree.ray_cast(q + n * 0.004, (e - q).normalized(), (e - q).length)[0] is None

    for f in bm.faces:
        c = f.calc_center_median()
        n = f.normal
        seen = n.z > 0.75 and c.z < 3.2
        if not seen:
            d = eyes - np.array(c)
            dist = (d * d).sum(1)
            front = (d @ np.array(n)) > 0.02
            order = np.argsort(np.where(front, dist, 1e9))
            order = np.concatenate([order[:24], order[24:400:9]])
            spots = [c] + [c.lerp(v.co, 0.9) for v in f.verts]
            for i in order:
                if not front[i]:
                    break
                if any(livre(q, n, i) for q in spots):
                    seen = True
                    break
        area = f.calc_area()
        if not seen and area > 0.02:
            # Uma face grande pode estar tapada no meio e nas pontas e ver-se no resto: procura-se por toda ela.
            co = [v.co for v in f.verts]
            nn = np.array(n)
            for _ in range(int(min(90, max(5, area / 0.08)))):
                r, t = sorte.random(2)
                if r + t > 1.0:
                    r, t = 1.0 - r, 1.0 - t
                q = co[0] + (co[1] - co[0]) * r + (co[2] - co[0]) * t
                d = eyes - np.array(q)
                dist = np.where((d @ nn) > 0.02, (d * d).sum(1), 1e9)
                perto = np.argpartition(dist, 60)[:60]
                perto = perto[np.argsort(dist[perto])]
                if any(dist[i] < 1e8 and livre(q, n, i) for i in np.concatenate([perto[:14], perto[14::5]])):
                    seen = True
                    break
            if not seen and area > 0.5:
                grandes.append((round(area, 1), tuple(round(v, 1) for v in c), tuple(round(v, 1) for v in n)))
        if not seen:
            gone.append(f)
    total = len(bm.faces)
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bm.to_mesh(ob.data)
    bm.free()
    K.log(grupo, "faces", total, "->", total - len(gone), "grandes que saem", len(grandes), sorted(grandes, reverse=True)[:12])


def cozer_fixo(grupo, samples, side):
    """A obra de pedra ou as casas: o que só há uma vez, com as peças à volta a fazer sombra."""
    meus = [p for p in K.PARTS if p[1] == grupo or (grupo == "obra" and p[1] == "fixo")]
    resto = [p for p in K.PARTS if p not in meus]
    fixas = list(K.PARTS)
    K.PARTS.clear()
    E.faz(M, set(POSTAS) - {"tufo", "lancil"})
    espalha_pecas(("tufo", "lancil"))
    K.PARTS.extend(fixas)
    c = malha_chao()
    c.data.materials.append(K.mat("chao_medio", "#b3b088", rough=0.95))
    del resto
    vira_para_fora([p[0] for p in meus])
    for ob, _g, pri, _s in meus:
        me = ob.data
        _triangula(me)
        _atributo(me, "prio", pri)
        _atributo(me, "acesa", float(me.materials[0].get("luz", 0.0)) if me.materials else 0.0)
        _atributo(me, "tipo", float(me.materials[0].get("tipo", 0)) / 10.0 if me.materials else 0.0)
    bpy.ops.object.select_all(action="DESELECT")
    for p in meus:
        p[0].select_set(True)
    bpy.context.view_layer.objects.active = meus[0][0]
    bpy.ops.object.join()
    ob = meus[0][0]
    _apaga_o_que_ninguem_ve(ob, grupo)
    if "SO_VER" in os.environ:
        return
    _abre(ob, side)
    _guarda(_coze(ob, grupo, side, samples), grupo, side)
    me = ob.data
    v, _i = _cantos(me)
    mw = np.array(ob.matrix_world)
    v = v @ mw[:3, :3].T + mw[:3, 3]
    uv = np.empty(len(me.loops) * 2, np.float32)
    me.uv_layers.active.data.foreach_get("uv", uv)
    luz = np.empty(len(me.polygons), np.float32)
    me.attributes["acesa"].data.foreach_get("value", luz)
    luz = np.repeat(luz, 3)
    tipo = np.empty(len(me.polygons), np.float32)
    me.attributes["tipo"].data.foreach_get("value", tipo)
    tipo = np.repeat(tipo, 3)
    _exporta([_malha("f_" + grupo, v, uv.reshape(-1, 2), np.stack([luz, luz * 0, tipo], 1))], grupo)


def cozer_chao(samples, side):
    """Só a luz que chega ao chão (o encosto suave dos muros e das plantas; sem a sombra do sol, que fazia manchas)."""
    fixas = list(K.PARTS)
    K.PARTS.clear()
    E.faz(M, set(POSTAS) - {"tufo", "lancil"})
    espalha_pecas(("tufo", "lancil", "cesto"))
    K.PARTS.extend(fixas)
    passo = 0.5
    n = int(2 * P.H / passo)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    for i in range(n):
        for j in range(n):
            x0, y0 = -P.H + i * passo, -P.H + j * passo
            cx, cy = x0 + passo / 2, y0 + passo / 2
            z = P.chao(cx, cy)
            base = P.terreno(cx, cy) if z is None else z
            plano = z is None or abs(base - P.terreno(cx, cy)) > 0.02
            q = []
            for x, y in ((x0, y0), (x0 + passo, y0), (x0 + passo, y0 + passo), (x0, y0 + passo)):
                q.append(bm.verts.new((x, y, (base if plano else P.terreno(x, y)) + 0.012)))
            f = bm.faces.new(q)
            for l in f.loops:
                l[uv].uv = ((l.vert.co.x + P.H) / (2 * P.H), (l.vert.co.y + P.H) / (2 * P.H))
    me = bpy.data.meshes.new("chao_luz")
    bm.to_mesh(me)
    bm.free()
    m = K.mat("branco_luz", "#ffffff", "#ffffff", rough=1.0, tint=0.0)
    b = m.node_tree.nodes["Principled BSDF"]
    for l in list(b.inputs["Base Color"].links):
        m.node_tree.links.remove(l)
    b.inputs["Base Color"].default_value = (0.8, 0.8, 0.8, 1)
    b.inputs["Specular IOR Level"].default_value = 0.0
    me.materials.append(m)
    o = bpy.data.objects.new("chao_luz", me)
    bpy.context.scene.collection.objects.link(o)
    for l in bpy.data.lights:
        if l.type == "SUN":
            l.use_shadow = False
    light = _coze(o, "chao", side, samples) / 0.8
    _guarda(light, "luz_chao", side, 92)


def jogo(p):
    return r3(p[0], p[2], -p[1])


def dados():
    """O que o jogo precisa de saber: o que é sólido, onde está cada peça, a altura do chão, as águas e os letreiros."""
    import base64
    passo = 0.5
    n = int(2 * P.H / passo) + 1
    alt = bytearray()
    for j in range(n):                       # z do jogo, de norte para sul
        for i in range(n):
            z = P.chao(-P.H + i * passo, P.H - j * passo)
            alt.append(255 if z is None else max(0, min(254, round((z + 2.0) / 0.02))))
    pecas = {}
    for name, list_ in POSTAS.items():
        pecas[name] = [round(float(v), 3) for x, y, z, yaw, sx, sy, sz in list_ for v in (x, z, -y, math.atan2(math.sin(yaw), math.cos(yaw)), sx, sz, sy)]
    d = {"nome": "ESTUFA VIVA", "lado": P.H, "sol": r3(*Vector((-0.36, 0.86, 0.50)).normalized()), "solidos": SOLIDS, "pecas": pecas, "alturas": {"n": n, "passo": passo, "b": base64.b64encode(bytes(alt)).decode()},
         "letreiros": [[a, jogo(b), round(c, 3)] for a, b, c in LETREIROS], "placas": [[a, jogo(b), round(c, 3)] for a, b, c in PLACAS], "poleiros": [[*jogo(q[:3]), round(q[3], 2)] for q in PULEIROS],
         "talhoes": [[[round(x, 2), round(-y, 2)] for x, y in poly] for _n, poly, _s in P.TALHOES], "casas": {k: [c["r"][0], c["r"][1], -c["r"][3], -c["r"][2]] for k, c in P.CASAS.items()}, "salas": {k: [c[0], -c[1], r] for k, (c, r) in P.SALAS.items()},
         "ribeiro": [[round(x, 2), round(-y, 2)] for x, y in P.RIBEIRO], "lago": [P.LAGO[0], -P.LAGO[1], P.LAGO_R], "fonte": [P.FONTE[0], -P.FONTE[1]], "rotunda": [P.O[0], -P.O[1], P.RR, P.ILHA], "coreto": [P.CORETO[0], -P.CORETO[1]]}
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "estufa.json").write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    K.log("DADOS", (OUT / "estufa.json").stat().st_size // 1024, "KB", len(SOLIDS), "sólidos", sum(len(v) for v in POSTAS.values()), "peças")


def exporta_palacio():
    """A cobertura, a água e o chão: não levam imagem, desenham-se no jogo."""
    vidros, ferros = cobertura()
    v, u, c = [], [], []
    for q, tom in vidros:
        alto = 1.0 if q[0].z > Z_ANEL - 0.1 else 0.0
        cant = [(0, 0), (1, 0), (1, 1), (0, 1)]
        for tri in ((0, 1, 2), (0, 2, 3)):
            if (q[tri[1]] - q[tri[0]]).cross(q[tri[2]] - q[tri[0]]).length < 1e-6:
                continue
            for i in tri:
                v.append(q[i])
                u.append(cant[i])
                c.append((tom, alto, 0.0))
    vidro = _malha("vidro", np.array(v, float), np.array(u, float), np.array(c, float))
    bm = bmesh.new()
    col = bm.loops.layers.color.new("Cor")
    for q in ferros:
        viga(bm, *q, col)
    me = bpy.data.meshes.new("ferro")
    bm.to_mesh(me)
    bm.free()
    me.color_attributes.active_color_index = 0
    ferro = bpy.data.objects.new("ferro", me)
    bpy.context.scene.collection.objects.link(ferro)
    # A água: discos e a fita do ribeiro. u = para onde corre, v = de margem a margem; cor R = 1 onde corre.
    v, u, c = [], [], []
    for kind, a, b in AGUAS:
        if kind == "disco":
            n, rings = 36, 3
            for k in range(n):
                for r in range(rings):
                    q0, q1 = b * r / rings, b * (r + 1) / rings
                    t0, t1 = TAU * k / n, TAU * (k + 1) / n
                    pts = [(q0, t0), (q1, t0), (q1, t1), (q0, t1)]
                    for tri in ((0, 1, 2), (0, 2, 3)):
                        if r == 0 and tri == (0, 2, 3):
                            continue
                        for i in tri:
                            q, t = pts[i]
                            v.append((a[0] + q * math.cos(t), a[1] + q * math.sin(t), a[2]))
                            u.append((q / b, t / TAU))
                            c.append((0.0, 1.0 if b < 2 else 0.0, 0.0))
        else:
            pts = [Vector(p) for p in a]
            corre = 0.0
            sec = []
            for i, p in enumerate(pts):
                d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
                n_ = Vector((-d.y, d.x, 0)) * b
                sec.append((p - n_, p + n_, corre))
                if i + 1 < len(pts):
                    corre += (pts[i + 1] - p).length
            for (a0, a1, s0), (b0, b1, s1) in zip(sec, sec[1:]):
                for tri in (((a0, s0, 0), (b0, s1, 0), (b1, s1, 1)), ((a0, s0, 0), (b1, s1, 1), (a1, s0, 1))):
                    for q, s, w in tri:
                        v.append(q)
                        u.append((s, w))
                        c.append((1.0, 0.0, 0.0))
    v = np.array([tuple(q) for q in v], float)
    agua = _malha("agua", v, np.array(u, float), np.array(c, float))
    chao = malha_chao()
    _triangula(chao.data)
    v, u, c = [], [], []
    for k, q in enumerate(VIDRINHOS):
        cant = [(0, 0), (1, 0), (1, 1), (0, 1)] if len(q) == 4 else [(0.5, 0), (1, 1), (0, 1)]
        for tri in ((0, 1, 2), (0, 2, 3))[:len(q) - 2]:
            for i in tri:
                v.append(q[i])
                u.append(cant[i])
                c.append(((k * 0.618) % 1.0, 0.0, 0.0))
    vidrinhos = _malha("vidrinho", np.array(v, float), np.array(u, float), np.array(c, float))
    _exporta([vidro, ferro, agua, chao, vidrinhos], "palacio")


PULEIROS = []
PLACAS = []


def main():
    global M
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    K.reset()
    if "THREADS" in os.environ:
        bpy.context.scene.render.threads_mode, bpy.context.scene.render.threads = "FIXED", int(os.environ["THREADS"])
    K.sky("#9ccdf0", "#dcefd6", 0.80)
    K.sun((-0.36, -0.50, 0.86), "#ffedc6", 5.2, 0.75)
    M = E.materiais()
    nums = [int(a) for a in args if a.isdigit()]
    if args[:2] == ["cozer", "pecas"]:
        cozer_pecas(nums[0] if nums else 24, nums[1] if len(nums) > 1 else 4096)
        return
    palacio()
    talhoes()
    obra()
    N_OBRA = len(K.PARTS)
    estufa_casas.faz(sys.modules[__name__])
    for q in K.PARTS[N_OBRA:]:
        q[1] = "vidrinho" if q[1] == "vidrinho" else "casas"
    jardim()
    tris = sum(sum(len(f.vertices) - 2 for f in p[0].data.polygons) for p in K.PARTS)
    K.log("obra", len(K.PARTS), "formas", tris, "triângulos", len(SOLIDS), "sólidos")
    if args[:1] == ["dados"]:
        dados()
    elif args[:1] == ["palacio"]:
        exporta_palacio()
    elif args[:2] == ["cozer", "chao"]:
        cozer_chao(nums[0] if nums else 48, nums[1] if len(nums) > 1 else 2048)
    elif args[:1] == ["cozer"]:
        cozer_fixo(args[1], nums[0] if nums else 24, nums[1] if len(nums) > 1 else 4096)
    if args and args[0] == "ver":
        fixas = list(K.PARTS)
        K.PARTS.clear()
        E.faz(M, set(POSTAS))
        espalha_pecas()
        K.PARTS.extend(fixas)
        malha_chao().data.materials.append(mat_chao())
        agua = K.mat("agua_prova", "#2f9aa0", "#1c6f80", rough=0.08, noise=1.5, tint=0.0, emit=0.10)
        for kind, a, b in AGUAS:
            if kind == "disco":
                lathe([(0.0, 0.0), (b, 0.0)], a, agua, 32)
            else:
                for p, q in zip(a, a[1:]):
                    d = (Vector(q) - Vector(p))
                    n = Vector((-d.y, d.x, 0)).normalized() * b
                    bm = bmesh.new()
                    bm.faces.new([bm.verts.new(Vector(v)) for v in (Vector(p) - n, Vector(q) - n, Vector(q) + n, Vector(p) + n)])
                    K.from_bm(bm, agua, "fixo", 1.0, 0.0, None, None)
        if "SEM_TETO" not in os.environ:
            vidros, ferros = cobertura()
            bm = bmesh.new()
            for q, _t in vidros:
                bm.faces.new([bm.verts.new(p) for p in (q if q[2] != q[3] else q[:3])])
            me = bpy.data.meshes.new("teto")
            bm.to_mesh(me)
            tm = bpy.data.materials.new("teto")
            tm.use_nodes = True
            N, L = tm.node_tree.nodes, tm.node_tree.links
            mx, tr, em = N.new("ShaderNodeMixShader"), N.new("ShaderNodeBsdfTransparent"), N.new("ShaderNodeEmission")
            mx.inputs[0].default_value = 0.30
            em.inputs[0].default_value = (*K.rgb("#e4f6ee"), 1)
            L.new(tr.outputs[0], mx.inputs[1])
            L.new(em.outputs[0], mx.inputs[2])
            L.new(mx.outputs[0], N["Material Output"].inputs[0])
            me.materials.append(tm)
            o = bpy.data.objects.new("teto", me)
            o.visible_shadow = o.visible_diffuse = False
            bpy.context.scene.collection.objects.link(o)
            bm = bmesh.new()
            for q in ferros:
                viga(bm, *q)
            me = bpy.data.meshes.new("ferros")
            bm.to_mesh(me)
            me.materials.append(M.branco)
            o = bpy.data.objects.new("ferros", me)
            bpy.context.scene.collection.objects.link(o)
        for name in args[2:]:
            camara(*OLHOS[name])
            K.prova(os.path.abspath(os.path.join(args[1], "v_%s.png" % name)), int(os.environ.get("AMOSTRAS", "8")))


if __name__ == "__main__":
    main()
