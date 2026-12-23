"""As quatro páginas do capítulo 1 · A MULTA."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import tinta as t
from pagina import CASA, Pagina

Q = "c01-"


def arte(nome, w, h, caixa=None, sat=1.12, extra=None):
    a = t.vivo(t.fundo(nome, w, h, caixa), sat)
    if extra:
        a = extra(a)
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def p1():
    p = Pagina()
    p.quadro(arte("T1-C01-P01-Q01", 1080, 880, (0.16, 0.0, 0.80, 1.0)), [(0, 0), (1080, 0), (1080, 770), (0, 880)])
    p.quadro(Q + "P01Q02", [(0, 898), (1080, 788), (1080, 1530), (0, 1640)], onde=(0, 784))
    luz = lambda a: t.clarao(a, (285, 392), 150, (1.0, 0.20, 0.16), 0.85)
    p.quadro(Q + "P01Q03", [(0, 1658), (566, 1600), (512, 2340), (0, 2340)], onde=(0, 1596))
    p.quadro(arte("T1-C01-P01-Q03", 570, 796, (0.222, 0.21, 0.412, 0.74), 1.15, luz), [(584, 1598), (1080, 1548), (1080, 2340), (530, 2340)], onde=(520, 1546))
    p.titulo("CAPÍTULO 1", "A MULTA", 48, 96)
    p.legenda("Voltara. Cidade dos robôs. Fim de tarde, hora de ponta.", 40, 700, 470)
    p.legenda("19:40. O BIT estuda engenharia na Universidade de Voltara. O projeto é para as oito.", 1046, 872, 400, ancora="dir")
    p.legenda("Faltam vinte minutos.", 34, 1700, 420)
    p.legenda("E um sinal vermelho.", 1040, 1640, 420, ancora="dir")
    return p


def p2():
    p = Pagina()
    p.quadro(Q + "P02Q01", [(0, 0), (1080, 0), (1080, 930), (0, 1012)])
    p.quadro(Q + "P02Q02", [(0, 1030), (1080, 948), (1080, 1372), (0, 1454)], onde=(0, 946))
    p.quadro(Q + "P02Q03", [(0, 1472), (1080, 1390), (1080, 2340), (0, 2340)], onde=(0, 1384))
    p.balao("Doze minutos de avenida. Oito com os verdes. Só mais um bocadinho…", 742, 190, 520, (440, 345))
    p.som("VRUUUUM!", 760, 850, 170, -7, (170, 255, 240), (36, 190, 200), sombra=(20, 60, 110))
    p.som("UIII-UUU!", 196, 1152, 100, -14, (255, 236, 150), (255, 70, 60))
    p.som("UIII-UUU!", 878, 1262, 100, 6, (255, 236, 150), (255, 70, 60))
    p.balao("Modelo BIT, encoste à direita. Desligue os propulsores.", 300, 1560, 470, (640, 1690))
    return p


def p3():
    p = Pagina()
    p.quadro(Q + "P03Q01", [(0, 0), (1080, 0), (1080, 806), (0, 760)])
    p.quadro(Q + "P03Q02", [(0, 778), (1080, 824), (1080, 1540), (0, 1584)], onde=(0, 776))
    p.quadro(Q + "P03Q03", [(0, 1602), (1080, 1558), (1080, 2340), (0, 2340)], onde=(0, 1552))
    p.balao("Eu sei que ia depressa, senhor agente. Mas às oito tenho de entregar…", 470, 140, 700, (318, 330))
    p.balao("Ia a 92. O limite é 50.", 800, 900, 330, (560, 1040))
    p.balao("São 800 créditos. A pagar já.", 850, 1110, 330)
    p.balao("Oitocentos? É… é tudo o que tenho para as propinas.", 420, 1706, 560, (610, 1868), tipo="grito", tam=36)
    return p


def p4():
    p = Pagina()
    p.quadro(Q + "P04Q01", [(0, 0), (1080, 0), (1080, 790), (0, 834)])
    p.quadro(Q + "P04Q02", [(0, 852), (1080, 808), (1080, 1290), (0, 1334)], onde=(0, 806))
    p.quadro(Q + "P04Q03", [(0, 1352), (1080, 1308), (1080, 2340), (0, 2340)], onde=(0, 1302))
    p.balao("Lamento, rapaz. A lei não sabe de propinas. Tenha cuidado na estrada.", 400, 170, 560, (790, 250))
    p.legenda("O BIT pagou.", 40, 900, 420)
    p.som("BIP!", 880, 1190, 130, -8, (190, 255, 250), (40, 170, 220), sombra=(20, 50, 100))
    p.legenda("Universidade, 20:05. O projeto ficou por entregar. Para o semestre, não sobrou nada.", 40, 1390, 560)
    return p


if __name__ == "__main__":
    for nome in sys.argv[1:] or ["p1", "p2", "p3", "p4"]:
        globals()[nome]().salva("T1-C01-P0" + nome[1])
