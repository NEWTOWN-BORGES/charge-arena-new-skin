"""As arenas da história, cada uma no mundo do seu chefe, à volta do campo do jogo.

    python3 tools/blender/arenas.py -- <mapa> prova <saida.png> [rasteiro]   uma imagem de prova, da câmara da partida
    python3 tools/blender/arenas.py -- <mapa> [amostras] [lado]              coze e exporta (art/arenas/<mapa>.glb e .jpg)
    python3 tools/blender/arenas.py -- <mapa> ver                            o que ficou em cima da borda ou do campo
    python3 tools/blender/arenas.py -- <mapa> chao                           só a luz do chão do campo (<mapa>_chao.jpg)

Como nos cenários do hangar (cenario_kit.py): modela-se, a luz do Cycles coze-se numa imagem e o jogo desenha sem luz. O campo
(contorno, obstáculos, câmara) vem do próprio jogo, em arenas.json (tools/export_arena_layout.gd). O chão do campo é do jogo:
aqui só está para a luz. Espaço: x do jogo; y para o fundo (o lado do rival); z para cima.

Mapas: estufa recife oficina treino farol mina laboratorio tempestade observatorio santuario coroa posto_05"""
import json  # noqa: F401
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
import arena_base as A  # noqa: E402
from arena_base import *  # noqa: E402,F401,F403
from arena_base import ARENAS, K, OUT, PI, R  # noqa: E402,F401


# ================================================================================================
# BROTO: a estufa de palmeiras, com o campo no pátio
# ================================================================================================
@arena
def estufa(c):
    sky("#9ccdf0", "#dcefd6", 0.80)
    sun((-0.36, -0.50, 0.86), "#ffedc6", 5.2, 0.03)
    greens = verdes()
    deep = [greens[0], greens[2]]
    light = [greens[1], greens[3]]
    stem = mat("caule", "#6a8a44", "#4a5f2c", rough=0.7)
    trunk = mat("tronco", "#8a6a48", "#5a4128", rough=0.9, noise=9, bump=0.5, bump_scale=30)
    soil = mat("terra", "#5a3d29", "#38241a", rough=0.95, noise=3, spots=("#5f8f3c", 1.3, 0.55))
    grass = mat("relvado", "#6fae48", "#4c8a38", rough=0.95, noise=2.2, tint=0.05, spots=("#8cc457", 5.0, 0.42))
    stone = mat("pedra", "#d9d2c0", "#b3aa96", rough=0.8, noise=4, tint=0.12, bump=0.2, bump_scale=30, edge=0.4, grime=0.35, grime_color=(0.05, 0.07, 0.03))
    paving = lajedo("lajedo", "#d9cbb0", "#b7a488", "#98a068", 0.66, 0.045)
    white = tinta("ferro_branco", "#f3f7f2", "#d9e6de", edge_color="#b9a88a", grime=0.35)
    wood = madeira("ripa_mel", "#c98d52", "#94602f", grain="x", tint=0.16, grime=0.25)
    brass = latao("latao", "#e0a844", rough=0.3)
    copper = mat("cobre", "#e08f58", "#a85f34", rough=0.3, metal=0.85, noise=6, edge=0.4, grime=0.25)
    clay = mat("barro", "#d8754a", "#a9512f", rough=0.8, noise=7, tint=0.15, grime=0.3, edge=0.4)
    pane = mat("vidro_caiado", "#cfeee4", "#9fd6cb", rough=0.4, noise=1.4, tint=0.22, emit=0.55)
    water = mat("agua", "#2f9aa0", "#1c6f80", rough=0.08, noise=1.5, tint=0.0, emit=0.12)
    blue = tinta("azul_broto", "#2f8f86", "#1f6a66")
    petals = [mat("petala%d" % k, a, b, rough=0.6, noise=8, tint=0.1) for k, (a, b) in enumerate([("#ff6fa5", "#e8447c"), ("#ffffff", "#f6dfe8"), ("#ffb63a", "#f58a22"), ("#b98cff", "#8a5be0")])]
    heart = mat("miolo", "#ffd84a", "#e59a1c", rough=0.7)
    team = {1: mat("luz_coral", "#ff2a1c", emit=1.15, tint=0.0), -1: mat("luz_ciano", "#08a8ff", emit=1.15, tint=0.0)}

    def flores(x, y, z, n, m, spread, size=0.10):
        for _ in range(n):
            px, py, pz = x + R.uniform(-spread, spread), y + R.uniform(-spread, spread) * 0.8, z + R.uniform(-0.04, 0.10)
            flor((px, py, pz), size * 1.05, m, heart)

    def fetos(x, y, z, ln, m, n=10):
        roseta((x, y, z), n, ln, ln * 0.20, m, rise=1.15, droop=1.05, nv=4, tip=0.8)

    def bananeira(x, y, h, ln, m, n=8):
        tube([(x, y, 0), (x + R.uniform(-0.08, 0.08), y, h * 0.6), (x, y, h)], 0.13, stem, seg=8, r_end=0.08, steps=3)
        roseta((x, y, h * 0.92), n, ln, ln * 0.33, m, rise=1.35, droop=1.25, nv=7, sway=0.9)

    def palmeira(x, y, h, ln, m, n=10):
        way = [(x, y, 0), (x + 0.12 * h * 0.3, y, h * 0.5), (x + 0.05, y, h)]
        tube(way, 0.17, trunk, seg=9, r_end=0.11, steps=4)
        for k in range(int(h / 0.45)):
            t = (k + 0.5) / (h / 0.45)
            torus(0.165 - 0.05 * t, 0.018, (x + 0.05 + 0.12 * math.sin(PI * t) * h * 0.12, y, h * t), trunk, seg=7, side=3)
        top = Vector((x + 0.05, y, h))
        for k in range(n):
            yaw, l = math.tau * k / n + R.uniform(-0.2, 0.2), ln * R.uniform(0.85, 1.1)
            rise, drop = R.uniform(0.75, 1.15), R.uniform(1.15, 1.5)
            d = Vector((math.cos(yaw), math.sin(yaw), 0))
            side = Vector((-d.y, d.x, 0))

            def spine(v):
                return top + d * (l * v * (1 - 0.15 * v)) + Vector((0, 0, l * (rise * v - drop * v * v)))
            bm = bmesh.new()
            for i in range(1, 12):
                v = 0.10 + 0.9 * i / 11.5
                q, fwd = spine(v), (spine(min(1.0, v + 0.04)) - spine(v)).normalized()
                size = l * 0.40 * math.sin(PI * min(1.0, 0.12 + v * 0.86)) ** 0.7
                for s_ in (-1, 1):
                    out = (side * s_ + fwd * 0.55 + Vector((0, 0, -0.30))).normalized()
                    a, b1, t_, b2 = (bm.verts.new(p) for p in (q, q + out * size * 0.5 + fwd * l * 0.034, q + out * size - Vector((0, 0, size * 0.12)), q + out * size * 0.5 - fwd * l * 0.026))
                    bm.faces.new((a, b2, t_, b1))
            K.from_bm(bm, m[k % len(m)], "folhas", 1.0, 0.8, None, None).get("folha")
            K.PARTS[-1][0].data["folha"] = True

    def bola(x, y, z, r, m):
        """Um buxo podado em bola: o miolo e folhinhas à volta."""
        ball(r * 0.94, (x, y, z), deep[1], seg=9)
        bm = bmesh.new()
        for _ in range(int(105 * r)):
            a, h = R.uniform(0, math.tau), R.uniform(-0.25, 1.0)
            d = Vector((math.cos(a) * math.sqrt(1 - h * h), math.sin(a) * math.sqrt(1 - h * h), h))
            p = Vector((x, y, z)) + d * r * R.uniform(0.93, 1.05)
            u = d.cross(Vector((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-1, 1)))).normalized()
            w = d.cross(u)
            s_ = R.uniform(0.07, 0.12)
            bm.faces.new([bm.verts.new(p + u * s_ * i + w * s_ * 0.55 * j + d * k_ * s_ * 0.5) for i, j, k_ in ((-1, 0, 0), (0, -1, 0.3), (1, 0, 0.6), (0, 1, 0.3))])
        K.from_bm(bm, m, "folhas", 1.0, 0.25, None, None)
        K.PARTS[-1][0].data["folha"] = True

    def canto(x, y, s, h, m):
        """Um vaso de barro grande com um buxo."""
        vaso((x, y, 0.02), s, h, clay, soil)
        bola(x, y, h + s * 0.75, s * 0.98, m)

    # --- a borda do campo: floreiras de ripas brancas, com o corrimão de madeira e a luz de cada equipa -------------------------
    for k, (m, ln, side) in enumerate(c.panels(1.25)):
        box((ln, 0.66, 0.16), (0, 0.33, 0.08), stone, bevel=0, at=m)
        box((ln - 0.03, 0.09, 0.50), (0, 0.055, 0.40), white, bevel=0, at=m, pri=1.2)
        box((ln - 0.26, 0.03, 0.27), (0, 0.012, 0.36), blue, bevel=0, at=m, pri=1.2)
        box((ln - 0.02, 0.24, 0.10), (0, 0.10, 0.70), wood, bevel=0.03, seg=1, at=m, pri=1.3)
        box((ln - 0.16, 0.025, 0.045), (0, -0.008, 0.585), team[side], bevel=0, at=m)
        box((ln, 0.36, 0.05), (0, 0.38, 0.56), soil, bevel=0, at=m)
        box((ln - 0.03, 0.08, 0.52), (0, 0.61, 0.40), white, bevel=0, at=m)
        box((0.10, 0.70, 0.60), (ln / 2, 0.33, 0.40), white, bevel=0, at=m)
        for q in range(3):
            p = m @ Vector((ln * (-0.33 + 0.33 * q) + R.uniform(-0.06, 0.06), 0.40, 0.58))
            if c.pad(p):
                continue
            kind = (k * 3 + q * 5 + int(R.random() * 2)) % 7
            if kind in (0, 3):
                roseta(p, 9, 0.30, 0.17, light if kind else deep, rise=0.9, droop=0.6, nv=3, tip=0.7)
            elif kind in (1, 5):
                fetos(p.x, p.y, p.z, 0.50, deep if kind == 1 else light, 9)
            elif kind == 2:
                roseta(p, 6, 0.24, 0.12, deep, rise=0.8, droop=0.6, nv=2)
                flores(p.x, p.y, p.z + 0.18, 4, petals[(k // 3) % 4], 0.13, 0.11)
            else:
                bola(p.x, p.y, p.z + 0.10, 0.23, light[q % 2])
    for p in c.rim:
        away = Vector((p.x, p.y)).normalized() * 0.30
        side = 1 if p.y > 0 else -1
        q = (p.x + away.x, p.y + away.y, 0)
        lathe([(0.0, 0.0), (0.27, 0.0), (0.27, 0.14), (0.20, 0.20), (0.16, 0.28), (0.15, 0.84), (0.22, 0.90), (0.22, 0.98), (0.11, 1.02), (0.0, 1.02)], q, white, 14, pri=1.2)
        torus(0.165, 0.03, (q[0], q[1], 0.55), brass, seg=16, side=6)
        ball(0.155, (q[0], q[1], 1.15), team[side], seg=14, pri=1.2)
        lathe([(0.11, 1.0), (0.13, 1.03), (0.10, 1.07)], q, brass, 14)
    # --- o caminho à volta, com lancil, e os canteiros -----------------------------------------------------------------------------
    faixa(c.grow(0.60), c.grow(2.05), 0.0, paving, pri=1.0)
    terreno([(-3.2, 12.9), (3.2, 12.9), (3.2, 19.0), (-3.2, 19.0)], [], 0.012, paving, 0.9)
    terreno([(-2.6, -19.5), (2.6, -19.5), (2.6, -12.9), (-2.6, -12.9)], [], 0.012, paving, 0.8)
    terreno([(-14, -24), (14, -24), (14, 24), (-14, 24)], [[tuple(p) for p in c.grow(1.9)]], -0.02, grass, 0.42)
    ring = c.grow(2.10)
    for a, b in c.edges(ring):
        d = b - a
        n = max(1, round(d.length / 0.62))
        for i in range(n):
            q = a + d * ((i + 0.5) / n)
            if abs(q.x) < 3.2 and q.y > 12.5 or abs(q.x) < 2.6 and q.y < -12.5:
                continue
            box((d.length / n - 0.03, 0.17, 0.20), (q.x, q.y, 0.07), stone, rot=(0, 0, math.atan2(d.y, d.x) + R.uniform(-0.04, 0.04)), bevel=0)
    for (x0, y0, x1, y1) in ((-3.3, 13.0, -3.3, 18.6), (3.3, 13.0, 3.3, 18.6), (-2.7, -19.0, -2.7, -13.0), (2.7, -19.0, 2.7, -13.0)):
        for i in range(10):
            t = (i + 0.5) / 10
            box((0.17, abs(y1 - y0) / 10 - 0.03, 0.20), (x0, y0 + (y1 - y0) * t, 0.07), stone, bevel=0)
    # Terra remexida por baixo das plantas, dos dois lados do fundo.
    for s_ in (-1, 1):
        terreno([(s_ * 3.45, 13.2), (s_ * 5.2, 13.4), (s_ * 8.6, 7.6), (s_ * 11.2, 8.6), (s_ * 11.2, 18.6), (s_ * 3.45, 18.6)][::s_], [], 0.004, soil, 0.6)
    # --- ao fundo, a estufa: o muro, os vidros, o arco grande e o telhado inclinado -------------------------------------------------
    fy = 19.0
    box((24.0, 0.5, 0.9), (0, fy + 0.1, 0.45), stone, bevel=0.04, seg=1, pri=0.9)
    box((24.0, 0.62, 0.10), (0, fy + 0.08, 0.93), white, bevel=0.03, seg=1)
    arch, zc = 3.3, 3.3
    for ix in range(-6, 6):
        for iz in range(4):
            x, z = ix * 2.0 + 1.0, 1.0 + 0.55 + iz * 1.05
            if abs(x) < arch + 0.2:
                continue
            for h in (-0.5, 0.5):
                box((0.93, 0.02, 0.98), (x + h, fy + 0.08, z), pane, bevel=0, pri=0.8)
    for ix in range(-6, 7):
        x = ix * 2.0
        if abs(x) >= arch - 0.1:
            tube([(x, fy, 0.9), (x, fy, 5.35)], 0.085, white, seg=8, steps=1)
            ball(0.15, (x, fy, 5.52), brass, seg=10)
        if abs(x + 1.0) >= arch + 0.1 and ix < 6:
            tube([(x + 1.0, fy + 0.03, 0.95), (x + 1.0, fy + 0.03, 5.2)], 0.035, white, seg=6, steps=1)
            tube([(x + 1.0 - 0.95 * math.cos(PI * i / 10), fy, 4.35 + 0.8 * math.sin(PI * i / 10)) for i in range(11)], 0.04, white, seg=6, steps=1)
    for s_ in (-1, 1):
        for z in (2.05, 3.1, 4.15):
            tube([(s_ * arch, fy + 0.02, z), (s_ * 12, fy + 0.02, z)], 0.032, white, seg=6, steps=1)
        box((12 - arch, 0.34, 0.20), (s_ * (12 + arch) / 2, fy, 5.25), white, bevel=0.05, seg=1)
    # O arco: a porta em baixo e o leque de vidro em cima.
    for k in range(12):
        a0, a1 = PI * k / 12, PI * (k + 1) / 12

        def gomo(u, v, a0=a0, a1=a1):
            a, r = a0 + (a1 - a0) * (0.04 + 0.92 * u), arch * (0.36 + 0.62 * v)
            return (r * math.cos(a), fy + 0.06, zc + r * math.sin(a))
        sheet(gomo, 2, 2, pane, group="folhas")
    for k in range(13):
        a = PI * k / 12
        tube([(0.34 * arch * math.cos(a), fy, zc + 0.34 * arch * math.sin(a)), (arch * math.cos(a), fy, zc + arch * math.sin(a))], 0.035, white, seg=6, steps=1)
    for r, w in ((arch, 0.12), (arch * 0.68, 0.04), (arch * 0.35, 0.06), (arch + 0.28, 0.06)):
        tube([(r * math.cos(PI * i / 24), fy - 0.02, zc + r * math.sin(PI * i / 24)) for i in range(25)], w, white, seg=8, steps=1)
    sheet(lambda u, v: (arch * 0.34 * v * math.cos(PI * u), fy + 0.06, zc + arch * 0.34 * v * math.sin(PI * u)), 12, 2, mat("sol_vidro", "#ffd36a", "#ffb43a", emit=1.1, tint=0), group="folhas")
    for ix in range(-3, 3):
        for iz in range(2):
            box((1.02, 0.02, 1.08), (ix * 1.1 + 0.55, fy + 0.06, 1.55 + iz * 1.16), pane, bevel=0)
    for ix in range(-3, 4):
        tube([(ix * 1.1, fy, 0.9), (ix * 1.1, fy, zc)], 0.05 if ix % 2 else 0.075, white, seg=6, steps=1)
    for z in (2.12, zc):
        tube([(-arch, fy, z), (arch, fy, z)], 0.055, white, seg=6, steps=1)
    # A abóbada de vidro por trás do arco, com as costelas de ferro.
    for i in range(3):
        for k in range(12):
            a0, a1 = PI * k / 12, PI * (k + 1) / 12
            y0 = fy + 0.25 + i * 1.7
            sheet(lambda u, v, a0=a0, a1=a1, y0=y0: (arch * math.cos(a0 + (a1 - a0) * (0.04 + 0.92 * u)), y0 + 1.62 * v, zc + arch * math.sin(a0 + (a1 - a0) * (0.04 + 0.92 * u))), 1, 1, pane, pri=0.8, group="folhas")
        tube([((arch + 0.03) * math.cos(PI * q / 24), fy + 0.2 + (i + 1) * 1.7, zc + (arch + 0.03) * math.sin(PI * q / 24)) for q in range(25)], 0.06, white, seg=6, steps=1, pri=0.8)
    for k in range(1, 12):
        a = PI * k / 12
        tube([((arch + 0.02) * math.cos(a), fy + 0.2, zc + (arch + 0.02) * math.sin(a)), ((arch + 0.02) * math.cos(a), fy + 5.3, zc + (arch + 0.02) * math.sin(a))], 0.035, white, seg=6, steps=1, pri=0.8)
    # O telhado de vidro, a subir para trás.
    for s_ in (-1, 1):
        for ix in range(8):
            x = s_ * (arch + 0.55 + ix * 1.1)
            for k in range(3):
                y0, y1 = fy + 0.2 + k * 1.6, fy + 0.2 + (k + 1) * 1.6
                z0, z1 = 5.4 + 3.9 * math.sin(k / 3 * PI / 2), 5.4 + 3.9 * math.sin((k + 1) / 3 * PI / 2)
                sheet(lambda u, v, x=x, y0=y0, y1=y1, z0=z0, z1=z1: (x - 0.5 + u, y0 + (y1 - y0) * v * 0.97, z0 + (z1 - z0) * v * 0.97), 1, 1, pane, pri=0.7, group="folhas")
            tube([(x + s_ * 0.55, fy + 0.2 + i * 0.6, 5.42 + 3.9 * math.sin(i / 8 * PI / 2)) for i in range(9)], 0.045, white, seg=6, steps=1, pri=0.7)
    # Os lados: um muro baixo com vidros (de lado, vê-se por cima).
    for s_ in (-1, 1):
        box((0.4, 34.0, 0.8), (s_ * 12.0, 2.0, 0.4), stone, bevel=0.03, seg=1, pri=0.5)
        for k in range(17):
            y = -14.0 + k * 2.0
            box((0.02, 1.88, 2.7), (s_ * 12.02, y, 2.2), pane, bevel=0, pri=0.45)
            tube([(s_ * 11.95, y + 1.0, 0.8), (s_ * 11.95, y + 1.0, 3.7)], 0.06, white, seg=6, steps=1, pri=0.5)
        box((0.24, 34.0, 0.14), (s_ * 11.98, 2.0, 3.65), white, bevel=0.03, seg=1, pri=0.5)
    # --- o lago redondo, atrás da baliza do rival -----------------------------------------------------------------------------------
    lx, ly = 0.0, 15.7
    lathe([(1.42, 0.0), (1.80, 0.0), (1.84, 0.34), (1.92, 0.42), (1.92, 0.52), (1.50, 0.52), (1.46, 0.44), (1.42, 0.30)], (lx, ly, 0), stone, 40, pri=1.2)
    lathe([(0.0, 0.36), (1.48, 0.36)], (lx, ly, 0), water, 40)
    lathe([(0.0, 0.3), (0.34, 0.3), (0.26, 0.55), (0.16, 0.7), (0.16, 1.05), (0.62, 1.32), (0.70, 1.42), (0.60, 1.42), (0.0, 1.34)], (lx, ly, 0), stone, 26, pri=1.2)
    lathe([(0.0, 1.38), (0.58, 1.385)], (lx, ly, 0), water, 24)
    for k in range(9):
        a, rr = k * 2.4, R.uniform(0.75, 1.25)
        sheet(lambda u, v, a=a, rr=rr: (lx + rr * math.cos(a) + 0.20 * v * math.cos(u * 5.7 + a), ly + rr * math.sin(a) + 0.20 * v * math.sin(u * 5.7 + a), 0.375), 9, 1, light[k % 2], group="folhas", sway=0.1)
        if k % 3 == 0:
            flores(lx + rr * math.cos(a), ly + rr * math.sin(a), 0.42, 1, petals[0], 0.0, 0.14)
    # --- as plantas grandes do fundo, dos dois lados -------------------------------------------------------------------------------------
    for (x, y, h, ln, kind) in ((-4.6, 17.4, 4.2, 2.3, "p"), (4.7, 17.2, 4.6, 2.4, "p"), (-9.6, 16.4, 4.8, 2.5, "p"), (9.7, 15.8, 4.3, 2.4, "p"), (-7.2, 17.6, 1.9, 2.3, "b"), (7.3, 17.7, 2.0, 2.3, "b"),
                                 (-8.6, 13.8, 1.6, 2.1, "b"), (8.7, 13.4, 1.7, 2.1, "b"), (-10.6, 10.6, 3.6, 2.2, "p"), (10.7, 10.2, 3.9, 2.2, "p"), (-6.0, 14.9, 1.1, 1.7, "b"), (6.1, 14.8, 1.2, 1.7, "b"),
                                 (-10.2, 3.4, 1.7, 2.0, "b"), (10.3, 2.6, 1.7, 2.0, "b"), (-10.2, -4.6, 1.6, 2.0, "b"), (10.2, -5.2, 1.6, 2.0, "b"), (-7.4, -13.6, 1.5, 2.1, "b"), (7.5, -13.8, 1.5, 2.1, "b")):
        x, y = x + R.uniform(-0.15, 0.15), y + R.uniform(-0.15, 0.15)
        (palmeira if kind == "p" else bananeira)(x, y, h, ln, light if (x + y) % 2 > 1 else deep)
    # O meio e o baixo dos canteiros: fetos, buxos e flores, sem tocar no caminho.
    done = []
    tries = 0
    while len(done) < 118 and tries < 6000:
        tries += 1
        x, y = R.uniform(-11.2, 11.2), R.uniform(-17.5, 18.2)
        if (y < -15.5 and abs(x) > 8.0) or c.away((x, y)) < 2.65 or (abs(x) < 3.9 and y > 12.0) or (abs(x) < 3.3 and y < -12.0) or any((x - a) ** 2 + (y - b) ** 2 < 0.95 ** 2 for a, b in done):
            continue
        far = abs(x) > 8.6 and y < 8
        if far and R.random() < 0.6:
            continue
        done.append((x, y))
        kind = R.random()
        if kind < 0.42:
            fetos(x, y, 0.02, R.uniform(0.85, 1.25), deep if R.random() < 0.55 else light, 11)
        elif kind < 0.62:
            bola(x, y, 0.30, R.uniform(0.34, 0.52), light[len(done) % 2])
        elif kind < 0.86:
            roseta((x, y, 0.02), 9, 0.55, 0.22, light, rise=1.0, droop=0.8, nv=3)
            flores(x, y, 0.42, 9, petals[len(done) % 4], 0.38, 0.15)
        else:
            roseta((x, y, 0.02), 10, 0.95, 0.30, deep, rise=1.3, droop=1.0, nv=5)
    # --- os pormenores junto ao campo: vasos, a bancada das sementeiras e o depósito de cobre da rega -----------------------------------
    for (x, y) in ((-3.75, 13.6), (3.75, 13.6), (-3.75, 18.0), (3.75, 18.0), (-3.2, -13.4), (3.2, -13.4)):
        canto(x, y, 0.42, 0.62, light[0])
    bx = -6.95
    for k in range(5):
        box((0.17, 2.6, 0.05), (bx - 0.36 + k * 0.18, 0, 0.74), wood, bevel=0.01, seg=1)
    for y in (-1.15, 1.15):
        for x in (-0.36, 0.36):
            box((0.10, 0.10, 0.72), (bx + x, y, 0.36), wood, bevel=0.01, seg=1)
    for k in range(6):
        y = -1.05 + k * 0.42
        vaso((bx + (0.17 if k % 2 else -0.17), y, 0.77), 0.15, 0.22, clay if k % 3 else blue, soil, pri=1.2)
        roseta((bx + (0.17 if k % 2 else -0.17), y, 0.96), 7, 0.30, 0.13, light if k % 2 else deep, rise=1.2, droop=0.9, nv=3)
    tx, ty = 7.0, 0.1
    lathe([(0.0, 0.0), (0.62, 0.0), (0.62, 0.10), (0.52, 0.16), (0.52, 1.30), (0.58, 1.34), (0.58, 1.42), (0.40, 1.62), (0.14, 1.70), (0.0, 1.70)], (tx, ty, 0), copper, 26, pri=1.2)
    for z in (0.45, 0.95):
        torus(0.53, 0.03, (tx, ty, z), brass, seg=26, side=6)
    cyl(0.17, 0.05, (tx - 0.52, ty, 0.72), white, rot=(0, -PI / 2, 0), seg=18)
    tube([(tx, ty + 0.5, 0.35), (tx, ty + 1.1, 0.30), (tx, ty + 1.25, 0.12), (tx, ty + 3.2, 0.08)], 0.055, copper, seg=8)
    tube([(tx, ty - 0.5, 0.35), (tx, ty - 1.1, 0.30), (tx, ty - 1.25, 0.12), (tx, ty - 3.2, 0.08)], 0.055, copper, seg=8)
    torus(0.15, 0.022, (tx, ty + 1.15, 0.52), team[1] if False else brass, seg=16, side=6)
    # Cá em baixo: o carrinho de mão cheio de flores e os caixotes, um de cada lado do caminho.
    m = place((-4.5, -14.3, 0.0), (0, 0, 0.5))
    for s_ in (-1, 1):
        ripa_ = [(s_ * 0.34, -1.05, 0.62), (s_ * 0.30, 0.1, 0.40), (s_ * 0.10, 0.95, 0.24)]
        tube(ripa_, 0.035, wood, seg=6, steps=1, at=m)
        box((0.05, 0.05, 0.42), (s_ * 0.33, -0.42, 0.21), wood, bevel=0, at=m)
    prism([(-0.42, -0.55), (0.42, -0.55), (0.50, 0.48), (-0.50, 0.48)], 0.40, (0, 0, 0.46), blue, bevel=0.03, at=m)
    box((0.74, 0.86, 0.05), (0, -0.04, 0.87), soil, bevel=0, at=m)
    torus(0.24, 0.055, (0, 1.0, 0.25), mat("borracha", "#33312f", rough=0.8), rot=(0, PI / 2, 0), seg=20, side=8, at=m)
    q = m @ Vector((0, 0, 0.92))
    roseta(q, 8, 0.45, 0.20, light, rise=1.0, droop=0.8, nv=3)
    flores(q.x, q.y, q.z + 0.22, 12, petals[0], 0.34, 0.16)
    for (x, y, z, a) in ((4.35, -14.2, 0.0, 0.2), (5.05, -13.9, 0.0, -0.3), (4.65, -14.05, 0.46, 0.5)):
        m = place((x, y, z), (0, 0, a))
        for k in range(3):
            for s_ in (-1, 1):
                box((0.72, 0.035, 0.12), (0, s_ * 0.24, 0.07 + k * 0.15), wood, bevel=0, at=m)
                box((0.035, 0.50, 0.12), (s_ * 0.35, 0, 0.07 + k * 0.15), wood, bevel=0, at=m)
        box((0.66, 0.44, 0.05), (0, 0, 0.34), soil, bevel=0, at=m)
        for q in range(2):
            roseta(m @ Vector((-0.16 + 0.32 * q, 0, 0.36)), 8, 0.27, 0.16, light if q else deep, rise=0.95, droop=0.6, nv=3, tip=0.7)
    # Candeeiros de ferro no caminho do fundo.
    for x in (-2.75, 2.75):
        lathe([(0.0, 0.0), (0.16, 0.0), (0.14, 0.12), (0.05, 0.22), (0.045, 2.0), (0.10, 2.06), (0.0, 2.08)], (x, 14.0, 0), white, 12)
        ball(0.20, (x, 14.0, 2.26), mat("luz_quente", "#fff0c0", emit=1.6, tint=0), seg=14)
        torus(0.13, 0.03, (x, 14.0, 2.08), brass, seg=14, side=6)


# ================================================================================================
# GANCHO: o convés de um galeão, ao fim da tarde, com o mar à volta
# ================================================================================================
@arena
def recife(c):
    sky("#7fc4e8", "#ffd9a8", 0.85)
    sun((-0.52, -0.42, 0.62), "#ffd59a", 5.4, 0.03)
    deck = A.ladrilho("conves", "#c58a55", "#a56c3e", "#4a2d1b", 3.4, 0.34, 0.035, PI / 2, 0.37, 0.75, veio=0.34)
    dark = madeira("casco", "#7b4a2c", "#4e2c1a", grain="x", tint=0.18, grime=0.4)
    red = madeira("vermelho", "#b8452c", "#7f2b1c", grain="x", tint=0.12, grime=0.35, edge=0.5, edge_color="#e0b070")
    rail = madeira("corrimao", "#d9a263", "#a86f3c", grain="x", tint=0.12)
    plank = madeira("caixa", "#b07a48", "#7d5230", grain="x", tint=0.2, grime=0.4)
    brass = latao("latao", "#e8b04a", rough=0.28)
    iron = ferro_("ferro", "#4a4d55")
    rope = mat("corda", "#d8bd8a", "#a88a58", rough=0.9, noise=22, bump=0.4, bump_scale=70)
    cloth = mat("vela", "#fbf1dc", "#e8d6b4", rough=0.9, noise=2.0, tint=0.05)
    band = mat("risca", "#c8402c", "#a02f20", rough=0.9, noise=2.0)
    sea = mat("mar", "#1f9fb0", "#0f6f96", rough=0.18, noise=0.32, tint=0.0, spots=("#8fe6df", 0.55, 0.36), bump=0.5, bump_scale=1.4)
    foam = mat("espuma", "#f2fffb", "#bfeeea", rough=0.7, noise=1.6)
    rock = mat("rocha", "#b79a78", "#7a6450", rough=0.95, noise=2.0, tint=0.15, grime=0.4, spots=("#7fae5a", 1.2, 0.35))
    gold = mat("ouro", "#ffcf4a", "#e39a1f", rough=0.25, metal=0.8, noise=12, emit=0.12)
    luz = luzes()

    def topo(k, m, ln, side):
        if k % 3 == 0:                                   # um rolo de corda no cabeço
            q = m @ Vector((0, 0.42, 0.64))
            for i in range(3):
                torus(0.15 - 0.02 * i, 0.032, (q.x, q.y, q.z + 0.05 * i), rope, seg=12, side=5)
        else:                                            # as malaguetas da amurada
            for i in range(3):
                q = m @ Vector((ln * (-0.25 + 0.25 * i), 0.40, 0))
                lathe([(0.0, 0.54), (0.035, 0.54), (0.022, 0.70), (0.045, 0.78), (0.03, 0.90), (0.0, 0.92)], (q.x, q.y, 0), rail, 7)
    borda(c, 1.45, dark, red, plank, rail, luz, topo=topo, tampa=dark)
    postes(c, lambda q, side: (barril((q[0], q[1], 0), 0.27, 0.86, plank, brass, 14), ball(0.17, (q[0], q[1], 1.02), luz[side], seg=12, pri=1.2), torus(0.13, 0.03, (q[0], q[1], 0.88), brass, seg=12, side=5)))

    def meia(y):
        """Meia largura do casco."""
        if y > 6:
            t = min(1.0, (y - 6) / 23.0)
            return 9.7 * (1 - t ** 2.1) ** 0.62
        return 9.7 - max(0.0, -6 - y) * 0.16
    ys = [-20 + i * 1.75 for i in range(29)]
    side_ = [(meia(y), y) for y in ys if y < 28.9]
    hull = [(-x, y) for x, y in side_] + [(0, 29.0)] + side_[::-1]
    terreno(hull, [[tuple(p) for p in c.grow(0.45)]], 0.0, deck, 0.95)
    # A amurada: o casco para fora, o corrimão e as portinholas com os canhões.
    for s_ in (-1, 1):
        pts = [Vector((s_ * x, y, 0)) for x, y in side_] + [Vector((0, 29.0, 0))]
        for a, b in zip(pts, pts[1:]):
            d = b - a
            turn = math.atan2(d.y, d.x)
            q = (a + b) / 2
            box((d.length + 0.06, 0.20, 0.95), (q.x, q.y, 0.42), dark, rot=(0, 0, turn), bevel=0, pri=0.9)
            box((d.length + 0.08, 0.34, 0.12), (q.x, q.y, 0.94), rail, rot=(0, 0, turn), bevel=0.03, seg=1)
            box((d.length + 0.10, 0.26, 0.24), (q.x * 1.012, q.y * 1.006, -0.30), red, rot=(0, 0, turn), bevel=0)
            box((d.length + 0.08, 0.20, 2.6), (q.x * 1.004, q.y * 1.002, -1.6), dark, rot=(0, 0, turn), bevel=0, pri=0.7)
        for y in (-12.4, -7.8, -3.2, 1.4, 6.0, 10.6):
            x = s_ * (meia(y) - 1.35)
            m = place((x, y, 0), (0, 0, 0 if s_ > 0 else PI))
            box((1.0, 0.62, 0.26), (0, 0, 0.30), plank, bevel=0.03, seg=1, at=m)
            for a in (-0.32, 0.32):
                for b in (-0.36, 0.36):
                    cyl(0.17, 0.09, (a, b, 0.17), dark, rot=(PI / 2, 0, 0), seg=10, bevel=0, at=m)
            tube([(-0.62, 0, 0.60), (-0.45, 0, 0.60), (1.25, 0, 0.66)], 0.20, iron, seg=10, r_end=0.145, steps=1, at=m, pri=1.2)
            for a, r in ((-0.35, 0.225), (0.25, 0.20), (1.18, 0.175)):
                torus(r, 0.03, (a, 0, 0.62 + 0.02 * a), brass, rot=(0, PI / 2, 0), seg=12, side=4, at=m)
            if (y * s_) % 2 > 0.7:
                pilha((x - s_ * 0.2, y + 1.35, 0), 3, 0.13, iron)
    # O mar, com a espuma a abrir na proa.
    rect(-34, -26, 34, 78, -3.0, sea, 0.20)
    for s_ in (-1, 1):
        inner = [(s_ * (x + 0.05), y) for x, y in side_] + [(0, 29.3)]
        outer = [(s_ * (x + 0.7 + 1.1 * max(0, (28 - y) / 48) + 0.35 * math.sin(y * 1.7)), y - 0.4) for x, y in side_] + [(0, 30.4)]
        bm = bmesh.new()
        va, vb = [bm.verts.new((p[0], p[1], -2.94)) for p in inner], [bm.verts.new((p[0], p[1], -2.94)) for p in outer]
        for i in range(len(va) - 1):
            bm.faces.new((va[i], va[i + 1], vb[i + 1], vb[i]) if s_ < 0 else (va[i], vb[i], vb[i + 1], va[i + 1]))
        K.from_bm(bm, foam, "fixo", 0.4, 0.0, None, None)
    # Ilhotas ao longe.
    for (x, y, r) in ((-15.5, 44, 3.4), (-12.0, 47.5, 2.0), (16.0, 52, 4.2), (13.0, 40, 1.6), (-19, 31, 2.2), (19.5, 35, 2.4)):
        torus(r * 1.02, r * 0.16, (x, y, -2.98), foam, seg=16, side=4, scale=1.0)
        rocha((x, y, -3.0), r, rock, (1, 1, 0.9), 10)
        rocha((x + r * 0.7, y - r * 0.5, -3.0), r * 0.55, rock, (1, 1, 0.8), 8)
    # O castelo da proa: a parede com a porta, as escadas e a varanda.
    fy, h = 14.6, 1.55
    w = meia(fy) - 0.3
    box((2 * w, 0.3, h), (0, fy, h / 2), plank, bevel=0)
    top = [(-meia(y) + 0.25, y) for y in [fy + i * 1.6 for i in range(9)]] + [(0, 28.3)]
    terreno(top + [(-x, y) for x, y in top[-2::-1]], [], h, deck, 0.7)
    box((2 * w + 0.2, 0.5, 0.14), (0, fy - 0.05, h + 0.02), rail, bevel=0.03, seg=1)
    for x in (-1, 1):
        for i in range(6):
            box((1.35, 0.34, 0.16), (x * (w - 1.0), fy - 1.75 + i * 0.32, 0.12 + i * 0.26), plank, bevel=0)
            box((0.10, 0.36, 0.30), (x * (w - 1.75), fy - 1.75 + i * 0.32, 0.12 + i * 0.26), red, bevel=0)
    for i in range(15):
        x = -w + 0.3 + i * (2 * w - 0.6) / 14
        if abs(abs(x) - (w - 1.0)) > 0.75:
            lathe([(0.05, h), (0.07, h + 0.12), (0.035, h + 0.3), (0.06, h + 0.45), (0.05, h + 0.60)], (x, fy, 0), rail, 7)
    box((2 * w - 3.6, 0.20, 0.10), (0, fy, h + 0.64), rail, bevel=0.03, seg=1)
    lathe([(0.0, -0.02), (0.72, 0.0), (0.72, 0.08), (0.60, 0.10)], (0, fy - 0.17, 0.85), brass, 20, rot=(PI / 2, 0, 0))
    box((1.0, 0.12, 1.15), (0, fy - 0.17, 0.62), dark, bevel=0.04, seg=1)
    # O mastro com a vela às riscas e a âncora, e as enxárcias.
    my = 18.2
    tube([(0, my, 0), (0, my, 7), (0, my, 15)], 0.40, plank, seg=12, r_end=0.26, steps=2)
    for z in (1.9, 3.2, 4.3):
        torus(0.41, 0.06, (0, my, z), brass, seg=14, side=5)
    for z, l in ((4.1, 6.6), (10.4, 5.2)):
        tube([(-l, my - 0.45, z), (0, my - 0.45, z + 0.1), (l, my - 0.45, z)], 0.16, dark, seg=8, r_end=0.10, steps=3)
    for i in range(9):
        u0, u1 = i / 9, (i + 1) / 9

        def pano(u, v, u0=u0, u1=u1):
            a = u0 + (u1 - u0) * u
            return ((a - 0.5) * (12.6 - 2.6 * v), my - 0.55 - 1.7 * math.sin(PI * a) ** 0.6 * math.sin(PI * (0.12 + 0.88 * v)) ** 0.8, 4.3 + 6.0 * v)
        sheet(pano, 3, 8, band if i % 2 else cloth, group="folhas", sway=0.25, pri=1.1)
    # A âncora do capitão, cosida na vela.
    ay = my - 2.45
    ink = mat("tinta_vela", "#3a2a26", "#2a1d1a", rough=0.9)
    tube([(0, ay, 5.4), (0, ay, 7.6)], 0.14, ink, seg=6, steps=1)
    tube([(0.95 * math.cos(PI * (1.12 + 0.76 * i / 12)), ay + 0.05, 6.35 + 1.05 * math.sin(PI * (1.12 + 0.76 * i / 12))) for i in range(13)], 0.14, ink, seg=6, steps=1)
    tube([(-0.55, ay, 7.15), (0.55, ay, 7.15)], 0.11, ink, seg=6, steps=1)
    torus(0.24, 0.08, (0, ay, 7.85), ink, rot=(PI / 2, 0, 0), seg=14, side=5)
    for s_ in (-1, 1):
        for i in range(5):
            verga((s_ * (meia(13 + i * 1.1) - 0.05), 13 + i * 1.1, 1.0), (s_ * 0.3, my, 12.5), 0.030, rope)
        for k in range(1, 11):
            t = k / 14
            a = Vector((s_ * (meia(13) - 0.05), 13, 1.0)).lerp(Vector((s_ * 0.3, my, 12.5)), t)
            b = Vector((s_ * (meia(17.4) - 0.05), 17.4, 1.0)).lerp(Vector((s_ * 0.3, my, 12.5)), t)
            verga(a, b, 0.030, rope, seg=5)
    tube([(0, 26.5, h), (0, 32.0, h + 2.4)], 0.24, plank, seg=9, r_end=0.12, steps=1)
    # A carga: barris, caixotes, a arca com o ouro, a escotilha e a roda do leme cá em baixo.
    for (x, y, r, z) in ((-7.6, 12.6, 0.42, 0), (-6.7, 13.0, 0.40, 0), (-7.2, 12.0, 0.40, 0), (7.7, 12.4, 0.42, 0), (6.9, 12.0, 0.38, 0), (-8.0, -10.2, 0.42, 0), (8.1, -9.9, 0.42, 0), (7.3, -10.4, 0.40, 0), (-5.4, -13.6, 0.42, 0), (-4.7, -14.2, 0.40, 0)):
        barril((x, y, z), r, r * 2.3, plank, iron, 12)
    for (x, y, s_, t, z) in ((-5.8, 13.2, 0.8, 0.2, 0), (5.7, 13.1, 0.9, -0.2, 0), (5.75, 13.1, 0.6, 0.4, 0.9), (5.2, -13.4, 0.95, 0.3, 0), (6.1, -13.0, 0.8, -0.2, 0), (5.5, -13.3, 0.62, 0.7, 0.95), (-8.3, 3.7, 0.7, 0.1, 0), (8.3, 3.7, 0.7, -0.1, 0)):
        caixote((x, y, z), s_, plank, dark, t)
    m = place((2.6, 13.35, 0), (0, 0, -0.35))
    box((1.25, 0.75, 0.50), (0, 0, 0.25), red, bevel=0.02, seg=1, at=m)
    ball(0.34, (0, 0, 0.46), gold, scale=(1.6, 0.95, 0.65), seg=12, rough=0.25, at=m)
    box((1.27, 0.80, 0.16), (0, 0.52, 0.86), red, rot=(1.05, 0, 0), bevel=0.05, seg=1, at=m)
    for x in (-0.45, 0.45):
        box((0.10, 0.80, 0.54), (x, 0, 0.26), brass, bevel=0, at=m)
    rect(-1.6, -16.2, 1.6, -13.6, 0.03, dark, 0.8)
    for i in range(7):
        box((3.2, 0.10, 0.12), (0, -16.0 + i * 0.37, 0.09), plank, bevel=0)
        box((0.10, 2.6, 0.12), (-1.5 + i * 0.5, -14.9, 0.12), plank, bevel=0)
    wy = -18.0
    box((0.9, 0.35, 1.2), (0, wy, 0.6), dark, bevel=0.04, seg=1)
    torus(0.78, 0.07, (0, wy + 0.3, 1.45), rail, rot=(PI / 2, 0, 0), seg=22, side=6)
    for i in range(8):
        a = i * PI / 4
        tube([(0.12 * math.cos(a), wy + 0.3, 1.45 + 0.12 * math.sin(a)), (1.08 * math.cos(a), wy + 0.3, 1.45 + 1.08 * math.sin(a))], 0.045, rail, seg=6, steps=1)
    lathe([(0.0, 0.0), (0.2, 0.0), (0.16, 0.12), (0.0, 0.16)], (0, wy + 0.26, 1.45), brass, 12, rot=(-PI / 2, 0, 0))


def ferro_(name, c, **k):
    return K.ferro(name, c, **k)


# ================================================================================================
# ROSCA: a oficina do relógio, com o mostrador gigante e as rodas à vista
# ================================================================================================
@arena
def oficina(c):
    sky("#fff0dc", "#a99a8a", 0.70)
    sun((-0.40, -0.46, 0.92), "#fff0d6", 3.7, 0.10)
    floor = A.ladrilho("chapa", "#5f7488", "#4c6076", "#2a3643", 1.9, 1.9, 0.05, 0.0, 0.0, 0.5, 0.35, sujo=0.3)
    wood = A.ladrilho("soalho", "#ad8560", "#8d6a4a", "#3e2c1e", 2.8, 0.36, 0.035, 0.0, 0.4, 0.75, veio=0.3)
    brick = A.ladrilho("tijolo_parede", "#b5603e", "#96492f", "#5a3324", 0.62, 0.24, 0.035, 0.0, 0.5, 0.9, sujo=0.35)
    blue = tinta("azul", "#2f74b8", "#235a92", edge_color="#c9d6e0", grime=0.4)
    navy = tinta("marinho", "#27405c", "#1c2f45", edge_color="#8fa6ba", grime=0.4)
    brass = latao("latao", "#eab043", rough=0.28)
    copper = mat("cobre", "#d9824a", "#a05a30", rough=0.3, metal=0.85, noise=6, edge=0.4, grime=0.3)
    steel = aco("aco", "#aab6c0", rough=0.34, edge=0.4)
    dark = ferro_("ferro", "#3a4049")
    red = tinta("vermelho", "#d2452f", "#a83322", edge_color="#f0c8a0", grime=0.35)
    yellow = tinta("amarelo", "#ffc21a", "#e09a10", edge_color="#5a4a20", grime=0.35)
    plank = madeira("tabua", "#bb8450", "#8a5a32", grain="x", tint=0.18, grime=0.35)
    dial = mat("mostrador", "#fff3d2", "#f4dda6", rough=0.6, noise=1.4, emit=0.75, tint=0)
    glass = mat("janela", "#ffe3a0", "#ffc566", emit=0.9, noise=1.2, tint=0.2)
    lamp_ = mat("lampada", "#fff2c8", emit=1.8, tint=0)
    luz = luzes()

    def topo(k, m, ln, side):
        for y, r in ((0.32, 0.055), (0.46, 0.040)):
            tube([(-ln / 2, y, 0.70), (ln / 2, y, 0.70)], r, copper if y < 0.4 else steel, seg=7, steps=1, at=m)
        if k % 3 == 0:
            torus(0.15, 0.028, (0, 0.34, 0.94), red, seg=14, side=5, at=m)
            cyl(0.03, 0.24, (0, 0.34, 0.82), steel, seg=8, bevel=0, at=m)
            for a in (0, PI / 2):
                box((0.28, 0.03, 0.02), (0, 0.34, 0.94), red, rot=(0, 0, a), bevel=0, at=m)
        elif k % 3 == 1:
            lathe([(0.0, 0.0), (0.14, 0.0), (0.14, 0.07), (0.11, 0.09)], (0.1, 0.34, 0.80), brass, 14, at=m)
            lathe([(0.0, 0.085), (0.11, 0.085)], (0.1, 0.34, 0.80), dial, 14, at=m)
    borda(c, 1.40, dark, blue, navy, brass, luz, topo=topo, tampa=navy)

    def poste(q, side):
        prism([(0.25 * math.cos(PI * i / 3), 0.25 * math.sin(PI * i / 3)) for i in range(6)], 0.24, (q[0], q[1], 0.12), steel, bevel=0.02)
        lathe([(0.15, 0.2), (0.15, 0.80), (0.24, 0.82), (0.24, 0.94), (0.0, 0.96)], q, brass, 12, pri=1.2)
        for z in (0.32, 0.44, 0.56, 0.68):
            torus(0.155, 0.022, (q[0], q[1], z), steel, seg=12, side=4)
        ball(0.15, (q[0], q[1], 1.06), luz[side], seg=12, pri=1.2)
    postes(c, poste)
    faixa(c.grow(0.55), c.grow(2.2), 0.0, floor, pri=1.0)
    terreno([(-14, -22), (14, -22), (14, 17.2), (-14, 17.2)], [[tuple(p) for p in c.grow(2.15)]], -0.01, wood, 0.75)
    haz = A.ladrilho("aviso", "#ffc21a", "#ffc21a", "#26292e", 0.42, 3.0, 0.30, 0.785, 0.0, 0.6, bump=0)
    faixa(c.grow(2.05), c.grow(2.32), 0.006, haz, pri=1.0)

    def roda(x, y, z, r, n, m, th=0.22, rot=(0, 0, 0), spokes=5):
        t = place((x, y, z), rot)
        gear(r, n, th, (0, 0, 0), m, hole=0.62, spokes=spokes, at=t)
        lathe([(0.0, 0.0), (r * 0.24, 0.0), (r * 0.24, th * 0.8), (r * 0.12, th * 1.15), (0.0, th * 1.15)], (0, 0, 0), steel, 14, at=t)
    # A parede do fundo com o relógio.
    wy = 17.2
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in ((-14, wy, 0), (14, wy, 0), (14, wy, 12), (-14, wy, 12))]
    bm.faces.new(vs)
    wall = A.K.from_bm(bm, parede("tijolos", "#b77a5c", "#96604a", "#6b4c3c", 0.80, 0.30), "fixo", 0.8, 0.0, None, None)
    del wall, brick
    box((28, 0.4, 0.5), (0, wy - 0.1, 0.25), navy, bevel=0.03, seg=1)
    for x in (-13.5, -9.0, -4.9, 4.9, 9.0, 13.5):
        box((0.5, 0.5, 12), (x, wy - 0.1, 6), navy, bevel=0.03, seg=1, pri=0.8)
        for z in (1.0, 3.0, 5.0, 7.0):
            for s_ in (-0.15, 0.15):
                ball(0.05, (x + s_, wy - 0.36, z), steel, seg=6)
    cz, cr = 4.9, 3.75
    face = place((0, wy - 0.25, cz), (PI / 2, 0, 0))
    lathe([(0.0, 0.10), (cr * 0.90, 0.10)], (0, 0, 0), dial, 48, at=face, pri=1.2)
    lathe([(cr * 0.88, 0.0), (cr * 0.88, 0.30), (cr * 0.94, 0.42), (cr, 0.40), (cr * 1.04, 0.20), (cr * 1.04, 0.0)], (0, 0, 0), brass, 48, at=face, pri=1.2)
    lathe([(cr * 0.60, 0.0), (cr * 0.60, 0.14), (cr * 0.62, 0.14), (cr * 0.62, 0.0)], (0, 0, 0), brass, 40, at=face)
    for k in range(12):
        a = k * PI / 6
        big = k % 3 == 0
        box((0.20 if big else 0.11, 0.62 if big else 0.40, 0.08), (math.sin(a) * cr * 0.75, math.cos(a) * cr * 0.75, 0.16), dark, rot=(0, 0, -a), bevel=0, at=face, pri=1.2)
    for a, l, w in ((-0.9, 1.7, 0.20), (0.62, 2.5, 0.13)):
        prism([(-w, -0.45), (w, -0.45), (w * 0.8, l * 0.8), (0, l), (-w * 0.8, l * 0.8)], 0.07, (0, 0, 0.24 if l < 2 else 0.33), navy, rot=(0, 0, -a), bevel=0, at=face, pri=1.2)
    lathe([(0.0, 0.5), (0.24, 0.46), (0.28, 0.2)], (0, 0, 0), brass, 16, at=face)
    for (x, z, r, n, m) in ((-6.6, 5.9, 1.55, 14, brass), (-7.4, 3.1, 1.15, 11, copper), (6.7, 5.6, 1.75, 16, brass), (7.6, 2.7, 1.05, 10, steel), (11.2, 5.0, 1.5, 14, copper), (-11.2, 4.8, 1.7, 15, steel)):
        roda(x, wy - 0.35, z, r, n, m, 0.26, (PI / 2, R.random(), 0))
    for x in (-11.2, 11.2):
        box((1.7, 0.1, 2.2), (x, wy - 0.1, 8.6), glass, bevel=0)
        for i in range(3):
            box((0.07, 0.16, 2.2), (x - 0.57 + i * 0.57, wy - 0.12, 8.6), navy, bevel=0)
    for (z, r, m) in ((1.35, 0.16, copper), (1.80, 0.10, steel), (9.6, 0.22, copper)):
        tube([(-13.8, wy - 0.45, z), (13.8, wy - 0.45, z)], r, m, seg=8, steps=1)
    # O tapete rolante, com as peças a passar.
    by = 14.35
    box((13.5, 1.0, 0.14), (0, by, 0.86), dark, bevel=0.03, seg=1)
    for s_ in (-0.56, 0.56):
        box((13.7, 0.10, 0.26), (0, by + s_, 0.84), yellow, bevel=0.02, seg=1)
    for i in range(8):
        for s_ in (-0.42, 0.42):
            box((0.14, 0.14, 0.75), (-6.3 + i * 1.8, by + s_, 0.38), blue, bevel=0)
    for i, x in enumerate((-5.6, -3.4, -1.2, 1.0, 3.3, 5.5)):
        if i % 3 == 0:
            roda(x, by, 0.96, 0.44, 10, brass, 0.18)
        elif i % 3 == 1:
            caixote((x, by, 0.93), 0.62, plank, dark, R.uniform(-0.3, 0.3), 0.5)
        else:
            lathe([(0.0, 0.0), (0.26, 0.0), (0.26, 0.34), (0.16, 0.40), (0.16, 0.62), (0.0, 0.62)], (x, by, 0.93), steel, 12)
    # As bancadas, os armários e as rodas grandes metidas no chão, dos dois lados.
    for (x, y, r, n, m) in ((-9.0, 9.2, 1.9, 16, brass), (9.1, 9.0, 1.9, 16, steel), (-10.2, 6.1, 1.25, 11, copper), (10.3, 5.9, 1.25, 11, brass), (-7.9, -12.8, 1.6, 14, steel), (7.9, -13.0, 1.6, 14, copper)):
        lathe([(r * 1.10, 0.0), (r * 1.22, 0.0), (r * 1.22, 0.10), (r * 1.10, 0.10)], (x, y, 0), navy, 24)
        roda(x, y, 0.02, r, n, m, 0.20)
    for s_ in (-1, 1):
        x = s_ * 9.15
        box((1.1, 3.4, 0.12), (x, 0, 0.92), plank, bevel=0.02, seg=1)
        for y in (-1.5, 1.5):
            for d in (-0.42, 0.42):
                box((0.12, 0.12, 0.88), (x + d, y, 0.44), dark, bevel=0)
        box((0.7, 0.9, 0.62), (x, -1.0, 0.42), red, bevel=0.02, seg=1)
        for i in range(3):
            box((0.72, 0.80, 0.03), (x, -1.0, 0.25 + i * 0.18), steel, bevel=0)
        lathe([(0.0, 0.0), (0.16, 0.0), (0.14, 0.05), (0.03, 0.07), (0.03, 0.55)], (x + 0.2 * s_, 1.2, 0.98), brass, 10)
        lathe([(0.03, 0.72), (0.17, 0.52), (0.15, 0.52), (0.0, 0.60)], (x + 0.2 * s_, 1.2, 0.98), yellow, 12)
        ball(0.08, (x + 0.2 * s_, 1.2, 1.50), lamp_, seg=8)
        box((0.34, 0.20, 0.24), (x, 0.35, 1.10), blue, bevel=0.03, seg=1)
        cyl(0.05, 0.42, (x, 0.35, 1.20), steel, rot=(0, PI / 2, 0), seg=8, bevel=0)
        roda(x - 0.1, -0.9, 0.98, 0.26, 8, brass, 0.10)
        for i, (dx, dy) in enumerate(((0.0, 4.2), (0.1, 5.1), (-0.1, -3.6), (0.05, -4.6))):
            if i % 2:
                barril((x + dx, dy, 0), 0.40, 1.05, blue if s_ > 0 else red, steel, 12)
            else:
                caixote((x + dx, dy, 0), 0.85, plank, dark, 0.2 * s_)
    # Parafusos do tamanho de um robô, e porcas.
    for (x, y, t, r) in ((-4.7, -14.1, 1.9, 0.30), (4.9, -14.3, 1.2, 0.30), (-6.0, 13.0, 0.3, 0.26), (6.1, 12.9, 2.7, 0.26)):
        m = place((x, y, r * 1.6), (0, PI / 2, t))
        prism([(r * 1.7 * math.cos(PI * i / 3), r * 1.7 * math.sin(PI * i / 3)) for i in range(6)], r * 1.1, (0, 0, -r * 2.8), steel, bevel=0.03, at=m)
        cyl(r, r * 5.0, (0, 0, 0), brass, seg=12, bevel=0.02, at=m)
        for i in range(7):
            torus(r * 1.02, r * 0.14, (0, 0, -r * 1.6 + i * r * 0.60), brass, seg=12, side=4, at=m)
    for (x, y, m) in ((-3.4, -13.3, brass), (3.3, -13.4, steel), (5.7, -13.0, brass)):
        prism([(0.36 * math.cos(PI * i / 3), 0.36 * math.sin(PI * i / 3)) for i in range(6)], 0.26, (x, y, 0.14), m, bevel=0.03)
        lathe([(0.0, 0.0), (0.18, 0.0)], (x, y, 0.275), dark, 12)


def parede(name, c1, c2, junta, w, h, gap=0.04):
    """Uma parede de tijolo de pé: o mesmo que `ladrilho`, com x ao longo e z para cima."""
    m = A.ladrilho(name, c1, c2, junta, w, h, gap, 0.0, 0.5, 0.9, sujo=0.30)
    for n in m.node_tree.nodes:
        if n.type == "MAPPING" and n.inputs["Scale"].default_value[1] == 1.0:
            n.inputs["Rotation"].default_value = (-PI / 2, 0, 0)
    return m


# ================================================================================================
# BIT: a garagem dele, com o circuito montado na rua
# ================================================================================================
@arena
def treino(c):
    sky("#93cbf2", "#e8efd8", 0.85)
    sun((-0.40, -0.52, 0.86), "#fff0cc", 5.0, 0.03)
    greens = verdes()
    tar = mat("asfalto", "#8d9298", "#767b83", rough=0.95, noise=7, tint=0.0, bump=0.3, bump_scale=60)
    slab = A.ladrilho("cimento", "#d6d0c4", "#c3bcae", "#8f8a7e", 2.4, 2.4, 0.05, 0.0, 0.0, 0.9, sujo=0.18)
    grass = mat("relvado", "#79b552", "#57933f", rough=0.95, noise=2.2, tint=0.05, spots=("#93c869", 5.0, 0.42))
    cream = tinta("creme", "#f4ecdc", "#dfd3bd", edge_color="#b9a88a", grime=0.3)
    teal = tinta("verde_bit", "#16a392", "#0f7c70", edge_color="#e8fff8", grime=0.3)
    orange = tinta("laranja", "#ff8a34", "#e06a18", edge_color="#fff0d8", grime=0.3)
    dark = ferro_("ferro", "#3c424b")
    steel = aco("aco", "#b4bcc4", rough=0.36)
    rubber = mat("borracha", "#33363b", "#24262a", rough=0.9, noise=8)
    plank = madeira("tabua", "#cf9a62", "#a06d3e", grain="x", tint=0.18, grime=0.25)
    fence = madeira("cerca", "#e6d9c2", "#c9b696", grain="z", tint=0.12, grime=0.3)
    roof = telhas("telhas", "#2f9c90", "#23776f")
    siding = parede("ripas_casa", "#f3e6cc", "#e8d7b6", "#c7b48f", 6.0, 0.34, 0.03)
    white = tinta("branco", "#fbfaf4", "#e6e2d6", edge_color="#b8b0a0")
    yellow = tinta("amarelo", "#ffd23c", "#efb01c")
    card = mat("cartao", "#c9955e", "#a9763f", rough=0.9, noise=5, tint=0.12)
    screen = mat("ecra", "#8ffbe8", "#4fe0cf", emit=1.1, noise=2, tint=0)
    warm = mat("quente", "#ffe2a0", "#ffc870", emit=1.0, noise=1.0, tint=0)
    lamp_ = mat("lampada", "#fff4cf", emit=2.0, tint=0)
    luz = luzes()

    def topo(k, m, ln, side):
        box((ln - 0.10, 0.34, 0.16), (0, 0.36, 0.70), teal if k % 2 else orange, bevel=0.05, seg=1, at=m)
        for x in (-0.36, 0.0, 0.36):
            box((0.17, 0.36, 0.03), (x * ln, 0.36, 0.785), white, bevel=0, at=m)
    borda(c, 1.55, dark, cream, teal, orange, luz, topo=topo, tampa=cream)

    def poste(q, side):
        for i in range(3):
            pneu((q[0], q[1], 0.15 + i * 0.27), 0.42, rubber if i != 1 else white)
        lathe([(0.0, 0.84), (0.20, 0.84), (0.14, 0.94), (0.0, 0.96)], q, orange, 12)
        ball(0.15, (q[0], q[1], 1.06), luz[side], seg=12, pri=1.2)
    postes(c, poste, 0.38)
    faixa(c.grow(0.55), c.grow(2.6), 0.0, slab, pri=1.0)
    terreno([(-15, -24), (15, -24), (15, 26), (-15, 26)], [[tuple(p) for p in c.grow(2.55)]], -0.02, grass, 0.45)
    rect(-3.6, 13.6, 3.6, 17.4, 0.008, slab, 0.9)
    rect(-15, -23, 15, -16.6, 0.004, tar, 0.6)
    rect(-3.2, -17, 3.2, -13.6, 0.010, slab, 0.8)
    for i in range(12):
        rect(-14 + i * 2.5, -20.1, -12.7 + i * 2.5, -19.85, 0.012, white, 0.7)
    lancil(c, 2.62, white, 0.16, lambda x, y: abs(x) < 3.6 and abs(y) > 13.0)
    # A casa: a parede de ripas, a porta da garagem aberta e o telhado virado para cá.
    hy = 18.2
    for x0, x1, z0, z1 in ((-12, -2.9, 0, 4.2), (2.9, 12, 0, 4.2), (-2.9, 2.9, 3.3, 4.2)):
        bm = bmesh.new()
        bm.faces.new([bm.verts.new(p) for p in ((x0, hy, z0), (x1, hy, z0), (x1, hy, z1), (x0, hy, z1))])
        K.from_bm(bm, siding, "fixo", 1.0, 0.0, None, None)
    box((24.2, 0.3, 0.4), (0, hy - 0.05, 0.2), slab, bevel=0.02, seg=1)
    bm = bmesh.new()
    for z0, y0, z1, y1 in ((4.0, hy - 1.0, 9.6, hy + 6.2),):
        bm.faces.new([bm.verts.new(p) for p in ((-13, y0, z0), (13, y0, z0), (13, y1, z1), (-13, y1, z1))])
    K.from_bm(bm, roof, "fixo", 0.75, 0.0, None, None)
    box((26.2, 0.18, 0.24), (0, hy - 1.05, 3.98), white, bevel=0.03, seg=1)
    # A empena por cima da garagem, com a janela redonda e as luzinhas.
    prism([(-3.9, 0), (3.9, 0), (0, 3.0)], 0.35, (0, hy - 0.95, 3.95), cream, rot=(PI / 2, 0, 0), bevel=0.02)
    for s_ in (-1, 1):
        box((5.1, 0.62, 0.20), (s_ * 2.0, hy - 1.0, 5.58), teal, rot=(0, s_ * 0.655, 0), bevel=0.04, seg=1)
        bm = bmesh.new()
        pts = [(0, hy - 0.8, 7.05), (s_ * 4.1, hy - 0.8, 3.95), (s_ * 4.1, hy + 0.6, 4.6), (0, hy + 3.4, 7.05)]
        f = bm.faces.new([bm.verts.new(p) for p in (pts if s_ < 0 else pts[::-1])])
        f.normal_update()
        if f.normal.z < 0:
            f.normal_flip()
        K.from_bm(bm, roof, "fixo", 0.8, 0.0, None, None)
    torus(0.72, 0.12, (0, hy - 1.18, 5.15), teal, rot=(PI / 2, 0, 0), seg=24, side=6)
    lathe([(0.0, 0.0), (0.70, 0.0)], (0, hy - 1.16, 5.15), warm, 24, rot=(PI / 2, 0, 0))
    for a in (0, PI / 2):
        box((1.4, 0.06, 0.06), (0, hy - 1.2, 5.15), teal, rot=(0, a, 0), bevel=0)
    # Lá dentro da garagem: a bancada, as prateleiras, a mota do BIT.
    box((5.8, 0.1, 3.3), (0, hy + 4.0, 1.65), mat("fundo_garagem", "#d9b98c", "#b8935f", rough=0.9, noise=2), bevel=0)
    for s_ in (-1, 1):
        box((0.1, 4.0, 3.3), (s_ * 2.9, hy + 2.0, 1.65), mat("fundo_garagem", "#d9b98c", "#b8935f"), bevel=0)
        box((0.34, 0.5, 3.4), (s_ * 3.05, hy - 0.05, 1.7), white, bevel=0.03, seg=1)
    rect(-2.9, hy - 0.2, 2.9, hy + 4.0, 0.012, slab, 0.7)
    for i in range(4):
        box((5.7, 0.08, 0.34), (0, hy + 0.05 + i * 0.22, 3.22 - i * 0.02), teal, rot=(1.2, 0, 0), bevel=0.02, seg=1)
    K.lamp((0, hy + 1.6, 3.0), "#ffd9a0", 160, 0.8, to=(0, hy + 2.0, 0.5), wide=2.4)
    box((4.6, 0.9, 0.10), (0, hy + 3.2, 1.0), plank, bevel=0.02, seg=1)
    for x in (-1.6, 0.0, 1.5):
        box((0.8, 0.12, 0.55), (x, hy + 3.4, 1.42), dark, bevel=0.03, seg=1)
        box((0.70, 0.02, 0.45), (x, hy + 3.33, 1.42), screen, bevel=0)
    m = place((1.1, hy - 1.6, 0.0), (0, 0, 0.5))
    prism([(-1.05, 0.0), (-0.7, 0.30), (0.3, 0.38), (1.15, 0.12), (1.25, -0.05), (0.4, -0.16), (-0.9, -0.16)], 0.46, (0, 0.0, 0.62), teal, rot=(PI / 2, 0, 0), bevel=0.05, at=m, pri=1.3)
    box((0.75, 0.40, 0.12), (-0.25, 0, 1.02), dark, bevel=0.05, seg=1, at=m)
    for x in (-0.80, 0.85):
        lathe([(0.0, 0.0), (0.24, 0.0), (0.32, 0.10), (0.26, 0.20), (0.0, 0.22)], (x, 0, 0.18), orange, 16, at=m)
        lathe([(0.0, 0.0), (0.20, 0.0)], (x, 0, 0.17), screen, 16, rot=(PI, 0, 0), at=m)
    tube([(0.75, -0.42, 1.25), (0.80, 0, 1.18), (0.75, 0.42, 1.25)], 0.035, steel, seg=6, at=m)
    # As bandeirinhas e as luzes, da casa aos postes.
    for s_ in (-1, 1):
        a, b = Vector((s_ * 3.7, hy - 1.1, 4.3)), Vector((s_ * 9.4, 8.6, 3.5))
        tube([(b.x, b.y, 0), (b.x, b.y, 3.6)], 0.075, white, seg=8, steps=1)
        ball(0.12, (b.x, b.y, 3.68), orange, seg=8)
        verga(a, b, 0.018, dark, 14, 0.75, 4)
        for i in range(1, 14):
            q = a.lerp(b, i / 14) - Vector((0, 0, 0.75 * math.sin(PI * i / 14)))
            d = (b - a).normalized() * 0.17
            col = (teal, orange, yellow, white)[i % 4]
            bm = bmesh.new()
            bm.faces.new([bm.verts.new(p) for p in (q - d, q + d, q - Vector((0, 0, 0.42)))])
            K.from_bm(bm, col, "folhas", 1.1, 0.5, None, None)
            K.PARTS[-1][0].data["folha"] = True
        # Janelas da casa, com floreira.
        x = s_ * 7.6
        box((2.4, 0.10, 1.7), (x, hy - 0.06, 2.2), warm, bevel=0)
        for i in range(4):
            box((0.09, 0.18, 1.75), (x - 1.2 + i * 0.8, hy - 0.10, 2.2), white, bevel=0)
        for z in (1.35, 2.2, 3.05):
            box((2.55, 0.18, 0.10), (x, hy - 0.10, z), white, bevel=0)
        box((2.6, 0.42, 0.34), (x, hy - 0.30, 1.12), plank, bevel=0.02, seg=1)
        for i in range(6):
            roseta((x - 1.05 + i * 0.42, hy - 0.32, 1.26), 7, 0.34, 0.17, [greens[1], greens[3]], rise=0.95, droop=0.7, nv=3)
        # A cerca do quintal.
        for i in range(24):
            y = -13.0 + i * 1.28
            box((0.10, 1.18, 1.35 + 0.0 * i), (s_ * 12.4, y, 0.68), fence, bevel=0.01, seg=1, pri=0.7)
    # O material de treino: cones, pneus, caixas, rampa, cesto, carrinho das ferramentas.
    for (x, y) in ((-7.9, 11.6), (7.9, 11.4), (-9.5, 4.5), (9.5, 4.2), (-9.3, -6.0), (9.4, -6.4), (-3.9, -13.4), (3.9, -13.4), (-4.4, 14.2), (4.4, 14.2)):
        box((0.52, 0.52, 0.06), (x, y, 0.03), orange, bevel=0.02, seg=1)
        lathe([(0.20, 0.05), (0.15, 0.25)], (x, y, 0), orange, 12)
        lathe([(0.15, 0.25), (0.105, 0.42)], (x, y, 0), white, 12)
        lathe([(0.105, 0.42), (0.04, 0.68), (0.0, 0.69)], (x, y, 0), orange, 12)
    for (x, y, n, m) in ((-9.6, 8.4, 4, rubber), (-10.4, 7.6, 2, rubber), (9.7, 8.1, 3, rubber), (10.4, 9.0, 4, rubber), (-6.3, -13.4, 3, rubber), (6.5, -14.4, 2, rubber)):
        for i in range(n):
            pneu((x + R.uniform(-0.04, 0.04), y, 0.16 + i * 0.29), 0.50, m)
    for (x, y, s_, t, z) in ((-7.9, 14.9, 1.0, 0.2, 0), (-6.9, 15.4, 0.8, -0.3, 0), (-7.6, 15.0, 0.65, 0.5, 1.0), (8.4, 14.6, 0.9, 0.1, 0), (-5.1, -14.6, 0.85, 0.3, 0), (-9.9, -9.0, 0.9, 0.1, 0), (-9.8, -9.0, 0.6, 0.6, 0.9)):
        box((s_, s_ * 0.86, s_ * 0.8), (x, y, z + s_ * 0.4), card, rot=(0, 0, t), bevel=0.015, seg=1)
        box((s_ * 0.16, s_ * 0.88, s_ * 0.82), (x, y, z + s_ * 0.4), cream, rot=(0, 0, t), bevel=0)
    m = place((9.2, -0.4, 0), (0, 0, 0.0))
    prism([(-1.7, 0.0), (1.5, 0.0), (1.5, 1.15), (1.15, 1.15), (0.5, 0.62), (-0.4, 0.20), (-1.7, 0.03)], 2.0, (0, 0, 0), plank, rot=(PI / 2, 0, PI / 2), bevel=0.01, at=m)
    for s_ in (-0.98, 0.98):
        box((0.06, 3.2, 0.10), (s_, 0.0, 0.05), teal, bevel=0, at=m)
    m = place((-9.3, -0.6, 0), (0, 0, 0))
    box((0.9, 1.5, 0.95), (0, 0, 0.62), orange, bevel=0.04, seg=1, at=m, pri=1.2)
    for i in range(4):
        box((0.93, 1.36, 0.03), (0, 0, 0.28 + i * 0.21), dark, bevel=0, at=m)
    box((0.98, 1.6, 0.08), (0, 0, 1.12), steel, bevel=0.02, seg=1, at=m)
    for (a, b, l) in ((-0.2, -0.4, 0.5), (0.1, 0.1, 0.6), (-0.1, 0.5, 0.4)):
        box((0.07, l, 0.05), (a, b, 1.19), steel if l > 0.45 else teal, rot=(0, 0, a), bevel=0.01, seg=1, at=m)
    tube([(-10.6, 11.2, 0), (-10.6, 11.2, 4.1)], 0.10, dark, seg=8, steps=1)
    box((0.10, 1.9, 1.25), (-10.35, 11.2, 4.2), white, rot=(0, 0.0, 0), bevel=0.03, seg=1)
    box((0.12, 0.75, 0.55), (-10.33, 11.2, 4.0), orange, bevel=0)
    torus(0.42, 0.035, (-9.85, 11.2, 3.70), orange, seg=18, side=5)
    # Árvores e arbustos à volta.
    trunk = mat("tronco", "#8a6a48", "#5a4128", rough=0.9, noise=9)
    for (x, y, h, r) in ((-13.6, 14.5, 3.2, 2.0), (13.8, 13.2, 3.4, 2.1), (-14.0, 4.0, 3.0, 1.8), (14.0, 2.0, 3.0, 1.9), (13.6, -9.0, 3.0, 1.8), (-13.8, -8.0, 3.1, 1.9)):
        tube([(x, y, 0), (x + 0.1, y, h)], 0.22, trunk, seg=8, r_end=0.14, steps=1)
        for k in range(5):
            a = k * 1.3
            ball(r * R.uniform(0.55, 0.75), (x + r * 0.5 * math.cos(a), y + r * 0.5 * math.sin(a), h + R.uniform(0.1, 0.9)), greens[k % 4], scale=(1, 1, 0.85), seg=10, rough=0.16, group="folhas", sway=0.15)
    for (x, y) in espalha(c, 34, 1.15, 3.0, lambda a, b: abs(b) < 15.5 and not (abs(a) < 4.6 and abs(b) > 12.6) and not (abs(a) > 8.0 and abs(b) < 2.9), x=(-11.6, 11.6)):
        if R.random() < 0.6:
            roseta((x, y, 0.0), 9, 0.52, 0.20, [greens[1], greens[3]], rise=1.05, droop=0.8, nv=3)
        else:
            ball(R.uniform(0.34, 0.5), (x, y, 0.26), greens[R.randrange(4)], scale=(1.1, 1, 0.85), seg=9, rough=0.14, group="folhas", sway=0.1)


def telhas(name, c1, c2):
    """Um telhado de telhas, em fiadas pela altura."""
    m = A.ladrilho(name, c1, c2, "#124a45", 0.62, 0.50, 0.05, 0.0, 0.5, 0.75, sujo=0.28, bump=0.9)
    return m


def cristal(at, h, r, m, turn=0.0, tilt=0.0, yaw=0.0):
    """Um cristal de seis faces, com a ponta."""
    t = place(at, (tilt, 0, yaw)) @ Matrix.Rotation(turn, 4, "Z")
    lathe([(r * 0.72, 0.0), (r, h * 0.18), (r * 0.86, h * 0.72), (0.0, h)], (0, 0, 0), m, 6, at=t, smooth=0, pri=1.1)


def cristais(at, n, h, m, spread=0.55):
    for k in range(n):
        a = math.tau * k / n + R.uniform(-0.3, 0.3)
        cristal((at[0] + spread * 0.5 * math.cos(a), at[1] + spread * 0.5 * math.sin(a), at[2] - 0.05), h * R.uniform(0.45, 1.0) * (1.25 if k == 0 else 1), h * R.uniform(0.13, 0.19), m[k % len(m)] if isinstance(m, list) else m, R.random(), 0.0 if k == 0 else R.uniform(0.15, 0.5), a + PI / 2)


def corrente_(a, b, r, m, n=14, cai=0.5):
    a, b = Vector(a), Vector(b)
    for i in range(n):
        t = (i + 0.5) / n
        q = a.lerp(b, t) - Vector((0, 0, cai * math.sin(PI * t)))
        d = (b - a) / n - Vector((0, 0, cai * PI / n * math.cos(PI * t)))
        rot = d.to_track_quat("X", "Z").to_euler()
        torus(r, r * 0.32, q, m, rot=(rot.x + (PI / 2 if i % 2 else 0), rot.y, rot.z), seg=8, side=4, scale=1.0)


# ================================================================================================
# SALVO: o posto da costa, com o farol e os sacos de areia
# ================================================================================================
@arena
def farol(c):
    sky("#a8cde2", "#efe2c4", 0.90)
    sun((-0.44, -0.46, 0.80), "#ffe9c4", 4.9, 0.03)
    sand = mat("areia", "#d3b985", "#b2935f", rough=0.95, noise=1.3, tint=0.0, bump=0.3, bump_scale=20, spots=("#8a9a55", 0.7, 0.36))
    dirt = mat("trilho", "#b2935f", "#94774a", rough=0.95, noise=3.2, tint=0.0, bump=0.4, bump_scale=14)
    boards = A.ladrilho("estrado", "#b08a5a", "#8d6b42", "#4a3a26", 2.6, 0.42, 0.07, 0.0, 0.42, 0.85, veio=0.3)
    conc = mat("betao", "#c9c5b6", "#a9a594", rough=0.9, noise=3, tint=0.08, bump=0.25, grime=0.4, edge=0.35, spots=("#8f9a72", 3.0, 0.30))
    bag = mat("saco", "#cfb886", "#ab9160", rough=0.95, noise=7, tint=0.18, bump=0.4, bump_scale=60)
    olive = tinta("azeitona", "#74824a", "#5a6638", edge_color="#c9c49a", grime=0.45)
    deep = tinta("azeitona2", "#4f5a34", "#3d4628", edge_color="#a8a67c", grime=0.45)
    canvas = mat("lona", "#8b9660", "#6d7848", rough=0.95, noise=2.4, tint=0.08, bump=0.2)
    net = mat("rede", "#7f8d52", "#a68f58", rough=0.95, noise=2.2, tint=0.1, spots=("#4f5a34", 1.6, 0.45))
    iron = ferro_("ferro", "#474b47")
    wood = madeira("tabua", "#a8814f", "#7d5c36", grain="x", tint=0.2, grime=0.4)
    brass = latao("latao", "#d8a848", rough=0.3)
    white = tinta("cal", "#f6f3e8", "#dcd6c4", edge_color="#a89a80", grime=0.35)
    red = tinta("vermelho", "#cf4330", "#a63322", edge_color="#f0d0b0", grime=0.35)
    yellow = tinta("amarelo", "#f0b429", "#d0941a", edge_color="#4a4020", grime=0.35)
    lamp_ = mat("farol_luz", "#fff0b8", emit=2.4, tint=0)
    sea = mat("mar", "#3fa6b4", "#1f7a96", rough=0.2, noise=0.32, tint=0.0, spots=("#c4f0ea", 0.6, 0.32))
    rock = mat("rocha", "#a3978a", "#75695e", rough=0.95, noise=2.0, tint=0.15, grime=0.4)
    grass = verdes()
    luz = luzes()

    def sacos(m, ln, y, z, n, rows=2):
        for r in range(rows):
            for i in range(n - r % 2):
                ball(0.5, (ln * ((i + 0.5 + 0.5 * (r % 2)) / n - 0.5), y, z + r * 0.17), bag, scale=(ln / n * 1.02, 0.42, 0.22), seg=8, at=m)

    def topo(k, m, ln, side):
        sacos(m, ln, 0.40, 0.72, 2, 1 + (k % 4 != 0))
    borda(c, 1.30, conc, conc, olive, yellow, luz, topo=topo, tampa=conc)

    def poste(q, side):
        barril((q[0], q[1], 0), 0.30, 0.90, olive, iron, 14)
        lathe([(0.302, 0.36), (0.306, 0.36), (0.306, 0.54), (0.302, 0.54)], q, yellow, 14)
        ball(0.17, (q[0], q[1], 1.02), luz[side], seg=12, pri=1.2)
        for a in (0, PI / 2):
            tube([(q[0] + 0.19 * math.cos(a + i * PI / 6) * (1 if a == 0 else 0) + (0.19 * math.cos(i * PI / 6) if False else 0), q[1] + (0.19 * math.cos(i * PI / 6) if a else 0), 0.96 + 0.19 * math.sin(i * PI / 6)) for i in range(7)], 0.016, iron, seg=5, steps=1)
    postes(c, poste)
    faixa(c.grow(0.55), c.grow(1.95), 0.012, boards, pri=1.0)
    terreno([(-20, -24), (20, -24), (20, 24), (-20, 24)], [[tuple(p) for p in c.grow(1.85)]], -0.02, sand, 0.5)
    rect(-1.9, -22, 1.9, -13.2, 0.004, dirt, 0.7)
    rect(-2.2, 13.2, 2.2, 19, 0.004, dirt, 0.8)
    # O mar por trás, com as rochas da costa.
    rect(-34, 23.5, 34, 80, -0.6, sea, 0.22)
    for i in range(22):
        x = -20 + i * 1.9
        rocha((x, 23.6 + R.uniform(-0.6, 0.8), -0.4), R.uniform(0.8, 1.6), rock, (1.2, 1, 0.8), 8)
    # O farol.
    fx, fy = 0.0, 21.6
    lathe([(2.6, 0.0), (2.6, 0.7), (2.2, 0.8)], (fx, fy, 0), conc, 24)
    for i in range(5):
        r0, r1 = 1.75 - i * 0.13, 1.75 - (i + 1) * 0.13
        lathe([(r0, 0.7 + i * 1.35), (r1, 0.7 + (i + 1) * 1.35)], (fx, fy, 0), red if i % 2 else white, 24, pri=1.1)
    lathe([(1.1, 7.4), (1.7, 7.5), (1.7, 7.7), (0.0, 7.7)], (fx, fy, 0), iron, 20)
    lathe([(0.0, 7.7), (0.80, 7.7), (0.80, 9.0), (0.0, 9.0)], (fx, fy, 0), lamp_, 14)
    lathe([(1.1, 9.0), (0.7, 9.6), (0.12, 10.1), (0.0, 10.6)], (fx, fy, 0), red, 16)
    for i in range(8):
        a = i * PI / 4
        tube([(fx + 0.86 * math.cos(a), fy + 0.86 * math.sin(a), 7.7), (fx + 0.86 * math.cos(a), fy + 0.86 * math.sin(a), 9.0)], 0.05, iron, seg=5, steps=1)
    box((0.9, 0.3, 1.5), (fx, fy - 1.72, 1.45), iron, bevel=0.05, seg=1)
    # O bunker: duas alas de betão com frestas, o portão e a rede de camuflagem.
    for s_ in (-1, 1):
        x = s_ * 7.6
        box((9.4, 3.4, 2.5), (x, 19.4, 1.25), conc, bevel=0.10, seg=1)
        box((9.8, 3.8, 0.36), (x, 19.4, 2.62), conc, bevel=0.08, seg=1)
        for i in range(3):
            box((1.7, 0.16, 0.34), (x - 2.8 + i * 2.8, 17.66, 1.62), iron, bevel=0)
            box((1.95, 0.24, 0.12), (x - 2.8 + i * 2.8, 17.62, 1.90), olive, bevel=0.02, seg=1)
        for i in range(9):
            ball(0.5, (x - 4.2 + i * 1.05, 17.35, 0.16), bag, scale=(1.02, 0.5, 0.36), seg=8)
            if i < 8:
                ball(0.5, (x - 3.7 + i * 1.05, 17.35, 0.44), bag, scale=(1.02, 0.5, 0.36), seg=8)

        def rede(u, v, x=x):
            return (x + (u - 0.5) * 7.6, 17.9 + v * 3.6, 3.5 + 0.5 * math.sin(u * 9 + v * 4) * math.sin(PI * v) - 0.5 * math.cos((u - 0.5) * PI * 2) * 0.4)
        sheet(rede, 14, 6, net, group="folhas", sway=0.15)
        for u in (-3.7, 0, 3.7):
            tube([(x + u, 17.9, 2.7), (x + u, 17.9, 3.5)], 0.05, iron, seg=5, steps=1)
    # As tendas dos dois lados, e a torre de vigia com o holofote.
    for (x, y, t, w, l, h) in ((-6.6, 13.9, 0.62, 3.0, 3.8, 1.9), (6.7, 13.8, -0.62, 3.0, 3.8, 1.9), (-9.6, 9.6, 0.62, 2.6, 3.4, 1.7), (9.7, 9.4, -0.62, 2.6, 3.4, 1.7)):
        m = place((x, y, 0), (0, 0, t))
        prism([(-w / 2, 0.0), (w / 2, 0.0), (w / 2 * 0.86, h * 0.45), (0, h), (-w / 2 * 0.86, h * 0.45)], l, (0, 0, 0), canvas, rot=(PI / 2, 0, 0), bevel=0.04, at=m, pri=1.1)
        prism([(-0.5, 0.0), (0.5, 0.0), (0, h * 0.78)], 0.06, (0, -l / 2 - 0.03, 0), deep, rot=(PI / 2, 0, 0), bevel=0, at=m)
        for s_ in (-1, 1):
            for d in (-l / 2 + 0.2, l / 2 - 0.2):
                a, b = m @ Vector((s_ * w * 0.44, d, h * 0.45)), m @ Vector((s_ * w * 0.85, d, 0.0))
                verga(a, b, 0.036, bag, seg=5)
    for s_ in (-1, 1):
        x, y = s_ * 9.2, 3.2
        for a in (-0.7, 0.7):
            for b in (-0.7, 0.7):
                tube([(x + a * 1.25, y + b * 1.25, 0), (x + a, y + b, 2.9)], 0.09, wood, seg=6, steps=1)
        for z in (0.9, 1.9):
            for b in (-0.8, 0.8):
                box((1.7, 0.07, 0.12), (x, y + b, z), wood, bevel=0)
        box((1.9, 1.9, 0.14), (x, y, 2.95), wood, bevel=0.02, seg=1)
        for a in range(4):
            box((1.9, 0.10, 0.62), (x + (0.92 * math.cos(a * PI / 2 + PI / 2) if a % 2 == 0 else 0.92 * math.cos(a * PI / 2 + PI / 2)), y + 0.92 * math.sin(a * PI / 2 + PI / 2), 3.32), olive, rot=(0, 0, a * PI / 2), bevel=0.02, seg=1)
        lathe([(0.0, 0.0), (0.16, 0.0), (0.30, 0.34), (0.30, 0.42)], (x - s_ * 0.5, y - 0.4, 3.75), iron, 14, rot=(1.0, -s_ * 0.8, 0))
        lathe([(0.0, 0.40), (0.28, 0.40)], (x - s_ * 0.5, y - 0.4, 3.75), lamp_, 14, rot=(1.0, -s_ * 0.8, 0))
    # O radar, o jipe, os ouriços, as munições.
    rx, ry = -8.9, -4.6
    lathe([(0.0, 0.0), (0.62, 0.0), (0.5, 0.5), (0.16, 0.6), (0.14, 1.5), (0.0, 1.5)], (rx, ry, 0), deep, 14)
    lathe([(0.0, 0.0), (0.55, 0.10), (0.98, 0.34), (1.18, 0.62), (1.14, 0.64), (0.92, 0.40), (0.0, 0.08)], (rx, ry, 1.6), white, 22, rot=(0.75, 0.35, 0), pri=1.2)
    tube([(rx, ry, 1.65), (rx + 0.45, ry - 0.75, 2.5)], 0.035, iron, seg=5, steps=1)
    m = place((8.7, -4.4, 0), (0, 0, 0.25))
    box((1.5, 2.9, 0.42), (0, 0, 0.72), olive, bevel=0.07, seg=1, at=m, pri=1.2)
    box((1.42, 1.0, 0.30), (0, 0.95, 1.02), olive, bevel=0.07, seg=1, at=m)
    box((1.36, 0.06, 0.55), (0, 0.36, 1.36), iron, rot=(0.3, 0, 0), bevel=0, at=m)
    for x in (-0.36, 0.36):
        box((0.52, 0.5, 0.42), (x, -0.25, 1.08), deep, bevel=0.06, seg=1, at=m)
        ball(0.12, (x * 1.4, 1.46, 0.86), lamp_, seg=8, at=m)
        for y in (-0.92, 0.95):
            pneu(m @ Vector((x * 2.15, y, 0.40)), 0.42, iron, rot=(0, PI / 2, 0.25))
    for (x, y, t) in ((-4.9, -13.4, 0.3), (5.0, -13.5, 0.9), (-6.6, -11.9, 1.2), (6.8, -12.0, 0.1), (-3.6, 13.6, 0.5), (3.7, 13.6, 0.2)):
        for a in range(3):
            d = Vector((math.cos(t + a * 2.1), math.sin(t + a * 2.1), 0.75)) * 0.62
            ripa((x - d.x, y - d.y, 0.52 - d.z), (x + d.x, y + d.y, 0.52 + d.z), 0.14, 0.14, iron)
    for (x, y, s_, t, z) in ((-8.6, 0.0, 0.9, 0.1, 0), (-8.6, -1.1, 0.9, -0.1, 0), (-8.6, -0.5, 0.8, 0.2, 0.62), (8.5, 0.2, 0.9, 0.15, 0), (8.6, -0.9, 0.8, -0.2, 0), (-7.8, -14.2, 0.9, 0.4, 0), (7.6, -14.3, 0.9, -0.3, 0), (7.9, -14.2, 0.7, 0.2, 0.62)):
        m = place((x, y, z), (0, 0, t))
        box((s_, s_ * 0.6, s_ * 0.66), (0, 0, s_ * 0.33), olive, bevel=0.02, seg=1, at=m)
        for d in (-0.3, 0.3):
            box((0.08, s_ * 0.63, s_ * 0.68), (d * s_, 0, s_ * 0.33), deep, bevel=0, at=m)
        box((s_ * 0.36, 0.02, 0.16), (0, -s_ * 0.31, s_ * 0.36), yellow, bevel=0, at=m)
    for (x, y) in ((-7.3, -10.0), (-6.9, -10.5), (7.2, -10.2)):
        for i in range(4):
            lathe([(0.0, 0.0), (0.11, 0.0), (0.11, 0.55), (0.09, 0.66), (0.0, 0.95)], (x + (i % 2) * 0.26, y + (i // 2) * 0.26, 0), brass, 9)
    for (x, y) in espalha(c, 46, 1.0, 2.7, lambda a, b: b < 11 and not (abs(a) < 2.6) and not (abs(a) > 7.2 and -6.5 < b < 5.2), x=(-12, 12)):
        if R.random() < 0.72:
            roseta((x, y, 0.0), 9, 0.62, 0.10, [grass[1], grass[3]], rise=1.3, droop=0.8, nv=3, tip=0.6)
        else:
            rocha((x, y, 0), R.uniform(0.22, 0.45), rock, (1.2, 1, 0.7), 7)


# ================================================================================================
# BIGORNA: a forja no fundo da mina, com o rio de metal à volta
# ================================================================================================
@arena
def mina(c):
    sky("#7f93c8", "#5a4a5c", 0.62)
    sun((-0.38, -0.46, 0.95), "#ffe0bc", 3.3, 0.12)
    rock = mat("rocha", "#8f7a74", "#62504f", rough=0.95, noise=1.6, tint=0.18, bump=0.5, bump_scale=9, grime=0.35)
    rock2 = mat("rocha2", "#76686e", "#51464e", rough=0.95, noise=1.6, tint=0.18, bump=0.5, bump_scale=9, grime=0.35)
    floor = A.ladrilho("chapa", "#6d6a70", "#59565d", "#2a272c", 1.7, 1.7, 0.06, 0.0, 0.0, 0.55, 0.35, sujo=0.35)
    ground = mat("chao", "#84706a", "#614f4c", rough=0.95, noise=1.8, tint=0.0, bump=0.4, bump_scale=12, spots=("#4a3f42", 1.2, 0.4))
    lava = mat("metal_vivo", "#ff7a14", "#f03204", emit=1.05, noise=1.2, tint=0.0, spots=("#ffc23a", 1.8, 0.36))
    glow = mat("brasa", "#ff6a14", "#f03a06", emit=1.1, noise=6, tint=0.1)
    iron = ferro_("ferro", "#4a4c55")
    steel = aco("aco", "#a3aab4", rough=0.38, edge=0.4)
    yellow = tinta("amarelo", "#f7b71e", "#d8940f", edge_color="#3a3226", grime=0.45)
    dark = tinta("aco_negro", "#2f3239", "#23252b", edge_color="#8a8f98", grime=0.4)
    wood = madeira("travessa", "#8a6240", "#5e4029", grain="x", tint=0.2, grime=0.5)
    coal = mat("carvao", "#2c2a30", "#1a191d", rough=0.7, noise=4, tint=0.2)
    blue = [mat("cristal%d" % k, a, b, rough=0.2, noise=3, emit=0.5) for k, (a, b) in enumerate([("#6fd0ff", "#2f8fe0"), ("#a98bff", "#6f4fe0")])]
    luz = luzes()

    def topo(k, m, ln, side):
        for x in (-0.36, 0.36):
            lathe([(0.0, 0.0), (0.075, 0.0), (0.075, 0.05), (0.045, 0.08), (0.0, 0.08)], (x * ln, 0.40, 0.64), steel, 8, at=m)
        if k % 2:
            box((0.54, 0.26, 0.15), (0, 0.38, 0.73), glow if k % 4 == 1 else steel, bevel=0.03, seg=1, at=m)
    borda(c, 1.30, iron, dark, None, steel, luz, topo=topo, tampa=iron)
    haz = parede("aviso", "#f7b71e", "#f7b71e", "#26262a", 0.30, 4.0, 0.22)
    for k, (m, ln, side) in enumerate(c.panels(1.30)):
        for i in range(4):
            prism([(-0.13, -0.13), (-0.02, -0.13), (0.13, 0.13), (0.02, 0.13)], 0.02, ((i - 1.5) * 0.28, 0.004, 0.36), yellow, rot=(PI / 2, 0, 0), bevel=0, at=m)
    del haz

    def poste(q, side):
        prism([(0.32 * math.cos(PI * i / 4 + PI / 8), 0.32 * math.sin(PI * i / 4 + PI / 8)) for i in range(8)], 0.84, (q[0], q[1], 0.42), iron, bevel=0.03, pri=1.1)
        for z in (0.22, 0.62):
            torus(0.325, 0.035, (q[0], q[1], z), yellow, seg=12, side=4)
        ball(0.19, (q[0], q[1], 0.98), luz[side], seg=12, pri=1.2)
        for a in (0, PI / 2):
            tube([(q[0] + 0.23 * math.cos(PI * i / 6) * math.cos(a), q[1] + 0.23 * math.cos(PI * i / 6) * math.sin(a), 0.92 + 0.27 * math.sin(PI * i / 6)) for i in range(7)], 0.022, steel, seg=5, steps=1)
    postes(c, poste, 0.34)
    # O passadiço de chapa, o rio de metal vivo e as grelhas que o atravessam.
    faixa(c.grow(0.55), c.grow(1.75), 0.0, floor, pri=1.0)
    faixa(c.grow(1.75), c.grow(1.92), 0.10, iron, pri=0.8)
    faixa(c.grow(1.88), c.grow(2.78), -0.16, lava, pri=0.8)
    faixa(c.grow(2.76), c.grow(3.0), 0.10, iron, pri=0.8)
    terreno([(-22, -26), (22, -26), (22, 40), (-22, 40)], [[tuple(p) for p in c.grow(2.98)]], 0.02, ground, 0.5)
    ring = c.grow(2.32)
    for a, b in c.edges(ring):
        d = b - a
        n = max(1, round(d.length / 2.7))
        for i in range(n):
            q = a + d * ((i + 0.5) / n)
            for k in range(5):
                u = d.normalized() * (k - 2) * 0.16
                box((0.07, 1.16, 0.06), (q.x + u.x, q.y + u.y, 0.13), dark, rot=(0, 0, math.atan2(d.y, d.x)), bevel=0)
    # O alto-forno, com a boca aberta e o metal a sair para o rio.
    fy = 18.6
    lathe([(3.3, 0.0), (3.3, 0.8), (2.9, 1.1), (3.0, 3.6), (2.5, 5.0), (1.7, 6.4), (1.6, 8.4), (1.9, 8.6), (1.9, 9.0), (0.0, 9.0)], (0, fy, 0), iron, 28, pri=1.1)
    for z, r in ((1.2, 3.02), (3.5, 3.06), (5.0, 2.56), (6.4, 1.78), (8.0, 1.68)):
        torus(r, 0.11, (0, fy, z), yellow if z in (3.5, 8.0) else steel, seg=28, side=5)
    for i in range(10):
        a = PI * 1.06 + PI * 0.88 * i / 9
        for z in (2.0, 2.9):
            ball(0.07, (3.0 * math.cos(a), fy + 3.0 * math.sin(a), z), steel, seg=6)
    torus(1.0, 0.24, (0, fy - 2.96, 1.75), steel, rot=(PI / 2, 0, 0), seg=22, side=7, pri=1.2)
    lathe([(0.0, 0.0), (0.98, 0.0)], (0, fy - 2.98, 1.75), lava, 22, rot=(PI / 2, 0, 0), pri=1.2)
    pts = [(-0.55, fy - 3.1), (0.55, fy - 3.1), (0.50, 13.9), (-0.50, 13.9)]
    terreno(pts, [], 0.07, lava, 1.0)
    for s_ in (-1, 1):
        box((0.24, 2.0, 0.30), (s_ * 0.66, (fy - 3.1 + 13.9) / 2 + 0.1, 0.14), iron, bevel=0.03, seg=1)
    prism([(-0.5, 0), (0.5, 0), (0.42, 1.2), (-0.42, 1.2)], 0.10, (0, fy - 3.12, 0.12), lava, rot=(PI / 2, 0, 0), bevel=0)
    for s_ in (-1, 1):
        tube([(s_ * 2.6, fy, 4.6), (s_ * 4.2, fy, 5.2), (s_ * 5.2, fy, 3.4), (s_ * 5.2, fy, 0.0)], 0.42, steel, seg=10, steps=4)
        lathe([(1.2, 0.0), (1.2, 2.6), (0.8, 3.1), (0.0, 3.2)], (s_ * 7.6, fy + 0.6, 0), dark, 18)
        for z in (0.5, 1.6, 2.5):
            torus(1.21, 0.07, (s_ * 7.6, fy + 0.6, z), yellow if z == 1.6 else steel, seg=18, side=4)
        lathe([(0.0, 0.0), (0.42, 0.0)], (s_ * 7.6, fy - 0.62, 1.2), glow, 14, rot=(PI / 2, 0, 0))
    K.lamp((0, 14.6, 1.6), "#ff8a3a", 900, 2.0, to=(0, 9, 0), wide=2.9)
    # As paredes da gruta, com cristais.
    for s_ in (-1, 1):
        for (x, y, r, sq) in ((12.4, 18.5, 3.4, 1.5), (13.4, 12.5, 3.0, 1.4), (13.6, 6.5, 2.9, 1.2), (13.2, 0.8, 2.6, 1.1), (13.4, -5.0, 2.8, 1.1), (12.8, -11.0, 2.6, 0.9), (11.0, -17.5, 2.5, 0.8), (10.8, 24.0, 4.6, 1.8), (4.6, 26.0, 4.6, 2.1), (16.5, 15.0, 4.2, 1.9), (17.0, 4.0, 4.2, 1.6), (17.0, -8.0, 4.0, 1.4)):
            rocha((s_ * x, y, -0.2), r, rock if (x + y) % 2 > 1 else rock2, (1, 1, sq), 10)
        for (x, y, n, h) in ((10.0, 13.9, 5, 1.7), (10.6, 3.4, 4, 1.3), (10.3, -8.0, 5, 1.5), (6.2, -14.6, 4, 1.1), (9.6, 21.0, 5, 2.2)):
            cristais((s_ * x, y, 0), n, h, blue if s_ > 0 else blue[::-1])
        # Os carris, com a vagoneta cheia de lingotes acesos.
        x = s_ * 11.4 if False else s_ * 9.35
        for d in (-0.42, 0.42):
            box((0.09, 21.0, 0.10), (x + d, 0.0, 0.17), steel, bevel=0)
        for i in range(24):
            box((1.35, 0.24, 0.10), (x, -10.0 + i * 0.88, 0.07), wood, bevel=0)
        for (y, full) in ((5.6, glow), (-3.0, coal)) if s_ < 0 else ((2.2, coal), (-6.0, glow)):
            m = place((x, y, 0.42), (0, 0, 0))
            bm = bmesh.new()
            lo = [bm.verts.new(p) for p in ((-0.46, -0.66, 0), (0.46, -0.66, 0), (0.46, 0.66, 0), (-0.46, 0.66, 0))]
            hi = [bm.verts.new(p) for p in ((-0.70, -0.92, 0.80), (0.70, -0.92, 0.80), (0.70, 0.92, 0.80), (-0.70, 0.92, 0.80))]
            for i in range(4):
                bm.faces.new((lo[i], lo[(i + 1) % 4], hi[(i + 1) % 4], hi[i]))
            K.from_bm(bm, yellow, "fixo", 1.1, 0.0, m, None)
            for a, b, l in ((0, -0.92, 1.5), (0, 0.92, 1.5)):
                box((l, 0.10, 0.12), (a, b, 0.80), dark, bevel=0, at=m)
            for a in (-0.72, 0.72):
                box((0.10, 1.9, 0.12), (a, 0, 0.80), dark, bevel=0, at=m)
            box((1.3, 1.7, 0.10), (0, 0, 0.62), coal, bevel=0, at=m)
            for i in range(9):
                if full is glow:
                    box((0.46, 0.22, 0.17), (R.uniform(-0.36, 0.36), R.uniform(-0.6, 0.6), 0.76 + 0.05 * (i % 3)), glow, rot=(0, 0, R.uniform(-0.6, 0.6)), bevel=0.02, seg=1, at=m)
                else:
                    ball(0.22, (R.uniform(-0.42, 0.42), R.uniform(-0.65, 0.65), 0.74 + 0.05 * (i % 3)), coal, seg=6, rough=0.4, at=m)
            for a in (-0.46, 0.46):
                for b in (-0.45, 0.45):
                    cyl(0.17, 0.10, (a, b, -0.10), iron, rot=(0, PI / 2, 0), seg=10, bevel=0, at=m)
        # A bigorna e o martelo, montes de carvão, barris.
        m = place((s_ * 7.0, 14.6, 0.0), (0, 0, -s_ * 0.5))
        lathe([(0.0, 0.0), (0.55, 0.0), (0.48, 0.60), (0.0, 0.60)], (0, 0, 0), wood, 12, at=m)
        prism([(-0.42, 0.0), (0.42, 0.0), (0.36, 0.12), (0.17, 0.20), (0.17, 0.34), (0.45, 0.42), (0.85, 0.50), (0.45, 0.62), (-0.52, 0.62), (-0.52, 0.44), (-0.17, 0.34), (-0.17, 0.20), (-0.36, 0.12)], 0.36, (0, 0, 0.60), steel, rot=(PI / 2, 0, 0), bevel=0.02, at=m, pri=1.2)
        box((0.36, 0.16, 0.10), (-0.05, 0, 1.27), glow, bevel=0.02, seg=1, at=m)
        for i in range(8):
            rocha((s_ * 4.7 + R.uniform(-0.7, 0.7), -15.2 + R.uniform(-0.5, 0.5), 0), R.uniform(0.25, 0.5), coal, (1, 1, 0.8), 7)
        for (x, y) in ((4.6, 15.2), (5.4, 15.5), (5.0, 14.7)):
            barril((s_ * x, y, 0.02), 0.38, 1.0, dark if x != 5.0 else yellow, steel, 12)
    # Uma ponte rolante, com o gancho por cima do fundo.
    box((17.0, 0.55, 0.6), (0, 14.2, 6.9), yellow, bevel=0.05, seg=1) if False else None
    for i in range(3):
        box((0.9 - i * 0.12, 0.40, 0.26), (-2.6 + i * 0.05, 15.0, 0.16 + i * 0.27), glow, bevel=0.04, seg=1)
        box((0.9 - i * 0.12, 0.40, 0.26), (2.6 - i * 0.05, 15.0, 0.16 + i * 0.27), steel, bevel=0.04, seg=1)


# ================================================================================================
# BATIDA: o laboratório de cristal, limpo e claro
# ================================================================================================
@arena
def laboratorio(c):
    sky("#dff0f6", "#bfe4da", 0.70)
    sun((-0.36, -0.48, 1.0), "#fff8ea", 2.9, 0.12)
    tile = A.ladrilho("azulejo", "#dbe8e7", "#c6d9d6", "#76b9aa", 1.15, 1.15, 0.045, 0.0, 0.0, 0.35, sujo=0.08, bump=0.3)
    mint = A.ladrilho("menta_chao", "#7fd8be", "#69c9ae", "#4fa890", 1.15, 1.15, 0.045, 0.0, 0.0, 0.35, sujo=0.08, bump=0.3)
    white = tinta("branco", "#eef4f4", "#d6e2e2", edge_color="#ffffff", grime=0.22)
    pale = tinta("menta", "#5fd0b4", "#3fb498", edge_color="#eafff8", grime=0.2)
    slate = tinta("ardosia", "#3f5563", "#2f424e", edge_color="#a8c0cc", grime=0.2)
    red = tinta("vermelho", "#f0465a", "#cf2f45", edge_color="#ffd0d4", grime=0.15)
    steel = aco("aco", "#c3d0d8", rough=0.25)
    fluid = mat("soro", "#35ecc8", "#0fbf9f", emit=0.85, noise=2.2, tint=0.05)
    screen = mat("ecra", "#103840", "#0c2a32", rough=0.2, noise=2, emit=0.25)
    line = mat("traco", "#6dffe0", emit=2.0, tint=0)
    lamp_ = mat("lampada", "#ffffff", emit=1.6, tint=0)
    cry = [mat("cristal%d" % k, a, b, rough=0.15, noise=2.2, emit=0.55, tint=0.15) for k, (a, b) in enumerate([("#7ff0ff", "#2fb8e8"), ("#ff9fd0", "#f0589f"), ("#b9a4ff", "#7f62ea")])]
    greens = verdes()
    clay = tinta("vaso_branco", "#f6fbfa", "#dbe8e6")
    soil = mat("terra", "#6a4a34", "#4a3324", rough=0.95)
    luz = luzes()

    def topo(k, m, ln, side):
        # O tubo do soro corre a borda toda, com braçadeiras de aço.
        tube([(-ln / 2, 0.38, 0.76), (ln / 2, 0.38, 0.76)], 0.115, fluid, seg=9, steps=1, at=m, pri=1.2)
        for x in (-0.5, 0.0):
            torus(0.125, 0.035, (x * ln, 0.38, 0.76), steel if x else white, rot=(0, PI / 2, 0), seg=12, side=4, at=m)
        if k % 4 == 2:
            for a, b in ((0.10, 0.30), (0.30, 0.10)):
                box((a, 0.02, b), (0, -0.006, 0.36), red, bevel=0, at=m, pri=1.2)
    borda(c, 1.35, slate, white, pale, white, luz, topo=topo, tampa=white)

    def poste(q, side):
        lathe([(0.0, 0.0), (0.28, 0.0), (0.28, 0.10), (0.24, 0.16), (0.24, 0.72), (0.28, 0.78), (0.28, 0.86), (0.0, 0.88)], q, white, 16, pri=1.2)
        lathe([(0.245, 0.30), (0.25, 0.30), (0.25, 0.58), (0.245, 0.58)], q, fluid, 16)
        lathe([(0.20, 0.86), (0.20, 1.02), (0.14, 1.14), (0.0, 1.18)], q, luz[side], 14, pri=1.2)
    postes(c, poste)
    faixa(c.grow(0.55), c.grow(1.60), 0.0, tile, pri=1.0)
    faixa(c.grow(1.60), c.grow(2.05), 0.004, mint, pri=0.9)
    terreno([(-14, -22), (14, -22), (14, 18.4), (-14, 18.4)], [[tuple(p) for p in c.grow(2.0)]], -0.01, tile, 0.7)
    # A parede do fundo: o monitor redondo com o traço do coração, e as cápsulas de cura.
    wy = 18.2
    box((28, 0.4, 11), (0, wy + 0.2, 5.5), white, bevel=0, pri=0.8)
    for x in (-13.0, -10.4, -7.8, -5.2, 5.2, 7.8, 10.4, 13.0):
        box((0.30, 0.26, 11), (x, wy - 0.05, 5.5), pale, bevel=0.04, seg=1, pri=0.8)
    box((28, 0.34, 0.45), (0, wy - 0.10, 0.22), slate, bevel=0.03, seg=1)
    cz, cr = 4.7, 3.5
    face = place((0, wy - 0.10, cz), (PI / 2, 0, 0))
    lathe([(0.0, 0.12), (cr * 0.90, 0.12)], (0, 0, 0), screen, 44, at=face, pri=1.2)
    lathe([(cr * 0.88, 0.0), (cr * 0.88, 0.30), (cr * 0.95, 0.40), (cr * 1.02, 0.30), (cr * 1.05, 0.0)], (0, 0, 0), white, 44, at=face, pri=1.2)
    lathe([(cr * 1.05, 0.0), (cr * 1.05, 0.14), (cr * 1.11, 0.14), (cr * 1.11, 0.0)], (0, 0, 0), fluid, 44, at=face)
    pulse = [(-2.9, 0.0), (-1.7, 0.0), (-1.4, 0.35), (-1.1, 0.0), (-0.7, 0.0), (-0.45, -0.45), (-0.05, 1.75), (0.35, -1.0), (0.6, 0.0), (1.2, 0.0), (1.55, 0.5), (1.9, 0.0), (2.9, 0.0)]
    for a, b in zip(pulse, pulse[1:]):
        tube([(a[0], a[1], 0.20), (b[0], b[1], 0.20)], 0.055, line, seg=5, steps=1, at=face, pri=1.2)
    for r in (0.33, 0.62):
        lathe([(cr * r, 0.125), (cr * r + 0.03, 0.125)], (0, 0, 0), pale, 40, at=face)
    for a, b in ((0.34, 1.05), (1.05, 0.34)):
        box((a, 0.18, b), (0, wy - 0.45, cz + cr + 0.95), red, bevel=0.05, seg=1, pri=1.2)
    for s_ in (-1, 1):
        for i, x in enumerate((5.15, 7.0, 8.85)):
            q = (s_ * x, 16.7, 0)
            lathe([(0.0, 0.0), (0.78, 0.0), (0.78, 0.34), (0.66, 0.46)], q, white, 20)
            lathe([(0.60, 0.44), (0.60, 2.70)], q, fluid if i % 2 == 0 else cry[1 if s_ > 0 else 2], 18, pri=1.1)
            lathe([(0.66, 2.66), (0.80, 2.78), (0.74, 3.10), (0.40, 3.34), (0.0, 3.40)], q, white, 20)
            for a in (0.6, 2.5, 4.4):
                box((0.09, 0.09, 2.3), (q[0] + 0.66 * math.cos(a - 2.2), q[1] + 0.66 * math.sin(a - 2.2), 1.56), steel, bevel=0)
            torus(0.67, 0.05, (q[0], q[1], 1.55), steel, seg=18, side=4)
    # Os cristais a crescer nos canteiros, dos dois lados do fundo e na cintura.
    beds = [(5.3, 13.5, 1.5, 6), (8.9, 12.6, 1.4, 6), (8.3, 8.6, 1.1, 5), (8.7, 4.6, 0.95, 5), (5.6, -13.9, 1.0, 5), (9.4, -9.6, 1.2, 5)]
    for s_ in (-1, 1):
        for i, (x, y, h, n) in enumerate(beds):
            r = 0.95 if h > 1.0 else 0.72
            lathe([(0.0, 0.0), (r, 0.0), (r, 0.34), (r * 0.90, 0.40), (r * 0.84, 0.34), (r * 0.84, 0.26), (0.0, 0.26)], (s_ * x, y, 0), white, 20)
            lathe([(r + 0.005, 0.12), (r + 0.012, 0.12), (r + 0.012, 0.22), (r + 0.005, 0.22)], (s_ * x, y, 0), pale, 20)
            cristais((s_ * x, y, 0.26), n + 2, h * 1.25, [cry[(i + (s_ > 0)) % 3], cry[(i + (s_ > 0)) % 3], cry[(i + 1) % 3]], r * 0.95)
        # A marquesa com o monitor, o suporte do soro, o braço cirúrgico, o carrinho.
        x = s_ * 9.3
        m = place((x, 3.7, 0), (0, 0, 0.12 * s_))
        box((1.15, 2.3, 0.16), (0, 0, 0.78), white, bevel=0.05, seg=1, at=m)
        box((1.05, 2.1, 0.16), (0, 0, 0.92), pale, bevel=0.06, seg=1, at=m)
        box((0.8, 0.5, 0.16), (0, 0.78, 1.04), white, bevel=0.07, seg=1, at=m)
        for a in (-0.45, 0.45):
            for b in (-0.95, 0.95):
                box((0.08, 0.08, 0.74), (a, b, 0.38), steel, bevel=0, at=m)
        tube([(x - s_ * 1.0, 4.9, 0), (x - s_ * 1.0, 4.9, 2.1)], 0.035, steel, seg=6, steps=1)
        box((0.26, 0.10, 0.40), (x - s_ * 1.0, 4.9, 1.95), fluid, bevel=0.04, seg=1)
        m = place((s_ * 9.4, -3.8, 0), (0, 0, 0))
        lathe([(0.0, 0.0), (0.6, 0.0), (0.5, 0.22), (0.24, 0.3), (0.2, 1.1), (0.0, 1.15)], (0, 0, 0), white, 16, at=m)
        tube([(0, 0, 1.1), (-s_ * 0.3, 0.2, 2.1), (-s_ * 1.2, 0.5, 2.3)], 0.14, white, seg=9, steps=1, at=m)
        for q in ((0, 0, 1.12), (-s_ * 0.3, 0.2, 2.1), (-s_ * 1.2, 0.5, 2.3)):
            ball(0.21, q, pale, seg=10, at=m)
        lathe([(0.0, 0.0), (0.34, 0.0), (0.26, 0.14), (0.0, 0.2)], (-s_ * 1.2, 0.5, 1.88), steel, 14, at=m)
        lathe([(0.0, -0.005), (0.28, -0.005)], (-s_ * 1.2, 0.5, 1.88), lamp_, 14, at=m)
        for (px, py, w) in ((8.9, -6.9, 1.0), (4.4, -15.2, 1.1)):
            m = place((s_ * px, py, 0), (0, 0, 0.2 * s_))
            box((w, 0.66, 0.86), (0, 0, 0.55), white, bevel=0.05, seg=1, at=m)
            for z in (0.32, 0.56, 0.80):
                box((w * 0.88, 0.02, 0.18), (0, -0.335, z), pale, bevel=0, at=m)
            for a, b in ((0.10, 0.34), (0.34, 0.10)):
                box((a, b, 0.02), (0.22, 0, 0.99), red, bevel=0, at=m)
            for i in range(3):
                lathe([(0.0, 0.0), (0.07, 0.0), (0.07, 0.18), (0.035, 0.24), (0.035, 0.30), (0.0, 0.30)], (-0.34 + i * 0.17, 0.0, 0.98), [fluid, cry[1], cry[2]][i], 9, at=m)
        for (px, py) in ((3.3, 16.6), (3.6, -13.2)):
            vaso((s_ * px, py, 0), 0.42, 0.70, clay, soil)
            roseta((s_ * px, py, 0.62), 11, 1.05, 0.24, [greens[0], greens[1]], rise=1.35, droop=1.1, nv=5)


def fachada(name, parede_, apagada, acesa, w=0.9, h=1.1, gap=0.34, luz=1.2):
    """Uma parede de prédio com janelas, umas acesas e outras não (de pé: serve para as faces viradas a -Y e aos lados)."""
    if name in K._MATS:
        return K._MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    bsdf = N["Principled BSDF"]
    geo = N.new("ShaderNodeNewGeometry")
    sep, com = N.new("ShaderNodeSeparateXYZ"), N.new("ShaderNodeCombineXYZ")
    L.new(geo.outputs["Position"], sep.inputs[0])
    add = N.new("ShaderNodeMath")
    L.new(sep.outputs[0], add.inputs[0])
    L.new(sep.outputs[1], add.inputs[1])
    L.new(add.outputs[0], com.inputs[0])
    L.new(sep.outputs[2], com.inputs[1])
    b = N.new("ShaderNodeTexBrick")
    b.offset = 0.0
    for key, v in (("Color1", (0, 0, 0, 1)), ("Color2", (1, 1, 1, 1)), ("Mortar", (0, 0, 0, 1)), ("Scale", 1.0), ("Mortar Size", gap / 2), ("Mortar Smooth", 0.05), ("Brick Width", w), ("Row Height", h)):
        b.inputs[key].default_value = v
    L.new(com.outputs[0], b.inputs["Vector"])
    on = N.new("ShaderNodeMath")
    on.operation = "GREATER_THAN"
    on.inputs[1].default_value = 0.56
    L.new(b.outputs["Color"], on.inputs[0])

    def mix(f, a, c):
        x = N.new("ShaderNodeMixRGB")
        for s_, v in ((x.inputs[0], f), (x.inputs[1], a), (x.inputs[2], c)):
            if isinstance(v, bpy.types.NodeSocket):
                L.new(v, s_)
            else:
                s_.default_value = (*K.rgb(v), 1.0)
        return x.outputs[0]
    glass = mix(on.outputs[0], apagada, acesa)
    L.new(mix(b.outputs["Fac"], glass, parede_), bsdf.inputs["Base Color"])
    dark = mix(on.outputs[0], "#000000", acesa)
    L.new(mix(b.outputs["Fac"], dark, "#000000"), bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = luz
    bsdf.inputs["Roughness"].default_value = 0.5
    K._MATS[name] = m
    return m


# ================================================================================================
# FAÍSCA: o telhado do arranha-céus, na noite da tempestade
# ================================================================================================
@arena
def tempestade(c):
    sky("#6f86d8", "#4a3f7e", 0.62)
    sun((-0.42, -0.44, 0.92), "#cfe0ff", 2.7, 0.06)
    slab = A.ladrilho("laje", "#5b6684", "#4c5673", "#2a3047", 2.1, 2.1, 0.06, 0.0, 0.0, 0.30, 0.1, sujo=0.45)
    path = A.ladrilho("piso", "#6b7898", "#5c6888", "#303852", 0.8, 0.8, 0.05, 0.0, 0.0, 0.28, 0.15, sujo=0.3)
    dark = tinta("aco_noite", "#2c3550", "#212840", edge_color="#7f93c4", grime=0.35)
    navy = tinta("marinho", "#3d4a78", "#2e3860", edge_color="#9fb4ea", grime=0.3)
    steel = aco("aco", "#a9b8d6", rough=0.28)
    white = tinta("branco", "#dfe6f6", "#c2cce4", edge_color="#ffffff", grime=0.4)
    copper = mat("cobre", "#d98a55", "#9c5630", rough=0.3, metal=0.85, noise=6, edge=0.4, grime=0.3)
    cyan = mat("neon_ciano", "#38e8ff", emit=1.7, tint=0)
    yellow = mat("neon_amarelo", "#ffd21a", emit=1.5, tint=0)
    pink = mat("neon_rosa", "#ff4fb0", emit=1.4, tint=0)
    violet = mat("neon_violeta", "#9a6bff", emit=1.4, tint=0)
    warn = tinta("amarelo", "#ffc62a", "#e0a010", edge_color="#4a4020", grime=0.35)
    walls = [fachada("predio%d" % k, a, "#1c2440", b, w, h) for k, (a, b, w, h) in enumerate([("#39436c", "#ffd98a", 0.9, 1.2), ("#2f3a64", "#8fdcff", 1.2, 1.0), ("#4a3f72", "#ffb0d8", 0.8, 1.3)])]
    roof = mat("telhado", "#4a5478", "#3a4366", rough=0.8, noise=1.5, tint=0.15)
    luz = luzes()

    def topo(k, m, ln, side):
        tube([(-ln / 2, 0.30, 0.70), (0, 0.30, 0.74), (ln / 2, 0.30, 0.70)], 0.045, cyan if k % 2 else yellow, seg=6, steps=2, at=m)
        for y in (0.42, 0.52):
            tube([(-ln / 2, y, 0.69), (ln / 2, y, 0.69)], 0.035, dark if y > 0.5 else copper, seg=6, steps=1, at=m)
        if k % 2 == 0:
            lathe([(0.0, 0.0), (0.13, 0.0), (0.13, 0.06), (0.07, 0.10), (0.11, 0.16), (0.06, 0.20), (0.09, 0.26), (0.0, 0.30)], (0, 0.40, 0.66), white, 10, at=m)
    borda(c, 1.40, dark, navy, dark, steel, luz, topo=topo, tampa=dark)

    def poste(q, side):
        lathe([(0.0, 0.0), (0.30, 0.0), (0.30, 0.12), (0.18, 0.22), (0.12, 0.26), (0.12, 0.86), (0.0, 0.86)], q, dark, 14, pri=1.2)
        for i in range(6):
            torus(0.15, 0.032, (q[0], q[1], 0.32 + i * 0.09), copper if i % 2 else steel, seg=12, side=4)
        torus(0.17, 0.075, (q[0], q[1], 0.94), steel, seg=16, side=6, pri=1.2)
        ball(0.16, (q[0], q[1], 1.10), luz[side], seg=12, pri=1.2)
    postes(c, poste, 0.34)
    faixa(c.grow(0.55), c.grow(1.95), 0.0, path, pri=1.0)
    out = [(-11.8, -19.0), (11.8, -19.0), (11.8, 20.5), (-11.8, 20.5)]
    terreno(out, [[tuple(p) for p in c.grow(1.9)]], -0.01, slab, 0.7)
    for a, b, l in (((-11.8, 0.75), (0.4, 39.5, 1.1), 0), ((11.8, 0.75), (0.4, 39.5, 1.1), 0)):
        box(b, (a[0], a[1], 0.45), dark, bevel=0.04, seg=1, pri=0.7)
        box((0.10, 39.3, 0.08), (a[0] - math.copysign(0.2, a[0]), 0.75, 0.86), cyan, bevel=0)
    # A cidade lá em baixo e à volta.
    rect(-60, -40, 60, 110, -26, mat("rua", "#2a3054", "#1f2442", rough=0.6, noise=0.5, spots=("#ffb060", 0.8, 0.30)), 0.12)
    for (x, y, w, d, h, k) in ((-17.5, 27, 7, 7, -4.0, 0), (-9.0, 32, 7, 8, 1.5, 1), (0.5, 36, 8, 8, 3.8, 2), (9.8, 31, 7, 8, 0.5, 0), (18.5, 27, 7, 7, -3.0, 1), (-18.0, 41, 9, 9, 4.0, 2), (17.5, 43, 9, 9, 5.5, 1), (-6.0, 47, 8, 8, 7.5, 0), (6.5, 50, 9, 8, 9.0, 1), (-28, 33, 8, 8, 1.0, 1), (28, 35, 8, 8, 2.0, 0), (-18.5, 12, 6, 9, -9.0, 1), (18.8, 11, 6, 9, -8.0, 2), (-18.5, -2, 6, 9, -7.0, 2), (18.8, -4, 6, 9, -10.0, 0)):
        box((w, d, h + 26), (x, y, (h - 26) / 2), walls[k], bevel=0, pri=0.30)
        box((w + 0.3, d + 0.3, 0.5), (x, y, h + 0.1), roof, bevel=0, pri=0.35)
        for i in range(3):
            box((1.1, 0.9, 0.7), (x + R.uniform(-w / 3, w / 3), y + R.uniform(-d / 3, d / 3), h + 0.65), white, bevel=0, pri=0.35)
        tube([(x + w * 0.3, y, h), (x + w * 0.3, y, h + 2.6)], 0.07, steel, seg=5, steps=1, pri=0.4)
        ball(0.18, (x + w * 0.3, y, h + 2.7), pink if k else cyan, seg=6, pri=0.4)
    # A casa das máquinas ao fundo: o letreiro do raio, os painéis de néon e a torre do pára-raios.
    fy = 18.4
    box((11.0, 3.6, 3.4), (0, fy, 1.7), navy, bevel=0.06, seg=1, pri=1.1)
    box((11.4, 4.0, 0.30), (0, fy, 3.5), dark, bevel=0.05, seg=1)
    box((1.6, 0.10, 2.2), (0, fy - 1.82, 1.1), dark, bevel=0.03, seg=1)
    box((1.9, 0.06, 0.08), (0, fy - 1.90, 2.32), yellow, bevel=0)
    for s_ in (-1, 1):
        box((2.9, 0.12, 1.7), (s_ * 3.4, fy - 1.84, 1.9), dark, bevel=0.04, seg=1)
        for i in range(4):
            box((2.4 - i * 0.45, 0.06, 0.14), (s_ * (3.4 - (0.22 * i)), fy - 1.93, 2.45 - i * 0.36), (cyan, pink, violet, yellow)[i if s_ > 0 else 3 - i], bevel=0, pri=1.1)
        for z in (0.35, 3.15):
            box((10.9 / 2 - 1.2, 0.05, 0.07), (s_ * 3.3, fy - 1.84, z), cyan if s_ < 0 else pink, bevel=0)
        # Os ventiladores e os depósitos de água.
        for (x, y) in ((8.6, 17.2), (8.6, 14.3)):
            box((2.3, 2.3, 1.25), (s_ * x, y, 0.70), white, bevel=0.06, seg=1, pri=1.1)
            lathe([(0.94, 0.0), (0.94, 0.16), (0.82, 0.16), (0.80, 0.04), (0.0, 0.02)], (s_ * x, y, 1.33), dark, 20)
            for i in range(5):
                box((0.72, 0.22, 0.04), (s_ * x + 0.40 * math.cos(i * math.tau / 5), y + 0.40 * math.sin(i * math.tau / 5), 1.42), steel, rot=(0.35, 0, i * math.tau / 5), bevel=0)
            for i in range(4):
                box((2.32, 0.03, 0.07), (s_ * x, y - 1.15, 0.36 + i * 0.22), dark, bevel=0)
        x, y = s_ * 9.4, 8.6
        for a in (0.8, 2.35, 3.9, 5.5):
            tube([(x + 0.95 * math.cos(a), y + 0.95 * math.sin(a), 0), (x + 0.8 * math.cos(a), y + 0.8 * math.sin(a), 1.5)], 0.075, dark, seg=5, steps=1)
        lathe([(0.0, 1.4), (1.15, 1.4), (1.15, 3.1), (0.0, 3.9)], (x, y, 0), copper, 20)
        for z in (1.7, 2.3, 2.9):
            torus(1.16, 0.045, (x, y, z), dark, seg=20, side=4)
        # As antenas, o painel, os cabos e as caixas elétricas.
        m = place((s_ * 9.6, -1.0, 0), (0, 0, s_ * 0.3))
        lathe([(0.0, 0.0), (0.5, 0.0), (0.4, 0.3), (0.12, 0.4), (0.10, 1.4), (0.0, 1.4)], (0, 0, 0), dark, 12, at=m)
        lathe([(0.0, 0.0), (0.6, 0.10), (1.05, 0.36), (1.28, 0.68), (1.24, 0.70), (0.98, 0.42), (0.0, 0.08)], (0, 0, 1.5), white, 22, rot=(0.8, 0, 0), at=m, pri=1.1)
        tube([(0, 0, 1.55), (0, -0.85, 2.3)], 0.035, steel, seg=5, steps=1, at=m)
        ball(0.09, (0, -0.88, 2.33), pink, seg=8, at=m)
        for (y, col) in ((3.0, yellow), (-5.6, cyan), (-7.0, pink)):
            box((0.95, 1.05, 1.35), (s_ * 9.9, y, 0.68), navy, bevel=0.05, seg=1)
            box((0.03, 0.62, 0.10), (s_ * 9.41, y, 1.05), col, bevel=0)
            prism([(-0.08, 0.02), (0.10, 0.28), (0.02, 0.02), (0.08, 0.0), (-0.10, -0.28), (-0.02, -0.02)], 0.02, (s_ * 9.41, y, 0.60), yellow, rot=(PI / 2, 0, PI / 2), bevel=0)
        for k in range(3):
            tube([(s_ * 9.4, 3.0 - k * 0.2, 0.06), (s_ * (8.9 - k * 0.15), 0.0, 0.06), (s_ * 9.2, -4.6 - k * 0.2, 0.06), (s_ * 9.5, -5.6, 0.06)], 0.05, (dark, copper, cyan)[k], seg=6)
        m = place((s_ * 5.2, -14.6, 0), (0, 0, s_ * 0.25))
        box((2.0, 1.4, 0.95), (0, 0, 0.55), white, bevel=0.06, seg=1, at=m)
        for i in range(5):
            box((1.7, 0.03, 0.07), (0, -0.71, 0.30 + i * 0.14), dark, bevel=0, at=m)
        lathe([(0.0, 0.0), (0.45, 0.0), (0.45, 0.06), (0.0, 0.06)], (0, 0, 1.03), dark, 16, at=m)
    # O raio, em cima da casa das máquinas, e a torre.
    bolt = [(-0.55, 2.7), (0.75, 2.7), (0.25, 1.35), (1.05, 1.35), (-0.75, -1.2), (-0.15, 0.65), (-0.95, 0.65)]
    prism([(x * 1.15, y * 1.15) for x, y in bolt], 0.34, (0, fy - 1.0, 5.3), dark, rot=(PI / 2, 0, 0), bevel=0.05)
    prism([(x * 0.98, y * 0.98) for x, y in bolt], 0.10, (0, fy - 1.22, 5.35), yellow, rot=(PI / 2, 0, 0), bevel=0.02, pri=1.2)
    for a in range(4):
        q = Vector((math.cos(a * PI / 2 + PI / 4), math.sin(a * PI / 2 + PI / 4), 0))
        tube([(q.x * 1.0, fy + 1.0 + q.y * 1.0, 3.6), (q.x * 0.25, fy + 1.0 + q.y * 0.25, 12.5)], 0.07, steel, seg=5, steps=1)
    for i in range(6):
        torus(1.0 - i * 0.13, 0.05, (0, fy + 1.0, 4.4 + i * 1.4), steel, seg=4, side=4)
    K.lamp((0, fy - 3.0, 4.5), "#ffd860", 260, 1.6, to=(0, 12, 0), wide=2.6)
    for s_, col in ((-1, "#40e0ff"), (1, "#ff5fc0")):
        K.lamp((s_ * 4.4, fy - 2.6, 2.6), col, 150, 1.2, to=(s_ * 5.0, 12, 0), wide=2.6)


# ================================================================================================
# ÓRBITA: o observatório na lua
# ================================================================================================
@arena
def observatorio(c):
    sky("#8f8fe0", "#5f5a9c", 0.50)
    sun((-0.50, -0.42, 0.74), "#fffaf0", 5.6, 0.012)
    moon = mat("rególito", "#b9b2c9", "#938ba8", rough=1.0, noise=1.1, tint=0.0, bump=0.5, bump_scale=9, spots=("#d6d0e2", 2.2, 0.32))
    crust = mat("rocha_lua", "#aaa2bf", "#80779a", rough=1.0, noise=2.0, tint=0.14, bump=0.4, bump_scale=12)
    pad = A.ladrilho("placa", "#d6d8e8", "#c3c5da", "#77789a", 1.5, 1.5, 0.05, 0.0, 0.0, 0.45, 0.1, sujo=0.18)
    white = tinta("branco", "#f4f5fb", "#dcdeea", edge_color="#ffffff", grime=0.2)
    violet = tinta("violeta", "#7a6fe0", "#5d53bd", edge_color="#d8d2ff", grime=0.2)
    dark = tinta("noite", "#2a2c4e", "#1e2040", edge_color="#8f92c8", grime=0.2)
    foil = mat("folha_ouro", "#ffc857", "#d98f24", rough=0.32, metal=0.75, noise=7, bump=0.9, bump_scale=16)
    steel = aco("aco", "#bcc3d8", rough=0.28)
    solar = A.ladrilho("solar", "#2f4fae", "#27429a", "#c9d4f2", 0.46, 0.46, 0.03, 0.0, 0.0, 0.2, 0.2, sujo=0.1, bump=0)
    glow = mat("luz_violeta", "#c9b0ff", "#a584ff", emit=1.5, tint=0)
    warm = mat("janela", "#ffe3a6", "#ffc566", emit=1.2, tint=0)
    lens = mat("lente", "#6fe0ff", "#2f8fe0", rough=0.1, emit=0.8, noise=2, tint=0)
    cry = [mat("cristal%d" % k, a, b, rough=0.15, noise=2.2, emit=0.6) for k, (a, b) in enumerate([("#b79cff", "#7a5cf0"), ("#7fe6ff", "#38a8f0")])]
    luz = luzes()

    def topo(k, m, ln, side):
        box((ln - 0.16, 0.36, 0.16), (0, 0.40, 0.68), foil if k % 2 else violet, bevel=0.05, seg=1, at=m)
        if k % 3 == 0:
            lathe([(0.0, 0.0), (0.12, 0.0), (0.10, 0.06), (0.0, 0.09)], (0, 0.40, 0.76), glow, 12, at=m)
    borda(c, 1.45, dark, white, violet, foil, luz, topo=topo, tampa=white)

    def poste(q, side):
        lathe([(0.0, 0.0), (0.30, 0.0), (0.30, 0.10), (0.20, 0.18), (0.17, 0.80), (0.25, 0.88), (0.25, 0.96), (0.0, 0.98)], q, white, 16, pri=1.2)
        torus(0.27, 0.035, (q[0], q[1], 0.92), foil, seg=16, side=5)
        ball(0.18, (q[0], q[1], 1.14), luz[side], seg=12, pri=1.2)
        torus(0.29, 0.022, (q[0], q[1], 1.14), foil, rot=(0.4, 0.2, 0), seg=18, side=4)
    postes(c, poste, 0.32)
    faixa(c.grow(0.55), c.grow(1.85), 0.0, pad, pri=1.0)
    lancil(c, 1.92, violet, 0.12, None, 1.6, 0.10)
    terreno([(-30, -28), (30, -28), (30, 70), (-30, 70)], [[tuple(p) for p in c.grow(1.85)]], -0.02, moon, 0.42)
    rect(-2.0, 13.2, 2.0, 17.6, 0.004, pad, 0.9)
    rect(-2.0, -20.0, 2.0, -13.2, 0.004, pad, 0.8)
    # As crateras e as pedras.
    for (x, y, r) in ((-9.6, 11.0, 1.7), (9.8, 6.4, 1.3), (-10.2, -2.0, 1.4), (6.6, -14.2, 1.5), (-6.4, -15.0, 1.1), (10.4, -9.0, 1.7), (-14, 28, 4.0), (12, 34, 5.0), (-6, 42, 3.4), (22, 24, 3.2), (3.5, 27, 2.2), (-22, 40, 4.6), (-10.6, -10.6, 1.2), (20, 48, 4.4)):
        lathe([(r * 1.55, 0.0), (r * 1.18, 0.10 * r), (r * 1.0, 0.20 * r), (r * 0.86, 0.10 * r), (r * 0.62, -0.005), (0.0, 0.004)], (x, y, 0.0), moon, 28, smooth=180, pri=0.8)
    for (x, y) in espalha(c, 40, 1.2, 2.6, lambda a, b: not (abs(a) < 2.6 and abs(b) > 12.5) and not (abs(a) > 7.8 and -6 < b < 13), x=(-12.5, 12.5), y=(-18.5, 26)):
        rocha((x, y, 0), R.uniform(0.18, 0.55), crust, (1.1, 1, 0.75), 7)
    for (x, y, r) in ((-24, 58, 9), (-8, 64, 7), (10, 62, 10), (26, 56, 9), (0, 72, 12)):
        rocha((x, y, -1.5), r, crust, (1.4, 1, 0.75), 14)
    # O observatório: a cúpula aberta, com o telescópio a sair.
    fy, fr = 20.2, 4.3
    lathe([(fr + 0.7, 0.0), (fr + 0.7, 0.35), (fr + 0.2, 0.5), (fr + 0.1, 2.3), (fr + 0.45, 2.45), (fr + 0.45, 2.75), (fr, 2.85)], (0, fy, 0), white, 40, pri=1.1)
    torus(fr + 0.46, 0.09, (0, fy, 2.6), foil, seg=40, side=5)
    slit = 0.30
    for a0, a1 in ((-PI / 2 + slit, PI * 1.5 - slit),):
        def casca(u, v, a0=a0, a1=a1):
            a, b = a0 + (a1 - a0) * u, v * PI / 2
            return (fr * math.cos(b) * math.cos(a), fy + fr * math.cos(b) * math.sin(a), 2.8 + fr * 0.96 * math.sin(b))
        sheet(casca, 40, 10, white, group="folhas", pri=1.1)
    for a in (-PI / 2 + slit, -PI / 2 - slit):
        tube([(fr * 1.01 * math.cos(PI / 2 * i / 12) * math.cos(a), fy + fr * 1.01 * math.cos(PI / 2 * i / 12) * math.sin(a), 2.8 + fr * 0.97 * math.sin(PI / 2 * i / 12)) for i in range(13)], 0.13, violet, seg=6, steps=1, pri=1.1)
    for i in range(8):
        a = -PI / 2 + (i - 3.5) * 0.62
        if abs(i - 3.5) > 0.6:
            q = Vector(((fr + 0.17) * math.cos(a), fy + (fr + 0.17) * math.sin(a), 1.35))
            lathe([(0.0, 0.0), (0.36, 0.0)], q, warm, 16, rot=(PI / 2, 0, a + PI / 2), pri=1.1)
            torus(0.38, 0.06, q, violet, rot=(PI / 2, 0, a + PI / 2), seg=16, side=5)
    box((1.7, 0.5, 2.1), (0, fy - fr - 0.05, 1.05), violet, bevel=0.10, seg=1)
    box((1.2, 0.56, 1.7), (0, fy - fr - 0.08, 0.88), dark, bevel=0.06, seg=1)
    box((1.35, 0.06, 0.09), (0, fy - fr - 0.36, 1.86), glow, bevel=0)
    tel = place((0, fy - 0.4, 4.0), (0.80, 0, 0.0))
    for z0, z1, r, m in ((0.0, 2.2, 0.72, white), (2.1, 4.6, 0.58, white), (4.5, 5.1, 0.72, foil)):
        lathe([(r * 0.8, z0), (r, z0 + 0.08), (r, z1 - 0.08), (r * 0.8, z1)], (0, 0, 0), m, 22, at=tel, pri=1.2)
    for z in (0.5, 1.7, 2.9, 4.0):
        torus(0.74 if z < 2 else 0.60, 0.06, (0, 0, z), violet, seg=20, side=5, at=tel)
    lathe([(0.0, 5.02), (0.60, 5.02)], (0, 0, 0), lens, 20, at=tel, pri=1.2)
    for s_ in (-1, 1):
        # Os painéis solares, a antena, os cristais, o módulo e o carrinho.
        for k in range(3):
            m = place((s_ * (6.6 + k * 2.6), 15.6 + 0.5 * k, 0), (0, 0, -s_ * 0.12))
            tube([(0, 0, 0), (0, 0, 1.0)], 0.09, steel, seg=7, steps=1, at=m)
            box((2.3, 1.7, 0.09), (0, 0, 1.15), solar, rot=(0.62, 0, 0), bevel=0, at=m, pri=1.1)
            for d in (-1.18, 1.18):
                box((0.07, 1.76, 0.13), (d, 0, 1.15), foil, rot=(0.62, 0, 0), bevel=0, at=m)
        cristais((s_ * 8.4, 9.6 if s_ < 0 else 11.0, 0), 6, 1.6, cry if s_ < 0 else cry[::-1], 0.9)
        cristais((s_ * 9.3, -5.6, 0), 6, 1.4, cry[::-1] if s_ < 0 else cry, 0.8)
        cristais((s_ * 4.6, -14.4, 0), 4, 0.9, cry, 0.6)
    m = place((-9.6, 4.0, 0), (0, 0, 0.3))
    prism([(1.05 * math.cos(PI * i / 4 + PI / 8), 1.05 * math.sin(PI * i / 4 + PI / 8)) for i in range(8)], 0.85, (0, 0, 1.25), foil, bevel=0.05, at=m, pri=1.1)
    lathe([(0.75, 1.65), (0.80, 2.0), (0.60, 2.5), (0.25, 2.7), (0.0, 2.72)], (0, 0, 0), white, 16, at=m, pri=1.1)
    lathe([(0.0, 0.0), (0.26, 0.0)], (0, -0.74, 2.15), lens, 14, rot=(1.35, 0, 0), at=m)
    for a in range(4):
        d = Vector((math.cos(a * PI / 2 + PI / 4), math.sin(a * PI / 2 + PI / 4), 0))
        tube([d * 0.9 + Vector((0, 0, 1.0)), d * 1.75 + Vector((0, 0, 0.12))], 0.06, steel, seg=6, steps=1, at=m)
        lathe([(0.0, 0.0), (0.28, 0.0), (0.22, 0.08), (0.0, 0.12)], d * 1.75, foil, 12, at=m)
    m = place((9.5, -0.6, 0), (0, 0, -0.4))
    box((1.1, 1.9, 0.30), (0, 0, 0.62), white, bevel=0.07, seg=1, at=m, pri=1.1)
    box((0.9, 0.8, 0.10), (0, -0.4, 0.84), solar, bevel=0, at=m)
    box((0.36, 0.36, 0.34), (0, 0.62, 1.20), violet, bevel=0.06, seg=1, at=m)
    tube([(0, 0.62, 0.7), (0, 0.62, 1.1)], 0.05, steel, seg=6, steps=1, at=m)
    lathe([(0.0, 0.0), (0.12, 0.0)], (0, 0.42, 1.22), lens, 12, rot=(PI / 2, 0, 0), at=m)
    for a in (-0.68, 0.68):
        for b in (-0.75, 0.0, 0.75):
            torus(0.24, 0.10, (a, b, 0.33), dark, rot=(0, PI / 2, 0), seg=14, side=6, at=m)
    m = place((-3.9, 14.6, 0), (0, 0, 0))
    tube([(0, 0, 0), (0, 0, 2.3)], 0.04, steel, seg=6, steps=1, at=m)
    box((1.15, 0.03, 0.70), (0.60, 0, 1.92), violet, bevel=0, at=m, pri=1.2)
    lathe([(0.0, 0.0), (0.20, 0.0)], (0.60, -0.02, 1.92), foil, 14, rot=(PI / 2, 0, 0), at=m)
    torus(0.30, 0.035, (0.60, -0.03, 1.92), white, rot=(PI / 2 + 0.9, 0.3, 0), seg=18, side=4, at=m)


# ================================================================================================
# ECLIPSE: o santuário, com o portal do eclipse
# ================================================================================================
@arena
def santuario(c):
    sky("#8f7fe0", "#4a3a78", 0.60)
    sun((-0.40, -0.44, 0.90), "#d9d0ff", 3.0, 0.05)
    slab = lajedo("laje_rachada", "#5a5275", "#443d5e", "#8a4dff", 1.25, 0.030, 0.6, 0.4)
    floor = A.ladrilho("piso", "#6b6288", "#585075", "#2a2440", 1.3, 1.3, 0.05, 0.0, 0.0, 0.42, 0.1, sujo=0.35)
    stone = mat("pedra", "#5f567c", "#443c5e", rough=0.75, noise=2.6, tint=0.14, bump=0.3, bump_scale=20, edge=0.5, edge_color="#b8acd8", grime=0.3)
    black = mat("obsidiana", "#2b2638", "#1b1726", rough=0.18, noise=3, tint=0.12, edge=0.6, edge_color="#a79cc8")
    silver = aco("prata", "#c9c4dc", rough=0.22)
    rune = mat("runa", "#a566ff", "#7a35ff", emit=1.9, noise=3, tint=0.08)
    white = mat("coroa_luz", "#e9dcff", "#c9a8ff", emit=2.2, tint=0)
    void = mat("vazio", "#0a0810", "#050409", rough=0.6, noise=2, tint=0)
    ground = mat("chao", "#544a70", "#3d3556", rough=0.95, noise=1.4, tint=0.0, bump=0.4, bump_scale=12, spots=("#6f5f98", 1.6, 0.3))
    flame = mat("fogo", "#d9b0ff", "#8a4dff", emit=2.0, noise=3, tint=0)
    cry = [mat("cristal%d" % k, a, b, rough=0.15, noise=2.2, emit=0.75) for k, (a, b) in enumerate([("#b07cff", "#7038f0"), ("#e08cff", "#b03cf0")])]
    luz = luzes()

    def topo(k, m, ln, side):
        box((ln - 0.12, 0.40, 0.14), (0, 0.40, 0.68), black, bevel=0.04, seg=1, at=m)
        for x in (-0.30, 0.0, 0.30):
            lathe([(0.075, 0.0), (0.05, 0.16 + 0.10 * (x == 0)), (0.0, 0.34 + 0.16 * (x == 0))], (x * ln, 0.42, 0.74), silver if x else black, 5, at=m, smooth=0)
        prism([(0, -0.14), (0.06, 0), (0, 0.14), (-0.06, 0)], 0.02, (0, 0.0, 0.36), rune, rot=(PI / 2, 0, 0), bevel=0, at=m, pri=1.2)
        for x in (-0.24, 0.24):
            prism([(0, -0.09), (0.035, 0), (0, 0.09), (-0.035, 0)], 0.02, (x * ln, 0.0, 0.36), rune, rot=(PI / 2, 0, 0), bevel=0, at=m, pri=1.2)
    borda(c, 1.45, black, stone, None, silver, luz, topo=topo, tampa=stone)

    def poste(q, side):
        lathe([(0.34, 0.0), (0.30, 0.16), (0.22, 0.22), (0.17, 0.90), (0.26, 1.0), (0.0, 1.02)], q, black, 6, pri=1.2, smooth=0)
        ball(0.18, (q[0], q[1], 1.28), luz[side], seg=12, pri=1.2)
        for a in (0.5, 2.6, 4.7):
            d = Vector((math.cos(a), math.sin(a), 0))
            tube([Vector(q) + d * 0.20 + Vector((0, 0, 0.98)), Vector(q) + d * 0.32 + Vector((0, 0, 1.22)), Vector(q) + d * 0.16 + Vector((0, 0, 1.56))], 0.035, silver, seg=5, r_end=0.008, steps=3)
    postes(c, poste, 0.34)
    faixa(c.grow(0.55), c.grow(1.95), 0.0, floor, pri=1.0)
    terreno([(-26, -26), (26, -26), (26, 60), (-26, 60)], [[tuple(p) for p in c.grow(1.9)]], -0.03, slab, 0.5)
    lancil(c, 2.0, stone, 0.18, lambda x, y: abs(x) < 2.3 and abs(y) > 12, 1.2, 0.22)
    rect(-2.0, -21, 2.0, -13.4, 0.004, floor, 0.8)
    # A escadaria e o portal: o disco negro com a coroa a arder, dentro do arco partido.
    fy = 18.6
    for i in range(6):
        box((7.2 - i * 0.5, 0.62, 0.30), (0, 14.6 + i * 0.6, 0.15 + i * 0.30), stone, bevel=0.03, seg=1, pri=1.1)
        box((0.5, 0.03, 0.06), (0, 14.28 + i * 0.6, 0.20 + i * 0.30), rune, bevel=0)
    box((9.0, 3.4, 2.0), (0, fy + 1.4, 0.95), stone, bevel=0.06, seg=1)
    cz, cr = 5.4, 2.9
    disc = place((0, fy + 0.6, cz), (PI / 2, 0, 0))
    lathe([(0.0, 0.34), (cr * 0.55, 0.30), (cr * 0.88, 0.16), (cr * 0.96, 0.0)], (0, 0, 0), void, 44, at=disc, pri=1.2)
    lathe([(cr * 0.95, 0.05), (cr * 1.04, 0.05)], (0, 0, 0), white, 44, at=disc, pri=1.2)
    n = 40
    prism([((cr * (1.40 if k % 4 == 0 else 1.16 if k % 2 == 0 else 1.06)) * math.cos(math.tau * k / n), (cr * (1.40 if k % 4 == 0 else 1.16 if k % 2 == 0 else 1.06)) * math.sin(math.tau * k / n)) for k in range(n)], 0.05, (0, 0, -0.02), rune, bevel=0, at=disc, pri=1.1)
    for a0, a1 in ((-0.35, 1.22), (1.92, 3.5)):
        for i in range(9):
            a = a0 + (a1 - a0) * (i + 0.5) / 9
            q = Vector((4.55 * math.cos(a), fy + 0.9, cz + 4.55 * math.sin(a)))
            box((1.0, 1.1, 0.86), q, stone if i % 2 else black, rot=(0, -a, 0), bevel=0.07, seg=1, pri=1.1)
            if i % 2 == 0:
                box((0.05, 0.08, 0.42), q + Vector((-0.45 * math.cos(a), -0.58, -0.45 * math.sin(a))), rune, rot=(0, -a, 0), bevel=0)
    for (x, z, r) in ((-0.9, 10.6, 0.5), (0.7, 11.0, 0.62), (0.0, 10.0, 0.32)):
        rocha((x, fy + 0.9, z), r, stone, (1.2, 1, 0.8), 8)
    K.lamp((0, fy - 1.6, 5.4), "#b98aff", 900, 3.0, to=(0, 10, 0), wide=2.9)
    for s_ in (-1, 1):
        # Os obeliscos com as runas, os guardiões, as colunas partidas, as pedras a flutuar e os braseiros.
        for (x, y, h) in ((6.3, 17.2, 5.6), (9.4, 14.4, 4.4), (10.6, 7.6, 3.6)):
            lathe([(0.95, 0.0), (0.95, 0.4), (0.72, 0.55), (0.50, h * 0.86), (0.0, h)], (s_ * x, y, 0), black, 4, rot=(0, 0, PI / 4), smooth=0, pri=1.1)
            for k in range(4):
                prism([(0, -0.17), (0.10, 0), (0, 0.17), (-0.10, 0)], 0.04, (s_ * x, y - 0.52 + 0.035 * k, 1.1 + k * 0.62), rune, rot=(PI / 2 - 0.05, 0, 0), bevel=0)
        for (x, y, h, t) in ((7.6, 11.9, 2.3, 0.0), (4.4, 14.1, 1.4, 0.0), (9.7, 1.6, 2.0, 0.0), (9.4, -4.6, 1.2, 0.0), (6.0, -13.4, 1.6, 0.0)):
            lathe([(0.62, 0.0), (0.62, 0.22), (0.50, 0.30), (0.44, 0.36), (0.42, h), (0.36, h + 0.06), (0.20, h - 0.05), (0.0, h + 0.10)], (s_ * x, y, 0), stone, 12, smooth=20)
        m = place((s_ * 8.4, -9.4, 0.45), (PI / 2, 0, 0.7 * s_))
        lathe([(0.0, -1.5), (0.44, -1.5), (0.42, 1.4), (0.0, 1.5)], (0, 0, 0), stone, 12, at=m, smooth=20)
        for (x, y, n_, h) in ((8.3, 9.4, 6, 1.9), (9.2, 4.6, 5, 1.4), (9.0, -2.0, 6, 1.7), (7.2, -11.2, 6, 1.6), (4.5, -15.6, 4, 1.1), (5.6, 15.0, 5, 1.2)):
            cristais((s_ * x, y, 0), n_, h, cry if s_ < 0 else cry[::-1], 0.85)
        for (x, y) in ((2.75, 13.6), (2.7, -14.0)):
            lathe([(0.34, 0.0), (0.20, 0.14), (0.13, 0.8), (0.40, 1.02), (0.46, 1.2), (0.36, 1.2), (0.0, 1.08)], (s_ * x, y, 0), black, 8, smooth=0)
            for k in range(3):
                a = k * 2.1
                lathe([(0.0, 0.0), (0.17, 0.14), (0.12, 0.38), (0.0, 0.72 - 0.12 * k)], (s_ * x + 0.09 * math.cos(a), y + 0.09 * math.sin(a), 1.12), flame, 7, group="folhas", sway=0.8)
        for (x, y, z, r) in ((11.0, 17.5, 4.6, 0.9), (12.0, 12.4, 3.4, 0.7), (8.0, 21.5, 7.6, 1.1), (11.6, 22.0, 6.2, 0.8)):
            rocha((s_ * x, y, z), r, stone, (1.2, 1, 0.9), 9)
    for (x, y, r) in ((-15, 34, 4.5), (-5, 40, 5.0), (8, 38, 4.6), (18, 33, 5.0), (0, 50, 7), (-20, 46, 6), (21, 47, 6)):
        lathe([(r, 0.0), (r * 0.7, r * 1.2), (r * 0.24, r * 2.4), (0.0, r * 2.9)], (x, y, -0.5), stone, 6, smooth=0, pri=0.4)


# ================================================================================================
# HÉLIO: o templo do sol, no cimo da cidade
# ================================================================================================
@arena
def coroa(c):
    sky("#8fd0f8", "#fff0cc", 0.95)
    sun((-0.42, -0.48, 0.82), "#fff0c8", 5.0, 0.03)
    marble = mat("marmore", "#f7f1e4", "#ddd0b8", rough=0.45, noise=1.6, tint=0.06, bump=0.08, edge=0.3, edge_color="#ffffff", grime=0.22, grime_color=(0.35, 0.24, 0.10))
    floor = A.ladrilho("lajes", "#f0e4cb", "#e0cfae", "#c79a4a", 1.5, 1.5, 0.05, 0.0, 0.0, 0.4, sujo=0.12)
    band = A.ladrilho("faixa_azul", "#2f68c4", "#2759ad", "#e8b84a", 0.62, 0.62, 0.05, PI / 4, 0.0, 0.35, sujo=0.12)
    gold = mat("ouro", "#ffc93c", "#e09a1a", rough=0.24, metal=0.80, noise=7, edge=0.4, edge_color="#fff2c0", grime=0.2)
    blue = tinta("azul_real", "#2a5cc0", "#1f479c", edge_color="#d8e6ff", grime=0.2)
    cloth = mat("estandarte", "#2f62c8", "#234e9f", rough=0.9, noise=2, tint=0.05)
    water = mat("agua", "#38b8d8", "#1f8fc0", rough=0.08, noise=1.2, tint=0.0, emit=0.12)
    fire = mat("fogo", "#ffd23a", "#ff8a14", emit=1.9, noise=3, tint=0)
    core = mat("nucleo", "#fff3b8", "#ffd85a", emit=1.7, noise=1.5, tint=0)
    grass = mat("relvado", "#86b552", "#6a9a42", rough=0.95, noise=2.4, tint=0.05)
    greens = verdes()
    cyp = mat("cipreste", "#4f8a48", "#2f6236", rough=0.9, noise=5, tint=0.14, bump=0.6, bump_scale=24)
    soil = mat("terra", "#8a6240", "#6a4830", rough=0.95)
    luz = luzes()

    def sol(m, r, pri=1.2, n=16):
        """O sol em relevo, de frente para -Y."""
        prism([(r * (1.0 if k % 2 == 0 else 0.66) * math.cos(math.tau * k / (2 * n)), r * (1.0 if k % 2 == 0 else 0.66) * math.sin(math.tau * k / (2 * n))) for k in range(2 * n)], r * 0.10, (0, 0, 0), gold, bevel=0, at=m, pri=pri)
        lathe([(r * 0.60, 0.0), (r * 0.60, r * 0.14), (r * 0.50, r * 0.16), (r * 0.46, r * 0.10)], (0, 0, 0), gold, 28, at=m, pri=pri)
        lathe([(0.0, r * 0.18), (r * 0.30, r * 0.15), (r * 0.48, r * 0.07)], (0, 0, 0), core, 24, at=m, pri=pri)

    def topo(k, m, ln, side):
        box((ln - 0.10, 0.34, 0.10), (0, 0.40, 0.66), marble, bevel=0.03, seg=1, at=m)
        if k % 2 == 0:
            lathe([(0.0, 0.0), (0.12, 0.0), (0.08, 0.08), (0.16, 0.22), (0.19, 0.28), (0.0, 0.24)], (0, 0.40, 0.70), gold, 12, at=m)
            roseta(m @ Vector((0, 0.40, 0.92)), 6, 0.26, 0.13, [greens[1], greens[3]], rise=1.0, droop=0.7, nv=2)
        lathe([(0.0, 0.0), (0.12, 0.0), (0.10, 0.03), (0.0, 0.05)], (0, 0.0, 0.36), gold, 12, rot=(PI / 2, 0, 0), at=m, pri=1.2)
    borda(c, 1.45, marble, marble, blue, gold, luz, topo=topo, tampa=marble)

    def poste(q, side):
        lathe([(0.0, 0.0), (0.32, 0.0), (0.32, 0.12), (0.22, 0.18), (0.18, 0.24), (0.16, 0.86), (0.24, 0.94), (0.30, 1.02), (0.0, 1.04)], q, marble, 16, pri=1.2)
        for z in (0.22, 0.90):
            torus(0.20, 0.035, (q[0], q[1], z), gold, seg=16, side=5)
        ball(0.18, (q[0], q[1], 1.20), luz[side], seg=12, pri=1.2)
    postes(c, poste, 0.32)
    faixa(c.grow(0.55), c.grow(1.35), 0.0, floor, pri=1.0)
    faixa(c.grow(1.35), c.grow(1.90), 0.004, band, pri=1.0)
    terreno([(-13, -22), (13, -22), (13, 15.4), (-13, 15.4)], [[tuple(p) for p in c.grow(1.88)]], -0.01, floor, 0.7)
    rect(-40, 15, 40, 90, -7.0, mat("vale", "#a9c98a", "#7fae7a", rough=1.0, noise=0.25, tint=0, spots=("#f0e2c0", 0.5, 0.35)), 0.15)
    # A escadaria e o templo, com o sol grande no frontão.
    fy = 19.4
    for i in range(7):
        box((13.0 - i * 0.7, 0.62, 0.28), (0, 14.4 + i * 0.6, 0.14 + i * 0.28), marble, bevel=0.03, seg=1, pri=1.1)
    box((2.6, 4.3, 0.06), (0, 16.3, 1.13), cloth, rot=(0.437, 0, 0), bevel=0, pri=1.1)
    for s_ in (-1, 1):
        box((0.14, 4.3, 0.08), (s_ * 1.3, 16.3, 1.15), gold, rot=(0.437, 0, 0), bevel=0)
    box((16.5, 6.0, 2.0), (0, fy + 2.0, 1.0), marble, bevel=0.05, seg=1)

    def coluna(x, y, z, h, r=0.46):
        lathe([(r * 1.5, 0.0), (r * 1.5, 0.16), (r * 1.2, 0.22), (r * 1.05, 0.40), (r, 0.5), (r * 0.86, h - 0.6), (r * 1.1, h - 0.42), (r * 1.45, h - 0.16), (r * 1.45, h), (0.0, h)], (x, y, z), marble, 16, pri=1.1)
        for q in (0.42, h - 0.52):
            torus(r * (1.06 if q < 1 else 0.92), 0.07, (x, y, z + q), gold, seg=16, side=5)
        for i in range(8):
            a = i * PI / 4
            tube([(x + r * 0.99 * math.cos(a), y + r * 0.99 * math.sin(a), z + 0.6), (x + r * 0.86 * math.cos(a), y + r * 0.86 * math.sin(a), z + h - 0.7)], 0.05, marble, seg=4, steps=1)
    for x in (-7.2, -4.8, -2.4, 2.4, 4.8, 7.2):
        coluna(x, fy, 2.0, 4.6)
    box((16.6, 1.5, 0.9), (0, fy, 7.0), marble, bevel=0.05, seg=1, pri=1.1)
    box((16.8, 1.56, 0.16), (0, fy, 6.72), gold, bevel=0.02, seg=1)
    box((14.6, 0.3, 4.6), (0, fy + 2.4, 4.3), mat("fundo_templo", "#3a5a9c", "#2a4478", rough=0.9, noise=1.5), bevel=0)
    prism([(-8.6, 0.0), (8.6, 0.0), (0, 3.4)], 1.5, (0, fy, 7.45), marble, rot=(PI / 2, 0, 0), bevel=0.05, pri=1.1)
    sol(place((0, fy - 1.25, 5.6), (PI / 2, 0, 0)), 3.1)
    for s_ in (-1, 1):
        # Colunatas, espelhos de água, braseiros, estandartes, ciprestes e canteiros.
        for y in (11.6, 7.4, 3.2, -1.0, -5.2, -9.4):
            coluna(s_ * 9.9, y, 0.0, 4.2, 0.40)
        box((1.1, 23.4, 0.5), (s_ * 9.9, 1.1, 4.45), marble, bevel=0.05, seg=1)
        box((1.16, 23.5, 0.12), (s_ * 9.9, 1.1, 4.22), gold, bevel=0)
        for (y, l) in ((8.6, 4.2), (-6.4, 4.2)):
            x = s_ * 8.55
            box((1.35, l, 0.28), (x, y, 0.12), marble, bevel=0.04, seg=1)
            box((1.05, l - 0.3, 0.06), (x, y, 0.27), water, bevel=0)
            for d in (-1, 1):
                box((0.07, l - 0.2, 0.05), (x + d * 0.56, y, 0.29), gold, bevel=0)
        m = place((s_ * 8.6, 1.1, 0), (0, 0, 0))
        lathe([(0.0, 0.0), (0.72, 0.0), (0.72, 0.18), (0.40, 0.30), (0.22, 0.42), (0.20, 1.0), (0.66, 1.34), (0.74, 1.54), (0.60, 1.54), (0.0, 1.40)], (0, 0, 0), gold, 20, at=m, pri=1.1)
        for (x, y, z, k_) in ((s_ * 8.6, 1.1, 1.42, 1.0), (s_ * 4.2, 13.6, 1.05, 0.72), (s_ * 3.6, -14.0, 1.05, 0.72)):
            if k_ < 1:
                lathe([(0.0, 0.0), (0.42, 0.0), (0.24, 0.16), (0.16, 0.7), (0.46, 0.98), (0.50, 1.10), (0.40, 1.10), (0.0, 1.0)], (x, y, 0), gold, 16)
            for k in range(4):
                a = k * 1.7
                lathe([(0.0, 0.0), (0.26 * k_, 0.20 * k_), (0.18 * k_, 0.55 * k_), (0.0, (1.15 - 0.13 * k) * k_)], (x + 0.16 * k_ * math.cos(a), y + 0.16 * k_ * math.sin(a), z), fire, 8, group="folhas", sway=0.8)
        for (x, y, h) in ((5.9, 14.4, 4.4), (8.3, 15.2, 5.0), (11.6, 14.6, 4.8), (12.0, 5.0, 4.4), (12.0, -3.2, 4.2), (6.6, -14.4, 3.0), (9.2, -13.2, 3.4)):
            lathe([(0.0, 0.0), (0.16, 0.0), (0.16, 0.5), (0.0, 0.5)], (s_ * x, y, 0), soil, 8)
            lathe([(0.0, 0.35), (0.42, 0.5), (0.62, h * 0.28), (0.52, h * 0.62), (0.22, h * 0.9), (0.0, h)], (s_ * x, y, 0), cyp, 11, group="folhas", sway=0.12, smooth=180)
            lathe([(0.0, 0.0), (0.72, 0.0), (0.72, 0.22), (0.60, 0.26), (0.0, 0.22)], (s_ * x, y, 0), marble, 14)
        for y in (9.5, 5.3, -3.1):
            box((0.05, 1.35, 2.4), (s_ * 9.35, y, 2.75), cloth, bevel=0, pri=1.1)
            box((0.09, 1.5, 0.09), (s_ * 9.35, y, 3.96), gold, bevel=0)
            sol(place((s_ * 9.31, y, 2.95), (PI / 2, 0, -s_ * PI / 2)), 0.42, 1.0, 10)
        rect(s_ * 5.2 if s_ > 0 else -12.6, -21, 12.6 if s_ > 0 else -5.2, -16.4, 0.01, grass, 0.5)


# ================================================================================================
# MAGNUS: o estaleiro do íman, com a sucata que lhe obedece
# ================================================================================================
@arena
def posto_05(c):
    sky("#8796d4", "#9a7aa4", 0.95)
    sun((-0.40, -0.46, 0.90), "#f0e6ff", 3.7, 0.05)
    plate = A.ladrilho("chapa_cais", "#717a90", "#5f677c", "#30343f", 1.7, 1.7, 0.05, 0.0, 0.0, 0.5, 0.35, sujo=0.35)
    quay = mat("cais", "#5c6074", "#4a4e60", rough=0.9, noise=1.4, tint=0.05, bump=0.2, spots=("#806050", 0.9, 0.26))
    haz = A.ladrilho("aviso_iman", "#f7c02c", "#f7c02c", "#23252c", 0.42, 3.0, 0.30, 0.785, 0.0, 0.6, bump=0)
    steel = aco("aco", "#b4bcc8", rough=0.32, edge=0.5)
    dark = ferro_("ferro", "#3b404c")
    red = tinta("vermelho_iman", "#d8352c", "#b2241e", edge_color="#f4c9c0", grime=0.3)
    tip = aco("ponta_iman", "#e2e8f0", rough=0.24, edge=0.7)
    yellow = tinta("amarelo_perigo", "#f7c02c", "#e0a516", edge_color="#5d5f66", grime=0.35)
    black = tinta("preto_perigo", "#2a2d36", "#1e2129", edge_color="#8f97a6", grime=0.3)
    purple = tinta("roxo", "#7650cc", "#5b3aa8", edge_color="#d5c8f4", grime=0.35)
    orange = tinta("laranja", "#e2762e", "#bf571e", edge_color="#f4d9c4", grime=0.45)
    teal = tinta("verde_ct", "#2f9098", "#226f78", edge_color="#c4e4e6", grime=0.45)
    copper = mat("cobre", "#e08a52", "#a85a2e", rough=0.3, metal=0.85, noise=6, edge=0.3)
    rust = mat("ferrugem", "#a65f36", "#74401f", rough=0.85, metal=0.2, noise=5, tint=0.22, edge=0.4, edge_color="#d09a6a", grime=0.4)
    rubber = mat("borracha", "#2b2d34", "#1e2026", rough=0.9, noise=6)
    field = mat("campo_iman", "#c8a0ff", "#9a5cff", emit=1.9, noise=2, tint=0)
    lamp_ = mat("projetor", "#fff2d6", emit=2.0, tint=0)
    win = mat("janela", "#ffd890", "#ffb95a", emit=1.1, noise=1.0, tint=0.2)
    far_ = mat("hangar_longe", "#454a68", "#363a56", rough=0.95, noise=0.6)
    luz = luzes()
    junk = [steel, rust, dark, red, purple, yellow, teal, orange, rust]

    def topo(k, m, ln, side):
        if k % 2 == 0:
            # Uma bobina deitada na borda, com o miolo de aço.
            cyl(0.07, ln * 0.74, (0, 0.38, 0.80), steel, rot=(0, PI / 2, 0), seg=8, bevel=0, at=m)
            for i in range(6):
                torus(0.105, 0.036, ((i - 2.5) * ln * 0.095, 0.38, 0.80), copper, rot=(0, PI / 2, 0), seg=9, side=4, at=m, pri=1.1)
            for x in (-1, 1):
                box((0.07, 0.30, 0.30), (x * ln * 0.33, 0.38, 0.76), dark, bevel=0, at=m)
        else:
            box((ln * 0.62, 0.30, 0.06), (0, 0.38, 0.69), purple, bevel=0.015, seg=1, at=m)
            for x in (-0.22, 0.22):
                cyl(0.045, 0.05, (x * ln, 0.38, 0.73), steel, seg=6, bevel=0, at=m)
    borda(c, 1.40, dark, purple, plate, yellow, luz, topo=topo, tampa=dark)

    def poste(q, side):
        # Uma bobina em pé, com a bola da equipa por cima.
        lathe([(0.0, 0.0), (0.31, 0.0), (0.31, 0.12), (0.24, 0.17), (0.0, 0.17)], q, dark, 14, pri=1.1)
        cyl(0.13, 0.75, (q[0], q[1], 0.52), steel, seg=10, bevel=0)
        for i in range(6):
            torus(0.185, 0.050, (q[0], q[1], 0.25 + i * 0.098), copper, seg=12, side=5, pri=1.1)
        lathe([(0.0, 0.84), (0.25, 0.84), (0.27, 0.90), (0.20, 0.97), (0.0, 0.97)], q, dark, 14)
        ball(0.165, (q[0], q[1], 1.08), luz[side], seg=12, pri=1.2)
    postes(c, poste, 0.32)
    faixa(c.grow(0.55), c.grow(1.80), 0.0, plate, pri=1.0)
    faixa(c.grow(1.80), c.grow(2.14), 0.006, haz, pri=1.0)
    terreno([(-20, -24), (20, -24), (20, 26), (-20, 26)], [[tuple(p) for p in c.grow(2.10)]], -0.02, quay, 0.5)

    def trelica(a, b, w, m, n, r=0.075):
        """Uma viga de treliça de `a` a `b`, com `n` cruzes por face."""
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        s = d.cross(Vector((0, 1, 0)) if abs(d.z) > 0.7 else Vector((0, 0, 1))).normalized() * (w / 2)
        t = d.cross(s).normalized() * (w / 2)
        ring = [s + t, t - s, -s - t, s - t]
        for q in ring:
            tube([a + q, b + q], r, m, seg=4, steps=1)
        for i in range(n):
            p0, p1 = a.lerp(b, i / n), a.lerp(b, (i + 1) / n)
            for j in range(4):
                q0, q1 = ring[j], ring[(j + 1) % 4]
                if (i + j) % 2:
                    q0, q1 = q1, q0
                tube([p0 + q0, p1 + q1], r * 0.6, m, seg=4, steps=1, caps=False)

    def contentor(x, y, z, m, yaw=0.0, w=3.7, d=1.6, h=1.6, n=11):
        at = place((x, y, z), (0, 0, yaw))
        box((w - 0.08, d - 0.08, h - 0.08), (0, 0, h / 2), m, bevel=0, at=at, pri=0.9)
        for k in range(n):
            for s2 in (-1, 1):
                box((w / n * 0.52, 0.07, h - 0.22), (-w / 2 + (k + 0.5) * w / n, s2 * (d / 2 - 0.045), h / 2), m, bevel=0, at=at, pri=0.9)
        for zz in (0.06, h - 0.06):
            for s2 in (-1, 1):
                box((w, 0.10, 0.12), (0, s2 * (d / 2 - 0.03), zz), m, bevel=0, at=at)
                box((0.10, d, 0.12), (s2 * (w / 2 - 0.05), 0, zz), m, bevel=0, at=at)
        for sx in (-1, 1):
            for sy in (-1, 1):
                box((0.13, 0.13, h), (sx * (w / 2 - 0.05), sy * (d / 2 - 0.05), h / 2), steel, bevel=0, at=at)
            # As portas, com as trancas.
            for sy in (-0.42, 0.42):
                box((0.04, 0.06, h - 0.3), (sx * (w / 2 + 0.01), sy * d / 2, h / 2), steel, bevel=0, at=at)

    def peca(kind, at, m, q=1.0):
        """Uma peça de sucata; `at` = a matriz dela."""
        if kind == 0:
            gear(0.36 * q, 10, 0.13, (0, 0, 0), m, hole=0.38, at=at)
        elif kind == 1:
            sheet(lambda u, v: ((u - 0.5) * 0.95 * q, (v - 0.5) * 0.74 * q, 0.13 * math.sin(u * 5) + 0.08 * math.cos(v * 6)), 4, 3, m, thick=0.03, at=at)
        elif kind == 2:
            lathe([(0.15, -0.52 * q), (0.15, 0.52 * q), (0.11, 0.52 * q), (0.11, -0.52 * q), (0.15, -0.52 * q)], (0, 0, 0), m, 9, at=at)
        elif kind == 3:
            for y in (-0.10, 0.10):
                box((1.10 * q, 0.05, 0.20), (0, y, 0), m, bevel=0, at=at)
            box((1.10 * q, 0.20, 0.05), (0, 0, 0), m, bevel=0, at=at)
        elif kind == 4:
            torus(0.30 * q, 0.115, (0, 0, 0), rubber, seg=13, side=6, at=at)
        elif kind == 5:
            box((0.52 * q, 0.42 * q, 0.38 * q), (0, 0, 0), m, bevel=0.05, seg=1, at=at)
        else:
            cyl(0.20 * q, 0.48 * q, (0, 0, 0), m, seg=10, bevel=0.02, at=at)

    def monte(cx, cy, w, h, n):
        ball(1.0, (cx, cy, -0.05), rust, scale=(w * 0.80, w * 0.72, h * 0.72), seg=12, rough=0.12)
        for k in range(n):
            a, d = k * 2.39996, ((k + 0.5) / n) ** 0.62
            x, y = cx + w * d * math.cos(a), cy + w * 0.9 * d * math.sin(a)
            z = h * (1.0 - d * d) * R.uniform(0.78, 1.0) + 0.10
            peca(k % 7, place((x, y, z), (R.uniform(-0.9, 0.9), R.uniform(-0.9, 0.9), R.random() * 6)), R.choice(junk), R.uniform(0.75, 1.15))
    # O pórtico, de um lado ao outro do cais, com o grande íman em ferradura.
    gy = 17.6
    for s_ in (-1, 1):
        for y in (gy - 1.5, gy + 1.5):
            trelica((s_ * 9.3, y, 0.35), (s_ * 8.8, gy + (y - gy) * 0.45, 8.9), 0.62, yellow, 7)
            box((1.3, 1.1, 0.5), (s_ * 9.3, y, 0.25), dark, bevel=0.06, seg=1)
        trelica((s_ * 9.05, gy - 1.05, 4.6), (s_ * 9.05, gy + 1.05, 4.6), 0.40, yellow, 2, 0.06)
        box((0.16, 30, 0.14), (s_ * 9.3, gy - 3, 0.05), steel, bevel=0)
    for y in (gy - 0.62, gy + 0.62):
        box((21.0, 0.46, 0.95), (0, y, 9.2), yellow, bevel=0.03, seg=1, pri=1.1)
        for k in range(14):
            prism([(-0.36, -0.47), (0.0, -0.47), (0.36, 0.47), (0.0, 0.47)], 0.02, (-9.75 + k * 1.5, y - 0.235, 9.2), black, rot=(PI / 2, 0, 0), bevel=0)
    box((2.6, 2.1, 0.66), (0, gy, 9.95), dark, bevel=0.08, seg=1)
    for x in (-0.7, 0.7):
        cyl(0.42, 0.5, (x, gy - 0.8, 9.95), copper, rot=(0, PI / 2, 0), seg=14)
        for y in (-0.35, 0.35):
            verga((x, gy + y, 9.6), (x * 1.1, gy + y * 0.6, 7.75), 0.05, dark, seg=5)
    ix, iz, r = 0.0, 5.55, 1.72
    box((2.5, 1.0, 0.34), (ix, gy, iz + r * 1.36), dark, bevel=0.06, seg=1)
    pts = [(r * 1.38 * math.cos(PI * i / 22), r * 1.38 * math.sin(PI * i / 22)) for i in range(23)]
    pts += [(r * 0.70 * math.cos(PI * i / 22), r * 0.70 * math.sin(PI * i / 22)) for i in range(22, -1, -1)]
    prism(pts, 1.12, (ix, gy, iz), red, rot=(PI / 2, 0, 0), bevel=0.05, pri=1.2)
    for s_ in (-1, 1):
        x = ix + s_ * r * 1.04
        box((r * 0.68, 1.12, 1.15), (x, gy, iz - 0.57), red, bevel=0.05, seg=1, pri=1.2)
        box((r * 0.72, 1.18, 0.80), (x, gy, iz - 1.52), tip, bevel=0.06, seg=1, pri=1.3)
        box((r * 0.50, 0.04, 0.13), (x, gy - 0.60, iz - 1.52), field, bevel=0, pri=1.2)
        for q in range(5):
            z = iz - 0.12 - q * 0.21
            tube([(x + a * r * 0.40, gy + b * 0.63, z) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))], 0.095, copper, seg=6, steps=1, pri=1.1)
    # A sucata presa no campo dele: a bola de peças entre os polos e as que ainda sobem.
    for k in range(34):
        z = 1 - 2 * (k + 0.5) / 34
        a = k * 2.39996
        d = Vector((math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z))
        m = Matrix.Translation(Vector((ix, gy - 0.1, 2.75)) + d * R.uniform(0.72, 0.98)) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Rotation(R.random() * 6, 4, "Z")
        peca((k * 3) % 7, m, junk[k % 9], 0.85)
    ball(0.72, (ix, gy - 0.1, 2.75), dark, seg=10, rough=0.1)
    for (rr, z) in ((1.75, 2.05), (1.95, 2.75), (1.75, 3.45)):
        torus(rr, 0.035, (ix, gy - 0.1, z), field, rot=(0.12, 0.10, 0), seg=40, side=4, pri=1.1)
    for k in range(16):
        s_ = -1 if k % 2 else 1
        x, y, z = s_ * R.uniform(2.3, 5.8), gy - R.uniform(0.4, 3.6), R.uniform(1.6, 4.3)
        peca(k % 7, place((x, y, z), (R.random() * 6, R.random() * 6, R.random() * 6)), junk[(k * 2) % 9], R.uniform(0.7, 1.0))
    for s_ in (-1, 1):
        for (dx, dz, sag) in ((1.9, -3.0, 0.7), (3.4, -2.2, 0.9), (4.9, -1.2, 1.0)):
            a, b = Vector((ix + s_ * r * 1.04, gy - 0.5, iz - 1.95)), Vector((ix + s_ * (r + dx), gy - 1.6, iz - 1.95 + dz * 0.55))
            tube([a.lerp(b, i / 8) - Vector((0, 0, sag * math.sin(PI * i / 8))) for i in range(9)], 0.026, field, seg=4, steps=1)
    monte(0.0, gy - 0.1, 1.9, 0.85, 26)
    monte(-4.6, gy - 0.9, 2.0, 1.5, 46)
    monte(4.7, gy - 0.9, 2.0, 1.5, 46)
    # O muro de contentores, com os hangares iluminados por trás.
    cols = [teal, orange, purple, red, teal, purple, orange]
    for j, (row, off) in enumerate((((-1, 0, 1, 2, 3, 4, 5, 6), 0.0), ((0, 1, 2, 3, 4, 5, 6), 1.2), ((0, 1, 3, 4, 6), 0.4), ((1, 4), 0.9))):
        for i in row:
            contentor(-11.4 + i * 3.8 + off, 22.6 + (0.12 if (i + j) % 2 else -0.1), j * 1.62, cols[(i * 2 + j * 3) % 7], 0.0)
    rect(-60, 26, 60, 95, -0.8, mat("agua_cais", "#4a5590", "#3a4476", rough=0.25, noise=0.4, tint=0, spots=("#7a7fc0", 0.5, 0.30)), 0.15)
    for (x, w, h) in ((-22, 13, 9), (-9.5, 9, 7), (1.5, 11, 10), (14, 10, 7.5), (26, 12, 9.5)):
        box((w, 6, h), (x, 41, h / 2 - 1), far_, bevel=0, pri=0.5)
        prism([(-w / 2 - 0.3, 0.0), (w / 2 + 0.3, 0.0), (0, 1.9)], 6.2, (x, 41, h - 1), far_, rot=(PI / 2, 0, 0), bevel=0, pri=0.5)
        for i in range(int(w // 1.7)):
            for z in (h * 0.42, h * 0.68):
                if (i * 7 + int(z * 3)) % 4:
                    box((0.8, 0.05, 0.7), (x - w / 2 + 1.3 + i * 1.7, 37.95, z), win, bevel=0, pri=0.5)
    for s_ in (-1, 1):
        # Os cantos: contentores, montes de sucata, a torre dos projetores.
        contentor(s_ * 8.6, 10.4, 0.0, orange if s_ > 0 else teal, s_ * -0.95)
        contentor(s_ * 10.6, 6.6, 0.0, purple if s_ > 0 else orange, s_ * -1.30)
        contentor(s_ * 9.0, 10.6, 1.60, purple if s_ > 0 else red, s_ * -0.80)
        monte(s_ * 6.7, 13.0, 1.25, 0.85, 22)
        trelica((s_ * 9.9, 14.2, 0), (s_ * 9.9, 14.2, 6.2), 0.55, dark, 6, 0.055)
        for i in range(2):
            m = place((s_ * 9.9 - s_ * 0.2, 13.9, 5.6 + i * 0.85), (-0.55, 0, s_ * -0.45))
            box((1.5, 0.35, 0.66), (0, 0, 0), black, bevel=0.05, seg=1, at=m)
            for x in (-0.38, 0.38):
                cyl(0.24, 0.06, (x, -0.19, 0), lamp_, rot=(PI / 2, 0, 0), seg=12, bevel=0, at=m)
        K.lamp((s_ * 9.5, 13.2, 6.0), "#ffe2b8", 520, 1.0, to=(s_ * 5.5, 12.6, 0), wide=2.0)
        # A meio do campo só cabe uma fila: bidões e bobinas.
        for (x, y, m) in ((8.95, 2.0, yellow), (9.45, 1.1, rust), (8.95, 0.2, teal), (9.5, -0.9, purple), (8.9, -2.2, yellow)):
            barril((s_ * x, y, 0), 0.36, 1.0, m, steel, 11)
        contentor(s_ * 8.3, -9.4, 0.0, red if s_ > 0 else purple, s_ * 0.95)
        monte(s_ * 5.3, -13.7, 1.35, 0.95, 26)
        for i in range(4):
            torus(0.42, 0.17, (s_ * 6.6, -11.9, 0.17 + i * 0.32), rubber, seg=14, side=6)
    K.lamp((0, gy - 1.4, 4.4), "#b684ff", 900, 2.0, to=(0, 11, 0), wide=2.7)
    # O empilhador, a meio de uma volta, e o prato magnético cá à frente.
    m = place((-3.4, -15.4, 0), (0, 0, 2.5))
    box((1.05, 1.7, 0.55), (0, 0, 0.55), yellow, bevel=0.08, seg=1, at=m, pri=1.1)
    box((0.95, 0.55, 0.55), (0, 0.55, 0.98), black, bevel=0.08, seg=1, at=m)
    box((0.5, 0.45, 0.35), (0, -0.05, 0.95), rubber, bevel=0.06, seg=1, at=m)
    for x in (-0.46, 0.46):
        for y in (-0.72, 0.42):
            tube([(x, y, 0.8), (x * 0.92, y * 0.9, 1.95)], 0.045, black, seg=5, steps=1, at=m)
        box((0.09, 0.10, 1.9), (x * 0.62, -0.98, 1.0), dark, bevel=0, at=m)
        box((0.12, 0.95, 0.06), (x * 0.55, -1.45, 0.16), steel, bevel=0, at=m)
        for y in (-0.58, 0.60):
            torus(0.20, 0.10, (x * 1.12, y, 0.30), rubber, rot=(0, PI / 2, 0), seg=12, side=6, at=m)
    box((1.0, 1.25, 0.07), (0, -0.15, 1.98), black, bevel=0.03, seg=1, at=m)
    lathe([(0.0, 0.10), (1.05, 0.10), (1.20, 0.05), (1.25, 0.0)], (1.6, -15.6, 0), dark, 26)
    lathe([(0.72, 0.112), (0.88, 0.112)], (1.6, -15.6, 0), field, 26)
    lathe([(0.0, 0.16), (0.42, 0.16), (0.48, 0.10)], (1.6, -15.6, 0), steel, 18)
    for k in range(5):
        a = 0.6 + k * 1.27
        peca((k * 2) % 7, place((1.6 + 0.6 * math.cos(a), -15.6 + 0.6 * math.sin(a), 0.75 + 0.22 * (k % 3)), (R.random() * 6, R.random() * 6, 0)), junk[k], 0.7)


# ------------------------------------------------------------------------------------------------
def campo_de_prova(c):
    """O chão do campo (é do jogo): só para a luz e para a prova."""
    me = bpy.data.meshes.new("campo")
    me.from_pydata([(p.x, p.y, 0.0) for p in c.rim], [], [list(range(len(c.rim)))[::-1]])
    o = bpy.data.objects.new("campo", me)
    bpy.context.scene.collection.objects.link(o)
    m = bpy.data.materials.new("campo")
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*K.rgb("#274a45"), 1)
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.35
    me.materials.append(m)
    return o


CHAO = (-8.0, -12.0, 16.0, 24.0)          # o retângulo do chão do campo na imagem da luz: x, y, largura, altura
SOL_LARGO = 0.75                          # o sol visto da arena, em radianos: tão largo que nenhuma sombra desenha uma mancha de aresta viva no chão


def cozer_chao(name, c):
    """A luz que chega ao chão do campo (o encosto da borda, as cores que refletem nele), para o jogo a multiplicar no chão dele."""
    import numpy as np
    import subprocess
    sc = bpy.context.scene
    o = bpy.data.objects["campo"]
    uv = o.data.uv_layers.new(name="UVMap")
    for loop in o.data.loops:
        p = o.data.vertices[loop.vertex_index].co
        uv.data[loop.index].uv = ((p.x - CHAO[0]) / CHAO[2], (p.y - CHAO[1]) / CHAO[3])
    m = o.data.materials[0]
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.8, 0.8, 0.8, 1)
    b.inputs["Roughness"].default_value = 1.0
    b.inputs["Specular IOR Level"].default_value = 0.0
    side = 512
    img = bpy.data.images.new("chao", side, side, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = img
    m.node_tree.nodes.active = t
    bpy.ops.object.select_all(action="DESELECT")
    o.hide_render = False
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    # Sem a sombra do sol: no campo só fica o encosto suave das paredes, nenhuma faixa escura.
    for l in bpy.data.lights:
        if l.type == "SUN":
            l.use_shadow = False
    sc.cycles.samples = 48
    sc.render.bake.margin = 24
    bpy.ops.object.bake(type="COMBINED")
    light = K._denoise(img, side)
    grey = light @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    inside = grey > 1e-4
    ref = float(np.median(grey[inside]))
    tint = np.median(light[inside], axis=0) / ref
    ratio = np.clip(light / (ref * tint) / 1.25, 0.0, 1.0)
    enc = (ratio[::-1] * 255.0 + 0.5).astype(np.uint8)
    raw = K.QA / "chao.ppm"
    raw.write_bytes(b"P6\n%d %d\n255\n" % (side, side) + enc.tobytes())
    subprocess.run(["convert", str(raw), "-quality", "90", str(OUT / ("%s_chao.jpg" % name))], check=True)
    raw.unlink()
    K.log("CHAO", (OUT / ("%s_chao.jpg" % name)).stat().st_size // 1024, "KB")


def camera(c, low=False):
    sc = bpy.context.scene
    cam = bpy.data.cameras.new("cam")
    cam.sensor_fit = "VERTICAL"
    cam.angle = math.radians(60 if low else c.fov)
    cam.clip_end = 400
    o = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(o)
    o.location = Vector((0.8, -13.5, 3.6)) if low else c.eye
    o.rotation_euler = (Vector((0, 1, -0.14)) if low else c.way).to_track_quat("-Z", "Y").to_euler()
    sc.camera = o
    sc.render.resolution_x, sc.render.resolution_y = 432, 936


def olhos(c):
    """De onde se pode ver a arena: a partida (primeiro), a câmara a rodar e por trás do robô."""
    far = c.eye.length
    out = [c.eye.copy()]
    for yaw in (-1.0, -0.6, -0.3, 0.3, 0.6, 1.0):
        out.append(Matrix.Rotation(yaw, 3, "Z") @ c.eye)
    for y in (-9.0, -4.0, 1.0):
        for x in (-3.0, 3.0):
            out.append(Vector((x, y, 3.2)))
    return out, far


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not args or args[0] not in ARENAS:
        print(__doc__)
        return
    name = args[0]
    K.reset()
    c = Campo(name)
    ARENAS[name](c)
    for l in bpy.data.lights:
        if l.type == "SUN":
            l.angle = max(l.angle, SOL_LARGO)
    campo_de_prova(c)
    tris = sum(sum(len(f.vertices) - 2 for f in p[0].data.polygons) for p in K.PARTS)
    K.log("arena", name, len(K.PARTS), "formas", tris, "triângulos")
    if "ver" in args:
        for q in A.em_cima(c):
            print("EM CIMA", name, *q)
        return
    camera(c, "rasteiro" in args)
    if len(args) > 1 and args[1] == "prova":
        K.prova(args[2], 14)
    elif len(args) > 1 and args[1] == "chao":
        cozer_chao(name, c)
    else:
        nums = [int(a) for a in args[1:] if a.isdigit()]
        eyes, far = olhos(c)
        K.bake(name, 1.0, nums[0] if nums else 16, nums[1] if len(nums) > 1 else 2048, eyes=eyes, ref=far, out=OUT)
        cozer_chao(name, c)


if __name__ == "__main__":
    main()
