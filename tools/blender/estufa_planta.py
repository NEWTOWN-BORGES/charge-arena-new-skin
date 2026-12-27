"""A planta da ESTUFA VIVA, o mapa do TÁTICO (5 contra 5 em 1.ª pessoa): só números, sem Blender.

Quem a lê: tools/blender/estufa_viva.py (modela, coze e exporta) e tools/fps/estufa_texturas.py (o chão pintado e o mapa pequeno).
    python3 tools/blender/estufa_planta.py <imagem.png>      a planta vista de cima, para conferir

Metros. x para nascente, y para norte, z para cima; no jogo é x, z (altura) e -y. Atacantes a sul, defensores a norte.
É o palácio de vidro que se vê à volta da arena da Estufa, por dentro e em grande: a ROTUNDA da palmeira-mãe debaixo da cúpula, o
LAGO dos nenúfares (A), a FONTE diante do arco do sol (B) e a REGA dos depósitos de cobre (C); a alameda sobe uma colina, o ribeiro
desce, a varanda do fundo olha tudo de cima, e há quatro casas onde se entra."""
import math

PI = math.pi
H, C = 52.0, 18.0                          # meio lado do palácio e o corte dos cantos (um octógono, como o campo da arena)
FACHADA = 9.0                              # a altura das paredes de vidro
O, RR = (0.0, -9.0), 17.0                  # a rotunda
ILHA = 5.6                                 # o canteiro da palmeira-mãe
ILHA2, ILHA2_Z = 3.0, 2.4                  # e o seu segundo degrau
PALACIO = [(-34, 52), (34, 52), (52, 34), (52, -34), (34, -52), (-34, -52), (-52, -34), (-52, 34)]


def arc(a0, a1, n=8, r=RR, o=O):
    return [(o[0] + r * math.cos(math.radians(a0 + (a1 - a0) * k / n)), o[1] + r * math.sin(math.radians(a0 + (a1 - a0) * k / n))) for k in range(n + 1)]


def mirror(pts):
    return [(-x, y) for x, y in pts][::-1]


def octogono(c, r):
    """Um octógono com lados virados para os quatro pontos cardeais; r = do centro ao meio de um lado."""
    q = r / math.cos(PI / 8)
    return [(c[0] + q * math.cos(PI / 8 + k * PI / 4), c[1] + q * math.sin(PI / 8 + k * PI / 4)) for k in range(8)]


# Os talhões: maciços de plantas por onde não se passa. (nome, contorno, lados que se veem: m murete e sebe, v vidraça, - encostado a uma casa)
_A1, _A2, _A3 = -105.35, -147.0, 158.0          # onde a rotunda abre a sul, a poente e para a passagem de noroeste
_SO1 = [(-37, -38), (-26.2, -38), (-26.2, -35.6), (-30.2, -31.5), (-30.2, -27.5), (-26.2, -23.4), (-26.2, -20), (-37, -20)]
_SO1_L = "v" + "m" + "---" + "m" + "-" + "m"
_SO2 = [(-22.8, -38), (-4.5, -38)] + arc(_A1, _A2, 9) + [(-22, -18.26), (-22, -20), (-22.8, -20), (-22.8, -23.4), (-18.8, -27.5), (-18.8, -31.5), (-22.8, -35.6)]
_SO2_L = "v" + "v" + "v" * 9 + "m" + "-" + "-" + "m" + "---" + "m"
_O = [(-37, -8), (-22, -8)] + arc(176.6, _A3, 3) + [(-24.5, 9), (-37, 9)]
_O_L = "-" + "m" + "v" * 3 + "m" + "m" + "m"
_NO = [(-5, 7.25), (-5, 13.5), (-14, 13.5)] + arc(118, 107.1, 2)[:-1]
_NO_L = "m" + "m" + "m" + "v" * 2
_N = [(-25, 27), (-14, 27), (-14, 40), (-25, 40)]
_N_L = "-" + "v" + "-" + "m"
TALHOES = [("so1", _SO1, _SO1_L), ("so2", _SO2, _SO2_L), ("o", _O, _O_L), ("no", _NO, _NO_L), ("n", _N, _N_L)]
TALHOES += [(n + "_e", mirror(p), (s[:-1][::-1] + s[-1])) for n, p, s in list(TALHOES)]

# As casas: x0, x1, y0, y1, chão a poente, chão a nascente, onde estão os degraus (x de, a, y de, a), portas e janelas (lado, de, até).
CASAS = {
    "sementes": {"r": (-37.0, -22.0, -20.0, -8.0), "z": (1.6, 0.0), "degraus": (-30.4, -27.2, -16.4, -12.0), "portas": [("o", -15.4, -12.8), ("e", -12.4, -10.0), ("s", -26.0, -23.0)], "janelas": [("o", -11.4, -9.2), ("e", -16.6, -14.8)]},
    "maquinas": {"r": (22.0, 37.0, -20.0, -8.0), "z": (0.0, -1.3), "degraus": (27.4, 30.0, -16.4, -12.0), "portas": [("e", -15.4, -12.8), ("o", -12.4, -10.0), ("s", 23.0, 26.0)], "janelas": [("e", -11.4, -9.2), ("o", -16.6, -14.8)]},
    "ferramentas": {"r": (-25.0, -14.0, 13.5, 27.0), "z": (0.0, 1.0), "degraus": (-20.6, -18.6, 18.6, 23.0), "portas": [("o", 18.0, 20.6), ("e", 21.0, 23.6), ("s", -24.2, -21.8)], "janelas": [("o", 23.0, 25.0)]},
    "viveiro": {"r": (14.0, 25.0, 13.5, 27.0), "z": (1.0, 0.0), "degraus": (18.6, 20.6, 18.6, 23.0), "portas": [("e", 18.0, 20.6), ("o", 21.0, 23.6), ("s", 21.8, 24.2)], "janelas": [("e", 23.0, 25.0)]},
}
# As salas redondas (octógonos) por onde se passa da entrada para as casas: centro e raio até ao meio dos lados. Portas a sul e a norte.
SALAS = {"aviario": ((-24.5, -29.5), 6.0), "borboletas": ((24.5, -29.5), 6.0)}
# Os patamares de pedra: contorno e altura.
VARANDA = [(-46.0, 40), (46.0, 40), (34, 52), (-34, 52)]
PATAMARES = [("b", [(-14, 13.5), (14, 13.5), (14, 40), (-14, 40)], 1.0), ("varanda", VARANDA, 2.0), ("estrado", [(45.0, 14.0), (52, 14.0), (52, 30.0), (45.0, 30.0)], 1.3)]
# As escadas: x0, x1, y0, y1, altura em y0, altura em y1 (no jogo são rampas, veem-se degraus).
ESCADAS = [(-5, 5, 7.2, 13.5, 0.0, 1.0), (-6, 6, 36.8, 40, 1.0, 2.0), (-41, -35, 34.6, 40, 0.0, 2.0), (35, 41, 34.6, 40, 0.0, 2.0),
           (45.0, 52, 10.0, 14.0, 0.0, 1.3), (45.0, 52, 30.0, 34.0, 1.3, 0.0)]
LAGO, LAGO_R = (-39.6, 20.6), 5.8
FONTE = (0.0, 26.0)
CORETO = (-46.4, 32.4)
LOCAIS = {"A": (-49, -27, 10, 32), "B": (-12.5, 12.5, 15.5, 36), "C": (27, 49, 10, 32)}      # x0, x1, y0, y1

# O que se põe no chão. As peças com corpo: (peça, x, y, volta em graus)
def _fila(kind, x, y, turn, n):
    a = math.radians(turn)
    return [(kind if k % 2 == 0 else kind + "_b" if kind == "floreira" else kind, x + math.cos(a) * 2.0 * (k - (n - 1) / 2), y + math.sin(a) * 2.0 * (k - (n - 1) / 2), turn) for k in range(n)]


PECAS = [
    # a entrada
    *_fila("floreira", -9.0, -41.6, 0, 3), *_fila("floreira", 9.0, -41.6, 0, 3), *_fila("floreira", -29.0, -42.6, 90, 2), *_fila("floreira", 29.0, -42.6, 90, 2),
    ("vaso_buxo", -17.5, -40.4, 0), ("vaso_buxo", 17.5, -40.4, 0), ("carrinho", -14.0, -47.8, 35), ("caixote", 16.0, -47.6, 12), ("caixote", 17.4, -47.2, -8), ("caixote2", 16.7, -47.4, 30),
    ("candeeiro", -5.6, -39.0, 0), ("candeeiro", 5.6, -39.0, 0), ("candeeiro", -20.0, -47.6, 0), ("candeeiro", 20.0, -47.6, 0), ("candeeiro", -36.4, -39.2, 0), ("candeeiro", 36.4, -39.2, 0), ("banco", -9.0, -49.6, 180), ("banco", 9.0, -49.6, 180),
    # a alameda (colina)
    *_fila("floreira", -45.6, -26.5, 0, 2), ("vaso_buxo", -39.0, -21.4, 0), *_fila("floreira", -41.4, -7.6, 0, 2), ("caixote", -39.0, 1.0, 20), ("caixote", -40.4, 1.2, -14), ("caixote2", -39.7, 1.1, 5), *_fila("floreira", -47.6, -14.0, 90, 2),
    ("candeeiro", -38.2, -29.0, 0), ("candeeiro", -49.4, -4.0, 0), ("candeeiro", -38.2, 6.6, 0), ("banco", -50.2, -21.0, 90),
    # A: o lago dos nenúfares
    *_fila("floreira", -31.4, 12.0, 0, 3), *_fila("floreira", -48.4, 12.6, 90, 2), *_fila("floreira", -29.6, 27.6, 90, 3), ("vaso_buxo", -27.0, 16.0, 0), ("vaso_buxo", -42.6, 33.0, 0), ("vaso_buxo", -34.0, 29.6, 0), ("caixote", -26.2, 24.6, 8), ("caixote", -26.4, 25.9, -10), ("caixote2", -26.3, 25.2, 30),
    ("candeeiro", -26.4, 9.8, 0), ("candeeiro", -49.6, 26.4, 0), ("candeeiro", -33.4, 33.6, 0), ("regador", -30.4, 15.6, 40), ("banco", -45.8, 26.6, -50),
    # a rotunda
    *_fila("floreira", -10.4, -19.4, 45, 2), *_fila("floreira", 10.4, -19.4, -45, 2), ("vaso_buxo", -9.0, 1.4, 0), ("vaso_buxo", 9.0, 1.4, 0), ("vaso_buxo", -13.6, -9.0, 0), ("vaso_buxo", 13.6, -9.0, 0), ("banco", -6.9, -9.0, 90), ("banco", 6.9, -9.0, -90),
    # o corredor do meio
    ("vaso_flor", -3.7, -32.0, 0), ("vaso_flor", 3.7, -29.0, 0),
    # as passagens para A e C
    ("vaso_flor", -20.8, 5.6, 0), ("vaso_flor", 20.8, 5.6, 0), ("caixote", -17.6, 9.4, 40), ("caixote", 17.6, 9.4, -40),
    # B: a fonte e o arco
    *_fila("floreira", -9.0, 17.6, 0, 2), *_fila("floreira", 9.0, 17.6, 0, 2), *_fila("floreira", -9.0, 31.4, 90, 3), *_fila("floreira", 9.0, 31.4, 90, 3), ("vaso_buxo", -7.0, 35.6, 0), ("vaso_buxo", 7.0, 35.6, 0), ("vaso_buxo", -12.6, 26.0, 0), ("vaso_buxo", 12.6, 18.4, 0),
    ("candeeiro", -5.8, 14.4, 0), ("candeeiro", 5.8, 14.4, 0), ("candeeiro", -6.8, 26.0, 0), ("candeeiro", 6.8, 26.0, 0), ("caixote", 5.4, 21.4, 25),
    # C: a rega
    ("deposito", 30.4, 14.2, 0), ("deposito", 32.0, 29.4, 60), ("deposito", 49.6, 22.0, -90), ("deposito", 42.6, 11.6, 200), ("bancada", 38.0, 17.0, 90), ("bancada", 38.0, 24.4, 90), ("bancada", 28.4, 22.6, 90), ("bancada", 34.0, 21.0, 0),
    ("caixote", 41.6, 30.6, 10), ("caixote", 43.0, 30.3, -12), ("caixote2", 42.3, 30.5, 25), ("caixote", 27.0, 28.2, 0), ("carrinho", 35.4, 11.6, -50), ("candeeiro", 26.4, 9.8, 0), ("candeeiro", 44.0, 22.0, 0), ("candeeiro", 33.4, 33.6, 0), ("regador", 36.4, 20.0, 10), ("floreira", 46.0, 18.2, 90), ("floreira_b", 46.0, 25.8, 90),
    # o ribeiro (baixa)
    *_fila("floreira", 43.0, -26.5, 0, 2), ("caixote", 39.0, -8.6, 15), ("caixote", 39.2, -7.3, -5), ("vaso_buxo", 44.6, -6.4, 0), ("caixote", 38.8, 1.0, 0), ("caixote2", 40.0, 1.3, 30), ("vaso_buxo", 39.2, -21.4, 0),
    ("candeeiro", 38.2, -29.0, 0), ("candeeiro", 49.4, -2.0, 0), ("candeeiro", 38.2, 6.6, 0),
    # a varanda
    *_fila("floreira", -14.0, 43.6, 0, 2), *_fila("floreira", 14.0, 43.6, 0, 2), ("vaso_buxo", -27.0, 46.6, 0), ("vaso_buxo", 27.0, 46.6, 0), ("candeeiro", -11.4, 49.6, 0), ("candeeiro", 11.4, 49.6, 0), ("candeeiro", -30.0, 49.4, 0), ("candeeiro", 30.0, 49.4, 0), ("banco", -20.0, 49.9, 0), ("banco", 20.0, 49.9, 0),
    # palmeiras em caixas, como nas laranjarias
    ("vaso_palma", -11.0, 21.6, 0), ("vaso_palma", 11.0, 22.4, 0), ("vaso_palma", -4.4, 30.8, 0), ("vaso_palma", 4.4, 30.8, 0), ("vaso_palma", -8.0, 41.6, 0), ("vaso_palma", 8.0, 41.6, 0), ("vaso_palma", -24.0, 41.6, 0), ("vaso_palma", 24.0, 41.6, 0), ("vaso_palma", -34.6, 47.4, 0), ("vaso_palma", 34.6, 47.4, 0),
    ("vaso_palma", -13.6, -39.6, 0), ("vaso_palma", 13.6, -39.6, 0), ("vaso_palma", -33.6, -40.4, 0), ("vaso_palma", 33.6, -40.4, 0), ("vaso_palma", -8.6, -47.6, 0), ("vaso_palma", 8.6, -47.6, 0), ("vaso_palma", -11.6, -12.6, 0), ("vaso_palma", 11.6, -12.6, 0), ("vaso_palma", -6.0, 3.4, 0), ("vaso_palma", 6.0, 3.4, 0), ("vaso_palma", 27.2, 18.0, 0), ("vaso_palma", 40.0, 33.2, 0),
    # o aviário e a casa das borboletas
    ("vaso_buxo", -28.4, -33.0, 0), ("banco", -19.6, -29.5, -90), ("vaso_flor", -20.9, -25.8, 0), ("vaso_buxo", 28.4, -33.0, 0), ("banco", 19.6, -29.5, 90), ("vaso_flor", 20.9, -25.8, 0),
]
# Os caminhos de laje: linhas com largura (o resto do chão é relva).
_W = [([(-32, -43.6), (-43.6, -37.6), (-44.0, -28), (-43.2, -16), (-44.2, -6), (-42.4, 4), (-40, 10)], 6.0), ([(-37.5, -14.1), (-43, -14.1)], 3.8), ([(-11.6, -0.4), (-20.6, 8.6), (-27.5, 11.6), (-34, 13)], 5.0), ([(-23, -11.2), (-15, -11.2)], 4.0),
      ([(-23, 14), (-23, 10)], 3.0), ([(-25.5, 19.3), (-32, 19.3)], 4.0), ([(-38, 26), (-38, 35)], 6.0), ([(-24.5, -38.4), (-24.5, -35)], 3.2), ([(-24.5, -24), (-24.5, -19.6)], 3.2)]
CAMINHOS = [([(-32, -43.6), (32, -43.6)], 9.0), ([(0, -51), (0, -24)], 8.4)] + _W + [([(-x, y) for x, y in pts], w) for pts, w in _W]
CAMINHOS += [([(35, 11), (35, 32)], 9.0), ([(42.6, 9.4), (42.6, 33.4)], 4.0), ([(48.5, 10.2), (48.5, 7.6), (42, 7.6)], 4.4), ([(48.5, 34.6), (48.5, 36.6), (38, 36.0)], 3.6), ([(-46.4, 32.4), (-41, 27)], 3.0)]
PRACAS = [(O, 13.6), (LAGO, 9.8), ((-24.5, -29.5), 5.9), ((24.5, -29.5), 5.9)]           # e as praças redondas: centro, raio
# Canteiros nos patamares de pedra (x0, x1, y0, y1) e as letras dos locais no chão.
JARDINS = [(-14, -12.0, 24.4, 40), (12.0, 14, 24.4, 40), (-14, -11.2, 13.5, 15.6), (11.2, 14, 13.5, 15.6), (-32, -8.6, 50.2, 52), (8.6, 32, 50.2, 52), (-46, -42.4, 40.4, 43.4), (42.4, 46, 40.4, 43.4)]
# As setas para os locais: letra, sítio e para onde aponta (graus, 0 = nascente, 90 = norte). E os cestos suspensos.
PLACAS = [("A", -31.0, -39.8, 150), ("C", 31.0, -39.8, 30), ("B", -4.9, -23.4, 90), ("A", -13.4, 2.4, 135), ("C", 13.4, 2.4, 45), ("B", -5.6, 6.0, 90), ("A", -39.0, -5.2, 100), ("C", 39.0, -5.2, 80), ("A", -30.6, 42.2, 215), ("C", 30.6, 42.2, -35), ("B", 7.4, 43.0, -90)]
CESTOS = [(-42.6, -30.0), (-46.4, -22.0), (-41.4, -12.0), (-45.8, -1.6), (-47.6, 9.4), (-33.4, 9.6), (-31.6, 24.6), (-46.8, 17.0), (42.0, -31.0), (46.8, -20.0), (41.2, -11.0), (45.6, -1.0), (40.4, 9.0), (36.6, 28.2), (45.8, 32.0), (-24.0, -42.6), (24.0, -42.6), (-13.0, -44.6), (13.0, -44.6), (-18.0, 45.6), (18.0, 45.6), (-6.0, 45.0), (6.0, 45.0), (-38.0, 44.0), (38.0, 44.0)]
LETRAS = {"A": (-31.6, 16.6), "B": (0.0, 18.6), "C": (34.6, 26.2)}
RIBEIRO = [(51.8, -27.6), (48.2, -25.0), (45.0, -19.4), (46.6, -13.6), (51.8, -10.4)]      # a água da baixa, do cano à grade


def smooth(a, b, v):
    t = min(1.0, max(0.0, (v - a) / (b - a)))
    return t * t * (3 - 2 * t)


def terreno(x, y):
    """A terra: a colina da alameda (poente) e a baixa do ribeiro (nascente). O resto é plano."""
    if x < -36.9 and y < 9:
        return 1.6 * smooth(-35.0, -25.0, y) * (1.0 - smooth(-7.4, 4.0, y))
    if x > 36.9 and y < 9:
        z = -1.3 * smooth(-35.0, -25.0, y) * (1.0 - smooth(-7.4, 4.0, y))
        return z - 0.30 * smooth(1.05, 0.45, linha((x, y), RIBEIRO))
    return 0.0


def linha(p, pts):
    """A distância de um ponto a uma linha quebrada."""
    best = 1e9
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        dx, dy = bx - ax, by - ay
        t = max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - ay) * dy) / (dx * dx + dy * dy)))
        best = min(best, math.hypot(p[0] - ax - dx * t, p[1] - ay - dy * t))
    return best


def caminho(x, y):
    """A que distância está a laje mais perto (negativa: em cima dela)."""
    best = min(linha((x, y), pts) - w / 2 for pts, w in CAMINHOS)
    return min(best, min(math.hypot(x - c[0], y - c[1]) - r for c, r in PRACAS))


def dentro(p, poly):
    x, y = p
    on = False
    for (ax, ay), (bx, by) in zip(poly, poly[1:] + poly[:1]):
        if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax:
            on = not on
    return on


def chao(x, y):
    """A altura do chão (None: não se anda aí)."""
    if not dentro((x, y), PALACIO) or any(dentro((x, y), p) for _n, p, _s in TALHOES):
        return None
    for x0, x1, y0, y1, z0, z1 in ESCADAS:
        if x0 <= x <= x1 and y0 <= y <= y1:
            return z0 + (z1 - z0) * (y - y0) / (y1 - y0)
    for casa in CASAS.values():
        x0, x1, y0, y1 = casa["r"]
        if x0 <= x <= x1 and y0 <= y <= y1:
            a, b, c, d = casa["degraus"]
            za, zb = casa["z"]
            if a <= x <= b and c <= y <= d:
                return za + (zb - za) * (x - a) / (b - a)
            return za if x < (a if za > zb else b) else zb
    for _n, poly, z in PATAMARES[::-1]:
        if dentro((x, y), poly):
            return z
    q = math.hypot(x - O[0], y - O[1])
    if q < ILHA:
        return ILHA2_Z if q < ILHA2 else 1.05
    return terreno(x, y)


def desenha(path):
    from PIL import Image, ImageDraw
    s = 9
    side = int(2 * H * s)
    im = Image.new("RGB", (side, side), "#cfeee4")
    d = ImageDraw.Draw(im)

    def P(p):
        return ((p[0] + H) * s, (H - p[1]) * s)
    d.polygon([P(p) for p in PALACIO], fill="#6fae48")
    for x in range(int(-H), int(H)):
        for y in range(int(-H), int(H)):
            z = terreno(x + 0.5, y + 0.5)
            if abs(z) > 0.05 and dentro((x + 0.5, y + 0.5), PALACIO):
                k = int(z * 40)
                d.rectangle([P((x, y + 1)), P((x + 1, y))], fill=(111 + k, 174 + k, 72 + k))
    for pts, w in CAMINHOS:
        d.line([P(p) for p in pts], fill="#d9cbb0", width=int(w * s), joint="curve")
    for (x, y), r in PRACAS:
        d.ellipse([P((x - r, y + r)), P((x + r, y - r))], fill="#d9cbb0")
    for name, poly, z in PATAMARES:
        d.polygon([P(p) for p in poly], fill={"b": "#e6dcc4", "varanda": "#f0e8d4", "estrado": "#c98d52"}[name])
    for x0, x1, y0, y1, *_ in ESCADAS:
        d.rectangle([P((x0, y1)), P((x1, y0))], fill="#b7a488")
        for k in range(6):
            y = y0 + (y1 - y0) * k / 6
            d.line([P((x0, y)), P((x1, y))], fill="#8a7a60")
    for _n, poly, sides in TALHOES:
        d.polygon([P(p) for p in poly], fill="#2c6d34")
        for (a, b), k in zip(zip(poly, poly[1:] + poly[:1]), sides):
            if k != "-":
                d.line([P(a), P(b)], fill="#cfeee4" if k == "v" else "#8a7a60", width=5)
    for name, casa in CASAS.items():
        x0, x1, y0, y1 = casa["r"]
        d.rectangle([P((x0, y1)), P((x1, y0))], fill="#e8c890", outline="#5a3d29", width=5)
        a, b, c, e = casa["degraus"]
        d.rectangle([P((a, e)), P((b, c))], fill="#b7a488")
        for side, p, q in casa["portas"]:
            seg = {"o": ((x0, p), (x0, q)), "e": ((x1, p), (x1, q)), "s": ((p, y0), (q, y0)), "n": ((p, y1), (q, y1))}[side]
            d.line([P(seg[0]), P(seg[1])], fill="#ffffff", width=9)
        d.text(P((x0 + 1, y1 - 0.6)), name, fill="black")
    for c, r in SALAS.values():
        d.polygon([P(p) for p in octogono(c, r)], fill="#e8e0d0", outline="#5a3d29", width=5)
    d.ellipse([P((O[0] - ILHA, O[1] + ILHA)), P((O[0] + ILHA, O[1] - ILHA))], fill="#2f8464", outline="#ffffff", width=4)
    for (x, y), r in ((LAGO, LAGO_R), (FONTE, 3.6), (CORETO, 2.8)):
        d.ellipse([P((x - r, y + r)), P((x + r, y - r))], fill="#2f9aa0", outline="#ffffff", width=4)
    size = {"floreira": (2, 0.95), "vaso_buxo": (1.5, 1.5), "caixote": (1.2, 1.2), "caixote2": (1, 1), "deposito": (2.8, 2.8), "bancada": (3, 1.1), "carrinho": (2.1, 1.0), "banco": (2.2, 0.6)}
    for kind, x, y, turn in PECAS:
        w, l = size.get(kind, (0.5, 0.5))
        a = math.radians(turn)
        c = [(x + math.cos(a) * u - math.sin(a) * v, y + math.sin(a) * u + math.cos(a) * v) for u, v in ((-w / 2, -l / 2), (w / 2, -l / 2), (w / 2, l / 2), (-w / 2, l / 2))]
        d.polygon([P(p) for p in c], fill={"floreira": "#2f8f86", "vaso_buxo": "#d8754a", "deposito": "#e08f58", "bancada": "#94602f"}.get(kind, "#5a3d29"))
    for k, (x0, x1, y0, y1) in LOCAIS.items():
        d.rectangle([P((x0, y1)), P((x1, y0))], outline="#ff5a2a", width=3)
        d.text(P((x0 + 0.5, y1 - 0.4)), k, fill="#ff2a1c")
    im.save(path)


if __name__ == "__main__":
    import sys
    desenha(sys.argv[1])
