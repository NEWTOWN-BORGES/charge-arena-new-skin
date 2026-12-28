"""A sala de treino da LUTA: o pavilhão dos ensaios, onde o boneco leva pancada. Oito paredes à volta de um tapete redondo, com a
luz do dia a entrar pelo óculo do telhado e pelas janelas.

    python3 tools/blender/sala_treino.py -- ver <pasta> [amostras] [vistas]      provas
    python3 tools/blender/sala_treino.py -- jogo [amostras] [lado]               art/fight/treino.glb, .jpg e .json

Norte: o ecrã das contas e a parede das medidas. Sul: o portão, com outro ecrã por cima. Leste e oeste: janelas para a cidade e os sacos.
Nos cantos: a oficina dos bonecos, o banco onde esperam a vez, os pesos e as armas de treino. O chão é do jogo (tools/fight/
chao_treino.py). Em metros; y = norte, z = cima. No jogo é (x, z, -y).
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import cenario_kit as K  # noqa: E402
import arena_base as A  # noqa: E402

PI, TAU = math.pi, math.tau
OUT = K.ROOT / "art" / "fight"
R = random.Random(12)
RINGUE = 9.2                     # até onde se luta
AP = 14.6                        # do meio a cada parede
MEIA = AP * math.tan(PI / 8)     # meia largura de uma parede
ALTO = 7.6                       # a altura das paredes
OCULO = 7.2                      # o raio do óculo
CUME = 10.2                      # e a sua altura
SOL = (0.42, -0.36, 0.83)
ECRA = (4.3, 3.35, 6.35)         # meia largura do ecrã, de baixo a cima


class Mats:
    pass


def materiais():
    M = Mats()
    M.cal = K.mat("cal", "#f4eee2", "#e9e0cf", rough=0.85, noise=1.2, tint=0.05, bump=0.05)
    M.almofada = K.mat("almofada", "#2fb5ad", "#249f9b", rough=0.55, noise=2.5, tint=0.08, grime=0.15)
    M.almofada2 = K.mat("almofada2", "#4a8be0", "#3d79cb", rough=0.55, noise=2.5, tint=0.08, grime=0.15)
    M.creme = K.mat("creme", "#fbf3e2", "#f1e5cd", rough=0.6, noise=2.0, tint=0.05, grime=0.15)
    M.marinho = K.tinta("marinho", "#2b4474", "#223a66", grime=0.25, edge=0.35)
    M.laranja = K.tinta("laranja", "#ff8a2c", "#ee7419", grime=0.2, edge=0.3)
    M.amarelo = K.mat("amarelo", "#ffc42a", "#f3b01c", rough=0.42, noise=3.0, tint=0.05)
    M.preto = K.mat("preto", "#2a2d36", "#22252d", rough=0.55, noise=4.0, tint=0.06)
    M.branco = K.mat("branco", "#fbf8f0", "#f1ece0", rough=0.6, noise=2.0, tint=0.04)
    M.vermelho = K.tinta("vermelho", "#e2452f", "#c63723", grime=0.2, edge=0.35)
    M.aco = K.aco("aco", "#b3bcc6", rough=0.34, metal=0.75, grime=0.25)
    M.ferro = K.ferro("ferro", "#474c57")
    M.pinho = K.madeira("pinho", "#e3bd86", "#cb9b60", grain="x", tint=0.12, grime=0.25)
    M.pinhoz = K.madeira("pinho_z", "#e3bd86", "#cb9b60", grain="z", tint=0.12, grime=0.25)
    M.nogal = K.madeira("nogueira", "#a5693c", "#7c4a27", grain="z", tint=0.14, grime=0.3)
    M.teto = [A.ladrilho("teto%d" % k, "#f1d8ae", "#e2bf8a", "#bd925f", 3.4, 0.34, 0.022, k * PI / 4 - PI / 2, 0.37, 0.75, veio=0.16) for k in range(8)]
    M.corda = K.mat("corda", "#dcc394", "#b49762", rough=0.9, noise=22, bump=0.4, bump_scale=70)
    M.couro = K.mat("couro", "#c8452e", "#a83623", rough=0.5, noise=5.0, tint=0.10, grime=0.25)
    M.couro2 = K.mat("couro2", "#2f6fb4", "#275f9d", rough=0.5, noise=5.0, tint=0.10, grime=0.25)
    M.luz = K.mat("luz_branca", "#fff2d6", "#ffe9c0", emit=2.6, tint=0.0)
    M.fio = K.mat("fio_luz", "#46e0ff", "#46e0ff", emit=1.7, tint=0.0)
    M.sinal = K.mat("sinal", "#ff9a2a", "#ff8a1c", emit=1.6, tint=0.0)
    M.folha = K.mat("folha", "#5fae4c", "#357a36", rough=0.7, noise=2.0, tint=0.18)
    M.barro = K.mat("barro", "#d9774a", "#bb5f36", rough=0.8, noise=3.0)
    M.terra = K.mat("terra", "#6a4a33", "#523825", rough=0.95, noise=6.0)
    M.predio = [K.mat("predio%d" % k, c, d, rough=0.8, noise=0.6, tint=0.05) for k, (c, d) in enumerate((("#f2dcc0", "#e6caa6"), ("#cfe0ea", "#b9cfdd"), ("#f0c9a8", "#e3b48e"), ("#dfe7d8", "#cbd8c1")))]
    M.vidro = K.mat("vidraca", "#5f8fb8", "#4a7aa6", rough=0.25, noise=0.8, tint=0.10)
    M.tapete = K.mat("tapete", "#d6e2e6", "#cbd9df", rough=0.8, noise=0.8, tint=0.0)
    M.soalho = K.mat("soalho", "#e4c594", "#d8b47e", rough=0.5, noise=0.8, tint=0.0)
    return M


def parede(k):
    """O referencial de uma parede (0 = norte, 2 = leste…): x para a direita de quem a olha do meio, y para fora, z para cima."""
    a = k * PI / 4
    return Matrix.Translation((AP * math.sin(a), AP * math.cos(a), 0)) @ Matrix.Rotation(-a, 4, "Z")


def em(m, x=0.0, y=0.0, z=0.0, gira=0.0):
    return m @ K.place((x, y, z), (0, 0, gira))


# ------------------------------------------------------------------------------------------------
# As marcas dos ensaios e os bonecos à espera
# ------------------------------------------------------------------------------------------------
def quarto(r, a0, n=5):
    return [(0.0, 0.0)] + [(r * math.cos(a0 + PI / 2 * i / n), r * math.sin(a0 + PI / 2 * i / n)) for i in range(n + 1)]


def marca(at, r, M, g="fixo", pri=1.2):
    """O disco dos ensaios, em quartos (`at`: Z para fora). Os pequenos vão sem aro."""
    perto = r > 0.2
    K.lathe([(r, 0.0), (r, 0.020), (0.0, 0.020)], (0, 0, 0), M.branco, 28 if perto else 12, group=g, pri=pri, at=at)
    for k in (0, 1):
        K.prism(quarto(r * 0.995, k * PI, 7 if perto else 3), 0.010, (0, 0, 0.022), M.preto, bevel=0, group=g, pri=pri, at=at)
    if perto:
        K.torus(r, 0.014, (0, 0, 0.014), M.aco, seg=28, side=5, group=g, pri=pri, at=at)


def riscas(at, w, h, M, n, g="fixo", pri=1.0):
    """Uma faixa de perigo (`at`: x ao longo, z para cima, virada para -y)."""
    K.box((w, 0.030, h), (0, 0, 0), M.amarelo, bevel=0, at=at, group=g, pri=pri)
    p = w / n
    for k in range(n):
        x = -w / 2 + p * (k + 0.5)
        q = p * 0.25
        s = min(h * 0.5, p * 0.25)
        K.prism([(x - q - s, -h / 2), (x + q - s, -h / 2), (x + q + s, h / 2), (x - q + s, h / 2)], 0.008, (0, -0.018, 0), M.preto, rot=(PI / 2, 0, 0), bevel=0, at=at, group=g, pri=pri)


def boneco(at, M, pose="sentado", g="fixo", cabeca=True):
    """Um boneco de treino como o da luta, visto de longe; a frente é -y."""
    def bola(r, p, m, e=(1, 1, 1), seg=10):
        K.ball(r, p, m, scale=e, seg=seg, group=g, pri=1.3, at=at)

    def membro(a, b, r0, r1, m):
        K.tube([a, b], r0, m, seg=8, steps=1, r_end=r1, caps=False, group=g, pri=1.2, at=at)

    def disco(p, lado, r):
        marca(at @ K.place(p, (0, lado * PI / 2, 0)), r, M, g)
    deitado = pose == "deitado"
    base = 0.56 if not deitado else 0.0
    if deitado:                                          # deitado de costas: roda-se tudo à volta do banco
        at = at @ K.place((0, 0, 0.16), (-PI / 2, 0, 0)) @ K.place((0, 0, -0.9))
        base = 0.86
    z = base
    K.box((0.27, 0.20, 0.17), (0, 0, z), M.amarelo, bevel=0.05, seg=2, group=g, pri=1.2, at=at)
    K.cyl(0.085, 0.12, (0, 0, z + 0.13), M.ferro, seg=10, group=g, at=at)
    for k in range(3):
        K.torus(0.092, 0.013, (0, 0, z + 0.095 + 0.036 * k), M.aco, seg=10, side=4, group=g, at=at)
    K.lathe([(0.0, 0.0), (0.12, 0.0), (0.165, 0.10), (0.185, 0.24), (0.165, 0.34), (0.09, 0.40), (0.0, 0.41)], (0, 0, z + 0.18), M.amarelo, 14, scale=(1.0, 0.78, 1.0), group=g, pri=1.3, at=at)
    alvo = at @ K.place((0, -0.142, z + 0.41), (PI / 2, 0, 0))
    for r, m, h in ((0.095, M.branco, 0.012), (0.070, M.vermelho, 0.018), (0.045, M.branco, 0.024), (0.022, M.vermelho, 0.030)):
        K.lathe([(r, 0.0), (r, h), (0.0, h)], (0, 0, 0), m, 14, group=g, pri=1.3, at=alvo)
    K.cyl(0.05, 0.13, (0, 0, z + 0.63), M.preto, seg=9, group=g, at=at)
    c = Vector((0, 0, z + 0.80)) if cabeca else Vector((0.0, -0.36, z + 0.20))
    bola(0.125, c, M.amarelo, (0.96, 0.98, 1.12), 14)
    bola(0.118, c + Vector((0, -0.020, -0.004)), M.preto, (0.90, 1.0, 0.44), 12)
    for s in (-1, 1):
        K.box((0.018, 0.012, 0.034), c + Vector((s * 0.036, -0.135, 0.0)), M.fio, bevel=0.004, seg=1, group=g, pri=1.4, at=at)
        disco(c + Vector((s * 0.116, 0.004, 0)), s, 0.042)
        om = Vector((s * 0.235, 0, z + 0.50))
        bola(0.088, om, M.amarelo)
        disco(om + Vector((s * 0.080, 0, 0)), s, 0.040)
        if pose == "sentado":
            co, ma = Vector((s * 0.275, -0.05, z + 0.24)), Vector((s * 0.150, -0.30, z + 0.13))
            jo, pe = Vector((s * 0.125, -0.42, z + 0.01)), Vector((s * 0.130, -0.44, 0.10))
        else:
            co, ma = Vector((s * 0.285, 0, z + 0.24)), Vector((s * 0.290, -0.02, z - 0.02))
            jo, pe = Vector((s * 0.110, 0, z - 0.42)), Vector((s * 0.115, 0, z - 0.80))
        membro(om, co, 0.050, 0.044, M.amarelo)
        bola(0.050, co, M.preto, seg=9)
        membro(co, ma, 0.046, 0.036, M.amarelo)
        bola(0.050, ma, M.preto, (0.9, 1.2, 0.8), 9)
        membro(Vector((s * 0.105, 0, z - 0.02)), jo, 0.076, 0.058, M.amarelo)
        bola(0.062, jo, M.preto, seg=10)
        disco(jo + Vector((s * 0.056, 0, 0)), s, 0.034)
        membro(jo, pe, 0.058, 0.044, M.amarelo)
        K.box((0.095, 0.24, 0.085), pe + Vector((0, -0.045, -0.055)), M.preto, bevel=0.024, seg=1, group=g, pri=1.1, at=at)


# ------------------------------------------------------------------------------------------------
# As paredes
# ------------------------------------------------------------------------------------------------
def muro(m, M, z0, z1, vaos=()):
    """A parede de cal, com buracos: `vaos` = [(x0, x1, z0, z1)], sem se sobreporem ao comprido."""
    x = -MEIA
    fundo = 0.30
    for a, b, lo, hi in sorted(vaos):
        if a - x > 0.01:
            K.box((a - x, fundo, z1 - z0), ((x + a) / 2, fundo / 2, (z0 + z1) / 2), M.cal, bevel=0, at=m, pri=0.8)
        for u, v in ((z0, lo), (hi, z1)):
            if v - u > 0.01:
                K.box((b - a, fundo, v - u), ((a + b) / 2, fundo / 2, (u + v) / 2), M.cal, bevel=0, at=m, pri=0.8)
        x = b
    if MEIA - x > 0.01:
        K.box((MEIA - x, fundo, z1 - z0), ((x + MEIA) / 2, fundo / 2, (z0 + z1) / 2), M.cal, bevel=0, at=m, pri=0.8)


def almofadas(m, M, x0=-5.65, x1=5.65, n=10, cor=None):
    """As almofadas da parede: as de baixo, altas, na cor dela; as de cima, claras."""
    p = (x1 - x0) / n
    for k in range(n):
        x = x0 + p * (k + 0.5)
        for a, b, c in ((0.30, 1.62, cor or M.almofada), (1.62, 2.30, M.creme)):
            K.box((p - 0.035, 0.15, b - a - 0.030), (x, -0.075, (a + b) / 2), c, bevel=0.055, seg=2, at=m, pri=1.0)


def rodape(m, M, x0=-5.75, x1=5.75):
    K.box((x1 - x0, 0.10, 0.26), ((x0 + x1) / 2, -0.05, 0.13), M.marinho, bevel=0.012, seg=1, at=m)
    K.box((x1 - x0, 0.22, 0.09), ((x0 + x1) / 2, -0.10, 2.375), M.pinho, bevel=0.018, seg=1, at=m, pri=1.1)
    K.box((x1 - x0, 0.030, 0.045), ((x0 + x1) / 2, -0.012, 2.52), M.fio, bevel=0, at=m, pri=0.8)


def coluna(k, M):
    """A coluna de aço de cada canto, com a faixa de perigo em baixo."""
    a = (k + 0.5) * PI / 4
    r = AP / math.cos(PI / 8) - 0.30
    m = Matrix.Translation((r * math.sin(a), r * math.cos(a), 0)) @ Matrix.Rotation(-a, 4, "Z")
    for y in (-0.21, 0.21):
        K.box((0.56, 0.06, ALTO + 0.1), (0, y, ALTO / 2), M.marinho, bevel=0.010, seg=1, at=m)
    K.box((0.10, 0.40, ALTO + 0.1), (0, 0, ALTO / 2), M.marinho, bevel=0, at=m)
    K.box((0.80, 0.70, 0.10), (0, 0, 0.05), M.ferro, bevel=0.012, seg=1, at=m)
    riscas(em(m, 0, -0.255, 0.85), 0.58, 1.10, M, 3, pri=1.2)
    for z in (1.75, 3.6, 5.4):
        for x in (-0.18, 0.18):
            K.cyl(0.032, 0.03, (x, -0.255, z), M.aco, rot=(PI / 2, 0, 0), seg=6, bevel=0, at=m)
    K.box((0.12, 0.05, 1.5), (0, -0.262, 5.0), M.fio, bevel=0, at=m, pri=0.8)


def viga(k, M):
    m = parede(k)
    K.box((2 * MEIA + 0.1, 0.46, 0.46), (0, 0.02, ALTO - 0.10), M.marinho, bevel=0.014, seg=1, at=m, pri=0.9)
    K.box((2 * MEIA - 0.2, 0.05, 0.10), (0, -0.23, ALTO - 0.10), M.laranja, bevel=0, at=m, pri=0.9)


def janela(m, M, x0, x1, z0, z1, nx=3, nz=2):
    for x in (x0, x1):
        K.box((0.16, 0.42, z1 - z0 + 0.16), (x, 0.08, (z0 + z1) / 2), M.pinhoz, bevel=0.015, seg=1, at=m, pri=1.1)
    for z in (z0, z1):
        K.box((x1 - x0, 0.42 if z == z1 else 0.56, 0.16), ((x0 + x1) / 2, 0.08 if z == z1 else 0.02, z), M.pinho, bevel=0.015, seg=1, at=m, pri=1.1)
    for k in range(1, nx):
        K.box((0.075, 0.12, z1 - z0), (x0 + (x1 - x0) * k / nx, 0.10, (z0 + z1) / 2), M.pinhoz, bevel=0, at=m)
    for k in range(1, nz):
        K.box((x1 - x0, 0.12, 0.075), ((x0 + x1) / 2, 0.10, z0 + (z1 - z0) * k / nz), M.pinho, bevel=0, at=m)


def ecra(m, M):
    """A moldura do ecrã gigante (a imagem é do jogo) e as colunas de som."""
    w, z0, z1 = ECRA
    K.box((2 * w + 0.5, 0.34, z1 - z0 + 0.5), (0, -0.05, (z0 + z1) / 2), M.preto, bevel=0.05, seg=2, at=m)
    for z in (z0 - 0.13, z1 + 0.13):
        K.box((2 * w + 0.3, 0.05, 0.07), (0, -0.235, z), M.fio, bevel=0, at=m, pri=0.8)
    for s in (-1, 1):
        for x in (-0.6, 0.6):
            K.box((0.10, 0.34, 0.9), (s * 2.7 + x, 0.0, z1 + 0.6), M.marinho, bevel=0, at=m)
        c = em(m, s * (w + 0.92), -0.24, (z0 + z1) / 2)
        K.box((0.86, 0.52, 2.5), (0, 0, 0), M.marinho, bevel=0.05, seg=2, at=c)
        for z, r in ((-0.62, 0.32), (0.22, 0.26), (0.84, 0.13)):
            K.lathe([(r + 0.05, 0.0), (r + 0.05, 0.035), (r, 0.040), (r * 0.82, 0.0), (r * 0.32, -0.05), (0.0, -0.01)], (0, -0.262, z), M.preto, 20, rot=(PI / 2, 0, 0), at=c, pri=1.1)
            K.torus(r + 0.03, 0.016, (0, -0.292, z), M.laranja, rot=(PI / 2, 0, 0), seg=20, side=5, at=c)


def norte(M):
    m = parede(0)
    muro(m, M, 2.2, ALTO)
    # A parede das medidas: o quadriculado onde se vê até onde voa quem leva.
    K.box((11.4, 0.12, 2.0), (0, -0.05, 1.30), M.branco, bevel=0.01, seg=1, at=m)
    for k in range(20):
        x = -5.7 + 0.6 * k
        K.box((0.055 if k % 5 == 0 else 0.022, 0.012, 2.0), (x, -0.115, 1.30), M.preto, bevel=0, at=m)
    for k in range(1, 4):
        K.box((11.4, 0.012, 0.022), (0, -0.115, 0.30 + 0.5 * k), M.preto, bevel=0, at=m)
    for s in (-1, 1):
        marca(em(m, s * 3.9, -0.12, 1.30) @ K.place((0, 0, 0), (PI / 2, 0, 0)), 0.52, M)
    rodape(m, M)
    riscas(em(m, 0, -0.115, 0.36), 11.4, 0.20, M, 26)
    ecra(m, M)


def sul(M):
    m = parede(4)
    muro(m, M, 2.2, ALTO)
    muro(m, M, 0.0, 2.2, [(-2.0, 2.0, 0.0, 2.2)])
    # O portão de enrolar.
    for k in range(9):
        K.box((3.9, 0.07, 0.315), (0, 0.10, 0.17 + 0.33 * k), M.aco, bevel=0.03, seg=1, at=m)
    K.box((4.5, 0.46, 0.44), (0, -0.02, 3.02), M.marinho, bevel=0.03, seg=1, at=m)
    riscas(em(m, 0, -0.262, 3.02), 4.4, 0.26, M, 11, pri=1.2)
    for s in (-1, 1):
        K.box((0.26, 0.34, 2.9), (s * 2.08, -0.02, 1.45), M.laranja, bevel=0.02, seg=1, at=m)
        K.cyl(0.10, 0.06, (s * 1.95, -0.06, 3.27), M.preto, seg=12, at=m)
        K.lathe([(0.085, 0.0), (0.085, 0.10), (0.05, 0.16), (0.0, 0.17)], (s * 1.95, -0.06, 3.30), M.sinal, 12, at=m)
        almofadas(m, M, *((-5.65, -2.35) if s < 0 else (2.35, 5.65)), n=3)
        rodape(m, M, *((-5.75, -2.25) if s < 0 else (2.25, 5.75)))
    ecra(m, M)


def saco(m, x, y, M, n, couro):
    """Um saco de pancada, pendurado do braço da parede: mexe-se no jogo à volta do gancho."""
    p = m @ Vector((x, y, 3.06))
    g = K.pivot("saco%d" % n, p)
    K.box((0.09, 1.30, 0.09), (x, y + 0.52, 3.16), M.marinho, bevel=0.01, seg=1, at=m)
    K.tube([m @ Vector((x, -0.02, 2.62)), m @ Vector((x, y + 0.30, 3.12))], 0.030, M.marinho, seg=6, steps=1)
    at = Matrix.Translation(p) @ m.to_3x3().to_4x4()
    K.torus(0.05, 0.011, (0, 0, -0.03), M.aco, rot=(PI / 2, 0, 0), seg=10, side=5, group=g, at=at)
    for k in range(4):
        a = PI / 4 + k * PI / 2
        K.tube([(0, 0, -0.07), (0.16 * math.cos(a), 0.16 * math.sin(a), -0.42)], 0.011, M.aco, seg=4, steps=1, group=g, at=at)
    K.lathe([(0.0, -1.98), (0.15, -1.97), (0.195, -1.90), (0.205, -1.60), (0.205, -0.62), (0.19, -0.46), (0.15, -0.42), (0.0, -0.42)], (0, 0, 0), couro, 18, group=g, pri=1.3, at=at)
    for z, m2 in ((-0.62, M.preto), (-1.20, M.branco), (-1.78, M.preto)):
        K.lathe([(0.206, z - 0.05), (0.212, z - 0.045), (0.212, z + 0.045), (0.206, z + 0.05)], (0, 0, 0), m2, 18, group=g, pri=1.2, at=at)


def vaso(at, M, s=1.0, n=13):
    K.lathe([(0.0, 0.0), (0.20 * s, 0.0), (0.29 * s, 0.42 * s), (0.32 * s, 0.44 * s), (0.32 * s, 0.52 * s), (0.27 * s, 0.52 * s), (0.25 * s, 0.46 * s), (0.0, 0.46 * s)], (0, 0, 0), M.barro, 14, at=at, pri=1.1)
    K.cyl(0.24 * s, 0.03, (0, 0, 0.47 * s), M.terra, seg=12, bevel=0, at=at)
    for k in range(n):
        a = TAU * k * 0.382
        ln = R.uniform(0.75, 1.25) * s
        w = R.uniform(0.10, 0.15) * s
        sobe = R.uniform(0.5, 1.0)
        b = Vector((0.06 * s * math.cos(a), 0.06 * s * math.sin(a), 0.48 * s))
        d = Vector((math.cos(a), math.sin(a), 0))
        lado = Vector((-d.y, d.x, 0))

        def f(u, v, b=b, d=d, lado=lado, ln=ln, w=w, sobe=sobe):
            larg = w * math.sin(PI * min(0.97, 0.06 + 0.90 * v)) ** 0.7
            return b + d * (ln * 0.62 * v ** 1.2) + Vector((0, 0, ln * (sobe * v - 0.42 * v * v))) + lado * ((u - 0.5) * 2 * larg) + Vector((0, 0, abs(u - 0.5) * 0.07 * s))
        K.sheet(f, 2, 5, M.folha, at=at, pri=1.0, sway=0.25)


def janelas(k, M):
    """Leste e oeste: as janelas para a cidade, os três sacos e uma planta em cada ponta."""
    m = parede(k)
    a, b, z0, z1 = -5.0, 5.0, 3.05, 6.75
    muro(m, M, 0.0, ALTO, [(a, b, z0, z1)])
    janela(m, M, a, b, z0, z1, 5, 2)
    almofadas(m, M)
    rodape(m, M)
    for i, x in enumerate((-3.1, 0.0, 3.1)):
        saco(m, x, -1.06, M, (0 if k == 2 else 3) + i, M.couro if (i + k // 2) % 2 else M.couro2)
    for x in (-5.0, 5.0):
        vaso(em(m, x, -0.62, 0, R.uniform(0, 6)), M, 1.0)


def bandeira(m, M, x, z0, z1, w, cor):
    """Um pano com o raio de Voltara."""
    zm = (z0 + z1) / 2
    K.cyl(0.035, w + 0.3, (x, -0.10, z1 + 0.03), M.aco, rot=(0, PI / 2, 0), seg=8, at=m)
    K.prism([(-w / 2, z1), (-w / 2, z0 + 0.45), (0, z0), (w / 2, z0 + 0.45), (w / 2, z1)], 0.03, (x, -0.08, 0), cor, rot=(PI / 2, 0, 0), bevel=0, at=m, pri=1.0)
    raio = [(0.16, 1.02), (-0.40, 0.30), (-0.05, 0.32), (-0.20, -0.22), (0.42, 0.52), (0.07, 0.50)]
    s = w * 0.80
    K.prism([(-(p - 0.0) * s, zm + (q - 0.32) * s) for p, q in raio], 0.02, (x, -0.105, 0), M.amarelo, rot=(PI / 2, 0, 0), bevel=0, at=m, pri=1.2)


def canto_base(k, M, cor):
    """O que é igual nas quatro paredes dos cantos: a cal, as almofadas e as bandeiras."""
    m = parede(k)
    muro(m, M, 0.0, ALTO)
    almofadas(m, M, cor=cor)
    rodape(m, M)
    return m


def oficina(M):
    """Nordeste: a bancada com um boneco a ser arranjado, o painel das ferramentas e o armário vermelho."""
    m = canto_base(1, M, M.almofada)
    # O painel furado com as ferramentas.
    K.box((4.4, 0.06, 1.75), (-1.2, -0.06, 3.75), M.pinho, bevel=0.015, seg=1, at=m)
    K.box((4.5, 0.09, 0.07), (-1.2, -0.08, 2.86), M.marinho, bevel=0, at=m)
    for i in range(6):                                   # chaves de bocas, das maiores às mais pequenas
        x, ln = -3.05 + 0.27 * i, 0.92 - 0.10 * i
        K.box((0.065, 0.03, ln), (x, -0.115, 4.42 - ln / 2), M.aco, bevel=0.01, seg=1, at=m, pri=1.2)
        for z in (4.42, 4.42 - ln):
            K.torus(0.060, 0.022, (x, -0.115, z), M.aco, rot=(PI / 2, 0, 0), seg=12, side=5, at=m, arc=0.8, pri=1.2)
    for i, c in enumerate((M.vermelho, M.laranja, M.almofada2)):          # martelos
        x = -1.15 + 0.42 * i
        K.cyl(0.026, 0.80, (x, -0.12, 3.75), M.nogal, seg=7, at=m, pri=1.2)
        K.box((0.32, 0.12, 0.14), (x, -0.13, 4.17), c, bevel=0.03, seg=1, at=m, pri=1.2)
    for i in range(2):                                   # serrote e esquadro
        K.prism([(-0.36, 0.0), (0.36, 0.06), (0.36, 0.20), (-0.36, 0.26)], 0.02, (0.52, -0.115, 3.30 + 0.62 * i), M.aco, rot=(PI / 2, 0, 0), bevel=0, at=m, pri=1.2)
        K.box((0.17, 0.05, 0.22), (0.10, -0.12, 3.43 + 0.62 * i), M.laranja, bevel=0.03, seg=1, at=m, pri=1.2)
    # A bancada.
    b = em(m, -1.2, -0.95)
    K.box((3.9, 1.05, 0.10), (0, 0, 0.92), M.pinho, bevel=0.02, seg=1, at=b, pri=1.2)
    for x in (-1.75, 1.75):
        for y in (-0.40, 0.40):
            K.box((0.11, 0.11, 0.88), (x, y, 0.44), M.marinho, bevel=0, at=b)
    K.box((3.5, 0.85, 0.05), (0, 0, 0.26), M.marinho, bevel=0, at=b)
    for i, (x, c) in enumerate(((-1.25, M.laranja), (-0.35, M.almofada2), (0.62, M.amarelo))):
        K.box((0.70, 0.55, 0.34), (x, 0, 0.46), c, bevel=0.03, seg=1, at=b)
    boneco(em(b, 0.10, 0.02, 0.97, PI / 2), M, "deitado")
    # O candeeiro de braço, sobre a bancada.
    K.tube([(1.75, 0.35, 0.97), (1.75, 0.30, 1.75), (1.05, 0.05, 2.02)], 0.028, M.laranja, seg=6, steps=1, at=b, pri=1.2)
    K.lathe([(0.0, 0.10), (0.07, 0.10), (0.22, -0.06), (0.20, -0.06), (0.06, 0.07)], (1.0, 0.03, 1.98), M.laranja, 14, rot=(0.0, 0.3, 0), at=b, pri=1.2)
    K.ball(0.075, (1.0, 0.03, 1.95), M.luz, seg=10, at=b)
    K.lamp(b @ Vector((0.9, 0.0, 1.88)), "#ffe2b0", 26, 0.12)
    # O armário das ferramentas, com rodas.
    c = em(m, 3.3, -0.62)
    K.box((1.75, 0.80, 1.45), (0, 0, 0.88), M.vermelho, bevel=0.03, seg=2, at=c, pri=1.2)
    for i in range(6):
        K.box((1.55, 0.04, 0.17), (0, -0.405, 0.31 + 0.215 * i), M.vermelho, bevel=0.012, seg=1, at=c, pri=1.2)
        K.box((1.30, 0.05, 0.030), (0, -0.440, 0.36 + 0.215 * i), M.aco, bevel=0, at=c, pri=1.2)
    for x in (-0.70, 0.70):
        K.cyl(0.10, 0.07, (x, -0.28, 0.10), M.preto, rot=(0, PI / 2, 0), seg=12, at=c)
    K.box((1.65, 0.70, 0.04), (0, 0, 1.62), M.preto, bevel=0, at=c)
    cabeca(em(c, -0.35, -0.02, 1.64, 0.3), M)
    K.gear(0.24, 14, 0.07, (0.45, 0.05, 1.68), M.laranja, at=c, pri=1.1)
    K.gear(0.15, 10, 0.07, (0.62, -0.20, 1.68), M.aco, at=c, pri=1.1)
    bandeira(m, M, 3.35, 3.0, 6.3, 1.7, M.marinho)


def cabeca(at, M, g="fixo"):
    """Uma cabeça de boneco sozinha, pousada."""
    K.cyl(0.07, 0.05, (0, 0, 0.025), M.preto, seg=10, bevel=0, group=g, at=at)
    K.ball(0.135, (0, 0, 0.185), M.amarelo, scale=(0.96, 0.98, 1.12), seg=14, group=g, pri=1.3, at=at)
    K.ball(0.127, (0, -0.022, 0.180), M.preto, scale=(0.90, 1.0, 0.44), seg=12, group=g, pri=1.3, at=at)
    for s in (-1, 1):
        marca(at @ K.place((s * 0.124, 0.004, 0.185), (0, s * PI / 2, 0)), 0.046, M, g)


def espera(M):
    """Noroeste: o banco onde os outros bonecos esperam a vez, e a prateleira das cabeças."""
    m = canto_base(7, M, M.almofada2)
    b = em(m, 0, -0.95)
    for z, y, c in ((0.46, 0.0, M.pinho),):
        for k in range(3):
            K.box((8.4, 0.17, 0.06), (0, -0.19 + 0.19 * k, z), c, bevel=0.015, seg=1, at=b, pri=1.2)
    for x in (-3.8, -1.3, 1.3, 3.8):
        K.box((0.08, 0.50, 0.44), (x, 0, 0.22), M.marinho, bevel=0, at=b)
        K.box((0.55, 0.12, 0.05), (x, 0, 0.03), M.marinho, bevel=0, at=b)
    boneco(em(b, -3.1, 0.02, 0, 0.12), M)
    boneco(em(b, -1.75, 0.02, 0, -0.10), M)
    boneco(em(b, 0.55, 0.02, 0, 0.05), M, cabeca=False)                       # este ficou com a cabeça ao colo
    boneco(em(b, 3.0, 0.02, 0, 0.22), M)
    # Um balde com ligaduras e a caixa dos primeiros socorros.
    K.lathe([(0.0, 0.0), (0.15, 0.0), (0.20, 0.34), (0.185, 0.34), (0.14, 0.03), (0.0, 0.03)], (1.75, -0.10, 0.0), M.aco, 14, at=b, pri=1.1)
    K.box((0.46, 0.26, 0.32), (1.80, 0.0, 0.65), M.branco, bevel=0.03, seg=1, at=b, pri=1.3)
    for w, h in ((0.20, 0.065), (0.065, 0.20)):
        K.box((w, 0.02, h), (1.80, -0.135, 0.65), M.vermelho, bevel=0, at=b, pri=1.3)
    # A prateleira.
    for z in (3.05, 4.05):
        K.box((5.2, 0.52, 0.07), (0.6, -0.26, z), M.pinho, bevel=0.012, seg=1, at=m, pri=1.2)
        for x in (-1.7, 0.6, 2.9):
            K.box((0.06, 0.46, 0.22), (x, -0.23, z - 0.14), M.marinho, bevel=0, at=m)
    for k, x in enumerate((-1.45, -0.80, 0.0, 0.75, 1.55, 2.60)):
        cabeca(em(m, x, -0.27, 3.085, (0.25, -0.35, 0.05, 0.4, -0.2, 0.15)[k]), M)
    for k, x in enumerate((-1.3, -0.7, 0.35, 1.0)):                            # molas de cintura e caixas
        for j in range(5):
            K.torus(0.15, 0.022, (x, -0.26, 4.12 + 0.075 * j), M.aco, seg=16, side=5, at=m)
    for x, c, h in ((1.95, M.laranja, 0.42), (2.65, M.almofada, 0.32)):
        K.box((0.56, 0.40, h), (x, -0.26, 4.09 + h / 2), c, bevel=0.03, seg=1, at=m, pri=1.1)
    for x, c in ((-3.9, M.laranja), (4.55, M.marinho)):
        bandeira(m, M, x, 3.0, 6.3, 1.6, c)


LUTADORES = (("bit_novo", "#1fb6a4"), ("salvo_novo", "#ff9a3c"), ("orbita_novo", "#4b46b8"), ("broto_novo", "#ffd27a"), ("bigorna_novo", "#3b6fb5"), ("eclipse_novo", "#a98cff"),
             ("rosca_novo", "#ffc21a"), ("faisca_novo", "#39c4e8"), ("batida_novo", "#ff7d9a"), ("gancho_novo", "#2e9aa6"), ("helio_novo", "#ff9440"), ("magnus_novo", "#d8433c"))


def quadros(m, M):
    """Os doze lutadores emoldurados, em duas filas: os retratos são os do jogo, cada um sobre raios da sua cor."""
    from PIL import Image, ImageDraw
    lado = 256
    folha = Image.new("RGB", (6 * lado, 2 * lado))
    for k, (nome, cor) in enumerate(LUTADORES):
        c = tuple(int(cor[i:i + 2], 16) for i in (1, 3, 5))
        claro = tuple(int(v + (255 - v) * 0.42) for v in c)
        q = Image.new("RGB", (lado, lado), c)
        d = ImageDraw.Draw(q)
        for i in range(12):
            a = TAU * i / 12
            d.polygon([(lado / 2, lado * 0.60)] + [(lado / 2 + 400 * math.cos(a + e), lado * 0.60 + 400 * math.sin(a + e)) for e in (0.0, TAU / 24)], fill=claro)
        r = Image.open(K.ROOT / "art" / nome / "portraits" / ("cast_%d.png" % k)).convert("RGBA").resize((int(lado * 1.02),) * 2, Image.LANCZOS)
        q.paste(r, (int(-lado * 0.01), int(lado * 0.02)), r)
        folha.paste(q, (lado * (k % 6), lado * (k // 6)))
    K.QA.mkdir(parents=True, exist_ok=True)
    caminho = K.QA / "treino_quadros.png"
    folha.save(caminho)
    w, h, z0, x0, px, pz = 1.42, 1.42, 3.02, -5.02, 2.008, 1.82
    img = bpy.data.images.load(str(caminho), check_existing=False)
    for k in range(12):
        x, z = x0 + px * (k % 6), z0 + pz * (1 - k // 6) + h / 2
        K.box((w + 0.20, 0.09, h + 0.20), (x, -0.045, z), M.nogal if (k + k // 6) % 2 else M.preto, bevel=0.022, seg=1, at=m, pri=1.2)
        K.box((w + 0.07, 0.02, h + 0.07), (x, -0.098, z), M.branco, bevel=0, at=m, pri=1.2)
        mat = K.mat("quadro%d" % k, "#ffffff", rough=0.6, tint=0.0)
        N, L = mat.node_tree.nodes, mat.node_tree.links
        geo, onde, parte, junta, tex = (N.new("ShaderNode" + t) for t in ("NewGeometry", "Mapping", "SeparateXYZ", "CombineXYZ", "TexImage"))
        q = m @ Vector((x - w / 2, 0, z - h / 2))
        onde.vector_type = "TEXTURE"
        onde.inputs["Location"].default_value = q
        onde.inputs["Rotation"].default_value = m.to_euler()
        onde.inputs["Scale"].default_value = (w * 6, 1.0, h * 2)
        tex.image = img
        junta_mais = N.new("ShaderNodeVectorMath")
        junta_mais.inputs[1].default_value = ((k % 6) / 6, (1 - k // 6) / 2, 0)
        L.new(geo.outputs["Position"], onde.inputs["Vector"])
        L.new(onde.outputs[0], parte.inputs[0])
        L.new(parte.outputs["X"], junta.inputs["X"])
        L.new(parte.outputs["Z"], junta.inputs["Y"])
        L.new(junta.outputs[0], junta_mais.inputs[0])
        L.new(junta_mais.outputs[0], tex.inputs["Vector"])
        L.new(tex.outputs["Color"], N["Principled BSDF"].inputs["Base Color"])
        K.box((w, 0.02, h), (x, -0.106, z), mat, bevel=0, at=m, pri=1.7)


def pesos(M):
    """Sudeste: os halteres, os cacifos, o homem de madeira e, por cima, os quadros dos doze lutadores."""
    m = canto_base(3, M, M.almofada2)
    c = em(m, -3.55, -0.42)                                                    # cacifos
    for k in range(4):
        x = -1.17 + 0.78 * k
        K.box((0.76, 0.66, 2.15), (x, 0, 1.12), M.laranja if k % 2 else M.marinho, bevel=0.02, seg=1, at=c, pri=1.1)
        for z in (1.72, 1.80, 1.88):
            K.box((0.40, 0.02, 0.028), (x, -0.335, z), M.preto, bevel=0, at=c)
        K.box((0.035, 0.05, 0.16), (x + 0.26, -0.345, 1.15), M.aco, bevel=0, at=c)
    for x, r, mm in ((-0.9, 0.24, M.couro), (0.55, 0.21, M.couro2)):
        K.ball(r, (x, 0, 2.20 + r), mm, seg=16, at=c, pri=1.1)
    h = em(m, 0.9, -0.80)                                                      # o cavalete dos halteres
    for x in (-1.55, 1.55):
        K.prism([(-0.36, 0.0), (0.36, 0.0), (0.16, 1.35), (0.02, 1.35)], 0.09, (x, 0, 0), M.marinho, rot=(PI / 2, 0, PI / 2), bevel=0.01, at=h)
    for z, y in ((0.42, -0.16), (0.80, -0.02), (1.18, 0.10)):
        K.box((3.1, 0.30, 0.05), (0, y, z), M.ferro, bevel=0, at=h)
    for j, (z, y, r0) in enumerate(((0.42, -0.16, 0.135), (0.80, -0.02, 0.115), (1.18, 0.10, 0.09))):
        for k in range(5):
            x = -1.22 + 0.61 * k
            K.cyl(0.024, 0.36, (x, y, z + 0.03 + r0), M.aco, rot=(0, PI / 2, 0), seg=6, at=h)
            for s in (-1, 1):
                K.cyl(r0, 0.11, (x + s * 0.17, y, z + 0.03 + r0), (M.preto, M.almofada, M.laranja)[j], rot=(0, PI / 2, 0), seg=12, bevel=0.012, at=h, pri=1.1)
    w = em(m, 3.9, -1.05, 0, 0.2)                                              # o homem de madeira
    K.box((1.1, 1.0, 0.10), (0, 0.1, 0.05), M.nogal, bevel=0.015, seg=1, at=w)
    K.lathe([(0.0, 0.10), (0.155, 0.10), (0.155, 1.42), (0.12, 1.46), (0.12, 1.52), (0.145, 1.56), (0.145, 1.86), (0.11, 1.90), (0.0, 1.90)], (0, 0, 0), M.nogal, 18, at=w, pri=1.3)
    for x0, x1, z in ((0.05, 0.36, 1.32), (-0.05, -0.36, 1.36), (0.0, 0.05, 0.98)):
        K.tube([(x0, 0.0, z), (x1, -0.62, z + 0.02)], 0.048, M.pinho, seg=8, steps=1, r_end=0.026, at=w, pri=1.2)
    K.tube([(0, -0.05, 0.68), (0.02, -0.46, 0.50), (0.02, -0.50, 0.12)], 0.050, M.pinho, seg=8, steps=1, at=w, pri=1.2)
    for z in (0.30, 1.62):
        K.torus(0.152, 0.018, (0, 0, z), M.corda, seg=18, side=5, at=w)
    quadros(m, M)


def armas(M):
    """Sudoeste: as armas de treino em madeira, os tapetes enrolados e as bolas."""
    m = canto_base(5, M, M.almofada)
    K.box((5.6, 0.08, 2.0), (0, -0.05, 4.05), M.pinho, bevel=0.02, seg=1, at=m)
    for x in (-2.35, 2.35):
        K.box((0.14, 0.20, 2.0), (x, -0.12, 4.05), M.nogal, bevel=0.02, seg=1, at=m)
    for i, z in enumerate((3.30, 3.62, 3.94)):                                # catanas, lança e bastão, deitados nos ganchos
        for x in (-2.35, 2.35):
            K.tube([(x, -0.20, z), (x, -0.36, z), (x, -0.38, z + 0.09)], 0.022, M.aco, seg=5, steps=1, at=m)
        if i < 2:
            K.box((0.10, 0.07, 0.16), (-1.55, -0.30, z + 0.055), M.aco, bevel=0.01, seg=1, at=m)
            K.tube([(-2.6, -0.30, z + 0.04), (-1.6, -0.30, z + 0.05)], 0.036, M.couro if i else M.preto, seg=7, steps=1, at=m, pri=1.2)
            K.tube([(-1.5, -0.30, z + 0.05), (0.6, -0.30, z + 0.07), (2.6, -0.30, z + 0.16)], 0.042, M.nogal, seg=7, steps=4, r_end=0.020, at=m, pri=1.2)
        else:
            K.tube([(-2.7, -0.30, z + 0.05), (2.2, -0.30, z + 0.05)], 0.030, M.nogal, seg=7, steps=1, at=m, pri=1.2)
            K.lathe([(0.0, 0.42), (0.085, 0.06), (0.045, 0.0), (0.0, 0.0)], (2.2, -0.30, z + 0.05), M.aco, 8, rot=(0, PI / 2, 0), at=m, pri=1.2)
    for s in (-1, 1):                                                          # duas foices cruzadas por cima
        K.tube([(s * 1.45, -0.18, 4.28), (-s * 1.10, -0.18, 5.02)], 0.028, M.nogal, seg=6, steps=1, at=m)
        K.prism([(0.0, 0.0), (0.34, 0.12), (0.70, 0.04), (0.98, -0.20), (0.66, -0.06), (0.34, 0.0), (0.02, -0.08)], 0.03, (-s * 1.08, -0.20 - 0.03 * (s > 0), 5.0), M.aco, rot=(PI / 2, 0, 0), bevel=0, at=m if s > 0 else m @ Matrix.Scale(-1, 4, Vector((1, 0, 0))) @ K.place((-2.16, 0, 0)), pri=1.1)
    # Os tapetes enrolados.
    t = em(m, -3.6, -0.75)
    for i, (x, z, c) in enumerate(((-0.62, 0.30, M.almofada2), (0.02, 0.30, M.laranja), (0.66, 0.30, M.almofada), (-0.30, 0.84, M.couro), (0.34, 0.84, M.amarelo))):
        K.cyl(0.30, 1.05, (x, 0, z), c, rot=(PI / 2, 0, 0), seg=18, bevel=0.02, at=t, pri=1.1)
        for q in (0.20, 0.12, 0.05):
            K.torus(q, 0.012, (x, -0.528, z), M.branco, rot=(PI / 2, 0, 0), seg=16, side=4, at=t)
    # O plinto de saltos, às caixas.
    p = em(m, 0.4, -0.85)
    for k in range(4):
        K.box((2.0, 0.94 - 0.10 * k, 0.27), (0, 0, 0.145 + 0.285 * k), M.pinho, bevel=0.015, seg=1, at=p, pri=1.1)
        K.box((0.34, 0.03, 0.07), (0, -0.47 + 0.05 * k, 0.16 + 0.285 * k), M.preto, bevel=0, at=p)
    K.box((2.0, 0.60, 0.17), (0, 0, 1.245), M.couro, bevel=0.06, seg=2, at=p, pri=1.2)
    # O cesto das bolas medicinais.
    c = em(m, 3.7, -0.85)
    for z in (0.12, 0.52, 0.92):
        K.box((1.5, 0.85, 0.035), (0, 0, z), M.marinho, bevel=0, at=c)
    for x in (-0.74, 0.74):
        for y in (-0.40, 0.40):
            K.box((0.05, 0.05, 1.35), (x, y, 0.675), M.marinho, bevel=0, at=c)
    for z in (0.12, 0.52, 0.92):
        for i in range(3):
            K.ball(0.185, (-0.47 + 0.47 * i, 0, z + 0.20), (M.couro, M.amarelo, M.almofada2, M.laranja)[(i + int(z * 10)) % 4], seg=14, at=c, pri=1.1)
    for x, cor in ((-4.4, M.marinho), (4.4, M.marinho)):
        bandeira(m, M, x, 3.0, 6.3, 1.6, cor)


# ------------------------------------------------------------------------------------------------
# O telhado
# ------------------------------------------------------------------------------------------------
def telhado(M):
    g = "telhado"
    t = math.tan(PI / 8)
    for k in range(8):
        a = k * PI / 4
        giro = Matrix.Rotation(-a, 4, "Z")

        def f(u, v):
            y = AP + 0.2 + (OCULO - AP - 0.2) * v
            return ((u - 0.5) * 2 * y * t, y, ALTO + 0.12 + (CUME - ALTO) * v)
        K.sheet(f, 1, 1, M.teto[k], at=giro, group=g, pri=0.7)
        for i in range(1, 4):                                                 # as terças
            v = i / 4
            y = AP + (OCULO - AP) * v
            K.box((2 * y * t, 0.16, 0.20), (0, y, ALTO + 0.02 + (CUME - ALTO) * v), M.pinho, bevel=0, at=giro, group=g, pri=0.8)
        K.box((2 * OCULO * t + 0.10, 0.34, 0.50), (0, OCULO, CUME), M.marinho, bevel=0.015, seg=1, at=giro, group=g)
        K.box((2 * OCULO * t - 0.06, 0.05, 0.09), (0, OCULO - 0.19, CUME - 0.12), M.fio, bevel=0, at=giro, group=g, pri=0.8)
        # A asna, da coluna ao óculo, com o candeeiro pendurado.
        c = Matrix.Rotation(-(a + PI / 8), 4, "Z")
        r0, r1 = AP / math.cos(PI / 8) - 0.5, OCULO / math.cos(PI / 8)
        alto = lambda r: ALTO + (CUME - ALTO) * (r0 - r) / (r0 - r1)
        K.tube([(0, r0, alto(r0) - 0.02), (0, r1, alto(r1) - 0.05)], 0.085, M.marinho, seg=6, steps=1, at=c, group=g)
        K.tube([(0, r0, alto(r0) - 1.15), (0, r1 + 0.4, alto(r1) - 0.75)], 0.070, M.marinho, seg=6, steps=1, at=c, group=g)
        for i in range(6):
            q0, q1 = r0 + (r1 + 0.4 - r0) * i / 6, r0 + (r1 + 0.4 - r0) * (i + 1) / 6
            em_baixo = lambda r: alto(r0) - 1.15 + (alto(r1) - 0.75 - alto(r0) + 1.15) * (r0 - r) / (r0 - r1 - 0.4)
            K.tube([(0, q0, alto(q0) - 0.05) if i % 2 else (0, q0, em_baixo(q0)), (0, q1, em_baixo(q1)) if i % 2 else (0, q1, alto(q1) - 0.05)], 0.035, M.laranja, seg=5, steps=1, at=c, group=g, pri=0.9)
        r = 11.0
        z = alto(r) - 1.5
        K.tube([(0, r, alto(r) - 0.9), (0, r, z)], 0.018, M.preto, seg=4, steps=1, at=c, group=g)
        K.lathe([(0.0, 0.16), (0.07, 0.15), (0.12, 0.05), (0.42, -0.20), (0.40, -0.21), (0.10, 0.02), (0.0, 0.04)], (0, r, z), M.laranja, 18, at=c, group=g, pri=1.2)
        K.ball(0.15, (0, r, z - 0.12), M.luz, scale=(1, 1, 0.8), seg=12, at=c, group=g)
        p = c @ Vector((0, r, z - 0.26))
        LUZES.append((p.x, p.y, p.z + 0.10))
        K.lamp(p, "#ffe9c6", 210, 0.7, to=p + Vector((0, 0, -1)), wide=0.7)


LUZES = []


# ------------------------------------------------------------------------------------------------
# A cidade, lá fora
# ------------------------------------------------------------------------------------------------
def cidade(M):
    """Longe, para se ver o céu por cima: duas filas de prédios de Voltara, com as janelas às fiadas, terraços e a torre do raio."""
    g = "cidade"
    for s in (-1, 1):
        for fila, (x0, passo) in enumerate(((66.0, 9.5), (96.0, 13.0))):
            y, k = -78.0, fila
            while y < 78.0:
                w = R.uniform(0.75, 1.15) * passo
                h = R.uniform(9.0, 16.0) + 9.0 * fila
                fundo = R.uniform(8.0, 11.0)
                x, ym = s * (x0 + R.uniform(-4, 4)), y + w / 2
                m = M.predio[(k + (s > 0)) % 4]
                K.box((fundo, w, h + 5.0), (x, ym, (h - 5.0) / 2), m, bevel=0, group=g, pri=0.5)
                cara = x - s * fundo / 2
                for i in range(int((h - 2.0) / 2.9)):
                    for j in range(2):
                        K.box((0.2, w * 0.36, 1.15), (cara, ym + (j - 0.5) * w * 0.44, h - 2.1 - 2.9 * i), M.vidro, bevel=0, group=g, pri=0.5)
                K.box((fundo * 0.5, w * 0.42, 1.7), (x, ym, h + 0.8), M.predio[(k + 2) % 4], bevel=0, group=g, pri=0.5)
                y += w + R.uniform(0.8, 3.0)
                k += 1
    K.cyl(2.6, 34.0, (86.0, 12.0, 12.0), M.predio[1], r2=1.5, seg=10, bevel=0, group=g, pri=0.5)
    K.ball(3.6, (86.0, 12.0, 30.0), M.laranja, scale=(1, 1, 0.55), seg=14, group=g, pri=0.5)
    K.cyl(0.3, 9.0, (86.0, 12.0, 36.0), M.branco, r2=0.08, seg=6, bevel=0, group=g, pri=0.5)


def monta(M):
    norte(M)
    oficina(M)
    janelas(2, M)
    pesos(M)
    sul(M)
    armas(M)
    janelas(6, M)
    espera(M)
    for k in range(8):
        coluna(k, M)
        viga(k, M)
    telhado(M)
    cidade(M)


def chao(M):
    """O chão da luta, que não se exporta: devolve luz às paredes."""
    for r, z, m, n in ((17.0, -0.004, M.soalho, 32), (RINGUE + 0.4, 0.0, M.tapete, 48)):
        me = bpy.data.meshes.new("chao")
        bm = bmesh.new()
        bmesh.ops.create_circle(bm, cap_ends=True, segments=n, radius=r)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(m)
        o = bpy.data.objects.new("chao", me)
        o.location.z = z
        bpy.context.scene.collection.objects.link(o)


def luzes():
    K.sky("#9fd0f4", "#fff3e0", 1.9)
    K.sun(SOL, "#fff0d2", 4.2, 0.08)
    K.lamp((0, 0, 9.4), "#e8f3ff", 1500, 9.0, to=(0, 0, 0), wide=9.0)                    # o céu que entra pelo óculo
    for k in range(4):                                                                # e a luz que o tapete devolve ao telhado e às paredes
        a = PI / 4 + k * PI / 2
        K.lamp((6.0 * math.sin(a), 6.0 * math.cos(a), 0.6), "#fff1dc", 420, 5.0, to=(9.5 * math.sin(a), 9.5 * math.cos(a), 6.0), wide=5.0)


def olhos():
    """De onde se vê a sala: a câmara da luta anda pelo tapete e sobe nas cenas."""
    out = []
    for i, (r, zs) in enumerate(((0.0, (0.5, 1.4, 3.4, 6.5)), (3.4, (0.45, 1.6, 4.4)), (6.8, (0.45, 1.4, 2.6, 5.6)), (9.8, (0.45, 1.4, 2.6, 5.0)), (12.0, (0.6, 1.6, 3.6)))):
        n = 1 if r == 0 else 16
        for k in range(n):
            a = TAU * (k + 0.5 * (i % 2)) / n
            out += [Vector((r * math.sin(a), r * math.cos(a), z)) for z in zs]
    return out


VISTAS = {
    "norte": ((1.6, -7.2, 1.7), (-0.3, 4.0, 1.75), 54), "sul": ((-1.8, 7.0, 1.7), (0.3, -4.0, 1.75), 54), "leste": ((-7.4, -1.5, 1.7), (4.0, 0.6, 1.75), 54), "oeste": ((7.4, 1.5, 1.7), (-4.0, -0.6, 1.75), 54),
    "ne": ((-5.2, -5.4, 1.6), (4.2, 4.2, 1.9), 54), "no": ((5.2, -5.4, 1.6), (-4.2, 4.2, 1.9), 54), "se": ((-5.2, 5.4, 1.6), (4.2, -4.2, 1.9), 54), "so": ((5.2, 5.4, 1.6), (-4.2, -4.2, 1.9), 54),
    "cima": ((2.0, -9.0, 6.4), (0, 3.0, 1.0), 62), "baixo": ((0.8, -5.0, 0.5), (-0.6, 3.0, 4.2), 62)}


def ver(pasta, samples, quais):
    K.reset()
    M = materiais()
    monta(M)
    chao(M)
    boneco(K.place((-0.6, 0.6, -0.0), (0, 0, 0)), M, "de_pe")
    luzes()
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
    sc.render.resolution_x, sc.render.resolution_y = 720, 333
    for nome in quais:
        eye, to, fov = VISTAS[nome]
        c.angle = math.radians(fov)
        o.location = eye
        o.rotation_euler = (Vector(eye) - Vector(to)).to_track_quat("Z", "Y").to_euler()
        K.prova(Path(pasta) / ("sala_%s.png" % nome), samples)


def jogo(samples, side):
    K.reset()
    M = materiais()
    monta(M)
    chao(M)
    luzes()
    sc = bpy.context.scene
    c = bpy.data.cameras.new("cam")
    o = bpy.data.objects.new("cam", c)
    sc.collection.objects.link(o)
    o.location = (0, 0, 2.2)
    sc.camera = o
    w, z0, z1 = ECRA
    y = AP - 0.235
    extra = {"ecra": [[-w, z1, -y], [w, z1, -y], [w, z0, -y], [-w, z0, -y]], "luzes": [[round(x, 2), round(z, 2), round(-y_, 2), 1.0] for x, y_, z in LUZES]}
    fixas = {p[1] for p in K.PARTS} - {"cidade"} - {"saco%d" % k for k in range(6)}
    for k in range(6):
        K.GIRA.add("saco%d" % k)
    K.bake("treino", 1.0, samples, side, extra, olhos(), 12.0, OUT, fixas, True)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["ver", "."]
    OUT.mkdir(parents=True, exist_ok=True)
    if args[0] == "ver":
        ver(args[1], int(args[2]) if len(args) > 2 else 12, args[3].split(",") if len(args) > 3 else list(VISTAS))
    elif args[0] == "jogo":
        jogo(int(args[1]) if len(args) > 1 else 48, int(args[2]) if len(args) > 2 else 4096)


main()
