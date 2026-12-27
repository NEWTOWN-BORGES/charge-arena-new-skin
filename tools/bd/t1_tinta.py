"""A tinta das rondas da Temporada 1: a luz de cada arena, o cenário alinhado com o horizonte da câmara e os efeitos das lutas."""
import math

import numpy as np
from PIL import Image, ImageDraw

import c00_tinta
import c03_tinta as c3
import grelha
import quarto_tinta as qt
import roteiro_t1 as rt
import tinta as t

ID = {"bit": 1, "batida": 2, "agente": 3, "broto": 6, "voltz": 16, "elite": 17}
JEITO = {"bit": "calmo", "batida": "calmo", "agente": "serio", "broto": "contente", "voltz": "contente", "elite": "decidido"}
COR_CARA = {"voltz": "d9b3ff"}
t.LUZES.update({
    "estadio": dict(luz=(1.10, 1.10, 1.14), meio=(0.68, 0.70, 0.94), sombra=(0.29, 0.28, 0.54), recorte=(0.50, 0.95, 0.90), chao=(0.06, 0.07, 0.18)),
    "oficina": dict(luz=(1.12, 1.02, 0.86), meio=(0.86, 0.76, 0.80), sombra=(0.42, 0.34, 0.54), recorte=(1.0, 0.80, 0.48), chao=(0.14, 0.12, 0.26)),
    "farol": dict(luz=(0.94, 1.10, 1.10), meio=(0.60, 0.84, 0.98), sombra=(0.26, 0.38, 0.66), recorte=(0.62, 1.0, 0.95), chao=(0.06, 0.16, 0.32)),
    "mina": dict(luz=(1.14, 0.98, 0.78), meio=(0.76, 0.64, 0.66), sombra=(0.34, 0.27, 0.42), recorte=(1.0, 0.72, 0.34), chao=(0.12, 0.08, 0.16)),
    "laboratorio": dict(luz=(1.02, 1.07, 1.12), meio=(0.72, 0.82, 1.0), sombra=(0.38, 0.42, 0.72), recorte=(0.70, 0.95, 1.0), chao=(0.12, 0.18, 0.38)),
    "estufa": dict(luz=(1.08, 1.07, 0.95), meio=(0.82, 0.91, 0.87), sombra=(0.42, 0.51, 0.62), recorte=(0.95, 1.0, 0.75), chao=(0.16, 0.24, 0.32)),
    "recife": dict(luz=(0.98, 1.09, 1.05), meio=(0.64, 0.84, 0.92), sombra=(0.28, 0.38, 0.60), recorte=(0.70, 1.0, 0.88), chao=(0.06, 0.16, 0.28)),
    "observatorio": dict(luz=(0.98, 0.97, 1.15), meio=(0.64, 0.63, 0.96), sombra=(0.29, 0.26, 0.58), recorte=(0.76, 0.70, 1.0), chao=(0.08, 0.07, 0.24)),
    "tempestade": dict(luz=(0.92, 1.00, 1.16), meio=(0.54, 0.62, 0.92), sombra=(0.24, 0.26, 0.54), recorte=(0.55, 0.92, 1.0), chao=(0.06, 0.08, 0.22)),
    "posto": dict(luz=(1.00, 0.88, 1.18), meio=(0.58, 0.49, 0.88), sombra=(0.25, 0.20, 0.48), recorte=(0.80, 0.50, 1.0), chao=(0.06, 0.04, 0.16)),
    "posto5": dict(luz=(1.02, 0.94, 1.12), meio=(0.66, 0.58, 0.88), sombra=(0.30, 0.24, 0.50), recorte=(1.0, 0.42, 0.46), chao=(0.08, 0.05, 0.18)),
    "coroa": dict(luz=(1.14, 1.06, 0.88), meio=(0.94, 0.84, 0.80), sombra=(0.52, 0.43, 0.62), recorte=(1.0, 0.88, 0.48), chao=(0.26, 0.20, 0.34)),
    "santuario": dict(luz=(1.00, 0.92, 1.18), meio=(0.60, 0.51, 0.92), sombra=(0.27, 0.20, 0.52), recorte=(0.74, 0.42, 1.0), chao=(0.07, 0.04, 0.18)),
    "noite_torre": dict(luz=(0.76, 0.84, 1.12), meio=(0.44, 0.48, 0.84), sombra=(0.20, 0.20, 0.44), recorte=(1.0, 0.78, 0.40), chao=(0.06, 0.06, 0.18)),
    "poente": t.LUZES["poente"],
})
t.LUZES.setdefault("sonho", dict(luz=(1.02, 1.12, 1.06), meio=(0.62, 0.82, 0.92), sombra=(0.26, 0.26, 0.60), recorte=(1.0, 0.86, 0.45), chao=(0.20, 0.16, 0.46)))
CORES = {"ouro": (1.0, 0.84, 0.36), "roxo": (0.72, 0.46, 1.0), "ciano": (0.45, 0.95, 1.0), "rubro": (1.0, 0.34, 0.36), "verde": (0.60, 1.0, 0.55)}
VIOLETA, OURO, CIANO = np.array([0.70, 0.40, 1.0], np.float32), np.array([1.0, 0.82, 0.34], np.float32), np.array([0.35, 0.92, 1.0], np.float32)
BRANCO = np.ones(3, np.float32)
# Onde fica o horizonte em cada cenário (fração da altura).
HORIZONTE = {"estadio-noite-2": 0.66, "circuito-aurora-dia-1": 0.60, "circuito-aurora-dia-2": 0.62, "circuito-aurora-dia-3": 0.62, "avenida-dia-3": 0.70, "posto-eclipse-noite-2": 0.74, "posto-eclipse-noite-3": 0.70}
CORTE = {"cara": 0.42, "busto": 0.58, "meio": 0.80, "inteiro": 0.94}
BORRA = {"cara": 5.5, "busto": 3.4, "meio": 1.6, "inteiro": 0.8}


def dados(nome):
    chave, qual = nome.split(".")
    c = rt.CAPS[chave]
    filas = c["paginas"][int(qual[1:3]) - 1]
    k = int(qual[4:6]) - 1
    q = [p for f in filas for p in f[2]][k]
    _, _, w, h = grelha.caixa(grelha.reparte(filas)[k])
    return c, q, w, h


def cenario(nome, w, h, zona=None, horizonte=0.5, corte=0.9, cx=0.5, borra=0.0, sat=1.10):
    """Um pedaço do cenário com a linha do horizonte à altura da da câmara."""
    from casa import CASA
    im = Image.open(CASA / "fundos" / f"{nome}.jpg")
    W, H = im.size
    if zona:
        a = t.fundo(nome, w, h, zona)
    else:
        corte = min(corte, 1.0, (W / H) / (w / h) * 1.0)
        larg = corte * (w / h) / (W / H)
        yh = HORIZONTE.get(nome, 0.515)
        y0 = min(max(yh - horizonte * corte, 0.0), 1 - corte)
        x0 = min(max(cx - larg / 2, 0.0), 1 - larg)
        a = t.fundo(nome, w, h, (x0, y0, x0 + larg, y0 + corte))
    a = t.vivo(a, sat)
    return t.nd.gaussian_filter(a, (borra, borra, 0)) if borra else a


# ---------------------------------------------------------------------------------------------------------------------
# Efeitos
# ---------------------------------------------------------------------------------------------------------------------
def P(q, nome):
    x, y, _ = c3.proj(q, q["info"]["mundo"][nome])
    return x, y


def raio(out, a, b, larg=9, cor=CIANO, semente=1, ramos=3, forca=1.0):
    """Um relâmpago: o miolo branco, a franja de cor e uns ramos."""
    h, w, _ = out.shape
    r = np.random.RandomState(semente)

    def quebra(p, q_, n, amp):
        pts = [np.array(p, float), np.array(q_, float)]
        for _ in range(n):
            novos = [pts[0]]
            for u, v in zip(pts, pts[1:]):
                d = v - u
                m = (u + v) / 2 + np.array([-d[1], d[0]]) * (r.rand() - 0.5) * amp
                novos += [m, v]
            pts = novos
        return pts
    im = Image.new("L", (w * 2, h * 2), 0)
    d = ImageDraw.Draw(im)
    tronco = quebra(a, b, 5, 0.52)
    d.line([tuple(p * 2) for p in tronco], fill=255, width=int(larg * 2), joint="curve")
    for _ in range(ramos):
        i = r.randint(4, len(tronco) - 6)
        p = tronco[i]
        e = np.array(b, float) - np.array(a, float)
        ang = math.atan2(e[1], e[0]) + r.choice([-1, 1]) * (0.35 + 0.6 * r.rand())
        c = np.hypot(*e) * (0.16 + 0.22 * r.rand())
        d.line([tuple(x * 2) for x in quebra(p, p + np.array([math.cos(ang), math.sin(ang)]) * c, 4, 0.6)], fill=255, width=max(2, int(larg * 0.9)))
    m = np.asarray(im.resize((w, h), Image.BOX), np.float32) / 255
    cor = np.array(cor, np.float32)
    out = t.ecra_soma(out, np.clip(t.nd.gaussian_filter(m, larg * 3.2) * 3.0, 0, 1)[..., None] * cor * forca)
    out = t.mistura(out, t.TINTA, np.clip(t.nd.gaussian_filter(m, larg * 0.45) * 2.4, 0, 1) * 0.35)
    out = t.mistura(out, cor, np.clip(t.nd.gaussian_filter(m, larg * 0.40) * 2.2, 0, 1) * forca)
    return t.mistura(out, BRANCO, np.clip(m * 1.2, 0, 1) * forca)


def feixe(out, a, b, la, lb, cor=OURO, forca=1.0, semente=2):
    """Um raio largo: contorno a tinta, corpo de cor, miolo branco, com a beira a ferver."""
    h, w, _ = out.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    a, b = np.array(a, np.float32), np.array(b, np.float32)
    d = b - a
    L = float(np.hypot(*d))
    u = d / L
    s = ((xx - a[0]) * u[0] + (yy - a[1]) * u[1]) / L
    p = (xx - a[0]) * -u[1] + (yy - a[1]) * u[0]
    r = np.random.RandomState(semente).rand(4) * 6.28
    larg = (la + (lb - la) * np.clip(s, 0, 1.4)) * (1 + 0.07 * np.sin(s * 40 + r[0]) + 0.05 * np.sin(s * 87 + r[1]))
    q_ = np.where(s > -0.01, np.abs(p) / np.maximum(larg, 1), 9)
    ponta = np.clip(s * 26, 0, 1)
    q_ = np.where(s < 0.04, np.abs(p) / np.maximum(larg * np.sqrt(np.maximum(ponta, 1e-3)), 1), q_)
    cor = np.array(cor, np.float32)
    out = t.ecra_soma(out, (np.exp(-(q_ / 1.9) ** 2) * (s > -0.05))[..., None] * cor * 0.75 * forca)
    out = t.mistura(out, t.TINTA * 0.9, t.suave(1.10, 1.04, q_) * 0.9 * forca)
    out = t.mistura(out, cor * 0.92, t.suave(1.00, 0.95, q_) * forca)
    out = t.mistura(out, cor * 0.4 + 0.6, t.suave(0.74, 0.66, q_) * forca)
    return t.mistura(out, BRANCO, t.suave(0.46, 0.36, q_) * forca)


def buraco(out, c, r, cor=VIOLETA, semente=3, puxa=1.0):
    """A singularidade: o disco negro, o anel de luz e tudo o que se torce à volta."""
    h, w, _ = out.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = xx - c[0], (yy - c[1]) * 1.06
    d = np.hypot(dx, dy) / r
    a = np.arctan2(dy, dx)
    # O cenário enrola-se à volta dela.
    k = 1.5 * np.exp(-(d - 0.6) * 0.95) * puxa
    pos = [np.clip(c[1] + d * r * np.sin(a + k) / 1.06, 0, h - 1), np.clip(c[0] + d * r * np.cos(a + k), 0, w - 1)]
    fora = np.stack([t.nd.map_coordinates(out[..., i], pos, order=1) for i in range(3)], -1)
    out = t.mistura(out, fora * (1 - 0.45 * np.exp(-(d / 2.2) ** 2))[..., None], np.clip(1.25 - d / 4.2, 0, 1))
    cor = np.array(cor, np.float32)
    espiral = np.clip(np.sin(a * 3 + np.log(np.maximum(d, 0.05)) * 5.5 + 0.6 * np.sin(a * 7)) * 1.6 - 0.75, 0, 1) * np.clip((d - 0.9) * 3, 0, 1) * np.exp(-(d - 1) / 1.35)
    out = t.ecra_soma(out, espiral[..., None] * cor * 0.95)
    out = t.ecra_soma(out, np.exp(-((d - 1.05) / 0.42) ** 2)[..., None] * cor * 0.95)
    out = t.mistura(out, np.array([0.015, 0.008, 0.030], np.float32), t.suave(1.02, 0.97, d))
    out = t.mistura(out, cor * 0.35 + 0.65, np.clip(1 - np.abs(d - 1.02) / 0.040, 0, 1))
    m = t.raios_foco(w, h, (c[0] / w, c[1] / h), int(110 * puxa), semente, r * 1.35 / min(w, h), (0.002, 0.010))
    return t.mistura(out, cor * 0.4 + 0.6, m * 0.50)


def confetes(out, _q):
    h, w, _ = out.shape
    r = np.random.RandomState(12)
    im = Image.new("RGBA", (w * 2, h * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for _ in range(150):
        x, y, s, a = r.rand() * w * 2, r.rand() * h * 2, 9 + 17 * r.rand(), r.rand() * math.pi
        e = 0.25 + 0.75 * r.rand()
        c = ((255, 205, 66), (52, 214, 190), (240, 80, 92), (150, 96, 240), (250, 250, 250), (90, 170, 255))[r.randint(6)]
        pts = [(x + math.cos(a) * i * s - math.sin(a) * j * s * e, y + math.sin(a) * i * s + math.cos(a) * j * s * e) for i, j in ((-1, -0.55), (1, -0.55), (1, 0.55), (-1, 0.55))]
        d.polygon(pts, fill=c + (255,), outline=(20, 14, 30, 255))
    f = np.asarray(im.resize((w, h), Image.BOX), np.float32) / 255
    return t.mistura(out, f[..., :3], f[..., 3])


def cacos(out, c, r, n=16, semente=4, cor=(0.70, 0.75, 0.82)):
    """Placas de aço a saltar."""
    h, w, _ = out.shape
    s = np.random.RandomState(semente)
    im = Image.new("RGBA", (w * 2, h * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for _ in range(n):
        a, k = s.rand() * math.tau, r * (0.55 + 0.75 * s.rand())
        x, y, g = (c[0] + math.cos(a) * k * 1.4) * 2, (c[1] + math.sin(a) * k) * 2, r * (0.10 + 0.16 * s.rand()) * 2
        b = s.rand() * math.pi
        pts = [(x + g * math.cos(b + v) * m, y + g * math.sin(b + v) * m * 0.7) for v, m in ((0.4, 1), (1.7, 0.8), (3.3, 1.05), (4.9, 0.85))]
        tom = 0.75 + 0.35 * s.rand()
        d.polygon(pts, fill=tuple(int(min(1, v * tom) * 255) for v in cor) + (255,))
        d.line(pts + pts[:1], fill=(16, 12, 24, 255), width=7)
    f = np.asarray(im.resize((w, h), Image.BOX), np.float32) / 255
    return t.mistura(out, f[..., :3] / np.maximum(f[..., 3:], 1e-3), f[..., 3])


def corrente(out, a, b, n=11, g=26):
    h, w, _ = out.shape
    im = Image.new("RGBA", (w * 2, h * 2), (0, 0, 0, 0))
    ang = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
    for k in range(n):
        u = (k + 0.5) / n
        x, y = a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u + math.sin(math.pi * u) * 46
        L = math.hypot(b[0] - a[0], b[1] - a[1]) / n * 0.78
        e = Image.new("RGBA", (int(L * 4) + 40, g * 4 + 20), (0, 0, 0, 0))
        d = ImageDraw.Draw(e)
        alto = g if k % 2 else g * 0.42
        c = (e.width / 2, e.height / 2)
        for r_, cor, larg in ((0, (16, 12, 24, 255), 20), (0, (172, 182, 198, 255), 10)):
            d.rounded_rectangle((c[0] - L * 1.15, c[1] - alto, c[0] + L * 1.15, c[1] + alto), alto, outline=cor, width=larg)
            c = (c[0], c[1])
            assert r_ == 0
        e = e.rotate(-ang, expand=True, resample=Image.BICUBIC)
        im.alpha_composite(e, (max(0, int(x * 2 - e.width / 2)), max(0, int(y * 2 - e.height / 2))))
    f = np.asarray(im.resize((w, h), Image.BOX), np.float32) / 255
    return t.mistura(out, f[..., :3] / np.maximum(f[..., 3:], 1e-3), f[..., 3])


def rocha(out, c, r, semente):
    h, w, _ = out.shape
    s = np.random.RandomState(semente)
    pts = [(c[0] + math.cos(math.tau * k / 11) * r * (0.82 + 0.32 * s.rand()), c[1] + math.sin(math.tau * k / 11) * r * (0.82 + 0.32 * s.rand())) for k in range(11)]
    m = c3._poli(w, h, pts)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    luz = t.suave(0.25, -0.45, ((xx - c[0]) * -0.5 + (yy - c[1]) * -0.7) / r * -1)
    out = t.mistura(out, t.TINTA, np.clip(t.nd.maximum_filter(m, 13), 0, 1))
    out = t.mistura(out, t.mistura(np.broadcast_to(np.array([0.24, 0.17, 0.36], np.float32), out.shape), np.broadcast_to(np.array([0.95, 0.62, 0.98], np.float32), out.shape), luz), m)
    for k in range(3):
        a = s.rand() * 6.28
        x, y = c[0] + math.cos(a) * r * 0.42, c[1] + math.sin(a) * r * 0.42
        out = t.mistura(out, np.array([0.16, 0.10, 0.26], np.float32), np.clip(r * 0.20 - np.hypot(xx - x, yy - y), 0, 1) * m)
    return out


ROXO3 = ((0.45, 0.16, 0.85), (0.80, 0.50, 1.0), (1.0, 0.94, 1.0))
AZUL3 = ((0.10, 0.45, 0.95), (0.40, 0.90, 1.0), (1.0, 1.0, 1.0))


# --- por trás das figuras ---
def e_holofotes(out, q, w, h):
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    for x0, x1, c in ((0.12, 0.42, (0.55, 0.95, 0.90)), (0.88, 0.58, (1.0, 0.78, 0.50)), (0.50, 0.50, (1.0, 1.0, 0.95))):
        x = (x0 + (x1 - x0) * yy / h) * w
        f = np.clip(1 - np.abs(xx - x) / (w * (0.03 + 0.17 * yy / h)), 0, 1) ** 0.8 * (1 - 0.45 * yy / h)
        out = t.ecra_soma(out, f[..., None] * np.array(c, np.float32) * 0.34)
    return out


def e_corrida(out, q, w, h):
    out = t.arrasta(out, 90, -4)
    m = t.riscas(w, h, 70, 6, (0.0, 1.0), esp=(1, 6), angulo=-4)
    return t.mistura(out, BRANCO, m * 0.60)


def e_fumo_atras(out, q, w, h):
    for k, (x, y) in enumerate(((0.10, 0.72), (0.90, 0.66), (0.72, 0.90))):
        out = c3.fumo(out, (x * w, y * h), 0.20 * w, 10, 5 + k, (0.70, 0.68, 0.78), 0.80)
    return t.nd.gaussian_filter(out, (0.8, 0.8, 0))


def e_aura(out, q, w, h):
    x, y = P(q, "sol")
    out = t.clarao(out, (x, y), 0.62 * w, OURO, 1.0)
    m = t.raios_foco(w, h, (x / w, y / h), 120, 9, 0.30, (0.006, 0.030))
    out = t.mistura(out, np.array([1.0, 0.95, 0.72], np.float32), m * 0.75)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.hypot(xx - x, yy - y)
    for r, g in ((0.33, 9), (0.37, 4)):
        out = t.mistura(out, BRANCO, np.clip(g - np.abs(d - r * w), 0, 1) * 0.9)
    return out


def e_singularidade(out, q, w, h):
    return buraco(out, P(q, "buraco"), 0.115 * w, VIOLETA, 3, 1.0)


def e_descontrolo(out, q, w, h):
    return buraco(out, P(q, "buraco"), 0.215 * w, np.array([0.86, 0.32, 0.95], np.float32), 5, 1.5)


def e_engole(out, q, w, h):
    return buraco(out, P(q, "buraco"), 0.36 * w, VIOLETA, 8, 1.3)


def e_raio_elite_fundo(out, q, w, h):
    return buraco(out, P(q, "bate"), 0.130 * w, VIOLETA, 3, 1.0)


def e_relampagos_fundo(out, q, w, h):
    out = np.clip(out * 0.72, 0, 1)
    out = raio(out, (0.78 * w, -20), (0.60 * w, 0.60 * h), 6, CIANO, 4, 3)
    return raio(out, (0.20 * w, -20), (0.30 * w, 0.52 * h), 5, CIANO, 9, 2, 0.8)


def e_relampago(out, q, w, h):
    return raio(np.clip(out * 0.80, 0, 1), (0.16 * w, -20), (0.30 * w, 0.66 * h), 8, CIANO, 5, 4)


def e_trovoada_fundo(out, q, w, h):
    return raio(np.clip(out * 0.62, 0, 1), (0.70 * w, -20), P(q, "raio2"), 7, CIANO, 21, 4)


def e_coracao(out, q, w, h):
    """A linha do batimento, atrás do choque."""
    im = Image.new("L", (w * 2, h * 2), 0)
    pts, y0 = [], 0.36 * h
    for k in range(5):
        x = (k * 0.25 - 0.10) * w
        pts += [(x, y0), (x + 0.07 * w, y0), (x + 0.09 * w, y0 - 0.05 * h), (x + 0.11 * w, y0 + 0.16 * h), (x + 0.135 * w, y0 - 0.24 * h), (x + 0.16 * w, y0 + 0.08 * h), (x + 0.18 * w, y0)]
    ImageDraw.Draw(im).line([(a * 2, b * 2) for a, b in pts], fill=255, width=14, joint="curve")
    m = np.asarray(im.resize((w, h), Image.BOX), np.float32) / 255
    out = t.ecra_soma(out, np.clip(t.nd.gaussian_filter(m, 12) * 2, 0, 1)[..., None] * np.array([1.0, 0.25, 0.38], np.float32))
    return t.mistura(out, np.array([1.0, 0.80, 0.84], np.float32), m)


def anoitece(out):
    """O dia passado a noite: azul fundo, com as luzes acesas a ficar."""
    lum = out.max(-1, keepdims=True)
    n = out * np.array([0.26, 0.32, 0.62], np.float32)
    return np.clip(n + np.clip(lum - 0.86, 0, 1) * np.array([1.6, 1.1, 0.4], np.float32) * 0.5, 0, 1)


# --- por cima das figuras ---
def f_fogo_sentinelas(out, q, w, h):
    pe = P(q, "pe")
    for k, s in ((0, 3), (1, 8)):
        a = P(q, f"boca{k}")
        out = c3.rajada(out, a, (pe[0] - 40 * k, pe[1] - 60 * k), (1.0, 0.72, 0.20), (9, 13), s, 24, 24)
        out = c3.estouro(out, a, 44, 5 + k)
    out = c3.estouro(out, pe, 78, 4)
    return c3.fumo(out, (pe[0] - 30, pe[1] + 40), 74, 8, 3)


def f_tiro_golo(out, q, w, h):
    a, b, g = P(q, "cano"), P(q, "bate"), P(q, "golo")
    out = c3.rajada(out, a, b, c3.CIANO, (20, 13), 3, 34, 30)
    out = c3.estouro(out, b, 0.120 * w, 11)
    out = t.clarao(out, a, 0.12 * w, (0.4, 0.95, 1.0), 0.8)
    return t.clarao(out, g, 0.16 * w, (0.6, 0.95, 1.0), 0.75)


def f_misseis(out, q, w, h):
    for k in range(4):
        a, b = np.array(P(q, f"cauda{k}")), np.array(P(q, f"rasto{k}"))
        for i in range(5):
            u = 0.35 + 0.16 * i
            out = c3.fumo(out, tuple(a + (b - a) * u), 20 + 7 * i, 5, 3 + i + k, (0.90, 0.90, 0.94), 0.85)
        out = t.jato(out, a, a + (b - a) * 0.42, 24, (1.0, 0.62, 0.20), 3 + k)
    for k, r in ((0, 0.115), (1, 0.080)):
        p = P(q, f"bum{k}")
        out = c3.fumo(out, (p[0], p[1] + 14), r * w * 0.95, 9, 7 + k)
        out = c3.estouro(out, (p[0], p[1] - r * w * 0.35), r * w, 9 + k)
    return out


def f_ricochete(out, q, w, h):
    a, b = P(q, "cano"), P(q, "bate")
    out = c3.rajada(out, a, b, c3.CIANO, (16, 13), 4, 30, 24)
    for k, (x, y) in enumerate(((-0.30, -0.42), (-0.10, -0.50), (0.10, -0.46))):
        out = c3.rajada(out, b, (b[0] + x * w, b[1] + y * w), c3.CIANO, (8, 5), 20 + k, 60 + 24 * k, 0, 8, 5)
    return c3.estouro(out, b, 0.075 * w, 6, ((0.55, 0.62, 0.72), (0.85, 0.92, 1.0), (1.0, 1.0, 1.0)))


def f_chapas(out, q, w, h):
    return cacos(out, (0.55 * w, 0.62 * h), 0.30 * w, 15, 6)


def f_choque(out, q, w, h):
    a, b = P(q, "cano"), P(q, "cano2")
    m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    out = c3.rajada(out, a, m, c3.CIANO, (17, 17), 3, 26, 26)
    out = c3.rajada(out, b, m, c3.CORAL, (17, 17), 6, 26, 26)
    return c3.estouro(out, m, 0.125 * w, 8, ((0.95, 0.30, 0.42), (1.0, 0.78, 0.40), (1.0, 1.0, 1.0)))


def f_flores(out, q, w, h):
    out = c3.rajada(out, P(q, "cano"), P(q, "flor0"), c3.CIANO, (15, 11), 4, 30, 30)
    for k in range(4):
        x, y = P(q, f"flor{k}")
        out = t.clarao(out, (x, y), 0.09 * w, (0.65, 1.0, 0.45), 0.8)
        for i in range(7):
            a = math.tau * i / 7 + k
            out = t.mistura(out, np.array([[1.0, 0.72, 0.84], [1.0, 0.90, 0.45], [0.95, 0.95, 1.0], [1.0, 0.62, 0.50]][k], np.float32),
                            c3._poli(w, h, [(x + math.cos(a + u) * r, y - 26 + math.sin(a + u) * r * 0.8) for u, r in ((-0.36, 14), (-0.22, 38), (0.0, 46), (0.22, 38), (0.36, 14))]))
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        out = t.mistura(out, np.array([1.0, 0.80, 0.22], np.float32), np.clip(13 - np.hypot(xx - x, yy - y + 26), 0, 1))
    return out


def f_corrente(out, q, w, h):
    out = corrente(out, P(q, "elo0"), P(q, "elo1"))
    m = t.riscas(w, h, 26, 9, (0.35, 0.80), esp=(1, 5), angulo=-6)
    return t.mistura(out, BRANCO, m * 0.45)


def f_meteoros(out, q, w, h):
    for k, r in ((2, 0.050), (1, 0.066), (0, 0.082)):
        a, b = np.array(P(q, f"rocha{k}")), np.array(P(q, f"ceu{k}"))
        out = t.jato(out, a, b, r * w * 0.95, (0.86, 0.42, 1.0), 4 + k)
        if k:
            out = rocha(out, a, r * w, 5 + k)
    a = P(q, "rocha0")
    out = c3.fumo(out, (a[0], a[1] + 26), 0.12 * w, 10, 5, (0.72, 0.66, 0.84))
    out = c3.estouro(out, (a[0], a[1] - 20), 0.125 * w, 8, ROXO3)
    return cacos(out, a, 0.15 * w, 12, 9, (0.46, 0.38, 0.62))


def f_grafico(out, q, w, h):
    """O gráfico que a ÓRBITA projeta: três linhas que caem no mesmo segundo."""
    x, y, r = q["info"]["cabecas"]["orbita"]
    X, Y, L, A = 0.05 * w, y * h + r * 0.4, 0.44 * w, 0.42 * h
    im = Image.new("RGBA", (w * 2, h * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(X * 2, Y * 2), ((X + L) * 2, (Y - 10) * 2), ((X + L) * 2, (Y + A - 6) * 2), (X * 2, (Y + A) * 2)], fill=(70, 40, 150, 140), outline=(200, 170, 255, 255))
    for k in range(1, 5):
        d.line([(X * 2, (Y + A * k / 5) * 2), ((X + L) * 2, (Y + A * k / 5 - 8) * 2)], fill=(170, 140, 240, 110), width=3)
    r_ = np.random.RandomState(5)
    for k, c in enumerate(((255, 206, 92, 255), (120, 245, 255, 255), (255, 130, 170, 255))):
        pts = []
        for i in range(27):
            u = i / 26
            v = (0.24 + 0.13 * k + 0.05 * math.sin(i * 0.9 + k * 2) + 0.03 * r_.rand()) if u < 0.68 else 0.90 - 0.02 * k
            pts.append(((X + L * (0.04 + 0.92 * u)) * 2, (Y + A * v - 9 * u) * 2))
        d.line(pts, fill=c, width=11, joint="curve")
    xq = X + L * (0.04 + 0.92 * 0.68)
    d.line([(xq * 2, (Y + 0.04 * A) * 2), (xq * 2, (Y + 0.96 * A) * 2)], fill=(255, 255, 255, 220), width=5)
    f = np.asarray(im.resize((w, h), Image.BOX), np.float32) / 255
    out = t.ecra_soma(out, t.nd.gaussian_filter(f[..., 3], 16)[..., None] * VIOLETA * 0.55)
    return t.mistura(out, f[..., :3] / np.maximum(f[..., 3:], 1e-3), f[..., 3])


def f_engasgo(out, q, w, h):
    x, y = P(q, "cano")
    for k, (dx, dy, r) in enumerate(((34, -26, 40), (86, -66, 32), (20, -84, 26))):
        out = c3.fumo(out, (x + dx, y + dy), r, 6, 4 + k, (0.62, 0.62, 0.68), 0.92)
    return c3.estouro(out, (x + 6, y), 34, 3)


def f_trovoada(out, q, w, h):
    for k, (nome, x0) in enumerate((("raio0", 0.66), ("raio1", 0.16))):
        p = P(q, nome)
        out = raio(out, (x0 * w, -20), p, 11 - 3 * k, CIANO, 7 + k, 4)
        out = c3.estouro(out, (p[0], p[1] - 8), (0.075 - 0.02 * k) * w, 5 + k, AZUL3)
    return out


def f_foguete(out, q, w, h):
    a, b = np.array(P(q, "cano")), np.array(P(q, "bum"))
    for i in range(6):
        u = 0.10 + 0.14 * i
        out = c3.fumo(out, tuple(a + (b - a) * u), 26 + 5 * i, 6, 3 + i, (0.60, 0.52, 0.62), 0.92)
    out = t.clarao(out, tuple(a), 0.10 * w, (1.0, 0.35, 0.30), 0.9)
    out = c3.fumo(out, (b[0], b[1] + 60), 0.16 * w, 12, 9, (0.66, 0.60, 0.68))
    return c3.estouro(out, tuple(b), 0.185 * w, 12, ((0.92, 0.18, 0.22), (1.0, 0.62, 0.22), (1.0, 0.98, 0.84)))


def f_raio_solar(out, q, w, h):
    a, b = np.array(P(q, "cano")), np.array(P(q, "bate"))
    fim = b + (b - a) * 0.9
    out = feixe(out, a, fim, 0.020 * w, 0.125 * w)
    return t.clarao(out, tuple(a), 0.20 * w, OURO, 1.0)


def f_raio_elite(out, q, w, h):
    a, b = np.array(P(q, "cano")), np.array(P(q, "bate"))
    out = feixe(out, a, a + (b - a) * 0.99, 0.048 * w, 0.030 * w)
    out = t.clarao(out, tuple(a), 0.13 * w, OURO, 0.9)
    return c3.estouro(out, tuple(b), 0.13 * w, 10, ((1.0, 0.66, 0.16), (1.0, 0.90, 0.46), (1.0, 1.0, 1.0)))


def f_engole(out, q, w, h):
    """A escuridão entra-lhe pelo sol do peito, em fitas."""
    x, y = P(q, "sol")
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d, a = np.hypot(xx - x, yy - y) / (0.42 * w), np.arctan2(yy - y, xx - x)
    e = np.clip(np.sin(a * 3 + np.log(np.maximum(d, 0.03)) * 4.6) * 2.6 - 1.9, 0, 1) * np.clip((1.15 - d) * 2, 0, 1) * np.clip((d - 0.14) * 9, 0, 1)
    out = t.mistura(out, np.array([0.06, 0.02, 0.12], np.float32), np.clip(e * 1.3, 0, 1) * 0.80)
    out = t.mistura(out, VIOLETA * 0.5 + 0.5, np.clip(1 - np.abs(e - 0.30) / 0.16, 0, 1) * np.clip(1.1 - d, 0, 1) * 0.75)
    return f_sol(out, (x, y), 0.044 * w)


def f_sol(out, c, r):
    """O sol do peito, negro, com a coroa violeta."""
    h, w, _ = out.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.hypot(xx - c[0], yy - c[1]) / r
    out = t.clarao(out, c, r * 4.2, VIOLETA, 1.0)
    m = t.raios_foco(w, h, (c[0] / w, c[1] / h), 46, 5, r * 1.5 / min(w, h), (0.004, 0.018))
    out = t.mistura(out, VIOLETA * 0.4 + 0.6, m * np.clip(1.6 - d / 5.5, 0, 1) * 0.9)
    out = t.mistura(out, np.array([0.02, 0.01, 0.04], np.float32), t.suave(1.02, 0.96, d))
    return t.mistura(out, np.array([0.95, 0.86, 1.0], np.float32), np.clip(1 - np.abs(d - 1.04) / 0.07, 0, 1))


ENTRE = {"holofotes": e_holofotes, "corrida": e_corrida, "fumo_atras": e_fumo_atras, "aura": e_aura, "singularidade": e_singularidade, "descontrolo": e_descontrolo, "engole": e_engole,
         "raio_elite": e_raio_elite_fundo, "relampago_longe": e_relampagos_fundo, "relampago": e_relampago, "trovoada": e_trovoada_fundo, "choque_tiros": e_coracao}
CIMA = {"reticula": lambda o, q, w, h: t.pontos(o, w, h, 7, 0.16), "neve": lambda o, q, w, h: c00_tinta.neve(o, 110, 6), "fogo_sentinelas": f_fogo_sentinelas, "tiro_golo": f_tiro_golo, "misseis": f_misseis,
        "ricochete": f_ricochete, "chapas": f_chapas, "choque_tiros": f_choque, "flores": f_flores, "corrente": f_corrente, "meteoros": f_meteoros, "grafico": f_grafico, "engasgo": f_engasgo,
        "trovoada": f_trovoada, "foguete": f_foguete, "raio_solar": f_raio_solar, "raio_elite": f_raio_elite, "engole": f_engole, "confetes": lambda o, q, w, h: confetes(o, q),
        "sol_negro": lambda o, q, w, h: f_sol(o, P(q, "sol"), 0.075 * w)}


def foco(out, q, cor, w, h):
    cab = list(q["info"].get("cabecas", {}).values()) if q else []
    x, y = (cab[0][0], cab[0][1] + 0.10) if cab else (0.5, 0.5)
    m = t.raios_foco(w, h, (x, y), 120, 7, 0.52, (0.004, 0.022))
    return t.mistura(out, np.array(CORES[cor], np.float32), m * 0.62)


def bolha(out, q):
    """O capacete de vidro da ÓRBITA: só o contorno e o reflexo."""
    b = q["info"].get("bolha")
    if not b:
        return out
    w, h = q["info"]["w"], q["info"]["h"]
    x, y = b[0][0] * w, b[0][1] * h
    r = math.hypot((b[1][0] - b[0][0]) * w, (b[1][1] - b[0][1]) * h)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.hypot(xx - x, yy - y)
    out = t.ecra_soma(out, (np.clip(1 - np.abs(d - r * 0.93) / (r * 0.12), 0, 1) * (d < r) * 0.35)[..., None] * np.array([0.75, 0.85, 1.0], np.float32))
    a = np.degrees(np.arctan2(yy - y, xx - x))
    brilho = np.clip(1 - np.abs(d - r * 0.80) / (r * 0.060), 0, 1) * np.clip(1 - np.abs(a + 130) / 32, 0, 1) ** 0.5
    out = t.mistura(out, BRANCO, np.clip(brilho * 1.5, 0, 1) * 0.92)
    return t.mistura(out, t.TINTA, np.clip(2.4 - np.abs(d - r), 0, 1) * 0.9)


def caras(cap_q, robos):
    c = cap_q["cara"]
    out = {}
    for n in robos:
        if n in ID:
            j = c if isinstance(c, str) else (c or {}).get(n, JEITO[n])
            out[ID[n]] = {"jeito": j, "cor": COR_CARA[n]} if n in COR_CARA else j
    return out


def quarto(q, d, w, h):
    luz = d["luz"] or "quarto"
    nome = d["cena"][1]
    bg = qt.janela(q, borra=8 if nome in ("oficina_duvida", "oficina_choque") else 2.6, claro=0.72 if luz == "portatil" else 1.0)
    if d["foco"]:
        bg = foco(bg, q, d["foco"], w, h)
    bg = qt.mesa(q, bg)
    out = t.monta(q, bg, luz, caras(d, q["info"].get("cabecas", {})), sombra=0.66)
    if nome == "oficina_tele":
        out = t.clarao(out, P(q, "tele"), 0.10 * w, (0.35, 0.95, 0.80), 0.55)
    if nome == "oficina_radio":
        x, y = P(q, "radio")
        out = qt.assobio(out, q, (x, y), 1.0, 3, 0.20, (1.0, 0.86, 0.55))
        out = t.clarao(out, (x, y), 0.30 * w, (1.0, 0.66, 0.30), 0.35)
    return qt.aceso(out, q)


def faz(nome, q):
    c, d, w, h = dados(nome)
    luz = d["luz"] or c["luz"]
    ef = d["efeito"]
    if d["cena"] is None:
        n, zona = d["fundo"]
        if n.endswith("-geral"):
            zona = zona or (0.02, 0.0, 0.98, 1.0)
        out = cenario(n, w, h, zona, 0.5, 1.0)
        if ef == "anoitece":
            out = anoitece(out)
        elif ef in ENTRE:
            out = ENTRE[ef](out, q, w, h)
        elif ef in CIMA:
            out = CIMA[ef](out, q, w, h)
        return out
    if c["arena"] == "quarto":
        return quarto(q, d, w, h)
    if d["fundo"]:
        n, zona = d["fundo"]
        plano = d["cena"][-1].get("plano", "meio") if isinstance(d["cena"][-1], dict) else "inteiro"
        semente = sum(map(ord, nome))
        bg = cenario(n, w, h, zona, q["info"]["horizonte"], CORTE[plano], 0.36 + 0.028 * (semente % 11), BORRA[plano])
    else:
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        k = np.clip(np.hypot(xx - w * 0.5, yy - h * 0.45) / (0.75 * w), 0, 1)
        bg = t.mistura(np.broadcast_to(np.array([0.30, 0.16, 0.48], np.float32), (h, w, 3)), np.broadcast_to(np.array([0.05, 0.03, 0.12], np.float32), (h, w, 3)), k)
    if ef in ("anoitece", "sol_negro"):
        bg = anoitece(bg)
    if d["foco"]:
        bg = foco(bg, q, d["foco"], w, h)
    entre = (lambda o, q_: ENTRE[ef](o, q_, w, h)) if ef in ENTRE else None
    mais = dict(cores=c00_tinta.ESCURAS, tracejado=0.5) if luz == "vulto" else {}
    if entre is not None and ef != "choque_tiros":            # o que se passa lá atrás não apanha a sombra das figuras
        bg = entre(bg, q)
        entre = None
    out = t.monta(q, bg, luz, caras(d, q["info"].get("cabecas", {})), sombra=0.62, entre=entre, **mais)
    out = bolha(out, q)
    if "chip" in q["info"].get("mundo", {}):
        out = t.clarao(out, P(q, "chip"), 0.10 * w, VIOLETA, 0.60)
    if ef in CIMA:
        out = CIMA[ef](out, q, w, h)
    return np.clip(out, 0, 1)


def __getattr__(nome):
    if "." not in nome:
        raise AttributeError(nome)
    return lambda q: faz(nome, q)
