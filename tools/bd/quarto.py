"""O quarto do BIT à noite: a bancada, o portátil, o telemóvel, o candeeiro, os livros e a cadeira, para os quadros de perto.

O BIT fica na origem, virado para +Z (vira=180), e a bancada à frente dele. O tampo é desenhado na tinta (quarto_tinta.py).
"""
import math

from mathutils import Matrix, Vector as V

TAMPO = 0.80                                            # a altura da bancada
ASSENTO = 0.60                                          # a altura das ancas de quem está sentado


def _t(x, y, z):
    return Matrix.Translation(V((x, y, z)))


def _r(g, eixo):
    return Matrix.Rotation(math.radians(g), 4, eixo)


def bancada(c, x0=-1.5, x1=1.5, z0=0.26, z1=1.06):
    """O tampo (pintado à parte, com a sombra de quem está em cima) e a beira dele."""
    import bpy
    import bit_novo as bn
    import robos_bd as rb
    from magnus_novo import slab
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=bn.g2b(V(((x0 + x1) / 2, TAMPO, (z0 + z1) / 2))))
    ob = bpy.context.active_object
    ob.scale = (x1 - x0, z1 - z0, 1)
    ob.data.materials.append(rb.material("tampo", "chao", "808080", 0))
    ob.pass_index = 200

    def beira(p):
        for z in (z0, z1):
            slab(p, "trim", _t((x0 + x1) / 2, TAMPO - 0.026, z), (x1 - x0, 0.050, 0.030), 0.008)
        slab(p, "dark", _t((x0 + x1) / 2, TAMPO - 0.14, (z0 + z1) / 2), (x1 - x0 - 0.1, 0.16, z1 - z0 - 0.08), 0.008)
    c.adereco("beira", beira, {"trim": "7a4a2c", "dark": "4a2c1e"}, "orbita")


def _ecra(c, nome, m, x, y0, y1, z):
    """Guarda os quatro cantos de um ecrã (de cima à esquerda, no sentido dos ponteiros) para a tinta lá pôr a imagem."""
    c.ecras = getattr(c, "ecras", {})
    c.ecras[nome] = [m @ V(p) for p in ((-x, y1, z), (x, y1, z), (x, y0, z), (-x, y0, z))]


def portatil(c, onde=(0, 0.55), vira=0.0, abre=16, tam=1.25):
    """O portátil, com o ecrã para quem está em -Z (o BIT) quando vira=180."""
    from magnus_novo import slab
    m = _t(onde[0], TAMPO, onde[1]) @ _r(vira, "Y") @ Matrix.Scale(tam, 4)
    tampa = _t(0, 0.018, -0.120) @ _r(-abre, "X")

    def faz(p):
        slab(p, "metal", _t(0, 0.009, 0), (0.360, 0.018, 0.250), 0.006)
        slab(p, "dark", _t(0, 0.0185, -0.028), (0.320, 0.003, 0.120), 0.001)
        for j in range(4):
            for k in range(11):
                slab(p, "rubber", _t(-0.1430 + 0.0286 * k, 0.0205, -0.072 + 0.0290 * j), (0.0230, 0.0040, 0.0230), 0.002)
        slab(p, "dark", _t(0, 0.0185, 0.082), (0.110, 0.002, 0.060), 0.001)
        slab(p, "metal", tampa @ _t(0, 0.120, -0.004), (0.360, 0.240, 0.010), 0.005)
        slab(p, "rubber", tampa @ _t(0, 0.121, 0.0014), (0.348, 0.226, 0.002), 0.002)
        slab(p, "glow", tampa @ _t(0, 0.121, 0.0030), (0.330, 0.206, 0.0014), 0.0005)
        slab(p, "trim", tampa @ _t(0, 0.125, -0.0100), (0.050, 0.050, 0.002), 0.010)
    ob = c.adereco("portatil", faz, {"metal": "b9c2cf", "dark": "4c5566", "rubber": "1a202c", "glow": "9fdcff", "trim": "2fae90"}, "gancho")
    c.assenta(ob, (onde[0], TAMPO, onde[1]), vira)
    ob.scale = (tam,) * 3
    _ecra(c, "portatil", m @ tampa, 0.165, 0.018, 0.224, 0.0040)
    c.info.setdefault("ob", {})["portatil"] = ob.children[0].pass_index
    return m @ tampa


def telemovel(p):
    from magnus_novo import slab
    slab(p, "dark", _t(0, 0.0052, 0), (0.084, 0.0104, 0.172), 0.005)
    slab(p, "metal", _t(0, 0.0052, 0), (0.0860, 0.0050, 0.1740), 0.002)
    slab(p, "glow", _t(0, 0.0110, 0), (0.0760, 0.0014, 0.1620), 0.0005)


TELE = {"dark": "141a26", "metal": "c4ccd8", "glow": "10382f"}


def tele(c, onde=(0.42, 0.55), vira=0.0, tam=1.3):
    """O telemóvel pousado na bancada; a parte de cima do ecrã fica para -Z quando vira=0."""
    ob = c.adereco("telemovel", telemovel, TELE, "salvo")
    c.assenta(ob, (onde[0], TAMPO, onde[1]), vira)
    ob.scale = (tam,) * 3
    m = _t(onde[0], TAMPO, onde[1]) @ _r(vira, "Y") @ Matrix.Scale(tam, 4)
    c.ecras = getattr(c, "ecras", {})
    c.ecras["tele"] = [m @ V(p) for p in ((-0.038, 0.0118, -0.081), (0.038, 0.0118, -0.081), (0.038, 0.0118, 0.081), (-0.038, 0.0118, 0.081))]
    c.info.setdefault("ob", {})["tele"] = ob.children[0].pass_index
    return m


def candeeiro(c, onde=(-0.85, 0.80), vira=0.0, tam=1.0):
    """O candeeiro de braço, verde, com o abajur virado para o meio da bancada (+X)."""
    from bit_novo import T
    from magnus_novo import slab
    from mech_kit import lathe, mtube

    def vara(p, a, b, r):
        a, b = V(a), V(b)
        d = b - a
        z = d.normalized()
        x = z.cross(V((0, 0, 1))).normalized()
        m = Matrix((x, z, x.cross(z))).transposed().to_4x4()
        m.translation = (a + b) / 2
        mtube(p, "metal", m, r, d.length, 10)

    def faz(p):
        lathe(p, "team", _t(0, 0, 0), [(0.0, 0.034), (0.070, 0.030), (0.095, 0.012), (0.095, 0.0), (0.0, 0.0)], 28)
        for s in (-1, 1):
            vara(p, (0, 0.03, 0.016 * s), (-0.16, 0.34, 0.016 * s), 0.0070)
            vara(p, (-0.16, 0.34, 0.016 * s), (0.12, 0.60, 0.016 * s), 0.0070)
        for q in ((0, 0.035, 0), (-0.16, 0.34, 0), (0.12, 0.60, 0)):
            lathe(p, "dark", _t(*q) @ _r(90, "X"), [(0.0, -0.030), (0.022, -0.030), (0.022, 0.030), (0.0, 0.030)], 14)
        m = _t(0.17, 0.585, 0) @ _r(28, "Z")
        lathe(p, "team", m, [(0.0, 0.080), (0.030, 0.078), (0.040, 0.030), (0.110, -0.075), (0.116, -0.090), (0.106, -0.086), (0.034, 0.018), (0.0, 0.020)], 32)
        lathe(p, "glow", m, [(0.0, -0.078), (0.030, -0.070), (0.040, -0.040), (0.024, -0.006), (0.0, 0.0)], 18)
    ob = c.adereco("candeeiro", faz, {"team": "2f7a5c", "metal": "8d968f", "dark": "1f2a28", "glow": "fff0b8"}, "broto")
    c.assenta(ob, (onde[0], TAMPO, onde[1]), vira)
    ob.scale = (tam,) * 3
    c.luz_do_candeeiro = _t(onde[0], TAMPO, onde[1]) @ _r(vira, "Y") @ V((0.20 * tam, 0.50 * tam, 0))
    return ob


def livros(c, onde=(-1.18, 0.86), vira=0.0):
    from magnus_novo import slab
    largos = [("azul", 0.045, 0.26), ("hazard", 0.032, 0.23), ("trim", 0.050, 0.27), ("papel", 0.028, 0.22), ("rust", 0.040, 0.25), ("azul", 0.030, 0.24)]

    def faz(p):
        x = 0.0
        for papel, larg, alto in largos:
            slab(p, papel, _t(x + larg / 2, alto / 2, 0), (larg - 0.003, alto, 0.17), 0.004)
            slab(p, "papel" if papel != "papel" else "azul", _t(x + larg / 2, alto * 0.72, 0.086), (larg * 0.6, 0.030, 0.002), 0.0005)
            x += larg
    ob = c.adereco("livros", faz, {"azul": "35548c", "hazard": "c98a3a", "trim": "8c3b46", "papel": "d9cdb4", "rust": "4d6b52"}, "rosca")
    c.assenta(ob, (onde[0], TAMPO, onde[1]), vira)
    return ob


def cadeira(c, z=-0.24):
    from magnus_novo import slab

    def faz(p):
        slab(p, "shell", _t(0, 0.93, z - 0.06) @ _r(6, "X"), (0.56, 0.50, 0.075), 0.034)
        slab(p, "dark", _t(0, 0.66, z - 0.03), (0.10, 0.30, 0.05), 0.014)
        slab(p, "shell", _t(0, 0.46, 0.02), (0.58, 0.09, 0.56), 0.034)
    return c.adereco("cadeira", faz, {"shell": "3d4760", "dark": "20263a"}, "bigorna")


# As poses do BIT à bancada (sentado, virado para +Z).
def sentado(b, **mais):
    m = b.mod
    base = dict(vira=180, bacia=(0, ASSENTO - m.HIP.y, 0.0), bacia_rot=(-3, 0, 0), tronco=(-6, 0, 0), pescoco=(0, 0, 0), cabeca=(-4, 0, 0),
                pe_d=(0.20, 0.13, -0.36, -8), pe_e=(-0.20, 0.13, -0.36, 8), joelhos=(0.30, 0.30),
                mao_d=dict(pulso=(0.24, 0.905, -0.44), palma=(0, -1, 0.1), dedos=(-0.35, -0.12, -1), cotovelo=(1, -0.3, 0.5)), dedos_d="solta",
                mao_e=dict(pulso=(-0.24, 0.905, -0.44), palma=(0, -1, 0.1), dedos=(0.35, -0.12, -1), cotovelo=(-1, -0.3, 0.5)), dedos_e="solta")
    b.pose(**{**base, **mais})
    return b


def anota(c, **pontos):
    """Os ecrãs, o candeeiro e as cabeças, no quadro."""
    c.info["ecras"] = {k: [c.no_ecra(p) for p in v] for k, v in getattr(c, "ecras", {}).items()}
    if hasattr(c, "luz_do_candeeiro"):
        c.info["candeeiro"] = [c.no_ecra(c.luz_do_candeeiro), list(c.luz_do_candeeiro)]
    c.info["pontos"] = {k: c.no_ecra(p) for k, p in pontos.items()}
