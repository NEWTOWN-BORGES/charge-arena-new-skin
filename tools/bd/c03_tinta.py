"""A tinta do capítulo 3 · O TREINO: circuito, raios, estouros e cúpulas."""
import math

import numpy as np
from PIL import Image, ImageDraw

import tinta as t

AURORA = ("circuito-aurora-dia-1", "circuito-aurora-dia-2", "circuito-aurora-dia-3")
CIANO, CORAL = (0.20, 0.92, 1.0), (1.0, 0.24, 0.30)


def proj(q, P):
    """Um ponto da cena (Godot) em pixéis do quadro; o terceiro valor é a distância à câmara."""
    i = q["info"]
    e = np.array(i["camara"], float)
    v = np.array(P, float) - np.array(i["olho"], float)
    z = max(-(v @ e[2]), 0.02)
    k = i["lente"] / 36.0 * i["w"] / z
    return i["w"] / 2 + (v @ e[0]) * k, i["h"] / 2 - (v @ e[1]) * k, z


def _tela(w, h, f=3):
    im = Image.new("L", (w * f, h * f), 0)
    return im, ImageDraw.Draw(im), f


def _poli(w, h, pts, f=3):
    im, d, f = _tela(w, h, f)
    d.polygon([(x * f, y * f) for x, y in pts], fill=255)
    return np.asarray(im.resize((w, h), Image.LANCZOS), np.float32) / 255


def rajada(out, de, para, cor=CIANO, r=(17, 17), semente=1, salta=0.0, fim=0.0, longo=8.8, vao=2.9):
    """Uma rajada à Guerra das Estrelas: dardos de luz curtos, uns atrás dos outros, de `de` até `para` (pontos do quadro).
    `r`: a grossura dos dardos no princípio e no fim do caminho, que é o que lhes dá a perspetiva; `salta` e `fim`: quanto do
    caminho fica livre em cada ponta. Os dardos têm `longo` grossuras de comprimento e `vao` de intervalo."""
    h, w, _ = out.shape
    A, B = np.array(de, float), np.array(para, float)
    L = float(np.hypot(*(B - A)))
    u = (B - A) / L
    n = np.array([-u[1], u[0]])
    alea = np.random.default_rng(semente)
    dardos, rastos = [], []
    s = salta
    while True:
        k = s / L
        g = (r[0] * (1 - k) + r[1] * k) * alea.uniform(0.94, 1.06)
        e = min(s + g * longo, L - fim)
        if e - s < g * 2.6:
            break
        torto = n * alea.uniform(-0.35, 0.35) * g           # não vão todos pela mesma linha
        dardos.append((A + u * s + torto, A + u * e + torto, g))
        antes = max(salta * 0.6, s - g * vao * 1.7)
        rastos.append((A + u * antes + torto, A + u * s + torto, g))
        s = e + g * vao * alea.uniform(0.85, 1.15)
    ang = math.atan2(u[1], u[0])

    def forma(p, f, g, m, mais):
        rf, ra = g * m + mais, g * m * 0.60 + mais           # a ponta redonda e larga, a cauda mais fina
        ponta = [f - u * rf * 1.2 + u * rf * 1.4 * math.cos(v) + n * rf * math.sin(v) for v in np.linspace(-math.pi / 2, math.pi / 2, 13)]
        atras = [p + u * ra * 0.8 - u * ra * math.cos(v) - n * ra * math.sin(v) for v in np.linspace(-math.pi / 2, math.pi / 2, 11)]
        return [tuple(x) for x in ponta + atras]

    def m(lista):
        return np.maximum.reduce([_poli(w, h, p) for p in lista]) if lista else np.zeros((h, w), np.float32)
    c = np.array(cor, np.float32)
    corpo = m([forma(p, f, g, 1.0, 0.0) for p, f, g in dardos])
    luz = t.nd.gaussian_filter(corpo, max(r) * 1.05) * 1.7
    out = t.ecra_soma(out, np.clip(luz, 0, 1)[..., None] * c * 0.95)
    traco = m([[tuple(p), tuple(f + n * g * 0.46), tuple(f - n * g * 0.46)] for p, f, g in rastos])
    out = t.mistura(out, c * 0.45 + 0.55, traco * 0.72)
    out = t.mistura(out, t.TINTA, m([forma(p, f, g, 1.0, 5.0) for p, f, g in dardos]) * 0.95)
    out = t.mistura(out, c, corpo)
    return t.mistura(out, np.ones(3, np.float32), m([forma(p + u * g * 0.55, f - u * g * 0.45, g, 0.48, 0.0) for p, f, g in dardos]))


def borda(q, de, para, sobra=70):
    """O ponto onde a linha que passa por `de` e `para` sai do quadro, um pouco para lá da beira."""
    w, h = q["info"]["w"], q["info"]["h"]
    dx, dy = para[0] - de[0], para[1] - de[1]
    k = min([((w + sobra if dx > 0 else -sobra) - de[0]) / dx if dx else 1e9, ((h + sobra if dy > 0 else -sobra) - de[1]) / dy if dy else 1e9])
    return de[0] + dx * k, de[1] + dy * k


def estrela(cx, cy, r, n, semente, funda=0.52):
    s = np.random.default_rng(semente)
    pts = []
    for k in range(n * 2):
        a = math.pi * k / n + s.uniform(-0.07, 0.07)
        q = r * (s.uniform(0.82, 1.18) if k % 2 == 0 else funda * s.uniform(0.85, 1.1))
        pts.append((cx + math.cos(a) * q, cy + math.sin(a) * q))
    return pts


def estouro(out, c, r, semente=3, cores=((1.0, 0.45, 0.16), (1.0, 0.80, 0.24), (1.0, 0.98, 0.86))):
    """A estrela do choque, em três cores chapadas e com contorno."""
    h, w, _ = out.shape
    out = t.clarao(out, c, r * 1.7, cores[1], 0.75)
    for k, (f, n) in enumerate(((1.0, 13), (0.74, 11), (0.46, 9))):
        pts = estrela(c[0], c[1], r * f, n, semente + k)
        if k == 0:
            out = t.mistura(out, t.TINTA, np.clip(t.nd.maximum_filter(_poli(w, h, pts), 11), 0, 1) * 0.95)
        out = t.mistura(out, np.array(cores[k], np.float32), _poli(w, h, pts))
    return out


def fumo(out, c, r, n=9, semente=5, cor=(0.86, 0.84, 0.88), alfa=0.95):
    """Uma nuvem de pó, às bolas, com sombra de um lado."""
    h, w, _ = out.shape
    s = np.random.default_rng(semente)
    bolas = [(c[0] + s.uniform(-1, 1) * r * 1.5, c[1] + s.uniform(-0.55, 0.35) * r, r * s.uniform(0.34, 0.62)) for _ in range(n)]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.min([np.hypot(xx - x, yy - y) - k for x, y, k in bolas], 0)
    luz = np.min([np.hypot(xx - x + k * 0.22, yy - y + k * 0.26) - k * 0.80 for x, y, k in bolas], 0)
    out = t.mistura(out, t.TINTA, np.clip(4.5 - d, 0, 1) * alfa)
    out = t.mistura(out, np.array(cor, np.float32) * 0.74, np.clip(0.5 - d, 0, 1) * alfa)
    return t.mistura(out, np.array(cor, np.float32), np.clip(0.5 - luz, 0, 1) * alfa)


def cupula(out, q, baliza, alto=1.75, funda=1.15, batida=None, partida=False, semente=4):
    """A defesa da baliza: uma cúpula de luz em favos entre os dois postes. `batida`: o ponto por onde entrou a bala."""
    centro, eixo, meia, cor = baliza
    h, w, _ = out.shape
    c, u = np.array(centro, float), np.array(eixo, float)
    f = np.array([-u[2], 0, u[0]])
    cor = np.clip(np.array(t.hexa(cor), np.float32) * 1.0, 0, 1)
    P = lambda a, b: c + u * meia * math.cos(a) * math.cos(b) - f * -funda * math.sin(b) * 0.0 + np.array([0, 1, 0]) * alto * math.sin(a) + f * funda * math.sin(b) * math.sin(a)
    borda = [proj(q, P(math.pi * k / 40, 0))[:2] for k in range(41)]
    chao = [proj(q, c + u * meia * (1 - 2 * k / 10))[:2] for k in range(11)]
    dentro = _poli(w, h, borda + chao[::-1][:0])
    linhas, d, e = _tela(w, h, 2)
    # Favos: hexágonos numa folha enrolada na cúpula.
    passo = 0.155
    sorte = np.random.default_rng(semente)
    lim = 1.12
    for j in range(-1, 14):
        for i in range(-9, 10):
            X, Y = (i + (j % 2) * 0.5) * passo * 1.732, j * passo * 1.5
            pts = []
            for k in range(7):
                x, y = X + passo * math.sin(math.pi * k / 3), Y + passo * math.cos(math.pi * k / 3)
                r2 = x * x + y * y
                if r2 > lim or y < -0.02:
                    pts = []
                    break
                pts.append(c + u * meia * x + np.array([0, alto * y, 0]) + f * funda * math.sqrt(max(0.0, 1 - min(r2, 1.0))))
            if len(pts) < 7 or (partida and sorte.random() < 0.42):
                continue
            pp = [proj(q, p)[:2] for p in pts]
            d.line([(x * e, y * e) for x, y in pp], fill=255, width=5)
    L = np.asarray(linhas.resize((w, h), Image.LANCZOS), np.float32) / 255
    arco, d, e = _tela(w, h, 2)
    d.line([(x * e, y * e) for x, y in borda], fill=255, width=16, joint="curve")
    B = np.asarray(arco.resize((w, h), Image.LANCZOS), np.float32) / 255
    if partida:
        out = t.mistura(out, cor, dentro * 0.20)
    else:
        out = t.mistura(out, cor, dentro * 0.40)
    out = t.mistura(out, np.clip(cor * 0.5 + 0.5, 0, 1), L * (0.75 if not partida else 0.6))
    out = t.mistura(out, t.TINTA, np.clip(t.nd.maximum_filter(B, 7) - B, 0, 1) * (0.8 if not partida else 0.0))
    out = t.mistura(out, np.clip(cor * 0.4 + 0.6, 0, 1), B * (1.0 if not partida else 0.35))
    if batida is not None:
        x, y, _ = proj(q, batida)
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        r = np.hypot(xx - x, (yy - y))
        for k, R in enumerate((60, 110, 170, 240)):
            out = t.mistura(out, np.array([1.0, 1.0, 1.0], np.float32), np.clip(5.0 - k - np.abs(r - R), 0, 1) * dentro * (0.95 - 0.18 * k))
    return out


def lascas(out, q, centro, n=26, raio_=1.7, cor=(1.0, 0.45, 0.50), semente=6):
    """A cúpula em cacos: triângulos de luz a voar."""
    h, w, _ = out.shape
    s = np.random.default_rng(semente)
    x0, y0, z = proj(q, centro)
    k = q["info"]["lente"] / 36.0 * w / z
    for _ in range(n):
        a, r = s.uniform(0, 2 * math.pi), s.uniform(0.35, 1.0) * raio_ * k
        x, y, g, m = x0 + math.cos(a) * r, y0 + math.sin(a) * r * 0.8, s.uniform(0, 6.28), s.uniform(0.07, 0.20) * k
        pts = [(x + math.cos(g + d) * m * f, y + math.sin(g + d) * m * f) for d, f in ((0, 1.3), (2.2, 0.8), (4.0, 0.7))]
        p = _poli(w, h, pts)
        out = t.mistura(out, t.TINTA, np.clip(t.nd.maximum_filter(p, 7), 0, 1) * 0.9)
        out = t.mistura(out, np.clip(np.array(cor, np.float32) * s.uniform(0.75, 1.1) + 0.10, 0, 1), p)
    return out


def pista(q, vista=2, caixa=None, ate=-14.0, **m):
    """O circuito atrás e o asfalto em perspetiva por baixo."""
    bg = t.encosta(q, AURORA[vista - 1], ate, caixa, **{**dict(pe=0.62, largura=1.1, meio=0.5), **m})
    return t.rua(q, bg, "dia", ate, faixas=((-3.2, 0.13), (3.0, 0.13)))


def ceu(q, vista, caixa, desfoca=2.0, sat=1.12):
    w, h = q["info"]["w"], q["info"]["h"]
    return t.nd.gaussian_filter(t.vivo(t.fundo(AURORA[vista - 1], w, h, caixa), sat), (desfoca, desfoca, 0))


def P01Q01(q):
    return t.monta(q, ceu(q, 2, (0.10, 0.0, 0.92, 1.0), 0.0), "dia", {1: "semicerrado", 2: "contente"})


def P01Q02(q):
    bg = pista(q, 3, pe=0.66, largura=1.15, meio=0.45)
    return t.monta(q, bg, "dia", {2: "decidido"}, sombra=0.55, entre=lambda o, q: cupula(o, q, q["info"]["baliza"][0]))


def P02Q01(q):
    return t.monta(q, ceu(q, 2, (0.36, 0.0, 0.80, 0.62), 3.0), "dia", {1: "decidido"})


def P02Q02(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.arrasta(ceu(q, 3, (0.0, 0.0, 0.95, 0.96), 0.0, 1.18), 70, -8)
    m = t.riscas(w, h, 70, 6, (0.0, 1.0), esp=(1, 6), angulo=-8)
    bg = t.mistura(bg, np.ones(3, np.float32), m * 0.55)
    out = t.monta(q, bg, "dia", {1: "severo"}, sombra=0.5)
    a, b = q["info"]["tiro"]
    x, y, _ = proj(q, a)
    out = rajada(out, (x, y), borda(q, (x, y), proj(q, b)), r=(15, 19), salta=80)
    return estouro(out, (x, y), 66, 7, ((0.10, 0.62, 0.92), (0.45, 0.95, 1.0), (1.0, 1.0, 1.0)))


def _choque(q, vista, cor, veio, caixa=None, r=235, semente=3, partida=False, **m):
    bg = pista(q, vista, **m)
    out = t.monta(q, bg, "dia", {}, sombra=0.55, entre=lambda o, q: cupula(o, q, q["info"]["baliza"][0]))
    alvo = q["info"]["alvo"]
    x, y, _ = proj(q, alvo)
    h, w, _ = out.shape
    fr = t.raios_foco(w, h, (x / w, y / h), 90, semente, 0.40, (0.003, 0.014))
    fora = t.suave(0.25, 0.75, np.hypot((np.mgrid[0:h, 0:w][1] - x) / w, (np.mgrid[0:h, 0:w][0] - y) / h))
    out = t.mistura(out, np.ones(3, np.float32), fr * 0.60 * fora)
    out = fumo(out, (x, y + 70), 150, 9, semente)
    out = estouro(out, (x, y), r, semente)
    # Os destroços ficam por cima da estrela.
    pre = q["figura"]
    ob = np.asarray(Image.fromarray((q["ob"] == 13).astype(np.float32)).resize((w, h), Image.BOX))
    out = out * (1 - ob[..., None] * pre[..., 3:]) + pre[..., :3] * ob[..., None] * pre[..., 3:]
    return rajada(out, borda(q, (x, y), veio), (x, y), cor, (29, 14), semente, fim=14)


def P02Q03(q):
    return _choque(q, 2, CIANO, (250, -60), semente=3, pe=0.60)


def P03Q01(q):
    bg = pista(q, 2, None, -26.0, pe=0.60, largura=1.02, meio=0.5)
    a, _ = q["info"]["tiro"]
    muro, fim = (3.5, 0.60, -6.2), (1.0, 0.74, -10.2)
    x, y, _ = proj(q, muro)

    def entre(o, q):                                        # o BIT está à frente: a bala passa-lhe por trás
        o = cupula(o, q, q["info"]["baliza"][0])
        p, f = proj(q, a), proj(q, fim)
        o = rajada(o, p[:2], (x, y), r=(14, 11), salta=30, fim=40)
        o = rajada(o, (x, y), f[:2], r=(11, 8), salta=46, fim=6)
        return estouro(o, (x, y), 62, 9, ((0.10, 0.62, 0.92), (0.45, 0.95, 1.0), (1.0, 1.0, 1.0)))
    return t.monta(q, bg, "dia", {2: "surpreso"}, sombra=0.55, entre=entre)


def P03Q02(q):
    bg = pista(q, 3, None, -16.0, pe=0.62, largura=1.1, meio=0.42)
    bola = (0.15, 0.86, 0.35)
    out = t.monta(q, bg, "dia", {}, sombra=0.55, entre=lambda o, q: cupula(o, q, q["info"]["baliza"][0], batida=bola))
    x, y, _ = proj(q, bola)
    out = rajada(out, (-80, y - 210), (x, y), r=(24, 14), fim=48)
    return estouro(out, (x, y), 96, 9, ((0.10, 0.62, 0.92), (0.45, 0.95, 1.0), (1.0, 1.0, 1.0)))


def P03Q03(q):
    bg = ceu(q, 3, (0.20, 0.0, 0.92, 0.95), 2.5)
    h, w, _ = bg.shape
    m = t.raios_foco(w, h, (0.5, 0.42), 80, 4, 0.55, (0.003, 0.012))
    bg = t.mistura(bg, np.ones(3, np.float32), m * 0.5)
    return fumo(t.monta(q, bg, "dia", {2: "assustado"}), (w * 0.12, h * 0.98), 170, 10, 7)


def P04Q01(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.arrasta(ceu(q, 2, (0.18, 0.0, 0.86, 1.0), 0.0, 1.18), 50, 10)
    bg = t.mistura(bg, np.ones(3, np.float32), t.riscas(w, h, 70, 8, (0.0, 1.0), esp=(1, 6), angulo=10) * 0.55)
    out = t.monta(q, bg, "dia", {1: "severo"}, sombra=0.5)
    a, b = q["info"]["tiro"]
    x, y, _ = proj(q, a)
    out = rajada(out, (x, y), borda(q, (x, y), proj(q, b)), r=(15, 21), salta=86)
    return estouro(out, (x, y), 72, 4, ((0.10, 0.62, 0.92), (0.45, 0.95, 1.0), (1.0, 1.0, 1.0)))


def P04Q02(q):
    return _choque(q, 3, CIANO, (690, -60), semente=12, r=250, pe=0.62, meio=0.4)


def P04Q03(q):
    bg = pista(q, 2, None, -16.0, pe=0.60, largura=1.05)
    c = (0.0, 0.95, 0.30)
    out = t.monta(q, bg, "dia", {}, sombra=0.55, entre=lambda o, q: cupula(o, q, q["info"]["baliza"][0], partida=True))
    x, y, _ = proj(q, c)
    h, w, _ = out.shape
    out = t.mistura(out, np.ones(3, np.float32), t.raios_foco(w, h, (x / w, y / h), 110, 5, 0.34, (0.003, 0.016)) * 0.70)
    out = lascas(out, q, c)
    out = estouro(out, (x, y), 215, 15, ((0.10, 0.62, 0.92), (0.45, 0.95, 1.0), (1.0, 1.0, 1.0)))
    return rajada(out, (w + 90, y - 190), (x, y), r=(30, 16), fim=18)


def P05Q01(q):
    return t.monta(q, ceu(q, 2, (0.06, 0.0, 0.88, 1.0), 0.0), "dia", {1: "calmo", 2: "assustado"}, sombra=0.6)


def P05Q02(q):
    """É só geometria: os ângulos do ressalto desenhados no céu."""
    bg = ceu(q, 2, (0.30, 0.0, 0.78, 0.60), 4.0)
    h, w, _ = bg.shape
    im, d, e = _tela(w, h, 2)
    L = lambda *p: d.line([(x * w * e, y * h * e) for x, y in p], fill=255, width=7)
    L((0.02, 0.90), (0.20, 0.30), (0.30, 0.02))
    L((0.70, 0.98), (0.92, 0.36), (0.72, 0.02))
    L((0.92, 0.36), (0.99, 0.36)); L((0.80, 0.36), (0.92, 0.36))
    L((0.04, 0.30), (0.36, 0.30))
    for cx, cy, r, a0, a1 in ((0.92, 0.36, 0.085, 108, 252), (0.20, 0.30, 0.07, 110, 300), (0.92, 0.36, 0.055, 108, 252)):
        d.arc([(cx - r) * w * e, cy * h * e - r * w * e, (cx + r) * w * e, cy * h * e + r * w * e], a0, a1, fill=255, width=6)
    m = np.asarray(im.resize((w, h), Image.LANCZOS), np.float32) / 255
    bg = t.mistura(bg, np.ones(3, np.float32), m * 0.88)
    return t.monta(q, bg, "dia", {1: "contente"})


def P05Q03(q):
    return t.monta(q, ceu(q, 3, (0.24, 0.0, 0.96, 0.95), 2.5), "dia", {2: "contente"})


def P06Q01(q):
    return t.monta(q, ceu(q, 2, (0.10, 0.0, 0.92, 1.0), 0.0), "dia", {1: "surpreso:0.1:0.1", 2: "contente"}, sombra=0.6)


def P06Q02(q):
    return t.monta(q, ceu(q, 3, (0.0, 0.0, 0.70, 0.86), 3.0), "dia", {1: "aflito:0.12:0"})


def P06Q03(q):
    return t.monta(q, ceu(q, 2, (0.12, 0.0, 0.88, 0.94), 0.0), "dia", {}, sombra=0.6)


def D01Q01(q):
    out = t.monta(q, pista(q, 2, None, -18.0, pe=0.60, largura=1.05), "dia", {1: "severo", 2: "decidido"}, sombra=0.55)
    (a, b), (c, d) = q["info"]["tiros"]
    p = [proj(q, z)[:2] for z in (a, b, c, d)]
    x, y = p[3]
    out = rajada(rajada(out, p[0], p[1], r=(9, 8), salta=34, fim=8), p[2], p[3], CORAL, (8, 10), 4, 30, 40)
    return estouro(out, (x, y), 80, 5)


def D01Q02(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.arrasta(ceu(q, 3, (0.05, 0.0, 1.0, 0.90), 0.0, 1.18), 70, 7)
    bg = t.mistura(bg, np.ones(3, np.float32), t.riscas(w, h, 60, 3, (0.0, 1.0), esp=(1, 6), angulo=7) * 0.55)
    out = t.monta(q, bg, "dia", {2: "decidido"}, sombra=0.5)
    a, b = q["info"]["tiro"]
    x, y, _ = proj(q, a)
    out = rajada(out, (x, y), borda(q, (x, y), (x - 114, y - 52)), CORAL, (13, 18), salta=70)
    return estouro(out, (x, y), 60, 6, ((0.86, 0.12, 0.20), (1.0, 0.45, 0.45), (1.0, 1.0, 1.0)))


def D01Q03(q):
    return _choque(q, 2, CORAL, (1100, -20), semente=17, r=270, pe=0.60, meio=0.55)


def D02Q01(q):
    return t.monta(q, ceu(q, 2, (0.06, 0.0, 0.88, 1.0), 0.0), "dia", {1: "triste:0:-0.10", 2: "contente"}, sombra=0.6)


def D02Q02(q):
    return t.monta(q, ceu(q, 3, (0.10, 0.0, 0.66, 0.70), 5.0, 0.80) * np.array([0.86, 0.90, 0.98], np.float32), "dia", {1: "triste:0:-0.12"})


def D02Q03(q):
    return t.monta(q, ceu(q, 2, (0.14, 0.0, 0.86, 0.90), 0.0), "dia", {1: "calmo:0.05:0", 2: "contente"}, sombra=0.6)
