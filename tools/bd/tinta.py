"""A tinta da BD: pega nas passagens de um quadro (cena_bd.py) e desenha-o como banda desenhada.

Cor chapada em três tons com sombra colorida, contorno preto de espessura variável, traço fino por dentro, tracejado nas
sombras, brilho no metal e no vidro, luzes acesas, e a cara do robô desenhada no ecrã. O fundo é o cenário 2D aprovado.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
import OpenEXR
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd

from casa import CASA  # noqa: E402
PAPEIS = ["nada", "shell", "trim", "dark", "metal", "rubber", "screen", "glow", "team", "hazard", "label", "rust", "ecra", "glass", "chao", "siren", "azul", "papel", "spark", "eye"]
P = {n: i for i, n in enumerate(PAPEIS)}
TINTA = np.array([0.055, 0.040, 0.085], np.float32)


def hexa(s):
    return np.array([int(s[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)


def suave(a, b, x):
    t = np.clip((x - a) / (b - a + 1e-9), 0, 1)
    return t * t * (3 - 2 * t)


def mistura(a, b, t):
    t = t[..., None] if getattr(t, "ndim", 0) == 2 else t
    return a * (1 - t) + b * t


def le(nome):
    f = OpenEXR.File(str(CASA / "exr" / f"{nome}.exr"))
    ch = {}
    for p in f.parts:
        for k, c in p.channels.items():
            ch[k.split(".", 1)[1]] = np.nan_to_num(c.pixels.astype(np.float32), posinf=1e10)
    q = {"alfa": ch["Combined"][..., 3], "z": ch["Depth.Z"], "luz": np.clip(ch["Diffuse Direct"], 0, 4),
         "n": np.stack([ch["Normal.X"], ch["Normal.Z"], -ch["Normal.Y"]], -1), "u": ch["UV.U"], "v": ch["UV.V"],
         "ob": np.rint(ch["Object Index.X"]).astype(np.int32), "ma": np.rint(ch["Material Index.X"]).astype(np.int32),
         "ao": ch["Ambient Occlusion"][..., 0]}
    q["info"] = json.loads((CASA / "exr" / f"{nome}.json").read_text())
    q["esc"] = q["info"]["escala"]
    return q


# ---------------------------------------------------------------------------------------------------------------------
# Traço
# ---------------------------------------------------------------------------------------------------------------------
def vizinhos(a, f):
    """Marca os píxeis em que `f(a, a do lado)` é verdade, para a direita e para baixo."""
    out = np.zeros(a.shape[:2], bool)
    out[:, :-1] |= f(a[:, :-1], a[:, 1:])
    out[:-1] |= f(a[:-1], a[1:])
    return out


def cobre(marca, largura):
    """Cobertura de um traço de `largura` píxeis (número ou mapa) à volta das marcas."""
    if not marca.any():
        return np.zeros(marca.shape, np.float32)
    d = nd.distance_transform_edt(~marca).astype(np.float32)
    return np.clip(0.5 + largura / 2 - d, 0, 1)


def tracos(q, peso=1.0, dentro=1.0):
    e = q["esc"]
    robo = q["robo"]
    ob = np.where(robo, q["ob"], 0)
    ma = np.where(robo, q["ma"], 0)
    inv = 1.0 / np.maximum(q["z"], 1e-3)
    inv = np.where(robo, inv, 0)
    # Saltos de distância: num plano 1/z varia a direito no ecrã, por isso só as beiras têm segunda diferença.
    zz = np.maximum(q["z"], 1e-3)
    dx, dy = np.zeros_like(inv), np.zeros_like(inv)
    dx[:, 1:-1] = np.abs(inv[:, 2:] - 2 * inv[:, 1:-1] + inv[:, :-2])
    dy[1:-1] = np.abs(inv[2:] - 2 * inv[1:-1] + inv[:-2])
    salto = (np.maximum(dx, dy) * zz * zz > 0.030) & robo
    fora = vizinhos(ob, lambda a, b: a != b)
    cor = vizinhos(ma, lambda a, b: a != b) & robo
    n = q["n"]
    prod = np.ones(ob.shape, np.float32)
    prod[:, :-1] = (n[:, :-1] * n[:, 1:]).sum(-1)
    prod[:-1] = np.minimum(prod[:-1], (n[:-1] * n[1:]).sum(-1))
    vinco = (prod < 0.80) & robo & ~nd.binary_dilation(fora, iterations=2)
    # Onde há traço a mais (peças miúdas ao longe) o traço afina.
    denso = nd.gaussian_filter((cor | vinco | salto).astype(np.float32), 5 * e)
    fino = np.clip(1.30 - denso * 2.6, 0.28, 1.0)
    sombra = nd.gaussian_filter(np.where(robo, 1 - q["claro"], 0.5).astype(np.float32), 5 * e)
    grosso = 0.75 + 0.75 * sombra
    a_fora = cobre(fora, 3.5 * e * peso * grosso)
    a_salto = cobre(salto, 2.3 * e * peso * dentro * grosso * np.maximum(fino, 0.5))
    a_cor = cobre(cor, 1.45 * e * dentro * fino * (0.8 + 0.5 * sombra))
    a_vinco = cobre(vinco, 1.15 * e * dentro * fino)
    return a_fora, np.maximum(a_salto, np.maximum(a_cor, a_vinco * 0.9))


# ---------------------------------------------------------------------------------------------------------------------
# Caras: desenhadas nas coordenadas do ecrã (x para a direita de quem vê, y para cima, de -1 a 1)
# ---------------------------------------------------------------------------------------------------------------------
def cara(jeito, X, Y, px):
    """Cobertura dos olhos e da boca. `px`: quanto vale um píxel nestas coordenadas (para a beira sair lisa)."""
    def seg(a, b, r):
        vx, vy = b[0] - a[0], b[1] - a[1]
        t = np.clip(((X - a[0]) * vx + (Y - a[1]) * vy) / (vx * vx + vy * vy + 1e-9), 0, 1)
        return np.hypot(X - a[0] - t * vx, Y - a[1] - t * vy) - r

    def linha(pts, r):
        return np.minimum.reduce([seg(a, b, r) for a, b in zip(pts, pts[1:])])

    def arco(c, rx, ry, a0, a1, r, n=14):
        return linha([(c[0] + rx * math.cos(math.radians(a0 + (a1 - a0) * k / n)), c[1] + ry * math.sin(math.radians(a0 + (a1 - a0) * k / n))) for k in range(n + 1)], r)

    d = []
    ex, ey, olha_x, olha_y = 0.41, 0.20, 0.0, 0.0
    nome, *resto = jeito.split(":")
    if resto:                                               # "calmo:0.2:-0.1" desvia o olhar
        olha_x, olha_y = float(resto[0]), float(resto[1])
    for s in (-1, 1):
        cx, cy = s * ex + olha_x, ey + olha_y
        if nome in ("calmo", "serio"):
            d.append(seg((cx, cy - 0.36), (cx, cy + 0.36), 0.092))
        elif nome == "contente":
            d.append(arco((cx, cy - 0.16), 0.24, 0.42, 10, 170, 0.085))
        elif nome == "assustado":
            d.append(np.abs(np.hypot((X - cx) / 0.25, (Y - cy) / 0.42) - 1) * 0.27 - 0.075)
        elif nome == "triste":                              # as pálpebras a cair para fora
            d.append(np.maximum(seg((cx, cy - 0.20), (cx, cy + 0.26), 0.125), (Y - cy) - 0.02 + (X - cx) * s * 0.95))
        elif nome == "pena":                                # a baixar o olhar, compadecido
            d.append(np.maximum(seg((cx, cy - 0.24), (cx, cy + 0.24), 0.105), (Y - cy) - 0.12 + (X - cx) * s * 0.75))
        elif nome == "severo":
            d.append(np.maximum(seg((cx, cy - 0.30), (cx, cy + 0.30), 0.105), (Y - cy) - 0.10 - (X - cx) * s * 0.80))
        elif nome == "aflito":
            d.append(seg((cx, cy - 0.22), (cx, cy + 0.22), 0.10))
            d.append(seg((cx - s * 0.20, cy + 0.66), (cx + s * 0.20, cy + 0.46), 0.050))
        elif nome == "decidido":
            d.append(np.maximum(seg((cx, cy - 0.26), (cx, cy + 0.26), 0.115), (Y - cy) - 0.16 - (X - cx) * s * 0.55))
        elif nome == "zangado":
            d.append(linha([(cx + s * 0.20, cy + 0.30), (cx - s * 0.18, cy - 0.02), (cx + s * 0.20, cy - 0.30)], 0.080))
        elif nome == "semicerrado":
            d.append(seg((cx - 0.17, cy), (cx + 0.17, cy), 0.085))
        elif nome == "fechado":
            d.append(arco((cx, cy + 0.10), 0.22, 0.26, 200, 340, 0.070))
        elif nome == "surpreso":
            d.append(np.hypot((X - cx) / 0.17, (Y - cy) / 0.34) * 0.2 - 0.2)
    by = -0.52 + olha_y * 0.6
    if nome in ("calmo", "decidido"):
        d.append(arco((olha_x, by + 0.10), 0.17, 0.16, 205, 335, 0.034))
    elif nome == "contente":
        d.append(arco((olha_x, by + 0.12), 0.24, 0.26, 195, 345, 0.045))
    elif nome in ("triste", "aflito", "fechado"):
        d.append(arco((olha_x, by - 0.16), 0.16, 0.16, 35, 145, 0.034))
    elif nome in ("assustado", "surpreso"):
        d.append(np.abs(np.hypot((X - olha_x) / 0.10, (Y - by) / 0.13) - 1) * 0.11 - 0.035)
    elif nome == "semicerrado":
        d.append(seg((olha_x - 0.14, by), (olha_x + 0.14, by), 0.032))
    dist = np.minimum.reduce(d)
    return np.clip(0.5 - dist / px, 0, 1), np.exp(-np.maximum(dist, 0) / 0.085)


# ---------------------------------------------------------------------------------------------------------------------
# Cor
# ---------------------------------------------------------------------------------------------------------------------
LUZES = {
    "poente": dict(luz=(1.10, 0.97, 0.84), meio=(0.90, 0.74, 0.78), sombra=(0.44, 0.33, 0.58), recorte=(1.0, 0.66, 0.36), chao=(0.40, 0.26, 0.50)),
    "dia": dict(luz=(1.06, 1.04, 0.99), meio=(0.84, 0.88, 0.97), sombra=(0.46, 0.52, 0.74), recorte=(0.92, 0.98, 1.0), chao=(0.34, 0.40, 0.62)),
    "noite": dict(luz=(0.72, 0.84, 1.10), meio=(0.44, 0.52, 0.84), sombra=(0.20, 0.23, 0.46), recorte=(0.35, 0.95, 1.0), chao=(0.12, 0.13, 0.32)),
    "candeeiro": dict(luz=(1.12, 0.92, 0.66), meio=(0.66, 0.58, 0.68), sombra=(0.26, 0.24, 0.44), recorte=(0.42, 0.78, 1.0), chao=(0.20, 0.16, 0.30)),
}


def ruido(h, w, escala, semente=3):
    r = np.random.RandomState(semente)
    g = r.rand(int(h / escala) + 3, int(w / escala) + 3).astype(np.float32)
    im = nd.zoom(g, escala, order=3)
    return im[:h, :w]


def pinta(q, luz="poente", caras=None, cores=None, peso=1.0, dentro=1.0, tracejado=1.0, treme=1.0):
    """Os robôs pintados: devolve (cor RGB, alfa, brilho RGB) já no tamanho do quadro."""
    e = q["esc"]
    L = {k: np.array(v, np.float32) for k, v in LUZES[luz].items()} if isinstance(luz, str) else luz
    ma, papel = q["ma"], q["ma"] % 32
    h, w = ma.shape
    q["robo"] = robo = (q["ob"] > 0) & (q["ob"] != 200) & (q["alfa"] > 0.02)
    base = np.zeros((h, w, 3), np.float32)
    tabela = {int(k): v for k, v in q["info"]["cores"].items()}
    for i, c in tabela.items():
        base[ma == i] = hexa((cores or {}).get(PAPEIS[i % 32], c) if i % 32 != P["ecra"] else c)
    n = q["n"] / np.maximum(np.linalg.norm(q["n"], axis=-1, keepdims=True), 1e-6)
    cam = np.array(q["info"]["camara"], np.float32)
    # A passagem da luz para a sombra sai da normal (lisa); o raio só diz o que está tapado por outra peça.
    K = q["luz"][..., 0]
    sol = np.array(q["info"].get("sol", (0, 1, 0)), np.float32)
    ndl = n @ sol
    livre = np.where(ndl > 0.10, K / np.maximum(ndl, 0.10), 1.0)
    livre = nd.gaussian_filter(nd.median_filter(np.clip(livre, 0, 1.2), size=int(4 * e) | 1), 0.7 * e)
    livre = suave(0.42, 0.62, livre)
    claro = suave(0.10, 0.16, ndl) * livre
    muito = suave(0.56, 0.62, ndl) * livre
    q["claro"] = claro
    ao = nd.gaussian_filter(q["ao"], 1.2 * e)
    buraco = suave(0.62, 0.30, ao)
    tom = mistura(L["sombra"], L["meio"], claro)
    tom = mistura(tom, L["luz"], muito)
    # Sombras com cor: a sombra puxa também para o tom da própria peça, para não ficar cinzenta.
    cor = base * tom
    cinza = cor.mean(-1, keepdims=True)
    cor = np.clip(cinza + (cor - cinza) * 1.12, 0, None)
    cor *= (1 - 0.30 * buraco)[..., None]
    # Metal: o céu, a risca escura do horizonte e o chão refletidos em faixas.
    vista = cam[2]
    r = 2 * (n @ vista)[..., None] * n - vista
    faixa = np.where(r[..., 1] > 0.42, 1.30, np.where(r[..., 1] > 0.10, 0.95, np.where(r[..., 1] > -0.18, 0.42, 0.72))).astype(np.float32)
    faixa = nd.gaussian_filter(faixa, 0.6 * e)
    metal = papel == P["metal"]
    m_cor = base * faixa[..., None] * mistura(L["sombra"] * 1.25, (L["luz"] + L["meio"]) / 2, claro)
    cor = np.where(metal[..., None], m_cor, cor)
    # Brilho seco nas peças lisas: uma mancha branca pequena onde a luz bate de chapa.
    meio = sol + vista
    meio /= np.linalg.norm(meio)
    brilho = suave(0.962, 0.975, n @ meio) * claro
    lustro = np.isin(papel, [P["shell"], P["trim"], P["hazard"], P["team"], P["glass"], P["azul"], P["siren"]])
    cor = np.where(lustro[..., None], mistura(cor, np.minimum(cor * 0.35 + 0.72, 1.0), brilho * 0.85), cor)
    # Recorte de luz por trás.
    R = suave(0.16, 0.30, q["luz"][..., 1]) * (0.35 + 0.65 * (1 - claro))
    borracha = np.isin(papel, [P["rubber"], P["dark"], P["glow"], P["ecra"], P["spark"], P["eye"]])
    cor = mistura(cor, np.clip(cor * 0.4 + L["recorte"] * (0.35 + 0.65 * base.max(-1, keepdims=True)), 0, 1.1), R * np.where(borracha, 0.45, 0.85))
    # Tracejado a tinta na passagem para a sombra e nos recantos.
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    onda = ruido(h, w, 46 * e, 5) * 5 * e
    passo = 7.0 * e
    d = np.abs(((xx * 0.64 + yy * 0.77 + onda) % passo) - passo / 2)
    zona = (1 - claro) * np.maximum(suave(-0.42, 0.02, ndl) * suave(0.40, 0.05, ndl), buraco * 0.9)
    esp = 2.0 * e * np.clip(zona, 0, 1)
    risca = np.clip(0.5 + esp / 2 - d, 0, 1) * (zona > 0.06) * robo * ~np.isin(papel, [P["ecra"], P["glow"], P["screen"]])
    cor = mistura(cor, TINTA * 0.6 + cor * 0.22, risca * 0.62 * tracejado)
    # Luzes acesas.
    aceso = np.zeros((h, w, 3), np.float32)
    g = np.isin(papel, [P["glow"], P["spark"], P["eye"]])
    if g.any():
        cor[g] = np.clip(base[g] * 0.55 + 0.50, 0, 1)
        aceso[g] = base[g]
    for papel_luz in ("siren",):
        s = papel == P[papel_luz]
        if s.any() and q["info"].get("sirene", 0) > 0:
            forca = q["info"]["sirene"]
            cor[s] = np.clip(cor[s] * 0.35 + base[s] * 0.75 + np.maximum(0, n[s] @ vista - 0.55)[:, None] * 1.1, 0, 1)
            aceso[s] = base[s] * forca
    # Vidro preto do ecrã: reflexo na diagonal e a expressão.
    ecra = papel == P["ecra"]
    if ecra.any():
        cor[ecra] = np.array([0.025, 0.035, 0.050]) + 0.02 * claro[ecra][:, None]
        X, Y = (q["u"] - 0.5) * 2, (q["v"] - 0.5) * 2
        faixas = X * 0.8 + Y * 0.62
        rflx = np.clip(suave(0.60, 0.62, faixas) * suave(0.86, 0.84, faixas) + 0.7 * suave(0.93, 0.95, faixas) * suave(1.02, 1.00, faixas), 0, 1)
        for rid, jeito in (caras or {}).items():
            aqui = ecra & (ma // 32 == rid)
            if not aqui.any():
                continue
            gx = np.abs(np.gradient(X, axis=1)) + np.abs(np.gradient(X, axis=0))
            px = float(np.median(gx[nd.binary_erosion(aqui, iterations=2)])) if nd.binary_erosion(aqui, iterations=2).any() else 0.02
            tinta = hexa(jeito.get("cor", "7dffe6")) if isinstance(jeito, dict) else hexa("7dffe6")
            nome = jeito["jeito"] if isinstance(jeito, dict) else jeito
            dx, dy, alto = (jeito.get("dx", 0), jeito.get("dy", 0), jeito.get("alto", 1.0)) if isinstance(jeito, dict) else (0, 0, 1.0)
            dentro_, halo = cara(nome, X - dx, (Y - dy) / alto, px * 1.4)
            c = cor + tinta * (halo * 0.42)[..., None]
            c = mistura(c, np.clip(tinta * 0.45 + 0.62, 0, 1), dentro_)
            cor = np.where(aqui[..., None], c, cor)
            aceso = np.where(aqui[..., None], tinta * dentro_[..., None] * 0.9, aceso)
        cor = np.where(ecra[..., None], mistura(cor, np.array([0.75, 0.85, 0.95], np.float32), rflx * 0.16), cor)
    # O traço por cima de tudo.
    a_fora, a_dentro = tracos(q, peso, dentro)
    escuro = np.clip(base * 0.20, 0, 0.13) + TINTA * 0.55
    apaga = np.where(g | (ecra & (q["u"] > 0)), 0.35, 1.0)
    cor = mistura(cor, escuro, a_dentro * np.where(robo, 0.92, 0) * apaga)
    cor = mistura(cor, TINTA * 0.55, a_fora)
    alfa = np.maximum(robo.astype(np.float32), a_fora)
    # A mão treme um nada: o traço deixa de ser de régua.
    if treme:
        amp = 0.8 * e * treme
        jx, jy = (ruido(h, w, 34 * e, 11) - 0.5) * 2 * amp, (ruido(h, w, 34 * e, 12) - 0.5) * 2 * amp
        pos = [yy + jy, xx + jx]
        pre = np.concatenate([cor * alfa[..., None], alfa[..., None], aceso], -1)
        pre = np.stack([nd.map_coordinates(pre[..., k], pos, order=1, mode="nearest") for k in range(pre.shape[-1])], -1)
        alfa = pre[..., 3]
        cor = pre[..., :3] / np.maximum(alfa, 1e-4)[..., None]
        aceso = pre[..., 4:]
    tam = (q["info"]["w"], q["info"]["h"])
    reduz = lambda a: np.asarray(Image.fromarray(np.clip(a, 0, 4).astype(np.float32)).resize(tam, Image.BOX if e > 1 else Image.BILINEAR))
    pre = np.stack([reduz(cor[..., k] * alfa) for k in range(3)], -1)
    A = reduz(alfa)
    G = np.stack([reduz(aceso[..., k]) for k in range(3)], -1)
    return np.clip(pre / np.maximum(A, 1e-4)[..., None], 0, 1), A, G


def sombra_no_chao(q, forca=0.62):
    """Quanto o chão está à sombra (0..1), no tamanho do quadro."""
    chao = q["ob"] == 200
    s = np.where(chao, 1 - suave(0.10, 0.35, q["luz"][..., 0] / max(1e-3, q["info"].get("chao_luz", 0.4))), 0)
    s = np.maximum(s, np.where(chao, suave(0.80, 0.25, q["ao"]), 0) * 0.9)
    tam = (q["info"]["w"], q["info"]["h"])
    return np.asarray(Image.fromarray(s.astype(np.float32)).resize(tam, Image.BOX)) * forca


# ---------------------------------------------------------------------------------------------------------------------
# Fundo e efeitos
# ---------------------------------------------------------------------------------------------------------------------
def fundo(nome, w, h, caixa=None, espelha=False, horizonte=None):
    """Um pedaço (x0, y0, x1, y1 em frações) de um cenário aprovado, cortado à proporção do quadro."""
    im = Image.open(CASA / "fundos" / f"{nome}.jpg").convert("RGB")
    W, H = im.size
    x0, y0, x1, y1 = caixa or (0, 0, 1, 1)
    x0, x1, y0, y1 = x0 * W, x1 * W, y0 * H, y1 * H
    cw, ch = x1 - x0, y1 - y0
    alvo = w / h
    if cw / ch > alvo:
        novo = ch * alvo
        x0 += (cw - novo) / 2
        x1 = x0 + novo
    else:
        novo = cw / alvo
        y0 += (ch - novo) / 2
        y1 = y0 + novo
    im = im.resize((w, h), Image.LANCZOS, box=(max(0, x0), max(0, y0), min(W, x1), min(H, y1)))
    if espelha:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    return np.asarray(im, np.float32) / 255


def vivo(a, sat=1.12, contraste=1.06):
    c = a.mean(-1, keepdims=True)
    a = c + (a - c) * sat
    return np.clip((a - 0.5) * contraste + 0.5, 0, 1)


def arrasta(a, px, angulo=0.0):
    """Desfoque de movimento a direito (a câmara a acompanhar a mota)."""
    if angulo:
        a = nd.rotate(a, angulo, axes=(1, 0), reshape=False, order=1, mode="reflect")
    a = nd.uniform_filter1d(a, int(px), axis=1, mode="reflect")
    a = nd.uniform_filter1d(a, int(px * 0.4) + 1, axis=1, mode="reflect")
    if angulo:
        a = nd.rotate(a, -angulo, axes=(1, 0), reshape=False, order=1, mode="reflect")
    return a


def riscas(w, h, n, semente=1, y=(0, 1), comp=(0.25, 0.9), esp=(1, 5), angulo=0.0):
    """Riscas de velocidade, afiadas nas pontas: máscara 0..1."""
    r = np.random.RandomState(semente)
    im = Image.new("L", (w * 2, h * 2), 0)
    d = ImageDraw.Draw(im)
    t = math.tan(math.radians(angulo))
    for _ in range(n):
        yy = (y[0] + (y[1] - y[0]) * r.rand()) * h * 2
        c = (comp[0] + (comp[1] - comp[0]) * r.rand()) * w * 2
        x0 = (r.rand() * 1.4 - 0.4) * w * 2
        g = esp[0] + (esp[1] - esp[0]) * r.rand() ** 2
        x1, xm = x0 + c, x0 + c * (0.3 + 0.4 * r.rand())
        d.polygon([(x0, yy + x0 * t), (xm, yy + xm * t - g), (x1, yy + x1 * t), (xm, yy + xm * t + g)], fill=int(130 + 125 * r.rand()))
    return np.asarray(im.resize((w, h), Image.BOX), np.float32) / 255


def halo(G, raio=14, forca=1.0):
    a = np.stack([nd.gaussian_filter(G[..., k], raio) + 0.6 * nd.gaussian_filter(G[..., k], raio * 0.35) for k in range(3)], -1)
    return np.clip(a * forca, 0, 1)


def ecra_soma(a, b):
    return 1 - (1 - np.clip(a, 0, 1)) * (1 - np.clip(b, 0, 1))


def pontos(a, w, h, passo=6, forca=0.10, angulo=30):
    """Retícula de impressão, muito leve, mais forte no escuro."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    c, s = math.cos(math.radians(angulo)), math.sin(math.radians(angulo))
    u, v = (xx * c + yy * s) / passo, (-xx * s + yy * c) / passo
    d = np.hypot(u - np.floor(u) - 0.5, v - np.floor(v) - 0.5)
    lum = a.mean(-1)
    raio = 0.10 + 0.42 * np.sqrt(np.clip(0.85 - lum, 0, 1))
    m = np.clip((raio - d) * passo * 0.9 + 0.5, 0, 1)
    return a * (1 - forca * m)[..., None]


# ---------------------------------------------------------------------------------------------------------------------
# Chão desenhado e efeitos de energia
# ---------------------------------------------------------------------------------------------------------------------
def raios(q):
    """A direção de cada píxel do quadro final, em coordenadas da cena."""
    i = q["info"]
    w, h = i["w"], i["h"]
    m = 18.0 / i["lente"]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    x = ((xx + 0.5) / w * 2 - 1) * m
    y = (1 - (yy + 0.5) / h * 2) * m * h / w
    c = np.array(i["camara"], np.float32)
    return x[..., None] * c[0] + y[..., None] * c[1] - c[2]


def solo(q, y=0.0):
    """Onde cada píxel toca no chão: (X, Z, distância), com distância 0 acima do horizonte."""
    d = raios(q)
    o = q["info"]["olho"]
    t = np.where(d[..., 1] < -1e-3, (y - o[1]) / np.minimum(d[..., 1], -1e-3), 0)
    return o[0] + d[..., 0] * t, o[2] + d[..., 2] * t, t


def mapa_ruido(X, Z, escala, semente=1, tam=256):
    g = nd.gaussian_filter(np.random.RandomState(semente).rand(tam, tam).astype(np.float32), 2.2, mode="wrap")
    g = (g - g.min()) / (g.max() - g.min())
    return nd.map_coordinates(g, [(Z * escala * 8) % tam, (X * escala * 8) % tam], order=1, mode="wrap")


ASFALTO = {"poente": ((0.30, 0.25, 0.40), (0.40, 0.33, 0.50), (0.70, 0.50, 0.56)), "noite": ((0.09, 0.11, 0.22), (0.13, 0.16, 0.30), (0.18, 0.24, 0.42)), "dia": ((0.33, 0.35, 0.42), (0.42, 0.44, 0.51), (0.62, 0.68, 0.76))}


def rua(q, fundo_, luz="poente", ate=-7.0, faixas=((-2.6, 0.12), (1.9, 0.12)), corre=0.0, reflexo=0.34, passeio=None):
    """Asfalto desenhado até à distância Z = `ate`, com manchas, fendas a tinta, faixas brancas e o cenário refletido."""
    X, Z, t = solo(q)
    h, w = t.shape
    dentro = (t > 0) & (Z > ate)
    if not dentro.any():
        return fundo_
    c0, c1, c2 = (np.array(c, np.float32) for c in ASFALTO[luz])
    n1, n2 = mapa_ruido(X, Z * 0.55, 0.55, 3), mapa_ruido(X, Z, 1.6, 7)
    dpx = np.abs(np.gradient(Z, axis=0)) + 1e-4                 # metros por píxel, para as beiras
    m = suave(0.47, 0.50, n1 * 0.75 + n2 * 0.25)
    cor = mistura(np.broadcast_to(c0, (h, w, 3)), np.broadcast_to(c1, (h, w, 3)), m)
    longe = suave(2.5, 16, t)
    cor = mistura(cor, np.broadcast_to(c2, (h, w, 3)), longe * 0.75)
    # O cenário ao contrário, borrado: a rua parece molhada, como nos desenhos aprovados.
    base = int(np.clip(np.where(dentro)[0].min(), 1, h - 1))
    alto = h - base
    topo = max(0, base - alto)
    vira_ = fundo_[topo:base][::-1]
    if vira_.shape[0] > 4:
        vira_ = np.asarray(Image.fromarray((np.clip(vira_, 0, 1) * 255).astype(np.uint8)).resize((w, alto), Image.BILINEAR), np.float32) / 255
        vira_ = nd.gaussian_filter1d(nd.gaussian_filter1d(vira_, 26, axis=0), 5, axis=1)
        r = np.zeros_like(cor)
        r[base:] = vira_
        cor = mistura(cor, r, reflexo * (0.45 + 0.55 * m) * dentro)
    fenda = np.clip(1.2 - np.abs(n1 - 0.60) / (0.0075 + 0.0016 * t), 0, 1) * suave(0.55, 0.42, n2) * (1 - longe)
    cor = mistura(cor, TINTA * 0.8 + cor * 0.18, fenda * 0.75)
    for z0, larg in faixas:
        z_ = Z + 0.018 * (n2 - 0.5)
        b = np.clip((larg / 2 - np.abs(z_ - z0)) / dpx + 0.5, 0, 1) * suave(0.24, 0.34, n2 + 0.12)
        cor = mistura(cor, np.array([0.93, 0.86, 0.86], np.float32) * (0.45 if luz == "noite" else 1.0), b * 0.88)
    out = np.where(dentro[..., None], cor, fundo_)
    beira = np.clip(1.6 - np.abs(Z - ate) / dpx / 1.6, 0, 1) * (t > 0)      # o lancil a tinta
    return mistura(out, TINTA * 0.9, beira * 0.85)


def encosta(q, nome, ate=-7.0, caixa=None, pe=0.97, largura=1.0, meio=0.5, espelha=False, sat=1.12):
    """Põe um cenário de pé à distância `ate`: a linha `pe` (fração da altura) assenta no chão dessa distância."""
    i = q["info"]
    w, h = i["w"], i["h"]
    _, Z, t = solo(q)
    col = np.where((t[:, w // 2] > 0) & (Z[:, w // 2] > ate))[0]
    y0 = int(col.min()) if len(col) else h
    im = Image.open(CASA / "fundos" / f"{nome}.jpg").convert("RGB")
    if caixa:
        im = im.crop([int(a * b) for a, b in zip(caixa, (*im.size, *im.size))])
    if espelha:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    esc = max(w * largura / im.size[0], y0 / (pe * im.size[1]))
    im = im.resize((round(im.size[0] * esc), round(im.size[1] * esc)), Image.LANCZOS)
    x = round(min(0, max(w - im.size[0], w / 2 - meio * im.size[0])))
    y = round(y0 - pe * im.size[1])
    folha = Image.new("RGB", (w, h))
    folha.paste(im, (x, y))
    sobra = y + im.size[1]
    if sobra < h:                                             # por baixo, a última linha repetida (o chão tapa-a)
        folha.paste(im.crop((0, im.size[1] - 2, im.size[0], im.size[1])).resize((im.size[0], h - sobra + 2)), (x, sobra - 1))
    return vivo(np.asarray(folha, np.float32) / 255, sat)


def jato(out, a, b, larg, cor=(0.30, 0.95, 0.92), semente=1, forca=1.0):
    """Uma língua de energia de `a` a `b` (píxeis): miolo branco, corpo claro e franja de cor, a ondular."""
    h, w, _ = out.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    a, b = np.array(a, np.float32), np.array(b, np.float32)
    d = b - a
    L = float(np.hypot(*d)) + 1e-3
    ux, uy = d / L
    s = ((xx - a[0]) * ux + (yy - a[1]) * uy) / L
    p = ((xx - a[0]) * -uy + (yy - a[1]) * ux)
    r = np.random.RandomState(semente)
    f = r.rand(4) * 6.28
    onda = (0.05 * np.sin(s * 9 + f[0]) + 0.035 * np.sin(s * 21 + f[1])) * larg * 2 * np.clip(s, 0, 1)
    perfil = np.where((s > -0.04) & (s < 1), np.clip(s * 14 + 0.6, 0, 1) * np.maximum(1 - s, 0) ** 0.62 * (1 + 0.16 * np.sin(s * 26 + f[2]) + 0.08 * np.sin(s * 57 + f[3])), 0)
    q_ = np.abs(p - onda) / np.maximum(larg * perfil, 1e-3)
    q_ = np.where(perfil > 0, q_, 9)
    c = np.array(cor, np.float32)
    franja = suave(1.02, 0.92, q_) * np.clip(1.15 - s * 0.8, 0, 1) * forca
    out = mistura(out, c, franja * 0.88)
    out = mistura(out, c * 0.35 + 0.65, suave(0.66, 0.58, q_) * np.clip(1.2 - s, 0, 1) * forca)
    out = mistura(out, np.ones(3, np.float32), suave(0.36, 0.28, q_) * np.clip(1.25 - s * 1.2, 0, 1) * forca)
    return out


def clarao(out, c, raio, cor=(0.4, 0.95, 0.95), forca=0.8, achata=1.0):
    h, w, _ = out.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.hypot(xx - c[0], (yy - c[1]) / achata) / raio
    return ecra_soma(out, np.exp(-(d * 1.9) ** 2)[..., None] * np.array(cor, np.float32) * forca)


def foge(a, c, forca=0.10, passos=18):
    """Desfoque a fugir de um ponto (fração da largura e da altura): a velocidade vista de frente."""
    h, w, _ = a.shape
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    cx, cy = c[0] * w, c[1] * h
    soma = np.zeros_like(a)
    for k in range(passos):
        z = 1 - forca * k / passos
        soma += np.asarray(im.resize((w, h), Image.BILINEAR, box=(cx - cx * z, cy - cy * z, cx + (w - cx) * z, cy + (h - cy) * z)), np.float32) / 255
    return soma / passos


def raios_foco(w, h, c, n=90, semente=2, vazio=0.42, esp=(0.004, 0.020)):
    """Linhas de foco: cunhas que apontam para um ponto e param antes dele. Máscara 0..1."""
    r = np.random.RandomState(semente)
    im = Image.new("L", (w * 2, h * 2), 0)
    d = ImageDraw.Draw(im)
    cx, cy, R = c[0] * w * 2, c[1] * h * 2, math.hypot(w, h) * 2
    for _ in range(n):
        a, g = r.rand() * math.tau, esp[0] + (esp[1] - esp[0]) * r.rand() ** 2
        r0 = (vazio + 0.34 * r.rand() ** 1.5) * min(w, h) * (1 + 0.35 * abs(math.cos(a)))
        d.polygon([(cx + math.cos(a) * r0, cy + math.sin(a) * r0), (cx + math.cos(a - g) * R, cy + math.sin(a - g) * R), (cx + math.cos(a + g) * R, cy + math.sin(a + g) * R)], fill=255)
    return np.asarray(im.resize((w, h), Image.BOX), np.float32) / 255


def px(q, p):
    return p[0] * q["info"]["w"], p[1] * q["info"]["h"]


def fogo_da_mota(out, q, larg=30, alcance=1.0, forca=1.0):
    """As turbinas de trás e o ar quente debaixo dos discos."""
    for k, (a, b) in enumerate(q["info"].get("jatos", [])):
        a, b = np.array(px(q, a)), np.array(px(q, b))
        out = jato(out, a, a + (b - a) * alcance, larg, semente=k + 3, forca=forca)
        out = clarao(out, a, larg * 2.6, forca=0.55 * forca)
    for p in q["info"].get("discos", []):
        x, y = px(q, p)
        out = clarao(out, (x, y + larg * 0.35), larg * 3.2, (0.25, 0.85, 0.85), 0.55, 0.42)
    return out


def monta(q, bg, luz="poente", caras=None, sombra=0.62, sombra_arrasto=0, brilho=1.0, entre=None, **mais):
    """Fundo, sombra no chão, o que fica entre o fundo e os robôs, robôs e luzes."""
    cor, A, G = pinta(q, luz, caras, **mais)
    L = LUZES[luz]
    s = sombra_no_chao(q, sombra)
    if sombra_arrasto:
        s = nd.uniform_filter1d(s, int(sombra_arrasto), axis=1)
    out = bg * (1 - s[..., None]) + bg * np.array(L["chao"], np.float32) * s[..., None]
    if entre is not None:
        out = entre(out, q)
    out = mistura(out, cor, A)
    out = ecra_soma(out, halo(G, 13) * 0.75 * brilho)
    q["figura"] = np.dstack([np.clip(mistura(cor, ecra_soma(cor, halo(G, 13) * 0.75 * brilho), 1.0), 0, 1), A])
    return np.clip(out, 0, 1)


def guarda(a, nome):
    p = CASA / "quadros"
    p.mkdir(exist_ok=True)
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(p / f"{nome}.png")
    print("TINTA", nome)


if __name__ == "__main__":
    import importlib
    cap = sys.argv[1]                                       # c01: os quadros de c01.py com a tinta de c01_tinta.py
    m = importlib.import_module(cap + "_tinta")
    for nome in sys.argv[2:]:
        chave = nome.replace(".", "-") if "." in nome else f"{cap}-{nome}"
        q = le(chave) if (CASA / "exr" / f"{chave}.exr").exists() else {}
        guarda(getattr(m, nome)(q), chave)
        if "figura" in q:
            Image.fromarray((np.clip(q["figura"], 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(CASA / "quadros" / f"{chave}_fig.png")
