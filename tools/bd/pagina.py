"""Monta as páginas da BD: quadros recortados com moldura a tinta, balões, legendas e sons desenhados à mão."""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

from casa import CASA  # noqa: E402
LETRAS = CASA / "letras"
FALA, NARRA, SOM = LETRAS / "comicneue_ComicNeue-Bold.ttf", LETRAS / "comicneue_ComicNeue-BoldItalic.ttf", LETRAS / "bangers_Bangers-Regular.ttf"
TINTA, PAPEL, AMBAR = (14, 11, 22), (250, 246, 236), (255, 205, 66)
E = 2                                                       # tudo se desenha ao dobro e encolhe no fim


def linhas(texto, letra, largura):
    """Parte o texto em linhas equilibradas que caibam em `largura`."""
    def gulosa(maximo):
        out, atual = [], ""
        for palavra in texto.split():
            tenta = (atual + " " + palavra).strip()
            if letra.getlength(tenta) <= maximo or not atual:
                atual = tenta
            else:
                out.append(atual)
                atual = palavra
        return out + [atual]
    n = len(gulosa(largura))
    lo, hi = largura * 0.35, largura
    for _ in range(18):                                     # a largura mais pequena que dá o mesmo número de linhas
        meio = (lo + hi) / 2
        if len(gulosa(meio)) <= n and max(letra.getlength(x) for x in gulosa(meio)) <= meio:
            hi = meio
        else:
            lo = meio
    return gulosa(hi)


class Pagina:
    def __init__(self, w=1080, h=2340, papel=PAPEL):
        self.w, self.h = w, h
        self.im = Image.new("RGB", (w * E, h * E), papel)

    def _cola(self, cor, masc):
        self.im.paste(Image.new("RGB", self.im.size, cor), (0, 0), masc)

    def poligono(self, pts):
        m = Image.new("L", self.im.size, 0)
        ImageDraw.Draw(m).polygon([(x * E, y * E) for x, y in pts], fill=255)
        return m

    def quadro(self, img, pts, moldura=5, onde=None):
        """`img` (PIL ou nome) dentro do polígono `pts`; `onde`: canto de cima à esquerda da imagem na página."""
        if isinstance(img, str):
            img = Image.open(CASA / "quadros" / f"{img}.png").convert("RGB")
        x0, y0 = min(p[0] for p in pts), min(p[1] for p in pts)
        x1, y1 = max(p[0] for p in pts), max(p[1] for p in pts)
        ox, oy = onde or (x0, y0)
        w, h = img.size
        esc = max((x1 - ox) / w, (y1 - oy) / h) if onde is None else 1.0
        img = img.resize((round(w * esc * E), round(h * esc * E)), Image.LANCZOS)
        folha = Image.new("RGB", self.im.size, TINTA)
        folha.paste(img, (round(ox * E), round(oy * E)))
        self.im.paste(folha, (0, 0), self.poligono(pts))
        if moldura:
            d = ImageDraw.Draw(self.im)
            c = [(x * E, y * E) for x, y in pts]
            for a, b in zip(c, c[1:] + c[:1]):
                if (a[0] == b[0] and a[0] in (0, self.w * E)) or (a[1] == b[1] and a[1] in (0, self.h * E)):
                    continue                                # nas beiras da página o desenho sangra
                d.line([a, b], fill=TINTA, width=moldura * E)
            for x, y in c:
                r = moldura * E / 2
                d.ellipse([x - r, y - r, x + r, y + r], fill=TINTA)
        return self

    def figura(self, nome, onde, corta=None, escala=1.0):
        """A figura solta por cima da moldura (o que salta fora do quadro). `corta`: polígono onde pode aparecer."""
        f = Image.open(CASA / "quadros" / f"{nome}_fig.png")
        f = f.resize((round(f.size[0] * E * escala), round(f.size[1] * E * escala)), Image.LANCZOS)
        folha = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        folha.paste(f, (round(onde[0] * E), round(onde[1] * E)))
        a = folha.split()[3]
        if corta:
            a = Image.fromarray(np.minimum(np.asarray(a), np.asarray(self.poligono(corta))))
        self.im.paste(folha.convert("RGB"), (0, 0), a)
        return self

    def _recorte(self, masc, cor, grosso, sombra=None, fio=None):
        """Uma forma cheia com contorno a tinta, a partir da máscara (L)."""
        a = np.asarray(masc) > 127
        ys, xs = np.where(a)
        f = int(grosso * E + 24)
        y0, y1, x0, x1 = max(0, ys.min() - f), min(a.shape[0], ys.max() + f), max(0, xs.min() - f), min(a.shape[1], xs.max() + f)
        b = a[y0:y1, x0:x1]
        d = nd.distance_transform_edt(~b)
        fora = np.clip(grosso * E + 0.5 - d, 0, 1)
        dentro = np.clip(1.0 - d, 0, 1)
        peca = np.asarray(self.im.crop((x0, y0, x1, y1)), np.float32)
        if sombra:
            s = nd.shift(fora, (sombra * E, sombra * E), order=1) * 0.42
            peca = peca * (1 - s[..., None]) + np.array(TINTA, np.float32) * s[..., None]
        peca = peca * (1 - fora[..., None]) + np.array(TINTA, np.float32) * fora[..., None]
        peca = peca * (1 - dentro[..., None]) + np.array(cor, np.float32) * dentro[..., None]
        if fio:                                             # um fio de cor por dentro do contorno
            r = nd.distance_transform_edt(b)
            f = np.clip(1.6 * E + 0.5 - np.abs(r - 5.5 * E), 0, 1)[..., None]
            peca = peca * (1 - f) + np.array(fio, np.float32) * f
        self.im.paste(Image.fromarray(peca.astype(np.uint8)), (x0, y0))

    def _texto(self, ls, letra, cx, cy, salto, cor=TINTA):
        d = ImageDraw.Draw(self.im)
        topo = cy - salto * len(ls) / 2
        for k, l in enumerate(ls):
            d.text((cx, topo + salto * (k + 0.5)), l, font=letra, fill=cor, anchor="mm")

    def balao(self, texto, cx, cy, largura=520, cauda=None, tam=38, tipo="fala", dobra=0.16):
        """Um balão com o texto centrado em (cx, cy). `cauda`: ponto da boca de quem fala. `tipo`: fala, grito, longe."""
        letra = ImageFont.truetype(str(FALA), tam * E)
        ls = linhas(texto.upper(), letra, largura * E)
        salto = tam * 1.10 * E
        tw, th = max(letra.getlength(l) for l in ls), salto * len(ls)
        a = tw / 2 + 34 * E + 0.05 * tw
        b = th / 2 + (26 if len(ls) > 1 else 24) * E
        cx, cy = cx * E, cy * E
        m = Image.new("L", self.im.size, 0)
        d = ImageDraw.Draw(m)
        n = 2.0 / 2.7
        rs = np.random.RandomState(len(texto) * 7 + int(cx))
        fases = rs.rand(3) * math.tau
        pts = []
        passos = 44 if tipo == "grito" else 180
        if tipo == "tele":
            n = 2.0 / 7.0
        for k in range(passos):
            t = math.tau * k / passos
            c, s = math.cos(t), math.sin(t)
            r = 1 + 0.006 * math.sin(3 * t + fases[0]) + 0.005 * math.sin(5 * t + fases[1])      # não é de compasso
            if tipo == "grito":                             # bicos para fora, uns maiores do que outros
                r *= (1.13 + 0.13 * rs.rand()) if k % 2 else 0.98
            pts.append((cx + a * r * math.copysign(abs(c) ** n, c), cy + b * r * math.copysign(abs(s) ** n, s)))
        d.polygon(pts, fill=255)
        if cauda:
            tx, ty = cauda[0] * E, cauda[1] * E
            ang = math.atan2(ty - cy, tx - cx)
            ex, ey = cx + a * 0.80 * math.cos(ang), cy + b * 0.80 * math.sin(ang)
            if abs(math.sin(ang)) * a > abs(math.cos(ang)) * b * 0.4:                              # sai por baixo ou por cima
                ex = max(cx - a * 0.62, min(cx + a * 0.62, cx + (tx - cx) * 0.42))
                ey = cy + math.copysign(b * 0.72, ty - cy)
            dx, dy = tx - ex, ty - ey
            L = math.hypot(dx, dy) + 1e-6
            nx, ny = -dy / L, dx / L
            g = 23 * E
            cxm, cym = (ex + tx) / 2 + nx * L * dobra, (ey + ty) / 2 + ny * L * dobra
            def curva(p, q):
                return [((1 - u) ** 2 * p[0] + 2 * u * (1 - u) * cxm + u * u * q[0], (1 - u) ** 2 * p[1] + 2 * u * (1 - u) * cym + u * u * q[1]) for u in [k / 16 for k in range(17)]]
            c1 = curva((ex + nx * g, ey + ny * g), (tx, ty))
            c2 = curva((ex - nx * g, ey - ny * g), (tx, ty))
            if tipo == "tele":
                k = lambda u, v: (ex + dx * u + nx * v, ey + dy * u + ny * v)
                d.polygon([k(-0.1, g), k(0.55, g * 0.2), k(0.50, g * 1.0), (tx, ty), k(0.42, -g * 0.15), k(0.48, -g * 0.9), k(-0.1, -g)], fill=255)
            else:
                d.polygon(c1 + c2[::-1], fill=255)
        cor, fio, tinta = {"sombra": ((22, 13, 36), (164, 92, 255), (240, 230, 255)), "tele": ((214, 255, 244), (46, 190, 160), TINTA),
                           "rubro": ((38, 12, 18), (255, 74, 86), (255, 232, 230))}.get(tipo, ((255, 255, 252), None, TINTA))
        self._recorte(m, cor, 4.2, sombra=5, fio=fio)
        self._texto(ls, letra, cx, cy + 2 * E, salto, tinta)
        return self

    @staticmethod
    def mede(texto, largura, tam=38, tipo="fala"):
        """Metade da largura e da altura que um balão com este texto ocupa."""
        letra = ImageFont.truetype(str(FALA), tam * E)
        ls = linhas(texto.upper(), letra, largura * E)
        tw, th = max(letra.getlength(l) for l in ls), tam * 1.10 * E * len(ls)
        k = 1.20 if tipo == "grito" else 1.0
        return (tw / 2 + 34 * E + 0.05 * tw) / E * k, (th / 2 + (26 if len(ls) > 1 else 24) * E) / E * k

    @staticmethod
    def mede_legenda(texto, largura=460, tam=34):
        letra = ImageFont.truetype(str(NARRA), tam * E)
        ls = linhas(texto.upper(), letra, largura * E)
        return max(letra.getlength(l) for l in ls) / E + 44, tam * 1.12 * len(ls) + 26

    def legenda(self, texto, x, y, largura=460, tam=34, cor=AMBAR, ancora="esq", inclina=-1.2):
        """A caixa de quem narra, amarela, um nada torta."""
        letra = ImageFont.truetype(str(NARRA), tam * E)
        ls = linhas(texto.upper(), letra, largura * E)
        salto = tam * 1.12 * E
        tw, th = max(letra.getlength(l) for l in ls), salto * len(ls)
        w, h = tw + 44 * E, th + 26 * E
        x, y = x * E, y * E
        if ancora == "dir":
            x -= w
        elif ancora == "meio":
            x -= w / 2
        t = math.tan(math.radians(inclina))
        c = [(x, y), (x + w, y + w * t), (x + w + 3 * E, y + h + w * t), (x - 2 * E, y + h)]
        m = Image.new("L", self.im.size, 0)
        ImageDraw.Draw(m).polygon(c, fill=255)
        self._recorte(m, cor, 4.0, sombra=5)
        fx = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(fx)
        for k, l in enumerate(ls):
            d.text((x + 22 * E, y + 13 * E + salto * (k + 0.5) + w * t / 2), l, font=letra, fill=TINTA + (255,), anchor="lm")
        self.im.paste(fx, (0, 0), fx)
        return self

    def som(self, texto, cx, cy, tam=150, ang=-8, cor=(255, 214, 64), base=(255, 96, 40), contorno=9, espaca=2, sombra=(120, 20, 40)):
        """Um som desenhado: letras gordas em degradê, contorno a tinta e uma sombra de cor."""
        letra = ImageFont.truetype(str(SOM), tam * E)
        larg = sum(letra.getlength(c) + espaca * E for c in texto)
        W, H = int(larg + 120 * E), int(tam * 1.9 * E)
        m = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(m)
        x = 60 * E
        for k, c in enumerate(texto):
            d.text((x, H / 2 + math.sin(k * 1.7) * tam * 0.045 * E), c, font=letra, fill=255, anchor="lm")
            x += letra.getlength(c) + espaca * E
        m = m.rotate(-ang, resample=Image.BICUBIC, expand=True)
        a = np.asarray(m, np.float32) / 255
        dist = nd.distance_transform_edt(a < 0.5)
        fora = np.clip(contorno * E + 0.5 - dist, 0, 1)
        h, w = a.shape
        alto = np.linspace(0, 1, h)[:, None, None]
        q0, q1 = np.array(cor, np.float32), np.array(base, np.float32)
        faixa = np.clip((alto - 0.30) / 0.40, 0, 1)
        tinta = q0 * (1 - faixa) + q1 * faixa
        x0, y0 = int(cx * E - w / 2), int(cy * E - h / 2)
        cx0, cy0, cx1, cy1 = max(0, x0), max(0, y0), min(self.im.size[0], x0 + w), min(self.im.size[1], y0 + h)
        sl = (slice(cy0 - y0, cy1 - y0), slice(cx0 - x0, cx1 - x0))
        peca = np.asarray(self.im.crop((cx0, cy0, cx1, cy1)), np.float32)
        s = nd.shift(fora, (contorno * 1.1 * E, contorno * 1.1 * E), order=1)[sl][..., None]
        peca = peca * (1 - s) + np.array(sombra, np.float32) * s
        f = fora[sl][..., None]
        peca = peca * (1 - f) + np.array(TINTA, np.float32) * f
        i = a[sl][..., None]
        peca = peca * (1 - i) + np.broadcast_to(tinta, (h, w, 3))[sl] * i
        self.im.paste(Image.fromarray(np.clip(peca, 0, 255).astype(np.uint8)), (cx0, cy0))
        return self

    @staticmethod
    def acento(nome):
        """Um acento nas primeiras letras empurra o título para baixo, para não riscar a etiqueta."""
        return 24 if any(letra in "ÁÉÍÓÚÂÊÔ" for letra in nome[:4]) else 0

    def titulo(self, capitulo, nome, x=44, y=60, tam=132):
        """O título do capítulo por cima do primeiro quadro."""
        letra = ImageFont.truetype(str(NARRA), 32 * E)
        w = letra.getlength(capitulo) + 36 * E
        m = Image.new("L", self.im.size, 0)
        c = [(x * E, y * E), (x * E + w, (y - 6) * E), (x * E + w - 8 * E, (y + 42) * E), ((x - 6) * E, (y + 48) * E)]
        ImageDraw.Draw(m).polygon(c, fill=255)
        self._recorte(m, AMBAR, 4)
        ImageDraw.Draw(self.im).text((x * E + w / 2 - 4 * E, (y + 21) * E), capitulo, font=letra, fill=TINTA, anchor="mm")
        lt = ImageFont.truetype(str(SOM), tam * E)
        larg = lt.getlength(nome) / E
        self.som(nome, x + larg / 2 + 8, y + 58 + tam * 0.52 + self.acento(nome), tam, -3, (255, 255, 255), (214, 240, 255), 8, 3, (214, 52, 58))
        return self

    def salva(self, nome):
        p = CASA / "paginas"
        p.mkdir(exist_ok=True)
        im = self.im.resize((self.w, self.h), Image.LANCZOS)
        im.save(p / f"{nome}.png")
        im.save(p / f"{nome}.webp", quality=90, method=6)
        print("PAGINA", nome, (p / f"{nome}.webp").stat().st_size // 1024, "KB")
        return im
