"""A tinta do quarto do BIT: a madeira da bancada, a janela pintada e o que se vê nos ecrãs do telemóvel e do portátil."""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

import tinta as t
from casa import CASA

TAMPO = 0.80
MENTA, SOL, NOITE = (150, 255, 226), (255, 205, 66), (9, 20, 34)
FONTES = Path(__file__).resolve().parents[2] / "fonts"
t.LUZES["quarto"] = dict(luz=(1.16, 0.93, 0.66), meio=(0.62, 0.54, 0.66), sombra=(0.23, 0.21, 0.42), recorte=(0.42, 0.76, 1.0), chao=(0.07, 0.05, 0.10))
t.LUZES["portatil"] = dict(luz=(0.78, 0.96, 1.20), meio=(0.42, 0.50, 0.80), sombra=(0.17, 0.17, 0.36), recorte=(1.0, 0.68, 0.34), chao=(0.07, 0.05, 0.10))


def reduz(q, a):
    return np.asarray(Image.fromarray(a.astype(np.float32)).resize((q["info"]["w"], q["info"]["h"]), Image.BOX))


def janela(q, caixa=(0.40, 0.0, 0.82, 0.485), borra=3.0, claro=1.0, sat=1.18):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.vivo(t.fundo("casa-do-bit-noite-2", w, h, caixa), sat)
    if borra:
        bg = t.nd.gaussian_filter(bg, (borra, borra, 0))
    return np.clip(bg * claro, 0, 1)


def mesa(q, bg, azul=None, de_costas=False):
    """O tampo de madeira: veios, a poça de luz do candeeiro e, em `azul` (x, z), a do portátil."""
    X, Z, d = t.solo(q, TAMPO)
    m = reduz(q, q["ob"] == 200)
    fundo = float(np.max(Z[m > 0.5])) if (m > 0.5).any() else 1.06                    # por baixo da bancada não se vê o cenário
    bg = bg if de_costas else np.where(((d > 0) & (Z > fundo))[..., None], np.array([0.055, 0.045, 0.075], np.float32), bg)
    xl, _, zl = (q["info"].get("candeeiro") or [None, [-0.66, 1.3, 0.62]])[1]
    n = t.mapa_ruido(X * 0.22, Z * 1.6, 1.0, 4)
    fino = t.mapa_ruido(X * 0.10, Z * 5.0, 1.0, 9)
    veio = np.abs(((Z * 13 + n * 2.6) % 1.0) - 0.5) * 2
    escura, clara = np.array([0.20, 0.105, 0.085], np.float32), np.array([0.42, 0.235, 0.135], np.float32)
    cor = t.mistura(np.broadcast_to(escura, X.shape + (3,)), np.broadcast_to(clara, X.shape + (3,)), np.clip(0.25 + 0.75 * n * veio + 0.18 * (fino - 0.5), 0, 1))
    risco = t.suave(0.14, 0.04, veio) * t.suave(0.40, 0.62, fino)
    cor = t.mistura(cor, t.TINTA * 0.9 + cor * 0.25, risco * 0.55)
    poca = np.exp(-(((X - xl) / 0.95) ** 2 + ((Z - zl) / 0.75) ** 2))
    cor = cor * (0.55 + 1.15 * poca[..., None]) + poca[..., None] * np.array([0.34, 0.19, 0.06], np.float32)
    if azul is not None:
        b = np.exp(-(((X - azul[0]) / 0.42) ** 2 + ((Z - azul[1]) / 0.30) ** 2))
        cor = cor + b[..., None] * np.array([0.05, 0.16, 0.26], np.float32)
    return t.mistura(bg, np.clip(cor, 0, 1), m)


def aceso(out, q, forca=0.85):
    """O clarão do candeeiro."""
    if "candeeiro" not in q["info"]:
        return out
    x, y = t.px(q, q["info"]["candeeiro"][0])
    w = q["info"]["w"]
    out = t.clarao(out, (x, y), 0.34 * w, (1.0, 0.70, 0.32), 0.55 * forca)
    return t.clarao(out, (x, y), 0.10 * w, (1.0, 0.92, 0.66), 0.55 * forca)


def cola(out, q, nome, imagem, brilho=0.35, cor=(0.35, 0.95, 0.85)):
    """Põe uma imagem no ecrã `nome`, em perspetiva, só onde o ecrã se vê."""
    i = q["info"]
    if nome not in i.get("ecras", {}):
        return out
    w, h, e = i["w"], i["h"], 2
    alvo = [(x * w * e, y * h * e) for x, y in i["ecras"][nome]]
    W, H = imagem.size
    fonte = [(0, 0), (W, 0), (W, H), (0, H)]
    A, b = [], []
    for (x, y), (u, v) in zip(alvo, fonte):
        A += [[x, y, 1, 0, 0, 0, -u * x, -u * y], [0, 0, 0, x, y, 1, -v * x, -v * y]]
        b += [u, v]
    k = np.linalg.solve(np.array(A, float), np.array(b, float))
    im = imagem.convert("RGB").transform((w * e, h * e), Image.PERSPECTIVE, tuple(k), Image.BICUBIC).resize((w, h), Image.BOX)
    im = np.asarray(im, np.float32) / 255
    visto = (q["ob"] == i["ob"][nome]) & (q["ma"] % 32 == t.P["glow"])
    visto = t.nd.binary_erosion(visto, iterations=max(1, int(q["esc"])))
    m = reduz(q, visto)
    out = t.mistura(out, im, m)
    if brilho:
        out = t.ecra_soma(out, t.nd.gaussian_filter(m, 0.022 * w)[..., None] * np.array(cor, np.float32) * brilho * (1 - 0.75 * m[..., None]))
    return out


# ---------------------------------------------------------------------------------------------------------------------
# O que os ecrãs mostram
# ---------------------------------------------------------------------------------------------------------------------
def letra(tam, forte=True):
    return ImageFont.truetype(str(CASA / "letras" / ("bangers_Bangers-Regular.ttf" if forte else "comicneue_ComicNeue-Bold.ttf")), tam)


def retrato(lado):
    im = Image.open(CASA / "quadros" / "c02-RETRATO.png").convert("RGB").resize((lado, lado), Image.LANCZOS)
    m = Image.new("L", (lado * 2, lado * 2), 0)
    ImageDraw.Draw(m).ellipse((0, 0, lado * 2, lado * 2), fill=255)
    return im, m.resize((lado, lado), Image.LANCZOS)


def onda(d, x0, x1, y, alto, semente, cor):
    r = np.random.RandomState(semente)
    n = 26
    for k in range(n):
        x = x0 + (x1 - x0) * (k + 0.5) / n
        a = alto * (0.12 + 0.88 * r.rand() ** 1.3) * math.sin(math.pi * (k + 0.5) / n) ** 0.7
        d.rounded_rectangle((x - 5, y - a, x + 5, y + a), 5, fill=cor)


def tela_tele(modo="chamada", semente=1):
    """O telemóvel: `contacto` (antes de ligar) ou `chamada` (em alta-voz)."""
    W, H = 456, 972
    im = Image.new("RGB", (W, H), NOITE)
    d = ImageDraw.Draw(im)
    for y in range(H):
        k = y / H
        d.line((0, y, W, y), fill=(int(12 + 10 * k), int(58 - 26 * k), int(66 - 14 * k)))
    d.text((W / 2, 52), "21:16", font=letra(40, False), fill=(200, 236, 230), anchor="mm")
    lado = 270
    foto, m = retrato(lado)
    d.ellipse((W / 2 - lado / 2 - 10, 120 - 10, W / 2 + lado / 2 + 10, 120 + lado + 10), fill=MENTA)
    im.paste(foto, (int(W / 2 - lado / 2), 120), m)
    d.text((W / 2, 466), "BATIDA", font=letra(118), fill=(255, 255, 255), anchor="mm")
    if modo == "contacto":
        d.rounded_rectangle((60, 610, W - 60, 790), 90, fill=(52, 214, 128))
        d.text((W / 2, 700), "LIGAR", font=letra(110), fill=(6, 40, 26), anchor="mm")
    else:
        d.text((W / 2, 556), "alta-voz", font=letra(44, False), fill=MENTA, anchor="mm")
        onda(d, 36, W - 36, 690, 96, semente, MENTA)
        d.ellipse((W / 2 - 62, 820, W / 2 + 62, 944), fill=(238, 70, 72))
        d.rounded_rectangle((W / 2 - 34, 872, W / 2 + 34, 892), 9, fill=(255, 255, 255))
    return im


def tela_contas():
    """O portátil antes da notícia: as contas às propinas."""
    im = Image.new("RGB", (1000, 624), (214, 238, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 1000, 84), fill=(44, 92, 168))
    d.text((36, 44), "PROPINAS", font=letra(66), fill=(255, 255, 255), anchor="lm")
    for k, (a, b) in enumerate((("Prazo", "dia 30"), ("Valor", "800"), ("Saldo", "0"))):
        y = 176 + 132 * k
        d.text((60, y), a, font=letra(74, False), fill=(30, 44, 80), anchor="lm")
        d.text((940, y), b, font=letra(96), fill=(214, 52, 58) if k == 2 else (30, 44, 80), anchor="rm")
        d.line((50, y + 62, 950, y + 62), fill=(140, 170, 210), width=5)
    return im


def tela_taca():
    """A notícia: o estádio, o sol da Taça e as inscrições abertas."""
    W, H = 1500, 936
    im = Image.open(CASA / "fundos" / "estadio-noite-1.jpg").convert("RGB")
    k = max(W / im.width, H / im.height) * 1.02
    im = im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)
    im = im.crop(((im.width - W) // 2, im.height - H, (im.width - W) // 2 + W, im.height))
    d = ImageDraw.Draw(im, "RGBA")
    for y in range(H):
        d.line((0, y, W, y), fill=(6, 12, 40, int(165 * max(0, 1 - y / 520))))
    d.polygon([(0, 0), (430, 0), (396, 92), (0, 92)], fill=(238, 60, 66, 255))
    d.text((26, 48), "EM DIRETO", font=letra(74), fill=(255, 255, 255), anchor="lm")

    def gordo(xy, texto, tam, cor, fora=9):
        d.text(xy, texto, font=letra(tam), fill=cor, anchor="mm", stroke_width=fora, stroke_fill=(14, 11, 22))
    gordo((W / 2, 210), "TAÇA", 190, SOL)
    gordo((W / 2, 372), "CHARGE ARENA", 186, (255, 255, 255))
    d.polygon([(0, 744), (W, 712), (W, 892), (0, 916)], fill=(14, 20, 44, 236))
    d.text((W / 2, 814), "INSCRIÇÕES ABERTAS", font=letra(150), fill=MENTA, anchor="mm")
    return im


def assobio(out, q, onde, forca=1.0, n=3, raio=0.05, cor=(0.62, 1.0, 0.90)):
    """Os arcos do som a sair do telemóvel."""
    w, h = q["info"]["w"], q["info"]["h"]
    x0, y0 = onde
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    r, a = np.hypot(xx - x0, yy - y0), np.degrees(np.arctan2(yy - y0, xx - x0))
    for k in range(n):
        R = (raio + 0.035 * k) * w
        lado = np.clip(1 - np.abs((np.abs(a + 90) % 360) - 0) / 46, 0, 1) ** 0.5
        out = t.mistura(out, np.array(cor, np.float32), np.clip(3.4 - np.abs(r - R), 0, 1) * lado * forca * (1 - 0.22 * k))
    return out


assert ImageFilter
