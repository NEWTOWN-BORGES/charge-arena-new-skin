"""A encenação das rondas da Temporada 1: cada quadro do roteiro (roteiro_t1.py) vira uma cena.

    python3 cena_bd.py t1 T1-R01-A.P01Q02 [--rapido]
"""
import math
import random

import grelha
import palco as pl
import roteiro_t1 as rt
from c01 import quadro
from mathutils import Matrix, Vector as V

CORAL = "ef4a55"


# ---------------------------------------------------------------------------------------------------------------------
# Peças
# ---------------------------------------------------------------------------------------------------------------------
def T(x, y, z):
    return Matrix.Translation(V((x, y, z)))


def R(g, eixo):
    return Matrix.Rotation(math.radians(g), 4, eixo)


def muralha(c, quem, lugares, vira=0.0, tam=1.45, equipa=CORAL):
    """Os tijolos do robô, um em cada (x, z[, y])."""
    import bpy
    import bit_novo as bn
    import robos_bd as rb
    import tijolos
    from cena_bd import C, Ci, _modulo
    from c03 import TIJOLO
    cores = dict(TIJOLO["bit"]) if quem == "bit" else dict(_modulo(quem).PALETTE, team=equipa)
    model = bn.Model()
    tijolos.TIJOLOS[quem](model.part("tijolo", None))
    molde = bn.make_objects(model, rb.paleta("mota" if quem == "bit" else quem, cores))
    for k, l in enumerate(lugares):
        raiz = bpy.data.objects.new("tijolo", None)
        bpy.context.collection.objects.link(raiz)
        for m in molde:
            ob = bpy.data.objects.new(m.name, m.data)
            bpy.context.collection.objects.link(ob)
            ob.parent = raiz
            ob["peca"], ob["robo"] = "tijolo", "adereco"
            ob.pass_index = 5 + 8 * (k % 20 + 2)
        m = T(l[0], l[2] if len(l) > 2 else 0, l[1]) @ R(vira, "Y")
        if len(l) > 3:
            m = m @ R(l[3], "X") @ R(l[3] * 0.7, "Z")
        raiz.matrix_world = C @ (m @ Matrix.Scale(tam, 4)) @ Ci
    for m in molde:
        m.hide_render = True
    bpy.context.view_layer.update()


def destrocos(c, quem, onde, n=22, forca=1.0, semente=3, alto=1.0):
    from cena_bd import _modulo
    from magnus_novo import slab
    sorte = random.Random(semente)
    cores = {k: v for k, v in dict(_modulo(quem).PALETTE, team=CORAL).items() if k in ("team", "shell", "dark", "trim", "metal")}
    papeis = [p for p in ("team", "shell", "dark", "trim", "shell") if p in cores]

    def pedacos(p):
        for _ in range(n):
            a, r = sorte.uniform(0, 2 * math.pi), sorte.uniform(0.25, 1.15) * forca
            m = T(onde[0] + math.cos(a) * r, onde[1] + sorte.uniform(-0.1, 1.0) * forca * alto, onde[2] + math.sin(a) * r * 0.7) @ Matrix.Rotation(sorte.uniform(0, 6), 4, V((sorte.random(), sorte.random(), sorte.random() + 0.1)).normalized())
            k = sorte.uniform(0.05, 0.16)
            slab(p, sorte.choice(papeis), m, (k * sorte.uniform(0.8, 1.6), k * sorte.uniform(0.5, 1.0), k * sorte.uniform(0.4, 0.9)), 0.006)
    c.adereco("destrocos", pedacos, cores, "adereco")


def fileira(n, linhas, x0, z0, dx, dz=0.62, dzx=0.0, falta=()):
    return [(x0 + dx * i + 0.0 * j, z0 + dz * j + dzx * i) for j in range(linhas) for i in range(n) if (i, j) not in falta]


def olha(c, olho, alvo, lente=38, rola=0.0):
    c.olha(olho, alvo, lente, rola=rola)
    pl.guarda_eixos(c)


def ponto(c, nome, p):
    c.info.setdefault("mundo", {})[nome] = [float(x) for x in p]


def cano(r):
    """A boca da arma: um palmo à frente da mão."""
    a, b = r.osso("antebraco.R"), r.osso("mao.R", True)
    d = (b - a).normalized()
    return b + d * 0.22


def chip(p):
    """O chip do ECLIPSE: a face para -Z."""
    from magnus_novo import slab
    from mech_kit import lathe, mring
    slab(p, "dark", T(0, 0, 0), (0.100, 0.100, 0.014), 0.006)
    slab(p, "metal", T(0, 0, 0.002), (0.088, 0.088, 0.016), 0.003)
    for k in range(6):
        x = -0.0400 + 0.0160 * k
        for m in (T(x, 0.0560, 0), T(x, -0.0560, 0), T(0.0560, x, 0) @ R(90, "Z"), T(-0.0560, x, 0) @ R(90, "Z")):
            slab(p, "hazard", m, (0.0070, 0.0200, 0.0050), 0.001)
    m = T(0, 0, -0.0085) @ R(-90, "X")
    lathe(p, "rubber", m, [(0.0, 0.0040), (0.0270, 0.0030), (0.0290, -0.0010)], 40)
    mring(p, "glow", m, 0.0320, 0.0030, 44, 8)
    for a in range(0, 360, 45):
        slab(p, "glow", T(0.0400 * math.cos(math.radians(a)), 0.0400 * math.sin(math.radians(a)), -0.0085) @ R(a, "Z"), (0.0090, 0.0022, 0.0020), 0.0004)


CHIP = {"dark": "1b1528", "metal": "3c3354", "hazard": "d9b45a", "rubber": "08060e", "glow": "b45cff"}


def poe_chip(c, r, sfx=".R", desloca=(-0.070, -0.165, -0.006), roda=(0, 90, 0), tamanho=1.5):
    t = pl.adereco_na_mao(c, r, sfx, "chip", chip, CHIP, desloca, roda, "adereco", tamanho)
    m = r.mao(sfx) @ V(desloca)
    ponto(c, "chip", m)
    return t


def encara(c, t, onde, tam=1.0, inclina=(0.0, 0.0), para=180.0):
    """Vira um adereço para a câmara (chamar depois de a pôr); `para` é a volta que falta à face dele."""
    from cena_bd import C, Ci
    d = V(c.info["olho"]) - onde
    t.matrix_world = C @ (T(*onde) @ R(math.degrees(math.atan2(d.x, d.z)) + para, "Y") @ R(inclina[0], "X") @ R(inclina[1], "Z") @ Matrix.Scale(tam, 4)) @ Ci


def chip_a_vista(c, r, tam=2.0, fios=False, desloca=(-0.060, -0.185, 0.0)):
    """O chip entre os dedos de `r` (pose «mostra»), de frente para quem lê."""
    import bit_novo as bn

    def com_fios(p):
        chip(p)
        for k, cor in enumerate(("team", "rust", "trim")):
            x = -0.022 + 0.022 * k
            bn.hose(p, [V((x, -0.050, 0.0)), V((x * 1.4, -0.085, 0.004)), V((x * 2.2 - 0.004, -0.115 - 0.008 * k, 0.012)), V((x * 3.2, -0.135 + 0.010 * k, 0.004))], 0.0036, cor, 8)
    m = r.mao(".R") @ V(desloca)
    t = c.adereco("chip", com_fios if fios else chip, {**CHIP, "team": "e2474f", "rust": "f0b43a", "trim": "2f9e8c"}, "adereco")
    encara(c, t, m, tam, (8, -9))
    ponto(c, "chip", m)
    return t


# ---------------------------------------------------------------------------------------------------------------------
# As lutas
# ---------------------------------------------------------------------------------------------------------------------
def sob_ataque(c, rival, d="mira", e=None, arma=1.0, bit=None, olho=(-0.15, 1.30, 5.0), alvo=(0.18, 1.06, -0.3), lente=36, rola=-4, tijolos=True, dele=(1.45, 0, -1.55), **o):
    """O BIT à esquerda, a fugir; o rival ao fundo, à direita, atrás da muralha dele."""
    b = pl.poe(c, bit or ("bit", "punhos", "cabeca", dict(pes="corre", humor="inclina")), (-1.15, 0, 0.75), 180.0 + 64)
    r = pl.poe(c, (rival, d, e, dict(arma=arma, humor="inclina", pes="aberto", **o)), dele, 180.0 - 40)
    if tijolos:
        muralha(c, rival, fileira(4, 2, 0.35, -1.05, 0.78, -0.60, 0.10), -20)
    pl.luzes(c)
    olha(c, olho, alvo, lente, rola)
    pl.regista(c)
    return b, r


def abre_muralha(c, rival, var=0):
    """O tiro decisivo: a muralha abre-se e a bola entra."""
    quem = "elite" if rival == "eclipse" else "bit"
    vira = -40
    b = pl.poe(c, (quem, "mira", "punhos", dict(arma=1.0, humor="inclina", pes="luta")), (-1.30, 0, 1.35), vira)
    r = pl.poe(c, (rival, "stop", "stop" if rival not in ("batida", "bigorna", "eclipse", "helio") else None, dict(humor="recua", pes="aberto")), (1.55, 0, -2.35), 180.0 - 34)
    muralha(c, rival, fileira(5, 2, -0.35, -1.10, 0.80, -0.62, 0.06, falta=((1, 0), (2, 0), (2, 1))), -14)
    bate = V((0.85, 0.55, -1.15))
    destrocos(c, rival, bate - V((0, 0.25, -0.1)), 34, 1.25, 7 + var)
    pl.luzes(c)
    olho, alvo, lente, rola = [((-2.05, 1.85, 4.15), (0.30, 0.92, -0.75), 35, -4), ((0.45, 1.15, 4.75), (0.12, 0.98, -0.40), 35, 6), ((-1.05, 0.50, 4.10), (0.25, 1.12, -0.50), 32, 5)][var]
    olha(c, olho, alvo, lente, rola)
    ponto(c, "cano", cano(b))
    ponto(c, "bate", bate)
    ponto(c, "golo", V((1.75, 0.75, -3.6)))
    pl.regista(c)


def sentinelas(c):
    import rosca_novo as rn
    b, r = sob_ataque(c, "rosca", "aponta", "anca", 0.0, dele=(1.75, 0, -1.9), olho=(-0.25, 1.15, 4.9), alvo=(0.12, 0.98, -0.2))
    modelo = rn.sentry_scene()
    import bit_novo as bn
    import bpy
    import robos_bd as rb
    from cena_bd import C, Ci
    objs = bn.make_objects(modelo, rb.paleta("rosca", dict(rn.PALETTE, team=CORAL)))
    bocas = []
    for k, (x, z) in enumerate(((0.30, 0.30), (1.10, -0.35))):
        m = T(x, 0, z) @ R(-66 - 8 * k, "Y") @ Matrix.Scale(1.15, 4)
        raiz = bpy.data.objects.new("sentinela", None)
        bpy.context.collection.objects.link(raiz)
        for o in objs:
            n = bpy.data.objects.new(o.name, o.data) if k else o
            if k:
                bpy.context.collection.objects.link(n)
            n.parent = raiz
            n["peca"], n["robo"] = "sentinela", "adereco"
            n.pass_index = 5 + 8 * (22 + k)
        raiz.matrix_world = C @ m @ Ci
        bocas.append(m @ (V(rn.SENTRY_AXIS) + V((0, 0, 0.68))))
    bpy.context.view_layer.update()
    ponto(c, "boca0", bocas[0])
    ponto(c, "boca1", bocas[1])
    ponto(c, "pe", V((-0.55, 0.25, 0.95)))
    pl.regista(c)
    assert b and r


def missil(p):
    from mech_kit import lathe
    from magnus_novo import slab
    lathe(p, "shell", T(0, 0, 0), [(0.0, -0.30), (0.055, -0.29), (0.070, -0.20), (0.070, 0.16), (0.0, 0.16)], 22)
    lathe(p, "team", T(0, 0, 0), [(0.071, 0.02), (0.073, 0.03), (0.073, 0.09), (0.071, 0.10)], 22)
    lathe(p, "team", T(0, 0, 0), [(0.070, 0.16), (0.055, 0.25), (0.024, 0.33), (0.0, 0.35)], 22)
    for k in range(4):
        slab(p, "dark", R(90 * k, "Y") @ T(0.095, -0.24, 0), (0.075, 0.12, 0.012), 0.004)


def misseis(c):
    b, r = sob_ataque(c, "salvo", "ergue", "punhos", 0.0, olho=(-0.20, 0.95, 4.8), alvo=(0.10, 1.32, -0.2), rola=5)
    cores = {"shell": "dfe5da", "team": CORAL, "dark": "31402c"}
    alvos = []
    for k, (x, y, z, g) in enumerate(((-0.35, 2.55, 0.4, 158), (0.35, 2.20, 0.9, 150), (0.95, 2.62, -0.3, 146), (-0.95, 2.90, -0.6, 165))):
        ob = c.adereco("missil", missil, cores, "salvo" if False else "adereco")
        m = T(x, y, z) @ R(g, "Z")
        from cena_bd import C, Ci
        ob.matrix_world = C @ (m @ Matrix.Scale(1.25, 4)) @ Ci
        ponto(c, f"cauda{k}", m @ V((0, -0.40, 0)))
        ponto(c, f"rasto{k}", m @ V((0, -1.7, 0)))
        alvos.append(m)
    import bpy
    bpy.context.view_layer.update()
    ponto(c, "bum0", V((0.35, 0.15, 0.2)))
    ponto(c, "bum1", V((-2.1, 0.15, -0.6)))
    pl.regista(c)
    assert b and r and alvos


def blindagem(c):
    from magnus_novo import slab
    b, r = sob_ataque(c, "bigorna", "punho", None, 0.0, ("bit", "mira", "cabeca", dict(arma=1.0, pes="luta", humor="recua")), dele=(1.65, 0, -2.1))
    lug = fileira(4, 1, 0.35, -0.62, 0.78, -0.60, 0.10)

    def chapas(p):
        for x, z in lug:
            m = T(x, 0.46, z + 0.10) @ R(-20, "Y")
            slab(p, "metal", m, (0.72, 0.86, 0.09), 0.03)
            slab(p, "hazard", m @ T(0, 0.30, 0.05), (0.66, 0.10, 0.02), 0.004)
            for a in (-0.28, 0.28):
                for y in (-0.34, 0.20):
                    slab(p, "dark", m @ T(a, y, 0.05), (0.06, 0.06, 0.03), 0.012)
    c.adereco("chapas", chapas, {"metal": "b9c2cf", "hazard": "f2b233", "dark": "3a424e"}, "caixa")
    ponto(c, "cano", cano(b))
    ponto(c, "bate", V((0.45, 0.72, -0.45)))
    pl.regista(c)
    assert r


def duelo(c, rival):
    b = pl.poe(c, ("bit", "mira", "punhos", dict(arma=1.0, humor="inclina", pes="luta")), (-1.35, 0, 0), 180 + 78)
    r = pl.poe(c, (rival, "mira", None, dict(arma=1.0, humor="inclina", pes="luta")), (1.35, 0, 0), 180 - 78)
    muralha(c, "bit", [(-2.3, -1.2), (-1.5, -1.3), (-0.7, -1.4)], 0)
    muralha(c, rival, [(0.75, -1.4), (1.55, -1.3), (2.35, -1.2)], 0)
    pl.luzes(c)
    olha(c, (0.0, 1.05, 4.9), (0.0, 1.12, 0.0), 36, -4)
    ponto(c, "cano", cano(b))
    ponto(c, "cano2", cano(r))
    pl.regista(c)


def floresce(c):
    b, r = sob_ataque(c, "broto", "festa", "festa", 0.0, ("bit", "mira", "punhos", dict(arma=1.0, pes="luta", humor="inclina")), dele=(1.55, 0, -1.9), olho=(-0.10, 1.05, 4.7), alvo=(0.15, 0.92, -0.2))
    muralha(c, "broto", [(0.15, 0.35), (0.95, 0.20), (1.75, 0.35), (0.55, -0.35), (1.35, -0.35)], -10, 1.05)
    ponto(c, "cano", cano(b))
    for k, p in enumerate(((0.15, 0.75, 0.35), (0.95, 0.75, 0.20), (1.75, 0.80, 0.35), (0.55, 0.95, -0.35))):
        ponto(c, f"flor{k}", V(p))
    pl.regista(c)
    assert r


def girassol(c):
    from broto_novo import stem
    from faisca_novo import gem
    from mech_kit import lathe

    def flor(p):                                            # a flor olha para +Z
        stem(p, "team", [V((0, -0.36, 0)), V((0.012, -0.12, 0.0)), V((0, 0.12, 0)), V((-0.004, 0.24, 0.0))], 0.014, 0.012, 8)
        gem(p, "team", T(0.0, -0.05, 0) @ R(-30, "Z"), [(0, 0, 0), (0.05, 0.05, 0.004), (0.14, 0.01, 0.0), (0.05, -0.04, 0.004), (0.05, 0, -0.012)], 0.0)
        m = T(0, 0.29, 0.03) @ R(80, "X")
        lathe(p, "rust", m, [(0.0, 0.030), (0.060, 0.026), (0.075, 0.004), (0.0, 0.0)], 26)
        for v, r0, r1, h in ((0.0, 0.062, 0.165, 0.004), (360 / 28, 0.062, 0.185, -0.004)):
            for k in range(14):
                gem(p, "hazard", m @ R(360 / 14 * k + v, "Y"), [(r0, h, -0.016), (r0, h, 0.016), (0.110, h + 0.006, 0.025), (0.110, h + 0.006, -0.025), (r1, h - 0.002, 0.0), (0.10, h + 0.013, 0.0), (0.10, h - 0.005, 0.0)], 0.0)
    r = pl.poe(c, ("broto", "punho", "cair", dict(humor="inclina")), vira=180 - 14)
    pl.luzes(c)
    pl.enquadra(c, r, "meio", 0.62, folga=1.05)
    pl.regista(c)
    t = c.adereco("girassol", flor, {"team": "3fae4c", "rust": "6b3d1e", "hazard": "ffc72e"}, "adereco")
    encara(c, t, r.mao(".R") @ V((-0.030, -0.070, 0.0)), 1.0, (0, 10), 0.0)
    pl.regista(c)


def ancora(c):
    from magnus_novo import slab
    from mech_kit import lathe, mring
    b = pl.poe(c, ("bit", "cabeca", "stop", dict(humor="recua", pes="aberto")), (-1.55, 0, -0.55), 180 + 50)
    r = pl.poe(c, ("gancho", "mira", "punhos", dict(arma=0.0, humor="recua", pes="luta")), (1.65, 0, -0.55), 180 - 52)
    muralha(c, "bit", [(-0.95, 0.35), (-0.20, 0.30, 0.30, 24), (-1.7, 0.55), (0.55, 0.10, 0.62, -30)], 0, 1.3)

    def ferro(p):
        lathe(p, "metal", T(0, 0, 0), [(0.0, -0.42), (0.045, -0.42), (0.045, 0.40), (0.0, 0.40)], 16)
        slab(p, "metal", T(0, 0.26, 0), (0.46, 0.055, 0.055), 0.016)
        mring(p, "metal", T(0, 0.46, 0) @ R(90, "X"), 0.075, 0.020, 26, 8)
        for s in (-1, 1):
            for k in range(5):
                a = math.radians(-90 + s * (8 + 17 * k))
                slab(p, "metal", T(0.40 * math.cos(a), -0.04 + 0.40 * math.sin(a), 0) @ R(math.degrees(a), "Z"), (0.075 - 0.006 * k, 0.135, 0.07 - 0.006 * k), 0.014)
            a = math.radians(-90 + s * 88)
            slab(p, "dark", T(0.41 * math.cos(a), 0.0 + 0.42 * math.sin(a) + 0.02, 0) @ R(s * 28, "Z"), (0.17, 0.15, 0.05), 0.03)
    t = c.adereco("ancora", ferro, {"metal": "8f98a6", "dark": "4b5462"}, "caixa")
    from cena_bd import C, Ci
    m = T(-0.35, 0.95, 0.62) @ R(-72, "Z") @ Matrix.Scale(1.35, 4)
    t.matrix_world = C @ m @ Ci
    destrocos(c, "bit", (-0.55, 0.35, 0.5), 16, 0.9, 5)
    pl.luzes(c)
    olha(c, (-0.05, 1.15, 4.6), (0.02, 0.98, -0.1), 36, -5)
    ponto(c, "elo0", m @ V((0, 0.52, 0)))
    ponto(c, "elo1", r.osso("mao.R", True))
    pl.regista(c)
    assert b


def meteoros(c):
    b, r = sob_ataque(c, "orbita", "ergue", "abre", 0.0, dele=(1.75, 0, -2.2), olho=(-0.25, 0.85, 4.8), alvo=(0.12, 1.25, -0.2), rola=4)
    for k, (p, a) in enumerate((((0.55, 0.15, -0.1), (1.7, 3.4, -1.2)), ((0.05, 1.75, 0.3), (1.0, 3.3, -0.4)), ((1.25, 2.35, -0.6), (2.2, 3.9, -1.4)))):
        ponto(c, f"rocha{k}", V(p))
        ponto(c, f"ceu{k}", V(a))
    pl.regista(c)
    assert b and r


def trovoada(c):
    b, r = sob_ataque(c, "faisca", "ergue", "punhos", 0.0, ("bit", "mira", "cabeca", dict(arma=1.0, pes="aberto", humor="recua")), dele=(1.45, 0, -1.7), olho=(-0.15, 0.80, 4.8), alvo=(0.12, 1.28, -0.2), rola=-5)
    ponto(c, "raio0", V((0.25, 0.0, 0.35)))
    ponto(c, "raio1", V((-2.0, 0.0, -0.9)))
    ponto(c, "raio2", r.osso("mao.R", True))
    pl.regista(c)
    assert b


def bazuca(c):
    b = pl.poe(c, ("bit", "cabeca", "stop", dict(humor="recua", dy=0.35, inclina=(-26, 0, 12), pes="corre")), (-1.30, 0, 0.75), 180 + 40)
    r = pl.poe(c, ("magnus", "mira", "punhos", dict(arma=1.0, humor="firme", pes="luta")), (1.60, 0, -1.0), 180 - 52)
    muralha(c, "magnus", [(1.0, -1.9), (1.9, -2.0), (2.8, -2.0)], -14)
    pl.luzes(c)
    olha(c, (-0.10, 0.90, 5.0), (0.10, 1.05, -0.1), 35, 6)
    ponto(c, "cano", cano(r))
    ponto(c, "bum", V((-0.75, 0.55, 0.30)))
    pl.regista(c)
    assert b


def raio_solar(c):
    b = pl.poe(c, ("bit", "cabeca", "cabeca", dict(humor="recua", pes="aberto")), (-1.45, 0, 1.25), 180 + 150)
    r = pl.poe(c, ("helio", "mira", None, dict(arma=1.0, humor="inclina", pes="luta")), (1.15, 0.0, -2.1), 180 - 24)
    muralha(c, "bit", [(-0.75, 0.05, 0.10, 14), (-0.05, 0.10), (0.65, 0.0, 0.25, -22), (-1.4, 0.1)], 0, 1.35)
    destrocos(c, "bit", (-0.1, 0.4, 0.25), 26, 1.2, 4)
    pl.luzes(c, (0.45, 0.55, -0.70), (-0.60, 0.45, 0.45))
    olha(c, (-0.55, 1.25, 4.9), (0.0, 1.15, -0.5), 34, -5)
    ponto(c, "cano", cano(r))
    ponto(c, "bate", V((-0.35, 0.35, 0.55)))
    pl.regista(c)
    assert b


def singularidade(c):
    b = pl.poe(c, ("elite", "ampara", "cabeca", dict(humor="inclina", pes="luta")), (-1.55, 0, 0.95), 180 + 62)
    r = pl.poe(c, ("eclipse", "ergue", None, dict(humor="orgulho", pes="aberto")), (1.75, 0, -1.2), 180 - 34)
    muralha(c, "bit", [(-0.55, 0.3, 0.55, 26), (0.05, -0.4, 1.15, -34), (-0.95, -0.7, 0.15, 12)], 0, 1.2)
    destrocos(c, "bit", (0.0, 0.9, 0.0), 22, 1.2, 8)
    pl.luzes(c)
    olha(c, (-0.10, 1.05, 5.0), (0.10, 1.28, -0.2), 35, -5)
    ponto(c, "buraco", V((0.45, 1.75, -0.8)))
    pl.regista(c)
    assert b and r


def raio_elite(c):
    b = pl.poe(c, ("elite", "mira", "punhos", dict(arma=1.0, humor="inclina", pes="luta")), (-1.35, 0, 1.25), -46)
    r = pl.poe(c, ("eclipse", "stop", None, dict(humor="recua", pes="aberto")), (1.75, 0, -2.0), 180 - 40)
    muralha(c, "eclipse", fileira(5, 2, -0.10, -1.10, 0.80, -0.62, 0.06, falta=((1, 0), (2, 0), (2, 1))), -14)
    destrocos(c, "eclipse", (0.95, 0.5, -1.0), 30, 1.3, 6)
    pl.luzes(c)
    olha(c, (-1.75, 1.35, 4.35), (0.30, 1.12, -0.70), 34, 4)
    ponto(c, "cano", cano(b))
    ponto(c, "bate", V((1.05, 1.25, -1.35)))
    pl.regista(c)
    assert r


def descontrolo(c):
    r = pl.poe(c, ("eclipse", "ampara", None, dict(humor="recua", pes="joelho", tira=("vazio", "orbita"))), (1.55, 0, 0.2), 180 - 60)
    muralha(c, "eclipse", [(-1.8, 0.5, 0.5, 30), (-1.0, -0.8, 1.6, -40), (0.9, -1.0, 1.9, 24), (-0.3, 0.9, 0.2, -16)], 0, 1.1)
    destrocos(c, "eclipse", (0.0, 1.2, 0.0), 36, 1.8, 9)
    pl.luzes(c)
    olha(c, (0.0, 0.85, 5.2), (0.05, 1.45, 0.0), 32, 4)
    ponto(c, "buraco", V((-0.15, 1.95, -0.6)))
    pl.regista(c)
    assert r


def engole(c):
    """O HÉLIO de braços abertos à frente do buraco, que lhe entra pelo sol do peito."""
    braco = lambda s_: dict(pulso=(s_ * 1.02, 1.78, -0.34), palma=(-s_ * 0.35, 0.15, -1), dedos=(s_ * 0.75, 0.75, -0.1), cotovelo=(s_ * 0.6, -1, 0.2), mao="aberta")
    r = pl.poe(c, ("helio", braco(1), braco(-1), dict(humor="orgulho", pes="aberto")), (0, 0, 0), 180)
    destrocos(c, "eclipse", (0.0, 1.5, -0.4), 26, 1.6, 12)
    pl.luzes(c, (-0.35, 0.62, 0.70), (0.85, 0.35, -0.35), chao=False)
    olha(c, (0.22, 1.02, 3.05), (0.0, 1.62, 0.0), 37, -4)
    m = r.osso("peito").lerp(r.osso("pescoco"), 0.62)
    ponto(c, "buraco", V((0.0, 1.98, -1.0)))
    ponto(c, "sol", V((m.x, m.y - 0.02, 0.30)))
    pl.regista(c)


# ---------------------------------------------------------------------------------------------------------------------
# A Taça, os interlúdios e os epílogos
# ---------------------------------------------------------------------------------------------------------------------
def moedas(c, n, centro, forca=1.0, semente=5, raio=(0.07, 0.12)):
    from mech_kit import lathe
    sorte = random.Random(semente)

    def faz(p):
        for _ in range(n):
            m = T(centro[0] + sorte.uniform(-1.2, 1.2) * forca, centro[1] + sorte.uniform(-0.5, 0.9) * forca, centro[2] + sorte.uniform(-0.5, 0.6) * forca) @ Matrix.Rotation(sorte.uniform(0, 6), 4, V((sorte.random(), sorte.random(), sorte.random() + 0.1)).normalized())
            r = sorte.uniform(*raio)
            lathe(p, "hazard", m, [(0.0, -0.012), (r, -0.012), (r, 0.012), (0.0, 0.012)], 24)
            lathe(p, "spark", m, [(r * 0.45, 0.014), (r * 0.70, 0.014)], 24)
    c.adereco("moedas", faz, {"hazard": "ffc23a", "spark": "fff0a0"}, "helio")


def tijolos_taca(c):
    muralha(c, "rosca", [(0.25, 0.3, 0.12, 16)], 24, 1.7)
    muralha(c, "broto", [(1.05, -0.35)], -10, 1.6)
    muralha(c, "bit", [(-0.65, -0.3)], 14, 1.6)
    destrocos(c, "rosca", (0.25, 0.6, 0.4), 16, 0.9, 4)
    moedas(c, 18, (0.35, 1.05, 0.25), 1.05)
    pl.luzes(c, (-0.45, 0.80, 0.55))
    olha(c, (0.25, 1.05, 3.6), (0.20, 0.72, 0.0), 40, -5)


def vulto_tribuna(c):
    import c00
    e = c00.vulto(c, "eclipse", **{**c00.DIREITO, "onde": (0.75, 0, 0), "vira": 172})
    pl.cabeca_de(c, e)
    c00.contraluz(c, False)
    olha(c, (0.0, 1.10, 6.2), (0.0, 1.45, 0.0), 44, 2)
    pl.regista(c)


def vulto_perto(c):
    import c00
    e = c00.vulto(c, "eclipse", **{**c00.DIREITO, "vira": 150, "cabeca": (-4, 6, 0)})
    pl.cabeca_de(c, e)
    c00.contraluz(c, False)
    pl.enquadra(c, e, "busto", 0.66, az=4, el=-8, rola=-4)
    pl.regista(c)


def _bancada(c, **k):
    import quarto as qt
    qt.bancada(c)
    if k.get("candeeiro", True):
        qt.candeeiro(c, (-0.86, 0.62))
        qt.livros(c, (-1.42, 0.50))
    return qt


def ferramentas(c, onde):
    """O braço do canhão aberto em cima da bancada, com parafusos e uma chave."""
    from magnus_novo import slab
    from mech_kit import lathe, mring
    y = 0.80

    def faz(p):
        m = T(onde[0], y + 0.075, onde[1]) @ R(78, "Y") @ R(90, "X")
        lathe(p, "shell", m, [(0.0, -0.26), (0.070, -0.26), (0.082, -0.10), (0.082, 0.02), (0.060, 0.03)], 20, arc=(0, 200))
        lathe(p, "metal", m, [(0.0, -0.20), (0.040, -0.20), (0.040, 0.26), (0.030, 0.26), (0.030, 0.0)], 20)
        for k in range(3):
            mring(p, "glow", m @ T(0, 0.05 + 0.065 * k, 0), 0.050, 0.013, 24, 8)
        lathe(p, "trim", m, [(0.046, 0.23), (0.062, 0.25), (0.062, 0.30), (0.046, 0.31)], 20)
        sorte = random.Random(3)
        for _ in range(11):
            lathe(p, "metal", T(onde[0] + sorte.uniform(-0.34, 0.36), y, onde[1] + sorte.uniform(-0.05, 0.26)), [(0.0, 0.0), (0.013, 0.0), (0.013, 0.010), (0.0, 0.010)], 6)
        k = T(onde[0] + 0.33, y + 0.008, onde[1] + 0.12) @ R(35, "Y")
        slab(p, "dark", k, (0.26, 0.014, 0.030), 0.005)
        mring(p, "dark", k @ T(0.15, 0, 0), 0.030, 0.011, 20, 6)
    return c.adereco("braco_aberto", faz, {"shell": "e9e4d6", "metal": "9aa6b4", "trim": "1f8f7a", "glow": "9ff6ff", "dark": "39424f"}, "caixa")


def _sentado(c, **p):
    import quarto as qt
    b = c.robo("bit")
    qt.sentado(b, **p)
    b.tamanho, b.pose_baixa = 1.0, False
    pl.cabeca_de(c, b)
    return b


LUZ_Q, AZUL_Q = (-0.72, 0.62, 0.30), (0.80, 0.25, -0.55)


def _fecha_quarto(c, sol=LUZ_Q, recorte=AZUL_Q, **p):
    import quarto as qt
    c.luz(sol, 0)
    c.luz(recorte, 1)
    qt.anota(c, **p)


def oficina_noite(c):
    import quarto as qt
    b = _sentado(c, tronco=(-12, 0, 0), cabeca=(-12, -4, 4), mao_d=dict(pulso=(0.14, 0.93, -0.46), palma=(0, -1, 0.1), dedos=(-0.4, -0.2, -1), cotovelo=(1, -0.1, 0.4)), dedos_d="segura")
    _bancada(c)
    qt.cadeira(c)
    ferramentas(c, (0.20, 0.62))
    qt.tele(c, (0.80, 0.55), -20)
    olha(c, (1.05, 1.62, 2.75), (0.08, 0.98, 0.22), 36, 2)
    _fecha_quarto(c)
    pl.regista(c)
    assert b


def oficina_braco(c):
    b = _sentado(c, tronco=(-16, 4, 0), cabeca=(-14, 6, 4), mao_d=dict(pulso=(0.10, 0.93, -0.50), palma=(0, -1, 0.1), dedos=(-0.4, -0.2, -1), cotovelo=(1, -0.1, 0.4)), dedos_d="segura",
                 mao_e=dict(pulso=(-0.32, 0.93, -0.48), palma=(0, -1, 0.1), dedos=(0.5, -0.2, -1), cotovelo=(-1, -0.1, 0.4)), dedos_e="segura")
    _bancada(c, candeeiro=False)
    ferramentas(c, (0.12, 0.64))
    olha(c, (0.62, 1.26, 1.75), (0.06, 1.02, 0.25), 40, -4)
    _fecha_quarto(c)
    pl.regista(c)
    assert b


def oficina_duvida(c):
    b = _sentado(c, tronco=(-14, 0, 0), pescoco=(-5, 0, 0), cabeca=(-8, 0, 7), mao_d=dict(pulso=(0.150, 1.040, -0.380), palma=(-0.7, 0.3, 0.6), dedos=(-0.35, 1, 0.10), cotovelo=(1, -1, 0.0)), dedos_d="punho")
    pl.enquadra(c, b, "cara", 0.40, az=14, el=2, rola=4, folga=1.25)
    _fecha_quarto(c, (0.10, 0.10, 1.0), (-0.90, 0.45, -0.20))
    pl.regista(c)


def oficina_tele(c):
    import quarto as qt
    b = _sentado(c, tronco=(-6, 10, 0), pescoco=(0, 8, 0), cabeca=(-10, 18, 5), mao_e=dict(pulso=(-0.36, 1.06, -0.42), palma=(0.5, 0.3, 0.8), dedos=(0.1, 0.9, -0.3), cotovelo=(-1, -0.7, 0.1)), dedos_e="segura")
    pl.adereco_na_mao(c, b, ".L", "telemovel", qt.telemovel, qt.TELE, (-0.046, -0.120, 0.0), (0, 0, 90), "salvo", 1.3)
    _bancada(c)
    ferramentas(c, (0.05, 0.66))
    olha(c, (1.30, 1.36, 1.85), (0.16, 1.06, 0.18), 41, -3)
    _fecha_quarto(c)
    ponto(c, "tele", b.mao(".L").translation)
    pl.regista(c)


def oficina_radio(c):
    from magnus_novo import slab
    from mech_kit import lathe, mtube
    _bancada(c, candeeiro=False)
    ferramentas(c, (0.42, 0.70))

    def radio(p):
        m = T(-0.22, 0.80, 0.52) @ R(14, "Y")
        slab(p, "rust", m @ T(0, 0.120, 0), (0.42, 0.24, 0.12), 0.030)
        slab(p, "dark", m @ T(-0.075, 0.120, 0.062), (0.20, 0.17, 0.006), 0.012)
        for k in range(6):
            slab(p, "metal", m @ T(-0.075, 0.060 + 0.024 * k, 0.067), (0.18, 0.008, 0.004), 0.001)
        slab(p, "glow", m @ T(0.115, 0.175, 0.062), (0.13, 0.045, 0.006), 0.004)
        for x in (0.075, 0.155):
            lathe(p, "metal", m @ T(x, 0.085, 0.060) @ R(90, "X"), [(0.0, 0.022), (0.026, 0.020), (0.030, 0.0)], 18)
        mtube(p, "metal", m @ T(0.17, 0.36, -0.02) @ R(-24, "Z"), 0.005, 0.30, 8)
        slab(p, "rust", m @ T(0, 0.262, 0), (0.20, 0.016, 0.030), 0.006)
    c.adereco("radio", radio, {"rust": "8c4a34", "dark": "2a1d1a", "metal": "c9b48a", "glow": "ffd27a"}, "caixa")
    olha(c, (0.18, 1.10, 1.55), (0.02, 0.90, 0.55), 44, -4)
    _fecha_quarto(c)
    c.info["livre"] = [c.no_ecra(V((-0.22, 0.92, 0.58)))]
    ponto(c, "radio", V((-0.30, 0.92, 0.60)))


def oficina_choque(c):
    b = _sentado(c, tronco=(8, 0, 0), pescoco=(3, 0, 0), cabeca=(4, 4, -4), mao_d=dict(pulso=(0.24, 1.30, -0.10), palma=(-1, 0.1, 0.1), dedos=(-0.30, 1, -0.10), cotovelo=(1, -0.5, -0.4)),
                 mao_e=dict(pulso=(-0.30, 1.10, -0.36), palma=(0.2, 0.1, -1), dedos=(-0.15, 1, -0.15), cotovelo=(-1, -0.8, 0.2)), dedos_e="aberta")
    pl.enquadra(c, b, "busto", 0.44, az=8, el=4, rola=-6)
    _fecha_quarto(c)
    pl.regista(c)


def pilotos_avariados(c):
    """O tabuleiro da enfermaria: três chips e os fios cortados."""
    import bit_novo as bn
    from cena_bd import C, Ci
    from magnus_novo import slab

    def tabuleiro(p):
        slab(p, "metal", T(0, 0, 0), (1.10, 0.030, 0.62), 0.012)
        for s in (-1, 1):
            slab(p, "metal", T(0, 0.030, s * 0.31), (1.12, 0.060, 0.020), 0.006)
            slab(p, "metal", T(s * 0.55, 0.030, 0), (0.020, 0.060, 0.62), 0.006)
        slab(p, "shell", T(0, 0.018, 0), (1.04, 0.006, 0.56), 0.002)
        sorte = random.Random(8)
        for k, cor in enumerate(("team", "hazard", "trim", "azul", "team", "hazard")):
            x, z = -0.42 + 0.17 * k, 0.16 * (1 if k % 2 else -1)
            pts = [V((x + sorte.uniform(-0.07, 0.07) * j, 0.035 + 0.045 * abs(math.sin(j * 1.4 + k)), z + 0.055 * j - 0.10)) for j in range(5)]
            bn.hose(p, pts, 0.012, cor, 10)
            bn.hose(p, [pts[-1], pts[-1] + V((0.004, 0.012, 0.045))], 0.005, "metal", 8)
    c.adereco("tabuleiro", tabuleiro, {"metal": "b9c6d6", "shell": "e6f2f8", "team": "e2474f", "hazard": "f0b43a", "trim": "2f9e8c", "azul": "3f7fe0"}, "caixa")
    for k, (x, z, g) in enumerate(((-0.30, -0.02, 14), (0.04, 0.06, -10), (0.36, -0.04, 24))):
        t = c.adereco("chip", chip, CHIP, "peca")
        t.matrix_world = C @ (T(x, 0.040, z) @ R(g, "Y") @ R(-90, "X") @ R(180, "Y") @ R(180, "Z") @ Matrix.Scale(2.0, 4)) @ Ci
        ponto(c, f"chip{k}", V((x, 0.06, z)))
    import bpy
    bpy.context.view_layer.update()
    pl.luzes(c, (-0.45, 0.80, 0.35), (0.85, 0.30, -0.45), chao=False)
    olha(c, (0.22, 0.95, 1.12), (0.02, 0.02, 0.0), 44, -7)


def chip_eclipse(c):
    e = pl.poe(c, ("eclipse", "mostra", None, dict(humor="inclina")), vira=180 - 16)
    poe_chip(c, e, tamanho=1.9)
    pl.luzes(c)
    pl.enquadra(c, e, "busto", 0.60, el=-6, rola=3)
    pl.regista(c)


def magnus_ajoelha(c):
    r = pl.poe(c, ("magnus", "peito", "punhos", dict(humor="abatido", pes="joelho")), vira=180 + 26)
    r.pose_baixa = True
    pl.luzes(c)
    pl.enquadra(c, r, "inteiro", 0.42, el=10)
    pl.regista(c)


def chip_mao(c):
    """A BATIDA com o chip que tirou do braço do BIT, os fios ainda pendurados."""
    a = pl.poe(c, ("batida", "mostra_lado", None, dict(humor="inclina")), vira=180 - 6)
    pl.luzes(c)
    pl.enquadra(c, a, "busto", 0.60, el=-5, rola=3)
    chip_a_vista(c, a, 1.7, True)
    pl.regista(c)


def chip_perto(c):
    from cena_bd import C, Ci
    import bit_novo as bn
    t = c.adereco("chip", chip, CHIP, "peca")
    t.matrix_world = C @ (R(200, "Y") @ R(12, "X")) @ Ci

    def fios(p):
        for k, cor in enumerate(("team", "hazard", "trim")):
            bn.hose(p, [V((0.06, -0.02 + 0.02 * k, 0.01)), V((0.12, -0.04 + 0.03 * k, 0.03)), V((0.20, -0.02 + 0.05 * k, 0.0)), V((0.34, -0.06 + 0.07 * k, 0.02))], 0.0070, cor, 10)
    c.adereco("fios", fios, {"team": "e2474f", "hazard": "f0b43a", "trim": "2f9e8c"}, "caixa")
    pl.luzes(c, (-0.55, 0.60, 0.55), (0.85, 0.30, -0.10), chao=False)
    olha(c, (0.02, 0.03, 0.44), (0.028, 0.004, 0.0), 50, -8)
    ponto(c, "chip", V((0, 0, 0.02)))


def chip_punho(c):
    b = pl.poe(c, ("bit", "punho", "punhos", dict(humor="firme")), vira=180 + 12)
    poe_chip(c, b, desloca=(-0.045, -0.115, -0.030), tamanho=1.15)
    pl.luzes(c)
    pl.enquadra(c, b, "busto", 0.44, el=-4, rola=-4)
    pl.regista(c)


def chip_mostra(c, quem):
    b, r = pl.dois(c, ("bit", "mostra_longe", "punhos", dict(humor="firme")), (quem, "cair" if quem == "helio" else "ampara", None if quem == "helio" else "punhos", dict(humor="inclina" if quem == "helio" else "abatido", **({} if quem == "helio" else {"pes": "joelho"}))),
                   sep=1.55, plano="meio" if quem == "helio" else "inteiro", giro=54, folga=0.98)
    chip_a_vista(c, b, 1.9 if quem == "helio" else 2.3)
    pl.regista(c)
    assert r


def elite_nasce(c):
    r = pl.poe(c, ("elite", "festa", "festa", dict(humor="orgulho", dy=0.40, pes="junto")), vira=184)
    pl.luzes(c, (0.0, 0.45, 0.85), (0.85, 0.35, -0.45))
    pl.enquadra(c, r, "inteiro", 0.5, el=-12, rola=-4)
    ponto(c, "sol", r.osso("peito").lerp(r.osso("pescoco"), 0.5))
    pl.regista(c)


def taca(p):
    from magnus_novo import slab
    from mech_kit import lathe, mring
    lathe(p, "hazard", T(0, 0, 0), [(0.0, 0.0), (0.110, 0.0), (0.110, 0.030), (0.050, 0.060), (0.034, 0.120), (0.044, 0.150), (0.120, 0.200), (0.165, 0.300), (0.172, 0.400), (0.160, 0.400), (0.150, 0.310), (0.0, 0.210)], 36)
    for s in (-1, 1):
        mring(p, "hazard", T(s * 0.190, 0.310, 0) @ R(90, "X"), 0.062, 0.015, 26, 8)
    slab(p, "team", T(0, 0.300, 0.158), (0.090, 0.090, 0.024), 0.012)
    lathe(p, "dark", T(0, -0.060, 0), [(0.0, 0.0), (0.130, 0.0), (0.120, 0.060), (0.0, 0.060)], 36)


def taca_ao_alto(c):
    r = pl.poe(c, ("elite", dict(pulso=(0.20, 2.02, -0.16), palma=(-1, 0.1, 0), dedos=(0, 1, 0), cotovelo=(1, 0.2, 0.2), mao="segura"),
                   dict(pulso=(-0.20, 2.02, -0.16), palma=(1, 0.1, 0), dedos=(0, 1, 0), cotovelo=(-1, 0.2, 0.2), mao="segura"), dict(humor="orgulho", pes="aberto")), vira=180)
    t = c.adereco("taca", taca, {"hazard": "ffcf3a", "team": "2fd0c0", "dark": "3a2a1a"}, "caixa")
    m = (r.mao(".R").translation + r.mao(".L").translation) / 2
    c.assenta(t, (m.x, m.y + 0.02, m.z), 0)
    t.scale = [k * 1.25 for k in t.scale]
    pl.luzes(c)
    olha(c, (0.35, 0.95, 4.6), (0.0, 1.62, 0.0), 38, -4)
    ponto(c, "taca", V((m.x, m.y + 0.35, m.z)))
    pl.regista(c)


def expulsos(c):
    import c00
    a = c00.vulto(c, "eclipse", acesos=("disco",), **{**c00.DIREITO, "onde": (0.55, 0, 0), "vira": -14, "cabeca": (-10, 0, 0)})
    b = c00.vulto(c, "magnus", acesos=(), **{**c00.PESADO, "onde": (-0.85, 0, 0.5), "vira": -4, "cabeca": (-14, 0, 0)})
    for r in (a, b):
        pl.cabeca_de(c, r)
    c00.contraluz(c)
    olha(c, (0.0, 1.35, 5.4), (0.0, 1.10, 0.0), 40, 3)
    pl.regista(c)


def devagar(c):
    from c01 import jatos, na_mota
    b, _ = na_mota(c, onde=(-0.65, 0.02, 0.25), vira=-116, deitado=-4, olhar=(-8, -18, 4), bacia_rot=(0, 0, 0), tronco=(0, -10, 0))
    b.tamanho = 1.0
    pl.cabeca_de(c, b)
    a = pl.poe(c, ("agente", dict(pulso=(0.40, 1.36, -0.50), palma=(-1, 0, 0), dedos=(0, 0.1, -1), cotovelo=(1, -0.8, 0.1), mao="polegar"), "anca", dict(humor="calmo", pes="aberto")), (1.45, 0, -0.75), 180 - 30)
    pl.luzes(c, (-0.50, 0.70, 0.58), (0.75, 0.40, -0.70))
    olha(c, (0.10, 1.42, 4.55), (0.16, 1.55, 0.0), 39, -2)
    jatos(c)
    pl.regista(c)
    assert a


def sol_negro(c):
    r = pl.poe(c, ("helio", "cair", None, dict(humor="abatido")), vira=180 - 14)
    pl.luzes(c, chao=False)
    p = r.osso("peito").lerp(r.osso("pescoco"), 0.62)
    olha(c, (p.x + 0.18, p.y + 0.10, p.z + 1.55), (p.x + 0.02, p.y + 0.06, p.z), 46, 5)
    ponto(c, "sol", V((p.x, p.y - 0.02, p.z + 0.30)))
    pl.regista(c)


# ---------------------------------------------------------------------------------------------------------------------
def __getattr__(nome):
    if "." not in nome:
        raise AttributeError(nome)
    chave, qual = nome.split(".")
    pagina = int(qual[1:3])
    filas = rt.CAPS[chave]["paginas"][pagina - 1]
    pts = grelha.reparte(filas)
    paineis = [q for f in filas for q in f[2]]
    k = int(qual[4:6]) - 1
    q = paineis[k]
    _, _, w, h = grelha.caixa(pts[k])
    if q["cena"] is None:
        raise SystemExit(f"{nome} é só cenário")

    @quadro(w, h)
    def faz(c):
        tipo, *resto = q["cena"]
        if tipo == "solo":
            pl.solo(c, resto[0], **resto[1])
        elif tipo == "dois":
            pl.dois(c, resto[0], resto[1], **resto[2])
        elif tipo == "ombro":
            pl.ombro(c, resto[0], resto[1], **resto[2])
        else:
            globals()[resto[0]](c, *resto[1])
        r = next((x for x in c.robos.values() if x.nome in ("bit", "elite") and x.arma_feita), None)
        if r is not None and "cano" not in c.info.get("mundo", {}):
            ponto(c, "cano", cano(r))
    return faz
