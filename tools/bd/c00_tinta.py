"""A tinta do prólogo: silhuetas negras com o recorte violeta da torre, os olhos acesos e a neve a cair."""
import numpy as np
import tinta as t

VIOLETA = np.array([0.66, 0.38, 1.0], np.float32)
t.LUZES["vulto"] = dict(luz=(0.95, 0.66, 1.50), meio=(0.42, 0.32, 0.72), sombra=(0.20, 0.16, 0.36), recorte=(0.74, 0.44, 1.0), chao=(0.05, 0.03, 0.12))
# As peças claras ficam quase pretas: só o contorno diz quem é.
ESCURAS = {"trim": "2e2a40", "metal": "2a2739", "shell": "1c1927", "hazard": "14111f", "rust": "2a1440", "label": "15121d", "team": "1c1927", "dark": "0d0b13", "rubber": "08070b"}


def neve(a, n=120, semente=3, forca=0.75, tam=(1.0, 3.6), vento=(-0.9, 1.6)):
    """Flocos com um risco curto, uns perto e outros longe."""
    h, w, _ = a.shape
    r = np.random.RandomState(semente)
    im = t.Image.new("L", (w * 2, h * 2), 0)
    d = t.ImageDraw.Draw(im)
    for _ in range(n):
        x, y, k = r.rand() * w * 2, r.rand() * h * 2, tam[0] + (tam[1] - tam[0]) * r.rand() ** 2.2
        cor = int(120 + 135 * r.rand())
        d.line([(x, y), (x + vento[0] * k * 3.2, y + vento[1] * k * 3.2)], fill=cor, width=max(1, int(k * 1.6)))
    m = np.asarray(im.resize((w, h), t.Image.BOX), np.float32) / 255
    return t.mistura(a, np.array([0.86, 0.80, 1.0], np.float32), m * forca)


def noite(q, nome, caixa, sat=1.12, borra=0.0, claro=1.0):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.vivo(t.fundo(nome, w, h, caixa), sat)
    if borra:
        bg = t.nd.gaussian_filter(bg, (borra, borra, 0))
    return np.clip(bg * claro, 0, 1)


def vultos(q, bg, **mais):
    return t.monta(q, bg, "vulto", {}, cores=ESCURAS, tracejado=0.5, **mais)


def luz_atras(bg, c, raio, forca=0.7):
    return t.clarao(bg, c, raio, VIOLETA, forca)


def P01Q02(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = noite(q, "posto-eclipse-noite-2", (0.06, 0.0, 0.94, 1.0))
    bg = luz_atras(bg, (0.62 * w, 0.62 * h), 0.62 * w, 0.42)
    return neve(vultos(q, bg, sombra=0.80), 150, 3)


def P01Q03(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = noite(q, "posto-eclipse-noite-2", (0.10, 0.10, 0.62, 0.72), borra=5)
    bg = luz_atras(bg, (0.86 * w, 0.50 * h), 0.62 * w, 0.55)
    return neve(vultos(q, bg), 90, 5, tam=(1.4, 5.0))


def P02Q01(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = noite(q, "posto-eclipse-noite-3", (0.04, 0.0, 0.96, 1.0), borra=1.5)
    bg = luz_atras(bg, (0.40 * w, 0.55 * h), 0.50 * w, 0.40)
    return neve(vultos(q, bg, sombra=0.80), 110, 8)


def P02Q02(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = noite(q, "posto-eclipse-noite-2", (0.36, 0.0, 1.0, 0.92), borra=1.5)
    bg = luz_atras(bg, (0.66 * w, 0.40 * h), 0.50 * w, 0.42)
    return neve(vultos(q, bg, sombra=0.80), 110, 11)


def P02Q03(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = noite(q, "posto-eclipse-noite-3", (0.45, 0.30, 0.95, 0.85), borra=12)
    bg = luz_atras(bg, (0.55 * w, 0.45 * h), 0.55 * w, 0.75)
    m = t.raios_foco(w, h, (0.52, 0.48), 80, 5, 0.50, (0.003, 0.014))
    bg = t.mistura(bg, t.TINTA * 0.7, m * 0.75)
    return neve(vultos(q, bg), 60, 21, tam=(1.6, 5.0))


def P03Q01(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = noite(q, "posto-eclipse-noite-3", (0.30, 0.0, 0.80, 0.55), borra=5)
    bg = luz_atras(bg, (0.20 * w, 0.40 * h), 0.55 * w, 0.55)
    return neve(vultos(q, bg), 90, 14, tam=(1.4, 5.0))


def P03Q02(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = noite(q, "posto-eclipse-noite-2", (0.0, 0.0, 0.62, 0.62), borra=2)
    e = t.px(q, q["info"]["pontos"]["eclipse"])
    bg = luz_atras(bg, e, 0.60 * w, 0.95)
    m = t.raios_foco(w, h, (e[0] / w, e[1] / h), 110, 7, 0.55, (0.003, 0.018))
    bg = t.mistura(bg, np.array([0.05, 0.02, 0.12], np.float32), m * 0.80)
    out = vultos(q, bg, brilho=1.3)
    o = t.px(q, q["info"]["pontos"]["orbe"])
    return neve(t.clarao(out, o, 0.22 * w, VIOLETA, 0.45), 110, 17)


def P01Q01(_q):
    """O posto abandonado, visto de cima."""
    w, h = 1080, 900
    bg = t.vivo(t.fundo("posto-eclipse-noite-1", w, h, (0.14, 0.0, 0.90, 1.0)), 1.15)
    bg = t.clarao(bg, (0.505 * w, 0.115 * h), 0.30 * w, VIOLETA, 0.75)
    return neve(bg, 170, 2)


def P03Q03(_q):
    w, h = 1080, 760
    return neve(t.vivo(t.fundo("T1-C00-P03-Q03", w, h, (0.08, 0.0, 0.95, 1.0)), 1.18), 60, 9)
