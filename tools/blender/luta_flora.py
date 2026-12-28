"""As plantas do BROTO na LUTA, com o acabamento do modelo dele: raízes, troncos, a árvore, folhas, flores e cogumelos.

    python3 tools/blender/luta_flora.py            (a textura faz-se à parte: luta_flora_textura.py)
    python3 tools/blender/luta_flora.py --jardim   (só o jardim da transformação do BROTO: art/fight/jardim.glb)

Escreve art/fight/flora.glb: uma malha por planta, já crescida, com a sombra de contacto cozida no Cycles. Quem as faz crescer é o
sombreador (shaders/fight_planta.gdshader), por isso cada vértice leva:
    COLOR      a tinta (linear) e o acabamento em A (CASCA, CERNE, FOLHA ...)
    TEXCOORD_0 o sítio na textura art/fight/flora.png
    TEXCOORD_1 (sombra de contacto, musgo na casca / quanto baloiça na folha)
    TEXCOORD_2 e 3 (x, y, z do miolo para onde encolhe, altura da planta em que nasce: 0 no chão, 1 na ponta) = CUSTOM0 no jogo
Tudo nas medidas do jogo: Y para cima, +Z para a frente, metros.
"""
import json
import math
import struct
import sys
import time
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "fight" / "flora.glb"
GARDEN = ROOT / "art" / "fight" / "jardim.glb"
SHEET = ROOT / "art" / "fight" / "flora.png"

CASCA, CERNE, FOLHA, PETALA, MUSGO, TERRA, LISO, LUZ = 1.0, 0.9, 0.8, 0.7, 0.6, 0.5, 0.4, 0.2
G = 16 / 1024.0
R_BARK = (G, 0.5 - G)
R_LEAF = (0.5 + G, 1 - G, G, 0.5 - G)
R_PETAL = (0.5 + G, 0.75 - G, 0.5 + G, 1 - G)
R_GRAIN = (0.75 + G, 1 - G, 0.5 + G, 1 - G)


def lin(code, much=1.0):
    c = np.array([int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return np.clip(c * much, 0, 1)


BARK = [lin("a8743f"), lin("8f5f38"), lin("b98a52"), lin("7d5636")]
ROOT_TIP = lin("d9b27a")
VINE = lin("6f8f34")
HEART = [lin("e8bd7c"), lin("b98148")]
LEAVES = [lin("4e9a35"), lin("6fb93c"), lin("358039"), lin("8ccb4a")]
MOSS = [lin("6f9a2e"), lin("8db63c"), lin("4f7f2f")]
DIRT = lin("5a4030")
STONES = [lin("a39a8b"), lin("c4bbaa"), lin("857b6e"), lin("8a6b50")]
CAPS = [lin("e0632f"), lin("f0a03a"), lin("d8452f")]
GOLD = lin("ffc02e")

dice = np.random.default_rng(1)
_H = None


def bark_height():
    """A altura da casca, em pequeno: o relevo grosso da malha segue o desenho da textura."""
    global _H
    if _H is None:
        from PIL import Image
        a = np.asarray(Image.open(SHEET).convert("RGBA"))[:, 16:496, 2].astype(float) / 255
        a = a.reshape(64, 16, 32, 15).mean((1, 3))
        for axis in (0, 1):
            a = (np.roll(a, 1, axis) + 2 * a + np.roll(a, -1, axis)) / 4
        _H = (a - a.min()) / (a.max() - a.min())
    return _H


def bark_at(u, v):
    h = bark_height()
    x, y = (u % 1.0) * 32, (v % 1.0) * 64
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - x0, y - y0
    a = h[y0 % 64, x0 % 32] * (1 - fx) + h[y0 % 64, (x0 + 1) % 32] * fx
    b = h[(y0 + 1) % 64, x0 % 32] * (1 - fx) + h[(y0 + 1) % 64, (x0 + 1) % 32] * fx
    return a * (1 - fy) + b * fy


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def wry(much, n=None):
    return dice.uniform(-much, much, n)


def bezier(points, n):
    """O caminho macio do jogo (fight_flora.gd, _path): passa por todos os pontos."""
    p = np.asarray(points, float)
    last = len(p) - 1
    out = []
    for k in range(n):
        s = k / (n - 1) * last
        a = min(int(s), last - 1)
        t = s - a
        p0, p1, p2, p3 = p[max(a - 1, 0)], p[a], p[a + 1], p[min(a + 2, last)]
        out.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    return np.array(out)


class Way:
    """Um caminho com régua: ponto, direção e lados em qualquer altura s (0..1, ao comprido)."""

    def __init__(self, points, fine=120):
        p = bezier(points, fine) if len(points) < 12 else np.asarray(points, float)
        d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
        self.long = d[-1]
        s = np.linspace(0, 1, fine)
        self.p = np.stack([np.interp(s * d[-1], d, p[:, k]) for k in range(3)], 1)
        self.t = unit(np.gradient(self.p, axis=0))
        side = np.cross(self.t[0], [0.31, 0.17, 0.93])
        sides = []
        for t in self.t:
            side = unit(side - t * side.dot(t))
            sides.append(side)
        self.a = np.array(sides)
        self.b = np.cross(self.t, self.a)
        self.s = s

    def _pick(self, what, s):
        s = np.clip(s, 0, 1)
        return np.stack([np.interp(s, self.s, what[:, k]) for k in range(3)], -1)

    def at(self, s):
        return self._pick(self.p, s)

    def dir(self, s):
        return unit(self._pick(self.t, s))

    def out(self, s, angle):
        """Para fora do caminho, neste ângulo."""
        angle = np.asarray(angle, float)[..., None]
        return unit(self._pick(self.a, s) * np.cos(angle) + self._pick(self.b, s) * np.sin(angle))


def fat(values, s):
    return np.interp(s, np.linspace(0, 1, len(values)), values)


class Plant:
    def __init__(self, name, seed):
        global dice
        dice = np.random.default_rng(seed)
        self.name = name
        self.parts = []
        self.count = 0

    def add(self, v, n, uv, rgb, finish, pivot, s, tris, extra=0.0):
        v = np.asarray(v, float).reshape(-1, 3)
        m = len(v)
        full = lambda x, k: np.broadcast_to(np.asarray(x, float), (m, k)).copy() if k > 1 else np.broadcast_to(np.asarray(x, float), (m,)).copy()
        n = unit(np.asarray(n, float).reshape(-1, 3))
        tris = np.asarray(tris, int).reshape(-1, 3)
        # As faces viradas para onde as normais apontam.
        face = np.cross(v[tris[:, 1]] - v[tris[:, 0]], v[tris[:, 2]] - v[tris[:, 0]])
        wrong = (face * n[tris].sum(1)).sum(1) < 0
        tris[wrong] = tris[wrong][:, ::-1]
        good = np.linalg.norm(face, axis=1) > 1e-9
        self.parts.append((v, n, full(uv, 2), np.clip(full(rgb, 3), 0, 1), full(finish, 1), full(pivot, 3), full(s, 1), full(extra, 1), tris[good] + self.count))
        self.count += m

    def skin(self, core, out, far):
        """O ponto da casca que se encontra a vir de fora para o miolo, e para onde está virada."""
        if getattr(self, "_seen", None) != self.count:
            v = np.concatenate([p[0] for p in self.parts])
            n = np.concatenate([p[1] for p in self.parts])
            tris = np.concatenate([p[8] for p in self.parts if p[4][0] > 0.95])
            self._seen, self._n, self._tris = self.count, n, tris
            self._a, self._e1, self._e2 = v[tris[:, 0]], v[tris[:, 1]] - v[tris[:, 0]], v[tris[:, 2]] - v[tris[:, 0]]
        start, d = np.asarray(core) + out * far, -np.asarray(out)
        near = np.linalg.norm(np.cross(self._a - core, d), axis=1) < far
        a, e1, e2 = self._a[near], self._e1[near], self._e2[near]
        h = np.cross(d, e2)
        det = (e1 * h).sum(1)
        ok = np.abs(det) > 1e-12
        inv = 1 / np.where(ok, det, 1)
        w = start - a
        u = (w * h).sum(1) * inv
        q = np.cross(w, e1)
        v = (d * q).sum(1) * inv
        t = (e2 * q).sum(1) * inv
        ok &= (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 0) & (t < far)
        if not ok.any():
            return None
        k = np.where(ok, t, 1e9).argmin()
        tri = self._tris[near][k]
        n = unit(self._n[tri[0]] * (1 - u[k] - v[k]) + self._n[tri[1]] * u[k] + self._n[tri[2]] * v[k])
        return start + d * t[k], n

    def grid(self, P, uv, rgb, finish, pivot, s, extra=0.0, wrap=False, outward=None, normals=None):
        """Uma grelha (linhas, colunas) de pontos, com as normais tiradas da própria forma."""
        P = np.asarray(P, float)
        rows, cols = P.shape[:2]
        if normals is None:
            du = np.empty_like(P)
            if wrap:
                q = P[:, :-1]
                d = np.roll(q, -1, 1) - np.roll(q, 1, 1)
                du[:, :-1], du[:, -1] = d, d[:, 0]
            else:
                du = np.gradient(P, axis=1)
            dv = np.gradient(P, axis=0)
            normals = unit(np.cross(du, dv))
            if outward is not None:
                flip = (normals * outward).sum(-1, keepdims=True).mean() < 0
                normals = -normals if flip else normals
        i = np.arange(rows * cols).reshape(rows, cols)
        a, b, c, d = i[:-1, :-1].ravel(), i[:-1, 1:].ravel(), i[1:, 1:].ravel(), i[1:, :-1].ravel()
        tris = np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])
        flat = lambda x, k: np.broadcast_to(np.asarray(x, float), (rows, cols, k) if k > 1 else (rows, cols)).reshape((-1, k) if k > 1 else (-1,))
        self.add(P.reshape(-1, 3), normals.reshape(-1, 3), flat(uv, 2), flat(rgb, 3), flat(finish, 1), flat(pivot, 3), flat(s, 1), tris, flat(extra, 1))


# ---- as peças

def limb(m, way, thick, sides, s=(0.0, 1.0), step=0.045, tint=None, moss=0.0, relief=0.16, flute=0.07, twist=0.0, tile=1.5, part=(0.0, 1.0),
         tip=None, bead=0.05, finish=CASCA, only=(0.0, 1.0), folds=None):
    """Uma raiz ou um tronco: tubo com casca de verdade, estrias torcidas e barrigas. `s` = as alturas da planta entre as quais cresce."""
    rows = max(5, int(math.ceil(way.long * (only[1] - only[0]) / step)) + 1)
    t = np.linspace(only[0], only[1], rows)
    k = np.linspace(0, 1, sides + 1)
    seed = dice.uniform(0, 10, 4)
    ang = k[None, :] * 2 * math.pi + twist * t[:, None] * 2 * math.pi + seed[0]
    r = np.maximum(fat(thick, t), 0.0008)[:, None]
    v = t[:, None] * way.long / tile + seed[1] + 0 * ang
    if folds is None:
        folds = 1 if part[1] < 1 else max(2, 2 * int(round(2 * math.pi * float(np.mean(thick)) / 1.1)))
    fold = np.abs((k * folds + 1) % 2 - 1) if folds > 1 else k
    u = part[0] + (part[1] - part[0]) * fold[None, :] + 0 * ang
    bump = bark_at(u, v)
    r = r * (1 + relief * (bump - 0.55) + flute * np.cos(3 * ang + seed[2] + 2.0 * t[:, None]) + bead * np.sin(t[:, None] * way.long * 7 + seed[3]))
    centre = way.at(t)
    A, B = way._pick(way.a, t), way._pick(way.b, t)
    P = centre[:, None] + r[..., None] * (np.cos(ang)[..., None] * A[:, None] + np.sin(ang)[..., None] * B[:, None])
    out = np.cos(ang)[..., None] * A[:, None] + np.sin(ang)[..., None] * B[:, None]
    tint = BARK[dice.integers(len(BARK))] if tint is None else tint
    rgb = np.broadcast_to(tint, (rows, sides + 1, 3)).copy()
    if tip is not None:
        k_tip = np.clip((t - tip[0]) / (1 - tip[0]), 0, 1)[:, None, None] ** 1.5
        rgb = rgb * (1 - k_tip) + tip[1] * k_tip
    grow = s[0] + (s[1] - s[0]) * (t - only[0]) / max(only[1] - only[0], 1e-6)
    uv = np.stack([R_BARK[0] + (R_BARK[1] - R_BARK[0]) * u, -v], -1)
    wet = np.broadcast_to(np.asarray(moss, float).reshape(-1, 1) if np.ndim(moss) else moss, (rows, sides + 1)) * np.clip(0.35 + 0.65 * out[..., 1], 0, 1)
    m.grid(P, uv, rgb, finish, centre[:, None], grow[:, None], wet, wrap=True, outward=out)


def braid(m, way, thick, strands, turns, sides, s=(0.0, 1.0), moss=0.6, step=0.045, spread=0.60, body=0.60, **more):
    """Várias raízes torcidas umas nas outras."""
    fine = np.linspace(0, 1, 90)
    r = fat(thick, fine)
    turn = dice.uniform(0, 6.28)
    for k in range(strands):
        a = 2 * math.pi * k / strands + turns * 2 * math.pi * fine + turn + 0.35 * np.sin(fine * 9 + k * 2.1)
        line = way.at(fine) + way.out(fine, a) * (r * spread * (1 + 0.10 * np.sin(fine * 13 + k)))[:, None]
        limb(m, Way(line, 90), r * body * dice.uniform(0.90, 1.12), sides, s, step, moss=moss, twist=dice.uniform(-0.25, 0.25), **more)


def wrap(m, way, thick, r, turns, s=(0.05, 0.95), sides=6, tint=None, phase=None, step=0.05, leaves=0, size=0.12, gap=1.12, moss=0.2, part=(0.0, 0.45)):
    """Uma gavinha enrolada no tronco, com folhinhas."""
    fine = np.linspace(s[0], s[1], 80)
    phase = dice.uniform(0, 6.28) if phase is None else phase
    a = phase + turns * 2 * math.pi * (fine - s[0]) / (s[1] - s[0]) + 0.5 * np.sin(fine * 11 + phase)
    wide = fat(thick, fine) * gap + r * 0.5
    line = way.at(fine) + way.out(fine, a) * wide[:, None]
    inner = Way(line, 80)
    limb(m, inner, [r, r * 1.05, r * 0.85, r * 0.6, r * 0.12], sides, s, step, tint=VINE if tint is None else tint, moss=moss, relief=0.10, flute=0.03, tile=0.7,
         part=part)
    for k in range(leaves):
        q = (k + dice.uniform(0.2, 0.8)) / leaves
        spot = inner.at(q)
        real = s[0] + (s[1] - s[0]) * q
        out = unit(spot - way.at(real))
        leaf(m, spot + out * r * 0.6, out * 0.9 + inner.dir(q) * dice.uniform(-0.5, 0.9) + [0, 0.25, 0], out + [0, 0.8, 0], size * dice.uniform(0.75, 1.25), real, heart=True)


def leaf(m, base, along, up, size, s, tint=None, curl=None, wide=None, heart=False, rows=8, cols=6, stalk=True, flutter=1.0):
    """Uma folha: lâmina com a nervura, dobrada pelo meio, a cair na ponta, com a borda ondulada."""
    base = np.asarray(base, float)
    along = unit(along)
    up = np.asarray(up, float)
    up = up - along * along.dot(up)
    up = unit(up if np.linalg.norm(up) > 1e-3 else np.cross(along, [1, 0.2, 0.1]))
    side = np.cross(along, up)
    curl = math.radians(dice.uniform(25, 70) if curl is None else curl)
    wide = (0.62 if heart else 0.44) * dice.uniform(0.9, 1.1) if wide is None else wide
    pre = 0.16 if stalk else 0.0
    t = np.linspace(0, 1, rows)
    a = curl * t
    # O arco: a direção roda de `along` para baixo de `up`.
    dx = np.cumsum(np.r_[0, np.cos((a[1:] + a[:-1]) / 2) / (rows - 1)])
    dy = -np.cumsum(np.r_[0, np.sin((a[1:] + a[:-1]) / 2) / (rows - 1)])
    spine = base + (along * pre + along * dx[:, None] + up * dy[:, None]) * size
    normal = up * np.cos(a)[:, None] + along * np.sin(a)[:, None]
    if heart:
        half = np.interp(t, [0, 0.06, 0.18, 0.34, 0.55, 0.78, 0.92, 1], [0.10, 0.62, 0.95, 1.0, 0.82, 0.45, 0.17, 0.0])
        back = np.interp(t, [0, 0.2, 1], [0.16, 0.0, 0.0])
    else:
        half = np.interp(t, [0, 0.12, 0.28, 0.45, 0.62, 0.8, 0.92, 1], [0.07, 0.46, 0.84, 1.0, 0.92, 0.58, 0.26, 0.0])
        back = 0 * t
    half = half * wide * 0.5
    x = np.linspace(-1, 1, cols + 1)
    ripple = 0.05 * np.sin(t[:, None] * 17 + dice.uniform(0, 6)) * np.abs(x)[None] ** 2
    fold = 0.55 * half[:, None] * np.abs(x)[None] ** 1.3
    P = spine[:, None] + side * (x[None] * half[:, None] * size)[..., None] + normal[:, None] * ((fold + ripple * wide) * size)[..., None] - along * (back[:, None] * np.abs(x)[None] ** 2 * wide * size)[..., None]
    tint = LEAVES[dice.integers(len(LEAVES))] * dice.uniform(0.85, 1.15) if tint is None else tint
    rgb = tint * (0.78 + 0.34 * t[:, None, None]) * np.ones((rows, cols + 1, 3))
    uv = np.stack([R_LEAF[0] + (R_LEAF[1] - R_LEAF[0]) * np.broadcast_to((x + 1) / 2, (rows, cols + 1)), R_LEAF[3] - (R_LEAF[3] - R_LEAF[2]) * np.broadcast_to(t[:, None], (rows, cols + 1))], -1)
    m.grid(P, uv, rgb, FOLHA, base, s, np.broadcast_to(t[:, None], (rows, cols + 1)) * flutter, outward=normal[:, None])
    if stalk:
        q = np.linspace(0, 1, 3)
        k = np.linspace(0, 1, 5) * 2 * math.pi
        ring = (np.cos(k)[:, None] * side + np.sin(k)[:, None] * up)
        S = base + along * (q[:, None, None] * (pre + 0.10) * size) + ring[None] * (0.016 * size * (1.25 - 0.5 * q))[:, None, None]
        m.grid(S, (R_BARK[0] + 0.02, 0.0), tint * 0.8, LISO, base, s, 0.0, wrap=True, outward=ring[None])


def blossom(m, centre, axis, size, s, petals=5, open_=72, double=False, rows=6, cols=4, shade=None):
    """Uma flor: pétalas em taça com o entalhe na ponta, estames de cabeça dourada e o cálice verde por baixo."""
    centre = np.asarray(centre, float)
    y = unit(axis)
    x = unit(np.cross(y, [0.31, 0.2, 0.93] if abs(y[1]) > 0.5 else [0, 1, 0.1]))
    z = np.cross(y, x)
    shade = dice.uniform(0, 1) if shade is None else shade
    phase = dice.uniform(0, 6.28)
    rings = [(petals, open_, 0.50, 0.0)] + ([(petals, open_ * 0.62, 0.38, math.pi / petals)] if double else [])
    t = np.linspace(0, 1, rows)
    e = np.linspace(-1, 1, cols + 1)
    for many, wide_open, long_, turn in rings:
        for k in range(many):
            a = phase + turn + 2 * math.pi * k / many + wry(0.05)
            out = x * math.cos(a) + z * math.sin(a)
            side = -x * math.sin(a) + z * math.cos(a)
            tilt = math.radians(wide_open + wry(7)) * (0.55 + 0.45 * t)
            run = np.cumsum(np.r_[0, np.sin((tilt[1:] + tilt[:-1]) / 2) / (rows - 1)])
            rise = np.cumsum(np.r_[0, np.cos((tilt[1:] + tilt[:-1]) / 2) / (rows - 1)])
            half = np.interp(t, [0, 0.2, 0.5, 0.75, 0.92, 1], [0.12, 0.30, 0.52, 0.56, 0.42, 0.26]) * 0.78
            notch = 0.10 * np.clip((t - 0.7) / 0.3, 0, 1)[:, None] * np.exp(-(e / 0.35) ** 2)[None]
            cup = 0.30 * half[:, None] * e[None] ** 2 + 0.03 * np.sin(e[None] * 5 + k) * t[:, None] ** 3
            up = y[None] * np.sin(tilt)[:, None] - out[None] * np.cos(tilt)[:, None]
            P = centre + (out[None, None] * (0.05 + (run[:, None] - notch))[..., None] + y[None, None] * rise[:, None, None] + side[None, None] * (half[:, None] * e[None])[..., None]
                          + up[:, None] * cup[..., None]) * size * long_
            rgb = np.stack([np.broadcast_to(t[:, None], (rows, cols + 1)), np.full((rows, cols + 1), shade), np.full((rows, cols + 1), float(double and wide_open < open_))], -1)
            uv = np.stack([R_PETAL[0] + (R_PETAL[1] - R_PETAL[0]) * np.broadcast_to((e + 1) / 2, (rows, cols + 1)),
                           R_PETAL[3] - (R_PETAL[3] - R_PETAL[2]) * np.broadcast_to(t[:, None], (rows, cols + 1))], -1)
            m.grid(P, uv, rgb, PETALA, centre, s, np.broadcast_to(t[:, None], (rows, cols + 1)) * 0.5, outward=up[:, None])
    # O miolo e os estames.
    dome(m, centre + y * 0.02 * size, y, 0.075 * size, 0.055 * size, lin("a9b83a"), s, centre, 7, 3)
    for k in range(6):
        a = phase + 2 * math.pi * k / 6 + wry(0.2)
        way_ = unit(y + (x * math.cos(a) + z * math.sin(a)) * dice.uniform(0.35, 0.75))
        a0, a1 = centre + y * 0.03 * size, centre + way_ * dice.uniform(0.17, 0.24) * size
        thread(m, a0, a1, 0.008 * size, lin("fff0c0"), s, centre)
        bead(m, a1, 0.026 * size, GOLD, s, centre)
    for k in range(petals):
        a = phase + 2 * math.pi * (k + 0.5) / petals
        out = x * math.cos(a) + z * math.sin(a)
        leaf(m, centre - y * 0.015 * size, out * 0.9 + y * 0.10, y, 0.24 * size, s, tint=LEAVES[2], curl=-25, wide=0.42, rows=4, cols=2, stalk=False, flutter=0.0)


def bud(m, base, axis, size, s, shade=0.8):
    """Um botão por abrir."""
    base, y = np.asarray(base, float), unit(axis)
    x = unit(np.cross(y, [0.3, 0.2, 0.9]))
    z = np.cross(y, x)
    t = np.linspace(0, 1, 7)
    k = np.linspace(0, 1, 9)
    r = np.interp(t, [0, 0.15, 0.4, 0.7, 0.9, 1], [0.12, 0.30, 0.40, 0.27, 0.10, 0.0]) * size
    a = k[None] * 2 * math.pi + t[:, None] * 1.6
    out = np.cos(a)[..., None] * x + np.sin(a)[..., None] * z
    P = base + y * (t[:, None, None] * size) + out * (r[:, None] * (1 + 0.10 * np.cos(3 * k * 2 * math.pi)[None]))[..., None]
    rgb = np.stack([np.broadcast_to(0.25 + 0.6 * t[:, None], a.shape), np.full(a.shape, shade), np.zeros(a.shape)], -1)
    uv = np.stack([R_PETAL[0] + (R_PETAL[1] - R_PETAL[0]) * np.broadcast_to(k, a.shape), R_PETAL[3] - (R_PETAL[3] - R_PETAL[2]) * np.broadcast_to(t[:, None], a.shape)], -1)
    m.grid(P, uv, rgb, PETALA, base, s, 0.0, wrap=True, outward=out)
    for j in range(4):
        b = 2 * math.pi * j / 4
        o = x * math.cos(b) + z * math.sin(b)
        leaf(m, base + o * 0.10 * size, y + o * 0.55, o, 0.55 * size, s, tint=LEAVES[2], curl=-38, wide=0.5, rows=4, cols=2, stalk=False, flutter=0.0)


def dome(m, centre, axis, radius, height, tint, s, pivot, sides=10, rings=4, finish=LISO, lumps=0.0, extra=0.0, under=False):
    centre, y = np.asarray(centre, float), unit(axis)
    x = unit(np.cross(y, [0.3, 0.2, 0.9] if abs(y[0]) < 0.9 else [0, 1, 0]))
    z = np.cross(y, x)
    q = np.linspace(0, 1, rings + 1)
    k = np.linspace(0, 1, sides + 1)
    a = k * 2 * math.pi
    r = radius * np.cos(q * math.pi / 2)
    h = height * np.sin(q * math.pi / 2)
    wob = 1 + lumps * (np.sin(a * 2 + dice.uniform(0, 6)) * 0.5 + np.sin(a * 5 + dice.uniform(0, 6)) * 0.5)
    ring = np.cos(a)[:, None] * x + np.sin(a)[:, None] * z
    P = centre + ring[None] * (r[:, None] * wob[None])[..., None] + y * (h[:, None, None] * (1 + lumps * np.cos(a * 3 + 1)[None, :, None] * (1 - q[:, None, None])))
    up = ring[None] * np.cos(q * math.pi / 2)[:, None, None] * height + y * np.sin(q * math.pi / 2)[:, None, None] * radius
    gx = R_GRAIN[0] + (R_GRAIN[1] - R_GRAIN[0]) * np.broadcast_to(0.5 + 0.45 * np.cos(a)[None] * np.cos(q * math.pi / 2)[:, None], P.shape[:2])
    gy = R_GRAIN[2] + (R_GRAIN[3] - R_GRAIN[2]) * np.broadcast_to(0.5 + 0.22 * np.sin(a)[None] * np.cos(q * math.pi / 2)[:, None], P.shape[:2])
    m.grid(P, np.stack([gx, gy], -1), tint, finish, pivot, s, extra, wrap=True, normals=unit(np.broadcast_to(up, P.shape)))


def thread(m, a, b, r, tint, s, pivot):
    d = unit(b - a)
    x = unit(np.cross(d, [0.3, 0.9, 0.2]))
    z = np.cross(d, x)
    k = np.linspace(0, 1, 4) * 2 * math.pi
    ring = np.cos(k)[:, None] * x + np.sin(k)[:, None] * z
    m.grid(np.stack([a + ring * r, b + ring * r * 0.8]), (R_BARK[0] + 0.02, 0.0), tint, LISO, pivot, s, 0.0, wrap=True, normals=np.stack([ring, ring]))


def bead(m, at, r, tint, s, pivot):
    d = np.array([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]], float)
    f = [[0, 2, 4], [2, 1, 4], [1, 3, 4], [3, 0, 4], [2, 0, 5], [1, 2, 5], [3, 1, 5], [0, 3, 5]]
    m.add(at + d * r, d, (R_BARK[0] + 0.02, 0.0), tint, LISO, pivot, s, f)


def cushion(m, at, out, size, s, pivot=None):
    """Uma almofada de musgo, com uns fios a sair."""
    at, out = np.asarray(at, float), unit(out)
    tint = MOSS[dice.integers(3)] * dice.uniform(0.85, 1.2)
    a0 = dice.uniform(0, 6.28)
    for j in range(5):
        side = unit(np.cross(out, [math.cos(a0 + j * 1.5), 0.3, math.sin(a0 + j * 1.5)]))
        r = size * ([0.66, 0.50, 0.44, 0.36, 0.30][j])
        spot = at + (side * size * (0.55 + 0.12 * j) if j else 0 * side)
        hit = m.skin(spot - out * size * 1.5, out, size * 3.0) if m.name[:8] not in ("canteiro",) else None
        base, n = hit if hit else (spot, out)
        dome(m, base - n * r * 0.18, unit(n + out * 0.4), r, r * 0.42, tint * dice.uniform(0.85, 1.15), s, at if pivot is None else pivot, 10, 3, MUSGO, 0.07)
    for _ in range(3):
        side = unit(np.cross(out, dice.normal(size=3)))
        root = at + side * size * dice.uniform(0.1, 0.7)
        tip = root + (out * dice.uniform(0.7, 1.2) + side * dice.uniform(0.1, 0.6)) * size * 0.9
        w = np.cross(out, side) * size * 0.05
        m.add([root - w, root + w, tip], [out + side * 0.3] * 3, [(R_GRAIN[0] + 0.05, R_GRAIN[2] + 0.1)] * 3, tint * 1.25, MUSGO, at if pivot is None else pivot, s, [[0, 1, 2]], [0, 0, 0.6])


def mushroom(m, base, out, size, s):
    """Um cogumelo de prateleira ou de pé, com o chapéu lustroso e pintas."""
    base, out = np.asarray(base, float), unit(out)
    y = unit(out * 0.6 + np.array([0, 1.0, 0]))
    tint = CAPS[dice.integers(3)]
    thread_ = np.stack([base, base + out * 0.25 * size + y * 0.35 * size, base + out * 0.32 * size + y * 0.85 * size])
    limb(m, Way(thread_, 16), [0.13 * size, 0.10 * size, 0.11 * size], 7, (s, s), 0.05 * max(size, 0.4), tint=lin("f3e6c8"), relief=0, flute=0, bead=0, finish=LISO)
    top = thread_[-1] - y * 0.02 * size
    dome(m, top, y, 0.46 * size, 0.34 * size, tint, s, base, 14, 5)
    dome(m, top, -y, 0.46 * size, 0.07 * size, lin("e9d3a8"), s, base, 14, 2)
    x = unit(np.cross(y, [0.3, 0.2, 0.9]))
    z = np.cross(y, x)
    for k in range(5):
        a, q = 2 * math.pi * k / 5 + wry(0.4), dice.uniform(0.35, 1.1)
        n = unit((x * math.cos(a) + z * math.sin(a)) * math.cos(q) * 0.34 + y * math.sin(q) * 0.46)
        spot = top + (x * math.cos(a) + z * math.sin(a)) * 0.46 * size * math.cos(q) + y * 0.34 * size * math.sin(q)
        dome(m, spot - n * 0.006 * size, n, 0.055 * size * dice.uniform(0.7, 1.3), 0.022 * size, lin("fff3dc"), s, base, 6, 2)


def cut(m, centre, axis, radius, s, pivot, sides=18, rings=9, bark=0.0):
    """Um corte da madeira: os anéis, as rachas e a borda da casca."""
    centre, y = np.asarray(centre, float), unit(axis)
    x = unit(np.cross(y, [0.3, 0.2, 0.9] if abs(y[0]) < 0.9 else [0, 1, 0]))
    z = np.cross(y, x)
    a = np.linspace(0, 1, sides + 1) * 2 * math.pi
    q = np.repeat(np.linspace(0, 1, rings + 1), 2)[1:-1]
    seed = dice.uniform(0, 6)
    wob = 1 + 0.05 * np.sin(a * 3 + seed) + 0.03 * np.sin(a * 5 + seed * 2)
    ring = np.cos(a)[:, None] * x + np.sin(a)[:, None] * z
    P = centre + ring[None] * (radius * q[:, None] * wob[None])[..., None] + y * (0.012 * radius * np.sin(q * 30))[:, None, None]
    tone = np.array([HEART[(k // 2) % 2] * (1.0 - 0.18 * (k // 2) / rings) for k in range(len(q))])
    split = 1 - 0.55 * np.exp(-((((a - seed) % 2.1) - 1.05) / 0.10) ** 2)[None] * (q[:, None] > 0.25)
    m.grid(P, (R_BARK[0] + 0.02, 0.0), tone[:, None] * split[..., None], CERNE, pivot, s, 0.0, wrap=True, normals=np.broadcast_to(y, P.shape))


def stub(m, at, out, r, long_, s):
    """Um ramo partido, com a madeira à vista."""
    at, out = np.asarray(at, float), unit(out)
    end = at + out * long_ + np.array([0, 0.25 * long_, 0])
    way = Way(np.stack([at - out * r, at + out * long_ * 0.5, end]), 20)
    limb(m, way, [r * 1.7, r * 1.15, r, r * 1.02], 9, (s, min(s + 0.04, 1)), 0.05, relief=0.14, tile=0.8, part=(0.0, 0.6))
    cut(m, end - way.dir(1.0) * 0.004, way.dir(1.0), r * 0.97, min(s + 0.04, 1), way.at(1.0), 10, 4)


def knot(m, at, out, along, size, s, pivot):
    """Um olho da madeira: a boca da casca à volta de um nó escuro."""
    at, y = np.asarray(at, float), unit(out)
    z = unit(np.asarray(along, float) - y * y.dot(along))
    x = np.cross(y, z)
    k = np.linspace(0, 1, 15)
    a = k * 2 * math.pi
    q = np.array([1.35, 1.08, 0.86, 0.66, 0.48, 0.30, 0.0])
    h = np.array([-0.16, 0.14, 0.26, 0.20, -0.02, -0.10, -0.06])
    ring = np.cos(a)[:, None] * x * 0.72 + np.sin(a)[:, None] * z
    wob = 1 + 0.08 * np.sin(a * 3 + dice.uniform(0, 6))
    P = at + ring[None] * (size * q[:, None] * wob[None])[..., None] + y * (size * h)[:, None, None]
    tones = [BARK[0], BARK[0], BARK[2] * 1.1, BARK[1], lin("4a2c18"), lin("7b4d28"), lin("3a2213")]
    uv = np.stack([np.broadcast_to(R_BARK[0] + (R_BARK[1] - R_BARK[0]) * k, (7, 15)), np.broadcast_to((q * size * 0.7)[:, None], (7, 15))], -1)
    m.grid(P, uv, np.array(tones)[:, None], np.array([CASCA, CASCA, CASCA, CASCA, CERNE, CERNE, CERNE])[:, None], pivot, s, 0.0, wrap=True, outward=y)


def thorn(m, at, out, size, s, tint=None):
    way = Way(np.stack([np.asarray(at) - unit(out) * size * 0.15, at + unit(out) * size * 0.5, at + unit(out) * size + np.array([0, size * 0.25, 0])]), 16)
    limb(m, way, [size * 0.24, size * 0.13, size * 0.004], 6, (s, min(1, s + 0.05)), size * 0.22, tint=BARK[2] if tint is None else tint, tip=(0.25, ROOT_TIP), relief=0.05, flute=0, bead=0, tile=0.6,
         part=(0, 0.4), finish=CASCA if tint is None else LISO)


ICO = None


def ico():
    """Bola de 42 pontos, para as pedras."""
    global ICO
    if ICO is None:
        g = (1 + 5 ** 0.5) / 2
        v = [[-1, g, 0], [1, g, 0], [-1, -g, 0], [1, -g, 0], [0, -1, g], [0, 1, g], [0, -1, -g], [0, 1, -g], [g, 0, -1], [g, 0, 1], [-g, 0, -1], [-g, 0, 1]]
        f = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
             [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
        v = [unit(p) for p in np.array(v, float)]
        sets = [np.array(f)]
        for _ in range(2):
            mid, out = {}, []
            for a, b, c in sets[-1]:
                q = []
                for i, j in ((a, b), (b, c), (c, a)):
                    key = (min(i, j), max(i, j))
                    if key not in mid:
                        mid[key] = len(v)
                        v.append(unit(v[i] + v[j]))
                    q.append(mid[key])
                out += [[a, q[0], q[2]], [b, q[1], q[0]], [c, q[2], q[1]], q]
            sets.append(np.array(out))
        ICO = (np.array(v), sets)
    return ICO


def rock(m, at, size, s, tint=None, flat=0.7, level=1, turn=None):
    """Uma pedra partida: faces planas com as arestas quebradas, como as peças dos robôs."""
    v, sets = ico()
    f = sets[level]
    used = np.unique(f)
    d = v[used]
    planes = unit(dice.normal(size=(11, 3)))
    away = dice.uniform(0.62, 1.0, 11)
    dot = d @ planes.T
    reach = np.where(dot > 0.05, away / np.maximum(dot, 0.05), 9.0)
    k = reach.argmin(1)
    r = np.minimum(reach.min(1), 1.25)
    soft_ = np.exp(-(reach - r[:, None]) / 0.05)
    n = unit((soft_[..., None] * planes[None]).sum(1))
    squash = np.array([1.0, flat, dice.uniform(0.7, 1.0)])
    a = dice.uniform(0, 6.28) if turn is None else turn
    R = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
    tilt = wry(0.5)
    R = R @ np.array([[1, 0, 0], [0, math.cos(tilt), -math.sin(tilt)], [0, math.sin(tilt), math.cos(tilt)]])
    P = np.asarray(at) + (d * r[:, None] * squash * size) @ R.T
    n = unit(n / squash) @ R.T
    tint = STONES[dice.integers(len(STONES))] if tint is None else tint
    rgb = tint * (0.88 + 0.24 * dice.random(11)[k])[:, None]
    uv = np.stack([R_GRAIN[0] + (R_GRAIN[1] - R_GRAIN[0]) * (0.5 + 0.45 * d[:, 0]), R_GRAIN[2] + (R_GRAIN[3] - R_GRAIN[2]) * (0.5 + 0.23 * (d[:, 1] + d[:, 2]))], -1)
    back = np.zeros(used.max() + 1, int)
    back[used] = np.arange(len(used))
    m.add(P, n, uv, rgb, TERRA, np.asarray(at) * [1, 0, 1] + [0, -0.05, 0], s, back[f])


def ground(m, size, many=None, slabs=4):
    """O chão rebentado: o monte de terra, as pedras e as lajes levantadas à volta do buraco."""
    k = np.linspace(0, 1, 23)
    a = k * 2 * math.pi
    q = np.array([1.0, 0.84, 0.66, 0.46, 0.24])
    h = np.array([-0.02, 0.055, 0.12, 0.17, 0.13])
    seeds = dice.uniform(0, 6, 3)
    lump = 1 + 0.10 * np.sin(a * 3 + seeds[0]) + 0.07 * np.sin(a * 7 + seeds[1])
    rise = 1 + 0.35 * np.sin(a[None] * 4 + q[:, None] * 9 + seeds[2]) * np.sin(a[None] * 9 + q[:, None] * 5)
    P = np.stack([np.cos(a)[None] * q[:, None] * lump[None] * 0.60, h[:, None] * rise, np.sin(a)[None] * q[:, None] * lump[None] * 0.60], -1) * size
    uv = np.stack([R_GRAIN[0] + (R_GRAIN[1] - R_GRAIN[0]) * (0.5 + 0.48 * np.cos(a)[None] * q[:, None]), R_GRAIN[2] + (R_GRAIN[3] - R_GRAIN[2]) * (0.5 + 0.30 * np.sin(a)[None] * q[:, None])], -1)
    m.grid(P, uv, DIRT * dice.uniform(0.9, 1.15), TERRA, (0, -0.05, 0), 0.0, 0.0, wrap=True, outward=np.array([0, 1.0, 0]))
    many = int(5 + 4 * size) if many is None else many
    for j in range(many):
        b = 2 * math.pi * j / many + wry(0.3)
        r = dice.uniform(0.46, 0.74) * size
        rock(m, (math.cos(b) * r, dice.uniform(0.02, 0.07) * size, math.sin(b) * r), dice.uniform(0.05, 0.11) * size, 0.01, level=1)
    for j in range(slabs):
        b = 2 * math.pi * (j + 0.5) / slabs + wry(0.35)
        r = dice.uniform(0.60, 0.70) * size
        slab(m, np.array([math.cos(b), 0, math.sin(b)]), r, size * dice.uniform(0.15, 0.24))


def slab(m, out, r, size):
    """Uma laje do ringue levantada: chapa partida, inclinada para fora."""
    side = np.cross(out, [0, 1, 0])
    tilt = dice.uniform(0.35, 0.8)
    up = unit(np.array([0, math.cos(tilt), 0]) - out * -math.sin(tilt) * -1)
    flat_ = unit(np.cross(side, up))
    count = dice.integers(5, 7)
    a = np.sort(dice.uniform(-0.25, 0.25, count) + np.arange(count) * 2 * math.pi / count)
    rad = dice.uniform(0.75, 1.15, count) * size
    edge = np.stack([np.cos(a) * rad, np.sin(a) * rad], 1)
    thick = size * 0.30
    centre = out * r + np.array([0, size * 0.34, 0])
    place = lambda q, h: centre + side * q[:, :1] + flat_ * q[:, 1:2] + up * h
    tint = STONES[dice.integers(3)] * dice.uniform(0.9, 1.1)
    # Tampo, chanfro e lado, com faces planas.
    rings = [(edge * 0.86, thick / 2), (edge, thick / 2 - size * 0.07), (edge, -thick / 2)]
    grain_uv = lambda q: np.stack([R_GRAIN[0] + (R_GRAIN[1] - R_GRAIN[0]) * np.clip(0.5 + 0.4 * q[:, 0] / size, 0, 1), R_GRAIN[2] + (R_GRAIN[3] - R_GRAIN[2]) * np.clip(0.5 + 0.2 * q[:, 1] / size, 0, 1)], 1)
    root = out * r * 0.8 + np.array([0, -0.05, 0])
    top = place(*rings[0])
    m.add(np.r_[top, [top.mean(0)]], np.repeat([up], count + 1, 0), grain_uv(np.r_[rings[0][0], [[0, 0]]]), tint * 1.05, TERRA, root, 0.012, [[j, (j + 1) % count, count] for j in range(count)])
    for lo, hi, shade in ((1, 0, 1.12), (2, 1, 0.72)):
        A, B = place(*rings[hi]), place(*rings[lo])
        for j in range(count):
            i = (j + 1) % count
            quad = np.array([A[j], A[i], B[i], B[j]])
            n = unit(np.cross(quad[1] - quad[0], quad[3] - quad[0]))
            if n.dot(quad.mean(0) - centre) < 0:
                n = -n
            m.add(quad, [n] * 4, grain_uv(np.array([[-0.8, 0.1 * lo], [0.8, 0.1 * lo], [0.8, 0.1 * lo + 0.5], [-0.8, 0.1 * lo + 0.5]]) * size), tint * shade, TERRA, root, 0.012, [[0, 1, 2], [0, 2, 3]])


def sow(m, way, thick, many, reach, fn, up=True, gap=0.95):
    """Semeia: chama fn(ponto, para fora, ao comprido, s, miolo) em sítios espalhados pelo tronco."""
    turn = dice.uniform(0, 6.28)
    for k in range(many):
        s = reach[0] + (reach[1] - reach[0]) * (k + dice.uniform(0.15, 0.85)) / many
        a = turn + k * 2.399 + wry(0.3)
        out = way.out(s, a)
        if up and out[1] < -0.15:
            out = unit(out * [1, -1, 1])
        out = unit(out - way.dir(s) * out.dot(way.dir(s)))
        core = way.at(s)
        r = float(fat(thick, s))
        hit = m.skin(core, out, r * 2.2 + 0.05)
        at, n = hit if hit else (core + out * r * gap, out)
        fn(at, unit(out + n * 0.8), way.dir(s), s, core)


def dressed(m, way, thick, reach, leaves=0, leaf_size=0.3, blooms=0, bloom_size=0.3, buds=0, moss=0, shrooms=0, knots=0, stubs=0, thorns=0, vines=0, along=0.5, double=0.35, gap=1.0):
    """O que cresce num tronco: tudo por conta, espalhado ao comprido."""
    body = float(np.mean(thick))
    for k in range(vines):
        wrap(m, way, thick, body * dice.uniform(0.10, 0.17) + 0.006, dice.uniform(1.0, 2.0) * (1 if k % 2 else -1) * max(way.long / 2.6, 0.6), (reach[0], min(reach[1], dice.uniform(0.80, 0.97))),
             tint=[None, BARK[2], BARK[1]][k % 3], leaves=[6, 0, 3][k % 3], size=0.10 + body * 0.30, gap=1.13 * gap)
    if knots:
        sow(m, way, thick, knots, reach, lambda at, out, d, s, core: knot(m, at, out, d, body * dice.uniform(0.28, 0.42), s, core), False, 0.98 * gap)
    if stubs:
        sow(m, way, thick, stubs, (reach[0] + 0.05, reach[1] * 0.8), lambda at, out, d, s, core: stub(m, at, out + d * 0.35, body * dice.uniform(0.20, 0.30), body * dice.uniform(0.7, 1.3), s), True, 0.85 * gap)
    if thorns:
        sow(m, way, thick, thorns, reach, lambda at, out, d, s, core: thorn(m, at, out + d * 0.6, 0.06 + body * dice.uniform(0.6, 1.0), s), False, 0.85 * gap)
    if moss:
        sow(m, way, thick, moss, reach, lambda at, out, d, s, core: cushion(m, at, out + [0, 0.4, 0], (0.03 + body * 0.28) * dice.uniform(0.7, 1.35), s, core), True, 0.98 * gap)
    if shrooms:
        for _ in range(shrooms):
            s = dice.uniform(reach[0], reach[0] + 0.45 * (reach[1] - reach[0]))
            a = dice.uniform(0, 6.28)
            for j in range(3):
                out = way.out(s + j * 0.012, a + (j - 1) * 0.5)
                out = unit([out[0], max(out[1], 0.05), out[2]])
                mushroom(m, way.at(s + j * 0.012) + out * float(fat(thick, s)) * 0.98 * gap, out, (0.09 + body * 0.26) * [1.0, 0.7, 0.55][j], s)
    if leaves:
        sow(m, way, thick, leaves, reach, lambda at, out, d, s, core: leaf(m, at, out + d * along * dice.uniform(0.5, 1.5) + [0, 0.15, 0], out * 0.2 + [0, 1.0, 0] + d * -0.3, leaf_size * dice.uniform(0.75, 1.25), s), True, 0.92 * gap)
    if blooms:
        sow(m, way, thick, blooms, reach, lambda at, out, d, s, core: blossom(m, at + out * 0.10 * bloom_size, out + d * 0.12, bloom_size * dice.uniform(0.75, 1.25), s, double=dice.random() < double), True, 0.98 * gap)
    if buds:
        sow(m, way, thick, buds, reach, lambda at, out, d, s, core: bud(m, at, out + d * 0.5, bloom_size * dice.uniform(0.32, 0.50), s, dice.uniform(0.5, 1.0)), True, 0.96 * gap)


# ---- as plantas

def espeto(seed):
    m = Plant(f"espeto{seed}", 100 + seed)
    way = Way([(0, -0.45, 0.05), (wry(0.08), 0.42, -0.14), (wry(0.10), 1.02, 0.42), (0, 1.26, 1.45)])
    thick = [0.17, 0.155, 0.12, 0.072, 0.004]
    braid(m, way, thick, 3, 0.9, 11, moss=0.7, step=0.05, tip=(0.55, ROOT_TIP))
    dressed(m, way, thick, (0.24, 0.84), leaves=6, leaf_size=0.27, blooms=2, bloom_size=0.21, buds=2, moss=3, knots=1, thorns=6, vines=1, along=0.7)
    for k in range(3):
        a = 2 * math.pi * k / 3 + wry(0.4)
        o = np.array([math.cos(a), 0, math.sin(a)])
        limb(m, Way(np.stack([o * 0.06 + [0, 0.24, 0], o * 0.26 + [0, 0.14, 0], o * 0.52 + [0, -0.08, 0]]), 24), [0.06, 0.045, 0.012], 8, (0.02, 0.16), 0.05, moss=0.5)
    ground(m, 0.74, slabs=3)
    return m


def raizinha(seed):
    m = Plant(f"raizinha{seed}", 200 + seed)
    way = Way([(0, -0.2, 0), (wry(0.1), 0.26, 0.05), (wry(0.16), 0.56, 0.26)])
    thick = [0.085, 0.062, 0.003]
    braid(m, way, thick, 2, 0.8, 8, moss=0.6, step=0.045, tip=(0.5, ROOT_TIP))
    dressed(m, way, thick, (0.35, 0.85), leaves=3, leaf_size=0.19, buds=1, bloom_size=0.2, thorns=3, along=0.8)
    ground(m, 0.42, many=4, slabs=2)
    return m


def tronco(seed):
    m = Plant(f"tronco{seed}", 300 + seed)
    way = Way([(0, -0.6, 0.1), (wry(0.1), 0.62, -0.42), (0, 1.10, 0.75), (wry(0.1), 1.10, 1.75), (0, 1.08, 2.42)])
    thick = [0.25, 0.27, 0.27, 0.27, 0.29, 0.40, 0.37, 0.06]
    braid(m, way, thick, 5, 0.8, 12, moss=0.85, step=0.066)
    dressed(m, way, thick, (0.24, 0.80), leaves=11, leaf_size=0.34, blooms=6, bloom_size=0.30, buds=4, moss=8, shrooms=2, knots=3, stubs=2, vines=3)
    # A cabeça do aríete: um nó de raízes grossas e a coroa de flores.
    head(m, way, thick, (0.80, 0.97), 6, 7)
    flare(m, 0.24, 1.05, 5)
    ground(m, 1.25, slabs=6)
    return m


def head(m, way, thick, reach, leaves, blooms):
    """A cabeça que bate: um novelo de raízes apertadas, com a coroa de flores."""
    body = float(np.mean(fat(thick, np.linspace(reach[0], reach[1], 9))))
    for k in range(9):
        a, b = sorted((dice.uniform(reach[0] - 0.05, reach[0] + 0.10), dice.uniform(reach[1] - 0.12, reach[1] + 0.01)))
        wrap(m, way, thick, body * dice.uniform(0.13, 0.24), (1 if k % 2 else -1) * dice.uniform(0.45, 1.05), (a, min(b, 0.985)), 8, BARK[k % 4], step=0.062, leaves=0, gap=1.02 + 0.05 * (k % 3), moss=0.8, part=(0.0, 0.7))
    dressed(m, way, thick, reach, leaves=leaves, leaf_size=0.34, blooms=blooms, bloom_size=0.36, moss=5, knots=2, along=-0.4, double=0.6, gap=1.06)


def lerp(a, b, t):
    return a + (b - a) * t


def flare(m, r, reach, many, s=(0.0, 0.2)):
    """As raízes que seguram o tronco ao chão."""
    turn = dice.uniform(0, 6.28)
    for k in range(many):
        a = turn + 2 * math.pi * k / many + wry(0.25)
        o = np.array([math.cos(a), 0, math.sin(a)])
        q = o * reach * dice.uniform(0.8, 1.1)
        side = np.cross(o, [0, 1, 0]) * wry(0.25) * reach
        limb(m, Way(np.stack([o * r * 0.5 + [0, r * 2.0, 0], o * reach * 0.42 + side + [0, r * 0.75, 0], q * 0.8 + side * 0.4 + [0, r * 0.28, 0], q * 1.1 + [0, -r * 0.6, 0]]), 40),
             [r * 0.55, r * 0.50, r * 0.34, r * 0.14], 10, s, 0.055, moss=0.7)


def martelo(seed):
    m = Plant("martelo0", 400)
    way = Way([(0, -0.6, 0), (0, 1.45, 0.02), (0, 2.30, 0.95), (0, 1.62, 2.02), (0, 0.62, 2.34)])
    thick = [0.27, 0.25, 0.23, 0.23, 0.27, 0.55, 0.58, 0.12]
    braid(m, way, thick, 5, 0.9, 12, moss=0.85, step=0.072)
    dressed(m, way, thick, (0.18, 0.72), leaves=12, leaf_size=0.36, blooms=5, bloom_size=0.30, buds=4, moss=8, shrooms=2, knots=3, stubs=2, vines=3)
    head(m, way, thick, (0.74, 0.95), 7, 6)
    flare(m, 0.26, 1.0, 5)
    ground(m, 1.1, slabs=5)
    return m


def arvore(seed):
    m = Plant("arvore0", 500)
    way = Way([(0, -0.6, 0), (0.16, 1.1, 0.05), (-0.12, 2.35, 0.08), (0.05, 3.5, 0)])
    thick = [0.48, 0.37, 0.31, 0.27, 0.16]
    braid(m, way, thick, 5, 1.0, 12, moss=0.7, step=0.088)
    flare(m, 0.36, 1.55, 7, (0.02, 0.24))
    dressed(m, way, thick, (0.24, 0.70), leaves=7, leaf_size=0.36, blooms=4, bloom_size=0.26, moss=9, shrooms=3, knots=4, stubs=2, vines=2)
    for k in range(7):
        a = 2 * math.pi * k / 7 + wry(0.3)
        s = dice.uniform(0.66, 0.93)
        at = way.at(s)
        out = np.array([math.cos(a), 0, math.sin(a)]) * dice.uniform(1.0, 1.45)
        end = at + out + [0, dice.uniform(0.35, 0.95), 0]
        limb(m, Way(np.stack([at, at + out * 0.5 + [0, 0.12, 0], end]), 40), [0.13, 0.085, 0.022], 9, (s, 1.0), 0.08, moss=0.5)
        for j in range(5):
            puff = unit([wry(1), dice.uniform(-0.3, 1.0), wry(1)])
            blossom(m, end + puff * dice.uniform(0.18, 0.50), puff + [0, 0.35, 0], dice.uniform(0.32, 0.48), dice.uniform(0.86, 0.98), double=j < 2, rows=5)
        for j in range(5):
            puff = unit([wry(1), wry(0.8), wry(1)])
            leaf(m, end + puff * dice.uniform(0.10, 0.42), puff, [0, 1, 0], dice.uniform(0.36, 0.54), dice.uniform(0.82, 0.95))
        for j in range(2):
            puff = unit([wry(1), dice.uniform(-0.2, 0.9), wry(1)])
            bud(m, end + puff * dice.uniform(0.2, 0.5), puff, dice.uniform(0.12, 0.17), dice.uniform(0.86, 0.96))
    ground(m, 1.5, slabs=7)
    return m


def mola(seed):
    m = Plant("mola0", 600)
    for k in range(2):
        s = np.linspace(0, 1, 90)
        a = 2 * math.pi * 2.6 * s + k * math.pi
        line = np.stack([np.cos(a) * (0.74 - 0.24 * s), -0.25 + 2.25 * s, np.sin(a) * (0.74 - 0.24 * s)], 1)
        way = Way(line, 160)
        thick = [0.13, 0.115, 0.095, 0.055, 0.004]
        limb(m, way, thick, 12, step=0.075, moss=0.7, tip=(0.7, ROOT_TIP))
        dressed(m, way, thick, (0.10, 0.92), leaves=8, leaf_size=0.27, blooms=3, bloom_size=0.23, buds=2, moss=4, thorns=7, vines=1)
    ground(m, 1.2, slabs=5)
    return m


def arco(seed):
    m = Plant("arco0", 700)
    way = Way([(0, -0.40, -1.35), (0, 0.26, -0.62), (0, 0.34, 0.12), (0, 0.12, 0.82), (0, -0.40, 1.25)])
    thick = [0.14, 0.21, 0.24, 0.21, 0.14]
    braid(m, way, thick, 4, 0.7, 12, moss=1.0, step=0.055)
    dressed(m, way, thick, (0.18, 0.84), leaves=10, leaf_size=0.32, blooms=4, bloom_size=0.25, buds=3, moss=7, knots=2, vines=2, along=-0.8)
    for z in (0.95, -0.95):
        for k in range(6):
            a = 2 * math.pi * k / 6 + wry(0.3)
            rock(m, (math.cos(a) * 0.36, 0.03, z + math.sin(a) * 0.36), dice.uniform(0.06, 0.13), 0.02)
    return m


def tora(seed):
    m = Plant("tora0", 800)
    way = Way([(0, 0, 0), (0.01, 0.55, 0), (0, 1.10, 0)])
    limb(m, way, [0.285, 0.268, 0.272, 0.262, 0.280], 24, (0.1, 0.6), 0.055, relief=0.13, moss=0.6, flute=0.035, bead=0.02, tint=BARK[0], tile=1.7)
    for y, d in ((0.0, -1), (1.10, 1)):
        cut(m, (0, y + 0.002 * d, 0), (0, d, 0), 0.272, 0.1 if d < 0 else 0.6, (0, y, 0), 22, 11)
    thick = [0.27, 0.27]
    stub(m, (0.23, 0.60, 0.02), (1, 0.45, 0.1), 0.065, 0.20, 0.35)
    dressed(m, way, thick, (0.12, 0.9), moss=6, knots=2, shrooms=1, vines=1)
    for d in ((0.6, 1, 0.2), (0.4, 0.5, -0.8), (1, 0.7, 0.5)):
        leaf(m, (0.44, 0.80, 0.02), d, (0, 1, 0), 0.32, 0.6)
    blossom(m, (0.06, 1.12, 0.06), (0.1, 1, 0.1), 0.30, 0.6, double=True)
    bud(m, (-0.10, 1.10, -0.06), (-0.3, 1, -0.2), 0.12, 0.6)
    return m


def vagem(seed):
    m = Plant("vagem0", 900)
    way = Way([(0, -0.72, 0), (0, -0.45, 0), (0, 0, 0), (0, 0.42, 0), (0, 0.62, 0)])
    thick = [0.02, 0.44, 0.60, 0.43, 0.10]
    braid(m, way, thick, 7, 0.30, 12, moss=0.95, step=0.055, spread=0.66, body=0.46)
    # Por entre as raízes vê-se a semente a brilhar.
    limb(m, way, np.array(thick) * 0.86, 16, step=0.09, relief=0, flute=0, bead=0, finish=LUZ, tint=lin("c8ff5a"))
    dressed(m, way, thick, (0.15, 0.8), moss=5, knots=2, thorns=9, vines=2, gap=1.05)
    for k in range(8):
        a = 2 * math.pi * k / 8
        leaf(m, (math.cos(a) * 0.12, 0.55, math.sin(a) * 0.12), (math.cos(a), 0.7, math.sin(a)), (0, 1, 0), 0.60, 0.5, curl=85)
    blossom(m, (0, 0.64, 0), (0, 1, 0), 0.46, 0.7, double=True)
    return m


def trompa(seed):
    m = Plant("trompa0", 1000)
    y = np.array([0, 0, 1.0])
    t = np.linspace(0, 1, 12)
    k = np.linspace(0, 1, 41)
    a = k * 2 * math.pi
    lobes = 0.5 + 0.5 * np.cos(a * 5)
    r = np.interp(t, [0, 0.2, 0.5, 0.75, 0.9, 1], [0.05, 0.09, 0.17, 0.33, 0.50, 0.56])[:, None] * (1 + 0.16 * (lobes[None] - 0.5) * t[:, None] ** 3)
    z = np.interp(t, [0, 0.5, 0.8, 0.93, 1], [-0.20, 0.10, 0.27, 0.27, 0.22])[:, None] + 0.05 * (lobes[None] - 0.5) * t[:, None] ** 3
    ring = np.stack([np.cos(a), np.sin(a), 0 * a], 1)
    P = ring[None] * r[..., None] + y * z[..., None]
    tone = np.stack([np.broadcast_to(t[:, None], r.shape), np.full(r.shape, 0.9), np.zeros(r.shape)], -1)
    uv = np.stack([R_PETAL[0] + (R_PETAL[1] - R_PETAL[0]) * (0.5 + 0.48 * np.cos(np.broadcast_to(a * 5, r.shape))), np.broadcast_to(R_PETAL[3] - (R_PETAL[3] - R_PETAL[2]) * t[:, None], r.shape)], -1)
    m.grid(P, uv, tone, PETALA, (0, 0, -0.2), np.full(r.shape, 0.05), 0.0, wrap=True, outward=-ring[None])
    for j in range(7):
        b = 2 * math.pi * j / 7
        tip = np.array([math.cos(b) * 0.13, math.sin(b) * 0.13, 0.34 + wry(0.03)])
        thread(m, np.array([0, 0, -0.1]), tip, 0.009, lin("fff0c0"), 0.25, (0, 0, -0.1))
        bead(m, tip, 0.030, GOLD, 0.25, (0, 0, -0.1))
    for j in range(8):
        b = 2 * math.pi * j / 8
        o = np.array([math.cos(b), math.sin(b), 0])
        leaf(m, o * 0.05 - y * 0.16, o + y * 0.25, y, 0.62, 0.10, curl=35)
    return m


def canteiro(seed):
    m = Plant(f"canteiro{seed}", 1100 + seed)
    for k in range(26):
        a, r = dice.uniform(0, 6.28), math.sqrt(dice.random()) * 1.35 + 0.35
        at = np.array([math.cos(a) * r, 0, math.sin(a) * r])
        s = min(r / 2.2, 0.9)
        for _ in range(4):
            leaf(m, at, (wry(0.7), 1, wry(0.7)), (wry(1), 0.3, wry(1)), dice.uniform(0.18, 0.36), s, wide=0.24, curl=55, rows=6, cols=2, stalk=False)
        if k % 2 == 0:
            top = at + [wry(0.05), dice.uniform(0.16, 0.40), wry(0.05)]
            thread(m, at, top, 0.008, LEAVES[2], s, at)
            blossom(m, top, (wry(0.4), 1, wry(0.4)), dice.uniform(0.17, 0.30), min(s + 0.05, 0.92), double=k % 4 == 0, rows=5)
        elif k % 3 == 0:
            cushion(m, at, (0, 1, 0), dice.uniform(0.06, 0.12), s)
        elif k % 7 == 0:
            mushroom(m, at, (wry(0.2), 1, wry(0.2)), dice.uniform(0.12, 0.2), s)
    return m


def loose():
    """As soltas: a folha (comprida em +Y), a flor (virada para +Y), a pétala (+Z) e as duas do botão."""
    out = []
    m = Plant("folha", 1)
    leaf(m, (0, 0, 0), (0, 1, 0), (0, 0, 1), 1.0, 0.0, tint=LEAVES[1], curl=30, wide=0.52, rows=9, cols=6, stalk=False)
    out.append(m)
    m = Plant("flor", 2)
    blossom(m, (0, 0, 0), (0, 1, 0), 1.0, 0.0, shade=0.5)
    out.append(m)
    m = Plant("petala", 3)
    t, e = np.linspace(0, 1, 6), np.linspace(-1, 1, 5)
    half = np.interp(t, [0, 0.2, 0.5, 0.75, 0.92, 1], [0.05, 0.20, 0.36, 0.38, 0.28, 0.12])
    P = np.stack([half[:, None] * e[None], 0.16 * np.sin(t * 2.4)[:, None] + 0.35 * half[:, None] * e[None] ** 2, t[:, None] - 0.08 * np.exp(-(e / 0.35) ** 2)[None] * (t[:, None] > 0.8) + 0 * e[None]], -1)
    uv = np.stack([R_PETAL[0] + (R_PETAL[1] - R_PETAL[0]) * np.broadcast_to((e + 1) / 2, (6, 5)), np.broadcast_to(R_PETAL[3] - (R_PETAL[3] - R_PETAL[2]) * t[:, None], (6, 5))], -1)
    m.grid(P, uv, np.stack([np.broadcast_to(t[:, None], (6, 5)), np.full((6, 5), 0.5), np.zeros((6, 5))], -1), PETALA, (0, 0, 0), 0.0, outward=np.array([0, 1.0, 0]))
    out.append(m)
    for name, tall in (("botao_petala", 1.0), ("botao_sepala", 0.46)):
        m = Plant(name, 4)
        green = tall < 1
        s, u = np.linspace(0, 1, 15), np.linspace(-1, 1, 11)
        up = s * tall
        wide = 0.74 * np.sin(math.pi * np.clip(up, 0.001, 0.999) ** 0.72) ** 0.75
        arc = (0.46 if green else 0.80) * np.sin(math.pi * np.clip(0.03 + 0.97 * s, 0, 0.999) ** (0.45 if green else 0.62)) ** 0.85
        a = u[None] * arc[:, None]
        r = wide[:, None] * (1 + 0.10 * (1 - u[None] ** 2)) + 0.04
        r = r + 0.020 * np.sin(u[None] * 5 + s[:, None] * 7) * s[:, None] + (0.05 * np.abs(u[None]) ** 3 * s[:, None])
        P = np.stack([np.sin(a) * r, np.broadcast_to(1.86 * up[:, None], a.shape), np.cos(a) * r], -1)
        box = R_LEAF if green else R_PETAL
        uv = np.stack([box[0] + (box[1] - box[0]) * np.broadcast_to((u + 1) / 2, a.shape), np.broadcast_to(box[3] - (box[3] - box[2]) * s[:, None], a.shape)], -1)
        if green:
            rgb, finish = LEAVES[1] * (0.7 + 0.4 * s[:, None, None]) * np.ones(a.shape + (3,)), FOLHA
        else:
            edge = np.clip(np.interp(np.abs(u), [0.45, 1], [0, 0.75])[None] + np.interp(s, [0.62, 1], [0, 0.55])[:, None], 0, 1)
            rgb, finish = np.stack([1 - edge, np.full(a.shape, 0.4), np.zeros(a.shape)], -1), PETALA
        m.grid(P, uv, rgb, finish, (0, 0, 0), 0.0, outward=np.stack([np.sin(a), 0 * a, np.cos(a)], -1))
        out.append(m)
    return out


# ---- o jardim do BROTO EM FLOR: só flores e folhas (nem troncos nem raízes), e mais leves, que são muitas

STEM = lin("5f9f3a")


def stem(m, way, thick, s=(0.0, 1.0), sides=7, step=0.13, tint=STEM):
    """Um caule verde e liso, que cresce de baixo para cima."""
    rows = max(4, int(math.ceil(way.long / step)) + 1)
    t, k = np.linspace(0, 1, rows), np.linspace(0, 1, sides + 1)
    r = fat(thick, t)[:, None]
    ang = np.broadcast_to(k[None] * 2 * math.pi, (rows, sides + 1))
    A, B = way._pick(way.a, t), way._pick(way.b, t)
    out = np.cos(ang)[..., None] * A[:, None] + np.sin(ang)[..., None] * B[:, None]
    centre = way.at(t)
    uv = np.stack([np.broadcast_to(R_LEAF[0] + (R_LEAF[1] - R_LEAF[0]) * (0.18 + 0.22 * np.abs(2 * k - 1)), (rows, sides + 1)),
                   np.broadcast_to(R_LEAF[2] + (R_LEAF[3] - R_LEAF[2]) * (0.2 + 0.6 * t[:, None]), (rows, sides + 1))], -1)
    rgb = np.broadcast_to(tint * (0.80 + 0.30 * t[:, None, None]), (rows, sides + 1, 3))
    m.grid(centre[:, None] + out * r[..., None], uv, rgb, FOLHA, centre[:, None], (s[0] + (s[1] - s[0]) * t)[:, None], 0.0, wrap=True, outward=out)


def wheel(m, centre, axis, size, s, petals=5, wide=0.5, open_=72, rows=3, cols=1, shade=0.5, deep=0.0, turn=0.0, curl=0.0, pivot=None, start=0.06, cup=0.24, spiral=0.0):
    """Uma roda de pétalas: `open_` 0 fechada, 90 no plano da flor; `curl` quanto mais se abre até à ponta; `spiral` nascem umas a seguir às outras."""
    centre, y = np.asarray(centre, float), unit(axis)
    x = unit(np.cross(y, [0.31, 0.2, 0.93] if abs(y[1]) > 0.5 else [0, 1, 0.1]))
    z = np.cross(y, x)
    t, e = np.linspace(0, 1, rows), np.linspace(-1, 1, cols + 1)
    half = np.interp(t, [0, 0.3, 0.65, 0.9, 1], [0.25, 0.75, 1.0, 0.62, 0.12]) * wide * 0.5
    shape = (rows, cols + 1)
    uv = np.stack([R_PETAL[0] + (R_PETAL[1] - R_PETAL[0]) * np.broadcast_to((e + 1) / 2, shape), np.broadcast_to(R_PETAL[3] - (R_PETAL[3] - R_PETAL[2]) * t[:, None], shape)], -1)
    for k in range(petals):
        a = turn + 2 * math.pi * k / petals + wry(0.06)
        out, side = x * math.cos(a) + z * math.sin(a), -x * math.sin(a) + z * math.cos(a)
        tilt = math.radians(open_ + wry(5)) + math.radians(curl) * t
        run = np.r_[0, np.cumsum(np.sin((tilt[1:] + tilt[:-1]) / 2))] / (rows - 1)
        rise = np.r_[0, np.cumsum(np.cos((tilt[1:] + tilt[:-1]) / 2))] / (rows - 1)
        up = y[None] * np.sin(tilt)[:, None] - out[None] * np.cos(tilt)[:, None]
        P = centre + (out * (start + run)[:, None, None] + y * rise[:, None, None] + side * (half[:, None] * e[None])[..., None]
                      + up[:, None] * (cup * half[:, None] * e[None] ** 2)[..., None]) * size
        rgb = np.stack([np.broadcast_to(t[:, None], shape), np.full(shape, shade), np.full(shape, deep)], -1)
        m.grid(P, uv, rgb, PETALA, centre if pivot is None else pivot, s + spiral * k / petals, np.broadcast_to(t[:, None], shape) * 0.5, outward=up[:, None])


def flower(m, at, face, size, s, kind=0):
    """Uma flor pequena das que enfeitam: 0 margarida, 1 camélia dobrada, 2 lírio."""
    if kind == 2:
        wheel(m, at, face, size, s, 5, 0.46, 34, 4, 2, 0.3, 0.2, dice.uniform(0, 2), 50)
    else:
        wheel(m, at, face, size * 0.62, s, 6 if kind else 9, 0.66 if kind else 0.36, 74, 3, 1, dice.uniform(0.1, 0.9), 0.0, dice.uniform(0, 2))
        if kind:
            wheel(m, at, face, size * 0.42, s, 5, 0.62, 40, 3, 1, 0.5, 0.7, dice.uniform(0, 2))
    dome(m, np.asarray(at, float) + unit(face) * size * 0.04, face, size * 0.13, size * 0.11, GOLD, s, np.asarray(at, float), 7, 2)


def rose(m, at, face, size, s):
    """Uma rosa: pétalas em caracol, de dentro para fora."""
    at = np.asarray(at, float)
    for k in range(13):
        q = k / 12.0
        wheel(m, at, face, size * (0.34 + 0.24 * q), s + 0.02 * q, 1, 0.85, 10 + 62 * q ** 0.8, 4, 2, dice.uniform(0.2, 0.8), 1.0 - 0.8 * q, 2.399 * k, 20 * q, start=0.05 + 0.16 * q, cup=0.42)
    x = unit(np.cross(unit(face), [0.3, 0.9, 0.2]))
    z = np.cross(unit(face), x)
    for k in range(5):
        a = 2 * math.pi * k / 5
        leaf(m, at - unit(face) * size * 0.05, x * math.cos(a) + z * math.sin(a), face, size * 0.42, s, tint=LEAVES[2], curl=-20, wide=0.36, rows=3, cols=2, stalk=False, flutter=0.0)


def roseira(m, way, thick, s=(0.0, 0.8), thorns=10, leaves=5, leaf_size=0.42, size=0.17, sides=7):
    """Um ramo verde de roseira: o caule, os espinhos virados para trás e as folhas aos pares."""
    stem(m, way, thick, s, sides, 0.13)
    for k in range(thorns):
        q = (k + 0.6) / thorns
        out = way.out(q, 2.399 * k)
        thorn(m, way.at(q) + out * float(fat(thick, np.array([q]))[0]) * 0.8, out - way.dir(q) * 0.45, size * dice.uniform(0.8, 1.25), s[0] + (s[1] - s[0]) * q, lin("d8e08a"))
    for k in range(leaves):
        q = 0.12 + 0.76 * (k + 0.5) / leaves
        leaf(m, way.at(q), way.out(q, 2.399 * k + 1.0) + way.dir(q) * 0.5, (0, 1, 0), leaf_size * dice.uniform(0.8, 1.2), s[0] + (s[1] - s[0]) * q, rows=5, cols=2, curl=55)


def gigante(seed):
    """As flores do tamanho de árvores: 0 peónia, 1 girassol, 2 lírio."""
    m = Plant(f"gigante{seed}", 1400 + seed)
    tall = (2.5, 3.0, 2.0)[seed]
    way = Way([(0, -0.3, 0), (0.18, tall * 0.42, 0.06), (-0.10, tall * 0.80, -0.04), (0.02, tall, 0.24)])
    stem(m, way, [0.090, 0.064, 0.052, 0.046])
    for k, s in enumerate((0.09, 0.20, 0.36, 0.56)):
        leaf(m, way.at(s), way.out(s, 2.3 * k + seed) + [0, 0.55, 0], (0, 1, 0), (1.05, 0.95, 0.74, 0.52)[k], s, heart=k % 2 == 0, rows=6, cols=4, curl=75)
    top, face = way.at(1.0), unit([0.05, 0.42, 1.0])
    if seed == 0:
        for n, size, wide, open_, curl, deep in ((9, 0.98, 0.64, 80, 16, 0.0), (8, 0.76, 0.60, 58, 10, 0.4), (6, 0.52, 0.56, 30, 8, 1.0)):
            wheel(m, top, face, size, 0.88, n, wide, open_, 5, 3, dice.uniform(0.2, 0.7), deep, size * 3, curl)
        dome(m, top + face * 0.06, face, 0.15, 0.13, GOLD, 0.9, top, 8, 3)
    elif seed == 1:
        for size, open_, deep in ((0.98, 86, 0.0), (0.80, 70, 0.6)):
            wheel(m, top, face, size, 0.88, 16, 0.25, open_, 4, 2, 0.5, deep, size * 4)
        dome(m, top + face * 0.02, face, 0.33, 0.16, lin("8a4a1c"), 0.9, top, 12, 3)
        for k in range(16):
            a, r = k * 2.399, 0.07 * math.sqrt(k + 0.5)
            x, z = np.array([1.0, 0, 0]), unit(np.cross(face, [1.0, 0, 0]))
            bead(m, top + face * (0.17 - 0.25 * r * r) + (x * math.cos(a) + z * math.sin(a)) * r, 0.026, GOLD, 0.92, top)
    else:
        for n, size, wide, open_, curl, deep in ((6, 1.05, 0.46, 34, 66, 0.0), (3, 0.70, 0.40, 22, 40, 0.8)):
            wheel(m, top, face, size, 0.88, n, wide, open_, 6, 3, 0.35, deep, 0.4 * n, curl)
        for k in range(5):
            a = 2 * math.pi * k / 5
            tip = top + unit(face + [0.42 * math.cos(a), 0.42 * math.sin(a), 0]) * 0.78
            thread(m, top, tip, 0.012, lin("fff0c0"), 0.92, top)
            bead(m, tip, 0.045, GOLD, 0.93, top)
    for k in range(5):
        a = 2 * math.pi * k / 5
        leaf(m, top - face * 0.03, unit([math.cos(a), math.sin(a) + 0.2, 0.15]), face, 0.44, 0.86, tint=LEAVES[2], curl=-25, wide=0.4, rows=4, cols=2, stalk=False, flutter=0.0)
    for k, s in enumerate((0.48, 0.70)):
        bud(m, way.at(s) + way.out(s, 1.0 + 3 * k) * 0.10, way.out(s, 1.0 + 3 * k) + [0, 0.8, 0], 0.26, s + 0.05)
    return m


def folhagem(seed):
    """Um maciço de folhas enormes em arco, com umas flores no meio: o que faz de árvore neste jardim."""
    m = Plant(f"folhagem{seed}", 1300 + seed)
    many = 7 + seed
    for k in range(many):
        a = 2 * math.pi * k / many + wry(0.25)
        d = np.array([math.cos(a), 0, math.sin(a)])
        tall, far = dice.uniform(1.5, 2.7), dice.uniform(0.45, 1.05)
        way = Way([d * 0.10 + [0, -0.3, 0], d * far * 0.35 + [0, tall * 0.62, 0], d * far + [0, tall, 0]])
        stem(m, way, [0.060, 0.045, 0.030], (0.0, 0.60), 6, 0.22, LEAVES[k % 4])
        leaf(m, way.at(1.0), way.dir(1.0) + d * 0.35, (0, 1, 0) - d * 0.4, dice.uniform(1.35, 1.95), 0.62, tint=LEAVES[(k * 3 + seed) % 4] * dice.uniform(0.95, 1.15), heart=k % 3 != 1, rows=9, cols=6,
             curl=dice.uniform(70, 105), wide=0.70 if k % 3 != 1 else 0.40, stalk=False, flutter=0.5)
    for k in range(4 + seed):
        a = 2.399 * k + 0.7
        d = np.array([math.cos(a), 0, math.sin(a)])
        way = Way([d * 0.15, d * 0.35 + [0, 0.6, 0], d * dice.uniform(0.5, 0.95) + [0, dice.uniform(0.9, 1.6), 0]])
        stem(m, way, [0.030, 0.022, 0.018], (0.05, 0.75), 5, 0.25)
        flower(m, way.at(1.0), d + [0, 0.7, 0], dice.uniform(0.55, 0.85), 0.80, k % 3)
    return m


def girassol(seed):
    """O que dispara: nasce, dobra o pescoço para +Z e abre a cara."""
    m = Plant("girassol0", 1500)
    way = Way([(0, -0.5, 0), (0.05, 0.9, -0.42), (-0.03, 2.0, -0.40), (0.0, 2.40, 0.30)])
    stem(m, way, [0.150, 0.105, 0.090, 0.080], sides=9, step=0.11)
    for k, s in enumerate((0.10, 0.17, 0.26, 0.37, 0.50, 0.66)):
        leaf(m, way.at(s), way.out(s, 2.399 * k) + [0, 0.5, 0], (0, 1, 0), 1.15 - 0.11 * k, s, heart=k % 2 == 0, rows=7, cols=4, curl=70)
    top, face = way.at(1.0), unit([0, -0.04, 1.0])
    for size, open_, deep in ((1.10, 86, 0.0), (0.92, 74, 0.3), (0.72, 58, 0.8)):
        wheel(m, top, face, size, 0.86, 17, 0.25, open_, 5, 2, 0.5, deep, size * 5, 6)
    dome(m, top + face * 0.03, face, 0.40, 0.20, lin("8a4a1c"), 0.88, top, 16, 4)
    for k in range(30):
        a, r = k * 2.399, 0.066 * math.sqrt(k + 3.0)
        bead(m, top + face * (0.225 - 0.75 * r * r) + np.array([math.cos(a), math.sin(a), 0]) * r, 0.027, GOLD, 0.9, top)
    dome(m, top + face * 0.17, face, 0.12, 0.10, lin("fff2a0"), 0.92, top, 10, 3, LUZ)
    for k in range(6):
        a = 2 * math.pi * k / 6
        leaf(m, top - face * 0.05, (math.cos(a), math.sin(a), 0.1), face, 0.62, 0.84, tint=LEAVES[2], curl=-30, wide=0.4, rows=4, cols=2, stalk=False, flutter=0.0)
    return m


def rosa(seed):
    """A que se abre no chão, debaixo do rival, e o atira ao ar."""
    m = Plant("rosa0", 1600)
    for k in range(9):
        a = 2 * math.pi * k / 9 + wry(0.12)
        d = np.array([math.cos(a), 0, math.sin(a)])
        leaf(m, d * 0.35 + [0, 0.06, 0], d + [0, 0.42 if k % 2 else 0.22, 0], (0, 1, 0), 1.35 if k % 2 else 1.70, 0.12 + 0.02 * k, heart=True, rows=7, cols=4, curl=55, wide=0.62, stalk=False, flutter=0.4)
    for k in range(6):                                   # e entre elas os ramos com espinhos, alguns a acabar em botão
        a = 2 * math.pi * (k + 0.5) / 6 + wry(0.12)
        d = np.array([math.cos(a), 0, math.sin(a)])
        way = Way([d * 0.30 + [0, 0.0, 0], d * 0.95 + [0, 0.62, 0], d * 1.65 + [0, 0.50, 0], d * 2.10 + [0, 0.10, 0]])
        roseira(m, way, [0.075, 0.060, 0.042, 0.018], (0.05, 0.60), 8 if k % 2 == 0 else 0, 3, 0.40, 0.20, 6)
        if k % 2:
            rose(m, way.at(0.55) + [0, 0.05, 0], d * 0.3 + [0, 1, 0], 0.62, 0.45)
    core = np.array([0.0, 0.10, 0.0])
    for k in range(28):                                  # em caracol, de dentro para fora
        q = k / 27.0
        wheel(m, core, (0, 1, 0), 0.52 + 1.0 * q, 0.30 + 0.45 * (1 - q), 1, 0.74 + 0.16 * q, 8 + 68 * q ** 0.8, 6, 4, dice.uniform(0.2, 0.8), 1.0 - 0.85 * q, 2.399 * k, 22 * q, start=0.05 + 0.16 * q, cup=0.40)
    dome(m, core + [0, 0.12, 0], (0, 1, 0), 0.13, 0.20, lin("fff2a0"), 0.8, core, 9, 3, LUZ)
    return m


def calice(seed):
    """A flor da ultimate: um caule de quatro metros com ramos de roseira enrolados (dois picam, um tem rosas) e, lá em cima, uma flor
    aberta para o céu que leva o rival dentro."""
    m = Plant("calice0", 1950)
    way = Way([(0, -0.5, 0), (0.16, 1.2, 0.08), (-0.10, 2.6, -0.06), (0, 4.05, 0)])
    stem(m, way, [0.24, 0.17, 0.14, 0.20], (0.0, 0.58), 10, 0.14)
    for n in range(3):
        pts = []
        for q in np.linspace(0.06, 0.95 - 0.10 * n, 16):
            a, r = 2 * math.pi * (n / 3 + 1.7 * q), 0.22 + 0.46 * (1 - q) ** 2
            pts.append(way.at(q) + np.array([r * math.cos(a), 0, r * math.sin(a)]))
        climb = Way(pts)
        roseira(m, climb, [0.066, 0.054, 0.040, 0.016], (0.05, 0.66), 16 if n != 1 else 0, 7, 0.46, 0.21, 6)
        for q in ((0.40, 0.68, 0.94) if n == 1 else (0.99,)):
            d = unit(climb.at(q) - way.at(min(q, 0.98)) + np.array([0, 0.12, 0]))
            rose(m, climb.at(q) + d * 0.05, d, 0.50, 0.30 + 0.36 * q)
    for k in range(7):
        a = 2 * math.pi * k / 7 + wry(0.12)
        d = np.array([math.cos(a), 0, math.sin(a)])
        leaf(m, d * 0.16 + [0, 0.02, 0], d + [0, 0.60, 0], (0, 1, 0), 1.45, 0.05 + 0.02 * k, heart=k % 2 == 0, rows=7, cols=4, curl=62)
    core = way.at(1.0)
    for k in range(6):
        a = 2 * math.pi * k / 6 + 0.3
        d = np.array([math.cos(a), 0, math.sin(a)])
        leaf(m, core + d * 0.10 - [0, 0.10, 0], d + [0, 0.28, 0], (0, 1, 0), 1.75, 0.62, tint=LEAVES[k % 4], rows=7, cols=3, curl=46, wide=0.40, stalk=False)
    for k in range(24):                                  # em caracol, com o meio vazio para quem lá vai dentro
        q = k / 23.0
        wheel(m, core, (0, 1, 0), 0.95 + 0.95 * q, 0.66 + 0.14 * (1 - q), 1, 0.72 + 0.16 * q, 24 + 50 * q ** 0.8, 6, 4, dice.uniform(0.2, 0.8), 0.9 - 0.8 * q, 2.399 * k, 24 * q, start=0.30 - 0.06 * q, cup=0.40)
    dome(m, core + [0, 0.02, 0], (0, 1, 0), 0.30, 0.16, lin("fff2a0"), 0.7, core, 10, 3, LUZ)
    return m


def folhona(seed):
    """O mata-moscas: uma folha de três metros que se arma para trás e cai em cima do rival (faz de martelo)."""
    m = Plant("folhona0", 1700)
    way = Way([(0, -0.5, 0), (0, 0.7, -0.15), (0, 1.35, 0.05), (0, 1.60, 0.45)])
    stem(m, way, [0.15, 0.11, 0.09, 0.08], (0.0, 0.45), 8, 0.12)
    rib = Way([(0, 1.60, 0.45), (0, 1.80, 1.30), (0, 1.45, 2.30), (0, 0.55, 3.15)])
    stem(m, rib, [0.075, 0.055, 0.035, 0.010], (0.40, 0.92), 6, 0.20, LEAVES[3])
    leaf(m, (0, 1.60, 0.45), (0, 0.28, 1), (0, 1, -0.2), 3.15, 0.50, tint=LEAVES[1], heart=True, rows=15, cols=10, curl=86, wide=0.74, stalk=False, flutter=0.10)
    for k in range(6):
        a = 2 * math.pi * k / 6 + 0.4
        d = np.array([math.cos(a), 0, math.sin(a)])
        leaf(m, d * 0.1, d + [0, 0.7, 0], (0, 1, 0), 0.95, 0.08 + 0.02 * k, rows=6, cols=4, curl=70, heart=k % 2 == 0)
    flower(m, (0.05, 1.62, 0.36), (0.3, 0.9, -0.5), 0.75, 0.55, 1)
    flower(m, (-0.10, 0.85, 0.02), (-0.9, 0.5, 0.2), 0.50, 0.35, 0)
    return m


def lanca(seed):
    """Folhas compridas que furam do chão para +Z com um lírio na ponta (faz de espeto)."""
    m = Plant(f"lanca{seed}", 1750 + seed)
    for k, (x, long_, z) in enumerate(((0.0, 2.05, 0.92), (0.16, 1.75, 0.80), (-0.15, 1.65, 0.86), (0.05, 1.35, 0.55), (-0.06, 1.25, 1.10))):
        leaf(m, (x * 0.6, -0.12, -0.05 * k), (x * 1.1 + wry(0.05), 1.0, z), (x * 2.0, 0.55, -1), long_, 0.02 + 0.03 * k, tint=LEAVES[(k + seed) % 4], rows=8, cols=4, curl=28, wide=0.17, stalk=False, flutter=0.05)
    way = Way([(0, -0.1, 0), (0.03, 0.75, 0.52), (0, 1.28, 1.22)])
    stem(m, way, [0.050, 0.040, 0.030], (0.0, 0.72), 6, 0.20)
    flower(m, way.at(1.0), (0, 0.45, 0.9), 0.95, 0.70, 2)
    flower(m, way.at(0.62), way.out(0.62, 1.0 + 2 * seed) + [0, 0.5, 0], 0.46, 0.55, seed % 2)
    for k in range(4):
        a = 2 * math.pi * k / 4 + 0.6
        leaf(m, (0, 0, 0), (math.cos(a), 0.45, math.sin(a)), (0, 1, 0), 0.62, 0.05, rows=5, cols=2, curl=60)
    return m


def ramo(seed):
    """Um ramo de roseira que salta do chão em arco para +Z: o 0 cheio de espinhos, o 1 só com folhas e mais rosas."""
    m = Plant(f"ramo{seed}", 1780 + seed)
    way = Way([(0, -0.35, 0), (0.05, 0.85, 0.18), (-0.04, 1.42, 0.85), (0, 1.18, 1.62)])
    roseira(m, way, [0.105, 0.085, 0.062, 0.030], (0.0, 0.80), 0 if seed else 16, 8 if seed else 5, 0.52, 0.24, 8)
    rose(m, way.at(1.0), (0, 0.10, 1.0), 1.05, 0.74)
    for k, q in enumerate((0.50, 0.70, 0.36)[:2 + seed]):
        out = way.out(q, 1.4 + 2.6 * k + seed)
        rose(m, way.at(q) + out * 0.12, out + [0, 0.5, 0], 0.66 - 0.08 * k, 0.45 + 0.25 * q)
    for k in range(5):
        a = 2 * math.pi * k / 5 + 0.3 * seed
        leaf(m, (0, 0, 0), (math.cos(a), 0.40, math.sin(a)), (0, 1, 0), 0.75, 0.05, rows=6, cols=4, curl=60, heart=k % 2 == 0)
    return m


def tulipa(seed):
    """Uma tulipa fechada que sai do chão e bate como um aríete, para +Z (faz de tronco)."""
    m = Plant("tulipa0", 1800)
    way = Way([(0, -0.4, 0), (0, 0.75, 0.10), (0, 1.22, 0.70), (0, 1.25, 1.35)])
    stem(m, way, [0.15, 0.12, 0.11, 0.12], (0.0, 0.62), 9, 0.11)
    top, face = way.at(1.0), unit([0, 0.02, 1.0])
    for n, size, wide, open_, curl, deep, turn in ((3, 1.32, 0.78, 26, -34, 0.0, 0.0), (3, 1.26, 0.78, 22, -30, 0.35, 1.05), (3, 1.05, 0.66, 12, -14, 0.9, 0.5)):
        wheel(m, top, face, size, 0.56, n, wide, open_, 8, 5, 0.6, deep, turn, curl, start=0.10, cup=0.55)
    for k in range(5):
        a = 2 * math.pi * k / 5 + 0.3
        d = np.array([math.cos(a), 0, math.sin(a)])
        leaf(m, d * 0.08 + [0, 0.02, 0], d * 0.7 + [0, 1.0, 0], (0, 0.4, 0) - d, 1.45, 0.08 + 0.02 * k, tint=LEAVES[k % 4], rows=8, cols=4, curl=62, wide=0.30, stalk=False, flutter=0.3)
    return m


def florinha(seed):
    """Um pé pequeno de folhas e flores: o rasto que ele deixa (faz de raizinha)."""
    m = Plant(f"florinha{seed}", 1850 + seed)
    for k in range(5):
        a = 2 * math.pi * k / 5 + wry(0.3)
        leaf(m, (0, 0, 0), (math.cos(a), dice.uniform(0.5, 1.1), math.sin(a)), (0, 1, 0), dice.uniform(0.38, 0.58), 0.05 * k, rows=5, cols=2, curl=65)
    for k in range(2):
        a = 3.0 * k + seed
        top = np.array([0.16 * math.cos(a), 0.50 + 0.18 * k, 0.16 * math.sin(a)])
        thread(m, np.array([0.0, 0, 0]), top, 0.018, STEM, 0.3, np.zeros(3))
        flower(m, top, (math.cos(a), 1.0, math.sin(a)), 0.42 - 0.08 * k, 0.5, (seed + k) % 3)
    return m


def prancha(seed):
    """A folha em que ele desliza: a ponta levantada para +Z e uma flor na proa."""
    m = Plant("prancha0", 1900)
    leaf(m, (0, 0.07, -0.98), (0, -0.05, 1), (0, 1, 0), 2.05, 0.0, tint=LEAVES[1] * 1.1, heart=True, rows=12, cols=8, curl=-34, wide=0.50, stalk=False, flutter=0.10)
    for k in (-1, 1):
        leaf(m, (0.10 * k, 0.05, -0.75), (0.9 * k, 0.12, -0.55), (0, 1, 0), 0.72, 0.25, tint=LEAVES[3], rows=6, cols=4, curl=18, stalk=False, flutter=0.6)
    flower(m, (0, 0.34, 0.86), (0, 0.8, 0.7), 0.55, 0.5, 1)
    for k in (-1, 1):
        flower(m, (0.12 * k, 0.12, -0.92), (0.6 * k, 0.8, -0.5), 0.40, 0.4, 0)
    return m


def ramalhete(seed):
    """O que fica no lugar dele quando se esquiva: um ramo de flores do tamanho dele (faz de tora)."""
    m = Plant("ramalhete0", 1950)
    for k in range(8):
        a = 2 * math.pi * k / 8 + wry(0.2)
        d = np.array([math.cos(a), 0, math.sin(a)])
        way = Way([d * 0.13, d * 0.05 + [0, 0.40, 0], d * dice.uniform(0.20, 0.38) + [0, dice.uniform(0.75, 1.10), 0]])
        stem(m, way, [0.028, 0.026, 0.020], (0.0, 0.5), 5, 0.22)
        flower(m, way.at(1.0), d * 0.6 + [0, 1, 0], dice.uniform(0.48, 0.70), 0.55, k % 3)
        leaf(m, d * 0.05 + [0, 0.42, 0], d * 0.8 + [0, 1, 0], (0, 1, 0) - d, 0.75, 0.3, rows=6, cols=4, curl=70, stalk=False)
    way = Way([(0.10 * math.cos(q), 0.40 + 0.02 * math.sin(3 * q), 0.10 * math.sin(q)) for q in np.linspace(0, 2 * math.pi, 9)])
    stem(m, way, [0.035, 0.035], (0.2, 0.4), 6, 0.10, lin("ff9cc4"))
    return m


def escudo():
    """A defesa dele: uma flor virada para +Z, em três rodas que giram ao contrário umas das outras. Raio de um metro."""
    out = []
    for name, n, size, wide, open_, curl, deep, rows, cols, z in (("escudo_a", 11, 1.0, 0.44, 78, 14, 0.0, 6, 4, 0.0), ("escudo_b", 9, 0.68, 0.46, 66, 16, 0.55, 5, 3, 0.07)):
        m = Plant(name, 2000 + n)
        wheel(m, (0, 0, z), (0, 0, 1), size, 0.0, n, wide, open_, rows, cols, 0.45, deep, 0.0, curl, start=0.10, cup=0.30, spiral=0.55)
        if name == "escudo_b":
            wheel(m, (0, 0, z + 0.03), (0, 0, 1), 0.34, 0.55, 6, 0.55, 40, 4, 2, 0.9, 1.0, 0.3, 18)
            dome(m, (0, 0, z + 0.05), (0, 0, 1), 0.13, 0.12, GOLD, 0.6, np.array([0, 0, z]), 10, 3)
            dome(m, (0, 0, z + 0.14), (0, 0, 1), 0.06, 0.06, lin("fff2a0"), 0.7, np.array([0, 0, z]), 8, 2, LUZ)
        out.append(m)
    m = Plant("escudo_c", 2030)
    for k in range(9):
        a = 2 * math.pi * k / 9
        leaf(m, (0, 0, -0.06), (math.cos(a), math.sin(a), 0.10), (0, 0, 1), 1.16 if k % 2 else 1.02, 0.55 * k / 9, tint=LEAVES[(1, 3, 0)[k % 3]], rows=6, cols=4, curl=-16, wide=0.46, stalk=False, flutter=0.25)
    # A borda: uma grinalda de roseira, com espinhos virados para fora e três rosas.
    q = np.linspace(0, 2 * math.pi, 15)
    way = Way([(0.90 * math.cos(a), 0.90 * math.sin(a), 0.05 * math.sin(3 * a) - 0.02) for a in q])
    stem(m, way, [0.034, 0.034], (0.05, 0.70), 6, 0.16)
    for k in range(16):
        a = 2 * math.pi * k / 16
        d = np.array([math.cos(a), math.sin(a), 0.0])
        thorn(m, d * 0.92, d + [0, 0, 0.25], 0.17, 0.05 + 0.65 * k / 16, lin("d8e08a"))
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.5
        d = np.array([math.cos(a), math.sin(a), 0.0])
        rose(m, d * 0.90 + [0, 0, 0.05], d * 0.25 + [0, 0, 1], 0.42, 0.5)
    out.append(m)
    return out


def meadow():
    """As do prado, às centenas: um tufo de erva e uma florinha, com um metro de altura (o jogo encolhe-as)."""
    out = []
    m = Plant("relva", 5)
    for k in range(6):
        a = 2 * math.pi * k / 6 + wry(0.3)
        d = np.array([math.cos(a), 0, math.sin(a)])
        leaf(m, d * 0.07, d * dice.uniform(0.15, 0.6) + [0, 1, 0], d * 0.2 + [0, 0.3, 0], dice.uniform(0.75, 1.05), 0.0, tint=LEAVES[3 if k % 2 else 1], wide=0.13, curl=55, rows=3, cols=1, stalk=False)
    out.append(m)
    m = Plant("margarida", 6)
    top = np.array([0.05, 0.86, 0.03])
    leaf(m, (0, 0, 0), top, (0, 0.2, 1), 0.95, 0.0, tint=LEAVES[2], wide=0.05, curl=6, rows=2, cols=1, stalk=False)
    wheel(m, top, (0.22, 1, 0.12), 0.34, 0.0, 6, 0.66, 72, 3, 1, 0.5)
    dome(m, top + [0.004, 0.02, 0.002], (0.22, 1, 0.12), 0.085, 0.06, GOLD, 0.0, top, 6, 2)
    out.append(m)
    return out


def espinho():
    """Um espinho solto, para os ramos que o jogo tece (o chicote)."""
    m = Plant("espinho", 7)
    thorn(m, np.zeros(3), np.array([0.0, 1.0, 0.0]), 1.0, 0.0, lin("d8e08a"))
    return m


def garden():
    return ([gigante(k) for k in range(3)] + [folhagem(0), folhagem(1), girassol(0), rosa(0), calice(0), folhona(0), lanca(0), lanca(1), ramo(0), ramo(1), tulipa(0)] + [florinha(k) for k in range(3)]
            + [prancha(0), ramalhete(0), espinho()] + escudo() + meadow())


# ---- a sombra de contacto e o ficheiro

def bake(plants, samples=48, reach=0.45):
    """A oclusão de cada planta, cozida nos vértices pelo Cycles."""
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.world = bpy.data.worlds.new("World")
    scene.world.light_settings.distance = reach
    for m in plants:
        v, tris = np.concatenate([p[0] for p in m.parts]), np.concatenate([p[8] for p in m.parts])
        me = bpy.data.meshes.new(m.name)
        me.from_pydata((v * [1, 1, 1])[:, [0, 2, 1]] * [1, -1, 1], [], tris.tolist())
        me.update()
        o = bpy.data.objects.new(m.name, me)
        bpy.context.collection.objects.link(o)
        attr = me.color_attributes.new("ao", "FLOAT_COLOR", "POINT")
        me.color_attributes.active_color = attr
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
        ao = np.empty(len(v) * 4, np.float32)
        me.color_attributes["ao"].data.foreach_get("color", ao)
        m.ao = np.clip(ao[0::4], 0, 1)
        bpy.data.objects.remove(o)


def write(plants, path):
    """O glTF à mão: só o que faz falta, sem passar as malhas pelo exportador (que parte os vértices todos)."""
    blob, views, accessors, meshes, nodes = bytearray(), [], [], [], []

    def put(data, kind, code, target, norm=False, bounds=False):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes, "target": target})
        blob.extend(data.tobytes())
        a = {"bufferView": len(views) - 1, "componentType": code, "count": len(data), "type": kind}
        if norm:
            a["normalized"] = True
        if bounds:
            a["min"], a["max"] = data.min(0).tolist(), data.max(0).tolist()
        accessors.append(a)
        return len(accessors) - 1
    for m in plants:
        col = [np.concatenate([p[k] for p in m.parts]) for k in range(9)]
        v, n, uv, rgb, finish, pivot, s, extra, tris = col
        ao = getattr(m, "ao", np.ones(len(v)))
        f = lambda x: x.astype(np.float32)
        at = {"POSITION": put(f(v), "VEC3", 5126, 34962, bounds=True), "NORMAL": put(f(n), "VEC3", 5126, 34962), "TEXCOORD_0": put(f(uv), "VEC2", 5126, 34962),
              "TEXCOORD_1": put(f(np.stack([ao, extra], 1)), "VEC2", 5126, 34962), "TEXCOORD_2": put(f(pivot[:, :2]), "VEC2", 5126, 34962),
              "TEXCOORD_3": put(f(np.stack([pivot[:, 2], s], 1)), "VEC2", 5126, 34962),
              "COLOR_0": put((np.c_[rgb, finish] * 65535 + 0.5).astype(np.uint16), "VEC4", 5123, 34962, True)}
        meshes.append({"name": m.name, "primitives": [{"attributes": at, "indices": put(tris.astype(np.uint32).ravel(), "SCALAR", 5125, 34963), "material": 0}]})
        nodes.append({"name": m.name, "mesh": len(meshes) - 1})
        print(f"{m.name:14s} {len(v):6d} vértices {len(tris):6d} triângulos")
    while len(blob) % 4:
        blob.append(0)
    doc = {"asset": {"version": "2.0", "generator": "luta_flora.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes, "accessors": accessors,
           "bufferViews": views, "buffers": [{"byteLength": len(blob)}], "materials": [{"name": "planta", "doubleSided": True}]}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
    print(path, path.stat().st_size // 1024, "KB")


def main():
    began = time.time()
    if "--jardim" in sys.argv:
        plants = garden()
        bake(plants)
        print("luz cozida em", round(time.time() - began, 1), "s")
        write(plants, GARDEN)
        return
    plants = [espeto(k) for k in range(3)] + [raizinha(k) for k in range(3)] + [tronco(k) for k in range(2)]
    plants += [martelo(0), arvore(0), mola(0), arco(0), tora(0), vagem(0), trompa(0), canteiro(0), canteiro(1)] + loose()
    print("modeladas em", round(time.time() - began, 1), "s")
    if "--sem-luz" not in sys.argv:
        bake(plants)
        print("luz cozida em", round(time.time() - began, 1), "s")
    write(plants, OUT)


if __name__ == "__main__":
    main()
