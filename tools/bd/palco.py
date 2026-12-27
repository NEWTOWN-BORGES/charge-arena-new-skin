"""O palco das rondas: poses e câmaras prontas para qualquer robô, à medida dele, para montar um quadro em poucas linhas.

Um robô em cena é (nome, mão direita, mão esquerda, {pormenores}). Ver `poe`, `solo`, `dois` e `ombro`.
"""
import math

from mathutils import Matrix, Vector as V

import robos_bd as rb

# Quem já tem a mão ocupada: a BATIDA leva a prancheta, a BIGORNA a bigorna, o ECLIPSE a singularidade, o HÉLIO o escudo.
OCUPADA = {"batida": dict(pulso=(-0.215, 0.905, -0.045), palma=(0.9, -0.1, 0.35), dedos=(0.55, -0.55, -0.35), cotovelo=(-1, 0.1, 0.35))}
# Quanto a palma do robô se afasta do meio do peito quando cruza os braços ou leva a mão ao peito (há peitos mais fundos).
FUNDO = {"bigorna": 0.40, "magnus": 0.40, "salvo": 0.40, "gancho": 0.34, "orbita": 0.36, "broto": 0.24, "helio": 0.30, "eclipse": 0.30}


def medidas(r):
    m = r.mod
    S, E, W = V(m.SHOULDER), V(m.ELBOW), V(m.WRIST)
    cab = [b for b in m.bones() if b[0] == "cabeca"][0]
    return S, (S - E).length + (E - W).length, V(m.HIP), V(m.ANKLE), V(cab[2]).y, FUNDO.get(r.nome, 0.28)


def gesto(r, nome, s):
    """A mão de um gesto (`s`: 1 direita, -1 esquerda): (dict da pose, dedos)."""
    S, L, H, _, cy, fundo = medidas(r)
    sx, sy, sz = S
    de = lambda x, y, z: (s * sx + s * x * L, sy + y * L, sz + z * L)
    G = {
        "cair": (dict(pulso=de(0.16, -0.94, -0.08), palma=(-s, 0, 0.15), cotovelo=(s * 0.8, -0.4, 0.5)), "solta"),
        "punhos": (dict(pulso=de(0.20, -0.90, -0.16), palma=(-s, 0, 0.2), cotovelo=(s, -0.3, 0.5)), "punho"),
        "anca": (dict(pulso=(s * (H.x + 0.12 + 0.10 * L), H.y + 0.16 * L, -0.03), palma=(-s * 0.9, -0.1, 0.35), dedos=(-s * 0.55, -0.55, -0.35), cotovelo=(s, 0.1, 0.35)), "segura"),
        "punho": (dict(pulso=de(-0.02, 0.02, -0.66), palma=(-s, 0, 0.2), dedos=(0, 1, -0.05), cotovelo=(s * 0.8, -1, 0.1)), "punho"),
        "aponta": (dict(pulso=de(-0.06, -0.04, -0.92), palma=(-s * 0.2, -1, 0), dedos=(-s * 0.06, 0.02, -1), cotovelo=(s, -0.6, 0.2)), "aponta"),
        "aponta_lado": (dict(pulso=de(0.86, 0.04, -0.42), palma=(-s * 0.2, 0.3, -1), dedos=(s, 0.10, -0.40), cotovelo=(s * 0.6, -0.9, 0.3)), "aponta"),
        "dedo": (dict(pulso=de(0.08, 0.02, -0.58), palma=(-s * 0.35, 0.05, -1), dedos=(s * 0.05, 1, -0.05), cotovelo=(s * 0.9, -0.9, 0.1)), "aponta"),
        "abre": (dict(pulso=de(0.30, -0.42, -0.62), palma=(0, 1, -0.2), dedos=(s * 0.70, 0.15, -0.65), cotovelo=(s * 0.6, -1, 0.1)), "aberta"),
        "convida": (dict(pulso=de(0.74, -0.20, -0.40), palma=(0, 0.9, -0.4), dedos=(s, 0.18, -0.35), cotovelo=(s * 0.6, -1, 0.1)), "aberta"),
        "stop": (dict(pulso=de(0.02, -0.02, -0.76), palma=(0, 0.02, -1), dedos=(s * 0.1, 1, -0.10), cotovelo=(s * 0.8, -0.8, 0.2)), "stop"),
        "cruza": (dict(pulso=(-s * 0.26 * sx, sy - 0.46 * L - 0.03 * s, -fundo - 0.10 - 0.03 * s), palma=(0.0, -0.15, 1), dedos=(-s, 0.16, 0.10), cotovelo=(s, -0.5, 0.1)), "solta"),
        "peito": (dict(pulso=(s * 0.16 * sx, sy - 0.34 * L, -fundo - 0.10), palma=(-s * 0.3, -0.1, 1), dedos=(-s, 0.22, 0.10), cotovelo=(s, -0.7, 0.1)), "solta"),
        "nuca": (dict(pulso=(s * 0.80 * sx, sy + 0.30 * L, 0.10), palma=(-s * 0.6, 0.1, -0.8), dedos=(-s * 0.7, 0.6, 0.2), cotovelo=(s, 0.2, -0.3)), "solta"),
        "cabeca": (dict(pulso=(s * 0.72 * sx, cy + 0.10, -0.05), palma=(-s, 0.1, 0.1), dedos=(-s * 0.30, 1, -0.10), cotovelo=(s, -0.5, -0.4)), "solta"),
        "queixo": (dict(pulso=(s * 0.16, cy - 0.16, -fundo - 0.06), palma=(-s * 0.6, 0.3, 0.6), dedos=(-s * 0.4, 1, 0.10), cotovelo=(s, -1, 0.0)), "punho"),
        "continencia": (dict(pulso=(s * (0.16 + 0.42 * sx), cy + 0.10, -0.20), palma=(-s * 0.2, -0.85, -0.2), dedos=(-s, 0.42, -0.10), cotovelo=(s, 0.1, -0.1)), "aberta"),
        "ergue": (dict(pulso=de(0.34, 0.86, -0.18), palma=(-s, 0, 0.1), dedos=(0, 1, 0), cotovelo=(s, 0.2, 0.2)), "punho"),
        "festa": (dict(pulso=de(0.62, 0.72, -0.14), palma=(-s * 0.4, 0.1, -1), dedos=(s * 0.4, 1, 0), cotovelo=(s, 0.2, 0.2)), "aberta"),
        "oferece": (dict(pulso=de(-0.10, -0.34, -0.74), palma=(-s * 0.2, 1, 0.0), dedos=(-s * 0.15, 0.10, -1), cotovelo=(s * 0.8, -1, 0.2)), "segura"),
        "mostra": (dict(pulso=de(-0.06, 0.06, -0.60), palma=(-s * 0.25, 0.1, 1), dedos=(-s * 0.10, 1, -0.10), cotovelo=(s * 0.8, -1, 0.1)), "segura"),
        "mostra_longe": (dict(pulso=de(0.06, -0.30, -0.86), palma=(-s * 0.25, 0.1, 1), dedos=(-s * 0.10, 1, -0.10), cotovelo=(s * 0.5, -1, 0.1)), "segura"),
        "mostra_lado": (dict(pulso=de(0.44, -0.10, -0.52), palma=(-s * 0.25, 0.1, 1), dedos=(s * 0.12, 1, -0.10), cotovelo=(s * 0.5, -1, 0.1)), "segura"),
        "mira": (dict(pulso=de(-0.14, -0.18, -0.90), cotovelo=(s, -0.5, 0.3)), None),
        "microfone": (dict(pulso=(s * 0.16, cy - 0.12, -fundo - 0.06), palma=(-s * 0.9, 0.1, 0.4), dedos=(-s * 0.30, 0.90, 0.10), cotovelo=(s, -0.9, 0.1)), "guiador"),
        "dois_dedos": (dict(pulso=de(0.10, 0.10, -0.60), palma=(-s * 0.2, 0.05, -1), dedos=(s * 0.05, 1, -0.05), cotovelo=(s * 0.9, -0.9, 0.1)), ((( 4, 6, 4), (4, 6, 4), (84, 94, 60), (86, 94, 60)), (30, 40), 0.7)),
        "ampara": (dict(pulso=de(-0.10, -0.62, -0.50), palma=(0, -1, 0.1), dedos=(-s * 0.4, -0.3, -1), cotovelo=(s, -0.2, 0.3)), "solta"),
    }
    return G[nome]


HUMOR = {
    "firme": {}, "calmo": dict(tronco=(1, 0, 2), cabeca=(0, 0, -3)),
    "inclina": dict(tronco=(-9, 0, 0), pescoco=(3, 0, 0), cabeca=(5, 0, 0)),
    "recua": dict(tronco=(8, 0, 0), pescoco=(2, 0, 0), cabeca=(2, 0, 4)),
    "abatido": dict(tronco=(-9, 0, 0), pescoco=(-8, 0, 0), cabeca=(-12, 0, 5)),
    "orgulho": dict(tronco=(6, 0, 0), pescoco=(3, 0, 0), cabeca=(4, 0, 0)),
    "ri": dict(tronco=(8, 0, 3), pescoco=(4, 0, 0), cabeca=(9, 0, 6)),
    "curioso": dict(tronco=(-3, 0, 0), cabeca=(-1, 0, 11)),
    "desconfia": dict(tronco=(2, 8, 0), cabeca=(-4, -10, -4)),
    "joelho": None,
}


def poe(c, quem, onde=(0, 0, 0), vira=180.0):
    """Põe um robô em cena. Pormenores: humor, arma, pes ("junto", "aberto", "luta", "corre"), vira, dx/dz, tamanho, mais (args da pose),
    olha (graus que a cabeça roda para a direita do quadro)."""
    nome, dd, de, *resto = quem
    o = dict(resto[0]) if resto else {}
    r = c.robo(nome)
    _, L, H, A, _, _ = medidas(r)
    args = {}
    humor = o.get("humor", "firme")
    if humor != "joelho":
        args.update(HUMOR[humor])
    for lado, g, chave in ((1, dd, "d"), (-1, de, "e")):
        if lado < 0 and g is None and nome in OCUPADA:
            args["mao_e"], args["dedos_e"] = OCUPADA[nome], "segura"
        elif isinstance(g, dict):
            g = dict(g)
            args["dedos_" + chave] = g.pop("mao", "solta")
            args["mao_" + chave] = g
        elif g:
            args["mao_" + chave], args["dedos_" + chave] = gesto(r, g, lado)
    pes = o.get("pes", "junto")
    if pes == "aberto":
        args.update(pe_d=(A.x + 0.07, A.y, A.z - 0.08, -16), pe_e=(-A.x - 0.07, A.y, A.z + 0.10, 18), bacia=(0, -0.03, 0))
    elif pes == "luta":
        args.update(pe_d=(A.x + 0.10, A.y, 0.26, -24), pe_e=(-A.x - 0.06, A.y, -0.28, 8), bacia=(0, -0.08, 0))
    elif pes == "corre":
        args.update(pe_d=(A.x, A.y + 0.10, 0.46, 0, 40), pe_e=(-A.x, A.y + 0.05, -0.42, 0), bacia=(0, -0.10, -0.05), bacia_rot=(-8, 0, 0))
    elif pes == "joelho":                                   # um joelho no chão
        args.update(pe_d=(A.x + 0.02, A.y + 0.06, 0.42, 0, 55), pe_e=(-A.x - 0.03, A.y, -0.16, 6), bacia=(0, -0.46 * (H.y - A.y), 0), joelhos=(0.10, 0.20))
    elif pes == "sentado":                                  # caído, com as pernas para a frente
        args.update(pe_d=(A.x + 0.10, A.y, -0.62 * (H.y / 1.06), -14), pe_e=(-A.x - 0.08, A.y, -0.70 * (H.y / 1.06), 14), bacia=(0, 0.17 - H.y, 0.05), bacia_rot=(8, 0, 0), joelhos=(0.3, 0.3))
    args["arma"] = o.get("arma", 0.0)
    if "olha" in o:
        cab = list(args.get("cabeca", (0, 0, 0)))
        cab[1] -= o["olha"] * 0.6
        args["cabeca"] = tuple(cab)
        args["pescoco"] = tuple(a + b for a, b in zip(args.get("pescoco", (0, 0, 0)), (0, -o["olha"] * 0.4, 0)))
    args.update(o.get("mais", {}))
    r.pose(**args)
    if "som" in o:
        r.mostra(True, *o["som"])
    if "tira" in o:
        r.mostra(False, *o["tira"])
    onde = V(onde) + V((o.get("dx", 0), o.get("dy", 0), o.get("dz", 0)))
    r.coloca(tuple(onde), o.get("vira", vira), o.get("inclina", (0, 0, 0)), o.get("tamanho", 1.0))
    r.tamanho = o.get("tamanho", 1.0)
    cabeca_de(c, r)
    return r


def cabeca_de(c, r):
    """O meio e o raio da cabeça, medidos nas peças (no referencial da cena)."""
    import bit_novo as bn
    pts = []
    for ob in r.pecas("cabeca"):
        if ob["peca"] == "cabeca" and not ob.hide_render:
            pts += [bn.b2g(ob.matrix_world @ V(q)) for q in ob.bound_box]
    if not pts:
        r.meio, r.raio = r.osso("cabeca"), 0.15
        return
    lo = V(tuple(min(p[k] for p in pts) for k in range(3)))
    hi = V(tuple(max(p[k] for p in pts) for k in range(3)))
    r.meio, r.raio = (lo + hi) / 2, min((hi - lo).y, (hi - lo).x) / 2


def regista(c):
    """Onde ficam as cabeças no quadro (e o tamanho delas), para os balões."""
    cabs = {}
    for nome, r in c.robos.items():
        if not hasattr(r, "meio"):
            continue
        cima = V(c.camara_eixos[1])
        a, b = c.no_ecra(r.meio), c.no_ecra(r.meio + cima * r.raio)
        cabs[nome] = [a[0], a[1], math.hypot((a[0] - b[0]) * c.w, (a[1] - b[1]) * c.h)]
    c.info["cabecas"] = cabs
    if "orbita" in c.robos:
        o = c.robos["orbita"]
        meio = o.mundo(o.mod.BUBBLE)
        r = o.osso("cabeca") - o.mundo(V((0, medidas(o)[4], 0)))          # a bolha vai com a cabeça
        cima = V(c.camara_eixos[1])
        c.info["bolha"] = [c.no_ecra(meio + r * 0.0), c.no_ecra(meio + cima * o.mod.BUBBLE_R * o.tamanho)]


PLANO = {"cara": (0.62, 0.0), "busto": (0.62, 0.0), "meio": (0.80, 0.0), "inteiro": (0.86, 0.0)}


def enquadra(c, r, plano="busto", x=0.5, az=0.0, el=0.0, rola=0.0, lente=48.0, folga=1.0, sobe=0.0):
    """A câmara para um robô: `plano` diz o que cabe; `x` onde fica a cabeça na largura; `az` e `el` por onde se olha (graus)."""
    S, L, H, _, _, _ = medidas(r)
    k = r.tamanho
    base = r.arm.location.z                                 # a altura a que o robô foi posto
    topo = r.meio.y + r.raio * (1.35 if r.nome not in ("eclipse", "helio") else 1.0)
    baixo = {"cara": r.meio.y - 2.0 * r.raio, "busto": min(r.meio.y - 2.2 * r.raio, base + (S.y - 0.62 * L) * k), "meio": base + (H.y - 0.10) * k, "inteiro": base - 0.04}[plano]
    if r.pose_baixa:
        baixo = min(baixo, topo - 3.0 * r.raio)
    alto = (topo - baixo) * {"cara": 1.36, "busto": 1.28, "meio": 1.20, "inteiro": 1.14}[plano] * folga
    meio = (topo + baixo) / 2 + alto * (0.045 + sobe)
    dist = alto / 2 / (18.0 / lente * c.h / c.w)
    larg = alto * c.w / c.h
    a, e = math.radians(az), math.radians(el)
    fora = V((math.sin(a) * math.cos(e), math.sin(e), math.cos(a) * math.cos(e)))
    lado = V((math.cos(a), 0, -math.sin(a)))
    alvo = V((r.meio.x, meio, r.meio.z)) + lado * (0.5 - x) * larg
    c.olha(tuple(alvo + fora * dist), tuple(alvo), lente, rola=rola)
    guarda_eixos(c)


def guarda_eixos(c):
    import bit_novo as bn
    cam = c.camara.matrix_world.to_3x3()
    c.camara_eixos = [list(bn.b2g(cam @ V(e))) for e in ((1, 0, 0), (0, 1, 0), (0, 0, 1))]


def luzes(c, sol=(-0.50, 0.72, 0.56), recorte=(0.78, 0.36, -0.66), chao=True):
    if chao:
        c.chao()
    c.luz(sol, 0)
    c.luz(recorte, 1)


def solo(c, quem, plano="busto", x=0.5, gira=0.0, **camara):
    """Um robô, virado `gira` graus para a direita do quadro (negativo: para a esquerda)."""
    r = poe(c, quem, vira=180.0 + gira)
    r.pose_baixa = (quem[3] if len(quem) > 3 else {}).get("pes") in ("joelho", "sentado")
    luzes(c)
    enquadra(c, r, plano, x, **camara)
    regista(c)
    return r


def dois(c, a, b, sep=1.7, plano="meio", az=0.0, el=0.0, rola=0.0, lente=42.0, folga=1.0, giro=58, sobe=0.0, z=0.0):
    """Dois robôs frente a frente: `a` à esquerda, `b` à direita."""
    ra = poe(c, a, (-sep / 2, 0, 0), 180.0 + giro)
    rb_ = poe(c, b, (sep / 2, 0, z), 180.0 - giro)
    luzes(c)
    topo = max(r.meio.y + r.raio * 1.35 for r in (ra, rb_))
    anca = min((V(r.mod.HIP).y) for r in (ra, rb_))
    baixo = {"meio": anca - 0.05, "inteiro": -0.04, "busto": min(V(r.mod.SHOULDER).y for r in (ra, rb_)) - 0.20}[plano]
    alto = max((topo - baixo) * 1.16, (sep + 1.0) * c.h / c.w) * folga
    dist = alto / 2 / (18.0 / lente * c.h / c.w)
    alvo = V((0, (topo + baixo) / 2 + alto * (0.05 + sobe), 0))
    A, E = math.radians(az), math.radians(el)
    c.olha(tuple(alvo + V((math.sin(A) * math.cos(E), math.sin(E), math.cos(A) * math.cos(E))) * dist), tuple(alvo), lente, rola=rola)
    guarda_eixos(c)
    regista(c)
    return ra, rb_


def ombro(c, frente, fundo, lado=1, plano="busto", dist=1.55, el=2.0, rola=0.0, lente=40.0, x=None, folga=1.12):
    """Por cima do ombro de `frente` (de costas, do lado `lado`: 1 direita, -1 esquerda), a ver `fundo`."""
    rf = poe(c, fundo, (0, 0, 0), 180.0 + lado * 16)
    rf.pose_baixa = False
    luzes(c)
    enquadra(c, rf, plano, x if x is not None else 0.5 - lado * 0.17, az=lado * 6, el=el, rola=rola, lente=lente, folga=folga)
    olho = V(c.info["olho"])
    perto = V((0, 0, dist * 0.62))
    d = (olho - rf.meio).normalized()
    ra = poe(c, frente, (0, 0, 0), -lado * 14)
    larg = (olho - rf.meio).length
    p = rf.meio + d * min(larg - 0.95, dist) + V((lado * 0.52, 0, 0))
    ra.coloca((p.x, 0, p.z), -lado * 14, tamanho=ra.tamanho)
    cabeca_de(c, ra)
    regista(c)
    assert perto and rb
    return ra, rf


def adereco_na_mao(c, r, sfx, nome, faz, cores, desloca=(-0.046, -0.115, 0.0), roda=(0, 0, 0), papel="adereco", tamanho=1.0):
    t = c.adereco(nome, faz, cores, papel)
    c.na_mao(t, r, sfx, desloca, roda)
    t.scale = [k * tamanho for k in t.scale]
    return t


assert Matrix
