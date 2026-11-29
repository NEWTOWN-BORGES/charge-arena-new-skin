#!/usr/bin/env python3
"""Texturas dos mapas do Castle Siege (sem amostras, só numpy + Pillow):

    /usr/bin/python3 tools/compose_world_textures.py

Escreve em art/castle_siege/ (256×256, repetem-se sem emendas; o jogo aplica-as em triplanar,
multiplicadas pela cor de cada peça, por isso são quase neutras):
  chao_cor / chao_normal       grão de terra e de relva (o chão das ilhas e da floresta)
  casca_cor / casca_normal     casca das árvores (sulcos ao alto)
  rocha_cor / rocha_normal     rocha (manchas e fendas)
  madeira_cor / madeira_normal tábuas (veios ao comprido)
  folhas_cor                   folhagem (manchas de luz e sombra)
  painel_cor / painel_normal   chapas de metal com juntas e rebites (o convés do ESPAÇO)
"""
import os
import numpy as np
from PIL import Image

N = 256
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "art", "castle_siege")
rng = np.random.default_rng(7)


def fbm(octaves=5, base=4, sx=1, sy=1):
    """Ruído fractal que dá a volta nas beiras; sx/sy esticam (veios, sulcos)."""
    out = np.zeros((N, N))
    amp = 1.0
    for o in range(octaves):
        cx, cy = base * sx * 2 ** o, base * sy * 2 ** o
        grid = rng.random((cy, cx))
        x = np.linspace(0, cx, N, endpoint=False)
        y = np.linspace(0, cy, N, endpoint=False)
        x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
        tx, ty = x - x0, y - y0
        tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
        x1, y1 = (x0 + 1) % cx, (y0 + 1) % cy
        a = grid[y0][:, x0] * (1 - tx) + grid[y0][:, x1] * tx
        b = grid[y1][:, x0] * (1 - tx) + grid[y1][:, x1] * tx
        out += (a * (1 - ty)[:, None] + b * ty[:, None]) * amp
        amp *= 0.5
    out -= out.min()
    return out / out.max()


def save_rgb(name, tone, tint=(1.0, 1.0, 1.0)):
    rgb = np.clip(np.stack([tone * tint[0], tone * tint[1], tone * tint[2]], axis=-1), 0, 1)
    Image.fromarray((rgb * 255).round().astype(np.uint8), "RGB").save(os.path.join(OUT, name + ".png"))


def save_normal(name, height, strength):
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * N / 64.0
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * N / 64.0
    nx, ny, nz = -dx * strength, dy * strength, np.ones_like(dx)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / length, ny / length, nz / length], axis=-1) * 0.5 + 0.5
    Image.fromarray((n * 255).round().astype(np.uint8), "RGB").save(os.path.join(OUT, name + ".png"))


os.makedirs(OUT, exist_ok=True)
# Chão: grão largo + grão fino + pedrinhas.
g1, g2, g3 = fbm(5, 4), fbm(4, 16), fbm(2, 64)
pebbles = np.clip((g3 - 0.72) * 6.0, 0, 1)
tone = 0.80 + 0.14 * (g1 - 0.5) + 0.12 * (g2 - 0.5) + 0.10 * pebbles
save_rgb("chao_cor", tone)
save_normal("chao_normal", 0.35 * g2 + 0.25 * g3 + 0.3 * pebbles, 3.0)
# Casca: sulcos ao alto (esticado em X), escuros no fundo dos sulcos.
s = fbm(5, 4, sx=6, sy=1)
grooves = np.abs(np.sin(s * np.pi * 7.0))
tone = 0.62 + 0.36 * grooves + 0.08 * (fbm(3, 16) - 0.5)
save_rgb("casca_cor", tone)
save_normal("casca_normal", grooves * 0.8 + 0.2 * fbm(3, 16), 4.0)
# Rocha: manchas largas, fendas finas.
r1, r2 = fbm(5, 3), fbm(4, 12)
cracks = np.clip(1.0 - np.abs(r2 - 0.5) * 14.0, 0, 1)
tone = 0.78 + 0.20 * (r1 - 0.5) + 0.08 * (r2 - 0.5) - 0.25 * cracks
save_rgb("rocha_cor", tone)
save_normal("rocha_normal", 0.6 * r1 + 0.3 * r2 - 0.4 * cracks, 3.5)
# Madeira: veios ao comprido (esticado em Y) e nós.
w = fbm(5, 3, sx=1, sy=8)
grain = 0.5 + 0.5 * np.sin(w * np.pi * 10.0)
tone = 0.72 + 0.22 * grain + 0.06 * (fbm(3, 16) - 0.5)
save_rgb("madeira_cor", tone)
save_normal("madeira_normal", grain * 0.6, 2.5)
# Folhas: manchas de luz e sombra.
f1, f2 = fbm(4, 8), fbm(3, 32)
tone = 0.78 + 0.24 * (f1 - 0.5) + 0.14 * (f2 - 0.5)
save_rgb("folhas_cor", tone)
# Painel: chapas de metal (4 × 4 por textura), juntas escuras, rebites nos cantos, um escovado leve.
yy, xx = np.mgrid[0:N, 0:N]
cell = N // 4
u = (xx % cell) / cell
v = (yy % cell) / cell
edge = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)) * cell
seam = np.clip(1.0 - edge / 1.6, 0, 1)
plate = rng.random((4, 4))[yy // cell, xx // cell]
brushed = fbm(4, 4, sx=8, sy=1)
rivet = np.zeros((N, N))
for cu in (0.09, 0.91):
    for cv in (0.09, 0.91):
        d = np.hypot((u - cu) * cell, (v - cv) * cell)
        rivet = np.maximum(rivet, np.clip(1.0 - d / 2.2, 0, 1))
tone = 0.86 + 0.08 * (plate - 0.5) + 0.05 * (brushed - 0.5) - 0.34 * seam + 0.06 * rivet
save_rgb("painel_cor", tone)
save_normal("painel_normal", -0.8 * seam + 0.5 * rivet + 0.08 * brushed, 3.0)
print("escrito", OUT)
