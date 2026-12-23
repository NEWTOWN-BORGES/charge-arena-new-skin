"""Voltara 3D: o mapa novo da cidade, no Blender (fase 1: imagens para aprovar).

    python3 tools/blender/voltara_mapa.py -- render <pasta> [vista ...] [--noite] [--amostras N] [--px L]
    python3 tools/blender/voltara_mapa.py -- blend <ficheiro.blend> [--noite]
    python3 tools/blender/voltara_mapa.py -- vistas

A planta (lugares, estradas, arenas e rivais) está em voltara_layout.py. As arenas e os robôs
vêm do próprio jogo, exportados por tools/export_voltara_pieces.gd para .qa/voltara/
(mundos/<id>.glb e robos/<pele>.glb); as do Castle Siege e o Ferro-Velho vêm de art/worlds/
e assets/nexus/.

A cidade é uma maquete: um bloco de 1200 m com o mar a sul, cortado nos lados (vê-se a terra e
a água em corte), com as nuvens por cima. Coordenadas: X para leste, Y para norte, Z para cima.
"""
import math
import random
import sys
import time
import zlib
from pathlib import Path

import numpy as np
import bpy
import bmesh  # noqa: F401  (registado pelo bpy)
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(HERE))
import voltara_layout as L  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
NIGHT = "--noite" in ARGS
QA = ROOT / ".qa" / "voltara"
T0 = time.time()


def log(*a):
    print("[%6.1fs]" % (time.time() - T0), *a, flush=True)


def opt(name, default):
    if name in ARGS:
        return type(default)(ARGS[ARGS.index(name) + 1])
    return default


def srgb(c):
    """Cor escrita em sRGB (como num editor) para o espaço linear do Blender."""
    return tuple((v / 255.0 if v > 1.0 else v) ** 2.2 for v in c[:3]) + ((c[3],) if len(c) > 3 else ())


def hexc(h, a=1.0):
    h = h.lstrip("#")
    return srgb((int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))) + (a,)


# ======================================================================================
# Campos em numpy: ruído, distâncias a linhas, curvas
# ======================================================================================
def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def shore(h, dco):
    """A linha de água numa rampa lisa: o degrau entre a terra e o mar seguia a grelha do terreno e
    a praia ficava aos degraus."""
    w = smooth(0, 7, np.abs(dco))
    return 0.16 * dco * (1 - w) + h * w


def _hash(ix, iy, seed):
    n = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + seed * 144269504) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def vnoise(x, y, seed=0):
    xi = np.floor(x)
    yi = np.floor(y)
    xf = x - xi
    yf = y - yi
    u = xf * xf * (3 - 2 * xf)
    v = yf * yf * (3 - 2 * yf)
    a = _hash(xi, yi, seed)
    b = _hash(xi + 1, yi, seed)
    c = _hash(xi, yi + 1, seed)
    d = _hash(xi + 1, yi + 1, seed)
    return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v


def fbm(x, y, seed=0, octaves=5):
    total = np.zeros_like(x, dtype=float)
    amp, norm, f = 1.0, 0.0, 1.0
    for k in range(octaves):
        total += amp * vnoise(x * f, y * f, seed + k * 31)
        norm += amp
        amp *= 0.5
        f *= 2.03
    return total / norm


def ridged(x, y, seed=0, octaves=5):
    total = np.zeros_like(x, dtype=float)
    amp, norm, f = 1.0, 0.0, 1.0
    for k in range(octaves):
        n = 1.0 - np.abs(2.0 * vnoise(x * f, y * f, seed + k * 17) - 1.0)
        total += amp * n * n
        norm += amp
        amp *= 0.5
        f *= 2.1
    return total / norm


def resample(points, step):
    """Curva Catmull-Rom pelos pontos (x, y[, mais colunas]), um ponto a cada `step` metros."""
    P = np.array(points, float)
    if len(P) == 2:
        n = max(2, int(np.linalg.norm(P[1, :2] - P[0, :2]) / step) + 1)
        return np.array([P[0] + (P[1] - P[0]) * t for t in np.linspace(0, 1, n)])
    ext = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    out = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1:i + 3]
        n = max(2, int(np.linalg.norm(p2[:2] - p1[:2]) / step))
        for t in np.linspace(0, 1, n, endpoint=False):
            t2, t3 = t * t, t * t * t
            out.append(0.5 * (2 * p1 + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(P[-1])
    return np.array(out)


def poly_dist(px, py, line):
    """Distância dos pontos (px, py) à linha (n, 2), com o segmento mais perto e o t nele."""
    best = np.full(px.shape, 1e9)
    idx = np.zeros(px.shape, int)
    tt = np.zeros(px.shape)
    for i in range(len(line) - 1):
        ax, ay = line[i][0], line[i][1]
        bx, by = line[i + 1][0], line[i + 1][1]
        dx, dy = bx - ax, by - ay
        l2 = dx * dx + dy * dy or 1e-9
        t = np.clip(((px - ax) * dx + (py - ay) * dy) / l2, 0.0, 1.0)
        d = np.hypot(px - (ax + t * dx), py - (ay + t * dy))
        m = d < best
        best[m] = d[m]
        idx[m] = i
        tt[m] = t[m]
    return best, idx, tt


def inside_poly(px, py, poly):
    c = np.zeros(px.shape, bool)
    n = len(poly)
    for i in range(n):
        x1, y1 = poly[i]
        x2, y2 = poly[(i + 1) % n]
        if y1 == y2:
            continue
        cond = ((y1 > py) != (y2 > py)) & (px < (x2 - x1) * (py - y1) / (y2 - y1) + x1)
        c ^= cond
    return c


def box_blur(a, r):
    """Média num quadrado de (2r+1) células (as bordas repetem-se)."""
    p = np.pad(a, r, mode="edge")
    c = np.cumsum(np.cumsum(p, 0), 1)
    c = np.pad(c, ((1, 0), (1, 0)))
    k = 2 * r + 1
    return (c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]) / (k * k)


def moving_avg(v, r):
    if r < 1:
        return v.copy()
    p = np.pad(v, r, mode="edge")
    c = np.cumsum(np.insert(p, 0, 0.0))
    return (c[2 * r + 1:] - c[:-2 * r - 1]) / (2 * r + 1)


def polyline_frames(pts):
    """Tangentes e normais (à esquerda) de uma linha (n, 2)."""
    d = np.gradient(pts[:, :2], axis=0)
    d /= np.maximum(np.linalg.norm(d, axis=1)[:, None], 1e-9)
    n = np.stack([-d[:, 1], d[:, 0]], 1)
    return d, n


# ======================================================================================
# O relevo
# ======================================================================================
N = 481                      # 2,5 m por célula
XS = np.linspace(-L.HALF, L.HALF, N)
CELL = XS[1] - XS[0]
GX, GY = np.meshgrid(XS, XS)  # GX[j, i] = XS[i] (leste), GY[j, i] = XS[j] (norte)

SEA_POLY = list(L.COAST) + [(700, -900), (-700, -900)]


class Terrain:
    def __init__(self):
        self.h = None
        self.zone = {}     # máscaras (pesos 0..1) para as cores
        self.river = None  # pontos do rio: x, y, largura, nível da água
        self.roads = []    # (nome, largura, tipo, pontos x, y, z, ponte)
        self.rail = None
        self.crossings = []  # (ponto, para fora, ao longo da outra, meia-largura, a da outra, z, tipo)
        self.ends = []       # os largos no fim das estradas: (ponto, raio, z, tipo)
        self.flat = []     # zonas planas pedidas: (x, y, raio, altura ou None)

    # --- leitura ----------------------------------------------------------------------
    def H(self, x, y):
        """Altura do chão (bilinear) em pontos soltos ou arrays."""
        fx = (np.asarray(x, float) + L.HALF) / CELL
        fy = (np.asarray(y, float) + L.HALF) / CELL
        fx = np.clip(fx, 0, N - 1.001)
        fy = np.clip(fy, 0, N - 1.001)
        i = np.floor(fx).astype(int)
        j = np.floor(fy).astype(int)
        u = fx - i
        v = fy - j
        h = self.h
        return (h[j, i] * (1 - u) * (1 - v) + h[j, i + 1] * u * (1 - v) + h[j + 1, i] * (1 - u) * v + h[j + 1, i + 1] * u * v)

    def water_at(self, x, y):
        """Nível da água do rio no ponto mais perto (ou None se longe)."""
        d, idx, t = poly_dist(np.array([x]), np.array([y]), self.river[:, :2])
        i = int(idx[0])
        w = self.river[i, 2]
        if d[0] > w * 0.5 + 2:
            return None
        return float(self.river[i, 3] * (1 - t[0]) + self.river[i + 1, 3] * t[0])

    # --- construção -------------------------------------------------------------------
    def build(self):
        x, y = GX, GY
        dco, idx, _ = poly_dist(x, y, np.array(L.COAST, float))
        sea = inside_poly(x, y, SEA_POLY)
        dco = np.where(sea, -dco, dco)
        self.dco = dco
        n1 = fbm(x / 95.0, y / 95.0, 3)
        n2 = fbm(x / 23.0, y / 23.0, 9, 3)
        # Terra: sobe devagar para norte, com ondulação; a costa desce suave na praia.
        land = 0.6 + 4.0 * smooth(0, 60, dco) + 5.0 * smooth(40, 420, dco) + 4.0 * (n1 - 0.5) * smooth(10, 80, dco)
        # Mar: plataforma de areia e depois o fundo, com ondulação larga.
        depth = np.clip(0.4 + 0.075 * (-dco) + 6.0 * (n1 - 0.5) * smooth(15, 90, -dco) + 0.8 * (n2 - 0.5), 0.3, 30.0)
        h = shore(np.where(dco >= 0, land, -depth), dco)
        # Colinas
        for _, hx, hy, ha, hr in L.HILLS:
            g = np.exp(-((x - hx) ** 2 + (y - hy) ** 2) / (hr * hr))
            h += ha * g * smooth(-6, 22, dco)
        # O cabo do Farol: planalto com arribas para o mar.
        cabo = np.exp(-(((x + 478) / 70.0) ** 2 + ((y + 372) / 62.0) ** 2))
        h = np.where((dco > 0) & (cabo > 0.25), np.maximum(h, 4 * smooth(0, 6, dco) + 24 * smooth(0, 14, dco) * smooth(0.25, 0.6, cabo) + 3 * (n2 - 0.5)), h)
        # Montanhas: serra a norte, picos com neve.
        mask = smooth(250, 470, y)
        r = ridged(x / 210.0, y / 210.0, 5)
        mount = mask * (25 + 135 * r ** 1.5)
        for _, px_, py_, pa, pr in L.PEAKS:
            g = np.exp(-((x - px_) ** 2 + (y - py_) ** 2) / (pr * pr))
            mount = np.maximum(mount, pa * g * (0.75 + 0.5 * r))
        h += mount * smooth(-10, 40, dco)
        # A anomalia: cratera com o fundo plano.
        a = L.ANOMALY
        ra = np.hypot(x - a["x"], y - a["y"]) / a["r"]
        crater = a["floor"] + 18 * ra ** 3 + 6 * (n2 - 0.5)
        rim = np.exp(-((ra - 1.0) / 0.22) ** 2) * 22
        h = np.where(ra < 1.0, np.minimum(h, crater) * smooth(1.0, 0.75, ra) + h * (1 - smooth(1.0, 0.75, ra)), h) + rim * smooth(0.6, 1.0, ra)
        # O cume do Observatório: um patamar.
        h = self._plateau(h, -45, 462, 46, None, 18)
        # A mina: socalcos em espiral.
        m = L.MINE
        rm = np.hypot(x - m["x"], y - m["y"])
        rim = [(m["x"] + m["r"] * 1.1 * math.cos(t), m["y"] + m["r"] * 1.1 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 24, endpoint=False)]
        top = min(float(self._sample(h, px, py)) for px, py in rim)
        steps = np.floor(np.clip(rm / m["r"], 0, 1) * 7) / 7
        pit = top - m["depth"] * (1 - steps) - 1.5
        h = np.where(rm < m["r"] * 1.05, np.minimum(h, pit), h)
        m["floor"] = top - m["depth"] - 1.5
        self.h = h
        self.base = h.copy()
        log("relevo pronto", float(h.min()), float(h.max()))

    def _sample(self, h, x, y):
        self.h, old = h, self.h
        v = float(self.H(x, y))
        self.h = old
        return v

    def _plateau(self, h, cx, cy, r, z, margin):
        d = np.hypot(GX - cx, GY - cy)
        if z is None:
            z = float(np.mean(h[d < r * 0.5]))
        w = 1.0 - smooth(r, r + margin, d)
        return h * (1 - w) + z * w

    def flatten(self, cx, cy, r, z=None, margin=14):
        self.h = self._plateau(self.h, cx, cy, r, z, margin)
        return float(self.H(cx, cy))

    def flatten_rect(self, x0, y0, x1, y1, margin=20, strength=0.85):
        w = smooth(x0 - margin, x0, GX) * (1 - smooth(x1, x1 + margin, GX)) * smooth(y0 - margin, y0, GY) * (1 - smooth(y1, y1 + margin, GY))
        core = (GX > x0) & (GX < x1) & (GY > y0) & (GY < y1)
        low = box_blur(self.h, 14)
        target = np.where(core, low, self.h)
        z = max(float(np.median(self.h[core])), 1.6)
        target = 0.5 * target + 0.5 * z
        target = np.maximum(target, 1.4)
        land = self.dco > 0
        self.h = np.where(land, self.h * (1 - w * strength) + target * w * strength, self.h)

    def carve_river(self):
        pts = resample(L.RIVER, 2.5)
        h0 = self.H(pts[:, 0], pts[:, 1])
        wl = np.empty(len(pts))
        cur = h0[0] - 1.2
        for i in range(len(pts)):
            cur = min(cur, h0[i] - 1.3)
            wl[i] = cur
        wl = moving_avg(wl, 6)
        for i in range(1, len(wl)):
            wl[i] = min(wl[i], wl[i - 1])
        tail = smooth(len(wl) * 0.82, len(wl) - 1, np.arange(len(wl)))
        wl = wl * (1 - tail) + 0.12 * tail
        wl = np.maximum(wl, 0.12)
        self.river = np.column_stack([pts[:, 0], pts[:, 1], pts[:, 2], wl])
        d, idx, t = poly_dist(GX, GY, pts[:, :2])
        w = pts[idx, 2] * (1 - t) + pts[np.minimum(idx + 1, len(pts) - 1), 2] * t
        lvl = wl[idx] * (1 - t) + wl[np.minimum(idx + 1, len(pts) - 1)] * t
        half = w * 0.5
        bed = lvl - (0.5 + 2.6 * np.clip(1 - (d / half) ** 2, 0, 1))
        bank = lvl + 0.35 + 0.30 * (d - half) + 0.5 * (fbm(GX / 9.0, GY / 9.0, 4, 2) - 0.5)
        h = self.h
        h = np.where(d < half, np.minimum(h, bed), h)
        h = np.where((d >= half) & (d < half + 22), np.minimum(h, bank), h)
        self.h = h
        self.river_d = d
        self.river_half = half
        log("rio escavado", len(pts), "pontos")

    def meet(self, pts, zz, width, kind):
        """As pontas da estrada: a que cai noutra estrada acerta a altura com ela nos últimos
        30 m (cruzamento); a que não cai em nenhuma acaba num largo. O chão fica plano."""
        if kind == "comboio":
            return
        s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(pts[:, :2], axis=0).T))])
        for end in (0, -1):
            p, best = pts[end], None
            for r in self.roads:
                d, i, t = poly_dist(p[None, 0], p[None, 1], r["pts"][:, :2])
                if d[0] < r["w"] * 0.5 + 3 and (best is None or d[0] < best[0]):
                    k = int(i[0])
                    q = r["pts"][k, :2] * (1 - t[0]) + r["pts"][k + 1, :2] * t[0]
                    along = r["pts"][k + 1, :2] - r["pts"][k, :2]
                    best = (d[0], float(r["z"][k] * (1 - t[0]) + r["z"][k + 1] * t[0]), q, along / np.linalg.norm(along), r)
            out = pts[1, :2] - pts[0, :2] if end == 0 else pts[-2, :2] - pts[-1, :2]
            out = out / np.linalg.norm(out)
            if best is not None:
                away = s if end == 0 else s[-1] - s
                zz += (best[1] - zz[end]) * (1 - smooth(0, 30, away))
                self.crossings.append((best[2], out, best[3], width * 0.5, best[4]["w"] * 0.5, best[1], kind))
                self.flatten(best[2][0], best[2][1], (width + best[4]["w"]) * 0.5 + 3, best[1] - 0.06, 8)
            elif max(abs(p[0]), abs(p[1])) < L.HALF - 5:
                self.ends.append((p[:2].copy(), width * 0.5 + 4.0, float(zz[end]), kind))
                self.flatten(p[0], p[1], width * 0.5 + 5.0, float(zz[end]) - 0.06, 8)

    def lay_road(self, name, width, kind, points, window):
        pts = resample(points, 2.5)
        z = self.H(pts[:, 0], pts[:, 1])
        dr, ri, _ = poly_dist(pts[:, 0], pts[:, 1], self.river[:, :2])
        river_here = dr < self.river[ri, 2] * 0.5 + 6
        over_sea = z < 0.4
        bridge = river_here | over_sea
        zz = z.copy()
        if bridge.any():
            good = ~bridge
            if good.any():
                zz[bridge] = np.interp(np.where(bridge)[0], np.where(good)[0], z[good])
        zz = moving_avg(zz, window)
        zz = np.maximum(zz, 1.2)
        if kind == "comboio":
            self.level(pts, zz)
        # Nas pontes, o tabuleiro passa por cima da água com folga.
        for i in np.where(river_here)[0]:
            zz[i] = max(zz[i], self.river[ri[i], 3] + 5.5)
        zz = moving_avg(zz, 3)
        self.meet(pts, zz, width, kind)
        self.roads.append({"nome": name, "w": width, "tipo": kind, "pts": pts, "z": zz, "ponte": bridge})
        # Aplana o chão ao longo da estrada (fora das pontes).
        x0, y0 = pts[:, 0].min() - width - 20, pts[:, 1].min() - width - 20
        x1, y1 = pts[:, 0].max() + width + 20, pts[:, 1].max() + width + 20
        i0, i1 = np.searchsorted(XS, [x0, x1])
        j0, j1 = np.searchsorted(XS, [y0, y1])
        sx, sy = GX[j0:j1, i0:i1], GY[j0:j1, i0:i1]
        d, idx, t = poly_dist(sx, sy, pts[:, :2])
        zt = zz[idx] * (1 - t) + zz[np.minimum(idx + 1, len(pts) - 1)] * t
        br = bridge[idx]
        half = width * 0.5
        wgt = 1.0 - smooth(half + 1.0, half + (9 if kind != "trilho" else 4), d)
        wgt = np.where(br, 0.0, wgt)
        wgt = np.where(self.river_d[j0:j1, i0:i1] < self.river_half[j0:j1, i0:i1] + 3, 0.0, wgt)
        sub = self.h[j0:j1, i0:i1]
        self.h[j0:j1, i0:i1] = sub * (1 - wgt) + (zt - 0.06) * wgt

    def level(self, pts, zz):
        """Passagens de nível: a linha do comboio fica à altura de cada estrada que cruza (o
        aterro dela tapava as estradas e cortava-as a meio)."""
        s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(pts[:, :2], axis=0).T))])
        at = {}
        for r in self.roads:
            d, i, t = poly_dist(pts[:, 0], pts[:, 1], r["pts"][:, :2])
            for a, b in _runs(d < 1.6):
                k = a + int(np.argmin(d[a:b]))
                gap = float(r["z"][i[k]] * (1 - t[k]) + r["z"][min(i[k] + 1, len(r["z"]) - 1)] * t[k]) - zz[k]
                if abs(gap) < 7:
                    at[s[k]] = gap
        if at:
            keys = np.array(sorted(at))
            fade = 1 - smooth(10, 70, np.min(np.abs(s[:, None] - keys[None, :]), axis=1))
            zz += np.interp(s, keys, [at[k] for k in keys]) * fade
            log("passagens de nível", len(at))

    def open_roads(self):
        """Nenhuma estrada fica debaixo do chão: onde outra (ou um largo) subiu o terreno por cima
        dela, abre-se um corte, com o talude a subir ao lado."""
        for r in self.roads + [self.rail]:
            pts, zz, half = r["pts"], r["z"], r["w"] * 0.5
            i0, i1 = np.searchsorted(XS, [pts[:, 0].min() - half - 10, pts[:, 0].max() + half + 10])
            j0, j1 = np.searchsorted(XS, [pts[:, 1].min() - half - 10, pts[:, 1].max() + half + 10])
            d, idx, t = poly_dist(GX[j0:j1, i0:i1], GY[j0:j1, i0:i1], pts[:, :2])
            zt = zz[idx] * (1 - t) + zz[np.minimum(idx + 1, len(pts) - 1)] * t
            sub = self.h[j0:j1, i0:i1]
            # (Os túneis do comboio ficam: o chão passa-lhes 7 m acima.)
            cut = (d < half + 9) & (sub < zt + (7 if r is self.rail else 99))
            sub[cut] = np.minimum(sub[cut], (zt - 0.06 + 0.9 * np.maximum(d - half - 1.0, 0.0))[cut])

    def lay_roads(self):
        for name, width, kind, points in L.ROADS:
            self.lay_road(name, width, kind, points, 2 if kind in ("montanha", "trilho") else 6)
        # O comboio: perfil mais suave; entra em túnel quando a serra fica por cima.
        self.lay_road("Linha do comboio", 7, "comboio", L.RAILWAY, 14)
        self.rail = self.roads.pop()
        log("estradas assentes", len(self.roads))


# ======================================================================================
# Construtor de malhas: faces soltas com material, cor e UV em metros
# ======================================================================================
class MB:
    # As fitas assentes no chão (estradas, ruas, passeios, a pista): (linha, alturas, meia-largura).
    # A exportação para o jogo afunda o terreno por baixo delas (voltara_jogo.sink_ground).
    FITAS = []

    def __init__(self, name):
        self.name = name
        self.co = []
        self.uv = []
        self.col = []
        self.start = []
        self.size = []
        self.mat = []
        self.mats = []
        self.ground = 0.0   # a altura do chão do prédio: as janelas contam-se a partir daqui

    def mi(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def face(self, verts, mat, col=(0.8, 0.8, 0.8, 0.5), uvs=None):
        self.start.append(len(self.co))
        self.size.append(len(verts))
        self.mat.append(self.mi(mat))
        if len(col) == 3:
            col = tuple(col) + (0.5,)
        for k, v in enumerate(verts):
            self.co.append((float(v[0]), float(v[1]), float(v[2])))
            self.uv.append(uvs[k] if uvs is not None else (float(v[0]), float(v[1])))
            self.col.append(col)

    # --- primitivas -------------------------------------------------------------------
    def wall(self, a, b, z0, z1, mat, col, u0=0.0):
        """Parede vertical de a a b (x, y), do z0 ao z1, com o UV em metros (u ao longo, v em altura)."""
        ln = math.hypot(b[0] - a[0], b[1] - a[1])
        v0, v1 = z0 - self.ground, z1 - self.ground
        # Nas fachadas cabem sempre janelas inteiras (nenhuma cortada na esquina).
        cell = {"fachada": 3.0, "vidro": 1.7}.get(mat)
        if cell:
            u0, ln = 0.0, max(1, round(ln / cell)) * cell
        self.face([(a[0], a[1], z0), (b[0], b[1], z0), (b[0], b[1], z1), (a[0], a[1], z1)], mat, col,
                  [(u0, v0), (u0 + ln, v0), (u0 + ln, v1), (u0, v1)])
        return u0 + ln

    def prism(self, poly, z0, z1, side, top, col, top_col=None, bottom=False, u_offset=0.0):
        """Prisma reto sobre um polígono (sentido anti-horário visto de cima)."""
        u = u_offset
        n = len(poly)
        for i in range(n):
            u = self.wall(poly[i], poly[(i + 1) % n], z0, z1, side, col, u)
        if top:
            self.face([(p[0], p[1], z1) for p in poly], top, top_col or col)
        if bottom:
            self.face([(p[0], p[1], z0) for p in reversed(poly)], top or side, top_col or col)

    def box(self, cx, cy, z0, w, d, h, side, top, col, rot=0.0, top_col=None, u_offset=0.0):
        self.prism(rect(cx, cy, w, d, rot), z0, z0 + h, side, top, col, top_col, u_offset=u_offset)

    def cyl(self, cx, cy, z0, r, h, mat, col, seg=16, top=None, top_col=None, r1=None):
        r1 = r if r1 is None else r1
        pts0 = [(cx + r * math.cos(2 * math.pi * k / seg), cy + r * math.sin(2 * math.pi * k / seg)) for k in range(seg)]
        pts1 = [(cx + r1 * math.cos(2 * math.pi * k / seg), cy + r1 * math.sin(2 * math.pi * k / seg)) for k in range(seg)]
        circ = 2 * math.pi * r
        for k in range(seg):
            a0, b0 = pts0[k], pts0[(k + 1) % seg]
            a1, b1 = pts1[k], pts1[(k + 1) % seg]
            u0, u1 = circ * k / seg, circ * (k + 1) / seg
            self.face([(a0[0], a0[1], z0), (b0[0], b0[1], z0), (b1[0], b1[1], z0 + h), (a1[0], a1[1], z0 + h)], mat, col,
                      [(u0, z0), (u1, z0), (u1, z0 + h), (u0, z0 + h)])
        if top:
            self.face([(p[0], p[1], z0 + h) for p in pts1], top, top_col or col)

    def cone(self, cx, cy, z0, r, h, mat, col, seg=16):
        for k in range(seg):
            a = 2 * math.pi * k / seg
            b = 2 * math.pi * (k + 1) / seg
            self.face([(cx + r * math.cos(a), cy + r * math.sin(a), z0), (cx + r * math.cos(b), cy + r * math.sin(b), z0), (cx, cy, z0 + h)], mat, col)

    def dome(self, cx, cy, z0, r, mat, col, seg=16, rings=6, squash=1.0):
        for i in range(rings):
            p0 = math.pi / 2 * i / rings
            p1 = math.pi / 2 * (i + 1) / rings
            for k in range(seg):
                a = 2 * math.pi * k / seg
                b = 2 * math.pi * (k + 1) / seg
                v = [(cx + r * math.cos(p0) * math.cos(a), cy + r * math.cos(p0) * math.sin(a), z0 + r * squash * math.sin(p0)),
                     (cx + r * math.cos(p0) * math.cos(b), cy + r * math.cos(p0) * math.sin(b), z0 + r * squash * math.sin(p0)),
                     (cx + r * math.cos(p1) * math.cos(b), cy + r * math.cos(p1) * math.sin(b), z0 + r * squash * math.sin(p1)),
                     (cx + r * math.cos(p1) * math.cos(a), cy + r * math.cos(p1) * math.sin(a), z0 + r * squash * math.sin(p1))]
                if i == rings - 1:
                    v = v[:3]
                self.face(v, mat, col)

    def gable(self, cx, cy, z0, w, d, rise, roof, wall_mat, col, roof_col, rot=0.0, over=0.4):
        """Telhado de duas águas ao longo do comprimento w (empenas nas pontas)."""
        c, s = math.cos(rot), math.sin(rot)

        def P(u, v, z):
            return (cx + u * c - v * s, cy + u * s + v * c, z)
        hw, hd = w / 2 + over, d / 2 + over
        ridge = z0 + rise
        sl = math.hypot(hd, rise)
        self.face([P(-hw, -hd, z0), P(hw, -hd, z0), P(hw, 0, ridge), P(-hw, 0, ridge)], roof, roof_col, [(0, 0), (2 * hw, 0), (2 * hw, sl), (0, sl)])
        self.face([P(hw, hd, z0), P(-hw, hd, z0), P(-hw, 0, ridge), P(hw, 0, ridge)], roof, roof_col, [(0, 0), (2 * hw, 0), (2 * hw, sl), (0, sl)])
        self.face([P(-w / 2, -d / 2, z0), P(-w / 2, 0, ridge), P(-w / 2, d / 2, z0)], wall_mat, col)
        self.face([P(w / 2, d / 2, z0), P(w / 2, 0, ridge), P(w / 2, -d / 2, z0)], wall_mat, col)

    def hip(self, cx, cy, z0, w, d, rise, roof, roof_col, rot=0.0, over=0.4):
        c, s = math.cos(rot), math.sin(rot)

        def P(u, v, z):
            return (cx + u * c - v * s, cy + u * s + v * c, z)
        hw, hd = w / 2 + over, d / 2 + over
        r = max(hw - hd, 0.0)
        top = z0 + rise
        self.face([P(-hw, -hd, z0), P(hw, -hd, z0), P(r, 0, top), P(-r, 0, top)], roof, roof_col)
        self.face([P(hw, hd, z0), P(-hw, hd, z0), P(-r, 0, top), P(r, 0, top)], roof, roof_col)
        self.face([P(hw, -hd, z0), P(hw, hd, z0), P(r, 0, top)], roof, roof_col)
        self.face([P(-hw, hd, z0), P(-hw, -hd, z0), P(-r, 0, top)], roof, roof_col)

    def ribbon(self, pts, z, half_l, half_r, mat, col, uv_scale=1.0, lift=0.0):
        """Fita ao longo de uma linha (n, 2) a alturas z (n,), de -half_l a +half_r da linha."""
        _, nrm = polyline_frames(pts)
        hl = np.broadcast_to(np.asarray(half_l, float), (len(pts),))
        hr = np.broadcast_to(np.asarray(half_r, float), (len(pts),))
        if mat in ("asfalto", "betao", "passeio") and float(hl[0] + hr[0]) >= 2.0:
            MB.FITAS.append((np.asarray(pts)[:, :2] + nrm * ((hl - hr) * 0.5)[:, None], np.asarray(z, float) + lift, float(hl[0] + hr[0]) * 0.5))
        s = 0.0
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            na, nb = nrm[i], nrm[i + 1]
            ds = float(np.hypot(*(b[:2] - a[:2])))
            v = [(a[0] + na[0] * hl[i], a[1] + na[1] * hl[i], z[i] + lift), (a[0] - na[0] * hr[i], a[1] - na[1] * hr[i], z[i] + lift),
                 (b[0] - nb[0] * hr[i + 1], b[1] - nb[1] * hr[i + 1], z[i + 1] + lift), (b[0] + nb[0] * hl[i + 1], b[1] + nb[1] * hl[i + 1], z[i + 1] + lift)]
            self.face(v, mat, col, [(hl[i] * uv_scale, s), (-hr[i] * uv_scale, s), (-hr[i + 1] * uv_scale, s + ds), (hl[i + 1] * uv_scale, s + ds)])
            s += ds

    def build(self, collection=None, smooth_shade=False):
        if not self.start:
            return None
        me = bpy.data.meshes.new(self.name)
        co = np.array(self.co, np.float32).reshape(-1)
        nv = len(self.co)
        me.vertices.add(nv)
        me.vertices.foreach_set("co", co)
        me.loops.add(nv)
        me.loops.foreach_set("vertex_index", np.arange(nv, dtype=np.int32))
        me.polygons.add(len(self.start))
        me.polygons.foreach_set("loop_start", np.array(self.start, np.int32))
        me.polygons.foreach_set("loop_total", np.array(self.size, np.int32))
        me.polygons.foreach_set("material_index", np.array(self.mat, np.int32))
        if smooth_shade:
            me.polygons.foreach_set("use_smooth", np.ones(len(self.start), bool))
        me.update(calc_edges=True)
        uvl = me.uv_layers.new(name="UVMap")
        uvl.data.foreach_set("uv", np.array(self.uv, np.float32).reshape(-1))
        ca = me.color_attributes.new("col", "FLOAT_COLOR", "CORNER")
        ca.data.foreach_set("color", np.array(self.col, np.float32).reshape(-1))
        for m in self.mats:
            me.materials.append(MAT[m]())
        ob = bpy.data.objects.new(self.name, me)
        (collection or bpy.context.scene.collection).objects.link(ob)
        log("malha", self.name, len(self.start), "faces")
        return ob


def rect(cx, cy, w, d, rot=0.0):
    c, s = math.cos(rot), math.sin(rot)
    out = []
    for u, v in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)):
        out.append((cx + u * c - v * s, cy + u * s + v * c))
    return out


# ======================================================================================
# Materiais (Cycles). Quase todos leem a cor "col" da malha; as fachadas desenham as
# janelas pelo UV em metros, acesas à noite ao acaso.
# ======================================================================================
_MATS = {}


class _Nodes:
    def __init__(self, name):
        self.m = bpy.data.materials.new(name)
        self.m.use_nodes = True
        self.nt = self.m.node_tree
        self.nt.nodes.clear()
        self.out = self.nt.nodes.new("ShaderNodeOutputMaterial")

    def set(self, sock, v):
        if isinstance(v, bpy.types.NodeSocket):
            self.nt.links.new(v, sock)
        else:
            sock.default_value = v

    def math(self, op, a, b=0.0, clamp=False):
        node = self.nt.nodes.new("ShaderNodeMath")
        node.operation = op
        node.use_clamp = clamp
        self.set(node.inputs[0], a)
        self.set(node.inputs[1], b)
        return node.outputs[0]

    def mix(self, a, b, fac):
        node = self.nt.nodes.new("ShaderNodeMix")
        node.data_type = "RGBA"
        self.set(node.inputs["Factor"], fac)
        self.set(node.inputs["A"], a)
        self.set(node.inputs["B"], b)
        return node.outputs["Result"]

    def attr(self, name="col"):
        node = self.nt.nodes.new("ShaderNodeAttribute")
        node.attribute_name = name
        return node

    def uv(self):
        tc = self.nt.nodes.new("ShaderNodeUVMap")
        tc.uv_map = "UVMap"
        sep = self.nt.nodes.new("ShaderNodeSeparateXYZ")
        self.nt.links.new(tc.outputs["UV"], sep.inputs[0])
        return sep.outputs[0], sep.outputs[1]

    def bsdf(self, **kw):
        b = self.nt.nodes.new("ShaderNodeBsdfPrincipled")
        for k, v in kw.items():
            self.set(b.inputs[k], v)
        return b

    def mixs(self, a, b, fac):
        node = self.nt.nodes.new("ShaderNodeMixShader")
        self.set(node.inputs[0], fac)
        self.nt.links.new(a, node.inputs[1])
        self.nt.links.new(b, node.inputs[2])
        return node.outputs[0]

    def done(self, shader, volume=None):
        self.nt.links.new(shader, self.out.inputs["Surface"])
        if volume is not None:
            self.nt.links.new(volume, self.out.inputs["Volume"])
        return self.m


def _lit(nd, cx, cy, bid, share):
    """1 nas janelas acesas: ruído branco pela célula da janela e pelo prédio."""
    fx = nd.math("FLOOR", cx)
    fy = nd.math("FLOOR", cy)
    comb = nd.nt.nodes.new("ShaderNodeCombineXYZ")
    nd.set(comb.inputs[0], fx)
    nd.set(comb.inputs[1], fy)
    nd.set(comb.inputs[2], nd.math("MULTIPLY", bid, 91.7))
    wn = nd.nt.nodes.new("ShaderNodeTexWhiteNoise")
    wn.noise_dimensions = "3D"
    nd.nt.links.new(comb.outputs[0], wn.inputs["Vector"])
    return nd.math("GREATER_THAN", wn.outputs["Value"], 1.0 - share)


def mat_fachada():
    nd = _Nodes("fachada")
    u, v = nd.uv()
    a = nd.attr()
    cx = nd.math("DIVIDE", u, 3.0)
    cy = nd.math("DIVIDE", nd.math("SUBTRACT", v, 0.3), 3.2)
    fx = nd.math("FRACT", cx)
    fy = nd.math("FRACT", cy)
    wx = nd.math("MULTIPLY", nd.math("GREATER_THAN", fx, 0.22), nd.math("LESS_THAN", fx, 0.78))
    wy = nd.math("MULTIPLY", nd.math("GREATER_THAN", fy, 0.3), nd.math("LESS_THAN", fy, 0.84))
    win = nd.math("MULTIPLY", nd.math("MULTIPLY", wx, wy), nd.math("GREATER_THAN", v, 0.9))
    wall = nd.bsdf(**{"Base Color": a.outputs["Color"], "Roughness": 0.85})
    if NIGHT:
        lit = _lit(nd, cx, cy, a.outputs["Alpha"], 0.34)
        glass = nd.bsdf(**{"Base Color": (0.02, 0.025, 0.03, 1), "Roughness": 0.2, "Emission Color": (1.0, 0.62, 0.3, 1), "Emission Strength": nd.math("MULTIPLY", lit, 2.6)})
    else:
        glass = nd.bsdf(**{"Base Color": (0.035, 0.05, 0.07, 1), "Roughness": 0.12, "Specular IOR Level": 0.7})
    return nd.done(nd.mixs(wall.outputs[0], glass.outputs[0], win))


def mat_vidro():
    nd = _Nodes("vidro")
    u, v = nd.uv()
    a = nd.attr()
    cx = nd.math("DIVIDE", u, 1.7)
    cy = nd.math("DIVIDE", v, 3.4)
    fx = nd.math("FRACT", cx)
    fy = nd.math("FRACT", cy)
    frame = nd.math("MAXIMUM", nd.math("LESS_THAN", fx, 0.07), nd.math("LESS_THAN", fy, 0.09))
    tint = nd.mix(a.outputs["Color"], (0.08, 0.13, 0.18, 1), 0.55)
    if NIGHT:
        lit = _lit(nd, cx, cy, a.outputs["Alpha"], 0.2)
        glass = nd.bsdf(**{"Base Color": (0.02, 0.03, 0.05, 1), "Metallic": 0.5, "Roughness": 0.08, "Emission Color": (0.75, 0.85, 1.0, 1), "Emission Strength": nd.math("MULTIPLY", lit, 1.6)})
    else:
        glass = nd.bsdf(**{"Base Color": tint, "Metallic": 0.65, "Roughness": 0.06})
    fr = nd.bsdf(**{"Base Color": nd.mix(a.outputs["Color"], (0.7, 0.72, 0.74, 1), 0.5), "Metallic": 0.6, "Roughness": 0.35})
    return nd.done(nd.mixs(glass.outputs[0], fr.outputs[0], frame))


def _striped(name, period, depth, rough, metal=0.0, axis="v"):
    def make():
        nd = _Nodes(name)
        u, v = nd.uv()
        a = nd.attr()
        f = nd.math("FRACT", nd.math("DIVIDE", v if axis == "v" else u, period))
        band = nd.math("LESS_THAN", f, 0.5)
        dark = nd.mix(a.outputs["Color"], (0, 0, 0, 1), depth)
        col = nd.mix(a.outputs["Color"], dark, band)
        return nd.done(nd.bsdf(**{"Base Color": col, "Roughness": rough, "Metallic": metal}).outputs[0])
    return make


def _plain(name, rough=0.8, metal=0.0, emit=0.0, emit_day=0.0, spec=0.5):
    def make():
        nd = _Nodes(name)
        a = nd.attr()
        kw = {"Base Color": a.outputs["Color"], "Roughness": rough, "Metallic": metal, "Specular IOR Level": spec}
        e = emit if NIGHT else emit_day
        if e > 0:
            kw["Emission Color"] = a.outputs["Color"]
            kw["Emission Strength"] = e
        return nd.done(nd.bsdf(**kw).outputs[0])
    return make


def mat_agua():
    nd = _Nodes("agua")
    tc = nd.nt.nodes.new("ShaderNodeTexCoord")
    noise = nd.nt.nodes.new("ShaderNodeTexNoise")
    nd.set(noise.inputs["Scale"], 0.35)
    nd.set(noise.inputs["Detail"], 6.0)
    nd.nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    bump = nd.nt.nodes.new("ShaderNodeBump")
    nd.set(bump.inputs["Strength"], 0.18)
    nd.set(bump.inputs["Distance"], 0.4)
    nd.nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    fres = nd.nt.nodes.new("ShaderNodeFresnel")
    nd.set(fres.inputs["IOR"], 1.33)
    nd.nt.links.new(bump.outputs["Normal"], fres.inputs["Normal"])
    tr = nd.nt.nodes.new("ShaderNodeBsdfTransparent")
    nd.set(tr.inputs["Color"], (0.82, 0.95, 0.97, 1) if not NIGHT else (0.6, 0.75, 0.9, 1))
    gl = nd.nt.nodes.new("ShaderNodeBsdfGlossy")
    nd.set(gl.inputs["Roughness"], 0.04)
    nd.nt.links.new(bump.outputs["Normal"], gl.inputs["Normal"])
    surf = nd.mixs(tr.outputs[0], gl.outputs[0], nd.math("ADD", nd.math("MULTIPLY", fres.outputs[0], 0.9), 0.03))
    vol = nd.nt.nodes.new("ShaderNodeVolumeAbsorption")
    nd.set(vol.inputs["Color"], (0.22, 0.62, 0.66, 1) if not NIGHT else (0.15, 0.35, 0.55, 1))
    nd.set(vol.inputs["Density"], 0.035)
    return nd.done(surf, vol.outputs[0])


def mat_rio():
    nd = _Nodes("rio")
    tc = nd.nt.nodes.new("ShaderNodeTexCoord")
    noise = nd.nt.nodes.new("ShaderNodeTexNoise")
    nd.set(noise.inputs["Scale"], 0.6)
    nd.nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    bump = nd.nt.nodes.new("ShaderNodeBump")
    nd.set(bump.inputs["Strength"], 0.15)
    nd.nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    fres = nd.nt.nodes.new("ShaderNodeFresnel")
    nd.set(fres.inputs["IOR"], 1.33)
    tr = nd.nt.nodes.new("ShaderNodeBsdfTransparent")
    nd.set(tr.inputs["Color"], (0.45, 0.72, 0.68, 1))
    gl = nd.nt.nodes.new("ShaderNodeBsdfGlossy")
    nd.set(gl.inputs["Roughness"], 0.05)
    nd.nt.links.new(bump.outputs["Normal"], gl.inputs["Normal"])
    return nd.done(nd.mixs(tr.outputs[0], gl.outputs[0], nd.math("ADD", nd.math("MULTIPLY", fres.outputs[0], 0.9), 0.05)))


def mat_terreno():
    nd = _Nodes("terreno")
    a = nd.attr("cor")
    tc = nd.nt.nodes.new("ShaderNodeTexCoord")
    noise = nd.nt.nodes.new("ShaderNodeTexNoise")
    nd.set(noise.inputs["Scale"], 0.25)
    nd.set(noise.inputs["Detail"], 8.0)
    nd.nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    var = nd.math("ADD", nd.math("MULTIPLY", noise.outputs["Fac"], 0.35), 0.82)
    col = nd.nt.nodes.new("ShaderNodeMix")
    col.data_type = "RGBA"
    col.blend_type = "MULTIPLY"
    nd.set(col.inputs["Factor"], 1.0)
    nd.nt.links.new(a.outputs["Color"], col.inputs["A"])
    comb = nd.nt.nodes.new("ShaderNodeCombineXYZ")
    for k in range(3):
        nd.set(comb.inputs[k], var)
    nd.nt.links.new(comb.outputs[0], col.inputs["B"])
    bump = nd.nt.nodes.new("ShaderNodeBump")
    nd.set(bump.inputs["Strength"], 0.25)
    nd.nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    b = nd.bsdf(**{"Base Color": col.outputs["Result"], "Roughness": 0.92, "Specular IOR Level": 0.3})
    nd.nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    if NIGHT:
        # As fendas da anomalia e a corrupção brilham (alfa da cor).
        nd.set(b.inputs["Emission Color"], a.outputs["Color"])
        nd.set(b.inputs["Emission Strength"], nd.math("MULTIPLY", nd.math("GREATER_THAN", a.outputs["Alpha"], 0.9), 4.0))
    return nd.done(b.outputs[0])


def mat_mundo():
    """As peças do jogo: cor sRGB no vértice ("Color"), acabamento no alfa (como bake_scene.py)."""
    nd = _Nodes("mundo")
    col = nd.nt.nodes.new("ShaderNodeVertexColor")
    col.layer_name = "Color"
    g = nd.nt.nodes.new("ShaderNodeGamma")
    nd.set(g.inputs["Gamma"], 2.2)
    nd.nt.links.new(col.outputs["Color"], g.inputs["Color"])
    alpha = col.outputs["Alpha"]
    glow = nd.math("GREATER_THAN", alpha, 0.9)
    metal = nd.math("MULTIPLY", nd.math("GREATER_THAN", alpha, 0.7), nd.math("LESS_THAN", alpha, 0.8))
    rough = nd.math("SUBTRACT", 0.62, nd.math("MULTIPLY", metal, 0.3))
    b = nd.bsdf(**{"Base Color": g.outputs[0], "Roughness": rough, "Metallic": nd.math("MULTIPLY", metal, 0.75),
                   "Emission Color": g.outputs[0], "Emission Strength": nd.math("MULTIPLY", glow, 5.0 if NIGHT else 1.5)})
    return nd.done(b.outputs[0])


def mat_nuvem():
    """Nuvem macia. O nó "alfa" é a opacidade: 1 vista de longe; com o zoom baixa até ficar só a
    silhueta (é o que o jogo vai fazer na fase 2)."""
    nd = _Nodes("nuvem")
    b = nd.bsdf(**{"Base Color": (0.95, 0.96, 0.98, 1) if not NIGHT else (0.22, 0.24, 0.32, 1), "Roughness": 1.0,
                   "Subsurface Weight": 0.6, "Subsurface Radius": (3.0, 3.0, 3.5), "Subsurface Scale": 2.0, "Specular IOR Level": 0.1})
    alfa = nd.nt.nodes.new("ShaderNodeValue")
    alfa.name = "alfa"
    alfa.outputs[0].default_value = 1.0
    tr = nd.nt.nodes.new("ShaderNodeBsdfTransparent")
    return nd.done(nd.mixs(tr.outputs[0], b.outputs[0], alfa.outputs[0]))


def mat_vidro_claro():
    nd = _Nodes("vidro_claro")
    a = nd.attr()
    gl = nd.bsdf(**{"Base Color": a.outputs["Color"], "Roughness": 0.05, "Transmission Weight": 0.0, "Alpha": 0.35, "Metallic": 0.2})
    return nd.done(gl.outputs[0])


def mat_zebra():
    nd = _Nodes("zebra")
    u, v = nd.uv()
    a = nd.attr()
    band = nd.math("LESS_THAN", nd.math("FRACT", nd.math("DIVIDE", v, 2.0)), 0.5)
    col = nd.mix(a.outputs["Color"], (0.95, 0.95, 0.93, 1), band)
    return nd.done(nd.bsdf(**{"Base Color": col, "Roughness": 0.6}).outputs[0])


def mat_fumo():
    nd = _Nodes("fumo")
    b = nd.bsdf(**{"Base Color": (0.92, 0.92, 0.9, 1) if not NIGHT else (0.35, 0.36, 0.42, 1), "Roughness": 1.0,
                   "Subsurface Weight": 0.5, "Subsurface Radius": (2.0, 2.0, 2.0), "Subsurface Scale": 1.5, "Specular IOR Level": 0.1})
    return nd.done(b.outputs[0])


MAT_MAKERS = {
    "fumo": mat_fumo,
    "zebra": mat_zebra,
    "fachada": mat_fachada, "vidro": mat_vidro, "agua": mat_agua, "rio": mat_rio, "terreno": mat_terreno,
    "mundo": mat_mundo, "nuvem": mat_nuvem, "vidro_claro": mat_vidro_claro,
    "telha": _striped("telha", 0.38, 0.28, 0.75),
    "chapa": _striped("chapa", 0.45, 0.22, 0.45, 0.55, axis="u"),
    "cobertura": _plain("cobertura", 0.92),
    "parede": _plain("parede", 0.88),
    "betao": _plain("betao", 0.9),
    "asfalto": _plain("asfalto", 0.85, spec=0.35),
    "passeio": _plain("passeio", 0.9),
    "marca": _plain("marca", 0.6),
    "relva": _plain("relva", 0.95, spec=0.25),
    "metal": _plain("metal", 0.35, 0.8),
    "pintura": _plain("pintura", 0.4, 0.0, spec=0.6),
    "madeira": _plain("madeira", 0.8),
    "tecido": _plain("tecido", 0.9),
    "luz": _plain("luz", 0.5, emit=9.0, emit_day=0.0),
    "neon": _plain("neon", 0.4, emit=12.0, emit_day=0.6),
    "brilho": _plain("brilho", 0.4, emit=6.0, emit_day=2.5),
    "rocha": _plain("rocha", 0.95, spec=0.3),
    "folha": _plain("folha", 0.85, spec=0.3),
}


class _MatTable(dict):
    def __getitem__(self, k):
        if k not in _MATS:
            _MATS[k] = MAT_MAKERS[k]()
        return lambda: _MATS[k]


MAT = _MatTable()


def mesh_from_grid(name, xs, ys, z, colors, mat, emit_mask=None):
    """Grelha (ny, nx) de alturas z com cor por vértice ("cor"), mais o rodapé da maquete."""
    ny, nx = z.shape
    X, Y = np.meshgrid(xs, ys)
    co = np.stack([X, Y, z], -1).reshape(-1, 3)
    faces = []
    idx = np.arange(nx * ny).reshape(ny, nx)
    a = idx[:-1, :-1].reshape(-1)
    b = idx[:-1, 1:].reshape(-1)
    c = idx[1:, 1:].reshape(-1)
    d = idx[1:, :-1].reshape(-1)
    quads = np.stack([a, b, c, d], 1)
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(co))
    me.vertices.foreach_set("co", co.astype(np.float32).reshape(-1))
    me.loops.add(quads.size)
    me.loops.foreach_set("vertex_index", quads.astype(np.int32).reshape(-1))
    me.polygons.add(len(quads))
    me.polygons.foreach_set("loop_start", (np.arange(len(quads)) * 4).astype(np.int32))
    me.polygons.foreach_set("loop_total", np.full(len(quads), 4, np.int32))
    me.polygons.foreach_set("use_smooth", np.ones(len(quads), bool))
    me.update(calc_edges=True)
    ca = me.color_attributes.new("cor", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", colors.reshape(-1, 4).astype(np.float32).reshape(-1))
    me.materials.append(MAT[mat]())
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    del faces
    return ob


# ======================================================================================
# Cores do chão
# ======================================================================================
# A rocha e o prado alpino das serras, também para as do mundo de fora (voltara_mundo.py):
# ocre quente e verde seco (eram dois cinzentos, e as serras enchem um terço do ecrã).
ROCHA = "8b7b64"
PRADO = "7d9148"


def ground_colors(T):
    x, y, h = GX, GY, T.h
    dco = T.dco
    n = fbm(x / 40.0, y / 40.0, 21, 4)
    n2 = fbm(x / 9.0, y / 9.0, 22, 3)
    # Declive
    gy_, gx_ = np.gradient(h, CELL)
    slope = np.degrees(np.arctan(np.hypot(gx_, gy_)))

    def C(hexs):
        return np.array(hexc(hexs)[:3])
    col = np.zeros(h.shape + (3,))
    grass = C("6f8f3a") * (0.85 + 0.3 * n)[..., None]
    col[:] = grass
    # Erva mais seca a sul e no cabo; mais escura na floresta a oeste.
    dry = smooth(0.2, 0.8, np.exp(-(((x + 478) / 90.0) ** 2 + ((y + 372) / 80.0) ** 2)))
    col = col * (1 - dry[..., None]) + C("a39a55") * dry[..., None]
    forest = forest_mask(x, y)
    col = col * (1 - forest[..., None]) + (C("3d5a26") * (0.85 + 0.3 * n2)[..., None]) * forest[..., None]
    # Campos: retalhos de cores.
    fields = fields_mask(x, y)
    fx = np.floor((x * 0.87 + y * 0.5) / 46.0)
    fy = np.floor((-x * 0.5 + y * 0.87) / 30.0)
    pick = _hash(fx, fy, 5)
    pal = np.array([C("c9b45a"), C("8fae4a"), C("6e8f35"), C("a87e4f"), C("d6c27a"), C("7ea24c")])
    fcol = pal[np.minimum((pick * len(pal)).astype(int), len(pal) - 1)]
    rows = (np.sin((x * 0.87 + y * 0.5) * 1.3) > 0.6)[..., None] * 0.12
    fcol = fcol * (1 - rows)
    col = col * (1 - fields[..., None]) + fcol * fields[..., None]
    # Cidade: chão urbano por baixo dos quarteirões.
    for name, style, x0, y0, x1, y1, _, _ in L.DISTRICTS:
        w = smooth(x0 - 8, x0, x) * (1 - smooth(x1, x1 + 8, x)) * smooth(y0 - 8, y0, y) * (1 - smooth(y1, y1 + 8, y))
        # Entre os prédios: jardim na cidade, calçada clara no Bairro Alto e terra nas zonas de
        # trabalho (era tudo cinzento).
        tone = C({"bairro": "d8c49c", "docas": "c2a878", "industria": "b9a47a", "forja": "a58a6c"}.get(style, "86a850"))
        if style in ("moradias", "campus", "estufa"):
            tone = C("7a9442")
        col = col * (1 - w[..., None]) + tone * w[..., None]
    # Praia e areia
    beach = smooth(-3, 2, dco) * (1 - smooth(20, 34, dco)) * smooth(-290, -262, x) * (1 - smooth(230, 250, x))
    cove = smooth(-3, 2, dco) * (1 - smooth(10, 20, dco)) * np.exp(-(((x + 368) / 40.0) ** 2 + ((y + 285) / 25.0) ** 2)) * 1.6
    sand = np.clip(beach + cove, 0, 1)
    col = col * (1 - sand[..., None]) + C("e3cf98")[None, None] * sand[..., None]
    # Fundo do mar: areia clara junto à costa, mais escura e com algas no fundo.
    seab = smooth(0.5, -1.0, h)
    deep = smooth(-3, -22, h)
    sea_col = C("d8c690") * (1 - deep[..., None]) + C("6f8a6e") * deep[..., None]
    weed = (n2 > 0.62)[..., None] * deep[..., None] * 0.35
    sea_col = sea_col * (1 - weed) + C("2f5a3a") * weed
    col = col * (1 - seab[..., None]) + sea_col * seab[..., None]
    # Rocha nas encostas, neve no alto.
    rock = smooth(28, 42, slope) * (h > 3)
    col = col * (1 - rock[..., None]) + (C(ROCHA) * (0.85 + 0.3 * n2)[..., None]) * rock[..., None]
    alpine = smooth(60, 110, h) * (1 - rock)
    col = col * (1 - alpine[..., None]) + (C(PRADO) * (0.85 + 0.3 * n)[..., None]) * alpine[..., None]
    snow = smooth(L.SNOW_LINE - 12, L.SNOW_LINE + 10, h + 25 * (n - 0.5)) * (1 - smooth(38, 52, slope))
    col = col * (1 - snow[..., None]) + C("f2f5fa") * snow[..., None]
    # Leito do rio
    if T.river is not None:
        bed = (T.river_d < T.river_half + 1.5).astype(float)
        col = col * (1 - bed[..., None]) + C("8a7a5a") * bed[..., None]
    # A mina: socalcos de terra ocre.
    m = L.MINE
    mine = (np.hypot(x - m["x"], y - m["y"]) < m["r"] * 1.05).astype(float)
    col = col * (1 - mine[..., None]) + (C("b08a5c") * (0.8 + 0.3 * n2)[..., None]) * mine[..., None]
    # A anomalia: chão escuro arroxeado, com fendas que brilham.
    a = L.ANOMALY
    ra = np.hypot(x - a["x"], y - a["y"]) / a["r"]
    floor = smooth(0.95, 0.7, ra)
    col = col * (1 - floor[..., None]) + (C("4a4560") * (0.8 + 0.4 * n2)[..., None]) * floor[..., None]
    crack = (np.abs(fbm(x / 26.0, y / 26.0, 77, 3) - 0.5) < 0.018) & (ra < 0.85)
    glow = np.zeros(h.shape)
    glow[crack] = 1.0
    col[crack] = C("7ff0ff")
    alpha = np.where(glow > 0, 1.0, 0.5)
    lin = np.clip(col, 0, 1)
    return np.concatenate([lin, alpha[..., None]], -1)


def forest_mask(x, y):
    n = fbm(x / 70.0, y / 70.0, 31, 3)
    core = smooth(-250, -320, x) * smooth(30, 90, y) * (1 - smooth(360, 420, y))
    # Matas soltas nas encostas a norte e nas colinas de leste.
    slopes = smooth(300, 360, y) * (1 - smooth(420, 470, y)) * smooth(0.45, 0.6, n)
    east = np.exp(-(((x - 560) / 90.0) ** 2 + ((y - 210) / 90.0) ** 2)) * smooth(0.4, 0.55, n)
    return np.clip(core * smooth(0.25, 0.4, n) + slopes + east, 0, 1)


def fields_mask(x, y):
    sp = L.SPACEPORT
    port = smooth(sp["r"] + 30, sp["r"], np.hypot(x - sp["x"], y - sp["y"]))
    return smooth(-330, -380, x) * smooth(-260, -230, y) * (1 - smooth(40, 80, y)) * (1 - port)


# ======================================================================================
# Cena: terreno, água, rio
# ======================================================================================
def build_ground(T):
    cols = ground_colors(T)
    ob = mesh_from_grid("terreno", XS, XS, T.h.astype(np.float32), cols, "terreno")
    # O rodapé da maquete: o corte da terra nos quatro lados.
    mb = MB("corte")
    edges = [
        (XS, np.full(N, -L.HALF), T.h[0, :]),
        (np.full(N, L.HALF), XS, T.h[:, -1]),
        (XS[::-1], np.full(N, L.HALF), T.h[-1, ::-1]),
        (np.full(N, -L.HALF), XS[::-1], T.h[::-1, 0]),
    ]
    base = -75.0
    strata = [(-75, hexc("5b4636")), (-48, hexc("7a5a40")), (-28, hexc("8d6b4a")), (-12, hexc("6d5240")), (-3, hexc("5e4a37"))]
    for xs_, ys_, zs in edges:
        for i in range(len(xs_) - 1):
            top0, top1 = float(zs[i]), float(zs[i + 1])
            for k in range(len(strata)):
                z0 = strata[k][0]
                z1 = strata[k + 1][0] if k + 1 < len(strata) else 1e9
                a0, a1 = max(z0, base), min(z1, top0)
                b0, b1 = max(z0, base), min(z1, top1)
                if a1 <= a0 and b1 <= b0:
                    continue
                mb.face([(xs_[i], ys_[i], a0), (xs_[i + 1], ys_[i + 1], b0), (xs_[i + 1], ys_[i + 1], max(b1, b0)), (xs_[i], ys_[i], max(a1, a0))],
                        "parede", strata[k][1])
    mb.face([(-L.HALF, -L.HALF, base), (-L.HALF, L.HALF, base), (L.HALF, L.HALF, base), (L.HALF, -L.HALF, base)], "parede", hexc("3a2e24"))
    mb.build()
    return ob


def build_water(T):
    # O mar: um bloco de água do fundo à superfície, cortado nos lados da maquete.
    e = 0.06
    y_top = float(max(p[1] for p in L.COAST)) + 30
    x0, x1, y0 = -L.HALF + e, L.HALF - e, -L.HALF + e
    mb = MB("mar")
    z0, z1 = -74.0, 0.0
    poly = [(x0, y0), (x1, y0), (x1, y_top), (x0, y_top)]
    mb.prism(poly, z0, z1, "agua", "agua", (1, 1, 1, 1), bottom=True)
    mb.build()
    # O rio: fita à altura da água.
    r = T.river
    mbr = MB("rio")
    pts = r[:, :2]
    mbr.ribbon(pts, r[:, 3], r[:, 2] * 0.5 + 0.8, r[:, 2] * 0.5 + 0.8, "rio", (1, 1, 1, 1))
    mbr.build()


# ======================================================================================
# Câmaras, luz e render
# ======================================================================================
def look(cam, eye, target, lens=None):
    cam.location = eye
    d = Vector(target) - Vector(eye)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    if lens:
        cam.data.lens = lens


VIEWS = {
    # nome: (olho, alvo, lente, foco em metros ou None, ortogonal)
    "geral": ((0, -1180, 980), (0, 40, 0), 34, None, False),
    "planta": ((0, 0, 1500), (0, 0, 0), None, None, True),
    "baixa": ((-40, -330, 230), (90, 60, 20), 40, 420, False),
    "praia": ((-150, -560, 150), (0, -260, -10), 38, 360, False),
    "anomalia": ((60, 150, 260), (170, 455, 100), 35, 330, False),
    "leste": ((250, -330, 220), (470, 20, 5), 38, 420, False),
    "oeste": ((-300, -260, 230), (-450, 120, 20), 36, 420, False),
    "nexus": ((300, 120, 190), (470, 330, 10), 40, 300, False),
    "espacial": ((-380, -420, 150), (-505, -245, 30), 38, 240, False),
    "sol": ((160, 30, 170), (275, 200, 80), 38, 220, False),
    "circuito": ((-160, 80, 170), (-70, 280, 60), 38, 230, False),
}


# As vistas de zona (para os cenários do Codex): (ficheiro, alvo, raio). O alvo é um lugar, uma
# arena ou (x, y, z).
ZONES = [
    ("casa-do-bit", "Casa do BIT", 32), ("universidade", "Universidade de Voltara", 55), ("avenida", "Avenida", 60),
    ("esquadra", "Esquadra", 36), ("circuito-aurora", "Circuito Aurora", 115), ("boxes-e-enfermaria", (-70, 247, None), 62),
    ("estadio", "Estádio de Voltara", 95), ("torre-do-sol", "Torre do Sol", 125), ("coroa-solar", "Coroa Solar", 48),
    ("estacao-central", "Estação Central", 62), ("porto", "Porto", 115), ("docas", "Docas", 70), ("farol", "Farol", 52),
    ("baia-do-farol", "Baía do Farol", 52), ("porto-espacial", "Porto Espacial", 115), ("posto-eclipse", "Posto Eclipse", 48),
    ("mercado", "Mercado", 62), ("observatorio", "Observatório", 75), ("central-eletrica", "Central Elétrica", 85),
    ("bairro-alto", "Bairro Alto", 72), ("ferro-velho", "Ferro-Velho (MATA-MATA)", 72), ("estufa", "Estufa", 60),
    ("forja", "Forja", 62), ("mina-profunda", "Mina Profunda", 85), ("oficina-do-relogio", "Oficina do Relógio", 46),
    ("torre-da-tempestade", "Torre da Tempestade", 60), ("cidade-alta", "Cidade Alta", 60), ("arena-aurora", "Arena Aurora", 72),
    ("laboratorio-de-cristal", "Laboratório de Cristal", 52), ("recife-dos-ganchos", "Recife dos Ganchos", 52),
    ("anomalia", "Anomalia", 160), ("estufa-suspensa", "Estufa Suspensa", 48), ("ilha-jardim", "Ilha Jardim", 42),
    ("ilhas", "Ilhas (Castle Siege)", 70), ("submarina", "Submarina (Castle Siege)", 60), ("cidadela", "Cidadela (Castle Siege)", 62),
    ("posto-tatico", "Posto Tático (Castle Siege)", 55), ("nexus", "NEXUS (Castle Siege)", 85), ("treino", "Treino (Castle Siege)", 45),
    ("floresta", "Floresta (Castle Siege)", 80), ("posto-terrestre", "Posto Terrestre", 52), ("praia", "Praia de Voltara", 120),
]
MINIATURES = ["baixa", "praia", "anomalia", "leste", "oeste", "nexus", "espacial", "sol", "circuito"]
_T = None


def zone_view(target, r):
    if isinstance(target, tuple):
        x, y, z = target
    else:
        arena = next((a for a in L.ARENAS if a["nome"] == target), None)
        if arena is not None:
            x, y = arena["x"], arena["y"]
            z = arena_z(_T, arena)
        else:
            x, y = L.place(target)
            z = None
    if z is None:
        z = float(_T.H(x, y))
    under = z < -1
    if under:
        return (x - 0.15 * r, y - 0.75 * r, 1.25 * r), (x, y, z), 35
    if target == "Mina Profunda":
        # A cava é funda: vê-se de cima para se ver o fundo, onde fica a arena.
        return (x - 0.1 * r, y - 0.55 * r, z + 1.45 * r), (x, y, z), 35
    ex_, ey_ = x - 0.42 * r, y - 1.2 * r
    ez = max(z + 0.85 * r, float(_T.H(ex_, ey_)) + 0.6 * r)
    return (ex_, ey_, ez), (x, y, z + 0.08 * r), 35


def setup_camera(view, zone=None):
    if zone is not None:
        eye, target, lens = zone_view(*zone)
        focus, ortho = None, False
    else:
        eye, target, lens, focus, ortho = VIEWS[view]
    cam = bpy.data.objects.get("camara") or bpy.data.objects.new("camara", bpy.data.cameras.new("camara"))
    if cam.name not in bpy.context.scene.collection.objects:
        bpy.context.scene.collection.objects.link(cam)
    cam.data.clip_start = 1.0
    cam.data.clip_end = 6000
    if ortho:
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = 2 * L.HALF + 20
        cam.location = eye
        cam.rotation_euler = (0, 0, 0)
    else:
        cam.data.type = "PERSP"
        look(cam, eye, target, lens)
    cam.data.dof.use_dof = focus is not None
    if focus:
        cam.data.dof.focus_distance = focus
        cam.data.dof.aperture_fstop = opt("--fstop", 0.6)
    bpy.context.scene.camera = cam
    return cam


def setup_light():
    sc = bpy.context.scene
    w = bpy.data.worlds.new("ceu")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    sun = bpy.data.objects.new("sol", bpy.data.lights.new("sol", "SUN"))
    sc.collection.objects.link(sun)
    if not NIGHT:
        sky = nt.nodes.new("ShaderNodeTexSky")
        sky.sky_type = "MULTIPLE_SCATTERING"
        sky.sun_disc = False
        sky.sun_elevation = math.radians(42)
        sky.sun_rotation = math.radians(150)
        nt.links.new(sky.outputs[0], bg.inputs[0])
        bg.inputs[1].default_value = 0.35
        sun.data.energy = 4.2
        sun.data.angle = math.radians(1.5)
        sun.data.color = (1.0, 0.96, 0.9)
        sun.rotation_euler = (math.radians(48), 0, math.radians(-30))
    else:
        bg.inputs[0].default_value = (0.02, 0.028, 0.06, 1)
        bg.inputs[1].default_value = 1.0
        sun.data.energy = 0.6
        sun.data.angle = math.radians(0.6)
        sun.data.color = (0.65, 0.75, 1.0)
        sun.rotation_euler = (math.radians(40), 0, math.radians(25))


def setup_render(px, samples):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.02
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 6
    sc.cycles.diffuse_bounces = 2
    sc.cycles.glossy_bounces = 2
    sc.cycles.transmission_bounces = 4
    sc.cycles.transparent_max_bounces = 128
    sc.cycles.volume_bounces = 0
    sc.cycles.caustics_reflective = False
    sc.cycles.caustics_refractive = False
    sc.render.use_persistent_data = True
    sc.render.resolution_x = px
    sc.render.resolution_y = int(px * 9 / 16)
    sc.render.image_settings.file_format = "PNG"
    sc.view_settings.view_transform = "AgX"
    try:
        sc.view_settings.look = "AgX - Medium High Contrast"
    except TypeError:
        pass
    sc.view_settings.exposure = 0.0 if not NIGHT else 0.3


# ======================================================================================
# Coisas a espalhar no fim (árvores, carros, candeeiros): (x, y, z, rot, escala, tipo)
# ======================================================================================
SCATTER = {"arvore": [], "pinheiro": [], "arbusto": [], "carro": [], "candeeiro": [], "palmeira": []}
CAR_COLORS = ["e04b3a", "f2c14e", "3a7bd5", "f4f4f2", "2b2d31", "5fb36b", "e88a2e", "8e5bd6", "c8ccd2", "1f4e8c"]


def urban(x, y, margin=30):
    for _, _, x0, y0, x1, y1, _, _ in L.DISTRICTS:
        if x0 - margin < x < x1 + margin and y0 - margin < y < y1 + margin:
            return True
    return False


class Exclusions:
    """Onde não se pode construir: estradas, rio, comboio, praças, arenas e marcos."""

    def __init__(self, T):
        self.T = T
        self.circles = []
        self.rects = []    # as arenas no chão: (x, y, meia-largura, meio-fundo, rotação)
        self.lines = []
        for r in T.roads:
            self.lines.append((r["pts"][:, :2], r["w"] * 0.5 + (3.5 if r["tipo"] != "trilho" else 1.5)))
        self.lines.append((T.rail["pts"][:, :2], 6.0))
        self.lines.append((T.river[:, :2], float(T.river[:, 2].max()) * 0.5 + 8))

    def add(self, x, y, r):
        self.circles.append((x, y, r))

    def free(self, px, py, rad):
        """Máscara dos pontos livres (arrays px, py com meia-largura rad)."""
        ok = np.ones(np.shape(px), bool)
        for x, y, r in self.circles:
            ok &= np.hypot(px - x, py - y) > r + rad
        for x, y, hw, hd, rot in self.rects:
            u, v = turned(px, py, x, y, rot)
            ok &= (np.abs(u) > hw + rad + 2) | (np.abs(v) > hd + rad + 2)
        for line, w in self.lines:
            x0, x1 = line[:, 0].min() - w - rad - 5, line[:, 0].max() + w + rad + 5
            y0, y1 = line[:, 1].min() - w - rad - 5, line[:, 1].max() + w + rad + 5
            near = (px > x0) & (px < x1) & (py > y0) & (py < y1) & ok
            if near.any():
                d, _, _ = poly_dist(px[near], py[near], line)
                sub = ok[near]
                sub &= d > w + rad
                ok[near] = sub
        return ok


# ======================================================================================
# Estradas, pontes e o comboio
# ======================================================================================
ASF = hexc("4c4d51")
PASSEIO = hexc("d3bf97")
MARCA = hexc("f2f0e6")
AMARELO = hexc("f2c230")


def occupied(T, names):
    """O que está pousado no mapa, visto de cima: uma grelha de metro a metro (as faces viradas
    para cima, a mais de 0,9 m do chão, dos objetos com estes nomes)."""
    n = int(2 * L.HALF)
    busy = np.zeros((n, n), bool)
    for o in bpy.data.objects:
        if o.type != "MESH" or o.name.split(".")[0] not in names:
            continue
        me = o.data
        count = len(me.polygons)
        c, nn, area = np.zeros(count * 3, np.float32), np.zeros(count * 3, np.float32), np.zeros(count, np.float32)
        me.polygons.foreach_get("center", c)
        me.polygons.foreach_get("normal", nn)
        me.polygons.foreach_get("area", area)
        c, nn = c.reshape(-1, 3), nn.reshape(-1, 3)
        for i in np.where((area > 0.6) & (nn[:, 2] > 0.3) & (c[:, 2] > T.H(c[:, 0], c[:, 1]) + 0.9))[0]:
            poly = [me.vertices[v].co for v in me.polygons[int(i)].vertices]
            px_, py_ = [v.x + L.HALF for v in poly], [v.y + L.HALF for v in poly]
            x0, x1 = max(0, int(min(px_))), min(n, int(max(px_)) + 1)
            y0, y1 = max(0, int(min(py_))), min(n, int(max(py_)) + 1)
            if x1 <= x0 or y1 <= y0:
                continue
            gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
            busy[y0:y1, x0:x1] |= inside_poly(gx, gy, list(zip(px_, py_)))
    return busy


def busy_at(T, x, y):
    if T.busy is None:
        return np.zeros(np.shape(x), bool)
    n = T.busy.shape[0]
    return T.busy[np.clip((np.asarray(y) + L.HALF).astype(int), 0, n - 1), np.clip((np.asarray(x) + L.HALF).astype(int), 0, n - 1)]


def street_net(T, ex):
    """A rede das ruas dos bairros, de cruzamento em cruzamento. Cada bairro fecha-se com uma rua à
    volta; um troço sai quando passaria debaixo de um marco ou de uma arena, na água, ou ao lado
    de uma estrada (ou rua de outro bairro) que já lá vai. Uma ponta que não chega a lado nenhum
    segue até à estrada em frente (até 38 m); se não a houver, a rua acaba no cruzamento anterior.
    Escreve T.net [(bairro, estilo, linha, meia-largura)], T.links [(linha, meia-largura)] e
    T.legs (os troços, para as riscas)."""
    def pack(lines):
        """[(linha, meia-largura)] em segmentos: (A, B, meia-largura)."""
        lines = [(np.asarray(q, float), h) for q, h in lines]
        if not lines:
            return np.zeros((0, 2)), np.zeros((0, 2)), np.zeros(0)
        return (np.vstack([q[:-1] for q, _ in lines]), np.vstack([q[1:] for q, _ in lines]),
                np.concatenate([np.full(len(q) - 1, h) for q, h in lines]))

    def gaps(q, segs):
        """Distância de cada ponto a cada segmento."""
        A, B, _ = segs
        d = B - A
        t = np.clip(((q[:, None] - A) * d).sum(2) / np.maximum((d * d).sum(1), 1e-9), 0, 1)
        return np.linalg.norm(q[:, None] - (A + d * t[..., None]), axis=2)

    roads = pack([(r["pts"][:, :2], r["w"] * 0.5) for r in T.roads if r["tipo"] != "trilho"])
    beside = pack([(r["pts"][:, :2], r["w"] * 0.5) for r in T.roads if r["tipo"] != "trilho"] + [(T.rail["pts"][:, :2], 3.5)])

    def clear(a, b, half, start, stop):
        """O caminho de a a b está livre (nos três fios da rua): sem marcos, arenas nem água."""
        n = np.linalg.norm(b - a)
        d = (b - a) / n
        side = np.array([-d[1], d[0]])
        t = np.linspace(start, max(start + 0.5, n - stop), max(3, int(n / 2)))
        for off in (-half + 0.6, 0.0, half - 0.6):
            q = a + d * t[:, None] + side * off
            rd, ri, _ = poly_dist(q[:, 0], q[:, 1], T.river[:, :2])
            if busy_at(T, q[:, 0], q[:, 1]).any() or (rd < T.river[ri, 2] * 0.5 + 3).any() or (T.H(q[:, 0], q[:, 1]) < 0.9).any():
                return False
            for ax, ay, hw, hd, rot in ex.rects:
                u, v = turned(q[:, 0], q[:, 1], ax, ay, rot)
                if ((np.abs(u) < hw + 1) & (np.abs(v) < hd + 1)).any():
                    return False
        return True

    # Os troços possíveis de cada bairro.
    grids = []
    for k, (name, style, x0, y0, x1, y1, B, S) in enumerate(L.DISTRICTS):
        half = S / 2
        xs = [float(v) - half for v in np.arange(x0, x1 + 1e-6, B + S)]
        ys = [float(v) - half for v in np.arange(y0, y1 + 1e-6, B + S)]
        own = (len(xs), len(ys))
        if x1 - xs[-1] - half >= 8 and x1 + S < L.HALF - 2:
            xs.append(x1 + half)
        if y1 - ys[-1] - half >= 8 and y1 + S < L.HALF - 2:
            ys.append(y1 + half)
        wanted = [(("v", i, j), (xs[i], ys[j]), (xs[i], ys[j + 1]), i >= own[0]) for i in range(len(xs)) for j in range(len(ys) - 1)]
        wanted += [(("h", i, j), (xs[i], ys[j]), (xs[i + 1], ys[j]), j >= own[1]) for j in range(len(ys)) for i in range(len(xs) - 1)]
        maybe = {}
        for key, a, b, closing in wanted:
            a, b = np.array(a), np.array(b)
            mid = a + (b - a) * np.linspace(0.1, 0.9, 15)[:, None]
            if ((gaps(mid, beside) - beside[2]).min(1) < half + 3).mean() > 0.7 or not clear(a, b, half, half + 1, half + 1):
                continue
            if closing and any(((mid[:, 0] > X0 - SS) & (mid[:, 0] < X1) & (mid[:, 1] > Y0 - SS) & (mid[:, 1] < Y1)).mean() > 0.3
                               for m, (_, _, X0, Y0, X1, Y1, _, SS) in enumerate(L.DISTRICTS) if m != k):
                continue
            maybe[key] = (a, b, mid)
        grids.append({"nome": name, "estilo": style, "half": half, "xs": xs, "ys": ys, "maybe": maybe, "legs": None, "cut": {}, "links": []})

    def ends(key):
        o, i, j = key
        return ((i, j), (i, j + 1) if o == "v" else (i + 1, j))

    def settle(g):
        """As ruas de um bairro, com as dos outros como estão: sem ruas a par, com as ligações para
        fora e sem pontas soltas."""
        half, xs, ys = g["half"], g["xs"], g["ys"]
        rest = [(np.array(leg[:2]), o["half"], key[0]) for o in grids if o is not g for key, leg in (o["maybe"] if o["legs"] is None else o["legs"]).items()]
        kept = {o: pack([(q, h) for q, h, way in rest if way == o]) for o in ("v", "h")}
        if any(o["legs"] is None for o in grids if o is not g):
            # Na primeira volta, só contam a par as ruas dos bairros já assentes.
            fixed = [(np.array(leg[:2]), o["half"], key[0]) for o in grids if o is not g and o["legs"] is not None for key, leg in o["legs"].items()]
            kept = {o: pack([(q, h) for q, h, way in fixed if way == o]) for o in ("v", "h")}
        out = tuple(np.concatenate([a, b]) for a, b in zip(roads, pack([(q, h) for q, h, _ in rest])))
        legs = {}
        for key, (a, b, mid) in g["maybe"].items():
            twin = kept[key[0]]
            if len(twin[2]) and ((gaps(mid, twin) - twin[2]).min(1) < half - 1).mean() > 0.7:
                continue
            legs[key] = [a, b]

        def held(node):
            p = np.array([[xs[node[0]], ys[node[1]]]])
            return (gaps(p, out) - out[2]).min() < half + 1

        def first_hit(p, d, far):
            run = p + d * np.arange(0.0, far, 0.5)[:, None]
            near = (gaps(run, out) < 1.0).any(1)
            return run[int(np.argmax(near))] if near.any() else None

        links = {}
        for key, (a, b) in legs.items():
            for node, p, q in ((ends(key)[0], a, b), (ends(key)[1], b, a)):
                rim = node[0] in (0, len(xs) - 1) if key[0] == "h" else node[1] in (0, len(ys) - 1)
                if rim and not held(node):
                    hit = first_hit(p, (p - q) / np.linalg.norm(p - q), 39.0)
                    if hit is not None and clear(p, hit, half, half + 1, 0.0):
                        links[(key, node)] = np.array([p, hit])
        cut = {}
        while True:
            count = {}
            for key in legs:
                for node in ends(key):
                    if (key, node) not in cut:
                        count.setdefault(node, []).append(key)
            tied = {node for key, node in links if key in legs}
            loose = [(node, keys[0]) for node, keys in count.items() if len(keys) == 1 and node not in tied and not held(node)]
            if not loose:
                break
            for node, key in loose:
                if key not in legs:
                    continue
                a, b = legs[key]
                first = ends(key)[0] == node
                p, q = (a, b) if first else (b, a)
                far = float(np.linalg.norm(q - p))
                hit = first_hit(p, (q - p) / far, far)
                if hit is not None and np.linalg.norm(hit - q) > half * 2 + 4:
                    legs[key][0 if first else 1] = hit
                    cut[(key, node)] = True
                else:
                    del legs[key]
        g["legs"], g["cut"], g["links"] = legs, cut, [line for (key, _), line in links.items() if key in legs]

    def state():
        return [(sorted((k, tuple(np.round(np.concatenate(v), 1))) for k, v in g["legs"].items()), sorted(tuple(np.round(q.ravel(), 1)) for q in g["links"])) for g in grids]

    # Cada bairro depende dos vizinhos: repete-se até nada mudar.
    last = None
    for sweep in range(8):
        for g in grids:
            settle(g)
        now = state()
        if now == last:
            break
        last = now

    T.net, T.links, T.legs = [], [], []
    for g in grids:
        half, xs, ys, legs, cut = g["half"], g["xs"], g["ys"], g["legs"], g["cut"]
        T.links += [(line, half) for line in g["links"]]
        # Os troços seguidos numa só fita, com meia rua a mais nos cruzamentos (os cantos cheios).
        for o, rows, cols in (("v", len(xs), len(ys) - 1), ("h", len(ys), len(xs) - 1)):
            for r in range(rows):
                run = None
                for c in range(cols + 1):
                    key = (o, r, c) if o == "v" else (o, c, r)
                    leg = legs.get(key) if c < cols else None
                    if leg is not None:
                        T.legs.append((np.array(leg), half, g["estilo"]))
                        head, tail = [(key, node) in cut for node in ends(key)]
                        if run is None:
                            run = [leg[0], leg[1], head, tail]
                        else:
                            run[1], run[3] = leg[1], tail
                        if not tail:
                            continue
                    if run is not None:
                        a, b, ca, cb = run
                        d = (b - a) / np.linalg.norm(b - a)
                        T.net.append((g["nome"], g["estilo"], np.array([a - d * (0 if ca else half), b + d * (0 if cb else half)]), half))
                        run = None
    # (Lotes, muros e árvores já não caem em cima delas.)
    for line, half in streets_of(T):
        ex.lines.append((line, half + 0.2))
    log("ruas", len(T.net), "ligações", len(T.links), "troços", len(T.legs), "voltas", sweep + 1)


def covered(T, names=("marcos", "arenas_proc", "porto_espacial", "cidade")):
    """Os pontos das estradas e das ruas tapados por um edifício ou uma arena: {estrada: [(x, y)]}."""
    T.busy = occupied(T, names)
    out = {}
    lines = [(r["nome"], r["pts"][:, :2], r["w"] * 0.5) for r in T.roads] + [("rua " + n, resample(line, 2.5), half) for n, _, line, half in T.net] \
        + [("ligação", resample(line, 2.5), half) for line, half in T.links]
    for name, pts, half in lines:
        _, nrm = polyline_frames(pts)
        for off in (-half + 1.4, 0.0, half - 1.4):
            q = pts + nrm * off
            hit = busy_at(T, q[:, 0], q[:, 1])
            for ax, ay, hw, hd, rot in T.ex.rects:
                u, v = turned(q[:, 0], q[:, 1], ax, ay, rot)
                hit |= (np.abs(u) < hw) & (np.abs(v) < hd)
            for i in np.where(hit)[0]:
                out.setdefault(name, []).append((round(float(q[i, 0])), round(float(q[i, 1]))))
    log("ESTRADAS TAPADAS", sum(len(v) for v in out.values()), "pontos")
    return out


def streets_of(T):
    return [(line, half) for _, _, line, half in T.net] + list(T.links)


def off_others(T, me, q, pad, streets=()):
    """Que pontos q não estão em cima de outra estrada (nem de uma rua)."""
    keep = np.ones(len(q), bool)
    lines = [(r["pts"][:, :2], r["w"] * 0.5) for r in T.roads if r is not me and r["tipo"] != "trilho"] + list(streets)
    lo, hi = q.min(0), q.max(0)
    for line, half in lines:
        m = half + pad
        if (line.max(0) + m < lo).any() or (line.min(0) - m > hi).any():
            continue
        d, _, _ = poly_dist(q[:, 0], q[:, 1], line)
        keep &= d > m
    return keep


def strip(mb, T, me, P, z, hl, hr, mat, col, pad=0.4, lift=0.0, streets=()):
    """Uma fita ao longo da estrada (passeio, risca, placa central) que para nos cruzamentos."""
    _, nrm = polyline_frames(P)
    keep = off_others(T, me, P[:, :2] + nrm * (hl - hr) * 0.5, pad + (hl + hr) * 0.5, streets)
    for a, b in _runs(keep):
        # Pedaços soltos com menos de 7 m não se desenham.
        if b - a >= 4:
            mb.ribbon(P[a:b], z[a:b], hl, hr, mat, col, lift=lift)


def corner_fill(mb, J, out, along, a, b, z, mat, col, R=6.0):
    """Os dois cantos redondos de um cruzamento em T (a: meia-largura da que chega; b: a da outra)."""
    side = np.array([-out[1], out[0]])
    face = np.array([-along[1], along[0]])
    if np.dot(face, out) < 0:
        face = -face
    det = out[0] * -along[1] + out[1] * along[0]
    if abs(det) < 0.35:
        return
    for sgn in (-1, 1):
        # O canto: a borda da que chega (J + side*sgn*a) com a borda da outra (J + face*b).
        p, q = side * sgn * a, face * b
        r = q - p
        t = (r[0] * -along[1] + r[1] * along[0]) / det
        c = J + p + out * t
        go = along if np.dot(along, side * sgn) > 0 else -along
        p1, p2 = c + out * R, c + go * R
        arc = [p1 * (1 - u) ** 2 + c * 2 * u * (1 - u) + p2 * u * u for u in np.linspace(0, 1, 7)]
        for m, n in zip(arc[:-1], arc[1:]):
            tri = [(c[0], c[1], z), (m[0], m[1], z), (n[0], n[1], z)]
            if (m[0] - c[0]) * (n[1] - c[1]) - (m[1] - c[1]) * (n[0] - c[0]) < 0:
                tri.reverse()
            mb.face(tri, mat, col)


def dashes(mb, pts, z, off, period=9.0, length=3.5, width=0.22, col=MARCA, keep=None):
    _, nrm = polyline_frames(pts)
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(pts[:, :2], axis=0).T))])
    k = 0.0
    while k + length < s[-1]:
        i0 = np.searchsorted(s, k)
        i1 = np.searchsorted(s, k + length)
        if i1 > i0 and (keep is None or keep[i0:i1 + 1].all()):
            seg = pts[i0:i1 + 1, :2] + nrm[i0:i1 + 1] * off
            mb.ribbon(seg, z[i0:i1 + 1], width / 2, width / 2, "marca", col, lift=0.03)
        k += period


def retain(mb, T, r, P, z):
    """Muro de suporte onde a borda da estrada fica no ar (na serra, por cima do troço de baixo)."""
    _, nrm = polyline_frames(P)
    for side in (-1, 1):
        edge = P + nrm * side * r["w"] * 0.5
        low = T.H(edge[:, 0] + nrm[:, 0] * side * 1.2, edge[:, 1] + nrm[:, 1] * side * 1.2)
        for a, b in _runs((z - low > 0.7) & ~r["ponte"]):
            for i in range(a, min(b, len(P) - 1)):
                v = [(edge[i, 0], edge[i, 1], min(low[i], z[i]) - 0.6), (edge[i + 1, 0], edge[i + 1, 1], min(low[i + 1], z[i + 1]) - 0.6),
                     (edge[i + 1, 0], edge[i + 1, 1], z[i + 1]), (edge[i, 0], edge[i, 1], z[i])]
                mb.face(v if side < 0 else v[::-1], "betao", hexc("b39a72"))


def build_roads(T):
    mb = MB("estradas")
    streets = streets_of(T)
    for J, out, along, a, b, zj, kind in T.crossings:
        trail = kind == "trilho"
        corner_fill(mb, J, out, along, a, b, zj + 0.1, "betao" if trail else "asfalto", hexc("a88e66") if trail else ASF, 3.0 if trail else 6.0)
    for p, rad, ze, kind in T.ends:
        # O largo não se faz em cima de um marco nem de uma rua (aí a estrada já chegou).
        spin = np.linspace(0, 2 * math.pi, 16, endpoint=False)
        if busy_at(T, p[0] + rad * np.cos(spin), p[1] + rad * np.sin(spin)).any() \
                or any(poly_dist(p[None, 0], p[None, 1], line)[0][0] < half + 1 for line, half in streets):
            continue
        trail = kind == "trilho"
        joined = [r for r in T.roads if poly_dist(p[None, 0], p[None, 1], r["pts"][:, :2])[0][0] < r["w"] * 0.5 + 3]
        if len(joined) > 1:
            # Duas estradas que se continuam: a junta redonda, sem largo.
            mb.cyl(p[0], p[1], ze - 0.6, max(r["w"] for r in joined) * 0.5, 0.7, "asfalto", ASF, 24, top="asfalto")
            continue
        mb.cyl(p[0], p[1], ze - 0.6, rad + 0.6, 0.66, "passeio", PASSEIO, 24, top="passeio")
        mb.cyl(p[0], p[1], ze - 0.6, rad, 0.72, "betao" if trail else "asfalto", hexc("a88e66") if trail else ASF, 24, top="betao" if trail else "asfalto")
    for k, r in enumerate(T.roads):
        P, z, w, kind = r["pts"][:, :2], r["z"] + 0.1 + 0.004 * k, r["w"], r["tipo"]
        if kind == "trilho":
            mb.ribbon(P, z - 0.05, w / 2, w / 2, "betao", hexc("a88e66"))
            continue
        mb.ribbon(P, z, w / 2, w / 2, "asfalto", ASF)
        retain(mb, T, r, P, z)
        city = np.array([urban(x, y, 10) for x, y in P])
        if kind == "avenida":
            for hl, hr, mat_, col_ in ((2.6, 2.6, "relva", hexc("5d8a3a")), (3.0, -2.6, "passeio", PASSEIO), (-2.6, 3.0, "passeio", PASSEIO)):
                strip(mb, T, r, P, z + 0.25, hl, hr, mat_, col_, 1.0)
            _, nrm = polyline_frames(P)
            for side in (-1, 1):
                off = side * (w / 4 + 1.3)
                dashes(mb, P, z, off, 8, 3, 0.2, keep=off_others(T, r, P + nrm * off, 1.0))
                strip(mb, T, r, P, z + 0.22, -(w / 2) if side > 0 else w / 2 + 3.2, w / 2 + 3.2 if side > 0 else -(w / 2), "passeio", PASSEIO, 0.2, streets=streets)
            # Árvores na placa central e candeeiros nos passeios.
            s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))])
            _, nrm = polyline_frames(P)
            for d in np.arange(6, s[-1] - 6, 14):
                i = int(np.searchsorted(s, d))
                SCATTER["arvore"].append((P[i, 0], P[i, 1], z[i] + 0.25, random.random() * 6.3, 0.85, 0))
                for side in (-1, 1):
                    q = P[i] + nrm[i] * side * (w / 2 + 1.6)
                    SCATTER["candeeiro"].append((q[0], q[1], z[i] + 0.22, 0.0, 1.0, 0))
        else:
            if kind in ("estrada", "rua", "montanha"):
                dashes(mb, P, z, 0.0, 9 if kind != "rua" else 7, 3.5 if kind != "rua" else 2.5, keep=off_others(T, r, P, 1.5))
            if kind == "montanha":
                strip(mb, T, r, P, z, w / 2 - 0.3, -(w / 2 - 0.5), "marca", MARCA, 0.6, lift=0.03)
                strip(mb, T, r, P, z, -(w / 2 - 0.5), w / 2 - 0.3, "marca", MARCA, 0.6, lift=0.03)
            if city.any() and kind != "montanha":
                Pc = P.copy()
                zc = z.copy()
                runs = _runs(city)
                for a, b in runs:
                    if b - a < 2:
                        continue
                    strip(mb, T, r, Pc[a:b], zc[a:b] + 0.12, w / 2 + 2.6, -(w / 2), "passeio", PASSEIO, 0.2, streets=streets)
                    strip(mb, T, r, Pc[a:b], zc[a:b] + 0.12, -(w / 2), w / 2 + 2.6, "passeio", PASSEIO, 0.2, streets=streets)
                    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(Pc[a:b], axis=0).T))])
                    _, nrm = polyline_frames(Pc[a:b])
                    for d in np.arange(5, s[-1] - 5, 26):
                        i = int(np.searchsorted(s, d))
                        for side in (-1, 1):
                            q = Pc[a + i] + nrm[i] * side * (w / 2 + 1.4)
                            SCATTER["candeeiro"].append((q[0], q[1], zc[a + i] + 0.12, 0.0, 1.0, 0))
        # Carros nas faixas.
        s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))])
        d_, nrm = polyline_frames(P)
        gap = 22 if kind == "avenida" else (34 if city.mean() > 0.3 else 90)
        rng = random.Random(k * 13 + 1)
        for d in np.arange(rng.uniform(3, gap), s[-1] - 3, gap):
            if rng.random() < 0.35:
                continue
            i = int(np.searchsorted(s, d))
            lane = (w / 4 + (1.3 if kind == "avenida" else 0.0)) * rng.choice((-1, 1))
            q = P[i] + nrm[i] * lane
            yaw = math.atan2(d_[i, 1], d_[i, 0]) + (math.pi if lane > 0 else 0.0)
            SCATTER["carro"].append((q[0], q[1], z[i] + 0.1, yaw, 1.0, rng.randrange(len(CAR_COLORS))))
        build_bridges(mb, r, z)
    mb.build()
    build_rail(T)


def _runs(mask):
    out = []
    a = None
    for i, m in enumerate(mask):
        if m and a is None:
            a = i
        if not m and a is not None:
            out.append((a, i))
            a = None
    if a is not None:
        out.append((a, len(mask)))
    return out


def build_bridges(mb, r, z):
    P = r["pts"][:, :2]
    w = r["w"]
    _, nrm = polyline_frames(P)
    for a, b in _runs(r["ponte"]):
        a, b = max(0, a - 2), min(len(P), b + 2)
        seg, zz, nn = P[a:b], z[a:b], nrm[a:b]
        for side in (-1, 1):
            edge = seg + nn * side * (w / 2 + 0.3)
            for i in range(len(edge) - 1):
                p0, p1 = edge[i], edge[i + 1]
                mb.face([(p0[0], p0[1], zz[i] - 1.4), (p1[0], p1[1], zz[i + 1] - 1.4), (p1[0], p1[1], zz[i + 1] + 1.1), (p0[0], p0[1], zz[i] + 1.1)], "betao", hexc("c9c3b8"))
        mb.ribbon(seg, zz - 1.4, w / 2 + 0.3, w / 2 + 0.3, "betao", hexc("a9a398"))
        for i in range(0, len(seg), 6):
            c = seg[i]
            yaw = math.atan2(nn[i, 1], nn[i, 0])
            mb.box(c[0], c[1], -6.0, 2.2, w * 0.7, zz[i] - 1.4 + 6.0, "betao", "betao", hexc("bdb6aa"), yaw)


def build_rail(T):
    r = T.rail
    P, z = r["pts"][:, :2], r["z"]
    ground = T.H(P[:, 0], P[:, 1])
    tunnel = ground > z + 7
    mb = MB("comboio")
    _, nrm = polyline_frames(P)
    d_, _ = polyline_frames(P)
    for a, b in _runs(~tunnel):
        seg, zz, nn, dd = P[a:b], z[a:b] + 0.15, nrm[a:b], d_[a:b]
        mb.ribbon(seg, zz, 2.6, 2.6, "betao", hexc("8b8378"))
        s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(seg, axis=0).T))])
        for d in np.arange(0.4, s[-1], 0.9):
            i = min(int(np.searchsorted(s, d)), len(seg) - 1)
            yaw = math.atan2(dd[i, 1], dd[i, 0])
            mb.box(seg[i, 0], seg[i, 1], zz[i], 0.28, 2.5, 0.18, "madeira", "madeira", hexc("5a4632"), yaw)
        for side in (-0.72, 0.72):
            mb.ribbon(seg + nn * side, zz + 0.32, 0.07, 0.07, "metal", hexc("9aa0a6"))
        if b < len(P) and tunnel[b:].any():
            c = P[b]
            yaw = math.atan2(d_[b, 1], d_[b, 0])
            mb.box(c[0], c[1], z[b] - 1, 3.0, 12.0, 9.0, "betao", "betao", hexc("8f877c"), yaw)
    for a, b in _runs(r["ponte"]):
        seg, zz = P[max(0, a - 2):b + 2], z[max(0, a - 2):b + 2]
        nn = nrm[max(0, a - 2):b + 2]
        for side in (-1, 1):
            edge = seg + nn * side * 3.2
            for i in range(0, len(edge) - 1):
                p0, p1 = edge[i], edge[i + 1]
                mb.face([(p0[0], p0[1], zz[i] - 1.0), (p1[0], p1[1], zz[i + 1] - 1.0), (p1[0], p1[1], zz[i + 1] + 4.5), (p0[0], p0[1], zz[i] + 4.5)], "chapa", hexc("8d3b2f"))
    mb.build()
    # O comboio parado na Estação Central e outro a sair da zona industrial.
    tm = MB("composicao")
    for start, n, colr in ((L.STATION[0] + 40, 7, "d64541"), (470, 5, "2f6fb3")):
        s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))])
        i0 = int(np.argmin(np.abs(P[:, 0] - start) + np.abs(P[:, 1] - 120) * 0.2))
        for c in range(n):
            i = min(len(P) - 1, int(np.searchsorted(s, s[i0] - c * 17.0)) if s[i0] - c * 17.0 > 0 else 0)
            yaw = math.atan2(d_[i, 1], d_[i, 0])
            zc = z[i] + 0.6
            body = hexc(colr) if c == 0 or c % 3 == 0 else hexc("e8e6e0")
            tm.box(P[i, 0], P[i, 1], zc, 16.0, 3.0, 3.4, "pintura", "metal", body, yaw, top_col=hexc("9ea3a8"))
            tm.box(P[i, 0], P[i, 1], zc + 1.6, 15.0, 3.05, 0.9, "vidro", None, hexc("30363d"), yaw)
    tm.build()


# ======================================================================================
# Prédios por estilo
# ======================================================================================
FACHADAS = {
    "torres": ["f0d9a8", "7fb0d8", "f2c08a", "5f9fc9", "e9a58c", "6fbfb5", "f5ead0", "8aa7e0"],
    "mercado": ["f2d27c", "e89a6a", "f5efe2", "9cc4d6", "e7b7a6", "c7d98e", "f0c6a0"],
    "bairro": ["f7f2e8", "f4d35e", "e98a6b", "7fb3d5", "f2a7b8", "c9e4ca", "f6c28b", "ffffff"],
    "moradias": ["f7e6b8", "f4c9a0", "f6d977", "a9d3e6", "f0b3b0", "bfe0b4"],
    "industria": ["d9a05f", "6f9cc2", "d8bf83", "8fae72", "c97b5c"],
    "forja": ["8f5a48", "a06a4e", "6f5f6e", "b07a4a"],
    "docas": ["c7553d", "3d6fa8", "e0b13c", "6a9c5a", "d9d4c8", "8a8f96"],
}


# As coberturas planas são o que mais se vê de cima: jardins, barro, areia e verde-água.
COBERTURAS = ["7fa85a", "cf8a60", "dcc48c", "6fa9a4", "b7c6d2", "c9705a", "94b46a"]


def b_tower(mb, x, y, z0, w, d, h, rng, rot=0.0):
    mb.ground = z0
    glass = rng.random() < 0.62
    col = hexc(rng.choice(FACHADAS["torres"]), rng.random())
    side = "vidro" if glass else "fachada"
    base = z0 - 3
    # Rés-do-chão em montras, um pouco mais largo.
    mb.box(x, y, base, w + 1.2, d + 1.2, 3 + 6.5, "fachada", "cobertura", hexc("f0dcb4", rng.random()), rot, top_col=hexc(rng.choice(COBERTURAS)))
    tiers = 1 if h < 45 else (2 if h < 95 else 3)
    zc = z0 + 6.5
    ww, dd = w, d
    for t in range(tiers):
        th = (h - 6.5) * ([1.0], [0.65, 0.35], [0.5, 0.3, 0.2])[tiers - 1][t]
        mb.box(x, y, zc, ww, dd, th, side, "cobertura", col, rot, top_col=hexc(rng.choice(COBERTURAS)))
        # Parapeito
        for q in _ring(rect(x, y, ww, dd, rot)):
            mb.wall(q[0], q[1], zc + th, zc + th + 1.0, "betao", hexc("bcb8b0"))
        zc += th
        ww *= 0.78
        dd *= 0.78
    # Equipamento no telhado: casa das máquinas, antenas, heliporto.
    roll = rng.random()
    if roll < 0.25 and h > 60:
        mb.cyl(x, y, zc + 0.05, min(ww, dd) * 0.38, 0.12, "cobertura", hexc("3d4043"), 20, top="cobertura", top_col=hexc("3d4043"))
        hx = min(ww, dd) * 0.16
        for (ox, oy, sw, sd) in ((-hx, 0, 0.9, hx * 2.2), (hx, 0, 0.9, hx * 2.2), (0, 0, hx * 2, 0.9)):
            c, s = math.cos(rot), math.sin(rot)
            mb.box(x + ox * c - oy * s, y + ox * s + oy * c, zc + 0.18, sw, sd, 0.05, "marca", "marca", MARCA, rot)
    elif roll < 0.7:
        mb.box(x, y, zc, ww * 0.45, dd * 0.35, 4.0, "betao", "cobertura", hexc("a8a49c"), rot)
        if h > 70:
            mb.box(x, y, zc + 4, 0.8, 0.8, 18 + rng.random() * 20, "metal", "metal", hexc("c4c8cc"), rot)
            mb.box(x, y, zc + 22, 0.9, 0.9, 0.9, "luz", "luz", hexc("ff3a2a"), rot)
    else:
        mb.box(x, y, zc, ww, dd, 3.5, "vidro" if glass else "fachada", None, col, rot)
        mb.hip(x, y, zc + 3.5, ww, dd, min(ww, dd) * 0.45, "metal", hexc("6f7b85"), rot, over=0.0)
    for k in range(rng.randrange(2, 5)):
        ox, oy = rng.uniform(-ww * 0.35, ww * 0.35), rng.uniform(-dd * 0.35, dd * 0.35)
        mb.box(x + ox, y + oy, zc, 2.2, 1.6, 1.4, "metal", "metal", hexc("d2d4d6"), rot)
    return zc


def _ring(poly):
    return [(poly[i], poly[(i + 1) % len(poly)]) for i in range(len(poly))]


def b_block(mb, x, y, z0, w, d, floors, rng, style, rot=0.0, roof="flat"):
    mb.ground = z0
    col = hexc(rng.choice(FACHADAS[style]), rng.random())
    h = floors * 3.2 + 0.6
    mb.box(x, y, z0 - 3, w, d, h + 3, "fachada", "cobertura" if roof == "flat" else None, col, rot, top_col=hexc(rng.choice(COBERTURAS)))
    top = z0 + h
    if roof == "flat":
        for q in _ring(rect(x, y, w, d, rot)):
            mb.wall(q[0], q[1], top, top + 0.8, "parede", col)
        for k in range(rng.randrange(1, 4)):
            mb.box(x + rng.uniform(-w / 4, w / 4), y + rng.uniform(-d / 4, d / 4), top, 1.8, 1.3, 1.1, "metal", "metal", hexc("d0d2d4"), rot)
        if rng.random() < 0.3:
            mb.cyl(x + w * 0.25, y - d * 0.2, top, 1.3, 2.6, "madeira", hexc("8a6a4a"), 10, top="metal", top_col=hexc("6a6e72"))
    elif roof == "hip":
        mb.hip(x, y, top, w, d, min(w, d) * 0.32, "telha", hexc(rng.choice(["c4623f", "b3543a", "d0744c", "a84b33"])), rot)
    else:
        mb.gable(x, y, top, w, d, min(w, d) * 0.35, "telha", "fachada", col, hexc(rng.choice(["c4623f", "b3543a", "d0744c"])), rot)
    return top


def b_house(mb, x, y, z0, w, d, rng, rot=0.0):
    mb.ground = z0
    col = hexc(rng.choice(FACHADAS["moradias"]), rng.random())
    floors = 1 if rng.random() < 0.55 else 2
    h = floors * 3.2 + 0.4
    mb.box(x, y, z0 - 2, w, d, h + 2, "fachada", None, col, rot)
    roof = hexc(rng.choice(["c8553a", "d9713f", "b8483a", "e08a4a", "3f7f9c"]))
    if rng.random() < 0.6:
        mb.gable(x, y, z0 + h, w, d, min(w, d) * 0.42, "telha", "fachada", col, roof, rot)
    else:
        mb.hip(x, y, z0 + h, w, d, min(w, d) * 0.38, "telha", roof, rot)
    return z0 + h


def b_shed(mb, x, y, z0, w, d, h, rng, style, rot=0.0):
    col = hexc(rng.choice(FACHADAS[style]), rng.random())
    mb.box(x, y, z0 - 2, w, d, h + 2, "chapa", None, col, rot)
    roofc = hexc(rng.choice(["7f9fb5", "c98f5f", "6f8f86", "d6c08a"]))
    if rng.random() < 0.5:
        # Telhado em dente de serra (com claraboias).
        n = max(2, int(w / 8))
        c, s = math.cos(rot), math.sin(rot)
        for k in range(n):
            u0 = -w / 2 + w * k / n
            u1 = -w / 2 + w * (k + 1) / n

            def P(u, v, z):
                return (x + u * c - v * s, y + u * s + v * c, z)
            mb.face([P(u0, -d / 2, z0 + h), P(u1, -d / 2, z0 + h), P(u1, d / 2, z0 + h + 2.6), P(u0, d / 2, z0 + h + 2.6)], "chapa", roofc)
            mb.face([P(u0, d / 2, z0 + h + 2.6), P(u1, d / 2, z0 + h + 2.6), P(u1, d / 2, z0 + h), P(u0, d / 2, z0 + h)], "vidro", hexc("9fb8c8"))
    else:
        mb.gable(x, y, z0 + h, w, d, d * 0.18, "chapa", "chapa", col, roofc, rot, over=0.3)


def b_chimney(mb, x, y, z0, h, r, glow=False):
    n = 6
    for k in range(n):
        colr = hexc("d9423a") if k % 2 == 0 else hexc("f2f0ea")
        mb.cyl(x, y, z0 + h * k / n, r * (1 - 0.25 * k / n), h / n, "pintura", colr, 14, r1=r * (1 - 0.25 * (k + 1) / n))
    top = r * 0.75
    mb.cyl(x, y, z0 + h, top, 0.6, "metal", hexc("3a3a3a"), 14, top="brilho" if glow else "metal", top_col=hexc("ff7a2a") if glow else hexc("2a2a2a"))


def b_tank(mb, x, y, z0, r, h, colr="e8e6e0"):
    mb.cyl(x, y, z0, r, h, "pintura", hexc(colr), 20)
    mb.dome(x, y, z0 + h, r, "pintura", hexc(colr), 20, 4, 0.35)


def b_greenhouse(mb, x, y, z0, w, d, rot=0.0):
    h = 3.2
    mb.box(x, y, z0, w, d, h, "vidro_claro", None, hexc("d6efe0"), rot)
    mb.gable(x, y, z0 + h, w, d, d * 0.35, "vidro_claro", "vidro_claro", hexc("d6efe0"), hexc("e2f4ea"), rot, over=0.0)
    # Canteiros verdes por dentro e caixilhos.
    mb.box(x, y, z0 + 0.05, w * 0.9, d * 0.8, 0.7, "folha", "folha", hexc("3f8f3a"), rot)
    c, s = math.cos(rot), math.sin(rot)
    for k in range(int(w / 3) + 1):
        u = -w / 2 + k * w / int(w / 3)
        for v in (-d / 2, d / 2):
            mb.box(x + u * c - v * s, y + u * s + v * c, z0, 0.15, 0.15, h, "metal", "metal", hexc("eef2f2"), rot)


def b_stall(mb, x, y, z0, rng, rot=0.0):
    col = hexc(rng.choice(["e84a3c", "2f8fd6", "f2c230", "4fb36b", "f28c28", "9b59b6"]))
    mb.box(x, y, z0, 3.2, 2.2, 1.0, "madeira", "madeira", hexc("9a7652"), rot)
    for u in (-1.5, 1.5):
        c, s = math.cos(rot), math.sin(rot)
        mb.box(x + u * c, y + u * s, z0, 0.12, 0.12, 2.6, "madeira", "madeira", hexc("6e5238"), rot)
    mb.gable(x, y, z0 + 2.4, 3.4, 2.6, 0.7, "tecido", "tecido", col, col, rot, over=0.1)
    for k in range(3):
        mb.box(x + rng.uniform(-1, 1), y + rng.uniform(-0.5, 0.5), z0 + 1.0, 0.6, 0.4, 0.35, "tecido", "tecido", hexc(rng.choice(["f2d27c", "e07a5f", "81b29a", "f4f1de"])), rot)


def turned(x, y, cx, cy, rot):
    c, s = math.cos(rot), math.sin(rot)
    return (x - cx) * c + (y - cy) * s, -(x - cx) * s + (y - cy) * c


def lot_free(ex, x, y, w, d):
    """O lote não toca em estradas, marcos nem arenas (nove pontos) nem noutro prédio."""
    gx, gy = [g.reshape(-1) for g in np.meshgrid(np.linspace(-w / 2, w / 2, 5), np.linspace(-d / 2, d / 2, 5))]
    if not ex.free(x + gx, y + gy, 0.0).all() or (ex.T is not None and busy_at(ex.T, x + gx, y + gy).any()):
        return False
    return not any(abs(x - fx) < (w + fw) / 2 and abs(y - fy) < (d + fd) / 2 for fx, fy, fw, fd in FOOT)


def tidy_scatter(T, ex):
    """Nada em cima de nada: saem as árvores, os arbustos e os candeeiros que caíram dentro de um
    prédio, de uma arena ou no meio de uma estrada. Devolve quantos ficaram sobrepostos (zero)."""
    streets = streets_of(T)

    def bad(kind, x, y):
        m = 1.0 if kind != "candeeiro" else 0.2
        hit = np.zeros(len(x), bool)
        for fx, fy, fw, fd in FOOT:
            hit |= (np.abs(x - fx) < fw / 2 + m) & (np.abs(y - fy) < fd / 2 + m)
        for ax, ay, hw, hd, rot in ex.rects:
            u, v = turned(x, y, ax, ay, rot)
            hit |= (np.abs(u) < hw + m) & (np.abs(v) < hd + m)
        for r in T.roads:
            d, _, _ = poly_dist(x, y, r["pts"][:, :2])
            on = d < r["w"] * 0.5 + (0.6 if kind != "candeeiro" else 0.0)
            if r["tipo"] == "avenida":
                on &= d > 2.4
            hit |= on
        for line, half in streets:
            hit |= poly_dist(x, y, line)[0] < half + (0.4 if kind != "candeeiro" else -0.6)
        return hit
    left = 0
    for kind in ("arvore", "pinheiro", "arbusto", "palmeira", "candeeiro"):
        items = SCATTER[kind]
        if not items:
            continue
        xy = np.array([(q[0], q[1]) for q in items], float)
        hit = bad(kind, xy[:, 0], xy[:, 1])
        SCATTER[kind][:] = [q for q, h in zip(items, hit) if not h]
        log("sobreposições", kind, int(hit.sum()), "de", len(items))
        if SCATTER[kind]:
            xy = np.array([(q[0], q[1]) for q in SCATTER[kind]], float)
            left += int(bad(kind, xy[:, 0], xy[:, 1]).sum())
    pairs = sum(1 for i, a in enumerate(FOOT) for b in FOOT[i + 1:]
                if abs(a[0] - b[0]) < (a[2] + b[2]) / 2 - 0.05 and abs(a[1] - b[1]) < (a[3] + b[3]) / 2 - 0.05)
    log("SOBREPOSTOS", left, "objetos,", pairs, "pares de prédios,", len(FOOT), "prédios")
    return left + pairs


FOOT = []   # a planta de cada prédio: (x, y, largura, fundo)


def build_districts(T, ex):
    mb = MB("cidade")
    gm = MB("cidade_chao")
    FOOT.clear()
    # As ruas e as ligações às estradas (street_net), com riscas ao meio nas de asfalto.
    for name, style, line, half in T.net:
        pts = np.linspace(line[0], line[1], max(2, int(np.linalg.norm(line[1] - line[0]) / 5) + 1))
        flat_ = 0.08 if abs(line[1][0] - line[0][0]) < 0.1 else 0.085
        gm.ribbon(pts, T.H(pts[:, 0], pts[:, 1]) + flat_, half, half, "asfalto", ASF if style != "bairro" else hexc("cfc6b4"))
    for line, half in T.links:
        pts = resample(line, 2.5)
        gm.ribbon(pts, T.H(pts[:, 0], pts[:, 1]) + 0.09, half, half, "asfalto", ASF)
    for leg, half, style in T.legs:
        n = np.linalg.norm(leg[1] - leg[0])
        if style == "bairro" or half < 4 or n < 2 * half + 12:
            continue
        d = (leg[1] - leg[0]) / n
        pts = leg[0] + d * np.arange(half + 3, n - half - 3, 1.0)[:, None]
        dashes(gm, pts, T.H(pts[:, 0], pts[:, 1]) + 0.09, 0.0, 8, 3, 0.2, keep=off_others(T, None, pts, 2.0))
    ways = streets_of(T) + [(r["pts"][:, :2], r["w"] * 0.5) for r in T.roads if r["tipo"] != "trilho"]

    def reached(x, y, size):
        """O lote dá para uma rua (nenhum prédio sozinho no meio do campo)."""
        return any(poly_dist(np.array([x]), np.array([y]), line)[0][0] < half + size * 0.5 + 9.5 for line, half in ways)
    for name, style, x0, y0, x1, y1, B, S in L.DISTRICTS:
        # (O hash do Python muda a cada arranque: a cidade saía diferente em cada exportação.)
        rng = random.Random(zlib.crc32(name.encode()) % 9973)
        xs = np.arange(x0, x1 + 1e-6, B + S)
        ys = np.arange(y0, y1 + 1e-6, B + S)
        lot = {"torres": 21, "mercado": 14, "bairro": 9.5, "moradias": 14, "estufa": 16, "docas": 19,
               "industria": 22, "forja": 20, "campus": 24}[style]
        for bx in xs:
            for by in ys:
                bw = min(B, x1 - bx)
                bd = min(B, y1 - by)
                if bw < 8 or bd < 8:
                    continue
                cx, cy = bx + bw / 2, by + bd / 2
                nx = max(1, int(round(bw / lot)))
                ny = max(1, int(round(bd / lot)))
                lw, ld = bw / nx, bd / ny
                lots = [(bx + (i + 0.5) * lw, by + (j + 0.5) * ld) for i in range(nx) for j in range(ny)]
                lx = np.array([p[0] for p in lots])
                ly = np.array([p[1] for p in lots])
                ok = np.array([lot_free(ex, px_, py_, lw - 1.0, ld - 1.0) and reached(px_, py_, max(lw, ld)) for px_, py_ in lots])
                if not ok.any():
                    for px_, py_ in lots:
                        SCATTER["arvore"].append((px_, py_, float(T.H(px_, py_)), rng.random() * 6.3, 0.8, 0))
                    continue
                zc = T.H(np.array([bx, bx + bw, bx, bx + bw]), np.array([by, by, by + bd, by + bd]))
                slab = float(zc.max()) + 0.18
                if style in ("torres", "mercado", "docas", "industria", "forja"):
                    # Com uma estrada a atravessar o quarteirão, o passeio só vai nos lotes livres
                    # (a laje inteira tapava a estrada e cortava-a a meio).
                    low, tall = float(zc.min()) - 1.5, slab - float(zc.min()) + 1.5
                    if ok.all():
                        gm.box(cx, cy, low, bw, bd, tall, "passeio", "passeio", PASSEIO)
                    else:
                        for (px_, py_), good in zip(lots, ok):
                            if good:
                                gm.box(px_, py_, low, lw, ld, tall, "passeio", "passeio", PASSEIO)
                for (px_, py_), good in zip(lots, ok):
                    if not good and style == "torres":
                        # Um lote cortado por uma estrada: casas nos quartos que ficam livres.
                        for ox, oy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
                            qx_, qy_ = px_ + ox * lw / 4, py_ + oy * ld / 4
                            if lot_free(ex, qx_, qy_, lw / 2 - 0.6, ld / 2 - 0.6) and reached(qx_, qy_, lw / 2):
                                gm.box(qx_, qy_, low, lw / 2, ld / 2, tall, "passeio", "passeio", PASSEIO)
                                lot_building(mb, gm, "mercado", qx_, qy_, slab, lw / 2, ld / 2, rng, T, name)
                                FOOT.append((qx_, qy_, lw / 2 - 0.6, ld / 2 - 0.6))
                    if not good:
                        if style in ("torres", "mercado", "campus", "moradias", "bairro"):
                            for k in range(2):
                                SCATTER["arvore"].append((px_ + rng.uniform(-lw / 3, lw / 3), py_ + rng.uniform(-ld / 3, ld / 3), slab if style != "bairro" else float(T.H(px_, py_)), rng.random() * 6.3, 0.75, 0))
                        continue
                    z0 = float(T.H(px_, py_)) if style == "bairro" else slab
                    lot_building(mb, gm, style, px_, py_, z0, lw, ld, rng, T, name)
                    fw, fd = (lw * 0.55, ld * 0.55) if style == "moradias" else (lw - 1.0, ld - 1.0)
                    FOOT.append((px_, py_, max(fw, fd) if style == "moradias" else fw, max(fw, fd) if style == "moradias" else fd))
        log("bairro", name)
    gm.build()
    mb.build()


CENTER = (95.0, 55.0)


def lot_building(mb, gm, style, x, y, z0, lw, ld, rng, T, name):
    if style == "torres":
        dist = math.hypot(x - CENTER[0], y - CENTER[1])
        f = math.exp(-(dist / 140.0) ** 2)
        h = 16 + 105 * f * rng.uniform(0.45, 1.2) + rng.uniform(0, 10)
        if rng.random() < 0.25:
            b_block(mb, x, y, z0, lw - 3, ld - 3, rng.randrange(4, 9), rng, "torres")
        else:
            b_tower(mb, x, y, z0, lw - 4, ld - 4, h, rng)
    elif style == "mercado":
        roof = "gable" if rng.random() < 0.5 else ("hip" if rng.random() < 0.5 else "flat")
        b_block(mb, x, y, z0, lw - 1.5, ld - 1.5, rng.randrange(2, 5), rng, "mercado", roof=roof)
    elif style == "bairro":
        roof = "hip" if rng.random() < 0.6 else "gable"
        rot = rng.choice((0.0, math.pi / 2))
        b_block(mb, x, y, z0 - 0.5, lw - 0.9, ld - 0.9, rng.randrange(2, 5), rng, "bairro", rot=rot, roof=roof)
    elif style == "moradias":
        rot = rng.choice((0.0, math.pi / 2)) + rng.uniform(-0.05, 0.05)
        top = b_house(mb, x, y, z0 + 0.1, lw * 0.55, ld * 0.5, rng, rot)
        if rng.random() < 0.25:
            gm.box(x + lw * 0.28, y - ld * 0.25, z0 + 0.05, 4.0, 2.4, 0.12, "marca", "agua_piscina" if False else "pintura", hexc("4fc3e8"))
        for k in range(rng.randrange(1, 3)):
            SCATTER["arvore"].append((x + rng.uniform(-lw * 0.42, lw * 0.42), y + rng.uniform(-ld * 0.42, ld * 0.42), z0, rng.random() * 6.3, rng.uniform(0.6, 0.9), 0))
        del top
    elif style == "estufa":
        rot = 0.0
        if rng.random() < 0.92:
            b_greenhouse(mb, x, y, z0 + 0.1, lw - 3, ld * 0.55, rot)
        else:
            for k in range(3):
                SCATTER["arbusto"].append((x + rng.uniform(-5, 5), y + rng.uniform(-5, 5), z0, rng.random() * 6.3, 1.2, 0))
    elif style == "docas":
        if rng.random() < 0.55:
            b_shed(mb, x, y, z0, lw - 2, ld - 3, rng.uniform(7, 11), rng, "docas")
        else:
            containers(mb, x, y, z0, lw - 3, ld - 3, rng)
    elif style == "industria":
        r = rng.random()
        if r < 0.6:
            b_shed(mb, x, y, z0, lw - 3, ld - 3, rng.uniform(8, 14), rng, "industria")
        elif r < 0.85:
            for k in range(3):
                b_tank(mb, x + (k - 1) * lw * 0.3, y + rng.uniform(-0.15, 0.15) * ld, z0, rng.uniform(0.1, 0.14) * lw, rng.uniform(5, 10), rng.choice(["e8e6e0", "c9ccd0", "d9c27a"]))
        else:
            b_shed(mb, x, y, z0, lw - 6, ld - 6, 9, rng, "industria")
            b_chimney(mb, x + lw * 0.3, y + ld * 0.3, z0, rng.uniform(25, 40), 1.6)
    elif style == "forja":
        if rng.random() < 0.7:
            b_shed(mb, x, y, z0, lw - 3, ld - 3, rng.uniform(10, 15), rng, "forja")
            if rng.random() < 0.5:
                b_chimney(mb, x + lw * 0.32, y - ld * 0.3, z0, rng.uniform(28, 45), 1.8, glow=True)
        else:
            # Monte de escória com brasas e um forno aberto.
            mb.cone(x, y, z0, lw * 0.35, 6, "rocha", hexc("3b3634"), 10)
            mb.box(x + 3, y, z0, 5, 5, 4, "betao", "brilho", hexc("6a5f58"), 0.0, top_col=hexc("ff6a1a"))
    elif style == "campus":
        b_block(mb, x, y, z0, lw - 7, ld - 9, rng.randrange(2, 4), rng, "mercado", roof="hip")
        for k in range(3):
            SCATTER["arvore"].append((x + rng.uniform(-lw * 0.45, lw * 0.45), y + ld * 0.45, z0, rng.random() * 6.3, 0.9, 0))


def containers(mb, x, y, z0, w, d, rng):
    cols = ["c7553d", "3d6fa8", "e0b13c", "6a9c5a", "d9d4c8", "8a8f96", "e07b39", "2e8b8b"]
    nx = max(1, int(w / 12.4))
    ny = max(1, int(d / 2.6))
    for i in range(nx):
        for j in range(ny):
            hgt = rng.randrange(1, 4)
            for k in range(hgt):
                cx = x - w / 2 + (i + 0.5) * w / nx
                cy = y - d / 2 + (j + 0.5) * d / ny
                mb.box(cx, cy, z0 + k * 2.6, 12.0, 2.4, 2.55, "chapa", "chapa", hexc(rng.choice(cols)), 0.0)


# ======================================================================================
# Marcos da cidade
# ======================================================================================
def ellipse(cx, cy, a, b, n, rot=0.0):
    c, s = math.cos(rot), math.sin(rot)
    out = []
    for t in np.linspace(0, 2 * math.pi, n, endpoint=False):
        u, v = a * math.cos(t), b * math.sin(t)
        out.append((cx + u * c - v * s, cy + u * s + v * c))
    return out


def loft(mb, inner, outer, z_in, z_out, mat, cols, closed=True):
    n = len(inner)
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        col = cols[i % len(cols)] if isinstance(cols, list) else cols
        mb.face([(inner[i][0], inner[i][1], z_in), (outer[i][0], outer[i][1], z_out), (outer[j][0], outer[j][1], z_out), (inner[j][0], inner[j][1], z_in)], mat, col)


def panel(mb, c, normal, w, h, mat, col, thick=0.12):
    n = Vector(normal).normalized()
    up = Vector((0, 0, 1))
    t = up.cross(n)
    if t.length < 1e-4:
        t = Vector((1, 0, 0))
    t.normalize()
    b = n.cross(t)
    c = Vector(c)
    pts = [c - t * w / 2 - b * h / 2, c + t * w / 2 - b * h / 2, c + t * w / 2 + b * h / 2, c - t * w / 2 + b * h / 2]
    mb.face([tuple(p + n * thick) for p in pts], mat, col)
    mb.face([tuple(p) for p in reversed(pts)], "metal", hexc("6a7076"))


def lathe(mb, cx, cy, profile, mat, col, seg=24):
    """Sólido de revolução: profile = [(raio, z), ...] de baixo para cima."""
    for k in range(len(profile) - 1):
        r0, z0 = profile[k]
        r1, z1 = profile[k + 1]
        for s in range(seg):
            a, b = 2 * math.pi * s / seg, 2 * math.pi * (s + 1) / seg
            mb.face([(cx + r0 * math.cos(a), cy + r0 * math.sin(a), z0), (cx + r0 * math.cos(b), cy + r0 * math.sin(b), z0),
                     (cx + r1 * math.cos(b), cy + r1 * math.sin(b), z1), (cx + r1 * math.cos(a), cy + r1 * math.sin(a), z1)],
                    mat, col[k % len(col)] if isinstance(col, list) else col)


def cable(mb, a, b, r, mat, col, sag=0.0, seg=10, sides=6):
    a, b = Vector(a), Vector(b)
    pts = []
    for i in range(seg + 1):
        t = i / seg
        p = a.lerp(b, t)
        p.z -= sag * 4 * t * (1 - t)
        pts.append(p)
    for i in range(seg):
        p, q = pts[i], pts[i + 1]
        d = (q - p).normalized()
        u = d.orthogonal().normalized()
        v = d.cross(u)
        for k in range(sides):
            a0, a1 = 2 * math.pi * k / sides, 2 * math.pi * (k + 1) / sides
            o0 = (u * math.cos(a0) + v * math.sin(a0)) * r
            o1 = (u * math.cos(a1) + v * math.sin(a1)) * r
            mb.face([tuple(p + o0), tuple(p + o1), tuple(q + o1), tuple(q + o0)], mat, col)


def tower_lattice(mb, cx, cy, z0, base, top, h, col, steps=10):
    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for i in range(4):
        sx, sy = corners[i]
        cable(mb, (cx + sx * base, cy + sy * base, z0), (cx + sx * top, cy + sy * top, z0 + h), 0.45, "metal", col, 0, 1, 6)
    for k in range(steps):
        t0, t1 = k / steps, (k + 1) / steps
        s0 = base + (top - base) * t0
        s1 = base + (top - base) * t1
        za, zb = z0 + h * t0, z0 + h * t1
        for i in range(4):
            ax, ay = corners[i]
            bx_, by_ = corners[(i + 1) % 4]
            cable(mb, (cx + ax * s0, cy + ay * s0, za), (cx + bx_ * s1, cy + by_ * s1, zb), 0.18, "metal", col, 0, 1, 4)
            cable(mb, (cx + bx_ * s0, cy + by_ * s0, za), (cx + ax * s1, cy + ay * s1, zb), 0.18, "metal", col, 0, 1, 4)


def build_landmarks(T):
    mb = MB("marcos")
    rng = random.Random(11)
    # --- Estádio de Voltara ------------------------------------------------------------
    sx, sy = L.place("Estádio de Voltara")
    z = float(T.H(sx, sy)) + 0.2
    for k in range(10):
        mb.box(sx - 34 + 3.4 + k * 6.8, sy, z, 6.8, 44, 0.1, "relva", "relva", hexc("4f9a3e" if k % 2 else "5fae48"))
    for (ax, ay, w, d) in ((sx, sy - 22, 68, 0.3), (sx, sy + 22, 68, 0.3), (sx - 34, sy, 0.3, 44), (sx + 34, sy, 0.3, 44), (sx, sy, 0.3, 44)):
        mb.box(ax, ay, z + 0.11, w, d, 0.03, "marca", "marca", MARCA)
    mb.cyl(sx, sy, z + 0.11, 9.2, 0.03, "marca", MARCA, 32, top="relva", top_col=hexc("5fae48"))
    seats = [hexc("2fb5a5"), hexc("f08a24")]
    kk = 0.85
    tiers = [(50, 36, 1.0, 64, 50, 13.0), (66, 52, 14.5, 80, 66, 27.0)]
    for i, (a0, b0, z0, a1, b1, z1) in enumerate(tiers):
        inner = ellipse(sx, sy, a0 * kk, b0 * kk, 64)
        outer = ellipse(sx, sy, a1 * kk, b1 * kk, 64)
        cols = [seats[(k // 8 + i) % 2] for k in range(64)]
        loft(mb, inner, outer, z + z0, z + z1, "pintura", cols)
        if i == 0:
            loft(mb, outer, ellipse(sx, sy, (a1 + 2) * kk, (b1 + 2) * kk, 64), z + z1, z + z1 + 1.5, "betao", hexc("d9d6cf"))
    outer = ellipse(sx, sy, 82 * kk, 68 * kk, 64)
    for k in range(64):
        a, b = outer[k], outer[(k + 1) % 64]
        mb.wall(a, b, z - 2, z + 29, "fachada" if k % 4 else "betao", hexc("e9e6df", 0.3))
    loft(mb, ellipse(sx, sy, 62 * kk, 48 * kk, 64), ellipse(sx, sy, 84 * kk, 70 * kk, 64), z + 33, z + 31, "pintura", hexc("f4f4f2"))
    # (Fora da elipse e do cruzamento a sul: os de antes caíam em cima da estrada.)
    for ox, oy in ((-78, -30), (78, -30), (78, 30), (-78, 30)):
        mb.cyl(sx + ox, sy + oy, z, 1.2, 44, "metal", hexc("c9ced3"), 10)
        mb.box(sx + ox, sy + oy, z + 44, 7, 1.2, 4, "luz", "metal", hexc("fff4d8"), math.atan2(oy, ox) + math.pi / 2)
    # --- Circuito Aurora ------------------------------------------------------------
    loop = list(L.CIRCUIT) + [L.CIRCUIT[0], L.CIRCUIT[1], L.CIRCUIT[2]]
    track = resample(loop, 2.0)
    s_ = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(track, axis=0).T))])
    total = s_[np.searchsorted(s_, 0) + 0]
    zt = T.H(track[:, 0], track[:, 1]) + 0.15
    mb.ribbon(track, zt, 6.5, 6.5, "asfalto", hexc("3c3f44"))
    mb.ribbon(track, zt, 7.7, -6.5, "zebra", hexc("e23b3b"), lift=0.02)
    mb.ribbon(track, zt, -6.5, 7.7, "zebra", hexc("e23b3b"), lift=0.02)
    del total
    # Linha da meta em xadrez e as boxes a sul da reta.
    i0 = int(np.argmin(np.hypot(track[:, 0] + 90, track[:, 1] - 258)))
    for k in range(12):
        for j in range(2):
            mb.box(track[i0, 0] + j * 1.1 - 0.5, track[i0, 1] - 6 + k * 1.0 + 0.5, zt[i0] + 0.03, 1.1, 1.0, 0.03, "marca", "marca", hexc("ffffff" if (k + j) % 2 else "111111"))
    ox, oy = L.place("Oficinas do Circuito")
    zo = float(T.H(ox, oy)) + 0.2
    mb.box(ox, oy, zo - 2, 92, 11, 9, "fachada", "cobertura", hexc("eef0f2", 0.2), top_col=hexc("6c7278"))
    for k in range(14):
        mb.box(ox - 42 + k * 6.4, oy + 5.55, zo, 5.0, 0.1, 4.2, "pintura", "pintura", hexc("2b2f36"))
    mb.box(ox + 50, oy, zo, 8, 8, 22, "vidro", "cobertura", hexc("bcd6e6", 0.4))
    mb.box(ox + 50, oy, zo + 22, 11, 11, 4, "vidro", "cobertura", hexc("6fd3ff", 0.9))
    mb.box(ox + 10, oy + 26, zo, 70, 10, 8, "pintura", "pintura", hexc("d9dde1"))  # bancada
    ex_, ey_ = L.place("Enfermaria do Circuito")
    ze = float(T.H(ex_, ey_)) + 0.2
    mb.box(ex_, ey_, ze - 2, 24, 13, 9, "fachada", "cobertura", hexc("f7f7f5", 0.6), top_col=hexc("c9cdd1"))
    mb.box(ex_, ey_, ze + 7.05, 8, 2.4, 0.2, "neon", "neon", hexc("2fd36b"))
    mb.box(ex_, ey_, ze + 7.05, 2.4, 8, 0.2, "neon", "neon", hexc("2fd36b"))
    ax_, ay_ = L.place("Circuito Aurora")
    za = float(T.H(ax_, ay_))
    mb.cyl(ax_, ay_, za, 1.6, 150 - za - 2, "brilho", hexc("bff4ff"), 12)
    # --- Torre do Sol: torre solar com o campo de espelhos -----------------------------
    tx, ty = L.place("Torre do Sol")
    zt0 = float(T.H(tx, ty)) + 0.1
    mb.cyl(tx, ty, zt0 - 2, 26, 2.3, "betao", hexc("d7d2c8"), 32, top="passeio", top_col=hexc("cfc8bb"))
    lathe(mb, tx, ty, [(11, zt0), (9.5, zt0 + 40), (8.0, zt0 + 75), (7.0, zt0 + 98)], "betao", hexc("f2efe8"), 24)
    mb.cyl(tx, ty, zt0 + 98, 9.5, 2.0, "metal", hexc("9aa0a6"), 24, top="metal", top_col=hexc("9aa0a6"))
    mb.cyl(tx, ty, zt0 + 100, 7.5, 13, "brilho", hexc("ffd27a"), 24)
    # A coroa: um prato dourado que abre por baixo da arena, com as pontas à volta.
    mb.cyl(tx, ty, zt0 + 113, 7.5, 8.6, "metal", hexc("d9b24c"), 32, top="metal", top_col=hexc("b8943c"), r1=24)
    for k in range(14):
        ang = 2 * math.pi * k / 14
        mb.cone(tx + 26 * math.cos(ang), ty + 26 * math.sin(ang), zt0 + 120, 2.2, 9 if k % 2 else 6, "metal", hexc("f0c75a"), 8)
    sun_dir = Vector((-0.35, -0.6, 0.72)).normalized()
    for ring in range(9):
        rr = 30 + ring * 7.0
        n = int(2 * math.pi * rr / 6.5)
        for k in range(n):
            a = 2 * math.pi * (k + 0.5 * (ring % 2)) / n
            mx, my = tx + rr * math.cos(a), ty + rr * math.sin(a)
            if not (-80 < (my - ty) < 95):
                continue
            mz = float(T.H(mx, my))
            mb.cyl(mx, my, mz, 0.18, 2.2, "metal", hexc("8a9096"), 5)
            if near_road(T, mx, my, 4):
                continue
            to_rx = (Vector((tx, ty, zt0 + 107)) - Vector((mx, my, mz + 2.6))).normalized()
            nrm = (to_rx + sun_dir).normalized()
            panel(mb, (mx, my, mz + 2.6), nrm, 4.2, 3.0, "metal", hexc("e3ecf5"))
    # --- Estação Central ----------------------------------------------------------
    ex0, ey0 = L.STATION
    zs = float(T.H(ex0, ey0)) + 0.3
    for side in (-1, 1):
        mb.box(ex0, ey0 + side * 7.5, zs, 150, 5, 1.0, "passeio", "passeio", PASSEIO)
    for k in range(25):
        u0 = ex0 - 75 + k * 6
        arc = [(math.cos(math.pi * t / 8) * 15, math.sin(math.pi * t / 8) * 11) for t in range(9)]
        for t in range(8):
            (y0_, z0_), (y1_, z1_) = arc[t], arc[t + 1]
            mb.face([(u0, ey0 + y0_, zs + 7 + z0_), (u0 + 6, ey0 + y0_, zs + 7 + z0_), (u0 + 6, ey0 + y1_, zs + 7 + z1_), (u0, ey0 + y1_, zs + 7 + z1_)],
                    "vidro" if t not in (0, 7) else "metal", hexc("cfe3ee", 0.2))
    mb.box(ex0, ey0 - 26, zs - 2, 46, 18, 16, "fachada", None, hexc("e7d8bd", 0.4))
    mb.hip(ex0, ey0 - 26, zs + 14, 46, 18, 6, "telha", hexc("9a5b3f"))
    mb.box(ex0, ey0 - 35.2, zs + 10, 4, 0.3, 4, "marca", "marca", MARCA)
    # --- Esquadra, Casa do BIT, Universidade ---------------------------------------------
    qx, qy = L.place("Esquadra")
    zq = float(T.H(qx, qy)) + 0.2
    mb.box(qx, qy, zq - 2, 26, 15, 10, "fachada", "cobertura", hexc("eef1f4", 0.7), top_col=hexc("8d9399"))
    mb.box(qx, qy - 7.6, zq + 5.5, 26.2, 0.3, 1.2, "neon", "neon", hexc("2f6fe0"))
    hx, hy = L.place("Casa do BIT")
    zh = float(T.H(hx, hy)) + 0.15
    mb.box(hx - 3, hy, zh - 1, 10, 8, 6.5, "fachada", None, hexc("f3e6c8", 0.33))
    mb.gable(hx - 3, hy, zh + 5.5, 10, 8, 3.2, "telha", "fachada", hexc("f3e6c8", 0.33), hexc("c4623f"))
    mb.box(hx + 5.5, hy + 0.5, zh - 1, 7, 7, 4.5, "chapa", "cobertura", hexc("7fb3d5"), top_col=hexc("4f6a7d"))
    mb.box(hx + 5.5, hy - 3.05, zh, 5.2, 0.1, 3.0, "pintura", "pintura", hexc("e9edf0"))
    panel(mb, (hx - 3, hy - 2, zh + 7.3), (0, -0.5, 0.86), 5, 2.4, "vidro", hexc("1c3d6e"))
    ux, uy = L.place("Universidade de Voltara")
    zu = float(T.H(ux, uy)) + 0.2
    mb.box(ux, uy, zu - 2, 64, 22, 16, "fachada", "cobertura", hexc("efe4cf", 0.8), top_col=hexc("9a948a"))
    for k in range(8):
        mb.cyl(ux - 14 + k * 4, uy - 13.5, zu, 0.9, 12, "betao", hexc("f6f1e6"), 12)
    mb.box(ux, uy - 13.5, zu + 12, 34, 4, 1.4, "betao", "betao", hexc("f6f1e6"))
    mb.gable(ux, uy - 13.5, zu + 13.4, 34, 4, 3.2, "betao", "betao", hexc("f6f1e6"), hexc("e8dcc3"))
    mb.cyl(ux, uy, zu + 14, 9, 6, "fachada", hexc("efe4cf", 0.1), 24)
    mb.dome(ux, uy, zu + 20, 9, "metal", hexc("5f9e8f"), 24, 6)
    for k in range(10):
        SCATTER["arvore"].append((ux - 45 + k * 10, uy - 34, zu, rng.random() * 6.3, 0.9, 0))
    # --- Jardim botânico da Estufa -------------------------------------------------
    gx_, gy_ = L.place("Estufa")
    zg = float(T.H(gx_, gy_)) + 0.15
    mb.cyl(gx_, gy_, zg - 1, 20, 1.3, "betao", hexc("d9d3c6"), 32, top="relva", top_col=hexc("5e8f3c"))
    for k in range(18):
        ang = 2 * math.pi * k / 18
        pts = [(gx_ + 17 * math.cos(t) * math.cos(ang), gy_ + 17 * math.cos(t) * math.sin(ang), zg + 0.3 + 15 * math.sin(t)) for t in np.linspace(0, math.pi / 2, 8)]
        for i in range(len(pts) - 1):
            cable(mb, pts[i], pts[i + 1], 0.22, "metal", hexc("f2f4f2"), 0, 1, 5)
    mb.dome(gx_, gy_, zg + 0.3, 17, "vidro_claro", hexc("d8f0e4"), 24, 7, 15 / 17)
    for k in range(9):
        SCATTER["palmeira"].append((gx_ + rng.uniform(-11, 11), gy_ + rng.uniform(-11, 11), zg + 0.3, rng.uniform(0, 6.3), rng.uniform(0.7, 1.0), 0))
    for k in range(6):
        SCATTER["arbusto"].append((gx_ + rng.uniform(-14, 14), gy_ + rng.uniform(-14, 14), zg + 0.3, rng.uniform(0, 6.3), 1.3, 0))
    for ox_, oy_ in ((-35, -6), (-2, 28)):
        b_greenhouse(mb, gx_ + ox_, gy_ + oy_, zg, 26, 11)
    # --- Observatório no cume ---------------------------------------------------
    obx, oby = L.place("Observatório")
    zb = float(T.H(obx, oby)) + 0.1
    mb.cyl(obx, oby, zb - 3, 10, 12, "fachada", hexc("f2f2f0", 0.5), 28)
    mb.dome(obx, oby, zb + 9, 10, "metal", hexc("e6e9ec"), 28, 7)
    mb.box(obx, oby - 5, zb + 13, 2.4, 9, 7, "pintura", "pintura", hexc("1e2329"))
    for ox_, oy_ in ((-22, 8), (-8, 21)):
        zz = float(T.H(obx + ox_, oby + oy_))
        mb.cyl(obx + ox_, oby + oy_, zz, 0.8, 6, "metal", hexc("cfd4d8"), 8)
        mb.dome(obx + ox_, oby + oy_, zz + 6, 5, "pintura", hexc("f4f4f2"), 16, 3, 0.35)
    # --- Farol --------------------------------------------------------------------
    fx, fy = L.place("Farol")
    zf = float(T.H(fx, fy)) + 0.1
    for k in range(5):
        r0 = 3.4 - k * 0.22
        mb.cyl(fx, fy, zf + k * 5, r0, 5, "pintura", hexc("e23b3b" if k % 2 else "f6f6f4"), 18, r1=r0 - 0.22)
    mb.cyl(fx, fy, zf + 25, 3.4, 0.5, "metal", hexc("2b2f36"), 18, top="metal", top_col=hexc("2b2f36"))
    mb.cyl(fx, fy, zf + 25.5, 2.0, 3.0, "luz", hexc("fff3c4"), 14)
    mb.dome(fx, fy, zf + 28.5, 2.4, "pintura", hexc("c9302c"), 14, 4)
    mb.box(fx + 9, fy + 6, zf - 1, 9, 6, 4.5, "fachada", None, hexc("f6f6f4", 0.4))
    mb.gable(fx + 9, fy + 6, zf + 3.5, 9, 6, 2.2, "telha", "fachada", hexc("f6f6f4", 0.4), hexc("c4623f"))
    # --- Posto Eclipse: o posto abandonado ------------------------------------------
    px_, py_ = L.place("Posto Eclipse")
    zp = float(T.H(px_, py_))
    poly = ellipse(px_, py_, 24, 18, 14, 0.3)
    for k in range(len(poly)):
        if k in (3, 4, 9):
            continue
        a, b = poly[k], poly[(k + 1) % len(poly)]
        mb.prism([a, b, (b[0] + 0.01, b[1] + 1.2), (a[0] + 0.01, a[1] + 1.2)], zp - 2, zp + rng.uniform(2.5, 5.5), "betao", "betao", hexc("5c5866"))
    mb.box(px_ - 8, py_ + 4, zp - 1, 9, 7, 6.5, "parede", "betao", hexc("4a4654"))
    mb.box(px_ + 10, py_ - 5, zp - 1, 4, 4, 16, "parede", "betao", hexc("4a4654"))
    mb.box(px_ + 10, py_ - 5, zp + 15, 1.2, 1.2, 1.2, "luz", "luz", hexc("c58bff"))
    # --- Central Elétrica: caldeiras, torres de arrefecimento, chaminés e os cabos amarelos ------
    cx_, cy_ = L.place("Central Elétrica")
    zc = float(T.H(cx_, cy_)) + 0.1
    mb.box(cx_ + 8, cy_ - 12, zc - 2, 56, 22, 20, "chapa", None, hexc("b9bcc0"))
    mb.gable(cx_ + 8, cy_ - 12, zc + 18, 56, 22, 4, "chapa", "chapa", hexc("b9bcc0"), hexc("7d858c"))
    for ox_ in (-20, 14):
        prof = [(17, zc - 1), (15.5, zc + 12), (12.2, zc + 30), (12.8, zc + 40), (13.6, zc + 46)]
        lathe(mb, cx_ + ox_, cy_ + 22, prof, "betao", hexc("dcd8d0"), 28)
        mb.cyl(cx_ + ox_, cy_ + 22, zc + 45.6, 13.6, 0.4, "betao", hexc("6f6a63"), 28, top="pintura", top_col=hexc("39424a"))
    for ox_ in (30, 40):
        b_chimney(mb, cx_ + ox_, cy_ - 30, zc, 62, 2.4)
    for i in range(6):
        for j in range(3):
            mb.box(cx_ - 30 + i * 5, cy_ - 34 + j * 5, zc, 2.4, 2.4, 3.4, "metal", "metal", hexc("8d969e"))
    pylons = list(L.PYLONS)
    tops = []
    for (pxx, pyy) in pylons:
        zz = float(T.H(pxx, pyy))
        tower_lattice(mb, pxx, pyy, zz, 3.2, 1.0, 30, hexc("a7adb3"), 5)
        mb.box(pxx, pyy, zz + 28, 1.0, 14, 1.0, "metal", "metal", hexc("a7adb3"), math.atan2(-32, -63))
        tops.append((pxx, pyy, zz + 28))
    sx_, sy_ = L.SUBSTATION
    zs_ = float(T.H(sx_, sy_))
    mb.box(sx_, sy_, zs_ - 1, 9, 7, 4.5, "parede", "metal", hexc("c9c4b8"), top_col=hexc("6e767e"))
    for k in range(3):
        mb.box(sx_ - 2.5 + k * 2.5, sy_, zs_ + 3.5, 1.2, 1.2, 2.4, "metal", "metal", hexc("8d969e"))
    tops.append((sx_ + 5, sy_, zs_ + 6))
    for k in range(len(tops) - 1):
        for side in (-5.5, 0, 5.5):
            a, b = tops[k], tops[k + 1]
            side_b = side if k + 1 < len(tops) - 1 else side * 0.2
            cable(mb, (a[0], a[1] + side, a[2]), (b[0], b[1] + side_b, b[2]), 0.22, "neon", hexc("ffd21f"), 6 if k + 1 < len(tops) - 1 else 2, 10, 5)
    # --- Torres das arenas: Cidade Alta, Oficina do Relógio, Torre da Tempestade ----------
    for a in L.ARENAS:
        if not str(a["z"]).startswith("torre") or a["id"] == "coroa":
            continue
        hgt = float(a["z"].split(":")[1])
        z0 = float(T.H(a["x"], a["y"]))
        cw, cd = a["corte"]
        w, d = cw * 2 * a["escala"] * 0.6, cd * 2 * a["escala"] * 0.6
        if a["id"] == "cidade":
            b_tower(mb, a["x"], a["y"], z0, 40, 40, hgt - 5, random.Random(3))
            mb.box(a["x"], a["y"], z0 + hgt - 5, w, d, 5, "vidro", "cobertura", hexc("a9c4d8", 0.5))
        elif a["id"] == "oficina":
            mb.box(a["x"], a["y"], z0 - 2, 20, 20, hgt - 6 + 2, "fachada", None, hexc("d9c7a6", 0.9))
            mb.box(a["x"], a["y"], z0 + hgt - 6, w, d, 6, "parede", "cobertura", hexc("b8a07a"))
            for ang in range(4):
                c, s = math.cos(ang * math.pi / 2), math.sin(ang * math.pi / 2)
                fxx, fyy = a["x"] + 10.15 * s, a["y"] - 10.15 * c
                face_n = Vector((s, -c, 0))
                panel(mb, (fxx, fyy, z0 + hgt - 16), face_n, 9, 9, "marca", hexc("fbf6e9"), 0.15)
                panel(mb, (fxx + s * 0.3, fyy - c * 0.3, z0 + hgt - 14.5), face_n, 0.5, 3.6, "pintura", hexc("1d1d1d"), 0.1)
                panel(mb, (fxx + s * 0.32, fyy - c * 0.32, z0 + hgt - 16), face_n, 2.8, 0.5, "pintura", hexc("1d1d1d"), 0.1)
        else:
            tower_lattice(mb, a["x"], a["y"], z0, 12, 5, hgt - 4, hexc("6b7480"), 12)
            mb.box(a["x"], a["y"], z0 + hgt - 4, w, d, 4, "metal", "metal", hexc("59616b"))
            for ox_, oy_ in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)):
                mb.cyl(a["x"] + ox_, a["y"] + oy_, z0 + hgt, 0.4, 10, "metal", hexc("c4c9ce"), 8)
                mb.dome(a["x"] + ox_, a["y"] + oy_, z0 + hgt + 10, 1.4, "brilho", hexc("9fe8ff"), 12, 3, 1.0)
            bolt = [(a["x"] - w / 2, a["y"] - d / 2, z0 + hgt + 11)]
            for k in range(7):
                p = bolt[-1]
                bolt.append((p[0] + rng.uniform(-6, 6), p[1] + rng.uniform(-6, 6), p[2] + 9))
            for k in range(len(bolt) - 1):
                cable(mb, bolt[k], bolt[k + 1], 0.35, "brilho", hexc("d8f4ff"), 0, 1, 5)
    # --- O porto: cais, molhe, guindastes e navios -----------------------------------
    for px0 in (300, 400, 500):
        mb.box(px0, -262, -4, 12, 76, 6.6, "betao", "passeio", hexc("b3ada2"))
        for k in range(6):
            mb.box(px0 - 5, -232 - k * 12, 2.6, 0.8, 0.8, 0.8, "metal", "metal", hexc("3a3d40"))
    brk = resample([(575, -224), (600, -290), (560, -350), (480, -372), (420, -362)], 3.0)
    mb.ribbon(brk, np.full(len(brk), 2.2), 6, 6, "rocha", hexc("8d8a84"))
    for side in (-1, 1):
        _, nb = polyline_frames(brk)
        edge = brk + nb * side * 6
        for i in range(len(edge) - 1):
            mb.face([(edge[i, 0], edge[i, 1], -6), (edge[i + 1, 0], edge[i + 1, 1], -6), (edge[i + 1, 0], edge[i + 1, 1], 2.2), (edge[i, 0], edge[i, 1], 2.2)], "rocha", hexc("7a7770"))
    mb.cyl(420, -362, 2.2, 1.6, 9, "pintura", hexc("2fa84f"), 12, top="luz", top_col=hexc("7dff9e"))
    for k in range(7):
        gx_ = 262 + k * 44
        gy_ = -232
        for ox_, oy_ in ((-6, -4), (6, -4), (-6, 8), (6, 8)):
            mb.box(gx_ + ox_, gy_ + oy_, 1.5, 1.3, 1.3, 30, "pintura", "pintura", hexc("e05a2b"))
        mb.box(gx_, gy_ - 14, 31.5, 3.5, 58, 3.0, "pintura", "pintura", hexc("e05a2b"))
        mb.box(gx_, gy_ + 4, 34.5, 8, 9, 4.5, "pintura", "pintura", hexc("f2f0ea"))
    ship(mb, 350, -265, 0.0, 96, 17, "1f4e8c", rng, cargo=True)
    ship(mb, 450, -268, 0.0, 70, 14, "c0392b", rng, cargo=True)
    ship(mb, 545, -275, 0.0, 40, 10, "f2f0ea", rng, cargo=False)
    for k in range(9):
        bx_, by_ = rng.uniform(-260, 200), rng.uniform(-420, -260)
        sailboat(mb, bx_, by_, rng.uniform(0, 6.3), rng)
    for k in range(4):
        sailboat(mb, rng.uniform(-420, -330), rng.uniform(-330, -300), rng.uniform(0, 6.3), rng)
    # --- A mina: castelete, tapete rolante e camiões ----------------------------------
    m = L.MINE
    rimx, rimy = m["x"] + m["r"] + 8, m["y"] + 6
    zr = float(T.H(rimx, rimy))
    tower_lattice(mb, rimx, rimy, zr, 5, 2.5, 26, hexc("8a6e4b"), 6)
    mb.cyl(rimx, rimy, zr + 26, 3.2, 1.2, "metal", hexc("3a3a3a"), 16)
    cable(mb, (rimx, rimy, zr + 20), (m["x"] + 8, m["y"], m["floor"] + 6), 0.6, "metal", hexc("4b4f54"), 0, 1, 6)
    mb.box(rimx + 26, rimy - 4, zr - 2, 22, 14, 12, "chapa", None, hexc("b49a6a"))
    mb.gable(rimx + 26, rimy - 4, zr + 10, 22, 14, 3, "chapa", "chapa", hexc("b49a6a"), hexc("8f7a55"))
    for k in range(5):
        a = rng.uniform(0, 6.3)
        rr = m["r"] * rng.uniform(0.45, 0.9)
        tx_, ty_ = m["x"] + rr * math.cos(a), m["y"] + rr * math.sin(a)
        zt_ = float(T.H(tx_, ty_))
        mb.box(tx_, ty_, zt_ + 0.6, 7, 3.4, 2.4, "pintura", "pintura", hexc("f2b705"), a)
        mb.box(tx_, ty_, zt_, 6, 3.6, 0.9, "pintura", "pintura", hexc("2b2b2b"), a)
    mb.build()
    build_anomaly(T)
    build_procedural_arenas(T)
    build_spaceport(T)


def ship(mb, x, y, rot, length, beam, hull, rng, cargo=True):
    c, s = math.cos(rot), math.sin(rot)

    def P(u, v):
        return (x + u * c - v * s, y + u * s + v * c)
    outline = [P(-length / 2, -beam / 2), P(length / 2 - beam, -beam / 2), P(length / 2, 0), P(length / 2 - beam, beam / 2), P(-length / 2, beam / 2)]
    outline = [(p[0], p[1]) for p in outline]
    # Vertical: as coordenadas da planta são x, y; o navio está deitado ao longo de y (rot 0 = proa a norte).
    outline = [(x + (p[1] - y), y + (p[0] - x)) for p in outline]
    mb.prism(outline, -3.5, 3.2, "pintura", "madeira", hexc(hull), top_col=hexc("a7784f"))
    mb.box(x, y - length * 0.36, 3.2, beam * 0.8, length * 0.14, 9, "fachada", "cobertura", hexc("f4f4f2", 0.2))
    mb.cyl(x, y - length * 0.4, 12.2, 1.2, 4, "pintura", hexc("e2a33a"), 10)
    if cargo:
        cols = ["c7553d", "3d6fa8", "e0b13c", "6a9c5a", "d9d4c8", "2e8b8b"]
        for k in range(int(length * 0.5 / 6.4)):
            for j in range(int(beam / 2.6) - 1):
                for h in range(rng.randrange(1, 4)):
                    mb.box(x - beam / 2 + 1.6 + j * 2.6, y - length * 0.22 + k * 6.4, 3.2 + h * 2.6, 2.4, 6.0, 2.55, "chapa", "chapa", hexc(rng.choice(cols)))


def sailboat(mb, x, y, rot, rng):
    c, s = math.cos(rot), math.sin(rot)
    hull = [(x + u * c - v * s, y + u * s + v * c) for u, v in ((-4, -1.3), (3, -1.3), (5, 0), (3, 1.3), (-4, 1.3))]
    mb.prism(hull, -0.6, 0.6, "pintura", "madeira", hexc(rng.choice(["f6f6f4", "1f4e8c", "c0392b"])), top_col=hexc("b88a5a"))
    mb.cyl(x, y, 0.6, 0.12, 9, "metal", hexc("d0d4d8"), 6)
    sail = [(x - 3.2 * c, y - 3.2 * s, 1.4), (x, y, 1.4), (x, y, 9.4)]
    mb.face(sail, "tecido", hexc("fbfaf5"))
    mb.face(list(reversed(sail)), "tecido", hexc("fbfaf5"))


def floating_rock(mb, x, y, z, r, depth, rng, top="relva", top_col=None, seg=14):
    """Ilha flutuante: tampo plano com relva e um cone de rocha irregular por baixo."""
    rings = [(r, 0.0), (r * 0.92, -depth * 0.18), (r * 0.7, -depth * 0.45), (r * 0.38, -depth * 0.78), (r * 0.08, -depth)]
    jit = [rng.uniform(0.85, 1.12) for _ in range(seg)]
    prev = None
    for (rr, dz) in rings:
        ring = [(x + rr * jit[k] * math.cos(2 * math.pi * k / seg), y + rr * jit[k] * math.sin(2 * math.pi * k / seg), z + dz) for k in range(seg)]
        if prev is not None:
            for k in range(seg):
                kk = (k + 1) % seg
                mb.face([prev[kk], prev[k], ring[k], ring[kk]], "rocha", hexc("7b6f63"))
        prev = ring
    topr = [(x + r * jit[k] * math.cos(2 * math.pi * k / seg), y + r * jit[k] * math.sin(2 * math.pi * k / seg), z) for k in range(seg)]
    mb.face(topr, top, top_col or hexc("6f9a45"))


def build_anomaly(T):
    a = L.ANOMALY
    mb = MB("anomalia")
    rng = random.Random(42)
    busy = [(ar["x"], ar["y"], max(ar["corte"]) * ar["escala"] + 12) for ar in L.ARENAS if isinstance(ar["z"], (int, float)) and ar["z"] > 50]
    for k in range(34):
        for _ in range(20):
            ang = rng.uniform(0, 2 * math.pi)
            rr = a["r"] * math.sqrt(rng.uniform(0.02, 1.2))
            x, y = a["x"] + rr * math.cos(ang), a["y"] + rr * math.sin(ang)
            if all(math.hypot(x - bx, y - by) > br for bx, by, br in busy):
                break
        r = rng.uniform(3, 14) if k > 6 else rng.uniform(14, 22)
        z = a["floor"] + rng.uniform(25, 120)
        floating_rock(mb, x, y, z, r, r * rng.uniform(1.4, 2.2), rng, "relva", hexc(rng.choice(["6f9a45", "7aa64f", "eef2f6", "eef2f6"])))
        for t in range(int(r / 4)):
            SCATTER["pinheiro"].append((x + rng.uniform(-r * 0.6, r * 0.6), y + rng.uniform(-r * 0.6, r * 0.6), z, rng.random() * 6.3, rng.uniform(0.5, 0.9), 0))
        if k % 4 == 0:
            # Cascata que cai para cima: do chão da cratera até à ilha.
            z0 = float(T.H(x, y))
            mb.box(x + r * 0.5, y, z0, 2.6, 0.5, z - z0 - 0.5, "agua_cai" if False else "brilho", "brilho", hexc("bfefff"))
    for k in range(5):
        rr = a["r"] * (0.3 + 0.13 * k)
        zz = a["floor"] + 18 + 22 * k
        ring_in = ellipse(a["x"], a["y"], rr, rr, 64)
        ring_out = ellipse(a["x"], a["y"], rr + 1.2, rr + 1.2, 64)
        loft(mb, ring_in, ring_out, zz, zz, "neon", hexc("7ff0ff" if k % 2 else "c58bff"))
        loft(mb, ring_out, ring_in, zz - 0.01, zz - 0.01, "neon", hexc("7ff0ff" if k % 2 else "c58bff"))
    for k in range(40):
        ang = rng.uniform(0, 2 * math.pi)
        rr = a["r"] * math.sqrt(rng.uniform(0, 0.8))
        x, y = a["x"] + rr * math.cos(ang), a["y"] + rr * math.sin(ang)
        z0 = float(T.H(x, y))
        mb.cone(x, y, z0 - 0.5, rng.uniform(0.8, 2.2), rng.uniform(3, 8), "neon", hexc(rng.choice(["7ff0ff", "c58bff", "9dfcff"])), 6)
    # As ilhas por baixo das arenas que flutuam (e o Santuário, escuro, com o anel do eclipse).
    for ar in L.ARENAS:
        if not isinstance(ar["z"], (int, float)) or ar["z"] < 50 or ar["id"] in ("aurora", "coroa", "siege_espaco", "siege_ilhas"):
            continue
        cw, cd = ar["corte"]
        r = max(cw, cd) * ar["escala"] * 0.95
        if ar["id"] == "santuario":
            floating_rock(mb, ar["x"], ar["y"], ar["z"] - 0.4, r, r * 1.6, rng, "betao", hexc("2b2633"))
            for k in range(6):
                ang = 2 * math.pi * k / 6
                mb.box(ar["x"] + r * 0.85 * math.cos(ang), ar["y"] + r * 0.85 * math.sin(ang), ar["z"], 2.2, 2.2, 16, "rocha", "neon", hexc("1d1a24"), ang, top_col=hexc("ff3355"))
            inner = [(ar["x"] + 26 * math.cos(t), ar["y"] + 26 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 48, endpoint=False)]
            for k in range(48):
                p, q = inner[k], inner[(k + 1) % 48]
                cable(mb, (p[0], p[1], ar["z"] + 60), (q[0], q[1], ar["z"] + 60), 1.6, "neon", hexc("ff5577"), 0, 1, 6)
        elif ar["id"] == "estufa":
            floating_rock(mb, ar["x"], ar["y"], ar["z"] - 0.4, r, r * 1.8, rng, "relva", hexc("6f9a45"))
            # Cúpula geodésica: só os caixilhos.
            for k in range(16):
                ang = 2 * math.pi * k / 16
                pts = [(ar["x"] + r * 0.9 * math.cos(t) * math.cos(ang), ar["y"] + r * 0.9 * math.cos(t) * math.sin(ang), ar["z"] + r * 0.6 * math.sin(t)) for t in np.linspace(0, math.pi / 2, 7)]
                for i in range(len(pts) - 1):
                    cable(mb, pts[i], pts[i + 1], 0.25, "metal", hexc("eef2f2"), 0, 1, 5)
            for zz in (0.25, 0.5):
                ring = ellipse(ar["x"], ar["y"], r * 0.9 * math.cos(zz * math.pi), r * 0.9 * math.cos(zz * math.pi), 32)
                for k in range(32):
                    p, q = ring[k], ring[(k + 1) % 32]
                    cable(mb, (p[0], p[1], ar["z"] + r * 0.6 * math.sin(zz * math.pi)), (q[0], q[1], ar["z"] + r * 0.6 * math.sin(zz * math.pi)), 0.2, "metal", hexc("eef2f2"), 0, 1, 4)
        else:
            floating_rock(mb, ar["x"], ar["y"], ar["z"] - 2.4, r, r * 1.7, rng, "relva", hexc("6f9a45"))
    mb.build()


def near_road(T, x, y, margin):
    for r in T.roads:
        P = r["pts"]
        if not (P[:, 0].min() - 40 < x < P[:, 0].max() + 40 and P[:, 1].min() - 40 < y < P[:, 1].max() + 40):
            continue
        d, _, _ = poly_dist(np.array([x]), np.array([y]), P[:, :2])
        if d[0] < r["w"] * 0.5 + margin:
            return True
    return False


def rocket(mb, x, y, z, h, rng, body="f4f4f2", band="1d1d1d"):
    r = h * 0.075
    for k in range(6):
        mb.cyl(x, y, z + h * 0.7 * k / 6, r, h * 0.7 / 6, "pintura", hexc(band if k in (1, 4) else body), 18)
    mb.cyl(x, y, z + h * 0.7, r, h * 0.14, "pintura", hexc(body), 18, r1=r * 0.9)
    mb.cone(x, y, z + h * 0.84, r * 0.9, h * 0.16, "pintura", hexc("e05a2b"), 18)
    for ang in (0, math.pi / 2, math.pi, 3 * math.pi / 2):
        bx, by = x + (r + r * 0.45) * math.cos(ang), y + (r + r * 0.45) * math.sin(ang)
        mb.cyl(bx, by, z, r * 0.45, h * 0.36, "pintura", hexc(body), 10)
        mb.cone(bx, by, z + h * 0.36, r * 0.45, h * 0.06, "pintura", hexc("e05a2b"), 10)
        mb.prism(rect(x + r * math.cos(ang + math.pi / 4), y + r * math.sin(ang + math.pi / 4), 0.4, r * 0.9, ang + math.pi / 4), z, z + h * 0.1, "pintura", "pintura", hexc(band))


def build_spaceport(T):
    """O Porto Espacial: três rampas com foguetes (uma por mapa do espaço), o edifício de montagem,
    o controlo da missão com antenas e um foguete a descolar com o rasto de fumo."""
    sp = L.SPACEPORT
    mb = MB("porto_espacial")
    rng = random.Random(77)
    for k, (aid, x, y) in enumerate(sp["rampas"]):
        z = float(T.H(x, y)) + 0.1
        mb.cyl(x, y, z - 2, 17, 2.4, "betao", hexc("c9c4ba"), 32, top="passeio", top_col=hexc("d6d1c6"))
        mb.box(x, y - 14, z + 0.35, 6, 16, 0.1, "pintura", "pintura", hexc("2b2b2b"))
        for ang in range(8):
            a0 = 2 * math.pi * ang / 8
            mb.box(x + 14.5 * math.cos(a0), y + 14.5 * math.sin(a0), z + 0.4, 2.2, 0.5, 0.15, "pintura", "pintura", hexc("f2c230"), a0)
        tower_lattice(mb, x + 9, y + 2, z + 0.4, 2.6, 2.2, 52, hexc("c0392b"), 9)
        for zz in (18, 34, 46):
            mb.box(x + 5.5, y + 2, z + zz, 7, 1.4, 1.2, "metal", "metal", hexc("9aa0a6"))
        if k != 0:
            rocket(mb, x, y, z + 0.4, 46 if k == 1 else 38, rng, "f4f4f2", "1d1d1d" if k == 1 else "2f6fb3")
        # Uma faixa com a cor do mapa do espaço a que a rampa leva.
        mb.cyl(x, y, z + 0.42, 17.5, 0.05, "neon", hexc(("7ff0ff", "c58bff", "ffb020")[k]), 40)
    # O foguete da primeira rampa vai no ar: chama, fumo e o rasto até ao chão.
    aid, x, y = sp["rampas"][0]
    z0 = float(T.H(x, y))
    zr = z0 + 150
    rocket(mb, x - 6, y + 4, zr, 46, rng)
    mb.cone(x - 6, y + 4, zr + 0.2, 3.6, -16, "brilho", hexc("ffb347"), 14)
    # O rasto: um tubo de fumo com bojos, largo em baixo (a nuvem da descolagem) e fino em cima.
    rings = 48
    seg = 14
    prev = None
    for k in range(rings + 1):
        t = k / rings
        cx_ = x - 6 * t
        cy_ = y + 4 * t
        zz = z0 + 1 + (zr - 17 - z0) * t
        base = 2.0 + 9.0 * (1 - t) ** 3
        ring = []
        for j in range(seg):
            ang = 2 * math.pi * j / seg
            bump = 1 + 0.22 * math.sin(3 * ang + k * 0.9) + 0.12 * math.sin(7 * ang - k * 1.7)
            rr = base * bump
            ring.append((cx_ + rr * math.cos(ang), cy_ + rr * math.sin(ang), zz + 1.2 * math.sin(5 * ang + k)))
        if prev is not None:
            for j in range(seg):
                jj = (j + 1) % seg
                mb.face([prev[j], prev[jj], ring[jj], ring[j]], "fumo", hexc("efeeea"))
        prev = ring
    # Edifício de montagem (com as portas altas) e o controlo da missão.
    vx, vy = sp["montagem"]
    zv = float(T.H(vx, vy)) + 0.1
    mb.box(vx, vy, zv - 2, 46, 34, 58, "parede", "cobertura", hexc("eeeeec"), top_col=hexc("8d9399"))
    mb.box(vx, vy - 17.05, zv, 14, 0.2, 50, "pintura", "pintura", hexc("6f7a85"))
    mb.box(vx + 16, vy - 17.06, zv + 30, 10, 0.2, 14, "pintura", "pintura", hexc("2f6fb3"))
    cx, cy = sp["controlo"]
    zc = float(T.H(cx, cy)) + 0.1
    mb.box(cx, cy, zc - 2, 30, 18, 9, "fachada", "cobertura", hexc("f2f2f0", 0.4), top_col=hexc("9aa0a6"))
    for ox in (-24, -36):
        zz = float(T.H(cx + ox, cy + 8))
        mb.cyl(cx + ox, cy + 8, zz, 0.7, 7, "metal", hexc("cfd4d8"), 8)
        panel(mb, (cx + ox, cy + 8, zz + 9), (0.3, -0.5, 0.8), 9, 9, "pintura", hexc("f4f4f2"), 0.3)
    for k in range(4):
        b_tank(mb, cx + 22 + (k % 2) * 9, cy - 8 + (k // 2) * 9, zc, 3.6, 0.1, "f4f4f2")
        mb.dome(cx + 22 + (k % 2) * 9, cy - 8 + (k // 2) * 9, zc + 3.6, 3.6, "pintura", hexc("f4f4f2"), 14, 4, 1.0)
    # Os caminhos de gravilha do edifício às rampas.
    for k, (aid, x, y) in enumerate(sp["rampas"]):
        start = (vx - 12 + k * 12, vy - 24)
        line = resample([start, ((start[0] + x) / 2, (start[1] + y + 17) / 2), (x, y + 17)], 2.0)
        mb.ribbon(line, T.H(line[:, 0], line[:, 1]) + 0.12, 4.5, 4.5, "passeio", hexc("bdb6a8"))
    mb.build()


def brick_castle(mb, x, y, z, w, d, h, team, rot=0.0):
    col = hexc(team)
    mb.box(x, y, z - 1, w, d, h + 1, "parede", "betao", col, rot, top_col=hexc("d9d6cf"))
    c, s = math.cos(rot), math.sin(rot)
    for ox, oy in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)):
        tx, ty = x + ox * c - oy * s, y + ox * s + oy * c
        mb.cyl(tx, ty, z - 1, 2.4, h + 5, "parede", col, 12, top="pintura", top_col=hexc("f2f0ea"))
        mb.cone(tx, ty, z + h + 4, 3.0, 4.5, "telha", col, 12)
    n = int(w / 1.6)
    for k in range(n):
        if k % 2 == 0:
            u = -w / 2 + (k + 0.5) * w / n
            for v in (-d / 2, d / 2):
                mb.box(x + u * c - v * s, y + u * s + v * c, z + h, 1.2, 1.0, 1.2, "parede", "parede", col, rot)
    mb.cyl(x, y, z + h, 3.6, 3.0, "brilho", hexc("7ff0ff"), 16)


def build_procedural_arenas(T):
    mb = MB("arenas_proc")
    for a in L.ARENAS:
        if not a["peca"].startswith("proc:"):
            continue
        x, y, k = a["x"], a["y"], a["escala"]
        z = float(T.H(x, y)) + 0.15
        cw, cd = a["corte"][0] * k, a["corte"][1] * k
        if a["id"] == "siege_arena":
            # A Cidadela: forte em estrela, praça ao meio e os dois castelos de tijolos.
            star = []
            for i in range(10):
                ang = 2 * math.pi * i / 10 + math.pi / 10
                rr = cw * (1.15 if i % 2 == 0 else 0.82)
                star.append((x + rr * math.cos(ang), y + rr * 0.8 * math.sin(ang)))
            inner = [(x + (p[0] - x) * 0.9, y + (p[1] - y) * 0.9) for p in star]
            loft(mb, inner, star, z + 7, z + 7, "betao", hexc("b5ab98"))
            for i in range(10):
                mb.wall(star[i], star[(i + 1) % 10], z - 3, z + 7, "betao", hexc("a89e8a"))
                mb.wall(inner[(i + 1) % 10], inner[i], z - 1, z + 7, "betao", hexc("c2b8a5"))
            mb.face([(p[0], p[1], z + 0.05) for p in inner], "passeio", hexc("cfc6b4"))
            brick_castle(mb, x - cw * 0.48, y, z, 12, 16, 9, "3b6fe0")
            brick_castle(mb, x + cw * 0.48, y, z, 12, 16, 9, "e04b3a")
            mb.box(x, y, z + 0.06, cw * 0.5, cd * 0.7, 0.1, "pintura", "pintura", hexc("6fbfae"))
        else:
            # O Posto Tático: blocos cinzentos em três corredores, com os castelos nas pontas.
            mb.box(x, y, z - 1, cw * 2, cd * 2, 1.1, "betao", "passeio", hexc("8f8d86"), top_col=hexc("9b988f"))
            for lane in (-0.5, 0.5):
                mb.box(x, y + lane * cd, z + 0.1, cw * 1.2, 1.6, 4.5, "betao", "betao", hexc("5f6368"))
            for lane in (-0.92, 0.0, 0.92):
                strip = np.column_stack([np.linspace(x - cw * 0.75, x + cw * 0.75, 20), np.full(20, y + lane * cd * 0.62)])
                mb.ribbon(strip, np.full(20, z + 0.12), 0.35, 0.35, "marca", hexc("f2c230"))
            for i in range(10):
                rx = x + (i - 4.5) * cw * 0.18
                for j in (-0.8, 0.0, 0.8):
                    if (i + int(j * 5)) % 3 == 0:
                        mb.box(rx, y + j * cd * 0.9, z + 0.1, 2.0, 5, 3, "betao", "betao", hexc("74787d"))
            brick_castle(mb, x - cw * 0.85, y, z, 10, 14, 8, "3b6fe0")
            brick_castle(mb, x + cw * 0.85, y, z, 10, 14, 8, "e04b3a")
    mb.build()


# ======================================================================================
# As arenas do jogo e os robôs, importados dos .glb
# ======================================================================================
def piece_path(name):
    if name.startswith("art:"):
        return ROOT / "art" / "worlds" / (name[4:] + ".glb")
    if name == "nexus":
        return ROOT / "assets" / "nexus" / "nexus.glb"
    return QA / "mundos" / (name + ".glb")


def import_glb(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    new = [o for o in bpy.data.objects if o not in before]
    meshes = []
    for o in new:
        if o.type == "MESH":
            o.data = o.data.copy() if o.data.users > 1 else o.data
            o.data.transform(o.matrix_world)
            o.parent = None
            o.matrix_world = Matrix.Identity(4)
            meshes.append(o)
    for o in new:
        if o.type != "MESH":
            bpy.data.objects.remove(o)
    for o in meshes:
        for c in list(o.users_collection):
            c.objects.unlink(o)
    return meshes


def crop(ob, hx, hy, zmin=None):
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    kill = [f for f in bm.faces if any(abs(v.co.x) > hx or abs(v.co.y) > hy or (zmin is not None and v.co.z < zmin) for v in f.verts)]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.to_mesh(me)
    bm.free()
    return len(me.polygons)


# As peças do Castle Siege levam textura no jogo; no .glb algumas cores vêm quase pretas.
PIECE_COLORS = {"turf": "6f9a45", "earth": "7a5a3c", "rock": "8a8378", "rock2": "7b7468", "terreno": "6f9a45",
                "path": "c2a878", "sand": "d9c48f", "moss": "5c7f3a", "grass": "6f9a45", "stone": "9a948a",
                "stone_dark": "6e6a63", "wood": "9a7652", "wood_dark": "6e5238", "crate": "a07a50", "leaf": "4f8a3a",
                "leaf2": "6aa04a", "regolith": "8d8a84", "aster": "6f6a66", "aster2": "5f5a57"}


def fix_dark_material(m):
    if m is None or not m.use_nodes:
        return
    key = m.name.split(".")[0]
    bs = m.node_tree.nodes.get("Principled BSDF")
    if bs is None or key not in PIECE_COLORS or bs.inputs["Base Color"].is_linked:
        return
    c = bs.inputs["Base Color"].default_value
    if 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2] < 0.03:
        bs.inputs["Base Color"].default_value = hexc(PIECE_COLORS[key])


def arena_z(T, a):
    z = a["z"]
    if isinstance(z, (int, float)):
        return float(z)
    if z == "chao":
        return float(T.H(a["x"], a["y"])) + 0.1
    if z == "mina":
        return float(L.MINE["floor"]) + 0.3
    if z == "espaco":
        return float(T.H(a["x"], a["y"])) + 0.1
    if z.startswith("torre"):
        return float(T.H(a["x"], a["y"])) + float(z.split(":")[1])
    raise ValueError(z)


def build_arenas(T):
    col = bpy.data.collections.new("arenas")
    bpy.context.scene.collection.children.link(col)
    world_mat = MAT["mundo"]()
    for a in L.ARENAS:
        if a["peca"].startswith("proc:") or a["z"] == "espaco":
            continue
        name = a["noite"] if NIGHT else a["peca"]
        path = piece_path(name)
        if not path.exists():
            log("falta a peça", path)
            continue
        obs = import_glb(path)
        hx, hy = a["corte"]
        keep = []
        for o in obs:
            base = o.name.split(".")[0]
            # Fora: as malhas só de colisão e o teto do pavilhão de treino (vê-se o interior, como numa maquete).
            if base.startswith(("colisao", "guarda")) or "colonly" in base or base in ("Cube", "teto"):
                bpy.data.objects.remove(o)
                continue
            for m in o.data.materials:
                fix_dark_material(m)
            if o.data.color_attributes.get("Color") is not None:
                o.data.materials.clear()
                o.data.materials.append(world_mat)
                o.data.polygons.foreach_set("material_index", np.zeros(len(o.data.polygons), np.int32))
            zmin = -3.0 if name.startswith(("cidade",)) else None
            if crop(o, hx, hy, zmin) == 0:
                bpy.data.objects.remove(o)
                continue
            keep.append(o)
        root = bpy.data.objects.new("arena_" + a["id"], None)
        col.objects.link(root)
        root.location = (a["x"], a["y"], arena_z(T, a))
        root.rotation_euler = (0, 0, math.radians(a["rot"]))
        root.scale = (a["escala"],) * 3
        for o in keep:
            col.objects.link(o)
            o.parent = root
        log("arena", a["id"], name, len(keep), "objetos")


ROBOT_SCALE = 5.0
_ROBOT_DATA = {}


def robot_mesh(skin):
    if skin in _ROBOT_DATA:
        return _ROBOT_DATA[skin]
    path = QA / "robos" / ("%s.glb" % skin)
    if not path.exists():
        return None
    obs = import_glb(path)
    for o in obs[1:]:
        pass
    me = bpy.data.meshes.new("robo_%s" % skin)
    bm = bmesh.new()
    for o in obs:
        bm.from_mesh(o.data)
    bm.to_mesh(me)
    bm.free()
    me.color_attributes.active_color_index = 0
    for o in obs:
        bpy.data.objects.remove(o)
    me.materials.append(MAT["mundo"]())
    me.polygons.foreach_set("material_index", np.zeros(len(me.polygons), np.int32))
    _ROBOT_DATA[skin] = me
    return me


def place_robot(skin, x, y, z, yaw, ring, coll, scale=ROBOT_SCALE):
    me = robot_mesh(skin)
    if me is None:
        log("falta o robô", skin)
        return
    ob = bpy.data.objects.new("robo_%d" % skin, me)
    coll.objects.link(ob)
    ob.location = (x, y, z + 0.9)
    ob.rotation_euler = (0, 0, yaw)
    ob.scale = (scale,) * 3
    PEDESTALS.append((x, y, z, ring, scale))


PEDESTALS = []


def build_robots(T):
    coll = bpy.data.collections.new("rivais")
    bpy.context.scene.collection.children.link(coll)
    face = math.pi  # virados para sul (para a câmara)
    rng = random.Random(5)
    for a in L.ARENAS:
        if "boss" not in a:
            continue
        bosses = [a["hard"] if NIGHT else a["boss"]]
        if "boss2" in a:
            bosses.append(a["hard2"] if NIGHT else a["boss2"])
        z = arena_z(T, a) + 0.6 * a["escala"]
        if a["z"] == "espaco":
            x, y = a["x"] + 16, a["y"] + 20
            place_robot(bosses[0], x, y, float(T.H(x, y)), face, "ffb020", coll)
            continue
        for k, b in enumerate(bosses):
            off = (k - (len(bosses) - 1) / 2) * 9
            c, s = math.cos(math.radians(a["rot"])), math.sin(math.radians(a["rot"]))
            place_robot(b, a["x"] + off * c, a["y"] + off * s, z, face + rng.uniform(-0.3, 0.3), "ffb020", coll)
    # Os rivais das missões, em roda nas praças dos bairros.
    groups = {}
    for skin, band in L.CITY_RIVALS.items():
        groups.setdefault(L.BAND_PLACE[band], []).append(skin)
    for skin, place in L.FILLER_RIVALS.items():
        groups.setdefault(place, []).append(skin)
    for place, skins in groups.items():
        cx, cy = L.place(place)
        n = len(skins)
        for k, skin in enumerate(skins):
            ang = math.pi * (0.15 + 0.7 * (k + 0.5) / n) + math.pi
            rr = max(10 + 2.2 * n, {"Estufa": 24, "Observatório": 14, "Praça do Sol": 14}.get(place, 0))
            x, y = cx + rr * math.cos(ang) * 1.1, cy + rr * math.sin(ang) * 0.7 + 4
            place_robot(skin, x, y, float(T.H(x, y)), face + rng.uniform(-0.4, 0.4), "ff4d3d", coll)
    for skin, place in (L.CAST_NIGHT if NIGHT else L.CAST).items():
        cx, cy = L.place(place)
        x, y = cx + 4, cy - 14
        place_robot(skin, x, y, float(T.H(x, y)), face, "37d0ff", coll)
    # Os pedestais: disco escuro com o anel aceso (laranja: chefe; vermelho: missão; azul: amigos).
    mb = MB("pedestais")
    for x, y, z, ring, sc in PEDESTALS:
        r = 0.9 * sc
        mb.cyl(x, y, z - 1.0, r, 1.9, "metal", hexc("2b2f36"), 24, top="metal", top_col=hexc("3a3f46"))
        inner = ellipse(x, y, r * 0.86, r * 0.86, 32)
        outer = ellipse(x, y, r * 1.02, r * 1.02, 32)
        loft(mb, inner, outer, z + 0.92, z + 0.92, "neon", hexc(ring))
    mb.build()
    log("robôs", len(PEDESTALS))


# ======================================================================================
# Protótipos (árvores, carros, candeeiros) e o espalhamento por instâncias
# ======================================================================================
def part_object(name, build, palette, scale=1.0):
    import robot_kit as rk
    p = rk.Part(name)
    build(p)
    obs = []
    for role, me in p.meshes.items():
        me.materials.append(_role_mat(role, palette))
        obs.append(me)
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    for m in obs:
        bm.from_mesh(m)
    bmesh.ops.scale(bm, vec=(scale, scale, scale), verts=bm.verts)
    bm.to_mesh(me)
    bm.free()
    for m in obs:
        me.materials.append(m.materials[0])
    # Os índices de material: cada malha de papel trouxe o seu (0); reatribui pela ordem.
    k0 = 0
    idx = []
    for i, m in enumerate(obs):
        idx += [i] * len(m.polygons)
        k0 += len(m.polygons)
    me.polygons.foreach_set("material_index", np.array(idx, np.int32))
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    for m in obs:
        bpy.data.meshes.remove(m)
    return me


_ROLE_MATS = {}


def _role_mat(role, palette):
    key = (role, palette.get(role, "888888"))
    if key not in _ROLE_MATS:
        nd = _Nodes("p_%s_%s" % key)
        col = hexc(key[1])
        emit = role in ("glow", "screen")
        b = nd.bsdf(**{"Base Color": col, "Roughness": 0.8 if role not in ("metal",) else 0.35, "Metallic": 0.8 if role == "metal" else 0.0,
                       "Emission Color": col, "Emission Strength": (4.0 if NIGHT else 1.0) if emit else 0.0})
        _ROLE_MATS[key] = nd.done(b.outputs[0])
    return _ROLE_MATS[key]


def mb_mesh(mb):
    ob = mb.build()
    me = ob.data
    bpy.data.objects.remove(ob)
    return me


def car_proto(colr, kind="carro"):
    mb = MB("proto_carro_" + colr)
    body = hexc(colr)
    if kind == "carro":
        mb.box(0, 0, 0.35, 4.4, 1.85, 0.75, "pintura", "pintura", body)
        mb.box(-0.2, 0, 1.1, 2.4, 1.6, 0.62, "vidro", "pintura", hexc("2a3340"), top_col=body)
    else:
        mb.box(0, 0, 0.35, 11.5, 2.5, 2.7, "pintura", "pintura", body)
        mb.box(0, 0, 1.6, 11.6, 2.55, 0.9, "vidro", None, hexc("2a3340"))
    for ox in (-1.35, 1.35) if kind == "carro" else (-4, 3.8):
        for oy in (-0.85, 0.85) if kind == "carro" else (-1.2, 1.2):
            mb.cyl(ox, oy, 0.0, 0.36, 0.0001, "pintura", hexc("151515"), 8)
    mb.box(2.2 if kind == "carro" else 5.76, 0, 0.6, 0.06, 1.4, 0.2, "luz", "luz", hexc("fff2c8"))
    mb.box(-2.2 if kind == "carro" else -5.76, 0, 0.6, 0.06, 1.4, 0.2, "neon", "neon", hexc("ff2a2a"))
    return mb_mesh(mb)


def lamp_proto():
    mb = MB("proto_candeeiro")
    mb.cyl(0, 0, 0, 0.12, 6.5, "metal", hexc("4a5056"), 6)
    mb.box(0.6, 0, 6.4, 1.4, 0.3, 0.15, "metal", "metal", hexc("4a5056"))
    mb.box(1.2, 0, 6.2, 0.6, 0.35, 0.2, "luz", "luz", hexc("ffe7b0"))
    return mb_mesh(mb)


def palm_proto():
    mb = MB("proto_palmeira")
    pts = [(0, 0, 0), (0.3, 0, 3), (0.8, 0, 6), (1.4, 0, 8.5)]
    for i in range(len(pts) - 1):
        cable(mb, pts[i], pts[i + 1], 0.28 - 0.04 * i, "madeira", hexc("8a6a48"), 0, 1, 6)
    top = Vector(pts[-1])
    for k in range(8):
        ang = 2 * math.pi * k / 8
        tip = top + Vector((math.cos(ang) * 3.4, math.sin(ang) * 3.4, -1.4))
        mid = top + Vector((math.cos(ang) * 1.7, math.sin(ang) * 1.7, 0.4))
        side = Vector((-math.sin(ang), math.cos(ang), 0)) * 0.6
        mb.face([tuple(top), tuple(mid + side), tuple(tip), tuple(mid - side)], "folha", hexc("4f8f3a"))
        mb.face([tuple(top), tuple(mid - side), tuple(tip), tuple(mid + side)], "folha", hexc("4f8f3a"))
    return mb_mesh(mb)


TREE_PAL = {"trim": "6b4f35", "leaf": "3f6f2c", "leaf2": "5c8f3a", "hazard": "e86a8a", "shell": "4b6b34", "label": "7aa64f", "dark": "3b2e22"}
PINE_PAL = {"trim": "5e4632", "leaf": "2f5a36", "leaf2": "3f7044", "shell": "35593a", "label": "4c7c48", "dark": "3b2e22"}


def make_protos():
    import nature_parts as nat
    protos = {"arvore": [], "pinheiro": [], "arbusto": [], "carro": [], "candeeiro": [], "palmeira": []}
    for i in range(4):
        protos["arvore"].append(part_object("arvore_%d" % i, lambda p, s=i: nat.broadleaf(p, 51 + s * 13, 1.1 + s * 0.2), TREE_PAL, 3.0))
        protos["pinheiro"].append(part_object("pinheiro_%d" % i, lambda p, s=i: nat.conifer(p, 3 + s, 1.2 + s * 0.25), PINE_PAL, 3.2))
    for i in range(2):
        protos["arbusto"].append(part_object("arbusto_%d" % i, lambda p, s=i: nat.shrub(p, 71 + s * 5, 1.0 + s * 0.3), TREE_PAL, 2.2))
    for c in CAR_COLORS:
        protos["carro"].append(car_proto(c))
    protos["carro"].append(car_proto("f2c14e", "autocarro"))
    protos["candeeiro"].append(lamp_proto())
    protos["palmeira"].append(palm_proto())
    return protos


def scatter_all(T):
    protos = make_protos()
    hidden = bpy.data.collections.new("prototipos")
    bpy.context.scene.collection.children.link(hidden)
    bpy.context.view_layer.layer_collection.children[hidden.name].exclude = True
    for kind, items in SCATTER.items():
        if not items or not protos.get(kind):
            continue
        sub = bpy.data.collections.new("proto_" + kind)
        hidden.children.link(sub)
        for i, me in enumerate(protos[kind]):
            ob = bpy.data.objects.new("%s_%02d" % (kind, i), me)
            sub.objects.link(ob)
        pts = np.array([it[:3] for it in items], np.float32)
        me = bpy.data.meshes.new("pontos_" + kind)
        me.vertices.add(len(pts))
        me.vertices.foreach_set("co", pts.reshape(-1))
        rot = me.attributes.new("rot", "FLOAT", "POINT")
        rot.data.foreach_set("value", np.array([it[3] for it in items], np.float32))
        esc = me.attributes.new("esc", "FLOAT", "POINT")
        esc.data.foreach_set("value", np.array([it[4] for it in items], np.float32))
        var = me.attributes.new("var", "INT", "POINT")
        n = len(protos[kind])
        rng = np.random.default_rng(len(items))
        vv = np.array([it[5] if kind == "carro" else rng.integers(0, n) for it in items], np.int32)
        if kind == "carro":
            vv = np.where(rng.random(len(vv)) < 0.05, n - 1, vv % (n - 1))
        var.data.foreach_set("value", vv)
        ob = bpy.data.objects.new("espalha_" + kind, me)
        bpy.context.scene.collection.objects.link(ob)
        mod = ob.modifiers.new("instancias", "NODES")
        mod.node_group = instancer(sub)
        log("espalhados", kind, len(items))


def instancer(coll):
    ng = bpy.data.node_groups.new("inst_" + coll.name, "GeometryNodeTree")
    ng.interface.new_socket(name="Geometry", in_out="INPUT", socket_type="NodeSocketGeometry")
    ng.interface.new_socket(name="Geometry", in_out="OUTPUT", socket_type="NodeSocketGeometry")
    nodes, links = ng.nodes, ng.links
    gi = nodes.new("NodeGroupInput")
    go = nodes.new("NodeGroupOutput")
    m2p = nodes.new("GeometryNodeMeshToPoints")
    links.new(gi.outputs[0], m2p.inputs["Mesh"])
    ci = nodes.new("GeometryNodeCollectionInfo")
    ci.inputs["Collection"].default_value = coll
    for key in ("Separate Children", "Reset Children"):
        if key in ci.inputs:
            ci.inputs[key].default_value = True
    if hasattr(ci, "transform_space"):
        ci.transform_space = "ORIGINAL"
    iop = nodes.new("GeometryNodeInstanceOnPoints")
    links.new(m2p.outputs[0], iop.inputs["Points"])
    links.new(ci.outputs[0], iop.inputs["Instance"])
    iop.inputs["Pick Instance"].default_value = True
    na_var = nodes.new("GeometryNodeInputNamedAttribute")
    na_var.data_type = "INT"
    na_var.inputs["Name"].default_value = "var"
    links.new(na_var.outputs["Attribute"], iop.inputs["Instance Index"])
    na_rot = nodes.new("GeometryNodeInputNamedAttribute")
    na_rot.data_type = "FLOAT"
    na_rot.inputs["Name"].default_value = "rot"
    comb = nodes.new("ShaderNodeCombineXYZ")
    links.new(na_rot.outputs["Attribute"], comb.inputs["Z"])
    links.new(comb.outputs[0], iop.inputs["Rotation"])
    na_esc = nodes.new("GeometryNodeInputNamedAttribute")
    na_esc.data_type = "FLOAT"
    na_esc.inputs["Name"].default_value = "esc"
    links.new(na_esc.outputs["Attribute"], iop.inputs["Scale"])
    links.new(iop.outputs[0], go.inputs[0])
    return ng


def nature(T):
    """Florestas, matas nas encostas, pinheiros até à neve, palmeiras na Marginal e arbustos."""
    rng = np.random.default_rng(3)
    n = 60000
    x = rng.uniform(-L.HALF + 4, L.HALF - 4, n)
    y = rng.uniform(-L.HALF + 4, L.HALF - 4, n)
    h = T.H(x, y)
    fm = forest_mask(x, y)
    keep = (h > 1.5) & (rng.random(n) < fm * 0.9)
    # Árvores soltas pelo campo e pinheiros nas encostas abaixo da neve.
    loose = (h > 2.0) & (h < L.SNOW_LINE - 10) & (rng.random(n) < 0.05) & (fields_mask(x, y) < 0.3)
    slope_pines = (h > 35) & (h < L.SNOW_LINE + 5) & (rng.random(n) < 0.18)
    sel = keep | loose | slope_pines
    x, y, h = x[sel], y[sel], h[sel]
    pines = slope_pines[sel] | (y > 250)
    # Fora das estradas, do rio, das zonas urbanas, das arenas e dos marcos.
    ok = np.ones(len(x), bool)
    for r in T.roads:
        d, _, _ = poly_dist(x, y, r["pts"][:, :2])
        ok &= d > r["w"] * 0.5 + 3
    d, _, _ = poly_dist(x, y, T.river[:, :2])
    ok &= d > T.river[:, 2].max() * 0.5 + 3
    d, _, _ = poly_dist(x, y, T.rail["pts"][:, :2])
    ok &= d > 6
    for _, _, x0, y0, x1, y1, _, _ in L.DISTRICTS:
        ok &= ~((x > x0 - 6) & (x < x1 + 6) & (y > y0 - 6) & (y < y1 + 6))
    for a in L.ARENAS:
        if a["z"] in ("chao", "mina") or str(a["z"]).startswith("torre"):
            ok &= np.hypot(x - a["x"], y - a["y"]) > max(a["corte"]) * a["escala"] + 8
    for name, r in PLACE_SIZE.items():
        px_, py_ = L.place(name)
        ok &= np.hypot(x - px_, y - py_) > r + 4
    an = L.ANOMALY
    ok &= np.hypot(x - an["x"], y - an["y"]) > an["r"] * 0.95
    ok &= np.hypot(x - L.MINE["x"], y - L.MINE["y"]) > L.MINE["r"] * 1.7
    for i in np.where(ok)[0]:
        kind = "pinheiro" if pines[i] else "arvore"
        SCATTER[kind].append((x[i], y[i], h[i] - 0.2, float(rng.uniform(0, 6.3)), float(rng.uniform(0.7, 1.25)), 0))
    # Palmeiras ao longo da Marginal.
    marg = next(r for r in T.roads if r["nome"] == "Marginal")
    P = marg["pts"][:, :2]
    _, nrm = polyline_frames(P)
    for i in range(0, len(P), 7):
        q = P[i] - nrm[i] * (marg["w"] * 0.5 + 4)
        if -260 < q[0] < 230:
            SCATTER["palmeira"].append((q[0], q[1], float(T.H(q[0], q[1])), float(rng.uniform(0, 6.3)), float(rng.uniform(0.9, 1.2)), 0))
    log("natureza", {k: len(v) for k, v in SCATTER.items()})


def build_clouds(T):
    import nature_parts as nat
    rng = random.Random(9)
    protos = [part_object("nuvem_%d" % i, lambda p, s=i: nat.cumulus(p, 61 + s * 7, 1.0 + s * 0.3), {"cloud": "f4f6f9"}, 1.0) for i in range(4)]
    cmat = MAT["nuvem"]()
    for me in protos:
        me.materials.clear()
        me.materials.append(cmat)
    coll = bpy.data.collections.new("nuvens")
    bpy.context.scene.collection.children.link(coll)
    keep_clear = [(0, 0, 430)]  # o miolo da cidade fica à vista
    placed = 0
    for _ in range(800):
        x, y = rng.uniform(-620, 620), rng.uniform(-560, 620)
        if any(math.hypot(x - cx, y - cy) < r for cx, cy, r in keep_clear):
            continue
        ob = bpy.data.objects.new("nuvem", rng.choice(protos))
        coll.objects.link(ob)
        s = rng.uniform(9, 16)
        ob.location = (x, y, rng.uniform(*L.CLOUD_LAYER))
        ob.rotation_euler = (0, 0, rng.uniform(0, 6.3))
        ob.scale = (s, s * rng.uniform(0.8, 1.1), s * rng.uniform(0.7, 0.9))
        ob.visible_shadow = True
        placed += 1
        if placed >= 16:
            break
    log("nuvens", placed)


# ======================================================================================
# Montagem
# ======================================================================================
def build_scene(stages):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MB.FITAS.clear()
    T = Terrain()
    T.build()
    for name, style, x0, y0, x1, y1, _, _ in L.DISTRICTS:
        if style not in ("bairro",):
            T.flatten_rect(x0, y0, x1, y1, 24, 0.9 if style != "moradias" else 0.6)
    T.carve_river()
    T.lay_roads()
    for a in L.ARENAS:
        cw, cd = a["corte"]
        if a["z"] == "chao":
            T.flatten(a["x"], a["y"], max(cw, cd) * a["escala"] * 0.9, None, 18)
        elif isinstance(a["z"], (int, float)) and a["z"] < 0:
            # No fundo do mar: o leito fica à altura do chão da arena.
            T.flatten(a["x"], a["y"], max(cw, cd) * a["escala"] * 0.8, a["z"] - 0.4, 22)
    for name, r in PLACE_FLAT.items():
        x, y = L.place(name)
        T.flatten(x, y, r, None, 12)
    T.open_roads()
    build_ground(T)
    build_water(T)
    ex = Exclusions(T)
    T.ex = ex
    for px_, py_ in L.PYLONS:
        ex.add(px_, py_, 6)
    ex.add(L.SUBSTATION[0], L.SUBSTATION[1], 9)
    for name, r in PLACE_SIZE.items():
        x, y = L.place(name)
        ex.add(x, y, r)
    for a in L.ARENAS:
        if a["z"] in ("chao",) or str(a["z"]).startswith("torre"):
            cw, cd = a["corte"]
            if a["z"] == "chao":
                ex.rects.append((a["x"], a["y"], cw * a["escala"], cd * a["escala"], math.radians(a.get("rot", 0))))
            else:
                ex.add(a["x"], a["y"], max(cw, cd) * a["escala"] * 0.55 + 6)
    every = "tudo" in stages
    # Primeiro os marcos: as ruas e os largos param neles (e nenhum prédio lhes cai em cima).
    T.busy = None
    if "marcos" in stages or every:
        build_landmarks(T)
        T.busy = occupied(T, ("marcos", "arenas_proc", "porto_espacial"))
    street_net(T, ex)
    if "estradas" in stages or every:
        build_roads(T)
    if "bairros" in stages or every:
        build_districts(T, ex)
    if "arenas" in stages or every:
        build_arenas(T)
    if "robos" in stages or every:
        build_robots(T)
    if "natureza" in stages or every:
        nature(T)
        tidy_scatter(T, ex)
        scatter_all(T)
    if "nuvens" in stages or every:
        build_clouds(T)
    setup_light()
    return T


# Praças e marcos: o raio que fica livre de prédios e o que se aplana.
PLACE_SIZE = {
    "Casa do BIT": 16, "Universidade de Voltara": 34, "Esquadra": 16, "Circuito Aurora": 95,
    "Oficinas do Circuito": 20, "Enfermaria do Circuito": 16, "Estádio de Voltara": 74, "Torre do Sol": 92,
    "Estação Central": 42, "Farol": 20, "Posto Eclipse": 30, "Mercado": 26, "Bairro Alto": 16,
    "Central Elétrica": 48, "Docas": 22, "Estufa": 50, "Forja": 22, "Avenida": 10, "Porto Espacial": 100,
}
PLACE_FLAT = {"Porto Espacial": 95, "Estádio de Voltara": 70, "Torre do Sol": 88, "Estação Central": 40, "Casa do BIT": 14,
              "Central Elétrica": 46, "Universidade de Voltara": 30, "Posto Eclipse": 28}


def plan_labels(T):
    """As etiquetas da planta: lugares (branco), arenas (dourado) e regiões (grandes, azuladas)."""
    coll = bpy.data.collections.new("etiquetas")
    bpy.context.scene.collection.children.link(coll)
    regions = [("MAR", 0, -470, 30), ("PRAIA DE VOLTARA", -40, -188, 13), ("BAIXA", 60, 150, 22), ("BAIRRO ALTO", -125, 128, 15),
               ("CAMPOS", -470, -20, 20), ("FLORESTA", -470, 300, 20), ("SERRA", -260, 520, 24), ("ANOMALIA", 165, 560, 18),
               ("ZONA INDUSTRIAL", 330, 95, 14), ("DOCAS", 470, -150, 15), ("RIO VOLTA", -300, 0, 12)]
    items = [(n, x, y, s_, "b5e6ff", False) for n, x, y, s_ in regions]
    seen = set()
    for a in L.ARENAS:
        x, y = a["x"], a["y"]
        name = a["nome"]
        if a["z"] == "espaco":
            name = name.replace(" (Castle Siege)", "")
        items.append((name, x, y, 7.5, "ffcf5a", True))
        seen.add((round(x), round(y)))
    for n, x, y, _ in L.PLACES:
        if (round(x), round(y)) in seen or n in ("Praça do Sol", "Ferro-Velho", "Anomalia", "Praia de Voltara", "Avenida"):
            continue
        items.append((n, x, y, 7.5, "ffffff", True))
    boxes = []
    for text, x, y, size, colr, marker in items:
        w = len(text) * size * 0.56
        h = size * 1.2
        for dx, dy in ((0, 9), (0, -15), (w * 0.55, 0), (-w * 0.55, 0), (0, 20), (0, -26), (w * 0.6, 14), (-w * 0.6, -14)):
            bx, by = x + dx, y + dy
            box = (bx - w / 2, by - h / 2, bx + w / 2, by + h / 2)
            if all(box[2] < b[0] or box[0] > b[2] or box[3] < b[1] or box[1] > b[3] for b in boxes):
                break
        boxes.append(box)
        for k, (ox, oy, col, z) in enumerate(((0.9, -0.9, "101418", 300.0), (0, 0, colr, 301.0))):
            cu = bpy.data.curves.new("et", "FONT")
            cu.body = text
            cu.size = size
            cu.align_x = "CENTER"
            cu.align_y = "CENTER"
            ob = bpy.data.objects.new("et", cu)
            ob.location = (bx + ox, by + oy, z)
            mat = bpy.data.materials.new("et_" + col)
            mat.use_nodes = True
            bs = mat.node_tree.nodes["Principled BSDF"]
            bs.inputs["Base Color"].default_value = hexc(col)
            bs.inputs["Emission Color"].default_value = hexc(col)
            bs.inputs["Emission Strength"].default_value = 1.0 if k else 0.0
            cu.materials.append(mat)
            coll.objects.link(ob)
        if marker:
            me = bpy.data.meshes.new("marca")
            ob = bpy.data.objects.new("marca", me)
            coll.objects.link(ob)
            mbm = bmesh.new()
            bmesh.ops.create_circle(mbm, cap_ends=True, radius=3.2, segments=16)
            mbm.to_mesh(me)
            mbm.free()
            ob.location = (x, y, 299.0)
            mat = bpy.data.materials.new("marca_" + colr)
            mat.use_nodes = True
            mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = hexc(colr)
            mat.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = hexc(colr)
            mat.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1.5
            me.materials.append(mat)
    coll.hide_render = True
    return coll


def demo_cloud():
    """Uma nuvem entre a câmara e a Baixa, para mostrar a silhueta que fica com o zoom."""
    src = next((o for o in bpy.data.objects if o.name.startswith("nuvem")), None)
    if src is None:
        return None
    ob = bpy.data.objects.new("nuvem_demo", src.data)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = (8, -190, 150)
    ob.scale = (22, 18, 14)
    ob.hide_render = True
    return ob


def set_cloud_alpha(v):
    m = _MATS.get("nuvem")
    if m is not None:
        m.node_tree.nodes["alfa"].outputs[0].default_value = v


def render_to(path, px, samples, square=False, jpg=True):
    sc = bpy.context.scene
    sc.cycles.samples = samples
    sc.render.resolution_x = px
    sc.render.resolution_y = px if square else int(px * 9 / 16)
    sc.render.image_settings.file_format = "JPEG" if jpg else "PNG"
    if jpg:
        sc.render.image_settings.quality = 92 if square else 86
    sc.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    log("render", Path(path).name)


def final(out, parts):
    """As imagens da bíblia: geral, planta, miniaturas, nuvens e zonas (de dia; com --noite, de noite)."""
    sfx = "-noite" if NIGHT else ""
    setup_render(1600, 32)
    labels = plan_labels(_T) if not NIGHT and "planta" in parts else None
    demo = demo_cloud() if not NIGHT and "nuvens" in parts else None
    if "geral" in parts:
        setup_camera("geral")
        render_to(out / ("geral%s.jpg" % ("-noite" if NIGHT else "-dia")), opt("--px-geral", 2000), opt("--amostras-geral", 40))
    if labels is not None:
        labels.hide_render = False
        clouds = bpy.data.collections.get("nuvens")
        if clouds is not None:
            clouds.hide_render = True
        setup_camera("planta")
        render_to(out / "planta.jpg", opt("--px-planta", 2000), opt("--amostras-planta", 20), square=True)
        labels.hide_render = True
        if clouds is not None:
            clouds.hide_render = False
    if "miniaturas" in parts:
        for v in opt("--minis", ",".join(MINIATURES)).split(","):
            setup_camera(v)
            render_to(out / ("miniatura-%s%s.jpg" % (v, sfx)), opt("--px-mini", 1600), opt("--amostras-mini", 32))
    if demo is not None:
        demo.hide_render = False
        setup_camera("baixa")
        for alfa, name in ((1.0, "nuvens-longe"), (0.18, "nuvens-perto")):
            set_cloud_alpha(alfa)
            render_to(out / ("%s.jpg" % name), opt("--px-mini", 1600), opt("--amostras-mini", 32))
        set_cloud_alpha(1.0)
        demo.hide_render = True
    if "zonas" in parts:
        (out / "zonas").mkdir(parents=True, exist_ok=True)
        set_cloud_alpha(0.25)
        only = [z for z in ARGS if z.startswith("zona=")]
        clouds = bpy.data.collections.get("nuvens")
        for slug, target, r in ZONES:
            if only and ("zona=" + slug) not in only:
                continue
            if clouds is not None:
                clouds.hide_render = slug in ("mina-profunda",)
            setup_camera(None, (target, r))
            render_to(out / "zonas" / ("%s%s.jpg" % (slug, sfx)), opt("--px-zona", 960), opt("--amostras-zona", 16))


def main():
    if not ARGS or ARGS[0] == "vistas":
        print("\n".join(VIEWS))
        return
    cmd = ARGS[0]
    if cmd == "jogo":
        # A fase 2: o mapa para o Godot, com a luz cozida (tools/blender/voltara_jogo.py).
        import voltara_jogo
        voltara_jogo.run(sys.modules[__name__], int(ARGS[1]) if len(ARGS) > 1 and ARGS[1].isdigit() else 32,
                         ARGS[2] if len(ARGS) > 2 else None)
        return
    stages = set(opt("--etapas", "tudo").split(","))
    global _T
    T = build_scene(stages)
    _T = T
    if cmd == "render":
        out = Path(ARGS[1])
        out.mkdir(parents=True, exist_ok=True)
        views = [a for a in ARGS[2:] if a in VIEWS] or ["geral"]
        setup_render(opt("--px", 1600), opt("--amostras", 48))
        for v in views:
            setup_camera(v)
            bpy.context.scene.render.filepath = str(out / ("%s%s.png" % (v, "-noite" if NIGHT else "")))
            bpy.ops.render.render(write_still=True)
            log("render", v)
    elif cmd == "final":
        out = Path(ARGS[1])
        out.mkdir(parents=True, exist_ok=True)
        parts = set(opt("--partes", "geral,planta,miniaturas,nuvens,zonas").split(","))
        final(out, parts)
    elif cmd == "blend":
        bpy.ops.wm.save_as_mainfile(filepath=str(Path(ARGS[1]).resolve()))
    del T


if __name__ == "__main__":
    main()
