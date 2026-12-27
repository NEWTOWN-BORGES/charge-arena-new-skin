"""Monta as folhas a partir do guião: reparte a página, põe os quadros e arruma sozinha as legendas e os balões.

Cada balão procura o sítio livre mais perto de quem fala, sem tapar caras, pela ordem de leitura.
"""
import json
import math

import numpy as np
from PIL import Image
from scipy import ndimage as nd

from casa import CASA
from grelha import H, W, caixa, reparte  # noqa: F401
from pagina import Pagina  # noqa: E402

SONS = {"fogo": ((255, 236, 150), (255, 84, 40), (120, 20, 40)), "ciano": ((190, 255, 250), (36, 170, 220), (20, 50, 110)), "roxo": ((240, 214, 255), (150, 70, 240), (50, 16, 90)),
        "ouro": ((255, 250, 190), (255, 180, 40), (130, 60, 10)), "verde": ((226, 255, 170), (70, 190, 70), (16, 70, 40)), "aco": ((255, 255, 255), (150, 170, 196), (40, 50, 74)),
        "rubro": ((255, 210, 200), (240, 50, 64), (90, 10, 24))}


K = 6                                                       # a grelha da procura


def _ocupado(chave, pts, extra):
    x0, y0, w, h = caixa(pts)
    gw, gh = w // K + 1, h // K + 1
    o = np.zeros((gh, gw), np.float32)
    f = CASA / "quadros" / f"{chave}_fig.png"
    info = {}
    if f.exists():
        a = np.asarray(Image.open(f).split()[3].resize((gw, gh), Image.BOX), np.float32) / 255
        o += np.clip(a * 1.6, 0, 1)
        info = json.loads((CASA / "exr" / f"{chave}.json").read_text())
    yy, xx = np.mgrid[0:gh, 0:gw].astype(np.float32) * K
    for nome, (cx, cy, r) in info.get("cabecas", {}).items():
        o += np.clip(1.35 - np.hypot(xx - cx * w, yy - cy * h) / max(r, 1), 0, 0.35) / 0.35 * 7
    for nome, m in info.get("mundo", {}).items():           # nem o que está a acontecer
        if nome in ("bate", "buraco", "bum", "bum0", "rocha0", "sol", "chip", "cano", "taca", "elo0", "boca0") and "olho" in info:
            e = np.array(info["camara"], float)
            v = np.array(m, float) - np.array(info["olho"], float)
            z = max(-(v @ e[2]), 0.02)
            f = info["lente"] / 36.0 / z
            px, py = w / 2 + (v @ e[0]) * f * w, h / 2 - (v @ e[1]) * f * w
            o += (np.hypot(xx - px, yy - py) < (0.055 if nome == "cano" else 0.095) * W) * 5.0
    for cx, cy, r in extra:                                 # o que não se pode tapar (frações do quadro)
        o += (np.hypot(xx - cx * w, yy - cy * h) < r * w) * 5.0
    from PIL import ImageDraw
    m = Image.new("L", (gw, gh), 0)
    ImageDraw.Draw(m).polygon([((x - x0) / K, (y - y0) / K) for x, y in pts], fill=255)
    dentro = nd.distance_transform_edt(np.asarray(m) > 127) * K
    o += (dentro < 24) * 60.0
    return o, info


def _soma(o):
    return np.pad(o, ((1, 0), (1, 0))).cumsum(0).cumsum(1)


def _procura(o, a, b, custo):
    """O melhor centro para um retângulo de meia largura `a` e meia altura `b` (píxeis do quadro)."""
    gh, gw = o.shape
    ia, ib = int(math.ceil(a / K)), int(math.ceil(b / K))
    if 2 * ia + 1 >= gw or 2 * ib + 1 >= gh:
        return None
    s = _soma(o)
    cy, cx = np.mgrid[ib:gh - ib, ia:gw - ia]
    tapa = s[cy + ib, cx + ia] - s[cy - ib, cx + ia] - s[cy + ib, cx - ia] + s[cy - ib, cx - ia]
    c = 1000 * tapa / (4 * ia * ib) + custo(cx * K, cy * K)
    k = np.unravel_index(np.argmin(c), c.shape)
    return float(c[k]), float(cx[k] * K), float(cy[k] * K)


def pagina(cap, n, filas, titulo=None):
    """`filas`: [(altura, coluna, [painel])]; um painel é um dict com chave, falas, leg, som, livre."""
    p = Pagina()
    pts = reparte(filas)
    paineis = [q for f in filas for q in f[2]]
    for q, poli in zip(paineis, pts):
        x0, y0, w, h = caixa(poli)
        p.quadro(q["chave"], poli, onde=(x0, y0))
    for i, (q, poli) in enumerate(zip(paineis, pts)):
        x0, y0, w, h = caixa(poli)
        o, info = _ocupado(q["chave"], poli, q.get("livre", []))
        cabs = info.get("cabecas", {})
        if i == 0 and titulo:
            tx, ty, tam = 48, 92, titulo[2] if len(titulo) > 2 else 128
            p.titulo(titulo[0], titulo[1], tx, ty, tam)
            from PIL import ImageFont
            from pagina import SOM
            larg = ImageFont.truetype(str(SOM), tam).getlength(titulo[1])
            o[int((ty - 30) / K):int((ty + 80 + tam * 1.05 + Pagina.acento(titulo[1])) / K), 0:int((tx + larg + 60) / K)] += 40
        for s in q.get("som", []):
            texto, sx, sy, tam, ang, *est = s
            c0, c1, c2 = SONS[est[0] if est else "fogo"]
            p.som(texto, x0 + sx * w, y0 + sy * h, tam, ang, c0, c1, sombra=c2)
            r = 0.30 * tam * len(texto) * 0.80
            yy, xx = np.mgrid[0:o.shape[0], 0:o.shape[1]] * K
            o += ((np.abs(xx - sx * w) < r) & (np.abs(yy - sy * h) < tam * 0.62)) * 25.0
        for leg in q.get("leg", []):
            texto, canto = (leg, None) if isinstance(leg, str) else leg
            melhor = None
            for larg in (300, 380, 460, 560, 680):
                lw, lh = Pagina.mede_legenda(texto, larg)
                def custo(cx, cy, lw=lw, lh=lh):
                    e, d, c, b = cx - lw / 2, w - cx - lw / 2, cy - lh / 2, h - cy - lh / 2
                    quer = {None: np.minimum(e, d) + np.minimum(c, b * 1.15), "ce": e + c, "cd": d + c, "be": e + b, "bd": d + b}[canto]
                    return quer * 0.5 + 0.02 * lw
                r = _procura(o, lw / 2 + 6, lh / 2 + 6, custo)
                if r and (melhor is None or r[0] < melhor[0]):
                    melhor = (*r, lw, lh, larg)
            if melhor is None:
                print("LEGENDA NÃO COUBE", q["chave"], texto)
                continue
            _, cx, cy, lw, lh, larg = melhor
            p.legenda(texto, x0 + cx - lw / 2, y0 + cy - lh / 2, larg)
            o[max(0, int((cy - lh / 2 - 8) / K)):int((cy + lh / 2 + 8) / K), max(0, int((cx - lw / 2 - 8) / K)):int((cx + lw / 2 + 8) / K)] += 80
        antes = []
        for fala in q.get("falas", []):
            quem, texto, *resto = fala
            op = resto[0] if resto else {}
            tipo = op.get("tipo", "fala")
            tam = op.get("tam", 38 if w > 700 else 34)
            if quem in cabs:
                bx, by, br = cabs[quem][0] * w, cabs[quem][1] * h, cabs[quem][2]
            else:
                f = op.get("de", (0.5, 1.15))
                bx, by, br = f[0] * w, f[1] * h, 4
            melhor = None
            for larg in (230, 290, 350, 420, 500, 590, 700):
                if larg > w * 0.84:
                    continue
                a, b = Pagina.mede(texto, larg, tam, tipo)
                def custo(cx, cy, a=a, b=b):
                    c = 0.30 * np.hypot((cx - bx) * 0.9, cy - by) + 90.0 * (cy > by + br * 0.4) + 26 * abs(math.log(a / b / 2.1)) + 0.03 * cy
                    for ax, ay, aa, ab in antes:            # lê-se depois dos outros: mais abaixo, ou ao lado para a direita
                        c = c + 500.0 * ((cy < ay - 8) | ((cx < ax) & (cy < ay + 0.75 * (ab + b)))) + 0.10 * np.abs(cy - ay - ab - b)
                    if "em" in op:
                        c = c + 2.0 * np.hypot(cx - op["em"][0] * w, cy - op["em"][1] * h)
                    return c
                r = _procura(o, a * 1.0, b * 1.0, custo)
                if r and (melhor is None or r[0] < melhor[0]):
                    melhor = (*r, a, b, larg)
            if melhor is None:
                print("BALÃO NÃO COUBE", q["chave"], texto)
                continue
            c, cx, cy, a, b, larg = melhor
            if c > 700:
                print("APERTADO", q["chave"], round(c), texto[:40])
            dx, dy = cx - bx, cy - by
            d = math.hypot(dx, dy) + 1e-6
            bico = (bx + dx / d * br * 1.18, by + dy / d * br * 1.18)
            # Se o balão já toca na cabeça, a cauda fica curta mas vê-se.
            cauda = None if op.get("sem_cauda") else (x0 + bico[0], y0 + bico[1])
            p.balao(texto, x0 + cx, y0 + cy, larg, cauda, tam, tipo)
            antes.append((cx, cy, a, b))
            o[max(0, int((cy - b - 8) / K)):int((cy + b + 8) / K), max(0, int((cx - a - 8) / K)):int((cx + a + 8) / K)] += 80
    if q.get("fim"):
        p.som(q["fim"], W / 2, H - 150, 96, -2, (255, 255, 255), (214, 240, 255), sombra=(60, 30, 110))
    return p.salva(f"{cap}-P{n:02d}")
