"""Capítulo 2 · UMA CHAMADA: o BIT, à noite, à bancada do quarto; a BATIDA ouve-se no telemóvel."""
from c01 import quadro
from c03 import cabeca, destrocos, muralha, filas, tiro
from mathutils import Vector as V
from quarto import TAMPO, anota, bancada, cadeira, candeeiro, livros, portatil, sentado, tele

CANDEEIRO, ECRA = (-0.72, 0.62, 0.30), (0.10, -0.05, 1.0)


def luzes(c, principal=CANDEEIRO, recorte=(0.80, 0.25, -0.55)):
    c.luz(principal, 0)
    c.luz(recorte, 1)


def mesa(c, tudo=True, vira=180, tel=(0.44, 0.60), tvira=-24, port=(-0.06, 0.70), abre=16):
    bancada(c)
    if port:
        portatil(c, port, vira, abre)
    if tel:
        tele(c, tel, tvira)
    if tudo:
        candeeiro(c, (-0.86, 0.62))
        livros(c, (-1.42, 0.50))


def toca(b, sfx, alvo, faz):
    """Põe a ponta do indicador no `alvo` (cena): mede o que falta e volta a posar. `faz(desvio)` posa com o pulso desviado."""
    from cena_bd import C
    d = V((0, 0, 0))
    for _ in range(3):
        faz(d)
        ponta = b.mao(sfx) @ V((-0.012, -0.176, -0.036))
        falta = alvo - ponta
        d += V((-falta.x, falta.y, -falta.z))               # (o BIT está virado ao contrário: vira=180)
    assert C is not None


@quadro(1080, 850)
def P01Q02(c):
    """De costas, da porta: a bancada e a janela são o cenário pintado."""
    b = c.robo("bit")
    sentado(b, cabeca=(-9, 5, 0), tronco=(-8, 0, 0))
    b.mostra(False, "coxa", "canela", "pe.", "dedos.", "bacia")
    c.luz((-0.62, 0.45, 0.65), 0)
    c.luz((0.45, 0.25, 0.85), 1)
    c.olha((0.10, 1.52, -3.05), (-0.13, 1.185, 0.0), 54)
    anota(c, bit=b.osso("cabeca"))


@quadro(1080, 800)
def P01Q03(c):
    """Grande plano: a cara nas mãos, à luz do portátil."""
    b = c.robo("bit")
    sentado(b, tronco=(-15, 0, 0), pescoco=(-6, 0, 0), cabeca=(-7, 0, 6),
            mao_d=dict(pulso=(0.170, 1.090, -0.345), palma=(-0.75, 0.2, 0.7), dedos=(-0.10, 1, 0.22), cotovelo=(1, -0.8, -0.1)),
            mao_e=dict(pulso=(-0.175, 1.080, -0.345), palma=(0.75, 0.2, 0.7), dedos=(0.10, 1, 0.22), cotovelo=(-1, -0.8, -0.1)))
    luzes(c, (0.10, 0.10, 1.0), (-0.90, 0.45, -0.20))
    o = b.osso("cabeca")
    c.olha((o.x + 0.22, o.y + 0.02, o.z + 1.25), (o.x + 0.02, o.y + 0.03, o.z), 46, rola=-3)
    anota(c, bit=o)


@quadro(1080, 830)
def P02Q01(c):
    """À bancada: os olhos fogem-lhe para o telemóvel."""
    b = c.robo("bit")
    sentado(b, tronco=(-8, 6, 0), pescoco=(0, 10, 0), cabeca=(-10, 22, 5),
            mao_e=dict(pulso=(-0.34, 0.905, -0.40), palma=(0, -1, 0.1), dedos=(-0.20, -0.10, -1), cotovelo=(-1, -0.2, 0.5)))
    mesa(c)
    cadeira(c)
    luzes(c)
    c.olha((1.62, 1.44, 2.32), (0.10, 1.03, 0.24), 41)
    anota(c, bit=b.osso("cabeca"), tele=V((0.44, TAMPO, 0.60)))


@quadro(1080, 640)
def P02Q02(c):
    """O indicador a chegar ao contacto da BATIDA, visto por ele."""
    b = c.robo("bit")
    mesa(c, tudo=False, tel=(0.40, 0.66), tvira=168, port=(-0.16, 0.86))
    alvo = V((0.415, TAMPO + 0.026, 0.585))
    toca(b, ".L", alvo, lambda d: sentado(b, tronco=(-8, 0, 0), dedos_e="toca",
                                         mao_e=dict(pulso=(-0.40 + d.x, 0.96 + d.y, -0.40 + d.z), palma=(0.15, -1, 0.0), dedos=(-0.02, -0.50, -1), cotovelo=(-1, 0.3, 0.4))))
    b.mostra(False, "cabeca", "pescoco", "capuz", "mochila")
    luzes(c, (-0.62, 0.70, 0.30))
    c.olha((0.28, 1.52, 0.10), (0.36, 0.83, 0.66), 44, rola=5)
    anota(c, dedo=alvo)


@quadro(1080, 880)
def P02Q03(c):
    """Rasante à bancada: o telemóvel enorme, o BIT debruçado a ouvir."""
    b = c.robo("bit")
    sentado(b, tronco=(-20, -8, 0), pescoco=(4, 8, 0), cabeca=(6, 14, 8), bacia_rot=(-8, 0, 0),
            mao_d=dict(pulso=(0.10, 0.880, -0.50), palma=(0, -1, 0.1), dedos=(-1, -0.05, -0.35), cotovelo=(1, -0.1, 0.4)),
            mao_e=dict(pulso=(-0.14, 0.900, -0.42), palma=(0, -1, 0.1), dedos=(1, -0.05, -0.35), cotovelo=(-1, -0.1, 0.4)))
    bancada(c, z1=1.30)
    tele(c, (0.50, 1.06), -30, 1.7)
    luzes(c)
    c.olha((0.86, 1.13, 1.64), (0.16, 1.02, 0.10), 33, rola=3)
    anota(c, bit=b.osso("cabeca"), tele=V((0.50, TAMPO, 1.06)))


@quadro(1080, 820)
def P03Q01(c):
    """Só a carteira: a mão na nuca e um sorriso envergonhado."""
    b = c.robo("bit")
    sentado(b, tronco=(2, -4, 3), pescoco=(-4, 0, 3), cabeca=(-5, 10, 8),
            mao_d=dict(pulso=(0.24, 1.250, 0.10), palma=(-0.6, 0.1, -0.8), dedos=(-0.7, 0.6, 0.2), cotovelo=(1, 0.2, -0.3)))
    luzes(c)
    o = b.osso("cabeca")
    c.olha((o.x + 0.42, o.y - 0.02, o.z + 1.60), (o.x - 0.02, o.y - 0.02, o.z), 44, rola=4)
    anota(c, bit=o)


@quadro(1080, 600)
def P03Q02(c):
    """O telemóvel, visto de cima, com o portátil a acender-se ao lado."""
    b = c.robo("bit")
    sentado(b, mao_e=dict(pulso=(-0.20, 0.900, -0.46), palma=(0, -1, 0.1), dedos=(-0.30, -0.10, -1), cotovelo=(-1, -0.2, 0.5)))
    mesa(c, tudo=False, tel=(0.46, 0.62), tvira=-16, port=(-0.08, 0.72))
    luzes(c, (-0.62, 0.70, 0.30))
    c.olha((0.66, 1.42, 1.36), (0.28, 0.80, 0.62), 47, rola=-4)
    anota(c, tele=V((0.46, TAMPO, 0.62)))


@quadro(1080, 960)
def P03Q03(c):
    """A Taça no ecrã, por cima do ombro dele."""
    b = c.robo("bit")
    sentado(b, onde=(0.50, 0, 0.02), tronco=(-4, -6, 0), cabeca=(-2, -20, 0), pescoco=(0, -10, 0))
    bancada(c)
    portatil(c, (-0.17, 0.70), 174, 12, 2.05)
    tele(c, (0.33, 0.44), 188)
    c.luz((-0.35, 0.25, 0.9), 0)
    c.luz((-0.90, 0.50, 0.10), 1)
    c.olha((0.16, 1.44, -1.10), (0.06, 1.09, 0.62), 34, rola=-3)
    anota(c, bit=b.osso("cabeca"), tele=V((0.33, TAMPO, 0.44)))


@quadro(1080, 780)
def P04Q01(c):
    """A Taça? As duas mãos à frente."""
    b = c.robo("bit")
    sentado(b, tronco=(7, 0, 0), pescoco=(3, 0, 0), cabeca=(4, 6, -5),
            mao_d=dict(pulso=(0.30, 1.16, -0.36), palma=(-0.2, 0.1, -1), dedos=(0.15, 1, -0.15), cotovelo=(1, -0.8, 0.2)), dedos_d="aberta",
            mao_e=dict(pulso=(-0.30, 1.14, -0.36), palma=(0.2, 0.1, -1), dedos=(-0.15, 1, -0.15), cotovelo=(-1, -0.8, 0.2)), dedos_e="aberta")
    luzes(c)
    o = b.osso("cabeca")
    c.olha((o.x + 0.10, o.y - 0.06, o.z + 1.70), (o.x, o.y - 0.03, o.z), 44, rola=-4)
    anota(c, bit=o)


@quadro(1080, 660)
def P04Q02(c):
    """A mão aberta, vista por ele."""
    b = c.robo("bit")
    sentado(b, mao_d=dict(pulso=(0.02, 1.060, -0.36), palma=(-0.05, 0.75, 0.66), dedos=(-0.10, 0.62, -0.78), cotovelo=(1, -0.6, 0.2)), dedos_d="aberta")
    b.mostra(False, "cabeca", "pescoco", "capuz", "mochila", "peito", "alcas")
    mesa(c, tudo=False, tel=(-0.36, 0.60), tvira=172, port=(0.06, 0.86))
    luzes(c, (-0.62, 0.70, 0.10))
    c.olha((0.10, 1.52, -0.02), (0.03, 1.02, 0.50), 36, rola=3)
    anota(c)


@quadro(1080, 860)
def P04Q03(c):
    """O canhão de fábrica e o portátil."""
    b = c.robo("bit")
    sentado(b, arma=1.0, tronco=(2, -10, -4), pescoco=(0, -8, 0), cabeca=(-4, -16, -6),
            mao_d=dict(pulso=(0.40, 1.22, -0.36), dedos=(0.30, 0.60, -0.55), cotovelo=(0.8, -1, 0.3)),
            mao_e=dict(pulso=(-0.26, 0.905, -0.42), palma=(0, -1, 0.1), dedos=(0.1, -0.10, -1), cotovelo=(-1, -0.2, 0.5)))
    mesa(c, tel=(0.70, 0.56), port=(0.30, 0.62), vira=160)
    luzes(c)
    c.olha((0.30, 1.28, 1.98), (-0.10, 1.17, 0.12), 42, rola=3)
    anota(c, bit=b.osso("cabeca"))


@quadro(1080, 880)
def P05Q01(c):
    """Tens cabeça: o telemóvel à frente, ele de queixo na mão."""
    b = c.robo("bit")
    sentado(b, tronco=(-17, 0, 0), pescoco=(4, 6, 0), cabeca=(4, 14, -9), bacia_rot=(-7, 0, 0),
            mao_d=dict(pulso=(0.150, 1.020, -0.400), palma=(-0.7, 0.3, 0.6), dedos=(-0.35, 1, 0.10), cotovelo=(1, -1, 0.0)), dedos_d="punho",
            mao_e=dict(pulso=(-0.12, 0.900, -0.46), palma=(0, -1, 0.1), dedos=(1, -0.05, -0.35), cotovelo=(-1, -0.1, 0.4)))
    bancada(c, z1=1.30)
    candeeiro(c, (-0.86, 0.62))
    livros(c, (-1.42, 0.50))
    tele(c, (0.62, 0.98), -46, 1.7)
    luzes(c)
    c.olha((1.20, 1.16, 1.52), (0.16, 1.02, 0.10), 36, rola=-2)
    anota(c, bit=b.osso("cabeca"), tele=V((0.62, TAMPO, 0.98)))


@quadro(1080, 900)
def P05Q02(c):
    """O que ele imagina: a muralha a desfazer-se e os créditos a voar."""
    from bit_novo import T
    from cena_bd import bn
    from mech_kit import lathe
    import random
    b = c.robo("bit")
    b.pose(onde=(-0.95, 0, 0.60), vira=-58, arma=1.0, bacia=(0, -0.09, 0), tronco=(-8, -12, 0), cabeca=(2, 10, 0), pe_d=(0.26, 0.13, 0.30, -22), pe_e=(-0.22, 0.13, -0.32, 8),
           mao_d=dict(pulso=(0.20, 1.34, -0.56), cotovelo=(1, -0.5, 0.3)), mao_e=dict(pulso=(-0.42, 1.10, -0.10), palma=(1, 0, 0.1), cotovelo=(-1, -0.3, 0.6)), dedos_e="punho")
    muralha(c, "batida", filas(3, 3, 1.30, -1.20, falta=((0, 1), (0, 2), (1, 1))), 90)
    destrocos(c, "batida", (1.25, 0.35, 0.05), 24, 1.5, 9)
    sorte = random.Random(5)

    def moedas(p):
        for _ in range(17):
            m = T(sorte.uniform(-0.2, 2.0), sorte.uniform(0.7, 2.5), sorte.uniform(-0.5, 1.0)) @ bn.Matrix.Rotation(sorte.uniform(0, 6), 4, V((sorte.random(), sorte.random(), sorte.random() + 0.1)).normalized())
            r = sorte.uniform(0.07, 0.12)
            lathe(p, "hazard", m, [(0.0, -0.012), (r, -0.012), (r, 0.012), (0.0, 0.012)], 24)
            lathe(p, "spark", m, [(r * 0.45, 0.014), (r * 0.70, 0.014)], 24)
    c.adereco("moedas", moedas, {"hazard": "ffc23a", "spark": "fff0a0"}, "helio")
    c.chao()
    luzes(c, (-0.45, 0.80, 0.55))
    c.olha((0.10, 1.05, 4.10), (0.16, 1.20, 0.0), 34, rola=-5)
    tiro(c, b, 3.2)
    anota(c, bit=b.osso("cabeca"))


@quadro(1080, 800)
def P05Q03(c):
    """E se eu fizer figura de parvo? O estádio inteiro a olhar para ele."""
    b = c.robo("bit")
    sentado(b, tronco=(-4, 0, 0), pescoco=(-3, 0, 0), cabeca=(-5, -4, -8),
            mao_d=dict(pulso=(0.10, 1.110, -0.34), palma=(-0.5, 0.1, 0.8), dedos=(-0.55, 0.85, 0.05), cotovelo=(1, -0.8, 0.1)),
            mao_e=dict(pulso=(-0.10, 1.090, -0.34), palma=(0.5, 0.1, 0.8), dedos=(0.55, 0.85, 0.05), cotovelo=(-1, -0.8, 0.1)))
    luzes(c, (0.10, 0.85, 0.50), (-0.80, 0.40, -0.45))
    o = b.osso("cabeca")
    c.olha((o.x - 0.16, o.y + 0.24, o.z + 1.70), (o.x, o.y - 0.01, o.z), 45, rola=5)
    anota(c, bit=o)


@quadro(1080, 850)
def P06Q01(c):
    """Então fazes figura de parvo com as propinas pagas: ele ri-se."""
    b = c.robo("bit")
    sentado(b, tronco=(7, 4, 3), pescoco=(5, 4, 0), cabeca=(9, 8, 8), bacia_rot=(2, 0, 0),
            mao_d=dict(pulso=(0.10, 1.000, -0.30), palma=(-0.4, -0.1, 0.9), dedos=(-1, 0.05, 0.1), cotovelo=(1, -0.6, 0.1)),
            mao_e=dict(pulso=(-0.34, 0.900, -0.42), palma=(0, -1, 0.1), dedos=(-0.20, -0.10, -1), cotovelo=(-1, -0.2, 0.5)))
    mesa(c, tel=(0.42, 0.72), tvira=-30, port=(-0.34, 0.72))
    cadeira(c)
    luzes(c)
    c.olha((1.05, 1.26, 2.20), (0.06, 1.10, 0.10), 43, rola=-3)
    anota(c, bit=b.osso("cabeca"), tele=V((0.42, TAMPO, 0.72)))


@quadro(1080, 830)
def P06Q02(c):
    """Da porta: levantou-se, de telemóvel na mão, a olhar para o mar."""
    b = c.robo("bit")
    b.pose(vira=196, tronco=(2, 0, 0), pescoco=(2, 0, 0), cabeca=(3, 10, 4), pe_d=(0.17, 0.13, 0.03, -12), pe_e=(-0.17, 0.13, -0.05, 12),
           mao_e=dict(pulso=(-0.18, 1.42, -0.36), palma=(0.45, 0.55, 0.7), dedos=(0.55, 0.75, -0.35), cotovelo=(-1, -0.7, 0.1)), dedos_e="segura",
           mao_d=dict(pulso=(0.42, 1.02, 0.02), palma=(-1, 0, 0.1), cotovelo=(1, -0.3, 0.6)))
    from quarto import TELE, telemovel
    t = c.adereco("telemovel", telemovel, TELE, "salvo")
    c.na_mao(t, b, ".L", (-0.046, -0.120, 0.0), (0, 0, 90))
    c.luz((-0.62, 0.45, 0.65), 0)
    c.luz((0.45, 0.25, 0.85), 1)
    c.olha((0.10, 1.52, -3.70), (0.02, 1.30, 0.0), 50)
    anota(c, bit=b.osso("cabeca"), tele=b.mao(".L").translation)


@quadro(1080, 800)
def P06Q03(c):
    """Está bem. Às nove."""
    b = c.robo("bit")
    b.pose(vira=164, tronco=(2, 6, 0), pescoco=(0, 0, 0), cabeca=(3, 6, 5),
           mao_d=dict(pulso=(0.27, 1.50, -0.40), palma=(-1, 0, 0.2), dedos=(0.0, 1, -0.05), cotovelo=(0.8, -1, 0.1)), dedos_d="punho")
    luzes(c, (-0.60, 0.55, 0.60))
    o = b.osso("cabeca")
    c.olha((o.x - 0.30, o.y - 0.12, o.z + 1.62), (o.x - 0.02, o.y - 0.05, o.z), 41, rola=-4)
    anota(c, bit=cabeca(c, b) and o)


@quadro(420, 420)
def RETRATO(c):
    """A cara da BATIDA, para o telemóvel."""
    a = c.robo("batida")
    a.pose(vira=168, tronco=(0, 6, 4), cabeca=(2, 6, 5))
    c.luz((-0.45, 0.80, 0.55), 0)
    c.luz((0.75, 0.40, -0.70), 1)
    o = a.osso("cabeca")
    c.olha((o.x + 0.10, o.y + 0.02, o.z + 1.05), (o.x, o.y + 0.03, o.z), 50)
