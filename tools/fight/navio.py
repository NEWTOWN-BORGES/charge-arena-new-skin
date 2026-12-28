"""As imagens do navio da LUTA que não saem do Blender (art/fight/): navio_tabuas.jpg, navio_ferro.png e navio_ondas.png.

    PYTHONPATH=<PIL e numpy> python3 tools/fight/navio.py [pasta]

tabuas: 4,8 x 9,6 m de convés que se repete sem se notar (o lado das tábuas é o da imagem ao alto); ferro: a âncora do capitão, em
máscara, para a vela e para o meio da rosa-dos-ventos; ondas: o relevo do mar (x, y da normal; altura; renda de espuma), que também se repete."""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "art" / "fight"
rng = np.random.default_rng(12)


def cor(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255.0


def grao(h, w, sy, sx):
    """Ruído que se repete, com `sy` e `sx` pontos de tamanho; média 0, desvio 1."""
    f = np.fft.rfft2(rng.standard_normal((h, w)))
    fy, fx = np.fft.fftfreq(h)[:, None], np.fft.rfftfreq(w)[None]
    f *= np.exp(-2.0 * (math.pi ** 2) * ((fy * sy) ** 2 + (fx * sx) ** 2))
    n = np.fft.irfft2(f, (h, w)).astype(np.float32)
    return (n - n.mean()) / n.std()


def degrau(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def tabuas():
    W, H, N = 1024, 2048, 16
    larg = W // N                                                                  # 0,30 m
    px = W / 4.8
    fio = grao(H, W, 260.0, 1.3) * 0.6 + grao(H, W, 90.0, 0.7) * 0.4               # os veios finos
    largo = grao(H, W, 420.0, 7.0)
    torto = grao(H, W, 300.0, 26.0)
    mancha = grao(H, W, 60.0, 40.0)
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    out = np.empty((H, W, 3), np.float32)
    c1, c2, c3 = cor("#dba56a"), cor("#b87a45"), cor("#cb8f52")
    linha = np.zeros((H, W), np.float32)
    luz = np.zeros((H, W), np.float32)
    cortes = [0, H // 3, 2 * H // 3, H]                                             # três tábuas por fila, sem sobrar linha nenhuma
    for k in range(N):
        a, b = k * larg, (k + 1) * larg
        sai = int((k * 0.37 % 1.0) * (H // 3))
        for j in range(3):
            comp = cortes[j + 1] - cortes[j]
            linhas = (np.arange(comp) + sai + cortes[j]) % H
            oy, ox = int(rng.integers(H)), int(rng.integers(W))
            pega = lambda t: t[np.ix_((linhas + oy) % H, (np.arange(a, b) + ox) % W)]
            f, l, tt, m = pega(fio), pega(largo), pega(torto), pega(mancha)
            u = (np.arange(larg, dtype=np.float32)[None] + 0.5) / larg - 0.5
            v = (np.arange(comp, dtype=np.float32)[:, None] + 0.5) / px
            # Os anéis da árvore: linhas que correm a tábua e se fecham em bico.
            meio = rng.uniform(-0.35, 0.35)
            anel = np.sin(((u - meio) ** 2 * rng.uniform(26, 46) + tt * 0.55 + v * rng.uniform(-0.5, 0.5)) * math.tau * 0.75)
            tom = rng.uniform(0.0, 1.0)
            base = c1 * (1 - tom) + c2 * tom
            base = base * 0.72 + c3 * 0.28
            claro = 1.0 + rng.uniform(-0.07, 0.07) + 0.045 * f + 0.05 * l + 0.045 * anel + 0.025 * m
            c = base[None, None] * claro[..., None]
            c *= 1.0 + np.stack([0.010 * l, 0.0 * l, -0.020 * l], -1)
            if rng.random() < 0.30:                                                # um nó
                ky, kx = rng.uniform(0.15, 0.85) * comp, rng.uniform(0.25, 0.75) * larg
                yy, xx = np.mgrid[0:comp, 0:larg].astype(np.float32)
                d = np.sqrt(((yy - ky) / 1.9) ** 2 + (xx - kx) ** 2)
                r = rng.uniform(5.0, 8.0)
                c *= (1.0 - 0.36 * np.exp(-(d / r) ** 2) + 0.06 * np.sin(d * 1.1) * np.exp(-(d / (r * 3.0)) ** 2))[..., None]
            # Os tacos que tapam as cavilhas, nas pontas.
            yy, xx = np.mgrid[0:comp, 0:larg].astype(np.float32)
            for py in (13.0, comp - 13.0, comp * 0.5):
                for q in (0.27, 0.73):
                    d = np.hypot(yy - py, xx - q * larg)
                    c *= (1.0 - 0.42 * np.exp(-((d - 4.0) / 0.9) ** 2) - 0.13 * (d < 3.6) + 0.10 * np.exp(-(((yy - py - 3.0) / 1.6) ** 2 + ((xx - q * larg) / 3.0) ** 2)))[..., None]
            out[np.ix_(linhas, np.arange(a, b))] = c
            # A calafetagem: a linha escura entre as tábuas, com um lado da aresta a apanhar luz.
            borda = np.minimum(np.arange(larg) + 0.5, larg - np.arange(larg) - 0.5)[None].repeat(comp, 0)
            topo = np.minimum(np.arange(comp) + 0.5, comp - np.arange(comp) - 0.5)[:, None].repeat(larg, 1)
            perto = np.minimum(borda, topo + 0.6)
            linha[np.ix_(linhas, np.arange(a, b))] = 1.0 - degrau(1.7, 3.3, perto)
            lado = np.where(np.arange(larg)[None] < larg / 2, 1.0, -0.55)
            luz[np.ix_(linhas, np.arange(a, b))] = np.exp(-((borda - 4.6) / 1.5) ** 2) * lado
    out *= (1.0 + 0.10 * luz)[..., None]
    out = out * (1 - linha[..., None]) + cor("#4a2e1a") * (0.92 + 0.10 * fio[..., None] * 0.5) * linha[..., None]
    im = Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8))
    im.save(OUT / "navio_tabuas.jpg", quality=91, subsampling=0)
    print("tabuas", im.size, (OUT / "navio_tabuas.jpg").stat().st_size // 1024, "KB")


def ferro():
    """A âncora do capitão, com um cabo à volta: desenhada grande e reduzida."""
    n, ss = 512, 4
    im = Image.new("L", (n * ss, n * ss), 0)
    d = ImageDraw.Draw(im)
    e = n * ss
    p = lambda x, y: (e * (0.5 + x), e * (0.5 - y))
    g = lambda w: int(e * w)

    def traco(pts, w, c=255):
        d.line([p(*q) for q in pts], fill=c, width=g(w), joint="curve")
        for q in (pts[0], pts[-1]):
            cx, cy = p(*q)
            d.ellipse([cx - g(w) / 2, cy - g(w) / 2, cx + g(w) / 2, cy + g(w) / 2], fill=c)
    traco([(0, 0.25), (0, -0.34)], 0.070)
    traco([(-0.185, 0.165), (0.185, 0.165)], 0.056)
    for k in (-1, 1):
        cx, cy = p(k * 0.185, 0.165)
        d.ellipse([cx - g(0.040), cy - g(0.040), cx + g(0.040), cy + g(0.040)], fill=255)
    arco = [(0.305 * math.cos(math.pi * (1.08 + 0.84 * i / 40)), -0.045 + 0.315 * math.sin(math.pi * (1.08 + 0.84 * i / 40))) for i in range(41)]
    traco(arco, 0.070)
    for k in (-1, 1):
        d.polygon([p(k * 0.392, -0.120), p(k * 0.205, -0.150), p(k * 0.330, 0.045)], fill=255)
    d.polygon([p(-0.085, -0.335), p(0.085, -0.335), p(0.0, -0.435)], fill=255)
    cx, cy = p(0, 0.322)
    d.ellipse([cx - g(0.086), cy - g(0.086), cx + g(0.086), cy + g(0.086)], fill=255)
    d.ellipse([cx - g(0.044), cy - g(0.044), cx + g(0.044), cy + g(0.044)], fill=0)
    # O cabo que a abraça.
    cabo = [(0.045 + 0.150 * math.sin(t * 5.2) * (0.45 + 0.55 * t), 0.25 - 0.55 * t) for t in [i / 60 for i in range(61)]]
    traco(cabo, 0.050, 0)
    traco(cabo, 0.026, 255)
    im = im.resize((n, n), Image.LANCZOS)
    im.save(OUT / "navio_ferro.png", optimize=True)
    print("ferro", im.size, (OUT / "navio_ferro.png").stat().st_size // 1024, "KB")


def renda(n, quantos, grossura):
    """A renda da espuma: a rede entre bolhas (Worley), que se repete. 1 nos fios, 0 dentro das bolhas."""
    p = rng.uniform(0, n, (quantos, 2))
    roda = np.concatenate([p + np.array([i, j]) * n for i in (-1, 0, 1) for j in (-1, 0, 1)]).astype(np.float32)
    folga = 2.4 * n / math.sqrt(quantos)
    roda = roda[((roda > -folga) & (roda < n + folga)).all(1)]
    out = np.empty((n, n), np.float32)
    x = np.arange(n, dtype=np.float32) + 0.5
    for y in range(n):
        perto = roda[np.abs(roda[:, 0] - y) < folga]
        d = np.sort((perto[:, 0, None] - y - 0.5) ** 2 + (perto[:, 1, None] - x[None]) ** 2, axis=0)[:2]
        d = np.sqrt(d)
        out[y] = d[1] - d[0]
    t = n / math.sqrt(quantos)
    return 1.0 - degrau(0.02, grossura, out / t)


def ondas():
    """O mar: ondas de muitos tamanhos, quase todas no mesmo sentido (o do vento), afiadas nas cristas; no alfa, a renda da espuma."""
    n = 512
    L = 24.0                                                                       # metros que a imagem cobre
    f = np.fft.fftfreq(n, L / n) * math.tau
    kx, ky = np.meshgrid(f, f)
    k = np.hypot(kx, ky)
    k[0, 0] = 1.0
    vento = np.array([0.42, 0.91])
    lado = (kx * vento[0] + ky * vento[1]) / k
    esp = np.exp(-1.0 / (k * 1.35) ** 2) / k ** 4.3 * (0.10 + 0.90 * lado ** 4) * np.exp(-(k / 17.0) ** 2)
    fase = np.exp(1j * rng.uniform(0, math.tau, (n, n))) * np.sqrt(esp)
    fase[0, 0] = 0
    h = np.real(np.fft.ifft2(fase))
    s = h.std()
    h = h / s
    h = h + 0.22 * (h ** 2 - 1.0)                                                  # as cristas em bico, os vales largos
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    e = max(np.percentile(np.abs(gx), 99.6), np.percentile(np.abs(gy), 99.6))
    esp = np.maximum(renda(n, 420, 0.30), renda(n, 1900, 0.34) * 0.62)
    chans = [np.clip(0.5 - gx / e * 0.5, 0, 1), np.clip(0.5 - gy / e * 0.5, 0, 1), np.clip(0.5 + h * 0.16, 0, 1), np.clip(esp, 0, 1)]
    im = Image.fromarray((np.stack(chans, -1) * 255 + 0.5).astype(np.uint8), "RGBA")
    im.save(OUT / "navio_ondas.png", optimize=True)
    print("ondas", im.size, (OUT / "navio_ondas.png").stat().st_size // 1024, "KB")


tabuas()
ferro()
ondas()
