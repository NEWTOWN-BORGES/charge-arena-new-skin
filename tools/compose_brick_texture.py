#!/usr/bin/env python3
"""Textura dos tijolos do Castle Siege (sem amostras, só Python):

    /usr/bin/python3 tools/compose_brick_texture.py   (precisa de numpy e Pillow)

Escreve em art/castle_siege/:
  tijolo_cor.png      a cor (cinzento claro com grão de pedra, lascas e as beiras mais escuras);
                      o jogo multiplica-a pela cor da equipa, por isso é quase neutra
  tijolo_normal.png   o relevo (convenção OpenGL, como o Godot quer): o chanfro desenhado nas
                      beiras, o grão e as lascas — a luz apanha-os sem mudar a forma do tijolo
"""
import os
import numpy as np
from PIL import Image

N = 256
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "art", "castle_siege")
rng = np.random.default_rng(29)


def fbm(octaves=5, base=4):
    """Ruído fractal que se repete nas beiras (a textura volta a encaixar)."""
    out = np.zeros((N, N))
    amp = 1.0
    for o in range(octaves):
        cells = base * 2 ** o
        grid = rng.random((cells, cells))
        # Interpolação suave entre os pontos da grelha (com volta).
        y = np.linspace(0, cells, N, endpoint=False)
        y0 = np.floor(y).astype(int)
        t = y - y0
        t = t * t * (3 - 2 * t)
        y1 = (y0 + 1) % cells
        g = grid[y0][:, y0] * (1 - t)[None, :] + grid[y0][:, y1] * t[None, :]
        h = grid[y1][:, y0] * (1 - t)[None, :] + grid[y1][:, y1] * t[None, :]
        layer = g * (1 - t)[:, None] + h * t[:, None]
        out += layer * amp
        amp *= 0.5
    out -= out.min()
    return out / out.max()


u = (np.arange(N) + 0.5) / N
edge = np.minimum(np.minimum(u[None, :], 1 - u[None, :]), np.minimum(u[:, None], 1 - u[:, None]))   # distância à beira (0..0.5)
bevel = np.clip(edge / 0.085, 0, 1)
bevel = bevel * bevel * (3 - 2 * bevel)          # 0 na beira → 1 já dentro (o chanfro)
grain = fbm(5, 4)
fine = fbm(3, 32)
# Lascas: covinhas pequenas espalhadas.
chips = np.zeros((N, N))
yy, xx = np.mgrid[0:N, 0:N]
for _ in range(22):
    cx, cy = rng.integers(0, N, 2)
    r = rng.uniform(2.0, 6.5)
    d = np.sqrt(np.minimum(abs(xx - cx), N - abs(xx - cx)) ** 2 + np.minimum(abs(yy - cy), N - abs(yy - cy)) ** 2)
    chips = np.maximum(chips, np.clip(1 - d / r, 0, 1) ** 1.5)
height = 0.55 * bevel + 0.13 * grain + 0.06 * fine - 0.12 * chips

# A cor: clara e quase neutra, com o grão, as lascas mais escuras e a beira escura com um fio
# de luz logo por dentro (o chanfro apanha a luz).
tone = 0.84 + 0.18 * (grain - 0.5) + 0.10 * (fine - 0.5) - 0.22 * chips
rim = np.clip(1 - edge / 0.03, 0, 1)
lip = np.exp(-((edge - 0.055) / 0.012) ** 2)
tone = tone * (1 - 0.34 * rim) + 0.07 * lip
tone = np.clip(tone, 0, 1)
rgb = np.stack([tone * 1.0, tone * 0.985, tone * 0.96], axis=-1)
os.makedirs(OUT, exist_ok=True)
Image.fromarray((rgb * 255).round().astype(np.uint8), "RGB").save(os.path.join(OUT, "tijolo_cor.png"))

# O relevo (normais em convenção OpenGL: verde para cima).
strength = 6.0
dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * N / 64.0
dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * N / 64.0
nx = -dx * strength
ny = dy * strength
nz = np.ones_like(nx)
length = np.sqrt(nx * nx + ny * ny + nz * nz)
normal = np.stack([nx / length, ny / length, nz / length], axis=-1) * 0.5 + 0.5
Image.fromarray((normal * 255).round().astype(np.uint8), "RGB").save(os.path.join(OUT, "tijolo_normal.png"))
print("escrito", OUT)
