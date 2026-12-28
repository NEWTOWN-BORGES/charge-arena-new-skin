"""A oficina de som: ler gravações, cortar, equalizar, apertar, dar sala e pôr tudo ao mesmo volume. Só numpy (e o ffmpeg para ler).

Tudo a 44 100 Hz, em vírgula flutuante. Mono é um vetor; estéreo é (n, 2). Usada por tools/compose_fight_real.py.
"""
from __future__ import annotations

import os
import subprocess
import wave

import numpy as np

SR = 44100
_CACHE: dict = {}


def db(x: float) -> float:
    return 10.0 ** (x / 20.0)


def ler(path: str, canais: int = 1, segundos: float = 0.0) -> np.ndarray:
    chave = (path, canais, segundos)
    if chave not in _CACHE:
        corta = ["-t", str(segundos)] if segundos > 0 else []
        bruto = subprocess.run(["ffmpeg", "-v", "error", "-nostdin", "-i", path, "-ac", str(canais), "-ar", str(SR), *corta, "-f", "f32le", "-"], capture_output=True, check=True).stdout
        x = np.frombuffer(bruto, dtype=np.float32).astype(np.float64)
        if canais == 2:
            x = x.reshape(-1, 2)
        _CACHE[chave] = x - x.mean(0)
    return _CACHE[chave].copy()


def grava(path: str, x: np.ndarray, seed: int = 1) -> None:
    x = np.asarray(x)
    canais = 1 if x.ndim == 1 else x.shape[1]
    r = np.random.default_rng(seed)
    ruido = (r.random(x.shape) - r.random(x.shape)) / 32768.0
    dados = np.clip((x + ruido) * 32767.0, -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(canais)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(dados.tobytes())


# ---------------------------------------------------------------- por canais
def _cada(fn):
    def dentro(x, *a, **k):
        x = np.asarray(x, dtype=np.float64)
        if x.ndim == 2:
            return np.stack([fn(x[:, c], *a, **k) for c in range(x.shape[1])], 1)
        return fn(x, *a, **k)
    return dentro


def _bloco(n: int) -> int:
    return 1 << int(np.ceil(np.log2(max(n, 2))))


def liga(x: np.ndarray, h: np.ndarray) -> np.ndarray:
    """Convolução pela transformada de Fourier."""
    n = len(x) + len(h) - 1
    b = _bloco(n)
    return np.fft.irfft(np.fft.rfft(x, b) * np.fft.rfft(h, b), b)[:n]


# ---------------------------------------------------------------- equalizador (fase mínima: não toca antes de tempo)
def _curva(f: np.ndarray, faixas) -> np.ndarray:
    f = np.maximum(f, 1.0)
    g = np.zeros_like(f)
    for faixa in faixas:
        tipo = faixa[0]
        if tipo == "hp":
            _, fc, ordem = faixa
            g += -10.0 * np.log10(1.0 + (fc / f) ** (2 * ordem))
        elif tipo == "lp":
            _, fc, ordem = faixa
            g += -10.0 * np.log10(1.0 + (f / fc) ** (2 * ordem))
        elif tipo == "bell":
            _, fc, ganho, q = faixa
            g += ganho / (1.0 + ((f / fc - fc / f) * q) ** 2)
        elif tipo == "ls":
            _, fc, ganho = faixa
            g += ganho / (1.0 + (f / fc) ** 2)
        elif tipo == "hs":
            _, fc, ganho = faixa
            g += ganho / (1.0 + (fc / f) ** 2)
    return np.maximum(g, -110.0)


@_cada
def eq(x, *faixas):
    b = _bloco(len(x) + 8192)
    f = np.fft.rfftfreq(b, 1 / SR)
    lnm = _curva(f, faixas) * (np.log(10) / 20.0)
    c = np.fft.irfft(lnm, b)
    c[1:b // 2] *= 2.0
    c[b // 2 + 1:] = 0.0
    return np.fft.irfft(np.fft.rfft(x, b) * np.exp(np.fft.rfft(c, b)), b)[:len(x)]


# ---------------------------------------------------------------- cortar e dar forma
def forca(x, ms=4.0):
    """O volume a cada instante (média do módulo numa janela)."""
    m = np.abs(x) if x.ndim == 1 else np.abs(x).max(1)
    w = max(1, int(ms * SR / 1000))
    return liga(m, np.ones(w) / w)[w // 2:w // 2 + len(m)]


def ataque(x, limiar=0.22, antes=2.0):
    """Começa mesmo no golpe: tira o silêncio e o ar que vem antes."""
    e = forca(x, 2.0)
    em = int(np.argmax(e > limiar * e.max()))
    return x[max(0, em - int(antes * SR / 1000)):]


def separa(x, limiar=0.16, junta=0.22):
    """Uma gravação com muitas pancadas, partida em pancadas soltas: da mais forte para a mais fraca."""
    e = forca(x, 3.0)
    m, quieto, ultimo, inicios = e.max(), True, -SR, []
    for i in range(0, len(e), 64):
        if e[i] > limiar * m and quieto and i - ultimo > junta * SR:
            inicios.append(i)
            ultimo, quieto = i, False
        elif e[i] < limiar * m * 0.45:
            quieto = True
    partes = [x[max(0, a - int(0.004 * SR)):b - int(0.012 * SR)] for a, b in zip(inicios, inicios[1:] + [len(x)])]
    return sorted(partes, key=lambda z: -np.abs(z).max())


def fim(x, segundos, forma=2.0):
    """Encurta, a desaparecer sem estalo."""
    n = min(len(x), max(8, int(segundos * SR)))
    k = np.linspace(0.0, 1.0, n)
    g = (1.0 - k ** forma)
    y = x[:n] * (g if x.ndim == 1 else g[:, None])
    return y


def parte(x, a, b):
    return x[int(a * SR):int(b * SR)]


def entra(x, ms, forma=1.0):
    n = min(len(x), max(2, int(ms * SR / 1000)))
    g = np.ones(len(x))
    g[:n] = np.linspace(0, 1, n) ** forma
    return x * (g if x.ndim == 1 else g[:, None])


def contorno(x, pontos):
    """Multiplica por uma linha de volume: [(segundo, valor), …]."""
    t = np.arange(len(x)) / SR
    g = np.interp(t, [p[0] for p in pontos], [p[1] for p in pontos])
    return x * (g if x.ndim == 1 else g[:, None])


def inverte(x):
    return x[::-1].copy()


@_cada
def tom(x, meios):
    """Sobe ou desce em meios-tons, como quem muda a velocidade da fita."""
    razao = 2.0 ** (meios / 12.0)
    if razao > 1.0:
        x = eq(x, ("lp", min(20000.0, 19500.0 / razao), 6))
    n = int(len(x) / razao)
    p = np.arange(n) * razao
    i = np.clip(p.astype(int), 1, len(x) - 3)
    t = p - i
    a, b, c, d = x[i - 1], x[i], x[i + 1], x[i + 2]
    return b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)))


def estica(x, fator, janela=0.045, seed=3):
    """Mais comprido sem mudar o tom, por grãos sobrepostos."""
    w = int(janela * SR)
    salto = w // 2
    n = int(len(x) * fator)
    y = np.zeros(n + w)
    g = np.hanning(w)
    r = np.random.default_rng(seed)
    for k in range(0, n, salto):
        de = int(np.clip(k / fator + r.integers(-w // 4, w // 4), 0, max(0, len(x) - w)))
        z = x[de:de + w]
        y[k:k + len(z)] += z * g[:len(z)]
    return y[:n]


# ---------------------------------------------------------------- apertar
@_cada
def aperta(x, puxa):
    """Saturação macia (com o dobro das amostras): dá corpo e harmónicos, que os altifalantes pequenos conseguem mostrar."""
    n = len(x)
    b = _bloco(n)
    X = np.fft.rfft(x, b)
    Y = np.zeros(b + 1, dtype=complex)
    Y[:len(X)] = X * 2.0
    up = np.fft.irfft(Y, 2 * b)
    up = np.tanh(up * puxa) / np.tanh(puxa)
    Z = np.fft.rfft(up)[:len(X)] * 0.5
    return np.fft.irfft(Z, b)[:n]


def _lisa(e, ms):
    n = max(2, int(ms * 5 * SR / 1000))
    h = np.exp(-np.arange(n) / (ms * SR / 1000))
    return liga(e, h / h.sum())[:len(e)]


def realca(x, golpe=4.0, cauda=0.0):
    """Mais (ou menos) ataque e cauda, em dB."""
    m = np.abs(x) if x.ndim == 1 else np.abs(x).max(1)
    rapida, lenta = _lisa(m, 1.2) + 1e-6, _lisa(m, 28.0) + 1e-6
    d = np.clip(20 * np.log10(rapida / lenta), -12, 12) / 12.0
    g = 10 ** ((np.maximum(d, 0) * golpe + np.maximum(-d, 0) * cauda) / 20.0)
    g = _lisa(g, 0.6)
    return x * (g if x.ndim == 1 else g[:, None])


def comprime(x, limiar=-18.0, razao=3.0, ataque_ms=4.0, solta_ms=70.0):
    m = np.abs(x) if x.ndim == 1 else np.abs(x).max(1)
    e = np.maximum(_lisa(m, ataque_ms), _lisa(m, solta_ms) * 0.9) + 1e-6
    acima = np.maximum(20 * np.log10(e) - limiar, 0.0)
    g = 10 ** (-acima * (1 - 1 / razao) / 20.0)
    return x * (g if x.ndim == 1 else g[:, None])


def limita(x, teto=-1.0):
    """O travão no fim da cadeia: nenhum pico passa do teto, e olha 2 ms para a frente."""
    m = np.abs(x) if x.ndim == 1 else np.abs(x).max(1)
    g = np.minimum(1.0, db(teto) / np.maximum(m, 1e-9))
    w = int(0.002 * SR)
    cheio = np.concatenate([np.ones(w), g, np.ones(w)])
    menor = np.lib.stride_tricks.sliding_window_view(cheio, 2 * w + 1).min(1)
    solta = -_solta(-menor, 45.0)
    k = np.hanning(w + 2)[1:-1]
    g2 = np.convolve(np.concatenate([np.full(w, solta[0]), solta, np.full(w, solta[-1])]), k / k.sum(), "same")[w:-w]
    g2 = np.minimum(g2, menor + 0.02)
    y = x * (g2 if x.ndim == 1 else g2[:, None])
    return np.clip(y, -db(teto), db(teto))


def _solta(neg, ms):
    """Agarra logo e larga devagar (o máximo com queda), aos blocos de 16 amostras."""
    b = 16
    n = len(neg)
    m = int(np.ceil(n / b))
    cheio = np.concatenate([neg, np.full(m * b - n, neg[-1])]).reshape(m, b).max(1)
    queda = np.exp(-b / (ms * SR / 1000))
    y = np.empty(m)
    a = cheio[0]
    for k in range(m):
        a = max(cheio[k], -1.0 + (a + 1.0) * queda)
        y[k] = a
    return np.maximum(np.interp(np.arange(n), np.arange(m) * b + b / 2, y), neg)


# ---------------------------------------------------------------- volume
def _ouvido(x):
    return eq(x, ("hp", 110, 1), ("hs", 1700, 4.0))


def sonoridade(x, janela=0.1):
    """O volume como o ouvido o sente, no décimo de segundo mais forte."""
    y = _ouvido(x)
    p = y ** 2 if y.ndim == 1 else (y ** 2).sum(1) / 2.0
    w = max(1, int(janela * SR))
    if len(p) <= w:
        m = p.sum() / w
    else:
        c = np.concatenate([[0.0], np.cumsum(p)])
        m = ((c[w:] - c[:-w]) / w).max()
    return 10 * np.log10(m + 1e-12)


def nivela(x, alvo=-18.0, janela=0.1):
    return x * db(alvo - sonoridade(x, janela))


def acaba(x, alvo, teto=-1.0, janela=0.1):
    """Volume certo, picos travados, pontas a zero. Repete, porque o travão tira volume."""
    y = nivela(x, alvo, janela)
    for _ in range(3):
        z = limita(y, teto)
        falta = alvo - sonoridade(z, janela)
        if falta < 0.25:
            break
        y = y * db(min(falta, 3.0))
    z = limita(y, teto)
    n = min(len(z) // 4, int(0.012 * SR))
    g = np.ones(len(z))
    g[-n:] = np.linspace(1, 0, n) ** 1.5
    g[:24] = np.linspace(0, 1, 24)
    return z * (g if z.ndim == 1 else g[:, None])


# ---------------------------------------------------------------- juntar
def mistura(*camadas):
    """Cada camada é (som, atraso em ms, dB). Os sons gravados já vêm nivelados por `n`."""
    estereo = any(np.asarray(c[0]).ndim == 2 for c in camadas)
    total = max(int(c[1] * SR / 1000) + len(c[0]) for c in camadas)
    y = np.zeros((total, 2) if estereo else total)
    for x, ms, ganho in camadas:
        x = np.asarray(x, dtype=np.float64)
        if estereo and x.ndim == 1:
            x = np.stack([x, x], 1)
        i = int(ms * SR / 1000)
        y[i:i + len(x)] += x * db(ganho)
    return y


def n(x):
    return nivela(x, -15.0)


# ---------------------------------------------------------------- som próprio
def estrondo(de, ate, segundos, puxa=2.0, queda=5.0, clique=0.0, seed=1):
    """O grave que se sente no peito: uma onda que desce depressa, com harmónicos para se ouvir também num telemóvel."""
    t = np.arange(int(segundos * SR)) / SR
    f = ate + (de - ate) * np.exp(-t / (segundos * 0.16))
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * queda / segundos)
    y = entra(y, 1.5)
    if puxa > 0:
        y = aperta(y, puxa)
    if clique > 0:
        r = np.random.default_rng(seed)
        c = r.standard_normal(int(0.006 * SR)) * np.exp(-np.arange(int(0.006 * SR)) / (0.0012 * SR))
        y[:len(c)] += eq(c, ("hp", 1200, 2)) * clique
    return fim(y, segundos, 3.0) * 0.8


def ruido(segundos, seed=1):
    return np.random.default_rng(seed).standard_normal(int(segundos * SR)) * 0.25


def varre(x, de, ate, q=1.1, blocos=48):
    """Um filtro que anda pelas frequências, às janelas: o vento de um golpe a passar."""
    n_ = len(x)
    w = max(256, 2 * (n_ // blocos))
    y = np.zeros(n_ + w)
    g = np.hanning(w)
    for k in range(0, n_, w // 2):
        z = x[k:k + w]
        p = min(1.0, k / max(1, n_ - w))
        fc = de * (ate / de) ** p
        y[k:k + len(z)] += eq(z * g[:len(z)], ("bell", fc, 24.0, q), ("hp", fc * 0.5, 2), ("lp", fc * 2.0, 2))
    return y[:n_]


def sala(x, segundos=0.8, molhado=-14.0, brilho=5200.0, pre=9.0, seed=7, largo=False, grave=180.0):
    """O espaço à volta: ecos curtos e uma cauda que perde os agudos."""
    n_ = int(segundos * SR)
    t = np.arange(n_) / SR

    def cauda(sem):
        q = np.random.default_rng(sem)
        a = q.standard_normal(n_)
        alto = eq(a, ("hp", 1400, 1), ("lp", brilho, 1)) * np.exp(-t * 11.0 / segundos)
        baixo = eq(a, ("hp", grave, 1), ("lp", 1400, 1)) * np.exp(-t * 6.9 / segundos)
        h = alto * 0.8 + baixo
        h = entra(h, 14.0)
        for _ in range(7):
            i = int(q.uniform(0.004, 0.055) * SR)
            if i < n_:
                h[i] += q.choice([-1, 1]) * q.uniform(1.2, 3.0) * np.exp(-i / (0.05 * SR))
        return h / np.sqrt((h ** 2).sum())
    seco = x if x.ndim == 1 else x.mean(1)
    d = int(pre * SR / 1000)
    lados = []
    for c in range(2 if (largo or x.ndim == 2) else 1):
        y = liga(seco, cauda(seed * 13 + c))
        y = np.concatenate([np.zeros(d), y])
        lados.append(y)
    total = max(len(l) for l in lados)
    molho = np.stack([np.pad(l, (0, total - len(l))) for l in lados], 1)
    if molho.shape[1] == 1:
        molho = molho[:, 0]
    # O molhado mede-se pelo pico de volume do seco, para soar igual em sons curtos e compridos.
    ganho = db(molhado) * (sonoridade_rapida(seco) / (sonoridade_rapida(molho) + 1e-9))
    fora = np.zeros((total, 2) if molho.ndim == 2 else total)
    s2 = x if x.ndim == molho.ndim else np.stack([x, x], 1)
    fora[:len(s2)] += s2
    return fora + molho * ganho


def sonoridade_rapida(x):
    p = x ** 2 if x.ndim == 1 else (x ** 2).mean(1)
    w = min(len(p), int(0.05 * SR))
    c = np.concatenate([[0.0], np.cumsum(p)])
    return float(np.sqrt(((c[w:] - c[:-w]) / w).max()))


def abre(x, ms=11.0, quanto=0.45, seed=5):
    """De mono a largo: os dois lados com atrasos diferentes, sem perder o centro."""
    if x.ndim == 2:
        return x
    r = np.random.default_rng(seed)
    y = np.stack([x, x], 1).astype(float)
    for c in range(2):
        h = np.zeros(int(ms * 2 * SR / 1000))
        for _ in range(9):
            h[int(r.uniform(0.15, 1.0) * len(h)) - 1] += r.choice([-1, 1]) * r.uniform(0.3, 1.0)
        z = liga(x, h / np.sqrt((h ** 2).sum()))[:len(x)]
        y[:, c] += eq(z, ("hp", 240, 1)) * quanto
    return y


def volta(x, cruza=1.5):
    """Um ciclo sem emenda: o fim mistura-se com o princípio."""
    k = int(cruza * SR)
    a, b = x[:k], x[-k:]
    g = np.sqrt(np.linspace(0, 1, k))
    h = np.sqrt(np.linspace(1, 0, k))
    if x.ndim == 2:
        g, h = g[:, None], h[:, None]
    return np.concatenate([a * g + b * h, x[k:-k]])
