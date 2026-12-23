"""A tinta do capítulo 1: cenário, luz, caras e efeitos de cada quadro."""
import numpy as np
import tinta as t

VERMELHO = np.array([1.0, 0.16, 0.14], np.float32)


def velocidade(a, n=70, semente=4, forca=0.55, ang=0.0, y=(0, 1), esp=(1, 5)):
    h, w, _ = a.shape
    m = t.riscas(w, h, n, semente, y, esp=esp, angulo=ang)
    e = t.riscas(w, h, n // 2, semente + 9, y, esp=(1, esp[1] * 0.7), angulo=ang)
    a = t.mistura(a, np.ones(3, np.float32), m * forca)
    return t.mistura(a, t.TINTA, e * forca * 0.6)


def P01Q02(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.vivo(t.fundo("avenida-dia-2", w, h, (0.02, 0.0, 0.98, 0.94)), 1.18)
    bg = t.arrasta(bg, 120, -3)
    bg = velocidade(bg, 60, 4, 0.50, -3, (0.05, 1.0), (1, 6))
    return t.monta(q, bg, "poente", {1: "decidido"}, sombra_arrasto=90, sombra=0.5, entre=lambda o, q: t.fogo_da_mota(o, q, 34, 1.5))


def P01Q03(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.vivo(t.fundo("avenida-dia-2", w, h, (0.02, 0.0, 0.40, 0.62)))
    bg = t.arrasta(bg, 30)
    out = t.monta(q, bg, "poente", {1: "surpreso:-0.05:0.05"})
    # O vermelho do sinal, a entrar pela esquerda.
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    v = np.clip(1.05 - np.hypot(xx / w + 0.05, yy / h - 0.30) / 0.95, 0, 1) ** 1.4
    return np.clip(t.mistura(out, t.ecra_soma(out * 0.72, VERMELHO * 0.75), v * 0.75), 0, 1)


def P02Q01(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.vivo(t.fundo("avenida-dia-2", w, h, (0.10, 0.0, 0.96, 1.0)), 1.18)
    foco = (0.40, 0.52)
    bg = t.foge(bg, foco, 0.34, 26)
    m = t.raios_foco(w, h, foco, 120, 5, 0.50, (0.002, 0.012))
    bg = t.mistura(bg, np.array([1.0, 0.97, 0.90], np.float32), m * 0.72)
    e = t.raios_foco(w, h, foco, 60, 9, 0.60, (0.001, 0.006))
    bg = t.mistura(bg, t.TINTA, e * 0.55)
    return t.monta(q, bg, "poente", {1: "decidido"}, sombra=0.45, entre=lambda o, q: t.fogo_da_mota(o, q, 40, 1.3))


def P02Q02(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.vivo(t.fundo("avenida-dia-3", w, h, (0.52, 0.0, 1.0, 0.45)), 1.1)
    bg = t.nd.gaussian_filter(bg, (5, 5, 0))
    s = t.px(q, q["info"]["pontos"]["sirene"])
    # O feixe a rodar: dois leques de luz vermelha e um azul por trás.
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    ang = np.degrees(np.arctan2(yy - s[1], xx - s[0]))
    leque = lambda c, a: np.clip(1 - np.abs((ang - c + 180) % 360 - 180) / a, 0, 1) ** 0.6
    bg = bg * 0.55
    bg = t.ecra_soma(bg, (leque(-14, 17) + leque(172, 17))[..., None] * VERMELHO * 0.95)
    bg = t.ecra_soma(bg, (leque(-60, 12) + leque(-125, 12))[..., None] * np.array([0.16, 0.36, 1.0], np.float32) * 0.8)
    m = t.raios_foco(w, h, (s[0] / w, s[1] / h), 70, 5, 0.42, (0.002, 0.010))
    bg = t.mistura(bg, np.array([1.0, 0.90, 0.86], np.float32), m * 0.55)
    out = t.monta(q, bg, "poente", {3: "severo"}, brilho=1.3)
    out = t.clarao(out, s, h * 0.55, (1.0, 0.18, 0.16), 0.75)
    return t.clarao(out, s, h * 0.16, (1.0, 0.75, 0.70), 0.75)


def esquadra(q, ate=-6.5, **m):
    bg = t.encosta(q, "avenida-dia-3", ate, **{**dict(pe=0.955, largura=1.08, meio=0.55), **m})
    return t.rua(q, bg, "poente", ate, faixas=((-3.4, 0.13), (2.2, 0.14)))


def pirilampo(out, q, forca=0.5, raio=0.16):
    a = q["info"].get("pontos", {}).get("agente")
    return out if a is None else out


def P02Q03(q):
    bg = esquadra(q, -7.5, meio=0.62, largura=1.25)
    return t.monta(q, bg, "poente", {1: "assustado", 3: "severo"}, sombra=0.55, brilho=1.2, entre=lambda o, q: t.fogo_da_mota(o, q, 16, 0.4, 0.8))


def P03Q01(q):
    bg = esquadra(q, -6.5)
    return t.monta(q, bg, "poente", {1: "aflito", 3: "serio"}, sombra=0.55, entre=lambda o, q: t.fogo_da_mota(o, q, 12, 0.22, 0.6))


def P03Q02(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.vivo(t.fundo("avenida-dia-3", w, h, (0.34, 0.0, 0.92, 0.42)), 1.15)
    bg = t.nd.gaussian_filter(bg, (2.2, 2.2, 0))
    out = t.monta(q, bg, "poente", {3: "severo"}, brilho=1.2)
    return out


def P03Q03(q):
    """O choque: o fundo desaparece e ficam as linhas de foco."""
    w, h = q["info"]["w"], q["info"]["h"]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.hypot((xx - w * 0.5) / w, (yy - h * 0.46) / h)
    c0, c1 = np.array([0.98, 0.62, 0.36], np.float32), np.array([0.36, 0.13, 0.42], np.float32)
    bg = t.mistura(np.broadcast_to(c0, (h, w, 3)), np.broadcast_to(c1, (h, w, 3)), t.suave(0.18, 0.72, d))
    m = t.raios_foco(w, h, (0.5, 0.46), 150, 11, 0.46, (0.004, 0.024))
    bg = t.mistura(bg, t.TINTA * 1.4, m * 0.92)
    e = t.raios_foco(w, h, (0.5, 0.46), 60, 13, 0.52, (0.002, 0.010))
    bg = t.mistura(bg, np.array([1.0, 0.93, 0.78], np.float32), e * 0.85)
    return t.monta(q, bg, "poente", {1: "assustado"})


def P04Q01(q):
    bg = esquadra(q, -6.0, largura=1.45, meio=0.50)
    bg = t.nd.gaussian_filter(bg, (1.4, 1.4, 0))
    return t.monta(q, bg, "poente", {1: "triste:0:-0.10", 3: "pena:0:-0.05"}, sombra=0.55)


def P04Q02(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.vivo(t.fundo("avenida-dia-3", w, h, (0.40, 0.50, 0.78, 0.92)), 1.1)
    bg = t.nd.gaussian_filter(bg, (9, 9, 0)) * np.array([0.80, 0.72, 0.84], np.float32)
    out = t.monta(q, bg, "poente", {})
    p = t.px(q, q["info"]["pontos"]["dedo"])
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    r = np.hypot(xx - p[0], yy - p[1])
    for k, raio in enumerate((58, 88, 118)):                # as ondas do pagamento
        a = np.clip(3.2 - np.abs(r - raio), 0, 1) * (0.9 - 0.25 * k)
        out = t.mistura(out, np.array([0.85, 1.0, 1.0], np.float32), a)
    return t.clarao(out, p, 120, (0.35, 0.95, 1.0), 0.40)


def P04Q03(q):
    w, h = q["info"]["w"], q["info"]["h"]
    bg = t.vivo(t.fundo("universidade-noite-2", w, h, (0.16, 0.0, 0.84, 1.0)), 1.12)
    return t.monta(q, bg, "noite", {1: "triste:0:-0.10"}, sombra=0.62)
