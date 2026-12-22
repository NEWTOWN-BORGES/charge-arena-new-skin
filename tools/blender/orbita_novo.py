"""ÓRBITA nova: a astrónoma calculista, com o esqueleto construído pelas regras do BIT novo.

    python3 tools/blender/orbita_novo.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

Um fato espacial a sério, com um robozinho lá dentro a conduzi-lo. O fato é cheio, de tecido branco com dobras e
costuras, peito rijo lilás, luvas e botas lunares, e uma bolha de vidro transparente por capacete. Lá dentro vê-se
a ÓRBITA: a cabecinha redonda de lua cheia, com o limbo de astrolábio à volta do ecrã, a lua crescente na testa e
a cauda de cometa a flutuar; as mãos em dois comandos e, pela vigia da barriga, os pés nos pedais. Mede tudo e fala
em probabilidades: traz a caixa dos mostradores ao peito e a calculadora no pulso. Às costas, a mochila de oxigénio
com um observatório (a cúpula fendida e o telescópio a espreitar), a parabólica, a antena de Saturno, os mapas do
céu e os propulsores. À cintura gira o anel de planeta, graduado e com duas luas, preso por três raios.

As ancas são só dela: rolamentos de fato rijo em giroscópio, três aros inclinados, uns dentro dos outros, por onde
a perna sai da bacia.

A Luneta de Plasma: a luva fecha-se, roda e dobra-se para trás no pulso, como um trem de aterragem, para dentro de
uma barquinha que se abre por baixo do antebraço e se fecha sobre ela; da boca que ficou livre esticam-se três
tubos, um de dentro do outro, a rodar como numa luneta; a mira sobe na calha e a tampa da lente abre-se.

Coordenadas do Godot, como no kit: Y para cima, frente em -Z, direita do robô em +X.
"""
import math
import sys
from contextlib import contextmanager
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import broto_novo as br  # noqa: E402
import batida_novo as bt  # noqa: E402  (a mão e a madeixa)
import robo_novo_cena as cena  # noqa: E402
from batida_novo import about, facing, lock  # noqa: E402
from bigorna_novo import Through, mtube  # noqa: E402
from bit_novo import S, T, ball, bolt, dome, hose, limb, mirror  # noqa: E402
from broto_novo import Body, ease, lerp, on_body, oval, ring_tube, round_edge, shell, skin, solid, stem  # noqa: E402
from mech_kit import at, frame, lathe, mbox, mring, rod, sub  # noqa: E402

NAME = "ORBITA"
HEIGHT = 1.70
PALETTE = {
    "shell": "7a6fe0", "trim": "f0ebff", "dark": "1c1d3a", "metal": "c3c8dc", "rubber": "15152a", "screen": "0a0c20",
    "glow": "d0b4ff", "team": "72ddc6", "hazard": "e6b95a", "label": "fffaf0", "rust": "4a41b0", "glass": "dfe6ff",
}
FINISH = {"metal": (0.22, 0.95), "shell": (0.34, 0.0), "trim": (0.36, 0.0), "label": (0.5, 0.0), "hazard": (0.24, 0.92), "rust": (0.38, 0.0)}

HIP = Vector((0.124, 0.772, 0.010))
KNEE = Vector((0.130, 0.446, -0.014))
ANKLE = Vector((0.134, 0.122, 0.020))
SHOULDER = Vector((0.240, 1.206, 0.008))
ELBOW = Vector((0.306, 0.976, 0.032))
WRIST = Vector((0.342, 0.758, -0.018))
TOE_OUT = 7.0
HAND = 1.10
WIDE = 1.24                     # o antebraço do fato, mais grosso do que o de um robô esguio
ID = Matrix.Identity(4)
LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def disc(p, role, m, r0, r1, thick, detail=48):
    """Aro chato à volta do Y local de `m`."""
    h = thick / 2
    lathe(p, role, m, [(r0, -h), (r1 - h * 0.4, -h), (r1, 0.0), (r1 - h * 0.4, h), (r0, h), (r0, -h)], bn._lod(detail, 16))


def crescent(p, role, m, r, thick=0.004):
    """A lua crescente (`m`: Z para fora), com as pontas para +X."""
    top, n = math.radians(52), 14
    out = [(r * math.cos(a), r * math.sin(a)) for a in (lerp(top, math.tau - top, k / n) for k in range(n + 1))]
    y1 = r * math.sin(top)
    for k in range(1, n):
        y = lerp(-y1, y1, k / n)
        out.append((r * math.cos(top) - r * 0.92 * (1 - (y / y1) ** 2), y))
    bn.prism(p, role, m, out, thick, 0.0006)


def star(p, role, m, r, thick=0.004, points=5, inner=0.44):
    poly = []
    for k in range(points * 2):
        a, q = math.pi / 2 + math.pi * k / points, r * (1 if k % 2 == 0 else inner)
        poly.append((q * math.cos(a), q * math.sin(a)))
    bn.prism(p, role, m, poly, thick, 0.0005)


def ticks(p, role, m, r0, r1, count, long_every=3, size=(0.0016, 0.0016), lift=0.0, arc=(0.0, 360.0)):
    """Os traços de um limbo graduado, à volta do Y local de `m`: um comprido de `long_every` em `long_every`."""
    for k in range(count):
        a = math.radians(lerp(arc[0], arc[1], k / count))
        q0 = r0 if k % long_every == 0 else lerp(r0, r1, 0.45)
        c = sub(m, math.cos(a) * (q0 + r1) / 2, lift, math.sin(a) * (q0 + r1) / 2) @ Matrix.Rotation(-a, 4, "Y")
        mbox(p, role, c, (r1 - q0, size[1], size[0]), 0.0002, 1)


def constellation(p, spots, lines, r=0.0030, role="glow"):
    """Estrelas e as linhas que as ligam (pontos do corpo)."""
    for a, b in lines:
        rod(p, role, spots[a], spots[b], 0.0010, 5)
    for k, q in enumerate(spots):
        ball(p, role, q, r * (1.25 if k % 3 == 0 else 1.0), 10)


def finish(mats):
    """O vidro da bolha, nos renders: transparente, com o reflexo a crescer para as bordas."""
    mat = mats["glass"]
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    out, mix = nodes.new("ShaderNodeOutputMaterial"), nodes.new("ShaderNodeMixShader")
    clear, gloss, edge = nodes.new("ShaderNodeBsdfTransparent"), nodes.new("ShaderNodeBsdfGlossy"), nodes.new("ShaderNodeFresnel")
    clear.inputs["Color"].default_value = (0.92, 0.94, 1.0, 1)
    gloss.inputs["Color"].default_value, gloss.inputs["Roughness"].default_value = (0.95, 0.95, 1.0, 1), 0.04
    edge.inputs["IOR"].default_value = 1.55
    # Só a face de fora reflete: por dentro, o reflexo total escurecia a borda da bolha.
    side, times = nodes.new("ShaderNodeNewGeometry"), nodes.new("ShaderNodeMath")
    times.operation = "MULTIPLY_ADD"
    times.inputs[1].default_value = -1.0
    links.new(side.outputs["Backfacing"], times.inputs[0])
    times.inputs[2].default_value = 1.0
    both = nodes.new("ShaderNodeMath")
    both.operation = "MULTIPLY"
    links.new(edge.outputs[0], both.inputs[0])
    links.new(times.outputs[0], both.inputs[1])
    links.new(both.outputs[0], mix.inputs[0])
    links.new(clear.outputs[0], mix.inputs[1])
    links.new(gloss.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], out.inputs[0])


# ======================================================================================
# O tecido do fato
# ======================================================================================
def cloth(rows, pinches=(), n=2.1, steps=30):
    """Um segmento de fato insuflado: as secções (v, meia largura, fundo, u, w) alisadas, apertadas nas costuras
    `pinches` (v, quanto, largura)."""
    vs = [r_[0] for r_ in rows]
    out = []
    for i in range(steps + 1):
        v = lerp(vs[0], vs[-1], i / steps)
        a, b, u, w = (br._hermite(vs, [r_[k] for r_ in rows], v) for k in (1, 2, 3, 4))
        k = 1 - sum(amp * math.exp(-((v - c) / wide) ** 2) for c, amp, wide in pinches)
        out.append((v, u, w, a * k, b * k, b * k))
    return Body(out, n)


def folds(p, role, F, spots, sides=9, detail=34):
    """As dobras de uma junta: rolos de tecido uns por cima dos outros (v, raio, grossura, u, w)."""
    for v, r_, thick, u, w in spots:
        mring(p, role, sub(F, u, v, w), r_ - thick * 0.5, thick, detail, sides)


def ribbon(p, role, F, body, v0, v1, lift=0.0016, thick=0.005):
    """Uma fita cosida à volta de um segmento."""
    for a, b in ((-179.2, -0.8), (0.8, 179.2)):
        shell(p, role, F, body, (a, b), (v0, v1), lift, thick, 0.0016, 18, 2)


def seams(p, F, body, degs, v0, v1, role="metal", r_=0.0014):
    for d in degs:
        hose(p, [(F @ body.point(d, lerp(v0, v1, k / 8), 0.0002).to_4d()).to_3d() for k in range(9)], r_, role, 5)


def patch(p, F, body, deg, v, r_, base="rust", rim="hazard"):
    """Um emblema redondo cosido ao fato; devolve o referencial dele (Z para fora)."""
    q, n = on_body(F, body, deg, v, 0.0004)
    m = facing(q, n)
    a = m @ Matrix.Rotation(math.radians(90), 4, "X")
    mtube(p, base, a, r_, 0.0050, 30)
    mring(p, rim, sub(a, 0, 0.0022, 0), r_, 0.0020, 30, 6)
    return sub(m, 0, 0, 0.0030)


# ======================================================================================
# Bacia e cintura
# ======================================================================================
BRIEF = cloth([(0.690, 0.050, 0.060, 0, 0.012), (0.716, 0.088, 0.086, 0, 0.012), (0.762, 0.122, 0.102, 0, 0.011), (0.812, 0.136, 0.112, 0, 0.010),
               (0.848, 0.130, 0.110, 0, 0.010), (0.868, 0.116, 0.102, 0, 0.010)], (), 2.3, 14)
BEARING = Vector((0.52, -0.85, -0.06)).normalized()        # para onde olha o rolamento da anca direita


def bearing_frame(s, along=0.0, turn=0.0):
    """O referencial de um aro da anca: o Y ao longo do eixo do rolamento; `turn` inclina-o para o da perna."""
    d = Vector((s * BEARING.x, BEARING.y, BEARING.z))
    leg = (mirror(KNEE, s) - mirror(HIP, s)).normalized()
    d = d.lerp(leg, turn).normalized()
    return frame(mirror(HIP, s) + Vector((-s * 0.004, 0.006, 0)) + d * along, d)


def pelvis(p):
    """A bacia rija do fato, com as duas aberturas inclinadas onde assentam os rolamentos das pernas."""
    solid(p, "shell", ID, BRIEF, nu=44, nv=12)
    front_ = lambda x, y: BRIEF.point(-90 + 25 * x, 0.782 + 0.050 * y, 0.0020)
    oval(p, "trim", ID, front_, (0, 0, -1), round_edge(2.8), 0.008, 0.0030, 36, 6)
    q = BRIEF.point(-90, 0.7920, 0.0060)
    crescent(p, "hazard", facing(q, (0, 0.05, -1)) @ Matrix.Rotation(math.radians(90), 4, "Z"), 0.0200, 0.0060)
    for s in (-1, 1):
        m = bearing_frame(s)
        mtube(p, "dark", sub(m, 0, -0.0060, 0), 0.0780, 0.030, 40)
        mring(p, "trim", sub(m, 0, 0.0060, 0), 0.0830, 0.0135, 48, 11)
        disc(p, "hazard", sub(m, 0, 0.0200, 0), 0.0700, 0.0830, 0.0060, 48)
        ticks(p, "dark", m, 0.0720, 0.0815, 24, 3, (0.0018, 0.0012), 0.0232)


WAIST = Vector((0, 0.9060, 0.0100))


def waist(p):
    """A cintura de tecido, em foles, e o rolamento de prata onde o anel gira."""
    mtube(p, "dark", T(0, 0.8980, 0.0100), 0.1080, 0.080, 44)
    folds(p, "trim", ID, ((0.8700, 0.1170, 0.0125, 0, 0.0100), (0.8840, 0.1150, 0.0105, 0, 0.0100), (0.9300, 0.1160, 0.0110, 0, 0.0100)), 9, 48)
    mtube(p, "metal", T(*WAIST), 0.1220, 0.0180, 52, bevel=0.004)
    mring(p, "glow", T(*WAIST), 0.1225, 0.0028, 52, 6)


# O anel de planeta: um aro graduado, inclinado, preso ao rolamento da cintura por três raios; no jogo gira sem parar.
RING_AT = WAIST
RING_TILT = Matrix.Rotation(math.radians(11.0), 4, "Z") @ Matrix.Rotation(math.radians(-10.0), 4, "X")
RING_R0, RING_R1 = 0.1760, 0.2240


def ring(p):
    m = T(*RING_AT) @ RING_TILT
    disc(p, "trim", m, RING_R0 + 0.0120, RING_R1, 0.0090, 64)
    disc(p, "shell", m, RING_R0, RING_R0 + 0.0080, 0.0070, 60)
    mring(p, "glow", m, RING_R0 + 0.0100, 0.0022, 60, 6)
    mring(p, "hazard", m, RING_R1, 0.0036, 64, 7)
    for s in (-1, 1):
        ticks(p, "rust", m, RING_R0 + 0.0150, RING_R1 - 0.0040, 36, 3, (0.0018, 0.0012), s * 0.0046)
    for k in range(3):
        a = math.radians(120 * k + 40)
        d = Vector((math.cos(a), 0, math.sin(a)))
        rod(p, "metal", at(m, *(d * 0.1160)), at(m, *(d * (RING_R0 + 0.0040))), 0.0050, 10)
        ball(p, "metal", at(m, *(d * (RING_R0 + 0.0010))), 0.0068, 12)
    moon(p, at(m, RING_R1 - 0.0060, 0, 0), 0.0210, "label")
    ball(p, "hazard", at(m, -(RING_R1 - 0.0040) * math.cos(math.radians(24)), 0, (RING_R1 - 0.0040) * math.sin(math.radians(24))), 0.0135, 18)


def moon(p, c, r, role="trim", seeds=((0.2, 0.5, -0.8, 0.30), (-0.5, -0.1, -0.85, 0.22), (0.6, -0.45, -0.6, 0.20), (-0.2, 0.75, 0.6, 0.26), (0.75, 0.2, 0.6, 0.24), (-0.8, 0.3, 0.3, 0.20))):
    """A Lua: uma bola clara com crateras de bordo levantado."""
    ball(p, role, c, r, 30 if r > 0.03 else 18)
    for x, y, z, k in seeds:
        n = Vector((x, y, z)).normalized()
        m = frame(c + n * (r * math.cos(k * 0.9) - r * 0.02), n)
        mring(p, role, m, r * k * 0.86, r * 0.055, 20, 6)
        mtube(p, "metal", sub(m, 0, r * 0.012, 0), r * k * 0.80, r * 0.03, 18)


# ======================================================================================
# Tronco: o peito rijo do fato
# ======================================================================================
CHEST = cloth([(0.9300, 0.112, 0.104, 0, 0.010), (0.9600, 0.132, 0.122, 0, 0.008), (1.0200, 0.148, 0.136, 0, 0.003), (1.1000, 0.158, 0.142, 0, -0.002), (1.1800, 0.161, 0.140, 0, -0.003),
               (1.2500, 0.150, 0.130, 0, 0.001), (1.3000, 0.134, 0.122, 0, 0.004), (1.3240, 0.122, 0.116, 0, 0.005)], (), 2.45, 16)
PORT = 1.0030                       # a altura da vigia da barriga


def torso(p):
    solid(p, "dark", ID, CHEST, lift=-0.0060, nu=44, nv=14)
    for a, b in ((-177.6, -2.4), (2.4, 177.6)):
        shell(p, "shell", ID, CHEST, (a, b), (0.9440, 1.2440), 0.0, 0.007, 0.0030, 24, 11)
    for a, b in ((-179.4, -0.6), (0.6, 179.4)):         # os ombros brancos do fato
        shell(p, "trim", ID, CHEST, (a, b), (1.2480, 1.3240), 0.0030, 0.009, 0.0034, 24, 5)
    ring_tube(p, "hazard", [CHEST.point(d, 1.2465, 0.0006) for d in range(0, 360, 9)], 0.0034, 7)
    ring_tube(p, "metal", [CHEST.point(d, 0.9400, 0.0) for d in range(0, 360, 10)], 0.0070, 8)
    # O arnês: duas fitas brancas dos ombros à cintura, e os rolamentos dos braços.
    for s in (-1, 1):
        strap = lambda u, v, s=s: CHEST.point(-90 + s * lerp(49, 58, u), lerp(0.9500, 1.2400, v), 0.0016)
        skin(p, "trim", ID, strap, Vector((0, 1.10, 0)), 0.0056, 0.0016, 3, 12)
        q = strap(0.5, 0.30)
        mbox(p, "hazard", facing(q, CHEST.normal(-90 + s * 53, 1.0370)), (0.0260, 0.0200, 0.0080), 0.0030, 2)
        c = Vector((s * 0.1560, 1.2020, 0.0060))
        m = frame(c, (s, -0.20, 0))
        mtube(p, "dark", m, 0.0620, 0.040, 36)
        mring(p, "trim", sub(m, 0, 0.0080, 0), 0.0660, 0.0110, 42, 10)
        mring(p, "hazard", sub(m, 0, 0.0200, 0), 0.0630, 0.0040, 42, 7)
        for k in range(3):                              # as luzes dos lados
            y = 1.0300 + 0.0260 * k
            skin(p, "glow", ID, lambda u, v, y=y, s=s: CHEST.point((0 if s > 0 else 180) + lerp(-4, 4, u), y + 0.010 * v, 0.0010), Vector((0, 1.05, 0)), 0.0030, 0.0006, 2, 1)
    porthole(p)
    panel(p)
    cockpit(p)


def porthole(p):
    """A vigia da barriga: por trás do vidro, os pés do robozinho nos pedais."""
    q, n = CHEST.point(-90, PORT, 0.0010), CHEST.normal(-90, PORT)
    m = facing(q, n)
    a = m @ Matrix.Rotation(math.radians(90), 4, "X")
    mtube(p, "dark", a, 0.0500, 0.0060, 40)
    mtube(p, "rubber", sub(a, 0, 0.0030, 0), 0.0440, 0.0020, 36)
    lathe(p, "hazard", a, [(0.0440, 0.0), (0.0540, 0.0), (0.0570, 0.0060), (0.0540, 0.0130), (0.0470, 0.0150), (0.0440, 0.0110), (0.0440, 0.0)], 44)
    for k in range(8):
        b = math.radians(45 * k + 22.5)
        bolt(p, at(a, 0.0505 * math.cos(b), 0.0140, 0.0505 * math.sin(b)), n, 0.0050, washer=False)
    for s in (-1, 1):
        foot_ = sub(m, s * 0.0170, -0.0100 + (0.0060 if s > 0 else 0.0), 0.0140)
        mbox(p, "hazard", sub(foot_, 0, -0.0130, 0.0, rot=(18, 0, 0)), (0.0230, 0.0050, 0.0200), 0.0016, 1)
        mbox(p, "shell", sub(foot_, 0, -0.0010, 0.0010), (0.0210, 0.0180, 0.0230), 0.0080, 3)
        mbox(p, "trim", sub(foot_, 0, -0.0080, 0.0010), (0.0230, 0.0060, 0.0250), 0.0024, 1)
        rod(p, "metal", at(foot_, 0, 0.0060, -0.0040), at(foot_, -s * 0.0040, 0.0400, -0.0080), 0.0062, 12)
    dome(p, "glass", sub(a, 0, 0.0100, 0), 0.0450, 0.0170, 34)


BUBBLE, BUBBLE_R = Vector((0, 1.4760, 0.0030)), 0.1920
RIM_Y = 1.3340


def cockpit(p):
    """O posto de condução: o aro do capacete com os fechos, a bolha de vidro e, lá dentro, os ombros do
    robozinho com as mãos nos dois comandos."""
    m = T(0, RIM_Y, BUBBLE.z)
    mtube(p, "metal", sub(m, 0, -0.0130, 0), 0.1330, 0.0160, 56, bevel=0.004)
    mring(p, "trim", sub(m, 0, 0.0020, 0), 0.1340, 0.0135, 60, 11)
    mring(p, "hazard", sub(m, 0, 0.0150, 0), 0.1310, 0.0046, 60, 7)
    mtube(p, "dark", sub(m, 0, 0.0020, 0), 0.1240, 0.0100, 50)
    mring(p, "glow", sub(m, 0, 0.0080, 0), 0.1130, 0.0034, 50, 6)
    for d in (-38, 38, 142, 218):
        a = math.radians(d)
        q = frame(at(m, 0.1440 * math.cos(a), 0.0040, 0.1440 * math.sin(a)), (math.cos(a), 0, math.sin(a)), Y)
        mbox(p, "hazard", q, (0.0260, 0.0120, 0.0240), 0.0036, 2)
    prof = [(BUBBLE_R * math.cos(math.radians(a)), BUBBLE.y + BUBBLE_R * math.sin(math.radians(a))) for a in range(-47, 90, 8)] + [(0.0, BUBBLE.y + BUBBLE_R)]
    lathe(p, "glass", T(0, 0, BUBBLE.z), prof, bn._lod(56, 26))
    # O robozinho: o tronco branco, o pescoço e os braços até aos comandos.
    solid(p, "trim", ID, Body([(1.3380, 0, 0.004, 0.034, 0.030, 0.030), (1.3520, 0, 0.004, 0.046, 0.038, 0.038), (1.3700, 0, 0.004, 0.044, 0.036, 0.036), (1.3830, 0, 0.004, 0.026, 0.022, 0.022)], 2.2), nu=26, nv=8)
    mring(p, "hazard", T(0, 1.3650, 0.0040), 0.0440, 0.0026, 28, 6)
    rod(p, "dark", (0, 1.3780, 0.0040), (0, 1.4060, 0.0), 0.0170, 18)
    for s in (-1, 1):
        a, b, c = Vector((s * 0.0420, 1.3680, 0.0020)), Vector((s * 0.0800, 1.3560, -0.0120)), Vector((s * 0.0760, 1.3740, -0.0620))
        ball(p, "shell", a, 0.0150, 16)
        hose(p, [a, b, c], 0.0078, "dark", 10)
        ball(p, "shell", b, 0.0110, 14)
        ball(p, "trim", c, 0.0150, 16)
        rod(p, "metal", c + Vector((0, 0.0140, -0.0020)), Vector((s * 0.0760, 1.3400, -0.0660)), 0.0044, 10)
        ball(p, "hazard", c + Vector((0, 0.0180, -0.0020)), 0.0090, 14)
        mring(p, "dark", T(s * 0.0760, 1.3410, -0.0660), 0.0130, 0.0040, 20, 6)


PANEL = Vector((0, 1.1560, -0.1520))


def panel(p):
    """A caixa dos mostradores: o manómetro das probabilidades, o mapa do céu e as teclas; dois tubos
    dão a volta ao peito até ao observatório das costas."""
    m = frame(PANEL, (0, 1, 0.04), (0, 0, -1))
    mbox(p, "trim", m, (0.1220, 0.0880, 0.0320), 0.0120, 3)
    mbox(p, "metal", sub(m, 0, 0, -0.0110), (0.1290, 0.0950, 0.0120), 0.0050, 2)
    d = sub(m, 0.0310, 0.0130, 0.0166) @ Matrix.Rotation(math.radians(90), 4, "X")
    mtube(p, "hazard", d, 0.0215, 0.0080, 32, bevel=0.002)
    mtube(p, "label", sub(d, 0, 0.0036, 0), 0.0180, 0.0030, 30)
    ticks(p, "dark", d, 0.0125, 0.0165, 12, 3, (0.0012, 0.0010), 0.0052)
    rod(p, "shell", at(d, 0, 0.0056, 0), at(d, 0.0100, 0.0056, -0.0095), 0.0010, 6)
    mtube(p, "dark", sub(d, 0, 0.0054, 0), 0.0028, 0.0020, 12)
    s = sub(m, -0.0260, 0.0130, 0.0160)
    mbox(p, "dark", s, (0.0540, 0.0420, 0.0060), 0.0030, 2)
    mbox(p, "rubber", sub(s, 0, 0, 0.0024), (0.0480, 0.0360, 0.0030), 0.0020, 1)
    spots = [at(s, u, v, 0.0044) for u, v in ((-0.0180, 0.0080), (-0.0070, 0.0020), (0.0040, 0.0110), (0.0150, 0.0040), (0.0080, -0.0110), (-0.0110, -0.0110))]
    constellation(p, spots, ((0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 1)), 0.0014)
    for k, role in enumerate(("team", "hazard", "glow", "shell")):
        mbox(p, role, sub(m, -0.0420 + 0.0200 * k, -0.0260, 0.0170), (0.0130, 0.0090, 0.0060), 0.0022, 2)
    mtube(p, "metal", sub(m, 0.0420, -0.0260, 0.0170) @ Matrix.Rotation(math.radians(90), 4, "X"), 0.0085, 0.0080, 20, bevel=0.0018)
    for s in (-1, 1):
        a = at(m, s * 0.0630, -0.0200, 0.0000)
        q = frame(a, (s, -0.10, 0.05))
        mtube(p, "hazard", sub(q, 0, 0.0030, 0), 0.0110, 0.0120, 20, bevel=0.002)
        side = lambda deg, y, lift: CHEST.point(-90 + s * deg, y, lift)
        hose(p, [at(q, 0, 0.0080, 0), side(44, 1.1260, 0.0160), side(74, 1.1040, 0.0120), side(108, 1.1040, 0.0120), Vector((s * 0.1100, 1.1100, 0.1240))], 0.0090, "label", 10)


PACK = Vector((0, 1.1500, 0.1860))
DOME = Vector((0, 1.1620, 0.2360))


def back(p):
    """A mochila de oxigénio, com o observatório: a cúpula fendida e o telescópio a espreitar; em cima, a parabólica
    e a antena de Saturno; em baixo, os mapas do céu enrolados e os propulsores."""
    mbox(p, "trim", T(*PACK), (0.2640, 0.3100, 0.1180), 0.0360, 4)
    for s in (-1, 1):
        mbox(p, "shell", T(s * 0.1180, 1.1500, 0.1860), (0.0460, 0.2500, 0.1000), 0.0180, 3)
        for k in range(4):
            mbox(p, "dark", T(s * 0.1412, 1.0900 + 0.0200 * k, 0.1880), (0.0040, 0.0080, 0.0560), 0.0012, 1)
    mbox(p, "metal", T(0, 1.3040, 0.1800), (0.1900, 0.0160, 0.0760), 0.0060, 2)
    m = frame(DOME, (0, 0.06, 1), (0, 1, 0))          # Y local para trás, Z local para cima
    mtube(p, "shell", sub(m, 0, 0.0080, 0), 0.0900, 0.026, 46, bevel=0.006)
    mring(p, "hazard", sub(m, 0, 0.0220, 0), 0.0840, 0.0042, 46, 7)
    ticks(p, "trim", m, 0.0830, 0.0880, 24, 3, (0.0024, 0.0016), 0.0216)
    m = sub(m, 0, -0.0070, 0)
    r = 0.0800
    for s in (-1, 1):
        def half(u, v, s=s):
            a, b = math.radians(lerp(12.5, 167.5, u)), math.radians(lerp(0.0, 88.0, v))
            return Vector((s * r * math.sin(a) * math.cos(b), 0.0280 + r * 0.90 * math.sin(b), r * math.cos(a) * math.cos(b)))
        skin(p, "label", m, lambda u, v, half=half, s=s: half(u, v) + Vector((s * 0.0110 * math.sin(math.radians(88 * v)), 0, 0)), Vector((0, 0.028, 0)), 0.0060, 0.0022, 14, 8)
        hose(p, [at(m, s * 0.0142, 0.0290 + r * 0.91 * math.sin(math.radians(b)), r * math.cos(math.radians(b))) for b in range(0, 181, 18)], 0.0036, "hazard", 7)
    dome(p, "dark", sub(m, 0, 0.0270, 0), r - 0.0070, (r - 0.0070) * 0.90, 32)
    tube_ = frame(at(m, 0, 0.0540, 0.0200), m.to_3x3() @ Vector((0, 0.62, 0.78)), m.to_3x3() @ Vector((0, 1, 0)))
    mtube(p, "metal", sub(tube_, 0, 0.0280, 0), 0.0120, 0.070, 22, bevel=0.002)
    mtube(p, "hazard", sub(tube_, 0, 0.0580, 0), 0.0156, 0.0180, 24, bevel=0.003)
    mtube(p, "glow", sub(tube_, 0, 0.0674, 0), 0.0118, 0.0020, 22)
    # Os mapas do céu, enrolados, com a fita.
    roll = frame((0, 1.0140, 0.2360), (1, 0, 0), (0, 1, 0))
    for w, r1, half_len in ((0.0, 0.0180, 0.0820), (0.0300, 0.0150, 0.0700)):
        q = sub(roll, 0, 0, -w) if w else roll
        mtube(p, "label", q, r1, half_len * 2, 24, bevel=0.002)
        for s in (-1, 1):
            mring(p, "rust", sub(q, 0, s * half_len, 0), r1 * 0.62, 0.0018, 18, 5)
            mring(p, "rust", sub(q, 0, s * half_len, 0), r1 * 0.28, 0.0014, 14, 5)
        mtube(p, "hazard", sub(q, 0, 0.0100, 0), r1 + 0.0014, 0.0130, 24, bevel=0.0010)
    for s in (-1, 1):
        q = frame((s * 0.0860, 0.9900, 0.1800), (0, -1, 0.12))
        mtube(p, "metal", sub(q, 0, -0.0060, 0), 0.0230, 0.020, 26, bevel=0.004)
        lathe(p, "metal", q, [(0.0150, -0.0060), (0.0180, 0.0020), (0.0270, 0.0300), (0.0240, 0.0300), (0.0140, 0.0060), (0.0, 0.0060)], 28)
        mtube(p, "glow", sub(q, 0, 0.0140, 0), 0.0165, 0.0030, 24)
    dish(p)
    # A antena, com Saturno na ponta.
    a, b = Vector((0.1000, 1.3060, 0.1900)), Vector((0.1240, 1.5400, 0.2260))
    mtube(p, "hazard", frame(a, b - a), 0.0110, 0.0240, 20, bevel=0.002)
    stem(p, "metal", [a, a.lerp(b, 0.5) + Vector((0.005, 0, 0)), b], 0.0052, 0.0028, 10)
    c = b + Vector((0, 0.0160, 0.0020))
    ball(p, "shell", c, 0.0190, 22)
    disc(p, "hazard", T(*c) @ Matrix.Rotation(math.radians(24), 4, "Z"), 0.0250, 0.0330, 0.0030, 34)


# ======================================================================================
# Cabeça: o robozinho dentro da bolha, de cara de lua cheia
# ======================================================================================
# A cabeça desenha-se no seu tamanho (raio 0,134) e encolhe para caber na bolha.
BOT_SCALE, BOT_AT = 0.90, Vector((0, 1.4840, -0.0060))
HC, HR = Vector((0, 1.5080, -0.0050)), 0.1340
SKULL = Body([(HC.y + HR * 0.985 * math.sin(math.radians(a)), 0, HC.z, HR * math.cos(math.radians(a)), HR * 0.98 * math.cos(math.radians(a)), HR * math.cos(math.radians(a)))
              for a in (-86, -74, -60, -45, -30, -15, 0, 15, 30, 45, 60, 74, 86)], 2.0)
FACE_Y, FACE = 1.5020, 0.1800               # o meio e o diâmetro do ecrã
LIMB0, LIMB1 = 0.1060, 0.1180


def front(x, y, lift=0.0):
    """A frente do capacete em (x, y)."""
    _cx, cz, a, bf, _bb = SKULL.row(y)
    q = Vector((x, y, cz - bf * math.sqrt(max(0.0, 1 - (x / a) ** 2))))
    return q + (q - HC).normalized() * lift


def round_front(r, deg, lift=0.0):
    """Um ponto da frente a `r` do meio do visor (0 = à direita dela, 90 = em cima)."""
    a = math.radians(deg)
    return front(r * math.cos(a), FACE_Y + r * math.sin(a), lift)


def screen(p, role="face"):
    n, rings = 64, 7
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    where, rows = {}, []
    for j in range(rings):
        k = 1 - j / rings
        row = []
        for i in range(n):
            a = math.tau * i / n
            x, y = k * math.cos(a) * FACE / 2, k * math.sin(a) * FACE / 2
            v = bm.verts.new(front(x, FACE_Y + y, 0.0030 + 0.0050 * (1 - k * k)))
            where[v] = (x, y)
            row.append(v)
        rows.append(row)
    mid = bm.verts.new(front(0, FACE_Y, 0.0080))
    where[mid] = (0.0, 0.0)
    for a, b in zip(rows, rows[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    for k in range(n):
        bm.faces.new((rows[-1][k], rows[-1][(k + 1) % n], mid))
    for f in bm.faces:
        for loop in f.loops:
            x, y = where[loop.vert]
            loop[uv].uv = (0.5 - x / FACE, 0.5 + y / FACE)
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    if bm.faces[0].normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


def preview_face(p):
    """Só para os renders: os olhos de anel, um deles com a mira, a sobrancelha levantada e o sorriso de quem já
    fez as contas (no jogo é o shader)."""
    for s in (-1, 1):
        cx, cy = s * 0.0350, FACE_Y + 0.0040
        ring_tube(p, "glow", [front(cx + 0.0170 * math.cos(a), cy + 0.0190 * math.sin(a), 0.0082) for a in (math.tau * k / 32 for k in range(32))], 0.0024, 6)
        bn.prism(p, "glow", facing(front(cx, cy, 0.0082), front(cx, cy) - HC), [(0.0082 * math.cos(a), 0.0092 * math.sin(a)) for a in (math.tau * k / 20 for k in range(20))], 0.0012, 0.0)
        up = 0.0060 if s > 0 else 0.0
        hose(p, [front(cx + s * (-0.0150 + 0.0330 * u), cy + 0.0310 + up + 0.0070 * math.sin(math.pi * u) - 0.0050 * u, 0.0080) for u in (0, 0.25, 0.5, 0.75, 1)], 0.0018, "glow", 6)
        if s > 0:               # a mira de medir, no olho direito
            for d in (0, 90, 180, 270):
                a = math.radians(d + 0.0)
                rod(p, "glow", front(cx + 0.0215 * math.cos(a), cy + 0.0235 * math.sin(a), 0.0080), front(cx + 0.0275 * math.cos(a), cy + 0.0290 * math.sin(a), 0.0080), 0.0012, 6)
    hose(p, [front(x, FACE_Y - 0.0420 + y, 0.0080) for x, y in ((-0.0170, 0.0060), (-0.0080, 0.0), (0.0040, -0.0008), (0.0150, 0.0040))], 0.0018, "glow", 6)


COMET = Vector((0.0, 1.5760, 0.1100))        # onde a cauda se prende


def comet(p):
    """A cauda de cometa, curta, a flutuar dentro da bolha: a estrela que a prende e cinco madeixas."""
    m = frame(COMET, (0, 0.62, 0.80), (0, 1, 0))
    mtube(p, "metal", sub(m, 0, 0.0040, 0), 0.0280, 0.016, 28, bevel=0.004)
    mring(p, "hazard", sub(m, 0, 0.0130, 0), 0.0250, 0.0044, 28, 7)
    star(p, "hazard", facing(COMET + Vector((0, 0.0400, 0.0060)), (0, 0.75, -0.66), (0, 1, 0.8)), 0.0190, 0.0080)
    rod(p, "metal", COMET + Vector((0, 0.0160, 0.0100)), COMET + Vector((0, 0.0340, 0.0070)), 0.0050, 12)
    for spread, long_, drop, width, role in ((0.0, 1.00, 0.0, 0.050, "trim"), (-0.036, 0.90, 0.006, 0.042, "shell"), (0.036, 0.90, 0.006, 0.042, "shell"),
                                              (-0.062, 0.70, 0.018, 0.034, "rust"), (0.062, 0.70, 0.018, 0.034, "rust")):
        a = COMET + Vector((spread * 0.24, 0.0060 - drop * 0.4, 0.0060))
        pts = [a, a + Vector((spread * 0.45, 0.0040 * long_ - drop, 0.0360 * long_)), a + Vector((spread * 0.90, -0.0380 * long_ - drop, 0.0560 * long_)),
               a + Vector((spread * 1.20, -0.0860 * long_ - drop, 0.0500 * long_)), a + Vector((spread * 1.50, -0.1240 * long_ - drop, 0.0620 * long_))]
        ns = [Vector((spread * 6, 1.0, 0.4)), Vector((spread * 6, 0.9, 0.8)), Vector((spread * 8, 0.3, 1.0)), Vector((spread * 8, 0.1, 1.0)), Vector((spread * 8, 0.4, 0.9))]
        lock(p, role, pts, ns, width, 0.0120, 0.06, 8)


def dish(p):
    """A parabólica, no canto da mochila, com o captor aceso em três varetas."""
    root = Vector((-0.0980, 1.3060, 0.1880))
    n = Vector((-0.62, 0.62, 0.48)).normalized()
    mtube(p, "hazard", T(*root), 0.0190, 0.0180, 24, bevel=0.003)
    c = root + Vector((-0.0160, 0.0560, 0.0080))
    rod(p, "dark", root, c, 0.0110, 14)
    ball(p, "metal", c, 0.0150, 16)
    m = frame(c + n * 0.0080, n) @ Matrix.Scale(1.25, 4)
    bowl = [(0.0, 0.0), (0.0200, 0.0018), (0.0360, 0.0080), (0.0500, 0.0180), (0.0560, 0.0236)]
    lathe(p, "trim", m, [(r, y - 0.0040) for r, y in bowl] + [(0.0585, 0.0232), (0.0560, 0.0262)] + [(r, y + 0.0012) for r, y in reversed(bowl[:-1])], 40)
    mring(p, "hazard", sub(m, 0, 0.0244, 0), 0.0575, 0.0030, 40, 7)
    tip = at(m, 0, 0.0440, 0)
    for k in range(3):
        a = math.radians(90 + 120 * k)
        rod(p, "metal", at(m, 0.0460 * math.cos(a), 0.0170, 0.0460 * math.sin(a)), tip, 0.0018, 8)
    ball(p, "glow", tip, 0.0076, 14)


def head(p, face_role="face"):
    """A cabecinha da ÓRBITA, dentro da bolha."""
    bot(Through(p, T(*BOT_AT) @ Matrix.Scale(BOT_SCALE, 4) @ T(*-HC)), face_role)


def bot(p, face_role):
    solid(p, "shell", ID, SKULL, nu=56, nv=24)
    if face_role == "face":
        preview_face(p)
    screen(p, face_role)
    # O aro branco do visor, o limbo graduado de latão à volta e o ponteiro.
    ring_tube(p, "trim", [round_front(FACE / 2 + 0.0070, d, 0.0060) for d in range(0, 360, 8)], 0.0105, 12)
    limb_ = lambda u, v: round_front(lerp(LIMB0, LIMB1, v), 360 * u, 0.0024)
    for q in range(4):
        skin(p, "hazard", ID, lambda u, v, q=q: limb_((q + u) / 4, v), HC, 0.0050, 0.0012, 14, 2)
    for k in range(36):
        long_ = k % 3 == 0
        a, b = round_front(LIMB0 + 0.0020, 10 * k, 0.0026), round_front(LIMB1 - (0.0016 if long_ else 0.0054), 10 * k, 0.0026)
        rod(p, "dark", a, b, 0.0010 if long_ else 0.0007, 4)
    q = round_front((LIMB0 + LIMB1) / 2, 38, 0.0050)
    n = (q - HC).normalized()
    out = (round_front(LIMB1, 38) - round_front(LIMB0, 38)).normalized()
    bn.prism(p, "team", facing(q, n, out), [(-0.0070, 0.0080), (0.0070, 0.0080), (0.0, -0.0110)], 0.0050, 0.0008)
    # A lua crescente na testa e as costuras do capacete.
    q = round_front(LIMB1 + 0.0040, 90, 0.0130)
    crescent(p, "hazard", facing(q, (0, 0.34, -0.94)) @ Matrix.Rotation(math.radians(90), 4, "Z"), 0.0210, 0.0070)
    rod(p, "metal", round_front(LIMB1, 90, -0.0040), q + Vector((0, -0.0080, 0.0020)), 0.0050, 10)
    for d in (-28, 208):
        hose(p, [SKULL.point(d, HC.y + HR * 0.98 * math.sin(math.radians(a)), 0.0004) for a in range(-52, 74, 14)], 0.0018, "dark", 6)
    for s in (-1, 1):           # os auscultadores, com a luz e uma antena curta
        ear = frame(Vector((s * 0.1300, 1.5040, 0.0060)), X * s, Y)
        mtube(p, "metal", sub(ear, 0, 0.0020, 0), 0.0340, 0.018, 30, bevel=0.003)
        mtube(p, "trim", sub(ear, 0, 0.0130, 0), 0.0290, 0.012, 30, bevel=0.004)
        mring(p, "glow", sub(ear, 0, 0.0190, 0), 0.0200, 0.0024, 28, 6)
        star(p, "hazard", frame(at(ear, 0, 0.0194, 0), Y, X * s), 0.0115, 0.0030)
        a, b = Vector((s * 0.1420, 1.5240, 0.0060)), Vector((s * 0.1470, 1.5880, 0.0180))
        stem(p, "metal", [a, a.lerp(b, 0.5) + Vector((s * 0.003, 0, 0)), b], 0.0046, 0.0030, 9)
        ball(p, "hazard" if s > 0 else "label", b, 0.0110, 14)
    comet(p)


# ======================================================================================
# Ombros e braços
# ======================================================================================
PUFF = cloth([(-0.0600, 0.0660, 0.0680, 0, 0), (-0.0300, 0.0740, 0.0760, 0, 0), (0.0, 0.0760, 0.0780, -0.0040, 0), (0.0300, 0.0680, 0.0700, -0.0120, 0), (0.0560, 0.0440, 0.0460, -0.0240, 0)], (), 2.0, 12)
SLEEVE = cloth([(-0.2000, 0.0540, 0.0560, 0, 0), (-0.1700, 0.0620, 0.0640, 0, 0), (-0.1200, 0.0660, 0.0680, 0, 0), (-0.0600, 0.0660, 0.0680, 0, 0)], ((-0.0720, 0.13, 0.009), (-0.1300, 0.05, 0.008), (-0.1780, 0.11, 0.008)), 2.05, 34)


def shoulder(p, side):
    """O ombro do fato: a manga cheia que sai do rolamento, em foles, com a braçadeira lilás."""
    F = limb(SHOULDER, ELBOW, side)
    solid(p, "trim", F, PUFF, nu=38, nv=10)
    m = frame((side * 0.1860, 1.2080, 0.0070), (side, -0.12, 0))
    for k, (r_, thick) in enumerate(((0.0600, 0.0110), (0.0640, 0.0105))):
        mring(p, "trim", sub(m, 0, 0.0130 * k - 0.0040, 0), r_ - 0.0050, thick, 38, 9)


def upper_arm(p, side):
    F = limb(SHOULDER, ELBOW, side)
    ln = (SHOULDER - ELBOW).length
    ball(p, "dark", at(F, 0, 0, 0), 0.0400, 20)
    rod(p, "dark", at(F, 0, -0.010, 0), at(F, 0, -ln + 0.020, 0), 0.0280, 20)
    solid(p, "trim", F, SLEEVE, nu=38, nv=26)
    ribbon(p, "shell", F, SLEEVE, -0.0980, -0.0820)
    ribbon(p, "shell", F, SLEEVE, -0.1660, -0.1580)
    seams(p, F, SLEEVE, (0, 180), -0.1560, -0.1000)
    folds(p, "trim", F, ((-0.2020, 0.0560, 0.0105, 0, 0), (-0.2140, 0.0520, 0.0095, 0, 0)))
    # O emblema: Saturno à direita, a Lua à esquerda.
    m = patch(p, F, SLEEVE, -34, -0.1280, 0.0235)
    if side > 0:
        ball(p, "hazard", at(m, 0, 0, 0.0010), 0.0088, 16)
        tilt = m @ Matrix.Rotation(math.radians(-22), 4, "Z") @ Matrix.Rotation(math.radians(72), 4, "X")
        disc(p, "trim", sub(tilt, 0, 0, 0), 0.0120, 0.0165, 0.0016, 28)
    else:
        crescent(p, "label", sub(m, 0.0010, 0, 0.0004), 0.0140, 0.0030)
        star(p, "hazard", sub(m, 0.0060, 0.0040, 0.0006), 0.0052, 0.0024)


def fat(F):
    """Engorda o antebraço (só na largura) para a grossura do fato."""
    return F @ Matrix.Diagonal((WIDE, 1, WIDE, 1)) @ F.inverted()


def elbow(p, F):
    """O cotovelo de telescópio: o eixo com um círculo graduado de latão de cada lado."""
    R = F.to_3x3()
    mtube(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0310, 0.060, 28, bevel=0.004)
    for s in (-1, 1):
        f = frame(at(F, s * 0.0310, 0, 0), R @ (X * s))
        mtube(p, "hazard", f, 0.0330, 0.0060, 34, bevel=0.0016)
        ticks(p, "dark", f, 0.0240, 0.0310, 18, 3, (0.0014, 0.0010), 0.0032)
        mtube(p, "trim", sub(f, 0, 0.0050, 0), 0.0190, 0.0070, 26, bevel=0.002)
        mtube(p, "metal", sub(f, 0, 0.0090, 0), 0.0080, 0.0050, 16, bevel=0.0012)


CUFF = cloth([(-0.2060, 0.0440, 0.0450, 0, 0), (-0.1760, 0.0470, 0.0480, 0, 0), (-0.1100, 0.0500, 0.0510, 0, 0), (-0.0600, 0.0490, 0.0500, 0, 0), (-0.0360, 0.0440, 0.0450, 0, 0)],
              ((-0.0600, 0.12, 0.007), (-0.0800, 0.08, 0.006)), 2.05, 30)


def left_forearm(p, F):
    """A manga esquerda, de tecido, com a calculadora de pulso (o ecrã com a conta feita e as teclas) e o rolamento da luva."""
    R = F.to_3x3()
    rod(p, "dark", at(F, 0, -0.014, 0), at(F, 0, -0.214, 0), 0.0270, 20)
    solid(p, "trim", F, CUFF, nu=38, nv=24)
    ribbon(p, "shell", F, CUFF, -0.1900, -0.1780)
    lathe(p, "metal", sub(F, 0, -0.2060, 0), [(0.0380, 0.0100), (0.0480, 0.0100), (0.0500, 0.0040), (0.0500, -0.0040), (0.0480, -0.0100), (0.0380, -0.0100), (0.0380, 0.0100)], 38)
    mring(p, "hazard", sub(F, 0, -0.2060, 0), 0.0500, 0.0026, 38, 6)
    q, n = on_body(F, CUFF, -34, -0.1220, 0.0040)
    m = frame(q, R @ Y, n)
    mbox(p, "dark", m, (0.0460, 0.0940, 0.0140), 0.0055, 3)
    mbox(p, "rubber", sub(m, 0, 0.0240, 0.0062), (0.0370, 0.0350, 0.0036), 0.0018, 1)
    for u, w in ((0.0260, 0.0090), (0.0200, 0.0010), (0.0280, -0.0070)):
        mbox(p, "glow", sub(m, (0.0310 - u) / 2, 0.0240 + w, 0.0084), (u, 0.0036, 0.0010), 0.0003, 1)
    for i in range(3):
        for j in range(4):
            role = "hazard" if (i, j) == (2, 3) else "team" if j == 3 else "trim"
            mbox(p, role, sub(m, -0.0120 + 0.0120 * i, -0.0040 - 0.0110 * j, 0.0078), (0.0088, 0.0076, 0.0036), 0.0013, 1)


# ---- o antebraço direito: a Luneta de Plasma ----
# No referencial do antebraço (u para fora, v para o cotovelo, w para trás; com a arma em frente, w fica para
# baixo). `arm_motion(t)` leva da mão (0) à luneta (1).
LN = (ELBOW - WRIST).length
PORT_V = -0.1880                # a boca do antebraço
TUBES = (0.0385, 0.0330, 0.0275)
OUTS = (0.0900, 0.1950, 0.3050)        # quanto avança cada tubo
TWIST = (90.0, -90.0, 90.0)            # e quanto roda
HINGE = Vector((0, -0.1960, 0.0370))   # a charneira do pulso, por baixo da boca
FOLD = 178.0
DOOR = (0.0400, 0.0220)                # as charneiras das abas (u, w)
DOORS_OPEN, DOORS_AJAR = 112.0, 58.0
HOUSE = Body([(-0.1900, 0, 0, 0.0470, 0.0470, 0.0470), (-0.1500, 0, 0, 0.0490, 0.0490, 0.0480), (-0.0900, 0, 0, 0.0470, 0.0470, 0.0460), (-0.0420, 0, 0, 0.0410, 0.0410, 0.0410),
              (-0.0300, 0, 0, 0.0350, 0.0350, 0.0350)], 2.1)


def forearm(model, side, sfx):
    F = limb(ELBOW, WRIST, side)
    p = Through(model.part("antebraco" + sfx, "antebraco" + sfx), fat(F))
    elbow(p, F)
    if side < 0:
        left_forearm(p, F)
        return
    R = F.to_3x3()
    solid(p, "dark", F, HOUSE, -0.1860, -0.0320, -0.0060, 32, 6)
    for a, b in ((-218, -92), (-88, 38)):          # a casca lilás; por baixo ficam as abas da barquinha
        shell(p, "shell", F, HOUSE, (a, b), (-0.1840, -0.0340), 0.0, 0.0060, 0.0026, 14, 9)
    lathe(p, "hazard", sub(F, 0, PORT_V, 0), [(0.0400, 0.0060), (0.0490, 0.0060), (0.0505, 0.0), (0.0490, -0.0050), (0.0400, -0.0050), (0.0400, 0.0060)], 40)
    ring_tube(p, "metal", [(F @ HOUSE.point(d, -0.0400, 0.0006).to_4d()).to_3d() for d in range(0, 360, 14)], 0.0040, 7)
    # A calha da mira, em cima, com a escala.
    mbox(p, "trim", sub(F, 0, -0.1080, -0.0490), (0.0180, 0.1360, 0.0080), 0.0030, 2)
    for k in range(9):
        mbox(p, "dark", sub(F, 0, -0.0500 - 0.0145 * k, -0.0532), (0.0120 if k % 2 == 0 else 0.0070, 0.0014, 0.0010), 0.0003, 1)
    for s in (-1, 1):
        rod(p, "metal", at(F, s * DOOR[0], -0.0480, DOOR[1]), at(F, s * DOOR[0], -0.1800, DOOR[1]), 0.0050, 12)
        skin(p, "trim", F, lambda u, v, s=s: HOUSE.point((0 if s > 0 else 180) + lerp(-13, 13, u) - (18 if s > 0 else -18), lerp(-0.1660, -0.0640, v), 0.0016), Vector((0, -0.11, 0)), 0.0050, 0.0016, 4, 8)
        rod(p, "metal", at(F, s * 0.0130, HINGE.y, HINGE.z), at(F, s * 0.0330, HINGE.y, HINGE.z), 0.0074, 14)
        mbox(p, "metal", sub(F, s * 0.0290, HINGE.y + 0.0110, HINGE.z + 0.0010), (0.0090, 0.0240, 0.0130), 0.0030, 1)


def tube(p, F, k):
    """O tubo `k` da luneta, recolhido: a gola de latão à frente, a pega serrilhada e o friso."""
    r = TUBES[k]
    role = ("trim", "shell", "dark")[k]
    v0, v1 = PORT_V + 0.0040, PORT_V + 0.1400
    lathe(p, role, F, [(r - 0.0035, v0), (r, v0), (r, v1), (r - 0.0035, v1), (r - 0.0035, v0)], 36)
    lathe(p, "hazard", F, [(r - 0.0036, v0 - 0.0010), (r + 0.0012, v0 - 0.0010), (r + 0.0012, v0 + 0.0110), (r + 0.0002, v0 + 0.0130), (r - 0.0036, v0 + 0.0130), (r - 0.0036, v0 - 0.0010)], 36)
    for i in range(18):
        a = math.tau * i / 18
        mbox(p, "hazard", sub(F, (r + 0.0010) * math.cos(a), v0 + 0.0050, (r + 0.0010) * math.sin(a)) @ Matrix.Rotation(-a, 4, "Y"), (0.0016, 0.0080, 0.0034), 0.0004, 1)
    mring(p, "hazard" if k != 1 else "trim", sub(F, 0, v0 + 0.0560, 0), r, 0.0016, 36, 6)
    for i in range(7):          # a escala ao longo do tubo
        mbox(p, "dark" if k < 2 else "metal", sub(F, 0, v0 + 0.0240 + 0.0080 * i, -(r + 0.0001)), (0.0100 if i % 3 == 0 else 0.0060, 0.0012, 0.0008), 0.0002, 1)


def scope(model, side, sfx):
    """As peças que se mexem: o pulso, as abas da barquinha, os três tubos, a mira, o botão da focagem e a tampa."""
    if side < 0:
        return
    F = limb(ELBOW, WRIST, side)
    R = F.to_3x3()
    bone = "antebraco" + sfx
    part = lambda name: Through(model.part(name + sfx, bone), fat(F))
    p = part("pulso")
    mtube(p, "metal", sub(F, 0, PORT_V - 0.0080, 0), 0.0400, 0.0060, 34, bevel=0.002)
    mtube(p, "trim", sub(F, 0, PORT_V - 0.0130, 0), 0.0340, 0.0060, 32, bevel=0.002)
    mtube(p, "dark", sub(F, 0, -0.2140, 0), 0.0220, 0.0360, 22, bevel=0.003)
    mbox(p, "metal", sub(F, 0, HINGE.y - 0.0010, HINGE.z - 0.0080), (0.0220, 0.0110, 0.0260), 0.0030, 2)
    rod(p, "hazard", at(F, -0.0130, HINGE.y, HINGE.z), at(F, 0.0130, HINGE.y, HINGE.z), 0.0072, 14)
    for i, s in enumerate((1, -1)):
        p = part(f"aba{i}")
        flap = lambda u, v, s=s: HOUSE.point(90 - s * lerp(1.5, 52, u), lerp(-0.1800, -0.0480, v), 0.0010)
        skin(p, "shell", F, flap, Vector((0, -0.114, 0)), 0.0050, 0.0022, 9, 7)
        skin(p, "glow", F, lambda u, v, flap=flap: flap(lerp(0.40, 0.52, u), lerp(0.16, 0.84, v)) * 1.0 + Vector((s * 0.0006, 0, 0.0010)), Vector((0, -0.114, 0)), 0.0026, 0.0006, 2, 5)
    for k, name in enumerate(("tubo0", "tubo1", "cano")):
        p = part(name)
        tube(p, F, k)
        if name == "cano":      # a lente
            lathe(p, "rubber", F, [(0.0, PORT_V + 0.0110), (0.0240, PORT_V + 0.0110)], 30)
            mtube(p, "glow", sub(F, 0, PORT_V + 0.0092, 0), 0.0180, 0.0030, 30)
            mring(p, "metal", sub(F, 0, PORT_V + 0.0080, 0), 0.0205, 0.0022, 30, 6)
    p = part("tampa")
    c = sub(F, 0, PORT_V + 0.0010, 0)
    mtube(p, "hazard", c, 0.0268, 0.0040, 34, bevel=0.0012)
    star(p, "trim", frame(at(c, 0, -0.0026, 0), R @ Z * -1, R @ -Y), 0.0150, 0.0020)
    mbox(p, "metal", sub(F, 0, PORT_V + 0.0030, -0.0290), (0.0120, 0.0080, 0.0060), 0.0016, 1)
    p = part("mira")
    m = sub(F, 0, -0.0880, -0.0660)
    mtube(p, "dark", m, 0.0098, 0.0840, 22, bevel=0.0016)
    for v, r in ((-0.0400, 0.0124), (0.0380, 0.0112)):
        mtube(p, "hazard", sub(m, 0, v, 0), r, 0.0120, 24, bevel=0.0018)
    mtube(p, "glow", sub(m, 0, -0.0464, 0), 0.0090, 0.0016, 20)
    for v in (-0.0180, 0.0180):
        mbox(p, "metal", sub(m, 0, v, 0.0090), (0.0080, 0.0090, 0.0100), 0.0020, 1)
    p = part("foco")                            # o botão da focagem, do lado de fora
    k = frame(at(F, 0.0480, -0.1500, -0.0060), R @ X)
    mtube(p, "metal", k, 0.0060, 0.0160, 14)
    mtube(p, "hazard", sub(k, 0, 0.0100, 0), 0.0135, 0.0090, 12, bevel=0.0016)
    mbox(p, "dark", sub(k, 0.0080, 0.0150, 0), (0.0080, 0.0016, 0.0020), 0.0004, 1)


# ---- as mãos ----
PRONATION = 24.0


def hand_frame(side, pronation=PRONATION):
    return limb(WRIST, WRIST - (ELBOW - WRIST), side) @ Matrix.Rotation(math.radians(pronation), 4, "Y") @ Matrix.Scale(HAND, 4)


def hand_rest(side, pose="solta"):
    return bt.hand_shape(hand_frame(side), bt.POSES[pose])


def phalanx(p, m, length, width, height, last):
    """Um gomo de luva: redondo e cheio, com a ponta de borracha."""
    c = sub(m, 0, -length / 2, 0)
    mbox(p, "shell", c, (height, length * 1.06, width), 0.0086, 3)
    if last:
        mbox(p, "rust", sub(c, -height * 0.20, -length * 0.16, 0), (height * 0.74, length * 0.66, width * 0.86), 0.0066, 2)
    else:
        mtube(p, "dark", sub(m, 0, -length, 0), height * 0.44, 0.0040, 14)


def hand(model, side, sfx, pose="solta"):
    """A luva do fato: lilás e cheia, de punho branco em foles, com a palma de borracha e uma estrela nas costas."""
    bone = "mao" + sfx
    rest = hand_rest(side, pose)
    H = rest["palma"]
    p = model.part("palma" + sfx, bone)
    mtube(p, "dark", sub(H, 0, 0.0020, 0), 0.0230, 0.030, 22, bevel=0.003)
    for v, r_ in ((-0.0040, 0.0270), (-0.0150, 0.0300)):
        mring(p, "trim", sub(H, 0, v, 0), r_ - 0.0040, 0.0080, 30, 9)
    palm = sub(H, 0, -0.056, 0)
    mbox(p, "shell", palm, (0.0420, 0.0760, 0.0860), 0.0170, 4)
    mbox(p, "rust", sub(palm, -0.0140, -0.0020, 0), (0.0180, 0.0580, 0.0700), 0.0080, 3)
    back_ = sub(palm, 0.0180, 0.0020, 0)
    mbox(p, "trim", back_, (0.0090, 0.0500, 0.0600), 0.0042, 2)
    star(p, "hazard", frame(at(back_, 0.0050, 0.0000, 0), H.to_3x3() @ Y, H.to_3x3() @ X), 0.0150, 0.0024)
    for i, lengths in enumerate(br.DIGITS):
        for k, length in enumerate(lengths):
            phalanx(model.part(f"dedo{i}{k}{sfx}", bone), rest[f"dedo{i}{k}"], length, 0.0204, 0.0204, k == 2)
    p = model.part("polegar0" + sfx, bone)
    base = rest["polegar0"]
    mbox(p, "shell", sub(base, 0, -0.015, 0), (0.0220, 0.038, 0.0240), 0.0090, 3)
    for k, length in enumerate(br.THUMB):
        phalanx(model.part(f"polegar{k + 1}{sfx}", bone), rest[f"polegar{k + 1}"], length, 0.0216, 0.0212, k == 1)


# Os instantes da transformação (0 = mão, 1 = luneta).
FIST_AT, FOLD_AT = (0.0, 0.15), (0.18, 0.44)
DOORS_AT = (0.10, 0.24, 0.42, 0.56)
TUBES_AT = ((0.48, 0.66), (0.52, 0.75), (0.56, 0.84))
SIGHT_AT, CAP_AT = (0.62, 0.80), (0.84, 0.97)
SIGHT = Vector((0, -0.0480, -0.0100))       # quanto a mira avança e sobe
CAP_OPEN = 118.0


def arm_motion(t, side=1, pose="solta", fire=0.0):
    """A transformação do braço direito: {peça: deslocação}, em coordenadas do corpo em repouso."""
    F = limb(ELBOW, WRIST, side)
    Fi = F.inverted()
    fist = ease(t, *FIST_AT)
    turn = Matrix.Rotation(math.radians(FOLD * ease(t, *FOLD_AT)), 4, "X")
    fold = about((0, HINGE.y, HINGE.z * WIDE), turn)
    doors = DOORS_OPEN * ease(t, *DOORS_AT[:2]) - (DOORS_OPEN - DOORS_AJAR) * ease(t, *DOORS_AT[2:])
    out = {"pulso": F @ fold @ Fi, "mira": F @ T(0, SIGHT.y * ease(t, *SIGHT_AT), SIGHT.z * WIDE * ease(t, *SIGHT_AT)) @ Fi,
           "foco": F @ about((0, -0.1500, -0.0060 * WIDE), Matrix.Rotation(math.radians(-270 * ease(t, 0.48, 0.84)), 4, "X")) @ Fi}
    for i, s in enumerate((1, -1)):
        out[f"aba{i}"] = F @ about((s * DOOR[0] * WIDE, 0, DOOR[1] * WIDE), Matrix.Rotation(math.radians(s * doors), 4, "Y")) @ Fi
    for k, name in enumerate(("tubo0", "tubo1", "cano")):
        x = ease(t, *TUBES_AT[k])
        kick = 0.018 * fire if name == "cano" else 0.0
        out[name] = F @ T(0, -OUTS[k] * x + kick, 0) @ Matrix.Rotation(math.radians(TWIST[k] * x), 4, "Y") @ Fi
    lid = about((0, PORT_V + 0.0020, -0.0290 * WIDE), Matrix.Rotation(math.radians(-CAP_OPEN * ease(t, *CAP_AT)), 4, "X"))
    x = ease(t, *TUBES_AT[2])
    out["tampa"] = F @ T(0, -OUTS[2] * x + 0.018 * fire, 0) @ Matrix.Rotation(math.radians(TWIST[2] * (x - 1)), 4, "Y") @ lid @ Fi
    H = F @ fold @ T(0, -LN, 0) @ Matrix.Rotation(math.radians(lerp(PRONATION, -90.0, fist)), 4, "Y") @ Matrix.Scale(HAND, 4)
    now, rest = bt.hand_shape(H, bt.mix_pose(pose, "punho", fist)), hand_rest(side)
    for name in rest:
        out[name] = now[name] @ rest[name].inverted()
    return out


# ======================================================================================
# Pernas
# ======================================================================================
THIGH = cloth([(-0.2660, 0.0640, 0.0660, 0, 0), (-0.2200, 0.0740, 0.0770, 0, 0), (-0.1500, 0.0800, 0.0840, 0, 0), (-0.0900, 0.0800, 0.0830, 0, 0), (-0.0560, 0.0720, 0.0740, 0, 0)],
               ((-0.0860, 0.12, 0.008), (-0.1620, 0.05, 0.009), (-0.2300, 0.10, 0.008), (-0.2500, 0.10, 0.007)), 2.05, 36)
SHIN = cloth([(-0.2660, 0.0600, 0.0620, 0, 0), (-0.2200, 0.0680, 0.0700, 0, 0.002), (-0.1400, 0.0730, 0.0760, 0, 0.004), (-0.0800, 0.0700, 0.0720, 0, 0.002), (-0.0500, 0.0620, 0.0640, 0, 0)],
              ((-0.0760, 0.11, 0.008), (-0.0960, 0.08, 0.007), (-0.1760, 0.05, 0.009), (-0.2360, 0.11, 0.008)), 2.05, 36)


def thigh(p, side):
    """A coxa do fato: por cima, os dois aros de dentro do giroscópio, cada um mais direito do que o outro; por
    baixo, o tecido cheio, com as fases da lua numa fita, por fora."""
    F = limb(HIP, KNEE, side)
    ln = (HIP - KNEE).length
    R = F.to_3x3()
    base = F if side > 0 else F @ S
    tilt = lambda k, v: sub(F, 0, v, 0) @ Matrix.Rotation(math.radians(k), 4, "Z")
    del base
    ball(p, "dark", at(F, 0, 0, 0), 0.0640, 26)
    mring(p, "shell", tilt(20, -0.0200), 0.0720, 0.0110, 46, 10)
    mring(p, "metal", tilt(12, -0.0350), 0.0705, 0.0070, 44, 8)
    mring(p, "trim", tilt(6, -0.0500), 0.0690, 0.0120, 44, 10)
    solid(p, "trim", F, THIGH, nu=42, nv=30)
    ribbon(p, "shell", F, THIGH, -0.1180, -0.1040)
    seams(p, F, THIGH, (90, 180), -0.2300, -0.1220)
    # As fases da lua, por fora: nova, crescente, meia e cheia.
    strip = lambda u, v: THIGH.point(lerp(-40, -20, u), lerp(-0.2360, -0.1200, v), 0.0014)
    skin(p, "rust", F, strip, Vector((0, -0.17, 0)), 0.0050, 0.0016, 4, 8)
    for k in range(4):
        q, n = on_body(F, THIGH, -30, -0.1340 - 0.0290 * k, 0.0024)
        m = frame(q, R @ Y, n)
        a = m @ Matrix.Rotation(math.radians(90), 4, "X")
        mring(p, "label", a, 0.0104, 0.0011, 24, 5)
        if k == 1:
            crescent(p, "label", sub(m, -0.0010, 0, 0.0004), 0.0096, 0.0016)
        elif k == 2:
            half = [(0.0100 * math.cos(b), 0.0100 * math.sin(b)) for b in (math.radians(lerp(90, 270, i / 12)) for i in range(13))]
            bn.prism(p, "label", sub(m, 0, 0, 0.0004), half, 0.0016, 0.0)
        elif k == 3:
            mtube(p, "label", a, 0.0104, 0.0022, 24)
    folds(p, "trim", F, ((-0.2720, 0.0660, 0.0125, 0, 0), (-0.2880, 0.0640, 0.0115, 0, 0)), 9, 38)
    rod(p, "dark", at(F, 0, -0.2600, 0), at(F, 0, -ln, 0), 0.0420, 26)


def shin(p, side):
    F = limb(KNEE, ANKLE, side)
    ln = (KNEE - ANKLE).length
    R = F.to_3x3()
    mtube(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0460, 0.088, 32, bevel=0.008)
    folds(p, "trim", F, ((-0.0140, 0.0640, 0.0110, 0, 0), (-0.0290, 0.0660, 0.0120, 0, 0), (-0.0450, 0.0660, 0.0120, 0, 0)), 9, 38)
    # A joelheira rija: a lua cheia, com crateras, na fita que a prende.
    cap = lambda x, y: Vector((0.0520 * math.sin(math.radians(66 * x)) / math.sin(math.radians(66)), 0.0060 + 0.0500 * y,
                               -0.0330 - 0.0400 * math.cos(math.radians(66 * x)) * (1 - 0.34 * abs(y) ** 2.0)))
    oval(p, "shell", F, cap, Vector((0, 0, 0)), round_edge(2.2), 0.012, 0.0046, 38, 6)
    oval(p, "label", F, lambda x, y: cap(0.62 * x, 0.62 * y) + Vector((0, 0, -0.0040)), Vector((0, 0, 0)), round_edge(2.0), 0.008, 0.0030, 34, 5)
    for x, y, r_ in ((-0.20, 0.22, 0.0088), (0.22, 0.0, 0.0066), (-0.08, -0.30, 0.0060)):
        q = (F @ (cap(x, y) + Vector((0, 0, -0.0042))).to_4d()).to_3d()
        n = (R @ (cap(x, y) - Vector((0, 0, 0.010)))).normalized()
        mring(p, "label", frame(q, n), r_, 0.0019, 18, 6)
        mtube(p, "metal", frame(q, n), r_ * 0.92, 0.0012, 18)
    solid(p, "trim", F, SHIN, nu=42, nv=30)
    ribbon(p, "shell", F, SHIN, -0.1240, -0.1100)
    seams(p, F, SHIN, (0, 90, 180), -0.2260, -0.1280)
    # O bolso da canela, com o lápis e a régua de cálculo, só na perna esquerda.
    if side < 0:
        q, n = on_body(F, SHIN, -28, -0.1760, 0.0020)
        m = frame(q, R @ Y, n)
        mbox(p, "label", m, (0.0520, 0.0560, 0.0140), 0.0060, 2)
        mbox(p, "shell", sub(m, 0, 0.0230, 0.0036), (0.0540, 0.0160, 0.0120), 0.0036, 2)
        rod(p, "hazard", at(m, -0.0120, 0.0100, 0.0020), at(m, -0.0140, 0.0520, 0.0020), 0.0044, 8)
        mbox(p, "metal", sub(m, 0.0100, 0.0400, 0.0010), (0.0150, 0.0380, 0.0040), 0.0010, 1)
    folds(p, "trim", F, ((-0.2720, 0.0620, 0.0110, 0, 0),), 9, 38)
    mtube(p, "metal", sub(F, 0, -0.2860, 0), 0.0600, 0.0160, 40, bevel=0.004)
    mring(p, "hazard", sub(F, 0, -0.2860, 0), 0.0604, 0.0024, 40, 6)
    mtube(p, "dark", sub(F, 0, -ln + 0.024, 0), 0.0340, 0.050, 26)


BOOT = tuple((w * 1.02, a * 1.10, h * 1.10) for w, a, h in br.BOOT)
G = -ANKLE.y
SOLE_V = G + 0.034
TOE_HINGE = (G + 0.040, -0.1020)
BOOT_NAMES = ("BOOT", "G", "SOLE_V", "TOE_HINGE")


@contextmanager
def boots():
    saved = {n: getattr(br, n) for n in BOOT_NAMES}
    for n in BOOT_NAMES:
        setattr(br, n, globals()[n])
    try:
        yield
    finally:
        for n, v in saved.items():
            setattr(br, n, v)


def tread(p, F, w0, w1, n):
    """As travessas da sola das botas lunares, à vista dos dois lados."""
    for k in range(n):
        w = lerp(w0, w1, (k + 0.5) / n)
        a = br._hermite([r[0] for r in BOOT], [r[1] for r in BOOT], w)
        for s in (-1, 1):
            mbox(p, "rust", sub(F, s * (a + 0.0048), G + 0.0120, w), (0.0060, 0.0170, 0.0086), 0.0018, 1)


def foot(p, side):
    """As botas lunares: sola alta com travessas, peito lilás, a fita de latão e o calcanhar branco."""
    with boots():
        F = bn.foot_frame(side, LEG)
        hv, hw = TOE_HINGE
        end = BOOT[-1][0]
        br.sole(p, F, hw + 0.002, end + 0.004, G, G + 0.024, "rust", 0.005)
        br.sole(p, F, hw + 0.002, end + 0.004, G + 0.024, SOLE_V + 0.004, "trim", 0.005)
        tread(p, F, hw + 0.006, end - 0.012, 8)
        bn.hull(p, "dark", F, [br.boot(d, w, -0.008) for w in (hw + 0.012, -0.034, 0.0, 0.034, 0.066) for d in (2, 40, 90, 140, 178)])
        br.boot_part(p, "shell", F, hw + 0.003, -0.0230, 0.0, 0.010, 0.0036, nv=7)
        br.boot_part(p, "trim", F, 0.0190, end - 0.0002, 0.0, 0.010, 0.0036, nv=10)
        hose(p, [(F @ br.boot(d, -0.0560, 0.0030).to_4d()).to_3d() for d in range(4, 178, 14)], 0.0062, "trim", 9)
        q = br.boot(90, -0.0560, 0.0080)
        mbox(p, "hazard", sub(F, *q), (0.0240, 0.0080, 0.0180), 0.0026, 2)
        mring(p, "trim", sub(F, 0, 0.0100, 0.0020), 0.0560, 0.0110, 38, 9)
        mtube(p, "dark", sub(F, 0, -0.0040, 0), 0.0460, 0.040, 30)


def toe(p, side):
    with boots():
        F = bn.foot_frame(side, LEG)
        hv, hw = TOE_HINGE
        tip = BOOT[0][0]
        br.sole(p, F, tip - 0.002, hw - 0.002, G, G + 0.024, "rust", 0.005)
        br.sole(p, F, tip - 0.002, hw - 0.002, G + 0.024, SOLE_V + 0.004, "trim", 0.005)
        tread(p, F, tip + 0.046, hw - 0.006, 4)
        skin(p, "trim", F, lambda s, t: br.boot(lerp(1, 179, s), lerp(tip + 0.0002, -0.1640, t), 0.0020), Vector((0, SOLE_V, -0.180)), 0.010, 0.0034, 24, 7)
        skin(p, "shell", F, lambda s, t: br.boot(lerp(1, 179, s), lerp(-0.1625, hw - 0.0030, t)), Vector((0, SOLE_V, -0.130)), 0.010, 0.0034, 22, 6)
        mtube(p, "metal", sub(F, 0, hv, hw, rot=(0, 0, 90)), 0.0070, 0.140, 14)


# ======================================================================================
# O modelo inteiro
# ======================================================================================
def build_body(model, face_role="face"):
    head(model.part("cabeca", "cabeca"), face_role)
    torso(model.part("peito", "peito"))
    back(model.part("costas", "peito"))
    waist(model.part("cintura", "bacia"))
    ring(model.part("anel", "bacia"))
    pelvis(model.part("bacia", "bacia"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model, side, sfx)
        scope(model, side, sfx)
        hand(model, side, sfx)
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)


def bones():
    out = [
        ("bacia", None, Vector((0, HIP.y, 0.010)), Vector((0, 0.930, 0.010))),
        ("peito", "bacia", Vector((0, 0.930, 0.010)), Vector((0, 1.330, 0.005))),
        ("pescoco", "peito", Vector((0, 1.330, 0.004)), Vector((0, 1.400, 0.002))),
        ("cabeca", "pescoco", Vector((0, 1.400, 0.002)), Vector((0, 1.600, 0.002))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = bn.foot_frame(side, LEG)
        hinge = at(fm, 0, *TOE_HINGE)
        out += [("braco" + sfx, "peito", sh, el), ("antebraco" + sfx, "braco" + sfx, el, wr),
                ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.14),
                ("coxa" + sfx, "bacia", hp, kn), ("canela" + sfx, "coxa" + sfx, kn, an),
                ("pe" + sfx, "canela" + sfx, an, hinge), ("dedos" + sfx, "pe" + sfx, hinge, at(fm, 0, G + 0.04, -0.205))]
    return out


ARM_LOOK = 1.05                 # o meio da imagem de `braco`
ARM_PIECES = ("antebraco", "pulso", "aba", "tubo", "cano", "tampa", "mira", "foco", "palma", "dedo", "polegar")
CLOSE_UPS = (
    ("cara", (0.0, 1.450, -0.02), (-0.36, 0.05, -0.93), 2.00), ("frente", (0.0, 1.450, -0.02), (0.0, 0.02, -1.0), 2.00),
    ("nuca", (0.0, 1.400, 0.10), (0.66, 0.16, 0.74), 2.60), ("perfil", (0.0, 1.150, 0.02), (1.0, 0.03, -0.06), 3.60), ("peito", (0.0, 1.080, 0.0), (-0.30, 0.10, -0.94), 2.30),
    ("ancas", (0.0, 0.800, 0.0), (-0.40, 0.02, -0.92), 2.20), ("costas", (0.0, 1.150, 0.10), (0.50, 0.18, 0.85), 3.00),
    ("maod", (0.350, 0.700, -0.02), (0.34, 0.05, -0.94), 1.40), ("maoe", (-0.350, 0.760, -0.02), (-0.72, 0.06, -0.69), 1.90), ("perna", (-0.132, 0.290, 0.0), (-0.64, 0.08, -0.76), 2.30),
)

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
