"""GANCHO novo: o pirata das rotas, com o esqueleto construído pelas regras do BIT novo.

    python3 tools/blender/gancho_novo.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)
    python3 tools/blender/gancho_novo.py ancora <pasta> [t...]        # a ultimate: a âncora a sair do bacamarte

O GANCHO é um rapaz desajeitado que sonha ser capitão de um barco. Já tem quase tudo: a casaca de capitão
(emprestada, grande demais, remendada, com um botão de cada nação e uma dragona a cair), as botas grandes, a
roda do leme às costas, a bandeira pintada por ele, e uma espada de pau. Só lhe falta o barco.

Baixinho (1,44 m até ao gorro) e barrigudo: por baixo da casaca aberta a barriga é um barrilinho de madeira, com
a torneira por umbigo, e a camisola às riscas não chega para a tapar. A cabeça continua junta ao tronco, sem
pescoço: o gorro de lona com o bico, um só olho na vigia de latão, a luneta ao lado e o tubo acústico por boca.
As ancas são só dele: dois cadernais de madeira com a roldana, a manilha e o cabo que vem do cabrestante.

O bacamarte: o punho fecha-se e recolhe, dois troços de cano de latão deslizam por cima dele e engolem-no, e o
canhão da manga, que vai na boca do cano, vira-se do avesso, chapa a chapa: o forro dourado fica por fora e faz
a boca larga do bacamarte; os ganchos que lhe serviam de enfeite ficam a sair dela, como um arpéu. As duas
bandas pretas ao longo do braço são os braços da âncora: na ultimate, a haste sai pela boca e eles abrem-se.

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
import robo_novo_cena as cena  # noqa: E402
from bigorna_novo import Through, mtube  # noqa: E402
from bit_novo import S, T, ball, bolt, dome, hose, limb, mirror  # noqa: E402
from broto_novo import Body, ease, lerp, on_body, oval, ring_tube, round_edge, shell, skin, solid, stem  # noqa: E402
from mech_kit import at, frame, lathe, mbox, mring, rod, sub  # noqa: E402

NAME = "GANCHO"
HEIGHT = 1.50
PALETTE = {
    "shell": "c2472e", "trim": "e6dac0", "dark": "2a2426", "metal": "c9a050", "rubber": "17151a", "screen": "0b0a0c",
    "glow": "ffcf5a", "team": "2f9fc4", "hazard": "d9935f", "label": "efe6d2", "rust": "7d4c2c",
}
FINISH = {"metal": (0.26, 0.95), "shell": (0.46, 0.0), "trim": (0.66, 0.0), "label": (0.75, 0.0), "rust": (0.62, 0.0), "dark": (0.55, 0.0)}

HIP = Vector((0.126, 0.580, 0.008))
KNEE = Vector((0.126, 0.338, -0.014))
ANKLE = Vector((0.127, 0.112, 0.022))
SHOULDER = Vector((0.272, 1.076, 0.002))
ELBOW = Vector((0.330, 0.872, 0.030))
WRIST = Vector((0.366, 0.641, -0.022))
TOE_OUT = 11.0
HAND = 1.06
ID = Matrix.Identity(4)
LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
# A cabeça e a bacia são desenhadas nas medidas do GANCHO capitão (1,76 m) e postas no sítio por estas matrizes.
TOP_Y = 1.1650
HEAD = T(0, TOP_Y, -0.006) @ Matrix.Scale(1.05, 4) @ T(0, -1.3960, 0.006)
BASE = T(0, -0.1920, 0)


def facing(q, n, up=(0, 1, 0)):
    """Referencial em `q` a olhar para `n` (Z), com o Y o mais a prumo possível."""
    n = Vector(n).normalized()
    y = Vector(up) - n * n.dot(Vector(up))
    return frame(q, y, n)


def surf(body, x, y, lift=0.0, back=False):
    """O ponto da frente (ou das costas) de um `Body` em (x, y), e a normal."""
    def q(xx, yy):
        cx, cz, a, bf, bb = body.row(yy)
        d = (bb if back else -bf) * max(0.0, 1 - (abs(xx - cx) / a) ** body.n) ** (1 / body.n)
        return Vector((xx, yy, cz + d))
    e = 1e-3
    n = (q(x + e, y) - q(x - e, y)).cross(q(x, y + e) - q(x, y - e)).normalized()
    n = n if (n.z > 0) == back else -n
    return q(x, y) + n * lift, n


def polar(F, a, r, v):
    """Um ponto à volta do braço: ângulo `a` (graus: 0 = fora, -90 = frente), raio e altura."""
    c = math.radians(a)
    return at(F, r * math.cos(c), v, r * math.sin(c))


# ======================================================================================
# Ancas (só dele): os cadernais, presos à arca do tesouro
# ======================================================================================
def egg(a, b, n=26):
    return [(a * math.cos(math.tau * k / n), b * math.sin(math.tau * k / n)) for k in range(n)]


def pelvis(p):
    chest(p)
    for s in (-1, 1):
        c = Vector((s * HIP.x, HIP.y - BASE.translation.y, HIP.z))
        up = c + Vector((0, 0.010, 0))
        for k in (-1, 1):                     # as duas faces de madeira do cadernal
            m = frame(up + X * (k * 0.0330), Y, X)
            bn.prism(p, "rust", m, egg(0.0440, 0.0620), 0.0130, 0.0036)
            ring_tube(p, "metal", [up + Vector((k * 0.0330, 0.0635 * math.sin(a), 0.0455 * math.cos(a))) for a in (math.tau * j / 28 for j in range(28))], 0.0048, 6)
        axle = frame(c, X)
        lathe(p, "metal", axle, [(0.0, -0.0200), (0.0400, -0.0200), (0.0400, -0.0150), (0.0320, 0.0), (0.0400, 0.0150), (0.0400, 0.0200), (0.0, 0.0200)], 30)
        rod(p, "metal", c - X * 0.0500, c + X * 0.0500, 0.0110, 16)
        for k in (-1, 1):
            mtube(p, "metal", frame(c + X * (k * 0.0445), X), 0.0190, 0.0060, 22, bevel=0.0015)
            bolt(p, c + X * (k * 0.0480), X * k, 0.0100, washer=False)
        # A alça de ferro por cima, a manilha e o braço que a prende à arca.
        eye = c + Vector((0, 0.0860, 0))
        mring(p, "metal", frame(eye, X), 0.0150, 0.0052, 20, 8)
        rod(p, "dark", eye - Vector((s * 0.050, -0.0060, 0)), eye + X * (s * 0.020), 0.0090, 14)
        ball(p, "metal", eye + X * (s * 0.0240), 0.0115, 12)
        # O cabo: vem do cabrestante, entra na roldana pela frente e dá-lhe a volta.
        run = [Vector((s * 0.052, 0.9180, -0.0660)), Vector((s * 0.090, 0.9060, -0.0560)), Vector((s * 0.120, 0.8620, -0.0420)), c + Vector((0, 0.040, -0.0330))]
        run += [c + Vector((0, 0.0365 * math.sin(a), -0.0365 * math.cos(a))) for a in (math.radians(d) for d in (0, -45, -90, -135, -180))]
        hose(p, run, 0.0066, "label", 8, 0.014)


def chest(p):
    """A arca do tesouro: preta, com as cintas e a fechadura acesa, o forro à vista e o cabo à volta."""
    c = Vector((0, 0.8330, 0.0060))
    mbox(p, "dark", T(*c), (0.152, 0.066, 0.146), 0.010, 3)
    mbox(p, "shell", T(0, 0.8690, 0.0060), (0.146, 0.012, 0.138), 0.003, 1)
    mbox(p, "dark", T(0, 0.8850, 0.0060), (0.164, 0.026, 0.154), 0.011, 3)
    for s in (-1, 1):
        mbox(p, "metal", T(s * 0.046, 0.8480, 0.0060), (0.020, 0.106, 0.160), 0.004, 2)
        for y in (0.812, 0.838, 0.884):
            bolt(p, (s * 0.046, y, -0.0740), (0, 0, -1), 0.0052, washer=False)
        for z in (-0.060, 0.072):
            mbox(p, "metal", T(s * 0.0690, 0.8100, z), (0.026, 0.026, 0.022), 0.005, 2)
    m = T(0, 0.8500, -0.0760)
    mbox(p, "metal", m, (0.042, 0.050, 0.0140), 0.005, 2)
    ball(p, "glow", (0, 0.8560, -0.0832), 0.0062, 14)
    mbox(p, "glow", T(0, 0.8450, -0.0836), (0.0052, 0.0180, 0.0026), 0.001, 1)
    # O cabo da equipa, à volta da tampa, com o nó do lado esquerdo dele.
    edge = [Vector((0.084 * math.copysign(abs(math.cos(a)) ** 0.42, math.cos(a)), 0.8990, 0.006 + 0.080 * math.copysign(abs(math.sin(a)) ** 0.42, math.sin(a)))) for a in (math.tau * k / 40 for k in range(40))]
    ring_tube(p, "team", edge, 0.0072, 8)
    knot = Vector((-0.062, 0.8920, -0.0820))
    ball(p, "team", knot, 0.0180, 16)
    for dx, low in ((-0.010, 0.7560), (0.010, 0.7780)):
        stem(p, "team", [knot, knot + Vector((dx * 0.8, -0.040, -0.0100)), Vector((knot.x + dx * 1.6, (low + 0.86) / 2 - 0.02, -0.0900)), Vector((knot.x + dx * 2.2, low, -0.0840))], 0.0082, 0.0094, 9)


def waist(p):
    """A cintura é o cabrestante: o tambor com as voltas de cabo entre dois pratos, e a roda de lingueta."""
    mtube(p, "dark", T(0, 0.9260, 0.0100), 0.0740, 0.070, 30)
    mtube(p, "metal", T(0, 0.9020, 0.0090), 0.0900, 0.010, 36, bevel=0.003)
    for k in range(18):
        a = math.tau * k / 18
        mbox(p, "metal", T(0.0900 * math.cos(a), 0.9020, 0.0090 + 0.0900 * math.sin(a)) @ Matrix.Rotation(-a, 4, "Y"), (0.014, 0.010, 0.012), 0.002, 1)
    for k in range(3):
        ring_tube(p, "label", [Vector((0.0800 * math.cos(a), 0.9160 + 0.0148 * k + 0.0074 * a / math.tau, 0.0100 + 0.0800 * math.sin(a))) for a in (math.tau * j / 32 for j in range(32))], 0.0084, 8)
    mtube(p, "metal", T(0, 0.9580, 0.0110), 0.1080, 0.012, 38, bevel=0.003)


# ======================================================================================
# Tronco: a barriga de barrilinho e a casaca emprestada
# ======================================================================================
KEG = Body([(0.7760, 0, 0.012, 0.128, 0.134, 0.112), (0.8200, 0, 0.004, 0.166, 0.188, 0.136), (0.8800, 0, -0.006, 0.190, 0.232, 0.150),
            (0.9400, 0, -0.010, 0.196, 0.240, 0.155), (1.0000, 0, -0.009, 0.190, 0.220, 0.153), (1.0600, 0, -0.007, 0.175, 0.186, 0.150),
            (1.1200, 0, -0.005, 0.163, 0.159, 0.150), (1.1660, 0, -0.006, 0.160, 0.156, 0.152)], 2.05)
COAT = Body([(0.6400, 0, 0.012, 0.218, 0.204, 0.186), (0.7200, 0, 0.004, 0.218, 0.218, 0.182), (0.8000, 0, -0.003, 0.218, 0.230, 0.178),
             (0.8800, 0, -0.008, 0.218, 0.242, 0.176), (0.9500, 0, -0.010, 0.214, 0.238, 0.174), (1.0200, 0, -0.008, 0.206, 0.216, 0.172),
             (1.0800, 0, -0.006, 0.193, 0.188, 0.167), (1.1300, 0, -0.005, 0.178, 0.168, 0.159), (1.1680, 0, -0.006, 0.167, 0.161, 0.155)], 2.1)


def open_deg(y):
    """Meia abertura da casaca, em graus a contar da frente: não fecha na barriga."""
    return br._hermite([0.640, 0.720, 0.800, 0.880, 0.960, 1.040, 1.100, 1.168], [64.0, 58.0, 53.0, 49.0, 44.0, 38.0, 33.0, 29.0], y)


def coat_at(s, deg, y, lift=0.0):
    return COAT.point(-90 + s * deg, y, lift)


def stitches(p, m, w, h):
    """Os pontos à volta de um remendo."""
    for u, v, turn in ((-w / 2, 0.25, 90), (-w / 2, -0.25, 90), (w / 2, 0.25, 90), (w / 2, -0.25, 90), (0.25, h / 2, 0), (-0.25, h / 2, 0), (0.25, -h / 2, 0), (-0.25, -h / 2, 0)):
        x, y = (u, v * h) if turn else (u * w, v)
        mbox(p, "dark", sub(m, x, y, 0.0024, rot=(0, 0, turn + 90)), (0.0032, 0.0120, 0.0034), 0.0008, 1)


def cloth_patch(p, role, q, n, w, h, turn):
    m = facing(q, n) @ Matrix.Rotation(math.radians(turn), 4, "Z")
    mbox(p, role, m, (w, h, 0.0060), 0.0018, 1)
    stitches(p, m, w, h)


def torso(p):
    belly(p)
    coat(p)
    collar(p)
    compass(p)
    sash(p)
    mtube(p, "dark", T(0, TOP_Y, -0.0060) @ Matrix.Diagonal((1, 1, 0.97, 1)), 0.1740, 0.018, 44, bevel=0.004)
    ring_tube(p, "metal", [KEG.point(d, 1.1580, 0.0140) for d in range(0, 360, 9)], 0.0066, 8)


def belly(p):
    """O barrilinho, com os arcos e a torneira, e a camisola às riscas que não chega para o tapar."""
    solid(p, "dark", ID, KEG, lift=-0.0080, nu=40, nv=12)
    for k in range(6):
        c = -90.0 + 25.0 * (k - 2.5)
        shell(p, "rust", ID, KEG, (c - 11.7, c + 11.7), (0.7840, 1.1000), 0.0, 0.0100, 0.0036, 6, 12)
    for y, h in ((0.8260, 0.018), (0.9180, 0.013), (1.0080, 0.016)):
        shell(p, "metal", ID, KEG, (-166, -14), (y - h / 2, y + h / 2), 0.0060, 0.0070, 0.0020, 30, 1)
        for d in (-144, -112, -68, -36):
            q, n = on_body(ID, KEG, d, y, 0.0060)
            mtube(p, "metal", frame(q, n), 0.0070, 0.0060, 10)
    q, n = surf(KEG, 0.0, 0.8740)
    n = Vector((0, -0.16, n.z)).normalized()
    mtube(p, "metal", frame(q + n * 0.0060, n), 0.0190, 0.0080, 22, bevel=0.002)
    rod(p, "metal", q, q + n * 0.0400, 0.0100, 16)
    tip = q + n * 0.0340
    rod(p, "metal", tip, tip - Y * 0.0260, 0.0084, 14)
    rod(p, "metal", tip, tip + Y * 0.0210, 0.0052, 12)
    rod(p, "metal", tip + Vector((-0.0190, 0.0220, 0)), tip + Vector((0.0190, 0.0220, 0)), 0.0056, 12)
    hem = lambda d: 1.0360 + 0.0070 * math.sin(math.radians(d * 5.0)) - 0.0100 * math.cos(math.radians(d + 96))
    shell(p, "label", ID, KEG, (-158, -22), (hem, 1.1620), 0.0080, 0.0080, 0.0030, 34, 7)
    for y in (1.0640, 1.1000, 1.1360):
        shell(p, "shell", ID, KEG, (-158, -22), (lambda d, y=y: y - 0.0070 + (hem(d) - 1.0360) * 0.5, lambda d, y=y: y + 0.0070 + (hem(d) - 1.0360) * 0.5), 0.0096, 0.0030, 0.0008, 34, 1)


def coat(p):
    """A casaca: larga demais, com as lapelas creme, um botão trocado, outro a cair e os remendos."""
    inside = Vector((0, 0.920, 0))
    for s in (-1, 1):
        def front_(u, v, s=s):
            y = lerp(0.6480 + 0.1000 * (1 - u) ** 3, 1.1640, v)
            return coat_at(s, lerp(open_deg(y), 92.0, u), y, 0.0030 * math.sin(u * 9.0 + 1.0) * (1 - v) ** 2)

        def rear(u, v, s=s):
            y = lerp(0.6440, 1.1640, v)
            return coat_at(s, lerp(93.6, 178.6, u), y, 0.0040 * math.sin(u * 11.0) * (1 - v) ** 2)
        skin(p, "shell", ID, front_, inside, 0.0080, 0.0030, 13, 20)
        skin(p, "shell", ID, rear, inside, 0.0080, 0.0030, 11, 16)
        hose(p, [front_(0.0, 1 - k / 16) for k in range(17)] + [front_(k / 10, 0.0) for k in range(1, 11)], 0.0040, "metal", 7)
        hose(p, [rear(k / 10, 0.0) for k in range(11)], 0.0040, "metal", 7)

        def lapel(u, v, s=s, lift=0.0):
            y = lerp(0.9000, 1.1440, v)
            wide = br._hermite([0.0, 0.25, 0.55, 0.82, 1.0], [3.0, 13.0, 21.0, 25.0, 20.0], v)
            return coat_at(s, open_deg(y) - 1.0 + wide * u, y, 0.0060 + 0.0070 * math.sin(math.pi * u) + lift)
        skin(p, "trim", ID, lapel, inside, 0.0050, 0.0018, 7, 12)
        hose(p, [lapel(1.0, k / 12) for k in range(13)], 0.0034, "metal", 7)
        hose(p, [lapel(0.0, k / 12) for k in range(13)], 0.0030, "metal", 7)
        for v in (0.42, 0.66, 0.88):
            q = lapel(0.66, v)
            mtube(p, "metal", frame(q, lapel(0.66, v, lift=0.01) - q), 0.0092, 0.0066, 18, bevel=0.002)
        # Os botões, do lado esquerdo dele, e as presilhas do outro. Um botão é azul, de outra casaca; outro está a cair.
        for k, y in enumerate((0.8820, 0.8180, 0.7560)):
            q, n = on_body(ID, COAT, -90 + s * (open_deg(y) + 7.0), y, 0.0030)
            if s < 0:
                role, rad = ("team", 0.0155) if k == 1 else ("metal", 0.0118)
                if k == 2:
                    hose(p, [q, q + n * 0.0040 - Y * 0.0140, q + n * 0.0050 - Y * 0.0290], 0.0016, "label", 5)
                    q, n = q - Y * 0.0340 + n * 0.0050, (n - Y * 0.5).normalized()
                mtube(p, role, frame(q, n), rad, 0.0076, 20, bevel=0.002)
                if k == 1:
                    for a in (45, 135, 225, 315):
                        ball(p, "dark", at(frame(q, n), 0.0050 * math.cos(math.radians(a)), 0.0036, 0.0050 * math.sin(math.radians(a))), 0.0021, 6)
            else:
                e = coat_at(s, open_deg(y) + 1.0, y, 0.0040)
                back_ = coat_at(s, open_deg(y) + 9.0, y, 0.0040)
                hose(p, [back_ + Y * 0.0060, e + Y * 0.0070, e + (e - back_).normalized() * 0.0100, e - Y * 0.0070, back_ - Y * 0.0060], 0.0030, "label", 7, 0.012)
    q, n = on_body(ID, COAT, -90 + 80, 0.7700, 0.0030)
    cloth_patch(p, "team", q, n, 0.0580, 0.0540, 11)
    q, n = on_body(ID, COAT, -90 - 86, 0.9300, 0.0030)
    cloth_patch(p, "trim", q, n, 0.0440, 0.0500, -14)


def collar(p):
    """A gola alta, grande demais: vermelha por fora, creme por dentro, com os bicos à frente."""
    def edge(d, v, out):
        up = max(0.0, math.sin(math.radians(d)))
        base = COAT.point(d, 1.1480)
        away = Vector((base.x, 0, base.z + 0.006)).normalized()
        top = 1.1780 + 0.1080 * up ** 1.3 + 0.016 * max(0.0, -math.sin(math.radians(d)))
        return Vector((base.x, lerp(1.1340, top, v), base.z)) + away * (0.0080 + out + (0.0180 + 0.0300 * up) * v ** 1.2)
    for a, b in ((-48.0, 89.2), (90.8, 228.0)):
        skin(p, "shell", ID, lambda u, v, a=a, b=b: edge(lerp(a, b, u), v, 0.0070), Vector((0, 1.17, 0)), 0.0050, 0.0018, 20, 5)
        skin(p, "trim", ID, lambda u, v, a=a, b=b: edge(lerp(a, b, u), v, 0.0016), Vector((0, 1.17, 0)), 0.0040, 0.0012, 20, 5)
        hose(p, [edge(lerp(a, b, k / 18), 1.0, 0.0036) for k in range(19)], 0.0046, "metal", 8)
        hose(p, [edge(a if a < 0 else b, k / 4, 0.0036) for k in range(5)], 0.0042, "metal", 7)


def compass(p):
    """A bússola acesa, ao pescoço por um cordel."""
    q, n = surf(KEG, 0.0, 0.9900)
    q += n * 0.0170
    m = frame(q, n)
    for s in (-1, 1):
        hose(p, [q + n * -0.0020 + Vector((s * 0.0120, 0.0440, 0)), KEG.point(-90 + s * 16, 1.0800, 0.0150), KEG.point(-90 + s * 30, 1.1500, 0.0170)], 0.0040, "dark", 8)
    mring(p, "metal", frame(q + Y * 0.0470, X), 0.0100, 0.0030, 16, 6)
    lathe(p, "metal", m, [(0.0, -0.0130), (0.0400, -0.0130), (0.0450, -0.0060), (0.0455, 0.0050), (0.0410, 0.0100), (0.0350, 0.0080), (0.0340, 0.0020)], 36)
    mtube(p, "rubber", sub(m, 0, 0.0010, 0), 0.0350, 0.004, 30)
    star = []
    for k in range(16):
        a = math.tau * k / 16
        r = (0.0310 if k % 4 == 0 else 0.0185) if k % 2 == 0 else 0.0062
        star.append((r * math.sin(a), r * math.cos(a)))
    bn.prism(p, "glow", facing(q + n * 0.0042, n), star, 0.0030, 0.0)
    ball(p, "metal", q + n * 0.0060, 0.0050, 12)


def sash(p):
    """A corda a fazer de cinto, com o nó, e a espada de pau."""
    for k, y in enumerate((0.7980, 0.8130)):
        hose(p, [KEG.point(d, y + 0.0020 * math.sin(d * 0.09 + k), 0.0080) for d in range(-162, -17, 12)], 0.0084, "label", 9)
    knot = KEG.point(-58, 0.8050, 0.0160)
    ball(p, "label", knot, 0.0185, 14)
    for dx, low in ((0.012, 0.7080), (0.030, 0.7340)):
        end = Vector((knot.x + dx, low, knot.z + 0.006))
        stem(p, "label", [knot, knot + Vector((dx * 0.6, -0.030, -0.008)), (knot + end) / 2 + Vector((dx * 0.5, -0.012, -0.010)), end], 0.0078, 0.0088, 9)
        ball(p, "label", end, 0.0105, 10)
    a = surf(KEG, -0.0640, 0.8700)[0] + Vector((0, 0, -0.0300))
    b = Vector((-0.1560, 0.5750, -0.2300))
    d = (b - a).normalized()
    m = frame(a, -d, (0, 0, -1))                # Y para o punho, Z para a frente
    long = (b - a).length
    blade = [(-0.0170, 0.0), (0.0170, 0.0), (0.0190, -long * 0.55), (0.0170, -long * 0.86), (0.0, -long), (-0.0170, -long * 0.86), (-0.0190, -long * 0.55)]
    bn.prism(p, "trim", m, blade, 0.0130, 0.0034)
    mbox(p, "trim", sub(m, 0, 0.0040, 0), (0.0900, 0.0170, 0.0180), 0.0050, 2)
    rod(p, "trim", at(m, 0, 0.0100, 0), at(m, 0, 0.0840, 0), 0.0100, 14)
    for k in range(6):
        mring(p, "rust", sub(m, 0, 0.0190 + 0.0096 * k, 0), 0.0106, 0.0044, 16, 6)
    ball(p, "trim", at(m, 0, 0.0880, 0), 0.0150, 14)


# ======================================================================================
# Costas: a verga com a capa rasgada, e a roda do leme
# ======================================================================================
YARD = Vector((0, 1.1060, 0.2240))
WHEEL = Vector((0, 0.9620, 0.2840))


def cape(x, v, lift=0.0):
    """A lona da capa: `x` de lado a lado, `v` da verga (0) à bainha (1); abre e ondula para baixo."""
    wide = 0.196 + 0.052 * v
    ripple = 0.0120 * v * math.sin(x * 7.4 + 1.2)
    return Vector((x * wide, 1.0880 - 0.760 * v, 0.2280 + 0.080 * v ** 1.2 - 0.034 * abs(x) ** 2.4 * (1 - 0.3 * v) + ripple + lift))


def back(p):
    rod(p, "rust", YARD - X * 0.2150, YARD + X * 0.2150, 0.0150, 18)
    for s in (-1, 1):
        mtube(p, "metal", frame(YARD + X * (s * 0.2160), X), 0.0185, 0.016, 20, bevel=0.003)
        ball(p, "metal", YARD + X * (s * 0.2300), 0.0135, 14)
        # Os braços da verga, presos à pipa.
        q, n = on_body(ID, COAT, 90 - s * 34, 1.1020, 0.0040)
        rod(p, "dark", q - n * 0.010, YARD + Vector((s * 0.105, 0, -0.006)), 0.0100, 14)
        mring(p, "metal", frame(YARD + X * (s * 0.105), X), 0.0180, 0.0042, 20, 7)
    edges = (-1.0, -0.62, -0.20, 0.24, 0.63, 1.0)
    for k, (a, b) in enumerate(zip(edges, edges[1:])):       # as tiras, cada uma com o seu rasgão
        low = (0.93, 1.00, 0.95, 1.02, 0.90)[k]
        a, b = a + 0.012, b - 0.012

        def torn(u, low=low, k=k):
            return low - 0.075 * abs(((u * (2 + k % 2) + 0.37 * k) % 1.0) - 0.5) * 2 * (1 if k % 2 else 0.8)
        skin(p, "trim", ID, lambda u, v, a=a, b=b, torn=torn: cape(lerp(a, b, u), lerp(0.010, torn(u), v)), (0, 0, 1), 0.0050, 0.0010, 12, 14)
        skin(p, "shell", ID, lambda u, v, a=a, b=b: cape(lerp(a, b, u), lerp(0.004, 0.090, v), 0.0040), (0, 0, 1), 0.0100, 0.0020, 5, 2)
        for u in (0.25, 0.75):
            q = cape(lerp(a, b, u), 0.048, 0.0046)
            bolt(p, q, (0, 0, 1), 0.0056, washer=False)
            top = cape(lerp(a, b, u), 0.0)
            mring(p, "dark", frame(Vector((top.x, YARD.y - 0.004, YARD.z)), X), 0.0205, 0.0034, 16, 6)
    # O gancho pintado na lona, a bandeira dele: a argola, a haste e a volta com a ponta.
    ink = lambda pts: [cape(x, v, 0.0040) for x, v in pts]
    painted(p, "shell", ink([(0.055 * math.sin(math.tau * k / 14), 0.545 - 0.030 * math.cos(math.tau * k / 14)) for k in range(15)]), 0.0085, 0.0085)
    painted(p, "shell", ink([(0.0, 0.575), (0.0, 0.640), (0.0, 0.710), (-0.055, 0.780), (-0.190, 0.805), (-0.310, 0.765), (-0.345, 0.690), (-0.330, 0.640)]), 0.0170, 0.0030)
    painted(p, "shell", ink([(-0.330, 0.640), (-0.300, 0.672), (-0.255, 0.690)]), 0.0090, 0.0020)
    # O suporte do leme.
    for s in (-1, 1):
        rod(p, "dark", Vector((s * 0.050, WHEEL.y + 0.060, 0.1560)), Vector((s * 0.012, WHEEL.y + 0.010, WHEEL.z - 0.0180)), 0.0100, 14)
    rod(p, "dark", Vector((0, WHEEL.y, 0.1560)), WHEEL - Z * 0.0100, 0.0150, 18)
    cloth_patch(p, "rust", cape(0.62, 0.52, 0.0040), Vector((0, 0.05, 1)), 0.0560, 0.0600, -9)
    lantern(p, YARD + Vector((-0.1960, -0.0300, 0)))


def painted(p, role, points, w0, w1):
    """Uma pincelada: fita lisa sobre a lona, com a largura a mudar."""
    ext = [2 * points[0] - points[1]] + points + [2 * points[-1] - points[-2]]
    path = [bn._catmull(ext[i - 1], ext[i], ext[i + 1], ext[i + 2], k / 5) for i in range(1, len(ext) - 2) for k in range(5)] + [points[-1]]
    bm = bmesh.new()
    rows = []
    for i, q in enumerate(path):
        t = (path[min(len(path) - 1, i + 1)] - path[max(0, i - 1)]).normalized()
        side = t.cross(Z).normalized()
        w = lerp(w0, w1, (i / (len(path) - 1)) ** 2)
        rows.append([bm.verts.new(q + side * w), bm.verts.new(q - side * w), bm.verts.new(q - side * w - Z * 0.004), bm.verts.new(q + side * w - Z * 0.004)])
    for a, b in zip(rows, rows[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    bm.faces.new(rows[0])
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


def helm(p):
    """A roda do leme: o aro de madeira, os oito raios com o punho de fora e o cubo de latão."""
    m = frame(WHEEL, Z)
    ring_tube(p, "rust", [at(m, 0.1080 * math.cos(a), 0, 0.1080 * math.sin(a)) for a in (math.tau * k / 40 for k in range(40))], 0.0140, 10)
    ring_tube(p, "metal", [at(m, 0.1080 * math.cos(a), 0.0110, 0.1080 * math.sin(a)) for a in (math.tau * k / 40 for k in range(40))], 0.0050, 6)
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        d = m.to_3x3() @ Vector((math.cos(a), 0, math.sin(a)))
        rod(p, "rust", WHEEL + d * 0.020, WHEEL + d * 0.110, 0.0076, 10)
        stem(p, "rust", [WHEEL + d * 0.114, WHEEL + d * 0.130, WHEEL + d * 0.148, WHEEL + d * 0.162], 0.0072, 0.0104, 9)
        ball(p, "metal", WHEEL + d * 0.166, 0.0098, 10)
    mtube(p, "metal", m, 0.0350, 0.028, 26, bevel=0.004)
    dome(p, "metal", sub(m, 0, 0.0130, 0), 0.0180, 0.0120, 20)


# ======================================================================================
# Cabeça: a cúpula de lona, junta à pipa, com o olho na vigia
# ======================================================================================
HOOD = Body([(1.3960, 0, -0.010, 0.170, 0.164, 0.160), (1.4300, 0, -0.012, 0.1745, 0.170, 0.166), (1.4800, 0, -0.012, 0.1700, 0.166, 0.165),
             (1.5300, 0, -0.010, 0.1550, 0.151, 0.156), (1.5750, 0, -0.006, 0.1310, 0.127, 0.136), (1.6150, 0, 0.000, 0.0970, 0.093, 0.104),
             (1.6430, 0, 0.004, 0.0550, 0.053, 0.060), (1.6540, 0, 0.006, 0.0180, 0.018, 0.020)], 2.05)
EYE = Vector((0.0600, 1.4960, -0.1900))
LOOK = Vector((0.14, 0.02, -1.0)).normalized()
FACE = 0.1220                       # o diâmetro do ecrã
FACE_Y = EYE.y


def screen(p, role="face"):
    m = facing(EYE, LOOK)
    rings, n = 6, 48
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    where, rows = {}, []
    for j in range(rings):
        r = 1 - j / rings
        row = []
        for k in range(n):
            a = math.tau * k / n
            x, y = r * math.cos(a), r * math.sin(a)
            v = bm.verts.new((x * FACE / 2, y * FACE / 2, 0.0110 * (1 - r * r)))
            where[v] = (x, y)
            row.append(v)
        rows.append(row)
    mid = bm.verts.new((0, 0, 0.0110))
    where[mid] = (0, 0)
    for a, b in zip(rows, rows[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    for k in range(n):
        bm.faces.new((rows[-1][k], rows[-1][(k + 1) % n], mid))
    for f in bm.faces:
        for loop in f.loops:
            x, y = where[loop.vert]
            loop[uv].uv = (0.5 + x / 2, 0.5 + y / 2)
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    if bm.faces[0].normal.z < 0:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    p.add(role, bm, m)


def preview_eye(p):
    """Só para os renders: o olho e a sobrancelha (no jogo é o shader)."""
    m = facing(EYE + LOOK * 0.0118, LOOK)
    for r, w in ((0.0225, 0.0036),):
        ring_tube(p, "glow", [at(m, r * math.cos(a), -0.0050 + r * math.sin(a), 0) for a in (math.tau * k / 40 for k in range(40))], w, 6)
    ball(p, "glow", at(m, 0.002, -0.0050, 0), 0.0098, 18)
    hose(p, [at(m, 0.0340 * math.cos(math.radians(d)), 0.0040 + 0.0300 * math.sin(math.radians(d)), -0.0020) for d in (38, 60, 82, 104, 126, 146)], 0.0034, "glow", 6)


def head(p, face_role="face"):
    solid(p, "dark", ID, HOOD, lift=-0.0100, nu=44, nv=16)
    # A lona: o lado esquerdo dele e as costas inteiros; à direita, o recorte da vigia com a pala por cima.
    brow = lambda d: 1.5760 + 0.012 * math.cos(math.radians((d + 60) * 2.0))
    shell(p, "trim", ID, HOOD, (-179.4, -106.0), (1.4080, 1.6520), 0.0, 0.012, 0.0044, 16, 14)
    shell(p, "trim", ID, HOOD, (-104.6, -18.0), (brow, 1.6520), 0.0060, 0.012, 0.0044, 18, 7)
    shell(p, "trim", ID, HOOD, (-16.6, 86.0), (1.4080, 1.6520), 0.0, 0.012, 0.0044, 20, 14)
    shell(p, "trim", ID, HOOD, (87.4, 179.4), (1.4080, 1.6520), 0.0, 0.012, 0.0044, 18, 14)
    hose(p, [HOOD.point(d, brow(d) + 0.0010, 0.0080) for d in (-106, -90, -74, -58, -42, -28, -17)], 0.0050, "trim", 8)
    for d, y0, y1 in ((-105.3, 1.4200, 1.5700), (-17.3, 1.4200, 1.5700)):      # a costura das bordas
        hose(p, [HOOD.point(d, lerp(y0, y1, k / 5), 0.0020) for k in range(6)], 0.0042, "metal", 6)
    for k in range(9):                       # os pontos da costura do meio
        q, n = on_body(ID, HOOD, 86.7, 1.4260 + 0.0225 * k, 0.0010)
        mbox(p, "dark", facing(q, n), (0.0200, 0.0044, 0.0040), 0.0010, 1)
    # A fita da equipa no alto e o bico da lona, com a ponta de latão.
    skin(p, "team", ID, lambda u, v: HOOD.point(lerp(-104, -86, u), lerp(1.5930, 1.6440, v), 0.0082), Vector((0, 1.55, 0)), 0.0050, 0.0014, 4, 5)
    horn = [Vector((-0.004, 1.6080, 0.030)), Vector((-0.010, 1.6560, 0.050)), Vector((-0.020, 1.6980, 0.084)), Vector((-0.034, 1.7220, 0.126))]
    stem(p, "trim", horn, 0.0540, 0.0080, 18, 0.008)
    ball(p, "metal", horn[-1] + Vector((-0.002, 0.003, 0.007)), 0.0120, 14)
    # A vigia do olho.
    m = frame(EYE, LOOK)
    lathe(p, "dark", m, [(0.0760, -0.0900), (0.0760, -0.0060), (0.0560, -0.0060)], 40)
    mtube(p, "rubber", sub(m, 0, -0.0030, 0), 0.0640, 0.005, 40)
    lathe(p, "metal", m, [(0.0600, -0.0120), (0.0800, -0.0180), (0.0840, -0.0080), (0.0820, 0.0060), (0.0740, 0.0130), (0.0640, 0.0120), (0.0600, 0.0040)], 44)
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        bolt(p, at(m, 0.0735 * math.cos(a), 0.0122, 0.0735 * math.sin(a)), LOOK, 0.0072, washer=False)
    screen(p, face_role)
    if face_role == "face":
        preview_eye(p)
    # A pala de latão por cima do olho e as três orelhas de aperto.
    visor = []
    for k in range(13):
        a = math.radians(lerp(24, 156, k / 12))
        visor.append((a, 0.0300 * math.sin(math.pi * k / 12) ** 0.6))
    z = facing(EYE, LOOK)
    skin(p, "metal", z, lambda u, v: Vector((0.0800 * math.cos(math.radians(lerp(24, 156, u))), 0.0800 * math.sin(math.radians(lerp(24, 156, u))) - 0.004 * v,
                                             0.0060 + 0.0340 * v * max(0.0, math.sin(math.pi * u)) ** 0.55)), (0, 1, 0), 0.0050, 0.0014, 18, 4)
    for d in (-30, 210, 270):
        a = math.radians(d)
        q = at(z, 0.0860 * math.cos(a), 0.0860 * math.sin(a), 0.0020)
        rod(p, "metal", q, q + LOOK * 0.0160, 0.0044, 10)
        mbox(p, "metal", facing(q + LOOK * 0.0150, LOOK) @ Matrix.Rotation(a, 4, "Z"), (0.0220, 0.0080, 0.0070), 0.002, 1)
    for s in (-1, 1):                        # os cubos dos lados
        h = frame(HOOD.point(0 if s > 0 else 180, 1.4500, -0.0060), X * s)
        mtube(p, "dark", h, 0.0350, 0.022, 28, bevel=0.003)
        mtube(p, "metal", sub(h, 0, 0.0100, 0), 0.0300, 0.012, 28, bevel=0.003)
        mring(p, "metal", sub(h, 0, 0.0170, 0), 0.0200, 0.0036, 24, 7)
        dome(p, "metal", sub(h, 0, 0.0160, 0), 0.0120, 0.0090, 16)
    spyglass(p)
    voicepipe(p)
    # As sardas (rebites) e o penso em cruz, de quem anda sempre a bater nas coisas.
    for d, y in ((-127, 1.5200), (-133, 1.5060), (-122, 1.5030)):
        q, n = on_body(ID, HOOD, d, y, 0.0006)
        mtube(p, "hazard", frame(q, n), 0.0062, 0.0050, 12, bevel=0.0015)
    q, n = on_body(ID, HOOD, -136, 1.5860, 0.0010)
    for turn in (-38, 46):
        m = facing(q, n) @ Matrix.Rotation(math.radians(turn), 4, "Z")
        skin(p, "hazard", m, lambda u, v: Vector((0.0098 * (2 * u - 1), 0.0340 * (2 * v - 1), 0.0040 - 0.0070 * (2 * v - 1) ** 2)), (0, 0, 1), 0.0040, 0.0014, 3, 8)


def spyglass(p):
    """A luneta de três troços, presa ao cubo direito."""
    a, b = Vector((0.2060, 1.5080, 0.0500)), Vector((0.2160, 1.5180, -0.1700))
    d = (b - a).normalized()
    hub = HOOD.point(0, 1.4500, 0.0060)
    hose(p, [hub, hub + Vector((0.0240, 0.0180, 0)), Vector((0.2090, 1.4880, -0.010))], 0.0080, "dark", 10)
    mtube(p, "dark", frame(Vector((0.2095, 1.5112, -0.012)), d), 0.0250, 0.020, 24, bevel=0.003)
    for t0, t1, r in ((0.0, 0.42, 0.0165), (0.36, 0.74, 0.0195), (0.70, 1.0, 0.0225)):
        rod(p, "metal", a.lerp(b, t0), a.lerp(b, t1), r, 22)
        mtube(p, "metal", frame(a.lerp(b, t1), d), r + 0.0028, 0.0090, 22, bevel=0.002)
    mtube(p, "metal", frame(a, d), 0.0205, 0.0140, 20, bevel=0.003)
    mtube(p, "glow", frame(b + d * 0.0050, d), 0.0190, 0.0030, 22)


def voicepipe(p):
    """O tubo acústico, como nos navios: sai do cubo esquerdo e acaba na boca, com a campânula."""
    hub = HOOD.point(180, 1.4500, 0.0100)
    mouth = Vector((-0.0900, 1.4380, -0.1960))
    d = Vector((-0.20, -0.05, -1.0)).normalized()
    hose(p, [hub, hub + Vector((-0.0160, -0.0100, -0.0140)), Vector((-0.1880, 1.4360, -0.0720)), Vector((-0.1500, 1.4320, -0.1440)), mouth - d * 0.0300, mouth - d * 0.0100], 0.0086, "metal", 12, 0.014)
    m = frame(mouth, d)
    lathe(p, "metal", m, [(0.0090, -0.0160), (0.0120, -0.0020), (0.0190, 0.0120), (0.0310, 0.0200), (0.0325, 0.0225), (0.0290, 0.0225), (0.0160, 0.0130), (0.0, 0.0060)], 30)
    lathe(p, "rubber", m, [(0.0170, 0.0142), (0.0, 0.0080)], 24)


# ======================================================================================
# Ombros: as dragonas
# ======================================================================================
def shoulder(p, side):
    M = ID if side > 0 else S
    c = M @ SHOULDER
    mtube(p, "dark", frame(M @ Vector((0.1900, SHOULDER.y, SHOULDER.z)), X), 0.0500, 0.030, 30, bevel=0.005)
    mring(p, "metal", frame(M @ Vector((0.1950, SHOULDER.y, SHOULDER.z)), X), 0.0520, 0.0050, 32, 7)
    rod(p, "dark", M @ Vector((0.190, SHOULDER.y, SHOULDER.z)), c, 0.0290, 22)
    mtube(p, "metal", frame(M @ Vector((0.2180, SHOULDER.y, SHOULDER.z)), X), 0.0390, 0.014, 26, bevel=0.003)
    # As dragonas: a esquerda está torta, com franjas a menos e uma a cair.
    crooked = side < 0
    m = M @ T(SHOULDER.x + (0.0100 if crooked else 0.0020), SHOULDER.y + (0.0400 if crooked else 0.0480), SHOULDER.z)
    m = m @ Matrix.Rotation(math.radians(-29 if crooked else -13), 4, "Z") @ Matrix.Rotation(math.radians(-9 if crooked else 0), 4, "X")
    lathe(p, "trim", m, [(0.0, -0.0060), (0.0800, -0.0160), (0.0960, -0.0260), (0.0990, -0.0200), (0.0920, 0.0020), (0.0840, 0.0100), (0.0, 0.0140)], 38)
    lathe(p, "shell", m, [(0.0840, 0.0100), (0.0800, 0.0260), (0.0620, 0.0430), (0.0340, 0.0530), (0.0, 0.0560)], 38)
    mring(p, "metal", sub(m, 0, 0.0100, 0), 0.0862, 0.0046, 38, 7)
    mtube(p, "team", sub(m, 0, 0.0560, 0), 0.0240, 0.0080, 24, bevel=0.002)
    ball(p, "metal", at(m, 0, 0.0620, 0), 0.0090, 12)
    for k in range(16):
        if crooked and k in (4, 5, 11):
            continue
        a = math.radians(lerp(-128, 128, k / 15))
        q = at(m, 0.0920 * math.cos(a), -0.0230, 0.0920 * math.sin(a))
        low = q + Vector((M.to_3x3() @ X * 0.004 * math.cos(a)))
        low.y -= 0.0680 if crooked and k == 6 else 0.0400
        rod(p, "metal", q, low, 0.0024 if crooked and k == 6 else 0.0040, 7)
        ball(p, "metal", low, 0.0066, 8)


# ======================================================================================
# Braços: as mangas da casaca
# ======================================================================================
SLEEVE = Body([(-0.168, 0, 0, 0.0520, 0.0530, 0.0540), (-0.130, 0, 0, 0.0590, 0.0610, 0.0620), (-0.080, 0, 0, 0.0580, 0.0610, 0.0610),
               (-0.036, 0, 0, 0.0500, 0.0520, 0.0520)], 2.1)
FORE = Body([(-0.1980, 0, 0, 0.0752, 0.0752, 0.0752), (-0.1500, 0, 0, 0.0760, 0.0760, 0.0760), (-0.1000, 0, 0, 0.0720, 0.0720, 0.0730),
             (-0.0560, 0, 0, 0.0620, 0.0620, 0.0630), (-0.0320, 0, 0, 0.0520, 0.0520, 0.0530)], 2.05)


def along(F, body, d, v, lift=0.0):
    return (F @ Vector((*body.point(d, v, lift), 1))).to_3d()


def upper_arm(p, side):
    F = limb(SHOULDER, ELBOW, side)
    ln = (SHOULDER - ELBOW).length
    R = F.to_3x3()
    ball(p, "dark", at(F, 0, 0, 0), 0.0420, 22)
    rod(p, "dark", at(F, 0, -0.010, 0), at(F, 0, -ln + 0.020, 0), 0.0270, 20)
    for a, b in ((-176, -4), (4, 176)):
        shell(p, "shell", F, SLEEVE, (a, b), (-0.1620, -0.0400), 0.0, 0.008, 0.0030, 16, 7)
    for v in (-0.0900, -0.1140, -0.1380):         # as pregas da manga comprida demais
        ring_tube(p, "shell", [along(F, SLEEVE, d, v + 0.0050 * math.sin(math.radians(d + 60 * side)), 0.0004) for d in range(0, 360, 14)], 0.0074, 7)
    if side < 0:            # a cotoveleira
        q, n = on_body(F, SLEEVE, 60, -0.1240, 0.0060)
        cloth_patch(p, "rust", q, n, 0.0440, 0.0480, 8)
    for v, r in ((-0.1640, 0.0050), (-0.0400, 0.0042)):
        ring_tube(p, "metal", [along(F, SLEEVE, d, v, 0.0004) for d in range(0, 360, 14)], r, 7)
    # O tendão de cabo, com a sua roldana, por fora do braço.
    q = at(F, 0.0620, -0.0500, -0.0160)
    m = frame(q, R @ X)
    lathe(p, "metal", m, [(0.0, -0.0070), (0.0170, -0.0070), (0.0130, 0.0), (0.0170, 0.0070), (0.0, 0.0070)], 22)
    bolt(p, q + R @ X * 0.0070, R @ X, 0.0070, washer=False)
    hose(p, [at(F, 0.020, -0.0080, -0.050), at(F, 0.0610, -0.0400, -0.0300), at(F, 0.0680, -0.0860, -0.0260), at(F, 0.0680, -0.1340, -0.0200), at(F, 0.0520, -ln + 0.022, -0.0160)], 0.0062, "label", 8)


def elbow(p, F):
    """O cotovelo é o eixo de uma carreta de canhão, com as chavetas."""
    R = F.to_3x3()
    mtube(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0370, 0.074, 28, bevel=0.005)
    for s in (-1, 1):
        f = frame(at(F, s * 0.0390, 0, 0), R @ (X * s))
        mtube(p, "metal", f, 0.0340, 0.0090, 28, bevel=0.0025)
        mring(p, "dark", sub(f, 0, 0.0050, 0), 0.0220, 0.0030, 24, 6)
        mtube(p, "metal", sub(f, 0, 0.0100, 0), 0.0130, 0.0140, 18, bevel=0.002)
        rod(p, "metal", at(f, 0.0170, 0.0130, 0), at(f, -0.0170, 0.0130, 0), 0.0034, 8)


# ---- a manga, o canhão da manga e o bacamarte ----
# No referencial do antebraço (u para fora, v para o cotovelo, w para trás; com a arma em frente, w fica para
# baixo). `arm_motion(t)` leva da mão (0) ao bacamarte (1).
LN = (ELBOW - WRIST).length
PORT_V = -0.1980                # a boca da manga
COLLAR_R, COLLAR_V = 0.0830, -0.2080
TUBE_OUT, GUN_OUT = 0.0780, 0.1540
PULL = 0.0660                   # quanto o punho recolhe
FLIP = 146.0                    # quanto roda cada chapa do canhão da manga
CUFF_LONG = 0.1000
CUFF = (-140, -90, -40, 40, 90, 140)     # o meio de cada chapa; os intervalos dos lados são para os braços da âncora
CLAWS = (-90, 40, 140)


def cuff_r(t):
    return 0.0850 + 0.0280 * t ** 0.9 - 0.0030 * math.sin(math.pi * t)


def cuff_plate(p, F, a, buttons=False, claw=False):
    """Uma chapa do canhão da manga, dobrada para trás: creme por fora, dourada por dentro."""
    spot = lambda u, t, lift=0.0: Vector((*[(cuff_r(t) + lift) * f(math.radians(a + 23.6 * (2 * u - 1))) for f in (math.cos,)], COLLAR_V + 0.0030 + CUFF_LONG * t,
                                          (cuff_r(t) + lift) * math.sin(math.radians(a + 23.6 * (2 * u - 1)))))
    axis = Vector((0, COLLAR_V + 0.05, 0))
    skin(p, "trim", F, lambda u, t: spot(u, t), axis, 0.0050, 0.0020, 8, 7)
    skin(p, "metal", F, lambda u, t: spot(u, t, -0.0082), tuple(-(spot(0.5, 0.5) - axis - Y * (spot(0.5, 0.5).y - axis.y)).normalized()), 0.0036, 0.0008, 8, 5)
    hose(p, [(F @ Vector((*spot(k / 8, 1.0, -0.0026), 1))).to_3d() for k in range(9)], 0.0046, "metal", 8)
    R = F.to_3x3()
    out = (R @ Vector((math.cos(math.radians(a)), 0, math.sin(math.radians(a))))).normalized()
    knuckle = polar(F, a, COLLAR_R + 0.0010, COLLAR_V)
    tang = R @ Vector((-math.sin(math.radians(a)), 0, math.cos(math.radians(a))))
    rod(p, "metal", knuckle - tang * 0.0160, knuckle + tang * 0.0160, 0.0050, 10)
    if buttons:
        for t in (0.24, 0.50, 0.76):
            q = (F @ Vector((*spot(0.5, t, 0.0010), 1))).to_3d()
            mtube(p, "metal", frame(q, out), 0.0092, 0.0060, 18, bevel=0.0018)
    if claw:        # o gancho, bordado a ouro na manga; do avesso, é a garra do arpéu
        pts = [polar(F, a, cuff_r(t) + lift, COLLAR_V + 0.0030 + CUFF_LONG * t) for t, lift in ((0.16, 0.0060), (0.45, 0.0100), (0.80, 0.0110), (1.10, 0.0100), (1.34, 0.0020), (1.40, -0.0160), (1.26, -0.0300))]
        stem(p, "metal", pts, 0.0088, 0.0018, 10, 0.010)
        mring(p, "metal", frame(pts[0], out), 0.0110, 0.0036, 18, 7)


def forearm(model, side, sfx):
    F = limb(ELBOW, WRIST, side)
    p = model.part("antebraco" + sfx, "antebraco" + sfx)
    R = F.to_3x3()
    elbow(p, F)
    solid(p, "dark", F, FORE, -0.1880, -0.0340, -0.0050, 32, 6)
    for a, b in ((-177, -3), (3, 177)):
        shell(p, "shell", F, FORE, (a, b), (PORT_V + 0.0040, -0.0360), 0.0, 0.0050, 0.0022, 20, 9)
    ring_tube(p, "metal", [along(F, FORE, d, -0.0380, 0.0002) for d in range(0, 360, 14)], 0.0050, 7)
    lathe(p, "metal", sub(F, 0, PORT_V, 0), [(0.0695, 0.0060), (0.0772, 0.0060), (0.0780, -0.0010), (0.0760, -0.0040), (0.0695, -0.0040)], 36)
    flintlock(p, F)
    if side < 0:            # a manga esquerda: o mesmo canhão, sempre dobrado
        mtube(p, "metal", sub(F, 0, COLLAR_V, 0), COLLAR_R, 0.012, 36, bevel=0.003)
        for a in CUFF:
            cuff_plate(p, F, a, a == -40, a == -90)
        for s in (-1, 1):
            mbox(p, "trim", sub(F, s * 0.0880, COLLAR_V + 0.046, 0), (0.0060, 0.084, 0.052), 0.0024, 1)
        return
    # O molinete da amarra, por baixo do cotovelo.
    c = at(F, 0, -0.0620, 0.0820)
    ax = frame(c, R @ X)
    mtube(p, "dark", ax, 0.0150, 0.052, 20)
    for s in (-1, 1):
        mtube(p, "metal", frame(c + R @ X * (s * 0.0240), R @ X), 0.0240, 0.0060, 24, bevel=0.0016)
    for k in range(5):
        mring(p, "rubber", frame(c + R @ X * (-0.0160 + 0.0080 * k), R @ X), 0.0165, 0.0038, 18, 6)


def flintlock(p, F):
    """A fecharia de pederneira, em cima da manga: a chapa, a caçoleta e o fuzil."""
    R = F.to_3x3()
    m = sub(F, 0, -0.1080, -0.0745)
    mbox(p, "metal", m, (0.0240, 0.0860, 0.0100), 0.0040, 2)
    mbox(p, "metal", sub(m, 0, -0.0280, -0.0060), (0.0180, 0.0180, 0.0080), 0.002, 1)
    mbox(p, "dark", sub(m, 0, -0.0170, -0.0140, rot=(-16, 0, 0)), (0.0150, 0.0060, 0.0240), 0.0014, 1)


def cock(p, F):
    """O cão, com a pederneira nos dentes, a apontar para a caçoleta."""
    q = at(F, 0, -0.0820, -0.0800)
    m = frame(q, F.to_3x3() @ X)
    mtube(p, "metal", m, 0.0100, 0.0200, 18, bevel=0.002)
    stem(p, "metal", [q, at(F, 0, -0.0800, -0.0940), at(F, 0, -0.0900, -0.1060), at(F, 0, -0.1040, -0.1060)], 0.0072, 0.0050, 10)
    stem(p, "metal", [at(F, 0, -0.0800, -0.0960), at(F, 0, -0.0700, -0.1050), at(F, 0, -0.0640, -0.1010)], 0.0044, 0.0030, 8)
    mbox(p, "label", sub(F, 0, -0.1100, -0.1050), (0.0110, 0.0120, 0.0070), 0.0016, 1)


def gun_parts(model, side, sfx):
    """As peças que se mexem: os dois troços do cano, o canhão da manga, o cão e os braços da âncora."""
    if side < 0:
        return
    F = limb(ELBOW, WRIST, side)
    R = F.to_3x3()
    bone = "antebraco" + sfx
    p = model.part("tubo" + sfx, bone)
    lathe(p, "metal", F, [(0.0645, -0.0860), (0.0670, -0.0860), (0.0670, -0.1200), (0.0685, -0.1220), (0.0685, -0.1300), (0.0670, -0.1320), (0.0670, -0.1780), (0.0688, -0.1800),
                          (0.0688, -0.1920), (0.0645, -0.1920)], 36)
    p = model.part("cano" + sfx, bone)
    lathe(p, "metal", F, [(0.0570, -0.0920), (0.0615, -0.0920), (0.0615, -0.1240), (0.0636, -0.1260), (0.0636, -0.1340), (0.0615, -0.1360), (0.0615, -0.1960), (0.0790, -0.2010),
                          (COLLAR_R, -0.2040), (COLLAR_R + 0.0015, COLLAR_V), (COLLAR_R, -0.2130), (0.0760, -0.2150), (0.0570, -0.2130)], 40)
    lathe(p, "glow", F, [(0.0270, -0.2030), (0.0572, -0.2030), (0.0572, -0.2060), (0.0270, -0.2060)], 36)
    for s in (-1, 1):       # as orelhas dos braços da âncora
        mbox(p, "metal", sub(F, s * 0.0890, COLLAR_V, 0), (0.0160, 0.0150, 0.0320), 0.0030, 1)
    for k, a in enumerate(CUFF):
        cuff_plate(model.part(f"punho{k}{sfx}", bone), F, a, a == -40, a in CLAWS)
    cock(model.part("cao" + sfx, bone), F)
    for letter, s in (("A", 1), ("B", -1)):
        anchor_arm(model.part(f"banda{letter}{sfx}", bone), F, s)
        anchor_fluke(model.part(f"pata{letter}{sfx}", bone), F, s)


ARM_HINGE = 0.0940
CROWN_V = -0.1700               # onde a coroa está recolhida, dentro do cano
ARM_A, ARM_B = Vector((ARM_HINGE, -0.2100, 0)), Vector((0.0900, -0.0480, 0))      # o braço, da charneira ao cotovelo
STOCK_V = CROWN_V + 0.1500


def side_u(q, s):
    return Vector((s * q.x, q.y, q.z))


def anchor_arm(p, F, s):
    """Um braço da âncora, deitado ao longo da manga: a caixa de ferro de onde a pata se estica."""
    R = F.to_3x3()
    a, b = side_u(ARM_A, s), side_u(ARM_B, s)
    m = frame((F @ ((a + b) / 2).to_4d()).to_3d(), R @ (b - a), R @ Z)
    mbox(p, "dark", m, (0.0260, (b - a).length, 0.0440), 0.0080, 2)
    for k in (-1, 1):
        mbox(p, "metal", sub(m, k * 0.0128, 0.0040, 0), (0.0040, (b - a).length * 0.74, 0.0130), 0.0012, 1)
    mbox(p, "metal", sub(m, 0, (b - a).length / 2 - 0.0040, 0), (0.0302, 0.0130, 0.0480), 0.0034, 1)
    rod(p, "metal", at(F, s * ARM_HINGE, COLLAR_V, -0.0230), at(F, s * ARM_HINGE, COLLAR_V, 0.0230), 0.0092, 16)


def anchor_fluke(p, F, s):
    """A pata da âncora, grande e em ponta, na corrediça de latão que sai do braço."""
    R = F.to_3x3()
    a, b = side_u(ARM_A, s), side_u(ARM_B, s)
    d = (b - a).normalized()
    rail = frame((F @ (a + d * 0.0820).to_4d()).to_3d(), R @ d, R @ Z)
    mbox(p, "metal", rail, (0.0170, 0.1500, 0.0310), 0.0040, 1)
    m = frame((F @ (b + d * 0.0220).to_4d()).to_3d(), R @ d, R @ (X * s))
    spade = [(0.0, 0.0920), (0.0280, 0.0580), (0.0540, 0.0240), (0.0740, -0.0180), (0.0660, -0.0460), (0.0320, -0.0320), (0.0260, -0.0660),
             (-0.0260, -0.0660), (-0.0320, -0.0320), (-0.0660, -0.0460), (-0.0740, -0.0180), (-0.0540, 0.0240), (-0.0280, 0.0580)]
    bn.prism(p, "dark", m, spade, 0.0190, 0.0040)
    for k in (-1, 1):
        bn.prism(p, "metal", sub(m, 0, 0.0040, k * 0.0098), [(u * 0.62, v * 0.66) for u, v in spade], 0.0040, 0.0008)


def anchor_crown(p, F):
    """A coroa, com o esporão, e o primeiro troço da haste; em repouso estão dentro do cano (não se veem)."""
    c = sub(F, 0, CROWN_V, 0)
    R = F.to_3x3()
    lathe(p, "dark", c, [(0.0, 0.0360), (0.0360, 0.0320), (0.0520, 0.0100), (0.0510, -0.0120), (0.0360, -0.0360), (0.0190, -0.0640), (0.0, -0.1000)], 28)
    mtube(p, "metal", sub(c, 0, 0.0290, 0), 0.0430, 0.0120, 28, bevel=0.003)
    for s in (-1, 1):
        mbox(p, "metal", sub(c, s * 0.0480, 0, 0), (0.0200, 0.0340, 0.0500), 0.0050, 2)
    rod(p, "dark", at(c, 0, 0.020, 0), at(c, 0, 0.2000, 0), 0.0290, 22)
    for v in (0.0900, 0.1900):
        mtube(p, "metal", sub(c, 0, v, 0), 0.0335, 0.0140, 24, bevel=0.003)


def anchor_shank(p, F):
    """O segundo troço da haste, de latão, com o arganéu onde prende a amarra."""
    c = sub(F, 0, CROWN_V, 0)
    rod(p, "metal", at(c, 0, 0.0300, 0), at(c, 0, 0.1980, 0), 0.0225, 20)
    mtube(p, "dark", sub(c, 0, 0.1500, 0), 0.0285, 0.0300, 22, bevel=0.003)
    ball(p, "metal", at(c, 0, 0.2000, 0), 0.0260, 16)
    mring(p, "metal", frame(at(c, 0, 0.2360, 0), F.to_3x3() @ X), 0.0320, 0.0082, 24, 8)


def anchor_stock(p, F):
    """O cepo: a barra atravessada, que roda para o seu lugar."""
    c = sub(F, 0, STOCK_V, 0)
    rod(p, "dark", at(c, 0, -0.1200, 0), at(c, 0, 0.1200, 0), 0.0130, 16)
    for k in (-1, 1):
        ball(p, "metal", at(c, 0, k * 0.1260, 0), 0.0195, 14)
        mtube(p, "metal", sub(c, 0, k * 0.0600, 0), 0.0160, 0.0120, 18, bevel=0.002)


# ---- as mãos: luvas de abordagem ----
PRONATION = 26.0
POSES = dict(br.HAND)
LOOSE = ((-0.0040, -0.0420, -0.0370), (-0.0100, -0.0640, -0.0570), (-0.0180, -0.0880, -0.0660), (-0.0250, -0.1100, -0.0680))


def hand_frame(side, pronation=PRONATION):
    return limb(WRIST, WRIST - (ELBOW - WRIST), side) @ Matrix.Rotation(math.radians(pronation), 4, "Y") @ Matrix.Scale(HAND, 4)


def mix_pose(a, b, t):
    (fa, ta, ka), (fb, tb, kb) = POSES[a], POSES[b]
    return tuple(lerp(x, y, t) for x, y in zip(fa, fb)), tuple(lerp(x, y, t) for x, y in zip(ta, tb)), lerp(ka, kb, t)


def hand_shape(H, pose):
    """A mão numa pose, com o polegar solto à frente do indicador; no punho dobra-se por cima dos dedos."""
    out, fist = br.hand_matrices(H, pose), br.hand_matrices(ID, POSES["punho"])
    pts, nail = [Vector(q) for q in LOOSE], Vector((0.35, 0, -1))
    for k, (a, b) in enumerate(zip(pts, pts[1:])):
        y = (a - b).normalized()
        loose, tight = frame(a, y, nail.cross(y)), fist[f"polegar{k}"]
        m = loose.to_quaternion().slerp(tight.to_quaternion(), pose[2]).to_matrix().to_4x4()
        m.translation = loose.translation.lerp(tight.translation, pose[2])
        out[f"polegar{k}"] = H @ m
    return out


def phalanx(p, m, length, width, height, last):
    mtube(p, "metal", sub(m, rot=(90, 0, 0)), height * 0.42, width * 1.05, 14)
    c = sub(m, 0, -length / 2, 0)
    mbox(p, "dark", c, (height, length * 0.96, width), 0.0070 if last else 0.0056, 3)
    if not last:
        mbox(p, "metal", sub(c, height * 0.36, 0.0004, 0), (height * 0.42, length * 0.66, width * 0.80), 0.0038, 2)


def hand(model, side, sfx, pose="solta"):
    bone = "mao" + sfx
    rest = hand_shape(hand_frame(side), POSES[pose])
    H = rest["palma"]
    p = model.part("palma" + sfx, bone)
    mtube(p, "dark", sub(H, 0, 0.0060, 0), 0.0240, 0.050, 22, bevel=0.003)
    mtube(p, "metal", sub(H, 0, -0.0130, 0), 0.0280, 0.009, 24, bevel=0.002)
    palm = sub(H, 0, -0.056, 0)
    mbox(p, "dark", palm, (0.038, 0.076, 0.088), 0.013, 3)
    back_ = sub(palm, 0.0170, 0.0030, 0)
    mbox(p, "metal", back_, (0.0130, 0.0480, 0.0600), 0.0052, 3)
    bn.prism(p, "dark", sub(back_, 0.0066, 0, 0, rot=(0, 90, 0)), [(0.0150 * math.sin(math.tau * k / 8) * (1 if k % 2 == 0 else 0.42), 0.0150 * math.cos(math.tau * k / 8) * (1 if k % 2 == 0 else 0.42)) for k in range(8)], 0.0020, 0.0)
    mbox(p, "dark", sub(palm, 0.0150, -0.0370, 0), (0.0220, 0.0150, 0.0860), 0.0060, 3)
    for i, lengths in enumerate(br.DIGITS):
        for k, length in enumerate(lengths):
            phalanx(model.part(f"dedo{i}{k}{sfx}", bone), rest[f"dedo{i}{k}"], length, 0.0196, 0.0190, k == 2)
    p = model.part("polegar0" + sfx, bone)
    base = rest["polegar0"]
    mbox(p, "dark", sub(base, 0, -0.015, 0), (0.0200, 0.036, 0.0225), 0.0078, 3)
    for k, length in enumerate(br.THUMB):
        phalanx(model.part(f"polegar{k + 1}{sfx}", bone), rest[f"polegar{k + 1}"], length, 0.0210, 0.0200, k == 1)


def lantern(p, top):
    """A lanterna de bordo, pendurada na verga (`top`: o centro da argola)."""
    m = facing(top, (0.2, 0, 1))
    ring_tube(p, "metal", [at(m, 0.0240 * math.cos(a), 0.0240 * math.sin(a), 0) for a in (math.tau * k / 22 for k in range(22))], 0.0042, 7)
    c = T(top.x, top.y - 0.0240, top.z)
    ball(p, "metal", at(c, 0, 0.0010, 0), 0.0080, 10)
    lathe(p, "metal", c, [(0.0, 0.0), (0.0140, -0.0060), (0.0180, -0.0180), (0.0400, -0.0340), (0.0430, -0.0400), (0.0400, -0.0440), (0.0, -0.0440)], 26)
    mtube(p, "glow", sub(c, 0, -0.0790, 0), 0.0270, 0.0680, 24, bevel=0.004)
    for k in range(6):
        a = math.tau * k / 6
        rod(p, "metal", at(c, 0.0350 * math.cos(a), -0.0420, 0.0350 * math.sin(a)), at(c, 0.0350 * math.cos(a), -0.1160, 0.0350 * math.sin(a)), 0.0036, 8)
    mring(p, "metal", sub(c, 0, -0.0790, 0), 0.0360, 0.0030, 26, 6)
    lathe(p, "metal", c, [(0.0, -0.1130), (0.0400, -0.1130), (0.0430, -0.1180), (0.0400, -0.1260), (0.0260, -0.1340), (0.0, -0.1360)], 26)


def about(q, turn):
    return T(*q) @ turn @ T(*-Vector(q))


def arm_motion(t, side=1, pose="solta", fire=0.0):
    """A transformação do braço direito: {peça: deslocação}, em coordenadas do corpo em repouso."""
    F = limb(ELBOW, WRIST, side)
    Fi = F.inverted()
    fist, pull = ease(t, 0.00, 0.13), ease(t, 0.12, 0.30)
    gun = T(0, -GUN_OUT * ease(t, 0.24, 0.62) + 0.020 * fire, 0)
    out = {"tubo": F @ T(0, -TUBE_OUT * ease(t, 0.24, 0.50), 0) @ Fi, "cano": F @ gun @ Fi, **{name: F @ gun @ Fi for name in ("bandaA", "bandaB", "pataA", "pataB")}}
    for k, a in enumerate(CUFF):
        turn = FLIP * ease(t, *cuff_times(k))
        c = math.radians(a)
        hinge, axis = Vector((COLLAR_R * math.cos(c), COLLAR_V, COLLAR_R * math.sin(c))), Vector((-math.sin(c), 0, math.cos(c)))
        out[f"punho{k}"] = F @ gun @ about(hinge, Matrix.Rotation(math.radians(-turn), 4, axis)) @ Fi
    out["cao"] = F @ about((0, -0.0820, -0.0800), Matrix.Rotation(math.radians(-52.0 * ease(t, 0.86, 0.96) + 52.0 * fire), 4, "X")) @ Fi
    turn = PRONATION + (90.0 - PRONATION) * fist
    H = F @ T(0.0100 * fist, -LN + PULL * pull, 0) @ Matrix.Rotation(math.radians(turn), 4, "Y") @ Matrix.Scale(HAND, 4)
    now, rest = hand_shape(H, mix_pose(pose, "punho", fist)), hand_rest(side)
    for name in rest:
        out[name] = now[name] @ rest[name].inverted()
    return out


def cuff_times(k):
    """As chapas viram-se em onda, de cima para baixo pelos dois lados."""
    a = 0.56 + {1: 0.0, 0: 0.05, 2: 0.05, 3: 0.11, 5: 0.11, 4: 0.16}[k]
    return a, a + 0.22


def hand_rest(side, pose="solta"):
    return hand_shape(hand_frame(side), POSES[pose])


ANCHOR_OUT = 0.6400             # quanto a coroa sai da boca
ANCHOR_GROW = 1.50              # e quanto a âncora cresce ao sair
ANCHOR_OPEN = 62.0              # quanto os braços se abrem
FLUKE_BEND = 32.0               # e quanto as patas se dobram para trás, na ponta
RUN_AT, GROW_AT, SHANK_AT, STOCK_AT = (0.12, 0.66), (0.16, 0.66), (0.50, 0.80), (0.76, 0.98)
ARMS_AT, FLUKE_AT = (0.03, 0.15, 0.46, 0.92), (0.70, 0.98)
ARM_LONG, SHANK_LONG = 0.1100, 0.1650     # quanto se esticam os braços e a haste


def anchor_parts(t):
    """Cada peça da âncora em relação à coroa (no referencial do antebraço, sem a corrida nem o crescimento)."""
    shank = T(0, SHANK_LONG * ease(t, *SHANK_AT), 0)
    out = {"coroa": ID, "haste": shank, "cepo": shank @ about((0, STOCK_V, 0), Matrix.Rotation(math.radians(90 * ease(t, *STOCK_AT)), 4, "X"))}
    for letter, s in (("A", 1), ("B", -1)):
        away, turn, long = ease(t, *ARMS_AT[:2]), ease(t, *ARMS_AT[2:]), ease(t, *FLUKE_AT)
        a, b = side_u(ARM_A, s), side_u(ARM_B, s)
        slide = T(s * (0.0300 * (away - turn) - (ARM_HINGE - 0.0540) * turn), (CROWN_V - COLLAR_V) * turn, 0)
        out[f"banda{letter}"] = slide @ about((s * ARM_HINGE, COLLAR_V, 0), Matrix.Rotation(math.radians(-s * ANCHOR_OPEN * turn), 4, "Z"))
        out[f"pata{letter}"] = (out[f"banda{letter}"] @ about(b, Matrix.Rotation(math.radians(s * FLUKE_BEND * long), 4, "Z"))
                                @ T(*((b - a).normalized() * ARM_LONG * long)))
    return out


def anchor_motion(t, side=1):
    """A ultimate, com o bacamarte pronto: a coroa sai pela boca, os braços abrem-se dela, as patas e a haste
    esticam-se e o cepo atravessa-se."""
    F = limb(ELBOW, WRIST, side)
    Fi = F.inverted()
    grow = about((0, CROWN_V, 0), Matrix.Scale(lerp(1.0, ANCHOR_GROW, ease(t, *GROW_AT)), 4))
    run = T(0, -GUN_OUT, 0) @ T(0, -ANCHOR_OUT * ease(t, *RUN_AT), 0)
    out = {name: F @ run @ grow @ m @ Fi for name, m in anchor_parts(t).items()}
    return out


# ======================================================================================
# Pernas: calções de pirata e botas altas
# ======================================================================================
THIGH = Body([(-0.196, 0, 0, 0.0560, 0.0580, 0.0580), (-0.176, 0, 0, 0.0680, 0.0710, 0.0700), (-0.132, 0.001, -0.002, 0.0760, 0.0810, 0.0780),
              (-0.092, 0.001, -0.002, 0.0740, 0.0790, 0.0760), (-0.066, 0, 0, 0.0620, 0.0660, 0.0640), (-0.054, 0, 0, 0.0470, 0.0500, 0.0490)], 2.2)
SHIN = Body([(-0.190, 0, 0, 0.0520, 0.0530, 0.0550), (-0.160, 0, 0, 0.0560, 0.0570, 0.0610), (-0.120, 0, 0, 0.0640, 0.0640, 0.0710),
             (-0.086, 0, 0, 0.0680, 0.0680, 0.0730), (-0.066, 0, 0, 0.0700, 0.0710, 0.0730)], 2.1)
TOP = Body([(-0.082, 0, 0, 0.0730, 0.0740, 0.0770), (-0.054, 0, 0, 0.0820, 0.0840, 0.0850), (-0.018, 0, 0, 0.0960, 0.1000, 0.0970), (0.016, 0, 0, 0.1040, 0.1090, 0.1030)], 2.1)


def thigh(p, side):
    """A coxa: a manilha no eixo da roldana, os calções às riscas presos por uma liga e o molinete de fora."""
    F = limb(HIP, KNEE, side)
    ln = (HIP - KNEE).length
    R = F.to_3x3()
    for s in (-1, 1):
        mbox(p, "metal", sub(F, s * 0.0215, -0.0260, 0), (0.0070, 0.0740, 0.0300), 0.003, 2)
        mtube(p, "metal", frame(at(F, s * 0.0215, 0, 0), R @ X), 0.0210, 0.0075, 22, bevel=0.0015)
    mtube(p, "metal", sub(F, 0, -0.0560, 0), 0.0490, 0.012, 28, bevel=0.003)
    rod(p, "dark", at(F, 0, -0.050, 0), at(F, 0, -ln + 0.030, 0), 0.0320, 22)
    for a, b in ((-176, -4), (4, 176)):
        shell(p, "trim", F, THIGH, (a, b), (-0.1860, -0.0620), 0.0, 0.009, 0.0036, 20, 8)
    for d in (-150, -120, -90, -60, -30, 30, 60, 90, 120, 150):
        skin(p, "shell", F, lambda u, v, d=d: THIGH.point(lerp(d - 4.6, d + 4.6, u), lerp(-0.1830, -0.0670, v), 0.0012), Vector((0, -0.12, 0)), 0.0036, 0.0010, 2, 8)
    ring_tube(p, "metal", [along(F, THIGH, d, -0.1930, 0.0040) for d in range(0, 360, 14)], 0.0060, 8)
    ring_tube(p, "team", [along(F, THIGH, d, -0.1810, 0.0040) for d in range(0, 360, 14)], 0.0052, 7)
    # O molinete de fora, com a manivela, e o cabo que vem do cadernal.
    if side < 0:            # um remendo no joelho
        q, n = on_body(F, THIGH, -112, -0.1360, 0.0040)
        cloth_patch(p, "team", q, n, 0.0420, 0.0440, -10)
    q, n = on_body(F, THIGH, 0, -0.1300, 0.0020)
    m = frame(q, n)
    mbox(p, "dark", m, (0.030, 0.014, 0.044), 0.003, 2)
    mtube(p, "label", sub(m, 0, 0.0140, 0), 0.0150, 0.016, 20)
    for y in (0.0060, 0.0220):
        mtube(p, "metal", sub(m, 0, y, 0), 0.0200, 0.0040, 22)
    rod(p, "metal", at(m, 0, 0.0260, 0), at(m, 0.0240, 0.0260, 0.0080), 0.0040, 8)
    rod(p, "dark", at(m, 0.0240, 0.0260, 0.0080), at(m, 0.0240, 0.0400, 0.0080), 0.0050, 10)
    hose(p, [at(F, 0.0, -0.036, 0.0330), at(F, 0.0400, -0.0640, 0.0420), at(F, 0.0720, -0.0920, 0.0260), at(m, 0.0060, 0.0140, -0.0150)], 0.0058, "label", 8)


def shin(p, side):
    """A bota alta: o canhão largo debruado, a joelheira em concha, as correias de fivela e a atadura atrás."""
    F = limb(KNEE, ANKLE, side)
    ln = (KNEE - ANKLE).length
    R = F.to_3x3()
    mtube(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0380, 0.086, 28, bevel=0.005)
    for s in (-1, 1):
        f = frame(at(F, s * 0.0450, 0, 0), R @ (X * s))
        mtube(p, "metal", f, 0.0290, 0.0080, 26, bevel=0.002)
        mtube(p, "dark", sub(f, 0, 0.0050, 0), 0.0140, 0.0060, 20, bevel=0.0015)

    def scallop(x, y):          # a concha da vieira: abre em leque para cima
        a = x * 1.12
        rib = 0.0036 * math.cos(9.0 * x * math.pi / 2)
        r = (0.5 + 0.5 * y)
        return Vector((0.0560 * r ** 0.8 * math.sin(a), -0.0260 + 0.0720 * r * math.cos(a * 0.72), -0.0340 - 0.0300 * math.cos(a) * math.sin(math.pi * (0.16 + 0.66 * r)) - rib * r))
    skin(p, "metal", F, lambda u, v: scallop(2 * u - 1, 2 * v - 1), (0, 0, -1), 0.0070, 0.0022, 22, 8)
    solid(p, "dark", F, SHIN, lift=-0.0070, nu=28, nv=8)
    for a, b in ((-178, -2), (2, 178)):
        shell(p, "shell", F, SHIN, (a, b), (-0.1820, -0.0700), 0.0, 0.008, 0.0030, 18, 7)
    rim = lambda d: (-0.0160 if side > 0 else -0.0300 + 0.0100 * math.cos(math.radians(d - 40))) + 0.0230 * -math.sin(math.radians(d)) - 0.004 * abs(math.cos(math.radians(d)))         # mais alto à frente, para o joelho dobrar
    for a, b in ((-178.6, -1.4), (1.4, 178.6)):
        shell(p, "shell", F, TOP, (a, b), (-0.0790, rim), 0.0, 0.008, 0.0024, 18, 5)
    ring_tube(p, "trim", [along(F, TOP, d, rim(d) - 0.0010, -0.0030) for d in range(0, 360, 10)], 0.0074, 8)
    for d in range(-162, 180, 36):
        q, n = on_body(F, TOP, d, -0.0560, 0.0004)
        bolt(p, q, n, 0.0058, washer=False)
    for v in (-0.0960, -0.1500):
        for a, b in ((-179.6, -0.4), (0.4, 179.6)):
            shell(p, "dark", F, SHIN, (a, b), (v - 0.0085, v + 0.0085), 0.0050, 0.007, 0.0018, 16, 1)
        q, n = on_body(F, SHIN, -18, v, 0.0060)
        m = frame(q, R @ Y, n)
        for s in (-1, 1):
            mbox(p, "metal", sub(m, s * 0.0110, 0, 0), (0.0050, 0.0280, 0.0060), 0.0012, 1)
            mbox(p, "metal", sub(m, 0, s * 0.0120, 0), (0.0260, 0.0050, 0.0060), 0.0012, 1)
    for s in (-1, 1):
        hose(p, [along(F, SHIN, 90 + s * 9, v, 0.0040) for v in (-0.0840, -0.1160, -0.1480, -0.1760)], 0.0048, "label", 7)
    mtube(p, "dark", sub(F, 0, -ln + 0.034, 0), 0.0360, 0.034, 26, bevel=0.003)
    mtube(p, "metal", sub(F, 0, -0.1880, 0), 0.0580, 0.012, 32, bevel=0.003)


BOOT = tuple((w * 1.13, a * 1.22, h * 1.02) for w, a, h in br.BOOT)
G = -ANKLE.y
SOLE_V = G + 0.036
TOE_HINGE = (G + 0.044, -0.1130)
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


def studs(p, F, w0, w1, n):
    """Os cravos de latão à volta da sola."""
    ws = [r[0] for r in BOOT]
    for k in range(n):
        w = lerp(w0, w1, (k + 0.5) / n)
        u = br._hermite(ws, [r[1] for r in BOOT], w) + 0.0090
        for s in (-1, 1):
            ball(p, "metal", at(F, s * u, G + 0.0200, w), 0.0058, 8)


def foot(p, side):
    """O pé da bota: sola cravejada com tacão, a fivela grande no peito do pé e a dobradiça de leme no tornozelo."""
    with boots():
        F = bn.foot_frame(side, LEG)
        R = F.to_3x3()
        hv, hw = TOE_HINGE
        end = BOOT[-1][0]
        br.sole(p, F, 0.0280, end + 0.004, G, G + 0.0120, "rubber", 0.005)            # o tacão
        br.sole(p, F, hw + 0.002, 0.0100, G, G + 0.0120, "rubber", 0.005)
        br.sole(p, F, hw + 0.002, end + 0.004, G + 0.0120, SOLE_V + 0.002, "rubber", 0.008)
        studs(p, F, hw + 0.006, end - 0.012, 6)
        bn.hull(p, "dark", F, [br.boot(d, w, -0.009) for w in (hw + 0.012, -0.034, 0.0, 0.034, 0.070) for d in (2, 40, 90, 140, 178)])
        br.boot_part(p, "shell", F, hw + 0.003, -0.0250, 0.0, 0.011, 0.0038, nv=7)
        br.boot_part(p, "shell", F, 0.0210, end - 0.0002, 0.0, 0.011, 0.0038, nv=10)
        skin(p, "dark", F, lambda s, t: br.boot(lerp(2, 178, s), lerp(-0.0720, -0.0480, t), 0.0040), Vector((0, SOLE_V, -0.06)), 0.0070, 0.0016, 18, 2)
        q = br.boot(90, -0.0600, 0.0070)
        n = (br.boot(90, -0.0600, 0.02) - q).normalized()
        m = F @ facing(q, n, (0, 0, -1))
        for s in (-1, 1):
            mbox(p, "metal", sub(m, s * 0.0210, 0, 0), (0.0080, 0.0420, 0.0080), 0.002, 1)
            mbox(p, "metal", sub(m, 0, s * 0.0170, 0), (0.0460, 0.0080, 0.0080), 0.002, 1)
        mbox(p, "dark", sub(F, 0, -0.012, 0), (0.066, 0.056, 0.042), 0.010, 3)
        ax = sub(F, 0, 0, 0, rot=(0, 0, 90))
        mtube(p, "dark", ax, 0.0290, 0.074, 24, bevel=0.003)
        for s in (-1, 1):
            f = frame(at(F, s * 0.0400, 0, 0), R @ (X * s))
            mtube(p, "metal", f, 0.0230, 0.0090, 24, bevel=0.002)
            dome(p, "metal", sub(f, 0, 0.0045, 0), 0.0130, 0.0080, 16)
            mbox(p, "metal", sub(F, s * 0.0420, -0.0220, 0.0180, rot=(38, 0, 0)), (0.0060, 0.0480, 0.0150), 0.002, 1)


def toe(p, side):
    with boots():
        F = bn.foot_frame(side, LEG)
        hv, hw = TOE_HINGE
        tip = BOOT[0][0]
        br.sole(p, F, tip - 0.002, hw - 0.002, G, G + 0.0120, "rubber", 0.005)
        br.sole(p, F, tip - 0.002, hw - 0.002, G + 0.0120, SOLE_V + 0.002, "rubber", 0.008)
        studs(p, F, tip + 0.026, hw - 0.004, 3)
        skin(p, "metal", F, lambda s, t: br.boot(lerp(1, 179, s), lerp(tip + 0.0002, -0.1770, t), 0.0030), Vector((0, SOLE_V, -0.185)), 0.012, 0.0040, 24, 8)
        skin(p, "shell", F, lambda s, t: br.boot(lerp(1, 179, s), lerp(-0.1755, hw - 0.0030, t)), Vector((0, SOLE_V, -0.13)), 0.011, 0.0036, 22, 6)
        mtube(p, "metal", sub(F, 0, hv, hw, rot=(0, 0, 90)), 0.0080, 0.150, 14)


# ======================================================================================
# O modelo inteiro
# ======================================================================================
def build_body(model, face_role="face"):
    head(Through(model.part("cabeca", "cabeca"), HEAD), face_role)
    torso(model.part("peito", "peito"))
    back(model.part("costas", "peito"))
    helm(model.part("leme", "peito"))
    waist(Through(model.part("cintura", "bacia"), BASE))
    pelvis(Through(model.part("bacia", "bacia"), BASE))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model, side, sfx)
        gun_parts(model, side, sfx)
        hand(model, side, sfx, "solta")
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)


def bones():
    out = [
        ("bacia", None, Vector((0, HIP.y, 0.010)), Vector((0, 0.700, 0.010))),
        ("peito", "bacia", Vector((0, 0.700, 0.010)), Vector((0, TOP_Y, -0.006))),
        ("cabeca", "peito", Vector((0, TOP_Y, -0.006)), Vector((0, 1.440, 0.0))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = bn.foot_frame(side, LEG)
        hinge = at(fm, 0, *TOE_HINGE)
        out += [("braco" + sfx, "peito", sh, el), ("antebraco" + sfx, "braco" + sfx, el, wr),
                ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.14),
                ("coxa" + sfx, "bacia", hp, kn), ("canela" + sfx, "coxa" + sfx, kn, an),
                ("pe" + sfx, "canela" + sfx, an, hinge), ("dedos" + sfx, "pe" + sfx, hinge, at(fm, 0, G + 0.04, -0.215))]
    return out


ARM_PIECES = ("antebraco", "tubo", "cano", "punho", "cao", "banda", "pata", "coroa", "haste", "cepo", "palma", "dedo", "polegar")
CLOSE_UPS = (
    ("cara", (0.0, 1.260, -0.04), (-0.34, 0.05, -0.94), 1.75), ("frente", (0.0, 1.160, -0.04), (0.0, 0.03, -1.0), 2.40),
    ("perfil", (0.0, 1.000, 0.05), (1.0, 0.04, -0.10), 2.80), ("peito", (0.0, 0.930, 0.0), (-0.26, 0.06, -0.95), 2.20),
    ("ancas", (0.0, 0.620, 0.0), (-0.50, 0.02, -0.86), 1.70), ("costas", (0.0, 0.900, 0.10), (0.46, 0.14, 0.87), 3.00),
    ("ombro", (-0.290, 1.050, 0.0), (-0.60, 0.10, -0.80), 1.60), ("maod", (0.380, 0.620, -0.02), (0.40, 0.05, -0.92), 1.50),
    ("maoe", (-0.380, 0.520, -0.05), (-0.40, 0.06, -0.92), 1.70), ("perna", (-0.130, 0.250, 0.0), (-0.60, 0.08, -0.80), 2.00),
)


ANCHOR_PARTS = {"coroa": anchor_crown, "haste": anchor_shank, "cepo": anchor_stock}
ANCHOR_SHOW = {"coroa": 0.14, "haste": 0.30, "cepo": 0.40}          # até aí estão dentro da manga e não se desenham


def ancora(outdir, *times):
    """A ultimate, com o bacamarte pronto: de 0 (recolhida) a 1 (aberta)."""
    out = cena.folder(outdir)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    model = bn.Model()
    for build in (forearm, gun_parts):
        build(model, 1, ".R")
    for name, build in ANCHOR_PARTS.items():
        build(model.part(name + ".R", "antebraco.R"), limb(ELBOW, WRIST, 1))
    mats = bn.materials("estudio", "calmo", PALETTE)
    for role, (rough, metal) in FINISH.items():
        bsdf = mats[role].node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Roughness"].default_value, bsdf.inputs["Metallic"].default_value = rough, metal
    objs = bn.make_objects(model, mats)
    cam = br.stage(760, 520, 64, floor=False)
    F = limb(ELBOW, WRIST, 1)
    bn.aim(cam, at(F, 0, -0.50, 0), F.to_3x3() @ Vector((0.42, 0.16, -0.88)), dist=4.4, up=F.to_3x3() @ Vector((0.0, 0.35, -1)))
    for t in [float(x) for x in times] or [0.0, 0.40, 0.66, 1.0]:
        for ob in objs:
            for name, start in ANCHOR_SHOW.items():
                if ob.name.startswith(name):
                    ob.hide_render = t < start
        br.apply_motion(objs, {**arm_motion(1.0), **anchor_motion(t)}, ".R")
        bn.shot(out / f"ancora-{int(round(t * 100)):03d}.png")


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "ancora":
        ancora(*sys.argv[2:])
    else:
        cena.run(sys.modules[__name__])
