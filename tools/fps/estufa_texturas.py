"""O chão pintado da ESTUFA VIVA e o mapa pequeno (planta em tools/blender/estufa_planta.py):

    python3 tools/fps/estufa_texturas.py mistura     art/fps/estufa/mistura.png: vermelho = laje, verde = terra, azul = gasto, alfa = embutidos de latão
    python3 tools/fps/estufa_texturas.py ladrilhos   art/fps/estufa/{laje,relva,terra}.png: ladrilhos que se repetem sem costura
    python3 tools/fps/estufa_texturas.py planta      art/fps/estufa/planta.png: o mapa pequeno do jogo"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "blender"))
import estufa_planta as P  # noqa: E402

OUT = ROOT / "art" / "fps" / "estufa"
H = P.H
RNG = np.random.default_rng(7)


def ruido(side, escala, oitavas=4, seed=0):
    """Ruído suave que se repete sem costura, de 0 a 1 (feito nas frequências)."""
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(side) * side
    k = np.sqrt(f[None, :] ** 2 + f[:, None] ** 2)
    out = np.zeros((side, side))
    for o in range(oitavas):
        c = escala * 2 ** o
        band = np.exp(-((k - c) / (c * 0.45)) ** 2)
        n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((side, side))) * band).real
        out += n / n.std() * 0.55 ** o
    out = (out - out.mean()) / out.std()
    return np.clip(out * 0.22 + 0.5, 0, 1)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mistura(side=2560):
    s = 2
    n = side * s
    k = n / (2 * H)

    def XY(p):
        return ((p[0] + H) * k, (H - p[1]) * k)

    def folha():
        im = Image.new("L", (n, n), 0)
        return im, ImageDraw.Draw(im)
    laje, d = folha()
    for pts, w in P.CAMINHOS:
        d.line([XY(p) for p in pts], fill=255, width=int(w * k), joint="curve")
        for p in (pts[0], pts[-1]):
            x, y = XY(p)
            r = w * k / 2
            d.ellipse((x - r, y - r, x + r, y + r), fill=255)
    for (x, y), r in P.PRACAS:
        d.ellipse([*XY((x - r, y + r)), *XY((x + r, y - r))], fill=255)
    for _n, poly, _z in P.PATAMARES:
        d.polygon([XY(p) for p in poly], fill=255)
    for x0, x1, y0, y1, *_ in P.ESCADAS:
        d.rectangle([*XY((x0, y1)), *XY((x1, y0))], fill=255)
    terra, d = folha()
    for _n, poly, _s in P.TALHOES:
        d.polygon([XY(p) for p in poly], fill=255)
        d.line([XY(p) for p in poly + poly[:1]], fill=255, width=int(1.7 * k), joint="curve")
    d.line([XY(p) for p in P.PALACIO + P.PALACIO[:1]], fill=255, width=int(3.4 * k), joint="curve")
    for x0, x1, y0, y1 in P.JARDINS:
        d.rectangle([*XY((x0, y1)), *XY((x1, y0))], fill=255)
    for c, r in P.SALAS.values():
        d.polygon([XY(p) for p in P.octogono(c, r)], fill=0)
    x, y = P.O
    d.ellipse([*XY((x - P.ILHA, y + P.ILHA)), *XY((x + P.ILHA, y - P.ILHA))], fill=255)
    jard, d = folha()
    for x0, x1, y0, y1 in P.JARDINS:
        d.rectangle([*XY((x0, y1)), *XY((x1, y0))], fill=255)
    risco, d = folha()

    def aro(c, r, w):
        x, y = XY(c)
        for q in (r,):
            d.ellipse((x - q * k, y - q * k, x + q * k, y + q * k), outline=255, width=max(2, int(w * k)))
    r0, r1 = P.ILHA + 0.95, 12.9
    aro(P.O, r0, 0.10)
    aro(P.O, r0 + 0.26, 0.05)
    aro(P.O, r1, 0.10)
    for i in range(24):
        a = math.tau * i / 24
        q0, q1 = (r0 + 0.26, r1) if i % 6 == 0 else (r0 + 0.26, r0 + (1.3 if i % 2 else 2.4))
        d.line([XY((P.O[0] + math.cos(a) * q0, P.O[1] + math.sin(a) * q0)), XY((P.O[0] + math.cos(a) * q1, P.O[1] + math.sin(a) * q1))], fill=255, width=int(0.07 * k))
    aro(P.LAGO, P.LAGO_R + 0.8, 0.08)
    aro(P.FONTE, 4.5, 0.08)
    aro(P.FONTE, 7.4, 0.06)
    font = ImageFont.truetype(str(ROOT / "art" / "fonts" / "Anton-Regular.ttf"), int(3.6 * k))
    for letter, (x, y) in P.LETRAS.items():
        cx, cy = XY((x, y))
        d.text((cx, cy), letter, font=font, fill=255, anchor="mm")
        r = 2.55 * k
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=255, width=int(0.10 * k))
        r = 2.86 * k
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=255, width=int(0.045 * k))
    # As margens tremem um pouco: a relva entra pelas pedras.
    warp = [(ruido(n // 4, 60, 3, 11 + i) - 0.5) for i in range(2)]
    warp = [np.asarray(Image.fromarray(w.astype(np.float32)).resize((n, n), Image.BICUBIC)) for w in warp]
    amp = 0.75 * k
    ii, jj = np.mgrid[0:n, 0:n]
    a = np.clip(ii + warp[0] * amp, 0, n - 1).astype(int)
    b = np.clip(jj + warp[1] * amp, 0, n - 1).astype(int)

    def baixa(im, treme=True, blur=1.0):
        v = np.asarray(im)
        if treme:
            v = v[a, b]
        return np.asarray(Image.fromarray(v).filter(ImageFilter.GaussianBlur(blur * s)).resize((side, side), Image.BOX), np.float32) / 255
    hard = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(hard)
    for _n, poly, _z in P.PATAMARES:
        d.polygon([XY(p) for p in poly], fill=255)
    L = np.maximum(baixa(laje, True, 1.6), baixa(hard, False, 1.0))
    J = baixa(jard, False, 1.0)
    L = L * (1 - J)
    T = baixa(terra, True, 5.0)
    nz = ruido(side, 46, 4, 5)
    T = np.clip(np.maximum(J, T * smooth(0.36, 0.56, nz + 0.12) * (1 - L)), 0, 1)
    gasto = np.clip(baixa(laje, True, 14.0) * 1.6 - 0.35, 0, 1) * ruido(side, 90, 4, 9)
    A = baixa(risco, False, 0.8) * np.clip(L * 1.4 - 0.2, 0, 1)
    out = np.stack([L, T, gasto, A], -1)
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT / "mistura.png", optimize=True)
    print("mistura", side, (OUT / "mistura.png").stat().st_size // 1024, "KB")


def _hex(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float64) / 255


def _mistura(a, b, t):
    return a * (1 - t[..., None]) + b * t[..., None]


def _guarda(nome, cor, alto):
    out = np.concatenate([np.clip(cor, 0, 1), np.clip(alto, 0, 1)[..., None]], -1)
    Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT / (nome + ".png"), optimize=True)
    print(nome, out.shape[0], (OUT / (nome + ".png")).stat().st_size // 1024, "KB")


def _luz_de(alto, forca):
    """A luz pintada no relevo, vinda de cima à esquerda."""
    dx = np.roll(alto, -1, 1) - np.roll(alto, 1, 1)
    dy = np.roll(alto, -1, 0) - np.roll(alto, 1, 0)
    return np.clip(1.0 + (dx + dy) * forca, 0.55, 1.35)


def laje(side=1536, n=8):
    """Lajes soltas (6 m de lado): cada uma com o seu tom, musgo nas juntas."""
    rng = np.random.default_rng(21)
    pts = np.stack(np.meshgrid(np.arange(n), np.arange(n), indexing="ij"), -1) + 0.5 + rng.uniform(-0.36, 0.36, (n, n, 2))
    tom = rng.random((n, n))
    quente = rng.random((n, n))
    g = (np.mgrid[0:side, 0:side].transpose(1, 2, 0) + 0.5) / side * n
    w = np.stack([ruido(side, 9, 3, 31) - 0.5, ruido(side, 9, 3, 32) - 0.5], -1) * 0.17 + np.stack([ruido(side, 40, 3, 33) - 0.5, ruido(side, 40, 3, 34) - 0.5], -1) * 0.03
    g = g + w
    cel = np.floor(g).astype(int)
    d1 = np.full((side, side), 9.0)
    perto = np.zeros((side, side, 2))
    ident = np.zeros((side, side, 2), int)
    viz = []
    for i in range(-2, 3):
        for j in range(-2, 3):
            c = cel + (i, j)
            m = c % n
            q = pts[m[..., 0], m[..., 1]] + (c - m)
            d = np.hypot(*(g - q).transpose(2, 0, 1))
            viz.append((q, d))
            k = d < d1
            d1 = np.where(k, d, d1)
            perto = np.where(k[..., None], q, perto)
            ident = np.where(k[..., None], m, ident)
    borda = np.full((side, side), 9.0)
    for q, d in viz:
        v = q - perto
        L = np.hypot(v[..., 0], v[..., 1])
        ok = L > 1e-6
        e = ((perto + q) / 2 - g)
        dist = (e * v).sum(-1) / np.where(ok, L, 1)
        borda = np.where(ok, np.minimum(borda, dist), borda)
    fino = ruido(side, 60, 5, 35)
    largo = ruido(side, 6, 3, 36)
    t, q = tom[ident[..., 0], ident[..., 1]], quente[ident[..., 0], ident[..., 1]]
    cor = _mistura(_hex("#e6d6b6"), _hex("#c4ad88"), t)
    cor = _mistura(cor, _hex("#c9c4b4"), np.clip(q - 0.62, 0, 1) * 1.6)
    cor *= (0.90 + 0.20 * fino + 0.10 * (largo - 0.5))[..., None]
    pintas = smooth(0.74, 0.86, ruido(side, 170, 2, 37))
    cor = _mistura(cor, cor * 0.80, pintas)
    gap = 0.040 + 0.030 * (ruido(side, 22, 3, 38) - 0.5)
    pedra = smooth(gap * 0.6, gap * 2.0, borda + (fino - 0.5) * 0.03)
    alto = pedra * (0.80 + 0.12 * fino + 0.08 * (t - 0.5)) + 0.05
    beira = smooth(0.16, 0.05, borda)
    cor = _mistura(cor, cor * 1.09, beira * 0.7)
    musgo = _mistura(_hex("#8fa05f"), _hex("#6d8448"), ruido(side, 110, 3, 39))
    terra_ = _mistura(musgo, _hex("#8d7d62"), smooth(0.50, 0.66, ruido(side, 14, 3, 40)))
    terra_ *= (0.82 + 0.30 * ruido(side, 200, 2, 41))[..., None]
    cor = _mistura(terra_, cor, pedra)
    blur = np.asarray(Image.fromarray((alto * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)), np.float64) / 255
    cor *= _luz_de(blur, 1.5)[..., None]
    _guarda("laje", cor, alto)


def relva(side=1024, metros=3.0):
    """Relva desenhada folha a folha."""
    rng = np.random.default_rng(5)
    s = 2
    n = side * s
    base = _mistura(_hex("#57873f"), _hex("#6d9f4c"), ruido(n, 7, 3, 51))
    base = _mistura(base, _hex("#4a7538"), smooth(0.55, 0.72, ruido(n, 30, 3, 52)) * 0.6)
    im = Image.fromarray((np.clip(base * 0.86, 0, 1) * 255).astype(np.uint8), "RGB")
    al = Image.new("L", (n, n), 70)
    d, da = ImageDraw.Draw(im), ImageDraw.Draw(al)
    tons = [_hex(c) for c in ("#56803f", "#658f4b", "#749e56", "#84aa61", "#96b76e", "#6c9652")]
    k = n / metros
    N = 24000
    pos = rng.uniform(0, n, (N, 2))
    ang = rng.normal(-math.pi / 2, 0.85, N)
    L = rng.uniform(0.045, 0.105, N) * k
    for i in range(N):
        t = i / N
        c = tons[rng.integers(0, 6)] * (0.80 + 0.30 * t) * rng.uniform(0.92, 1.08)
        rgb = tuple(int(255 * min(1, v)) for v in c)
        x, y = pos[i]
        dx, dy = math.cos(ang[i]) * L[i], math.sin(ang[i]) * L[i]
        w = rng.uniform(0.0035, 0.0065) * k
        px, py = -math.sin(ang[i]) * w, math.cos(ang[i]) * w
        for ox in ((0, n) if x < 220 else (0, -n) if x > n - 220 else (0,)):
            for oy in ((0, n) if y < 220 else (0, -n) if y > n - 220 else (0,)):
                q = [(x + ox + px, y + oy + py), (x + ox + dx * 0.55 + px * 0.8, y + oy + dy * 0.55 + py * 0.8), (x + ox + dx, y + oy + dy), (x + ox + dx * 0.55 - px * 0.8, y + oy + dy * 0.55 - py * 0.8), (x + ox - px, y + oy - py)]
                d.polygon(q, fill=rgb)
                da.polygon(q, fill=int(90 + 150 * t))
    for i in range(46):                               # umas margaridas miúdas
        x, y, r = rng.uniform(40, n - 40), rng.uniform(40, n - 40), rng.uniform(0.010, 0.016) * k
        for q in range(7):
            a = q * math.tau / 7
            d.ellipse((x + math.cos(a) * r - r * 0.55, y + math.sin(a) * r - r * 0.55, x + math.cos(a) * r + r * 0.55, y + math.sin(a) * r + r * 0.55), fill=(236, 238, 226))
        d.ellipse((x - r * 0.6, y - r * 0.6, x + r * 0.6, y + r * 0.6), fill=(232, 190, 84))
    im = im.resize((side, side), Image.LANCZOS)
    al = al.resize((side, side), Image.LANCZOS)
    _guarda("relva", np.asarray(im, np.float64) / 255, np.asarray(al, np.float64) / 255)


def terra(side=1024, metros=3.0):
    """Terra de canteiro: torrões, pedrinhas, folhas caídas e rebentos."""
    rng = np.random.default_rng(8)
    fino, medio, largo = ruido(side, 90, 5, 61), ruido(side, 24, 4, 62), ruido(side, 5, 3, 63)
    cor = _mistura(_hex("#6a4a33"), _hex("#452f21"), smooth(0.30, 0.68, medio))
    cor = _mistura(cor, _hex("#7d5b40"), smooth(0.55, 0.75, largo) * 0.5)
    alto = 0.35 + 0.40 * medio + 0.25 * fino
    cor *= (0.80 + 0.40 * fino)[..., None]
    im = Image.fromarray((np.clip(cor * _luz_de(alto, 2.2)[..., None], 0, 1) * 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(im)
    k = side / metros
    for i in range(420):
        x, y, r = rng.uniform(6, side - 6), rng.uniform(6, side - 6), rng.uniform(0.006, 0.018) * k
        c = [(150, 132, 108), (118, 98, 78), (172, 156, 130)][rng.integers(0, 3)]
        d.ellipse((x - r, y - r * 0.8 + 1.5, x + r, y + r * 0.8 + 1.5), fill=(48, 34, 24))
        d.ellipse((x - r, y - r * 0.8, x + r, y + r * 0.8), fill=c)
    for i in range(300):
        x, y, L, a = rng.uniform(16, side - 16), rng.uniform(16, side - 16), rng.uniform(0.03, 0.065) * k, rng.uniform(0, math.tau)
        c = [(140, 104, 58), (112, 138, 66), (164, 128, 70), (96, 122, 58)][rng.integers(0, 4)]
        dx, dy = math.cos(a) * L, math.sin(a) * L
        d.polygon([(x - dx, y - dy), (x - dy * 0.42, y + dx * 0.42), (x + dx, y + dy), (x + dy * 0.42, y - dx * 0.42)], fill=c)
        d.line([(x - dx, y - dy), (x + dx, y + dy)], fill=tuple(int(v * 0.75) for v in c), width=1)
    _guarda("terra", np.asarray(im, np.float64) / 255, alto)


def ladrilhos():
    laje()
    relva()
    terra()


def planta(side=512):
    """O mapa pequeno: os muros escuros, o chão claro (mais claro quanto mais alto), a água e as casas."""
    s = 4
    n = side * s
    k = n / (2 * H)

    def XY(p):
        return ((p[0] + H) * k, (H - p[1]) * k)
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([XY(p) for p in P.PALACIO], fill=(104, 128, 98, 215))
    for pts, w in P.CAMINHOS:
        d.line([XY(p) for p in pts], fill=(176, 168, 146, 225), width=int(w * k), joint="curve")
        for p in (pts[0], pts[-1]):
            x, y = XY(p)
            r = w * k / 2
            d.ellipse((x - r, y - r, x + r, y + r), fill=(176, 168, 146, 225))
    for (x, y), r in P.PRACAS:
        d.ellipse([*XY((x - r, y + r)), *XY((x + r, y - r))], fill=(176, 168, 146, 225))
    for nome, poly, z in P.PATAMARES:
        d.polygon([XY(p) for p in poly], fill={"b": (196, 188, 164, 230), "varanda": (216, 209, 187, 235), "estrado": (190, 146, 98, 235)}[nome])
    for x0, x1, y0, y1, *_ in P.ESCADAS:
        d.rectangle([*XY((x0, y1)), *XY((x1, y0))], fill=(150, 141, 120, 235))
        for i in range(5):
            y = y0 + (y1 - y0) * (i + 0.5) / 5
            d.line([XY((x0, y)), XY((x1, y))], fill=(96, 90, 78, 235), width=int(0.22 * k))
    d.line([XY(p) for p in P.RIBEIRO], fill=(62, 158, 168, 235), width=int(1.9 * k), joint="curve")
    for _n, poly, _s in P.TALHOES:
        d.polygon([XY(p) for p in poly], fill=(30, 44, 36, 240))
    d.line([XY(p) for p in P.PALACIO + P.PALACIO[:1]], fill=(226, 240, 232, 255), width=int(0.9 * k), joint="curve")
    tons = {"sementes": (201, 141, 82), "maquinas": (190, 118, 78), "ferramentas": (58, 143, 134), "viveiro": (190, 220, 206)}
    for nome, c in P.CASAS.items():
        x0, x1, y0, y1 = c["r"]
        d.rectangle([*XY((x0, y1)), *XY((x1, y0))], fill=(*tons[nome], 235), outline=(244, 246, 240, 255), width=int(0.6 * k))
        for lado, a, b in c["portas"]:
            seg = {"o": ((x0, a), (x0, b)), "e": ((x1, a), (x1, b)), "s": ((a, y0), (b, y0)), "n": ((a, y1), (b, y1))}[lado]
            d.line([XY(seg[0]), XY(seg[1])], fill=(120, 116, 100, 255), width=int(0.9 * k))
    for nome, (c, r) in P.SALAS.items():
        d.polygon([XY(p) for p in P.octogono(c, r)], fill=(206, 214, 200, 235), outline=(244, 246, 240, 255), width=int(0.6 * k))
        for s_ in (-1, 1):
            d.line([XY((c[0] - 1.45, c[1] + s_ * r)), XY((c[0] + 1.45, c[1] + s_ * r))], fill=(120, 116, 100, 255), width=int(0.9 * k))
    for c, r, tom in ((P.O, P.ILHA, (44, 92, 60, 245)), (P.LAGO, P.LAGO_R, (62, 158, 168, 245)), (P.FONTE, 3.6, (62, 158, 168, 245)), (P.CORETO, 2.8, (58, 143, 134, 245))):
        d.ellipse([*XY((c[0] - r, c[1] + r)), *XY((c[0] + r, c[1] - r))], fill=tom, outline=(236, 240, 230, 255), width=int(0.4 * k))
    im = im.resize((side, side), Image.LANCZOS)
    im.save(OUT / "planta.png", optimize=True)
    print("planta", side, (OUT / "planta.png").stat().st_size // 1024, "KB")


if __name__ == "__main__":
    for what in sys.argv[1:]:
        globals()[what]()
