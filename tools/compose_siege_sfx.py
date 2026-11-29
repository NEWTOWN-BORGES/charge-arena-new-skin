#!/usr/bin/env python3
"""Sintetiza os sons do Castle Siege (sem amostras, só Python):

    python3 tools/compose_siege_sfx.py

Escreve em audio/sfx/siege/ (32 kHz, estéreo, 16 bits, como os do jogo):
  cs_punch_0..2        o "murro" grave que se junta a cada tiro (peso no disparo)
  cs_metal_0..2        a bala a bater no metal de um robô (tinido + baque)
  cs_tick              o estalido da marca de acerto
  cs_crit              o sino do tiro na cabeça
  cs_kill              a confirmação do abate (dois toques a subir + estrondo)
  cs_crumble_0..2      o tijolo a desfazer-se (baque + estilhaços)
  cs_step_<chão>_0..2  o passo de um robô (baque do pé, o servo a ceder e o chão: metal, rocha,
                       relva ou areia): ouvem-se os passos dos outros, de onde vêm
  cs_whiz_0..2         uma bala inimiga a passar rente à cabeça (estalo + assobio a fugir)
  cs_heart             o coração, com pouca vida (tum-tum)
  cs_ring              o zumbido nos ouvidos ao ser destruído
  cs_down              o próprio robô a ser destruído (o corpo a apagar-se e a desfazer-se)
Cada variante muda o tom e o ruído, para não soar sempre igual.
"""
import math
import os
import random
import struct
import wave

SR = 32000
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "audio", "sfx", "siege")


def silence(seconds):
    return [0.0] * int(SR * seconds)


def add(dst, src, at=0.0, gain=1.0):
    start = int(at * SR)
    for i, v in enumerate(src):
        j = start + i
        if j >= len(dst):
            break
        dst[j] += v * gain


def tone(freq, seconds, decay, sweep_to=None, attack=0.002):
    """Seno com ataque curto e queda exponencial; sweep_to desliza a frequência."""
    out = []
    ph = 0.0
    n = int(SR * seconds)
    for i in range(n):
        t = i / SR
        f = freq if sweep_to is None else freq + (sweep_to - freq) * min(t / seconds, 1.0)
        ph += 2 * math.pi * f / SR
        env = min(t / attack, 1.0) * math.exp(-t / decay)
        out.append(math.sin(ph) * env)
    return out


def noise(seconds, decay, rng, color=0.0, attack=0.001):
    """Ruído com queda exponencial; color > 0 abafa (filtro de um polo)."""
    out = []
    last = 0.0
    for i in range(int(SR * seconds)):
        t = i / SR
        v = rng.uniform(-1.0, 1.0)
        last = last + (v - last) * (1.0 - color)
        out.append(last * min(t / attack, 1.0) * math.exp(-t / decay))
    return out


def highpass(sig, k=0.85):
    out = []
    prev_in = 0.0
    prev_out = 0.0
    for v in sig:
        o = k * (prev_out + v - prev_in)
        out.append(o)
        prev_in = v
        prev_out = o
    return out


def write(name, sig, peak=0.89, width=0.12):
    m = max(1e-9, max(abs(v) for v in sig))
    g = peak / m
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        frames = bytearray()
        delay = int(SR * 0.0004)
        for i, v in enumerate(sig):
            left = v * g
            right = (sig[i - delay] if i >= delay else 0.0) * g * (1.0 - width) + left * width
            frames += struct.pack("<hh", int(max(-1, min(1, left)) * 32767), int(max(-1, min(1, right)) * 32767))
        w.writeframes(bytes(frames))
    print("escrito", path, round(len(sig) / SR, 3), "s")


def punch(variant):
    rng = random.Random(100 + variant)
    s = silence(0.26)
    add(s, tone(118 + 9 * variant, 0.26, 0.055, sweep_to=42), gain=1.0)
    add(s, noise(0.03, 0.006, rng, color=0.2), gain=0.55)
    add(s, highpass(noise(0.12, 0.03, rng, color=0.5)), gain=0.25)
    return s


def metal(variant):
    rng = random.Random(200 + variant)
    f0 = [1480.0, 1720.0, 2010.0][variant]
    s = silence(0.42)
    for ratio, amp, dec in [(1.0, 1.0, 0.11), (2.76, 0.55, 0.07), (5.4, 0.32, 0.045), (8.93, 0.18, 0.03)]:
        add(s, tone(f0 * ratio, 0.42, dec), gain=amp * 0.5)
    add(s, highpass(noise(0.05, 0.008, rng)), gain=0.9)
    add(s, tone(210, 0.12, 0.03, sweep_to=120), gain=0.7)
    return s


def tick():
    rng = random.Random(300)
    s = silence(0.07)
    add(s, tone(3900, 0.07, 0.012), gain=0.8)
    add(s, highpass(noise(0.02, 0.003, rng)), gain=0.6)
    return s


def crit():
    rng = random.Random(400)
    s = silence(0.6)
    for ratio, amp, dec in [(1.0, 1.0, 0.22), (2.0, 0.5, 0.16), (3.01, 0.3, 0.1), (4.2, 0.2, 0.07)]:
        add(s, tone(2350.0 * ratio, 0.6, dec), gain=amp * 0.5)
    add(s, highpass(noise(0.03, 0.005, rng)), gain=0.5)
    return s


def kill():
    rng = random.Random(500)
    s = silence(0.8)
    add(s, tone(1318.5, 0.35, 0.12), gain=0.55)             # Mi
    add(s, tone(2637.0, 0.35, 0.08), gain=0.18)
    add(s, tone(1975.5, 0.5, 0.18), at=0.085, gain=0.6)    # Si, a subir
    add(s, tone(3951.0, 0.5, 0.1), at=0.085, gain=0.18)
    add(s, tone(90, 0.5, 0.12, sweep_to=38), gain=0.9)     # o estrondo por baixo
    add(s, highpass(noise(0.6, 0.18, rng, color=0.3)), at=0.02, gain=0.22)
    return s


def crumble(variant):
    rng = random.Random(600 + variant)
    s = silence(0.62)
    add(s, tone(88 + 10 * variant, 0.3, 0.07, sweep_to=50), gain=1.0)
    add(s, noise(0.25, 0.05, rng, color=0.35), gain=0.7)
    # Os estilhaços: estalidos pequenos a cair, cada vez mais espaçados e mais fracos.
    t = 0.02
    k = 1.0
    while t < 0.55:
        add(s, highpass(noise(0.025, 0.004, rng, color=0.1)), at=t, gain=0.45 * k)
        t += rng.uniform(0.018, 0.05) * (1.0 + 2.0 * t)
        k *= 0.86
    return s


SURFACES = ["metal", "rock", "grass", "sand"]


def step(surface, variant):
    rng = random.Random(700 + 10 * SURFACES.index(surface) + variant)
    s = silence(0.32)
    hard = surface in ("metal", "rock")
    # O pé do robô a assentar (mais fundo a cada variante) e o servo do joelho a ceder.
    add(s, tone(92 - 8 * variant, 0.18, 0.045, sweep_to=58), gain=0.9 if hard else 0.65)
    add(s, tone(720 + 40 * variant, 0.08, 0.035, sweep_to=520), at=0.004, gain=0.07)
    if surface == "metal":
        for f, d, g in ((1850 + 90 * variant, 0.05, 0.22), (2930 + 130 * variant, 0.035, 0.16), (4180, 0.025, 0.1)):
            add(s, tone(f, 0.12, d), gain=g)
        add(s, highpass(noise(0.03, 0.008, rng, color=0.05)), gain=0.25)
    elif surface == "rock":
        add(s, highpass(noise(0.07, 0.02, rng, color=0.25), 0.8), gain=0.5)
        for _ in range(4):
            add(s, highpass(noise(0.01, 0.003, rng)), at=rng.uniform(0.01, 0.08), gain=0.2)
    elif surface == "grass":
        add(s, noise(0.12, 0.04, rng, color=0.55, attack=0.01), gain=0.55)
    else:
        add(s, noise(0.1, 0.035, rng, color=0.4, attack=0.004), gain=0.5)
        for _ in range(8):
            add(s, highpass(noise(0.006, 0.002, rng)), at=rng.uniform(0.0, 0.07), gain=0.12)
    return s


def whiz(variant):
    rng = random.Random(800 + variant)
    s = silence(0.3)
    # O estalo da bala a passar e o assobio a fugir (a descer de tom).
    add(s, highpass(noise(0.012, 0.003, rng), 0.7), gain=0.8)
    add(s, highpass(noise(0.22, 0.06, rng, color=0.15, attack=0.03), 0.9), at=0.005, gain=0.6)
    add(s, tone(2400 - 200 * variant, 0.2, 0.07, sweep_to=900, attack=0.01), at=0.005, gain=0.18)
    return s


def heart():
    s = silence(0.6)
    add(s, tone(58, 0.2, 0.06, sweep_to=42, attack=0.004), gain=1.0)
    add(s, tone(50, 0.2, 0.05, sweep_to=38, attack=0.004), at=0.2, gain=0.75)
    return s


def ring():
    s = silence(2.2)
    add(s, tone(3800, 2.2, 0.9, attack=0.06), gain=0.5)
    add(s, tone(3872, 2.2, 0.8, attack=0.08), gain=0.35)
    return s


def down():
    rng = random.Random(900)
    s = silence(1.2)
    add(s, tone(110, 0.9, 0.35, sweep_to=32), gain=1.0)     # o corpo a apagar-se
    add(s, tone(480, 0.7, 0.25, sweep_to=70), gain=0.25)   # o sistema a desligar
    add(s, noise(0.5, 0.12, rng, color=0.4), gain=0.45)     # o estrondo
    t = 0.05
    while t < 0.9:
        add(s, highpass(noise(0.02, 0.004, rng)), at=t, gain=0.25)
        t += rng.uniform(0.04, 0.12)
    return s


if __name__ == "__main__":
    for surface in SURFACES:
        for v in range(3):
            write("cs_step_%s_%d" % (surface, v), step(surface, v))
    for v in range(3):
        write("cs_whiz_%d" % v, whiz(v))
    write("cs_heart", heart())
    write("cs_ring", ring())
    write("cs_down", down())
    for v in range(3):
        write("cs_punch_%d" % v, punch(v))
        write("cs_metal_%d" % v, metal(v))
        write("cs_crumble_%d" % v, crumble(v))
    write("cs_tick", tick())
    write("cs_crit", crit())
    write("cs_kill", kill())
