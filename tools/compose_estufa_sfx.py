"""Os sons com sítio da ESTUFA VIVA (audio/fps/estufa_*.ogg): a fonte, o ribeiro, a casa das máquinas e o aviário. Dão a volta sem
costura; o jogo põe-nos no mapa (scripts/fps/tactic_map.gd), baixos, por cima do ambiente da arena da Estufa.

    PYTHONPATH=... python3 tools/compose_estufa_sfx.py"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compose_arena_sfx as A  # noqa: E402
from compose_arena_sfx import SR, after, air, band, bird, drift, env, far, glide, iron, lowpass, put, scatter, swell, t_of, trickle  # noqa: E402

A.TURN = 10.0
A.N = int(SR * A.TURN)
A.T = np.arange(A.N) / A.N
A.OUT = os.path.join(A.ROOT, "audio", "fps")


def both(x):
    return np.vstack([x, np.roll(x, 7000)])


def estufa_fonte():
    """A taça a transbordar para o tanque."""
    return both(trickle(60, 460, 1500) * 0.20 + trickle(34, 900, 2300) * 0.10 + air(420, 1900) * drift(9, 0.6, 1.0) * 0.030)


def estufa_ribeiro():
    """Água a correr entre pedras, com o cano ao fundo."""
    return both(trickle(24, 320, 980) * 0.24 + air(260, 1000) * drift(7, 0.5, 1.0) * 0.026)


def estufa_maquinas():
    """Rodas dentadas devagar, um tique certo, vapor de vez em quando."""
    t = np.arange(A.N) / SR
    hum = sum(l * np.sin(2 * np.pi * f * t) for f, l in ((110, 0.5), (165, 0.28), (220, 0.22), (330, 0.08))) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.8 * t))
    bed = both(hum * 0.030)
    for k in range(16):
        tick = np.sin(glide(0.05, 1250, 900)) * env(0.05, 0.002, 70)
        put(bed, far(tick, 2200, 0.25), k * 0.625, 0.05 if k % 2 else 0.09)
    for k in range(4):
        put(bed, iron(260 + 40 * (k % 2), 1.4), 0.3 + k * 2.5, 0.055)
    puff = lowpass(band(A.rng.standard_normal(int(SR * 1.5)), 500, 2200), 2400) * swell(1.5, 0.18)
    put(bed, far(puff / puff.std(), 2000, 0.3), 5.6, 0.030)
    return bed


def squawk():
    """Uma arara: rouca, a subir e a descer."""
    n = 0.34
    f = A.rng.uniform(640, 820)
    ph = glide(n, f * 0.9, f * 1.45, f * 1.05)
    x = np.sign(np.sin(ph)) * 0.5 + np.sin(ph * 2) * 0.4 + np.sin(ph * 3) * 0.25
    x *= 0.65 + 0.35 * np.sin(2 * np.pi * 58 * t_of(n))
    return far(band(x, 700, 2600) * swell(n, 0.22), 2400, 0.3)


def estufa_aves():
    """O aviário: conversas de araras, com intervalos."""
    bed = both(air(200, 500) * 0.004)
    for when in (0.8, 1.35, 3.9, 6.2, 6.6, 7.05, 9.1):
        put(bed, squawk(), when, A.rng.uniform(0.10, 0.20), A.rng.uniform(-0.5, 0.5))
    scatter(bed, lambda: bird(0), 5, (0.05, 0.14))
    scatter(bed, lambda: bird(2), 2, (0.05, 0.10))
    return bed


if __name__ == "__main__":
    os.makedirs(A.OUT, exist_ok=True)
    for k, make in enumerate((estufa_fonte, estufa_ribeiro, estufa_maquinas, estufa_aves)):
        A.rng = np.random.default_rng(300 + k)
        A.fx.rng = np.random.default_rng(400 + k)
        A.write(make.__name__, make(), True)
