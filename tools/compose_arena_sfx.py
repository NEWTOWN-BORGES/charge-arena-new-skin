"""The sound of the twelve arenas, made from scratch (no samples, no licences).

    PYTHONPATH=... python3 tools/compose_arena_sfx.py            # rewrites audio/arenas/*.ogg
    PYTHONPATH=... python3 tools/compose_arena_sfx.py mina recife # only these arenas

Every arena gets a bed that loops for ever (24 s: water along the galleon, the clock of the workshop) and
three things heard now and then, which the game places round the court (scripts/audio/arena_ambience.gd).
What each one is made of is what can be seen there (tools/blender/arenas.py).

They are there to be noticed when nothing else is going on, never to be listened to, so:
- there is no hiss: nothing noisy goes on for ever, and what is noise by nature (a wave, the rain, thunder)
  is dark, soft and comes and goes. A bed is mostly silence with small things in it;
- no chords are held: under another music they would only sound out of tune;
- they are levelled as a phone plays them and as an ear hears them (see `heard`), not by their energy: a
  phone has no bass, so a quiet hiss is louder there than the music.

A bed is made on a circle: its noise is filtered as a whole turn, its swells take whole turns and what falls
past the end comes in at the beginning, so there is no seam.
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
from compose_power_sfx import SR, band, echo, env, heard, highpass, lowpass, mix, noise, room, t_of  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "audio", "arenas")
TURN = 24.0
N = int(SR * TURN)
T = np.arange(N) / N
BED = -32.0                           # how loud a bed is on a phone, on average (LUFS)
PEAK = -24.0                          # and the loudest moment of anything here
rng = np.random.default_rng(12)


# --- on the circle ------------------------------------------------------------------------
def air(low, high, order=2):
    """Noise between two notes, a whole turn long: its end runs into its beginning."""
    spectrum = np.fft.rfft(rng.standard_normal(N))
    f = np.fft.rfftfreq(N, 1 / SR)
    f[0] = 1e-3
    out = np.fft.irfft(spectrum / np.sqrt(1 + (low / f) ** (2 * order)) / np.sqrt(1 + (f / high) ** (2 * order)), N)
    return out / out.std()


def drift(points, low=0.0, high=1.0, sharp=1.0):
    """A level that wanders and comes back to where it began."""
    knots = rng.random(points) ** sharp
    x = np.arange(N) * points / N
    i = x.astype(int)
    k = x - i
    k = k * k * (3 - 2 * k)
    return low + (high - low) * (knots[i % points] * (1 - k) + knots[(i + 1) % points] * k)


def breeze(level=0.03):
    """Moving air, dark and hardly there."""
    return np.vstack([air(150, 420), air(150, 420)]) * drift(6, 0.2, 1.0, 1.4) * level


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


# --- materials ----------------------------------------------------------------------------
def glide(seconds, *notes):
    """The phase of a note that slides through these frequencies (evenly in time)."""
    t = np.linspace(0, len(notes) - 1, int(SR * seconds))
    return 2 * np.pi * np.cumsum(np.interp(t, np.arange(len(notes)), notes)) / SR


def swell(seconds, rise=0.3):
    t = np.linspace(0, 1, int(SR * seconds))
    return np.where(t < rise, np.sin(np.pi / 2 * t / rise) ** 2, np.cos(np.pi / 2 * (t - rise) / (1 - rise)) ** 2)


def after(*parts):
    """One after the other: (gap before it, sound)."""
    out = np.zeros(0)
    for gap, x in parts:
        out = np.concatenate([out, np.zeros(int(SR * gap)), x])
    return out


def far(x, cutoff=1800, amount=0.35, seconds=1.2):
    """Heard from a distance: its edge gone and the place around it."""
    return room(lowpass(x, cutoff), seconds, amount, cutoff)


def cave(x):
    return room(lowpass(echo(x, (230, 0.36), (520, 0.18)), 2200), 1.8, 0.4, 1600)


def wave_(seconds=6.0, dark=700):
    """A wave far below: it swells and draws back, and then there is nothing."""
    x = noise(seconds)
    return (lowpass(band(x, 130, dark), dark) + 0.35 * lowpass(band(noise(seconds), 300, dark * 1.6), dark * 1.6) * swell(seconds, 0.6)) * swell(seconds, 0.45) ** 1.5


def bubble(freq=600, seconds=0.09):
    """Water, one bubble at a time: a small round note that rises."""
    return np.sin(glide(seconds, freq, freq * 1.45)) * swell(seconds, 0.12) * np.exp(-t_of(seconds) * 14)


def plop():
    """Water against timber: a few round bubbles, no splash."""
    return after(*[(rng.uniform(0.0, 0.07), bubble(rng.uniform(260, 620), rng.uniform(0.08, 0.16)) * rng.uniform(0.4, 1.0)) for _ in range(rng.integers(2, 5))])


def drop(freq=1000, seconds=0.12):
    """A drop falling in a pool."""
    return np.sin(glide(seconds, freq * 0.8, freq, freq * 1.8)) * env(seconds, 0.004, 32)


def trickle(density=8, low=500, high=1500):
    """A thread of water: bubbles one can almost count."""
    out = np.zeros(N)
    for when in rng.random(int(density * TURN)) * N:
        x = bubble(rng.uniform(low, high), rng.uniform(0.03, 0.09)) * rng.random() ** 1.5
        np.add.at(out, (int(when) + np.arange(len(x))) % N, x)
    return out


def bird(kind=0):
    """Small birds, a garden away: 0 a chatter, 1 a rising whistle, 2 a short trill."""
    parts, when = [], 0.0
    if kind == 0:
        for _ in range(rng.integers(2, 5)):
            f = rng.uniform(2300, 3000)
            parts.append((when, np.sin(glide(0.09, f, f * 1.16, f * 0.92)) * swell(0.09, 0.35)))
            when += rng.uniform(0.14, 0.26)
    elif kind == 1:
        for f in (1900, 2350, 2150):
            f *= rng.uniform(0.96, 1.04)
            parts.append((when, np.sin(glide(0.24, f, f * 1.1, f * 1.04)) * swell(0.24, 0.3)))
            when += 0.30
    else:
        f = rng.uniform(2100, 2600)
        for k in range(9):
            parts.append((when, np.sin(glide(0.055, f * 1.07, f * 0.94)) * swell(0.055, 0.35) * np.sin(np.pi * (k + 0.5) / 9)))
            when += 0.075
    out = np.zeros(int(SR * (when + 0.5)))
    for at, x in parts:
        i = int(SR * at)
        out[i:i + len(x)] += x
    return far(out, 3200, 0.3, 0.9)


def gull(cries=3):
    out = np.zeros(int(SR * (0.46 * cries + 0.6)))
    base = rng.uniform(0.9, 1.05)
    for k in range(cries):
        d = 0.38
        p = glide(d, 720 * base, 1120 * base, 1020 * base, 760 * base)
        voice = (np.sin(p) + 0.45 * np.sin(2 * p) + 0.2 * np.sin(3 * p + 0.4)) * swell(d, 0.35)
        i = int(SR * 0.46 * k * rng.uniform(0.97, 1.03))
        out[i:i + len(voice)] += voice * (1 - 0.2 * k)
    return far(out, 2000, 0.45, 1.4)


def big_bird():
    """Something large in the palms: a low two-note call, three times."""
    f = rng.uniform(520, 640)
    call = np.sin(glide(0.24, f, f * 1.5, f * 0.95)) * swell(0.24, 0.3)
    return far(after((0, call), (0.2, call * 0.8), (0.2, call * 0.55)), 1700, 0.45)


def frog():
    pulses = lambda rate: (np.sin(2 * np.pi * rate * t_of(0.26)) > 0.6).astype(float)
    one = lambda rate: lowpass(band(pulses(rate), 380, 800), 900) * swell(0.26, 0.4)
    return far(after((0, one(46)), (0.12, one(52) * 0.8)), 1000, 0.3)


def creak(seconds=1.3, start=20, end=46):
    """Timber leaning: slow, low and soft."""
    n = int(SR * seconds)
    rate = np.interp(np.linspace(0, 1, n), [0, 0.5, 1], [start, end, start * 1.2])
    slips = np.diff(np.floor(np.cumsum(rate) / SR), prepend=0) * (0.6 + 0.4 * rng.random(n))
    return far((band(slips, 260, 460) * 1.4 + band(slips, 640, 900)) * swell(seconds, 0.45), 1100, 0.35)


def bell(freq=520, seconds=3.0, rate=1.6):
    """Struck softly, with felt: the first instant has no edge."""
    t = t_of(seconds)
    out = np.zeros_like(t)
    for ratio, level, fall in ((0.5, 0.35, 0.8), (1.0, 1.0, 1.0), (1.19, 0.30, 1.6), (2.0, 0.38, 2.4), (2.52, 0.12, 3.6), (3.01, 0.08, 5.0)):
        out += level * np.sin(2 * np.pi * freq * ratio * t + rng.random() * 6) * np.exp(-t * rate * fall)
    return fx.close(out * np.clip(t / 0.012, 0, 1), 0.35)


def glass(notes, seconds=2.6):
    """Crystal touched with a finger, one note after the other."""
    parts = []
    for k, note in enumerate(notes):
        f = 440 * 2 ** ((note - 69) / 12)
        t = t_of(seconds)
        parts.append(np.concatenate([np.zeros(int(SR * 0.16 * k)), (np.sin(2 * np.pi * f * t) + 0.16 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 3)) * np.clip(t / 0.02, 0, 1) * np.exp(-t * 2.4)]))
    return room(mix(*parts), 1.4, 0.35, 2600)


def thunder(seconds=5.0):
    """Beyond the hills: it rolls and dies, and it never cracks."""
    x = np.zeros(int(SR * seconds))
    when = 0.0
    while when < seconds * 0.6:
        d = rng.uniform(0.9, 1.8)
        hit = lowpass(band(noise(d), 110, rng.uniform(260, 480)), 520) * swell(d, 0.25) * rng.uniform(0.4, 1.0) * np.exp(-when * 0.6)
        i = int(SR * when)
        n = min(len(hit), len(x) - i)
        x[i:i + n] += hit[:n]
        when += rng.uniform(0.2, 0.6)
    return fx.close(x, 0.5)


def beep(freq=1000, seconds=0.16):
    return np.sin(2 * np.pi * freq * t_of(seconds)) * swell(seconds, 0.3)


def tick(freq=640):
    """The great clock: wood on wood."""
    t = t_of(0.16)
    return (np.sin(2 * np.pi * freq * t) + 0.35 * np.sin(2 * np.pi * freq * 2.1 * t)) * np.clip(t / 0.003, 0, 1) * np.exp(-t * 48)


def horn(seconds=3.4, freq=165):
    """The lighthouse's horn, out at sea."""
    t = t_of(seconds)
    x = sum(level * np.sin(2 * np.pi * freq * k * t) for k, level in ((1, 1.0), (2, 0.7), (3, 0.45), (4, 0.2)))
    return far(x * np.clip(t / 0.5, 0, 1) * np.clip((seconds - t) / 1.1, 0, 1), 900, 0.5, 2.2)


def iron(freq=300, seconds=1.8):
    """A container somewhere takes a knock: only what is left of it by the time it gets here."""
    t = t_of(seconds)
    x = sum(level * np.sin(2 * np.pi * freq * ratio * t + rng.random() * 6) * np.exp(-t * fall) for ratio, level, fall in ((1.0, 1.0, 3.0), (1.51, 0.6, 4.0), (2.33, 0.35, 6.0), (3.1, 0.15, 9.0)))
    return far(x * np.clip(t / 0.010, 0, 1), 1200, 0.5, 1.6)


def drum(freq=210, seconds=1.0):
    """A skin struck with the palm, in the next hall: round, and high enough for a phone to play it."""
    t = t_of(seconds)
    x = sum(level * np.sin(2 * np.pi * freq * ratio * t * (1 + 0.05 * np.exp(-t * 30))) * np.exp(-t * fall) for ratio, level, fall in ((1.0, 1.0, 7.0), (1.59, 0.7, 9.0), (2.14, 0.5, 12.0), (2.65, 0.3, 15.0)))
    return far(x * np.clip(t / 0.006, 0, 1), 1000, 0.5, 1.6)


def breath(seconds=5.0, low=220, high=520):
    """Something very large breathing."""
    return lowpass(band(noise(seconds), low, high, 3), high) * swell(seconds, 0.5) ** 1.5


# --- the arenas: (bed, three things heard now and then) ----------------------------------------
def treino():
    """BIT's street: a mild morning, a few sparrows on the wires."""
    bed = breeze(0.03)
    scatter(bed, lambda: bird(0), 5, (0.20, 0.5))
    scatter(bed, lambda: bird(1), 2, (0.15, 0.35))
    ring = after((0, bell(1320, 0.5, 7) * 0.8), (0, bell(1320, 1.2, 5)))
    return bed, [after((0, bird(1)), (0.0, bird(0) * 0.7)), bird(2), far(ring, 2600, 0.25)]


def recife():
    """GANCHO's galleon: slow water along the hull and timber leaning now and then."""
    bed = breeze(0.02)
    for k in range(3):
        put(bed, wave_(rng.uniform(6.0, 7.4), 620), k * TURN / 3 + rng.uniform(0, 1.0), 0.34, rng.uniform(-0.5, 0.5))
    scatter(bed, plop, 9, (0.3, 0.8))
    scatter(bed, creak, 2, (0.5, 0.8))
    return bed, [gull(3), far(after((0, bell(690, 1.0, 2.6)), (0, bell(690, 2.4, 2.0))), 2400, 0.3), creak(1.7, 16, 40)]


def farol():
    """SALVO's outpost: the sea at the foot of the cliff."""
    bed = breeze(0.04)
    for k in range(3):
        put(bed, wave_(rng.uniform(6.4, 7.6), 720), k * TURN / 3 + rng.uniform(0, 1.2), 0.42, rng.uniform(-0.6, 0.6))
    scatter(bed, lambda: gull(2), 1, (0.12, 0.2))
    return bed, [horn(), far(after((0, bell(560, 0.9, 3.0)), (0, bell(560, 1.4, 2.6) * 0.6), (0, bell(560, 2.0, 2.4) * 0.8)), 2000, 0.4), gull(2)]


def mina():
    """BIGORNA's forge: thick metal turning over, drops from the roof of the cave."""
    bed = np.vstack([air(110, 260), air(110, 260)]) * drift(4, 0.3, 1.0) * 0.03
    scatter(bed, lambda: lowpass(bubble(rng.uniform(170, 340), rng.uniform(0.16, 0.30)), 700), 16, (0.3, 0.8))
    scatter(bed, lambda: cave(drop(rng.uniform(760, 1150))), 5, (0.25, 0.6))
    blow = lambda: iron(440, 1.0)
    return bed, [cave(after((0, blow()), (0, blow() * 0.8), (0, blow() * 0.6)))[:int(SR * 5.5)], cave(after((0, drop(900)), (0.35, drop(1050) * 0.7), (0.6, drop(820) * 0.8))), breath(4.4, 200, 480)]


def laboratorio():
    """BATIDA's lab: the serum bubbling in its pipe, a crystal that rings by itself."""
    bed = breeze(0.012)
    scatter(bed, lambda: after(*[(rng.uniform(0.02, 0.10), bubble(rng.uniform(420, 900), 0.08) * rng.uniform(0.4, 1.0)) for _ in range(5)]), 6, (0.3, 0.7))
    scatter(bed, lambda: glass([rng.choice([79, 84, 86])], 2.4), 4, (0.12, 0.28))
    return bed, [glass([79, 84, 88]), after(*[(rng.uniform(0.02, 0.09), bubble(rng.uniform(380, 1000), 0.08) * rng.uniform(0.4, 1.0)) for _ in range(11)]), far(after((0, beep(880)), (0.10, beep(1175))), 2200, 0.3)]


def oficina():
    """ROSCA's workshop: the great clock, and nothing in a hurry."""
    bed = np.zeros((2, N))
    for k in range(24):
        put(bed, room(tick(560 if k % 2 else 700), 0.6, 0.3, 2000), k * 1.0, 0.55, -0.25 if k % 2 else 0.25)
    cuckoo = lambda f: np.sin(glide(0.30, f, f * 0.985)) * swell(0.30, 0.15)
    wind = after(*[(0.10, tick(420 + 24 * (k % 3)) * 0.8) for k in range(8)])
    return bed, [far(after((0, bell(392, 1.6, 1.8)), (0, bell(330, 3.0, 1.4))), 2000, 0.35), far(after((0, cuckoo(784)), (0.06, cuckoo(622)), (0.5, cuckoo(784)), (0.06, cuckoo(622))), 2000, 0.3), far(wind, 1600, 0.25)]


def tempestade():
    """FAISCA's roof: rain one can count, and the storm a long way off."""
    rain = air(260, 900) * drift(5, 0.35, 1.0) * 0.022
    bed = np.vstack([rain, np.roll(rain, 5000)])
    for when in rng.random(int(9 * TURN)) * TURN:
        put(bed, lowpass(drop(rng.uniform(700, 1500), 0.05), 1900), when, rng.uniform(0.02, 0.16), rng.uniform(-0.9, 0.9))
    for k in range(2):
        put(bed, thunder(rng.uniform(4.5, 6.0)), 3.0 + k * 12.0 + rng.uniform(0, 3.0), 0.5, rng.uniform(-0.6, 0.6))
    return bed, [thunder(5.6) * 1.2, thunder(4.6), breath(4.6, 200, 480)]


def estufa():
    """BROTO's palm house: the round pond, a bird under the glass."""
    pond = trickle(7)
    bed = breeze(0.012) + np.vstack([pond, np.roll(pond, 9000) * 0.7]) * 0.16
    scatter(bed, lambda: drop(rng.uniform(700, 1200)), 7, (0.2, 0.5))
    scatter(bed, lambda: bird(1), 3, (0.15, 0.4))
    return bed, [big_bird(), frog(), far(after((0, drop(820)), (0.30, drop(1000) * 0.8), (0.42, drop(900) * 0.6)), 2200, 0.3)]


def posto_05():
    """MAGNUS's yard: the great magnet asleep, iron that settles."""
    pull = sum(level * np.sin(2 * np.pi * round(f * TURN) * T) for f, level in ((100, 1.0), (200, 0.5), (300, 0.3), (400, 0.14)))
    bed = np.vstack([pull, np.roll(pull, 640)]) * (0.35 + 0.65 * (0.5 - 0.5 * np.cos(2 * np.pi * 3 * T))) * 0.05 + breeze(0.02)
    scatter(bed, lambda: iron(rng.uniform(260, 420), 1.4), 4, (0.12, 0.3))
    swelling = sum(level * np.sin(2 * np.pi * f * t_of(3.6)) for f, level in ((150, 1.0), (300, 0.6), (450, 0.3))) * swell(3.6, 0.5) ** 2
    return bed, [iron(280, 2.2), after((0, iron(420, 0.5) * 0.7), (0, iron(360, 1.8))), far(swelling, 900, 0.3)]


def observatorio():
    """ORBITA's moon: silence, and a star now and then."""
    bed = np.vstack([air(120, 300), air(120, 300)]) * drift(4, 0.2, 1.0) * 0.02
    scatter(bed, lambda: glass([rng.choice([81, 84, 88, 91])], 2.8), 6, (0.10, 0.32))
    return bed, [glass([81, 88, 93], 3.0), far(after((0, beep(940, 0.12)), (0.12, beep(940, 0.12)), (0.12, beep(1250, 0.2))), 2200, 0.35), breath(4.0, 260, 700)]


def santuario():
    """ECLIPSE's shrine: the gate breathing."""
    bed = breeze(0.015)
    for k in range(3):
        put(bed, breath(6.4, 200, 440), k * TURN / 3 + rng.uniform(0, 1.0), 0.30, -0.5 + 0.5 * k)
    scatter(bed, drum, 3, (0.10, 0.22))
    return bed, [bell(261, 4.6, 0.9), after((0, drum(210, 0.7)), (0, drum(196, 1.0) * 0.6)), breath(5.4, 240, 620)]


def coroa():
    """HELIO's temple: a warm air on the hill and water in the mirrors."""
    pools = trickle(4, 600, 1500)
    bed = breeze(0.035) + np.vstack([pools * 0.7, np.roll(pools, 13000)]) * 0.12
    scatter(bed, lambda: bird(1), 3, (0.12, 0.3))
    return bed, [glass([72, 76, 79, 84], 2.6), bell(330, 3.8, 1.2), after((0, bird(1)), (0.1, bird(2) * 0.7))]


def anomalia():
    """Season two, over any of them: the anomaly turning over in its sleep."""
    slow = lambda turns, phase: (0.5 - 0.5 * np.cos(2 * np.pi * (turns * T + phase))) ** 2
    low = sum(level * np.sin(2 * np.pi * round(f * TURN) * T) for f, level in ((98, 1.0), (98.5, 0.9), (196, 0.4), (294.5, 0.22)))
    bed = np.vstack([low * slow(2, 0.0), np.roll(low, 900) * slow(2, 0.25)]) * 0.05
    for k in range(2):
        put(bed, breath(7.0, 180, 420), 2.0 + k * 12.0, 0.25, 0.5 - k)
    return bed, []


ARENAS = [treino, oficina, farol, mina, laboratorio, estufa, recife, observatorio, tempestade, posto_05, coroa, santuario, anomalia]


# --- writing them -------------------------------------------------------------------------
def write(name, x, looped):
    if x.ndim == 1:
        d = int(SR * 0.011)
        side = np.concatenate([np.zeros(d), lowpass(x, 2500)])[:len(x)]
        x = np.vstack([x + 0.2 * side, x - 0.14 * side])
    moment, average = heard(x)
    gain = min(PEAK - moment, BED - average) if looped else PEAK - moment
    # What only headphones can play is held back too: no more than 12 dB over the rest.
    x = x * 10 ** (gain / 20)
    x *= min(1.0, 10 ** (-14 / 20) / max(np.sqrt((x ** 2).mean(1)).max(), 1e-9), 10 ** (-4 / 20) / max(np.abs(x).max(), 1e-9))
    path = os.path.join(OUT, name + ".ogg")
    with tempfile.TemporaryDirectory() as folder:
        raw = os.path.join(folder, "x.wav")
        with wave.open(raw, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((x.T * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", raw, "-c:a", "libvorbis", "-q:a", "2.0", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", path], check=True)
    moment, average = heard(x)
    print(f"{name}: {x.shape[1] / SR:.1f}s momento {moment:.1f} media {average:.1f} LUFS, pico {20 * np.log10(np.abs(x).max()):.1f} dBFS, {os.path.getsize(path) // 1024} KB")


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
        write(name, bed, True)
        for k, spot in enumerate(spots):
            spot = highpass(fx.close(spot, 0.2), 60)
            n = int(SR * 0.008)
            spot[:n] *= np.linspace(0, 1, n)
            write(f"{name}_{k}", spot, False)


if __name__ == "__main__":
    main(sys.argv[1:])
