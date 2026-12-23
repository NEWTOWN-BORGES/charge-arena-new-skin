"""Capítulo 1 · A MULTA: os quadros, com os robôs de agora."""
import math

from mathutils import Matrix, Vector as V


def quadro(w, h):
    def marca(f):
        f.tamanho = (w, h)
        return f
    return marca


def na_mota(cena, onde=(0, 0, 0), vira=0.0, inclina=(0, 0, 0), deitado=-34, olhar=(26, 0, 0), dedos="guiador", **mais):
    """O BIT montado: as ancas no banco, o tronco sobre o guiador e as mãos nos punhos."""
    mota = cena.mota(onde, vira, inclina)
    b = cena.robo("bit")
    m = b.mod
    punho = lambda s: dict(pulso=(s * 0.33, 1.205, -0.300), palma=(0, -1, -0.35), dedos=(0, -0.40, -1), cotovelo=(s * 0.9, -0.10, 0.35))
    b.pose(onde=onde, vira=vira, inclina=inclina, **{**dict(bacia=(0, 0.950 - m.HIP.y, 0.12 - m.HIP.z), bacia_rot=(-14, 0, 0), tronco=(deitado, 0, 0),
           pescoco=(olhar[0] * 0.5, olhar[1] * 0.4, 0), cabeca=(olhar[0] * 0.5, olhar[1] * 0.6, olhar[2]),
           pe_d=(0.27, 0.615, 0.19, -8, 8), pe_e=(-0.27, 0.615, 0.19, 8, 8), joelhos=(0.55, 0.55),
           mao_d=punho(1), mao_e=punho(-1), dedos_d=dedos, dedos_e=dedos), **mais})
    c = Matrix.Translation(V(onde)) @ cena.matriz((0, 0, 0), vira, inclina)
    ponto = lambda q: c @ V(q)
    cena.jatos = [(ponto((s * 0.263, 0.685, 0.955)), ponto((s * 0.31, 0.60, 1.95))) for s in (1, -1)]
    cena.discos = [ponto((0, 0.30, -0.60)), ponto((0, 0.30, 0.52))]
    return b, mota


def jatos(c):
    """Onde sai o fogo das turbinas e onde ficam os discos, no quadro."""
    c.info["jatos"] = [[c.no_ecra(a), c.no_ecra(b)] for a, b in c.jatos]
    c.info["discos"] = [c.no_ecra(p) for p in c.discos]


# ---------------------------------------------------------------------------------------------------------------------
# Adereços
# ---------------------------------------------------------------------------------------------------------------------
CORES = {"dark": "20283a", "shell": "e9edf2", "trim": "2c62e0", "metal": "aab6c6", "rubber": "0f121a", "glow": "8fe9ff", "hazard": "ffc93a", "label": "1c3a8c"}


def tablete(p):
    """O bloco das multas: ecrã para +Z, de pé."""
    from bit_novo import T
    from magnus_novo import slab
    slab(p, "dark", T(0, 0, 0), (0.200, 0.270, 0.020), 0.007)
    slab(p, "glow", T(0, 0.010, 0.0085), (0.172, 0.206, 0.006), 0.002)
    slab(p, "trim", T(0, 0.142, 0.002), (0.090, 0.026, 0.028), 0.006)
    slab(p, "metal", T(0, -0.118, 0.010), (0.040, 0.012, 0.004), 0.002)
    slab(p, "hazard", T(0, 0, -0.011), (0.140, 0.034, 0.004), 0.002)


def terminal(p):
    """O terminal de pagamento: ecrã para +Z, inclinado, com a ranhura e a risca de luz."""
    from bit_novo import T
    from faisca_novo import both, gem
    from magnus_novo import slab
    I = Matrix.Identity(4)
    gem(p, "dark", I, both([(0.052, 0.110, -0.018), (0.056, -0.120, -0.022), (0.050, -0.128, 0.010), (0.046, 0.116, 0.024), (0.056, 0.0, -0.020), (0.052, 0.080, 0.022)]), 0.008)
    gem(p, "shell", I, both([(0.060, 0.020, -0.012), (0.062, -0.090, -0.016), (0.056, -0.096, 0.004), (0.056, 0.026, 0.010)]), 0.004)
    slab(p, "glow", T(0, 0.045, 0.0235) @ Matrix.Rotation(math.radians(-2), 4, "X"), (0.080, 0.092, 0.005), 0.002)
    for j in range(3):
        for k in range(3):
            slab(p, "metal", T(-0.026 + 0.026 * k, -0.036 - 0.022 * j, 0.0165 - 0.002 * j), (0.018, 0.014, 0.006), 0.003)
    slab(p, "hazard", T(0, 0.104, 0.024), (0.070, 0.008, 0.004), 0.002)


# ---------------------------------------------------------------------------------------------------------------------
# Página 1
# ---------------------------------------------------------------------------------------------------------------------
@quadro(1080, 860)
def P01Q02(c):
    """A mota a planar pela Avenida, da esquerda para a direita, a inclinar-se na curva."""
    na_mota(c, vira=-126, inclina=(3, 0, -10), deitado=-46, olhar=(48, -10, 0))
    c.chao()
    c.luz((-0.50, 0.62, 0.66), 0)
    c.luz((0.75, 0.30, -0.75), 1)
    c.olha((0.95, 0.52, 3.20), (0.06, 0.88, 0.0), 44, rola=3)
    jatos(c)


@quadro(570, 750)
def P01Q03(c):
    """Grande plano: o vermelho do sinal na cara do BIT."""
    b, _ = na_mota(c, vira=-152, deitado=-30, olhar=(34, 4, -3))
    o = b.osso("cabeca")
    c.luz((-0.35, 0.80, 0.55), 0)
    c.luz((0.9, 0.15, 0.10), 1)
    c.olha((o.x + 0.58, o.y - 0.02, o.z + 0.98), (o.x - 0.005, o.y + 0.045, o.z), 50, rola=-5)


# ---------------------------------------------------------------------------------------------------------------------
# Página 2
# ---------------------------------------------------------------------------------------------------------------------
@quadro(1080, 1020)
def P02Q01(c):
    """Acelera: a mota vem para cima de quem lê, o nariz enorme, ele deitado sobre o guiador."""
    na_mota(c, vira=-153, inclina=(5, 0, -16), deitado=-52, olhar=(58, 2, 6))
    c.chao(-0.25)
    c.luz((-0.55, 0.70, 0.45), 0)
    c.luz((0.85, 0.25, -0.60), 1)
    c.olha((1.02, 0.50, 2.70), (0.20, 0.95, 0.20), 38, rola=-8)
    jatos(c)


@quadro(1080, 510)
def P02Q02(c):
    """O pirilampo acende-se."""
    a = c.robo("agente")
    a.pose(vira=168, cabeca=(6, 0, 0))
    c.info["sirene"] = 1.0
    c.luz((-0.45, 0.60, 0.65), 0)
    c.luz((0.80, 0.50, -0.40), 1)
    o = a.osso("cabeca", True)
    c.olha((o.x + 0.12, o.y - 0.07, o.z + 1.25), (o.x + 0.05, o.y - 0.040, o.z), 60, rola=-5)
    c.info["pontos"] = {"sirene": c.no_ecra(o + V((0, 0.07, 0)))}


@quadro(1080, 960)
def P02Q03(c):
    """O AGENTE manda parar, visto por cima do ombro do BIT."""
    na_mota(c, onde=(-0.72, 0.05, 0.55), vira=-14, inclina=(-7, 0, 4), deitado=-10, olhar=(6, -8, 0))
    a = c.robo("agente")
    a.pose(onde=(0.66, 0, -1.15), vira=164, bacia=(0.0, -0.02, 0), tronco=(-3, 6, 0), pescoco=(-2, 0, 0), cabeca=(-4, 6, 0), pe_d=(0.25, 0.142, -0.14, -12), pe_e=(-0.24, 0.142, 0.14, 18),
           mao_d=dict(pulso=(0.30, 1.50, -0.58), palma=(0, 0.02, -1), dedos=(0.06, 1, -0.10), cotovelo=(0.8, -0.8, 0.2)), dedos_d="stop",
           mao_e=dict(pulso=(-0.315, 1.02, -0.09), palma=(1, 0, 0.2), dedos=(0.6, -0.6, -0.3), cotovelo=(-1, 0.1, 0.4)), dedos_e="punho")
    c.info["sirene"] = 1.0
    c.chao()
    c.luz((-0.62, 0.62, 0.48), 0)
    c.luz((0.80, 0.45, -0.60), 1)
    c.olha((0.02, 1.52, 3.10), (0.02, 1.20, -0.4), 35)
    jatos(c)
    c.info["pontos"] = {"agente": c.no_ecra(a.osso("cabeca") + V((-0.05, 0.03, 0.12)))}


# ---------------------------------------------------------------------------------------------------------------------
# Página 3
# ---------------------------------------------------------------------------------------------------------------------
@quadro(1080, 810)
def P03Q01(c):
    """O BIT, ainda montado, a explicar-se com as duas mãos; o AGENTE ouve de bloco na mão."""
    b, _ = na_mota(c, onde=(-0.72, -0.02, 0.0), vira=-104, deitado=8, olhar=(-6, -8, 4), bacia_rot=(0, 0, 0), tronco=(8, -10, 0),
                   mao_d=dict(pulso=(0.34, 1.36, -0.40), palma=(-0.5, 0.85, 0.1), dedos=(0.55, 0.30, -0.8), cotovelo=(0.8, -0.9, 0.2)),
                   mao_e=dict(pulso=(-0.30, 1.40, -0.42), palma=(0.5, 0.85, 0.1), dedos=(-0.45, 0.35, -0.8), cotovelo=(-0.8, -0.9, 0.2)), dedos_d="aberta", dedos_e="aberta")
    a = c.robo("agente")
    a.pose(onde=(1.12, 0, -0.10), vira=128, bacia=(0.02, -0.01, 0), tronco=(-2, 8, 0), cabeca=(-6, 6, -3), pe_d=(0.22, 0.142, 0.02, -14), pe_e=(-0.20, 0.142, -0.04, 14),
           mao_d=dict(pulso=(0.10, 1.26, -0.42), palma=(-0.6, 0.2, 0.9), dedos=(-0.75, 0.1, -0.6), cotovelo=(1, -0.6, 0.1)), dedos_d="aponta",
           mao_e=dict(pulso=(-0.20, 1.20, -0.36), palma=(0.4, 0.8, 0.3), dedos=(0.7, 0.15, -0.7), cotovelo=(-1, -0.5, 0.1)), dedos_e="segura")
    t = c.adereco("bloco", tablete, CORES)
    c.na_mao(t, a, ".L", (-0.050, -0.110, 0.0), (0, -90, 0))
    c.info["sirene"] = 0.7
    c.chao()
    c.luz((-0.50, 0.70, 0.58), 0)
    c.luz((0.75, 0.40, -0.70), 1)
    c.olha((0.12, 1.32, 4.70), (0.12, 1.31, 0.0), 40)
    jatos(c)
    c.info["pontos"] = {"bit": c.no_ecra(b.osso("cabeca") + V((0.10, 0.02, 0.1))), "agente": c.no_ecra(a.osso("cabeca") + V((-0.10, 0.02, 0.1)))}


@quadro(1080, 810)
def P03Q02(c):
    """De baixo para cima: o AGENTE lê a multa."""
    a = c.robo("agente")
    a.pose(onde=(0, 0, 0), vira=162, tronco=(-2, -4, 0), pescoco=(-8, 0, 0), cabeca=(-14, 10, 0),
           mao_d=dict(pulso=(0.30, 1.23, -0.40), palma=(-0.55, -0.2, 0.8), dedos=(-0.86, 0.42, -0.10), cotovelo=(1, -0.6, 0.2)), dedos_d="aponta",
           mao_e=dict(pulso=(-0.16, 1.22, -0.42), palma=(0.45, 0.78, 0.45), dedos=(0.72, 0.30, -0.55), cotovelo=(-1, -0.5, 0.1)), dedos_e="segura")
    t = c.adereco("bloco", tablete, CORES)
    c.na_mao(t, a, ".L", (-0.052, -0.115, 0.0), (0, -90, 0))
    c.info["sirene"] = 0.9
    c.luz((-0.62, 0.55, 0.56), 0)
    c.luz((0.80, 0.50, -0.60), 1)
    c.olha((-0.42, 0.98, 1.62), (0.06, 1.56, 0.0), 30, rola=4)
    c.info["pontos"] = {"agente": c.no_ecra(a.osso("cabeca") + V((-0.06, 0.02, 0.1)))}


@quadro(1080, 790)
def P03Q03(c):
    """Oitocentos? Os olhos abrem-se e as mãos vão à cabeça."""
    b = c.robo("bit")
    b.pose(vira=170, tronco=(4, 0, 0), pescoco=(4, 0, 0), cabeca=(4, 4, 5),
           mao_d=dict(pulso=(0.205, 1.795, -0.030), palma=(-1, 0.1, 0.1), dedos=(-0.30, 1, -0.10), cotovelo=(1, -0.5, -0.4)),
           mao_e=dict(pulso=(-0.245, 1.780, -0.050), palma=(1, 0.1, 0.1), dedos=(0.35, 1, -0.10), cotovelo=(-1, -0.5, -0.4)), dedos_d="solta", dedos_e="solta")
    o = b.osso("cabeca")
    c.luz((-0.45, 0.75, 0.60), 0)
    c.luz((0.85, 0.30, -0.45), 1)
    c.olha((o.x + 0.10, o.y + 0.16, o.z + 1.46), (o.x + 0.01, o.y + 0.105, o.z), 50, rola=3)
    c.info["pontos"] = {"bit": c.no_ecra(o + V((0.02, 0.0, 0.1)))}


# ---------------------------------------------------------------------------------------------------------------------
# Página 4
# ---------------------------------------------------------------------------------------------------------------------
@quadro(1080, 840)
def P04Q01(c):
    """O AGENTE estende o terminal, de cabeça inclinada; o BIT baixa os olhos."""
    b, _ = na_mota(c, onde=(-0.70, -0.02, 0.05), vira=-108, deitado=-6, olhar=(-20, -4, 6), bacia_rot=(0, 0, 0), tronco=(-6, -4, 0),
                   mao_d=dict(pulso=(0.32, 1.03, -0.10), palma=(-0.3, -1, 0), dedos=(-0.2, -0.3, -1), cotovelo=(0.9, -0.2, 0.5)),
                   mao_e=dict(pulso=(-0.26, 1.10, -0.16), palma=(0.3, -1, 0), dedos=(0.2, -0.3, -1), cotovelo=(-0.9, -0.2, 0.5)), dedos_d="solta", dedos_e="solta")
    a = c.robo("agente")
    a.pose(onde=(0.86, 0, -0.10), vira=118, tronco=(-8, 6, 0), pescoco=(-4, 0, 4), cabeca=(-8, 4, 10), pe_d=(0.20, 0.142, 0.02, -12), pe_e=(-0.20, 0.142, -0.06, 14),
           mao_d=dict(pulso=(0.10, 1.34, -0.56), palma=(-0.75, 0.55, 0.25), dedos=(-0.15, 0.25, -1), cotovelo=(0.9, -0.8, 0.1)), dedos_d="segura",
           mao_e=dict(pulso=(-0.42, 0.98, -0.02), palma=(1, 0, 0.1), cotovelo=(-0.8, -0.6, 0.6)), dedos_e="solta")
    t = c.adereco("terminal", terminal, CORES)
    c.na_mao(t, a, ".R", (-0.048, -0.130, 0.0), (0, -90, 0))
    t.scale = [k * 1.35 for k in t.scale]
    c.info["sirene"] = 0.35
    c.chao()
    c.luz((-0.55, 0.66, 0.56), 0)
    c.luz((0.75, 0.40, -0.70), 1)
    c.olha((0.08, 1.50, 3.20), (0.06, 1.43, 0.0), 42)
    c.info["pontos"] = {"agente": c.no_ecra(a.osso("cabeca") + V((-0.10, 0.02, 0.1))), "bit": c.no_ecra(b.osso("cabeca"))}


@quadro(1080, 530)
def P04Q02(c):
    """O dedo do BIT no ecrã do terminal."""
    from cena_bd import C, Ci
    t = c.adereco("terminal", terminal, CORES)
    # O terminal deitado, virado para quem lê; as mãos vêm dos dois lados.
    m = Matrix.Translation(V((0, 0, 0))) @ Matrix.Rotation(math.radians(14), 4, "Y") @ Matrix.Rotation(math.radians(-34), 4, "X")
    t.matrix_world = C @ m @ Ci
    alvo = m @ V((0.010, 0.050, 0.030))
    b = c.robo("bit")
    b.mostra(False, "cabeca", "pescoco", "capuz", "mochila", "ventoinha", "helice", "peito", "alcas", "cintura", "bacia", "coxa", "canela", "pe", "dedos.")
    b.pose(vira=0, mao_d=dict(pulso=(0.30, 1.30, -0.30), palma=(-0.55, -0.80, -0.2), dedos=(-0.82, -0.36, -0.44), cotovelo=(1, 0.2, 0.3)), dedos_d="toca")
    ponta = b.mao(".R") @ V((-0.012, -0.176, -0.036))
    b.arm.location += (C @ (alvo - ponta).to_4d()).to_3d() if False else (C.to_3x3() @ (alvo - ponta))
    a = c.robo("agente")
    a.mostra(False, "cabeca", "pescoco", "peito", "cintura", "bacia", "coxa", "canela", "pe", "dedos.", "ombro", "braco")
    a.pose(vira=0, mao_e=dict(pulso=(-0.30, 1.30, -0.30), palma=(0.35, 0.25, 0.9), dedos=(0.88, 0.40, -0.05), cotovelo=(-1, -0.4, 0.1)), dedos_e="segura")
    a.mostra(False, "palma.R", "dedo0", "x") if False else None
    for o in a.objs:
        if o["peca"].endswith(".R"):
            o.hide_render = True
    for o in b.objs:
        if o["peca"].endswith(".L"):
            o.hide_render = True
    centro = a.mao(".L") @ V((-0.050, -0.110, 0.0))
    a.arm.location += C.to_3x3() @ ((m @ V((0.0, -0.045, -0.030))) - centro)
    import bpy
    bpy.context.view_layer.update()
    c.luz((-0.40, 0.70, 0.65), 0)
    c.luz((0.80, 0.30, -0.50), 1)
    c.olha((0.02, 0.10, 0.80), (0.012, 0.004, 0.0), 58, rola=-5)
    c.info["pontos"] = {"dedo": c.no_ecra(alvo)}


@quadro(1080, 1040)
def P04Q03(c):
    """A Universidade à noite: o BIT sentado no muro, de cotovelos nos joelhos e a olhar para o chão."""
    from bit_novo import T
    from magnus_novo import slab

    def muro(p):
        slab(p, "shell", T(0, 0.205, 0.16), (2.60, 0.41, 0.52), 0.020)
        slab(p, "metal", T(0, 0.432, 0.15), (2.72, 0.056, 0.60), 0.014)
        for x in (-0.86, 0.0, 0.86):
            slab(p, "dark", T(x, 0.200, -0.103), (0.010, 0.400, 0.006), 0.001)

    c.adereco("muro", muro, {"shell": "c9c2b8", "metal": "e2dccf", "dark": "4a4654"})
    b = c.robo("bit")
    m = b.mod
    b.pose(onde=(0.0, 0, 0.0), vira=170, bacia=(0, 0.565 - m.HIP.y, -0.02), bacia_rot=(-8, 0, 0), tronco=(-24, 0, 0), pescoco=(-6, 0, 0), cabeca=(-8, 3, 7),
           pe_d=(0.20, 0.13, -0.46, -14), pe_e=(-0.21, 0.13, -0.52, 16), joelhos=(0.30, 0.30),
           mao_d=dict(pulso=(0.115, 0.665, -0.560), palma=(-0.5, -0.9, 0.2), dedos=(-0.35, -0.75, -0.5), cotovelo=(1, 0.1, 0.5)),
           mao_e=dict(pulso=(-0.115, 0.650, -0.575), palma=(0.5, -0.9, 0.2), dedos=(0.35, -0.75, -0.5), cotovelo=(-1, 0.1, 0.5)), dedos_d="solta", dedos_e="solta")
    c.chao()
    c.luz((-0.55, 0.72, 0.42), 0, macia=1.2)
    c.luz((0.62, 0.42, -0.72), 1)
    c.olha((-0.30, 0.86, 4.05), (0.02, 1.46, 0.0), 42)
