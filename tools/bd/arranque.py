"""O ecrã de entrada: os doze robôs de agora num cartaz, em traço de BD."""
from c01 import quadro
from mathutils import Vector as V


def poe(c, nome, x, cabeca_y, z, tam, vira=180, acao=False, **pose):
    """Um robô com a cabeça à altura `cabeca_y`, do tamanho pedido; `z` só diz quem fica à frente."""
    r = c.robo(nome)
    if acao:
        r.em_acao()
    else:
        r.pose(**pose)
    topo = r.osso("cabeca").y
    r.coloca((x, cabeca_y - topo * tam, z), vira, tamanho=tam)
    return r


@quadro(1080, 2340)
def cartaz(c):
    poe(c, "eclipse", 0.00, 3.72, -6.0, 1.95, 184, acao=True)
    poe(c, "helio", -0.70, 2.98, -4.0, 1.12, 160, acao=True)
    poe(c, "magnus", 0.82, 2.78, -3.4, 1.12, 204, arma=1.0, mao_d=dict(pulso=(0.72, 0.98, -0.52), cotovelo=(1, -0.3, 0.3)))
    poe(c, "faisca", 0.36, 3.02, -4.4, 1.00, 200, arma=1.0, tronco=(-4, 10, 0), mao_d=dict(pulso=(0.30, 1.55, -0.55), cotovelo=(1, -0.3, 0.3)))
    poe(c, "rosca", -1.00, 2.36, -2.6, 1.00, 158, arma=1.0, mao_d=dict(pulso=(0.46, 1.10, -0.40), cotovelo=(1, -0.3, 0.3)))
    poe(c, "bigorna", -0.52, 2.30, -1.8, 1.00, 166, arma=1.0, mao_d=dict(pulso=(0.60, 1.02, -0.36), cotovelo=(1, -0.3, 0.3)))
    poe(c, "salvo", 0.66, 2.24, -1.6, 1.04, 196, arma=1.0, mao_d=dict(pulso=(0.60, 0.86, -0.40), cotovelo=(1, -0.3, 0.3)))
    poe(c, "orbita", 0.62, 1.74, 0.2, 0.95, 196, mao_d=dict(pulso=(0.44, 0.96, -0.26), cotovelo=(1, -0.3, 0.3)))
    poe(c, "batida", -0.50, 1.80, 0.4, 0.98, 166, arma=1.0, mao_d=dict(pulso=(0.34, 1.20, -0.36), cotovelo=(1, -0.5, 0.2)), dedos_e=None)
    poe(c, "gancho", 0.80, 1.30, 1.0, 0.96, 200, arma=1.0, mao_d=dict(pulso=(0.46, 0.84, -0.30), cotovelo=(1, -0.3, 0.3)))
    poe(c, "broto", -0.84, 1.16, 1.0, 1.00, 160, arma=1.0, mao_d=dict(pulso=(0.38, 0.70, -0.28), cotovelo=(1, -0.3, 0.3)))
    b = poe(c, "bit", 0.0, 2.16, 1.8, 1.02, 172, arma=1.0, tronco=(-2, -10, 0), cabeca=(2, 10, 3), bacia=(0, -0.05, 0), pe_d=(0.26, 0.13, 0.10, -20), pe_e=(-0.24, 0.13, -0.14, 14),
            mao_d=dict(pulso=(0.43, 1.02, -0.20), cotovelo=(1, -0.1, 0.5)), mao_e=dict(pulso=(-0.41, 0.985, -0.10), palma=(1, 0, 0.1), cotovelo=(-1, -0.2, 0.5)), dedos_e="punho")
    c.info["sirene"] = 0
    c.luz((-0.50, 0.70, 0.60), 0)
    c.luz((0.85, 0.35, -0.60), 1)
    c.olha((0.0, 2.30, 12.0), (0.0, 2.28, 0.0), 178)
    c.info["pontos"] = {"eclipse": c.no_ecra(c.robos["eclipse"].osso("cabeca"))}
    o = c.robos["orbita"]
    m = o.mod
    centro = o.mundo(m.BUBBLE)
    borda = o.mundo(m.BUBBLE + V((0, m.BUBBLE_R, 0)))
    c.info["bolha"] = [c.no_ecra(centro), c.no_ecra(borda)]
    assert b


@quadro(1080, 2340)
def duelo(c):
    """O BIT de baixo, de canhão apontado; o ECLIPSE de cima, enorme, de espada feita."""
    e = c.robo("eclipse")
    e.em_acao((0.34, 1.62, -3.2), 192, 1.42)
    b = c.robo("bit")
    b.pose(arma=1.0, vira=-152, tronco=(6, 14, -4), pescoco=(8, 0, 0), cabeca=(12, 10, 0), bacia=(0, -0.10, 0), bacia_rot=(0, 0, 3), pe_d=(0.30, 0.13, -0.20, -14), pe_e=(-0.26, 0.13, 0.22, 26),
           mao_d=dict(pulso=(0.34, 1.78, -0.44), cotovelo=(1, -0.6, 0.1)), mao_e=dict(pulso=(-0.44, 1.12, 0.10), palma=(1, 0, 0.1), cotovelo=(-1, -0.3, 0.6)), dedos_e="punho")
    b.coloca((-0.34, 0.42, 1.4), -152, tamanho=1.22)
    c.luz((-0.50, 0.60, 0.62), 0)
    c.luz((0.70, 0.70, -0.45), 1)
    c.olha((-0.10, 1.70, 11.0), (0.0, 2.42, 0.0), 152)
    c.info["pontos"] = {"eclipse": c.no_ecra(e.osso("cabeca")), "bit": c.no_ecra(b.osso("cabeca")), "cano": c.no_ecra(b.osso("mao.R", True))}
