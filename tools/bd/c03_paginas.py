"""As seis páginas do capítulo 3 · O TREINO e as duas do EXTRA · DERROTA ALTERNATIVA."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from c01_paginas import arte
from pagina import Pagina

Q = "c03-"
LASER = dict(cor=(200, 255, 255), base=(40, 175, 235), sombra=(20, 50, 110))
FOGO = dict(cor=(255, 232, 120), base=(255, 92, 40))
GOLO = dict(cor=(255, 246, 190), base=(255, 176, 30), sombra=(130, 40, 20))


def tres(p, nomes, altos, s1, s2):
    """Três quadros de cima a baixo com as calhas inclinadas (`s`: quanto a direita fica mais abaixo do que a esquerda).
    Cada desenho tem a altura `altos`; o que sobra reparte-se pelos três. Devolve onde começa cada desenho."""
    h1, h2, h3 = altos
    folga = h1 + h2 + h3 - (2340 + abs(s1) + abs(s2) - 36)
    if folga < 0:
        raise SystemExit(f"{nomes}: faltam {-folga} px")
    corte = lambda baixo, s: (baixo - max(s, 0), baixo - max(-s, 0))                        # (à esquerda, à direita)
    a = corte(h1 - folga // 3, s1)
    y2 = min(a) + 18
    b = corte(y2 + h2 - folga // 3, s2)
    y3 = 2340 - h3
    p.quadro(Q + nomes[0], [(0, 0), (1080, 0), (1080, a[1]), (0, a[0])], onde=(0, 0))
    p.quadro(Q + nomes[1], [(0, a[0] + 18), (1080, a[1] + 18), (1080, b[1]), (0, b[0])], onde=(0, y2))
    p.quadro(Q + nomes[2], [(0, b[0] + 18), (1080, b[1] + 18), (1080, 2340), (0, 2340)], onde=(0, y3))
    return 0, y2, y3


def p1():
    p = Pagina()
    p.quadro(arte("circuito-aurora-dia-1", 1080, 830), [(0, 0), (1080, 0), (1080, 716), (0, 792)], onde=(0, 0))
    p.quadro(Q + "P01Q01", [(0, 810), (1080, 734), (1080, 1536), (0, 1590)], onde=(0, 732))
    p.quadro(Q + "P01Q02", [(0, 1608), (1080, 1554), (1080, 2340), (0, 2340)], onde=(0, 1580))
    p.titulo("CAPÍTULO 3", "O TREINO", 48, 96)
    p.legenda("Circuito Aurora, 09:00 do dia seguinte.", 1040, 610, 430, ancora="dir")
    p.balao("A horas, BIT. Já ganhaste uma.", 812, 850, 360, (742, 1000))
    p.balao("Não comeces.", 158, 1096, 300, (316, 1026), tam=36)
    p.balao("Circuito Aurora. É aqui que os pilotos treinam. Parte a minha muralha e marca na minha baliza.", 338, 1752, 560, (786, 1792))
    return p


def p2():
    p = Pagina()
    _, b, c = tres(p, ("P02Q01", "P02Q02", "P02Q03"), (800, 800, 830), -58, 58)
    p.balao("Dois golos e ganhas. Hoje vou devagar. É para aprenderes.", 262, 128, 400, (-30, 330))
    p.balao("Muralha. Bola. Baliza. Dois golos. Vamos a isso.", 806, 596, 420, (552, 372))
    p.som("PIU! PIU! PIU!", 770, b + 590, 118, -9, **LASER)
    p.som("CRAAC!", 770, c + 700, 170, -7, **FOGO)
    return p


def p3():
    p = Pagina()
    _, b, c = tres(p, ("P03Q01", "P03Q02", "P03Q03"), (820, 760, 790), 30, -30)
    p.som("TCHIM!", 860, 300, 104, -12, **LASER)
    p.som("GOLO!", 330, b + 590, 190, -6, **GOLO)
    p.legenda("BIT 1 · BATIDA 0", 1040, b + 596, 420, ancora="dir")
    p.som("?!", 850, c + 210, 150, 10, **FOGO)
    return p


def p4():
    p = Pagina()
    _, b, c = tres(p, ("P04Q01", "P04Q02", "P04Q03"), (850, 700, 860), -48, 48)
    p.legenda("Outra vez. Com calma.", 40, 40, 460)
    p.som("BUM!", 820, b + 560, 180, -7, **FOGO)
    p.som("GOLO!", 560, c + 740, 230, -5, **GOLO)
    p.legenda("BIT 2 · BATIDA 0", 40, c + 66, 420)
    return p


def p5():
    p = Pagina()
    _, b, c = tres(p, ("P05Q01", "P05Q02", "P05Q03"), (850, 720, 830), 44, -44)
    p.balao("À primeira… Ganhaste-me à primeira. Sabes há quanto tempo jogo aqui?", 778, 118, 540, (800, 268))
    p.balao("Calculei os ressaltos. É só geometria.", 862, b + 120, 320, (640, b + 262))
    p.balao("«Só geometria.» Tens jeito, BIT. Muito jeito.", 236, c + 170, 360, (470, c + 296))
    return p


def p6():
    p = Pagina()
    _, b, c = tres(p, ("P06Q01", "P06Q02", "P06Q03"), (850, 720, 850), -54, 54)
    p.balao("Está decidido. Inscrevo-te hoje. Amanhã à noite é a abertura.", 790, 124, 500, (790, 300))
    p.balao("Amanhã? …Está bem. Pelas propinas.", 880, b + 168, 320, (650, b + 300))
    p.balao("Pelas propinas. E porque mereces uma oportunidade.", 812, c + 140, 420, (724, c + 290))
    return p


def d1():
    p = Pagina()
    _, b, c = tres(p, ("D01Q01", "D01Q02", "D01Q03"), (900, 660, 860), 54, -54)
    p.legenda("Um golo para cada lado. O próximo decide.", 40, 40, 480)
    p.som("PIU! PIU!", 250, b + 520, 118, -8, **LASER)
    p.som("GOLO!", 560, c + 740, 220, -6, **GOLO)
    p.legenda("BATIDA 2 · BIT 1", 1040, c + 60, 420, ancora="dir")
    return p


def d2():
    p = Pagina()
    _, b, c = tres(p, ("D02Q01", "D02Q02", "D02Q03"), (850, 700, 880), -58, 58)
    p.balao("Para uma estreia… Leste os ressaltos melhor do que muitos profissionais.", 770, 120, 560, (800, 236))
    p.balao("Perdi.", 860, b + 150, 300, (640, b + 280))
    p.balao("Perdeste contra mim, e isso não conta. Tens jeito, BIT.", 780, c + 140, 460, (640, c + 300))
    return p


SAI = {"p1": "T1-C03-P01", "p2": "T1-C03-P02", "p3": "T1-C03-P03", "p4": "T1-C03-P04", "p5": "T1-C03-P05", "p6": "T1-C03-P06",
       "d1": "T1-C03-D-P01", "d2": "T1-C03-D-P02"}

if __name__ == "__main__":
    for nome in sys.argv[1:] or SAI:
        globals()[nome]().salva(SAI[nome])
