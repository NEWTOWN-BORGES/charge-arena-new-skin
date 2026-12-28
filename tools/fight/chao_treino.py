"""O tapete da sala de treino da LUTA (art/fight/treino_chao.jpg e treino_chao_luz.jpg).

    PYTHONPATH=<PIL e numpy> python3 tools/fight/chao_treino.py [pasta]

Visto de cima, com o norte para cima: ao meio, a marca onde o boneco espera; à volta, os encaixes do tapete, um aro por cada dois
metros com a distância escrita, a escala dos graus e a faixa de perigo do limite. Por fora, o soalho. Tudo claro: nada de manchas
escuras. A segunda imagem diz o que brilha."""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "art" / "fight"
FONTE = str(ROOT / "art" / "fonts" / "Anton-Regular.ttf")
LADO, SS = 2048, 2
N = LADO * SS
METADE = 16.2                                # metros do meio à borda da imagem
PX = N / (2 * METADE)
RINGUE = 9.2


def cor(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255.0


y, x = np.mgrid[0:N, 0:N].astype(np.float32)
x = (x + 0.5) / PX - METADE
y = METADE - (y + 0.5) / PX
R = np.hypot(x, y)
A = np.arctan2(x, y)                         # 0 = norte, para leste
rng = np.random.default_rng(9)
img = np.empty((N, N, 3), np.float32)
luz = np.zeros((N, N), np.float32)


def pinta(onde, c, quanto=1.0):
    img[onde] = img[onde] * (1 - quanto) + c * quanto


# O soalho de fora: tábuas compridas, cada uma no seu tom.
larg, comp = 0.30, 2.6
fila = np.floor((y + METADE) / larg).astype(int)
desvio = rng.uniform(0, comp, fila.max() + 2)[fila]
tab = np.floor((x + METADE + desvio) / comp).astype(int)
tons = rng.uniform(0.0, 1.0, (fila.max() + 2, tab.max() + 2))[fila, tab][..., None]
img[:] = cor("#edcf9c") * (1 - tons) + cor("#dfb97f") * tons
fy = (y + METADE) / larg - fila
fx = (x + METADE + desvio) / comp - tab
junta = (np.minimum(fy, 1 - fy) * larg < 0.008) | (np.minimum(fx, 1 - fx) * comp < 0.009)
pinta(junta, cor("#c99d62"), 0.8)

# O tapete: quadrados de dois tons quase iguais, com o encaixe em dentes.
q = 1.6
dentro = R < RINGUE + 0.02
gx, gy = np.floor(x / q + 0.5), np.floor(y / q + 0.5)
par = ((gx + gy) % 2 == 0)[..., None]
tapete = np.where(par, cor("#e3edf0"), cor("#d5e3e8"))
img[dentro] = tapete[dentro]
dx, dy = x / q + 0.5 - gx, y / q + 0.5 - gy
dente = 0.035 * np.sign(np.sin(dy * math.tau * 5)) * (np.abs(np.sin(dy * math.tau * 5)) > 0.25)
dente2 = 0.035 * np.sign(np.sin(dx * math.tau * 5)) * (np.abs(np.sin(dx * math.tau * 5)) > 0.25)
costura = (np.abs(((dx + dente + 0.5) % 1.0) - 0.5) * q < 0.012) | (np.abs(((dy + dente2 + 0.5) % 1.0) - 0.5) * q < 0.012)
pinta(dentro & costura, cor("#b3c9d2"), 0.75)

TEAL, AZUL, AMARELO, BRANCO, LARANJA = cor("#1fa79f"), cor("#2b4474"), cor("#ffc42a"), cor("#ffffff"), cor("#ff8a2c")

# Um aro por cada dois metros e a escala dos graus à volta.
for r in (2.0, 4.0, 6.0, 8.0):
    pinta(np.abs(R - r) < 0.030, TEAL, 0.85)
    pinta((np.abs(R - r) >= 0.030) & (np.abs(R - r) < 0.055), BRANCO, 0.7)
graus = np.degrees(A) % 360.0
for passo, r0, meia in ((5, 8.86, 0.016), (15, 8.70, 0.026), (45, 8.44, 0.045)):
    d = np.abs((graus + passo / 2) % passo - passo / 2) * math.pi / 180.0 * R
    pinta((R > r0) & (R < 9.12) & (d < meia), AZUL if passo == 45 else TEAL, 0.9)
# As quatro linhas a direito, a tracejado.
for eixo, ao_longo in ((x, y), (y, x)):
    pinta((np.abs(eixo) < 0.022) & (R > 1.95) & (R < 8.40) & ((np.abs(ao_longo) % 0.5) < 0.28), TEAL, 0.55)

# O limite: a faixa de perigo, o fio de luz e uma orla azul estreita.
faixa = (R >= RINGUE) & (R < RINGUE + 0.40)
pinta(faixa, AMARELO)
t = A / math.tau * 96 + (R - RINGUE) / 0.40 * 0.55
pinta(faixa & ((t % 1.0) < 0.5), cor("#3a3f4c"))
anel = (R >= RINGUE + 0.40) & (R < RINGUE + 0.62)
pinta(anel, BRANCO)
luz[(R >= RINGUE + 0.44) & (R < RINGUE + 0.58)] = 1.0
pinta((R >= RINGUE + 0.62) & (R < RINGUE + 0.80), AZUL)

# A marca do meio, em quartos, com o alvo à volta: é onde o boneco espera.
pinta(R < 1.52, BRANCO)
pinta((R >= 1.40) & (R < 1.52), AMARELO)
pinta(R < 1.05, cor("#f7f9fa"))
pinta((R < 1.05) & (x * y > 0), cor("#454b5a"))
pinta(np.abs(R - 1.05) < 0.030, cor("#454b5a"))
luz[(R >= 1.16) & (R < 1.27)] = 0.85

tela = Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8))


def escreve(texto, alto, r, graus_, tinta, virado=True):
    """Uma palavra deitada no chão, de pé para quem está ao meio."""
    f = ImageFont.truetype(FONTE, int(alto * PX * 1.3))
    b = f.getbbox(texto)
    w, h = b[2] - b[0], b[3] - b[1]
    folha = Image.new("L", (int(math.hypot(w, h)) + 8,) * 2)
    lado = folha.width
    ImageDraw.Draw(folha).text(((lado - w) / 2 - b[0], (lado - h) / 2 - b[1]), texto, font=f, fill=255)
    folha = folha.rotate(-graus_ + (0 if virado else 180), resample=Image.BICUBIC)
    a = math.radians(graus_)
    cx, cy = (r * math.sin(a) + METADE) * PX, (METADE - r * math.cos(a)) * PX
    tela.paste(Image.new("RGB", folha.size, tinta), (int(cx - lado / 2), int(cy - lado / 2)), folha)


for r in (2, 4, 6, 8):
    for g in (0, 90, 180, 270):
        escreve("%d M" % r, 0.30, r - 0.30, g + math.degrees(0.42 / r), "#1fa79f")
for k in range(4):
    escreve("VOLTARA  07", 0.50, 5.0, 45 + 90 * k, "#c3d6dd")
for g in range(0, 360, 45):
    if g:
        escreve("%d°" % g, 0.24, 8.18, g + 2.4, "#2b4474")

tela.resize((LADO, LADO), Image.LANCZOS).save(OUT / "treino_chao.jpg", quality=90, subsampling=0)
Image.fromarray((luz * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS).save(OUT / "treino_chao_luz.jpg", quality=90)
print("treino_chao.jpg", (OUT / "treino_chao.jpg").stat().st_size // 1024, "KB")
