"""Os sons do duelo em 1.ª pessoa, feitos de raiz: audio/sfx/fps/*.wav (44,1 kHz, mono). python3 tools/fps/sons.py"""
import sys, wave
from pathlib import Path
import numpy as np
SR = 44100
OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "fps"
rng = np.random.default_rng(11)

def t(s): return np.arange(int(SR * s)) / SR
def noise(n): return rng.standard_normal(n)
def env(x, a, d): return np.minimum(x / max(a, 1e-5), 1.0) * np.exp(-np.maximum(x - a, 0) / d)

def band(x, lo, hi, order=4):
    f = np.fft.rfft(x); w = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1 / np.sqrt(1 + (w / max(hi, 1)) ** (2 * order))
    if lo > 0: g *= 1 / np.sqrt(1 + (lo / np.maximum(w, 1e-3)) ** (2 * order))
    return np.fft.irfft(f * g, len(x))

def sweep(x, f0, f1, k): return np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-x / k)) / SR)
def drive(x, k): return np.tanh(x * k) / np.tanh(k)

def room(x, secs, wet, lo=200, hi=5000):
    n = int(SR * secs); h = band(noise(n), lo, hi) * np.exp(-np.arange(n) / (SR * secs / 4.6)); h /= np.sqrt((h ** 2).sum())
    size = len(x) + n; y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(h, size), size)
    return np.concatenate([x, np.zeros(n)]) + y * wet

def save(name, x, peak=0.92, fade=0.01):
    x = x / max(np.abs(x).max(), 1e-9) * peak
    k = int(SR * fade); x[-k:] *= np.linspace(1, 0, k)
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / (name + ".wav")), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())

def shot(k):
    x = t(0.34)
    crack = band(noise(len(x)), 1400, 11000) * env(x, 0.0004, 0.011)
    body = band(noise(len(x)), 180, 1700) * env(x, 0.0008, 0.042)
    thump = sweep(x, 210, 52, 0.028) * env(x, 0.001, 0.060)
    zap = sweep(x, 2900 + 160 * k, 420, 0.030) * env(x, 0.0006, 0.034) * (1 + 0.5 * np.sin(2 * np.pi * 93 * x))
    clack = band(noise(len(x)), 2200, 7000) * env(np.maximum(x - 0.052, 0), 0.0004, 0.006) * (x > 0.052)
    return room(drive(crack * 0.9 + body * 1.0 + thump * 1.25 + zap * 0.42 + clack * 0.10, 2.2), 0.55, 0.42, 160, 4200)

for k in range(3): save("tiro_%d" % k, shot(k)[: int(SR * 0.62)], 0.95, 0.08)
x = t(0.9); save("tiro_longe", band(room(drive(band(noise(len(x)), 90, 900) * env(x, 0.002, 0.07) + sweep(x, 150, 48, 0.04) * env(x, 0.002, 0.09), 1.6), 1.3, 0.9, 90, 1500), 60, 1900)[: int(SR * 1.3)], 0.8, 0.3)
x = t(2.3)
boom = sweep(x, 120, 26, 0.11) * env(x, 0.002, 0.42)
blast = band(noise(len(x)), 60, 2600) * env(x, 0.001, 0.16) + band(noise(len(x)), 40, 420) * env(x, 0.02, 0.50)
crack = band(noise(len(x)), 1500, 12000) * env(x, 0.0004, 0.02)
rubble = band(noise(len(x)), 900, 5200) * (rng.random(len(x)) > 0.9985).astype(float)
rubble = np.convolve(rubble * 40, np.exp(-np.arange(900) / 160), "same") * env(np.maximum(x - 0.35, 0), 0.2, 0.55) * (x > 0.35)
save("explosao", room(drive(boom * 1.5 + blast * 1.5 + crack * 0.8, 2.6) + rubble * 0.10, 1.6, 0.6, 60, 2400)[: int(SR * 3.0)], 0.98, 0.6)
save("explosao_longe", band(room(boom + blast * 0.6, 2.0, 1.1, 40, 700), 30, 800)[: int(SR * 3.2)], 0.9, 0.7)
x = t(3.2)
hiss = band(noise(len(x)), 1800, 9000) * (0.35 + 0.65 * np.exp(-x / 0.9)) * np.minimum(x / 0.03, 1) * np.minimum((3.2 - x) / 1.2, 1)
pop = band(noise(len(x)), 200, 2400) * env(x, 0.001, 0.05)
save("fumo", hiss * 0.5 + pop * 1.3 + band(noise(len(x)), 90, 500) * 0.25 * env(x, 0.05, 0.9), 0.7, 0.2)
def click(f, d, secs=0.12, at=0.0):
    x = t(secs); y = np.maximum(x - at, 0); on = (x >= at)
    return (np.sin(2 * np.pi * f * y) * 0.5 + np.sin(2 * np.pi * f * 2.76 * y) * 0.32 + np.sin(2 * np.pi * f * 5.4 * y) * 0.18) * env(y, 0.0004, d) * on + band(noise(len(x)), 1500, 9000) * env(y, 0.0003, 0.004) * on * 0.7
n = int(SR * 0.62)
def lay(parts, n):
    out = np.zeros(n)
    for x, at in parts:
        i = int(at * SR); m = min(len(x), n - i); out[i:i + m] += x[:m]
    return out
servo = lambda s, a, b: sweep(t(s), a, b, s * 0.5) * np.sin(np.pi * t(s) / s) ** 0.6 * (0.6 + 0.4 * np.sin(2 * np.pi * 61 * t(s))) * 0.28
steam = band(noise(int(SR * 0.5)), 2600, 11000) * env(t(0.5), 0.02, 0.13) * 0.5
save("recarrega_a", lay([(click(420, 0.03), 0), (servo(0.34, 300, 760), 0.04), (steam, 0.10), (click(260, 0.05), 0.36)], n), 0.8, 0.05)
save("recarrega_b", lay([(servo(0.22, 780, 420), 0), (click(310, 0.045), 0.20), (click(560, 0.03), 0.27), (sweep(t(0.25), 500, 1500, 0.2) * env(t(0.25), 0.05, 0.07) * 0.25, 0.28)], n), 0.85, 0.05)
save("vazio", click(900, 0.012, 0.08), 0.5)
save("pino", lay([(click(2300, 0.05, 0.3), 0), (click(3100, 0.07, 0.3), 0.045)], int(SR * 0.36)), 0.55)
for k, f in enumerate((640, 760)): save("granada_bate_%d" % k, click(f, 0.035, 0.2) + band(noise(int(SR * 0.2)), 200, 1400) * env(t(0.2), 0.001, 0.02) * 0.8, 0.8)
x = t(0.36); save("atira", band(noise(len(x)), 300, 2600) * np.sin(np.pi * x / 0.36) ** 2.2, 0.5)
x = t(0.75); save("desliza", band(noise(len(x)), 350, 3600) * np.minimum(x / 0.05, 1) * np.exp(-x / 0.32) + band(noise(len(x)), 70, 260) * np.exp(-x / 0.25) * 0.6, 0.7, 0.1)
x = t(0.26); save("trepa", lay([(band(noise(int(SR * .16)), 150, 1500) * env(t(.16), .004, .035), 0), (click(190, 0.03, 0.12), 0.03), (band(noise(int(SR * .2)), 400, 3000) * np.sin(np.pi * t(.2) / .2) ** 2 * .3, 0.05)], len(x)), 0.7)
for k in range(3):
    x = t(0.17); f = 78 + 9 * k
    save("passo_madeira_%d" % k, np.sin(2 * np.pi * (f + 130 * np.exp(-x / 0.012)) .cumsum() / SR) * env(x, 0.001, 0.035) + band(noise(len(x)), 300, 1500) * env(x, 0.001, 0.015) * 0.6, 0.8)
    x = t(0.2); save("bate_madeira_%d" % k, band(noise(len(x)), 300 + 100 * k, 2600) * env(x, 0.0006, 0.028) + np.sin(2 * np.pi * (170 + 25 * k) * x) * env(x, 0.001, 0.03), 0.8)
    x = t(0.26); save("bate_betao_%d" % k, band(noise(len(x)), 700, 6500) * env(x, 0.0005, 0.018) + np.convolve(noise(len(x)) * (rng.random(len(x)) > 0.996) * 6, np.exp(-np.arange(260) / 50), "same") * env(x, 0.02, 0.07) * 0.4, 0.8)
    x = t(0.4); fs = np.array([1.0, 1.51, 2.33, 3.17, 4.4]) * (820 + 190 * k)
    save("bate_metal_%d" % k, sum(np.sin(2 * np.pi * f * x) * np.exp(-x / (0.12 / (i + 1))) for i, f in enumerate(fs)) * 0.3 + band(noise(len(x)), 1800, 9000) * env(x, 0.0004, 0.012) * 0.8, 0.75)
x = t(8.0); w = lambda f, p: 0.5 + 0.5 * np.sin(2 * np.pi * f * x + p)
sea = band(noise(len(x)), 60, 700) * (0.35 + 0.65 * w(0.125, 0)) + band(noise(len(x)), 500, 3800) * 0.35 * w(0.125, -0.9) ** 2 + band(noise(len(x)), 40, 160) * 0.5
hum = 0.05 * np.sin(2 * np.pi * 100 * x) + 0.03 * np.sin(2 * np.pi * 200 * x)
y = sea / np.abs(sea).max() + hum; k = int(SR * 0.6); y[:k] = y[:k] * np.linspace(0, 1, k) + y[-k:] * np.linspace(1, 0, k); save("doca", y[:-k], 0.6, 0.0001 + 1 / SR)
print(len(list(OUT.glob("*.wav"))), "sons")
