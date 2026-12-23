"""Os cenários dos personagens: cada um no seu mundo, no hangar e no lobby (scripts/presentation/cenario.gd).

    python3 tools/blender/cenarios.py -- <nome> [amostras] [lado]        coze e exporta (art/cenarios/<nome>.glb e .jpg)
    python3 tools/blender/cenarios.py -- <nome> prova <saida.png> [largo]  só uma imagem de prova, com a miniatura do robô

Cada cena é uma função com @scene(robô da prova, altura para onde se olha). O robô está na origem, virado para -Y; o que ele
agarra, ou o que mexe sozinho, é uma peça à parte (`pivot`), e o guião dela está em scripts/presentation/cenas/<nome>.gd.
As luzes que iluminam o robô e o céu estão em SCENES, em scripts/presentation/cenario.gd.

Nomes: garagem posto lua estufa forja santuario oficina telhado enfermaria barco templo hangar_magnetico"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
import cenario_kit as K  # noqa: E402
from cenario_kit import (aco, ball, box, corda, cyl, ferro, gear, lathe, latao, lamp, lathe, madeira, mat, pivot, place, prism, sheet, sky, sun, tinta, torus, tube)  # noqa: E402,F401

R = K.RNG
PI = math.pi
SCENES = {}


def scene(skin, focus=1.0):
    def keep(fn):
        SCENES[fn.__name__] = (fn, skin, focus)
        return fn
    return keep


def fundo(z, color, size=60.0, y=0.0):
    """Um plano grande só para a luz e para a prova (a água, a neve lá em baixo): não vai para o jogo."""
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, y, z))
    o = bpy.context.object
    m = bpy.data.materials.new("fundo")
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*K.rgb(color), 1)
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.35
    o.data.materials.append(m)
    return o


# ================================================================================================
# GANCHO: o convés de um barquinho, com o leme, ao fim da tarde
# ================================================================================================
@scene(9)
def barco():
    sky("#5fa0dc", "#ffd8ac", 0.95)
    sun((-0.62, -0.62, 0.62), "#ffd6a0", 4.2, 0.04)
    fundo(-1.25, "#1f7f95")
    deck = madeira("conves", "#cf9458", "#8e5a30", tint=0.17, grime=0.6)
    dark = madeira("mogno", "#7c4326", "#4c2614", tint=0.10, rough=0.45)
    post = madeira("poste", "#9a5c33", "#63361b", grain="z", tint=0.12)
    cream = tinta("creme", "#f1e4c8", "#e2d0aa", edge_color="#8e5a30", grime=0.6)
    teal = tinta("petroleo", "#1f7d80", "#176266", edge_color="#c9a878", grime=0.5)
    brass = latao()
    iron = ferro()
    rope = mat("corda", "#d9bf8c", "#a88a55", rough=0.9, noise=30, bump=0.4, bump_scale=120, grime=0.7)
    caulk = mat("breu", "#241c17", rough=0.9)

    def half(y):
        return 1.95 * math.sqrt(max(0.0, 1.0 - (max(y, 0.0) / 5.3) ** 2.2)) if y < 5.3 else 0.0

    def sheer(y):
        return 0.012 * max(y, 0.0) ** 2

    # O convés: tábuas ao comprido, com o breu entre elas, até à proa.
    box((4.6, 11.4, 0.05), (0, 0.0, -0.045), caulk, bevel=0, pri=0.15)
    w = 0.168
    for i in range(-11, 12):
        x = i * w
        far = 5.3 * max(0.0, 1.0 - (min(abs(x) / 1.95, 1.0)) ** 2) ** (1 / 2.2)
        y = -5.4 + (i % 3) * 0.55
        ends = [-5.4]
        while y < far - 0.4:
            if y > -5.2:
                ends.append(y)
            y += 1.9
        ends.append(far)
        for a, b in zip(ends, ends[1:]):
            if b - a < 0.1:
                continue
            n = max(1, int((b - a) / 0.7))
            for k in range(n):            # às fatias, para seguir a curva do convés
                y0, y1 = a + (b - a) * k / n, a + (b - a) * (k + 1) / n
                c = (y0 + y1) / 2
                box((w - 0.009, y1 - y0 - (0.008 if k == n - 1 else -0.002), 0.04), (x, c, sheer(c) - 0.018 + R.uniform(-0.0015, 0.0015)), deck,
                    rot=(math.atan2(sheer(y1) - sheer(y0), y1 - y0), 0, 0), bevel=0.004, seg=1, pri=1.25)
            for q in (a + 0.05, b - 0.05):
                for sx in (-0.045, 0.045):
                    cyl(0.007, 0.004, (x + sx, q, sheer(q) + 0.003), iron, seg=6, bevel=0, pri=0.7)
    # A rosa dos ventos embutida onde ele está.
    ring = madeira("embutido", "#5a2f1a", "#3a1c0e", tint=0.05, grime=0.2)
    pale = madeira("faia", "#f0d6a0", "#d2ac70", tint=0.06, grime=0.2)
    lathe([(0.0, 0.004), (0.80, 0.004), (0.80, 0.0)], (0, 0, 0.001), ring, 72, pri=1.5)
    torus(0.80, 0.012, (0, 0, 0.004), brass, seg=72, side=8, pri=1.5)
    torus(0.52, 0.007, (0, 0, 0.006), brass, seg=60, side=6, pri=1.5)
    for k in range(8):
        a = k * PI / 4
        long_ = 0.74 if k % 2 == 0 else 0.46
        for side, m in ((1, pale), (-1, dark)):
            tip = (0.0, long_)
            hip = (0.115 * side * (1 if k % 2 == 0 else 0.7), 0.115 if k % 2 == 0 else 0.1)
            prism([(0, 0), hip, tip] if side > 0 else [(0, 0), tip, hip], 0.004, (0, 0, 0.0075 if k % 2 == 0 else 0.0065), m, rot=(0, 0, -a), bevel=0, pri=1.6)
    # A amurada, a fechar na proa.
    ys = [-3.04 + 0.32 * i for i in range(27)]
    for s in (-1, 1):
        path = [(s * half(y), y) for y in ys if y < 5.25] + [(0.0, 5.3)]
        for i, ((x0, y0), (x1, y1)) in enumerate(zip(path, path[1:])):
            d = Vector((x1 - x0, y1 - y0, 0))
            c = Vector(((x0 + x1) / 2, (y0 + y1) / 2, sheer((y0 + y1) / 2)))
            ang = math.atan2(d.y, d.x)
            ln = d.length + 0.012
            for row in range(3):
                box((ln, 0.045, 0.185), (c.x, c.y, c.z + 0.11 + row * 0.19), cream, rot=(0, 0, ang), bevel=0.008, seg=1)
            box((ln, 0.055, 0.075), (c.x, c.y, c.z + 0.635), teal, rot=(0, 0, ang), bevel=0.008, seg=1)
            box((ln + 0.02, 0.15, 0.055), (c.x, c.y, c.z + 0.80), dark, rot=(0, 0, ang), bevel=0.016, pri=1.1)
            if i % 2 == 0:
                box((0.085, 0.085, 0.80), (x0 - s * 0.045, y0, sheer(y0) + 0.40), post, rot=(0, 0, ang), bevel=0.010)
            else:
                for t in (0.3, 0.7):       # as malaguetas e as voltas de cabo
                    p = Vector((x0 + d.x * t - s * 0.02, y0 + d.y * t, c.z + 0.80))
                    cyl(0.014, 0.24, p + Vector((0, 0, 0.0)), brass if (i // 2) % 2 else dark, seg=10, r2=0.017)
                    if (i // 2) % 2 == 0 and y0 > 0.4:
                        loop = [p + Vector((-s * 0.05, 0.05 * math.sin(a), -0.10 + 0.13 * math.cos(a))) for a in [math.tau * q / 10 for q in range(10)]]
                        tube(loop, 0.011, rope, seg=7, steps=3, closed=True)
                        tube([q + Vector((-s * 0.02, 0.018, -0.02)) for q in loop], 0.011, rope, seg=7, steps=3, closed=True)
    # A proa: a roda de proa e o gurupés.
    box((0.16, 0.30, 1.05), (0, 5.36, 0.72), dark, bevel=0.03)
    tube([(0, 4.55, 0.98), (0, 5.6, 1.32), (0, 8.2, 2.25)], 0.10, post, seg=16, r_end=0.055)
    for y, z in ((4.8, 1.06), (5.7, 1.36)):
        torus(0.105, 0.018, (0, y, z), brass, rot=(PI / 2 - 0.33, 0, 0), seg=24, side=6)
    corda([(0, 8.0, 2.2), (-0.10, 5.6, 4.6), (-0.42, 3.1, 6.2)], 0.012, rope, steps=6)
    # O mastro, a verga e a vela.
    mx, my = -0.52, 3.05
    lathe([(0.0, 0.0), (0.24, 0.0), (0.24, 0.10), (0.17, 0.14), (0.155, 0.16)], (mx, my, sheer(my)), dark, 28)
    lathe([(0.150, 0.1), (0.135, 3.0), (0.11, 6.8)], (mx, my, sheer(my)), post, 28, pri=1.1)
    for z in (0.62, 1.55, 2.48, 3.4):
        lathe([(0.150, z - 0.045), (0.163, z - 0.035), (0.163, z + 0.035), (0.150, z + 0.045)], (mx, my, sheer(my)), brass, 28)
    for k in range(7):                       # voltas de cabo ao mastro
        torus(0.158, 0.014, (mx, my, sheer(my) + 0.92 + k * 0.027), rope, rot=(0.05, 0.03 * (-1) ** k, 0), seg=28, side=7)
    tube([(mx - 2.0, my - 0.20, 2.80), (mx + 2.0, my - 0.20, 2.80)], 0.055, post, seg=14, steps=1)
    canvas = mat("lona", "#f3e6cb", "#dcc69a", rough=0.85, noise=2.5, bump=0.10, bump_scale=90, tint=0.02, grime=0.35)

    def sail(u, v):
        x = (u - 0.5) * (3.5 + 0.5 * v)
        belly = math.sin(PI * min(1.0, v * 1.02)) * (1.0 - (2 * u - 1) ** 2 * 0.7)
        hem = 0.16 * math.cos(PI * (u - 0.5)) if v > 0.98 else 0.0
        return (mx + x, my - 0.24 - 0.62 * belly, 2.74 + hem * 0 + 2.9 * (1 - v) * 0 + 2.9 * v)
    sheet(sail, 24, 16, canvas, thick=0.012, pri=0.8, sway=0.0)
    for k in range(9):                       # os rizes, a pender da verga
        x = mx - 1.55 + k * 0.39
        ln = R.uniform(0.20, 0.34)
        tube([(x, my - 0.27, 2.78), (x + 0.01, my - 0.30, 2.78 - ln * 0.6), (x + R.uniform(-0.03, 0.03), my - 0.29, 2.78 - ln)], 0.010, rope, seg=6, steps=3, sway=0.35)
    # As enxárcias, de um lado e do outro.
    for s in (-1, 1):
        feet = [Vector((s * half(y), y, sheer(y) + 0.82)) for y in (2.55, 2.95, 3.35)]
        top = Vector((mx + s * 0.10, my, 6.3))
        for f in feet:
            tube([f, f.lerp(top, 0.5), top], 0.013, rope, seg=6, steps=2)
            ball(0.045, f + Vector((0, 0, 0.05)), dark, scale=(1, 0.6, 1), seg=12)
        for k in range(1, 15):
            t = k / 22
            tube([f.lerp(top, t) for f in feet], 0.008, rope, seg=5, steps=2)
    # As bandeirolas.
    a, b = Vector((mx + 0.12, my - 0.18, 2.55)), Vector((1.70, 2.05, 2.62))
    line = [a.lerp(b, i / 12) - Vector((0, 0, 0.30 * math.sin(PI * i / 12))) for i in range(13)]
    tube(line, 0.007, rope, seg=5, steps=2)
    flags = [mat("pano%d" % k, c, rough=0.85, noise=9, tint=0.03) for k, c in enumerate(["#d9532c", "#f3c34a", "#1f8a8c", "#f3e6cb"])]
    for i in range(12):
        p, q = line[i], line[i + 1]
        p, q = p.lerp(q, 0.10), p.lerp(q, 0.90)
        tip = (p + q) / 2 - Vector((0, 0, 0.21))
        pts = [p, q, tip]
        sheet(lambda u, v, pts=pts: tuple((pts[0].lerp(pts[1], u)).lerp(pts[2], v) + Vector((0, 0.018 * math.sin(6 * v + 3 * u), 0))), 3, 4, flags[i % 4], sway=0.5, pri=1.2)
    # O lampião pendurado do mastro: peça à parte, balança.
    hx, hy, hz = mx + 0.50, my - 0.10, 2.36
    tube([(mx + 0.10, my - 0.02, hz + 0.02), (mx + 0.30, my - 0.07, hz + 0.09), (hx, hy, hz)], 0.016, iron, seg=8)
    g = pivot("lampiao", (hx, hy, hz))
    torus(0.028, 0.006, (hx, hy, hz - 0.03), brass, rot=(PI / 2, 0, 0), seg=16, side=6, group=g)
    lathe([(0.0, -0.05), (0.03, -0.06), (0.10, -0.12), (0.105, -0.135), (0.0, -0.135)], (hx, hy, hz), brass, 20, group=g, pri=1.4)
    lathe([(0.0, -0.34), (0.095, -0.34), (0.10, -0.355), (0.085, -0.385), (0.0, -0.385)], (hx, hy, hz), brass, 20, group=g, pri=1.4)
    lathe([(0.060, -0.135), (0.078, -0.20), (0.078, -0.28), (0.060, -0.34)], (hx, hy, hz), mat("chama", "#ffc25a", "#ff9a30", emit=5.0), 18, group=g, pri=1.2)
    for k in range(4):
        ang = PI / 4 + k * PI / 2
        cyl(0.006, 0.21, (hx + 0.088 * math.cos(ang), hy + 0.088 * math.sin(ang), hz - 0.238), brass, seg=6, group=g)
    lamp((hx, hy - 0.05, hz - 0.24), "#ffb45a", 26, 0.07)
    # O leme: o pé fica no convés, a roda é uma peça à parte.
    lx, ly, lz = 0.72, 0.46, 1.00
    box((0.30, 0.30, 0.06), (lx, ly + 0.10, 0.03), dark, bevel=0.015, pri=1.2)
    box((0.17, 0.17, 0.84), (lx, ly + 0.10, 0.46), post, bevel=0.022, taper=0.78, pri=1.2)
    box((0.21, 0.24, 0.07), (lx, ly + 0.10, 0.90), dark, bevel=0.02, pri=1.2)
    lathe([(0.0, 0.0), (0.085, 0.0), (0.095, 0.03), (0.085, 0.09), (0.05, 0.13), (0.0, 0.14)], (lx, ly + 0.10, 0.935), brass, 24, pri=1.3)
    cyl(0.032, 0.24, (lx, ly + 0.06, lz), brass, rot=(PI / 2, 0, 0), seg=16)
    g = pivot("leme", (lx, ly, lz))
    turn = place((lx, ly, lz), (PI / 2, 0, 0))
    torus(0.285, 0.026, (0, 0, 0), post, seg=56, side=10, group=g, pri=1.5, at=turn)
    torus(0.285, 0.010, (0, 0, 0.024), brass, seg=56, side=6, group=g, pri=1.5, at=turn)
    lathe([(0.0, 0.055), (0.045, 0.05), (0.075, 0.03), (0.08, -0.03), (0.0, -0.03)], (0, 0, 0), brass, 24, group=g, pri=1.6, at=turn)
    for k in range(8):
        a = k * PI / 4
        d = Vector((math.cos(a), math.sin(a), 0))
        spoke = turn @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(PI / 2, 4, "Y")
        lathe([(0.013, 0.06), (0.018, 0.12), (0.012, 0.16), (0.016, 0.26), (0.016, 0.31), (0.011, 0.33), (0.019, 0.37), (0.021, 0.42), (0.013, 0.455), (0.0, 0.46)], (0, 0, 0), post, 10, group=g, pri=1.5, at=spoke)
    # À esquerda: o barril com o mapa e o óculo, um caixote, o cabo enrolado; à direita o balde e a esfregona.
    bx, by = -0.98, 0.95
    staves = madeira("aduelas", "#a5683a", "#693b1d", grain="z", tint=0.16)
    for k in range(16):
        a0, a1 = math.tau * k / 16, math.tau * (k + 0.965) / 16
        sheet(lambda u, v, a0=a0, a1=a1: ((0.225 + 0.05 * math.sin(PI * v)) * math.cos(a0 + (a1 - a0) * u) + bx, (0.225 + 0.05 * math.sin(PI * v)) * math.sin(a0 + (a1 - a0) * u) + by, 0.01 + 0.72 * v), 2, 8, staves, thick=0.02, pri=1.1)
    lathe([(0.0, 0.69), (0.215, 0.69)], (bx, by, 0), madeira("tampo", "#b87b48", "#7d4a27", grain="x"), 24, pri=1.1)
    for z, r in ((0.08, 0.247), (0.24, 0.274), (0.50, 0.274), (0.66, 0.247)):
        lathe([(r, z - 0.022), (r + 0.007, z - 0.022), (r + 0.007, z + 0.022), (r, z + 0.022)], (bx, by, 0), iron, 32, pri=1.1)
    paper = mat("mapa", "#ecd9ab", "#c9a66a", rough=0.9, noise=5, spots=("#7d4f27", 9.0, 0.42))
    tube([(bx - 0.17, by - 0.10, 0.725), (bx + 0.14, by - 0.02, 0.725)], 0.032, paper, seg=14, steps=1, pri=1.3)
    tube([(bx - 0.12, by - 0.18, 0.722), (bx + 0.19, by - 0.12, 0.722)], 0.028, paper, seg=14, steps=1, pri=1.3)
    for p0, p1, r0 in (((-0.10, 0.02), (0.02, 0.07), 0.036), ((0.02, 0.07), (0.13, 0.115), 0.030), ((0.13, 0.115), (0.21, 0.148), 0.024)):
        tube([(bx + p0[0], by + p0[1], 0.732), (bx + p1[0], by + p1[1], 0.732)], r0, brass if r0 != 0.030 else dark, seg=16, steps=1, pri=1.4)
    cx, cy = -1.18, 1.95
    for z in (0.09, 0.27, 0.45):
        for sy in (-0.27, 0.27):
            box((0.56, 0.03, 0.165), (cx, cy + sy, z), deck, rot=(0, 0, 0.0), bevel=0.006, seg=1)
        for sx in (-0.27, 0.27):
            box((0.03, 0.56, 0.165), (cx + sx, cy, z), deck, bevel=0.006, seg=1)
    for sx in (-0.255, 0.255):
        for sy in (-0.29, 0.29):
            box((0.07, 0.03, 0.56), (cx + sx, cy + sy, 0.28), dark, bevel=0.006, seg=1)
    box((0.60, 0.60, 0.035), (cx, cy, 0.56), deck, bevel=0.008)
    ball(0.10, (cx - 0.1, cy - 0.05, 0.67), iron, seg=18)
    ball(0.10, (cx + 0.12, cy - 0.08, 0.67), iron, seg=18)
    ball(0.10, (cx + 0.02, cy + 0.12, 0.67), iron, seg=18)
    ball(0.10, (cx + 0.02, cy - 0.01, 0.83), iron, seg=18)
    coil = []
    for k in range(120):
        a = k * math.tau / 24
        r = 0.23 - 0.030 * (k % 24) / 24 - 0.0 if k < 72 else 0.17
        coil.append((-0.86 + (0.235 - 0.012 * math.sin(k)) * math.cos(a) * (1 - 0.0007 * k), -0.02 + 0.235 * math.sin(a) * (1 - 0.0007 * k), 0.02 + 0.028 * (k / 24)))
    coil += [(-0.70, 0.18, 0.11), (-0.60, 0.42, 0.02), (-0.72, 0.70, 0.02), (-0.62, 1.05, 0.02)]
    corda(coil, 0.017, rope, steps=2, pri=1.2)
    kx, ky = 1.12, 1.55
    lathe([(0.0, 0.01), (0.115, 0.01), (0.145, 0.25), (0.153, 0.255), (0.153, 0.27), (0.135, 0.27), (0.108, 0.04), (0.0, 0.04)], (kx, ky, 0), tinta("balde", "#c8502c", "#a63f20"), 28)
    lathe([(0.0, 0.20), (0.13, 0.20)], (kx, ky, 0), mat("agua", "#8fd6dd", rough=0.08), 24)
    tube([(kx - 0.148, ky, 0.25), (kx - 0.12, ky - 0.05, 0.12), (kx, ky - 0.17, 0.07), (kx + 0.12, ky - 0.05, 0.12), (kx + 0.148, ky, 0.25)], 0.007, iron, seg=6)
    tube([(kx + 0.02, ky + 0.02, 0.16), (kx + 0.24, ky + 0.46, 1.42)], 0.017, post, seg=10, steps=1)
    # A âncora encostada à amurada, à direita.
    ax, ay = 0.98, 3.05
    up = place((ax, ay, sheer(ay) + 0.12), (0.22, 0.0, -0.25), 0.95)
    tube([(0, 0, 0.0), (0, 0, 0.92)], 0.036, iron, seg=12, steps=1, at=up)
    tube([(-0.34, 0, 0.24), (-0.25, 0, 0.05), (0, 0, -0.03), (0.25, 0, 0.05), (0.34, 0, 0.24)], 0.038, iron, seg=12, at=up)
    for s in (-1, 1):
        prism([(-0.075, -0.03), (0.075, -0.03), (0.0, 0.15)], 0.03, (s * 0.33, 0, 0.22), iron, rot=(PI / 2, 0, s * 0.0), at=up)
    tube([(0, -0.26, 0.78), (0, 0.26, 0.78)], 0.026, dark, seg=10, steps=1, at=up)
    torus(0.075, 0.014, (0, 0, 0.99), iron, rot=(PI / 2, 0, 0), seg=24, side=8, at=up)
    corda([(ax, ay, 1.10), (ax - 0.12, ay - 0.10, 0.92), (ax - 0.22, ay - 0.22, 0.40), (ax - 0.16, ay - 0.45, 0.13), (ax + 0.1, ay - 0.62, 0.12)], 0.016, rope)
    # A gaivota na amurada, à esquerda.
    gy = 3.75
    gx = -half(gy) + 0.02
    gz = sheer(gy) + 0.83
    g = pivot("gaivota", (gx, gy, gz))
    white = mat("penas", "#f6f4ee", "#d9dde2", rough=0.8, noise=8, grime=0.3)
    grey = mat("asas", "#8f9aa8", "#707b8a", rough=0.8, noise=8)
    beak = mat("bico", "#f39a2e", rough=0.5)
    ball(0.105, (gx, gy, gz + 0.17), white, scale=(0.78, 1.25, 0.85), rot=(0.28, 0, 0.35), group=g, pri=1.5)
    ball(0.10, (gx + 0.045, gy + 0.03, gz + 0.185), grey, scale=(0.36, 1.35, 0.62), rot=(0.30, 0, 0.35), group=g, pri=1.5)
    ball(0.10, (gx - 0.055, gy, gz + 0.185), grey, scale=(0.36, 1.35, 0.62), rot=(0.30, 0, 0.35), group=g, pri=1.5)
    ball(0.062, (gx + 0.03, gy - 0.085, gz + 0.315), white, group=g, pri=1.8)
    tube([(gx + 0.02, gy - 0.06, gz + 0.22), (gx + 0.03, gy - 0.08, gz + 0.30)], 0.045, white, seg=12, steps=1, group=g)
    tube([(gx + 0.045, gy - 0.135, gz + 0.312), (gx + 0.065, gy - 0.205, gz + 0.298)], 0.017, beak, seg=8, steps=1, r_end=0.004, group=g, pri=1.8)
    for s in (-1, 1):
        ball(0.0105, (gx + 0.035 + s * 0.047, gy - 0.118, gz + 0.333), mat("olho", "#0c0d10", rough=0.1), group=g, seg=10, pri=2.0)
        tube([(gx + s * 0.03, gy + 0.01, gz + 0.09), (gx + s * 0.03, gy, gz + 0.0)], 0.007, beak, seg=6, steps=1, group=g)


# ------------------------------------------------------------------------------------------------
# Plantas
# ------------------------------------------------------------------------------------------------
def verdes():
    return [mat("folha%d" % k, a, b, rough=0.5, noise=6, tint=0.22, bump=0.10, bump_scale=30, sheen=0.2) for k, (a, b) in enumerate(
        [("#4fa04a", "#2c6d34"), ("#7cbf4c", "#4a8f38"), ("#2f8464", "#1a5743"), ("#a3cf5a", "#6ca53c")])]


def folha(base, yaw, ln, w, m, rise=0.9, droop=1.0, fold=0.25, nv=8, group="fixo", pri=1.0, sway=0.6, tip=1.0, at=None):
    """Uma folha: sai da base para `yaw`, sobe com `rise` e cai com `droop`."""
    d = Vector((math.cos(yaw), math.sin(yaw), 0))
    side = Vector((-d.y, d.x, 0))
    b = Vector(base)

    def f(u, v):
        q = b + d * (ln * v * (1 - 0.18 * v)) + Vector((0, 0, ln * (rise * v - droop * v * v)))
        ww = w * (math.sin(PI * min(v ** 0.75, 1.0) * 0.98 + 0.03)) ** tip
        k = (u - 0.5) * 2
        return tuple(q + side * k * ww * 0.5 + Vector((0, 0, abs(k) * ww * fold)))
    return sheet(f, 4, nv, m, group=group, pri=pri, sway=sway, at=at)


def feto(base, n, ln, m, stem, spread=1.0, arc=(0, math.tau), group="fixo", pri=1.0, sway=0.7, pin=11):
    """Um feto: `n` frondes em roseta, cada uma com os seus pares de folíolos."""
    bm = bmesh.new()
    for k in range(n):
        yaw = arc[0] + (arc[1] - arc[0]) * (k + R.uniform(-0.3, 0.3)) / n
        l = ln * R.uniform(0.75, 1.1)
        d = Vector((math.cos(yaw), math.sin(yaw), 0))
        side = Vector((-d.y, d.x, 0))
        rise, drop = R.uniform(0.85, 1.25), R.uniform(0.8, 1.15)

        def at_(v):
            return Vector(base) + d * (l * spread * v * (1 - 0.15 * v)) + Vector((0, 0, l * (rise * v - drop * v * v)))
        for i in range(1, pin + 1):
            v = 0.12 + 0.88 * i / (pin + 0.5)
            c, c2 = at_(v), at_(min(1.0, v + 0.03))
            fwd = (c2 - c).normalized()
            size = l * 0.24 * math.sin(PI * min(1.0, (v * 0.93 + 0.10))) ** 0.8
            for s_ in (-1, 1):
                out = (side * s_ + fwd * 0.45 + Vector((0, 0, -0.18))).normalized()
                wd = l * 0.030
                a = bm.verts.new(c)
                b1 = bm.verts.new(c + out * size * 0.45 + fwd * wd + Vector((0, 0, 0.012 * l)))
                b2 = bm.verts.new(c + out * size * 0.45 - fwd * wd * 0.8 + Vector((0, 0, 0.012 * l)))
                t = bm.verts.new(c + out * size - Vector((0, 0, size * 0.18)))
                bm.faces.new((a, b2, t, b1))
        tube([at_(v / 5) for v in range(6)], 0.0045 + ln * 0.004, stem, seg=5, steps=2, r_end=0.002, group=group, sway=sway * 0.8, caps=False)
    me = K.from_bm(bm, m, group, pri, sway, None, None)
    return me


def vaso(at, r, h, m, soil=None, group="fixo", pri=1.0):
    lathe([(0.0, 0.0), (r * 0.66, 0.0), (r * 0.70, h * 0.05), (r * 0.94, h * 0.80), (r * 1.06, h * 0.82), (r * 1.08, h * 0.98), (r * 0.98, h), (r * 0.90, h * 0.96), (r * 0.88, h * 0.84), (0.0, h * 0.86)], at, m, 24, group=group, pri=pri)
    if soil:
        lathe([(0.0, h * 0.90), (r * 0.60, h * 0.89), (r * 0.90, h * 0.86)], at, soil, 20, group=group, pri=pri)


def ripa(p, q, w, t, m, **k):
    """Uma ripa de `p` a `q`."""
    p, q = Vector(p), Vector(q)
    d = q - p
    r = d.to_track_quat("X", "Z").to_matrix().to_4x4()
    return box((d.length, w, t), (0, 0, 0), m, bevel=k.pop("bevel", 0.006), seg=1, at=Matrix.Translation((p + q) / 2) @ r, **k)


# ================================================================================================
# BROTO: a estufa fria, com o teto de ripas, os fetos e a bancada das sementeiras
# ================================================================================================
@scene(3, 0.86)
def estufa():
    sky("#bfe3dc", "#d8f0d0", 0.80)
    sun((-0.42, -0.50, 1.0), "#fff2cf", 4.4, 0.03)
    lamp((0, 6.3, 2.0), "#e2fff0", 260, 3.2, to=(0, 0, 1.0), wide=3.6)
    fundo(-0.12, "#3b4a2c")
    greens = verdes()
    stem = mat("caule", "#5c8a3c", "#3c6428", rough=0.6)
    stone = mat("laje", "#a9a79c", "#7f8078", rough=0.85, noise=4, tint=0.14, bump=0.35, bump_scale=26, edge=0.3, grime=0.7, grime_color=(0.03, 0.05, 0.02), spots=("#5f8a3e", 3.2, 0.44))
    moss = mat("musgo", "#5b8f3a", "#3a6a2a", rough=0.95, noise=18, bump=0.6, bump_scale=60, sheen=0.4)
    soil = mat("terra", "#4a3222", "#2c1c12", rough=0.95, noise=14, bump=0.6, bump_scale=50)
    slat = madeira("ripado", "#b98d5e", "#7e5a38", grain="x", tint=0.18, grime=0.5)
    bench = madeira("bancada", "#a77448", "#6b4527", grain="x", tint=0.15)
    white = tinta("ferro_branco", "#eaf1ea", "#cfdcd2", edge_color="#7a6a55", grime=0.6)
    clay = mat("barro", "#c9693f", "#96452a", rough=0.8, noise=7, tint=0.12, bump=0.12, grime=0.5, edge=0.4, spots=("#e6d9c2", 7.0, 0.36))
    zinc = aco("zinco", "#a9bcc0", rough=0.42, edge=0.3)
    # O caminho: lajes com musgo entre elas.
    box((2.9, 13.0, 0.06), (0, 0.6, -0.05), moss, bevel=0, pri=0.5)
    y = -5.4
    row = 0
    while y < 6.4:
        dy = R.uniform(0.42, 0.62)
        x = -1.28 + (row % 2) * -0.2
        while x < 1.22:
            dx = R.uniform(0.44, 0.78)
            x1 = min(x + dx, 1.30)
            if x1 - x > 0.16:
                a, b = max(x, -1.30), x1
                j = [R.uniform(-0.022, 0.022) for _ in range(8)]
                prism([(a + 0.02 + j[0], y + 0.02 + j[1]), (b - 0.02 + j[2], y + 0.02 + j[3]), (b - 0.02 + j[4], y + dy - 0.02 + j[5]), (a + 0.02 + j[6], y + dy - 0.02 + j[7])],
                      0.05, (0, 0, -0.024 + R.uniform(-0.004, 0.004)), stone, bevel=0.012, pri=1.15)
            x = x1
        y += dy
        row += 1
    # Os canteiros, de um lado e do outro.
    for s_ in (-1, 1):
        for k in range(26):
            yy = -4.2 + k * 0.42
            for lev in range(2):
                box((0.18, 0.40 + R.uniform(-0.03, 0.03), 0.15), (s_ * (1.00 + R.uniform(-0.012, 0.012)), yy + lev * 0.2, 0.07 + lev * 0.155), stone, rot=(0, 0, R.uniform(-0.03, 0.03)), bevel=0.028)
        box((1.9, 11.6, 0.26), (s_ * 2.0, 1.2, 0.13), soil, bevel=0.03, pri=0.6)
    # A estrutura: colunas de ferro branco e o ripado do teto, em arco.
    for y in (-0.9, 1.3, 3.5, 5.7):
        for s_ in (-1, 1):
            lathe([(0.0, 0.0), (0.075, 0.0), (0.075, 0.10), (0.045, 0.14), (0.036, 0.2), (0.034, 1.9), (0.052, 1.95), (0.052, 2.0), (0.03, 2.05)], (s_ * 1.36, y, 0.10), white, 16)
            torus(0.14, 0.012, (s_ * 1.20, y, 1.96), white, rot=(PI / 2, 0, 0), seg=20, side=6)
        arch = [(-1.36 * math.cos(a), y, 2.02 + 0.80 * math.sin(a)) for a in [PI * i / 14 for i in range(15)]]
        tube(arch, 0.032, white, seg=8, steps=1)
        tube([(x, yy, z + 0.17) for x, yy, z in arch], 0.016, white, seg=6, steps=1)
    for i in range(1, 30):
        a = PI * i / 30
        x, z = -1.42 * math.cos(a), 2.06 + 0.87 * math.sin(a)
        box((0.050, 7.6, 0.020), (x, 2.4, z), slat, rot=(0, -a + PI / 2, 0), bevel=0.004, seg=1, pri=0.9)
    # Ao fundo, a parede de vidro caiado, com a porta em arco.
    pane = mat("vidro_caiado", "#dff7ea", "#b9e4d2", rough=0.4, noise=2.2, tint=0.16, emit=0.85)
    for ix in range(-4, 5):
        for iz in range(7):
            x, z = ix * 0.40, 0.42 + iz * 0.44
            if z > 2.15 + 0.85 * math.sqrt(max(0.0, 1.0 - (x / 1.8) ** 2)):
                continue
            box((0.385, 0.01, 0.425), (x, 6.35, z), pane, bevel=0, pri=0.7)
    for ix in range(-4, 6):
        tube([(ix * 0.40 - 0.2, 6.32, 0.2), (ix * 0.40 - 0.2, 6.32, 3.4)], 0.014, white, seg=6, steps=1)
    for iz in range(8):
        tube([(-1.8, 6.31, 0.2 + iz * 0.44), (1.8, 6.31, 0.2 + iz * 0.44)], 0.012, white, seg=6, steps=1)
    # As plantas grandes do fundo: bananeiras e palmas.
    for (x, y, h, n, m, ln, w) in ((-1.55, 4.6, 1.0, 8, 1, 1.35, 0.42), (1.60, 5.0, 1.1, 8, 0, 1.4, 0.44), (-1.75, 2.6, 0.9, 7, 0, 1.2, 0.36), (1.80, 3.0, 0.8, 7, 3, 1.15, 0.36), (0.95, 5.9, 0.7, 6, 2, 1.0, 0.30), (-0.85, 5.9, 0.7, 6, 3, 1.0, 0.28)):
        x = math.copysign(abs(x) - 0.52, x) if abs(x) > 1.3 else x
        tube([(x, y, 0.02), (x + R.uniform(-0.05, 0.05), y, h * 0.6), (x, y, h)], 0.07, stem, seg=10, r_end=0.045)
        for k in range(n):
            folha((x, y, h * R.uniform(0.75, 1.0)), math.tau * k / n + R.uniform(-0.3, 0.3), ln * R.uniform(0.8, 1.1), w, greens[(m + (k % 3 == 0)) % 4], rise=R.uniform(1.2, 1.7), droop=R.uniform(1.0, 1.5), nv=9, sway=0.8)
    # Os fetos dos canteiros, dos dois lados e à frente.
    for (x, y, n, ln, m) in ((-1.52, 1.5, 13, 0.78, 0), (-1.60, 0.35, 12, 0.72, 2), (-1.55, -0.75, 13, 0.80, 1), (1.62, 1.55, 12, 0.74, 1), (1.68, 2.2, 11, 0.66, 0), (-1.45, 3.5, 11, 0.7, 3), (1.50, 3.9, 12, 0.74, 2), (1.62, -0.95, 13, 0.80, 0), (-1.5, -2.2, 11, 0.8, 0), (1.55, -2.4, 11, 0.8, 2)):
        feto((math.copysign(abs(x) - (0.47 if y > -0.5 else 0.62), x), y, 0.27 if y > -0.5 else 0.05), n, ln * 0.92, greens[m], stem, spread=1.05)
    # Trepadeiras pelas colunas e pelo arco do fundo, e flores.
    for s_ in (-1, 1):
        for (yy, hi) in ((1.3, 2.0), (3.5, 2.2), (5.7, 2.4)):
            way = [Vector((s_ * (1.34 - 0.03 * math.sin(i * 1.3)), yy - 0.05 * math.cos(i * 1.1), 0.25 + hi * i / 9)) for i in range(10)]
            tube(way, 0.008, stem, seg=5, steps=3)
            for i in range(34):
                q = way[0].lerp(way[-1], R.random()) + Vector((R.uniform(-0.05, 0.05), R.uniform(-0.06, 0.0), 0))
                folha(q, R.uniform(PI, math.tau), R.uniform(0.07, 0.13), R.uniform(0.05, 0.09), greens[R.randrange(4)], rise=0.35, droop=0.8, nv=3, sway=0.5)
    petal = [mat("petala%d" % k, a, b, rough=0.55, noise=8, tint=0.1) for k, (a, b) in enumerate([("#ff7fae", "#e0487f"), ("#ffffff", "#f3d3e2"), ("#ffb44a", "#f27a2c")])]
    heart = mat("miolo", "#ffd84a", "#e59a1c", rough=0.7)
    for (x, y, z, n, m) in ((-0.98, 0.75, 0.52, 6, 0), (-1.05, 2.4, 0.62, 6, 1), (1.05, 1.9, 0.60, 6, 2), (1.00, 3.0, 0.7, 5, 0), (-0.86, -0.35, 0.46, 5, 2)):
        for k in range(n):
            c = Vector((x + R.uniform(-0.14, 0.14), y + R.uniform(-0.12, 0.12), z + R.uniform(-0.06, 0.18)))
            tube([(x, y, 0.25), (c + Vector((x, y, 0.3))) / 2 + Vector((0, 0, 0.05)), c], 0.005, stem, seg=5, steps=3, sway=0.6)
            for q in range(5):
                folha(c, q * math.tau / 5 + k, 0.062, 0.050, petal[m], rise=0.55, droop=0.35, nv=3, sway=0.6, pri=1.2)
            ball(0.014, c + Vector((0, 0, 0.010)), heart, seg=8, pri=1.2)
    # Costelas-de-adão, à esquerda.
    for k, (x, y, z, yaw, r) in enumerate(tuple((a + 0.34, b, c, d, e * 1.12) for a, b, c, d, e in ((-1.30, 0.95, 0.95, -0.5, 0.24), (-1.15, 1.25, 1.25, -0.9, 0.27), (-1.42, 1.35, 1.52, -0.3, 0.25), (-1.05, 1.75, 0.80, -1.1, 0.22), (-1.35, 2.05, 1.15, -0.7, 0.24)))):
        def cut(u, v, r=r):
            a = (u - 0.5) * math.tau * 0.96
            rr = r * v * (0.86 + 0.24 * math.cos(a)) * (1.0 - 0.36 * (0.5 + 0.5 * math.sin(a * 9.0)) ** 5 * smooth(v, 0.42, 0.9))
            return (rr * math.sin(a), -rr * math.cos(a), 0.10 * r * math.cos(a) - 0.25 * rr * rr / r)
        sheet(cut, 72, 5, greens[2 if k % 2 else 0], sway=0.7, at=place((x, y, z), (0.95 + 0.1 * k, 0, yaw)), pri=1.2)
        tube([(-1.25, 1.5, 0.25), (x - 0.12, y + 0.10, z * 0.7), (x, y + 0.02, z)], 0.012, stem, seg=6, sway=0.5)
    # Os cestos pendurados.
    for (x, y, z, ln) in ((-0.72, 2.35, 2.05, 0.55), (0.80, 2.9, 2.12, 0.6), (0.15, 4.4, 2.35, 0.5)):
        lathe([(0.0, -0.10), (0.10, -0.08), (0.16, 0.0), (0.17, 0.02), (0.15, 0.03), (0.0, 0.02)], (x, y, z), moss, 20)
        for k in range(3):
            a = k * math.tau / 3 + 0.4
            tube([(x + 0.155 * math.cos(a), y + 0.155 * math.sin(a), z + 0.02), (x, y, z + 0.55)], 0.004, white, seg=5, steps=1)
        feto((x, y, z + 0.02), 11, 0.36, greens[1], stem, spread=1.15)
        for k in range(7):
            a = k * math.tau / 7
            px, py = x + 0.15 * math.cos(a), y + 0.15 * math.sin(a)
            l = ln * R.uniform(0.6, 1.1)
            tube([(px, py, z), (px + 0.05 * math.cos(a), py + 0.05 * math.sin(a), z - l * 0.5), (px + 0.03 * math.cos(a), py, z - l)], 0.004, stem, seg=4, steps=3, sway=0.8)
            for q in range(6):
                t = (q + 0.7) / 6.5
                folha((px + 0.045 * math.cos(a), py + 0.045 * math.sin(a), z - l * t), a + (PI / 2) * (-1) ** q, 0.062, 0.045, greens[3], rise=0.2, droop=0.6, nv=3, sway=0.8)
    # A bancada das sementeiras, à direita.
    bx, by, bz = 0.84, 0.50, 0.58
    for k in range(4):
        box((0.80, 0.125, 0.028), (bx, by - 0.21 + k * 0.14, bz), bench, bevel=0.006, pri=1.3)
    for sx in (-0.34, 0.34):
        for sy in (-0.20, 0.20):
            box((0.055, 0.055, bz - 0.01), (bx + sx, by + sy, bz / 2 - 0.01), bench, bevel=0.008)
    box((0.72, 0.03, 0.08), (bx, by - 0.22, bz - 0.07), bench, bevel=0.006)
    for k in range(3):
        box((0.70, 0.11, 0.022), (bx, by - 0.14 + k * 0.14, 0.17), bench, bevel=0.005)
    for (x, y, r, h) in ((bx + 0.06, by - 0.10, 0.062, 0.115), (bx + 0.22, by - 0.13, 0.055, 0.10), (bx + 0.14, by + 0.08, 0.07, 0.13), (bx + 0.30, by + 0.06, 0.06, 0.11)):
        vaso((x, y, bz + 0.014), r, h, clay, soil, pri=1.3)
        for q in range(5):
            folha((x, y, bz + h), q * math.tau / 5 + R.random(), 0.11, 0.05, greens[q % 4], rise=1.3, droop=0.9, nv=4, sway=0.6, pri=1.3)
    for (x, r, h) in ((bx - 0.18, 0.09, 0.16), (bx + 0.05, 0.10, 0.18), (bx + 0.24, 0.085, 0.15)):
        vaso((x, by, 0.182), r, h, clay, soil)
    # O rebento que ele rega: cresce quando tem água.
    rx, ry = bx - 0.24, by - 0.10
    vaso((rx, ry, bz + 0.014), 0.088, 0.145, mat("vaso_azul", "#3f86b8", "#2a6390", rough=0.35, edge=0.5, edge_color="#c9693f", grime=0.4), soil, pri=1.6)
    g = pivot("rebento", (rx, ry, bz + 0.145))
    tube([(rx, ry, bz + 0.13), (rx + 0.012, ry - 0.01, bz + 0.20), (rx, ry - 0.012, bz + 0.265)], 0.0075, stem, seg=8, group=g, sway=0.2, pri=1.8)
    for q in range(4):
        folha((rx, ry - 0.012, bz + 0.262), q * PI / 2 + 0.5, 0.125, 0.070, greens[3 if q % 2 else 1], rise=0.95, droop=0.75, nv=6, group=g, sway=0.4, pri=1.8)
    ball(0.022, (rx, ry - 0.012, bz + 0.292), mat("botao", "#ffb8d0", "#f0799f", rough=0.5), scale=(1, 1, 1.35), group=g, pri=1.8)
    # O regador, que anda na mão dele (a pega fica na origem).
    g = pivot("regador", (-3.2, 0.4, 1.0))
    ox, oy, oz = -3.2, 0.4, 1.0
    copper = mat("cobre", "#d98a55", "#9c5630", rough=0.28, metal=0.9, noise=6, edge=0.4, grime=0.3)
    lathe([(0.0, -0.24), (0.092, -0.24), (0.098, -0.225), (0.088, -0.075), (0.080, -0.065), (0.060, -0.055), (0.0, -0.055)], (ox, oy, oz), copper, 26, group=g, pri=1.5)
    tube([(ox + 0.075, oy, oz - 0.19), (ox + 0.16, oy, oz - 0.13), (ox + 0.245, oy, oz - 0.025)], 0.021, copper, seg=12, r_end=0.013, group=g, pri=1.5)
    lathe([(0.013, 0.0), (0.040, 0.035), (0.040, 0.043), (0.0, 0.050)], (ox + 0.243, oy, oz - 0.028), copper, 18, rot=(0, 0.72, 0), group=g, pri=1.5)
    tube([(ox - 0.080, oy, oz - 0.17), (ox - 0.13, oy, oz - 0.09), (ox - 0.09, oy, oz - 0.005), (ox, oy, oz), (ox + 0.065, oy, oz - 0.055)], 0.0095, copper, seg=10, group=g, pri=1.5)
    # Um balde de zinco e uma pá, no chão; pedras com musgo.
    lathe([(0.0, 0.0), (0.10, 0.0), (0.135, 0.22), (0.142, 0.225), (0.128, 0.225), (0.0, 0.19)], (-0.70, 0.55, 0), zinc, 26)
    ripa((-0.66, 0.57, 0.12), (-0.56, 0.86, 0.74), 0.024, 0.024, bench)
    for (x, y, r) in ((-0.86, 0.05, 0.12), (-0.78, 0.26, 0.08), (0.86, -0.25, 0.12), (0.74, 1.35, 0.10)):
        ball(r, (x, y, r * 0.45), stone, scale=(1.2, 1, 0.75), rot=(0, 0, R.random() * 3), rough=0.25)
    # Uma borboleta: duas asas que o jogo faz bater.
    fly = mat("asa", "#ffb03a", "#ff7a2a", rough=0.6, noise=9)
    for name, s_ in (("asa_e", -1), ("asa_d", 1)):
        g = pivot(name, (-3.2, -0.4, 1.0))

        def wing(u, v, s_=s_):
            a = PI * 0.96 * u - 0.35
            r = v * (0.062 + 0.030 * math.cos(2 * a - 0.7))
            return (-3.2 + s_ * r * math.cos(a) * 1.05, -0.4 - r * math.sin(a) * 1.0 + 0.01, 1.0)
        sheet(wing, 14, 3, fly, group=g, pri=2.2)


def smooth(t, a, b):
    x = min(1.0, max(0.0, (t - a) / (b - a)))
    return x * x * (3 - 2 * x)


# ------------------------------------------------------------------------------------------------
# Peças de oficina, de obra e de pedra
# ------------------------------------------------------------------------------------------------
def corrente(p, q, r, m, group="fixo", sag=0.0, **k):
    """Uma corrente de elos entre dois pontos."""
    p, q = Vector(p), Vector(q)
    n = max(2, int((q - p).length / (r * 2.9)))
    pts = [p.lerp(q, i / n) - Vector((0, 0, sag * math.sin(PI * i / n))) for i in range(n + 1)]
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        d = (b - a)
        rot = d.to_track_quat("X", "Z").to_matrix().to_4x4()
        at = Matrix.Translation((a + b) / 2) @ rot @ Matrix.Rotation(PI / 2 * (i % 2), 4, "X")
        l, w = d.length * 0.62, r
        loop = [Vector((l * math.cos(t) * 1.05, w * math.sin(t), 0)) for t in [math.tau * j / 12 for j in range(12)]]
        tube(loop, r * 0.30, m, seg=6, steps=1, closed=True, group=group, at=at, **k)


def varrer(way, outline, m, n=40, **k):
    """Um perfil (x para o lado, z para cima) arrastado por um caminho no chão: way(t) -> (x, y), com t de 0 a 1."""
    pts = [Vector((*way(i / n), 0)) for i in range(n + 1)]
    bm = bmesh.new()
    rings = []
    for i, q in enumerate(pts):
        d = (pts[min(i + 1, n)] - pts[max(i - 1, 0)]).normalized()
        side = Vector((d.y, -d.x, 0))
        rings.append([bm.verts.new(q + side * x + Vector((0, 0, z))) for x, z in outline])
    c = len(outline)
    for a, b in zip(rings, rings[1:]):
        for j in range(c):
            bm.faces.new((a[j], a[(j + 1) % c], b[(j + 1) % c], b[j]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    return K.from_bm(bm, m, k.pop("group", "fixo"), k.pop("pri", 1.0), 0.0, None, 30)


def rocha(at, r, m, squash=(1, 1, 0.8), group="fixo", pri=1.0, seg=14):
    return ball(r, at, m, scale=squash, rot=(R.uniform(-0.3, 0.3), R.uniform(-0.3, 0.3), R.random() * 6), seg=seg, rough=0.42, group=group, pri=pri)


def parede_rocha(fn, nu, nv, m, amp=0.25, scale=0.9, pri=0.8):
    """Uma parede irregular: fn(u, v) dá a superfície e a normal aproximada para fora."""
    from mathutils import noise
    def f(u, v):
        p, n = fn(u, v)
        p, n = Vector(p), Vector(n)
        q = p * scale + Vector((7.3, 1.7, 4.1))
        ridge = 1.0 - abs(noise.noise(q * 1.7))
        return tuple(p + n * (amp * (noise.fractal(q, 1.0, 2.0, 5) * 0.9 + 0.55 * ridge ** 3)))
    return sheet(f, nu, nv, m, pri=pri, smooth=180)


def parafusos(pts, r, m, axis="y", **k):
    for q in pts:
        cyl(r, r * 0.9, q, m, rot=(PI / 2, 0, 0) if axis == "y" else ((0, PI / 2, 0) if axis == "x" else (0, 0, 0)), seg=6, bevel=r * 0.2, **k)


# ================================================================================================
# BIGORNA: a mina com a forja acesa, e o eixo de vagonete que ele levanta como se fosse nada
# ================================================================================================
@scene(4, 0.95)
def forja():
    sky("#3a5a86", "#3a2c2a", 0.55)
    lamp((-0.95, 3.4, 0.85), "#ff7a26", 120, 0.45, to=(0.2, 0.4, 0.5))
    lamp((-0.95, 3.3, 0.75), "#ff8a30", 26, 0.30)
    lamp((1.05, 5.0, 2.75), "#8fc4ff", 210, 0.9, to=(-0.2, 2.2, 0.4))
    lamp((0.80, 5.9, 1.3), "#bfe0ff", 190, 1.0, to=(0.3, 2.0, 0.3), wide=1.6)
    lamp((-0.6, -4.4, 3.0), "#e8efff", 330, 2.0, to=(0, 1.2, 0.9))
    rock = mat("rocha", "#6d5a4e", "#3f342f", rough=0.9, noise=2.4, tint=0.10, bump=0.55, bump_scale=14, edge=0.35, edge_color="#a48c78", grime=0.6, spots=("#8c6a4a", 1.8, 0.40))
    earth = mat("chao_mina", "#5a4638", "#3a2c23", rough=0.95, noise=7, bump=0.6, bump_scale=34, spots=("#7d6450", 3.5, 0.42), grime=0.4)
    beam = madeira("viga", "#8a5a34", "#4d2f1a", grain="z", tint=0.16, grime=0.8)
    beam_x = madeira("viga_x", "#8a5a34", "#4d2f1a", grain="x", tint=0.16, grime=0.8)
    beam_y = madeira("travessa", "#6d4528", "#3d2413", grain="x", tint=0.18, grime=0.8)
    iron = ferro("ferro_velho", "#4a4c52", edge=0.7)
    rail = aco("carril", "#7d838c", rough=0.35, edge=0.9)
    rust = mat("ferrugem", "#8a4a2a", "#5a2d1b", rough=0.75, metal=0.3, noise=9, bump=0.3, bump_scale=40, edge=0.6, edge_color="#c98a5c", grime=0.5)
    yellow = tinta("amarelo_obra", "#f2b52c", "#d48e18", edge_color="#5d5f66", grime=0.6)
    ember = mat("brasa", "#ff9a3a", "#f2480e", rough=0.9, noise=16, emit=1.9, tint=0.35)
    ore = mat("minerio", "#5fe0d0", "#1f8f9a", rough=0.25, noise=6, emit=1.1, tint=0.25)
    brick = mat("tijolo_forja", "#8f4a34", "#5f2f22", rough=0.9, noise=9, tint=0.20, bump=0.3, edge=0.35, grime=0.8)
    # O chão, com os carris para o fundo.
    from mathutils import noise as _n
    sheet(lambda u, v: ((u - 0.5) * 7.0, -5.4 + 13.0 * v, -0.045 + 0.050 * _n.fractal(Vector((u * 9, v * 16, 2)), 1.0, 2.0, 4) * (0.25 + min(1.0, abs((u - 0.5) * 7.0) * 0.9))), 70, 120, earth, pri=0.9)
    # A linha faz uma curva para a direita: a vagonete fica à vista, ao lado dele.
    def linha(y):
        return 0.115 * max(0.0, y - 0.2) ** 1.75

    def desvio(t, off):
        y = -5.2 + 11.6 * t
        d = Vector((linha(y + 0.05) - linha(y - 0.05), 0.1)).normalized()
        return (linha(y) + d.y * off, y - d.x * off)
    for k in range(24):
        y = -5.0 + k * 0.50
        yaw = -math.atan2(linha(y + 0.05) - linha(y - 0.05), 0.1)
        box((1.30, 0.17, 0.07), (linha(y) + R.uniform(-0.03, 0.03), y, 0.004), beam_y, rot=(0, 0, yaw + R.uniform(-0.04, 0.04)), bevel=0.014, seg=1, pri=1.05)
    for s_ in (-1, 1):
        varrer(lambda t, s_=s_: desvio(t, s_ * 0.44), [(-0.042, 0.040), (0.042, 0.040), (0.042, 0.052), (0.012, 0.060), (0.012, 0.092), (0.026, 0.098), (0.026, 0.118), (-0.026, 0.118), (-0.026, 0.098), (-0.012, 0.092), (-0.012, 0.060), (-0.042, 0.052)], rail, 46, pri=1.1)
        for k in range(22):
            x, y = desvio((0.2 + k * 0.50) / 11.6, s_ * 0.44)
            for q in (-0.055, 0.055):
                box((0.03, 0.035, 0.03), (x + q, y, 0.058), rust, bevel=0.005, seg=1, pri=0.8)
    # As paredes da galeria.
    for s_ in (-1, 1):
        parede_rocha(lambda u, v, s_=s_: ((s_ * (1.62 - 0.42 * v ** 2.2 + 0.10 * math.sin(u * 9)), -5.4 + 12.6 * u, -0.15 + 3.9 * v), (-s_, 0, 0.25)), 90, 34, rock, amp=0.34)
    parede_rocha(lambda u, v: ((-1.9 + 3.8 * u, 6.6, -0.15 + 4.2 * v), (0, -1, 0)), 40, 40, rock, amp=0.5, pri=0.7)
    parede_rocha(lambda u, v: (((u - 0.5) * 3.6, -1.5 + 8.4 * v, 3.35 - 0.5 * (2 * u - 1) ** 2), (0, 0, -1)), 36, 70, rock, amp=0.32, pri=0.6)
    # A boca da mina, lá ao fundo, com a luz do dia a entrar.
    day = mat("dia", "#e2f1ff", "#a9d2f6", noise=0.8, emit=1.5, tint=0.0)
    arch = [(-0.62, 0.0), (0.62, 0.0)] + [(0.62 * math.cos(PI * k / 14), 1.25 + 0.62 * math.sin(PI * k / 14)) for k in range(15)]
    prism(arch, 0.02, (0.80, 6.10, 0.02), day, rot=(PI / 2, 0, 0), bevel=0, pri=0.8)
    for s_ in (-1, 1):
        box((0.17, 0.17, 1.62), (0.80 + s_ * 0.70, 6.0, 0.80), beam, rot=(0, s_ * -0.04, 0), bevel=0.02, pri=0.8)
        ripa((0.80 + s_ * 0.68, 5.98, 1.55), (0.80 + s_ * 0.34, 5.98, 1.92), 0.11, 0.11, beam_x, pri=0.8)
    box((1.74, 0.20, 0.18), (0.80, 5.98, 2.0), beam_x, bevel=0.02, pri=0.8)
    for (x, z, r) in ((0.32, 0.05, 0.16), (0.48, 0.0, 0.11), (1.28, 0.04, 0.17), (1.08, 0.0, 0.10)):
        rocha((x, 5.95, z), r, rock, pri=0.7)
    # Os quadros de madeira.
    for y in (1.55, 3.6, 5.6):
        for s_ in (-1, 1):
            box((0.20, 0.20, 2.62), (s_ * 1.24, y, 1.30), beam, rot=(0, s_ * -0.045, 0), bevel=0.025)
            for z in (0.4, 2.2):
                box((0.225, 0.225, 0.05), (s_ * 1.24, y, z), iron, rot=(0, s_ * -0.045, 0), bevel=0.006, seg=1)
            ripa((s_ * 1.17, y - 0.02, 1.98), (s_ * 0.72, y - 0.02, 2.52), 0.12, 0.12, beam_x)
        box((2.86, 0.24, 0.22), (0, y, 2.68), beam_x, bevel=0.03, pri=1.1)
        parafusos([(x, y - 0.125, 2.68 + z) for x in (-1.18, 1.18) for z in (-0.05, 0.05)], 0.024, iron)
    # A forja, ao fundo à esquerda.
    fx, fy = -0.98, 4.3
    for row in range(13):
        r = 0.56 - 0.006 * row
        n = 14
        for k in range(n):
            a = math.tau * (k + 0.5 * (row % 2)) / n
            if math.sin(a) < -0.55 and 2 <= row <= 7:
                continue
            box((0.235, 0.12, 0.105), (fx + r * math.cos(a), fy + r * math.sin(a), 0.06 + row * 0.116), brick, rot=(0, 0, a + PI / 2), bevel=0.014, seg=1)
    lathe([(0.62, 1.52), (0.66, 1.56), (0.60, 1.66), (0.36, 2.2), (0.24, 2.7), (0.24, 3.6)], (fx, fy, 0), iron, 28)
    lathe([(0.0, 0.34), (0.50, 0.30)], (fx, fy, 0), ember, 24, pri=1.4)
    for k in range(26):
        rocha((fx + R.uniform(-0.36, 0.36), fy - R.uniform(0.0, 0.42), 0.36 + R.uniform(0, 0.08)), R.uniform(0.045, 0.085), ember, seg=8, pri=1.3)
    prism([(-0.40, 0), (0.40, 0), (0.40, 0.34), (0.26, 0.56), (0, 0.64), (-0.26, 0.56), (-0.40, 0.34)], 0.02, (fx, fy + 0.2, 0.30), ember, rot=(PI / 2, 0, 0), bevel=0, pri=1.3)
    torus(0.44, 0.035, (fx, fy - 0.50, 0.62), iron, rot=(PI / 2, 0, 0), seg=36, side=8, arc=0.5)
    # A vagonete, cheia de minério.
    vx, vy = linha(2.75), 2.75
    mark = len(K.PARTS)
    for s_ in (-1, 1):
        sheet(lambda u, v, s_=s_: (vx + s_ * (0.40 + 0.14 * v), vy - 0.52 + 1.04 * u, 0.32 + 0.50 * v), 6, 4, yellow, thick=0.025, pri=1.1)
        sheet(lambda u, v, s_=s_: (vx + (0.80 + 0.28 * v) * (u - 0.5), vy + s_ * (0.48 + 0.10 * v), 0.32 + 0.50 * v), 6, 4, yellow, thick=0.025, pri=1.2)
        for q in (-0.30, 0.30):
            cyl(0.145, 0.05, (vx + s_ * 0.44, vy + q, 0.21), iron, rot=(0, PI / 2, 0), seg=26)
            cyl(0.05, 0.075, (vx + s_ * 0.455, vy + q, 0.21), rust, rot=(0, PI / 2, 0), seg=14)
    box((0.84, 1.02, 0.07), (vx, vy, 0.32), iron, bevel=0.01)
    for z in (0.46, 0.80):
        box((0.92 + 0.28 * (z - 0.32), 0.03, 0.045), (vx, vy - 0.52 - 0.10 * (z - 0.32) * 1.6, z), iron, bevel=0.006, seg=1, pri=1.1)
    parafusos([(vx + x, vy - 0.565, z) for x in (-0.34, -0.12, 0.12, 0.34) for z in (0.46,)], 0.018, rail)
    for k in range(34):
        x, y = R.uniform(-0.42, 0.42), R.uniform(-0.45, 0.45)
        rocha((vx + x, vy + y, 0.82 + 0.16 * (1 - (x * x + y * y) * 3) + R.uniform(-0.03, 0.04)), R.uniform(0.07, 0.12), ore if k % 3 == 0 else rock, seg=9, pri=1.1)
    turn = Matrix.Translation((vx, vy, 0)) @ Matrix.Rotation(-math.atan(linha(vy + 0.5) - linha(vy - 0.5)), 4, "Z") @ Matrix.Translation((-vx, -vy, 0))
    for part in K.PARTS[mark:]:
        part[0].data.transform(turn)
    # A bigorna no cepo, à direita, com o martelo; e cunhas de minério na parede.
    ax, ay = -0.70, 1.05
    lathe([(0.0, 0.0), (0.27, 0.0), (0.25, 0.08), (0.235, 0.42), (0.225, 0.44), (0.0, 0.44)], (ax, ay, 0), beam, 20)
    torus(0.240, 0.014, (ax, ay, 0.34), iron, seg=24, side=6)
    prism([(-0.15, 0), (0.15, 0), (0.09, 0.07), (0.075, 0.14), (0.15, 0.20), (0.31, 0.235), (0.16, 0.30), (-0.20, 0.30), (-0.20, 0.22), (-0.09, 0.16), (-0.09, 0.07)], 0.15, (ax, ay, 0.44), aco("bigorna", "#5d636c", rough=0.4, edge=0.9), rot=(PI / 2, 0, PI - 0.25), bevel=0.012, pri=1.2)
    ripa((ax - 0.05, ay - 0.08, 0.76), (ax + 0.10, ay - 0.42, 0.79), 0.03, 0.03, beam)
    box((0.09, 0.085, 0.17), (ax - 0.06, ay - 0.06, 0.775), iron, rot=(0, PI / 2, 0.42), bevel=0.012)
    for (x, y, z, r) in ((-1.28, 0.6, 0.55, 0.13), (-1.22, 0.75, 0.75, 0.09), (1.30, 2.5, 1.25, 0.14), (1.26, 2.35, 1.0, 0.09), (-1.25, 2.3, 1.7, 0.12), (1.33, -0.2, 0.42, 0.11)):
        for k in range(5):
            tip = Vector((-math.copysign(0.7, x), R.uniform(-0.7, 0.3), R.uniform(-0.4, 0.8))).normalized()
            lathe([(0.0, 0.0), (r * 0.36, 0.0), (r * 0.40, r * 1.1), (0.0, r * 1.8)], (0, 0, 0), ore, 6, smooth=10, pri=1.1, at=Matrix.Translation((x + R.uniform(-0.05, 0.05), y + R.uniform(-0.08, 0.08), z + R.uniform(-0.05, 0.05))) @ tip.to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Scale(R.uniform(0.6, 1.1), 4))
    # A roldana com o gancho, e os lampiões de mineiro.
    corrente((0.66, 1.5, 2.6), (0.66, 1.5, 2.12), 0.026, iron)
    tube([(0.66, 1.5, 2.12), (0.66, 1.5, 2.05), (0.73, 1.5, 1.99), (0.69, 1.5, 1.91), (0.61, 1.5, 1.93)], 0.020, iron, seg=8)
    for (x, y) in ((-1.10, 1.42), (1.10, 3.45)):
        lathe([(0.0, 0.0), (0.055, 0.0), (0.06, 0.02), (0.045, 0.03), (0.045, 0.15), (0.06, 0.16), (0.03, 0.20), (0.0, 0.20)], (x, y, 1.72), iron, 16)
        lathe([(0.049, 0.035), (0.049, 0.145)], (x, y, 1.72), mat("lume", "#ffd98a", "#ffb84a", emit=6.0), 16, pri=1.3)
        lamp((x * 0.88, y - 0.12, 1.80), "#ffc070", 16, 0.08)
    # Uma picareta, um capacete e pedras soltas.
    ripa((0.80, 0.95, 0.02), (1.02, 1.42, 1.05), 0.036, 0.030, beam)
    tube([(0.72, 1.36, 0.94), (1.02, 1.41, 1.05), (1.28, 1.45, 0.92)], 0.026, iron, seg=8, r_end=0.010)
    for k in range(16):
        s_ = R.choice((-1, 1))
        rocha((s_ * R.uniform(0.85, 1.35), R.uniform(-1.6, 4.5), 0.03), R.uniform(0.05, 0.13), rock, seg=9)
    # O eixo de vagonete: peça à parte, é o haltere dele (o meio do eixo é a origem).
    g = pivot("haltere", (0.0, -0.42, 0.30), gira=True)
    hx, hy, hz = 0.0, -0.42, 0.30
    bar = place((hx, hy, hz), (0, PI / 2, 0))
    cyl(0.026, 1.46, (0, 0, 0), rail, seg=16, group=g, pri=1.7, at=bar)
    for s_ in (-1, 1):
        lathe([(0.0, 0.0), (0.05, 0.0), (0.055, 0.03), (0.15, 0.03), (0.17, 0.0), (0.235, 0.0), (0.27, 0.02), (0.27, 0.075), (0.235, 0.095), (0.17, 0.085), (0.15, 0.055), (0.06, 0.055), (0.05, 0.12), (0.0, 0.12)], (0, 0, s_ * 0.47), iron, 34, rot=(0 if s_ > 0 else PI, 0, 0), group=g, pri=1.6, at=bar)
        for k in range(5):
            a = k * math.tau / 5
            cyl(0.028, 0.105, (0.105 * math.cos(a), 0.105 * math.sin(a), s_ * 0.515), rust, seg=10, group=g, pri=1.3, at=bar)
        torus(0.036, 0.012, (0, 0, s_ * 0.43), yellow, seg=18, side=6, group=g, pri=1.6, at=bar)


# ================================================================================================
# ROSCA: a oficina do velho engenheiro, com a máquina de rodas dentadas que ele põe a andar à manivela
# ================================================================================================
@scene(6, 0.95)
def oficina():
    sky("#6f8fa0", "#4a3a2a", 0.35)
    lamp((0.05, 1.9, 2.75), "#ffcf8a", 85, 0.16)
    lamp((-2.4, -3.4, 3.2), "#ffe6c4", 420, 1.5, to=(0, 0.8, 0.9))
    lamp((1.6, 2.9, 2.9), "#bfe4ff", 170, 0.8, to=(0, 1.0, 0.6))
    boards = madeira("soalho", "#9a6a42", "#5c3a21", tint=0.20, grime=0.8)
    wall = tinta("parede_verde", "#4d8478", "#3b6a60", edge_color="#cfd8c8", grime=0.7, rough=0.7)
    trim = madeira("rodape", "#7a4a2a", "#472713", grain="x", tint=0.12)
    trim_z = madeira("ombreira", "#7a4a2a", "#472713", grain="z", tint=0.12)
    bench = madeira("tampo_banca", "#b9824f", "#74482a", grain="x", tint=0.14, grime=0.8)
    iron = ferro()
    steel = aco()
    brass = latao()
    copper = mat("cobre", "#d98a55", "#9c5630", rough=0.28, metal=0.9, noise=6, edge=0.5, grime=0.5)
    green = tinta("verde_maquina", "#3f7a5a", "#2c5c42", edge_color="#c9ced6", grime=0.6)
    red = tinta("vermelho_velho", "#c0462c", "#93301e", edge_color="#c9ced6", grime=0.6)
    glass = mat("vidro_verde", "#bfe6d0", "#8fcfb0", rough=0.08, tint=0.2)
    chalk = mat("ardosia", "#24403a", "#1a302b", rough=0.9, noise=5, spots=("#7fa89a", 6, 0.36))
    white = mat("giz", "#f2f4ea", rough=0.9)
    # Soalho e parede de tábuas.
    box((6, 12.6, 0.04), (0, 0.6, -0.055), iron, bevel=0, pri=0.2)
    for i in range(-14, 15):
        for (a, b) in ((-5.4, -2.0 + (i % 3) * 0.4), (-2.0 + (i % 3) * 0.4, 1.0 + (i % 4) * 0.35), (1.0 + (i % 4) * 0.35, 3.45)):
            box((0.178, b - a - 0.006, 0.04), (i * 0.184, (a + b) / 2, -0.02 + R.uniform(-0.002, 0.002)), boards, bevel=0.005, seg=1, pri=1.15)
    wy = 3.42
    for i in range(-12, 13):
        box((0.222, 0.04, 3.7), (i * 0.226, wy, 1.86), wall, bevel=0.009, seg=1, pri=0.9)
    box((6, 0.06, 0.20), (0, wy - 0.03, 0.10), trim, bevel=0.012)
    box((6, 0.05, 0.10), (0, wy - 0.025, 1.18), trim, bevel=0.010)
    # A máquina das rodas dentadas, ao meio da parede: três rodas que giram.
    box((1.9, 0.10, 1.62), (0.05, wy - 0.10, 2.02), trim, bevel=0.02, pri=0.8)
    box((1.78, 0.03, 1.50), (0.05, wy - 0.155, 2.02), chalk, bevel=0.005, pri=0.9)
    for q, (name, x, z, r, n, m) in enumerate((("roda_a", -0.42, 2.18, 0.46, 24, brass), ("roda_b", 0.235, 1.80, 0.30, 16, copper), ("roda_c", 0.62, 2.35, 0.37, 20, steel))):
        g = pivot(name, (x, wy - 0.24, z))
        turn = place((x, wy - 0.24 - 0.002 * q, z), (PI / 2, 0, 0.0))
        gear(r, n, 0.07, (0, 0, 0), m, hole=0.60, group=g, pri=1.3, at=turn)
        lathe([(0.0, 0.05), (0.06, 0.05), (0.07, 0.03), (0.07, -0.03), (0.0, -0.03)], (0, 0, 0), iron, 20, group=g, pri=1.3, at=turn)
        for k in range(5):
            a = k * math.tau / 5
            box((r * 0.60, 0.055, 0.040), (r * 0.34 * math.cos(a), r * 0.34 * math.sin(a), 0), m, rot=(0, 0, a), bevel=0.008, seg=1, group=g, pri=1.2, at=turn)
        cyl(0.035, 0.12, (x, wy - 0.20, z), iron, rot=(PI / 2, 0, 0), seg=14)
    # O mostrador e os canos.
    lathe([(0.0, 0.03), (0.13, 0.03), (0.15, 0.02), (0.15, -0.03), (0.0, -0.03)], (-0.12, wy - 0.20, 1.52), brass, 30, rot=(PI / 2, 0, 0), pri=1.2)
    lathe([(0.0, 0.0), (0.122, 0.0)], (-0.12, wy - 0.233, 1.52), white, 28, rot=(PI / 2, 0, 0), pri=1.3)
    g = pivot("ponteiro", (-0.12, wy - 0.243, 1.52))
    box((0.012, 0.006, 0.10), (-0.12, wy - 0.243, 1.56), red, bevel=0.002, seg=1, group=g, pri=1.5)
    for (x0, x1) in ((-1.35, -0.95), (1.05, 1.32)):
        tube([(x0, wy - 0.10, 0.2), (x0, wy - 0.10, 2.4), (x0, wy - 0.10, 3.7)], 0.045, copper, seg=14)
        for z in (0.7, 1.7, 2.7):
            torus(0.052, 0.014, (x0, wy - 0.10, z), brass, seg=20, side=6)
    # Prateleira com frascos de parafusos, à direita; ferramentas penduradas, à esquerda.
    for z in (1.42, 1.86, 2.30):
        box((0.86, 0.22, 0.032), (1.52, wy - 0.13, z), bench, bevel=0.006)
        for k in range(6):
            x = 1.16 + k * 0.135
            if R.random() < 0.8:
                h = R.uniform(0.12, 0.2)
                lathe([(0.0, 0.0), (0.046, 0.0), (0.050, 0.01), (0.050, h * 0.75), (0.036, h * 0.85), (0.036, h)], (x, wy - 0.13, z + 0.016), glass, 14)
                cyl(0.041, 0.03, (x, wy - 0.13, z + 0.03 + h), [brass, red, steel][k % 3], seg=14)
                lathe([(0.0, 0.004), (0.044, 0.004), (0.044, h * 0.5), (0.0, h * 0.5)], (x, wy - 0.13, z + 0.016), [iron, brass, copper][(k + int(z * 10)) % 3], 12)
    for k, (x, z, ln) in enumerate(((-1.72, 2.5, 0.36), (-1.54, 2.5, 0.30), (-1.36 - 0.0, 2.05, 0.30), (-1.74, 1.95, 0.32), (-1.56, 1.95, 0.26))):
        ripa((x, wy - 0.06, z), (x, wy - 0.06, z - ln), 0.035, 0.022, [red, trim_z, red, trim_z, green][k])
        if k % 2:
            box((0.15, 0.05, 0.05), (x, wy - 0.06, z - ln), steel, bevel=0.01)
        else:
            torus(0.036, 0.013, (x, wy - 0.06, z - ln - 0.03), steel, rot=(PI / 2, 0, 0), seg=16, side=6, arc=0.8)
    # A banca, à direita, com o torno de bancada, a sentinela por acabar e papéis.
    bx, by = 1.08, 1.75
    box((1.10, 0.62, 0.06), (bx, by, 0.74), bench, bevel=0.012, pri=1.25)
    for sx in (-0.48, 0.48):
        for sy in (-0.24, 0.24):
            box((0.08, 0.08, 0.72), (bx + sx, by + sy, 0.36), trim_z, bevel=0.01)
    box((1.0, 0.03, 0.14), (bx, by - 0.28, 0.63), trim, bevel=0.008)
    for x in (-0.24, 0.24):
        cyl(0.018, 0.02, (bx + x, by - 0.30, 0.63), brass, rot=(PI / 2, 0, 0), seg=12)
    box((0.16, 0.13, 0.08), (bx - 0.36, by - 0.18, 0.81), green, bevel=0.014, pri=1.3)
    box((0.17, 0.05, 0.09), (bx - 0.36, by - 0.23, 0.88), green, bevel=0.012, pri=1.3)
    box((0.17, 0.05, 0.09), (bx - 0.36, by - 0.32, 0.88), green, bevel=0.012, pri=1.3)
    cyl(0.016, 0.26, (bx - 0.36, by - 0.32, 0.83), steel, rot=(PI / 2, 0, 0), seg=10)
    lathe([(0.0, 0.0), (0.13, 0.0), (0.12, 0.05), (0.07, 0.08), (0.06, 0.16), (0.0, 0.16)], (bx + 0.12, by + 0.04, 0.77), iron, 22, pri=1.2)
    ball(0.12, (bx + 0.12, by + 0.04, 1.02), green, scale=(1.1, 1, 0.85), pri=1.2)
    for k in range(5):
        a = k * math.tau / 5
        cyl(0.018, 0.30, (bx + 0.12 + 0.045 * math.cos(a), by - 0.22, 1.02 + 0.045 * math.sin(a)), steel, rot=(PI / 2, 0, 0), seg=10, pri=1.2)
    torus(0.062, 0.014, (bx + 0.12, by - 0.33, 1.02), brass, rot=(PI / 2, 0, 0), seg=22, side=6, pri=1.2)
    paper = mat("planta_azul", "#3d6fa8", "#2f5a8e", rough=0.9, noise=3, spots=("#a8c6e8", 14, 0.40))
    sheet(lambda u, v: (bx + 0.42 + 0.30 * (u - 0.5), by - 0.12 + 0.34 * (v - 0.5), 0.775 + 0.025 * abs(2 * u - 1) ** 3), 8, 2, paper, pri=1.2)
    # A manivela: a caixa, à direita dele; a pega é uma peça à parte.
    mx, my, mz = 0.57, 0.10, 0.96
    box((0.30, 0.26, 0.05), (mx + 0.03, my + 0.16, 0.025), iron, bevel=0.01)
    lathe([(0.0, 0.0), (0.10, 0.0), (0.09, 0.04), (0.055, 0.08), (0.048, 0.70), (0.07, 0.76), (0.0, 0.76)], (mx + 0.03, my + 0.16, 0.05), green, 22, pri=1.2)
    box((0.26, 0.20, 0.30), (mx + 0.03, my + 0.16, mz), green, bevel=0.035, seg=3, pri=1.3)
    parafusos([(mx + 0.03 + x, my + 0.055, mz + z) for x in (-0.095, 0.095) for z in (-0.115, 0.115)], 0.013, brass, pri=1.4)
    lathe([(0.0, 0.0), (0.075, 0.0), (0.075, 0.03), (0.05, 0.045), (0.0, 0.045)], (mx, my + 0.06, mz), brass, 24, rot=(PI / 2, 0, 0), pri=1.4)
    tube([(mx + 0.16, my + 0.22, mz), (mx + 0.30, my + 0.7, mz + 0.05), (mx + 0.40, my + 1.9, 1.3), (mx + 0.20, my + 2.8, 1.42), (-0.05 + 0.55, wy - 0.20, 1.45)], 0.030, copper, seg=12)
    g = pivot("manivela", (mx, my, mz))
    turn = place((mx, my, mz), (PI / 2, 0, 0))
    cyl(0.028, 0.10, (0, 0, -0.02), steel, seg=14, group=g, pri=1.6, at=turn)
    box((0.195, 0.045, 0.022), (0.075, 0, 0.03), iron, bevel=0.008, group=g, pri=1.6, at=turn)
    cyl(0.026, 0.13, (0.15, 0, 0.10), red, seg=16, group=g, pri=1.8, at=turn)
    # O candeeiro, que balança, e o tapete; caixas de porcas no chão.
    g = pivot("candeeiro", (0.05, 1.9, 3.30))
    cyl(0.006, 0.42, (0.05, 1.9, 3.09), iron, seg=6, group=g)
    lathe([(0.02, 0.0), (0.04, -0.03), (0.06, -0.06), (0.21, -0.17), (0.215, -0.185), (0.20, -0.18), (0.05, -0.07)], (0.05, 1.9, 2.90), green, 30, group=g, pri=1.3)
    ball(0.055, (0.05, 1.9, 2.74), mat("lampada", "#fff0c4", "#ffe08a", emit=9.0), group=g, pri=1.2)
    for (x, y, r, n, m) in ((-0.86, 1.15, 0.24, 18, iron), (-0.70, 0.86, 0.15, 13, brass), (-1.05, 0.72, 0.18, 14, rust_())):
        gear(r, n, 0.055, (x, y, 0.03 + 0.0), m, rot=(0, 0, R.random()), hole=0.35, spokes=1, pri=1.1)
    gear(0.27, 20, 0.06, (-1.16, 1.55, 0.27), copper, rot=(PI / 2 - 0.25, 0, 0.3), hole=0.5, pri=1.1)
    box((0.46, 0.34, 0.24), (-1.06, 2.35, 0.12), red, bevel=0.015)
    for k in range(18):
        cyl(0.028, 0.022, (-1.06 + R.uniform(-0.18, 0.18), 2.35 + R.uniform(-0.12, 0.12), 0.25 + R.uniform(0, 0.03)), [steel, brass][k % 2], rot=(R.random(), R.random(), 0), seg=6)
    lathe([(0.0, 0.0), (0.17, 0.0), (0.17, 0.62), (0.155, 0.64), (0.0, 0.64)], (-1.22, 3.05, 0), red, 26)
    for z in (0.02, 0.22, 0.42, 0.62):
        torus(0.172, 0.010, (-1.22, 3.05, z), red, seg=28, side=6)


def rust_():
    return mat("ferrugem", "#8a4a2a", "#5a2d1b", rough=0.75, metal=0.3, noise=9, bump=0.3, bump_scale=40, edge=0.6, edge_color="#c98a5c", grime=0.5)


# ================================================================================================
# SALVO: o posto avançado, com o rádio de campanha
# ================================================================================================
@scene(1, 0.86)
def posto():
    sky("#7fa3c4", "#ffe2b8", 0.75)
    sun((-0.75, -0.55, 0.55), "#ffdcae", 3.6, 0.05)
    fundo(-0.30, "#7f7350")
    from mathutils import noise as _n
    earth = mat("lama", "#8d7650", "#66522f", rough=0.95, noise=6, bump=0.6, bump_scale=30, spots=("#a99468", 2.8, 0.44), grime=0.3)
    sack = mat("saco", "#c2ab7c", "#94804f", rough=0.95, noise=26, tint=0.16, bump=0.5, bump_scale=110, grime=0.9, sheen=0.3)
    olive = tinta("azeitona", "#66703c", "#4c552b", edge_color="#a9a98c", grime=0.6)
    olive2 = tinta("azeitona_claro", "#7f8748", "#646c35", edge_color="#b9b99a", grime=0.6)
    wood = madeira("caixa_municao", "#9c8a52", "#6c5d33", grain="x", tint=0.16)
    pole = madeira("estaca", "#7d5b38", "#4c3520", grain="z", tint=0.14)
    iron = ferro()
    steel = aco()
    brass = latao()
    canvas = mat("lona_verde", "#7c7f4c", "#5d6034", rough=0.9, noise=5, bump=0.2, bump_scale=80, tint=0.05, grime=0.4)
    grass = mat("erva", "#8fa04a", "#66793a", rough=0.8, noise=7, tint=0.25)
    white = mat("branco_sujo", "#e6dfc6", "#c9bf9c", rough=0.85, noise=8)
    redm = tinta("vermelho", "#c8402c", "#9c2c1e")

    def ground(x, y):
        return 0.06 * _n.fractal(Vector((x * 0.7, y * 0.7, 3)), 1.0, 2.0, 4) * min(1.0, max(0.0, math.hypot(x, y) - 0.7)) + 0.055 * max(0.0, y - 4.0) ** 1.3
    sheet(lambda u, v: ((u - 0.5) * 12, -5.4 + 18 * v, ground((u - 0.5) * 12, -5.4 + 18 * v)), 90, 130, earth, pri=0.9)
    # O estrado onde ele está.
    for k in range(9):
        box((1.62, 0.155, 0.035), (0.0, -0.68 + k * 0.17, 0.018), wood, rot=(0, 0, R.uniform(-0.012, 0.012)), bevel=0.007, seg=1, pri=1.3)

    def saco(x, y, z, yaw, s=1.0):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=12, radius=1.0)
        off = Vector((R.random() * 30,) * 3)
        for v in bm.verts:
            c = v.co
            q = Vector((math.copysign(abs(c.x) ** 0.55, c.x) * 0.235, math.copysign(abs(c.y) ** 0.6, c.y) * 0.135, math.copysign(abs(c.z) ** 0.7, c.z) * 0.078))
            q.z += 0.018 * abs(q.x) / 0.235 * (1 if c.z < 0 else -1)
            v.co = q * (1.0 + 0.10 * _n.noise(q * 9 + off))
        K.from_bm(bm, sack, "fixo", 1.0, 0.0, place((x, y, z), (R.uniform(-0.05, 0.05), R.uniform(-0.05, 0.05), yaw), s), 60)
    # A muralha de sacos em ferradura.
    for lev in range(5):
        for k in range(17):
            a = PI * (k + 0.5 * (lev % 2)) / 16.5
            r = 1.0
            x, y = 1.42 * math.cos(a), 2.35 * math.sin(a) + 0.25
            if lev >= 3 and 0.40 < a / PI < 0.60:
                continue
            tx, ty = -1.42 * math.sin(a), 2.35 * math.cos(a)
            saco(x, y, 0.07 + lev * 0.135, math.atan2(ty, tx) + R.uniform(-0.06, 0.06))
    for s_ in (-1, 1):
        for lev in range(4 - 0):
            for k in range(5 - lev // 2):
                saco(s_ * (1.42 + 0.02 * k), 0.05 - k * 0.46 - 0.2 * (lev % 2), 0.07 + lev * 0.135, PI / 2 + R.uniform(-0.08, 0.08))
    # As estacas e a rede de camuflagem por cima.
    posts = [(-1.30, 0.9), (1.30, 0.9), (-1.15, 2.7), (1.15, 2.7)]
    for (x, y) in posts:
        tube([(x, y, 0), (x * 0.98, y, 2.48)], 0.045, pole, seg=10, steps=1)
    def rede(u, v):
        x, y = (u - 0.5) * 3.5, 0.55 + 2.7 * v
        return (x, y, 2.46 - 0.24 * math.sin(PI * u) * (0.6 + 0.4 * math.sin(PI * v)) - 0.38 * (abs(2 * u - 1) ** 6) - 0.18 * (1 - v) ** 4)
    bm = bmesh.new()
    leaves = [bmesh.new() for _ in range(3)]
    for k in range(1700):
        u, v = R.random(), R.random()
        c = Vector(rede(u, v)) + Vector((R.uniform(-0.03, 0.03), R.uniform(-0.03, 0.03), R.uniform(-0.05, 0.03)))
        a = R.random() * math.tau
        b_ = leaves[k % 3]
        w = R.uniform(0.045, 0.10)
        d = Vector((math.cos(a), math.sin(a), R.uniform(-0.5, 0.4))) * w
        e = Vector((-math.sin(a), math.cos(a), R.uniform(-0.4, 0.4))) * w * 0.55
        b_.faces.new([b_.verts.new(c - d), b_.verts.new(c + e), b_.verts.new(c + d), b_.verts.new(c - e)])
    bm.free()
    for b_, c in zip(leaves, ("#6f7a3c", "#93935a", "#4e5a30")):
        K.from_bm(b_, mat("trapo" + c, c, rough=0.95, noise=9, tint=0.2), "fixo", 0.8, 0.5, None, None)
    for k in range(9):
        tube([rede(k / 8, t / 8) for t in range(9)], 0.006, pole, seg=4, steps=1)
        tube([rede(t / 8, k / 8) for t in range(9)], 0.006, pole, seg=4, steps=1)
    for t in range(64):
        q = Vector(rede(R.random(), 0.0))
        w, h = R.uniform(0.018, 0.035), R.uniform(0.04, 0.17)
        yaw = R.uniform(-0.8, 0.8)
        sheet(lambda u, v: (q.x + (u - 0.5) * w * math.cos(yaw) + 0.02 * math.sin(v * 3 + t), q.y + (u - 0.5) * w * math.sin(yaw), q.z + 0.02 - h * v), 1, 3, mat(["trapo#6f7a3c", "trapo#93935a", "trapo#4e5a30"][t % 3], "#6f7a3c"), sway=0.9, pri=0.8)
    # As caixas de munições e o rádio, à direita.
    def caixa(x, y, z, sx, sy, sz, yaw=0.0):
        at = place((x, y, z + sz / 2), (0, 0, yaw))
        for k in range(3):
            for s_ in (-1, 1):
                box((sx, 0.022, sz / 3 - 0.006), (0, s_ * sy / 2, -sz / 3 + k * sz / 3), wood, bevel=0.005, seg=1, at=at, pri=1.1)
                box((0.022, sy, sz / 3 - 0.006), (s_ * sx / 2, 0, -sz / 3 + k * sz / 3), wood, bevel=0.005, seg=1, at=at)
        for k in range(3):
            box((sx + 0.02, sy / 3 - 0.004, 0.024), (0, -sy / 3 + k * sy / 3, sz / 2 + 0.008), wood, bevel=0.006, seg=1, at=at, pri=1.1)
        for s_ in (-1, 1):
            box((0.05, sy + 0.05, sz * 0.98), (s_ * sx * 0.36, 0, 0), olive, bevel=0.006, seg=1, at=at, pri=0.9)
            tube([(s_ * (sx / 2 + 0.015), -0.07, 0.03), (s_ * (sx / 2 + 0.05), 0, 0.02), (s_ * (sx / 2 + 0.015), 0.07, 0.03)], 0.010, pole, seg=6, at=at)
    caixa(0.78, 0.62, 0.0, 0.62, 0.42, 0.34, 0.10)
    caixa(0.80, 0.66, 0.37, 0.56, 0.38, 0.30, -0.12)
    caixa(-0.86, 0.95, 0.0, 0.62, 0.40, 0.30, -0.35)
    # Os foguetes na caixa aberta, à esquerda.
    for k in range(4):
        x, y = -1.01 + 0.10 * k, 0.92 - 0.03 * k
        lathe([(0.0, 0.0), (0.034, 0.0), (0.036, 0.03), (0.036, 0.26), (0.026, 0.31), (0.0, 0.37)], (x, y, 0.33), olive2, 16, rot=(PI / 2 * 0.92, 0, 0.35), pri=1.2)
        lathe([(0.0363, 0.20), (0.0375, 0.21), (0.0375, 0.235), (0.0363, 0.245)], (x, y, 0.33), redm, 16, rot=(PI / 2 * 0.92, 0, 0.35), pri=1.2)
    rx, ry, rz = 0.74, 0.55, 0.695
    at = place((rx, ry, rz), (0, 0, -0.18))
    box((0.40, 0.22, 0.27), (0, 0, 0.135), olive, bevel=0.018, seg=3, at=at, pri=1.5)
    box((0.36, 0.012, 0.23), (0, -0.112, 0.135), olive2, bevel=0.008, at=at, pri=1.6)
    lathe([(0.0, 0.0), (0.056, 0.0), (0.056, 0.012), (0.0, 0.012)], (-0.10, -0.118, 0.165), iron, 24, rot=(PI / 2, 0, 0), at=at, pri=1.7)
    for k in range(5):
        box((0.085, 0.004, 0.006), (-0.10, -0.131, 0.140 + k * 0.0125), steel, bevel=0, at=at, pri=1.5)
    box((0.13, 0.006, 0.05), (0.075, -0.119, 0.190), mat("mostrador", "#ffd98a", "#ffb64a", emit=2.2), bevel=0.003, seg=1, at=at, pri=1.7)
    for k in range(3):
        cyl(0.018, 0.022, (0.03 + k * 0.05, -0.128, 0.105), brass if k == 1 else steel, rot=(PI / 2, 0, 0), seg=16, at=at, pri=1.6)
    for k in range(3):
        cyl(0.008, 0.012, (0.035 + k * 0.045, -0.123, 0.055), [redm, brass, white][k], rot=(PI / 2, 0, 0), seg=10, at=at, pri=1.6)
    tube([(-0.12, 0, 0.27), (-0.11, 0, 0.32), (0.11, 0, 0.32), (0.12, 0, 0.27)], 0.009, iron, seg=8, at=at, pri=1.3)
    tube([(0.17, 0.05, 0.26), (0.20, 0.06, 0.9), (0.30, 0.02, 1.62)], 0.006, iron, seg=6, at=at, sway=0.5, r_end=0.0025)
    box((0.10, 0.05, 0.022), (-0.17, -0.06, 0.285), iron, bevel=0.006, at=at)
    # O auscultador, que anda na mão dele (o meio da pega é a origem).
    g = pivot("auscultador", (3.2, 0.0, 1.0), gira=True)
    o = place((3.2, 0.0, 1.0))
    box((0.040, 0.034, 0.15), (0, 0, 0), iron, bevel=0.012, seg=3, group=g, at=o, pri=1.7)
    for s_ in (-1, 1):
        cyl(0.034, 0.030, (0, -0.030, s_ * 0.085), iron, rot=(PI / 2, 0, 0), seg=18, group=g, at=o, pri=1.7)
        cyl(0.024, 0.006, (0, -0.047, s_ * 0.085), steel, rot=(PI / 2, 0, 0), seg=16, group=g, at=o, pri=1.6)
    # A bandeira, o cantil, um mapa na mesa e a trincheira ao fundo.
    tube([(-1.12, 3.6, 0.3), (-1.12, 3.6, 2.60)], 0.020, pole, seg=8, steps=1)
    sheet(lambda u, v: (-1.10 + 0.70 * u, 3.6 + 0.05 * math.sin(u * 7 + v), 2.12 + 0.42 * v - 0.05 * u + 0.02 * math.sin(u * 9)), 16, 6, redm, sway=1.0, pri=1.1)
    tx, ty = 0.22, 2.15
    box((0.95, 0.55, 0.035), (tx, ty, 0.62), wood, bevel=0.008, pri=1.1)
    for sx in (-0.4, 0.4):
        for sy in (-0.2, 0.2):
            box((0.045, 0.045, 0.60), (tx + sx, ty + sy, 0.30), pole, bevel=0.006, seg=1)
    chart = mat("carta", "#e2d3a0", "#c2ae74", rough=0.9, noise=4, spots=("#7f9a5c", 5.0, 0.45))
    sheet(lambda u, v: (tx - 0.05 + 0.62 * (u - 0.5), ty - 0.02 + 0.42 * (v - 0.5), 0.642 + 0.02 * abs(2 * u - 1) ** 4), 8, 2, chart, pri=1.2)
    for (x, y, m) in ((-0.15, 0.05, redm), (0.06, -0.08, brass), (0.16, 0.10, redm)):
        lathe([(0.0, 0.0), (0.016, 0.0), (0.006, 0.02), (0.012, 0.045), (0.0, 0.058)], (tx + x, ty + y, 0.645), m, 10, pri=1.3)
    for k in range(70):
        x, y = R.uniform(-5, 5), R.uniform(3.4, 11.5)
        for q in range(4):
            folha((x + R.uniform(-0.06, 0.06), y, ground(x, y)), R.random() * math.tau, R.uniform(0.14, 0.3), 0.022, grass, rise=1.6, droop=0.6, nv=3, sway=0.8, pri=0.7)
    for (x, y, h) in ((-2.4, 9.0, 2.6), (2.7, 10.5, 3.0), (-0.9, 12.0, 2.3), (1.6, 12.2, 2.0)):
        tube([(x, y, ground(x, y) - 0.1), (x + 0.08, y, h * 0.5), (x - 0.05, y, h)], 0.12, pole, seg=9, r_end=0.03)
        for k in range(6):
            a = R.random() * math.tau
            z = h * R.uniform(0.45, 0.95)
            tube([(x, y, z), (x + 0.45 * math.cos(a), y + 0.45 * math.sin(a), z + 0.28), (x + 0.72 * math.cos(a), y + 0.7 * math.sin(a), z + 0.36)], 0.030, pole, seg=6, r_end=0.008)


# ================================================================================================
# BIT: a garagem do estudante, com a mota voadora, os planos dos ricochetes e o projetor de hologramas
# ================================================================================================
def dentro(at, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    """Um sítio dentro de outro (peças montadas à volta de um eixo próprio)."""
    return at @ place(loc, rot, scale)


@scene(0, 0.90)
def garagem():
    sky("#8fc4ea", "#ffd9ac", 0.55)
    sun((-0.55, 0.62, 0.50), "#ffcf94", 3.2, 0.05)
    lamp((-1.0, -4.0, 3.2), "#fff0dc", 330, 1.8, to=(0, 0.8, 0.9))
    lamp((-0.62, 1.55, 1.42), "#ffc87a", 16, 0.07)
    lamp((0.52, -0.05, 0.95), "#58e0ff", 5, 0.12)
    slab = mat("betao", "#b9bcc0", "#92979e", rough=0.55, noise=3, bump=0.12, bump_scale=60, tint=0.05, spots=("#7c828a", 2.2, 0.36), grime=0.6)
    seam = mat("junta", "#4e535b", rough=0.9)
    brick = mat("tijolo_branco", "#eee6d8", "#d6cab6", rough=0.75, noise=9, tint=0.10, bump=0.25, edge=0.3, edge_color="#b9694a", grime=0.6)
    mortar = mat("argamassa", "#b8ad9c", "#9c917f", rough=0.95, noise=12, grime=0.5)
    navy = tinta("azul_garagem", "#2b4f7c", "#213d61", edge_color="#c9d4e2", grime=0.6)
    orange = tinta("laranja_bit", "#ff8a2a", "#ea6f14", edge_color="#fff0dc", grime=0.4)
    blue = tinta("azul_bit", "#3a9be8", "#2a7fca", edge_color="#eaf4ff", grime=0.4)
    white = tinta("branco_bit", "#f4f2ec", "#dedacf", edge_color="#8a929c", grime=0.5)
    wood = madeira("banca_clara", "#d2a066", "#a4713d", grain="y", tint=0.12)
    wood_z = madeira("banca_z", "#c08c54", "#8e5f31", grain="z", tint=0.12)
    iron = ferro()
    steel = aco()
    brass = latao()
    rubber = mat("borracha", "#2a2c31", "#1c1e22", rough=0.8, noise=8, edge=0.2, grime=0.3)
    cyan = mat("ciano", "#7af0ff", "#36c6f0", emit=3.0)
    warm = mat("lampada_g", "#fff0c4", "#ffdf8a", emit=8.0)
    board = mat("quadro_azul", "#24456e", "#1b3657", rough=0.85, noise=5)
    # O chão, em placas, e um tapete às riscas redondas.
    box((6, 12.4, 0.03), (0, 0.7, -0.045), seam, bevel=0, pri=0.2)
    for i in range(-3, 4):
        for j in range(-4, 4):
            if j * 1.22 + 0.4 < 3.9:
                box((1.20, 1.20, 0.03), (i * 1.215, j * 1.215 + 0.35, -0.016), slab, bevel=0.008, seg=1, pri=1.0)
        box((1.20, 0.34, 0.03), (i * 1.215, 3.56, -0.016), slab, bevel=0.008, seg=1)
    rr = [(0.0, 0.16, "#ff9a3a"), (0.16, 0.31, "#f7efe0"), (0.31, 0.50, "#2f86c8"), (0.50, 0.62, "#f7efe0"), (0.62, 0.74, "#ff9a3a")]
    for a, b, c in rr:
        lathe([(a, 0.0), (a, 0.013), (b - 0.006, 0.013), (b, 0.004), (b, 0.0)], (0, 0.05, 0), mat("tapete" + c, c, rough=0.95, noise=30, bump=0.5, bump_scale=160, sheen=0.5, grime=0.2), 64, smooth=20, pri=1.4)
    # A parede do fundo: tijolo pintado à direita, o portão de enrolar à esquerda, meio aberto para o fim da tarde.
    wy = 3.55
    box((2.6, 0.16, 3.9), (1.42, wy + 0.10, 1.95), mortar, bevel=0, pri=0.4)
    box((3.8, 0.16, 1.2), (-1.5, wy + 0.10, 3.32), mortar, bevel=0, pri=0.4)
    for row in range(33):
        z = 0.06 + row * 0.115
        for k in range(18):
            x = -1.95 + (k + 0.5 * (row % 2)) * 0.262
            if x < 0.26 and z < 2.72:
                continue
            box((0.250, 0.06, 0.103), (x, wy + R.uniform(-0.004, 0.004), z), brick, bevel=0.010, seg=1, pri=0.9)
    for z in (0.10,):
        box((2.4, 0.05, 0.20), (1.38, wy - 0.05, z), navy, bevel=0.01)
    box((0.12, 0.17, 2.70), (0.20, wy - 0.035, 1.34), navy, bevel=0.012)
    box((3.4, 0.16, 0.16), (-1.48, wy - 0.03, 2.76), navy, bevel=0.012)
    for k in range(11):          # as lâminas do portão, enroladas até meio
        z = 2.64 - k * 0.088
        cyl(0.047, 3.2, (-1.44, wy + 0.02, z), blue if k % 5 else white, rot=(0, PI / 2, 0), seg=12, bevel=0.004)
    box((3.2, 0.09, 0.05), (-1.44, wy + 0.02, 1.68), iron, bevel=0.01)
    box((0.22, 0.05, 0.03), (-0.62, wy - 0.05, 1.66), steel, bevel=0.008)
    # Lá fora: a rua, um muro baixo e as casas de Voltara ao longe.
    far = [mat("casa" + c, c, rough=0.9, tint=0.06) for c in ("#c98a6a", "#8fa6c4", "#d9b98a", "#7f8fae")]
    box((9, 9, 0.04), (-2.0, 8.20, -0.024), mat("rua", "#a89c92", "#8d8279", rough=0.95, noise=3), bevel=0, pri=0.5)
    for k in range(9):
        w, h = R.uniform(0.7, 1.2), R.uniform(0.9, 2.1)
        x = -3.4 + k * 0.55
        y = 10.0 + R.uniform(0, 2.0)
        box((w, 0.8, h), (x, y, h / 2), far[k % 4], bevel=0.02, seg=1, pri=0.5)
        prism([(-w * 0.56, 0), (w * 0.56, 0), (0, 0.38)], 0.9, (x, y, h), mat("telhado_g", "#a4563c", "#7f3f2b", rough=0.9), rot=(PI / 2, 0, 0), pri=0.5)
    # O quadro dos planos: as contas dos ricochetes, com os tijolos do jogo.
    bx, bz = 0.82, 2.02
    box((1.02, 0.05, 0.80), (bx, wy - 0.06, bz), wood, bevel=0.012, pri=1.0)
    box((0.94, 0.02, 0.72), (bx, wy - 0.09, bz), board, bevel=0.003, pri=1.2)
    for i in range(5):
        for j in range(2):
            box((0.11, 0.02, 0.055), (bx - 0.28 + i * 0.14, wy - 0.105, bz + 0.27 - j * 0.075), [orange, blue, white][(i + j) % 3], bevel=0.006, seg=1, pri=1.3)
    way = [(-0.30, -0.28), (0.02, -0.05), (0.40, 0.06), (0.10, 0.16), (-0.42, 0.02), (-0.14, 0.18)]
    chalk = mat("giz_ciano", "#a8f0ff", "#7fdcf4", emit=0.7)
    for a, b in zip(way, way[1:]):
        n = 7
        for k in range(n):
            t0, t1 = k / n, (k + 0.6) / n
            pa = (bx + a[0] + (b[0] - a[0]) * t0, wy - 0.106, bz + a[1] + (b[1] - a[1]) * t0)
            pb = (bx + a[0] + (b[0] - a[0]) * t1, wy - 0.106, bz + a[1] + (b[1] - a[1]) * t1)
            ripa(pa, pb, 0.008, 0.012, chalk, bevel=0.002, pri=1.3)
    ball(0.028, (bx + way[0][0], wy - 0.11, bz + way[0][1]), orange, seg=12, pri=1.3)
    for (x, z, c) in ((bx + 0.33, bz - 0.24, "#ffe27a"), (bx + 0.16, bz - 0.27, "#ff9fb4"), (bx - 0.38, bz + 0.26, "#ffe27a")):
        box((0.10, 0.006, 0.10), (x, wy - 0.108, z), mat("nota" + c, c, rough=0.9), rot=(0, R.uniform(-0.2, 0.2), 0), bevel=0.001, seg=1, pri=1.2)
    # Uma prateleira com troféus, capacete e caixas.
    box((1.05, 0.26, 0.04), (0.86, wy - 0.16, 1.40), wood, bevel=0.008)
    for x in (0.45, 1.27):
        prism([(0, 0), (0.18, 0), (0, -0.18)], 0.03, (x, wy - 0.05, 1.38), iron, rot=(PI / 2, 0, -PI / 2))
    ball(0.115, (0.56, wy - 0.17, 1.53), orange, scale=(1, 1.05, 0.95), pri=1.1)
    box((0.17, 0.05, 0.07), (0.56, wy - 0.275, 1.52), rubber, bevel=0.018, pri=1.1)
    lathe([(0.0, 0.0), (0.05, 0.0), (0.05, 0.03), (0.014, 0.05), (0.014, 0.09), (0.055, 0.13), (0.065, 0.20), (0.055, 0.20), (0.045, 0.14), (0.0, 0.12)], (0.80, wy - 0.17, 1.42), brass, 22, pri=1.2)
    for s_ in (-1, 1):
        torus(0.030, 0.007, (0.80 + s_ * 0.066, wy - 0.17, 1.575), brass, rot=(PI / 2, 0, 0), seg=16, side=6)
    for (x, w, h, m) in ((1.02, 0.20, 0.16, navy), (1.24, 0.16, 0.22, wood)):
        box((w, 0.18, h), (x, wy - 0.16, 1.42 + h / 2), m, bevel=0.01)
    # A banca, à esquerda: candeeiro, ferramentas, um motor aberto e um ecrã.
    tx, ty = -1.02, 1.62
    box((0.72, 1.55, 0.055), (tx, ty, 0.82), wood, bevel=0.010, pri=1.2)
    for sy in (-0.68, 0.68):
        for sx in (-0.29, 0.29):
            box((0.07, 0.07, 0.80), (tx + sx, ty + sy, 0.40), wood_z, bevel=0.008)
    box((0.62, 1.38, 0.03), (tx, ty, 0.26), wood, bevel=0.006)
    for (y, h, m) in ((1.18, 0.30, orange), (1.66, 0.24, navy), (2.08, 0.34, white)):
        box((0.42, 0.34, h), (tx + 0.02, y, 0.275 + h / 2), m, bevel=0.016)
        box((0.16, 0.012, 0.05), (tx + 0.02, y - 0.175, 0.275 + h * 0.62), steel, bevel=0.004, seg=1)
    tube([(tx + 0.10, ty + 0.10, 0.85), (tx + 0.02, ty + 0.12, 1.22), (tx + 0.30, ty - 0.02, 1.50)], 0.013, iron, seg=8)
    lathe([(0.0, 0.0), (0.085, 0.0), (0.075, 0.02), (0.0, 0.025)], (tx + 0.10, ty + 0.10, 0.848), iron, 20)
    lathe([(0.022, 0.07), (0.05, 0.05), (0.105, -0.03), (0.098, -0.032), (0.04, 0.04)], (tx + 0.32, ty - 0.04, 1.47), orange, 24, rot=(0.25, 0.35, 0), pri=1.3)
    ball(0.035, (tx + 0.335, ty - 0.045, 1.445), warm, seg=12, pri=1.2)
    box((0.34, 0.03, 0.24), (tx - 0.02, ty + 0.42, 1.02), iron, rot=(-0.16, 0, 0.35), bevel=0.012, pri=1.2)
    box((0.30, 0.006, 0.20), (tx - 0.015, ty + 0.400, 1.02), mat("ecra", "#1d5f86", "#2aa0c8", emit=1.2, noise=3), rot=(-0.16, 0, 0.35), bevel=0.002, seg=1, pri=1.4)
    lathe([(0.0, 0.0), (0.10, 0.0), (0.11, 0.02), (0.11, 0.16), (0.08, 0.19), (0.0, 0.19)], (tx + 0.14, ty - 0.52, 0.848), blue, 24, pri=1.3)
    gear(0.075, 14, 0.03, (tx + 0.14, ty - 0.52, 1.05), brass, hole=0.3, pri=1.2)
    for k in range(6):
        gear(R.uniform(0.024, 0.045), 10, 0.014, (tx + R.uniform(-0.26, 0.26), ty + R.uniform(-0.30, 0.0), 0.856), [steel, brass][k % 2], rot=(0, 0, R.random()), hole=0.4)
    ripa((tx - 0.10, ty - 0.66, 0.86), (tx + 0.02, ty - 0.40, 0.86), 0.026, 0.018, orange)
    # A mota voadora, à direita, a flutuar por cima do cavalete (peça à parte).
    mx, my, mz = 0.80, 1.72, 0.62
    lathe([(0.0, 0.0), (0.34, 0.0), (0.34, 0.03), (0.28, 0.06), (0.20, 0.06), (0.0, 0.05)], (mx, my, 0), iron, 32, pri=1.0)
    lathe([(0.20, 0.062), (0.27, 0.062)], (mx, my, 0), cyan, 32, pri=1.2)
    g = pivot("mota", (mx, my, mz))
    at = place((mx, my, mz), (0, 0, 0.62))
    body = [(-0.62, 0.02), (-0.50, 0.13), (-0.20, 0.17), (0.12, 0.12), (0.36, 0.22), (0.62, 0.10), (0.70, -0.02), (0.44, -0.12), (0.0, -0.15), (-0.44, -0.11)]
    prism(body, 0.17, (0, 0, 0), blue, rot=(PI / 2, 0, 0), bevel=0.035, group=g, pri=1.5, at=at)
    prism([(x * 0.72, z * 0.62) for x, z in body], 0.21, (0.02, 0, 0.0), white, rot=(PI / 2, 0, 0), bevel=0.028, group=g, pri=1.4, at=at)
    box((0.46, 0.15, 0.07), (-0.16, 0, 0.185), rubber, bevel=0.03, seg=3, group=g, pri=1.3, at=at)
    box((0.20, 0.12, 0.05), (-0.56, 0, 0.14), orange, rot=(0, 0.45, 0), bevel=0.018, group=g, pri=1.3, at=at)
    tube([(0.34, -0.20, 0.36), (0.36, -0.08, 0.34), (0.38, 0, 0.30), (0.36, 0.08, 0.34), (0.34, 0.20, 0.36)], 0.014, iron, seg=8, group=g, pri=1.2, at=at)
    for s_ in (-1, 1):
        cyl(0.021, 0.09, (0.34, s_ * 0.22, 0.362), rubber, rot=(PI / 2, 0, 0), seg=12, group=g, at=at)
    ball(0.065, (0.60, 0, 0.12), white, scale=(0.8, 1, 1), group=g, pri=1.3, at=at)
    cyl(0.046, 0.02, (0.652, 0, 0.12), cyan, rot=(0, PI / 2, 0), seg=18, group=g, pri=1.5, at=at)
    for x in (-0.50, 0.50):
        ring = dentro(at, (x, 0, -0.14))
        lathe([(0.13, -0.035), (0.165, -0.03), (0.17, 0.02), (0.15, 0.04), (0.13, 0.03), (0.12, 0.0), (0.13, -0.035)], (0, 0, 0), orange, 30, group=g, pri=1.4, at=ring)
        lathe([(0.0, -0.012), (0.125, -0.02)], (0, 0, 0), cyan, 26, group=g, pri=1.3, at=ring)
        for k in range(5):
            a = k * math.tau / 5
            box((0.11, 0.03, 0.008), (0.066 * math.cos(a), 0.066 * math.sin(a), 0.0), steel, rot=(0.5, 0, a), bevel=0.002, seg=1, group=g, at=ring)
    # O projetor de hologramas, ao alcance da mão esquerda dele.
    px, py = 0.52, -0.06
    lathe([(0.0, 0.0), (0.15, 0.0), (0.145, 0.03), (0.06, 0.06), (0.042, 0.10), (0.038, 0.56), (0.06, 0.62), (0.125, 0.66), (0.135, 0.70), (0.120, 0.725), (0.095, 0.715), (0.0, 0.705)], (px, py, 0), white, 30, pri=1.4)
    lathe([(0.0, 0.0), (0.090, 0.0)], (px, py, 0.7175), cyan, 26, pri=1.6)
    torus(0.128, 0.010, (px, py, 0.695), orange, seg=30, side=6, pri=1.4)
    for k in range(3):
        a = 0.5 + k * math.tau / 3
        box((0.10, 0.03, 0.02), (px + 0.12 * math.cos(a), py + 0.12 * math.sin(a), 0.012), navy, rot=(0, 0, a), bevel=0.006, seg=1)
    # Lampadazinhas penduradas de lado a lado, um skate, tijolos do jogo e a mochila.
    for (y, z, sag) in ((1.15, 2.58, 0.22), (2.55, 2.86, 0.20)):
        way_ = [(-1.5 + 3.0 * t / 14, y + 0.08 * math.sin(t), z - sag * math.sin(PI * t / 14)) for t in range(15)]
        tube(way_, 0.006, iron, seg=5, steps=2)
        for k, q in enumerate(way_[1:-1]):
            if k % 2 == 0:
                cyl(0.013, 0.03, (q[0], q[1], q[2] - 0.02), iron, seg=8)
                ball(0.026, (q[0], q[1], q[2] - 0.055), warm, scale=(1, 1, 1.2), seg=10, pri=1.0)
    sk = place((-0.78, 0.62, 0.42), (0.0, 1.32, 0.35))
    prism([(-0.36, -0.07), (-0.30, -0.10), (0.30, -0.10), (0.36, -0.07), (0.36, 0.07), (0.30, 0.10), (-0.30, 0.10), (-0.36, 0.07)], 0.022, (0, 0, 0), orange, bevel=0.006, at=sk, pri=1.3)
    for x in (-0.22, 0.22):
        for y in (-0.075, 0.075):
            cyl(0.030, 0.035, (x, y, -0.05), white, rot=(PI / 2, 0, 0), seg=14, at=sk)
    for k, (x, y, z, m) in enumerate(((1.10, 0.70, 0.075, orange), (0.98, 0.94, 0.075, blue), (1.05, 0.80, 0.225, white), (-0.70, 2.9, 0.075, orange), (-0.38, 2.95, 0.075, white), (-0.54, 2.92, 0.225, blue))):
        box((0.28, 0.17, 0.14), (x, y, z), m, rot=(0, 0, R.uniform(-0.25, 0.25)), bevel=0.018, pri=1.1)


# ================================================================================================
# ÓRBITA: a base na Lua, com o telescópio
# ================================================================================================
@scene(2, 0.90)
def lua():
    from mathutils import noise as _n
    sky("#1c2a4a", "#0a0d18", 0.35)
    sun((-0.72, -0.42, 0.52), "#fff4e2", 5.2, 0.012)
    lamp((2.6, 1.6, 2.6), "#5f9cff", 150, 1.6, to=(0, 0.6, 0.6))
    soil = mat("rególito", "#a3a6b0", "#7f838f", rough=0.98, noise=5, bump=0.7, bump_scale=30, spots=("#c4c6cd", 1.6, 0.40), grime=0.25)
    rock = mat("pedra_lua", "#8d909b", "#666a76", rough=0.95, noise=6, bump=0.5, bump_scale=24, edge=0.4, edge_color="#c9ccd6")
    white = tinta("branco_nave", "#eceef2", "#d2d6de", edge_color="#7f8794", grime=0.5)
    grey = tinta("cinza_nave", "#8f97a6", "#737b8b", edge_color="#dfe4ec", grime=0.5)
    gold = mat("folha_ouro", "#e8b44a", "#b9801f", rough=0.22, metal=0.95, noise=24, bump=0.8, bump_scale=34, edge=0.3)
    orange = tinta("laranja_nave", "#ff8a3a", "#e46d1c", edge_color="#fff0dc", grime=0.4)
    iron = ferro()
    steel = aco()
    brass = latao()
    glow = mat("janela_quente", "#ffd98a", "#ffbe5a", emit=3.0)
    blue_l = mat("luz_azul", "#8fd0ff", "#58aef4", emit=4.0)
    panel = mat("painel_solar", "#1d2c6a", "#16215a", rough=0.18, metal=0.3, noise=8, tint=0.10)
    holes = [(-1.55, 1.7, 0.75), (1.75, 2.9, 0.9), (-0.45, 3.9, 0.7), (0.95, -1.6, 0.42), (-0.95, -2.2, 0.36), (2.4, 6.4, 1.3), (-2.6, 6.0, 1.2), (0.1, 7.6, 1.0), (-0.62, 0.95, 0.22), (0.35, 1.9, 0.26)]

    def ground(x, y):
        flat = min(1.0, max(0.0, math.hypot(x, y) - 0.55))
        z = 0.10 * _n.fractal(Vector((x * 0.55, y * 0.55, 1)), 1.0, 2.0, 4) * flat + 0.02 * _n.noise(Vector((x * 3, y * 3, 4)))
        for (cx, cy, r) in holes:
            d = math.hypot(x - cx, y - cy) / r
            if d < 1.6:
                z += r * (0.20 * math.exp(-((d - 1.0) / 0.20) ** 2) - 0.26 * max(0.0, 1.0 - d * d))
        return z + 0.030 * max(0.0, y - 5.0) ** 1.6
    sheet(lambda u, v: ((u - 0.5) * (4 + 14 * v), -5.4 + 21 * v ** 1.15, ground((u - 0.5) * (4 + 14 * v), -5.4 + 21 * v ** 1.15)), 120, 170, soil, pri=1.0)
    for k in range(60):
        x, y = R.uniform(-3.2, 3.2), R.uniform(-3.5, 10)
        if math.hypot(x, y) > 0.6:
            rocha((x, y, ground(x, y)), R.uniform(0.02, 0.10) * (1.6 if y > 3 else 1), rock, seg=9)
    # As serras da Lua, ao fundo.
    sheet(lambda u, v: ((u - 0.5) * 22, 15 + 3.0 * v, -0.4 + (0.5 + 2.3 * abs(_n.fractal(Vector((u * 5.2, 0.3, 8)), 1.0, 2.0, 4)) + 0.6 * abs(_n.noise(Vector((u * 22, v * 2, 3))))) * math.sin(PI * min(1.0, v * 1.15) * 0.5)), 110, 14, rock, pri=0.7, smooth=30)
    # A Terra, a nascer por cima delas.
    ex, ey, ez, er = 0.98, 14.0, 4.35, 0.92
    sea = mat("mar_terra", "#2a6fd0", "#184f9e", rough=0.5, noise=1.2, emit=0.55, tint=0.0)
    ball(er, (ex, ey, ez), sea, seg=48, pri=1.6)
    land = [bmesh.new(), bmesh.new()]
    ico = bmesh.new()
    bmesh.ops.create_icosphere(ico, subdivisions=6, radius=1.0)
    for f in ico.faces:
        c = f.calc_center_median()
        n1 = _n.fractal(c * 1.7 + Vector((3.1, 0.4, 7.7)), 1.0, 2.0, 5)
        n2 = _n.fractal(Vector((c.x * 2.2, c.y * 2.2, c.z * 5.0)) + Vector((9, 2, 1)), 1.0, 2.0, 5)
        for k, (keep, r) in enumerate(((n1 > 0.12, 1.004), (n2 > 0.16 or abs(c.z) > 0.93, 1.012))):
            if keep:
                land[k].faces.new([land[k].verts.new(v.co * r) for v in f.verts])
    ico.free()
    tip = place((ex, ey, ez), (0.4, 0.3, 0), er)
    for b_, m in zip(land, (mat("terra_firme", "#7fae58", "#b09a5a", rough=0.9, noise=2.2, emit=0.5), mat("nuvens_terra", "#ffffff", "#e6eefc", rough=1.0, emit=0.75, tint=0.0))):
        bmesh.ops.remove_doubles(b_, verts=b_.verts, dist=1e-5)
        K.from_bm(b_, m, "fixo", 1.5, 0.0, tip, 60)
    # A cúpula, com a janela acesa, e a antena que roda.
    hx, hy = -1.10, 3.3
    z0 = ground(hx, hy) - 0.05
    lathe([(0.92, 0.0), (0.94, 0.16), (0.88, 0.20), (0.86, 0.45), (0.80, 0.70), (0.66, 0.95), (0.44, 1.14), (0.20, 1.23), (0.0, 1.25)], (hx, hy, z0), white, 40, smooth=30, pri=1.1)
    for k in range(10):
        a = k * math.tau / 10
        tube([(hx + r * math.cos(a), hy + r * math.sin(a), z0 + z) for r, z in ((0.88, 0.21), (0.87, 0.45), (0.81, 0.70), (0.67, 0.955), (0.45, 1.145), (0.21, 1.235))], 0.018, grey, seg=6, steps=2)
    torus(0.93, 0.045, (hx, hy, z0 + 0.12), orange, seg=48, side=8)
    cyl(0.23, 0.44, (hx + 0.30, hy - 0.86, z0 + 0.32), grey, rot=(PI / 2, 0, -0.35), seg=28, pri=1.1)
    torus(0.235, 0.030, (hx + 0.375, hy - 1.065, z0 + 0.32), orange, rot=(PI / 2, 0, -0.35), seg=28, side=8, pri=1.1)
    lathe([(0.0, 0.0), (0.20, 0.0)], (hx + 0.380, hy - 1.075, z0 + 0.32), glow, 26, rot=(PI / 2, 0, -0.35), pri=1.2)
    for (a, z) in ((-0.75, 0.55), (-1.95, 0.60)):
        q = Vector((hx + 0.835 * math.cos(a), hy + 0.835 * math.sin(a), z0 + z))
        rot = (PI / 2 - 0.35, 0, a + PI / 2)
        lathe([(0.0, 0.018), (0.095, 0.018), (0.10, 0.03), (0.125, 0.03), (0.13, 0.0)], tuple(q), grey, 22, rot=rot, pri=1.1)
        lathe([(0.0, 0.022), (0.093, 0.022)], tuple(q), glow, 22, rot=rot, pri=1.3)
    tube([(hx, hy, z0 + 1.2), (hx, hy, z0 + 1.52)], 0.022, steel, seg=8, steps=1)
    g = pivot("antena", (hx, hy, z0 + 1.56), gira=True)
    dish = place((hx, hy, z0 + 1.56), (0.75, 0, 0))
    lathe([(0.0, 0.0), (0.14, 0.03), (0.26, 0.10), (0.32, 0.17), (0.31, 0.18), (0.25, 0.115), (0.13, 0.045), (0.0, 0.015)], (0, 0, 0), white, 34, group=g, at=dish, pri=1.3)
    tube([(0, 0, 0.0), (0, 0, 0.24)], 0.010, steel, seg=6, steps=1, group=g, at=dish)
    ball(0.028, (0, 0, 0.25), orange, seg=10, group=g, at=dish)
    # O módulo de alunagem, em folha de ouro, à direita.
    lx, ly = 1.28, 3.9
    lz = ground(lx, ly)
    lathe([(0.0, 0.48), (0.50, 0.48), (0.56, 0.54), (0.56, 0.86), (0.50, 0.92), (0.0, 0.92)], (lx, ly, lz), gold, 8, rot=(0, 0, 0.39), smooth=10, pri=1.1)
    lathe([(0.0, 0.92), (0.36, 0.92), (0.42, 1.02), (0.40, 1.34), (0.26, 1.50), (0.0, 1.54)], (lx, ly, lz), white, 10, rot=(0, 0, 0.2), smooth=12, pri=1.1)
    prism([(-0.10, -0.07), (0.10, -0.07), (0, 0.10)], 0.02, (lx - 0.17, ly - 0.385, lz + 1.18), glow, rot=(PI / 2, 0, -0.35), bevel=0.004, pri=1.2)
    lathe([(0.07, 0.48), (0.10, 0.40), (0.18, 0.24), (0.17, 0.235), (0.09, 0.40)], (lx, ly, lz), iron, 22)
    for k in range(4):
        a = 0.785 + k * PI / 2
        foot = (lx + 0.95 * math.cos(a), ly + 0.95 * math.sin(a), lz + 0.03)
        tube([(lx + 0.50 * math.cos(a), ly + 0.50 * math.sin(a), lz + 0.80), foot], 0.026, steel, seg=8, steps=1)
        tube([(lx + 0.50 * math.cos(a + 0.35), ly + 0.50 * math.sin(a + 0.35), lz + 0.52), (lx + 0.80 * math.cos(a), ly + 0.80 * math.sin(a), lz + 0.28)], 0.014, steel, seg=6, steps=1)
        lathe([(0.0, 0.0), (0.13, 0.0), (0.12, 0.035), (0.0, 0.05)], (foot[0], foot[1], lz - 0.01), gold, 16)
    tube([(lx + 0.2, ly, lz + 1.5), (lx + 0.2, ly, lz + 1.85)], 0.010, steel, seg=6, steps=1)
    ball(0.028, (lx + 0.2, ly, lz + 1.86), blue_l, seg=10)
    # O carrinho com os painéis.
    vx, vy = 0.30, 5.4
    vz = ground(vx, vy)
    box((0.62, 0.36, 0.14), (vx, vy, vz + 0.26), white, bevel=0.03, seg=3)
    for x in (-0.24, 0.0, 0.24):
        for s_ in (-1, 1):
            cyl(0.095, 0.07, (vx + x, vy + s_ * 0.24, vz + 0.095), iron, rot=(PI / 2, 0, 0), seg=18)
    box((0.80, 0.42, 0.018), (vx, vy, vz + 0.42), panel, rot=(0.35, 0, 0), bevel=0.004, seg=1)
    tube([(vx + 0.22, vy, vz + 0.33), (vx + 0.24, vy, vz + 0.72)], 0.010, steel, seg=6, steps=1)
    box((0.09, 0.06, 0.06), (vx + 0.24, vy - 0.02, vz + 0.75), orange, bevel=0.010)
    # O telescópio: o tripé fica, o tubo é uma peça à parte (a origem é o eixo dele).
    qx, qy, qz = 0.56, 0.02, 0.98
    for k in range(3):
        a = 0.35 + k * math.tau / 3
        tube([(qx + 0.03 * math.cos(a), qy + 0.03 * math.sin(a), qz - 0.10), (qx + 0.24 * math.cos(a), qy + 0.24 * math.sin(a), 0.01)], 0.017, steel, seg=8, steps=1, pri=1.2)
        tube([(qx + 0.095 * math.cos(a), qy + 0.095 * math.sin(a), qz * 0.60), (qx, qy, qz * 0.52)], 0.007, brass, seg=6, steps=1)
        ball(0.026, (qx + 0.24 * math.cos(a), qy + 0.24 * math.sin(a), 0.015), iron, seg=10)
    lathe([(0.0, 0.0), (0.050, 0.0), (0.056, 0.02), (0.050, 0.06), (0.030, 0.08), (0.0, 0.08)], (qx, qy, qz - 0.13), orange, 22, pri=1.4)
    for s_ in (-1, 1):
        box((0.016, 0.055, 0.13), (qx + s_ * 0.072, qy, qz - 0.015), steel, bevel=0.006, pri=1.4)
        cyl(0.030, 0.018, (qx + s_ * 0.088, qy, qz), brass, rot=(0, PI / 2, 0), seg=16, pri=1.4)
    box((0.16, 0.055, 0.020), (qx, qy, qz - 0.075), steel, bevel=0.006, pri=1.3)
    g = pivot("telescopio", (qx, qy, qz))
    o = place((qx, qy, qz))            # o tubo aponta para +Y (o fundo); o jogo é que o levanta
    tt = dentro(o, (0, 0, 0), (-PI / 2, 0, 0))
    lathe([(0.0, -0.34), (0.034, -0.34), (0.036, -0.33), (0.036, -0.26), (0.050, -0.25), (0.052, -0.10), (0.058, -0.09), (0.060, 0.30), (0.074, 0.31), (0.080, 0.33), (0.080, 0.62), (0.074, 0.63), (0.070, 0.60), (0.0, 0.58)], (0, 0, 0), white, 30, group=g, at=tt, pri=1.7)
    for z in (-0.18, 0.06, 0.24):
        lathe([(0.052 if z < -0.1 else 0.0595, z - 0.012), (0.062, z - 0.010), (0.062, z + 0.010), (0.052 if z < -0.1 else 0.0595, z + 0.012)], (0, 0, 0), brass, 28, group=g, at=tt, pri=1.6)
    lathe([(0.0815, 0.36), (0.083, 0.37), (0.083, 0.40), (0.0815, 0.41)], (0, 0, 0), orange, 28, group=g, at=tt, pri=1.5)
    lathe([(0.0, -0.345), (0.026, -0.345)], (0, 0, 0), blue_l, 18, group=g, at=tt, pri=1.7)
    cyl(0.016, 0.26, (0, 0.075, 0.02), iron, seg=14, group=g, at=tt, pri=1.5)
    for s_ in (-1, 1):
        cyl(0.022, 0.026, (s_ * 0.062, 0, -0.21), brass, rot=(0, PI / 2, 0), seg=16, group=g, at=tt, pri=1.6)
    # Uma mala de instrumentos aberta e a bandeirola da equipa.
    at = place((-0.66, 0.42, ground(-0.66, 0.42) + 0.10), (0, 0, 0.45))
    box((0.36, 0.26, 0.17), (0, 0, 0), orange, bevel=0.02, seg=3, at=at, pri=1.2)
    box((0.36, 0.03, 0.24), (0, 0.145, 0.19), orange, rot=(-0.30, 0, 0), bevel=0.012, at=at, pri=1.1)
    box((0.31, 0.21, 0.02), (0, 0, 0.082), iron, bevel=0.004, seg=1, at=at, pri=1.1)
    for k in range(3):
        lathe([(0.0, 0.0), (0.032, 0.0), (0.032, 0.05), (0.022, 0.07), (0.0, 0.07)], (-0.10 + k * 0.10, 0, 0.09), [brass, white, steel][k], 16, at=at, pri=1.2)
    tube([(-0.62, 1.35, ground(-0.62, 1.35) - 0.05), (-0.62, 1.35, 1.72)], 0.012, steel, seg=8, steps=1)
    sheet(lambda u, v: (-0.61 + 0.44 * u, 1.35 + 0.03 * math.sin(u * 8), 1.40 + 0.28 * v + 0.012 * math.sin(u * 6)), 14, 5, orange, sway=0.25, pri=1.2)
    torus(0.075, 0.010, (-0.40, 1.335, 1.545), white, rot=(PI / 2, 0, 0), seg=24, side=5, sway=0.25, pri=1.3)


# ================================================================================================
# ECLIPSE: o santuário em ruínas, com as pedras a flutuar
# ================================================================================================
def cristal(at, ln, r, tip, m, group="fixo", pri=1.2, base=None):
    """Um cristal de seis faces que aponta para `tip`."""
    rot = Vector(tip).normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
    lathe([(0.0, -ln * 0.10), (r * 0.80, 0.0), (r, ln * 0.55), (r * 0.72, ln * 0.80), (0.0, ln)], (0, 0, 0), m, 6, smooth=8, group=group, pri=pri, at=Matrix.Translation(at) @ rot @ Matrix.Rotation(R.random(), 4, "Z"))


@scene(5, 1.00)
def santuario():
    from mathutils import noise as _n
    sky("#43306a", "#5a2a3a", 0.60)
    lamp((0.0, 7.5, 2.6), "#ff8a5a", 900, 1.4, to=(0, 0.6, 0.5))
    lamp((-1.8, -4.0, 3.4), "#d4c8ff", 360, 1.8, to=(0, 0.8, 0.9))
    lamp((0.95, 1.6, 0.6), "#c25aff", 18, 0.25)
    lamp((-0.95, 1.7, 0.6), "#c25aff", 18, 0.25)
    stone = mat("basalto", "#4d4858", "#35313f", rough=0.72, noise=4, tint=0.14, bump=0.45, bump_scale=22, edge=0.6, edge_color="#8f86a6", grime=0.6)
    stone2 = mat("basalto_claro", "#6d667c", "#4d4759", rough=0.70, noise=4, tint=0.12, bump=0.4, bump_scale=24, edge=0.6, edge_color="#a99fc0", grime=0.6)
    ground_m = mat("cinza", "#3a3546", "#282433", rough=0.95, noise=5, bump=0.6, bump_scale=26, spots=("#5a5268", 2.4, 0.38), grime=0.4)
    rune = mat("runa", "#d79aff", "#a24dff", emit=5.0)
    gem = mat("cristal", "#c06aff", "#7a2be0", rough=0.12, noise=5, tint=0.25, emit=1.7)
    gem_d = mat("cristal_escuro", "#5a2a9c", "#36166a", rough=0.10, noise=5, tint=0.25, emit=0.5)
    iron = ferro("ferro_negro", "#2c2a34", c2="#1b1a21")
    gold = latao("ouro_velho", "#b98a3c")

    def ground(x, y):
        d = math.hypot(x, y)
        return (0.16 * _n.fractal(Vector((x * 0.6, y * 0.6, 5)), 1.0, 2.0, 5)) * min(1.0, max(0.0, d - 1.5) * 0.7) - 0.15 + 0.045 * max(0.0, y - 5) ** 1.4
    sheet(lambda u, v: ((u - 0.5) * (5 + 10 * v), -5.4 + 17 * v, ground((u - 0.5) * (5 + 10 * v), -5.4 + 17 * v)), 90, 120, ground_m, pri=0.8)
    # O estrado redondo, com as runas a arder.
    for (r0, r1, z, n) in ((0.0, 0.52, 0.0, 1), (0.56, 0.98, -0.004, 10), (1.02, 1.42, -0.055, 14)):
        if n == 1:
            lathe([(0.0, z), (r1 - 0.02, z), (r1, z - 0.02), (r1, z - 0.12)], (0, 0, 0), stone2, 40, pri=1.4)
            continue
        for k in range(n):
            if r1 > 1.2 and k in (3, 8, 9):
                continue
            a0, a1 = math.tau * k / n + 0.012, math.tau * (k + 1) / n - 0.012
            m = 7
            pts = [(r1 * math.cos(a0 + (a1 - a0) * i / m), r1 * math.sin(a0 + (a1 - a0) * i / m)) for i in range(m + 1)] + [(r0 * math.cos(a1 + (a0 - a1) * i / m), r0 * math.sin(a1 + (a0 - a1) * i / m)) for i in range(m + 1)]
            prism(pts, 0.14, (0, 0, z - 0.07 + R.uniform(-0.008, 0.004)), stone if k % 2 else stone2, rot=(R.uniform(-0.006, 0.006), 0, 0), bevel=0.012, pri=1.3)
    lathe([(0.525, 0.001), (0.555, 0.001)], (0, 0, 0), rune, 72, pri=1.5)
    for k in range(12):
        a = math.tau * (k + 0.5) / 12
        q = place((0.77 * math.cos(a), 0.77 * math.sin(a), 0.004), (0, 0, a + PI / 2))
        w = R.choice(([(-0.05, -0.08, 0.05, 0.08), (0.05, -0.08, -0.05, 0.08)], [(0, -0.09, 0, 0.09), (0, 0.09, 0.05, 0.03), (0, 0.02, -0.05, -0.04)], [(-0.05, -0.08, -0.05, 0.08), (-0.05, 0.08, 0.05, 0.0), (0.05, 0.0, -0.05, -0.02)]))
        for (x0, y0, x1, y1) in w:
            d = Vector((x1 - x0, y1 - y0, 0))
            box((d.length, 0.013, 0.006), ((x0 + x1) / 2, (y0 + y1) / 2, 0.0), rune, rot=(0, 0, math.atan2(d.y, d.x)), bevel=0, at=q, pri=1.3)
    # O arco: duas colunas e a volta partida ao meio.
    ay = 2.35
    for s_ in (-1, 1):
        x = s_ * 0.98
        z = -0.1
        for k in range(7):
            h = R.uniform(0.27, 0.34)
            box((0.40 - 0.012 * k + R.uniform(-0.015, 0.015), 0.40, h - 0.012), (x + R.uniform(-0.012, 0.012), ay, z + h / 2), stone if k % 2 else stone2, rot=(0, 0, R.uniform(-0.05, 0.05)), bevel=0.022, pri=1.1)
            z += h
        box((0.56, 0.54, 0.13), (x, ay, 0.02), stone2, bevel=0.02)
        box((0.52, 0.50, 0.12), (x, ay, z + 0.05), stone2, bevel=0.02)
        for zz in (0.6, 1.2):
            box((0.026, 0.012, 0.34), (x, ay - 0.198, zz), rune, bevel=0, pri=1.3)
            for q in (-0.06, 0.06):
                box((0.018, 0.012, 0.10), (x + q, ay - 0.198, zz + q), rune, rot=(0, q * 9, 0), bevel=0, pri=1.2)
    top = 2.12
    n = 13
    for k in range(n):
        a = PI * (k + 0.5) / n
        if k in (4, 5, 6):
            continue
        r = 0.98
        box((0.225, 0.38, 0.36), (r * math.cos(a), ay, top + 0.10 + r * 0.98 * math.sin(a)), stone if k % 2 else stone2, rot=(0, -a + PI / 2, 0), bevel=0.02, pri=1.1)
    # As pedras do arco e outras, a flutuar (cada uma é uma peça).
    for k, (x, y, z, r) in enumerate(((-0.62, 0.55, 1.95, 0.13), (0.66, 0.75, 2.12, 0.15), (0.10, 2.3, 3.02, 0.20), (-0.72, 0.35, 1.05, 0.10), (0.42, 1.7, 2.62, 0.13), (-0.34, 1.9, 2.70, 0.16))):
        g = pivot("pedra_%d" % k, (x, y, z), gira=True)
        rocha((x, y, z), r, stone2 if k % 2 else stone, (1.1, 0.9, 1.15), group=g, pri=1.5, seg=12)
        for j in range(4):
            t = Vector((R.uniform(-1, 1), R.uniform(-1, 0.4), R.uniform(-0.6, 1))).normalized()
            cristal(Vector((x, y, z)) + t * r * 0.72, r * R.uniform(0.7, 1.3), r * 0.22, t, gem, group=g, pri=1.4)
    # Os três estilhaços que lhe obedecem à mão.
    for k in range(3):
        g = pivot("estilhaco_%d" % k, (3.2, 0.4 * k, 1.0), gira=True)
        cristal((3.2, 0.4 * k, 0.93), 0.17, 0.036, (0, 0, 1), gem, group=g, pri=1.8)
    # Os cristais que rebentam do chão, ao pé das colunas.
    for (x, y, n, s_) in ((-1.02, 1.55, 9, 1.0), (1.02, 1.45, 10, 1.1), (-0.72, 3.4, 7, 1.3), (0.85, 3.7, 8, 1.4), (-1.55, 0.2, 6, 0.8), (1.60, -0.1, 6, 0.8)):
        for k in range(n):
            a = R.random() * math.tau
            d = R.uniform(0.0, 0.24) * s_
            tip = (0.75 * d / 0.24 * math.cos(a) * R.uniform(0.5, 1), 0.75 * d / 0.24 * math.sin(a) * 0.7 - 0.12, 1.0)
            cristal((x + d * math.cos(a), y + d * math.sin(a), ground(x, y) - 0.03), R.uniform(0.28, 0.62) * s_ * (1.25 - d * 2.4 / s_), R.uniform(0.045, 0.085) * s_, tip, gem if k % 3 else gem_d, pri=1.2)
    # Correntes partidas, pilares caídos e um altar com as velas negras.
    for (x, z0, z1) in ((-0.62, 2.72, 2.05), (0.70, 2.62, 1.92)):
        corrente((x, ay - 0.05, z0), (x + 0.02, ay - 0.05, z1), 0.026, iron)
    for (x, y, yaw, ln) in ((-1.7, 4.6, 0.4, 1.5), (1.9, 5.3, -0.5, 1.7)):
        at = place((x, y, ground(x, y) + 0.20), (0, PI / 2 + 0.12, yaw))
        lathe([(0.0, -ln / 2), (0.24, -ln / 2), (0.24, -ln / 2 + 0.05)] + [(0.215 + 0.012 * (i % 2), -ln / 2 + 0.06 + i * (ln - 0.12) / 12) for i in range(13)] + [(0.24, ln / 2 - 0.05), (0.24, ln / 2), (0.0, ln / 2)], (0, 0, 0), stone2, 18, smooth=20, at=at)
    for (x, y, h) in ((-2.6, 7.5, 2.6), (2.9, 8.2, 3.2), (-1.2, 9.6, 2.0), (1.3, 10.2, 2.4)):
        lathe([(0.34, -0.2), (0.34, 0.1), (0.27, 0.16)] + [(0.25 + 0.012 * (i % 2), 0.2 + i * (h - 0.2) / 14) for i in range(15)] + [(0.10, h + 0.12), (0.0, h)], (x, y, ground(x, y)), stone, 14, smooth=20, pri=0.7)
    for k in range(44):
        a, d = R.random() * math.tau, R.uniform(1.5, 5.5)
        x, y = d * math.cos(a), d * math.sin(a) * 1.2 + 0.6
        rocha((x, y, ground(x, y)), R.uniform(0.03, 0.14), stone if k % 2 else stone2, seg=9, pri=0.8)
    # Dois braseiros de chama roxa (a chama é do jogo).
    for s_ in (-1, 1):
        x, y = s_ * 0.66, 0.98
        for k in range(3):
            a = 0.5 + k * math.tau / 3
            tube([(x + 0.15 * math.cos(a), y + 0.15 * math.sin(a), 0.0 - 0.05), (x + 0.03 * math.cos(a), y + 0.03 * math.sin(a), 0.38), (x + 0.10 * math.cos(a), y + 0.10 * math.sin(a), 0.72)], 0.013, iron, seg=6)
        lathe([(0.0, 0.66), (0.08, 0.67), (0.15, 0.74), (0.17, 0.80), (0.155, 0.80), (0.13, 0.75), (0.0, 0.72)], (x, y, 0), gold, 26, pri=1.2)
        lathe([(0.0, 0.765), (0.13, 0.765)], (x, y, 0), rune, 20, pri=1.2)


# ================================================================================================
# FAÍSCA: o telhado, de noite, com as bobinas e a trovoada
# ================================================================================================
@scene(7, 0.92)
def telhado():
    sky("#2c3a6e", "#4a2f5a", 0.60)
    lamp((-2.6, -3.0, 4.2), "#a9c2ff", 420, 1.4, to=(0, 0.8, 0.8))
    lamp((-0.80, 0.95, 1.95), "#7fd8ff", 26, 0.16)
    lamp((0.80, 0.95, 1.95), "#7fd8ff", 26, 0.16)
    lamp((0.15, 3.1, 1.35), "#ff4fa8", 46, 0.30)
    lamp((-1.3, 3.0, 0.5), "#ffb45a", 20, 0.2)
    tar = mat("tela", "#4a5268", "#363d50", rough=0.55, noise=4, tint=0.10, bump=0.35, bump_scale=60, spots=("#667191", 2.0, 0.36), grime=0.6)
    wet = mat("poca", "#2f3b5c", "#26304c", rough=0.04, metal=0.2)
    wall = mat("murete", "#7d7f94", "#5f6177", rough=0.8, noise=5, tint=0.10, bump=0.3, bump_scale=30, edge=0.4, grime=0.8)
    brick = mat("tijolo_telhado", "#8a4d4f", "#653639", rough=0.85, noise=8, tint=0.18, edge=0.3, grime=0.8)
    iron = ferro()
    steel = aco()
    copper = mat("cobre_bobina", "#e08a52", "#a85a2e", rough=0.25, metal=0.95, noise=6, edge=0.3)
    cer = mat("ceramica", "#e9dfcf", "#cbbda4", rough=0.25, noise=6, grime=0.6)
    yellow = tinta("amarelo_raio", "#ffd23a", "#eeb016", edge_color="#5d5f66", grime=0.5)
    black = tinta("preto_raio", "#2b2f3a", "#1f222b", edge_color="#8f97a6", grime=0.4)
    zinc = aco("zinco", "#9aa6b8", rough=0.42, metal=0.8)
    neon_p = mat("neon_rosa", "#ff8ac8", "#ff4fa8", emit=6.0, tint=0.0)
    neon_y = mat("neon_amarelo", "#ffe98a", "#ffd23a", emit=6.0, tint=0.0)
    spark = mat("faisca_luz", "#c4f0ff", "#7fd8ff", emit=6.0, tint=0.0)
    # O chão: telas alcatroadas com poças de chuva.
    box((8, 12.6, 0.03), (0, 0.6, -0.05), black, bevel=0, pri=0.2)
    for i in range(-3, 4):
        for j in range(-7, 5):
            box((0.93, 0.93, 0.03), (i * 0.945 + 0.2, j * 0.945 + 0.1, -0.016 + R.uniform(-0.002, 0.002)), tar, bevel=0.010, seg=1, pri=1.05)
    for (x, y, sx, sy) in ((0.62, -0.95, 0.55, 0.30), (-0.70, -0.30, 0.34, 0.46), (0.25, 1.25, 0.60, 0.24), (-0.2, -2.2, 0.7, 0.36)):
        pts = [((0.8 + 0.22 * math.sin(3 * a + x * 9) + 0.10 * math.sin(5 * a + y * 7)) * sx * math.cos(a), (0.8 + 0.22 * math.sin(3 * a + x * 9) + 0.10 * math.sin(5 * a + y * 7)) * sy * math.sin(a)) for a in [math.tau * k / 40 for k in range(40)]]
        prism(pts, 0.004, (x, y, 0.001), wet, bevel=0, pri=1.4)
    # O murete do telhado.
    py = 3.6
    box((7.2, 0.26, 0.62), (0, py, 0.30), wall, bevel=0.015, pri=0.9)
    for k in range(9):
        box((0.80, 0.36, 0.075), (-3.25 + k * 0.81, py, 0.645), wall, bevel=0.016)
    # A cidade, com as janelas acesas.
    tones = [mat("predio" + c, c, rough=0.9, tint=0.10, noise=2) for c in ("#3a4370", "#2e3560", "#4a3f74", "#323a5e")]
    lit = [mat("janela" + c, c, emit=2.6, tint=0.25) for c in ("#ffd98a", "#8fe0ff", "#ffb3d8")]
    rows = [(7.0, 11, 1.5, 2.9), (9.5, 12, 2.4, 4.2), (13.0, 13, 3.4, 5.6)]
    for (y, n, h0, h1) in rows:
        span_ = 4.6 + y * 0.42
        for k in range(n):
            x = -span_ / 2 + span_ * (k + 0.5) / n + R.uniform(-0.1, 0.1)
            w, h = span_ / n * R.uniform(0.78, 1.05), R.uniform(h0, h1)
            box((w, 0.9, h + 3), (x, y, h / 2 - 1.5), tones[k % 4], bevel=0.02, seg=1, pri=0.6)
            c = R.randrange(3)
            cols, lines = max(2, int(w / 0.16)), int(h / 0.24)
            for i in range(cols):
                for j in range(lines):
                    if R.random() < 0.42:
                        box((0.075, 0.02, 0.11), (x - w / 2 + (i + 0.5) * w / cols, y - 0.455, 0.35 + j * 0.24), lit[c if R.random() < 0.8 else 0], bevel=0, pri=0.6)
            if R.random() < 0.5:
                tube([(x, y, h), (x, y, h + R.uniform(0.3, 0.8))], 0.018, iron, seg=5, steps=1, pri=0.5)
    # As duas bobinas de Tesla.
    for s_ in (-1, 1):
        x, y = s_ * 0.80, 0.98
        lathe([(0.0, 0.0), (0.25, 0.0), (0.25, 0.05), (0.22, 0.09), (0.0, 0.09)], (x, y, 0), black, 30, pri=1.2)
        torus(0.225, 0.014, (x, y, 0.095), yellow, seg=30, side=6, pri=1.2)
        lathe([(0.0, 0.09), (0.085, 0.09), (0.085, 1.42), (0.0, 1.42)], (x, y, 0), copper, 24, pri=1.1)
        turns = 40
        pts = [(x + 0.092 * math.cos(math.tau * t / 12), y + 0.092 * math.sin(math.tau * t / 12), 0.20 + 1.16 * t / (turns * 12)) for t in range(turns * 12 + 1)]
        tube(pts, 0.0105, copper, seg=5, steps=1, pri=0.9)
        for k in range(5):          # o primário, em espiral larga
            torus(0.125 + 0.020 * k, 0.009, (x, y, 0.13 + 0.012 * k), copper, seg=24, side=6)
        for z in (0.17, 1.38):
            lathe([(0.0, 0.0), (0.105, 0.0), (0.115, 0.012), (0.105, 0.05), (0.0, 0.05)], (x, y, z), cer, 26, pri=1.1)
        for k in range(12):          # o toro, às fatias para caber na imagem
            a0, a1 = math.tau * k / 12, math.tau * (k + 1) / 12
            tube([(x + 0.165 * math.cos(a0 + (a1 - a0) * i / 4), y + 0.165 * math.sin(a0 + (a1 - a0) * i / 4), 1.53) for i in range(5)], 0.075, zinc, seg=16, steps=1, caps=False, pri=1.3)
        lathe([(0.0, 1.50), (0.12, 1.50), (0.12, 1.56), (0.0, 1.56)], (x, y, 0), zinc, 22)
        tube([(x, y, 1.55), (x, y, 1.76)], 0.012, steel, seg=8, steps=1, pri=1.2)
        ball(0.034, (x, y, 1.78), spark, seg=14, pri=1.4)
    # O para-raios grande, o depósito de água, chaminés e tubos.
    for s_ in (-1, 1):
        for z in range(6):
            w0, w1 = 0.30 - 0.036 * z, 0.30 - 0.036 * (z + 1)
            y = 2.75
            cx = 0.0
            tube([(cx + s_ * w0, y, 0.45 * z), (cx + s_ * w1, y, 0.45 * (z + 1))], 0.018, steel, seg=6, steps=1)
            tube([(cx + s_ * w0, y, 0.45 * z), (cx - s_ * w1, y, 0.45 * (z + 1))], 0.010, steel, seg=5, steps=1)
    tube([(0, 2.75, 2.65), (0, 2.75, 3.3)], 0.020, copper, seg=8, steps=1, r_end=0.006)
    ball(0.045, (0, 2.75, 2.70), copper, seg=14)
    dx, dy = -1.55, 4.9
    lathe([(0.0, 1.55), (0.62, 1.55), (0.64, 1.60), (0.64, 2.75), (0.60, 2.78), (0.0, 3.22)], (dx, dy, 0), madeira("aduela_dep", "#7a5a48", "#523a2e", grain="z", tint=0.15), 26, smooth=20, pri=0.8)
    for z in (1.75, 2.15, 2.55):
        torus(0.645, 0.016, (dx, dy, z), iron, seg=36, side=6)
    for k in range(4):
        a = 0.6 + k * PI / 2
        tube([(dx + 0.55 * math.cos(a), dy + 0.55 * math.sin(a), 1.56), (dx + 0.66 * math.cos(a), dy + 0.66 * math.sin(a), -0.2)], 0.035, iron, seg=6, steps=1)
    box((0.62, 0.50, 0.86), (1.32, 3.05, 0.43), brick, bevel=0.015, pri=0.9)
    box((0.70, 0.58, 0.07), (1.32, 3.05, 0.89), wall, bevel=0.012)
    for q in (-0.15, 0.15):
        lathe([(0.075, 0.0), (0.085, 0.02), (0.075, 0.28), (0.09, 0.30), (0.07, 0.30), (0.06, 0.02)], (1.32 + q, 3.05, 0.92), cer, 18)
    tube([(-1.5, 2.3, 0.12), (-1.05, 2.3, 0.12), (-1.05, 2.95, 0.12), (-0.55, 2.95, 0.12), (-0.55, 3.42, 0.12)], 0.045, zinc, seg=10, steps=3)
    # O anúncio de néon: um raio.
    nx, ny, nz = 0.62, 3.35, 1.42
    for (x, z) in ((nx - 0.28, 0), (nx + 0.28, 0)):
        tube([(x, ny + 0.10, 0.62), (x, ny + 0.10, 1.95)], 0.020, iron, seg=6, steps=1)
    box((0.78, 0.05, 0.84), (nx, ny + 0.06, nz), black, bevel=0.03, seg=3, pri=1.0)
    bolt = [(0.08, 0.32), (-0.18, -0.02), (-0.02, -0.02), (-0.09, -0.32), (0.18, 0.06), (0.02, 0.06), (0.08, 0.32)]
    for a, b in zip(bolt, bolt[1:]):
        tube([(nx + a[0], ny + 0.02, nz + a[1]), (nx + b[0], ny + 0.02, nz + b[1])], 0.017, neon_y, seg=8, steps=1, pri=1.4)
    for (x0, z0, x1, z1) in ((-0.34, 0.37, 0.34, 0.37), (0.34, 0.37, 0.34, -0.37), (0.34, -0.37, -0.34, -0.37), (-0.34, -0.37, -0.34, 0.37)):
        tube([(nx + x0, ny + 0.02, nz + z0), (nx + x1, ny + 0.02, nz + z1)], 0.012, neon_p, seg=8, steps=1, pri=1.2)
    # Cabos no chão, uma caixa de fusíveis e um caixote.
    for s_ in (-1, 1):
        tube([(s_ * 0.80, 0.72, 0.03), (s_ * 0.55, 0.55, 0.02), (s_ * 0.62, 1.55, 0.02), (s_ * 0.22, 1.95, 0.02), (s_ * 0.24, 2.6, 0.02)], 0.018, black, seg=7, steps=5)
    at = place((-0.62, 2.55, 0.0), (0, 0, 0.25))
    box((0.42, 0.24, 0.62), (0, 0, 0.31), yellow, bevel=0.018, at=at, pri=1.1)
    box((0.34, 0.012, 0.50), (0, -0.125, 0.33), black, bevel=0.008, at=at, pri=1.1)
    prism([(0.03, 0.10), (-0.05, -0.01), (0.0, -0.01), (-0.03, -0.10), (0.05, 0.02), (0.0, 0.02)], 0.012, (0, -0.134, 0.38), yellow, rot=(PI / 2, 0, 0), bevel=0, at=at, pri=1.3)
    for k in range(3):
        ball(0.018, (-0.09 + 0.09 * k, -0.134, 0.15), [spark, neon_y, neon_p][k], seg=10, at=at, pri=1.3)


# ================================================================================================
# BATIDA: a enfermaria, com um robozinho na cama e o monitor do coração
# ================================================================================================
@scene(8, 0.92)
def enfermaria():
    sky("#dff0ff", "#fff0e4", 0.75)
    lamp((-0.62, 4.6, 2.6), "#fff4dc", 420, 1.3, to=(0.1, 0.4, 0.4))
    lamp((-1.2, -4.2, 3.4), "#ffffff", 330, 2.2, to=(0, 0.8, 0.9))
    lamp((0.3, 1.6, 3.2), "#eaf6ff", 90, 1.4, to=(0.2, 1.4, 0.0))
    tile_a = mat("mosaico_a", "#f3f6f5", "#e2eae8", rough=0.22, noise=3, tint=0.04, grime=0.4)
    tile_b = mat("mosaico_b", "#a8dcd4", "#8fccc3", rough=0.22, noise=3, tint=0.05, grime=0.4)
    grout = mat("rejunte", "#c5cfce", rough=0.9)
    wall = tinta("parede_enf", "#f2f1ea", "#e7e5dc", rough=0.75, edge=0.1, grime=0.4)
    mint = tinta("menta", "#7fd0c4", "#69bdb0", edge_color="#f4fffc", grime=0.4)
    coral = tinta("coral", "#ff7a6a", "#ef5f50", edge_color="#fff0ec", grime=0.4)
    white = tinta("branco_enf", "#fbfaf6", "#ecebe5", edge_color="#a9b4b8", grime=0.5)
    wood = madeira("faia", "#e0b884", "#c0915c", grain="x", tint=0.08)
    steel = aco("cromado", "#c9d2da", rough=0.20)
    iron = ferro("cinza_enf", "#5d6672")
    sheet_m = mat("lencol", "#f7f4ee", "#e8e3da", rough=0.95, noise=5, bump=0.15, bump_scale=60, sheen=0.4, grime=0.4)
    blanket = mat("manta", "#8fc8ee", "#6fb0dc", rough=0.95, noise=24, bump=0.4, bump_scale=130, sheen=0.5, grime=0.4)
    dark = mat("ecra_enf", "#12313a", "#0d2730", rough=0.15)
    glass = mat("vidro_enf", "#cfeef8", "#a9dcee", rough=0.05, tint=0.1)
    green, green2 = mat("folha_enf", "#5fae5a", "#3f8a44", rough=0.45, noise=6, tint=0.2), mat("folha_enf2", "#8cc86a", "#5fa64e", rough=0.45, noise=6, tint=0.2)
    lampm = mat("luz_enf", "#ffffff", "#fff4dc", emit=5.0, tint=0.0)
    # O chão em xadrez e as paredes com a faixa.
    box((6, 12.4, 0.03), (0, 0.7, -0.045), grout, bevel=0, pri=0.2)
    for i in range(-6, 7):
        for j in range(-12, 9):
            if j * 0.42 + 0.2 < 3.6:
                box((0.412, 0.412, 0.03), (i * 0.42, j * 0.42 + 0.1, -0.016), tile_b if (i + j) % 2 else tile_a, bevel=0.006, seg=1, pri=1.05)
    wy = 3.55
    box((5.0, 0.12, 1.12), (0, wy, 0.56), mint, bevel=0, pri=0.8)
    for k in range(-9, 10):
        box((0.012, 0.02, 1.02), (k * 0.26, wy - 0.062, 0.62), wall, bevel=0, pri=0.6)
    box((5.0, 0.16, 0.05), (0, wy - 0.02, 1.13), white, bevel=0.012)
    box((5.0, 0.15, 0.14), (0, wy - 0.02, 0.07), white, bevel=0.012)
    # A janela grande, à esquerda, com o céu de verdade lá fora.
    x0, x1, z0, z1 = -1.36, 0.12, 1.45, 2.75
    for (sx, sz, x, z) in ((1.6, 2.6, -2.16, 2.4), (2.6, 2.6, 1.42, 2.4), (1.48, 0.35, -0.62, 1.275), (1.48, 0.95, -0.62, 3.225)):
        box((sx, 0.12, sz), (x, wy, z), wall, bevel=0, pri=0.8)
    for x in (x0, (x0 + x1) / 2, x1):
        box((0.055, 0.156, z1 - z0), (x, wy - 0.02, (z0 + z1) / 2), white, bevel=0.010, pri=1.0)
    for z in (z0, (z0 + z1) / 2 + 0.12, z1):
        box((x1 - x0 + 0.05, 0.15, 0.055), ((x0 + x1) / 2, wy - 0.02, z), white, bevel=0.010, pri=1.0)
    box((x1 - x0 + 0.24, 0.30, 0.045), ((x0 + x1) / 2, wy - 0.14, z0 - 0.045), wood, bevel=0.010, pri=1.1)
    for s_, (a, b) in ((-1, (x0 - 0.26, x0 + 0.16)), (1, (x1 - 0.14, x1 + 0.26))):          # as cortinas
        sheet(lambda u, v, a=a, b=b: (a + (b - a) * u, wy - 0.17 + 0.030 * math.sin(u * 26), 2.92 - 1.62 * v), 40, 6, sheet_m, sway=0.35, pri=0.8)
    cyl(0.014, 2.1, ((x0 + x1) / 2, wy - 0.17, 2.94), wood, rot=(0, PI / 2, 0), seg=10)
    # Lá fora: um jardim.
    box((9, 6, 0.04), (0, 7.4, 0.35), mat("relvado_enf", "#8fc06a", "#74a854", rough=0.95, noise=3), bevel=0, pri=0.4)
    for k in range(9):
        x, y = -2.6 + k * 0.5 + R.uniform(-0.1, 0.1), R.uniform(6.4, 8.6)
        tube([(x, y, 0.3), (x, y, 1.3)], 0.06, wood, seg=6, steps=1, pri=0.4)
        for q in range(4):
            ball(R.uniform(0.30, 0.46), (x + R.uniform(-0.25, 0.25), y + R.uniform(-0.2, 0.2), 1.45 + R.uniform(0, 0.6)), green2 if q % 2 else green, seg=24, rough=0.16, pri=0.4)
    # Na soleira: flores num copo e um cato.
    vaso((-0.98, wy - 0.17, z0 - 0.02), 0.075, 0.13, coral)
    for k in range(9):
        folha((-0.98, wy - 0.17, z0 + 0.10), k * math.tau / 9 + 0.2, R.uniform(0.16, 0.26), 0.05, green if k % 2 else green2, rise=1.5, droop=0.9, nv=6)
    lathe([(0.0, 0.0), (0.045, 0.0), (0.05, 0.01), (0.055, 0.13), (0.048, 0.13), (0.04, 0.015), (0.0, 0.012)], (-0.24, wy - 0.17, z0 - 0.02), glass, 20)
    for k in range(5):
        a = k * math.tau / 5
        tip = (-0.24 + 0.09 * math.cos(a), wy - 0.17 + 0.06 * math.sin(a), z0 + 0.25 + 0.03 * (k % 3))
        tube([(-0.24, wy - 0.17, z0), tip], 0.005, green, seg=5, steps=1)
        for q in range(6):
            b = q * math.tau / 6
            ball(0.022, (tip[0] + 0.026 * math.cos(b), tip[1] - 0.008, tip[2] + 0.026 * math.sin(b)), [coral, white, mat("flor_amar", "#ffd65a", "#ffbe2a", rough=0.7)][k % 3], scale=(1, 0.5, 1), seg=8, pri=1.1)
        ball(0.016, (tip[0], tip[1] - 0.018, tip[2]), mat("miolo", "#ffb02a", "#e8901a", rough=0.8), seg=8, pri=1.1)
    # O armário dos remédios, à direita, com a cruz, e um quadro.
    ax, az = 0.92, 2.02
    box((0.86, 0.26, 0.92), (ax, wy - 0.17, az), white, bevel=0.018, pri=1.0)
    for s_ in (-1, 1):
        box((0.39, 0.02, 0.84), (ax + s_ * 0.205, wy - 0.31, az), mint, bevel=0.010, pri=1.1)
        cyl(0.014, 0.10, (ax + s_ * 0.035, wy - 0.335, az), steel, seg=10)
    prism([(-0.12, -0.0375), (-0.0375, -0.0375), (-0.0375, -0.12), (0.0375, -0.12), (0.0375, -0.0375), (0.12, -0.0375), (0.12, 0.0375), (0.0375, 0.0375), (0.0375, 0.12), (-0.0375, 0.12), (-0.0375, 0.0375), (-0.12, 0.0375)], 0.018, (ax, wy - 0.325, az + 0.16), coral, rot=(PI / 2, 0, 0), bevel=0.004, pri=1.4)
    for k in range(6):
        x = 0.58 + k * 0.135
        h = R.uniform(0.10, 0.19)
        lathe([(0.0, 0.0), (0.042, 0.0), (0.046, 0.01), (0.046, h * 0.75), (0.026, h * 0.9), (0.026, h), (0.0, h)], (x, wy - 0.16, az + 0.465), [coral, glass, white, mint, glass, wood][k], 16)
    # A cama, à direita, com a manta, e o doente sentado nela.
    bx, by = 0.86, 1.15
    mark = len(K.PARTS)
    for sx in (-0.31, 0.31):
        for y in (0.42, 1.95):
            tube([(bx + sx, y, 0.06), (bx + sx, y, 0.50)], 0.022, steel, seg=10, steps=1)
            cyl(0.045, 0.03, (bx + sx, y, 0.045), iron, rot=(0, PI / 2, 0), seg=18)
    box((0.72, 1.72, 0.07), (bx, by + 0.03, 0.46), white, bevel=0.02, pri=1.1)
    box((0.68, 1.66, 0.13), (bx, by + 0.03, 0.555), sheet_m, bevel=0.05, seg=4, pri=1.2)
    def manta(u, v):
        x = bx - 0.43 + 0.86 * u
        side = max(0.0, abs(x - bx) - 0.33) / 0.10
        return (x - 0.055 * math.copysign(min(1, side), x - bx) * 0.6, 0.62 + 0.92 * v + 0.01 * math.sin(u * 14), 0.632 - 0.26 * min(1.0, side) ** 1.4 + 0.008 * math.sin(v * 9 + u * 5))
    sheet(manta, 28, 14, blanket, thick=0.012, pri=1.3)
    box((0.50, 0.30, 0.13), (bx, 1.80, 0.68), sheet_m, rot=(0.35, 0, 0), bevel=0.055, seg=4, pri=1.1)
    for y, h in ((2.02, 1.02), (0.30, 0.62)):
        tube([(bx - 0.34, y, 0.06), (bx - 0.34, y, h - 0.05), (bx - 0.29, y, h), (bx + 0.29, y, h), (bx + 0.34, y, h - 0.05), (bx + 0.34, y, 0.06)], 0.021, steel, seg=10, steps=4, pri=1.0)
    box((0.60, 0.022, 0.26), (bx, 0.30, 0.42), mint, bevel=0.012, pri=1.2)
    prism([(0.075 * (16 * math.sin(t) ** 3) / 16, 0.075 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 16) for t in [math.tau * k / 40 for k in range(40)]], 0.014, (bx, 0.285, 0.42), coral, rot=(PI / 2, 0, 0), bevel=0.003, pri=1.4)
    # O doente: um robozinho amarelo com uma ligadura (corpo e cabeça são peças à parte).
    dx, dy, dz = 0.655, 0.45, 0.625
    yel = tinta("doente", "#ffd05a", "#f2b52c", edge_color="#fff4d0", grime=0.5)
    g = pivot("doente", (dx, dy, dz))
    lathe([(0.0, 0.0), (0.085, 0.0), (0.105, 0.03), (0.110, 0.10), (0.085, 0.165), (0.04, 0.185), (0.0, 0.185)], (dx, dy, dz), yel, 26, group=g, pri=1.6)
    box((0.09, 0.02, 0.055), (dx, dy - 0.102, dz + 0.085), white, bevel=0.010, group=g, pri=1.6)
    box((0.022, 0.012, 0.007), (dx, dy - 0.115, dz + 0.085), coral, bevel=0, group=g, pri=1.6)
    for s_ in (-1, 1):
        tube([(dx + s_ * 0.105, dy, dz + 0.13), (dx + s_ * 0.150, dy - 0.03, dz + 0.08), (dx + s_ * 0.125, dy - 0.085, dz + 0.03)], 0.019, iron, seg=8, group=g, pri=1.4)
        ball(0.029, (dx + s_ * 0.123, dy - 0.095, dz + 0.026), yel, seg=14, group=g, pri=1.5)
        tube([(dx + s_ * 0.055, dy - 0.05, dz + 0.02), (dx + s_ * 0.062, dy - 0.15, dz + 0.022), (dx + s_ * 0.062, dy - 0.185, dz - 0.05)], 0.022, iron, seg=8, group=g, pri=1.4)
        ball(0.040, (dx + s_ * 0.062, dy - 0.20, dz - 0.085), yel, scale=(0.9, 1.25, 0.8), seg=14, group=g, pri=1.5)
    g = pivot("doente_cabeca", (dx, dy, dz + 0.19))
    hz = dz + 0.30
    ball(0.125, (dx, dy, hz), yel, scale=(1.08, 0.98, 0.90), seg=30, group=g, pri=1.8)
    ball(0.112, (dx, dy - 0.022, hz - 0.004), dark, scale=(0.98, 1.0, 0.70), seg=26, group=g, pri=1.7)
    for s_ in (-1, 1):
        ball(0.017, (dx + s_ * 0.042, dy - 0.127, hz + 0.006), mat("olho_doente", "#8ffcff", "#6af0ff", emit=5.0, tint=0.0), scale=(1, 0.45, 1.35), seg=14, group=g, pri=1.8)
        cyl(0.036, 0.03, (dx + s_ * 0.135, dy, hz), coral, rot=(0, PI / 2, 0), seg=18, group=g, pri=1.5)
    tube([(dx + 0.022 * math.cos(t), dy - 0.131, hz - 0.038 + 0.012 * math.sin(t)) for t in [PI + PI * k / 6 for k in range(7)]], 0.004, mat("olho_doente", "#8ffcff"), seg=5, steps=1, group=g, pri=1.7)
    tube([(dx, dy, hz + 0.11), (dx + 0.01, dy, hz + 0.17)], 0.006, iron, seg=6, steps=1, group=g)
    ball(0.018, (dx + 0.01, dy, hz + 0.18), coral, seg=10, group=g, pri=1.4)
    for (sx, sz, rz) in ((0.085, 0.030, 0.6), (0.085, 0.030, -0.6)):
        box((sx, 0.012, sz), (dx - 0.055, dy - 0.080, hz + 0.082), sheet_m, rot=(-0.75, 0, rz), bevel=0.004, seg=1, group=g, pri=1.6)
    # A cama chega-se à frente, para o doente ficar ao alcance da mão dela.
    near = Vector((-0.06, -0.27, 0))
    for part in K.PARTS[mark:]:
        part[0].data.transform(Matrix.Translation(near))
    for name in ('doente', 'doente_cabeca'):
        pivot(name, K.PIVOTS[name] + near)
    dx, dy, bx = dx + near.x, dy + near.y, bx + near.x
    # O monitor do coração, à esquerda, num suporte com rodas (o traço é do jogo).
    qx, qy = -0.58, 0.42
    for k in range(5):
        a = 0.3 + k * math.tau / 5
        tube([(qx, qy, 0.085), (qx + 0.20 * math.cos(a), qy + 0.20 * math.sin(a), 0.055)], 0.014, steel, seg=8, steps=1)
        cyl(0.028, 0.02, (qx + 0.20 * math.cos(a), qy + 0.20 * math.sin(a), 0.028), iron, rot=(PI / 2, 0, a), seg=14)
    tube([(qx, qy, 0.07), (qx, qy, 1.12)], 0.018, steel, seg=12, steps=1, pri=1.1)
    box((0.22, 0.16, 0.10), (qx, qy, 0.80), white, bevel=0.018, pri=1.2)
    for k in range(3):
        cyl(0.012, 0.010, (qx - 0.06 + 0.06 * k, qy - 0.084, 0.80), [coral, mint, iron][k], rot=(PI / 2, 0, 0), seg=12, pri=1.3)
    scr = place((qx + 0.02, qy - 0.02, 1.30), (0, 0, 0.16))
    box((0.46, 0.09, 0.36), (0, 0, 0), white, bevel=0.030, seg=4, at=scr, pri=1.5)
    box((0.385, 0.012, 0.275), (0, -0.045, 0.012), dark, bevel=0.010, at=scr, pri=1.6)
    for k in range(4):
        cyl(0.010, 0.010, (-0.10 + 0.045 * k, -0.048, -0.153), [coral, mint, iron, iron][k], rot=(PI / 2, 0, 0), seg=10, at=scr, pri=1.4)
    tube([(-0.12, 0, 0.18), (-0.11, 0, 0.215), (0.11, 0, 0.215), (0.12, 0, 0.18)], 0.010, steel, seg=8, at=scr)
    tube([(qx + 0.10, qy - 0.05, 0.82), (qx + 0.25, qy - 0.02, 0.35), (0.10, 0.75, 0.20), (0.42, 0.62, 0.45), (dx - 0.10, dy, dz + 0.10)], 0.007, coral, seg=6, steps=8, pri=0.9)
    # O suporte do soro, o biombo, a balança e o balão (peça à parte).
    sx_, sy_ = 0.40, 1.95
    tube([(sx_, sy_, 0.05), (sx_, sy_, 1.86)], 0.013, steel, seg=10, steps=1)
    for k in range(4):
        a = 0.4 + k * PI / 2
        tube([(sx_, sy_, 0.06), (sx_ + 0.18 * math.cos(a), sy_ + 0.18 * math.sin(a), 0.03)], 0.011, steel, seg=6, steps=1)
    for s_ in (-1, 1):
        tube([(sx_, sy_, 1.84), (sx_ + s_ * 0.10, sy_, 1.86), (sx_ + s_ * 0.12, sy_, 1.80)], 0.007, steel, seg=6, steps=4)
    prism([(-0.055, -0.11), (0.055, -0.11), (0.065, 0.09), (0.045, 0.12), (-0.045, 0.12), (-0.065, 0.09)], 0.045, (sx_ - 0.12, sy_ - 0.01, 1.67), glass, rot=(PI / 2, 0, 0), bevel=0.018, pri=1.2)
    box((0.085, 0.008, 0.07), (sx_ - 0.12, sy_ - 0.036, 1.67), coral, bevel=0.002, seg=1, pri=1.3)
    tube([(sx_ - 0.12, sy_, 1.56), (sx_ - 0.10, sy_ - 0.05, 1.2), (sx_ + 0.12, sy_ - 0.2, 0.9), (bx - 0.2, 1.4, 0.70)], 0.005, glass, seg=5, steps=8)
    g = group = pivot("balao", (0.98, 1.98, 1.02))
    tube([(0.98, 1.98, 1.02), (1.0, 1.98, 1.4), (0.96, 1.97, 1.72)], 0.004, white, seg=5, steps=6, group=g, pri=0.8)
    # O balão em coração, às camadas: cheio no meio e a fechar para a frente e para trás.
    bm = bmesh.new()
    n, layers = 56, 12
    rings = []
    for i in range(layers + 1):
        q = -0.985 + 1.97 * i / layers
        k = (1.0 - q * q) ** 0.42
        rings.append([bm.verts.new((0.96 + 0.21 * k * math.sin(t) ** 3, 1.96 + 0.095 * q, 1.92 + 0.21 * k * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 16)) for t in [math.tau * j / n for j in range(n)]])
    for r0, r1 in zip(rings, rings[1:]):
        for j in range(n):
            bm.faces.new((r0[j], r0[(j + 1) % n], r1[(j + 1) % n], r1[j]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    K.from_bm(bm, mat("balao", "#ff5f7a", "#f2405f", rough=0.12, tint=0.0), group, 1.5, 0.0, None, 180)
    # Um candeeiro redondo no teto, um banco e uma caixa de primeiros socorros.
    tube([(-0.15, 1.9, 3.6), (-0.15, 1.9, 2.98)], 0.010, steel, seg=6, steps=1)
    lathe([(0.0, 0.0), (0.24, 0.0), (0.25, 0.02), (0.22, 0.06), (0.05, 0.10), (0.0, 0.10)], (-0.15, 1.9, 2.90), white, 34, pri=1.0)
    lathe([(0.0, -0.004), (0.21, -0.004)], (-0.15, 1.9, 2.90), lampm, 30, pri=1.0)
    lathe([(0.0, 0.0), (0.17, 0.0), (0.18, 0.02), (0.18, 0.06), (0.16, 0.08), (0.0, 0.085)], (-0.80, 1.72, 0.50), coral, 30, pri=1.1)
    tube([(-0.80, 1.72, 0.05), (-0.80, 1.72, 0.51)], 0.022, steel, seg=10, steps=1)
    lathe([(0.0, 0.0), (0.17, 0.0), (0.16, 0.025), (0.0, 0.05)], (-0.80, 1.72, 0.0), steel, 28)
    at = place((-0.80, 1.72, 0.585 + 0.085), (0, 0, 0.3))
    box((0.30, 0.16, 0.17), (0, 0, 0), white, bevel=0.022, seg=3, at=at, pri=1.2)
    prism([(-0.045, -0.014), (-0.014, -0.014), (-0.014, -0.045), (0.014, -0.045), (0.014, -0.014), (0.045, -0.014), (0.045, 0.014), (0.014, 0.014), (0.014, 0.045), (-0.014, 0.045), (-0.014, 0.014), (-0.045, 0.014)], 0.008, (0, -0.082, 0), coral, rot=(PI / 2, 0, 0), bevel=0.002, at=at, pri=1.4)
    tube([(-0.06, 0, 0.085), (-0.05, 0, 0.115), (0.05, 0, 0.115), (0.06, 0, 0.085)], 0.008, iron, seg=8, at=at)
    # Ao espelho: o doente fica do lado da mão direita dela, a livre; na esquerda leva a ficha, que confere com o monitor.
    K.espelha()


# ================================================================================================
# HÉLIO (e o BIT DE ELITE e o MAGNUS IMPERADOR): o templo do sol, por cima das nuvens
# ================================================================================================
@scene(10, 1.05)
def templo():
    sky("#6aa6ea", "#ffcf96", 0.52)
    sun((-0.62, -0.30, 0.60), "#ffd28c", 2.7, 0.03)
    lamp((-1.4, -4.4, 3.8), "#fff2dc", 120, 2.0, to=(0, 0.8, 1.0))
    lamp((0.0, 3.6, 2.2), "#ffca5a", 60, 0.5)
    for s_ in (-1, 1):
        lamp((s_ * 0.70, 0.80, 1.25), "#ff9a3a", 9, 0.10)
    marble = mat("marmore", "#fbf6ec", "#e9dfcd", rough=0.16, noise=1.6, tint=0.04, spots=("#cdbfa8", 2.4, 0.30), edge=0.25, edge_color="#ffffff", grime=0.5)
    marble2 = mat("marmore_mel", "#ecd2a2", "#d9b67c", rough=0.16, noise=1.8, tint=0.06, spots=("#b98f52", 2.6, 0.30), edge=0.25, edge_color="#fff4dc", grime=0.5)
    blue = mat("lapis", "#2f58b8", "#234592", rough=0.14, noise=3, tint=0.06, spots=("#e0b25a", 6.0, 0.22), grime=0.4)
    gold = latao("ouro", "#ffc24a", c2="#d8901e", edge_color="#fff2c4", rough=0.20)
    gold2 = latao("ouro_velho_t", "#d99a34", c2="#a8691a", rough=0.32)
    glow = mat("sol_vivo", "#ffd76a", "#ffae2a", noise=2.2, emit=1.25, tint=0.0)
    ember = mat("brasa_t", "#ffc26a", "#ff8a2a", emit=3.5)
    cloth = mat("estandarte", "#f4a72c", "#df8a16", rough=0.85, noise=14, bump=0.25, bump_scale=90, sheen=0.5, grime=0.3)
    cloth2 = mat("estandarte_azul", "#2f58b8", "#24469a", rough=0.85, noise=14, bump=0.25, bump_scale=90, sheen=0.5, grime=0.3)
    cloud = mat("nuvem", "#ffffff", "#f6ecdf", rough=1.0, noise=2, tint=0.0)
    # O chão: lajes de mármore, com uma passadeira de lápis-lazúli e filetes de ouro.
    box((5.2, 9.7, 0.05), (0, -0.55, -0.075), gold2, bevel=0, pri=0.4)
    for i in range(-3, 4):
        for j in range(-9, 8):
            x, y = i * 0.60, j * 0.60 + 0.1
            if y > 3.9:
                continue
            if i == 0:
                continue
            box((0.592, 0.592, 0.05), (x + (0.03 if i > 0 else -0.03), y, -0.026), marble if (i + j) % 2 else marble2, bevel=0.007, seg=1, pri=1.1)
    for j in range(-9, 8):
        if j * 0.60 + 0.1 <= 3.9:
            box((0.55, 0.592, 0.05), (0, j * 0.60 + 0.1, -0.026), blue, bevel=0.007, seg=1, pri=1.2)
    for s_ in (-1, 1):
        box((0.030, 9.2, 0.05), (s_ * 0.302, -0.55, -0.024), gold, bevel=0.004, seg=1, pri=1.0)
    lathe([(0.0, 0.0015), (0.50, 0.0015), (0.505, 0.0)], (0, 0, 0.0015), marble, 56, pri=1.4)
    for (a, b) in ((0.475, 0.50), (0.20, 0.215)):
        lathe([(a, 0.003), (b, 0.003)], (0, 0, 0.0015), gold, 56, pri=1.4)
    for k in range(16):
        a = k * math.tau / 16
        r = 0.45 if k % 2 == 0 else 0.35
        prism([(0.225, -0.030), (r, 0.0), (0.225, 0.030)], 0.003, (0, 0, 0.004), gold, rot=(0, 0, a), bevel=0, pri=1.4)
    # A escadaria e o disco do sol: raios e anel são peças que rodam.
    for k in range(5):
        box((2.9 - 0.10 * k, 0.40, 0.15), (0, 3.55 + 0.30 * k, 0.075 + 0.15 * k), marble if k % 2 else marble2, bevel=0.014, pri=1.0)
        box((2.92 - 0.10 * k, 0.012, 0.022), (0, 3.345 + 0.30 * k, 0.135 + 0.15 * k), gold, bevel=0.003, seg=1)
    box((2.6, 1.3, 0.75), (0, 5.5, 0.375), marble, bevel=0.014, pri=0.8)
    sx, sy, sz = 0.0, 5.25, 2.34
    turn = place((sx, sy, sz), (PI / 2, 0, 0))
    g = pivot("sol_raios", (sx, sy, sz))
    for k in range(24):
        a = k * math.tau / 24
        ln, w = (0.44, 0.075) if k % 2 == 0 else (0.27, 0.055)
        prism([(0.86, -w), (0.86 + ln * 0.35, -w * 0.72), (0.86 + ln, 0.0), (0.86 + ln * 0.35, w * 0.72), (0.86, w)], 0.05, (0, 0, -0.03), gold, rot=(0, 0, a), bevel=0.012, group=g, pri=1.2, at=turn)
    g = pivot("sol_anel", (sx, sy - 0.06, sz))
    turn2 = place((sx, sy - 0.06, sz), (PI / 2, 0, 0))
    for k in range(12):          # o anel, às fatias
        a0, a1 = math.tau * k / 12 + 0.02, math.tau * (k + 1) / 12 - 0.02
        m = 6
        pts = [(0.86 * math.cos(a0 + (a1 - a0) * i / m), 0.86 * math.sin(a0 + (a1 - a0) * i / m)) for i in range(m + 1)] + [(0.68 * math.cos(a1 + (a0 - a1) * i / m), 0.68 * math.sin(a1 + (a0 - a1) * i / m)) for i in range(m + 1)]
        prism(pts, 0.06, (0, 0, 0), marble if k % 2 else blue, bevel=0.010, group=g, pri=1.3, at=turn2)
        am = (a0 + a1) / 2
        ball(0.036, (0.77 * math.cos(am), 0.77 * math.sin(am), 0.035), gold, scale=(1, 1, 0.6), seg=14, group=g, pri=1.3, at=turn2)
    lathe([(0.0, 0.10), (0.30, 0.095), (0.50, 0.07), (0.62, 0.02), (0.64, -0.03), (0.0, -0.03)], (0, 0, 0), glow, 48, at=place((sx, sy - 0.08, sz), (PI / 2, 0, 0)), pri=1.3)
    for r, w in ((0.665, 0.022), (0.87, 0.020)):
        torus(r, w, (sx, sy - 0.10, sz), gold, rot=(PI / 2, 0, 0), seg=48, side=8, pri=1.2)
    for k in range(16):          # os raios gravados no disco
        a = math.tau * k / 16
        prism([(0.20, -0.026), (0.54 if k % 2 else 0.42, 0.0), (0.20, 0.026)], 0.012, (0, 0, 0.105 if k % 2 == 0 else 0.10), gold, rot=(0, 0.10, a), bevel=0.002, pri=1.2, at=place((sx, sy - 0.08, sz), (PI / 2, 0, 0)))
    torus(0.175, 0.016, (sx, sy - 0.185, sz), gold, rot=(PI / 2, 0, 0), seg=36, side=8, pri=1.3)
    prism([(-0.30, 0), (0.30, 0), (0.16, 0.75), (-0.16, 0.75)], 0.34, (sx, sy + 0.05, 0.75), marble2, rot=(PI / 2, 0, 0), bevel=0.02, pri=0.9)
    # As colunas caneladas, com capitéis de ouro e o arco de cima.
    def coluna(x, y, h, r):
        lathe([(0.0, 0.0), (r * 1.55, 0.0), (r * 1.55, 0.09), (r * 1.42, 0.10), (r * 1.46, 0.15), (r * 1.36, 0.20), (r * 1.18, 0.22), (0.0, 0.22)], (x, y, 0), marble, 34, pri=1.0)
        bm = bmesh.new()
        n = 16 * 4
        rings = []
        for q in range(13):
            t = q / 12
            rr = r * (1.0 - 0.13 * t ** 1.6)
            rings.append([bm.verts.new((rr * (1 - 0.055 * (0.5 + 0.5 * math.cos(16 * math.tau * k / n))) * math.cos(math.tau * k / n), rr * (1 - 0.055 * (0.5 + 0.5 * math.cos(16 * math.tau * k / n))) * math.sin(math.tau * k / n), 0.22 + (h - 0.22) * t)) for k in range(n)])
        for a, b in zip(rings, rings[1:]):
            for k in range(n):
                bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
        K.from_bm(bm, marble, "fixo", 1.0, 0.0, place((x, y, 0)), 24)
        lathe([(r * 0.90, h - 0.04), (r * 1.0, h - 0.02), (r * 0.92, h), (r * 1.05, h + 0.06), (r * 1.42, h + 0.20), (r * 1.50, h + 0.22), (0.0, h + 0.22)], (x, y, 0), gold, 34, pri=1.1)
        for k in range(10):
            a = k * math.tau / 10
            folha((x + r * 0.95 * math.cos(a), y + r * 0.95 * math.sin(a), h + 0.01), a, 0.17, 0.09, gold, rise=1.5, droop=0.55, nv=6, sway=0.0)
        box((r * 3.3, r * 3.3, 0.09), (x, y, h + 0.265), marble2, bevel=0.012)
        torus(r * 1.02, 0.018, (x, y, h * 0.62), gold, seg=30, side=8)
    for (x, y, h, r) in ((-1.02, 1.55, 2.62, 0.165), (1.02, 1.55, 2.62, 0.165), (-1.16, 3.05, 2.62, 0.165), (1.16, 3.05, 2.62, 0.165)):
        coluna(x, y, h, r)
    for s_ in (-1, 1):
        box((0.44, 2.1, 0.30), (s_ * 1.09, 2.3, 3.07), marble, rot=(0, 0, s_ * -0.093), bevel=0.02, pri=0.8)
    box((3.0, 0.40, 0.30), (0, 3.05, 3.07), marble, bevel=0.02, pri=0.9)
    for k in range(13):
        ball(0.040, (-1.2 + 0.2 * k, 2.84, 3.07), gold, seg=12)
    # Os estandartes, os braseiros (a chama é do jogo) e as nuvens à volta.
    for s_ in (-1, 1):
        x, y = s_ * 0.80, 1.34
        def pano(u, v, x=x, y=y):
            w = 0.34
            return (x + (u - 0.5) * w, y + 0.018 * math.sin(u * 12 + v * 5) * v, 2.40 - 0.98 * v - 0.13 * (1 - abs(2 * u - 1)) * (v > 0.999))
        cyl(0.014, 0.46, (x, y, 2.43), gold, rot=(0, PI / 2, 0), seg=12)
        for q in (-0.23, 0.23):
            ball(0.026, (x + q, y, 2.43), gold, seg=12)
        sheet(pano, 14, 18, cloth if s_ < 0 else cloth2, thick=0.006, sway=0.30, pri=1.1)
        prism([(0.07 * (1.0 if k % 2 == 0 else 0.55) * math.cos(math.tau * k / 16), 0.07 * (1.0 if k % 2 == 0 else 0.55) * math.sin(math.tau * k / 16)) for k in range(16)], 0.008, (x, y - 0.022, 1.98), gold, rot=(PI / 2, 0, 0), bevel=0.002, sway=0.18, pri=1.4)
        bx = s_ * 0.70
        by = 0.80
        lathe([(0.0, 0.0), (0.13, 0.0), (0.13, 0.04), (0.09, 0.06), (0.045, 0.12), (0.036, 0.50), (0.050, 0.60), (0.036, 0.66), (0.045, 0.84), (0.10, 0.90), (0.165, 0.97), (0.185, 1.03), (0.165, 1.03), (0.13, 0.98), (0.0, 0.96)], (bx, by, 0), gold, 32, pri=1.3)
        lathe([(0.0, 1.00), (0.14, 1.00)], (bx, by, 0), ember, 22, pri=1.2)
        for k in range(7):
            ball(0.04, (bx + R.uniform(-0.09, 0.09), by + R.uniform(-0.09, 0.09), 1.01), ember, seg=8, rough=0.4, pri=1.1)
    for (x, y, z, r) in ((-2.0, 2.9, -0.2, 0.7), (2.0, 3.2, -0.2, 0.75), (-2.3, 5.4, 0.1, 1.0), (2.4, 5.8, 0.1, 1.1), (-2.2, 0.4, -0.5, 0.6), (2.2, 0.2, -0.5, 0.6), (-3.2, 9.5, 0.2, 1.8), (3.4, 10.5, 0.3, 2.0), (0.0, 12.5, -0.4, 2.2), (-6.0, 14.0, 0.4, 2.6), (6.0, 15.0, 0.5, 2.8)):
        for k in range(9):
            a = k * math.tau / 9
            q = R.uniform(0.35, 0.62)
            ball(r * q, (x + r * 0.75 * math.cos(a) * R.uniform(0.5, 1.1), y + r * 0.5 * math.sin(a), z + r * R.uniform(-0.1, 0.35)), cloud, scale=(1.15, 1, 0.8), seg=22, rough=0.10, pri=0.5)


# ================================================================================================
# MAGNUS: o hangar do íman, com a sucata que lhe obedece
# ================================================================================================
@scene(11, 1.02)
def hangar_magnetico():
    sky("#3c4a72", "#3a2a44", 0.55)
    lamp((-1.6, -4.2, 4.0), "#e4e8ff", 380, 1.8, to=(0, 0.8, 0.9))
    lamp((0.0, 1.3, 2.35), "#a06aff", 60, 0.35)
    lamp((-1.5, 4.0, 3.2), "#ffb070", 260, 0.8, to=(0.2, 1.8, 0.2))
    lamp((1.6, 4.2, 3.2), "#6aa8ff", 260, 0.8, to=(-0.2, 1.8, 0.2))
    plate = mat("chapa", "#6d7484", "#565d6c", rough=0.42, metal=0.55, noise=5, tint=0.12, bump=0.15, bump_scale=50, edge=0.6, edge_color="#c3cad8", spots=("#7d5a46", 2.2, 0.30), grime=0.6)
    dark = ferro("aco_escuro", "#3b404c", c2="#2a2e38")
    steel = aco()
    red = tinta("vermelho_iman", "#d8352c", "#b2241e", edge_color="#f4c9c0", grime=0.6)
    tipm = aco("ponta_iman", "#d5dbe4", rough=0.22, edge=0.7)
    yellow = tinta("amarelo_perigo", "#f7c02c", "#e0a516", edge_color="#5d5f66", grime=0.6)
    black = tinta("preto_perigo", "#23252c", "#1a1c22", edge_color="#8f97a6", grime=0.4)
    purple = tinta("roxo_magnus", "#6a48b8", "#54369a", edge_color="#d5c8f4", grime=0.6)
    orange = tinta("laranja_ct", "#d96a2c", "#b7521d", edge_color="#f4d9c4", grime=0.7)
    teal = tinta("verde_ct", "#2c7f86", "#20636a", edge_color="#c4e4e6", grime=0.7)
    copper = mat("cobre_iman", "#e08a52", "#a85a2e", rough=0.25, metal=0.95, noise=6, edge=0.3)
    rust = mat("ferrugem_i", "#9a5632", "#6a351e", rough=0.8, metal=0.25, noise=8, tint=0.25, bump=0.35, bump_scale=40, edge=0.5, edge_color="#d09a6a", grime=0.6)
    field = mat("campo", "#c9a0ff", "#9a5aff", emit=5.0, tint=0.0)
    lampw = mat("luz_hangar", "#fff0d8", "#ffe0b0", emit=6.0, tint=0.0)
    scrap = [plate, rust, dark, steel, red, purple, yellow]
    # O chão: chapas aparafusadas, o círculo do íman e as riscas de perigo.
    box((7, 12.6, 0.04), (0, 0.6, -0.055), black, bevel=0, pri=0.2)
    for i in range(-3, 4):
        for j in range(-6, 6):
            x, y = i * 0.98, j * 0.98 + 0.2
            box((0.965, 0.965, 0.03), (x, y, -0.016 + R.uniform(-0.002, 0.002)), plate, bevel=0.008, seg=1, pri=1.0)
            if abs(x) < 1.6 and y > -2.2 and y < 4:
                for (a, b) in ((-0.42, -0.42), (0.42, -0.42), (-0.42, 0.42), (0.42, 0.42)):
                    lathe([(0.0, 0.010), (0.016, 0.009), (0.020, 0.0)], (x + a, y + b, -0.002), steel, 8, pri=0.8)
    lathe([(0.52, 0.001), (0.56, 0.001)], (0, 0, 0.001), field, 72, pri=1.4)
    for k in range(28):
        a0 = math.tau * k / 28
        a1 = math.tau * (k + 1) / 28
        pts = [(0.72 * math.cos(a0 + 0.09), 0.72 * math.sin(a0 + 0.09)), (0.72 * math.cos(a1 + 0.09), 0.72 * math.sin(a1 + 0.09)), (0.60 * math.cos(a1), 0.60 * math.sin(a1)), (0.60 * math.cos(a0), 0.60 * math.sin(a0))]
        prism(pts, 0.005, (0, 0, 0.002), yellow if k % 2 else black, bevel=0, pri=1.4)
    # O grande íman em ferradura, pendurado da ponte rolante.
    ix, iy, iz = 0.0, 1.95, 2.72
    r = 0.50
    for k in range(10):
        a0, a1 = PI * k / 10, PI * (k + 1) / 10
        pts = [(r * 1.40 * math.cos(a0 + (a1 - a0) * i / 4), r * 1.40 * math.sin(a0 + (a1 - a0) * i / 4)) for i in range(5)] + [(r * 0.72 * math.cos(a1 + (a0 - a1) * i / 4), r * 0.72 * math.sin(a1 + (a0 - a1) * i / 4)) for i in range(5)]
        prism(pts, 0.36, (ix, iy, iz), red, rot=(PI / 2, 0, 0), bevel=0.020, pri=1.2)
    for s_ in (-1, 1):
        x = ix + s_ * r * 1.06
        box((0.34, 0.36, 0.42), (x, iy, iz - 0.21), red, bevel=0.018, pri=1.2)
        box((0.36, 0.38, 0.24), (x, iy, iz - 0.53), tipm, bevel=0.022, pri=1.4)
        for q in range(5):
            torus_r = 0.215
            z = iz - 0.06 - q * 0.058
            pts = [(x + torus_r * c * 0.95, iy + torus_r * d, z) for c, d in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            for a, b in zip(pts, pts[1:] + pts[:1]):
                tube([a, b], 0.026, copper, seg=8, steps=1, pri=1.1)
        box((0.24, 0.02, 0.035), (x, iy - 0.20, iz - 0.53), field, bevel=0.004, seg=1, pri=1.4)
        corrente((ix + s_ * 0.42, iy, 3.95), (ix + s_ * 0.30, iy, 3.36), 0.040, dark)
    box((5.4, 0.34, 0.30), (0, iy, 4.02), yellow, bevel=0.02, pri=0.8)
    # As vigas do teto, os projetores e a parede do fundo com contentores.
    for y in (3.3, 5.6):
        box((6.4, 0.22, 0.30), (0, y, 3.52), dark, bevel=0.02, pri=0.7)
        for k in range(8):
            ripa((-2.8 + 0.8 * k, y, 3.38), (-2.4 + 0.8 * k, y, 3.05), 0.05, 0.05, dark)
            ripa((-2.4 + 0.8 * k, y, 3.05), (-2.0 + 0.8 * k, y, 3.38), 0.05, 0.05, dark)
        box((6.4, 0.16, 0.10), (0, y, 3.02), dark, bevel=0.012, pri=0.7)
    for (x, y) in ((-0.85, 3.2), (0.85, 3.2)):
        lathe([(0.0, 0.16), (0.05, 0.16), (0.07, 0.10), (0.17, 0.0), (0.16, 0.0), (0.05, 0.08), (0.0, 0.08)], (x, y, 2.76), dark, 26, pri=1.0)
        ball(0.07, (x, y, 2.80), lampw, seg=14, pri=1.0)
    def contentor(x, y, z, m, yaw=0.0, w=1.75, d=0.95, h=0.86):
        at = place((x, y, z), (0, 0, yaw))
        box((w - 0.05, d - 0.05, h - 0.05), (0, 0, h / 2), m, bevel=0.005, seg=1, at=at, pri=0.7)
        for k in range(15):
            box((0.052, d, h - 0.14), (-w / 2 + 0.11 + k * (w - 0.22) / 14, 0, h / 2), m, bevel=0.012, seg=1, at=at, pri=0.8)
        for zz in (0.04, h - 0.04):
            for s2 in (-1, 1):
                box((w, 0.07, 0.08), (0, s2 * (d / 2 - 0.02), zz), m, bevel=0.010, seg=1, at=at, pri=0.8)
        for sx in (-1, 1):
            for sy in (-1, 1):
                box((0.08, 0.08, h), (sx * (w / 2 - 0.03), sy * (d / 2 - 0.02), h / 2), m, bevel=0.010, seg=1, at=at, pri=0.8)
    contentor(-1.25, 4.75, 0.0, teal, 0.06)
    contentor(0.62, 4.85, 0.0, orange, -0.04)
    contentor(-0.55, 4.90, 0.88, purple, 0.03)
    contentor(1.35, 4.95, 0.88, teal, 0.10)
    contentor(-1.55, 5.0, 0.88, orange, 0.0, 1.0)
    box((7, 0.10, 4.2), (0, 6.3, 2.0), mat("fundo_hangar", "#474f66", "#363c50", rough=0.8, noise=3), bevel=0, pri=0.4)
    for k in range(14):
        box((0.06, 0.10, 4.2), (-3.2 + k * 0.48, 6.22, 2.0), dark, bevel=0.01, seg=1, pri=0.4)
    for s_ in (-1, 1):
        for y in (3.3, 5.6):
            box((0.20, 0.24, 3.5), (s_ * 1.75, y, 1.75), dark, bevel=0.015, pri=0.8)
            for k in range(5):
                box((0.205, 0.245, 0.10), (s_ * 1.75, y, 0.12 + k * 0.20), yellow if k % 2 else black, bevel=0.003, seg=1, pri=0.8)
    # Os montes de sucata, dos dois lados.
    def monte(cx, cy, w, h, n):
        for k in range(n):
            a, d = R.random() * math.tau, R.random() ** 0.6
            x, y = cx + w * d * math.cos(a), cy + w * 0.9 * d * math.sin(a)
            z = h * (1 - d) * R.uniform(0.6, 1.0) + 0.05
            rot = (R.uniform(-1.2, 1.2), R.uniform(-1.2, 1.2), R.random() * 6)
            m = R.choice(scrap)
            kind = k % 7
            q = R.uniform(0.7, 1.25)
            if kind == 0:
                gear(0.13 * q, 12, 0.05, (x, y, z), m, rot=rot, hole=0.35)
            elif kind == 1:
                sheet(lambda u, v, q=q: ((u - 0.5) * 0.36 * q, (v - 0.5) * 0.28 * q, 0.05 * math.sin(u * 5) + 0.03 * math.cos(v * 6)), 6, 5, m, thick=0.012, at=place((x, y, z), rot))
            elif kind == 2:
                lathe([(0.055, -0.20 * q), (0.055, 0.20 * q), (0.042, 0.20 * q), (0.042, -0.20 * q), (0.055, -0.20 * q)], (x, y, z), m, 14, rot=rot)
            elif kind == 3:
                box((0.05, 0.40 * q, 0.05), (x, y, z), m, rot=rot, bevel=0.008, seg=1)
            elif kind == 4:
                torus(0.12 * q, 0.035, (x, y, z), black, rot=rot, seg=22, side=8)
            elif kind == 5:
                box((0.18 * q, 0.15 * q, 0.13 * q), (x, y, z), m, rot=rot, bevel=0.018)
            else:
                cyl(0.075 * q, 0.16 * q, (x, y, z), m, rot=rot, seg=16)
    monte(-1.05, 2.45, 0.55, 0.62, 58)
    monte(1.10, 2.65, 0.58, 0.72, 62)
    monte(-1.15, 0.75, 0.34, 0.26, 24)
    monte(1.18, 0.65, 0.34, 0.26, 24)
    # Duas bobinas no chão, com o campo a brilhar.
    for s_ in (-1, 1):
        x, y = s_ * 0.74, 1.35
        lathe([(0.0, 0.0), (0.17, 0.0), (0.17, 0.05), (0.13, 0.07), (0.0, 0.07)], (x, y, 0), dark, 28, pri=1.1)
        for k in range(6):
            torus(0.105, 0.026, (x, y, 0.10 + k * 0.052), copper, seg=28, side=8, pri=1.1)
        lathe([(0.0, 0.38), (0.13, 0.38), (0.15, 0.40), (0.15, 0.44), (0.10, 0.48), (0.0, 0.48)], (x, y, 0), dark, 28, pri=1.1)
        lathe([(0.10, 0.4835), (0.075, 0.49), (0.0, 0.49)], (x, y, 0), field, 24, pri=1.3)
    # A sucata que ele levanta: sete peças, cada uma com o seu eixo.
    def solta(k, x, y, z):
        return pivot("sucata_%d" % k, (x, y, z), gira=True), (x, y, z)
    g, q = solta(0, -0.62, 0.40, 0.10)
    gear(0.13, 14, 0.055, q, steel, rot=(0.3, 0.2, 0), hole=0.32, group=g, pri=1.6)
    g, q = solta(1, 0.64, 0.30, 0.09)
    torus(0.125, 0.042, q, black, rot=(0.2, 0.1, 0), seg=30, side=10, group=g, pri=1.6)
    lathe([(0.03, -0.03), (0.092, -0.02), (0.092, 0.02), (0.03, 0.03), (0.03, -0.03)], q, steel, 24, rot=(0.2, 0.1, 0), group=g, pri=1.5)
    g, q = solta(2, -0.55, -0.35, 0.05)
    sheet(lambda u, v: ((u - 0.5) * 0.30, (v - 0.5) * 0.22, 0.03 * math.sin(u * 5)), 8, 6, red, thick=0.014, group=g, pri=1.6, at=place(q))
    g, q = solta(3, 0.58, -0.42, 0.06)
    lathe([(0.055, -0.13), (0.055, 0.13), (0.040, 0.13), (0.040, -0.13), (0.055, -0.13)], q, rust, 18, rot=(PI / 2, 0, 0.6), group=g, pri=1.6)
    lathe([(0.072, -0.13), (0.072, -0.10), (0.055, -0.10)], q, rust, 18, rot=(PI / 2, 0, 0.6), group=g, pri=1.4)
    g, q = solta(4, -0.40, 0.82, 0.10)
    box((0.17, 0.14, 0.13), q, purple, rot=(0, 0, 0.4), bevel=0.022, seg=3, group=g, pri=1.6)
    box((0.10, 0.16, 0.05), q, yellow, rot=(0, 0, 0.4), bevel=0.010, group=g, pri=1.5)
    g, q = solta(5, 0.36, 0.72, 0.06)
    cyl(0.032, 0.20, q, steel, rot=(PI / 2, 0, 0.9), seg=6, bevel=0.004, group=g, pri=1.6)
    cyl(0.058, 0.045, (q[0] + 0.10 * math.sin(0.9), q[1] - 0.10 * math.cos(0.9), q[2]), steel, rot=(PI / 2, 0, 0.9), seg=6, bevel=0.006, group=g, pri=1.6)
    g, q = solta(6, 0.05, 0.95, 0.11)
    ball(0.095, q, yellow, scale=(1.05, 1, 0.92), seg=22, group=g, pri=1.6)          # a cabeça de um robô velho
    ball(0.085, (q[0], q[1] - 0.022, q[2] - 0.002), black, scale=(0.98, 1, 0.62), seg=20, group=g, pri=1.5)
    for s_ in (-1, 1):
        cyl(0.028, 0.03, (q[0] + s_ * 0.10, q[1], q[2]), dark, rot=(0, PI / 2, 0), seg=14, group=g, pri=1.4)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not args or args[0] not in SCENES:
        print(__doc__, " ".join(SCENES))
        return
    name = args[0]
    fn, skin, focus = SCENES[name]
    K.reset()
    fn()
    K.log("cena", name, len(K.PARTS), "formas")
    test = len(args) > 1 and args[1] == "prova"
    K.camera(focus, wide="largo" in args)
    if test:
        K.robot(skin)
        K.prova(args[2], 20)
    else:
        nums = [int(a) for a in args[1:] if a.isdigit()]
        K.bake(name, focus, nums[0] if nums else 16, nums[1] if len(nums) > 1 else 2048)


if __name__ == "__main__":
    main()
