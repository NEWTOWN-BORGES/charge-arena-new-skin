import numpy as np
import tinta as t


def ceu(w, h, foco, dentro=(1.0, 0.66, 0.24), meio=(0.90, 0.22, 0.34), fora=(0.17, 0.06, 0.32)):
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.hypot((xx - foco[0]) / w, (yy - foco[1]) / h * 1.25)
    a, b, c = (np.array(k, np.float32) for k in (dentro, meio, fora))
    bg = t.mistura(np.broadcast_to(a, (h, w, 3)), np.broadcast_to(b, (h, w, 3)), t.suave(0.10, 0.42, d))
    return t.mistura(bg, np.broadcast_to(c, (h, w, 3)), t.suave(0.34, 0.92, d))


def cartaz(q):
    w, h = q["info"]["w"], q["info"]["h"]
    e = t.px(q, q["info"]["pontos"]["eclipse"])
    bg = ceu(w, h, e)
    m = t.raios_foco(w, h, (e[0] / w, e[1] / h), 90, 7, 0.40, (0.006, 0.040))
    bg = t.mistura(bg, np.array([1.0, 0.86, 0.45], np.float32), m * 0.42)
    m = t.raios_foco(w, h, (e[0] / w, e[1] / h), 90, 17, 0.44, (0.002, 0.014))
    bg = t.mistura(bg, np.array([0.12, 0.03, 0.20], np.float32), m * 0.60)
    bg = t.pontos(bg, w, h, 9, 0.16)
    out = t.monta(q, bg, "poente", {1: "decidido", 2: "calmo", 6: "contente"}, sombra=0)
    c, b = (t.px(q, p) for p in q["info"]["bolha"])
    r = float(np.hypot(b[0] - c[0], b[1] - c[1]))
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.hypot(xx - c[0], yy - c[1])
    ang = np.degrees(np.arctan2(yy - c[1], xx - c[0]))
    visivel = (np.abs(q_ob(q) - 11) < 1) | (d < r)
    aro = np.clip(1.6 - np.abs(d - r), 0, 1) * (yy < c[1] + r * 0.72)
    brilho = np.clip(3.0 - np.abs(d - r * 0.80), 0, 1) * (np.abs(ang + 135) < 34)
    out = t.mistura(out, np.array([0.85, 0.93, 1.0], np.float32), np.clip(aro * 0.75 + brilho * 0.85, 0, 1) * visivel)
    return out


def duelo(q):
    """Metade violeta, metade âmbar, rasgadas por um raio."""
    w, h = q["info"]["w"], q["info"]["h"]
    p = q["info"]["pontos"]
    e, b = t.px(q, p["eclipse"]), t.px(q, p["bit"])
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    corte = (yy - h * 0.53) + (xx - w * 0.5) * 0.52 + 46 * np.sign(np.sin(xx / w * 21)) * np.abs(((xx / w * 21 / np.pi) % 1) - 0.5) * 2
    lado = np.clip(corte / 2 + 0.5, 0, 1)
    a = ceu(w, h, e, (0.72, 0.36, 1.0), (0.34, 0.09, 0.62), (0.07, 0.025, 0.17))
    a = t.mistura(a, t.TINTA, t.raios_foco(w, h, (e[0] / w, e[1] / h), 90, 5, 0.40, (0.004, 0.020)) * 0.75)
    c = ceu(w, h, b, (1.0, 0.80, 0.32), (1.0, 0.45, 0.20), (0.62, 0.12, 0.26))
    c = t.mistura(c, np.array([1.0, 0.95, 0.72], np.float32), t.raios_foco(w, h, (b[0] / w, b[1] / h), 90, 8, 0.40, (0.004, 0.022)) * 0.70)
    bg = t.pontos(t.mistura(a, c, lado), w, h, 9, 0.14)
    raio = np.clip(9 - np.abs(corte), 0, 1)
    bg = t.mistura(bg, np.ones(3, np.float32), raio)
    bg = t.ecra_soma(bg, np.exp(-np.abs(corte) / 34)[..., None] * np.array([1.0, 0.85, 0.75], np.float32) * 0.75)
    out = t.monta(q, bg, "poente", {1: "decidido"}, sombra=0)
    return t.clarao(out, t.px(q, p["cano"]), 150, (0.35, 1.0, 0.92), 0.0)


def q_ob(q):
    from PIL import Image
    return np.asarray(Image.fromarray(q["ob"].astype(np.float32)).resize((q["info"]["w"], q["info"]["h"]), Image.NEAREST))
