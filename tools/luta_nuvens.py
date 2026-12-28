#!/usr/bin/env python3
"""A textura do mar de nuvens do FAÍSCA CELESTE (shaders/fight_tapete.gdshader, estilo 2): repete-se sem emenda.

    python3 tools/luta_nuvens.py        -> art/fight/nuvens.png

R = a altura (0 nas abertas, onde se vê o céu lá em baixo), G = a luz que cada tufo apanha, de cima e da esquerda, B = o fofo pequeno.
"""
from pathlib import Path

import numpy as np
from PIL import Image

N = 512
SAIDA = Path(__file__).resolve().parents[1] / "art" / "fight" / "nuvens.png"
dado = np.random.default_rng(12)
yy, xx = np.mgrid[0:N, 0:N] / N


def bolas(alt, quantas, rmin, rmax, sobre=None):
    """Junta calotes de esfera ao relevo; as pequenas só nascem em cima das grandes."""
    for _ in range(quantas):
        cx, cy, r = dado.random(), dado.random(), dado.uniform(rmin, rmax)
        base = 0.0
        if sobre is not None:
            base = sobre[int(cy * N) % N, int(cx * N) % N]
            if base <= 0.02:
                continue
            base = max(base - r * 0.35, 0.0)
        dx = np.abs(xx - cx)
        dy = np.abs(yy - cy)
        d2 = np.minimum(dx, 1 - dx) ** 2 + np.minimum(dy, 1 - dy) ** 2
        alt = np.maximum(alt, np.where(d2 < r * r, base + np.sqrt(np.maximum(r * r - d2, 0.0)), 0.0))
    return alt


def suave(a, vezes):
    for _ in range(vezes):
        a = (a * 4 + sum(np.roll(a, s, e) for s in (1, -1) for e in (0, 1)) * 2 + sum(np.roll(np.roll(a, s, 0), t, 1) for s in (1, -1) for t in (1, -1))) / 16
    return a


grande = bolas(np.zeros((N, N)), 46, 0.05, 0.12)
alto = bolas(grande.copy(), 260, 0.016, 0.040, grande)
alto = suave(alto, 3)
gx = (np.roll(alto, -1, 1) - np.roll(alto, 1, 1)) * N / 2
gy = (np.roll(alto, -1, 0) - np.roll(alto, 1, 0)) * N / 2
n = np.stack([-gx, -gy, np.full_like(gx, 1.1)], -1)
n /= np.linalg.norm(n, axis=-1, keepdims=True)
luz = np.clip((n * (np.array([-0.55, -0.55, 0.63]))).sum(-1), 0, 1)
luz = suave(luz, 2)
altura = np.clip(suave(alto, 2) / alto.max(), 0, 1) ** 0.8
fofo = suave(bolas(np.zeros((N, N)), 420, 0.012, 0.035), 3)
fofo /= fofo.max()
Image.fromarray((np.stack([altura, luz, fofo], -1) * 255).astype("uint8")).save(SAIDA, optimize=True)
print(SAIDA, SAIDA.stat().st_size // 1024, "KB")
