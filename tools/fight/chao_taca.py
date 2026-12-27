"""O chão do ringue da LUTA e a fita das letras do estádio (art/fight/chao.jpg, chao_luz.jpg, fita.png).

    PYTHONPATH=<PIL e numpy> python3 tools/fight/chao_taca.py [pasta]

Desenhado em anéis, com a Taça ao meio: medalhão, rosa-dos-ventos de doze pontas, ladrilho em leque, o anel com o nome e a linha de
luz do limite. Sem sombras nem manchas escuras. chao_luz diz o que brilha (o jogo faz pulsar)."""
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
METADE = 18.8                                # metros do meio à borda da imagem
PX = N / (2 * METADE)


def cor(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255.0


CREME, CREME2, JUNTA = cor("#f3e6c6"), cor("#ecd9ad"), cor("#cfb988")
TEAL, TEAL2, LARANJA, OURO, OURO2, AZUL, BRANCO = cor("#1fbcae"), cor("#128f8b"), cor("#ff9440"), cor("#f6c14c"), cor("#d99a2c"), cor("#27406c"), cor("#fffaf0")

y, x = np.mgrid[0:N, 0:N].astype(np.float32)
x = (x + 0.5) / PX - METADE
y = METADE - (y + 0.5) / PX                  # para cima = o lado do rival
R = np.hypot(x, y)
A = np.arctan2(x, y)
rng = np.random.default_rng(5)
img = np.empty((N, N, 3), np.float32)
img[:] = CREME
luz = np.zeros((N, N), np.float32)


def pinta(onde, c, quanto=1.0):
    img[onde] = img[onde] * (1 - quanto) + c * quanto


def anel(r0, r1, c):
    pinta((R >= r0) & (R < r1), c)


# O ladrilho em leque: fiadas com cada vez mais pedras, cada pedra com o seu tom.
fiadas = [(3.2, 5.4, 24), (5.4, 7.6, 36), (8.6, 10.6, 48), (10.6, 12.6, 48), (12.6, 14.6, 72)]
for f, (r0, r1, n) in enumerate(fiadas):
    faixa = (R >= r0) & (R < r1)
    t = (A / math.tau + 0.5) * n + (0.5 if f % 2 else 0.0)
    k = np.floor(t).astype(int) % n
    tons = rng.uniform(0.0, 1.0, n)
    c = CREME[None] * (1 - tons[:, None] * 0.75) + CREME2[None] * tons[:, None] * 0.75
    img[faixa] = c[k[faixa]]
    borda = np.minimum(np.minimum(t - np.floor(t), np.ceil(t) - t) * math.tau * np.maximum(R, 0.1) / n, np.minimum(R - r0, r1 - R))
    pinta(faixa & (borda < 0.022), JUNTA)
    pinta(faixa & (borda >= 0.022) & (borda < 0.055), BRANCO, 0.45)

# A rosa: doze raios compridos, ouro e teal, com a aresta ao meio (um lado mais claro).
for n, desv, r1, larg, c0, c1 in ((12, 0.5, 6.1, 0.42, TEAL, TEAL2), (12, 0.0, 7.55, 0.52, OURO, OURO2)):
    t = (A / math.tau + 0.5) * n + desv + 0.5
    d = (t - np.floor(t) - 0.5) * math.tau / n
    lado = d * R
    meia = larg * np.clip((r1 - R) / (r1 - 2.7), 0, 1)
    dentro = (R > 2.5) & (R < r1) & (np.abs(lado) < meia)
    pinta(dentro, c0)
    pinta(dentro & (lado > 0), c1)
    pinta((R > 2.5) & (R < r1 + 0.2) & (np.abs(lado) >= meia) & (np.abs(lado) < meia + 0.045), BRANCO, 0.9)

anel(7.6, 7.72, OURO2)
anel(7.72, 8.44, TEAL)
anel(8.44, 8.6, OURO2)
for k in range(48):                          # pintas de ouro no anel teal
    a = math.tau * k / 48
    pinta(np.hypot(x - 8.08 * math.sin(a), y - 8.08 * math.cos(a)) < (0.17 if k % 4 == 0 else 0.085), OURO)

# O anel das setas: teal e laranja, a apontar para o meio.
anel(14.6, 14.72, OURO2)
faixa = (R >= 14.72) & (R < 15.32)
t = (A / math.tau + 0.5) * 96 + np.abs((R - 15.02) / 0.30) * 0.6
pinta(faixa, LARANJA)
pinta(faixa & (np.floor(t) % 2 == 0), TEAL)
anel(15.32, 15.44, OURO2)
anel(15.44, 17.12, AZUL)
anel(17.12, 17.24, OURO)
anel(17.24, 17.50, BRANCO)
luz[(R >= 17.27) & (R < 17.47)] = 1.0
anel(17.50, 17.62, OURO)
faixa = (R >= 17.62) & (R < 18.7)
t = (A / math.tau + 0.5) * 48
pinta(faixa, BRANCO)
pinta(faixa & (np.floor(t) % 4 == 0), LARANJA)
pinta(faixa & (np.floor(t) % 4 == 2), TEAL)
pinta(faixa & (np.minimum(t - np.floor(t), np.ceil(t) - t) * math.tau * R / 48 < 0.03), JUNTA)

# O medalhão: a Taça.
anel(0.0, 2.52, AZUL)
anel(2.52, 2.62, OURO)
anel(2.62, 2.95, BRANCO)
anel(2.95, 3.2, OURO2)
luz[(R >= 2.70) & (R < 2.86)] = 0.85
t = (A / math.tau + 0.5) * 24
pinta((R < 2.4) & (np.floor(t) % 2 == 0), cor("#2f4d82"))

tela = Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8))
d = ImageDraw.Draw(tela)


def p(px, py):
    return ((px + METADE) * PX, (METADE - py) * PX)


def forma(pts, c, desloca=(0, 0), escala=1.0):
    d.polygon([p(a * escala + desloca[0], b * escala + desloca[1]) for a, b in pts], fill=tuple(int(v * 255) for v in c))


def curva(pts, passos=14):
    out = []
    n = len(pts)
    for i in range(n - 1):
        p0, p1, p2, p3 = (np.array(pts[max(0, min(n - 1, i + q))], float) for q in (-1, 0, 1, 2))
        for s in range(passos):
            u = s / passos
            out.append(tuple(0.5 * ((2 * p1) + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u ** 2 + (-p0 + 3 * p1 - 3 * p2 + p3) * u ** 3)))
    out.append(tuple(pts[-1]))
    return out


meio = curva([(0.98, 1.42), (0.94, 0.80), (0.74, 0.22), (0.30, -0.18), (0.15, -0.46), (0.17, -0.82), (0.52, -1.06), (0.66, -1.22), (0.68, -1.46)])
contorno = meio + [(-a, b) for a, b in reversed(meio)]
for c, m in ((OURO2, 1.06), (OURO, 1.0)):
    forma(contorno, c, (0, 0.02), m * 1.12)
    for s in (-1, 1):
        asa = curva([(s * 0.92, 1.12), (s * 1.42, 1.16), (s * 1.50, 0.66), (s * 1.12, 0.28), (s * 0.74, 0.30)], 10)
        d.line([p(a * 1.12, b * 1.12) for a, b in asa], fill=tuple(int(v * 255) for v in c), width=int((0.30 if m > 1 else 0.20) * PX), joint="curve")
forma([(-0.98, 1.42), (0.98, 1.42), (0.96, 1.20), (-0.96, 1.20)], BRANCO, (0, 0.02), 1.12)
raio = [(0.16, 1.02), (-0.40, 0.30), (-0.05, 0.32), (-0.20, -0.22), (0.42, 0.52), (0.07, 0.50)]
forma(raio, AZUL, (0, 0.0), 1.12)

# As letras no anel azul, quatro vezes, viradas para quem está cá dentro.
fonte = ImageFont.truetype(FONTE, int(1.02 * PX))
texto = "TAÇA DE VOLTARA"
ouro = tuple(int(v * 255) for v in OURO)
branco = tuple(int(v * 255) for v in BRANCO)
for volta in range(4):
    larg = [fonte.getlength(c) + 0.10 * PX for c in texto]
    total = sum(larg)
    raio_m = 16.24 * PX
    a = volta * math.pi / 2 - total / raio_m / 2
    for c, w in zip(texto, larg):
        meio_a = a + w / 2 / raio_m
        a += w / raio_m
        if c == " ":
            continue
        g = Image.new("L", (int(w * 2), int(2.0 * PX)), 0)
        ImageDraw.Draw(g).text((g.width / 2, g.height / 2), c, font=fonte, fill=255, anchor="mm")
        g = g.rotate(-math.degrees(meio_a), resample=Image.BICUBIC, expand=True)
        cx, cy = p(16.24 * math.sin(meio_a), 16.24 * math.cos(meio_a))
        tela.paste(Image.new("RGB", g.size, branco), (int(cx - g.width / 2), int(cy - g.height / 2)), g)
    a = (volta + 0.5) * math.pi / 2
    for q in (-0.11, 0.0, 0.11):
        cx, cy = 16.28 * math.sin(a + q), 16.28 * math.cos(a + q)
        rr = 0.44 if q == 0 else 0.26
        d.polygon([p(cx + rr * (1 if k % 2 == 0 else 0.46) * math.sin(k * math.pi / 6 + a), cy + rr * (1 if k % 2 == 0 else 0.46) * math.cos(k * math.pi / 6 + a)) for k in range(12)], fill=ouro)

out = np.asarray(tela).astype(np.float32) / 255.0
# Um grão levíssimo e largo, para a pedra não ser de plástico.
n = rng.normal(0, 1, (N // 64, N // 64)).astype(np.float32)
n = np.asarray(Image.fromarray(n).resize((N, N), Image.BICUBIC))
out = np.clip(out * (1.0 + 0.018 * n[..., None]), 0, 1)
OUT.mkdir(parents=True, exist_ok=True)
Image.fromarray((out * 255 + 0.5).astype(np.uint8)).resize((LADO, LADO), Image.LANCZOS).save(OUT / "chao.jpg", quality=92, subsampling=0)
Image.fromarray((luz * 255).astype(np.uint8)).resize((LADO // 2, LADO // 2), Image.LANCZOS).save(OUT / "chao_luz.jpg", quality=90)

# A fita: branco sobre transparente, repete-se à volta do estádio.
f = ImageFont.truetype(FONTE, 108)
frase = "TAÇA DE VOLTARA     1 CONTRA 1     SÓ UM FICA DE PÉ     "
w = int(f.getlength(frase))
fita = Image.new("L", (w, 128), 0)
ImageDraw.Draw(fita).text((0, 60), frase, font=f, fill=255, anchor="lm")
fita.resize((2048, 64), Image.LANCZOS).save(OUT / "fita.png")
print("feito", OUT, w)
