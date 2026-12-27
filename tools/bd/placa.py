"""Passa a tinta uma captura do jogo (uma arena vazia) para servir de fundo: manchas lisas, sombra em degraus, traço e tracejado.

    python3 placa.py <captura.png> <saída.jpg> [largura]
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd


def kuwahara(a, r):
    """Alisa sem comer as beiras: em cada píxel fica a média do quadrante mais calmo."""
    lum = a.mean(-1)
    k = r + 1
    cantos = []
    for dy in (-r, 0):
        for dx in (-r, 0):
            o = (-(dy + r // 2), -(dx + r // 2))
            m = nd.uniform_filter(a, (k, k, 1), origin=(o[0], o[1], 0), mode="nearest")
            l1, l2 = nd.uniform_filter(lum, k, origin=o, mode="nearest"), nd.uniform_filter(lum * lum, k, origin=o, mode="nearest")
            cantos.append((m, l2 - l1 * l1))
    v = np.argmin(np.stack([c[1] for c in cantos]), 0)
    return np.take_along_axis(np.stack([c[0] for c in cantos]), v[None, ..., None], 0)[0]


def tinta(im, largura=2160):
    im = im.convert("RGB").resize((largura, round(im.height * largura / im.width)), Image.LANCZOS)
    a = np.asarray(im, np.float32) / 255
    e = largura / 1080
    liso = kuwahara(kuwahara(a, int(3 * e)), int(2 * e))
    # A luz em degraus, com a passagem curta.
    lum = np.maximum(liso.max(-1, keepdims=True), 1e-3)
    n = 6.0
    x = np.sqrt(lum) * n
    degrau = (np.floor(x) + np.clip((x - np.floor(x) - 0.5) * 3.2 + 0.5, 0, 1)) / n
    cor = liso * (degrau ** 2 / lum) ** 0.75
    c = cor.mean(-1, keepdims=True)
    cor = np.clip(c + (cor - c) * 1.22, 0, 1)
    cor = np.clip((cor - 0.5) * 1.08 + 0.5, 0, 1)
    # O traço: a diferença entre dois desfoques, que engrossa onde o contraste é maior.
    g = np.log(liso.mean(-1) + 0.05) + 0.35 * (liso[..., 0] - liso[..., 2])
    d = nd.gaussian_filter(g, 1.0 * e) - nd.gaussian_filter(g, 2.4 * e)
    traco = np.clip((-d - 0.035) / 0.060, 0, 1)
    pequenos, k = nd.label(traco > 0.25)
    if k:
        tam = nd.sum(np.ones_like(traco), pequenos, np.arange(k + 1))
        traco = traco * (tam[pequenos] > 60 * e)
    # Tracejado nas sombras.
    h, w = traco.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    passo = 7.5 * e
    r = np.abs(((xx * 0.64 + yy * 0.77) % passo) - passo / 2)
    zona = np.clip((0.24 - nd.gaussian_filter(liso.mean(-1), 3 * e)) / 0.16, 0, 1)
    risca = np.clip(0.5 + 1.0 * e * zona - r, 0, 1) * (zona > 0.05)
    preto = np.array([0.055, 0.040, 0.085], np.float32)
    cor = cor * (1 - 0.45 * risca[..., None]) + preto * 0.45 * risca[..., None]
    cor = cor * (1 - 0.88 * traco[..., None]) + preto * 0.88 * traco[..., None]
    return Image.fromarray((np.clip(cor, 0, 1) * 255 + 0.5).astype(np.uint8))


if __name__ == "__main__":
    tinta(Image.open(sys.argv[1]), int(sys.argv[3]) if len(sys.argv) > 3 else 2160).save(sys.argv[2], quality=93)
