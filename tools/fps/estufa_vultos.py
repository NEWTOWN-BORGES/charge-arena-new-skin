"""As plantas que se adivinham por trás dos vidros da ESTUFA VIVA (art/fps/estufa/vultos.png), em três canais:
R = as de perto, recortadas (palmas, bananeiras, fetos, agaves), G = as de longe, desfocadas, B = as nervuras das de perto.

    PYTHONPATH=<PIL e numpy> python3 tools/fps/estufa_vultos.py

Repete-se para os lados; de baixo para cima são 4,5 m (shaders/tactic_cozido.gdshader, vidro)."""
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "art" / "fps" / "estufa" / "vultos.png"
W, H, SS = 1024, 512, 3
rng = random.Random(8)


def tela():
    return Image.new("L", (W * SS, H * SS), 0)


def poli(d, pts, v=255):
    """Desenha três vezes, para continuar do outro lado da imagem."""
    for s in (-1, 0, 1):
        d.polygon([((x + s * W) * SS, (H - y) * SS) for x, y in pts], fill=v)


def risco(d, pts, w, v=255):
    for s in (-1, 0, 1):
        d.line([((x + s * W) * SS, (H - y) * SS) for x, y in pts], fill=v, width=max(1, int(w * SS)), joint="curve")


def arco(x, y, ang, comp, cai, n=26):
    """O eixo de uma folha que sai de (x, y) e se dobra com o peso."""
    pts, a, passo = [(x, y)], ang, comp / n
    for _ in range(n):
        x += math.cos(a) * passo
        y += math.sin(a) * passo
        a += cai / n * (1 if math.cos(ang) < 0 else -1)
        pts.append((x, y))
    return pts


def palma(d, n, x, y, ang, comp, cai):
    e = arco(x, y, ang, comp, cai)
    risco(d, e, 2.2)
    risco(n, e, 1.0)
    for k in range(3, len(e) - 1):
        t = k / len(e)
        dx, dy = e[k + 1][0] - e[k][0], e[k + 1][1] - e[k][1]
        l = math.hypot(dx, dy)
        for s in (-1, 1):
            c = comp * 0.36 * math.sin(math.pi * min(1.0, t * 0.92 + 0.10)) ** 0.7
            a = math.atan2(dy, dx) + s * (1.05 - 0.55 * t)
            q = (e[k][0] + math.cos(a) * c, e[k][1] + math.sin(a) * c - c * 0.16)
            nx, ny = -math.sin(a) * 3.0, math.cos(a) * 3.0
            m = ((e[k][0] + q[0]) / 2, (e[k][1] + q[1]) / 2)
            poli(d, [e[k], (m[0] + nx, m[1] + ny), q, (m[0] - nx, m[1] - ny)])
        del l


def banana(d, n, x, y, ang, comp, cai, larg):
    e = arco(x, y, ang, comp, cai)
    cima, baixo = [], []
    for k in range(len(e) - 1):
        t = k / (len(e) - 1)
        dx, dy = e[k + 1][0] - e[k][0], e[k + 1][1] - e[k][1]
        l = math.hypot(dx, dy) or 1
        w = larg * math.sin(math.pi * min(1, max(0, t * 1.02 - 0.12))) ** 0.55 if t > 0.12 else 1.5
        w *= 1.0 - (0.35 if rng.random() < 0.12 else 0.0)
        cima.append((e[k][0] - dy / l * w, e[k][1] + dx / l * w))
        baixo.append((e[k][0] + dy / l * w, e[k][1] - dx / l * w))
        if k % 2 == 0 and t > 0.15:
            for lado in (cima, baixo):
                risco(n, [e[k], ((lado[-1][0] + e[min(k + 2, len(e) - 1)][0]) / 2, (lado[-1][1] + e[min(k + 2, len(e) - 1)][1]) / 2), lado[-1]], 0.7, 150)
    poli(d, cima + [e[-1]] + baixo[::-1])
    risco(n, e, 1.6)


def tufo(d, n, x, y, comp, quantas, abre=1.2):
    for k in range(quantas):
        a = math.pi / 2 + (k / max(1, quantas - 1) - 0.5) * 2 * abre + rng.uniform(-0.08, 0.08)
        c = comp * rng.uniform(0.75, 1.1)
        e = arco(x, y, a, c, rng.uniform(0.3, 0.9), 12)
        cima, baixo = [], []
        for i in range(len(e) - 1):
            t = i / (len(e) - 1)
            w = comp * 0.055 * (1 - t) ** 0.6 + 0.6
            dx, dy = e[i + 1][0] - e[i][0], e[i + 1][1] - e[i][1]
            l = math.hypot(dx, dy) or 1
            cima.append((e[i][0] - dy / l * w, e[i][1] + dx / l * w))
            baixo.append((e[i][0] + dy / l * w, e[i][1] - dx / l * w))
        poli(d, cima + [e[-1]] + baixo[::-1])
        risco(n, e, 0.8, 160)


def jardim(perto):
    im, ne = tela(), tela()
    d, n = ImageDraw.Draw(im), ImageDraw.Draw(ne)
    k = 1.0 if perto else 1.25
    x = 0.0
    while x < W:
        tipo = rng.choice(["palma", "banana", "tufo", "palma", "feto"])
        y0 = rng.uniform(-14, 12)
        if tipo == "palma":
            topo = rng.uniform(70, 190) * k
            risco(d, [(x, y0 - 10), (x + rng.uniform(-12, 12), topo)], 8 * k)
            for a in range(9):
                palma(d, n, x, topo, math.pi * (a + 0.5) / 9 + rng.uniform(-0.1, 0.1), rng.uniform(120, 175) * k, rng.uniform(1.1, 1.9))
        elif tipo == "banana":
            for a in range(6):
                banana(d, n, x + rng.uniform(-8, 8), y0, math.pi / 2 + (a - 2.5) * 0.30 + rng.uniform(-0.08, 0.08), rng.uniform(190, 320) * k, rng.uniform(0.6, 1.3), rng.uniform(20, 30) * k)
        elif tipo == "tufo":
            tufo(d, n, x, y0, rng.uniform(70, 120) * k, 15)
        else:
            for a in range(8):
                palma(d, n, x, y0 + 8, math.pi * (a + 0.5) / 8 + rng.uniform(-0.1, 0.1), rng.uniform(75, 115) * k, rng.uniform(0.9, 1.5))
        x += rng.uniform(58, 112) * k
    return im, ne


perto, nervuras = jardim(True)
longe, _ = jardim(False)
dobro = Image.new("L", (W * 3 * 1, H), 0)
f = longe.resize((W, H), Image.LANCZOS)
for s in range(3):
    dobro.paste(f, (s * W, 0))
f = dobro.filter(ImageFilter.GaussianBlur(5)).crop((W, 0, 2 * W, H))
r = perto.resize((W, H), Image.LANCZOS)
b = nervuras.resize((W, H), Image.LANCZOS)
Image.merge("RGB", (r, f, b)).save(OUT)
print("feito", OUT, round(np.asarray(r).mean() / 255, 3), round(np.asarray(f).mean() / 255, 3))
