"""The sound of the twelve arenas, made from scratch (no samples, no licences).

    PYTHONPATH=... python3 tools/compose_arena_sfx.py            # rewrites audio/arenas/*.ogg
    PYTHONPATH=... python3 tools/compose_arena_sfx.py mina recife # only these arenas

Every arena gets a bed that loops for ever (24 s: the sea under the galleon, the rain on the tower, the
clock of the workshop) and three things heard now and then, which the game places round the court
(scripts/audio/arena_ambience.gd). A bed is made on a circle: its noise is filtered as a whole turn, its
swells take whole turns and what falls past the end comes in at the beginning, so there is no seam.
What each one is made of is what can be seen there (tools/blender/arenas.py). Nothing here has much
under 200 Hz: a phone could not play it.
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy import signal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compose_power_sfx as fx  # noqa: E402
from compose_power_sfx import SR, band, boom, clank, crackle, echo, env, highpass, lowpass, mix, noise, room, shimmer, t_of, whoosh  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "audio", "arenas")
TURN = 24.0
N = int(SR * TURN)
T = np.arange(N) / N
rng = np.random.default_rng(12)


# --- on the circle ------------------------------------------------------------------------
def air(low, high, order=2, tilt=0.0):
    """Noise between two notes, a whole turn long: its end runs into its beginning."""
    spectrum = np.fft.rfft(rng.standard_normal(N))
    f = np.fft.rfftfreq(N, 1 / SR)
    f[0] = 1e-3
    shape = 1 / np.sqrt(1 + (low / f) ** (2 * order)) / np.sqrt(1 + (f / high) ** (2 * order))
    if tilt:
        shape *= (f / low) ** tilt
    out = np.fft.irfft(spectrum * shape, N)
    return out / out.std()


def both(make, width=0.8):
    """The same air for two ears: part of it is common, the rest is each one's own."""
    middle, left, right = make(), make(), make()
    return np.vstack([middle * (1 - width) + left * width, middle * (1 - width) + right * width])


def drift(points, low=0.0, high=1.0, sharp=1.0):
    """A level that wanders and comes back to where it began."""
    knots = rng.random(points) ** sharp
    x = np.arange(N) * points / N
    i = x.astype(int)
    k = x - i
    k = k * k * (3 - 2 * k)
    return low + (high - low) * (knots[i % points] * (1 - k) + knots[(i + 1) % points] * k)


def tone(freq, level=1.0, phase=None):
    """A steady note, moved by a hair so that it closes on itself."""
    turns = max(1, round(freq * TURN))
    return level * np.sin(2 * np.pi * turns * T + (rng.random() * 6 if phase is None else phase))


def put(bed, sound, when, level=1.0, pan=0.0):
    """Something heard at `when` seconds, from the left (-1) to the right (1); past the end it comes in at the start."""
    i = (int(when * SR) + np.arange(len(sound))) % N
    a = (pan + 1) * np.pi / 4
    np.add.at(bed[0], i, sound * level * np.cos(a) * 1.414)
    np.add.at(bed[1], i, sound * level * np.sin(a) * 1.414)


def scatter(bed, make, count, level=(0.4, 1.0), wide=0.9):
    """`count` of them, spread over the turn and never evenly."""
    for k in range(count):
        when = (k + rng.uniform(0.1, 0.9)) * TURN / count
        put(bed, make(), when, rng.uniform(*level), rng.uniform(-wide, wide))


def silence():
    return np.zeros((2, N))


# --- materials ----------------------------------------------------------------------------
def glide(seconds, *notes):
    """The phase of a note that slides through these frequencies (evenly in time)."""
    t = np.linspace(0, len(notes) - 1, int(SR * seconds))
    return 2 * np.pi * np.cumsum(np.interp(t, np.arange(len(notes)), notes)) / SR


def swell(seconds, rise=0.3):
    t = np.linspace(0, 1, int(SR * seconds))
    return np.where(t < rise, np.sin(np.pi / 2 * t / rise) ** 2, np.cos(np.pi / 2 * (t - rise) / (1 - rise)) ** 2)


def surf(seconds=4.5, bright=2600):
    """A wave: it gathers, breaks and draws back over the stones."""
    x = noise(seconds)
    gather = band(x, 180, 700) * swell(seconds, 0.42)
    crash = band(x, 400, bright) * swell(seconds, 0.5) ** 2 * 0.8
    hiss = band(noise(seconds), 2200, 7000) * swell(seconds, 0.62) ** 2 * 0.28
    return mix(gather, crash, hiss)


def lap():
    """Water slapping a hull."""
    seconds = rng.uniform(0.5, 0.9)
    return band(noise(seconds), 260, rng.uniform(900, 1700)) * swell(seconds, 0.18) + bubble(rng.uniform(300, 600), 0.14, len_=seconds) * 0.4


def bubble(freq=600, seconds=0.09, len_=None):
    x = np.sin(glide(seconds, freq, freq * 1.5)) * env(seconds, 0.004, 26)
    return x if len_ is None else np.concatenate([x, np.zeros(max(0, int(SR * len_) - len(x)))])[:int(SR * len_)]


def drop(freq=1100, seconds=0.12):
    """A drop falling in a pool."""
    return np.sin(glide(seconds, freq * 0.8, freq, freq * 1.9)) * env(seconds, 0.002, 34)


def cave(x, amount=0.5):
    return room(echo(x, (190, 0.42), (410, 0.24), (690, 0.12)), 1.6, amount, 2600)


def gull(cries=4):
    out = np.zeros(int(SR * (0.42 * cries + 0.5)))
    base = rng.uniform(0.92, 1.1)
    for k in range(cries):
        d = 0.36 - 0.02 * k
        p = glide(d, 820 * base, 1380 * base, 1250 * base, 880 * base)
        voice = np.sin(p) + 0.6 * np.sin(2 * p) + 0.42 * np.sin(3 * p + 0.4) + 0.2 * np.sin(4 * p)
        voice = band(voice * (1 + 0.25 * np.sin(2 * np.pi * 38 * t_of(d))[:len(voice)]), 900, 4200) * swell(d, 0.3)
        i = int(SR * 0.42 * k * rng.uniform(0.95, 1.05))
        out[i:i + len(voice)] += voice * (1 - 0.12 * k)
    return room(out, 0.6, 0.18)


def chirps(kind=0):
    """Small birds: 0 a sparrow's chatter, 1 a rising whistle, 2 a trill."""
    parts, when = [], 0.0
    if kind == 0:
        for _ in range(rng.integers(3, 7)):
            f = rng.uniform(3000, 4200)
            parts.append((when, np.sin(glide(0.07, f, f * 1.25, f * 0.85)) * swell(0.07, 0.3)))
            when += rng.uniform(0.10, 0.22)
    elif kind == 1:
        for f in (2300, 2900, 2600):
            f *= rng.uniform(0.95, 1.05)
            parts.append((when, np.sin(glide(0.22, f, f * 1.12, f * 1.05)) * swell(0.22, 0.25)))
            when += 0.27
    else:
        f = rng.uniform(2500, 3300)
        for k in range(14):
            parts.append((when, np.sin(glide(0.045, f * 1.1, f * 0.9)) * swell(0.045, 0.3) * (0.5 + 0.5 * np.sin(np.pi * k / 13))))
            when += 0.058
    out = np.zeros(int(SR * (when + 0.4)))
    for at, x in parts:
        i = int(SR * at)
        out[i:i + len(x)] += x
    return room(out, 0.5, 0.2, 5000)


def toucan():
    """Something big in the palms: a low two-note call, over and over."""
    out = np.zeros(int(SR * 1.7))
    f = rng.uniform(620, 760)
    for k in range(4):
        p = glide(0.2, f, f * 1.7, f * 0.9)
        x = band(np.sin(p) + 0.5 * np.sin(2 * p) + 0.3 * np.sin(3 * p), 500, 3000) * swell(0.2, 0.25)
        i = int(SR * 0.33 * k)
        out[i:i + len(x)] += x
    return room(out, 0.7, 0.25)


def frog():
    out = np.zeros(int(SR * 0.9))
    for k in range(2):
        d = 0.24
        rate = 62 + 8 * k
        pulses = (np.sin(2 * np.pi * rate * t_of(d)) > 0.7).astype(float)
        x = (band(pulses, 480, 900) + 0.6 * band(pulses, 1300, 2000)) * swell(d, 0.4)
        i = int(SR * 0.34 * k)
        out[i:i + len(x)] += x
    return room(out, 0.4, 0.2)


def creak(seconds=1.1, start=34, end=88):
    """Timber (or rope) under load: it sticks and slips, faster and faster."""
    n = int(SR * seconds)
    rate = np.interp(np.linspace(0, 1, n), [0, 0.5, 1], [start, end, start * 1.3]) * (1 + 0.12 * lowpass(noise(seconds), 14) / 0.03 * 0.05)
    phase = np.cumsum(rate) / SR
    slips = np.diff(np.floor(phase), prepend=0) * (0.6 + 0.4 * rng.random(n))
    out = band(slips, 300, 520) * 1.3 + band(slips, 820, 1150) + band(slips, 1900, 2600) * 0.6
    return room(out * swell(seconds, 0.4), 0.4, 0.2)


def bell(freq=520, seconds=3.0, rate=1.4):
    t = t_of(seconds)
    out = np.zeros_like(t)
    for ratio, level, fall in ((0.5, 0.35, 0.7), (1.0, 1.0, 1.0), (1.19, 0.5, 1.3), (1.5, 0.35, 1.6), (2.0, 0.6, 1.8), (2.52, 0.3, 2.6), (3.01, 0.22, 3.4), (4.1, 0.14, 5.0)):
        out += level * np.sin(2 * np.pi * freq * ratio * t + rng.random() * 6) * np.exp(-t * rate * fall)
    return fx.close(out * np.clip(t / 0.002, 0, 1) + band(noise(seconds), 2000, 6000) * np.exp(-t * 80) * 0.3, 0.3)


def steam(seconds=1.6):
    return band(noise(seconds), 1500, 8000) * env(seconds, 0.05, 2.4, 0.25) + band(noise(seconds), 400, 1100) * env(seconds, 0.03, 4) * 0.5


def rolling(seconds, size=1.0):
    """Thunder far off: blows that run together, their tops worn away by the distance."""
    x = np.zeros(int(SR * seconds))
    when = 0.0
    while when < seconds * 0.75:
        d = rng.uniform(0.5, 1.4)
        hit = band(noise(d), 90, rng.uniform(420, 1100)) * env(d, 0.02, rng.uniform(2.5, 5)) * rng.uniform(0.35, 1.0) * np.exp(-when * 0.55 / size)
        i = int(SR * when)
        n = min(len(hit), len(x) - i)
        x[i:i + n] += hit[:n]
        when += rng.uniform(0.09, 0.45)
    return fx.close(np.tanh(x * 1.2), 0.4)


def strike():
    """Thunder overhead: the sky torn open, and then the roll."""
    tear = band(noise(0.5), 900, 7500) * env(0.5, 0.002, 9) + fx.arc(0.5, 7, 100, 7000) * 0.7
    return mix(tear * 1.1, rolling(4.2, 1.6) * 1.3, boom(1.2, 160, 60, 3.0) * 0.7)


def voice(seconds=1.4, pitch=140):
    """Someone on the radio: nobody could say what they said."""
    n = int(SR * seconds)
    syllables = np.repeat(rng.random(int(seconds * 5.5) + 2), int(SR / 5.5))[:n]
    gate = lowpass((syllables > 0.25).astype(float), 18)
    f = pitch * (1 + 0.22 * lowpass(noise(seconds), 5) / 0.02 * 0.08)
    buzz = signal.sawtooth(2 * np.pi * np.cumsum(np.full(n, 1.0) * f) / SR)
    out = np.zeros(n)
    hold = int(SR / 5.5)
    for i in range(0, n, hold):
        part = buzz[max(0, i - 400):i + hold]
        a, b = rng.uniform(380, 800), rng.uniform(1100, 2300)
        cut = band(part, a * 0.85, a * 1.2) + 0.7 * band(part, b * 0.9, b * 1.12)
        cut = cut[-len(out[i:i + hold]):]
        out[i:i + hold] += cut
    out = band(out * gate, 450, 2700)
    static = band(noise(seconds), 700, 3000)
    out = np.tanh(out / max(np.abs(out).max(), 1e-6) * 2.4) * 0.7 + static * 0.05
    return out


def beep(freq=1500, seconds=0.2, level=1.0):
    return np.sin(2 * np.pi * freq * t_of(seconds)) * swell(seconds, 0.1) ** 0.5 * level


def after(*parts):
    """One after the other: (gap before it, sound)."""
    out = np.zeros(0)
    for gap, x in parts:
        out = np.concatenate([out, np.zeros(int(SR * gap)), x])
    return out


def choir(notes, vowel=(620, 1050, 2500), breath=0.12):
    """Voices holding a chord for a whole turn, each one a little unsteady."""
    out = np.zeros(N)
    f_axis = np.fft.rfftfreq(N, 1 / SR)
    mouth = sum(level * np.exp(-((f_axis - f) / width) ** 2) for f, width, level in zip(vowel, (110, 150, 260), (1.0, 0.6, 0.25)))
    for note in notes:
        f = 440 * 2 ** ((note - 69) / 12)
        for k in range(3):
            turns = round(f * (1 + rng.uniform(-0.004, 0.004)) * TURN)
            shake = round(rng.uniform(4.6, 5.6) * TURN)
            phase = 2 * np.pi * turns * T + 0.35 * np.sin(2 * np.pi * shake * T + rng.random() * 6) + rng.random() * 6
            out += (2 * ((phase / (2 * np.pi)) % 1.0) - 1) * drift(5, 0.4, 1.0)
    x = np.fft.irfft(np.fft.rfft(out) * mouth, N)
    x /= x.std()
    return x + breath * np.fft.irfft(np.fft.rfft(air(500, 3000)) * (mouth + 0.05), N) * 2


def sing(seconds, notes, vowel=(700, 1150, 2600)):
    """A few seconds of the same voices, swelling and gone."""
    t = t_of(seconds)
    out = np.zeros_like(t)
    for note in notes:
        f = 440 * 2 ** ((note - 69) / 12)
        for _ in range(3):
            out += signal.sawtooth(2 * np.pi * f * (1 + rng.uniform(-0.005, 0.005)) * t + 0.35 * np.sin(2 * np.pi * rng.uniform(4.6, 5.6) * t))
    out = sum(level * band(out, f * 0.88, f * 1.14) for f, level in zip(vowel, (1.0, 0.7, 0.3)))
    return room(out * swell(seconds, 0.45), 1.6, 0.4)


def whisper(seconds=2.2):
    out = np.zeros(int(SR * seconds))
    x = noise(seconds)
    hold = int(SR * 0.13)
    for i in range(0, len(out), hold):
        a, b = rng.uniform(500, 1100), rng.uniform(1600, 3200)
        part = x[max(0, i - 300):i + hold]
        cut = (band(part, a * 0.8, a * 1.25) + band(part, b * 0.85, b * 1.18) * 0.9)[-len(out[i:i + hold]):]
        out[i:i + hold] += cut * rng.uniform(0.2, 1.0)
    return room(lowpass(out, 5000) * swell(seconds, 0.45), 1.2, 0.5)


def scrap(count=6, seconds=1.6):
    """Pieces of metal that knock against each other in the air."""
    out = np.zeros(int(SR * (seconds + 0.6)))
    for _ in range(count):
        x = clank(rng.uniform(260, 1100), rng.uniform(0.25, 0.5)) * rng.uniform(0.3, 1.0)
        i = int(SR * rng.uniform(0, seconds))
        out[i:i + len(x)] += x
    return room(out, 0.7, 0.25)


def groan(seconds=2.0, low=150):
    """A great weight of steel hanging: it complains."""
    p = glide(seconds, low, low * 1.35, low * 1.15, low * 1.5, low)
    x = np.tanh((np.sin(p) + 0.7 * np.sin(2.02 * p) + 0.6 * np.sin(3.9 * p) + 0.4 * np.sin(6.1 * p)) * (1 + 0.8 * np.sin(2 * np.pi * 27 * t_of(seconds))[:len(p)]))
    return room(band(x, 220, 2600) * swell(seconds, 0.35), 1.0, 0.35)


def ratchet(clicks=9, rate=0.052, freq=1500):
    out = np.zeros(int(SR * (clicks * rate + 0.25)))
    for k in range(clicks):
        x = clank(freq * rng.uniform(0.97, 1.03), 0.09) * 0.7
        i = int(SR * k * rate)
        out[i:i + len(x)] += x
    return room(out, 0.3, 0.18)


def engine(seconds=3.4, f0=108, f1=78):
    """A motorbike going by in the next street."""
    p = glide(seconds, f0, f0, (f0 + f1) / 2, f1, f1)
    x = signal.sawtooth(p) * 0.6 + signal.sawtooth(p * 0.5) * 0.5 + noise(seconds) * 0.2
    return band(np.tanh(x * 1.6), 180, 1300) * swell(seconds, 0.45) ** 1.5


def servo(seconds=1.5, f=(220, 420, 420, 260)):
    p = glide(seconds, *f)
    x = np.sin(p * 2) + 0.5 * np.sin(p * 5) + 0.3 * signal.sawtooth(p * 3)
    t = np.linspace(0, 1, len(x))
    return room((band(x, 300, 3200) + band(noise(seconds), 900, 2600) * 0.3) * np.clip(t / 0.06, 0, 1) * np.clip((1 - t) / 0.12, 0, 1), 0.4, 0.2)


def flapping(seconds=1.5):
    """Cloth in the wind."""
    gust = np.clip(np.sin(2 * np.pi * (6.2 * t_of(seconds) + 0.5 * np.sin(2 * np.pi * 1.7 * t_of(seconds)))), 0, 1) ** 2
    return band(noise(seconds), 180, 1300) * gust * swell(seconds, 0.35)


def horn(seconds=3.0, freq=124):
    t = t_of(seconds)
    x = signal.sawtooth(2 * np.pi * freq * t) + 0.8 * signal.sawtooth(2 * np.pi * freq * 1.335 * t)
    x = lowpass(x, 950) + 0.5 * band(x, 500, 1500)
    return room(x * np.clip(t / 0.25, 0, 1) * np.clip((seconds - t) / 0.7, 0, 1), 2.2, 0.55, 1800)


def fire(roar=0.7, density=34):
    """A brazier for a whole turn: a soft roar and the wood spitting."""
    clicks = (rng.random(N) < density / SR) * rng.choice([-1.0, 1.0], N) * rng.random(N) ** 2
    spit = np.fft.irfft(np.fft.rfft(clicks) * np.fft.rfft(np.pad(band(np.eye(1, 1200)[0], 1100, 6000) * np.exp(-np.arange(1200) / 160), (0, N - 1200))), N)
    return air(160, 620) * drift(40, 0.4, 1.0) * roar + spit / max(spit.std(), 1e-9) * 0.55


def rain(level=1.0):
    """Rain on tin: the hiss of all of it and the drops one can tell apart."""
    clicks = (rng.random(N) < 420 / SR) * rng.random(N) ** 3 * rng.choice([-1.0, 1.0], N)
    ring = np.zeros(900)
    for f, a in ((1350, 1.0), (2150, 0.7), (3300, 0.5)):
        ring += a * np.sin(2 * np.pi * f * np.arange(900) / SR) * np.exp(-np.arange(900) / 130)
    drops = np.fft.irfft(np.fft.rfft(clicks) * np.fft.rfft(np.pad(ring, (0, N - 900))), N)
    return (air(1100, 7500, 1, -0.3) * 0.75 + drops / drops.std() * 0.42) * level


def trickle(density=26, low=700, high=2400):
    """A thread of water falling into a pool."""
    out = np.zeros(N)
    for when in rng.random(int(density * TURN)) * N:
        x = bubble(rng.uniform(low, high), rng.uniform(0.02, 0.07)) * rng.random() ** 1.5
        np.add.at(out, (int(when) + np.arange(len(x))) % N, x)
    return out / out.std()


# --- the arenas: (bed, three things heard now and then) ----------------------------------------
def treino():
    """BIT's street: a mild morning, sparrows on the wires, the bunting and the city behind it."""
    bed = both(lambda: air(240, 900, 1), 0.7) * drift(7, 0.35, 0.8) * 0.5 + both(lambda: air(1800, 5000, 1)) * drift(9, 0.05, 0.4, 1.5) * 0.35
    scatter(bed, lambda: chirps(0), 11, (0.10, 0.34))
    scatter(bed, lambda: chirps(1), 3, (0.08, 0.2))
    scatter(bed, lambda: flapping(1.6), 6, (0.4, 0.9))
    return bed, [mix(chirps(2), np.concatenate([np.zeros(int(SR * 0.9)), chirps(0)])), ratchet(11), engine()]


def recife():
    """GANCHO's galleon: the sea along the hull, timber and rope, gulls over the mast."""
    bed = both(lambda: air(200, 1500, 1)) * drift(6, 0.4, 0.9) * 0.5
    for k in range(5):
        put(bed, surf(rng.uniform(4.2, 5.6), 2200), k * TURN / 5 + rng.uniform(0, 1.2), 1.5, rng.uniform(-0.7, 0.7))
    scatter(bed, lap, 17, (0.5, 1.1))
    scatter(bed, lambda: creak(rng.uniform(0.8, 1.6), rng.uniform(26, 40), rng.uniform(60, 100)), 6, (1.0, 2.2))
    scatter(bed, lambda: flapping(1.8), 3, (0.7, 1.2))
    return bed, [gull(4), after((0, bell(690, 1.6, 2.4)), (0, bell(690, 2.6, 2.0))), creak(1.8, 22, 74)]


def farol():
    """SALVO's outpost: waves breaking under the lighthouse, the wind in the nets, the radio."""
    bed = both(lambda: air(260, 1100, 1)) * drift(8, 0.3, 0.9) * 0.55
    whistle = air(620, 760, 4) * drift(9, 0.0, 0.5, 2.0)
    bed += np.vstack([whistle, np.roll(whistle, 500)]) * 0.4
    for k in range(4):
        put(bed, surf(rng.uniform(5.0, 6.4), 3200), k * TURN / 4 + rng.uniform(0, 1.6), 1.9, rng.uniform(-0.8, 0.8))
    scatter(bed, lambda: gull(2), 2, (0.10, 0.2))
    return bed, [horn(), after((0, beep(1750, 0.07, 0.5)), (0.06, voice(1.5, 128)), (0.03, band(noise(0.12), 900, 3000) * env(0.12, 0.002, 20))), after((0, gull(3)))]


def mina():
    """BIGORNA's forge: the river of metal, the furnace breathing, hammers in the galleries, drops from the roof."""
    breath = drift(5, 0.45, 1.0)
    bed = both(lambda: air(140, 520, 1), 0.6) * breath * 0.9 + both(lambda: fire(0.25, 20), 0.9) * 0.28
    for _ in range(46):
        put(bed, lowpass(bubble(rng.uniform(170, 420), rng.uniform(0.10, 0.22)), 1500), rng.uniform(0, TURN), rng.uniform(0.3, 1.0), rng.uniform(-0.9, 0.9))
    scatter(bed, lambda: cave(drop(rng.uniform(900, 1500))), 7, (0.3, 0.8))
    for k in range(3):
        for beat in range(3):
            put(bed, cave(lowpass(clank(620, 0.5), 2600), 0.7), 3.0 + k * 8.0 + beat * 0.72, 0.34, -0.6 + 0.6 * k)
    return bed, [cave(mix(clank(880, 0.6), clank(1320, 0.7) * 0.6), 0.6), mix(steam(1.8), clank(340, 0.4) * 0.3), cave(after(*[(0.07, clank(420 + 60 * (k % 2), 0.11) * 0.6) for k in range(9)]), 0.5)]


def laboratorio():
    """BATIDA's lab: clean air through the ducts, the serum in its pipe, a heart on the monitor, crystals that ring."""
    bed = both(lambda: air(320, 1200, 1), 0.6) * 0.42 + both(lambda: air(2600, 6000, 1)) * 0.07
    duct = tone(220, 0.30) + tone(330.4, 0.16) + tone(441, 0.09)
    bed += np.vstack([duct, np.roll(duct, 700)]) * drift(6, 0.6, 1.0)
    for k in range(20):
        put(bed, beep(980, 0.09), k * 1.2, 0.16, 0.45)
    scatter(bed, lambda: after(*[(rng.uniform(0.01, 0.08), bubble(rng.uniform(500, 1300), 0.06)) for _ in range(6)]), 9, (0.2, 0.5))
    scatter(bed, lambda: shimmer(2.6, [rng.choice([84, 88, 91, 95])], 1.0, 1.6), 7, (0.25, 0.55))
    return bed, [shimmer(3.0, [79, 83, 86, 91], 1.0, 1.3), after(*[(rng.uniform(0.01, 0.07), bubble(rng.uniform(400, 1500), 0.07)) for _ in range(16)]), mix(steam(0.7) * 0.7, at_end(servo(0.7, (300, 520, 380)), 0.12))]


def at_end(x, gap):
    return np.concatenate([np.zeros(int(SR * gap)), x])


def oficina():
    """ROSCA's workshop: the great clock, its wheels, the belt that brings the parts."""
    bed = both(lambda: air(220, 800, 1), 0.6) * 0.30
    belt = air(500, 1700, 1) * (0.55 + 0.45 * np.sin(2 * np.pi * round(3.5 * TURN) * T)) * 0.20
    bed += np.vstack([belt, np.roll(belt, 420) * 0.6])
    for k in range(24):
        tock = k % 2
        t = t_of(0.35)
        beat = (np.sin(2 * np.pi * (520 if tock else 700) * t) * np.exp(-t * 32) + 0.5 * np.sin(2 * np.pi * (1310 if tock else 1760) * t) * np.exp(-t * 60) + band(noise(0.35), 900, 5000) * np.exp(-t * 120) * 0.8)
        put(bed, room(beat, 0.5, 0.3), k * 1.0, 1.0, -0.25 if tock else 0.25)
        put(bed, clank(2100, 0.06) * 0.5, k * 1.0 + 0.5, 0.35, 0.0)
    scatter(bed, lambda: ratchet(rng.integers(4, 8), 0.06, rng.uniform(1100, 1900)), 5, (0.12, 0.3))
    return bed, [after((0, bell(440, 1.3, 1.6)), (0, bell(349, 1.3, 1.6)), (0, bell(392, 1.3, 1.6)), (0, bell(262, 2.6, 1.2))), ratchet(16, 0.045, 1300), mix(steam(1.1), clank(560, 0.35) * 0.4)]


def tempestade():
    """FAISCA's roof: rain on the tin, gusts between the towers, the neon, thunder all round."""
    bed = both(lambda: rain(1.0), 0.8) * drift(8, 0.65, 1.0) * 0.55
    bed += both(lambda: air(260, 900, 1)) * drift(9, 0.15, 1.0, 1.5) * 0.75
    neon = sum(tone(100 * k, 1.0 / k) for k in (3, 5, 7, 9, 13)) * (drift(60, 0.5, 1.0) > 0.62)
    bed += np.vstack([neon * 0.5, neon * 0.9]) * 0.10
    for k in range(3):
        put(bed, rolling(rng.uniform(4.0, 6.0)), 2.5 + k * 8.0 + rng.uniform(0, 2.5), rng.uniform(1.6, 2.4), rng.uniform(-0.8, 0.8))
    return bed, [strike(), rolling(5.0, 1.5), mix(fx.arc(0.9, 4, 100, 5200), at_end(crackle(0.8, 200, 1500, 7000, 5), 0.3))]


def estufa():
    """BROTO's palm house: the round pond, water off the leaves, insects, birds under the glass."""
    bed = both(lambda: air(500, 2600, 1), 0.7) * drift(7, 0.2, 0.55) * 0.35
    pond = trickle(34)
    bed += np.vstack([pond, np.roll(pond, 900) * 0.7]) * 0.42
    wings = air(3300, 4300, 3) * (0.5 + 0.5 * np.sin(2 * np.pi * round(27 * TURN) * T)) * drift(11, 0.0, 1.0, 2.0)
    bed += np.vstack([wings * 0.4, wings]) * 0.10
    scatter(bed, lambda: chirps(1), 5, (0.12, 0.3))
    scatter(bed, lambda: chirps(2), 5, (0.08, 0.24))
    scatter(bed, lambda: drop(rng.uniform(900, 1700)), 14, (0.2, 0.6))
    hiss = after(*[(0.06, band(noise(0.16), 2500, 7500) * env(0.16, 0.01, 14)) for _ in range(9)])
    return bed, [toucan(), frog(), room(hiss, 0.3, 0.15)]


def posto_05():
    """MAGNUS's yard: the great magnet humming, scrap knocking in the air, chains, the wind between containers."""
    pull = sum(tone(f, a) for f, a in ((110, 0.9), (110.6, 0.7), (220.3, 0.6), (331, 0.35), (441.2, 0.22), (662, 0.12)))
    pull *= 0.62 + 0.38 * np.sin(2 * np.pi * 8 * T)
    bed = np.vstack([pull, np.roll(pull, 640)]) * 0.34 + both(lambda: air(240, 900, 1)) * drift(8, 0.25, 0.8) * 0.42
    scatter(bed, lambda: scrap(rng.integers(2, 5), 0.9), 9, (0.16, 0.42))
    scatter(bed, lambda: ratchet(rng.integers(6, 11), 0.045, rng.uniform(700, 1000)), 4, (0.12, 0.26))
    return bed, [scrap(9, 1.8), groan(), after(*[(0.28, beep(1080, 0.22, 0.7)) for _ in range(4)])]


def observatorio():
    """ORBITA's moon: no wind there, only the station's own air, the sky humming very far and the radio."""
    bed = np.zeros((2, N))
    for k, note in enumerate((55, 62, 69, 74, 78)):
        f = 440 * 2 ** ((note - 69) / 12)
        pad = (tone(f, 1.0) + tone(f * 1.0035, 0.8) + tone(f * 2.0, 0.25)) * drift(4, 0.15, 1.0)
        put_pan = (k - 2) / 2.5
        bed += np.vstack([pad * (1 - put_pan) / 2, pad * (1 + put_pan) / 2]) * 0.34
    bed += both(lambda: air(300, 1000, 1), 0.7) * 0.20
    scatter(bed, lambda: shimmer(3.2, [rng.choice([81, 86, 90, 93, 98])], 1.0, 1.5), 12, (0.2, 0.6))
    scatter(bed, lambda: after(*[(0.05, beep(rng.choice([900, 1200, 1500]), 0.05)) for _ in range(rng.integers(3, 6))]), 4, (0.05, 0.12))
    return bed, [after((0, beep(1650, 0.2, 0.6)), (0.12, voice(1.6, 150)), (0.10, beep(1550, 0.2, 0.6))), servo(2.0), shimmer(3.4, [74, 81, 86, 90], 1.0, 1.1)]


def santuario():
    """ECLIPSE's shrine: voices with no words, the crown of the gate burning, whispers between the stones."""
    chant = choir((45, 52, 57, 60), (430, 820, 2300)) * drift(5, 0.45, 1.0)
    bed = np.vstack([chant, np.roll(chant, 1100)]) * 0.42
    bed += both(lambda: fire(0.8, 22), 0.9) * 0.30
    turn = air(300, 760, 2) * (0.5 + 0.5 * np.sin(2 * np.pi * 10 * T)) ** 2
    bed += np.vstack([turn, np.roll(turn, int(SR * 1.2))]) * 0.42
    scatter(bed, lambda: whisper(rng.uniform(1.6, 2.8)), 5, (0.5, 1.0))
    return bed, [bell(174, 4.2, 0.7), whisper(2.6), room(mix(band(noise(1.6), 180, 900) * swell(1.6, 0.3) * 0.8, creak(1.6, 18, 44) * 0.8), 1.2, 0.4)]


def coroa():
    """HELIO's temple: a warm wind on the hill, water in the mirrors, banners, voices under the great sun."""
    bed = both(lambda: air(280, 1300, 1)) * drift(7, 0.3, 0.9) * 0.42
    pools = trickle(20, 900, 2800)
    bed += np.vstack([pools * 0.7, np.roll(pools, 1300)]) * 0.24
    hymn = choir((60, 64, 67, 72), (700, 1150, 2700), 0.08) * drift(4, 0.0, 1.0, 1.4)
    bed += np.vstack([hymn, np.roll(hymn, 900)]) * 0.24
    scatter(bed, lambda: flapping(2.0), 7, (0.6, 1.1))
    scatter(bed, lambda: chirps(1), 3, (0.07, 0.16))
    run = mix(*[at_end(shimmer(2.2, [n], 0.8, 2.0), 0.11 * k) for k, n in enumerate((60, 64, 67, 71, 72, 76, 79, 84))])
    return bed, [run, bell(392, 3.4, 1.0), sing(3.2, (60, 64, 67))]


def anomalia():
    """Season two, over any of them: the anomaly, a low chord that beats and a current that will not settle."""
    drone = sum(tone(f, a) for f, a in ((98, 1.0), (98.8, 0.9), (147.2, 0.6), (207.6, 0.5), (311, 0.3), (415.4, 0.2)))
    bed = np.vstack([drone, np.roll(drone, 900)]) * drift(6, 0.5, 1.0) * 0.4
    torn = air(700, 3600, 1) * (drift(140, 0, 1) > 0.72) * drift(17, 0.0, 1.0, 1.5)
    bed += np.vstack([torn, np.roll(torn, 2200)]) * 0.22
    scatter(bed, lambda: whoosh(2.2, 1800, 260, rise=False), 5, (0.5, 1.0))
    return bed, []


ARENAS = [treino, oficina, farol, mina, laboratorio, estufa, recife, observatorio, tempestade, posto_05, coroa, santuario, anomalia]


# --- writing them -------------------------------------------------------------------------
def for_phones(x):
    """At least four tenths of it over 350 Hz: what a phone can play."""
    out = []
    for side in x:
        spectrum = np.fft.rfft(side)
        f = np.fft.rfftfreq(len(side), 1 / SR)
        power = np.abs(spectrum) ** 2
        top, bottom = power[f >= 350].sum(), power[f < 350].sum()
        if top < 0.4 * (top + bottom):
            spectrum[f < 350] *= np.sqrt(0.6 / 0.4 * top / bottom)
        spectrum[f < 60] = 0
        out.append(np.fft.irfft(spectrum, len(side)))
    return np.vstack(out)


def write(name, x, rms, quality):
    x = for_phones(x)
    x *= 10 ** (rms / 20) / np.sqrt((x ** 2).mean())
    # The few peaks that stand out are leaned on, never cut.
    top = 10 ** (-3 / 20)
    x = np.tanh(x / top) * top
    path = os.path.join(OUT, name + ".ogg")
    with tempfile.TemporaryDirectory() as folder:
        raw = os.path.join(folder, "x.wav")
        with wave.open(raw, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((x.T * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", raw, "-c:a", "libvorbis", "-q:a", str(quality), "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", path], check=True)
    print(f"{name}: {x.shape[1] / SR:.1f}s rms {20 * np.log10(np.sqrt((x ** 2).mean())):.1f} peak {20 * np.log10(np.abs(x).max()):.1f} dBFS {os.path.getsize(path) // 1024} KB")


def main(only):
    global rng
    os.makedirs(OUT, exist_ok=True)
    for index, make in enumerate(ARENAS):
        name = make.__name__
        if only and name not in only:
            continue
        # Each one has its own dice: composing one again never changes the others.
        rng = np.random.default_rng(100 + index)
        fx.rng = np.random.default_rng(200 + index)
        bed, spots = make()
        write(name, bed, -22.0, 2.0)
        for k, spot in enumerate(spots):
            spot = highpass(fx.close(spot, 0.12), 60)
            n = int(SR * 0.004)
            spot[:n] *= np.linspace(0, 1, n)
            loud = np.sqrt(np.convolve(spot ** 2, np.ones(3200) / 3200, "same").max())
            d = int(SR * 0.011)
            side = np.concatenate([np.zeros(d), lowpass(spot, 4500)])[:len(spot)]
            x = np.vstack([spot + 0.2 * side, spot - 0.14 * side])
            write(f"{name}_{k}", x, -16.0 + 20 * np.log10(np.sqrt((spot ** 2).mean()) / loud), 2.0)


if __name__ == "__main__":
    main(sys.argv[1:])
