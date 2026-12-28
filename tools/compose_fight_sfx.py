"""Os sons da LUTA 1 contra 1, feitos de raiz: socos, cortes, guarda, investida, barreira, K.O. e a bancada do estádio.

    python3 tools/compose_fight_sfx.py            -> audio/sfx/fight/*.wav (mono, 44,1 kHz, 16 bits)
    python3 tools/compose_fight_sfx.py plantas    -> só os sons do BROTO: madeira, raízes, folhas e flores
    python3 tools/compose_fight_sfx.py ninja      -> só os do FAÍSCA: aço, kunais, desaparecer e fumo
    python3 tools/compose_fight_sfx.py laminas    -> só o choque das lâminas e o rival que rebenta
    python3 tools/compose_fight_sfx.py navio      -> só a salva dos canhões do navio

Cada pancada tem três camadas: o estalo (ruído curto e agudo), o corpo (um seno que cai de tom) e o metal (parciais que não são
harmónicas umas das outras: são robôs)."""
import sys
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


def wood(t, base, decay, seed=0):
    """Uma pancada em madeira: os modos de uma viga (abafados, os agudos morrem primeiro) e o estalo da casca."""
    out = np.zeros_like(t)
    for k, r in enumerate((1.0, 2.36, 3.97, 5.60, 7.9)):
        out += np.sin(2 * np.pi * base * r * (1 + 0.012 * seed) * t + 0.7 * k) * np.exp(-t * decay * (1 + 0.8 * k)) / (1 + 0.8 * k)
    return out + band(noise(len(t)), 1400, 7000) * np.exp(-t * 150) * 0.7


def later(x, seconds, total):
    out = np.zeros(int(RATE * total))
    at = int(RATE * seconds)
    n = min(len(x), len(out) - at)
    out[at: at + n] += x[:n]
    return out


def creak(seconds, a, b, base):
    """Madeira a torcer: prende e solta, cada vez mais depressa, e cada soltar faz tocar a madeira."""
    out = np.zeros(int(RATE * seconds))
    at = 0.0
    while at < seconds - 0.01:
        k = at / seconds
        tt = t_of(0.05)
        out += later(wood(tt, base * (1 + 0.5 * k), 70) * rng.uniform(0.5, 1.0) * (0.4 + k), at, seconds)
        at += 1.0 / (a + (b - a) * k) * rng.uniform(0.75, 1.3)
    return out


def rustle(seconds, low=2600, high=11000, grains=46, peak=0.35):
    """Folhas: muitos raspões pequenos, a subir e a descer."""
    n = int(RATE * seconds)
    out = np.zeros(n)
    for _ in range(grains):
        at = rng.beta(2.0, 2.6) * seconds * 0.92
        tt = t_of(rng.uniform(0.012, 0.05))
        out += later(band(noise(len(tt)), low * rng.uniform(0.7, 1.3), high) * np.sin(np.pi * tt / tt[-1]) * rng.uniform(0.3, 1.0), at, seconds)[:n]
    x = np.linspace(0, 1, n)
    return out * np.interp(x, [0, peak, 1], [0.2, 1, 0])


def plants():
    for k in range(3):
        t = t_of(0.34)
        save("madeira_%d" % k, room(crush(wood(t, 236 + 34 * k, 24, k) + sweep(t, 210, 80, 40) * np.exp(-t * 26) * 0.9 + band(noise(len(t)), 500, 3400) * np.exp(-t * 60) * 0.5, 1.5), 0.14, 0.12), 0.88)
        t = t_of(0.42)
        dirt = band(noise(len(t)), 700, 3600) * np.exp(-t * 13) * np.minimum(t * 60, 1) * 0.55
        low = band(noise(len(t)), 45, 230) * np.exp(-t * 8) * 1.5
        snaps = sum(later(wood(t_of(0.10), rng.uniform(260, 520), 46) * rng.uniform(0.4, 0.9), rng.uniform(0.0, 0.12), 0.42) for _ in range(5))
        save("raiz_%d" % k, room(crush(dirt + low + snaps * 0.8, 1.4), 0.16, 0.12), 0.84)
        t = t_of(0.12)
        save("folha_%d" % k, crush(band(noise(len(t)), 3600 + 500 * k, 13000) * np.exp(-t * 62) + sweep(t, 420, 170, 60) * np.exp(-t * 50) * 0.7, 1.3), 0.72)
    for k in range(2):
        t = t_of(0.62)
        crack = band(noise(len(t)), 900, 8000) * np.exp(-t * 34)
        save("madeira_forte_%d" % k, room(crush(wood(t, 128 + 22 * k, 11, k) * 1.2 + sweep(t, 190, 38, 18) * np.exp(-t * 9) * 1.4 + crack * 0.8 + later(wood(t_of(0.2), 330, 30), 0.045, 0.62) * 0.5, 1.7), 0.24, 0.16), 0.96)
        total = 0.72
        t = t_of(total)
        thud = later(sweep(t_of(0.5), 150, 34, 14) * np.exp(-t_of(0.5) * 8) * 1.5 + wood(t_of(0.5), 104 + 16 * k, 10) * 1.2, 0.10, total)
        save("tronco_%d" % k, room(crush(later(creak(0.16, 46, 130, 210), 0, total) * 0.6 + thud + band(noise(len(t)), 50, 260) * np.exp(-t * 6) * 0.9 + later(rustle(0.4), 0.12, total) * 0.35, 1.5), 0.24, 0.15), 0.94)
        save("folhas_%d" % k, rustle(0.44, 2600 + 300 * k) + whoosh(0.44, 700, 5200, 0.7)[: int(RATE * 0.44)] * 0.35, 0.72)
        total = 0.34
        t = t_of(total)
        lash = whoosh(0.13, 900, 6500, 1.6)
        snap = band(noise(int(RATE * 0.10)), 1800, 12000) * np.exp(-t_of(0.10) * 95) * 1.6 + sweep(t_of(0.10), 900, 240, 60) * np.exp(-t_of(0.10) * 60)
        save("chicote_%d" % k, room(crush(later(lash, 0, total) * 0.5 + later(snap, 0.085, total), 1.4), 0.12, 0.10), 0.80)
        save("folha_forte_%d" % k, room(crush(band(noise(int(RATE * 0.3)), 900, 9000) * np.exp(-t_of(0.3) * 20) + sweep(t_of(0.3), 300, 80, 24) * np.exp(-t_of(0.3) * 16) * 0.9, 1.4), 0.2, 0.14), 0.86)
    total = 1.35
    t = t_of(total)
    grow = band(noise(len(t)), 40, 240) * np.minimum(t * 9, 1) * np.exp(-np.maximum(t - 0.2, 0) * 3.4) * 1.5
    bell = sum(later(np.sin(2 * np.pi * f * t_of(0.8)) * np.exp(-t_of(0.8) * 6), 0.24 + 0.045 * k, total) for k, f in enumerate((784, 988, 1175, 1568, 1976))) * 0.16
    save("arvore", room(crush(later(creak(0.30, 34, 150, 170), 0, total) * 0.8 + grow + later(wood(t_of(0.6), 92, 8) * 1.4 + sweep(t_of(0.6), 140, 30, 10) * np.exp(-t_of(0.6) * 6) * 1.3, 0.16, total) + later(rustle(0.8, 2400), 0.18, total) * 0.7 + bell, 1.4), 0.4, 0.2), 0.96)
    total = 0.62
    t = t_of(total)
    puff = band(noise(len(t)), 500, 5000) * np.minimum(t * 40, 1) * np.exp(-t * 11)
    bell = sum(np.sin(2 * np.pi * 523 * r * t) * np.exp(-t * (6 + 2 * k)) / (1 + k) for k, r in enumerate((1.0, 1.5, 2.0, 3.0))) * 0.4
    save("flor_abre", room(crush(puff * 0.9 + sweep(t, 260, 760, 14) * np.exp(-t * 12) * 0.8 + bell, 1.2), 0.3, 0.2), 0.82)
    save("botao", rustle(0.26, 900, 5200, 22, 0.3) + later(sweep(t_of(0.16), 240, 110, 26) * np.exp(-t_of(0.16) * 20), 0.05, 0.26) * 0.8, 0.70)
    total = 0.62
    t = t_of(total)
    save("surfa", room(crush(band(noise(len(t)), 60, 420) * np.sin(np.pi * np.minimum(t / total, 1)) * 1.3 + creak(total, 60, 60, 240)[: len(t)] * 0.28 + band(noise(len(t)), 900, 3800) * np.sin(np.pi * t / total) * 0.4, 1.2), 0.16, 0.1), 0.78)
    total = 0.60
    hollow = lambda at, much: later(wood(t_of(0.26), 172, 22) + sweep(t_of(0.26), 150, 70, 30) * np.exp(-t_of(0.26) * 22), at, total) * much
    save("tora", room(crush(hollow(0.0, 0.7) + hollow(0.17, 1.0) + hollow(0.30, 0.45) + hollow(0.38, 0.22), 1.3), 0.18, 0.14), 0.86)
    print("plantas feitas")


def ninja():
    """O FAÍSCA: aço fino e depressa, kunais que assobiam e se cravam, e o ar a fechar-se onde ele estava."""
    for k in range(3):
        t = t_of(0.24)
        rip = band(noise(len(t)), 4200, 15000) * np.exp(-t * 70)
        sing = metal(t, 2650 + 260 * k, 20, (1.0, 1.47, 2.11)) * 0.34
        save("talho_%d" % k, room(crush(rip + sweep(t, 420, 130, 60) * np.exp(-t * 40) * 0.8 + sing, 1.5), 0.12, 0.10), 0.84)
    for k in range(2):
        t = t_of(0.60)
        rip = band(noise(len(t)), 2600, 14000) * np.exp(-t * 26)
        sing = metal(t, 1650 + 220 * k, 6.5, (1.0, 1.50, 2.02, 2.74)) * 0.42
        save("talho_forte_%d" % k, room(crush(rip * 1.1 + sweep(t, 300, 55, 26) * np.exp(-t * 14) * 1.2 + sing, 1.6), 0.26, 0.18), 0.94)
        t = t_of(0.26)
        air = whoosh(0.15, 2300 + 500 * k, 11000, 1.3)
        flick = metal(t, 3300 + 420 * k, 24, (1.0, 1.52)) * np.minimum(t * 200, 1) * 0.30
        save("kunai_%d" % k, later(air, 0.0, 0.26)[: len(t)] + flick, 0.66)
        t = t_of(0.28)
        thunk = sweep(t, 480 + 70 * k, 130, 60) * np.exp(-t * 34) * 1.1 + band(noise(len(t)), 1200, 6500) * np.exp(-t * 110)
        buzz = metal(t, 720 + 80 * k, 18, (1.0, 1.7, 2.9)) * (1 + 0.6 * np.sin(2 * np.pi * 46 * t)) * 0.32
        save("crava_%d" % k, room(crush(thunk + buzz, 1.4), 0.10, 0.08), 0.82)
        # desaparecer: o ar é puxado e estala
        total = 0.30
        t = t_of(total)
        suck = band(noise(len(t)), 700, 6500) * np.interp(t, [0, 0.075, 0.09, total], [0.05, 1.0, 0.0, 0.0]) ** 1.6
        pop = later(sweep(t_of(0.16), 760 + 120 * k, 120, 46) * np.exp(-t_of(0.16) * 34) + band(noise(int(RATE * 0.16)), 2500, 12000) * np.exp(-t_of(0.16) * 80) * 0.7, 0.085, total)
        zap = later(band(noise(int(RATE * 0.12)) * (rng.random(int(RATE * 0.12)) > 0.93), 1800, 9000) * np.exp(-t_of(0.12) * 24) * 2.2, 0.095, total)
        save("some_%d" % k, crush(suck * 0.7 + pop + zap, 1.4), 0.80)
        t = t_of(0.44)
        clang = metal(t, 1240 + 190 * k, 10, (1.0, 1.41, 2.24, 3.17, 4.35)) + band(noise(len(t)), 3000, 13000) * np.exp(-t * 60) * 0.8
        save("aco_%d" % k, room(crush(clang + sweep(t, 260, 120, 50) * np.exp(-t * 34) * 0.6, 1.3), 0.18, 0.14), 0.78)
    t = t_of(0.62)
    puff = band(noise(len(t)), 90, 1500) * np.minimum(t * 70, 1) * np.exp(-t * 9.5) * 1.3
    save("fumo", room(crush(puff + sweep(t, 190, 60, 24) * np.exp(-t * 18) + band(noise(len(t)), 2500, 8000) * np.exp(-t * 26) * 0.35, 1.4), 0.2, 0.14), 0.84)
    total = 0.50
    t = t_of(total)
    slide = band(noise(len(t)), 3200, 9500) * np.interp(t, [0, 0.05, 0.26, 0.28, total], [0, 0.6, 1.0, 0.0, 0.0]) * 0.5
    click = later(metal(t_of(0.2), 1500, 30, (1.0, 1.62, 2.4)) + sweep(t_of(0.2), 620, 200, 60) * np.exp(-t_of(0.2) * 50), 0.28, total)
    save("embainha", room(crush(slide + click * 1.2, 1.2), 0.16, 0.12), 0.76)
    print("ninja feito")


def blades():
    """O choque de uma lâmina: um estalo seco mesmo no instante em que toca (nada antes), com corpo por baixo; e o rebentar do K.O."""
    def whack(seconds, low, end, body, bright, ring):
        t = t_of(seconds)
        click = np.zeros(len(t))
        click[:26] = np.linspace(1, 0, 26) * np.array([1, -1] * 13)
        crack = band(noise(len(t)), 1500, 9000 * bright) * np.exp(-t * 95)
        slap = band(noise(len(t)), 380, 2600) * np.exp(-t * 48)
        thump = sweep(t, low, end, 46) * np.exp(-t * body)
        sing = metal(t, ring, 17, (1.0, 1.51, 2.27, 3.08)) * 0.20
        return crush(click * 0.9 + crack * 1.0 + slap * 1.0 + thump * 1.5 + sing, 2.1)
    for k in range(3):
        save("zas_%d" % k, room(whack(0.20, 430 + 45 * k, 92, 30, 1.0 + 0.08 * k, 2500 + 330 * k), 0.10, 0.08), 0.92)
    for k in range(2):
        save("zas_forte_%d" % k, room(whack(0.46, 330 + 40 * k, 44, 11, 0.9, 1500 + 260 * k), 0.24, 0.17), 0.97)
    total = 0.95
    t = t_of(total)
    puff = np.zeros(len(t))
    puff[:40] = np.linspace(1, 0, 40)
    burst = band(noise(len(t)), 700, 13000) * np.exp(-t * 60) * 1.7
    boom = sweep(t, 520, 38, 30) * np.exp(-t * 8.5) * 1.7
    air = band(noise(len(t)), 900, 5200) * np.minimum(t * 120, 1) * np.exp(-t * 11) * 0.5
    bits = np.zeros(len(t))
    for _ in range(22):                 # as peças a saltar
        at = rng.uniform(0.07, 0.75)
        s = later(metal(t_of(0.12), rng.uniform(900, 3800), 44, (1.0, 1.6, 2.7)) * rng.uniform(0.10, 0.30) * (1.0 - at), at, total)
        bits += s[: len(bits)]
    save("estoira", room(crush(puff * 1.4 + burst + boom + air + bits, 1.7), 0.35, 0.22), 0.98)
    print("laminas feitas")


def ship():
    """A salva dos dez canhões, de ponta a ponta, com os atrasos de fight_ship.gd, e o eco a perder-se no mar."""
    total = 3.4
    out = np.zeros(int(RATE * total))
    for i in range(10):
        t = t_of(0.95)
        f = rng.uniform(0.88, 1.14)
        shot = sweep(t, 150 * f, 31 * f, 13) * np.exp(-t * 6.0) * 1.5 + band(noise(len(t)), 300, 5200) * np.exp(-t * 34) * 1.1 + band(noise(len(t)), 45, 420) * np.exp(-t * 6.5) * 1.3
        out += later(crush(shot, 1.3), (i % 5) * 0.11 + (0.055 if i >= 5 else 0.0) + rng.uniform(0, 0.012), total)[: len(out)] * rng.uniform(0.55, 0.95)
    far = later(band(out, 40, 700), 0.62, total)[: len(out)] * 0.34 + later(band(out, 40, 420), 1.15, total)[: len(out)] * 0.20
    save("salva_navio", room(crush(out * 0.8 + far, 1.2), 0.7, 0.22), 0.96)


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
    only = sys.argv[1:]
    if not only:
        main()
    if not only or "plantas" in only:
        rng = np.random.default_rng(303)
        plants()
    if not only or "ninja" in only:
        rng = np.random.default_rng(707)
        ninja()
    if not only or "laminas" in only:
        rng = np.random.default_rng(911)
        blades()
    if not only or "navio" in only:
        rng = np.random.default_rng(1717)
        ship()
