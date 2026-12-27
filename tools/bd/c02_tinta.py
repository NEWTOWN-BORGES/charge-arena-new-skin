"""A tinta do capítulo 2 · UMA CHAMADA."""
import numpy as np

import c03_tinta as c3
import quarto_tinta as qt
import tinta as t

t.LUZES["sonho"] = dict(luz=(1.02, 1.12, 1.06), meio=(0.62, 0.82, 0.92), sombra=(0.26, 0.26, 0.60), recorte=(1.0, 0.86, 0.45), chao=(0.20, 0.16, 0.46))
t.LUZES["palco"] = dict(luz=(1.10, 1.10, 1.16), meio=(0.52, 0.54, 0.82), sombra=(0.17, 0.15, 0.38), recorte=(1.0, 0.56, 0.30), chao=(0.05, 0.05, 0.14))
CHAMADA, CONTACTO, CONTAS, TACA = (lambda s=1: qt.tela_tele("chamada", s)), (lambda: qt.tela_tele("contacto")), qt.tela_contas, qt.tela_taca


def RETRATO(q):
    w, h = q["info"]["w"], q["info"]["h"]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    k = np.clip(np.hypot(xx - w * 0.4, yy - h * 0.3) / w, 0, 1)
    bg = t.mistura(np.broadcast_to(np.array([1.0, 0.62, 0.62], np.float32), (h, w, 3)), np.broadcast_to(np.array([0.52, 0.14, 0.30], np.float32), (h, w, 3)), k)
    return t.monta(q, bg, "dia", {2: "contente"})


def _cadeira(bg, out, w, h, caixa):
    """O encosto da cadeira do cenário fica à frente de quem está sentado."""
    im = t.Image.new("L", (1516, 668), 0)
    d = t.ImageDraw.Draw(im)
    d.rounded_rectangle((474, 512, 858, 900), 64, fill=255)
    guarda = t.CASA / "fundos" / "_cadeira.jpg"
    im.convert("RGB").save(guarda)
    m = t.fundo("_cadeira", w, h, caixa)[..., 0]
    return t.mistura(out, bg, np.clip(m * 1.4 - 0.2, 0, 1))


def P01Q02(q):
    w, h = q["info"]["w"], q["info"]["h"]
    caixa = (0.155, 0.0, 0.725, 1.0)
    bg = t.vivo(t.fundo("casa-do-bit-noite-2", w, h, caixa), 1.15)
    out = t.monta(q, bg, "quarto", {})
    return _cadeira(bg, out, w, h, caixa)


def P01Q03(q):
    bg = qt.janela(q, (0.0, 0.02, 0.42, 0.70), 16, 0.62)
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.clarao(bg, (0.16 * w, 0.24 * h), 0.42 * w, (1.0, 0.62, 0.26), 0.55)
    return t.monta(q, bg, "portatil", {1: "triste:0:-0.08"})


def mesa_com(q, caras, bg, tele=None, port=None, azul=(-0.06, 0.45), luz="quarto", de_costas=False, **mais):
    out = t.monta(q, qt.mesa(q, bg, azul, de_costas), luz, caras, sombra=0.66, **mais)
    if tele is not None:
        out = qt.cola(out, q, "tele", tele)
    if port is not None:
        out = qt.cola(out, q, "portatil", port, 0.45, (0.45, 0.75, 1.0))
    return qt.aceso(out, q)


def P02Q01(q):
    return mesa_com(q, {1: "aflito:0.10:-0.06"}, qt.janela(q, borra=2.2), CONTACTO(), CONTAS())


def P02Q02(q):
    return mesa_com(q, {}, qt.janela(q, borra=9, claro=0.8), CONTACTO(), CONTAS())


def P02Q03(q):
    out = mesa_com(q, {1: "surpreso:0.08:-0.05"}, qt.janela(q, borra=3.0), CHAMADA(2), CONTAS(), azul=None)
    return out


def P03Q01(q):
    return t.monta(q, qt.janela(q, borra=6), "quarto", {1: "contente:0.05:0"})


def P03Q02(q):
    return mesa_com(q, {}, qt.janela(q, borra=9, claro=0.8), CHAMADA(5), CONTAS())


def P03Q03(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = qt.janela(q, (0.31, 0.0, 0.78, 0.60), 4.0, 0.85)
    parede = t.suave(0.36 * h, 0.40 * h, np.mgrid[0:h, 0:w][0].astype(np.float32))                    # o parapeito, atrás do portátil
    bg = t.mistura(bg, np.array([0.17, 0.11, 0.10], np.float32), parede)
    return mesa_com(q, {1: "surpreso"}, bg, CHAMADA(8), TACA(), azul=(-0.17, 0.42), luz="portatil", de_costas=True)


def P04Q01(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = qt.janela(q, borra=8, claro=0.75)
    m = t.raios_foco(w, h, (0.5, 0.50), 110, 11, 0.50, (0.003, 0.016))
    bg = t.mistura(bg, np.array([0.62, 0.95, 0.98], np.float32), m * 0.42)
    return t.monta(q, bg, "quarto", {1: "assustado"})


def P04Q02(q):
    return mesa_com(q, {}, qt.janela(q, borra=9, claro=0.8), CHAMADA(3), TACA())


def P04Q03(q):
    return mesa_com(q, {1: "semicerrado:-0.10:0.06"}, qt.janela(q, borra=3.0), CHAMADA(11), TACA())


def P05Q01(q):
    return mesa_com(q, {1: "calmo:0.10:-0.05"}, qt.janela(q, borra=3.0), CHAMADA(14), azul=None)


def P05Q02(q):
    """O sonho: duas cores, retícula e a rajada a abrir a muralha."""
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.vivo(t.fundo("circuito-aurora-dia-2", w, h, (0.10, 0.0, 0.90, 1.0)), 1.0)
    lum = bg.mean(-1, keepdims=True)
    bg = t.mistura(np.broadcast_to(np.array([0.30, 0.20, 0.62], np.float32), bg.shape), np.broadcast_to(np.array([0.72, 0.98, 0.94], np.float32), bg.shape), t.suave(0.05, 0.85, lum[..., 0]))
    m = t.raios_foco(w, h, (0.62, 0.52), 120, 5, 0.40, (0.003, 0.016))
    bg = t.mistura(bg, np.ones(3, np.float32), m * 0.55)
    out = t.monta(q, bg, "sonho", {1: "decidido"}, sombra=0.4)
    a, b = q["info"]["tiro"]
    de, para = c3.proj(q, a), c3.proj(q, b)
    alvo = (0.665 * w, 0.60 * h)
    out = c3.rajada(out, de[:2], alvo, c3.CIANO, (9, 8), 3)
    assert para
    out = c3.estouro(out, alvo, 0.075 * w, 7)
    return t.pontos(out, w, h, 7, 0.16)


def P05Q03(q):
    """O medo dele: a bancada às escuras, cheia de olhos."""
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.vivo(t.fundo("estadio-noite-2", w, h, (0.08, 0.0, 0.92, 0.92)), 1.05) * 0.60
    bg = t.nd.gaussian_filter(bg, (3, 3, 0))
    r = np.random.RandomState(4)
    im = t.Image.new("RGB", (w * 2, h * 2))
    d = t.ImageDraw.Draw(im)
    for _ in range(330):
        x, y = r.rand() * w * 2, (0.34 + 0.52 * r.rand()) * h * 2
        s = 3.0 + 7.0 * (y / (h * 2) - 0.30)
        cor = ((255, 214, 120), (150, 255, 226), (255, 120, 96), (255, 255, 255))[r.randint(4)]
        for lado in (-1, 1):
            d.ellipse((x + lado * s * 1.5 - s * 0.75, y - s, x + lado * s * 1.5 + s * 0.75, y + s), fill=cor)
    olhos = np.asarray(im.resize((w, h), t.Image.BOX), np.float32) / 255
    bg = t.ecra_soma(bg, olhos + t.halo(olhos, 6, 0.9))
    out = t.monta(q, bg, "palco", {1: "assustado:0:-0.05"})
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)                                   # o foco em cima dele
    cone = np.clip(1.25 - np.abs(xx - w * 0.5) / (w * (0.10 + 0.34 * yy / h)), 0, 1)
    return np.clip(t.ecra_soma(out, (cone * (1 - 0.7 * yy / h) * 0.20)[..., None] * np.array([1, 1, 0.92], np.float32)), 0, 1)


def P06Q01(q):
    return mesa_com(q, {1: "contente:0.06:0"}, qt.janela(q, borra=2.6), CHAMADA(17), azul=(-0.34, 0.5))


def P06Q02(q):
    w, h = q["info"]["w"], q["info"]["h"]
    caixa = (0.155, 0.0, 0.725, 1.0)
    bg = t.vivo(t.fundo("casa-do-bit-noite-2", w, h, caixa), 1.15)
    out = t.monta(q, bg, "quarto", {})
    p = t.px(q, q["info"]["pontos"]["tele"])
    out = t.clarao(out, p, 0.10 * w, (0.35, 0.95, 0.80), 0.55)
    return _cadeira(bg, out, w, h, caixa)


def P06Q03(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = qt.janela(q, borra=7)
    m = t.raios_foco(w, h, (0.52, 0.48), 130, 3, 0.46, (0.004, 0.020))
    bg = t.mistura(bg, np.array([0.20, 0.86, 0.78], np.float32), m * 0.60)
    return t.monta(q, bg, "quarto", {1: "decidido"})


def P01Q01(_q):
    """A casa, com uma só janela azul."""
    w, h = 1080, 860
    bg = t.vivo(t.fundo("casa-do-bit-noite-1", w, h, (0.12, 0.0, 0.80, 1.0)), 1.15)
    return t.clarao(bg, (0.375 * w, 0.415 * h), 0.12 * w, (0.35, 0.72, 1.0), 0.75)
