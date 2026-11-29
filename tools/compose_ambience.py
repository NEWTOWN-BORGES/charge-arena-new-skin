#!/usr/bin/env python3
"""Sons de fundo dos mapas do Castle Siege (sintetizados, sem amostras; numpy):

    /usr/bin/python3 tools/compose_ambience.py

Escreve em audio/sfx/siege/ ciclos de 12 s que dão a volta sem emenda (32 kHz, estéreo):
  amb_submarina  o fundo do mar: rumor grave a ondular e bolhas a subir
  amb_floresta   vento nas árvores, com rajadas, e pássaros a chilrear
  amb_ilhas      vento alto a assobiar e uns pássaros ao longe
  amb_espaco     a estação em órbita: zumbido grave, ar nas condutas e bipes de rádio
e, em mono, os sons presos a um sítio do mapa (no jogo ouvem-se mais perto ou mais longe):
  pt_rio         água a correr (o rio da FLORESTA)
  pt_vento       rajadas de vento (as beiras das ILHAS)
  pt_sonar       o sonar a ecoar (o centro da SUBMARINA)
  pt_motor       os motores de uma nave-mãe (o ESPAÇO)
"""
import os
import wave
import numpy as np

SR = 32000
LEN = 12.0
FADE = 1.0
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "audio", "sfx", "siege")
rng = np.random.default_rng(11)
N = int(SR * (LEN + FADE))
t = np.arange(N) / SR


def lowpass(x, cutoff):
    """Filtro de um polo (simples, chega para ruído)."""
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y


def brown(cut):
    return lowpass(rng.standard_normal(N), cut)


def chirp(f0, f1, dur, amp):
    n = int(SR * dur)
    tt = np.arange(n) / SR
    f = f0 + (f1 - f0) * (tt / dur) ** 0.7
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = np.sin(np.pi * np.clip(tt / dur, 0, 1)) ** 2
    return amp * np.sin(ph + 0.6 * np.sin(2 * np.pi * 38 * tt)) * env


def place(dst, src, at):
    i = int(at * SR)
    j = min(len(dst), i + len(src))
    if i < len(dst):
        dst[i:j] += src[: j - i]


def bird(dst, at, base):
    for k in range(np.random.default_rng(int(at * 1000)).integers(2, 5)):
        f = base * (1.0 + 0.12 * k)
        place(dst, chirp(f, f * 1.35, 0.07 + 0.03 * (k % 2), 0.22), at + k * 0.11)


def loop_and_write(name, left, right, peak=0.5):
    # O fim volta ao princípio: os últimos FADE s fundem-se com os primeiros.
    n = int(SR * LEN)
    f = int(SR * FADE)
    w = np.linspace(0, 1, f)
    out = []
    for ch in (left, right):
        y = ch[:n].copy()
        y[:f] = ch[:f] * w + ch[n:n + f] * (1 - w)
        out.append(y)
    m = max(np.abs(out[0]).max(), np.abs(out[1]).max(), 1e-9)
    st = np.stack(out, axis=-1) / m * peak
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes((st * 32767).astype(np.int16).tobytes())
    print("escrito", name)


# Fundo do mar: rumor grave que ondula + bolhas (subidas rápidas de tom).
swell = 0.6 + 0.4 * np.sin(2 * np.pi * t / 6.0)
sea_l = brown(140) * swell * 3.0 + brown(40) * 4.0
sea_r = brown(150) * swell[::-1] * 3.0 + brown(40) * 4.0
for _ in range(26):
    at = rng.uniform(0, LEN + FADE - 0.3)
    f = rng.uniform(280, 520)
    b = chirp(f, f * 2.4, rng.uniform(0.05, 0.12), 0.35)
    place(sea_l if rng.random() < 0.5 else sea_r, b, at)
loop_and_write("amb_submarina", sea_l, sea_r, 0.55)

# Floresta: vento com rajadas (ruído médio a subir e descer) + pássaros.
gust = 0.45 + 0.55 * np.clip(np.sin(2 * np.pi * t / 7.0) * 0.5 + 0.5 + 0.2 * np.sin(2 * np.pi * t / 2.3), 0, 1)
wind = brown(900) * 1.2 - brown(120) * 0.8
for_l, for_r = wind * gust, np.roll(wind, 1700) * gust
for _ in range(14):
    bird(for_l if rng.random() < 0.5 else for_r, rng.uniform(0, LEN), rng.uniform(2600, 4200))
loop_and_write("amb_floresta", for_l, for_r, 0.5)

# Ilhas no céu: vento alto que assobia + poucos pássaros.
howl = np.sin(2 * np.pi * (420 + 60 * np.sin(2 * np.pi * t / 5.0)) * t) * 0.05
air = brown(1600) * 1.4 * (0.5 + 0.5 * np.sin(2 * np.pi * t / 4.0) ** 2) + howl
isl_l, isl_r = air, np.roll(air, 2300)
for _ in range(6):
    bird(isl_l if rng.random() < 0.5 else isl_r, rng.uniform(0, LEN), rng.uniform(3000, 4600))
loop_and_write("amb_ilhas", isl_l, isl_r, 0.45)


# Estação em órbita: o zumbido grave das máquinas, o ar a correr nas condutas e uns bipes de rádio.
hum = (np.sin(2 * np.pi * 55 * t) * 0.5 + np.sin(2 * np.pi * 110.5 * t) * 0.3 + np.sin(2 * np.pi * 165 * t) * 0.12) * (0.8 + 0.2 * np.sin(2 * np.pi * t / 6.0))
vent = brown(700) * (0.7 + 0.3 * np.sin(2 * np.pi * t / 4.0))
sp_l = hum * 0.06 + vent
sp_r = hum * 0.06 + np.roll(vent, 3100)


def beep(dst, at, f, dur=0.09, amp=0.05):
    tt = np.arange(int(dur * SR)) / SR
    place(dst, np.sin(2 * np.pi * f * tt) * np.sin(np.pi * tt / dur) ** 2 * amp, at)


for _ in range(5):
    at = rng.uniform(0.5, LEN - 1.0)
    f = float(rng.choice([880.0, 1175.0, 1320.0, 1568.0]))
    ch = sp_l if rng.random() < 0.5 else sp_r
    beep(ch, at, f)
    beep(ch, at + 0.14, f * 1.25)
loop_and_write("amb_espaco", sp_l, sp_r, 0.4)


def loop_and_write_mono(name, sig, peak=0.5):
    """Como loop_and_write, num só canal (para os sons presos a um sítio do mapa)."""
    n = int(SR * LEN)
    f = int(SR * FADE)
    w = np.linspace(0, 1, f)
    y = sig[:n].copy()
    y[:f] = sig[:f] * w + sig[n:n + f] * (1 - w)
    y = y / max(np.abs(y).max(), 1e-9) * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes((y * 32767).astype(np.int16).tobytes())
    print("escrito", name)


# O rio: água a correr (ruído com bolhinhas a estalar).
river = brown(2600) * 1.3 - brown(400) * 0.6
for _ in range(90):
    f0 = rng.uniform(500, 1500)
    d = rng.uniform(0.02, 0.06)
    tt = np.arange(int(d * SR)) / SR
    place(river, np.sin(2 * np.pi * f0 * (1 + 2.5 * tt / d) * tt) * np.exp(-tt / (d * 0.3)) * rng.uniform(0.02, 0.06), rng.uniform(0, LEN + FADE - 0.1))
loop_and_write_mono("pt_rio", river, 0.5)
# O vento nas beiras: rajadas que crescem e passam.
gusts = 0.25 + 0.75 * np.clip(np.sin(2 * np.pi * t / 6.0) * 0.6 + np.sin(2 * np.pi * t / 2.6 + 1.0) * 0.3 + 0.2, 0, 1) ** 2
loop_and_write_mono("pt_vento", (brown(1400) * 1.3 - brown(250) * 0.9) * gusts, 0.5)
# O sonar: um "ping" a cada 4 s com o eco, sobre um rumor fundo.
sonar = brown(120) * 0.6
for at in (0.5, 4.5, 8.5):
    for k, (delay, amp) in enumerate(((0.0, 0.5), (0.38, 0.18), (0.8, 0.07))):
        tt = np.arange(int(1.4 * SR)) / SR
        place(sonar, np.sin(2 * np.pi * 1250 * tt) * np.exp(-tt / 0.28) * amp, at + delay)
loop_and_write_mono("pt_sonar", sonar, 0.5)
# Os motores de uma nave-mãe: zumbido grave, a respirar devagar, e um silvo fino por cima.
breath = 0.85 + 0.15 * np.sin(2 * np.pi * t / 4.0)
engine = (np.sin(2 * np.pi * 41 * t) * 0.5 + np.sin(2 * np.pi * 82.3 * t) * 0.3 + np.sin(2 * np.pi * 123 * t) * 0.12) * breath
engine += brown(160) * 2.5 + np.sin(2 * np.pi * (880 + 6 * np.sin(2 * np.pi * t / 3.0)) * t) * 0.015
loop_and_write_mono("pt_motor", engine, 0.5)

