"""Capítulo 3 · O TREINO: os quadros, com os robôs de agora."""
import math
import random

from c01 import quadro
from mathutils import Matrix, Vector as V

SOL = (-0.45, 0.80, 0.55)
RECORTE = (0.75, 0.40, -0.70)
CORAL, CIANO = "ef4a55", "35c9e8"
TIJOLO = {"batida": {"dark": "232a36", "team": CORAL, "metal": "9aa6b4", "shell": "f0f2f4", "trim": "d8333f"},
          "bit": {"dark": "232a36", "team": CIANO, "metal": "9aa6b4", "shell": "e9e4d6", "trim": "1f8f7a", "rubber": "11151d", "glow": "9ff6ff", "hazard": "ff9a3a"}}


def luzes(c):
    c.luz(SOL, 0)
    c.luz(RECORTE, 1)


def muralha(c, quem, lugares, vira=0.0, tam=1.45):
    """Os tijolos do jogo, um em cada lugar (x, z), cada um com o seu traço."""
    import bpy
    import tijolos
    import bit_novo as bn
    import robos_bd as rb
    model = bn.Model()
    tijolos.TIJOLOS[quem](model.part("tijolo", None))
    molde = bn.make_objects(model, rb.paleta("mota" if quem == "bit" else "adereco", TIJOLO[quem]))      # (as cores vão pelo número do robô)
    for k, (x, z) in enumerate(lugares):
        raiz = bpy.data.objects.new("tijolo", None)
        bpy.context.collection.objects.link(raiz)
        for m in molde:
            ob = bpy.data.objects.new(m.name, m.data)
            bpy.context.collection.objects.link(ob)
            ob.parent = raiz
            ob["peca"], ob["robo"] = "tijolo", "adereco"
            ob.pass_index = 5 + 8 * (k % 20 + 2)
        from cena_bd import C, Ci
        raiz.matrix_world = C @ (Matrix.Translation(V((x, 0, z))) @ Matrix.Rotation(math.radians(vira), 4, "Y") @ Matrix.Scale(tam, 4)) @ Ci
    for m in molde:
        m.hide_render = True
    bpy.context.view_layer.update()


def filas(cols, linhas, x0, z0, dx=0.86, dz=0.52, falta=()):
    return [(x0 + dx * i, z0 + dz * j) for j in range(linhas) for i in range(cols) if (i, j) not in falta]


def destrocos(c, quem, onde, n=16, forca=1.0, semente=3):
    """Pedaços de tijolo pelo ar."""
    from bit_novo import T
    from magnus_novo import slab
    sorte = random.Random(semente)
    papeis = ["team", "shell", "dark", "trim"]

    def pedacos(p):
        for _ in range(n):
            a, r = sorte.uniform(0, 2 * math.pi), sorte.uniform(0.25, 1.15) * forca
            y = sorte.uniform(0.05, 0.95) * forca
            m = T(onde[0] + math.cos(a) * r, onde[1] + y, onde[2] + math.sin(a) * r * 0.7) @ Matrix.Rotation(sorte.uniform(0, 6), 4, V((sorte.random(), sorte.random(), sorte.random() + 0.1)).normalized())
            k = sorte.uniform(0.05, 0.15)
            slab(p, sorte.choice(papeis), m, (k * sorte.uniform(0.8, 1.6), k * sorte.uniform(0.5, 1.0), k * sorte.uniform(0.4, 0.9)), 0.006)
    c.adereco("destrocos", pedacos, TIJOLO[quem])


def postes(c, z=0.0, meia=1.55, cor=CORAL, x=0.0, vira=0.0):
    """Os dois postes da baliza; a cúpula desenha-se na tinta (c.info["baliza"])."""
    from bit_novo import T
    from mech_kit import lathe

    def poste(p):
        for s in (-1, 1):
            b = T(s * meia, 0, 0)
            lathe(p, "dark", b, [(0.17, 0.0), (0.17, 0.10), (0.12, 0.16)], 16)
            lathe(p, "metal", b, [(0.095, 0.10), (0.095, 0.62), (0.12, 0.66), (0.12, 0.74), (0.0, 0.78)], 16)
            lathe(p, "team", b, [(0.104, 0.30), (0.104, 0.46)], 16)
    ob = c.adereco("postes", poste, {"dark": "232a36", "metal": "c3ccd6", "team": cor})
    c.assenta(ob, (x, 0, z), vira)
    r = Matrix.Rotation(math.radians(vira), 3, "Y")
    c.info.setdefault("baliza", []).append([list(V((x, 0, z))), list(r @ V((1, 0, 0))), meia, cor])


def para(robo_onde, vira, p):
    """Um ponto do mundo no referencial de um robô."""
    return tuple(Matrix.Rotation(math.radians(-vira), 3, "Y") @ (V(p) - V(robo_onde)))


def tiro(c, r, alcance=8.0):
    """Do cano para a frente: guarda os dois pontos do disparo."""
    a, b = r.osso("antebraco.R"), r.osso("mao.R", True)
    d = (b - a).normalized()
    c.info["tiro"] = [list(b + d * 0.24), list(b + d * alcance)]


def cabeca(c, r, dx=0.0, dy=0.02):
    return c.no_ecra(r.osso("cabeca") + V((dx, dy, 0.1)))


# As poses do BIT e da BATIDA, para usar de pé em qualquer sítio.
BIT = {
    "alcas": dict(tronco=(3, -4, -4), cabeca=(-4, -8, -5), pe_d=(0.19, 0.13, 0.03, -16), pe_e=(-0.16, 0.13, -0.05, 12),
                  mao_d=dict(pulso=(0.235, 1.355, -0.245), palma=(-0.35, 0, 1), dedos=(-0.75, 0.55, -0.1), cotovelo=(0.8, -0.8, 0.15)),
                  mao_e=dict(pulso=(-0.50, 1.06, -0.12), palma=(1, 0, 0.2), cotovelo=(-0.8, -0.6, 0.6)), dedos_d="punho", dedos_e="solta"),
    "punho": dict(tronco=(-4, 8, 0), pescoco=(-2, 0, 0), cabeca=(-2, 4, 6),
                  mao_d=dict(pulso=(0.30, 1.52, -0.42), palma=(-1, 0, 0.2), dedos=(0.0, 1, -0.05), cotovelo=(0.8, -1, 0.1)), dedos_d="punho",
                  mao_e=dict(pulso=(-0.46, 1.02, -0.10), palma=(1, 0, 0.2), cotovelo=(-0.9, -0.5, 0.5)), dedos_e="punho"),
    "mira": dict(arma=1.0, bacia=(0, -0.07, 0), tronco=(-7, -12, 0), pescoco=(2, 0, 0), cabeca=(4, 10, 0), pe_d=(0.24, 0.13, 0.28, -22), pe_e=(-0.21, 0.13, -0.28, 8),
                 mao_d=dict(pulso=(0.22, 1.36, -0.56), cotovelo=(1, -0.5, 0.3)),
                 mao_e=dict(pulso=(0.05, 1.20, -0.40), palma=(0.5, 0.85, 0.1), dedos=(0.6, 0.2, -0.8), cotovelo=(-1, -0.6, 0.1)), dedos_e="segura"),
    "nuca": dict(tronco=(2, 4, 3), pescoco=(-4, 0, 3), cabeca=(-6, 8, 8), pe_d=(0.18, 0.13, 0.03, -14), pe_e=(-0.17, 0.13, -0.05, 14),
                 mao_d=dict(pulso=(0.24, 1.70, 0.10), palma=(-0.6, 0.1, -0.8), dedos=(-0.7, 0.6, 0.2), cotovelo=(1, 0.2, -0.3)), dedos_d="solta",
                 mao_e=dict(pulso=(-0.50, 1.04, -0.12), palma=(1, 0, 0.2), cotovelo=(-0.8, -0.6, 0.6)), dedos_e="solta"),
    "dedo": dict(tronco=(0, -6, -2), cabeca=(2, -6, -5),
                 mao_d=dict(pulso=(0.34, 1.56, -0.34), palma=(-0.35, 0.05, -1), dedos=(0.05, 1, -0.05), cotovelo=(0.9, -0.9, 0.1)), dedos_d="aponta",
                 mao_e=dict(pulso=(-0.42, 1.00, -0.02), palma=(1, 0, 0.2), cotovelo=(-0.9, -0.3, 0.7)), dedos_e="punho"),
    "baixo": dict(tronco=(-9, 0, 0), pescoco=(-10, 0, 0), cabeca=(-14, 4, 6), pe_d=(0.14, 0.13, 0.02, -8), pe_e=(-0.14, 0.13, -0.03, 8),
                  mao_d=dict(pulso=(0.36, 0.92, -0.14), palma=(-1, 0, 0.1), cotovelo=(0.8, -0.3, 0.6)), dedos_d="solta",
                  mao_e=dict(pulso=(-0.36, 0.92, -0.14), palma=(1, 0, 0.1), cotovelo=(-0.8, -0.3, 0.6)), dedos_e="solta"),
}
PRANCHA = dict(pulso=(-0.215, 0.905, -0.045), palma=(0.9, -0.1, 0.35), dedos=(0.55, -0.55, -0.35), cotovelo=(-1, 0.1, 0.35))
BATIDA = {
    "aponta": dict(bacia=(0.02, -0.012, 0), tronco=(0, -8, 5), cabeca=(0, -6, 4), pe_d=(0.16, 0.108, 0.02, -14), pe_e=(-0.16, 0.108, -0.06, 20),
                   mao_d=dict(pulso=(0.56, 1.36, -0.24), palma=(-0.2, 0.3, -1), dedos=(1, 0.10, -0.25), cotovelo=(0.6, -0.9, 0.3)), dedos_d="aponta", mao_e=PRANCHA, dedos_e="segura"),
    "abre": dict(bacia=(0.01, -0.01, 0), tronco=(-3, 4, 3), pescoco=(-2, 0, 0), cabeca=(-2, 4, 5), pe_d=(0.17, 0.108, 0.03, -16), pe_e=(-0.16, 0.108, -0.06, 18),
                 mao_d=dict(pulso=(0.46, 1.20, -0.34), palma=(0.0, 1, -0.2), dedos=(0.75, 0.15, -0.6), cotovelo=(0.6, -1, 0.1)), dedos_d="aberta", mao_e=PRANCHA, dedos_e="segura"),
    "susto": dict(bacia=(0.02, -0.05, 0.05), tronco=(8, 6, 4), pescoco=(4, 0, 0), cabeca=(4, 6, 6), pe_d=(0.20, 0.108, 0.10, -18), pe_e=(-0.18, 0.108, -0.10, 14),
                  mao_d=dict(pulso=(0.44, 1.46, -0.30), palma=(-0.3, 0.1, -1), dedos=(0.2, 1, -0.1), cotovelo=(0.9, -0.9, 0.2)), dedos_d="aberta", mao_e=dict(PRANCHA, pulso=(-0.40, 1.10, -0.20)), dedos_e="segura"),
    "ri": dict(bacia=(0.02, -0.01, 0), tronco=(7, 6, 6), pescoco=(4, 0, 2), cabeca=(9, 6, 9), pe_d=(0.16, 0.108, 0.02, -14), pe_e=(-0.16, 0.108, -0.06, 20),
               mao_d=dict(pulso=(0.10, 1.12, -0.32), palma=(-0.4, -0.1, 0.9), dedos=(-1, 0.05, 0.1), cotovelo=(1, -0.6, 0.1)), dedos_d="solta", mao_e=PRANCHA, dedos_e="segura"),
    "mira": dict(arma=1.0, bacia=(0, -0.10, 0), tronco=(-9, -12, 0), pescoco=(4, 0, 0), cabeca=(5, 10, 0), pe_d=(0.24, 0.108, 0.32, -24), pe_e=(-0.20, 0.108, -0.32, 6),
                 mao_d=dict(pulso=(0.20, 1.24, -0.54), cotovelo=(1, -0.5, 0.3)), mao_e=dict(PRANCHA, pulso=(-0.42, 1.02, 0.06)), dedos_e="segura"),
    "ceu": dict(bacia=(0.02, -0.01, 0), tronco=(3, -4, 5), pescoco=(4, 0, 0), cabeca=(4, -8, 4), pe_d=(0.16, 0.108, 0.02, -14), pe_e=(-0.16, 0.108, -0.06, 20),
                mao_d=dict(pulso=(0.44, 1.62, -0.20), palma=(-0.3, 0.0, -1), dedos=(0.35, 1, -0.15), cotovelo=(0.9, -0.8, 0.2)), dedos_d="aponta", mao_e=PRANCHA, dedos_e="segura"),
}


@quadro(1080, 860)
def P01Q01(c):
    """Encontram-se na meta: a BATIDA de mão na anca, a acenar; o BIT de mãos nas alças da mochila."""
    a = c.robo("batida")
    a.pose(onde=(0.62, 0, 0), vira=-152, bacia=(0.030, -0.012, 0), bacia_rot=(0, 0, -5), tronco=(0, 6, 7), pescoco=(0, 0, 2), cabeca=(2, 10, 6),
           pe_d=(0.150, 0.108, 0.02, -14), pe_e=(-0.165, 0.108, -0.08, 22),
           mao_d=dict(pulso=(0.40, 1.58, -0.18), palma=(-0.1, 0.1, -1), dedos=(0.18, 1, -0.05), cotovelo=(0.9, -0.5, 0.2)),
           mao_e=dict(pulso=(-0.215, 0.905, -0.045), palma=(0.9, -0.1, 0.35), dedos=(0.55, -0.55, -0.35), cotovelo=(-1, 0.1, 0.35)),
           dedos_d="aberta", dedos_e="segura")
    b = c.robo("bit")
    b.pose(onde=(-0.66, 0, 0.10), vira=148, bacia=(-0.02, -0.012, 0), bacia_rot=(0, 0, 3), tronco=(3, -4, -4), pescoco=(-3, 0, 0), cabeca=(-4, -8, -5),
           pe_d=(0.19, 0.13, 0.03, -16), pe_e=(-0.16, 0.13, -0.05, 12),
           mao_d=dict(pulso=(0.235, 1.355, -0.245), palma=(-0.35, 0, 1), dedos=(-0.75, 0.55, -0.1), cotovelo=(0.8, -0.8, 0.15)),
           mao_e=dict(pulso=(-0.50, 1.06, -0.12), palma=(1, 0, 0.2), cotovelo=(-0.8, -0.6, 0.6)),
           dedos_d="punho", dedos_e="solta")
    c.chao()
    c.luz(SOL, 0)
    c.luz((0.75, 0.40, -0.70), 1)
    c.olha((0.0, 1.18, 4.75), (0.0, 1.16, 0.0), 42)
    c.info["pontos"] = {"batida": c.no_ecra(a.osso("cabeca") + V((-0.06, 0.02, 0.1))), "bit": c.no_ecra(b.osso("cabeca") + V((0.05, 0.02, 0.1)))}


@quadro(1080, 760)
def P01Q02(c):
    """A BATIDA mostra-lhe a arena: a muralha e a baliza dela atrás."""
    a = c.robo("batida")
    a.pose(onde=(0.66, 0, 0.25), vira=-166, **BATIDA["aponta"])
    muralha(c, "batida", filas(4, 3, -3.05, -3.2))
    postes(c, -4.9, 1.75, x=-1.75)
    c.chao()
    luzes(c)
    c.olha((0.10, 1.34, 2.75), (-0.05, 1.12, 0.0), 36)
    c.info["pontos"] = {"batida": cabeca(c, a, -0.08)}


@quadro(1080, 800)
def P02Q01(c):
    """O BIT cerra o punho."""
    b = c.robo("bit")
    b.pose(vira=166, **BIT["punho"])
    luzes(c)
    o = b.osso("cabeca")
    c.olha((o.x - 0.30, o.y - 0.02, o.z + 1.62), (o.x + 0.14, o.y - 0.02, o.z), 44, rola=-4)
    c.info["pontos"] = {"bit": cabeca(c, b, 0.05, 0.10)}


@quadro(1080, 800)
def P02Q02(c):
    """Dispara: o canhão enorme para o lado de quem lê."""
    b = c.robo("bit")
    b.pose(vira=-138, **BIT["mira"])
    c.chao()
    luzes(c)
    c.olha((0.75, 1.02, 2.45), (0.22, 1.22, 0.0), 33, rola=-7)
    tiro(c, b, 6.0)


def _impacto(c, falta, olho, alvo, lente, rola, forca, semente):
    muralha(c, "batida", filas(5, 3, -1.72, -0.75, falta=falta))
    destrocos(c, "batida", (0.0, 0.20, 0.10), 26, forca, semente)
    postes(c, -3.1, 1.75)
    c.chao()
    luzes(c)
    c.olha(olho, alvo, lente, rola=rola)
    c.info["alvo"] = [0.0, 0.42, 0.12]


@quadro(1080, 830)
def P02Q03(c):
    """O raio parte o primeiro tijolo."""
    _impacto(c, {(2, 2)}, (-1.55, 0.95, 2.35), (0.05, 0.42, -0.10), 32, 6, 1.05, 3)


@quadro(1080, 820)
def P03Q01(c):
    """Por cima do ombro do BIT: a bala ressalta no rail."""
    b = c.robo("bit")
    b.pose(onde=(-0.30, 0, 0), vira=24, **BIT["mira"])
    a = c.robo("batida")
    a.pose(onde=(1.35, 0, -8.6), vira=172, **{**BATIDA["susto"], "dedos_d": "stop"})
    muralha(c, "batida", filas(5, 3, -0.60, -7.6, falta={(1, 2)}))
    postes(c, -10.2, 1.9, x=1.1)
    c.chao()
    luzes(c)
    c.olha((0.62, 1.80, 1.75), (0.10, 1.08, -4.0), 31)
    tiro(c, b, 3.0)


@quadro(1080, 760)
def P03Q02(c):
    """Entra na baliza: a cúpula ondula."""
    muralha(c, "batida", [(-2.05, 0.95), (2.15, 1.10), (1.35, 1.65)], tam=1.35)
    destrocos(c, "batida", (-0.7, 0.0, 1.0), 9, 0.7, 8)
    postes(c, -0.6, 1.85)
    c.chao()
    luzes(c)
    c.olha((-0.85, 0.82, 4.0), (0.0, 0.84, 0.0), 36, rola=-3)


@quadro(1080, 790)
def P03Q03(c):
    """A BATIDA nem a viu passar."""
    a = c.robo("batida")
    a.pose(vira=160, **BATIDA["susto"])
    luzes(c)
    c.olha((-0.42, 1.32, 1.92), (0.02, 1.32, 0.0), 40, rola=5)
    c.info["pontos"] = {"batida": cabeca(c, a)}


@quadro(1080, 850)
def P04Q01(c):
    """Outra vez, a deslizar para o lado, visto do chão."""
    b = c.robo("bit")
    b.pose(vira=-136, inclina=(0, 0, -7), **{**BIT["mira"], "bacia": (0.02, -0.17, 0), "pe_d": (0.44, 0.13, 0.22, -30), "pe_e": (-0.24, 0.13, -0.26, 10),
           "mao_d": dict(pulso=(0.24, 1.30, -0.58), cotovelo=(1, -0.6, 0.3))})
    c.chao()
    luzes(c)
    c.olha((0.75, 0.45, 2.55), (0.30, 1.02, 0.0), 29, rola=-9)
    tiro(c, b, 6.0)


@quadro(1080, 700)
def P04Q02(c):
    """Mais um buraco na muralha."""
    _impacto(c, {(2, 2), (2, 1), (1, 2), (3, 2)}, (1.75, 1.02, 2.35), (-0.05, 0.40, -0.20), 33, -6, 1.2, 12)


@quadro(1080, 860)
def P04Q03(c):
    """A cúpula parte-se: dois a zero."""
    muralha(c, "batida", [(-2.25, 0.85), (2.20, 1.05)], tam=1.35)
    destrocos(c, "batida", (0.4, 0.0, 1.2), 12, 0.9, 21)
    postes(c, -0.6, 1.85)
    c.chao()
    luzes(c)
    c.olha((0.55, 0.55, 3.9), (0.0, 0.98, 0.0), 34, rola=4)


@quadro(1080, 850)
def P05Q01(c):
    """Ela não acredita."""
    a = c.robo("batida")
    a.pose(onde=(0.60, 0, 0), vira=-150, **BATIDA["abre"])
    b = c.robo("bit")
    b.pose(onde=(-0.62, 0, 0.05), vira=150, **BIT["nuca"])
    c.chao()
    luzes(c)
    c.olha((0.0, 1.36, 3.35), (0.0, 1.22, 0.0), 42)
    c.info["pontos"] = {"batida": cabeca(c, a, -0.05), "bit": cabeca(c, b)}


@quadro(1080, 720)
def P05Q02(c):
    """É só geometria."""
    b = c.robo("bit")
    b.pose(vira=162, **BIT["dedo"])
    luzes(c)
    o = b.osso("cabeca")
    c.olha((o.x - 0.10, o.y - 0.02, o.z + 1.75), (o.x + 0.02, o.y - 0.03, o.z), 42)
    c.info["pontos"] = {"bit": cabeca(c, b, 0.05, 0.10)}


@quadro(1080, 830)
def P05Q03(c):
    """A BATIDA ri-se."""
    a = c.robo("batida")
    a.pose(vira=172, **BATIDA["ri"])
    luzes(c)
    c.olha((0.30, 1.30, 1.95), (0.02, 1.30, 0.0), 40, rola=-4)
    c.info["pontos"] = {"batida": cabeca(c, a)}


@quadro(1080, 850)
def P06Q01(c):
    """Aponta para a arena, lá em cima."""
    a = c.robo("batida")
    a.pose(onde=(0.62, 0, 0.10), vira=-162, **BATIDA["ceu"])
    b = c.robo("bit")
    b.pose(onde=(-0.70, 0, -0.10), vira=148, **BIT["alcas"])
    c.chao()
    luzes(c)
    c.olha((0.10, 1.02, 3.30), (0.0, 1.32, 0.0), 38, rola=2)
    c.info["pontos"] = {"batida": cabeca(c, a, -0.05), "bit": cabeca(c, b)}


@quadro(1080, 720)
def P06Q02(c):
    """O BIT hesita."""
    b = c.robo("bit")
    b.pose(vira=148, **BIT["nuca"])
    luzes(c)
    o = b.osso("cabeca")
    c.olha((o.x + 0.16, o.y - 0.06, o.z + 1.70), (o.x + 0.06, o.y - 0.05, o.z), 42, rola=3)
    c.info["pontos"] = {"bit": cabeca(c, b, -0.02, 0.08)}


@quadro(1080, 850)
def P06Q03(c):
    """De costas, a olhar a arena: a mão dela no ombro dele."""
    b = c.robo("bit")
    ob, vb = (-0.40, 0, 0.0), -6
    b.pose(onde=ob, vira=vb, **{**BIT["alcas"], "cabeca": (10, -6, 0), "tronco": (4, 0, 0)})
    oa, va = (0.42, 0, 0.06), 10
    ombro = para(oa, va, b.osso("braco.L") + V((0.0, 0.05, 0.0))) if False else para(oa, va, b.osso("braco.R") + V((0.02, 0.10, 0.02)))
    a = c.robo("batida")
    a.pose(onde=oa, vira=va, bacia=(-0.02, -0.01, 0), tronco=(3, 6, -3), cabeca=(12, 8, 0), pe_d=(0.15, 0.108, 0.02, -12), pe_e=(-0.15, 0.108, -0.04, 14),
           mao_e=dict(pulso=(ombro[0] + 0.04, ombro[1] + 0.05, ombro[2] + 0.02), palma=(0, -1, 0), dedos=(-1, -0.1, 0.0), cotovelo=(-0.4, -1, 0.3)), dedos_e="solta",
           mao_d=dict(pulso=(0.36, 0.95, -0.06), palma=(-1, 0, 0.1), cotovelo=(0.8, -0.4, 0.5)), dedos_d="solta")
    c.chao()
    luzes(c)
    c.olha((0.05, 1.20, 3.10), (0.02, 1.34, 0.0), 38)
    c.info["pontos"] = {"batida": cabeca(c, a)}


# ---------------------------------------------------------------------------------------------------------------------
# O extra: a derrota no treino
# ---------------------------------------------------------------------------------------------------------------------
@quadro(1080, 900)
def D01Q01(c):
    """Os dois a disparar ao mesmo tempo, vistos de lado."""
    b = c.robo("bit")
    b.pose(onde=(-2.55, 0, 0.35), vira=-96, **BIT["mira"])
    a = c.robo("batida")
    a.pose(onde=(2.55, 0, -0.15), vira=88, **BATIDA["mira"])
    muralha(c, "bit", [(-1.35 + 0.44 * i, -0.75 + 0.80 * j) for i in range(2) for j in range(3)], 90)
    muralha(c, "batida", [(0.95 + 0.44 * i, -0.75 + 0.80 * j) for i in range(2) for j in range(3)], 90)
    c.chao()
    luzes(c)
    c.olha((-0.3, 1.55, 6.4), (0.0, 1.02, 0.0), 34, rola=-3)
    p = [r.osso("mao.R", True) for r in (b, a)]
    c.info["tiros"] = [[list(p[0]), [2.4, p[0].y - 0.25, -0.35]], [list(p[1]), [-1.1, 0.45, 0.1]]]


@quadro(1080, 660)
def D01Q02(c):
    """A BATIDA dispara a seringa."""
    a = c.robo("batida")
    a.pose(vira=138, **BATIDA["mira"])
    c.chao()
    luzes(c)
    c.olha((-0.85, 1.02, 2.30), (-0.18, 1.08, 0.0), 33, rola=7)
    tiro(c, a, 6.0)


@quadro(1080, 860)
def D01Q03(c):
    """A muralha do BIT desfaz-se e a cúpula dele leva o segundo."""
    muralha(c, "bit", filas(5, 3, -1.72, -0.75, falta={(2, 2), (2, 1), (1, 2), (3, 2), (2, 0)}))
    destrocos(c, "bit", (0.0, 0.20, 0.10), 26, 1.25, 5)
    postes(c, -3.1, 1.75, cor=CIANO)
    c.chao()
    luzes(c)
    c.olha((1.35, 0.98, 2.55), (0.0, 0.52, -0.30), 32, rola=-6)
    c.info["alvo"] = [0.0, 0.42, 0.12]


@quadro(1080, 850)
def D02Q01(c):
    """Para uma estreia…"""
    a = c.robo("batida")
    a.pose(onde=(0.62, 0, 0), vira=-146, **BATIDA["abre"])
    b = c.robo("bit")
    b.pose(onde=(-0.62, 0, 0.05), vira=158, **BIT["baixo"])
    c.chao()
    luzes(c)
    c.olha((0.0, 1.30, 3.35), (0.0, 1.20, 0.0), 42)
    c.info["pontos"] = {"batida": cabeca(c, a, -0.05), "bit": cabeca(c, b)}


@quadro(1080, 700)
def D02Q02(c):
    """Perdi."""
    b = c.robo("bit")
    b.pose(vira=168, **BIT["baixo"])
    luzes(c)
    o = b.osso("cabeca")
    c.olha((o.x - 0.32, o.y - 0.10, o.z + 1.50), (o.x + 0.02, o.y - 0.03, o.z), 44, rola=-3)
    c.info["pontos"] = {"bit": cabeca(c, b, 0.02, 0.06)}


@quadro(1080, 880)
def D02Q03(c):
    """A mão no ombro, de frente."""
    b = c.robo("bit")
    b.pose(onde=(-0.42, 0, 0.0), vira=172, **{**BIT["baixo"], "cabeca": (-4, -14, -3), "pescoco": (-3, 0, 0), "tronco": (-3, -4, 0)})
    oa, va = (0.42, 0, -0.04), -168
    ombro = para(oa, va, b.osso("braco.L") + V((0.0, 0.10, 0.02)))
    a = c.robo("batida")
    a.pose(onde=oa, vira=va, bacia=(0.02, -0.01, 0), tronco=(-2, -6, 4), cabeca=(-3, -16, 6), pe_d=(0.15, 0.108, 0.02, -12), pe_e=(-0.15, 0.108, -0.04, 14),
           mao_d=dict(pulso=(ombro[0] - 0.04, ombro[1] + 0.05, ombro[2]), palma=(0, -1, 0), dedos=(1, -0.1, 0.0), cotovelo=(0.4, -1, 0.3)), dedos_d="solta", mao_e=PRANCHA, dedos_e="segura")
    c.chao()
    luzes(c)
    c.olha((0.02, 1.34, 2.60), (0.0, 1.28, 0.0), 42)
    c.info["pontos"] = {"batida": cabeca(c, a), "bit": cabeca(c, b)}
