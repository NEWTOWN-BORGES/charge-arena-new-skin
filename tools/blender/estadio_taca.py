"""O Estádio de Voltara por dentro, o ringue redondo da LUTA 1 contra 1 (scripts/fight/fight_arena.gd).

    python3 tools/blender/estadio_taca.py -- ver <pasta> [amostras]      imagens de prova
    python3 tools/blender/estadio_taca.py -- jogo [amostras] [lado]      art/fight/estadio.glb + estadio.jpg + estadio.json
    python3 tools/blender/estadio_taca.py -- publico                     art/fight/publico.glb (os robôs das bancadas)

O estádio é redondo: faz-se uma fatia de 30 graus e a fatia da porta, coze-se a luz das duas e o jogo repete-as à volta. O chão do
ringue, os painéis de luz e a torcida são do jogo. Aqui y é o norte e z a altura; no jogo é x, z, -y, e o norte é o lado do rival."""
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
import cenario_kit as K  # noqa: E402

OUT = K.ROOT / "art" / "fight"
PI, TAU = math.pi, math.tau
MEIA = math.radians(15.0)
RINGUE = 18.6
RELVA = -1.1
BAIXO = dict(r=27.2, z=1.35, filas=9, piso=1.0, sobe=0.56)
CIMA = dict(r=38.4, z=9.7, filas=6, piso=1.0, sobe=0.62)
PORTA = 4.3                                  # meia largura do que a porta tira à bancada
FILAS = {"setor": [], "porta": []}


def pol(r, a, z=0.0):
    return Vector((r * math.sin(a), r * math.cos(a), z))


def solta(verts, faces, m, group, pri=1.0, sway=0.0, smooth=30):
    """Uma malha com as faces viradas como vieram (o kit volta a decidir, e nas cascas abertas engana-se)."""
    me = bpy.data.meshes.new("peca")
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me["folha"] = False
    me.update()
    return K._dress(me, m, group, pri, sway, Matrix.Identity(4), smooth)


def volta(perfil, a0, a1, m, group, n=None, pri=1.0, topos=False, sway=0.0):
    """Um perfil [(r, z)] corrido à volta. De dentro para fora e de baixo para cima, a face fica virada para o meio e para cima."""
    n = n or max(1, round((a1 - a0) / math.radians(3.0)))
    verts = [pol(r, a0 + (a1 - a0) * i / n, z) for i in range(n + 1) for r, z in perfil]
    k = len(perfil)
    faces = [(i * k + j, (i + 1) * k + j, (i + 1) * k + j + 1, i * k + j + 1) for i in range(n) for j in range(k - 1)]
    if topos:
        faces.append(tuple(range(k)))
        faces.append(tuple(n * k + j for j in reversed(range(k))))
    return solta(verts, faces, m, group, pri, sway)


def caixa(size, r, a, z, m, group, pri=1.0, rot=(0, 0, 0), bevel=0.0, desvio=0.0, **k):
    """Uma caixa virada para o meio: x = ao longo da volta, y = para fora."""
    at = Matrix.Translation(pol(r, a, z)) @ Matrix.Rotation(-a, 4, "Z") @ Matrix.Translation((desvio, 0, 0))
    return K.box(size, (0, 0, 0), m, rot=rot, bevel=bevel, seg=1, group=group, pri=pri, at=at, **k)


def materiais():
    M = {}
    M["branco"] = K.mat("branco", "#f1ece0", "#e2dac8", rough=0.55, noise=3, tint=0.06, grime=0.25)
    M["creme"] = K.mat("creme", "#ecdcb6", "#dcc695", rough=0.7, noise=5, tint=0.08, grime=0.3)
    M["degrau"] = K.mat("degrau", "#d9cfbb", "#c9bca2", rough=0.8, noise=6, tint=0.10, grime=0.35)
    M["azul"] = K.mat("azul", "#25406b", "#1b3157", rough=0.45, noise=4, tint=0.08, grime=0.3)
    M["teal"] = K.mat("teal", "#18b9a9", "#0f9c93", rough=0.4, noise=9, tint=0.22, grime=0.2)
    M["laranja"] = K.mat("laranja", "#ff8c34", "#f2741f", rough=0.4, noise=9, tint=0.22, grime=0.2)
    M["ouro"] = K.mat("ouro", "#f0b63c", "#c98a1f", rough=0.34, metal=0.55, noise=7, tint=0.05, grime=0.25)
    M["relva"] = K.mat("relva", "#8fc36a", "#7cb55c", rough=0.95, noise=30, tint=0.05)
    M["relva2"] = K.mat("relva2", "#a5d07c", "#93c46c", rough=0.95, noise=30, tint=0.05)
    M["pista"] = K.mat("pista", "#e58a58", "#d97a49", rough=0.9, noise=14, tint=0.05)
    M["linha"] = K.mat("linha", "#fff7ea", "#fff7ea", rough=0.7)
    M["vela"] = K.mat("vela", "#fffaf0", "#f1ead9", rough=0.6, noise=2, tint=0.05)
    M["aco"] = K.mat("aco", "#c5ccd4", "#a4adb8", rough=0.35, metal=0.4, noise=6, tint=0.05, grime=0.3)
    M["escuro"] = K.mat("escuro", "#1a2233", "#121826", rough=0.6, noise=5, tint=0.05)
    M["ciano"] = K.mat("ciano", "#6fefff", "#6fefff", emit=2.4)
    M["lampada"] = K.mat("lampada", "#fff6dc", "#fff6dc", emit=3.0)
    M["equipa"] = K.mat("equipa", "#ffffff", "#ffffff", emit=1.4)
    M["equipa"]["luz"] = 0.5                 # o jogo pinta-a com a cor da equipa daquele lado
    M["tapete"] = K.mat("tapete", "#ffffff", "#e9e9e9", rough=0.9, noise=20, tint=0.03)
    M["tapete"]["luz"] = 0.3                 # idem, mas é pano: leva a luz que lá está
    return M


def ringue(M, c, g):
    """A borda do ringue, a relva, a pista e o muro da frente."""
    a0, a1 = c - MEIA, c + MEIA
    volta([(RINGUE, 0.0), (RINGUE + 0.10, -0.03), (RINGUE + 0.16, -0.14)], a0, a1, M["ouro"], g, 12, 1.6)
    volta([(RINGUE + 0.16, -0.14), (RINGUE + 0.10, -0.24)], a0, a1, M["ouro"], g, 12)
    volta([(RINGUE + 0.10, -0.24), (RINGUE + 0.10, -0.40)], a0, a1, M["ciano"], g, 12)
    volta([(RINGUE + 0.10, -0.40), (RINGUE + 0.30, -0.44), (RINGUE + 0.36, RELVA)], a0, a1, M["azul"], g, 12)
    for k in range(6):
        caixa((0.9, 0.10, 0.42), RINGUE + 0.36, a0 + (k + 0.5) * (a1 - a0) / 6, -0.76, M["teal"] if k % 2 else M["laranja"], g, bevel=0.02)
    for k in range(4):
        b0 = a0 + k * (a1 - a0) / 4
        volta([(RINGUE + 0.36, RELVA), (21.4, RELVA), (24.0, RELVA)], b0, b0 + (a1 - a0) / 4, M["relva2" if k % 2 else "relva"], g, 4)
    volta([(24.0, RELVA), (24.0, RELVA + 0.10), (24.22, RELVA + 0.10), (24.22, RELVA + 0.02)], a0, a1, M["branco"], g)
    for r0, r1, m in ((24.22, 25.20, "pista"), (25.20, 25.28, "linha"), (25.28, 26.6, "pista")):
        volta([(r0, RELVA + 0.02), (r1, RELVA + 0.02)], a0, a1, M[m], g)
    # O muro: em baixo azul, em cima (o painel de luz é do jogo) um friso dourado e o corrimão.
    z = BAIXO["z"]
    volta([(26.6, RELVA), (26.6, RELVA + 0.35)], a0, a1, M["ouro"], g)
    volta([(26.6, RELVA + 0.35), (26.68, z - 0.42)], a0, a1, M["escuro"], g)
    volta([(26.68, z - 0.42), (26.52, z - 0.34), (26.52, z - 0.10), (26.62, z), (BAIXO["r"], z)], a0, a1, M["branco"], g)
    for k in range(5):
        a = a0 + (k + 0.5) * (a1 - a0) / 5
        K.tube([pol(26.8, a, z), pol(26.8, a, z + 0.62)], 0.035, M["aco"], seg=6, group=g)


def bancada(M, c, g, q, corte, nome, frente=0):
    """As filas com as cadeiras: teal de um lado do corredor, laranja do outro."""
    a0, a1 = c - MEIA, c + MEIA
    pts = []
    for f in range(q["filas"]):
        r, z = q["r"] + f * q["piso"], q["z"] + f * q["sobe"]
        pts += [(r, z), (r + q["piso"], z)]
    fim = (q["r"] + q["filas"] * q["piso"], q["z"] + (q["filas"] - 1) * q["sobe"])
    if corte:
        for f in range(q["filas"]):
            r, z = q["r"] + f * q["piso"], q["z"] + f * q["sobe"]
            m = math.asin(corte / r)
            for b0, b1 in ((a0, c - m), (c + m, a1)):
                volta([(r, z - q["sobe"]), (r, z), (r + q["piso"], z)], b0, b1, M["degrau"], g, 3)
    else:
        volta([(q["r"], q["z"] - q["sobe"])] + pts, a0, a1, M["degrau"], g, 10)
    lado = 0.80
    for f in range(q["filas"]):
        r, z = q["r"] + f * q["piso"], q["z"] + f * q["sobe"]
        rs = r + 0.62
        meio = (corte + 0.35 if corte else 0.72) / rs
        for s in (-1, 1):
            ini, ate = meio, MEIA - 0.30 / rs
            n = int((ate - ini) * rs / lado)
            FILAS[nome].append([round(rs, 3), round(z, 3), round(s * ini, 5), round(s * ate, 5), n])
            m = M["teal" if s < 0 else "laranja"]
            for k in range(n):
                a = c + s * (ini + (k + 0.5) * (ate - ini) / n)
                caixa((0.60, 0.46, 0.07), rs - 0.04, a, z + 0.40, m, g, 0.8)
                caixa((0.60, 0.08, 0.50), rs + 0.23, a, z + 0.68, m, g, 0.9)
        if not corte:
            caixa((1.10, q["piso"] * 0.5, q["sobe"] * 0.5), r + 0.02, c, z - q["sobe"] * 0.24, M["creme"], g)
    return fim


def alto(M, c, g):
    """Do passeio para cima: o muro das bandeiras, a bancada de cima, as colunas e a vela da cobertura."""
    a0, a1 = c - MEIA, c + MEIA
    r = BAIXO["r"] + BAIXO["filas"]
    z = BAIXO["z"] + (BAIXO["filas"] - 1) * BAIXO["sobe"]
    q = CIMA
    volta([(r, z), (r + 1.4, z)], a0, a1, M["creme"], g)
    volta([(r + 1.4, z), (r + 1.4, z + 2.5)], a0, a1, M["branco"], g)
    volta([(r + 1.4, z + 2.5), (r + 1.0, z + 2.7)], a0, a1, M["ouro"], g)
    volta([(r + 1.0, z + 2.7), (r + 1.0, q["z"] + 0.62)], a0, a1, M["escuro"], g)          # aqui fica a segunda fita de luz
    volta([(r + 1.0, q["z"] + 0.62), (r + 1.12, q["z"] + 0.74), (q["r"] - 0.1, q["z"] + 0.74), (q["r"] - 0.1, q["z"] - 0.2)], a0, a1, M["branco"], g)
    for k in range(4):
        a = a0 + (k + 0.5) * (a1 - a0) / 4
        caixa((0.34, 0.30, 2.5), r + 1.32, a, z + 1.25, M["creme"], g, bevel=0.03)
        m = M["teal" if k % 2 else "laranja"]
        b = a + (a1 - a0) / 8
        if b < a1 - 0.02:
            pano(M, g, m, b, r + 1.24, z + 2.42, 1.5, 1.9)
    fim = (q["r"] + q["filas"] * q["piso"], q["z"] + (q["filas"] - 1) * q["sobe"])
    volta([(fim[0], fim[1]), (fim[0] + 0.6, fim[1]), (fim[0] + 0.6, fim[1] + 1.3), (fim[0] + 0.9, fim[1] + 1.3)], a0, a1, M["branco"], g)
    # A vela: uma concha branca que sobe para dentro, com nervuras e lâmpadas na ponta.
    meia = math.radians(12.2)
    nu, nv = 12, 7

    def ponto(u, v):
        w = 1.0 - 0.16 * v * v
        a = c + (u * 2 - 1) * meia * w
        arco = 1.0 - (u * 2 - 1) ** 2
        rr = 46.6 - 7.0 * v
        zz = 14.6 + 5.2 * v ** 0.85 + 0.9 * arco * (0.35 + 0.65 * v)
        return pol(rr, a, zz)

    def casca(d, vira, m):
        vs = [ponto(i / nu, j / nv) + Vector((0, 0, d)) for i in range(nu + 1) for j in range(nv + 1)]
        fs = []
        for i in range(nu):
            for j in range(nv):
                f = (i * (nv + 1) + j, (i + 1) * (nv + 1) + j, (i + 1) * (nv + 1) + j + 1, i * (nv + 1) + j + 1)
                fs.append(f if vira else f[::-1])
        solta(vs, fs, m, g, 0.8, smooth=60)

    casca(0.0, True, M["vela"])              # por baixo, que é o que se vê
    casca(0.12, False, M["vela"])
    for u in (0.0, 0.25, 0.5, 0.75, 1.0):
        K.tube([ponto(u, j / 5) - Vector((0, 0, 0.06)) for j in range(6)], 0.10 if u in (0.0, 1.0) else 0.06, M["aco"], seg=6, steps=2, group=g, pri=0.8)
    K.tube([ponto(k / 10, 1.0) - Vector((0, 0, 0.02)) for k in range(11)], 0.13, M["ouro"], seg=6, steps=2, group=g, pri=0.8)
    for k in range(1, 8):
        p = ponto(k / 8, 0.95) - Vector((0, 0, 0.16))
        K.box((0.34, 0.34, 0.10), p, M["lampada"], bevel=0.0, group=g)
    for s in (-1, 1):
        a = c + s * math.radians(10.5)
        K.tube([pol(45.2, a, fim[1] + 1.3), pol(45.9, a, 15.6)], 0.16, M["branco"], seg=8, group=g)
    # O mastro dos projetores, no intervalo entre duas velas.
    a = c - MEIA
    K.tube([pol(45.4, a, 13.0), pol(45.0, a, 19.0), pol(43.6, a, 23.6)], 0.20, M["branco"], seg=8, steps=4, group=g, r_end=0.12)
    at = Matrix.Translation(pol(43.3, a, 24.4)) @ Matrix.Rotation(-a, 4, "Z") @ Matrix.Rotation(math.radians(28), 4, "X")
    K.box((3.0, 0.22, 2.0), (0, 0, 0), M["azul"], bevel=0.05, seg=1, group=g, at=at)
    for i in range(4):
        for j in range(3):
            K.box((0.56, 0.10, 0.48), (-1.08 + i * 0.72, -0.15, -0.62 + j * 0.62), M["lampada"], bevel=0.0, group=g, at=at)


def pano(M, g, m, a, r, z, w, h):
    """Uma bandeira pendurada, com a estrela da Taça; abana um pouco."""
    at = Matrix.Translation(pol(r, a, z)) @ Matrix.Rotation(-a, 4, "Z")
    vs, fs = [], []
    nu, nv = 4, 5
    for i in range(nu + 1):
        for j in range(nv + 1):
            u, v = i / nu, j / nv
            bico = 0.28 * (1 - abs(u * 2 - 1)) * v
            vs.append(at @ Vector(((u - 0.5) * w, -0.05 - 0.05 * math.sin(u * 5 + v * 3), -v * h - bico)))
    for i in range(nu):
        for j in range(nv):
            fs.append((i * (nv + 1) + j, i * (nv + 1) + j + 1, (i + 1) * (nv + 1) + j + 1, (i + 1) * (nv + 1) + j))
    solta(vs, fs, m, g, 1.2, 0.55, 60)
    K.tube([at @ Vector((-w / 2 - 0.08, -0.05, 0.02)), at @ Vector((w / 2 + 0.08, -0.05, 0.02))], 0.045, M["ouro"], seg=6, group=g)
    estrela = [(math.sin(k * PI / 6) * (0.40 if k % 2 == 0 else 0.20), math.cos(k * PI / 6) * (0.40 if k % 2 == 0 else 0.20)) for k in range(12)]
    vs = [at @ Vector((x, -0.13, -h * 0.46 + y)) for x, y in estrela]
    solta(vs, [tuple(range(12))], M["linha"], g, 1.2, 0.55, None)


def taca(M, at, s, g):
    """A Taça de Voltara, em ouro."""
    K.lathe([(0, 0), (0.62, 0), (0.64, 0.10), (0.44, 0.20), (0.20, 0.34), (0.13, 0.62), (0.20, 0.86), (0.13, 0.96), (0.30, 1.06), (0.62, 1.34), (0.80, 1.80), (0.86, 2.34), (0.80, 2.36), (0.72, 1.84), (0.50, 1.44), (0, 1.30)], (0, 0, 0), M["ouro"], seg=20, group=g, pri=1.6, at=at @ Matrix.Scale(s, 4))
    for d in (-1, 1):
        pts = [Vector((d * x, 0, z)) * s for x, z in ((0.74, 1.56), (1.16, 1.62), (1.30, 1.98), (1.10, 2.26), (0.84, 2.20))]
        K.tube(pts, 0.075 * s, M["ouro"], seg=7, steps=4, group=g, pri=1.4, at=at)
    raio = [(0.10, 0.62), (-0.26, -0.02), (-0.02, 0.0), (-0.12, -0.58), (0.28, 0.12), (0.03, 0.10)]
    K.prism([(x * 0.62, y * 0.62) for x, y in raio], 0.10, (0, -0.80 * s, 1.86 * s), M["linha"], rot=(PI / 2 - 0.16, 0, 0), bevel=0.0, group=g, pri=1.4, at=at @ Matrix.Scale(1.0, 4))


def porta(M, c, g):
    """A entrada da equipa: a ponte até ao ringue, o túnel e, por cima, a Taça."""
    at = Matrix.Rotation(-c, 4, "Z")
    # A ponte, com o tapete da cor da equipa e dois fios de luz.
    K.box((4.8, 8.3, 0.30), (0, 22.85, -0.17), M["branco"], bevel=0.04, seg=1, group=g, at=at, pri=1.2)
    K.box((3.2, 8.3, 0.02), (0, 22.85, 0.0), M["tapete"], bevel=0.0, group=g, at=at, pri=1.4)
    for s in (-1, 1):
        K.box((0.10, 8.3, 0.04), (s * 1.86, 22.85, 0.0), M["equipa"], bevel=0.0, group=g, at=at)
        K.box((0.16, 8.1, 0.22), (s * 2.32, 22.9, 0.08), M["ouro"], bevel=0.03, seg=1, group=g, at=at)
        for y in (20.6, 23.0, 25.4):
            K.box((0.34, 0.34, 1.0), (s * 2.2, y, -0.72), M["branco"], bevel=0.03, seg=1, group=g, at=at)
    # O túnel.
    fundo = 35.6
    for s in (-1, 1):
        K.box((0.5, fundo - 27.0, 4.4), (s * 2.95, (27.0 + fundo) / 2, 2.2), M["azul"], bevel=0.0, group=g, at=at)
        K.box((0.10, fundo - 27.4, 0.10), (s * 2.66, (27.4 + fundo) / 2, 2.9), M["equipa"], bevel=0.0, group=g, at=at)
    K.box((5.4, fundo - 27.0, 0.02), (0, (27.0 + fundo) / 2, 0.0), M["tapete"], bevel=0.0, group=g, at=at)
    K.box((5.6, fundo - 26.8, 0.3), (0, (26.8 + fundo) / 2, 4.15), M["escuro"], bevel=0.0, group=g, at=at)
    K.box((5.6, 0.3, 4.4), (0, fundo, 2.1), M["escuro"], bevel=0.0, group=g, at=at)
    K.box((3.0, 0.1, 2.6), (0, fundo - 0.2, 1.4), M["equipa"], bevel=0.0, group=g, at=at)
    # O pórtico: dois pilares, a verga, o néon e o friso.
    for s in (-1, 1):
        K.box((1.10, 1.3, 5.0), (s * 3.35, 26.75, 2.0), M["branco"], bevel=0.10, seg=2, group=g, at=at, pri=1.4)
        K.box((0.16, 0.06, 3.9), (s * 3.35, 26.07, 1.95), M["equipa"], bevel=0.0, group=g, at=at, pri=1.4)
        K.box((1.34, 1.5, 0.30), (s * 3.35, 26.75, 4.6), M["ouro"], bevel=0.05, seg=1, group=g, at=at, pri=1.4)
        K.box((1.34, 1.5, 0.30), (s * 3.35, 26.75, 0.02), M["ouro"], bevel=0.05, seg=1, group=g, at=at, pri=1.4)
        K.ball(0.52, (s * 3.35, 26.75, 5.22), M["ouro"], group=g, at=at, seg=14, pri=1.4)
    K.box((7.9, 1.0, 0.95), (0, 26.75, 4.72), M["azul"], bevel=0.06, seg=1, group=g, at=at, pri=1.4)
    K.box((5.2, 0.06, 0.12), (0, 26.2, 4.32), M["equipa"], bevel=0.0, group=g, at=at, pri=1.4)
    K.box((5.2, 0.06, 0.12), (0, 26.2, 5.10), M["equipa"], bevel=0.0, group=g, at=at, pri=1.4)
    estrela = [(math.sin(k * PI / 6) * (0.44 if k % 2 == 0 else 0.22), math.cos(k * PI / 6) * (0.44 if k % 2 == 0 else 0.22)) for k in range(12)]
    for x in (-1.7, 0, 1.7):
        K.prism(estrela, 0.10, (x, 26.2, 4.71), M["ouro"], rot=(PI / 2, 0, 0), bevel=0.0, group=g, at=at, pri=1.4)
    # O terraço por cima, com a Taça e as bandeiras.
    K.box((8.7, 9.0, 0.3), (0, 31.6, 4.35), M["creme"], bevel=0.0, group=g, at=at)
    for s in (-1, 1):
        K.box((0.3, 9.0, 5.6), (s * 4.25, 31.7, 2.4), M["branco"], bevel=0.0, group=g, at=at)
    K.cyl(1.5, 0.5, (0, 29.4, 4.75), M["branco"], seg=20, group=g, at=at, pri=1.3)
    K.cyl(1.1, 0.7, (0, 29.4, 5.3), M["azul"], seg=20, group=g, at=at, pri=1.3)
    taca(M, at @ Matrix.Translation((0, 29.4, 5.65)), 1.35, g)
    for s in (-1, 1):
        for d in (0, 1):
            x, y = s * (2.7 + d * 0.9), 29.0 + d * 2.6
            K.tube([Vector((x, y, 4.5)), Vector((x, y, 9.4))], 0.06, M["ouro"], seg=6, group=g, at=at)
            vs, fs = [], []
            for i in range(6):
                for j in range(4):
                    u, v = i / 5, j / 3
                    vs.append(at @ Vector((x + s * (0.08 + u * 1.5), y - 0.12 * math.sin(u * 5.0), 9.3 - v * 1.5 - u * 0.25)))
            for i in range(5):
                for j in range(3):
                    f = (i * 4 + j, i * 4 + j + 1, (i + 1) * 4 + j + 1, (i + 1) * 4 + j)
                    fs.append(f if s > 0 else f[::-1])
            solta(vs, fs, M["tapete"], g, 1.3, 0.9, 60)
    # O que sobra do muro da frente fica atrás dos pilares; por cima do muro, nos lados, a bancada acaba num murete.


def ecra(M, c, g):
    """A moldura do ecrã gigante, por cima do passeio (a imagem é do jogo)."""
    at = Matrix.Rotation(-c, 4, "Z") @ Matrix.Translation((0, 36.9, 12.2)) @ Matrix.Rotation(math.radians(9), 4, "X")
    w, h = 14.0, 7.0
    K.box((w + 0.9, 0.5, h + 0.9), (0, 0.34, 0), M["azul"], bevel=0.14, seg=2, group=g, at=at, pri=1.2)
    for s in (-1, 1):
        K.box((w + 1.1, 0.36, 0.26), (0, 0.0, s * (h / 2 + 0.24)), M["ouro"], bevel=0.05, seg=1, group=g, at=at, pri=1.2)
        K.box((0.26, 0.36, h + 0.5), (s * (w / 2 + 0.24), 0.0, 0), M["ouro"], bevel=0.05, seg=1, group=g, at=at, pri=1.2)
    K.box((w, 0.06, h), (0, 0.10, 0), M["escuro"], bevel=0.0, group=g, at=at, pri=0.4)
    for s in (-1, 1):
        K.tube([at @ Vector((s * 4.6, 0.7, -h / 2)), pol(37.8, c + s * 0.12, 6.4)], 0.22, M["aco"], seg=8, group=g)
        K.tube([at @ Vector((s * 4.6, 0.7, h / 2)), pol(45.0, c + s * 0.10, 14.4)], 0.12, M["aco"], seg=6, group=g)
    return at


def monta(M):
    c0, c1 = 0.0, math.radians(30.0)
    for c, g in ((c0, "porta"), (c1, "setor")):
        ringue(M, c, g)
        bancada(M, c, g, BAIXO, PORTA if g == "porta" else 0.0, g)
        n = len(FILAS[g])
        bancada(M, c, g, CIMA, 0.0, g)
        del n
        alto(M, c, g)
    porta(M, c0, "porta")
    # O muro da frente não passa pela porta: tira-se o que lá está.
    for p in [p for p in K.PARTS if p[1] == "porta"]:
        me = p[0].data
        if me.materials and me.materials[0].name in ("escuro", "branco", "ouro") and all(abs(math.hypot(v.co.x, v.co.y) - 26.7) < 0.62 for v in me.vertices) and len(me.vertices) > 14 and max(abs(v.co.x) for v in me.vertices) > 5:
            bm = bmesh.new()
            bm.from_mesh(me)
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if abs(f.calc_center_median().x) < 3.0], context="FACES")
            bm.to_mesh(me)
            bm.free()


def luzes():
    K.sky("#cfe6ff", "#fff0da", 1.0)
    K.sun((0.12, -0.16, 1.0), "#fff2dc", 2.7, 0.35)
    # O chão do ringue também devolve luz (não se exporta).
    me = bpy.data.meshes.new("chao")
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, radius=RINGUE, segments=96)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("chao", me)
    me.materials.append(K.mat("chao_ringue", "#e9dcc0", "#e9dcc0", rough=0.8))
    bpy.context.scene.collection.objects.link(o)


def roda_copias(quais, onde):
    """Cópias soltas das fatias, só para fazerem sombra e devolverem luz umas às outras."""
    for g, lista in onde.items():
        fonte = [p[0] for p in quais if p[1] == g]
        bm = bmesh.new()
        mats = []
        for ob in fonte:
            me = ob.data
            base = len(bm.faces)
            bm.from_mesh(me)
            m = me.materials[0]
            if m not in mats:
                mats.append(m)
            bm.faces.ensure_lookup_table()
            for f in bm.faces[base:]:
                f.material_index = mats.index(m)
        me = bpy.data.meshes.new("copia_" + g)
        bm.to_mesh(me)
        bm.free()
        for m in mats:
            me.materials.append(m)
        for a in lista:
            o = bpy.data.objects.new("copia", me)
            o.rotation_euler = (0, 0, -math.radians(a))
            bpy.context.scene.collection.objects.link(o)


def tudo():
    K.reset()
    M = materiais()
    monta(M)
    sitio = ecra(M, math.radians(90.0), "ecra")
    roda_copias(list(K.PARTS), {"setor": [30.0 * k for k in (1, 2, 3, 4, 6, 7, 8, 9, 10)], "porta": [180.0]})
    luzes()
    return M, sitio


def ver(pasta, samples):
    tudo()
    sc = bpy.context.scene
    c = bpy.data.cameras.new("cam")
    c.angle = math.radians(84)
    c.clip_end = 300
    o = bpy.data.objects.new("cam", c)
    sc.collection.objects.link(o)
    sc.camera = o
    sc.render.resolution_x, sc.render.resolution_y = 960, 432
    for nome, eye, to in (("norte", (1.5, -14, 2.6), (0, 4, 1.4)), ("leste", (-15, -9, 3.0), (10, 6, 3.0)), ("fora", (6, -21.5, 3.2), (0, 6, 1.0)), ("cima", (0, -62, 46), (0, 0, 2))):
        o.location = eye
        o.rotation_euler = (Vector(eye) - Vector(to)).to_track_quat("Z", "Y").to_euler()
        K.prova(Path(pasta) / ("estadio_%s.png" % nome), samples)


def jogo(samples, side):
    _M, sitio = tudo()
    sc = bpy.context.scene
    c = bpy.data.cameras.new("cam")
    o = bpy.data.objects.new("cam", c)
    sc.collection.objects.link(o)
    o.location = (0, 0, 2.5)
    sc.camera = o
    olhos = [Vector((0, 0, 2.5))]
    for r in (0.0, 9.0, 17.0, 22.4):
        for k in range(1 if r == 0 else 8):
            for z in (0.8, 4.0, 11.0):
                a = TAU * k / 8
                olhos.append(Vector((r * math.sin(a), r * math.cos(a), z)))
    q = [sitio @ Vector(v) for v in ((-7, 0.04, 3.5), (7, 0.04, 3.5), (7, 0.04, -3.5), (-7, 0.04, -3.5))]
    extra = {"filas": FILAS, "ecra": [[round(v.x, 3), round(v.z, 3), round(-v.y, 3)] for v in q], "led": [[26.55, RELVA + 0.38, BAIXO["z"] - 0.44], [BAIXO["r"] + BAIXO["filas"] + 0.96, BAIXO["z"] + (BAIXO["filas"] - 1) * BAIXO["sobe"] + 2.72, CIMA["z"] + 0.60]]}
    K.bake("estadio", 1.0, samples, side, extra, olhos, 27.0, OUT)


def publico():
    """Três robôs de bancada, de poucas faces: nas cores, R = claro ou escuro, G = braço (levanta-se), B = 0 corpo, 0.5 cabeça, 1 olhos."""
    K.reset()
    sc = bpy.context.scene
    feitos = []
    for nome, cabeca in (("fa_a", "caixa"), ("fa_b", "bola"), ("fa_c", "tv")):
        cantos, cores = [], []

        def junta(bm, tipo, braco, claro):
            bmesh.ops.triangulate(bm, faces=bm.faces)
            bm.normal_update()
            for f in bm.faces:
                for v in f.verts:
                    z = v.co.z
                    tom = claro * (0.72 + 0.28 * max(0.0, min(1.0, z / 1.1))) * (0.86 + 0.14 * f.normal.z)
                    cantos.append(tuple(v.co))
                    cores.append((tom, braco * max(0.0, min(1.0, (0.80 - z) / 0.42)), tipo))
            bm.free()

        def cone(r0, r1, h, at, seg, tipo, claro=1.0, escala=(1, 1, 1)):
            bm = bmesh.new()
            bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r0, radius2=r1, depth=h, matrix=Matrix.Translation(at) @ Matrix.Diagonal((*escala, 1)))
            junta(bm, tipo, 0.0, claro)

        def cubo(size, at, tipo, braco=0.0, claro=1.0):
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(at) @ Matrix.Diagonal((*size, 1)))
            junta(bm, tipo, braco, claro)

        cone(0.20, 0.27, 0.52, (0, 0, 0.56), 6, 0.0, escala=(1.0, 0.8, 1.0))
        if cabeca == "caixa":
            cubo((0.42, 0.34, 0.32), (0, 0, 1.02), 0.5)
            cubo((0.32, 0.02, 0.12), (0, -0.18, 1.03), 1.0)
        elif cabeca == "bola":
            cone(0.22, 0.13, 0.30, (0, 0, 1.01), 7, 0.5)
            cubo((0.26, 0.02, 0.09), (0, -0.205, 0.99), 1.0)
            cubo((0.03, 0.03, 0.18), (0.0, 0, 1.24), 0.0)
        else:
            cubo((0.52, 0.28, 0.34), (0, 0, 1.03), 0.0, claro=0.92)
            cubo((0.42, 0.02, 0.22), (0, -0.15, 1.03), 1.0)
        for s in (-1, 1):
            cubo((0.10, 0.11, 0.42), (s * 0.31, -0.02, 0.60), 0.0, 1.0, 0.9)
        n = len(cantos) // 3
        me = bpy.data.meshes.new(nome)
        me.from_pydata(cantos, [], [(3 * k, 3 * k + 1, 3 * k + 2) for k in range(n)])
        col = me.color_attributes.new("Cor", "BYTE_COLOR", "CORNER")
        idx = np.empty(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", idx)
        # Vai como está (sem a curva do sRGB): são números, não cores.
        col.data.foreach_set("color", np.concatenate([np.array(cores, np.float32)[idx], np.ones((len(idx), 1), np.float32)], 1).ravel())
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
    bpy.ops.export_scene.gltf(filepath=str(OUT / "publico.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_normals=True,
                              export_materials="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_animations=False)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["ver", "."]
    OUT.mkdir(parents=True, exist_ok=True)
    if args[0] == "ver":
        ver(args[1], int(args[2]) if len(args) > 2 else 16)
    elif args[0] == "jogo":
        jogo(int(args[1]) if len(args) > 1 else 48, int(args[2]) if len(args) > 2 else 2048)
    elif args[0] == "publico":
        publico()


main()
