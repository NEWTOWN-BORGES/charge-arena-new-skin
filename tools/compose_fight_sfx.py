"""Os sons da LUTA 1 contra 1, feitos de raiz: socos, cortes, guarda, investida, barreira, K.O. e a bancada do estádio.

    python3 tools/compose_fight_sfx.py            -> audio/sfx/fight/*.wav (mono, 44,1 kHz, 16 bits)

Cada pancada tem três camadas: o estalo (ruído curto e agudo), o corpo (um seno que cai de tom) e o metal (parciais que não são
harmónicas umas das outras: são robôs)."""
import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parents[1] / "audio" / "sfx" / "fight"
rng = np.random.default_rng(2611)


def t_of(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(n):
    return rng.standard_normal(n)


def band(x, low, high):
    """Só o que está entre duas frequências (com as bordas macias)."""
    f = np.fft.rfft(x)
    hz = np.fft.rfftfreq(len(x), 1 / RATE)
    f *= 1 / (1 + (low / np.maximum(hz, 1)) ** 6) * 1 / (1 + (hz / high) ** 6)
    return np.fft.irfft(f, len(x))


def sweep(t, a, b, curve):
    """Um seno que vai de `a` a `b` hertz, depressa ao princípio."""
    hz = b + (a - b) * np.exp(-t * curve)
    return np.sin(2 * np.pi * np.cumsum(hz) / RATE)


def metal(t, base, decay, ratios=(1.0, 1.48, 2.09, 2.76, 3.61, 4.84)):
    out = np.zeros_like(t)
    for k, r in enumerate(ratios):
        out += np.sin(2 * np.pi * base * r * t + rng.uniform(0, 6)) * np.exp(-t * decay * (1 + 0.35 * k)) / (1 + 0.5 * k)
    return out


def crush(x, drive=1.0):
    return np.tanh(x * drive)


def room(x, seconds=0.18, much=0.14):
    """Um pouco de estádio atrás."""
    tail = noise(int(RATE * seconds)) * np.exp(-np.linspace(0, 7, int(RATE * seconds)))
    tail = band(tail, 300, 4200)
    wet = np.convolve(x, tail)[: len(x) + len(tail)]
    wet /= np.abs(wet).max() + 1e-9
    out = np.zeros(len(wet))
    out[: len(x)] += x
    return out + wet * much


def save(name, x, peak=0.86):
    x = x - x.mean()
    x = x / (np.abs(x).max() + 1e-9) * peak
    fade = min(len(x), int(RATE * 0.012))
    x[-fade:] *= np.linspace(1, 0, fade)
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / (name + ".wav")), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def punch(k, heavy=False):
    t = t_of(0.42 if heavy else 0.26)
    body = sweep(t, 210 + 25 * k if not heavy else 160, 48 if heavy else 62, 26 if heavy else 38) * np.exp(-t * (9 if heavy else 17))
    snap = band(noise(len(t)), 1400, 7800) * np.exp(-t * (75 if heavy else 110))
    knock = band(noise(len(t)), 220, 1300) * np.exp(-t * (24 if heavy else 40))
    ring = metal(t, 330 + 60 * k, 34 if not heavy else 20) * 0.22
    return room(crush(body * 1.15 + snap * 0.55 + knock * 0.6 + ring, 1.7 if heavy else 1.35), 0.24 if heavy else 0.14, 0.18 if heavy else 0.10)


def whoosh(seconds, low, high, tilt=1.0):
    t = t_of(seconds)
    x = t / seconds
    shape = np.sin(np.pi * x ** (0.55 * tilt)) ** 2.2
    # O vento muda de cor a meio: três bandas que se passam umas às outras.
    a = band(noise(len(t)), low, low * 2.2) * np.exp(-((x - 0.35) / 0.25) ** 2)
    b = band(noise(len(t)), low * 1.8, high) * np.exp(-((x - 0.5) / 0.18) ** 2)
    c = band(noise(len(t)), low * 0.8, low * 1.6) * np.exp(-((x - 0.72) / 0.22) ** 2)
    return (a + b * 0.9 + c * 0.8) * shape


def blade(k):
    t = t_of(0.30)
    air = np.zeros(len(t))
    w = whoosh(0.22, 1700 + 250 * k, 9500, 0.8)
    air[: len(w)] = w
    sing = metal(t, 2300 + 210 * k, 15, (1.0, 1.51, 2.32)) * np.minimum(t * 60, 1) * 0.10
    return air + sing


def slice_hit(k, heavy=False):
    t = t_of(0.55 if heavy else 0.34)
    rip = band(noise(len(t)), 2600, 12000) * np.exp(-t * (30 if heavy else 46))
    body = sweep(t, 260, 70, 34) * np.exp(-t * (13 if heavy else 20))
    ring = metal(t, 940 + 130 * k, 9 if heavy else 14) * 0.42
    return room(crush(rip * 0.9 + body * 0.95 + ring, 1.5), 0.22, 0.16)


def main():
    for k in range(3):
        save("soco_%d" % k, punch(k))
        save("gira_%d" % k, whoosh(0.20 + 0.02 * k, 420 + 70 * k, 3200), 0.62)
        save("lamina_%d" % k, blade(k), 0.62)
        save("corta_%d" % k, slice_hit(k))
    for k in range(2):
        save("soco_forte_%d" % k, punch(k, True), 0.95)
        save("corta_forte_%d" % k, slice_hit(k, True), 0.92)
        save("gira_forte_%d" % k, whoosh(0.34, 260 + 40 * k, 2600), 0.74)
    t = t_of(0.36)
    save("defende", room(crush(metal(t, 620, 16) * 0.8 + band(noise(len(t)), 900, 5200) * np.exp(-t * 60) * 0.8 + sweep(t, 190, 90, 40) * np.exp(-t * 24), 1.3)), 0.72)
    t = t_of(0.95)
    save("perfeita", room(metal(t, 1180, 4.2, (1.0, 1.5, 2.0, 2.99, 4.02)) * np.minimum(t * 400, 1) + band(noise(len(t)), 3000, 12000) * np.exp(-t * 46) * 0.7, 0.4, 0.25), 0.80)
    t = t_of(0.95)
    glass = np.zeros(len(t))
    for _ in range(26):
        at = int(rng.uniform(0, 0.42) ** 1.5 * RATE)
        n = len(t) - at
        tt = np.arange(n) / RATE
        glass[at:] += np.sin(2 * np.pi * rng.uniform(1700, 6800) * tt) * np.exp(-tt * rng.uniform(16, 44)) * rng.uniform(0.2, 0.8)
    save("quebra", room(crush(glass * 0.55 + sweep(t, 220, 40, 14) * np.exp(-t * 7) * 1.2 + band(noise(len(t)), 700, 6000) * np.exp(-t * 20), 1.3), 0.3, 0.2), 0.95)
    t = t_of(0.52)
    rush = whoosh(0.52, 330, 4200, 0.6)
    save("investida", rush + sweep(t, 90, 320, 5) * np.exp(-t * 9) * 0.10, 0.80)
    t = t_of(0.34)
    save("troca", crush(band(noise(len(t)), 260, 2400) * np.exp(-t * 17) + sweep(t, 900, 180, 16) * np.exp(-t * 17) * 0.55, 1.4), 0.86)
    t = t_of(0.50)
    save("cai", room(crush(sweep(t, 120, 38, 18) * np.exp(-t * 11) * 1.3 + band(noise(len(t)), 150, 1500) * np.exp(-t * 20) + metal(t, 210, 22) * 0.3, 1.5)), 0.90)
    t = t_of(0.75)
    wave_ = np.sin(2 * np.pi * (180 + 60 * np.exp(-t * 6)) * t) * np.exp(-t * 5.5)
    save("barreira", room(crush(wave_ * 0.8 + metal(t, 480, 7, (1.0, 1.26, 1.5, 2.52)) * 0.5 + band(noise(len(t)), 900, 7000) * np.exp(-t * 28) * 0.8, 1.4), 0.3, 0.2), 0.88)
    t = t_of(0.80)
    save("embate", room(crush(sweep(t, 300, 36, 12) * np.exp(-t * 6) * 1.3 + metal(t, 700, 6) * 0.6 + band(noise(len(t)), 500, 9000) * np.exp(-t * 18), 1.7), 0.35, 0.22), 0.98)
    t = t_of(1.9)
    boom = sweep(t, 150, 27, 5.5) * np.exp(-t * 2.4) * 1.4
    crack = band(noise(len(t)), 500, 7000) * np.exp(-t * 16)
    rumble = band(noise(len(t)), 40, 240) * np.exp(-t * 2.6) * 1.2
    save("ko", room(crush(boom + crack + rumble + metal(t, 260, 4) * 0.25, 1.6), 0.6, 0.26), 0.98)
    t = t_of(0.10)
    save("salto", whoosh(0.18, 300, 1500, 0.7), 0.42)
    save("passo", crush(sweep(t, 180, 70, 50) * np.exp(-t * 46) + band(noise(len(t)), 700, 3600) * np.exp(-t * 90) * 0.5 + metal(t, 520, 60) * 0.15), 0.60)
    t = t_of(0.60)
    save("suporte", whoosh(0.30, 500, 3600, 0.6)[: len(t)] if False else np.concatenate([whoosh(0.30, 500, 3600, 0.6), np.zeros(len(t) - int(RATE * 0.30))]) + metal(t, 880, 8, (1.0, 1.5, 2.0)) * np.minimum(t * 200, 1) * 0.25, 0.70)
    t = t_of(0.70)
    save("lider", np.concatenate([whoosh(0.34, 380, 3000, 0.6), np.zeros(len(t) - int(RATE * 0.34))]) + metal(t, 660, 6, (1.0, 1.335, 2.0, 2.67)) * np.minimum(t * 120, 1) * 0.34, 0.78)
    # A bancada: um mar de gente (um laço de 8 s que fecha sobre si) e o grito quando a coisa aquece.
    n = int(RATE * 8)
    sea = band(noise(n), 260, 1700) + 0.6 * band(noise(n), 900, 2600)
    t = np.arange(n) / RATE
    swell = 1 + 0.25 * np.sin(2 * np.pi * t / 8 * 2) + 0.18 * np.sin(2 * np.pi * t / 8 * 5 + 1.3)
    save_loop("bancada", sea * swell)
    t = t_of(2.6)
    rise = np.minimum(t * 5, 1) * np.exp(-np.maximum(t - 0.7, 0) * 1.7)
    roar = (band(noise(len(t)), 380, 1900) + 0.7 * band(noise(len(t)), 1200, 3800)) * rise
    for k in range(9):          # uns assobios e gritos soltos por cima
        at = rng.uniform(0.05, 1.3)
        f0 = rng.uniform(700, 1500)
        tt = np.maximum(t - at, 0)
        roar += np.sin(2 * np.pi * (f0 + 160 * np.sin(tt * 9)) * tt) * np.exp(-tt * 5) * (t > at) * 0.10
    save("aclama", roar, 0.80)
    print("feitos", len(list(OUT.glob("*.wav"))))


def save_loop(name, x):
    """Fecha o laço: o fim passa ao princípio sem costura (o ruído já é periódico por ter sido filtrado na frequência)."""
    x = x / np.abs(x).max() * 0.7
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / (name + ".wav")), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    main()
