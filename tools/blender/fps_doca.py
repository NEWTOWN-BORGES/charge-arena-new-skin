"""O mapa do duelo em 1.ª pessoa: a DOCA 7 do porto de Voltara.

  python3 fps_doca.py -- ver <imagem.png> [olho]   uma imagem (olhos: cima, patio, armazem, janela, vala, cais, casa)
  python3 fps_doca.py -- solidos                   só art/fps/doca.json (o que é sólido, onde se nasce, onde há luz)
  python3 fps_doca.py -- cozer [amostras] [lado]   a luz cozida e as malhas: art/fps/doca.glb e doca_<zona>.jpg

Aqui Y é o norte e Z a altura; no jogo é x, y (altura) e z = -Y. O lado esquerdo e o direito são iguais: os dois pilotos têm o
mesmo mapa. Cada coisa que se faz aqui diz logo o que tem de sólido (S): a imagem e as paredes nunca se desencontram.
Três caminhos de um lado ao outro: o ARMAZÉM (dois pisos, com janelas para o pátio), o PÁTIO (contentores, uns abertos) e o CAIS
(com uma vala para passar sem ser visto)."""
import contextlib
import json
import math
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np  # noqa: E402
import bpy  # noqa: E402
import bmesh  # noqa: E402
from bpy_extras import bmesh_utils  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
import arena_base as A  # noqa: E402
import cenario_kit as K  # noqa: E402
from cenario_kit import aco, ball, box, cyl, lathe, mat, place, prism, tinta, torus, tube  # noqa: E402

OUT = K.ROOT / "art" / "fps"
PI = math.pi
R = K.RNG
SOLIDS, LAMPS, SIGNS = [], [], []
LADOS = (-1, 1)


@contextlib.contextmanager
def zona(name):
    n = len(K.PARTS)
    yield
    for p in K.PARTS[n:]:
        p[1] = name


def r3(*v):
    return [round(float(x), 3) for x in v]


# ---- o que é sólido (no referencial do jogo). l: 1 = tudo; 2 = só trava quem anda (uma grade: vê-se e atira-se através)
# m: o som e o estilhaço — b betão, m metal, w madeira
def solid(c, s, m="b", yaw=0.0, l=1):
    SOLIDS.append({"c": r3(c[0], c[2], -c[1]), "s": r3(s[0], s[2], s[1]), "y": round(yaw, 4), "m": m, "l": l})


def between(x0, x1, y0, y1, z0, z1, m="b", l=1):
    solid(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), m, 0.0, l)


def ramp(x0, z0, x1, z1, y0, y1, m="b", thick=0.25):
    """Uma rampa ao longo de x, de (x0, z0) a (x1, z1)."""
    pts = [r3(x, z - t, -y) for x, z in ((x0, z0), (x1, z1)) for y in (y0, y1) for t in (0.0, thick)]
    SOLIDS.append({"h": pts, "m": m, "l": 1})


def bloco(x0, x1, y0, y1, z0, z1, m, som="b", l=1, bevel=0.02, pri=1.0):
    """Uma caixa que se vê e que é sólida."""
    box((abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), m, bevel=bevel, seg=1, pri=pri)
    between(x0, x1, y0, y1, z0, z1, som, l)


def caixas(boxes, m, pri=1.0, bevel=0.0):
    """Várias caixas numa só peça (o mesmo tom, a mesma textura seguida)."""
    bm = bmesh.new()
    for x0, x1, y0, y1, z0, z1 in boxes:
        v = [bm.verts.new((x, y, z)) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
        for q in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            bm.faces.new([v[i] for i in q])
    if bevel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, profile=0.6, affect="EDGES")
    return K.from_bm(bm, m, "fixo", pri, 0.0, None, None)


def parede(a, b, fixo, eixo, z1, buracos, esp, m, som="m", nervuras=None, fora=1, z0=0.0, pri=1.0):
    """Uma parede de `a` a `b` ao longo de `eixo`, com `buracos` (de, até, z, z). `nervuras`: chapa ondulada do lado `fora`."""
    xs = sorted({a, b, *[v for h in buracos for v in h[:2]]})
    zs = sorted({z0, z1, *[v for h in buracos for v in h[2:]]})
    cells = []
    for p, q in zip(xs, xs[1:]):
        run = None
        for u, v in zip(zs, zs[1:]):
            mid = ((p + q) / 2, (u + v) / 2)
            empty = any(h[0] < mid[0] < h[1] and h[2] < mid[1] < h[3] for h in buracos)
            if empty:
                run = None
            elif run is not None and abs(cells[run][3] - u) < 1e-6:
                cells[run][3] = v
            else:
                cells.append([p, q, u, v])
                run = len(cells) - 1
    put = (lambda p, q, y0, y1, u, v: (p, q, y0, y1, u, v)) if eixo == "x" else (lambda p, q, y0, y1, u, v: (y0, y1, p, q, u, v))
    caixas([put(p, q, fixo - esp / 2, fixo + esp / 2, u, v) for p, q, u, v in cells], m, pri)
    for p, q, u, v in cells:
        between(*put(p, q, fixo - esp / 2, fixo + esp / 2, u, v), som)
    if nervuras:
        ribs = []
        for p, q, u, v in cells:
            n = max(1, int((q - p) / 0.34))
            for k in range(n):
                c = p + (k + 0.5) * (q - p) / n
                side = fixo + fora * esp / 2
                ribs.append(put(c - 0.08, c + 0.08, min(side, side + fora * 0.05), max(side, side + fora * 0.05), u, v))
        caixas(ribs, nervuras, pri)
    return cells


_FONT = {}


def letras(text, size, loc, m, rot=(PI / 2, 0, 0), deep=0.008, font="Anton-Regular"):
    """Letras pintadas (finas) numa parede ou no chão, centradas."""
    if font not in _FONT:
        _FONT[font] = bpy.data.fonts.load(str(K.ROOT / "art" / "fonts" / (font + ".ttf")))
    c = bpy.data.curves.new("letras", "FONT")
    c.body, c.size, c.font, c.extrude, c.align_x, c.align_y, c.resolution_u = text, size, _FONT[font], deep, "CENTER", "CENTER", 3
    o = bpy.data.objects.new("letras", c)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o)
    bpy.data.objects.remove(o)
    me.materials.clear()
    me["folha"] = False
    return K._dress(me, m, "fixo", 1.2, 0.0, place(loc, rot), None)


def risca(x0, y0, x1, y1, w, m, z=0.006):
    a, b = Vector((x0, y0)), Vector((x1, y1))
    d = (b - a).normalized()
    n = Vector((-d.y, d.x)) * w / 2
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((*p, z)) for p in (a - n, b - n, b + n, a + n)])
    return K.from_bm(bm, m, "fixo", 1.0, 0.0, None, None)


def materiais():
    M = {}
    M["laje"] = A.ladrilho("laje", "#a09b93", "#8f8b85", "#55524e", 3.0, 3.0, 0.035, 0.0, 0.0, 0.9, 0.0, 0.5, 0.42)
    M["alcatrao"] = mat("alcatrao", "#62646c", "#50525a", rough=0.95, noise=1.1, tint=0.03, bump=0.35, bump_scale=70, spots=("#3e3f45", 0.8, 0.34))
    M["piso"] = A.ladrilho("piso", "#74888c", "#66797e", "#3c484c", 2.5, 2.5, 0.02, 0.0, 0.0, 0.45, 0.0, 0.3, 0.34)
    M["betao"] = mat("betao", "#a8a49c", "#918d86", rough=0.9, noise=2.2, tint=0.06, bump=0.25, bump_scale=30, edge=0.4, grime=0.45, spots=("#7a756d", 1.3, 0.30))
    M["muro"] = mat("muro", "#b9ada0", "#a0958a", rough=0.92, noise=1.6, tint=0.05, bump=0.3, bump_scale=24, edge=0.4, grime=0.5, spots=("#776c60", 0.9, 0.32))
    M["chapa"] = tinta("chapa", "#e6dfd0", "#d3cbbb", edge_color="#8d8378", grime=0.45, spots=("#b06a3c", 2.2, 0.20))
    M["chapa_in"] = tinta("chapa_in", "#b9c4c4", "#a6b3b4", edge_color="#6d7a7c", grime=0.4)
    M["faixa"] = tinta("faixa", "#1f8f8a", "#187470", edge_color="#a9d6d2", grime=0.4)
    M["aco"] = aco("aco", "#aab2ba", rough=0.38, edge=0.5)
    M["escuro"] = K.ferro("escuro", "#3d4149", rough=0.55, edge=0.5, edge_color="#8b929c")
    M["grade"] = aco("grade", "#7f8890", rough=0.5, edge=0.4)
    M["amarelo"] = tinta("amarelo", "#f5bd2f", "#dca31c", edge_color="#5e5a50", grime=0.4)
    M["preto"] = tinta("preto", "#2b2d33", "#1f2126", edge_color="#8a8f98", grime=0.3)
    M["tabua"] = K.madeira("tabua", "#c4935a", "#9c6f3e", grain="x", edge=0.4, grime=0.4, tint=0.16)
    M["tabua2"] = K.madeira("tabua2", "#a87a48", "#835a30", grain="z", edge=0.45, grime=0.4, tint=0.14)
    M["borracha"] = mat("borracha", "#2c2d33", "#1e1f24", rough=0.95, noise=7)
    M["branco"] = tinta("branco_tinta", "#ece8df", "#dad5c9", edge_color="#8f8a80", grime=0.25)
    M["risca"] = mat("risca", "#f2c33a", "#c79a24", rough=0.85, noise=6, tint=0.05, spots=("#7d7566", 5.0, 0.42))
    M["risca_b"] = mat("risca_b", "#e9e6de", "#c9c5bb", rough=0.85, noise=6, tint=0.05, spots=("#7d7a74", 5.0, 0.42))
    M["vidro"] = mat("vidro", "#ffdf9c", "#ffc873", emit=1.7, noise=1.2, tint=0.12)
    M["frio"] = mat("frio", "#cfeeff", "#bfe4ff", emit=2.2, tint=0.0)
    M["quente"] = mat("quente", "#ffe2ae", emit=2.6, tint=0.0)
    M["neon"] = mat("neon", "#28d5ff", emit=2.4, tint=0.0)
    M["neon_r"] = mat("neon_r", "#ff5a4a", emit=2.2, tint=0.0)
    M["cartao"] = mat("cartao", "#c8a06c", "#b08a58", rough=0.95, noise=3, tint=0.12, edge=0.3, grime=0.35)
    M["cobre"] = mat("cobre", "#c97b48", "#9c5630", rough=0.4, metal=0.7, noise=6, edge=0.3, grime=0.3)
    for name, a, b in (("vermelho", "#c8402f", "#a83022"), ("azul", "#2f6fb4", "#235791"), ("verde", "#3b8f5a", "#2d7246"), ("laranja", "#e07a2c", "#bf6120"),
                       ("roxo", "#7654c0", "#5c3f9c"), ("ciano", "#2f9ba4", "#237a83"), ("creme", "#e4dccb", "#cfc6b3")):
        M[name] = tinta(name, a, b, edge_color="#d8cfc2" if name != "creme" else "#8a8174", grime=0.5, spots=("#7a4a2c", 2.4, 0.22))
    return M


def contentor(x, y, z, m, M, yaw=0.0, aberto=False, dizer=None, w=6.06, d=2.44, h=2.6, so_ver=False):
    at = place((x, y, z), (0, 0, yaw))
    cos, sin = math.cos(yaw), math.sin(yaw)
    def pt(px, py):
        return (x + px * cos - py * sin, y + px * sin + py * cos)
    e = 0.07
    n = 17
    if aberto:
        box((w, d, 0.12), (0, 0, 0.06), M["tabua2"], bevel=0, at=at)
        box((w, d, 0.08), (0, 0, h - 0.04), m, bevel=0, at=at)
        for s in LADOS:
            box((w, e, h - 0.1), (0, s * (d / 2 - 0.09), h / 2), m, bevel=0, at=at)
            box((w * 0.7, 0.05, 0.05), (0, s * (d / 2 - 0.16), h - 0.16), M["frio"], bevel=0, at=at)
            c = pt(0, s * (d / 2 - 0.07))
            solid((c[0], c[1], z + h / 2), (w, 0.14, h), "m", yaw)
        solid((x, y, z + h - 0.05), (w, d, 0.1), "m", yaw)
        solid((x, y, z + 0.05), (w, d, 0.1), "w", yaw)
        LAMPS.append([r3(x, z + h - 0.35, -y), "bfe6ff", 0.5, 4.5])
    else:
        box((w - 0.12, d - 0.14, h - 0.08), (0, 0, h / 2), m, bevel=0, at=at)
        if not so_ver:
            solid((x, y, z + h / 2), (w, d, h), "m", yaw)
    for k in range(n):
        for s in LADOS:
            box((w / n * 0.50, 0.07, h - 0.26), (-w / 2 + (k + 0.5) * w / n, s * (d / 2 - 0.055), h / 2), m, bevel=0, at=at, pri=0.9)
    for zz in (0.07, h - 0.07):
        for s in LADOS:
            box((w, 0.10, 0.14), (0, s * (d / 2 - 0.04), zz), m, bevel=0.012, seg=1, at=at)
            if not (aberto and zz < 1):
                box((0.10, d, 0.14), (s * (w / 2 - 0.05), 0, zz), m, bevel=0.012, seg=1, at=at)
    for sx in LADOS:
        for sy in LADOS:
            box((0.15, 0.15, h), (sx * (w / 2 - 0.06), sy * (d / 2 - 0.06), h / 2), m, bevel=0.012, seg=1, at=at)
            for zz in (0.08, h - 0.08):
                box((0.19, 0.19, 0.17), (sx * (w / 2 - 0.07), sy * (d / 2 - 0.07), zz), M["escuro"], bevel=0.015, seg=1, at=at)
        if not aberto:
            for sy in (-0.56, 0.56):
                box((0.06, d / 2 - 0.16, h - 0.30), (sx * (w / 2 - 0.02), sy, h / 2), m, bevel=0.01, seg=1, at=at)
                for q in (-0.22, 0.22):
                    cyl(0.022, h - 0.24, (sx * (w / 2 + 0.03), sy + q, h / 2), M["aco"], seg=6, bevel=0, at=at)
                    box((0.05, 0.16, 0.05), (sx * (w / 2 + 0.05), sy + q * 0.4, h * 0.42), M["aco"], bevel=0, at=at)
    if dizer:
        for s in LADOS:
            ob = letras(dizer, 0.92, (0, 0, 0), M["branco"] if m.name not in ("creme",) else M["preto"])
            ob.data.transform(place((x, y, z), (0, 0, yaw)) @ place((0, s * (d / 2 + 0.004), h * 0.52), (0, 0, 0 if s < 0 else PI)))


def barreira(x, y, M, yaw=0.0, w=2.1):
    at = place((x, y, 0), (0, 0, yaw))
    prism([(-0.33, 0), (0.33, 0), (0.33, 0.16), (0.15, 0.42), (0.11, 1.06), (-0.11, 1.06), (-0.15, 0.42), (-0.33, 0.16)], w, (0, 0, 0), M["betao"], rot=(PI / 2, 0, PI / 2), bevel=0.02, at=at)
    for s in LADOS:
        for k in range(4):
            box((0.20, 0.012, 0.15), (-w * 0.36 + k * w * 0.24, s * 0.131, 0.86), M["amarelo" if k % 2 == 0 else "preto"], bevel=0, at=at, rot=(s * 0.06, 0, 0))
    solid((x, y, 0.53), (w, 0.46, 1.06), "b", yaw)


def caixa(x, y, z, s, M, turn=0.0, h=None):
    h = h or s
    A.caixote((x, y, z), s, M["tabua"], M["tabua2"], turn, h)
    solid((x, y, z + h / 2), (s, s, h), "w", turn)


def bidao(x, y, m, M, z=0.0, h=0.92, r=0.30):
    lathe([(0, 0), (r - 0.02, 0), (r, 0.03), (r, h * 0.32), (r + 0.015, h * 0.34), (r, h * 0.36), (r, h * 0.64), (r + 0.015, h * 0.66), (r, h * 0.68), (r, h - 0.03), (r - 0.02, h), (r - 0.05, h), (r - 0.06, h - 0.03), (0, h - 0.03)],
          (x, y, z), m, 14, pri=1.1)


def bidoes(x, y, ms, M):
    for k, m in enumerate(ms):
        a = k * math.tau / 3 + 0.4
        bidao(x + 0.36 * math.cos(a), y + 0.36 * math.sin(a), M[m], M)
    solid((x, y, 0.46), (1.05, 1.05, 0.92), "m", 0.3)


def candeeiro(x, y, M, h=5.2, para=1):
    lathe([(0, 0), (0.20, 0), (0.20, 0.35), (0.11, 0.42), (0.075, h * 0.7), (0.06, h), (0, h)], (x, y, 0), M["escuro"], 10)
    tube([(x, y, h - 0.05), (x, y + para * 0.5, h + 0.25), (x, y + para * 1.15, h + 0.22)], 0.045, M["escuro"], seg=6, steps=3)
    box((0.34, 0.62, 0.12), (x, y + para * 1.3, h + 0.20), M["escuro"], bevel=0.03, seg=1)
    box((0.26, 0.5, 0.03), (x, y + para * 1.3, h + 0.13), M["quente"], bevel=0)
    K.lamp((x, y + para * 1.3, h + 0.05), "#ffdca8", 160, 0.3, to=(x, y + para * 1.3, 0), wide=0.5)
    between(x - 0.15, x + 0.15, y - 0.15, y + 0.15, 0, h, "m")


def corrimao(pts, M, h=1.0, l=2, solido=True):
    """Uma grade: prumos, dois tubos e o rodapé. Trava quem anda, deixa passar os tiros."""
    for a, b in zip(pts, pts[1:]):
        a, b = Vector(a), Vector(b)
        ln = (b - a).length
        n = max(1, round(ln / 1.1))
        for i in range(n + 1):
            p = a.lerp(b, i / n)
            box((0.05, 0.05, h), (p.x, p.y, p.z + h / 2), M["amarelo"], bevel=0)
        for z in (h, h * 0.52):
            tube([a + Vector((0, 0, z)), b + Vector((0, 0, z))], 0.028, M["amarelo"], seg=6, steps=1)
        flat = Vector((b.x - a.x, b.y - a.y, 0))
        if solido and abs(b.z - a.z) < 0.05:
            solid(((a.x + b.x) / 2, (a.y + b.y) / 2, a.z + h / 2 + 0.05), (flat.length, 0.08, h + 0.1), "m", math.atan2(flat.y, flat.x), l)
        elif solido:
            q = [r3(p.x + ox, p.z + zz, -(p.y + oy)) for p in (a, b) for ox, oy in ((0, -0.04), (0, 0.04)) for zz in (0, h + 0.1)]
            SOLIDS.append({"h": q, "m": "m", "l": l})


def chao(M):
    with zona("chao"):
        vala = [(-14, -13.5), (14, -13.5), (14, -10.5), (-14, -10.5)]
        dentro = [(-15, 7), (15, 7), (15, 17), (-15, 17)]
        A.terreno([(-24, -17), (24, -17), (24, 17), (-24, 17)], [vala, dentro], 0.0, M["laje"], 1.0)
        A.terreno(dentro, [], 0.0, M["piso"], 1.0)
        # O pátio de alcatrão, por cima das lajes, com a linha do comboio.
        for x0, x1, y0, y1 in ((-17.6, 17.6, -6.4, 6.6), (-24, 24, -9.9, -6.8)):
            A.rect(x0, y0, x1, y1, 0.004, M["alcatrao"], 1.0)
        for dy in (-0.55, 0.55):
            caixas([(-24, 24, -8.3 + dy - 0.035, -8.3 + dy + 0.035, -0.02, 0.035)], M["aco"])
            caixas([(-24, 24, -8.3 + dy * 1.17 - 0.03, -8.3 + dy * 1.17 + 0.03, -0.02, 0.012)], M["escuro"])
        for s in LADOS:
            risca(s * 17.9, -6.2, s * 17.9, 6.4, 0.14, M["risca"])
            risca(s * 4.2, 6.3, s * 16.6, 6.3, 0.12, M["risca"])
            risca(s * 1.6, -9.98, s * 23.6, -9.98, 0.12, M["risca"])
            risca(s * 1.6, -14.0, s * 14.6, -14.0, 0.10, M["risca_b"])
            for k in range(6):
                risca(s * (5.2 + k * 0.55), -6.25, s * (5.65 + k * 0.55), -5.65, 0.13, M["risca"])
            letras("7", 3.0, (s * 16.2, -8.35, 0.008), M["risca_b"], (0, 0, -s * PI / 2), 0.0005)
            for y in (9.2, 13.9):
                risca(s * 3.0, y, s * 13.8, y, 0.09, M["risca"])
        letras("DOCA 7", 1.7, (0, -15.0 + 3.0 * 0, 0.008), M["risca_b"], (0, 0, 0), 0.0005)
        # A vala: paredes, chão, rampas, um cano e luzes de serviço.
        caixas([(-14, 14, -13.5, -13.44, -1.6, 0.0), (-14, 14, -10.56, -10.5, -1.6, 0.0)], M["betao"], 1.0)
        A.rect(-10, -13.5, 10, -10.5, -1.5, M["laje"], 1.0)
        for s in LADOS:
            bm = bmesh.new()
            bm.faces.new([bm.verts.new(p) for p in ((s * 14, -13.5, 0), (s * 14, -10.5, 0), (s * 10, -10.5, -1.5), (s * 10, -13.5, -1.5))])
            for f in bm.faces:
                f.normal_update()
                if f.normal.z < 0:
                    f.normal_flip()
            K.from_bm(bm, M["betao"], "fixo", 1.0, 0.0, None, None)
            ramp(s * 14, 0.0, s * 10, -1.5, -13.5, -10.5)
            for k in range(5):
                box((0.07, 2.9, 0.035), (s * (10.7 + k * 0.66), -12, -1.5 + (0.7 + k * 0.66) * 0.375 + 0.012), M["amarelo"], bevel=0, rot=(0, -s * 0.359, 0))
            box((0.5, 0.05, 0.10), (s * 7.4, -13.40, -0.42), M["frio"], bevel=0)
            LAMPS.append([r3(s * 7.4, -0.5, 13.2), "bfe6ff", 0.6, 4.0])
            K.lamp((s * 7.4, -13.2, -0.45), "#cfeeff", 14, 0.2)
        tube([(-13.4, -13.30, -0.75), (-9, -13.30, -1.15), (9, -13.30, -1.15), (13.4, -13.30, -0.75)], 0.09, M["cobre"], seg=8, steps=2)
        for x in range(-8, 9, 4):
            torus(0.10, 0.025, (x, -13.30, -1.15), M["escuro"], rot=(0, PI / 2, 0), seg=10, side=5)
        # O lancil do cais e os cabeços.
        caixas([(-24, 24, -17.0, -16.62, 0.0, 0.16)], M["betao"], 1.0, 0.02)
        between(-24, 24, -17.0, -16.62, 0.0, 0.16, "b")
        for s in LADOS:
            for x in (3.6, 9.4, 17.5):
                lathe([(0, 0), (0.24, 0), (0.24, 0.05), (0.13, 0.10), (0.13, 0.30), (0.24, 0.36), (0.22, 0.46), (0, 0.48)], (s * x, -16.2, 0), M["escuro"], 12)
                between(s * x - 0.2, s * x + 0.2, -16.4, -16.0, 0, 0.46, "m")
    between(-24, 24, -10.5, 17, -2.6, 0.0, "b")
    between(-24, 24, -17.4, -13.5, -2.6, 0.0, "b")
    between(-24, -14, -13.5, -10.5, -2.6, 0.0, "b")
    between(14, 24, -13.5, -10.5, -2.6, 0.0, "b")
    between(-10.1, 10.1, -13.5, -10.5, -2.6, -1.5, "b")
    # A passagem por cima da vala.
    with zona("patio"):
        caixas([(x - 0.045, x + 0.045, -13.6, -10.4, -0.05, 0.02) for x in np.linspace(-1.2, 1.2, 14)], M["grade"])
        caixas([(-1.28, 1.28, y - 0.05, y + 0.05, -0.12, 0.0) for y in (-13.4, -12.0, -10.6)], M["escuro"])
        between(-1.25, 1.25, -13.55, -10.45, -0.10, 0.02, "m")


def armazem(M):
    with zona("armazem"):
        # As paredes: lambril de betão, chapa por cima, e fora chapa ondulada.
        porta = (10.5, 13.5, 0.0, 3.0)
        for s in LADOS:
            parede(7.0, 17.0, s * 14.85, "y", 6.4, [porta], 0.3, M["chapa_in"], nervuras=M["chapa"], fora=s)
            for y in (10.38, 13.62):
                caixas([(s * 14.62, s * 15.12, y - 0.12, y + 0.12, 0, 3.1)], M["amarelo"], 1.0, 0.01)
            caixas([(s * 14.62, s * 15.12, 10.26, 13.74, 3.0, 3.22)], M["amarelo"], 1.0, 0.01)
            letras("ARMAZÉM", 0.62, (s * 15.10, 12.0, 3.72), M["faixa"], (PI / 2, 0, s * PI / 2))
        buracos = [(-2.2, 2.2, 0.0, 3.3), (-0.75, 0.75, 3.2, 5.4)]
        for s in LADOS:
            buracos += [(min(s * 8.6, s * 11.0), max(s * 8.6, s * 11.0), 0.0, 2.7), (min(s * 3.6, s * 7.2), max(s * 3.6, s * 7.2), 4.15, 5.75)]
        buracos[0] = (-2.2, 2.2, 0.0, 3.05)
        parede(-15.0, 15.0, 7.15, "x", 6.4, buracos, 0.3, M["chapa_in"], nervuras=M["chapa"], fora=-1)
        parede(-15.0, 15.0, 16.85, "x", 6.4, [], 0.3, M["chapa_in"])
        caixas([(-14.7, 14.7, 16.60, 16.70, 0.0, 1.15)], M["faixa"], 0.8)
        caixas([(-15.05, 15.05, 6.90, 6.995, 5.86, 6.22)], M["faixa"], 1.0)
        letras("DOCA 7", 1.05, (0, 6.93, 0.0 + 6.95), M["neon"], deep=0.05)
        caixas([(-2.1, 2.1, 6.90, 7.0, 6.35, 6.5)], M["escuro"])
        for x in (-1.6, 1.6):
            caixas([(x - 0.05, x + 0.05, 6.95, 7.05, 6.2, 7.3)], M["escuro"])
        # O portão de enrolar, parado a meia altura: passa-se a deslizar.
        caixas([(-2.2, 2.2, 7.10, 7.20, 1.30 + k * 0.175, 1.30 + k * 0.175 + 0.155) for k in range(10)], M["laranja"], 1.1)
        caixas([(-2.25, 2.25, 7.06, 7.24, 1.22, 1.32)], M["escuro"], 1.1)
        between(-2.2, 2.2, 7.05, 7.25, 1.24, 3.05, "m")
        for x in LADOS:
            caixas([(x * 2.2 - 0.09, x * 2.2 + 0.09, 6.92, 7.36, 0, 3.15)], M["amarelo"], 1.0, 0.01)
        caixas([(-2.4, 2.4, 6.90, 7.40, 3.05, 3.13)], M["amarelo"], 1.0)
        for s in LADOS:
            x = s * 9.8
            for e in LADOS:
                caixas([(x + e * 1.24 - 0.07, x + e * 1.24 + 0.07, 6.93, 7.37, 0, 2.8)], M["faixa"], 1.0, 0.01)
            caixas([(x - 1.31, x + 1.31, 6.93, 7.37, 2.70, 2.84)], M["faixa"], 1.0, 0.01)
            box((0.9, 0.08, 0.16), (x, 6.95, 3.05), M["neon" if s < 0 else "neon_r"], bevel=0.02, seg=1)
            # As janelas do andar de cima, com caixilho.
            w = s * 5.4
            for e in (-1.8, -0.6, 0.6, 1.8):
                caixas([(w + e - 0.04, w + e + 0.04, 7.02, 7.28, 4.15, 5.75)], M["escuro"])
            caixas([(w - 1.95, w + 1.95, 6.92, 7.38, 4.06, 4.16), (w - 1.95, w + 1.95, 6.92, 7.38, 5.74, 5.82)], M["escuro"])
        # Os pilares, as asnas e o telhado com três claraboias.
        for x in (-15, -10, -5, 0, 5, 10, 15):
            for y in (16.55,):
                q = max(-14.6, min(14.6, x))
                caixas([(q - 0.11, q + 0.11, y - 0.12, y - 0.09, 0, 6.3), (q - 0.11, q + 0.11, y + 0.09, y + 0.12, 0, 6.3), (q - 0.02, q + 0.02, y - 0.1, y + 0.1, 0, 6.3)], M["escuro"])
        for x in (-12.5, -7.5, -2.5, 2.5, 7.5, 12.5):
            tube([(x, 7.2, 6.25), (x, 16.8, 6.25)], 0.055, M["escuro"], seg=6, steps=1)
            tube([(x, 7.2, 6.55), (x, 12, 7.35), (x, 16.8, 6.55)], 0.055, M["escuro"], seg=6, steps=1)
            for k in range(6):
                y0, y1 = 7.6 + k * 1.5, 8.35 + k * 1.5
                top = lambda y: 6.55 + 0.8 * (1 - abs(y - 12) / 4.8)
                tube([(x, y0, 6.25), (x, y1, top(y1))], 0.03, M["escuro"], seg=5, steps=1)
                tube([(x, y1, top(y1)), (x, y1 + 0.75, 6.25)], 0.03, M["escuro"], seg=5, steps=1)
        for x0, x1, luz in ((-15.2, -12.4, 0), (-12.4, -9.4, 1), (-9.4, -1.6, 0), (-1.6, 1.6, 1), (1.6, 9.4, 0), (9.4, 12.4, 1), (12.4, 15.2, 0)):
            for y0, y1, z0, z1 in ((6.7, 12.0, 6.52, 7.45), (17.3, 12.0, 6.52, 7.45)):
                bm = bmesh.new()
                quads = [((x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1))]
                if luz:
                    a, b = y0 + (y1 - y0) * 0.30, y0 + (y1 - y0) * 0.86
                    za, zb = z0 + (z1 - z0) * 0.30, z0 + (z1 - z0) * 0.86
                    quads = [((x0, y0, z0), (x1, y0, z0), (x1, a, za), (x0, a, za)), ((x0, b, zb), (x1, b, zb), (x1, y1, z1), (x0, y1, z1))]
                for q in quads:
                    bm.faces.new([bm.verts.new(p) for p in q])
                    bm.faces.new([bm.verts.new((p[0], p[1], p[2] + 0.06)) for p in q[::-1]])
                me = bpy.data.meshes.new("telha")
                bm.to_mesh(me)
                bm.free()
                me["folha"] = False
                K._dress(me, M["chapa_in"] if not luz else M["chapa"], "fixo", 0.6, 0.0, place(), None)
                if luz:
                    for k in range(4):
                        x = x0 + (k + 0.5) * (x1 - x0) / 4
                        tube([(x, a, za + 0.03), (x, b, zb + 0.03)], 0.035, M["escuro"], seg=4, steps=1)
        between(-15.2, 15.2, 6.7, 17.3, 6.9, 7.3, "m")
        # O andar de cima: a plataforma, os pilares, as escadas dos dois lados.
        caixas([(-8, 8, 7.3, 10.2, 3.10, 3.20)], M["grade"], 1.2)
        caixas([(-8, 8, 10.08, 10.24, 2.92, 3.20), (-8, 8, 7.3, 7.42, 2.92, 3.10)] + [(x - 0.06, x + 0.06, 7.3, 10.2, 2.94, 3.10) for x in range(-8, 9, 2)], M["amarelo"], 0.8)
        between(-8, 8, 7.0, 10.2, 3.02, 3.20, "m")
        for x in (-7.9, -2.7, 2.7, 7.9):
            caixas([(x - 0.09, x + 0.09, 10.02, 10.20, 0, 3.0)], M["escuro"], 1.0, 0.01)
            between(x - 0.09, x + 0.09, 10.02, 10.20, 0, 3.0, "m")
        for s in LADOS:
            caixas([(s * 4.8, s * 6.2, 10.2, 11.65, 3.10, 3.20)], M["grade"], 1.2)
            between(s * 4.8, s * 6.2, 10.2, 11.65, 3.05, 3.20, "m")
            caixas([(s * 4.88 - 0.07, s * 4.88 + 0.07, 11.45, 11.6, 0, 3.1)], M["escuro"])
            n = 15
            for k in range(n):
                x = 11.2 - (k + 0.5) * 5.0 / n
                z = (k + 1) * 3.2 / n
                box((0.36, 1.36, 0.05), (s * x, 10.95, z - 0.03), M["grade"], bevel=0)
            for y in (10.26, 11.64):
                tube([(s * 11.35, y, 0.05), (s * 6.2, y, 3.12)], 0.07, M["amarelo"], seg=4, steps=1)
            ramp(s * 11.2, 0.0, s * 6.2, 3.2, 10.25, 11.65, "m")
            corrimao([(s * 11.0, 11.66, 0.12), (s * 6.2, 11.66, 3.2)], M)
            corrimao([(s * 6.2, 11.66, 3.2), (s * 4.8, 11.66, 3.2), (s * 4.8, 10.2, 3.2)], M)
            corrimao([(s * 6.25, 10.18, 3.2), (s * 8.0, 10.18, 3.2), (s * 8.0, 7.35, 3.2)], M)
        corrimao([(-4.8, 10.18, 3.2), (4.8, 10.18, 3.2)], M)
        # As estantes, com carga; atrás delas passa-se.
        cargas = ["cartao", "tabua", "azul", "cartao", "laranja", "verde", "cartao", "ciano"]
        for s in LADOS:
            for x in (3.5, 5.83, 8.16, 10.5):
                for y in (14.1, 15.1):
                    caixas([(s * x - 0.05, s * x + 0.05, y - 0.05, y + 0.05, 0, 3.7)], M["laranja"])
                tube([(s * x, 14.1, 0.4), (s * x, 15.1, 1.6), (s * x, 14.1, 2.8)], 0.02, M["laranja"], seg=4, steps=1)
            for z in (0.14, 1.36, 2.58):
                caixas([(s * 3.5, s * 10.5, 14.05, 14.13, z - 0.06, z + 0.06), (s * 3.5, s * 10.5, 15.07, 15.15, z - 0.06, z + 0.06)], M["azul"])
                caixas([(s * 3.5, s * 10.5, 14.05, 15.15, z + 0.05, z + 0.09)], M["tabua2"])
                x = 3.72
                while x < 9.9:
                    w = R.choice((0.62, 0.8, 1.0, 1.15))
                    if x + w > 10.35:
                        break
                    h = R.uniform(0.5, 0.98)
                    if R.random() < 0.93:
                        box((w * 0.95, 0.96, h), (s * (x + w / 2), 14.6 + R.uniform(-0.03, 0.03), z + 0.09 + h / 2), M[R.choice(cargas)], bevel=0.015, seg=1, rot=(0, 0, R.uniform(-0.03, 0.03)))
                    x += w + 0.05
            between(s * 3.45, s * 10.55, 14.05, 15.15, 0, 3.6, "m")
        # Caixotes, bidões, paletes, um empilhador ao meio.
            caixa(s * 4.3, 12.35, 0, 1.2, M, 0.08 * s)
            caixa(s * 5.35, 12.7, 0, 0.85, M, -0.25 * s)
            caixa(s * 3.5, 8.45, 0, 1.15, M, 0.0)
            caixa(s * 6.55, 8.25, 0, 1.1, M, 0.05 * s)
            caixa(s * 6.55, 8.25, 1.1, 0.95, M, -0.12 * s)
            bidoes(s * 13.6, 8.3, ("azul", "azul", "vermelho"), M)
            bidoes(s * 12.4, 15.6, ("verde", "laranja", "verde"), M)
            for k in range(5):
                box((1.15, 1.0, 0.11), (s * 13.4, 15.1 - 0.03 * k, 0.07 + k * 0.13), M["tabua2"], bevel=0, rot=(0, 0, 0.05 * k))
            solid((s * 13.4, 15.05, 0.33), (1.15, 1.0, 0.66), "w")
            K.lamp((s * 7.5, 12.6, 5.5), "#ffe0b0", 330, 0.5, to=(s * 7.5, 12.6, 0), wide=0.5)
            K.lamp((s * 2.6, 8.7, 2.8), "#cfeeff", 45, 0.9, to=(s * 2.6, 8.7, 0), wide=0.12)
            box((1.3, 0.10, 0.06), (s * 2.6, 8.7, 2.88), M["frio"], bevel=0)
            box((1.3, 0.10, 0.06), (s * 5.6, 16.4, 4.6), M["frio"], bevel=0)
            K.lamp((s * 6.5, 16.2, 4.5), "#cfeeff", 60, 1.3, to=(s * 6.5, 15.4, 0), wide=0.12)
            for x in (s * 7.5,):
                lathe([(0.0, 0.0), (0.36, 0.0), (0.30, 0.16), (0.10, 0.26), (0, 0.26)], (x, 12.6, 5.55), M["escuro"], 14)
                cyl(0.27, 0.03, (x, 12.6, 5.56), M["quente"], seg=14, bevel=0)
                tube([(x, 12.6, 5.8), (x, 12.6, 6.9)], 0.015, M["escuro"], seg=4, steps=1)
            LAMPS.append([r3(s * 7.5, 5.2, -12.6), "ffe0b0", 1.0, 9.0])
            LAMPS.append([r3(s * 2.6, 2.5, -8.7), "cfeeff", 0.5, 4.0])
        empilhador(0.0, 13.4, M)
        letras("SAÍDA", 0.34, (0, 7.33, 5.62), M["neon"], (PI / 2, 0, PI), 0.02)
        for s in LADOS:
            letras("SAÍDA  →" if s > 0 else "←  SAÍDA", 0.34, (s * 12.6, 16.58, 2.6), M["branco"], (PI / 2, 0, 0))
        letras("PERIGO · CARGA SUSPENSA", 0.42, (0, 16.58, 3.1), M["amarelo"], (PI / 2, 0, 0))


def empilhador(x, y, M):
    at = place((x, y, 0))
    box((1.5, 1.05, 0.72), (-0.1, 0, 0.62), M["amarelo"], bevel=0.08, seg=2, at=at)
    box((0.6, 1.0, 0.5), (-0.72, 0, 1.0), M["preto"], bevel=0.08, seg=2, at=at)
    for sx, r in ((0.55, 0.27), (-0.6, 0.22)):
        for sy in LADOS:
            cyl(r, 0.2, (sx, sy * 0.48, r), M["borracha"], rot=(PI / 2, 0, 0), seg=16, bevel=0.03, at=at)
            cyl(r * 0.5, 0.22, (sx, sy * 0.49, r), M["aco"], rot=(PI / 2, 0, 0), seg=10, bevel=0.01, at=at)
    for sx in (-0.75, 0.42):
        for sy in LADOS:
            box((0.07, 0.07, 1.15), (sx, sy * 0.46, 1.55), M["escuro"], bevel=0, at=at)
    box((1.35, 1.05, 0.07), (-0.16, 0, 2.14), M["escuro"], bevel=0.02, seg=1, at=at)
    for sy in LADOS:
        box((0.10, 0.10, 2.7), (0.86, sy * 0.36, 1.4), M["escuro"], bevel=0, at=at)
        box((1.15, 0.12, 0.05), (1.48, sy * 0.28, 0.72), M["aco"], bevel=0, at=at)
    for z in (0.5, 1.5, 2.7):
        box((0.08, 0.8, 0.10), (0.86, 0, z), M["escuro"], bevel=0, at=at)
    box((1.05, 1.0, 0.11), (1.52, 0, 0.80), M["tabua2"], bevel=0, at=at)
    box((0.95, 0.92, 0.85), (1.52, 0, 1.28), M["cartao"], bevel=0.02, seg=1, at=at)
    solid((x + 0.0, y, 0.75), (1.9, 1.1, 1.5), "m")
    solid((x + 1.45, y, 1.2), (1.25, 1.0, 1.05), "w")


def patio(M):
    with zona("patio"):
        contentor(0, 1.15, 0, M["vermelho"], M, PI / 2, dizer="ROSCA & FILHOS")
        contentor(0, -4.2, 0, M["azul"], M, 0.0, dizer="VOLTARA PORTO")
        contentor(0.25, -4.25, 2.6, M["laranja"], M, 0.14, dizer="BIGORNA MINAS")
        contentor(-8.2, -1.4, 0, M["ciano"], M, 0.0, aberto=True, dizer="BATIDA MED")
        contentor(8.2, -1.4, 0, M["roxo"], M, 0.0, aberto=True, dizer="ÓRBITA ESPAÇO")
        contentor(-13.2, 2.2, 0, M["creme"], M, PI / 2, dizer="RAIO SOLAR")
        contentor(13.2, 2.2, 0, M["verde"], M, PI / 2, dizer="BROTO BIO")
        contentor(-13.2, 3.1, 2.6, M["azul"], M, PI / 2 + 0.10, dizer="FAÍSCA")
        contentor(13.2, 3.1, 2.6, M["vermelho"], M, PI / 2 - 0.10, dizer="GANCHO MAR")
        # Da porta de cima passa-se para o telhado do contentor.
        caixas([(x - 0.04, x + 0.04, 4.2, 7.02, 3.12, 3.20) for x in np.linspace(-0.72, 0.72, 9)], M["grade"], 1.1)
        caixas([(-0.80, -0.72, 4.2, 7.02, 3.02, 3.20), (0.72, 0.80, 4.2, 7.02, 3.02, 3.20), (-0.8, 0.8, 4.2, 4.28, 3.02, 3.2)], M["amarelo"])
        between(-0.78, 0.78, 4.2, 7.02, 3.05, 3.20, "m")
        for s in LADOS:
            corrimao([(s * 0.78, 4.3, 3.2), (s * 0.78, 6.95, 3.2)], M)
            caixa(s * 1.86, 3.35, 0, 1.2, M, 0.0)
            caixa(s * 4.25, -1.0, 0, 1.25, M, 0.10 * s)
            caixa(s * 4.35, -0.95, 1.25, 0.8, M, 0.35 * s)
            caixa(s * 3.75, 0.25, 0, 0.8, M, -0.2 * s)
            barreira(s * 5.4, 4.6, M)
            barreira(s * 10.2, 3.9, M, PI / 2)
            barreira(s * 5.6, -7.0 + 0.75, M)
            barreira(s * 11.6, -5.4, M, 0.12 * s)
            barreira(s * 16.2, -4.4, M, PI / 2)
            barreira(s * 16.3, 5.2, M, PI / 2 + 0.1)
            bidoes(s * 10.4, -4.0, ("laranja", "vermelho", "laranja"), M)
            candeeiro(s * 11.3, 6.55, M, 4.6, -1)
            candeeiro(s * 17.2, -10.2, M, 5.4, -1)
            for k in range(3):
                torus(0.27, 0.115, (s * 7.2, 5.6, 0.12 + k * 0.215), M["borracha"], seg=16, side=8)
            solid((s * 7.2, 5.6, 0.33), (0.72, 0.72, 0.66), "w")
        # O vagão de mercadorias, com uma caldeira em cima.
        box((7.3, 2.3, 0.20), (0, -8.3, 1.02), M["tabua2"], bevel=0.02, seg=1)
        box((7.3, 0.18, 0.30), (0, -8.3 - 1.08, 0.88), M["escuro"], bevel=0.02, seg=1)
        box((7.3, 0.18, 0.30), (0, -8.3 + 1.08, 0.88), M["escuro"], bevel=0.02, seg=1)
        for sx in (-2.7, -1.9, 1.9, 2.7):
            for sy in LADOS:
                cyl(0.36, 0.13, (sx, -8.3 + sy * 0.58, 0.39), M["aco"], rot=(PI / 2, 0, 0), seg=18, bevel=0.02)
            tube([(sx, -8.9, 0.39), (sx, -7.7, 0.39)], 0.05, M["escuro"], seg=6, steps=1)
        for s in LADOS:
            box((1.7, 1.9, 0.34), (s * 2.3, -8.3, 0.62), M["escuro"], bevel=0.04, seg=1)
            cyl(0.13, 0.3, (s * 3.8, -8.85, 0.95), M["escuro"], rot=(0, PI / 2, 0), seg=10)
            cyl(0.13, 0.3, (s * 3.8, -7.75, 0.95), M["escuro"], rot=(0, PI / 2, 0), seg=10)
            box((0.16, 2.0, 0.5), (s * 0.95, -8.3, 1.36), M["tabua2"], bevel=0)
        lathe([(0, -1.65), (0.55, -1.62), (0.88, -1.40), (0.92, -1.2), (0.92, 1.2), (0.88, 1.40), (0.55, 1.62), (0, 1.65)], (0, -8.3, 2.08), M["cobre"], 24, rot=(0, PI / 2, 0))
        for x in (-1.1, 0.0, 1.1):
            torus(0.93, 0.035, (x, -8.3, 2.08), M["escuro"], rot=(0, PI / 2, 0), seg=24, side=5)
        between(-3.65, 3.65, -9.45, -7.15, 0.28, 1.12, "m")
        between(-1.65, 1.65, -9.2, -7.4, 1.12, 2.95, "m")
        # As casas de partida: uma parede com saída ao meio, telheiro por cima.
        for s in LADOS:
            for y0, y1 in ((-6.2, -1.8), (1.8, 6.2)):
                caixas([(s * 17.85, s * 18.15, y0, y1, 0, 3.0)], M["muro"], 1.0, 0.02)
                between(s * 17.85, s * 18.15, y0, y1, 0, 3.0, "b")
                caixas([(s * 17.80, s * 18.20, y0, y1, 1.0, 1.32)], M["faixa" if s < 0 else "laranja"], 1.0)
            for y in (-6.1, -1.9, 1.9, 6.1):
                caixas([(s * 18 - 0.12, s * 18 + 0.12, y - 0.12, y + 0.12, 0, 3.4)], M["escuro"], 1.0, 0.01)
            for y in (-6.1, 6.1):
                caixas([(s * 23.3 - 0.1, s * 23.3 + 0.1, y - 0.1, y + 0.1, 0, 3.4)], M["escuro"], 1.0, 0.01)
                between(s * 23.3 - 0.1, s * 23.3 + 0.1, y - 0.1, y + 0.1, 0, 3.4, "m")
            telhado = [(min(s * a, s * b), max(s * a, s * b), -6.5, 6.5, 3.40, 3.46) for a, b in ((17.5, 24.0),)]
            caixas(telhado + [(min(s * 17.5, s * 24.0), max(s * 17.5, s * 24.0), -6.5 + k * 0.4, -6.5 + k * 0.4 + 0.2, 3.46, 3.51) for k in range(33)], M["chapa"], 0.8)
            caixas([(s * x - 0.06, s * x + 0.06, -6.4, 6.4, 3.28, 3.40) for x in (18.0, 20.6, 23.3)], M["escuro"])
            between(s * 17.5, s * 24.0, -6.5, 6.5, 3.38, 3.5, "m")
            for y in (-3.4, 3.4):
                box((0.10, 1.3, 0.06), (s * 20.6, y, 3.25), M["frio"], bevel=0)
                K.lamp((s * 20.6, y, 3.15), "#d8f0ff", 55, 0.12, to=(s * 20.6, y, 0), wide=1.3)
            letras("A" if s < 0 else "B", 2.1, (s * 23.42, 0, 1.75), M["neon" if s < 0 else "neon_r"], (PI / 2, 0, -s * PI / 2), 0.03)
            box((0.5, 2.6, 0.42), (s * 23.1, 3.9, 0.21), M["tabua2"], bevel=0.03, seg=1)
            box((0.5, 2.6, 0.42), (s * 23.1, -3.9, 0.21), M["tabua2"], bevel=0.03, seg=1)
            LAMPS.append([r3(s * 20.6, 2.9, 0), "d8f0ff", 0.8, 6.5])
            # O muro de trás e os cantos.
            caixas([(min(s * 23.5, s * 24.3), max(s * 23.5, s * 24.3), -17, 17, 0, 4.6)], M["muro"], 0.8)
            caixas([(min(s * 23.4, s * 24.4), max(s * 23.4, s * 24.4), -17, 17, 4.5, 4.72)], M["betao"], 0.6)
            for y in range(-15, 16, 5):
                caixas([(s * 23.42 - 0.14, s * 23.42 + 0.14, y - 0.2, y + 0.2, 0, 4.6)], M["betao"], 0.8)
            between(s * 23.5, s * 25.5, -18, 18, -1, 12, "b")
            caixas([(min(s * 15.1, s * 24), max(s * 15.1, s * 24), 16.5, 17.2, 0, 4.6)], M["muro"], 0.8)
            caixas([(min(s * 15.1, s * 24), max(s * 15.1, s * 24), 16.4, 17.3, 4.5, 4.72)], M["betao"], 0.6)
            between(s * 15.0, s * 25, 16.5, 18, -1, 12, "b")
            bidoes(s * 22.3, 15.2, ("verde", "azul", "verde"), M)
            caixa(s * 17.0, 15.4, 0, 1.2, M, 0.1)
            caixa(s * 19.4, 8.6, 0, 1.2, M, 0.2 * s)
            caixa(s * 20.6, 9.1, 0, 0.9, M, -0.15 * s)
        between(-26, 26, -19, -17.0, -1, 12, "b", 2)
        between(-26, 26, 17, 19, -1, 12, "b")
        # A chave do pórtico: os apoios (o resto vê-se por cima, em «longe»).
        for s in LADOS:
            for y in (-15.2, -10.9 + 1.0):
                caixas([(s * 19.6 - 0.45, s * 19.6 + 0.45, y - 0.45, y + 0.45, 0, 0.5)], M["amarelo"], 1.0, 0.04)
                between(s * 19.6 - 0.45, s * 19.6 + 0.45, y - 0.45, y + 0.45, 0, 7.0, "m")
        # O cais: bobinas de cabo, canos, caixotes.
        for s in LADOS:
            at = place((s * 6.4, -15.2, 0), (0, 0, 0.0))
            for y in (-0.42, 0.42):
                cyl(0.82, 0.10, (0, y, 0.82), M["tabua"], rot=(PI / 2, 0, 0), seg=26, bevel=0.01, at=at)
            cyl(0.58, 0.8, (0, 0, 0.82), M["preto"], rot=(PI / 2, 0, 0), seg=22, bevel=0, at=at)
            for k in range(6):
                torus(0.585, 0.045, (0, -0.32 + k * 0.128, 0.82), M["borracha"], rot=(PI / 2, 0, 0), seg=22, side=5, at=at)
            solid((s * 6.4, -15.2, 0.8), (1.5, 0.94, 1.6), "w")
            caixa(s * 13.0, -15.3, 0, 1.2, M, 0.15 * s)
            caixa(s * 14.1, -14.9, 0, 0.9, M, -0.1 * s)
            caixa(s * 5.0, -11.9, -1.5, 1.1, M, 0.1 * s)
            caixa(s * 5.05, -12.95, -1.5, 0.8, M, 0.0)
        for k, (y, z) in enumerate(((-15.95, 0.28), (-15.40, 0.28), (-14.85, 0.28), (-15.67, 0.75), (-15.12, 0.75))):
            lathe([(0.21, -2.1), (0.27, -2.1), (0.27, 2.1), (0.21, 2.1), (0.21, -2.1)], (0, y, z), M["ciano" if k % 2 else "aco"], 16, rot=(0, PI / 2, 0))
        between(-2.1, 2.1, -16.2, -14.6, 0, 1.0, "m")


def longe(M):
    """O que se vê e onde não se vai: o pórtico, as pilhas de contentores, o rebocador, a cidade."""
    with zona("longe"):
        cores = ["vermelho", "azul", "verde", "laranja", "roxo", "ciano", "creme"]
        am = M["amarelo"]
        for s in LADOS:
            for y in (-15.2, -9.9):
                tube([(s * 19.6, y, 0.5), (s * 19.6, -12.5 + (y + 12.5) * 0.55, 9.6)], 0.24, am, seg=8, steps=1)
            tube([(s * 19.6, -14.6, 3.4), (s * 19.6, -10.5, 3.4)], 0.12, am, seg=6, steps=1)
            tube([(s * 19.6, -14.9, 1.8), (s * 19.6, -11.0, 6.6)], 0.09, am, seg=6, steps=1)
            tube([(s * 19.6, -10.2, 1.8), (s * 19.6, -14.0, 6.6)], 0.09, am, seg=6, steps=1)
        for y in (-13.4, -11.6):
            for z in (9.5, 10.9):
                tube([(-25, y, z), (25, y, z)], 0.13, am, seg=6, steps=1)
            for k in range(20):
                x = -25 + k * 2.5
                tube([(x, y, 9.5), (x + 1.25, y, 10.9), (x + 2.5, y, 9.5)], 0.06, am, seg=5, steps=1)
        box((2.2, 2.6, 1.1), (3.0, -12.5, 9.0), M["escuro"], bevel=0.1, seg=1)
        for x in (2.2, 3.8):
            tube([(x, -12.5, 8.6), (x, -12.5, 7.1)], 0.03, M["escuro"], seg=4, steps=1)
        n = len(SOLIDS)
        contentor(3.0, -12.5, 4.45, M["verde"], M, 0.25, dizer="CARGA")
        del SOLIDS[n:]
        box((1.7, 0.4, 0.3), (3.0, -12.5, 7.1), M["laranja"], bevel=0.05, seg=1)
        for s in LADOS:
            for k in range(16):
                y = -14 + (k % 4) * 9.0
                z = (k // 4) * 2.6
                x = s * (27.4 + (0.6 if k % 3 else 0))
                if k // 4 >= 2 + (k % 4) % 2:
                    continue
                contentor(x, y, z, M[cores[(k * 3 + (2 if s > 0 else 0)) % 7]], M, PI / 2, so_ver=True)
        # O rebocador, encostado ao cais.
        casco = [(-6.5, -1.6), (4.0, -1.9), (6.6, 0.0), (4.0, 1.9), (-6.5, 1.6), (-7.2, 0.0)]
        prism(casco, 1.9, (9.5, -20.6, -0.35), M["azul"], bevel=0.12)
        prism([(x * 1.02, y * 1.05) for x, y in casco], 0.22, (9.5, -20.6, 0.62), M["branco"], bevel=0.03)
        box((3.4, 2.4, 1.8), (8.4, -20.6, 1.6), M["creme"], bevel=0.12, seg=2)
        box((2.2, 2.0, 1.3), (8.8, -20.6, 3.1), M["branco"], bevel=0.12, seg=2)
        box((2.25, 1.8, 0.5), (8.8, -20.6, 3.2), M["vidro"], bevel=0.02, seg=1)
        cyl(0.42, 1.5, (6.9, -20.6, 3.2), M["vermelho"], seg=16, bevel=0.04)
        for x in (4.4, 6.6, 9.2, 11.8):
            torus(0.34, 0.15, (x, -18.75, 0.35), M["borracha"], rot=(PI / 2, 0, 0), seg=14, side=7)
        # A cidade atrás do armazém e dos lados, com janelas acesas.
        pal = [mat("torre_a", "#6f7da6", "#5a678e", rough=0.95, noise=0.5), mat("torre_b", "#94789e", "#7a6187", rough=0.95, noise=0.5), mat("torre_c", "#50618c", "#435179", rough=0.95, noise=0.5)]
        jan = [mat("jan_a", "#ffd58a", emit=1.5, tint=0.25), mat("jan_b", "#9fe6ff", emit=1.3, tint=0.25)]
        for k in range(46):
            a = -0.35 + k / 45 * (PI + 0.7)
            d = R.uniform(62, 96)
            x, y = d * math.cos(a), d * math.sin(a) * 0.9 + 8
            w, dp, h = R.uniform(5, 11), R.uniform(5, 9), R.uniform(9, 34) * (1.2 if abs(x) < 40 else 0.85)
            yaw = math.atan2(-y, -x) + PI / 2
            at = place((x, y, 0), (0, 0, yaw))
            box((w, dp, h), (0, 0, h / 2 - 2), pal[k % 3], bevel=0, at=at, pri=0.10)
            if R.random() < 0.6:
                box((w * 0.5, dp * 0.5, R.uniform(1.5, 5)), (0, 0, h - 1), pal[(k + 1) % 3], bevel=0, at=at, pri=0.10)
            jw = []
            for i in range(int(w / 1.5)):
                for j in range(int(h / 2.0) - 1):
                    if R.random() < 0.34:
                        jw.append((-w / 2 + 0.7 + i * 1.5, -w / 2 + 1.35 + i * 1.5, -dp / 2 - 0.05, -dp / 2 - 0.02, j * 2.0 + 1.0, j * 2.0 + 2.0))
            if jw:
                ob = caixas(jw, jan[k % 2], 0.10)
                ob.data.transform(at)


OLHOS = {
    "cima": ((-30, -30, 30), (0, 0, 0), 50), "patio": ((-16.5, -5.5, 1.6), (3, 2.5, 1.5), 80), "armazem": ((-13.6, 12.0, 1.6), (6, 11.4, 1.7), 80),
    "janela": ((-5.4, 8.3, 4.8), (3.0, -6, 0.6), 80), "vala": ((-9.0, -12.0, -0.1), (8, -12.1, -0.4), 80), "cais": ((-15.5, -15.6, 1.6), (6, -12, 1.8), 80),
    "casa": ((-22.4, -1.6, 1.6), (-8, 1.0, 1.4), 80), "norte": ((-20.0, 14.6, 1.6), (-10.5, 5.0, 1.8), 80),
}


def camara(eye, to, fov):
    sc = bpy.context.scene
    c = bpy.data.cameras.new("cam")
    c.angle = math.radians(fov)
    c.clip_start = 0.05
    o = bpy.data.objects.new("cam", c)
    sc.collection.objects.link(o)
    o.location = eye
    o.rotation_euler = (Vector(eye) - Vector(to)).to_track_quat("Z", "Y").to_euler()
    sc.camera = o
    sc.render.resolution_x, sc.render.resolution_y = 960, 540


def onde_se_ve():
    """Os sítios de onde alguém pode olhar: em pé e agachado por todo o mapa, no andar de cima, nos contentores."""
    eyes = []
    for x in np.arange(-22.5, 23, 2.5):
        for y in np.arange(-15.8, 16.5, 2.3):
            z0 = -1.5 if abs(x) < 10 and -13.5 < y < -10.5 else 0.0
            eyes += [(x, y, z0 + 0.7), (x, y, z0 + 1.65)]
    for x in np.arange(-7, 7.5, 2.0):
        eyes += [(x, 8.0, 4.9), (x, 9.6, 4.9), (x, 8.7, 4.0)]
    for p in ((0, 0, 4.3), (0, 3, 4.3), (0, -1.5, 4.3), (-8, -1.4, 4.4), (8, -1.4, 4.4), (0, 6, 4.9), (0, -5, 7.0), (-2.5, -8.3, 2.8), (2.5, -8.3, 2.8), (0, -11, 11), (-15, -5, 9), (15, -5, 9), (0, 3, 12), (-8.2, -1.4, 1.5), (8.2, -1.4, 1.5), (-10.4, -1.4, 0.9), (10.4, -1.4, 0.9), (6, 16, 1.5), (-6, 16, 1.5)):
        eyes.append(p)
    return np.array(eyes, float)


def cozer(samples, side):
    sc = bpy.context.scene
    OUT.mkdir(parents=True, exist_ok=True)
    K.QA.mkdir(parents=True, exist_ok=True)
    zones = sorted({p[1] for p in K.PARTS})
    obs = {}
    for z in zones:
        mine = [p for p in K.PARTS if p[1] == z]
        for ob, _g, pri, _s in mine:
            me = ob.data
            for key, value in (("prio", pri), ("acesa", float(me.materials[0].get("luz", 0.0))), ("folha", float(bool(me.get("folha", False))))):
                me.attributes.new(key, "FLOAT", "FACE").data.foreach_set("value", np.full(len(me.polygons), value, np.float32))
        bpy.ops.object.select_all(action="DESELECT")
        for ob, *_ in mine:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = mine[0][0]
        if len(mine) > 1:
            bpy.ops.object.join()
        obs[z] = mine[0][0]
        obs[z].name = z
    # O que ninguém pode ver sai: sobra imagem para o resto.
    whole = bmesh.new()
    for z in zones:
        whole.from_mesh(obs[z].data)
    tree = BVHTree.FromBMesh(whole)
    whole.free()
    eyes = onde_se_ve()
    for z in zones:
        me = obs[z].data
        bm = bmesh.new()
        bm.from_mesh(me)
        gone = []
        for f in bm.faces:
            c = f.calc_center_median()
            n = f.normal
            d = eyes - np.array(c)
            dist = np.sqrt((d * d).sum(1))
            front = (d @ np.array(n)) > 0.02
            order = np.argsort(np.where(front, dist, 1e9))[:26]
            spots = [c] + [c.lerp(v.co, 0.9) for v in f.verts[:4]]
            seen = False
            for i in order:
                if not front[i]:
                    break
                e = Vector(eyes[i])
                for s in spots:
                    way = e - s
                    if tree.ray_cast(s + n * 0.004, way.normalized(), way.length)[0] is None:
                        seen = True
                        break
                if seen:
                    break
            if not seen and z != "longe":
                gone.append(f)
        total = len(bm.faces)
        bmesh.ops.delete(bm, geom=gone, context="FACES")
        bm.to_mesh(me)
        bm.free()
        K.log(z, "faces", total, "->", total - len(gone))
    for z in zones:
        ob = obs[z]
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        size = side // 2 if z == "longe" else side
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
        bpy.ops.uv.pack_islands(rotate=True, margin=0.0011 * 2048 / size, margin_method="FRACTION", shape_method="AABB")
        bpy.ops.object.mode_set(mode="OBJECT")
        img = bpy.data.images.new("luz_" + z, size, size, float_buffer=True)
        img.colorspace_settings.name = "Non-Color"
        for m in ob.data.materials:
            n = next((q for q in m.node_tree.nodes if q.name == "cozer"), None)
            if n is None:
                n = m.node_tree.nodes.new("ShaderNodeTexImage")
                n.name = "cozer"
            n.image = img
            m.node_tree.nodes.active = n
        sc.cycles.samples = samples
        sc.cycles.use_denoising = False
        sc.render.bake.margin = 5
        sc.render.bake.margin_type = "EXTEND"
        sc.render.bake.view_from = "ABOVE_SURFACE"
        bpy.ops.object.bake(type="COMBINED")
        K.log("COZIDO", z, size, samples)
        light = np.clip(K._denoise(img, size) / K.RANGE, 0.0, 1.0)
        bpy.data.images.remove(img)
        enc = np.where(light <= 0.0031308, light * 12.92, 1.055 * np.power(np.maximum(light, 1e-9), 1 / 2.4) - 0.055)
        raw = K.QA / ("doca_%s.ppm" % z)
        raw.write_bytes(b"P6\n%d %d\n255\n" % (size, size) + (enc[::-1] * 255.0 + 0.5).astype(np.uint8).tobytes())
        import subprocess
        subprocess.run(["convert", str(raw), "-sampling-factor", "4:4:4", "-quality", "90", str(OUT / ("doca_%s.jpg" % z))], check=True)
        raw.unlink()
    exporta(obs, zones)


def exporta(obs, zones):
    made, tris = [], 0
    for z in zones:
        bm = bmesh.new()
        bm.from_mesh(obs[z].data)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        acesa = bm.faces.layers.float["acesa"]
        col = bm.loops.layers.color.new("Cor")
        for f in bm.faces:
            for l in f.loops:
                l[col] = (f[acesa], 0.0, 0.0, 1.0)
        me = bpy.data.meshes.new(z)
        bm.to_mesh(me)
        bm.free()
        for a in [a.name for a in me.attributes if a.name in ("loc", "tom", "prio", "acesa", "folha")]:
            me.attributes.remove(me.attributes[a])
        me.materials.clear()
        me.color_attributes.active_color_index = 0
        me.color_attributes.render_color_index = 0
        tris += len(me.polygons)
        o = bpy.data.objects.new("malha_" + z, me)
        bpy.context.scene.collection.objects.link(o)
        made.append(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in made:
        o.select_set(True)
    bpy.context.view_layer.objects.active = made[0]
    bpy.ops.export_scene.gltf(filepath=str(OUT / "doca.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_normals=True,
                              export_materials="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_animations=False)
    K.log("MALHA", zones, tris, "triângulos", (OUT / "doca.glb").stat().st_size // 1024, "KB")


def solidos():
    OUT.mkdir(parents=True, exist_ok=True)
    data = {"nome": "DOCA 7", "solidos": SOLIDS, "luzes": LAMPS,
            "nasce": [{"p": [-21.2, 0.05, 0.0], "y": -90.0}, {"p": [21.2, 0.05, 0.0], "y": 90.0}],
            "dentro": [[-15.0, 0.0, -17.0, 15.0, 6.9, -7.0]], "sol": r3(*Vector((-0.42, 0.52, 0.74)).normalized())}
    (OUT / "doca.json").write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    K.log("SOLIDOS", len(SOLIDS))


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    K.reset()
    if "THREADS" in os.environ:
        bpy.context.scene.render.threads_mode, bpy.context.scene.render.threads = "FIXED", int(os.environ["THREADS"])
    K.sky("#6d8fd2", "#f0b088", 0.85)
    K.sun((-0.42, -0.74, 0.52), "#ffcf9a", 4.4, 0.03)
    M = materiais()
    chao(M)
    armazem(M)
    patio(M)
    longe(M)
    tris = sum(sum(len(f.vertices) - 2 for f in p[0].data.polygons) for p in K.PARTS)
    K.log("doca", len(K.PARTS), "formas", tris, "triângulos", len(SOLIDS), "sólidos")
    solidos()
    if args and args[0] == "ver":
        for k in range(1, len(args) - 1, 2):
            camara(*OLHOS[args[k + 1]])
            K.prova(args[k], 10)
    elif args and args[0] == "cozer":
        nums = [int(a) for a in args[1:] if a.isdigit()]
        cozer(nums[0] if nums else 16, nums[1] if len(nums) > 1 else 4096)


if __name__ == "__main__":
    main()
