"""Como se reparte uma folha em quadros: os cortes tortos e a caixa de cada um."""
import math

W, H, VAO = 1080, 2340, 18


def reparte(filas, tortos=(38, -44, 34, -40)):
    """[(altura, colunas, [painéis])] -> os polígonos de cada quadro, por ordem de leitura."""
    soma = sum(f[0] for f in filas)
    y, cortes = 0.0, []
    for k, f in enumerate(filas[:-1]):
        y += f[0] / soma * H
        t = tortos[k % len(tortos)]
        cortes.append((y + t, y - t))
    cortes = [(0, 0)] + cortes + [(H, H)]
    out = []
    for k, f in enumerate(filas):
        (a, b), (c, d) = cortes[k], cortes[k + 1]
        m0, m1 = (VAO / 2 if k else 0), (VAO / 2 if k < len(filas) - 1 else 0)
        a, b, c, d = a + m0, b + m0, c - m1, d - m1
        if len(f[2]) == 1:
            out.append([(0, a), (W, b), (W, d), (0, c)])
            continue
        x = f[1] * W
        t = 24 * (1 if k % 2 else -1)
        yt, yb = lambda q: a + (b - a) * q / W, lambda q: c + (d - c) * q / W
        e0, e1, d0, d1 = x + t - VAO / 2, x - t - VAO / 2, x + t + VAO / 2, x - t + VAO / 2
        out += [[(0, a), (e0, yt(e0)), (e1, yb(e1)), (0, c)], [(d0, yt(d0)), (W, b), (W, d), (d1, yb(d1))]]
    return out


def caixa(pts):
    x0, y0 = math.floor(min(p[0] for p in pts)), math.floor(min(p[1] for p in pts))
    return x0, y0, math.ceil(max(p[0] for p in pts)) - x0, math.ceil(max(p[1] for p in pts)) - y0
