"""A textura das plantas do BROTO na LUTA (art/fight/flora.png): uma folha só, 1024 x 1024.

    python3 tools/blender/luta_flora_textura.py

Metade esquerda: casca de árvore, que se repete para os lados e ao comprido. Metade direita, em cima: a folha, com a nervura do meio e
as dos lados; em baixo: a pétala e o grão (musgo, terra, pedra). Em cada ponto: R e G = a inclinação do relevo (128 = liso), B = a
altura, A = o tom. O sombreador (shaders/fight_planta.gdshader) faz com isto o relevo, as sombras das gretas e o brilho.
"""
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "fight" / "flora.png"
SIZE = 1024
GUTTER = 16                 # à volta de cada parte, para as reduções não misturarem vizinhos
SLOPE = 0.055               # inclinação (altura por ponto) que dá o máximo do canal


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(w, h, fx, fy, seed):
    """Ruído macio que se repete: fx por fy manchas."""
    g = np.random.default_rng(seed).random((fy, fx))
    x = np.arange(w) / w * fx
    y = np.arange(h) / h * fy
    x0, y0 = x.astype(int), y.astype(int)
    tx, ty = smooth(0, 1, x - x0), smooth(0, 1, y - y0)
    a = g[y0 % fy][:, x0 % fx] * (1 - tx) + g[y0 % fy][:, (x0 + 1) % fx] * tx
    b = g[(y0 + 1) % fy][:, x0 % fx] * (1 - tx) + g[(y0 + 1) % fy][:, (x0 + 1) % fx] * tx
    return a * (1 - ty)[:, None] + b * ty[:, None]


def fbm(w, h, fx, fy, seed, octaves=4):
    out, amp, total = np.zeros((h, w)), 1.0, 0.0
    for k in range(octaves):
        out += noise(w, h, fx * 2 ** k, fy * 2 ** k, seed + k * 17) * amp
        total += amp
        amp *= 0.5
    return out / total


def cells(u, v, nx, ny, seed):
    """Placas (Worley) que se repetem: distância à borda da placa e um número de cada uma."""
    dice = np.random.default_rng(seed)
    jx, jy, tag = dice.random((ny, nx)), dice.random((ny, nx)), dice.random((ny, nx))
    x, y = (u % 1.0) * nx, (v % 1.0) * ny
    cx, cy = np.floor(x).astype(int), np.floor(y).astype(int)
    first = np.full(u.shape, 9.0)
    second = np.full(u.shape, 9.0)
    who = np.zeros(u.shape)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            gx, gy = (cx + ox) % nx, (cy + oy) % ny
            d = np.hypot(cx + ox + 0.12 + 0.76 * jx[gy, gx] - x, cy + oy + 0.12 + 0.76 * jy[gy, gx] - y)
            near = d < first
            second = np.where(near, first, np.minimum(second, d))
            who = np.where(near, tag[gy, gx], who)
            first = np.where(near, d, first)
    return second - first, who


def groove(edge, reach, thin):
    """De uma distância de Worley faz pontos da folha a sério (as placas são compridas) e abre a greta: larga ao comprido, fina de través."""
    gx = (np.roll(edge, -1, 1) - np.roll(edge, 1, 1)) * 0.5
    gy = (np.roll(edge, -1, 0) - np.roll(edge, 1, 0)) * 0.5
    steep = np.hypot(gx, gy) + 1e-4
    along = np.abs(gy) / steep                      # 1 = a greta corta de través
    return smooth(0.0, 1.0, edge / steep / (reach * (1.0 - along) + thin * along))


def bark(w, h):
    u, v = np.meshgrid(np.arange(w) / w, np.arange(h) / h)
    # As gretas serpenteiam: o mesmo desenho, torcido por ruído largo.
    wu = u + 0.085 * (fbm(w, h, 3, 3, 5) - 0.5) + 0.022 * (fbm(w, h, 9, 10, 6) - 0.5)
    wv = v + 0.060 * (fbm(w, h, 4, 3, 7) - 0.5)
    edge, who = cells(wu, wv, 7, 3, 11)
    small, _ = cells(wu + 0.012 * np.sin(v * 2 * np.pi * 3), wv, 17, 5, 12)
    wide = 0.55 + 0.9 * fbm(w, h, 5, 4, 13, 2)
    plate = groove(edge, 26.0 * wide, 7.0 * wide)
    chips = groove(small, 9.0, 2.5)
    fibre = 1.0 - np.abs(2.0 * fbm(w, h, 34, 4, 21, 3) - 1.0) * 1.6
    fine = fbm(w, h, 120, 26, 31, 2)
    # Placas altas e compridas, riscadas por fibras e lascas; o fundo das gretas fica em sombra.
    high = plate * (0.52 + 0.20 * chips + 0.26 * fibre + 0.10 * (who - 0.5)) + 0.07 * fine
    high = np.clip(high / 1.02, 0, 1)
    tone = 0.5 + 0.34 * (who - 0.5) + 0.60 * (fbm(w, h, 3, 3, 41, 3) - 0.5) + 0.34 * (fibre - 0.5) - 0.18 * (1 - chips)
    return high, np.clip(tone, 0, 1)


def leaf(w, h):
    x = np.abs(np.linspace(-1, 1, w))[None, :].repeat(h, 0)
    t = np.linspace(1, 0, h)[:, None].repeat(w, 1)              # em cima da imagem a ponta
    sidea = np.linspace(-1, 1, w)[None, :].repeat(h, 0)
    # As nervuras dos lados saem do meio e sobem para a borda; entre elas a folha enche como uma almofada.
    n = 7.5
    p = (t - 0.30 * x ** 0.85 + 0.018 * (sidea > 0)) * n
    off = np.abs(p - np.round(p))
    vein = np.exp(-(off / (0.055 + 0.03 * (1 - x))) ** 2) * smooth(0.02, 0.10, t) * (1 - 0.55 * x)
    mid = np.exp(-(x / (0.050 * (1.15 - t))) ** 2)
    puff = np.sin(np.clip(off, 0, 0.5) * np.pi) ** 0.8
    grain = fbm(w, h, 40, 40, 51, 2)
    small = np.abs(np.sin(p * np.pi * 3.0 + x * 9)) ** 0.5
    vein *= 1 - mid
    high = 0.40 + 0.30 * puff * (1 - 0.35 * x) * (1 - mid) + 0.04 * small + 0.05 * (grain - 0.5) - 0.14 * vein + 0.44 * mid - 0.20 * smooth(0.88, 1.0, x)
    tone = np.clip(0.44 + 0.42 * vein + 0.54 * mid + 0.16 * (fbm(w, h, 5, 5, 52) - 0.5) - 0.20 * smooth(0.5, 1.0, x) * (1 - vein), 0, 1)
    return np.clip(high, 0, 1), tone


def petal(w, h):
    x = np.linspace(-1, 1, w)[None, :].repeat(h, 0)
    t = np.linspace(1, 0, h)[:, None].repeat(w, 1)
    # Veios finos que abrem em leque do pé para a borda.
    fan = x * (1.0 + 0.35 * t) + 0.02 * np.sin(t * 9)
    lines = np.abs(np.sin(fan * np.pi * 6.5)) ** 0.7
    hair = np.abs(np.sin(fan * np.pi * 15 + 1.0)) ** 0.8
    wave = 0.5 + 0.5 * np.sin(t * 11 + np.abs(x) * 4) * smooth(0.55, 1.0, t)
    high = 0.35 + 0.22 * lines + 0.08 * hair + 0.16 * wave - 0.16 * np.exp(-(x / 0.05) ** 2) - 0.10 * smooth(0.9, 1.0, np.abs(x))
    tone = 0.62 * lines + 0.28 * hair + 0.10 * fbm(w, h, 4, 4, 61)
    return np.clip(high, 0, 1), np.clip(tone, 0, 1)


def grain(w, h):
    u, v = np.meshgrid(np.arange(w) / w, np.arange(h) / h)
    a, who = cells(u + 0.02 * (fbm(w, h, 6, 12, 71) - 0.5), v, 14, 28, 72)
    high = 0.25 + 0.55 * smooth(0.0, 0.55, a) + 0.30 * (fbm(w, h, 24, 48, 73, 3) - 0.5)
    return np.clip(high, 0, 1), np.clip(0.5 + 0.55 * (who - 0.5) + 0.5 * (fbm(w, h, 5, 10, 74) - 0.5), 0, 1)


def pack(high, tone, repeat):
    if repeat:
        du = (np.roll(high, -1, 1) - np.roll(high, 1, 1)) * 0.5
        dv = (np.roll(high, -1, 0) - np.roll(high, 1, 0)) * 0.5
    else:
        dv, du = np.gradient(high)
    out = np.stack([0.5 + 0.5 * np.clip(du / SLOPE, -1, 1), 0.5 + 0.5 * np.clip(dv / SLOPE, -1, 1), high, tone], -1)
    return (out * 255 + 0.5).astype(np.uint8)


def put(sheet, part, x, y, w, h, repeat):
    """Pousa a parte na folha com a borda à volta (repetida ou esticada)."""
    g = GUTTER
    mode = "wrap" if repeat else "edge"
    sheet[y:y + h, x:x + w] = np.pad(part, ((g, g), (g, g), (0, 0)), mode=mode)


def soft(a):
    for axis in (0, 1):
        a = (np.roll(a, 1, axis) + 2 * a + np.roll(a, -1, axis)) / 4
    return a


def main():
    from PIL import Image
    sheet = np.zeros((SIZE, SIZE, 4), np.uint8)
    half, g = SIZE // 2, GUTTER
    # A casca ocupa toda a altura: ao comprido repete-se sozinha (a textura repete), por isso só tem borda dos lados.
    high, tone = bark(half - 2 * g, SIZE)
    part = pack(soft(high), tone, True)
    sheet[:, :half] = np.pad(part, ((0, 0), (g, g), (0, 0)), mode="wrap")
    high, tone = leaf(half - 2 * g, half - 2 * g)
    put(sheet, pack(soft(high), tone, False), half, 0, half, half, False)
    high, tone = petal(half // 2 - 2 * g, half - 2 * g)
    put(sheet, pack(soft(high), tone, False), half, half, half // 2, half, False)
    high, tone = grain(half // 2 - 2 * g, half - 2 * g)
    put(sheet, pack(soft(high), tone, True), half + half // 2, half, half // 2, half, True)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(OUT, optimize=True)
    print(OUT, OUT.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
