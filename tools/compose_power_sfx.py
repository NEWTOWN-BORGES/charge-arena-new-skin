"""Sound effects of the shots, the powers and the ultimates, made from scratch (no samples, no licences).

    python3 tools/compose_power_sfx.py            # rewrites audio/sfx/premium/<name>.wav
    python3 tools/compose_power_sfx.py vs shot_7  # only the names that start like this
    python3 tools/compose_power_sfx.py --levels   # only puts the ones already made at their level

The shots are blasters: a wire struck at one end, whose high notes run ahead of the low ones, with
a snap in front, a thump under it and its own echo; every robot has its own wire. The robots with no
gun throw something else (scripts/presentation/shot_forms.gd) and sound like it: a blade through the
air, a drill let go, a dose blown out, a chain running, a katana's edge, a leaf. The powers are
built from the same few materials - fire, arcs of electricity, air, ice, metal, low booms - with
the room around them, band-limited so nothing whines on a phone speaker. The ultimate's two-second
charge is a low hum that swells, with a heartbeat that speeds up and a breath of air at the top.
Written as the game's other effects are: 32 kHz, 16-bit stereo, peaks at -2.4 dBFS.
"""
import json
import hashlib
import os
import sys
import wave

import numpy as np
from scipy import signal

SR = 32000
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "audio", "sfx", "premium")
rng = np.random.default_rng(7)
PEAK = 10 ** (-2.4 / 20)


# --- building blocks ----------------------------------------------------------------------
def t_of(seconds):
    return np.arange(int(SR * seconds)) / SR


def noise(seconds):
    return rng.standard_normal(int(SR * seconds))


def band(x, low, high, order=2):
    sos = signal.butter(order, [low, min(high, SR / 2 - 100)], "bandpass", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def lowpass(x, cutoff, order=2):
    return signal.sosfilt(signal.butter(order, cutoff, "lowpass", fs=SR, output="sos"), x)


def highpass(x, cutoff, order=2):
    return signal.sosfilt(signal.butter(order, cutoff, "highpass", fs=SR, output="sos"), x)


def close(x, share=0.2):
    """Nothing stops dead: the last part of a layer always fades."""
    n = max(1, int(len(x) * share))
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n) ** 1.5
    return x


def env(seconds, attack, decay_rate, hold=0.0):
    t = t_of(seconds)
    rise = np.clip(t / max(attack, 1e-4), 0, 1)
    fall = np.exp(-np.maximum(t - attack - hold, 0) * decay_rate)
    return close(rise * fall)


def boom(seconds=0.8, start=110, end=38, decay=5.0):
    """A sub drop: the body of every impact."""
    t = t_of(seconds)
    f = end + (start - end) * np.exp(-t * 18)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(seconds, 0.003, decay)


def whoosh(seconds=0.5, low=300, high=2400, rise=True, decay=None):
    """Air moving: noise through a band that slides up (or down, with rise=False), the swell centred in the sound."""
    low, high = min(low, high), max(low, high)
    n = int(SR * seconds)
    out = np.zeros(n)
    x = noise(seconds)
    block = 256
    for i in range(0, n, block):
        k = i / max(n - 1, 1)
        centre = low * (high / low) ** (k if rise else 1 - k)
        out[i:i + block] = band(x[max(0, i - 2048):i + block], centre * 0.6, centre * 1.6)[-min(block, n - i):]
    shape = np.sin(np.pi * np.clip(np.linspace(0, 1, n), 0, 1)) ** 1.5
    if decay:
        shape = env(seconds, 0.01, decay)
    return out * shape


def crackle(seconds=0.4, density=220, low=1200, high=6000, decay=6.0):
    """Electric sparks: sparse clicks, rung through a band."""
    n = int(SR * seconds)
    clicks = (rng.random(n) < density / SR) * rng.choice([-1.0, 1.0], n) * rng.random(n)
    return band(clicks, low, high) * 6.0 * env(seconds, 0.002, decay)


def hum(seconds, freq, rich=0.5, drift=0.0):
    """An electric drone: a fundamental with soft odd partials, a little detuned wobble."""
    t = t_of(seconds)
    f = freq * (1 + drift * t / max(seconds, 1e-3))
    phase = 2 * np.pi * np.cumsum(f) / SR
    tone = np.sin(phase) + rich * 0.35 * np.sin(3 * phase + 0.3) + rich * 0.15 * np.sin(5 * phase)
    return tone * (1 + 0.15 * np.sin(2 * np.pi * 6.5 * t))


def clank(freq=900, seconds=0.35):
    """Metal struck: inharmonic partials that ring and fade."""
    t = t_of(seconds)
    out = np.zeros_like(t)
    for ratio, level, rate in ((1.0, 1.0, 14), (2.76, 0.5, 20), (5.4, 0.25, 30), (8.9, 0.12, 40)):
        out += level * np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * rate)
    return out + band(noise(seconds), 2000, 7000) * np.exp(-t * 90) * 0.6


def shimmer(seconds, notes, level=1.0, decay=2.5):
    """A soft glassy chord: detuned sines with a slow beating, kept in the midrange."""
    t = t_of(seconds)
    out = np.zeros_like(t)
    for note in notes:
        f = 440 * 2 ** ((note - 69) / 12)
        for detune in (-0.004, 0.004):
            out += np.sin(2 * np.pi * f * (1 + detune) * t + rng.random() * 6)
    return lowpass(out, 3500) * env(seconds, 0.02, decay) * level / (2 * len(notes))


def wire(seconds, f0, f1, tau, grit=1.8, ring=0.35, wobble=0.0):
    """The blaster: a struck steel cable. The pitch falls as it does in one, fast and then slower and slower."""
    t = t_of(seconds)
    f = f1 + (f0 - f1) / (1 + t / tau) ** 2
    if wobble:
        f = f * (1 + wobble * np.sin(2 * np.pi * 31 * t))
    phase = 2 * np.pi * np.cumsum(f) / SR
    x = np.zeros_like(t)
    for k, level in ((1.0, 1.0), (1.507, 0.34), (2.02, 0.26), (3.03, 0.10)):
        x += level * np.sin(k * phase + rng.random() * 6)
    x *= 1 + ring * np.sin(2 * np.pi * f1 * 2.76 * t) * np.exp(-t * 14)
    return np.tanh(x * grit) / np.tanh(grit)


def snap(seconds=0.02, low=1800, high=8000):
    """The very first instant of anything that hits."""
    return band(noise(max(seconds * 3, 0.03)), low, high) * env(max(seconds * 3, 0.03), 0.0006, 1 / max(seconds, 0.002))


def echo(x, *taps):
    """Its own echo off the stands: (delay in ms, level), each one duller than the one before."""
    longest = max(ms for ms, _ in taps)
    out = np.concatenate([x, np.zeros(int(SR * longest / 1000))])
    for ms, level in taps:
        i = int(SR * ms / 1000)
        out[i:i + len(x)] += lowpass(x, 2600) * level
    return out


def room(x, seconds=0.8, amount=0.3, cutoff=3000):
    """The place around it: a decaying cloud of reflections, `amount` of the sound's own energy."""
    tail = lowpass(rng.standard_normal(int(SR * seconds)), cutoff) * np.exp(-t_of(seconds) * 6.0 / seconds)
    wet = signal.fftconvolve(x, tail)
    wet *= amount * np.sqrt((x ** 2).sum() / max((wet ** 2).sum(), 1e-9)) * 1.6
    wet[:len(x)] += x
    return wet


def explosion(seconds=1.2, size=1.0):
    """Fire: a click, a body whose top dies first, a floor that drops away and pieces coming down."""
    body = np.zeros(int(SR * seconds))
    for low, high, decay, level in ((40, 220, 3.4, 1.5), (180, 800, 5.5, 1.0), (700, 3000, 10, 0.75), (2600, 8500, 21, 0.55)):
        body += band(noise(seconds), low, high) * env(seconds, 0.002, decay / size) * level
    pieces = crackle(seconds, 90, 700, 5000, 2.6 / size) * 0.35
    return np.tanh(mix(body * 0.8, boom(seconds, 170, 31, 3.4 / size) * 1.5, pieces, snap(0.004, 1500, 9000) * 1.2) * 1.4)


def arc(seconds, decay=4.0, rate=100, bright=5200):
    """Electricity: the mains tearing through the air, dropping out and catching again."""
    t = t_of(seconds)
    gate = np.repeat(rng.random(int(seconds * 60) + 2) > 0.32, int(SR / 60))[:len(t)].astype(float)
    gate = lowpass(gate, 900)
    buzz = signal.sawtooth(2 * np.pi * rate * t + 3 * np.sin(2 * np.pi * 7 * t)) + noise(seconds) * 0.5
    return mix(band(buzz, 500, bright) * gate * env(seconds, 0.002, decay) * 0.8, crackle(seconds, 420, 1500, 8500, decay) * 0.9)


def at(total, sound, start):
    out = np.zeros(int(SR * total))
    i = int(SR * start)
    n = min(len(sound), len(out) - i)
    out[i:i + n] += sound[:n]
    return out


def mix(*parts):
    length = max(len(p) for p in parts)
    out = np.zeros(length)
    for p in parts:
        out[:len(p)] += p
    return out


def stereo(x, width=0.25, delay_ms=9):
    """A little width without phase trouble: a short delayed, filtered copy on one side."""
    d = int(SR * delay_ms / 1000)
    side = np.concatenate([np.zeros(d), lowpass(x, 5000)])[:len(x)]
    left = x + width * side
    right = x - width * side * 0.6
    return np.vstack([left, right])


def heard(x):
    """How loud it is on a phone, at its loudest moment (400 ms) and on average, in LUFS: without what the phone cannot play
    (under 400 Hz) and with the ear's own curve on top. The energy alone (rms) says nothing about it: a hiss and a boom of
    the same energy are 20 dB apart there."""
    w = int(SR * 0.4)
    if x.shape[1] < w:
        x = np.pad(x, ((0, 0), (0, w - x.shape[1])))
    sos = np.vstack([signal.butter(4, 400, "highpass", fs=SR, output="sos"), signal.butter(2, 38, "highpass", fs=SR, output="sos")])
    y = signal.sosfilt(sos, x, axis=1)
    y = y + 0.585 * signal.sosfilt(signal.butter(1, 1500, "highpass", fs=SR, output="sos"), y, axis=1)
    power = (y ** 2).sum(0)
    total = np.concatenate([[0.0], np.cumsum(power)])
    moments = (total[w:] - total[:-w])[::w // 4] / w
    return -0.691 + 10 * np.log10(np.array([moments.max(), power.mean()]) + 1e-12)


def finish(name, x, width=0.25, tail=0.02, rms=None):
    x = highpass(x, 35)
    # A phone's speaker has no bass: the low end gets harmonics it can play, and at least three tenths of the
    # energy must be over 350 Hz, or on a phone there would be almost nothing left of the sound.
    x = x / max(np.abs(x).max(), 1e-9)
    deep = lowpass(x, 150)
    grit = np.tanh(deep * 5.0) + 0.5 * np.abs(np.tanh(deep * 5.0))
    x = x - 0.4 * deep + 0.30 * band(grit, 240, 1800)
    heard = signal.sosfiltfilt(signal.butter(2, 350, "highpass", fs=SR, output="sos"), x)
    under = x - heard
    top, bottom = (heard ** 2).sum(), (under ** 2).sum()
    if top < 0.30 * (top + bottom):
        x = under + heard * min(5.0, np.sqrt(0.30 / 0.70 * bottom / max(top, 1e-9)))
    # What is left of a tail under -54 dB is only weight.
    heard = np.nonzero(np.abs(x) > np.abs(x).max() * 0.002)[0]
    x = np.concatenate([x[:heard[-1] + 1], np.zeros(int(SR * tail))])
    level = 1.0
    if rms is not None:
        # Pushed into its own ceiling until it is as full as the rest of the mix expects.
        x = x / max(np.abs(x).max(), 1e-9)
        for drive in np.linspace(1.0, 7.0, 25):
            y = np.tanh(x * drive) / np.tanh(drive)
            if 20 * np.log10(np.sqrt((y ** 2).mean()) * PEAK) >= rms:
                break
        x = y
        level = min(1.0, 10 ** (rms / 20) / (np.sqrt((y ** 2).mean()) * PEAK))
    fade = int(SR * 0.012)
    x[-fade:] *= np.linspace(1, 0, fade)
    s = stereo(x, width)
    s *= level * PEAK / max(np.abs(s).max(), 1e-9)
    save(name, s)


def loudness(name):
    """How loud a sound is to be on a phone, at its loudest moment (LUFS): the shots and what they hit, heard all match
    long, under the powers, and the ultimates over everything - all of it where it was before these were made."""
    for start, target in LOUD.items():
        if name.startswith(start):
            return target
    return -17.0


def save(name, s):
    """Written at its level (see `loudness`), never over the ceiling."""
    s = s * 10 ** ((loudness(name) - heard(s)[0]) / 20)
    s *= min(1.0, PEAK / max(np.abs(s).max(), 1e-9))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((s.T * 32767).astype("<i2").tobytes())
    print(f"{name}: {s.shape[1] / SR:.2f}s {heard(s)[0]:.1f} LUFS, peak {20 * np.log10(np.abs(s).max()):.1f} dBFS")


def relevel():
    """Puts the sounds already made at their level without making them again."""
    for name in SOUNDS:
        with wave.open(os.path.join(OUT, name + ".wav")) as w:
            s = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float).reshape(-1, 2).T / 32767
        save(name, s)


# --- the ultimate: charge and release -------------------------------------------------------
def charging():
    """Two seconds: a low hum swelling a fifth, a heartbeat speeding up under it, air rising
    at the end. Quiet at first, never shrill."""
    total = 2.0
    t = t_of(total)
    grow = (t / total) ** 1.6
    drone = hum(total, 55, rich=0.7, drift=0.5) * (0.25 + 0.75 * grow)
    drone += 0.5 * hum(total, 82.5, rich=0.4, drift=0.5) * grow
    drone = lowpass(drone, 900)
    beats = np.zeros_like(t)
    beat_time, gap = 0.0, 0.42
    while beat_time < total - 0.1:
        beats += at(total, boom(0.3, 90, 45, 14) * (0.4 + 0.6 * beat_time / total), beat_time)
        beat_time += gap
        gap = max(0.12, gap * 0.8)
    air = lowpass(whoosh(total, 200, 1800, rise=True), 2200) * grow ** 2 * 0.7
    # The current gathering: arcs that catch more and more often, and a coil climbing behind them.
    sparks = arc(total, 0.0, 100, 5200) * grow ** 3 * 0.16
    coil = np.tanh(signal.sawtooth(2 * np.pi * np.cumsum(70 + 230 * grow ** 2) / SR) * 1.2)
    return mix(drone * 0.9, beats * 0.9, air, sparks, band(coil, 90, 1500) * grow ** 2 * 0.30) * np.clip(t / 0.08, 0, 1)


def unleash():
    """The charge let go: everything held for two seconds leaves in one blow."""
    return room(mix(explosion(1.0, 0.85) * 0.9, whoosh(0.8, 4200, 260, rise=False) * 0.8, arc(0.7, 6, 100, 6500) * 0.5,
                    wire(0.5, 2600, 70, 0.06, 2.4) * env(0.5, 0.001, 7) * 0.7, snap(0.006) * 1.0), 0.8, 0.2)


# --- the shots: one wire for each robot ------------------------------------------------------
# start and end of the fall (Hz), how fast it falls (s), length (s), grit, thump under it, what else it is made of.
SHOTS = [
    (3100, 330, 0.040, 0.34, 1.7, 0.45, ""),            # BIT: the blaster everybody knows
    (1700, 150, 0.030, 0.30, 2.6, 0.95, "metal"),       # SALVO: a heavy machine gun of light
    (3600, 720, 0.070, 0.40, 1.2, 0.25, "glass"),       # ORBITA: plasma through a lens
    (1500, 460, 0.050, 0.30, 1.3, 0.35, "seed"),        # BROTO: a seed pod popping
    (1300, 105, 0.034, 0.36, 2.8, 1.05, "metal"),       # BIGORNA: a drill's stroke
    (1050, 72, 0.055, 0.44, 2.2, 1.00, "void"),         # ECLIPSE: a blade through the dark
    (2300, 250, 0.018, 0.26, 2.2, 0.55, "twice"),       # ROSCA: two rivets
    (4600, 380, 0.028, 0.34, 1.9, 0.35, "arc"),         # FAISCA: a bolt of lightning
    (2500, 540, 0.045, 0.32, 1.3, 0.55, "heart"),       # BATIDA: a dose
    (1400, 125, 0.040, 0.42, 2.4, 1.25, "cannon"),      # GANCHO: a ship's gun
    (3000, 440, 0.060, 0.42, 1.5, 0.50, "sun"),         # HELIO: a ray of sun
    (900, 58, 0.050, 0.50, 2.6, 1.40, "cannon"),        # MAGNUS: the bazooka
]


def shot(robot, variant):
    f0, f1, tau, seconds, grit, thump, kind = SHOTS[robot]
    bend = (1.0, 1.045, 0.958)[variant]
    bolt = wire(seconds, f0 * bend, f1 * bend, tau * (1.0, 0.92, 1.1)[variant], grit) * env(seconds, 0.0008, 10.5)
    low = boom(min(seconds, 0.3), 190 if f1 > 200 else 140, 62 if f1 > 200 else 44, 13)
    x = mix(bolt * 0.85, low * thump * 1.05, snap(0.004) * 0.75)
    if kind == "metal":
        x = mix(x, clank(430 * bend, 0.22) * 0.42)
    elif kind == "glass":
        x = mix(x, shimmer(seconds, [79, 86], 0.5, 9))
    elif kind == "seed":
        t = t_of(0.12)
        pop = np.sin(2 * np.pi * np.cumsum(420 + 900 * t / 0.12) / SR) * env(0.12, 0.004, 22)
        x = mix(x * 0.8, at(seconds, pop * 0.7, 0.035))
    elif kind == "void":
        x = mix(x, lowpass(whoosh(seconds, 1800, 160, rise=False), 1500) * 0.7, hum(seconds, 58, 0.9) * env(seconds, 0.01, 8) * 0.5)
    elif kind == "twice":
        x = mix(x, at(seconds + 0.05, x * 0.85, 0.048))
    elif kind == "arc":
        x = mix(x * 0.9, arc(seconds * 0.8, 11, 130, 7000) * 0.65)
    elif kind == "heart":
        x = mix(x, at(seconds, boom(0.16, 120, 60, 20) * 0.6, 0.09))
    elif kind == "cannon":
        x = mix(x * 0.8, lowpass(noise(seconds), 900) * env(seconds, 0.002, 12) * 0.9)
    elif kind == "sun":
        x = mix(x, shimmer(seconds, [64, 68, 71], 0.55, 7), band(noise(seconds), 900, 5000) * env(seconds, 0.004, 14) * 0.25)
    # After the bolt: the air it tears going away, and the gun's action slamming back.
    x = mix(x, at(seconds + 0.04, whoosh(0.22, 2600 * bend, 500, rise=False) * 0.18, 0.012),
            at(seconds + 0.09, mix(clank(240 * bend, 0.11) * 0.20, snap(0.004) * 0.22), 0.088 + 0.006 * variant))
    return echo(x, (62 + 6 * variant, 0.26), (131, 0.12))


# --- what the robots with no gun throw ---------------------------------------------------------
def swish(seconds, centre, low, high, width):
    """Something thin going by: the low air opens and closes slowly, the high air only as the edge passes."""
    t = t_of(seconds)
    edges = np.geomspace(low, high, 7)
    out = np.zeros_like(t)
    for k in range(6):
        out += band(noise(seconds), edges[k], edges[k + 1]) * np.exp(-((t - centre) / (width * (1.7 - 0.2 * k))) ** 2) * (0.6 + 0.1 * k)
    return out / np.abs(out).max()


def steel(seconds, partials, decay, start=0.02):
    """A blade left ringing by its own speed."""
    t = np.clip(t_of(seconds) - start, 0, None)
    out = sum(np.sin(2 * np.pi * f * t * (1 + 0.004 * np.exp(-t * 20))) * np.exp(-t * decay * (0.7 + 0.35 * k)) / (1 + 0.5 * k) for k, f in enumerate(partials))
    return out * np.clip(t / 0.006, 0, 1) / 2.0


def blade(variant, dark):
    """HELIO's sword is light and rings; ECLIPSE's is heavy and drags the dark behind it."""
    bend = (1.0, 1.08, 0.93)[variant]
    if dark:
        x = mix(swish(0.50, 0.062, 170 * bend, 3600 * bend, 0.036), steel(0.50, [f * bend for f in (742, 1187, 1836, 2710)], 9.5) * 0.34,
                boom(0.30, 150, 50, 11) * 0.62, lowpass(whoosh(0.42, 1500, 130, rise=False), 1200) * 0.55, hum(0.40, 62, 0.9) * env(0.40, 0.03, 8) * 0.30)
        return echo(x, (74 + 5 * variant, 0.24), (150, 0.12))
    x = mix(swish(0.42, 0.050, 330 * bend, 7600 * bend, 0.027), steel(0.42, [f * bend for f in (1568, 2489, 3729, 5274)], 10.5) * 0.36,
            boom(0.18, 170, 80, 18) * 0.30, shimmer(0.42, [76, 80, 83], 0.34, 9))
    return echo(x, (60 + 5 * variant, 0.22), (128, 0.10))


def bore(variant):
    """BIGORNA's drill: it spins up in an instant and is let go."""
    bend = (1.0, 1.07, 0.94)[variant]
    t = t_of(0.40)
    f = (120 + 420 * np.clip(t / 0.10, 0, 1) ** 1.5 * np.exp(-np.clip(t - 0.10, 0, None) * 4)) * bend
    whirr = np.tanh(signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) * 1.8) * (0.62 + 0.38 * np.sin(2 * np.pi * 47 * t)) * env(0.40, 0.012, 8)
    grit = band(noise(0.40), 1100, 5200) * (0.5 + 0.5 * np.sin(2 * np.pi * 47 * t)) * env(0.40, 0.004, 13)
    return echo(mix(band(whirr, 110, 3800) * 0.72, grit * 0.36, at(0.40, clank(410 * bend, 0.24) * 0.62, 0.045), boom(0.26, 170, 54, 13) * 0.95, snap(0.004) * 0.45), (66, 0.2))


def dose(variant):
    """BATIDA's syringe: a breath of compressed air, the tick of the glass, and her heartbeat under it."""
    bend = (1.0, 1.06, 0.95)[variant]
    puff = band(noise(0.22), 900 * bend, 6800) * env(0.22, 0.003, 24)
    glass = steel(0.30, [2637 * bend, 4186 * bend], 22, 0.0) * 0.42
    return echo(mix(puff, glass, swish(0.30, 0.05, 700, 6000, 0.022) * 0.45, boom(0.16, 170, 70, 18) * 0.65, at(0.36, boom(0.16, 130, 62, 20) * 0.55, 0.105)), (58, 0.18))


def anchor(variant):
    """GANCHO's grapnel: the launcher's thump and the chain running after it."""
    bend = (1.0, 1.06, 0.95)[variant]
    x = np.zeros(int(SR * 0.52))
    for k in range(9):
        x += at(0.52, clank((1050 + 260 * rng.random()) * bend, 0.09) * (0.44 - 0.035 * k), 0.030 + 0.033 * k + 0.007 * rng.random())
    push = lowpass(noise(0.30), 1100) * env(0.30, 0.002, 15)
    return echo(mix(x, push * 0.85, boom(0.30, 170, 52, 12) * 1.05, swish(0.40, 0.06, 240, 3200, 0.035) * 0.55, clank(330 * bend, 0.26) * 0.42, snap(0.004) * 0.4), (72, 0.2))


def katana(variant):
    """FAISCA's thunder katana: the blade whips through the air, rings high and throws lightning off its edge."""
    bend = (1.0, 1.07, 0.94)[variant]
    x = mix(swish(0.40, 0.045, 420 * bend, 8400 * bend, 0.024), steel(0.40, [f * bend for f in (1760, 2794, 4186, 5919)], 12.0) * 0.34,
            arc(0.30, 10, 140, 7600) * 0.55, boom(0.18, 180, 70, 18) * 0.45, snap(0.004) * 0.6)
    return echo(x, (58 + 5 * variant, 0.24), (120, 0.1))


def leaf(variant):
    """BROTO's leaf: a pod that pops and a flutter."""
    bend = (1.0, 1.08, 0.93)[variant]
    t = t_of(0.13)
    pop = np.sin(2 * np.pi * np.cumsum(330 * bend + 760 * bend * t / 0.13) / SR) * env(0.13, 0.004, 20)
    t = t_of(0.34)
    flutter = band(noise(0.34), 1900, 7800) * (0.25 + 0.75 * np.clip(np.sin(2 * np.pi * 31 * bend * t), 0, 1)) * env(0.34, 0.010, 9)
    return echo(mix(pop * 0.85, at(0.34, flutter, 0.02) * 0.62, swish(0.34, 0.05, 600, 6000, 0.026) * 0.50, boom(0.14, 210, 95, 22) * 0.5), (57, 0.16))


THROWN = {3: leaf, 4: bore, 5: lambda v: blade(v, True), 7: katana, 8: dose, 9: anchor, 10: lambda v: blade(v, False)}


def hit(variant):
    """A bolt landing on a brick: a spit of plasma and a knock."""
    fizz = band(noise(0.3), 1400, 7000) * env(0.3, 0.001, 19) * 0.7
    knock = wire(0.16, 1500 * (1, 1.12, 0.9)[variant], 240, 0.012, 2.0) * env(0.16, 0.0006, 24)
    return room(mix(fizz, knock * 0.6, boom(0.16, 200, 90, 24) * 0.7, crackle(0.3, 260, 1800, 8000, 11) * 0.5, snap(0.003) * 0.6), 0.25, 0.16)


def shatter(variant):
    """A brick bursting: a small explosion with its own pieces of metal and glass."""
    f = (520, 640, 455)[variant]
    pieces = np.zeros(int(SR * 0.55))
    for k in range(5):
        pieces += at(0.55, clank(f * (1.0 + 0.27 * k), 0.18) * 0.24, 0.02 + 0.045 * k + 0.02 * rng.random())
    return room(mix(explosion(0.5, 0.62), pieces, crackle(0.5, 200, 1500, 7500, 7) * 0.45), 0.35, 0.18)


def glance():
    """The bolt folding on a wall: the wire bends the other way and dies."""
    t = t_of(0.36)
    f = 520 + 2300 * np.exp(-((t - 0.03) / 0.055) ** 2) + 420 * np.exp(-t * 9)
    x = np.tanh(np.sin(2 * np.pi * np.cumsum(f) / SR) * 1.6) * env(0.36, 0.001, 13)
    return echo(mix(x * 0.7, snap(0.003) * 0.9, crackle(0.2, 260, 2000, 8000, 16) * 0.4), (58, 0.25))


def tang():
    return echo(mix(clank(980, 0.4) * 0.6, clank(1570, 0.3) * 0.35, snap(0.003) * 0.9, wire(0.14, 2400, 700, 0.02) * env(0.14, 0.001, 22) * 0.35), (64, 0.2))


def bubble():
    """A shield taking it: the blow goes round it like a drum skin."""
    t = t_of(0.5)
    skin = np.sin(2 * np.pi * np.cumsum(150 + 130 * np.exp(-t * 16) + 18 * np.sin(2 * np.pi * 13 * t)) / SR) * env(0.5, 0.003, 7)
    return room(mix(skin, shimmer(0.5, [67, 74], 0.5, 7), band(noise(0.2), 1200, 5000) * env(0.2, 0.001, 24) * 0.35), 0.4, 0.2)


def booster():
    """Through the accelerator: a coil that grabs the bolt and throws it."""
    t = t_of(0.42)
    f = 150 + 1150 * np.clip(t / 0.2, 0, 1) ** 2
    pull = np.tanh(signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) * 1.3) * env(0.42, 0.01, 7, 0.14)
    return mix(lowpass(pull, 3200) * 0.7, whoosh(0.4, 400, 4200) * 0.8, at(0.42, boom(0.2, 180, 70, 16), 0.17), at(0.42, snap(0.004) * 0.7, 0.17))


def beam_tick():
    """The laser held on something: it sizzles and spits."""
    t = t_of(0.4)
    saw = signal.sawtooth(2 * np.pi * 118 * t) + signal.sawtooth(2 * np.pi * 119.6 * t)
    return mix(band(saw, 220, 2600) * env(0.4, 0.004, 5) * 0.45, band(noise(0.4), 2200, 8000) * env(0.4, 0.003, 7) * 0.4, crackle(0.4, 380, 1800, 8000, 5) * 0.6)


# --- abilities -------------------------------------------------------------------------------
def ability_blast():
    """A charge slid into the chamber, and out: the explosion itself comes later, where it lands."""
    return echo(mix(clank(360, 0.16) * 0.5, at(0.55, wire(0.4, 1500, 90, 0.05, 2.6) * env(0.4, 0.001, 8), 0.07), at(0.55, boom(0.4, 170, 45, 8) * 1.1, 0.07),
                    at(0.55, band(noise(0.35), 200, 3000) * env(0.35, 0.002, 11) * 0.7, 0.07)), (90, 0.25))


def ability_rapid():
    out = np.zeros(int(SR * 0.72))
    for k in range(8):
        one = mix(wire(0.14, 2400 + 60 * k, 300, 0.014, 2.0) * env(0.14, 0.0006, 24) * 0.7, boom(0.09, 190, 80, 34) * 0.5, snap(0.002) * 0.5)
        out += at(0.72, one * (0.7 + 0.3 * (k % 2)), k * 0.062)
    return echo(mix(out, hum(0.6, 118, 0.8, 0.8) * env(0.6, 0.02, 5) * 0.3), (70, 0.2))


def ability_air():
    """Five crescents of air cut loose at once."""
    cuts = sum(at(0.6, whoosh(0.3, 3800 - 300 * k, 500, rise=False) * 0.45, 0.012 * k) for k in range(5))
    return room(mix(cuts, boom(0.35, 150, 55, 11) * 0.7, wire(0.3, 900, 220, 0.05, 1.2) * env(0.3, 0.002, 12) * 0.35, snap(0.004) * 0.4), 0.5, 0.22)


def ability_ghost():
    """Backwards: it swells out of nothing, whispers and is gone."""
    x = mix(shimmer(0.8, [57, 63, 70], 1.0, 3), wire(0.8, 1300, 300, 0.12, 1.1, 0.2, 0.06) * env(0.8, 0.02, 5) * 0.4)[::-1]
    return room(mix(lowpass(x, 3600), whoosh(0.8, 250, 2200) * 0.6, at(0.9, boom(0.2, 110, 55, 16) * 0.5, 0.74)), 0.8, 0.35)


def ability_laser():
    """The beam catching: capacitors, a crack, and the hum of something cutting."""
    t = t_of(0.95)
    f = 96 + 40 * np.exp(-t * 7)
    saw = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) + signal.sawtooth(2 * np.pi * np.cumsum(f * 1.013) / SR) + 0.6 * signal.sawtooth(2 * np.pi * np.cumsum(f * 2.005) / SR)
    beam = band(np.tanh(saw), 140, 3400) * env(0.95, 0.03, 2.6) * 0.6
    return room(mix(wire(0.3, 4200, 260, 0.03, 2.2) * env(0.3, 0.001, 11) * 0.8, at(0.95, beam[:-1600], 0.04), crackle(0.95, 330, 1800, 8000, 3.5) * 0.45, boom(0.5, 170, 48, 7), snap(0.004)), 0.5, 0.18)


def ability_rebuild():
    """Bricks coming back one after another, each a little higher, under a warm light."""
    out = np.zeros(int(SR * 0.95))
    for k in range(6):
        out += at(0.95, mix(clank(300 + 55 * k, 0.2) * 0.34, boom(0.1, 170, 90, 30) * 0.4), 0.06 + k * 0.085)
    return room(mix(out, whoosh(0.9, 200, 2400) * 0.45, shimmer(0.95, [52, 59, 64, 68], 0.9, 2.2)), 0.7, 0.28)


def ability_mirror():
    """Glass closing over the wall, plate by plate."""
    plates = np.zeros(int(SR * 0.8))
    for k in range(5):
        plates += at(0.8, clank(1250 * 1.12 ** k, 0.28) * 0.16, 0.03 + 0.05 * k)
    return room(mix(shimmer(0.8, [64, 71, 76, 83], 1.0, 3), whoosh(0.5, 700, 4200) * 0.55, plates, boom(0.3, 130, 60, 13) * 0.45), 0.8, 0.32)


def ability_walls():
    """Steel driven up out of the floor: the ground, the rails and four stops."""
    total = 0.95
    rumble = lowpass(noise(total), 230) * env(total, 0.06, 3.0) * 1.5
    stops = sum(at(total, mix(clank(210 + 24 * k, 0.32) * 0.5, boom(0.22, 140, 52, 15) * 0.7), 0.16 + 0.1 * k) for k in range(4))
    return room(mix(rumble, stops, band(noise(total), 900, 3600) * env(total, 0.12, 6) * 0.25), 0.5, 0.2)


def ability_stun():
    """The pulse: a coil dumping everything into the floor at once."""
    return room(mix(arc(0.75, 4.5, 100, 7000) * 0.9, boom(0.8, 190, 34, 4.6) * 1.4, wire(0.45, 3600, 90, 0.045, 2.4) * env(0.45, 0.001, 8) * 0.7, snap(0.005) * 1.1), 0.7, 0.24)


def ability_weld():
    t = t_of(0.85)
    torch = band(noise(0.85), 2200, 8500) * (0.55 + 0.45 * np.sin(2 * np.pi * 27 * t)) * env(0.85, 0.02, 2.6) * 0.5
    return mix(torch, arc(0.85, 3.0, 118, 6500) * 0.55, shimmer(0.85, [62, 69], 0.4, 3), hum(0.85, 100, 0.8) * env(0.85, 0.03, 3) * 0.3)


def ability_thorns():
    """Blades standing up one behind the other all along the wall."""
    out = np.zeros(int(SR * 0.7))
    for k in range(7):
        blade = mix(clank(760 + 90 * k, 0.22) * 0.32, band(noise(0.09), 2600, 8500) * env(0.09, 0.012, 34) * 0.5)
        out += at(0.7, blade, 0.045 * k)
    return room(mix(out, boom(0.35, 130, 58, 11) * 0.5, hum(0.7, 78, 0.9) * env(0.7, 0.05, 5) * 0.35), 0.5, 0.24)


def ability_freeze():
    """Air sucked out of the place, then ice running across the floor and cracking."""
    t = t_of(1.0)
    ice = crackle(1.0, 700, 2600, 9500, 2.8) * 0.6
    creak = band(wire(0.5, 3000, 900, 0.10, 2.2, 0.5, 0.10), 900, 6000) * env(0.5, 0.004, 6) * 0.35
    return room(mix(whoosh(0.42, 4200, 500, rise=False) * 0.8, ice * np.clip(t / 0.1, 0, 1), at(1.0, creak, 0.12), shimmer(1.0, [72, 79, 84], 0.6, 2.6), at(1.0, boom(0.4, 130, 50, 9) * 0.8, 0.10), at(1.0, clank(1900, 0.35) * 0.22, 0.14)), 0.9, 0.32)


def ability_magnet():
    """The field locking on: a hum bent down and up, and filings pulled in."""
    t = t_of(0.85)
    f = 74 + 60 * np.exp(-t * 6)
    pole = np.tanh((np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.5 * signal.sawtooth(2 * np.pi * np.cumsum(f * 2) / SR)) * 1.6)
    pulse = 0.55 + 0.45 * np.sin(2 * np.pi * np.cumsum(5 + 9 * t / 0.85) / SR)
    return room(mix(lowpass(pole * pulse, 1100) * env(0.85, 0.03, 3) * 0.9, whoosh(0.6, 260, 2600) * 0.6, crackle(0.6, 160, 2400, 8000, 3) * 0.35, at(0.85, clank(340, 0.35) * 0.4, 0.36)), 0.5, 0.2)


def ability_pierce():
    """A round with a hard point, going straight through a plate."""
    return room(mix(wire(0.3, 5200, 420, 0.016, 2.6) * env(0.3, 0.0006, 15) * 0.8, at(0.5, clank(560, 0.36) * 0.75, 0.035), at(0.5, band(noise(0.25), 1600, 8000) * env(0.25, 0.001, 22) * 0.7, 0.035), boom(0.35, 190, 60, 12) * 0.9, snap(0.003)), 0.45, 0.2)


def power():
    return room(mix(whoosh(0.45, 300, 3200) * 0.8, boom(0.35, 150, 52, 10) * 0.7, wire(0.3, 900, 260, 0.06, 1.3) * env(0.3, 0.004, 11) * 0.35), 0.4, 0.2)


def ready():
    """The key lights up: a soft, low two-note glow, not a ping."""
    return mix(shimmer(0.6, [60, 67], 1.0, 5), at(0.6, shimmer(0.45, [67, 72], 0.8, 6), 0.1))


# --- the ultimates' own sounds --------------------------------------------------------------
def sun_ray():
    """The sun let out of the barrel: it lights, and it roars for as long as the beam stands."""
    total = 1.75
    t = t_of(total)
    f = 58 + 30 * np.exp(-t * 5)
    core = np.tanh((signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) + signal.sawtooth(2 * np.pi * np.cumsum(f * 1.008) / SR) + 0.7 * signal.sawtooth(2 * np.pi * np.cumsum(f * 3.01) / SR)) * 1.2)
    stand = env(total, 0.04, 3.2, 1.05)
    roar = band(noise(total), 180, 4200) * (0.75 + 0.25 * np.sin(2 * np.pi * 13 * t)) * stand
    return room(mix(explosion(0.9, 0.9) * 0.9, band(core, 60, 2600) * stand * 0.75, roar * 0.8, shimmer(total, [52, 56, 59, 64], 0.8, 1.2), wire(0.5, 3200, 120, 0.05, 2.4) * env(0.5, 0.001, 7) * 0.6), 0.9, 0.2)


def sun_beam():
    """The same sun through a keyhole: thinner, higher and just as angry."""
    total = 1.7
    t = t_of(total)
    f = 118 + 60 * np.exp(-t * 6)
    core = np.tanh((signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) + signal.sawtooth(2 * np.pi * np.cumsum(f * 1.011) / SR)) * 1.4)
    stand = env(total, 0.03, 3.4, 1.05)
    return room(mix(explosion(0.7, 0.7) * 0.7, band(core, 120, 4200) * stand * 0.7, band(noise(total), 900, 6500) * stand * 0.4, shimmer(total, [64, 68, 71, 76], 0.9, 1.2),
                    wire(0.4, 4600, 260, 0.035, 2.4) * env(0.4, 0.001, 9) * 0.7), 0.8, 0.2)


def sun_tick():
    """One bite of the beam: a gust of fire down its length."""
    return mix(band(noise(0.6), 160, 4200) * env(0.6, 0.015, 6) * 0.9, boom(0.45, 130, 44, 8) * 0.9, crackle(0.5, 200, 1200, 6500, 6) * 0.4)


def meteors():
    """The sky opening over the other side: a slow bell under the wind, before the first rock."""
    total = 1.6
    return room(mix(shimmer(total, [45, 52, 57, 64], 1.1, 1.3), whoosh(1.5, 240, 3200) * 0.7, boom(1.0, 90, 34, 3) * 0.8, at(total, crackle(0.9, 60, 2400, 8000, 1.5) * 0.4, 0.3)), 1.2, 0.36)


def b_forge():
    """The arm locking into a bazooka: two clamps, the vents spooling up, and the rocket gone at 0.45 s."""
    total = 1.35
    t = t_of(0.45)
    spool = band(signal.sawtooth(2 * np.pi * np.cumsum(60 + 700 * (t / 0.45) ** 2) / SR), 90, 3200) * np.clip(t / 0.4, 0, 1) * 0.45
    clamps = sum(at(total, mix(clank(f, 0.22) * 0.5, boom(0.14, 150, 60, 20) * 0.6), start) for f, start in ((260, 0.02), (330, 0.14)))
    fire = mix(explosion(0.8, 0.8), lowpass(noise(0.9), 2400) * env(0.9, 0.01, 4) * 0.9, whoosh(0.8, 3600, 300, rise=False) * 0.7)
    return room(mix(spool, clamps, at(total, fire, 0.45)), 0.7, 0.2)


def meteor():
    """It comes down screaming and goes into the floor (the strike is at a third of a second)."""
    t = t_of(0.36)
    f = 1500 - 2700 * t
    fall = np.tanh(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.02 * np.sin(2 * np.pi * 40 * t))) / SR) * 1.5) * np.clip(t / 0.34, 0, 1) ** 2
    return room(mix(fall * 0.34, whoosh(0.36, 500, 3600) * 0.9, at(1.15, explosion(0.8, 0.8) * 1.2, 0.33)), 0.5, 0.16)


def thunder():
    """Three strokes down the same path - with the bolts, at 0.14, 0.29 and 0.40 s - the crack in front and the sky rolling after it."""
    total = 1.45
    strokes = np.zeros(int(SR * total))
    for start, level in ((0.14, 1.0), (0.29, 0.62), (0.40, 0.45)):
        crack = mix(snap(0.006, 900, 9500) * 1.6, band(noise(0.22), 700, 8500) * env(0.22, 0.0006, 17) * 1.2, wire(0.2, 5200, 160, 0.02, 2.6) * env(0.2, 0.0006, 15) * 0.6)
        strokes += at(total, crack * level, start)
    t = t_of(1.25)
    roll = lowpass(noise(1.25), 240) * env(1.25, 0.03, 3.0) * (0.7 + 0.3 * np.sin(2 * np.pi * 3.1 * t + 1.0)) * 2.2
    return room(mix(crackle(0.14, 300, 2000, 8000, 0.0) * 0.25, strokes, at(total, arc(0.5, 7, 100, 8000) * 0.7, 0.14), at(total, roll, 0.15), at(total, boom(0.8, 150, 32, 4.2) * 1.3, 0.14)), 0.6, 0.18)


def singularity():
    """The hole opening: everything in the room bends down into it."""
    total = 1.7
    t = t_of(total)
    f = 40 + 260 * np.exp(-t * 2.4)
    drop = np.tanh((np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.6 * signal.sawtooth(2 * np.pi * np.cumsum(f * 1.01) / SR)) * 1.5) * env(total, 0.03, 1.5)
    inward = whoosh(total, 4600, 120, rise=False) * 0.7
    wobble = lowpass(noise(total), 420) * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(3 + 14 * t / total) / SR)) * env(total, 0.2, 1.4)
    return room(mix(lowpass(drop, 900), inward, wobble * 0.9, at(total, boom(0.9, 120, 27, 3.4) * 1.2, 0.05), shimmer(total, [45, 51, 57], 0.5, 1.2)), 1.0, 0.3)


def void_wave():
    """The front coming in from the rim of the arena."""
    t = t_of(0.95)
    return room(mix(whoosh(0.95, 160, 2600) * 0.9, boom(0.9, 95, 33, 3.4), arc(0.8, 4, 74, 3800) * 0.4, lowpass(noise(0.95), 300) * np.clip(t / 0.5, 0, 1) * env(0.95, 0.3, 4) * 1.0), 0.8, 0.26)


def void_burst():
    """The core letting go: a wall of force leaving, and the arena ringing behind it."""
    total = 1.9
    t = t_of(total)
    tear = band(noise(total), 90, 3200) * env(total, 0.004, 2.4) * (0.7 + 0.3 * np.sin(2 * np.pi * 21 * t)) * 0.9
    return room(mix(explosion(1.6, 1.5) * 1.2, tear, wire(0.8, 1300, 40, 0.11, 2.6) * env(0.8, 0.001, 4) * 0.8, boom(1.7, 190, 25, 2.0) * 1.4, arc(1.1, 3.0, 62, 4200) * 0.45), 1.3, 0.3)


def sentries():
    """The two of them come down, lock their feet and unfold their barrels."""
    out = np.zeros(int(SR * 1.0))
    for k, f in enumerate((250, 310)):
        out += at(1.0, mix(boom(0.32, 150, 44, 10), clank(f, 0.34) * 0.6, lowpass(noise(0.2), 700) * env(0.2, 0.002, 16) * 0.6), k * 0.17)
        for step in range(3):
            out += at(1.0, mix(clank(900 + 160 * step, 0.09) * 0.3, snap(0.002) * 0.3), 0.36 + k * 0.17 + step * 0.055)
    t = t_of(0.5)
    motor = band(signal.sawtooth(2 * np.pi * np.cumsum(90 + 420 * t) / SR), 200, 2600) * env(0.5, 0.06, 6, 0.16) * 0.35
    return room(mix(out, at(1.0, motor, 0.36)), 0.5, 0.2)


def sentry():
    return echo(mix(wire(0.2, 2100, 230, 0.014, 2.4) * env(0.2, 0.0006, 19) * 0.8, boom(0.18, 190, 74, 20) * 0.7, clank(620, 0.1) * 0.25, snap(0.003) * 0.7), (56, 0.2))


def bloom():
    """Everything flowering at once: a chord that opens, leaves and drops of light."""
    total = 1.7
    drops = np.zeros(int(SR * total))
    for k, note in enumerate((72, 76, 79, 84, 88, 91)):
        drops += at(total, shimmer(0.5, [note], 0.42, 7), 0.10 + 0.11 * k)
    leaves = band(noise(total), 1600, 6500) * (0.5 + 0.5 * np.sin(2 * np.pi * 6.5 * t_of(total))) * env(total, 0.25, 2.2) * 0.22
    return room(mix(shimmer(total, [48, 55, 60, 64, 67], 1.1, 1.5), drops, leaves, whoosh(1.2, 200, 1900) * 0.4, boom(0.5, 110, 50, 7) * 0.5), 1.2, 0.35)


def plunder():
    """The anchor thrown, the chain running out, the hook, and the two walls dragged across."""
    total = 1.35
    links = np.zeros(int(SR * total))
    when = 0.04
    for k in range(14):
        links += at(total, clank(780 + 60 * (k % 4), 0.07) * 0.30, when)
        when += 0.030 + 0.0025 * k
    hook = mix(boom(0.45, 160, 42, 7) * 1.2, clank(230, 0.6) * 0.8, snap(0.004) * 0.8)
    drag = band(noise(0.7), 120, 1500) * env(0.7, 0.08, 4) * 0.8
    return room(mix(whoosh(0.4, 260, 2600) * 0.9, links, at(total, hook, 0.50), at(total, drag, 0.55), at(total, whoosh(0.6, 2600, 260, rise=False) * 0.6, 0.55)), 0.7, 0.24)


def surge():
    """Adrenaline: two heartbeats, the current climbing under them, and the discharge."""
    total = 1.25
    t = t_of(0.62)
    climb = band(signal.sawtooth(2 * np.pi * np.cumsum(70 + 330 * (t / 0.62) ** 2) / SR), 90, 2600) * np.clip(t / 0.5, 0, 1) * 0.5
    beats = sum(at(total, boom(0.24, 130, 46, 13) * level, start) for start, level in ((0.0, 1.0), (0.14, 0.75), (0.40, 1.1), (0.54, 0.8)))
    out = mix(wire(0.4, 3400, 240, 0.04, 2.0) * env(0.4, 0.001, 9) * 0.7, arc(0.6, 5, 120, 7000) * 0.7, boom(0.5, 170, 42, 7), shimmer(0.6, [64, 71, 76], 0.6, 4))
    return room(mix(climb, beats, at(total, out, 0.62)), 0.7, 0.22)


def volley():
    """A rocket leaving the pod (the game plays it once for each)."""
    return room(mix(lowpass(noise(0.7), 2100) * env(0.7, 0.008, 5) * 0.9, whoosh(0.65, 400, 3800) * 0.7, boom(0.3, 180, 52, 11), snap(0.004) * 0.7, clank(480, 0.12) * 0.25), 0.45, 0.18)


def plating():
    """The crane lets the plates down: chain, steel on stone, steel on steel, and the forge glowing under it."""
    total = 1.2
    out = np.zeros(int(SR * total))
    for k, f in enumerate((190, 226, 262, 310)):
        out += at(total, mix(boom(0.32, 150, 40, 9) * 0.9, clank(f, 0.5) * 0.65, clank(f * 3.1, 0.25) * 0.2, snap(0.003) * 0.5), 0.10 + 0.14 * k)
    return room(mix(out, whoosh(0.3, 1800, 300, rise=False) * 0.4, shimmer(total, [50, 57, 62], 0.7, 1.8), band(noise(total), 200, 1200) * env(total, 0.3, 2.4) * 0.25), 0.7, 0.24)


# --- the second shelf ---------------------------------------------------------------------
def ability_sniper():
    """One round. The crack goes first, then the whole arena answers."""
    crack = mix(snap(0.004, 1200, 9500) * 1.6, wire(0.5, 6200, 130, 0.020, 2.8) * env(0.5, 0.0005, 9) * 0.9, boom(0.6, 210, 40, 6.5) * 1.2)
    return room(echo(crack, (150, 0.30), (310, 0.16)), 1.0, 0.24)


def ability_cluster():
    return echo(mix(boom(0.5, 160, 48, 8), lowpass(noise(0.4), 1500) * env(0.4, 0.003, 10) * 0.8, clank(420, 0.3) * 0.4, wire(0.3, 1300, 160, 0.04, 2.0) * env(0.3, 0.001, 11) * 0.5, crackle(0.4, 160, 1600, 6000, 6) * 0.4), (95, 0.22))


def ability_drain():
    """Something being pulled out by the root: it screams downwards and pours into you."""
    total = 1.0
    t = t_of(total)
    f = 900 * np.exp(-t * 2.6) + 90
    suck = np.tanh(signal.sawtooth(2 * np.pi * np.cumsum(f * (1 + 0.05 * np.sin(2 * np.pi * 17 * t))) / SR) * 1.4) * env(total, 0.05, 2.4)
    return room(mix(band(suck, 120, 3200) * 0.7, whoosh(0.9, 3600, 200, rise=False) * 0.7, crackle(total, 120, 1500, 6500, 2) * 0.35, at(total, mix(shimmer(0.4, [55, 62, 67], 0.9, 5), boom(0.35, 120, 50, 9) * 0.8), 0.58)), 0.7, 0.26)


def ability_ricochet():
    """Off one wall, off the next, off the next."""
    out = np.zeros(int(SR * 0.8))
    for k, f in enumerate((1.0, 1.22, 1.5, 1.83)):
        leap = wire(0.26, 2600 * f, 520 * f, 0.03, 1.8) * env(0.26, 0.0008, 14) * 0.7
        out += at(0.8, mix(leap, snap(0.003) * 0.7, clank(1100 * f, 0.14) * 0.22) * (1.0 - 0.14 * k), 0.11 * k)
    return echo(out, (70, 0.2))


def ability_emp():
    """Every light in the building going out."""
    total = 1.3
    t = t_of(total)
    f = 420 * np.exp(-t * 4.2) + 28
    down = np.tanh(signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) * 1.5) * env(total, 0.004, 3)
    return room(mix(lowpass(down, 1500) * 0.7, arc(1.1, 3.2, 100, 7600) * 0.9, boom(1.1, 180, 28, 3.2) * 1.5, snap(0.006) * 1.3, at(total, crackle(0.7, 90, 1200, 6000, 3) * 0.6, 0.5)), 0.9, 0.24)


def ability_mortar():
    """The tube, and the shell climbing away."""
    t = t_of(0.9)
    climb = np.sin(2 * np.pi * np.cumsum(420 + 520 * t) / SR) * env(0.9, 0.08, 3) * 0.12
    return room(mix(boom(0.5, 130, 40, 7) * 1.3, lowpass(noise(0.35), 1100) * env(0.35, 0.002, 12) * 0.9, clank(300, 0.2) * 0.35, at(0.95, whoosh(0.8, 2600, 500, rise=False) * 0.45, 0.06), climb), 0.6, 0.2)


def ability_dome():
    """A bell of light closing over the wall."""
    return room(mix(shimmer(1.2, [43, 55, 62, 67, 74], 1.1, 1.8), whoosh(0.8, 180, 2200) * 0.6, boom(0.6, 95, 46, 6) * 0.7, at(1.2, clank(620, 0.5) * 0.14, 0.28)), 1.0, 0.34)


def ability_slow():
    """Time thickening: the tape slows down under a finger."""
    total = 1.15
    t = t_of(total)
    f = 60 + 300 * np.exp(-t * 3.4)
    tape = np.tanh((np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.5 * np.sin(2 * np.pi * np.cumsum(f * 1.5) / SR)) * 1.4)
    drag = 0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(9 * np.exp(-t * 2.2) + 2) / SR)
    return room(mix(lowpass(tape * drag, 1300) * env(total, 0.02, 2.2) * 0.9, whoosh(1.0, 1900, 150, rise=False) * 0.5, shimmer(total, [50, 57], 0.5, 2)), 0.9, 0.32)


def ability_sponge():
    """Soft and hungry: it swallows."""
    t = t_of(0.55)
    gulp = np.sin(2 * np.pi * np.cumsum(260 - 170 * np.sin(np.pi * np.clip(t / 0.3, 0, 1))) / SR) * env(0.55, 0.02, 7)
    return room(mix(gulp * 0.9, lowpass(noise(0.45), 800) * env(0.45, 0.01, 9) * 0.7, shimmer(0.6, [64, 71, 76], 0.7, 5), boom(0.3, 130, 62, 13) * 0.5), 0.5, 0.24)


def blip(freq, seconds=0.09):
    """A bubble bursting: a short note whose pitch runs up."""
    t = t_of(seconds)
    return np.sin(2 * np.pi * np.cumsum(freq * (1 + 1.1 * t / seconds)) / SR) * env(seconds, 0.004, 14)


def ability_immune():
    """Adrenaline: a breath in and the heart going faster and faster, with the current climbing behind it."""
    total = 1.15
    beats = []
    start, gap = 0.0, 0.30
    for k in range(4):
        beats += [at(total, boom(0.22, 150, 62, 15) * (0.9 + 0.12 * k), start), at(total, boom(0.18, 190, 84, 18) * 0.7, start + 0.09)]
        start, gap = start + gap, gap * 0.78
    t = t_of(total)
    climb = np.tanh(np.sin(2 * np.pi * np.cumsum(180 + 900 * (t / total) ** 2) / SR) * 1.5) * np.clip(t / 0.8, 0, 1) ** 2 * env(total, 0.02, 0.8)
    return room(mix(*beats, lowpass(climb, 3400) * 0.26, whoosh(0.9, 260, 4200) * 0.55, at(total, crackle(0.4, 160, 1500, 6500, 5) * 0.5, 0.70)), 0.5, 0.18)


def ability_echo():
    """The same note four times, each one further away."""
    t = t_of(0.34)
    note = (np.sin(2 * np.pi * np.cumsum(520 + 260 * np.exp(-t * 14)) / SR) + 0.4 * np.sin(2 * np.pi * np.cumsum(1040 + 300 * np.exp(-t * 14)) / SR)) * env(0.34, 0.003, 11)
    total = 1.35
    calls = mix(at(total, note, 0.0), at(total, lowpass(note, 2200) * 0.62, 0.19), at(total, lowpass(note, 1400) * 0.42, 0.38), at(total, lowpass(note, 900) * 0.28, 0.57))
    return room(mix(calls, whoosh(0.7, 240, 1800) * 0.35, shimmer(total, [64, 71, 76], 0.45, 2.4)), 1.0, 0.34)


def ability_drone():
    """Four small rotors coming down and catching, and the lens locking on."""
    total = 1.1
    t = t_of(total)
    f = 95 + 75 * np.clip(t / 0.4, 0, 1) - 18 * np.exp(-((t - 0.5) / 0.08) ** 2)
    turn = 2 * np.pi * np.cumsum(f) / SR
    blades = np.tanh(np.sin(turn) * 1.8 + 0.6 * np.sin(turn * 2.02) + 0.4 * np.sin(turn * 3.97))
    chop = 0.65 + 0.35 * np.sin(turn * 0.25)
    swell = env(total, 0.10, 1.9)
    beep = lambda note: np.sin(2 * np.pi * note * t_of(0.07)) * env(0.07, 0.004, 18)
    return room(mix(band(blades * chop, 220, 3200) * swell * 0.9, band(noise(total), 1400, 5200) * chop * swell * 0.16, at(total, clank(820, 0.25) * 0.35, 0.46),
                    at(total, beep(1180) * 0.28, 0.56), at(total, beep(1570) * 0.30, 0.66)), 0.5, 0.16)


def ability_acid():
    """The valve opens: it hisses, spits and bubbles."""
    total = 1.0
    bubbles = [at(total, blip(rng.uniform(240, 640), rng.uniform(0.06, 0.11)) * rng.uniform(0.35, 0.8), s) for s in np.sort(rng.uniform(0.03, 0.72, 12))]
    return room(mix(band(noise(total), 2200, 7600) * env(total, 0.02, 3.4) * 0.5, crackle(0.8, 260, 1800, 6800, 3.2) * 0.5, *bubbles, boom(0.3, 140, 70, 13) * 0.6), 0.5, 0.2)


def corrode():
    """A brick starting to melt: a spit of steam and two bubbles."""
    total = 0.36
    return mix(band(noise(total), 2400, 7800) * env(total, 0.003, 9) * 0.6, at(total, blip(420, 0.07) * 0.6, 0.03), at(total, blip(610, 0.06) * 0.5, 0.12))


def combo():
    """Two powers locking into one: a hit, a second one higher on its heels, and the chord they make together, ringing over a drop."""
    total = 1.5
    hit = lambda note, sub: mix(clank(note, 0.35) * 0.7, snap(0.03) * 0.9, boom(0.35, sub, sub * 0.42, 10) * 1.1)
    chord = np.tanh(sum(np.sin(2 * np.pi * 440 * 2 ** ((n - 69) / 12) * t_of(1.2) + k) for k, n in enumerate([48, 55, 60, 64, 67, 72])) * 0.55) * env(1.2, 0.006, 3.0)
    return room(mix(at(total, hit(520, 150), 0.0), at(total, hit(780, 190), 0.11), at(total, lowpass(chord, 4200) * 0.62, 0.12), at(total, shimmer(1.2, [72, 76, 79, 84], 0.9, 2.6), 0.13),
                    at(total, boom(0.9, 130, 36, 4.6) * 1.2, 0.12), at(total, whoosh(0.7, 500, 5200) * 0.45, 0.0), at(total, crackle(0.6, 200, 1600, 6800, 5) * 0.5, 0.14)), 0.9, 0.26)


def beat():
    """The frame touching the key: a dry wooden tick, short enough to tap a foot to."""
    t = t_of(0.09)
    wood = np.sin(2 * np.pi * np.cumsum(1250 + 500 * np.exp(-t * 90)) / SR) * env(0.09, 0.001, 42)
    return mix(wood, np.sin(2 * np.pi * 620 * t) * env(0.09, 0.001, 50) * 0.6, snap(0.008) * 0.35)


def beat_miss():
    """Out of time: the same tick with a hand over it, going down."""
    t = t_of(0.22)
    dull = np.sin(2 * np.pi * np.cumsum(420 * np.exp(-t * 5.5) + 120) / SR) * env(0.22, 0.002, 14)
    return mix(dull, lowpass(noise(0.12), 900) * env(0.12, 0.001, 30) * 0.5)


def combo_perfect():
    """Right on the dot: the two hits and the chord of a combo, and over them a bell run up to the top."""
    total = 1.9
    bells = [at(total, clank(f, 0.55) * 0.42 * (0.9 ** k), 0.13 + 0.055 * k) for k, f in enumerate((784, 988, 1175, 1568, 1976))]
    return room(mix(at(total, combo(), 0.0), *bells, at(total, shimmer(1.5, [79, 84, 88, 91], 1.1, 1.9), 0.36), at(total, whoosh(0.8, 900, 7200) * 0.5, 0.10)), 1.1, 0.30)


def ult_card():
    """The card of an ultimate: air cut from side to side, paper torn open, and the robot landing in the gap with a hit."""
    total = 1.35
    n = int(SR * 0.27)
    t = np.arange(n) / SR
    # Paper tears in little jerks: noise whose level jumps every few milliseconds, brighter as it opens.
    steps = np.repeat(rng.random(n // 190 + 1) ** 1.7, 190)[:n]
    steps = lowpass(steps, 900)
    fibre = band(noise(n / SR), 1100, 6800)[:n] * np.clip(steps, 0, None)
    snaps = crackle(n / SR, 420, 1800, 7600, 3.0)[:n]
    tear = (fibre * 1.5 + snaps * 0.8) * np.clip(t / 0.03, 0, 1) * np.exp(-np.maximum(t - 0.17, 0) * 26)
    slash = whoosh(0.20, 900, 6400) * 0.8
    land = mix(boom(0.75, 135, 44, 6.0) * 1.1, snap(0.03) * 0.8, clank(520, 0.30) * 0.30)
    glow = shimmer(0.95, [62, 69, 74, 81], 0.7, 3.2)
    return room(mix(at(total, slash, 0.0), at(total, tear, 0.055), at(total, land, 0.215), at(total, glow, 0.24)), 0.8, 0.22)


def blast():
    return room(explosion(1.05, 1.0), 0.6, 0.18)


def stunned():
    """A pilot shut down: the arcs go round it while its voice sags."""
    t = t_of(0.7)
    sag = np.tanh(np.sin(2 * np.pi * np.cumsum(420 * np.exp(-t * 3.2) + 70) / SR) * 1.6) * env(0.7, 0.004, 4.5)
    return mix(arc(0.7, 4, 90, 6500) * 0.9, sag * 0.5, boom(0.3, 150, 60, 12) * 0.7)


def vs():
    """The VS card: the two halves rush together, slam at 0.2 s in metal and thunder, and the crack goes on buzzing."""
    rush = mix(whoosh(0.24, 260, 5200, rise=True) * 1.1, whoosh(0.22, 120, 900, rise=True) * 0.8)
    slam = mix(boom(1.1, 150, 33, 4.2) * 1.5, clank(310, 0.7) * 0.5, clank(655, 0.4) * 0.35,
               lowpass(noise(0.30), 1500) * env(0.30, 0.001, 15) * 1.1, highpass(noise(0.12), 2600) * env(0.12, 0.001, 34) * 0.55)
    t = t_of(1.25)
    flicker = 0.45 + 0.55 * (np.sin(2 * np.pi * 17 * t) * np.sin(2 * np.pi * 5.3 * t) > -0.15)
    arc = lowpass(np.sign(np.sin(2 * np.pi * 100 * t)) * 0.5 + hum(1.25, 100, 0.9, 0.6) * 0.6, 2600) * flicker * env(1.25, 0.004, 2.9)
    return mix(rush, at(1.7, slam, 0.20), at(1.7, arc * 0.30, 0.21),
               at(1.7, crackle(1.2, 170, 1100, 6500, 2.8) * 0.75, 0.20))


LOUD = {
    "shot_": -20.5, "hit_": -25.0, "break_": -21.0, "ricochet": -21.0, "metal": -22.0, "shield": -24.0, "sentry": -23.0,
    "ability_": -18.0, "laser_tick": -19.5, "sun_tick": -19.0, "meteors": -17.0, "meteor": -19.0, "charging": -22.0, "blast": -19.0, "stun": -19.0,
    "boost": -16.0, "ready": -17.0, "combo_perfect": -13.0, "combo": -14.5, "ult_card": -13.5, "corrode": -25.0, "beat_miss": -23.0, "beat": -25.0, "bloom": -15.5, "volley": -15.5, "plunder": -15.0,
}
# name: (what makes it, how full it is in dBFS rms, how wide). The levels keep the old balance: the shots, heard all match
# long, sit under the powers, and the ultimates over everything.
SOUNDS = {
    "charging": (charging, -15.5, 0.25), "unleash": (unleash, -15.0, 0.4), "power": (power, -17.0, 0.3), "ready": (ready, None, 0.25),
    "hit_0": (lambda: hit(0), -20.5, 0.25), "hit_1": (lambda: hit(1), -20.5, 0.25), "hit_2": (lambda: hit(2), -20.5, 0.25),
    "break_0": (lambda: shatter(0), -18.0, 0.35), "break_1": (lambda: shatter(1), -18.0, 0.35), "break_2": (lambda: shatter(2), -18.0, 0.35),
    "ricochet": (glance, -21.5, 0.3), "metal": (tang, -21.5, 0.3), "shield": (bubble, -17.5, 0.35), "boost": (booster, -14.5, 0.3),
    "laser_tick": (beam_tick, -16.0, 0.3), "blast": (blast, -16.0, 0.4), "stun": (stunned, -15.5, 0.3),
    "sun_ray": (sun_ray, -14.5, 0.4), "sun_beam": (sun_beam, -15.5, 0.4), "sun_tick": (sun_tick, -17.0, 0.35), "meteors": (meteors, -16.0, 0.45),
    "meteor": (meteor, -16.5, 0.4), "thunder": (thunder, -17.0, 0.45), "singularity": (singularity, -14.0, 0.45),
    "void_wave": (void_wave, -15.0, 0.4), "void_burst": (void_burst, -14.5, 0.45), "sentries": (sentries, -17.0, 0.35), "sentry": (sentry, -19.5, 0.25),
    "bloom": (bloom, -16.0, 0.45), "plunder": (plunder, -15.5, 0.4), "surge": (surge, -14.5, 0.35), "volley": (volley, -16.0, 0.35),
    "plating": (plating, -16.5, 0.4), "b_forge": (b_forge, -15.5, 0.35), "vs": (vs, -18.0, 0.35),
    "combo": (combo, -14.5, 0.45), "corrode": (corrode, None, 0.3),
    "combo_perfect": (combo_perfect, -14.5, 0.5),
    "ult_card": (ult_card, -14.5, 0.5), "beat": (beat, None, 0.15), "beat_miss": (beat_miss, None, 0.2),
}
for name in ("blast", "rapid", "air", "ghost", "laser", "rebuild", "mirror", "walls", "stun", "weld", "thorns", "freeze", "magnet", "pierce",
             "sniper", "cluster", "drain", "ricochet", "emp", "mortar", "dome", "slow", "sponge", "immune", "echo", "drone", "acid"):
    SOUNDS["ability_" + name] = (globals()["ability_" + name], -16.5, 0.38)
for robot in range(len(SHOTS)):
    for variant in range(3):
        SOUNDS["shot_%d_%d" % (robot, variant)] = (lambda r=robot, v=variant: THROWN[r](v) if r in THROWN else shot(r, v), -18.5, 0.28)


def refresh_audit():
    path = os.path.join(OUT, "audit.json")
    with open(path) as f:
        audit = json.load(f)
    known = {asset["name"] for asset in audit["assets"]}
    for name in SOUNDS:
        if name + ".wav" not in known:
            audit["assets"].append({"name": name + ".wav"})
    audit["asset_count"] = len(audit["assets"])
    for asset in audit["assets"]:
        file = os.path.join(OUT, asset["name"])
        with wave.open(file) as w:
            x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768
            asset["seconds"] = round(w.getnframes() / w.getframerate(), 2)
        asset["peak_dbfs"] = round(20 * np.log10(max(np.abs(x).max(), 1e-9)), 2)
        asset["rms_dbfs"] = round(20 * np.log10(max(np.sqrt((x ** 2).mean()), 1e-9)), 2)
        with open(file, "rb") as f:
            asset["sha256"] = hashlib.sha256(f.read()).hexdigest()
    audit["total_bytes"] = sum(os.path.getsize(os.path.join(OUT, a["name"])) for a in audit["assets"])
    with open(path, "w") as f:
        json.dump(audit, f, indent=2)
        f.write("\n")


if __name__ == "__main__":
    if sys.argv[1:] == ["--levels"]:
        relevel()
    else:
        for name in SOUNDS:
            if not sys.argv[1:] or any(name.startswith(want) for want in sys.argv[1:]):
                make, rms, width = SOUNDS[name]
                finish(name, make(), width, rms=rms)
    refresh_audit()
