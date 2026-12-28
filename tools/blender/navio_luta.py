"""O navio do GANCHO, o ringue pequeno da LUTA 1 contra 1 (scripts/fight/fight_ship.gd).

    python3 tools/blender/navio_luta.py -- ver <pasta> [amostras] [vistas]   imagens de prova
    python3 tools/blender/navio_luta.py -- jogo [amostras] [lado]            art/fight/navio.glb + navio.jpg + navio.json
    python3 tools/blender/navio_luta.py -- conves [amostras]                 art/fight/navio_luz.png (a luz que cai no convés)
    python3 tools/blender/navio_luta.py -- tripulacao                        art/fight/tripulacao.glb

É o galeão da arena RECIFE (tools/blender/arenas.py) visto de dentro, à medida dos lutadores: o convés corrido entre o castelo da proa
e o da popa, os canhões nas portinholas, a carga, os mastros e o cordame. O mar, o céu, as velas, o desenho do convés e a tripulação são
do jogo. Aqui y é a proa (o lado do rival) e z a altura; no jogo é x, z, -y."""
import json
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
import cenario_kit as K  # noqa: E402
import arena_base as A  # noqa: E402

OUT = K.ROOT / "art" / "fight"
PI, TAU = math.pi, math.tau
R = random.Random(21)
RINGUE = 9.2                     # até onde se luta
CABO = 9.75                      # o cabo grosso que marca o ringue
MEIA = 12.0                      # meia boca do navio
PAREDE = 14.2                    # as paredes dos dois castelos (y = +/-)
DX, DY = 1.45, 2.0               # a carga dos cantos chega-se ao meio
ANDAR = 3.2                      # a altura dos conveses de cima
TOMBO = 21.9                     # o segundo andar da popa
MAR = -4.6
MASTRO_N, MASTRO_S = 19.4, -17.8
VELA_N, VELA_S = (5.9, 13.4, 6.4, 5.0), (7.7, 14.2, 5.6, 4.3)      # as velas (do jogo): em baixo, em cima, meia largura em baixo e em cima
SOL = (0.62, -0.50, 0.52)
PASSO = 4.2
BOCAS = (-8.4, -4.2, 0.0, 4.2, 8.4)          # os canhões, dos dois lados


def meia(y):
    """Meia largura do casco."""
    if y > 10.5:
        t = min(1.0, (y - 10.5) / 24.5)
        return MEIA * (1.0 - t ** 2.2) ** 0.62
    return MEIA - max(0.0, -PAREDE - y) * 0.10


class Mats:
    pass


def materiais():
    M = Mats()
    M.dark = K.madeira("casco", "#7b4a2c", "#4e2c1a", grain="x", tint=0.18, grime=0.4)
    M.darkz = K.madeira("casco_z", "#7b4a2c", "#4e2c1a", grain="z", tint=0.18, grime=0.4)
    M.red = K.madeira("vermelho", "#b8452c", "#7f2b1c", grain="x", tint=0.12, grime=0.35, edge=0.5, edge_color="#e0b070")
    M.redz = K.madeira("vermelho_z", "#b8452c", "#7f2b1c", grain="z", tint=0.14, grime=0.35, edge=0.5, edge_color="#e0b070")
    M.rail = K.madeira("corrimao", "#d9a263", "#a86f3c", grain="x", tint=0.12, grime=0.35)
    M.raily = K.madeira("corrimao_y", "#d9a263", "#a86f3c", grain="y", tint=0.12, grime=0.35)
    M.railz = K.madeira("corrimao_z", "#d9a263", "#a86f3c", grain="z", tint=0.12, grime=0.35)
    M.plank = K.madeira("caixa", "#b98350", "#85582f", grain="x", tint=0.20, grime=0.4)
    M.plankz = K.madeira("caixa_z", "#b98350", "#85582f", grain="z", tint=0.20, grime=0.4)
    M.brass = K.latao("latao", "#e8b04a", rough=0.28)
    M.iron = K.ferro("ferro", "#4a4d55")
    M.bala = K.mat("bala", "#6d717d", "#474a55", rough=0.45, metal=0.25, noise=6.0)
    M.rope = K.mat("corda", "#d8bd8a", "#a88a58", rough=0.9, noise=22, bump=0.4, bump_scale=70)
    M.gold = K.mat("ouro", "#ffcf4a", "#e39a1f", rough=0.25, metal=0.75, noise=12, emit=0.14)
    M.cream = K.mat("creme", "#fbf1dc", "#e8d6b4", rough=0.9, noise=2.0, tint=0.05)
    M.scarlet = K.mat("risca", "#cf4227", "#a52f1c", rough=0.9, noise=2.0, tint=0.06)
    M.teal = K.mat("verde_mar", "#1f8a8c", "#14686c", rough=0.9, noise=2.0, tint=0.06)
    M.mustard = K.mat("mostarda", "#f3b63a", "#d08f20", rough=0.9, noise=2.0, tint=0.06)
    M.glow = K.mat("janela", "#ffc25c", "#ff9a34", emit=1.9, tint=0.10, noise=3.0)
    M.flame = K.mat("chama", "#ffd27a", "#ffa63c", emit=3.4, tint=0.0)
    M.rock = K.mat("rocha", "#c9ae90", "#8a735f", rough=0.95, noise=0.9, tint=0.16, grime=0.5, spots=("#9a9a72", 0.7, 0.26), bump=0.5, bump_scale=2.2)
    M.grass = K.mat("erva", "#99a061", "#5f7c42", rough=0.95, noise=0.8, tint=0.14, spots=("#c2b56e", 1.1, 0.30))
    M.leaf = K.mat("palma", "#7ea557", "#3f7440", rough=0.8, noise=2.0, tint=0.16)
    M.sand = K.mat("areia", "#f3dcab", "#d8b67e", rough=0.95, noise=0.7, tint=0.08, spots=("#fbebc8", 2.0, 0.30))
    M.palha = K.mat("colmo", "#dcb566", "#9c7436", rough=0.95, noise=5.0, tint=0.14, bump=0.5, bump_scale=9)
    M.orange = K.mat("laranja", "#ff9a2a", "#e8741a", rough=0.5, noise=8.0, tint=0.12)
    M.paper = K.mat("mapa", "#ecd9ab", "#c9a66a", rough=0.9, noise=5, spots=("#7d4f27", 9.0, 0.42))
    FORRO[0] = K.mat("forro", "#3a2114", "#24130b", rough=0.95, noise=2.0)
    M.deck = A.ladrilho("conves", "#d3a068", "#b98248", "#5a3a22", 3.2, 0.30, 0.028, PI / 2, 0.37, 0.75, veio=0.26)
    return M


# ------------------------------------------------------------------------------------------------
# Peças
# ------------------------------------------------------------------------------------------------
FORRO = [None]


def tabuado(x0, x1, z0, z1, m, at, g, alto=0.27, vaos=(), esp=0.07, pri=1.0, comp=(2.0, 3.6), folga=0.014):
    """Uma parede de tábuas ao comprido, cada uma com o seu tom; `vaos` = (x0, x1, z0, z1) sem tábuas."""
    n = max(1, round((z1 - z0) / alto))
    h = (z1 - z0) / n
    for r in range(n):
        zc = z0 + (r + 0.5) * h
        spans = [(x0, x1)]
        for a, b, c, d in vaos:
            if c < zc < d:
                novo = []
                for p, q in spans:
                    if b <= p or a >= q:
                        novo.append((p, q))
                        continue
                    if a - p > 0.05:
                        novo.append((p, a))
                    if q - b > 0.05:
                        novo.append((b, q))
                spans = novo
        for a, b in spans:
            # O forro escuro por trás: sem ele, via-se o céu pelas frinchas. (pri < 0,2: _tapadas não lhe toca.)
            K.sheet(lambda u, v, a=a, b=b, r=r: (a + (b - a) * u, 0.045, z0 + (r + v) * h), 1, 1, FORRO[0], group=g, pri=0.15, at=at)
            x = a
            first = True
            while x < b - 0.02:
                ln = R.uniform(*comp) * (R.uniform(0.35, 1.0) if first else 1.0)
                first = False
                e = min(b, x + ln)
                if b - e < 0.7:
                    e = b
                K.box((e - x - folga, esp + R.uniform(0.0, 0.018), h - folga), ((x + e) / 2, 0, zc), m, bevel=0, at=at, group=g, pri=pri)
                x = e


def ancora(at, s, m, g, pri=1.2, w=0.10):
    """A âncora do capitão, de pé no plano xz de `at` (a face para -y)."""
    K.tube([(0, 0, -0.62 * s), (0, 0, 0.50 * s)], w * s, m, seg=8, steps=1, group=g, pri=pri, at=at)
    arco = [(0.56 * s * math.cos(PI * (1.10 + 0.80 * i / 10)), 0, 0.02 * s + 0.66 * s * math.sin(PI * (1.10 + 0.80 * i / 10))) for i in range(11)]
    K.tube(arco, w * s, m, seg=8, steps=1, group=g, pri=pri, at=at)
    for k in (-1, 1):
        K.prism([(-0.17 * s, -0.10 * s), (0.17 * s, -0.10 * s), (0.0, 0.24 * s)], w * 1.7 * s, (k * 0.55 * s, 0, -0.16 * s), m, rot=(PI / 2, 0, 0), bevel=0, group=g, pri=pri, at=at)
    K.tube([(-0.36 * s, 0, 0.30 * s), (0.36 * s, 0, 0.30 * s)], w * 0.85 * s, m, seg=8, steps=1, group=g, pri=pri, at=at)
    K.torus(0.15 * s, w * 0.62 * s, (0, 0, 0.66 * s), m, rot=(PI / 2, 0, 0), seg=14, side=6, group=g, pri=pri, at=at)


def lampiao(at, m_, g, s=1.0, luz=26.0, pende=True):
    """Um lampião de latão com a chama à vista."""
    M = m_
    if pende:
        K.torus(0.05 * s, 0.010 * s, (0, 0, 0.36 * s), M.brass, rot=(PI / 2, 0, 0), seg=10, side=5, group=g, at=at)
    K.lathe([(0.0, 0.34 * s), (0.05 * s, 0.32 * s), (0.17 * s, 0.20 * s), (0.18 * s, 0.17 * s), (0.0, 0.17 * s)], (0, 0, 0), M.brass, 8, group=g, pri=1.3, at=at)
    K.lathe([(0.0, -0.22 * s), (0.17 * s, -0.22 * s), (0.18 * s, -0.25 * s), (0.10 * s, -0.33 * s), (0.0, -0.35 * s)], (0, 0, 0), M.brass, 8, group=g, pri=1.3, at=at)
    K.lathe([(0.0, -0.21 * s), (0.105 * s, -0.20 * s), (0.135 * s, -0.02 * s), (0.105 * s, 0.17 * s), (0.0, 0.18 * s)], (0, 0, 0), M.flame, 8, group=g, pri=1.2, at=at)
    for k in range(4):
        a = PI / 4 + k * PI / 2
        K.tube([(0.150 * s * math.cos(a), 0.150 * s * math.sin(a), -0.23 * s), (0.150 * s * math.cos(a), 0.150 * s * math.sin(a), 0.19 * s)], 0.013 * s, M.brass, seg=4, steps=1, group=g, at=at)
    p = at @ Vector((0, 0, 0))
    LUZES.append((p.x, p.y, p.z, s))
    if luz:
        K.lamp(p + Vector((0, 0, -0.02)), "#ffb45a", luz, 0.10)


LUZES = []


def balaustre(x, y, z, m, g, h=0.86):
    K.lathe([(0.055, 0.0), (0.075, 0.10 * h), (0.034, 0.30 * h), (0.062, 0.56 * h), (0.034, 0.80 * h), (0.055, h)], (x, y, z), m, 6, group=g, pri=0.9)


def barril(at, r, h, m, aro, g, seg=12, tampo=None):
    K.lathe([(r * 0.82, 0.0), (r * 0.97, h * 0.25), (r, h * 0.5), (r * 0.97, h * 0.75), (r * 0.82, h), (r * 0.74, h), (r * 0.72, h * 0.95), (0.0, h * 0.95)], at, m, seg, group=g, pri=1.1)
    for z, k in ((0.10, 0.90), (0.30, 0.985), (0.70, 0.985), (0.90, 0.90)):
        K.lathe([(r * k, h * z - 0.030), (r * k + 0.016, h * z - 0.026), (r * k + 0.016, h * z + 0.026), (r * k, h * z + 0.030)], at, aro, seg, group=g, pri=1.1)


def caixote(at, s, M, g, turn=0.0, h=None, tampa=True):
    h = h or s
    t = K.place(at, (0, 0, turn))
    n = 4
    for k in range(n):
        z = h * (k + 0.5) / n
        for sg in (-1, 1):
            K.box((s * 0.96, 0.035, h / n - 0.012), (0, sg * (s * 0.48 - 0.02), z), M.plank, bevel=0, at=t, group=g)
            K.box((s * 0.96, 0.035, h / n - 0.012), (sg * (s * 0.48 - 0.02), 0, z), M.plank, bevel=0, at=t @ Matrix.Rotation(PI / 2, 4, "Z") if False else t @ K.place((sg * (s * 0.48 - 0.02), 0, 0), (0, 0, PI / 2)) @ K.place((-sg * (s * 0.48 - 0.02), 0, 0)), group=g)
    w = s * 0.11
    for a in (-1, 1):
        for b in (-1, 1):
            K.box((w, w, h), (a * (s - w) / 2, b * (s - w) / 2, h / 2), M.darkz, bevel=0.012, seg=1, at=t, group=g, pri=1.1)
        for z in (w / 2, h - w / 2):
            K.box((s - 2 * w, w * 0.8, w), (0, a * (s - w * 0.8) / 2, z), M.dark, bevel=0, at=t, group=g, pri=1.1)
            K.box((w * 0.8, s - 2 * w, w), (a * (s - w * 0.8) / 2, 0, z), M.dark, bevel=0, at=t, group=g, pri=1.1)
    if tampa:
        for k in range(4):
            K.box((s * 0.94, s * 0.235 - 0.010, 0.03), (0, s * 0.94 * ((k + 0.5) / 4 - 0.5), h - 0.02), M.plank, bevel=0, at=t, group=g, pri=1.1)
    else:
        K.box((s * 0.90, s * 0.90, 0.04), (0, 0, h * 0.62), M.dark, bevel=0, at=t, group=g)


def canhao(x, y, s_, M, g):
    """Um canhão na sua carreta, virado para fora."""
    m = K.place((x, y, 0), (0, 0, 0 if s_ > 0 else PI))
    for k in (-1, 1):
        K.prism([(-0.95, 0.20), (0.55, 0.20), (0.55, 0.62), (0.18, 0.62), (0.10, 0.50), (-0.28, 0.50), (-0.36, 0.38), (-0.70, 0.38), (-0.78, 0.28), (-0.95, 0.28)], 0.11, (0, k * 0.27, 0), M.red, rot=(PI / 2, 0, 0), bevel=0.012, group=g, pri=1.1, at=m)
    K.box((1.35, 0.46, 0.08), (-0.18, 0, 0.27), M.plank, bevel=0, at=m, group=g)
    for a, r in ((-0.68, 0.17), (0.32, 0.20)):
        K.tube([(a, -0.46, r), (a, 0.46, r)], 0.05, M.darkz, seg=6, steps=1, at=m, group=g)
        for b in (-0.40, 0.40):
            K.cyl(r, 0.10, (a, b, r), M.darkz, rot=(PI / 2, 0, 0), seg=12, bevel=0.012, at=m, group=g, pri=1.1)
            K.cyl(0.055, 0.13, (a, b, r), M.brass, rot=(PI / 2, 0, 0), seg=8, bevel=0, at=m, group=g)
    corpo = [(0.0, -1.10), (0.055, -1.09), (0.085, -1.04), (0.055, -0.99), (0.06, -0.96), (0.20, -0.92), (0.255, -0.86), (0.255, -0.78), (0.235, -0.76), (0.225, -0.20), (0.24, -0.18), (0.24, -0.10), (0.215, -0.08),
             (0.185, 0.72), (0.20, 0.74), (0.20, 0.80), (0.175, 0.82), (0.165, 1.02), (0.205, 1.12), (0.205, 1.20), (0.12, 1.20), (0.11, 0.9)]
    K.lathe(corpo, (0, 0, 0), M.iron, 14, group=g, pri=1.4, at=m @ K.place((0.0, 0, 0.74), (0, PI / 2 - 0.035, 0)))
    for z, r in ((-0.82, 0.262), (-0.14, 0.247), (0.77, 0.207)):
        K.lathe([(r, z - 0.045), (r + 0.016, z - 0.035), (r + 0.016, z + 0.035), (r, z + 0.045)], (0, 0, 0), M.brass, 14, group=g, pri=1.4, at=m @ K.place((0.0, 0, 0.74), (0, PI / 2 - 0.035, 0)))
    # O vergueiro: o cabo que o segura à amurada.
    for k in (-1, 1):
        K.tube([(-0.92, k * 0.10, 0.70), (-0.55, k * 0.42, 0.34), (0.30, k * 0.72, 0.30), (1.12, k * 0.62, 0.46)], 0.026, M.rope, seg=5, steps=3, at=m, group=g)


def bolas(x, y, M, g, n=3, r=0.13):
    K.box((n * 2 * r + 0.14, n * 2 * r + 0.14, 0.07), (x, y, 0.035), M.dark, bevel=0.01, seg=1, group=g)
    for k in range(n):
        for i in range(n - k):
            for j in range(n - k):
                K.ball(r, (x + (i + k * 0.5 - (n - 1) / 2) * 2 * r, y + (j + k * 0.5 - (n - 1) / 2) * 2 * r, 0.07 + r + k * r * 1.45), M.bala, seg=8, group=g, pri=1.1)


def rolo(x, y, r, M, g, voltas=4, w=0.045):
    """Um cabo enrolado no chão."""
    for k in range(voltas):
        rr = r - 0.012 * k + R.uniform(-0.015, 0.015)
        K.torus(rr, w, (x + R.uniform(-0.01, 0.01), y + R.uniform(-0.01, 0.01), w + k * w * 1.75), M.rope, seg=20, side=6, group=g, pri=1.0)


# ------------------------------------------------------------------------------------------------
# As partes do navio
# ------------------------------------------------------------------------------------------------
def amurada(s_, M):
    """A borda de um lado, do castelo da proa ao da popa: por dentro, a parede baixa com as portinholas e os canhões."""
    g = "estibordo" if s_ > 0 else "bombordo"
    base = K.place((s_ * MEIA, 0, 0), (0, 0, -PI / 2 if s_ > 0 else PI / 2))          # x ao longo do navio, -y para dentro
    # Com esta volta, x' = -s_ * y: guarda-se tudo no referencial do troço.
    vaos = [(-y * s_ - 0.52, -y * s_ + 0.52, 0.24, 0.80) for y in BOCAS]
    tabuado(-PAREDE, PAREDE, 0.0, 0.62, M.dark, base, g, 0.205, vaos, 0.09, 1.1)
    tabuado(-PAREDE, PAREDE, 0.62, 0.90, M.red, base, g, 0.28, vaos, 0.10, 1.2, (3.0, 4.6))
    K.box((2 * PAREDE, 0.05, 0.92), (0, 0.10, 0.46), M.dark, bevel=0, at=base, group=g, pri=0.5)
    K.box((2 * PAREDE, 0.16, 0.14), (0, -0.05, 0.07), M.dark, bevel=0, at=base, group=g, pri=0.9)
    # A borda por cima, aos troços.
    n = 9
    for k in range(n):
        a = -PAREDE + 2 * PAREDE * k / n
        b = -PAREDE + 2 * PAREDE * (k + 1) / n
        K.box((b - a - 0.012, 0.44, 0.11), ((a + b) / 2, 0.02, 0.975), M.rail, bevel=0.030, seg=2, at=base, group=g, pri=1.5)
    K.box((2 * PAREDE, 0.03, 0.035), (0, -0.065, 0.905), M.gold, bevel=0, at=base, group=g, pri=1.0)
    K.box((2 * PAREDE, 0.03, 0.030), (0, -0.065, 0.612), M.gold, bevel=0, at=base, group=g, pri=1.0)
    # Os cabeços entre os canhões, as malaguetas e as voltas de cabo.
    for k in range(-6, 7):
        x = k * PASSO / 2
        if abs(k) % 2 == 1 or abs(x) > 9.0:
            K.box((0.20, 0.17, 0.92), (x, -0.08, 0.46), M.darkz, bevel=0.018, seg=1, at=base, group=g, pri=1.2)
            K.box((0.25, 0.22, 0.10), (x, -0.09, 0.05), M.darkz, bevel=0, at=base, group=g)
        if abs(k) % 2 == 1:
            for j in (-0.34, 0.34):
                K.lathe([(0.0, 0.74), (0.024, 0.75), (0.018, 0.95), (0.018, 1.03), (0.040, 1.09), (0.034, 1.20), (0.0, 1.24)], (x + j, -0.12, 0), M.railz, 6, group=g, pri=1.1, at=base)
            if (k + (1 if s_ > 0 else 0)) % 4 in (1, 2):
                p = Vector((x + 0.34, -0.17, 0.93))
                for w in (0.0, 0.03):
                    loop = [p + Vector((0.11 * math.sin(a), -w - 0.01 * math.cos(3 * a), -0.20 + 0.22 * math.cos(a))) for a in [TAU * q / 10 for q in range(10)]]
                    K.tube(loop, 0.020, M.rope, seg=5, steps=2, closed=True, group=g, at=base)
    # As portinholas: a moldura e a tampa aberta para fora.
    for y in BOCAS:
        x = -y * s_
        for k in (-1, 1):
            K.box((0.10, 0.18, 0.60), (x + k * 0.55, -0.03, 0.52), M.rail, bevel=0.012, seg=1, at=base, group=g, pri=1.1)
        K.box((1.20, 0.18, 0.09), (x, -0.03, 0.215), M.rail, bevel=0.012, seg=1, at=base, group=g, pri=1.1)
        canhao(s_ * (MEIA - 0.72), y, s_, M, g)
    for y in (-6.3, 2.1, 6.3):
        bolas(s_ * (MEIA - 0.62), y + 0.0, M, g, 3 if y > 0 else 2)
    # O casco por fora.
    ys = [-PAREDE + 2 * PAREDE * i / 12 for i in range(13)]
    for a, b in zip(ys, ys[1:]):
        K.box((b - a, 0.10, 0.80), (-(a + b) / 2 * s_, 0.14, 0.42), M.dark, bevel=0, at=base, group="casco", pri=0.5)
        K.box((b - a, 0.22, 0.26), (-(a + b) / 2 * s_, 0.20, -0.20), M.red, bevel=0, at=base, group="casco", pri=0.6)
        K.box((b - a, 0.10, 4.6), (-(a + b) / 2 * s_, 0.12, -2.5), M.dark, bevel=0, at=base, group="casco", pri=0.35)


def janela(x, z, w, h, M, at, g, arco=False):
    """Uma janela da cabina, com a luz lá dentro."""
    K.box((w, 0.05, h), (x, -0.045, z), M.glow, bevel=0, at=at, group=g, pri=1.0)
    for k in (-1, 1):
        K.box((0.10, 0.14, h + 0.16), (x + k * (w / 2 + 0.03), -0.07, z), M.rail, bevel=0.014, seg=1, at=at, group=g, pri=1.2)
    K.box((w + 0.34, 0.20, 0.10), (x, -0.09, z - h / 2 - 0.06), M.rail, bevel=0.018, seg=1, at=at, group=g, pri=1.2)
    K.box((w + 0.40, 0.22, 0.13), (x, -0.10, z + h / 2 + 0.07), M.rail, bevel=0.020, seg=1, at=at, group=g, pri=1.2)
    for k in (-1, 0, 1):
        K.box((0.030, 0.05, h), (x + k * w / 4, -0.075, z), M.darkz, bevel=0, at=at, group=g)
    for k in (-1, 0, 1):
        K.box((w, 0.05, 0.030), (x, -0.075, z + k * h / 4), M.dark, bevel=0, at=at, group=g)


def vigia(x, z, r, M, at, g):
    """Uma vigia redonda, de latão."""
    m = at @ K.place((x, -0.05, z), (PI / 2, 0, 0))
    K.lathe([(0.0, 0.0), (r * 0.80, 0.0)], (0, 0, 0), M.glow, 18, group=g, pri=1.2, at=m)
    K.lathe([(r * 0.78, 0.0), (r * 0.80, 0.055), (r * 0.94, 0.085), (r * 1.10, 0.055), (r * 1.14, 0.0)], (0, 0, 0), M.brass, 20, group=g, pri=1.4, at=m)
    for k in range(8):
        a = TAU * (k + 0.5) / 8
        K.ball(0.024, (r * 0.97 * math.cos(a), r * 0.97 * math.sin(a), 0.07), M.brass, seg=6, group=g, at=m)
    K.box((r * 1.6, 0.035, 0.03), (0, 0, 0.02), M.brass, bevel=0, at=m, group=g)
    K.box((0.035, r * 1.6, 0.03), (0, 0, 0.02), M.brass, bevel=0, at=m, group=g)


def porta(M, at, g, w=0.86, h=1.72, nobre=False):
    """Uma porta de dois batentes, em arco."""
    def arco(w_, h_, n=10):
        return [(-w_, 0.0), (w_, 0.0)] + [(w_ * math.cos(PI * i / n), h_ + w_ * math.sin(PI * i / n) * 0.85) for i in range(n + 1)]
    K.prism(arco(w + 0.20, h), 0.20, (0, -0.06, 0), M.rail, rot=(PI / 2, 0, 0), bevel=0.02, group=g, pri=1.3, at=at)
    K.prism(arco(w + 0.05, h), 0.05, (0, -0.18, 0), M.dark, rot=(PI / 2, 0, 0), bevel=0, group=g, pri=1.0, at=at)
    n = 8
    for k in range(n):
        x = w * 2 * ((k + 0.5) / n - 0.5)
        topo = h + math.sqrt(max(0.0, 1 - (x / w) ** 2)) * w * 0.85 - 0.02
        K.box((w * 2 / n - 0.014, 0.06, topo), (x, -0.225, topo / 2), M.redz, bevel=0, at=at, group=g, pri=1.3)
    for z in (0.42, 1.46):
        for k in (-1, 1):
            K.box((w * 0.72, 0.035, 0.075), (k * w * 0.62, -0.268, z), M.iron, bevel=0.008, seg=1, at=at, group=g, pri=1.2)
            for j in range(3):
                K.ball(0.022, (k * w * (0.34 + 0.24 * j), -0.292, z), M.brass, seg=6, group=g, at=at)
    for k in (-1, 1):
        K.torus(0.085, 0.016, (k * 0.13, -0.285, 0.95), M.brass, rot=(PI / 2, 0, 0), seg=14, side=6, group=g, pri=1.4, at=at)
        vigia(k * w * 0.48, h + 0.02, 0.17, M, at @ K.place((0, -0.21, 0)), g)
    if nobre:
        for k in (-1, 1):
            K.lathe([(0.17, 0.0), (0.17, 0.16), (0.12, 0.22), (0.105, 1.2), (0.12, 2.2), (0.19, 2.30), (0.19, 2.42)], (k * (w + 0.44), -0.17, 0), M.gold, 12, group=g, pri=1.2, at=at)


def pano(M, x, z, w, h, at, g, cor, letra=None):
    """Um pendão com o ferro do capitão."""
    K.sheet(lambda u, v: ((u - 0.5) * w + x, -0.13 - 0.05 * math.sin(u * 7 + v * 3), z - v * (h - 0.28 * abs(2 * u - 1) * (1 if v > 0.99 else 0))), 6, 6, cor, group=g, pri=1.2, sway=0.0, at=at)
    K.tube([(x - w / 2 - 0.10, -0.13, z + 0.03), (x + w / 2 + 0.10, -0.13, z + 0.03)], 0.030, M.brass, seg=6, steps=1, at=at, group=g)
    if letra:
        ancora(at @ K.place((x, -0.21, z - h * 0.42)), h * 0.42, letra, g, 1.2, 0.085)


def escada(x, s_, y0, y1, z1, M, g, w=1.9):
    """Do convés ao andar de cima; sobe de y0 para y1."""
    n = 11
    for i in range(n):
        t = (i + 0.5) / n
        y = y0 + (y1 - y0) * t
        K.box((w, abs(y1 - y0) / n + 0.05, 0.075), (x, y, z1 * (i + 1) / (n + 1)), M.plank, bevel=0.010, seg=1, group=g, pri=1.2)
        K.box((w - 0.06, 0.03, z1 / (n + 1)), (x, y - math.copysign(abs(y1 - y0) / n / 2, y1 - y0), z1 * (i + 0.5) / (n + 1)), M.red, bevel=0, group=g)
    for k in (-1, 1):
        a, b = Vector((x + k * w / 2, y0 - math.copysign(0.10, y1 - y0), 0.10)), Vector((x + k * w / 2, y1, z1))
        d = b - a
        tilt = math.atan2(d.z, abs(d.y))
        m = K.place((a + b) / 2, (0, 0, PI / 2 if y1 > y0 else -PI / 2)) @ Matrix.Rotation(-tilt, 4, "Y")
        K.box((d.length + 0.1, 0.09, 0.34), (0, 0, 0), M.dark, bevel=0.012, seg=1, group=g, pri=1.1, at=m)
        K.box((d.length + 0.15, 0.12, 0.075), (0, 0, 0.98), M.rail, bevel=0.020, seg=1, group=g, pri=1.2, at=m)
        for t in (0.04, 0.36, 0.68):
            p = a.lerp(b, t)
            K.lathe([(0.055, 0.0), (0.070, 0.12), (0.036, 0.36), (0.060, 0.62), (0.036, 0.88), (0.055, 1.05)], (p.x, p.y, p.z + 0.02), M.railz, 6, group=g)
        K.box((0.17, 0.17, 1.16), (a.x, a.y, 0.58), M.darkz, bevel=0.018, seg=1, group=g, pri=1.2)
        K.ball(0.105, (a.x, a.y, 1.24), M.brass, seg=12, group=g, pri=1.3)


def castelo(s_, M):
    """A parede de um castelo com o andar de cima. s_ = 1: a proa (o lado do rival); -1: a popa, com a cabina do capitão."""
    g = "norte" if s_ > 0 else "sul"
    at = K.place((0, s_ * PAREDE, 0), (0, 0, 0 if s_ > 0 else PI))                     # -y para o ringue
    w = meia(s_ * PAREDE) - 0.05
    vao = [(-1.06, 1.06, 0.0, 2.35)]
    tabuado(-w, w, 0.0, ANDAR - 0.42, M.plank, at, g, 0.255, vao, 0.08, 1.25)
    K.box((2 * w, 0.24, 0.20), (0, -0.09, 0.10), M.dark, bevel=0.02, seg=1, at=at, group=g, pri=1.0)
    porta(M, at, g, nobre=s_ < 0)
    # As pilastras.
    for x in (2.10, 5.00, 7.90):
        for k in (-1, 1):
            K.box((0.30, 0.20, ANDAR - 0.42), (k * x, -0.10, (ANDAR - 0.42) / 2), M.darkz, bevel=0.022, seg=1, at=at, group=g, pri=1.2)
            K.box((0.42, 0.28, 0.16), (k * x, -0.12, 0.14), M.rail, bevel=0.02, seg=1, at=at, group=g, pri=1.1)
            K.box((0.42, 0.30, 0.13), (k * x, -0.13, ANDAR - 0.53), M.brass, bevel=0.02, seg=1, at=at, group=g, pri=1.2)
    # O que há entre elas.
    if s_ > 0:
        for k in (-1, 1):
            vigia(k * 3.55, 1.62, 0.44, M, at, g)
            pano(M, k * 6.45, 2.52, 1.5, 1.85, at, g, M.scarlet if k < 0 else M.teal, M.cream)
    else:
        for k in (-1, 1):
            janela(k * 3.55, 1.50, 1.70, 1.50, M, at, g)
            janela(k * 6.45, 1.50, 1.70, 1.50, M, at, g)
    # O friso: a viga vermelha com o cordão de ouro, por baixo da varanda.
    K.box((2 * w + 0.1, 0.36, 0.40), (0, -0.10, ANDAR - 0.24), M.red, bevel=0.024, seg=1, at=at, group=g, pri=1.3)
    K.corda([(-w, -0.29, ANDAR - 0.41), (0, -0.29, ANDAR - 0.41), (w, -0.29, ANDAR - 0.41)], 0.032, M.gold, steps=46, at=at, group=g, pri=1.0)
    for i in range(-5, 6):
        x = i * 1.95
        if i != 0:
            m = at @ K.place((x, -0.30, ANDAR - 0.21), (PI / 2, 0, 0))
            K.lathe([(0.0, 0.05), (0.06, 0.045), (0.10, 0.02), (0.115, 0.0)], (0, 0, 0), M.gold, 10, group=g, pri=1.1, at=m)
    ancora(at @ K.place((0, -0.42, ANDAR - 0.02)), 0.62, M.gold, g, 1.6)
    # A varanda.
    esc = MEIA - 2.03                                                                        # o meio das escadas
    K.box((2 * w + 0.15, 0.62, 0.12), (0, -0.04, ANDAR + 0.02), M.rail, bevel=0.03, seg=2, at=at, group=g, pri=1.3)
    lim = esc - 1.02
    x = -lim + 0.2
    while x < lim:
        balaustre_at(at, x, -0.10, ANDAR + 0.07, M.railz, g)
        x += 0.43
    n = 6
    for k in range(n):
        a, b = -lim + 2 * lim * k / n, -lim + 2 * lim * (k + 1) / n
        K.box((b - a - 0.01, 0.24, 0.10), ((a + b) / 2, -0.10, ANDAR + 0.98), M.rail, bevel=0.028, seg=2, at=at, group=g, pri=1.4)
    for x in [-lim + 2 * lim * k / 4 for k in range(5)]:
        K.box((0.20, 0.20, 1.10), (x, -0.10, ANDAR + 0.60), M.darkz, bevel=0.02, seg=1, at=at, group=g, pri=1.2)
        K.ball(0.115, (x, -0.10, ANDAR + 1.24), M.brass, seg=12, group=g, pri=1.2, at=at)
    for k in (-1, 1):
        escada(k * esc, s_, s_ * (PAREDE - 3.55), s_ * (PAREDE - 0.12), ANDAR, M, g)
        lampiao(at @ K.place((k * 1.62, -0.42, 2.30)), M, g, 0.95, 30.0)
        K.tube([(k * 1.62, -0.06, 2.42), (k * 1.62, -0.24, 2.78), (k * 1.62, -0.42, 2.70)], 0.022, M.iron, seg=5, steps=3, at=at, group=g)
    # O chão do andar de cima e a borda à volta dele.
    if s_ > 0:
        ys = [PAREDE + i * 2.05 for i in range(10)]
        topo = [(-meia(y) + 0.10, y) for y in ys] + [(0, 34.6)]
    else:
        ys = [-PAREDE - i * 2.05 for i in range(8)]
        topo = [(-meia(y) + 0.10, y) for y in ys]
    outline = topo + [(-x, y) for x, y in topo[::-1] if x != 0]
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((x, y, ANDAR)) for x, y in outline])
    K.from_bm(bm, M.deck, g, 0.35, 0.0, None, None)
    fundo = [(meia(y), y) for y in ys] + ([(0, 35.0)] if s_ > 0 else [(0, ys[-1])])
    for k in (-1, 1):
        for (xa, ya), (xb, yb) in zip(fundo, fundo[1:]):
            a, b = Vector((k * xa, ya, 0)), Vector((k * xb, yb, 0))
            d = b - a
            turn = math.atan2(d.y, d.x)
            q = (a + b) / 2
            K.box((d.length + 0.08, 0.16, ANDAR + 0.95), (q.x, q.y, (ANDAR + 0.95) / 2), M.dark, rot=(0, 0, turn), bevel=0, group=g, pri=0.6)
            K.box((d.length + 0.12, 0.34, 0.12), (q.x, q.y, ANDAR + 0.98), M.rail, rot=(0, 0, turn), bevel=0.03, seg=1, group=g, pri=0.9)
            K.box((d.length + 0.12, 0.26, 0.24), (q.x, q.y, ANDAR + 0.10), M.red, rot=(0, 0, turn), bevel=0, group=g, pri=0.7)
            K.box((d.length + 0.08, 0.16, 5.0), (q.x, q.y, -2.5), M.dark, rot=(0, 0, turn), bevel=0, group="casco", pri=0.3)


def balaustre_at(at, x, y, z, m, g, h=0.86):
    K.lathe([(0.055, 0.0), (0.072, 0.10 * h), (0.034, 0.30 * h), (0.060, 0.56 * h), (0.034, 0.80 * h), (0.055, h)], (x, y, z), m, 6, group=g, pri=0.9, at=at)


def popa(M):
    """O segundo andar da popa: a cabina alta, os três lampiões e a roda do leme à frente."""
    g = "popa"
    at = K.place((0, -TOMBO, ANDAR), (0, 0, PI))
    w = meia(-TOMBO) - 0.4
    h = 2.9
    tabuado(-w, w, 0.0, h, M.red, at, g, 0.30, [(-0.9, 0.9, 0.0, 2.1)], 0.08, 0.9)
    K.box((2 * w, 0.06, h), (0, 0.10, h / 2), M.dark, bevel=0, at=at, group=g, pri=0.3)
    for x in (2.7, 5.0, 7.3):
        for k in (-1, 1):
            janela(k * x, 1.35, 1.35, 1.35, M, at, g)
    for x in (1.45, 3.85, 6.15, 8.45, w - 0.12):
        for k in (-1, 1):
            K.box((0.26, 0.20, h), (k * x, -0.10, h / 2), M.gold, bevel=0.02, seg=1, at=at, group=g, pri=0.8)
    K.prism([(-0.72, 0), (0.72, 0), (0.72, 1.7), (0.5, 2.0), (0, 2.12), (-0.5, 2.0), (-0.72, 1.7)], 0.12, (0, -0.06, 0), M.redz, rot=(PI / 2, 0, 0), bevel=0.02, at=at, group=g)
    K.box((2 * w + 0.6, 0.70, 0.30), (0, -0.05, h + 0.02), M.rail, bevel=0.04, seg=1, at=at, group=g, pri=1.0)
    K.corda([(-w, -0.42, h - 0.18), (0, -0.42, h - 0.18), (w, -0.42, h - 0.18)], 0.045, M.gold, steps=30, at=at, group=g, pri=0.8)
    # O frontão: a talha dourada com o ferro do capitão.
    arco = [(-4.6, 0.0), (4.6, 0.0)] + [(4.6 * math.cos(PI * i / 14), 1.55 * math.sin(PI * i / 14)) for i in range(15)]
    K.prism(arco, 0.26, (0, -0.05, h + 0.15), M.red, rot=(PI / 2, 0, 0), bevel=0.03, at=at, group=g, pri=1.0)
    K.tube([(4.6 * math.cos(PI * i / 14), -0.22, h + 0.15 + 1.55 * math.sin(PI * i / 14)) for i in range(15)], 0.10, M.gold, seg=7, steps=1, at=at, group=g)
    ancora(at @ K.place((0, -0.30, h + 0.86)), 1.05, M.gold, g, 1.4)
    for k in (-1, 1):
        for j in range(3):                                                             # volutas
            q = at @ K.place((k * (1.55 + j * 0.86), -0.24, h + 0.52 - j * 0.10), (PI / 2, 0, 0))
            K.torus(0.24 - j * 0.045, 0.055, (0, 0, 0), M.gold, seg=14, side=5, group=g, at=q)
    for x, s in ((-6.8, 1.9), (0.0, 2.5), (6.8, 1.9)):
        z = h + (1.95 if x == 0 else 0.25)
        K.lathe([(0.20, 0.0), (0.12, 0.10), (0.07, 0.30), (0.07, 0.62), (0.14, 0.72)], (x, -0.10, z), M.brass, 10, group=g, at=at)
        lampiao(at @ K.place((x, -0.10, z + 0.72 + 0.35 * s)), M, g, s, 60.0, False)
    # O leme.
    ly, lz = -PAREDE - 1.35, ANDAR + 1.18
    K.box((0.46, 0.34, 1.05), (0, ly - 0.22, ANDAR + 0.52), M.darkz, bevel=0.03, seg=1, group=g, pri=1.0)
    K.lathe([(0.0, 0.0), (0.17, 0.0), (0.15, 0.10), (0.0, 0.16)], (0, ly - 0.22, ANDAR + 1.04), M.brass, 12, group=g)
    q = K.pivot("leme", (0, ly, lz + 0.18), True)
    m = K.place((0, ly, lz + 0.18), (PI / 2, 0, 0))
    K.torus(0.62, 0.050, (0, 0, 0), M.railz, seg=30, side=7, group=q, pri=1.6, at=m)
    K.torus(0.62, 0.020, (0, 0, 0.045), M.brass, seg=30, side=5, group=q, pri=1.4, at=m)
    K.torus(0.62, 0.020, (0, 0, -0.045), M.brass, seg=30, side=5, group=q, pri=1.4, at=m)
    K.lathe([(0.0, 0.11), (0.09, 0.10), (0.15, 0.05), (0.15, -0.05), (0.09, -0.10), (0.0, -0.11)], (0, 0, 0), M.brass, 14, group=q, pri=1.5, at=m)
    for k in range(8):
        a = k * PI / 4
        raio = m @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(PI / 2, 4, "Y")
        K.lathe([(0.030, 0.12), (0.040, 0.26), (0.026, 0.36), (0.036, 0.58), (0.030, 0.68), (0.045, 0.80), (0.048, 0.90), (0.0, 0.96)], (0, 0, 0), M.railz, 7, group=q, pri=1.4, at=raio)


def mastro(y, s_, M, z0, z1, z2, l1, l2, alto):
    """O mastro com as duas vergas; as velas são do jogo. As enxárcias de um lado e do outro."""
    g = "mastro_n" if s_ > 0 else "mastro_s"
    K.lathe([(0.62, 0.0), (0.62, 0.35), (0.50, 0.50), (0.46, 0.70), (0.42, 6.0), (0.36, alto - z0 - 1.0), (0.28, alto - z0)], (0, y, z0), M.plankz, 14, group=g, pri=0.9)
    for z in (1.1, 2.2, 3.3, 6.0, 8.2):
        K.lathe([(0.47, z - 0.09), (0.50, z - 0.07), (0.50, z + 0.07), (0.47, z + 0.09)], (0, y, z0), M.brass, 14, group=g, pri=0.9)
    for k in range(6):
        K.torus(0.475, 0.030, (0, y, z0 + 1.45 + k * 0.058), M.rope, seg=16, side=5, group=g, pri=0.7)
    fr = -s_ * 0.62
    for z, l in ((z1, l1), (z2, l2)):
        K.tube([(-l, y + fr, z - 0.05), (-l * 0.5, y + fr, z + 0.03), (0, y + fr, z + 0.06), (l * 0.5, y + fr, z + 0.03), (l, y + fr, z - 0.05)], 0.19, M.darkz, seg=9, steps=2, r_end=None, group=g, pri=0.9)
        for k in (-1, 1):
            K.lathe([(0.20, -0.10), (0.225, -0.08), (0.225, 0.08), (0.20, 0.10)], (k * l * 0.94, y + fr, z - 0.03), M.brass, 9, rot=(0, PI / 2, 0), group=g)
            K.tube([(k * l * 0.94, y + fr, z), (0, y, z + 2.6)], 0.022, M.rope, seg=4, steps=1, group=g, pri=0.6)
    # O cesto da gávea.
    cz = z2 + 0.75
    K.lathe([(0.50, 0.0), (0.95, 0.30), (1.10, 0.95), (1.18, 1.02), (1.10, 1.08), (1.00, 0.98), (0.88, 0.36), (0.0, 0.34)], (0, y, cz), M.plankz, 14, group=g, pri=0.9)
    K.lathe([(1.02, 0.52), (1.06, 0.52), (1.08, 0.64), (1.03, 0.64)], (0, y, cz), M.brass, 14, group=g)
    # As enxárcias, com os enfrechates.
    for k in (-1, 1):
        pes = [Vector((k * (meia(y + s_ * dy) - 0.02), y + s_ * dy, ANDAR + 0.98)) for dy in (-4.2, -3.1, -2.0, -0.9, 0.2)]
        cimo = Vector((k * 0.42, y, z2 - 0.3))
        for p in pes:
            K.tube([p, cimo], 0.034, M.rope, seg=4, steps=1, group=g, pri=0.6, caps=False)
            K.ball(0.085, p + Vector((0, 0, 0.10)), M.darkz, scale=(0.6, 1, 1), seg=6, group=g, pri=0.6)
        for i in range(1, 15):
            t = i / 17
            K.tube([p.lerp(cimo, t) for p in pes], 0.020, M.rope, seg=4, steps=1, group=g, pri=0.5, caps=False)


def carga(M):
    """O que está nos quatro cantos do convés. São peças à parte: apagam-se quando ficam à frente da câmara."""
    n0 = len(K.PARTS)
    # Proa, a oeste: os barris e a fruta contra o escorbuto.
    g = "carga_no"
    for x, y, r, h, z in ((-9.95, 12.75, 0.46, 1.12, 0.0), (-9.0, 13.1, 0.46, 1.12, 0.0), (-9.45, 11.9, 0.44, 1.06, 0.0), (-9.5, 12.85, 0.42, 1.0, 1.12)):
        barril((x, y, z), r, h, M.plankz, M.iron, g)
    caixote((-5.55, 13.2, 0), 0.92, M, g, 0.18, 0.66, False)
    for i in range(15):
        K.ball(0.115, (-5.55 + ((i % 4) - 1.5) * 0.195 + R.uniform(-0.03, 0.03), 13.2 + ((i // 4) - 1.5) * 0.20 + R.uniform(-0.03, 0.03), 0.52 + R.uniform(0, 0.06) + (0.09 if i % 5 == 0 else 0)), M.orange, seg=8, group=g)
    rolo(-10.55, 10.9, 0.42, M, g)
    # Proa, a leste: a arca do tesouro, aberta, e os caixotes.
    g = "carga_ne"
    m = K.place((5.55, 12.95, 0), (0, 0, -0.22))
    K.box((1.55, 0.92, 0.62), (0, 0, 0.31), M.red, bevel=0.03, seg=1, at=m, group=g, pri=1.3)
    K.ball(0.46, (0, 0, 0.55), M.gold, scale=(1.52, 0.86, 0.52), seg=14, rough=0.25, at=m, group=g, pri=1.5)
    for i in range(22):
        a, d = R.uniform(0, TAU), R.uniform(0.0, 0.62)
        K.cyl(0.062, 0.016, (d * 1.05 * math.cos(a), d * 0.58 * math.sin(a), 0.80 - 0.32 * d * d + R.uniform(0, 0.03)), M.gold, rot=(R.uniform(-0.6, 0.6), R.uniform(-0.6, 0.6), 0), seg=8, bevel=0, at=m, group=g)
    for i in range(14):
        a, d = R.uniform(PI, TAU), R.uniform(0.75, 1.35)
        K.cyl(0.062, 0.016, (d * math.cos(a), d * math.sin(a) - 0.15, 0.012), M.gold, rot=(R.uniform(-0.15, 0.15), 0, 0), seg=8, bevel=0, at=m, group=g)
    tampa = m @ K.place((0, 0.47, 0.64), (1.15, 0, 0))
    K.prism([(-0.46, 0.0), (0.46, 0.0)] + [(0.46 * math.cos(PI * i / 7), 0.05 + 0.34 * math.sin(PI * i / 7)) for i in range(8)], 1.55, (0, 0.46, 0), M.red, rot=(PI / 2, 0, PI / 2), bevel=0.02, at=tampa, group=g, pri=1.2)
    for x in (-0.60, 0.0, 0.60):
        K.box((0.11, 0.96, 0.66), (x, 0, 0.325), M.brass, bevel=0.012, seg=1, at=m, group=g, pri=1.2)
    K.box((0.22, 0.06, 0.24), (0, -0.49, 0.48), M.gold, bevel=0.015, seg=1, at=m, group=g)
    caixote((9.35, 12.75, 0), 1.06, M, g, 0.10)
    caixote((9.55, 11.55, 0), 0.92, M, g, -0.22)
    caixote((9.32, 12.72, 1.06), 0.74, M, g, 0.42)
    # Popa, a oeste: o barril com o mapa e o óculo, o balde e a esfregona, os caixotes.
    g = "carga_so"
    barril((-7.6, -12.35, 0), 0.50, 1.02, M.plankz, M.brass, g, 14)
    K.lathe([(0.0, 1.0), (0.42, 1.0)], (-7.6, -12.35, 0), M.plank, 14, group=g)
    K.sheet(lambda u, v: (-7.6 + (u - 0.5) * 0.74 * math.cos(0.3) - (v - 0.5) * 0.52 * math.sin(0.3), -12.35 + (u - 0.5) * 0.74 * math.sin(0.3) + (v - 0.5) * 0.52 * math.cos(0.3), 1.045 + 0.05 * (abs(2 * u - 1) ** 3)), 6, 2, M.paper, group=g, pri=1.4)
    for a, b, r in (((-7.86, -12.20, 1.10), (-7.62, -12.10, 1.10), 0.050), ((-7.62, -12.10, 1.10), (-7.42, -12.02, 1.10), 0.040)):
        K.tube([a, b], r, M.brass, seg=8, steps=1, group=g, pri=1.2)
    caixote((-9.45, -12.6, 0), 1.06, M, g, -0.08)
    caixote((-9.6, -11.45, 0), 0.88, M, g, 0.24)
    caixote((-9.42, -12.55, 1.06), 0.70, M, g, -0.35)
    K.lathe([(0.0, 0.01), (0.19, 0.01), (0.245, 0.40), (0.26, 0.41), (0.26, 0.44), (0.225, 0.44), (0.18, 0.06), (0.0, 0.06)], (-6.25, -13.1, 0), M.red, 12, group=g)
    K.lathe([(0.0, 0.33), (0.22, 0.33)], (-6.25, -13.1, 0), M.teal, 12, group=g)
    rolo(-10.7, -10.6, 0.40, M, g, 3)
    # Popa, a leste: o cabrestante, a âncora de reserva e os barris.
    g = "carga_se"
    cx, cy = 8.05, -12.2
    K.lathe([(0.62, 0.0), (0.62, 0.10), (0.40, 0.18), (0.30, 0.34), (0.27, 0.62), (0.36, 0.80), (0.48, 0.86), (0.48, 1.06), (0.40, 1.12), (0.0, 1.14)], (cx, cy, 0), M.darkz, 14, group=g, pri=1.2)
    for k in range(5):
        K.torus(0.315 + 0.010 * abs(k - 2), 0.034, (cx, cy, 0.38 + k * 0.066), M.rope, seg=16, side=5, group=g)
    K.lathe([(0.49, 0.90), (0.505, 0.91), (0.505, 1.01), (0.49, 1.02)], (cx, cy, 0), M.brass, 14, group=g)
    for k in range(6):
        a = k * PI / 3 + 0.2
        K.tube([(cx + 0.36 * math.cos(a), cy + 0.36 * math.sin(a), 0.96), (cx + 1.12 * math.cos(a), cy + 1.12 * math.sin(a), 0.98)], 0.042, M.railz, seg=6, steps=1, r_end=0.055, group=g)
    barril((9.95, -12.75, 0), 0.46, 1.12, M.plankz, M.iron, g)
    barril((10.05, -11.7, 0), 0.44, 1.06, M.plankz, M.iron, g)
    rolo(10.75, -10.65, 0.44, M, g, 5)
    ferro = K.place((12.62, -12.0, 0.80), (0.34, 0, -PI / 2), 1.0)
    ancora(ferro, 1.18, M.iron, g, 1.2, 0.085)
    for p in K.PARTS[n0:]:
        g = p[1]
        p[0].data.transform(Matrix.Translation((DX if g[-1] == "o" else -DX, DY if g[-2] == "s" else -DY, 0)))


def cabo_do_ringue(M):
    """O cabo grosso deitado no convés, preso por grampos de latão: o limite da luta."""
    n = 12
    for k in range(n):
        pts = [(CABO * math.cos(TAU * (k + i / 9) / n), CABO * math.sin(TAU * (k + i / 9) / n), 0.055) for i in range(10)]
        K.tube(pts, 0.085, M.rope, seg=8, steps=2, lobes=3, twist=9.0, caps=False, group="cabo", pri=1.3)
        a = TAU * k / n
        m = K.place((CABO * math.cos(a), CABO * math.sin(a), 0), (0, 0, a))
        K.lathe([(0.115, -0.13), (0.135, -0.10), (0.135, 0.10), (0.115, 0.13)], (0, 0, 0.05), M.gold, 10, rot=(PI / 2, 0, 0), group="cabo", pri=1.6, at=m)
        K.box((0.42, 0.20, 0.03), (0, 0, 0.015), M.gold, bevel=0.010, seg=1, group="cabo", pri=1.3, at=m)


def bandeiras(M):
    """As bandeirolas e os lampiões pendurados, de castelo a castelo."""
    cores = [M.scarlet, M.cream, M.teal, M.mustard]
    def linha(a, b, cai, n, g, tam=0.42, luz=()):
        a, b = Vector(a), Vector(b)
        p = [a.lerp(b, i / n) - Vector((0, 0, cai * 4 * (i / n) * (1 - i / n))) for i in range(n + 1)]
        K.tube(p, 0.018, M.rope, seg=4, steps=1, caps=False, group=g, pri=0.5)
        for i in range(n):
            q, r = p[i].lerp(p[i + 1], 0.12), p[i].lerp(p[i + 1], 0.88)
            meio = (q + r) / 2 - Vector((0, 0, tam * 1.35))
            if i in luz:
                s = K.place((p[i] + p[i + 1]) / 2 - Vector((0, 0, 0.42)))
                lampiao(s, M, g, 0.90, 0.0)
                continue
            K.sheet(lambda u, v, q=q, r=r, meio=meio: tuple(q.lerp(r, u).lerp(meio, v)), 1, 2, cores[i % 4], sway=0.55, group=g, pri=0.9, smooth=None)
    # Na borda, de um lado e do outro: os paus de bandeira com os estandartes, e as bandeirolas de pau em pau.
    for k in (-1, 1):
        g = "festa_l" if k > 0 else "festa_o"
        x0 = k * (MEIA + 0.02)
        cimo = [Vector((k * (MEIA + 0.42), y, 4.55)) for y in (6.3, 2.1, -2.1, -6.3)]
        for i, c in enumerate(cimo):
            pe = Vector((x0, c.y, 0.98))
            K.tube([pe, c], 0.058, M.railz, seg=7, steps=1, r_end=0.040, group=g, pri=1.0)
            K.lathe([(0.10, 0.0), (0.12, 0.03), (0.085, 0.12), (0.07, 0.16)], pe, M.brass, 9, group=g)
            K.ball(0.085, c + Vector((0, 0, 0.06)), M.gold, seg=10, group=g, pri=1.2)
            d = (c - pe).normalized()
            a, b = c - d * 0.16, c - d * 0.16 + Vector((0, -0.74 if i % 2 else 0.74, 0))
            K.tube([a, b], 0.024, M.brass, seg=5, steps=1, group=g)
            cor = cores[(i * 2 + (0 if k > 0 else 1)) % 4]
            m = K.place((0, 0, 0))

            def f(u, v, a=a, b=b):
                p = a.lerp(b, 0.06 + 0.90 * u)
                return (p.x, p.y, p.z - 0.03 - v * (1.62 - 0.34 * abs(2 * u - 1)))
            K.sheet(f, 4, 7, cor, sway=0.42, group=g, pri=1.3)
            ancora(K.place(((a.x + b.x) / 2 - k * 0.035, (a.y + b.y) / 2, a.z - 0.72), (0, 0, k * -PI / 2)), 0.44, M.cream if i % 2 == 0 or cor is not M.cream else M.scarlet, g, 1.1, 0.085)
        pontos = [Vector((k * (MEIA - 0.5), PAREDE + 1.0, 6.9))] + cimo + [Vector((k * (MEIA - 0.5), -PAREDE - 0.8, 6.9))]
        for i, (p, q) in enumerate(zip(pontos, pontos[1:])):
            n = round((q - p).length / 0.50)
            linha(p, q, 0.30 + 0.035 * (q - p).length, n, g, 0.36, (n // 2,))
    linha((-0.9, MASTRO_N - 0.6, 15.4), (-0.9, MASTRO_S + 0.6, 14.2), 3.4, 40, "festa", 0.46)


def ilhotas(M):
    """Três ilhotas (a praia com a cabana, o rochedo do farol e o arco de pedra) e um navio de comércio; o jogo espalha-os pelo mar.
    z = 0 é a linha de água. A luz fica com o sol do navio: no jogo quase não se rodam."""
    from mathutils import noise

    def ruido(x, y, z):
        return noise.noise(Vector((x, y, z)))

    def roda(g, f, nu, nv, m, smooth=30, pri=0.9, sway=0.0):
        """Uma casca à volta de um eixo: f(ângulo, v) -> (x, y, z), com v a subir pelo lado de fora."""
        bm = bmesh.new()
        r = [[bm.verts.new(f(TAU * i / nu, j / nv)) for i in range(nu)] for j in range(nv + 1)]
        for j in range(nv):
            for i in range(nu):
                k = (i + 1) % nu
                bm.faces.new((r[j][i], r[j][k], r[j + 1][k], r[j + 1][i]))
        return K.from_bm(bm, m, g, pri, sway, None, smooth, certo=True)

    def falesia(g, c, raio, perfil, topo, nu=20, estica=(1.0, 1.0), seme=0.0, erva=True, nv=7):
        """Uma falésia às lascas, com degraus: `perfil` = [(z, raio)...] em fração; por cima, a erva a cair da beira."""
        def quanto(v):
            x = v * (len(perfil) - 1)
            i = min(int(x), len(perfil) - 2)
            p, q = perfil[i], perfil[i + 1]
            return p[0] + (q[0] - p[0]) * (x - i), p[1] + (q[1] - p[1]) * (x - i)

        def beira(a, z):
            dx, dy = math.cos(a), math.sin(a)
            return 1.0 + 0.30 * ruido(dx * 1.3 + seme, dy * 1.3, z * 0.10) + 0.17 * ruido(dx * 4.2, dy * 4.2 + seme, z * 0.22)

        def rocha(a, v):
            z, r = quanto(v)
            k = raio * r * beira(a, z)
            return (c[0] + math.cos(a) * k * estica[0], c[1] + math.sin(a) * k * estica[1], c[2] + z + 0.35 * ruido(math.cos(a) * 3.0, math.sin(a) * 3.0, z + seme) * (0.0 if v < 0.01 else 1.0))
        roda(g, rocha, nu, nv * (len(perfil) - 1) // 2, M.rock, 24)
        if not erva:
            return
        z, r = perfil[-1]

        def relva(a, v):
            t = [(-0.55 - 0.45 * abs(ruido(math.cos(a) * 6 + seme, math.sin(a) * 6, 3.0)) * 2.0, 1.045), (-0.02, 1.075), (0.26, 0.97), (0.50 * topo + 0.2, 0.60), (topo * 0.9 + 0.2, 0.28), (topo + 0.2, 0.0)][round(v * 5)]
            k = raio * r * beira(a, z) * t[1]
            return (c[0] + math.cos(a) * k * estica[0], c[1] + math.sin(a) * k * estica[1], c[2] + z + t[0] + 0.30 * ruido(math.cos(a) * 3.0 * t[1], math.sin(a) * 3.0 * t[1], seme) * min(1.0, t[1] * 2))
        roda(g, relva, nu, 5, M.grass, 48)

    def areal(g, c, raio, alto, estica=(1.0, 1.0), seme=0.0, nu=22):
        def f(a, v):
            t = [(1.18, -0.9), (1.0, 0.02), (0.84, 0.42), (0.5, 0.86), (0.0, 1.0)][round(v * 4)]
            k = raio * t[0] * (1.0 + 0.24 * ruido(math.cos(a) * 1.2 + seme, math.sin(a) * 1.2, 0.5) * min(1.0, t[0] * 1.5))
            return (c[0] + math.cos(a) * k * estica[0], c[1] + math.sin(a) * k * estica[1], c[2] + alto * t[1])
        roda(g, f, nu, 4, M.sand, 70, 0.8)

    def calhau(g, x, y, z, r, sq=0.7):
        K.ball(r, (x, y, z), M.rock, scale=(1.0, R.uniform(0.75, 1.0), sq), rot=(R.uniform(-0.3, 0.3), R.uniform(-0.3, 0.3), R.uniform(0, 6)), seg=9, rough=0.55, group=g, pri=0.7)

    def moita(g, x, y, z, r):
        for k in range(3):
            K.ball(r * R.uniform(0.6, 1.0), (x + R.uniform(-0.6, 0.6) * r, y + R.uniform(-0.6, 0.6) * r, z + r * 0.3), M.leaf, scale=(1, 1, 0.8), seg=9, rough=0.5, group=g, pri=0.7, sway=0.15)

    def palmeira(g, x, y, z, h, torto, folhas=9):
        topo = Vector((x + torto * 1.5, y + torto * 0.4, z + h))
        K.tube([(x, y, z - 0.5), (x + torto * 0.15, y, z + h * 0.30), (x + torto * 0.65, y + torto * 0.15, z + h * 0.70), topo], 0.27, M.plankz, seg=7, steps=3, r_end=0.15, group=g)
        for k in range(4):
            K.ball(0.17, topo + Vector((0.22 * math.cos(k * 1.7), 0.22 * math.sin(k * 1.7), -0.14)), M.dark, seg=6, group=g, pri=0.6)
        for k in range(folhas):
            a = TAU * k / folhas + R.uniform(-0.2, 0.2)
            d = Vector((math.cos(a), math.sin(a), 0))
            lado = Vector((-d.y, d.x, 0))
            ln = R.uniform(2.6, 3.4)
            cai = R.uniform(0.80, 1.10)
            K.sheet(lambda u, v, d=d, lado=lado, ln=ln, cai=cai: tuple(topo + d * ln * (v - 0.10 * v * v) + lado * (u - 0.5) * 1.05 * math.sin(PI * min(1.0, v * 0.90 + 0.10)) ** 0.8 + Vector((0, 0, ln * (0.40 * v - cai * v * v) - 0.24 * abs(2 * u - 1)))), 2, 6, M.leaf, group=g, sway=0.5)

    # A praia: um areal, um monte com erva, a cabana de colmo e o cais.
    cx = 300.0
    g = K.pivot("ilha_a", (cx, 0, 0), True)
    areal(g, (cx, 0, 0), 11.0, 1.1, (1.0, 0.86), 2.0)
    falesia(g, (cx - 2.2, 1.0, 0.2), 5.4, [(0.0, 1.16), (1.3, 1.0), (1.6, 0.90), (3.2, 0.84), (3.5, 0.74), (4.9, 0.70)], 1.0, 18, (1.1, 0.9), 5.0)
    falesia(g, (cx + 3.4, 3.0, 0.2), 3.4, [(0.0, 1.12), (1.1, 0.98), (1.3, 0.88), (2.5, 0.82)], 0.6, 14, (1.0, 0.9), 9.0)
    for x, y, r in ((9.4, 3.6, 1.0), (-9.6, 3.0, 1.3), (-8.4, -5.8, 0.8), (3.4, -8.4, 0.9), (10.8, -2.0, 0.6)):
        calhau(g, cx + x, y, 0.15, r)
    palmeira(g, cx - 3.4, 0.6, 5.8, 5.2, -0.9)
    palmeira(g, cx - 0.9, 1.4, 5.6, 6.3, 0.8)
    palmeira(g, cx + 7.4, -1.4, 0.8, 5.4, 1.1)
    palmeira(g, cx - 7.0, -3.2, 0.7, 4.4, -1.0)
    moita(g, cx - 1.6, -1.2, 5.6, 0.9); moita(g, cx + 3.6, 2.6, 3.3, 0.9); moita(g, cx + 5.6, 1.4, 1.0, 0.7)
    m = K.place((cx + 2.6, -4.0, 0.72), (0, 0, 0.25))
    for x in (-1.2, 1.2):
        for y in (-0.95, 0.95):
            K.cyl(0.09, 2.0, (x, y, 0.9), M.plankz, seg=6, bevel=0, group=g, at=m)
    K.box((2.3, 1.8, 1.45), (0, 0, 1.0), M.plank, bevel=0, group=g, at=m)
    K.box((0.7, 0.06, 1.05), (0.1, -0.92, 0.82), M.dark, bevel=0, group=g, at=m)
    K.lathe([(2.15, 1.55), (1.75, 1.80), (0.90, 2.62), (0.10, 3.10), (0.0, 3.12)], (0, 0, 0), M.palha, 14, group=g, scale=(1.0, 0.86, 1.0), at=m)
    for k in range(7):
        K.box((0.62, 1.35, 0.07), (cx + 5.6 + k * 0.70, -5.4 - k * 0.42, 0.95), M.plank, rot=(0, 0, -0.54 + R.uniform(-0.05, 0.05)), bevel=0, group=g)
        if k % 2:
            for q in (-0.6, 0.6):
                K.cyl(0.10, 2.4, (cx + 5.6 + k * 0.70 + q * 0.51, -5.4 - k * 0.42 + q * 0.86, 0.3), M.plankz, seg=6, bevel=0, group=g)

    # O rochedo do farol.
    cx = 340.0
    g = K.pivot("ilha_b", (cx, 0, 0), True)
    falesia(g, (cx, 0, -0.6), 6.4, [(0.0, 1.30), (2.2, 1.12), (2.5, 0.98), (6.0, 0.90), (6.4, 0.78), (9.6, 0.72), (10.0, 0.62), (12.6, 0.58)], 0.7, 22, (1.0, 0.9), 1.0, nv=8)
    falesia(g, (cx + 6.0, -1.4, -0.6), 3.4, [(0.0, 1.25), (1.8, 1.06), (2.1, 0.92), (4.8, 0.84)], 0.6, 15, (1.0, 1.0), 4.0)
    falesia(g, (cx - 5.6, 1.6, -0.6), 2.9, [(0.0, 1.25), (1.3, 1.04), (1.6, 0.90), (3.0, 0.82)], 0.5, 14, (1.0, 1.0), 7.0)
    for x, y, r in ((8.8, 3.0, 1.2), (-8.6, -2.6, 1.0), (1.2, -8.2, 1.3), (4.4, -6.6, 0.8), (-3.6, 8.4, 1.2)):
        calhau(g, cx + x, y, 0.1, r)
    m = K.place((cx - 0.5, 0.2, 12.4))
    for k in range(5):
        r0, r1 = 1.42 - 0.13 * k, 1.42 - 0.13 * (k + 1)
        K.lathe([(r0, k * 1.35), (r1, (k + 1) * 1.35)], (0, 0, 0), M.scarlet if k % 2 else M.cream, 16, group=g, at=m)
    K.lathe([(1.0, 6.70), (1.28, 6.80), (1.28, 6.98), (0.0, 7.0)], (0, 0, 0), M.dark, 16, group=g, at=m)
    K.cyl(0.58, 1.05, (0, 0, 7.5), M.flame, seg=12, bevel=0, group=g, at=m)
    for k in range(6):
        K.cyl(0.05, 1.1, (0.68 * math.cos(TAU * k / 6), 0.68 * math.sin(TAU * k / 6), 7.52), M.dark, seg=5, bevel=0, group=g, at=m)
    K.lathe([(0.98, 8.05), (0.80, 8.30), (0.28, 8.85), (0.07, 9.0), (0.05, 9.7), (0.0, 9.72)], (0, 0, 0), M.scarlet, 14, group=g, at=m)
    K.box((0.62, 0.10, 1.2), (0.1, -1.38, 0.70), M.dark, bevel=0, group=g, at=m)
    K.box((2.0, 1.5, 1.5), (2.35, -0.5, 0.80), M.cream, bevel=0, group=g, at=m)
    K.prism([(-1.05, 0.0), (1.05, 0.0), (0.0, 0.95)], 2.3, (2.35, -0.5, 1.55), M.scarlet, rot=(PI / 2, 0, PI / 2), bevel=0, group=g, at=m)
    K.box((0.40, 0.05, 0.45), (2.3, -1.27, 0.95), M.glow, bevel=0, group=g, at=m)
    palmeira(g, cx + 6.4, -1.4, 5.0, 4.6, 1.0)
    moita(g, cx - 2.6, -1.2, 12.6, 0.8); moita(g, cx + 5.0, 0.4, 4.8, 0.9); moita(g, cx - 5.6, 1.4, 3.0, 0.8)

    # O arco de pedra.
    cx = 380.0
    g = K.pivot("ilha_c", (cx, 0, 0), True)
    def arco(a, v, seme=3.0):
        a = -a          # sobe de um pé e desce no outro: assim as faces ficam para fora
        t = PI * (1.04 - 1.08 * v)
        cc = Vector((math.cos(t) * 5.6, 0.0, -0.8 + math.sin(t) * 6.6))
        fora = Vector((math.cos(t), 0.0, math.sin(t)))
        rr = (2.35 - 0.95 * math.sin(max(0.0, min(PI, t)))) * (1.0 + 0.42 * ruido(math.cos(a) * 1.4 + seme, math.sin(a) * 1.4, v * 5.0) + 0.18 * ruido(math.cos(a) * 4.0, math.sin(a) * 4.0 + seme, v * 11.0))
        p = cc + (fora * math.cos(a) + Vector((0, 1, 0)) * math.sin(a)) * rr
        return (cx + p.x, p.y, p.z)
    roda(g, arco, 14, 16, M.rock, 24)
    falesia(g, (cx - 6.6, 0.4, -0.6), 3.6, [(0.0, 1.25), (1.5, 1.08), (1.8, 0.92), (3.6, 0.84)], 0.6, 15, (1.0, 1.1), 12.0)
    falesia(g, (cx + 6.8, -0.4, -0.6), 3.0, [(0.0, 1.25), (1.2, 1.05), (1.5, 0.90), (2.5, 0.82)], 0.5, 14, (1.0, 1.2), 15.0)
    def tapete(a, v):
        t = [(1.0, -0.42), (0.92, -0.02), (0.5, 0.20), (0.0, 0.28)][round(v * 3)]
        k = t[0] * (1.0 + 0.25 * ruido(math.cos(a) * 2, math.sin(a) * 2, 6.0))
        x = math.cos(a) * 3.0 * k
        return (cx + x, math.sin(a) * 1.35 * k, 7.35 - 0.11 * x * x + t[1])
    roda(g, tapete, 16, 3, M.grass, 48)
    areal(g, (cx + 1.0, -4.6, -0.1), 4.6, 0.6, (1.3, 0.6), 8.0, 16)
    for x, y, r in ((-1.0, 4.4, 1.0), (10.4, 1.6, 0.9), (-10.6, -1.8, 1.1), (4.4, -6.4, 0.6)):
        calhau(g, cx + x, y, 0.1, r)
    palmeira(g, cx - 0.4, 0.0, 7.2, 4.2, 0.9)
    palmeira(g, cx + 2.4, -4.8, 0.4, 4.6, -0.9)
    moita(g, cx - 6.8, 0.2, 3.2, 1.0); moita(g, cx + 6.6, -0.6, 2.2, 0.8)

    # O vão fica virado para o navio, e não de perfil.
    gira = Matrix.Translation((cx, 0, 0)) @ Matrix.Rotation(PI / 2 - 0.25, 4, "Z") @ Matrix.Translation((-cx, 0, 0))
    for ob, gg, *_ in K.PARTS:
        if gg == "ilha_c":
            ob.data.transform(gira)

    # Um navio de comércio, ao longe: o casco em curva, a popa alta com as janelas acesas, três mastros com pano.
    cx = 430.0
    g = K.pivot("vela_longe", (cx, 0, 0), True)
    def costado(x):
        t = (x + 9.0) / 19.0
        return 2.55 * min(1.0, 0.74 + t * 0.9) * max(0.0, 1.0 - max(0.0, (t - 0.52) / 0.48) ** 2.4) ** 0.6, 2.5 + 1.5 * max(0.0, 0.28 - t) / 0.28 + 1.5 * max(0.0, t - 0.6) / 0.4
    for s_ in (-1, 1):
        for v0, v1, mat in ((0.0, 0.52, M.dark), (0.52, 0.66, M.cream), (0.66, 0.90, M.dark), (0.90, 1.0, M.gold)):
            bm = bmesh.new()
            linhas = []
            for i in range(13):
                x = -9.0 + 19.0 * i / 12
                b_, h = costado(x)
                linhas.append([bm.verts.new((cx + x + 0.6 * v * max(0.0, x) / 10.0, s_ * b_ * (0.52 + 0.48 * min(1.0, v * 1.5)) if i < 12 else 0.0, -0.9 + (h + 0.9) * v)) for v in (v0, v1)])
            for p, q in zip(linhas, linhas[1:]):
                bm.faces.new((p[0], q[0], q[1], p[1]) if s_ < 0 else (q[0], p[0], p[1], q[1]))
            K.from_bm(bm, mat, g, 0.9, 0.0, None, 60, certo=True)
        for i in range(6):
            K.box((0.5, 0.10, 0.42), (cx - 6.4 + i * 2.1, s_ * (costado(-6.4 + i * 2.1)[0] + 0.0), 1.25), M.darkz, bevel=0, group=g)
    K.box((0.3, 3.7, 3.7), (cx - 9.0, 0, 2.2), M.red, bevel=0, group=g)
    for y in (-1.1, 0.0, 1.1):
        K.box((0.08, 0.72, 0.62), (cx - 9.2, y, 2.6), M.glow, bevel=0, group=g)
    K.box((15.6, 4.4, 0.2), (cx - 0.4, 0, 2.2), M.rail, bevel=0, group=g)
    K.box((4.2, 4.2, 1.3), (cx - 6.8, 0, 2.9), M.rail, bevel=0, group=g)
    K.tube([(cx + 9.4, 0, 3.8), (cx + 14.0, 0, 5.8)], 0.17, M.darkz, seg=6, steps=1, r_end=0.08, group=g)
    for x, h, w in ((-5.4, 11.4, 4.6), (0.4, 14.6, 5.8), (5.6, 12.2, 5.0)):
        K.tube([(cx + x, 0, 2), (cx + x, 0, 2.4 + h)], 0.20, M.darkz, seg=6, steps=1, r_end=0.09, group=g)
        for z0, z1, e in ((0.16, 0.47, 1.0), (0.50, 0.76, 0.84), (0.79, 0.94, 0.62)):
            K.sheet(lambda u, v, x=x, h=h, w=w, z0=z0, z1=z1, e=e: (cx + x + 0.30 + 1.25 * e * math.sin(PI * u) ** 0.7 * math.sin(PI * (0.12 + 0.80 * v)), (u - 0.5) * w * (e - 0.12 * v), 2.4 + h * (z0 + (z1 - z0) * v)), 6, 4, M.cream, group=g)
            K.tube([(cx + x + 0.2, -w * e * 0.53, 2.4 + h * z1), (cx + x + 0.2, w * e * 0.53, 2.4 + h * z1)], 0.07, M.darkz, seg=5, steps=1, group=g)
        K.sheet(lambda u, v, x=x, h=h: (cx + x + 0.1 + u * 1.7, 0.2 * math.sin(u * 5.0) * u, 2.4 + h - 0.05 - v * 0.55 * (1 - 0.75 * u)), 4, 1, M.scarlet, group=g, sway=0.6)
    K.sheet(lambda u, v: (cx + 6.0 + u * 7.6 * (1 - 0.0 * v), 0.35 * math.sin(PI * u) * math.sin(PI * v), 4.4 + u * 1.2 + (1 - u) * v * 8.2), 5, 5, M.cream, group=g)


def monta(M, longe=True):
    LUZES.clear()
    for s_ in (-1, 1):
        amurada(s_, M)
        castelo(s_, M)
    popa(M)
    mastro(MASTRO_N, 1, M, 0.0, VELA_N[0] - 0.3, VELA_N[1] + 0.3, VELA_N[2] + 0.5, VELA_N[3] + 0.5, 20.8)
    mastro(MASTRO_S, -1, M, ANDAR, VELA_S[0] - 0.3, VELA_S[1] + 0.3, VELA_S[2] + 0.5, VELA_S[3] + 0.5, 20.4)
    K.tube([(0, 31.0, ANDAR), (0, 41.0, ANDAR + 4.2)], 0.34, M.plankz, seg=8, steps=1, r_end=0.18, group="casco", pri=0.4)
    carga(M)
    cabo_do_ringue(M)
    bandeiras(M)
    if longe:
        ilhotas(M)


def chao(M):
    """O chão da luta, que não se exporta: devolve luz às paredes e recebe-a (a luz cozida dele vai à parte)."""
    me = bpy.data.meshes.new("conves")
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    cantos = [(-LARGO, -FUNDO), (LARGO, -FUNDO), (LARGO, FUNDO), (-LARGO, FUNDO)]
    f = bm.faces.new([bm.verts.new((x, y, 0)) for x, y in cantos])
    for l, q in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
        l[uv].uv = q
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("conves", me)
    me.materials.append(M.deck)
    bpy.context.scene.collection.objects.link(o)
    return o


LARGO, FUNDO = 12.4, 14.6


def luzes():
    K.sky("#8fc8ee", "#ffdcb0", 1.0)
    K.sun(SOL, "#ffd9a4", 4.6, 0.06)


def lugares():
    """Onde está a tripulação: [x, y, z, para onde olha, em que sítio]. No referencial do jogo."""
    out = []

    def poe(x, y, z, alvo=(0, 0), onde=0):
        olha = math.atan2(alvo[0] - x, -(alvo[1] - y))                                  # no jogo: x, z = -y; a frente é +z
        out.append([round(x, 2), round(z, 2), round(-y, 2), round(olha, 3), onde])
    for s_ in (-1, 1):
        y = s_ * (PAREDE + 0.62)
        x = -8.4
        while x <= 8.45:
            if not (s_ < 0 and abs(x) < 1.15):
                poe(x + R.uniform(-0.12, 0.12), y + s_ * R.uniform(0.0, 0.15), ANDAR, onde=0)
            x += 0.86
        x = -10.5
        while x <= 10.6:
            if abs(x) > (0.9 if s_ > 0 else 1.8):
                poe(x + R.uniform(-0.15, 0.15), y + s_ * (1.05 + R.uniform(0.0, 0.25)), ANDAR + 0.30, onde=1)
            x += 0.95
        for k in (-1, 1):                                                              # nas escadas
            for t in (0.30, 0.62):
                poe(k * (MEIA - 2.03 + R.uniform(-0.3, 0.3)), s_ * (PAREDE - 3.55 + 3.4 * t), ANDAR * t + 0.10, onde=2)
            for q in ((8.3, PAREDE - 1.0), (7.3, PAREDE - 0.8), (5.7, PAREDE - 0.8), (4.6, PAREDE - 0.75)):   # cá em baixo, junto à parede
                poe(k * (q[0] + R.uniform(-0.25, 0.25)), s_ * q[1], 0.0, onde=2)
    poe(0.0, -PAREDE - 2.35, ANDAR, onde=3)                                                    # quem vai ao leme
    x = -8.8
    while x <= 8.9:                                                                    # no telhado da cabina
        if min(abs(x), abs(abs(x) - 6.8)) > 0.9 and abs(x) > 4.4:
            poe(x, -TOMBO - 0.55, ANDAR + 2.9 + 0.15, onde=1)
        x += 1.0
    for x in (-5.0, -3.6, 3.9, 5.2):                                                   # sentados nas vergas
        poe(x, MASTRO_N - 0.62, VELA_N[0] - 0.16, onde=3)
    for x in (-4.6, 4.9):
        poe(x, MASTRO_S + 0.62, VELA_S[0] - 0.16, onde=3)
    poe(0.0, MASTRO_N, VELA_N[1] + 1.45, onde=3)
    poe(0.0, MASTRO_S, VELA_S[1] + 1.45, onde=3)
    return out


def olhos():
    """De onde se vê o navio: a câmara da luta anda pelo ringue, sai um pouco para fora da amurada e sobe nas cenas."""
    out = []
    for i, (r, zs) in enumerate(((0.0, (0.5, 1.4, 3.4, 7.0)), (3.4, (0.45, 1.6, 4.4)), (6.8, (0.45, 1.4, 2.6, 5.6)), (9.8, (0.45, 1.4, 2.6, 4.6, 8.0)), (12.9, (1.3, 2.4, 4.4)))):
        n = 1 if r == 0 else 16
        for k in range(n):
            a = TAU * (k + 0.5 * (i % 2)) / n
            x, y = r * math.sin(a), max(-12.9, min(12.9, r * math.cos(a)))
            out += [Vector((x, y, z)) for z in zs]
    return out


# ------------------------------------------------------------------------------------------------
# O que se faz com isto
# ------------------------------------------------------------------------------------------------
def boneco(x, y, cor):
    """Um lutador de 1,75 m, só para se ver o tamanho das coisas nas provas."""
    m = K.mat("boneco_" + cor, cor, rough=0.5)
    n = len(K.PARTS)
    K.cyl(0.26, 0.8, (x, y, 1.0), m, seg=14)
    K.ball(0.27, (x, y, 1.52), m, seg=14)
    for k in (-1, 1):
        K.cyl(0.10, 0.62, (x + k * 0.15, y, 0.31), m, seg=8)
        K.cyl(0.08, 0.7, (x + k * 0.36, y, 1.02), m, seg=8)
    del K.PARTS[n:]


def vela_de_prova(y, s_, z0, z1, l0, l1, M):
    n = len(K.PARTS)
    for i in range(9):
        u0, u1 = i / 9, (i + 1) / 9

        def f(u, v):
            a = u0 + (u1 - u0) * u
            return ((a - 0.5) * 2 * (l0 + (l1 - l0) * v), y - s_ * (0.75 + 1.9 * math.sin(PI * a) ** 0.6 * math.sin(PI * (0.10 + 0.86 * v)) ** 0.8), z0 + (z1 - z0) * v)
        K.sheet(f, 3, 8, M.scarlet if i % 2 else M.cream)
    del K.PARTS[n:]


VISTAS = {
    "ilha_a": ((272, -28, 9.0), (300, 0, 3.4), 34), "ilha_b": ((306, -34, 11.0), (341, 0, 8.4), 34), "ilha_c": ((358, -28, 8.0), (380, 0, 4.0), 36), "vela_longe": ((412, -30, 8.0), (431, 0, 6.6), 38),
    "norte": ((1.6, -6.2, 1.9), (-0.3, 3.0, 1.35), 54), "sul": ((-1.8, 6.0, 1.9), (0.3, -3.0, 1.35), 54), "leste": ((-7.0, -2.5, 1.9), (4.0, 1.0, 1.2), 54),
    "oeste": ((13.4, 3.0, 2.8), (0.0, 0.0, 1.0), 54), "canto": ((-5.4, -5.8, 1.2), (4.0, 5.5, 1.9), 58), "cima": ((-17.0, -31.0, 27.0), (0, 0, 2.0), 46), "porta": ((2.5, 4.0, 2.0), (-1.0, 14.0, 2.6), 54),
    "popa": ((-3.0, -3.0, 2.2), (1.0, -15.0, 3.4), 58)}


def ver(pasta, samples, quais):
    K.reset()
    M = materiais()
    longe = [v for v in quais if v.startswith("ilha") or v == "vela_longe"]
    if len(longe) < len(quais):
        monta(M, "cima" in quais or bool(longe))
        chao(M)
        vela_de_prova(MASTRO_N, 1, *VELA_N, M)
        vela_de_prova(MASTRO_S, -1, *VELA_S, M)
        boneco(-0.6, 1.4, "#ffd23c")
        boneco(1.0, -1.5, "#4aa3ff")
    else:
        ilhotas(M)
    luzes()
    me = bpy.data.meshes.new("mar")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=600)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("mar", me)
    o.location.z = MAR if len(longe) < len(quais) else 0.0
    me.materials.append(K.mat("mar", "#1f9fb0", "#0f6f96", rough=0.18, noise=0.32, tint=0.0, spots=("#8fe6df", 0.55, 0.36), bump=0.5, bump_scale=1.4))
    bpy.context.scene.collection.objects.link(o)
    tris = {}
    for ob, g, *_ in K.PARTS:
        tris[g] = tris.get(g, 0) + sum(len(p.vertices) - 2 for p in ob.data.polygons)
    K.log("triângulos", sum(tris.values()), tris)
    sc = bpy.context.scene
    c = bpy.data.cameras.new("cam")
    c.sensor_fit = "VERTICAL"
    c.clip_end = 900
    o = bpy.data.objects.new("cam", c)
    sc.collection.objects.link(o)
    sc.camera = o
    sc.render.resolution_x, sc.render.resolution_y = 1170, 540
    for nome in quais:
        eye, to, fov = VISTAS[nome]
        c.angle = math.radians(fov)
        o.location = eye
        o.rotation_euler = (Vector(eye) - Vector(to)).to_track_quat("Z", "Y").to_euler()
        K.prova(Path(pasta) / ("navio_%s.png" % nome), samples)


def jogo(samples, side):
    K.reset()
    M = materiais()
    monta(M)
    for ob, g, *_ in K.PARTS:          # o que fica debaixo de água não se vê
        if g.startswith("ilha") or g == "vela_longe":
            bm = bmesh.new()
            bm.from_mesh(ob.data)
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(v.co.z < -0.25 for v in f.verts)], context="FACES")
            bm.to_mesh(ob.data)
            bm.free()
    chao(M)
    luzes()
    sc = bpy.context.scene
    c = bpy.data.cameras.new("cam")
    o = bpy.data.objects.new("cam", c)
    sc.collection.objects.link(o)
    o.location = (0, 0, 2.2)
    sc.camera = o
    extra = {"lugares": lugares(), "luzes": [[round(x, 2), round(z, 2), round(-y, 2), round(s, 2)] for x, y, z, s in LUZES],
             "bocas": [[round(k * (MEIA + 0.5), 2), 0.78, round(-y, 2)] for k in (-1, 1) for y in BOCAS], "mar": MAR}
    fixas = {p[1] for p in K.PARTS} - {"leme", "ilha_a", "ilha_b", "ilha_c", "vela_longe", "festa", "festa_l", "festa_o"}
    K.bake("navio", 1.0, samples, side, extra, olhos(), 14.0, OUT, fixas, True)


def luz_do_conves(samples):
    """A luz do céu e dos lampiões que chega ao convés (sem sol: nada de sombras riscadas no chão)."""
    K.reset()
    M = materiais()
    monta(M, False)
    ob = chao(M)
    K.sky("#8fc8ee", "#ffdcb0", 1.0)
    branco = K.mat("chao_branco", "#ffffff", "#ffffff", rough=1.0, tint=0.0)
    ob.data.materials.clear()
    ob.data.materials.append(branco)
    sc = bpy.context.scene
    w, h = 448, 544
    img = bpy.data.images.new("luz_chao", w, h, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    n = branco.node_tree.nodes.new("ShaderNodeTexImage")
    n.image = img
    branco.node_tree.nodes.active = n
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    sc.cycles.samples = samples
    sc.render.bake.margin = 0
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"})
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    luz = px.reshape(h, w, 4)[::-1, :, :3].copy()
    from PIL import Image, ImageFilter
    meio = np.median(luz[h // 2 - 60:h // 2 + 60, w // 2 - 60:w // 2 + 60].reshape(-1, 3), axis=0)
    luz = np.clip(luz / meio * 0.5, 0.0, 1.0)                                           # 0.5 = a luz do meio do ringue
    im = Image.fromarray((luz * 255 + 0.5).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.2))
    im.save(OUT / "navio_luz.png")
    K.log("GUARDADO navio_luz.png", meio)


def tripulacao():
    """Três marujos-robô: o grumete de lenço, o mestre de tricórnio e bigode, e o artilheiro de gorro e avental. Nas cores dos vértices:
    R = quanto apanha de luz (o que fica debaixo do chapéu ou entre peças é mais escuro), G = braço (levanta-se), B = de que é feito, em
    oitavos (0 camisola, 1 pano, 2 chapa, 3 ferro escuro, 4 couro, 5 latão, 6 calças, 7 ecrã). No UV do ecrã: metros a partir do meio."""
    K.reset()
    sc = bpy.context.scene
    feitos = []
    CAMISA, PANO, CHAPA, FERRO, COURO, LATAO, CALCAS, ECRA = range(8)
    for nome in ("ma_a", "ma_b", "ma_c"):
        bm = bmesh.new()
        uv = bm.loops.layers.uv.new("UVMap")
        cor = bm.loops.layers.float_color.new("Cor")

        def pinta(faces, tipo, luz=(1.0, 1.0), braco=False, meio=None):
            """`luz` = quanto apanha em baixo e em cima da peça."""
            zs = [v.co.z for f in faces for v in f.verts]
            z0, z1 = min(zs), max(zs)
            for f in faces:
                f.smooth = True
                for l in f.loops:
                    z = l.vert.co.z
                    k = luz[0] + (luz[1] - luz[0]) * ((z - z0) / max(z1 - z0, 1e-6))
                    l[cor] = (k, max(0.0, min(1.0, (0.80 - z) / 0.42)) if braco else 0.0, tipo / 8.0, 1.0)
                    l[uv].uv = (l.vert.co.x - meio[0], l.vert.co.z - meio[1]) if meio else (0.0, 0.0)

        def torno(perfil, tipo, seg=9, at=(0, 0, 0), escala=(1.0, 1.0), rot=None, **k):
            """Uma forma de revolução [(raio, z)...] de baixo para cima."""
            m = Matrix.Translation(at) @ (rot or Matrix.Identity(4))
            aneis = []
            for r, z in perfil:
                if r < 1e-4:
                    aneis.append([bm.verts.new(m @ Vector((0, 0, z)))])
                else:
                    aneis.append([bm.verts.new(m @ Vector((r * escala[0] * math.sin(TAU * (i + 0.5) / seg), -r * escala[1] * math.cos(TAU * (i + 0.5) / seg), z))) for i in range(seg)])
            faces = []
            for p, q in zip(aneis, aneis[1:]):
                for i in range(seg):
                    j = (i + 1) % seg
                    c = list(dict.fromkeys([p[i % len(p)], p[j % len(p)], q[j % len(q)], q[i % len(q)]]))
                    if len(c) > 2:
                        faces.append(bm.faces.new(c))
            pinta(faces, tipo, **k)

        def cubo(size, at, tipo, bisel=0.0, rot=(0, 0, 0), seg=1, **k):
            b2 = bmesh.new()
            bmesh.ops.create_cube(b2, size=1.0, matrix=Matrix.Diagonal((*size, 1)))
            if bisel:
                bmesh.ops.bevel(b2, geom=list(b2.edges), offset=bisel, segments=seg, profile=0.5, affect="EDGES")
            m = K.place(at, rot)
            vs = {v: bm.verts.new(m @ v.co) for v in b2.verts}
            faces = [bm.faces.new([vs[v] for v in f.verts]) for f in b2.faces]
            b2.free()
            pinta(faces, tipo, **k)

        def ecra(larg, alto, y, z, canto=0.03):
            """O visor: uma placa de cantos cortados, com a moldura escura à volta."""
            for w, h, yy, tipo in ((larg + 0.035, alto + 0.035, y, FERRO), (larg, alto, y - 0.012, ECRA)):
                c = canto + (0.012 if tipo == FERRO else 0.0)
                pts = [(-w / 2 + c, -h / 2), (w / 2 - c, -h / 2), (w / 2, -h / 2 + c), (w / 2, h / 2 - c), (w / 2 - c, h / 2), (-w / 2 + c, h / 2), (-w / 2, h / 2 - c), (-w / 2, -h / 2 + c)]
                f = bm.faces.new([bm.verts.new((x, yy, z + q)) for x, q in pts])
                pinta([f], tipo, meio=(0.0, z))

        gordo = {"ma_a": 0.94, "ma_b": 1.04, "ma_c": 1.12}[nome]
        # O corpo, o cinto, o lenço do pescoço, as pernas e as botas.
        torno([(0.13, 0.35), (0.205, 0.38), (0.245, 0.50), (0.250, 0.62), (0.215, 0.76), (0.10, 0.85)], CAMISA, 11, escala=(gordo, gordo * 0.82), luz=(0.62, 1.0))
        torno([(0.238, 0.435), (0.262, 0.440), (0.268, 0.500), (0.246, 0.505)], COURO, 11, escala=(gordo, gordo * 0.82), luz=(0.7, 0.9))
        cubo((0.095, 0.03, 0.075), (0, -0.262 * gordo * 0.82 - 0.004, 0.47), LATAO)
        torno([(0.11, 0.775), (0.165, 0.80), (0.150, 0.855), (0.075, 0.885)], PANO, 9, escala=(1.0, 0.95), luz=(0.75, 0.72))
        for s in (-1, 1):
            torno([(0.078, 0.10), (0.092, 0.37)], CALCAS, 7, at=(s * 0.105, 0, 0), luz=(0.80, 0.50))
            torno([(0.078, 0.0), (0.098, 0.035), (0.090, 0.10), (0.062, 0.135)], COURO, 8, at=(s * 0.110, -0.030, 0), escala=(0.92, 1.36), luz=(0.55, 0.95))
            # O braço ao comprido do corpo (o jogo levanta-o): manga, canhão da manga, antebraço de chapa e a mão.
            x = s * (0.262 * gordo + 0.035)
            torno([(0.030, 0.795), (0.074, 0.775), (0.070, 0.70), (0.062, 0.60)][::-1], CAMISA, 7, at=(x, 0, 0), braco=True, luz=(0.85, 1.0))
            torno([(0.066, 0.575), (0.070, 0.605)], PANO, 7, at=(x, 0, 0), braco=True, luz=(0.9, 0.9))
            torno([(0.040, 0.455), (0.044, 0.585)], CHAPA, 6, at=(x, 0, 0), braco=True, luz=(0.75, 0.6))
            torno([(0.0, 0.365), (0.048, 0.385), (0.058, 0.425), (0.036, 0.470)], CHAPA, 6, at=(x, 0, 0), braco=True, luz=(0.9, 0.95))
        torno([(0.055, 0.86), (0.055, 0.93)], FERRO, 6, luz=(0.4, 0.4))
        if nome == "ma_a":
            # O grumete: cabeça de caixa arredondada, auscultadores de latão e um lenço atado atrás.
            cubo((0.40, 0.34, 0.31), (0, 0, 1.055), CHAPA, 0.070, seg=2, luz=(0.80, 0.80))
            ecra(0.30, 0.150, -0.172, 1.050)
            for s in (-1, 1):
                torno([(0.062, 0.0), (0.066, 0.030), (0.040, 0.050), (0.0, 0.052)], LATAO, 8, at=(s * 0.195, 0, 1.05), rot=Matrix.Rotation(s * PI / 2, 4, "Y"), luz=(0.9, 0.9))
            torno([(0.215, 1.125), (0.228, 1.165), (0.205, 1.235), (0.120, 1.285), (0.0, 1.298)], PANO, 11, escala=(1.0, 0.86), luz=(0.80, 1.0))
            cubo((0.07, 0.06, 0.06), (0.10, 0.185, 1.155), PANO, rot=(0.2, 0, 0.3))
            cubo((0.075, 0.025, 0.19), (0.155, 0.215, 1.065), PANO, rot=(0.35, 0.30, 0.2), luz=(0.75, 0.9))
            cubo((0.070, 0.025, 0.15), (0.075, 0.230, 1.075), PANO, rot=(0.45, -0.15, -0.1), luz=(0.75, 0.9))
        elif nome == "ma_b":
            # O mestre: cabeça redonda, bigode de latão, dragonas e um tricórnio debruado.
            torno([(0.09, 0.895), (0.180, 0.935), (0.215, 1.03), (0.195, 1.13), (0.12, 1.19)], CHAPA, 11, escala=(1.0, 0.92), luz=(0.75, 0.80))
            ecra(0.27, 0.125, -0.196, 1.058)
            for s in (-1, 1):
                cubo((0.115, 0.045, 0.034), (s * 0.058, -0.205, 0.963), LATAO, rot=(0, s * 0.30, 0))
                cubo((0.050, 0.035, 0.028), (s * 0.126, -0.198, 0.966), LATAO, rot=(0, -s * 0.55, 0))
                torno([(0.090, 0.0), (0.078, 0.028), (0.0, 0.045)], LATAO, 8, at=(s * 0.265, 0, 0.785), luz=(0.8, 1.0), braco=False)
            # A aba: três bicos levantados; o debrum é a beira de fora.
            faces, aro, beira = [], [], []
            n = 15
            dentro_ = [bm.verts.new((0.175 * math.sin(TAU * i / n), -0.165 * math.cos(TAU * i / n), 1.155)) for i in range(n)]
            for i in range(n):
                a = TAU * i / n
                bico = 0.5 + 0.5 * math.cos(3 * a)
                r = 0.255 + 0.125 * bico ** 1.6
                z = 1.200 + 0.085 * (1 - bico)
                aro.append(bm.verts.new((r * math.sin(a), -r * 0.94 * math.cos(a), z)))
                beira.append(bm.verts.new(((r + 0.012) * math.sin(a), -(r + 0.012) * 0.94 * math.cos(a), z + 0.030)))
            for i in range(n):
                j = (i + 1) % n
                faces.append(bm.faces.new((dentro_[i], dentro_[j], aro[j], aro[i])))
            pinta(faces, PANO, luz=(0.70, 0.95))
            pinta([bm.faces.new((aro[i], aro[(i + 1) % n], beira[(i + 1) % n], beira[i])) for i in range(n)], LATAO)
            cima = [bm.verts.new((0.150 * math.sin(TAU * i / n), -0.140 * math.cos(TAU * i / n), 1.215)) for i in range(n)]
            pinta([bm.faces.new((beira[i], beira[(i + 1) % n], cima[(i + 1) % n], cima[i])) for i in range(n)], PANO, luz=(0.62, 0.9))
            torno([(0.158, 1.205), (0.150, 1.300), (0.095, 1.340), (0.0, 1.348)], PANO, 11, escala=(1.0, 0.94), luz=(0.70, 1.0))
        else:
            # O artilheiro: cabeça de televisor com antena, gorro de lã com pompom e avental de couro.
            cubo((0.46, 0.30, 0.33), (0, 0, 1.065), CHAPA, 0.045, luz=(0.80, 0.80))
            ecra(0.36, 0.215, -0.152, 1.060, 0.045)
            cubo((0.34, 0.10, 0.24), (0, 0.17, 1.06), FERRO, 0.03, luz=(0.7, 0.8))
            for s in (-1, 1):
                torno([(0.034, 0.0), (0.030, 0.028), (0.0, 0.030)], LATAO, 7, at=(s * 0.228, -0.02, 1.02), rot=Matrix.Rotation(s * PI / 2, 4, "Y"))
            torno([(0.232, 1.205), (0.246, 1.225), (0.246, 1.275), (0.228, 1.285)], PANO, 11, escala=(0.98, 0.70), luz=(0.85, 0.9))
            torno([(0.218, 1.28), (0.205, 1.345), (0.120, 1.405), (0.0, 1.420)], PANO, 11, escala=(0.98, 0.70), luz=(0.75, 1.0))
            torno([(0.0, 1.400), (0.052, 1.425), (0.052, 1.465), (0.0, 1.492)], CAMISA, 7, luz=(0.9, 1.0))
            faces = []
            for x0, x1, z0, z1 in ((-0.165, 0.165, 0.245, 0.46), (-0.115, 0.115, 0.505, 0.73)):
                frente = []
                for k in range(5):
                    x = x0 + (x1 - x0) * k / 4
                    y = -math.sqrt(max(0.0, 1.0 - (x / (0.262 * gordo)) ** 2)) * 0.262 * gordo * 0.82 - 0.020
                    frente.append((bm.verts.new((x, y, z0)), bm.verts.new((x, y + (0.022 if z1 > 0.6 else 0.0), z1))))
                faces += [bm.faces.new((p[0], q[0], q[1], p[1])) for p, q in zip(frente, frente[1:])]
            pinta(faces, COURO, luz=(0.85, 1.0))
        bmesh.ops.triangulate(bm, faces=bm.faces)
        me = bpy.data.meshes.new(nome)
        bm.to_mesh(me)
        bm.free()
        me.set_sharp_from_angle(angle=math.radians(48))
        me.color_attributes.active_color_index = 0
        me.color_attributes.render_color_index = 0
        o = bpy.data.objects.new(nome, me)
        sc.collection.objects.link(o)
        feitos.append(o)
        K.log(nome, len(me.polygons), "triângulos")
    bpy.ops.object.select_all(action="DESELECT")
    for o in feitos:
        o.select_set(True)
    bpy.context.view_layer.objects.active = feitos[0]
    bpy.ops.export_scene.gltf(filepath=str(OUT / "tripulacao.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_normals=True,
                              export_materials="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_animations=False)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["ver", "."]
    OUT.mkdir(parents=True, exist_ok=True)
    if args[0] == "ver":
        ver(args[1], int(args[2]) if len(args) > 2 else 12, args[3].split(",") if len(args) > 3 else list(VISTAS))
    elif args[0] == "jogo":
        jogo(int(args[1]) if len(args) > 1 else 48, int(args[2]) if len(args) > 2 else 4096)
    elif args[0] == "conves":
        luz_do_conves(int(args[1]) if len(args) > 1 else 256)
    elif args[0] == "tripulacao":
        tripulacao()


main()
