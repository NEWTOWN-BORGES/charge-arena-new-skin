"""Prólogo · NAS SOMBRAS: o ECLIPSE e o MAGNUS, em contraluz, no Posto Eclipse. Só se lhes veem os olhos."""
from c01 import quadro
from mathutils import Vector as V

ATRAS, LADO = (0.45, 0.42, -0.78), (-0.80, 0.40, -0.50)


def vulto(c, nome, asas=False, orbe=False, acesos=("cabeca", "disco"), **pose):
    """Um robô às escuras: as luzes do corpo apagam-se, ficam as da cabeça."""
    r = c.robo(nome)
    escuro = next(o.data.materials[0] for o in r.objs if o["peca"] == "peito" and o.name.split("__")[1].startswith("dark"))
    for o in r.objs:
        if o.name.split("__")[1].startswith("glow") and not o["peca"].startswith(acesos):
            o.data.materials[0] = escuro
    if nome == "eclipse":
        r.mostra(asas, "asa", "anel", "coroa")
        r.mostra(orbe, "vazio", "orbita")
    r.pose(**pose)
    return r


def contraluz(c, chao=True):
    if chao:
        c.chao()
    c.luz(ATRAS, 0)
    c.luz(LADO, 1)


def ponto(c, r, dx=0.0, dy=0.0):
    return c.no_ecra(r.osso("cabeca") + V((dx, dy, 0)))


# O ECLIPSE parado: direito, a capa a cair, a mão esquerda junto ao peito. O MAGNUS: largo, de punhos fechados.
DIREITO = dict(tronco=(2, 0, 0), pescoco=(-3, 0, 0), cabeca=(-3, 0, 0), pe_d=(0.17, 0.140, -0.02, -10), pe_e=(-0.17, 0.140, 0.06, 12),
               mao_d=dict(pulso=(0.52, 0.98, 0.02), palma=(-1, 0, 0.2), cotovelo=(1, -0.2, 0.5)), dedos_d="solta",
               mao_e=dict(pulso=(-0.50, 1.00, 0.00), palma=(1, 0, 0.2), cotovelo=(-1, -0.2, 0.5)), dedos_e="solta")
PESADO = dict(tronco=(-4, 0, 0), pescoco=(4, 0, 0), cabeca=(4, 0, 0), pe_d=(0.31, 0.172, -0.06, -16), pe_e=(-0.31, 0.172, 0.10, 18),
              mao_d=dict(pulso=(0.70, 0.74, -0.16), palma=(-1, 0, 0.2), cotovelo=(1, -0.2, 0.5)), dedos_d="punho",
              mao_e=dict(pulso=(-0.70, 0.74, -0.16), palma=(1, 0, 0.2), cotovelo=(-1, -0.2, 0.5)), dedos_e="punho")


GARRA = (((8, 46, 48), (14, 52, 52), (18, 56, 54), (22, 60, 56)), (14, 30), 0.25)


@quadro(1080, 860)
def P01Q02(c):
    """Frente a frente no pátio, com a luz da torre por trás."""
    m = vulto(c, "magnus", **{**PESADO, "onde": (-1.40, 0, -0.10), "vira": -112})
    e = vulto(c, "eclipse", **{**DIREITO, "onde": (0.95, 0, 0.0), "vira": 104})
    contraluz(c)
    c.olha((-0.20, 0.62, 7.0), (-0.20, 1.46, 0.0), 46)
    c.info["pontos"] = {"eclipse": ponto(c, e), "magnus": ponto(c, m)}


@quadro(1080, 800)
def P01Q03(c):
    """O perfil do ECLIPSE."""
    e = vulto(c, "eclipse", **{**DIREITO, "vira": 122, "cabeca": (2, 0, 0)})
    contraluz(c, False)
    o = e.osso("cabeca")
    c.olha((o.x - 0.62, o.y - 0.22, o.z + 1.75), (o.x - 0.20, o.y + 0.12, o.z), 46, rola=-3)
    c.info["pontos"] = {"eclipse": ponto(c, e)}


@quadro(1080, 860)
def P02Q01(c):
    """O MAGNUS, por cima do ombro do ECLIPSE."""
    m = vulto(c, "magnus", **{**PESADO, "onde": (-0.62, 0, -1.10), "vira": 200, "cabeca": (10, 6, 0)})
    e = vulto(c, "eclipse", **{**DIREITO, "onde": (0.86, 0, 1.05), "vira": 26})
    contraluz(c)
    c.olha((0.30, 1.62, 3.60), (-0.02, 1.30, -0.6), 38)
    c.info["pontos"] = {"magnus": ponto(c, m, 0, 0.05)}


@quadro(1080, 860)
def P02Q02(c):
    """O ECLIPSE enumera, por cima do ombro do MAGNUS: a garra aberta, a contar."""
    m = vulto(c, "magnus", **{**PESADO, "onde": (-0.95, 0, 1.10), "vira": -24})
    e = vulto(c, "eclipse", **{**DIREITO, "onde": (0.52, 0, -1.00), "vira": 164, "cabeca": (-6, 8, 0),
              "mao_e": dict(pulso=(-0.40, 1.52, -0.42), palma=(0.35, 0.1, -1), dedos=(-0.1, 1, -0.1), cotovelo=(-0.8, -1, 0.1)), "dedos_e": "aberta"})
    contraluz(c)
    c.olha((-0.10, 1.40, 3.70), (0.06, 1.62, -0.6), 38)
    c.info["pontos"] = {"eclipse": ponto(c, e, -0.1, 0.0)}


@quadro(1080, 640)
def P02Q03(c):
    """A garra fecha-se, recortada na luz."""
    e = vulto(c, "eclipse", **{**DIREITO, "vira": 180, "mao_e": dict(pulso=(-0.98, 1.66, -0.20), palma=(1, 0.05, -0.10), dedos=(0.10, 1, -0.05), cotovelo=(-0.3, -1, 0.1)), "dedos_e": GARRA})
    contraluz(c, False)
    o = e.mao(".L").translation
    c.olha((o.x + 0.10, o.y - 0.12, o.z + 1.15), (o.x - 0.10, o.y + 0.01, o.z), 50, rola=-5)


@quadro(1080, 720)
def P03Q01(c):
    """O MAGNUS ergue os olhos."""
    m = vulto(c, "magnus", **{**PESADO, "vira": 212, "pescoco": (8, 0, 0), "cabeca": (10, 0, 0)})
    contraluz(c, False)
    o = m.osso("cabeca")
    c.olha((o.x + 0.36, o.y - 0.30, o.z + 1.70), (o.x + 0.06, o.y + 0.08, o.z), 44, rola=3)
    c.info["pontos"] = {"magnus": ponto(c, m)}


@quadro(1080, 1000)
def P03Q02(c):
    """De baixo para cima: o ECLIPSE inteiro, de lâminas abertas e a noite na garra."""
    e = vulto(c, "eclipse", asas=True, orbe=True, acesos=("cabeca", "disco", "vazio", "orbita", "anel", "asa"), **{**DIREITO, "vira": 172, "tronco": (4, -6, 0), "cabeca": (-8, 4, 0),
              "mao_e": dict(pulso=(-0.52, 1.46, -0.36), palma=(0, 1, 0), dedos=(-0.2, 0.2, -1), cotovelo=(-0.9, -0.9, 0.1)), "dedos_e": None})
    contraluz(c, False)
    c.olha((-0.55, 0.58, 2.70), (0.05, 1.66, 0.0), 34, rola=-4)
    c.info["pontos"] = {"eclipse": ponto(c, e), "orbe": c.no_ecra(e.mao(".L").translation + V((0, 0.2, 0)))}
