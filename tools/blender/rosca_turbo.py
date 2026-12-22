"""ROSCA TURBO novo: o ROSCA corrompido, sobre o corpo do ROSCA novo (rosca_novo.py).

    python3 tools/blender/rosca_turbo.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

O ECLIPSE cravou-lhe o chip no capacete e apagou-lhe a memória: já não sabe quem é nem para que servem as pessoas, só
quer motores mais depressa. É o engenheiro louco: aço enegrecido e néon azul.

- às costas, em vez da sentinela, um turbo de avião: a boca do ventilador, a voluta e quatro escapes com chama azul;
- do turbo saem dois braços a mais, com serras circulares que não param;
- um dos óculos estalou, o outro arde; o bigode de escova ficou em lâminas;
- as rachas de néon descem do chip pelo capacete, pelo peito e pelos membros;
- a chave inglesa tem dentes de serra e o gume aceso.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import corrupcao as cor  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
import rosca_novo as base  # noqa: E402
from bigorna_novo import flat_stripes, mtube, ram  # noqa: E402
from bit_novo import T, ball, dome, hose, mbox, mirror, rod  # noqa: E402
from broto_novo import lerp, stem  # noqa: E402
from eclipse_novo import fang  # noqa: E402
from faisca_novo import gem  # noqa: E402
from mech_kit import at, frame, lathe, mring, sub  # noqa: E402
from rosca_novo import ANKLE, ARM_PIECES, CLOSE_UPS, ELBOW, HAT, HIP, ID, KNEE, LENS, LENS_R, SHOULDER, WRIST, arm_motion, bones, limb  # noqa: E402,F401

NAME = "ROSCA_TURBO"
HEIGHT = 2.06
PALETTE = {
    "shell": "1c2530", "trim": "2c4560", "dark": "0d1015", "metal": "59636e", "rubber": "07090b", "screen": "03080c",
    "glow": "1f9dff", "team": "1f9dff", "hazard": "d8a016", "label": "7d8c9a", "rust": "3c3a3d",
}
FINISH = {"metal": (0.30, 0.92), "shell": (0.36, 0.35), "trim": (0.34, 0.45), "hazard": (0.45, 0.0), "label": (0.34, 0.85), "rust": (0.45, 0.8), "dark": (0.5, 0.2)}
Y = Vector((0, 1, 0))


def finish(mats):
    cor.neon_look(mats, (0.0, 0.16, 1.0), 1.0)


# ======================================================================================
# Costas: o turbo
# ======================================================================================
ENGINE = frame((0, 1.2700, 0.3120), (0, 0.10, 1), (0, 1, 0))         # Y ao longo do eixo, para trás
FAN_R = 0.1180
STACKS = ((0.1500, 1.7000, 0.4000), (0.2160, 1.6200, 0.4120))        # as bocas dos escapes, de um lado


def turbo(p):
    m = ENGINE
    for x in (-0.118, 0.118):                                        # o berço
        rod(p, "metal", Vector((x, 1.130, 0.236)), Vector((x, 1.400, 0.250)), 0.0090, 10)
        for y in (1.170, 1.360):
            mbox(p, "dark", T(x, y, 0.236), (0.030, 0.030, 0.070), 0.006, 2)
    lathe(p, "shell", m, [(0.090, -0.0800), (0.1420, -0.0660), (0.1520, -0.0300), (0.1540, 0.0300), (0.1500, 0.0560)], 40)
    lathe(p, "metal", m, [(0.1500, 0.0480), (0.1600, 0.0560), (0.1610, 0.0700), (0.1500, 0.0820), (0.1340, 0.0800), (0.1240, 0.0620), (0.1220, 0.0100)], 44)
    mtube(p, "dark", sub(m, 0, 0.0000, 0), 0.1240, 0.012, 40)
    mring(p, "glow", sub(m, 0, 0.0100, 0), 0.0900, 0.0060, 40, 8)
    mring(p, "glow", sub(m, 0, 0.0690, 0), 0.1360, 0.0030, 44, 6)
    for k in range(10):
        a = math.tau * k / 10
        bn.bolt(p, at(m, 0.1555 * math.cos(a), 0.0720, 0.1555 * math.sin(a)), m.to_3x3() @ Vector((math.cos(a) * 0.5, 1, math.sin(a) * 0.5)), 0.0062)
    mring(p, "hazard", sub(m, 0, 0.0060, 0), 0.1530, 0.0050, 40, 6)
    # A voluta: o caracol que engorda à volta da carcaça até sair para cima.
    pts = []
    for k in range(15):
        a = math.radians(200 - 24 * k)
        pts.append(at(m, 0.1560 * math.cos(a), -0.0260, 0.1560 * math.sin(a)))
    stem(p, "trim", pts, 0.0200, 0.0480, 18, 0.02)
    # Os escapes: dois de cada lado, a sair da carcaça, com a chama.
    for s in (-1, 1):
        for k, (x, y, z) in enumerate(STACKS):
            a, tip = at(m, s * 0.1240, -0.030 - 0.028 * k, 0.040 - 0.090 * k), Vector((s * x, y, z))
            pts = [a, a + Vector((s * (0.060 + 0.034 * k), -0.016, 0.030)), Vector((s * (x + 0.012), lerp(a.y, y, 0.46), z + 0.004)), tip]
            hose(p, pts, 0.0250, "metal", 16)
            d = (tip - pts[2]).normalized()
            for t in (0.34, 0.62):
                mring(p, "dark", frame(pts[2].lerp(tip, t), d), 0.0262, 0.0040, 22, 6)
            lathe(p, "rust", frame(tip, d), [(0.0250, -0.0300), (0.0290, -0.0200), (0.0320, 0.0100), (0.0350, 0.0260), (0.0310, 0.0250), (0.0270, 0.0040)], 24)
            mring(p, "glow", frame(tip + d * 0.0230, d), 0.0300, 0.0036, 24, 6)
            flame(p, frame(tip + d * 0.0100, d), 0.0250, 0.165 - 0.040 * k)
    # Os tubos de óleo, para os ombros.
    for s in (-1, 1):
        cor.plugged(p, Vector((s * 0.100, 1.180, 0.290)), Vector((s * 0.150, 1.020, 0.150)), 0.05, 0.0110)
        hose(p, [Vector((s * 0.120, 1.370, 0.270)), Vector((s * 0.200, 1.440, 0.230)), Vector((s * 0.245, 1.430, 0.120))], 0.0085, "glow", 8)


def flame(p, m, r_, long):
    """Uma chama azul: três línguas a afinar."""
    for k, (x, z, f, g) in enumerate(((0.0, 0.0, 1.0, 1.0), (0.34, 0.20, 0.62, 0.62), (-0.30, -0.26, 0.66, 0.52))):
        n = 6
        low = [(x * r_ + math.cos(math.tau * i / n) * r_ * 0.44 * g, 0.0, z * r_ + math.sin(math.tau * i / n) * r_ * 0.44 * g) for i in range(n)]
        mid = [(x * r_ * 1.2 + math.cos(math.tau * i / n) * r_ * 0.56 * g, long * f * 0.34, z * r_ * 1.2 + math.sin(math.tau * i / n) * r_ * 0.56 * g) for i in range(n)]
        gem(p, "glow", m, low + mid + [(x * r_ * 1.9, long * f, z * r_ * 1.9)], 0.0)


def blower(p):
    """O ventilador do turbo (no jogo anda à roda): o cone e onze pás torcidas."""
    m = sub(ENGINE, 0, 0.0360, 0)
    mtube(p, "dark", m, 0.0360, 0.030, 24, bevel=0.004)
    lathe(p, "metal", m, [(0.0350, 0.0140), (0.0290, 0.0300), (0.0160, 0.0460), (0.0, 0.0520)], 26)
    stem(p, "glow", [at(m, 0.0300 * math.cos(a) * (1 - a / 9.6), 0.0180 + 0.0340 * a / 9.6, 0.0300 * math.sin(a) * (1 - a / 9.6)) for a in (0.4 * k for k in range(24))], 0.0022, 0.0014, 5)
    for k in range(11):
        q = m @ Matrix.Rotation(math.tau * k / 11, 4, "Y")
        lean = lambda t: math.radians(lerp(34, 62, t))
        pts = []
        for t in (0.0, 0.5, 1.0):
            r_, w = lerp(0.0320, FAN_R, t), lerp(0.0160, 0.0290, t)
            for s in (-1, 1):
                for h in (-0.0016, 0.0016):
                    pts.append((r_, s * w * math.cos(lean(t)) * 0.5 + h, s * w * math.sin(lean(t)) + 0.010 * t))
        gem(p, "metal", q, pts, 0.0)
        gem(p, "glow", q, [(r_, y, z) for r_, y, z in ((FAN_R - 0.002, -0.0070, -0.0240), (FAN_R + 0.001, -0.0070, -0.0240), (FAN_R - 0.002, 0.0070, 0.0340), (FAN_R + 0.001, 0.0070, 0.0340),
                                                         (FAN_R - 0.002, -0.0040, -0.0240), (FAN_R - 0.002, 0.0100, 0.0340))], 0.0)


# ---- os braços das serras ----
SAW_A, SAW_B, SAW_C, SAW_D = (Vector(v) for v in ((0.092, 1.4100, 0.2700), (0.3300, 1.7000, 0.4300), (0.4500, 1.9900, 0.2300), (0.4300, 1.9100, 0.0100)))
SAW_R = 0.1080


def saw_arm(p, side):
    a, b, c, d = (mirror(v, side) for v in (SAW_A, SAW_B, SAW_C, SAW_D))
    axis = Vector((side, 0, 0))
    ball(p, "metal", a, 0.0340, 20)
    mtube(p, "dark", frame(a, Vector((side * 0.3, 0.2, 1))), 0.0420, 0.030, 24, bevel=0.005)
    for u, v, r_, w in ((a, b, 0.0160, 0.030), (b, c, 0.0140, 0.026), (c, d, 0.0120, 0.022)):
        out = (v - u).cross(Vector((0, 0, 1)) if abs((v - u).normalized().z) < 0.8 else Y).normalized()
        for k in (-1, 1):
            rod(p, "metal", u + out * k * w * 0.6, v + out * k * w * 0.5, r_ * 0.62, 10)
        m = frame(u.lerp(v, 0.5), v - u, out)
        mbox(p, "shell", m, (w * 1.1, (v - u).length * 0.62, w * 1.7), 0.007, 2)
        stem(p, "glow", [at(m, side * w * 0.56, y * (v - u).length, 0) for y in (-0.27, 0, 0.27)], 0.0034, 0.0034, 6)
    ram(p, a.lerp(b, 0.24) + Vector((0, -0.050, 0.010)), b.lerp(c, 0.36) + Vector((side * 0.020, -0.040, 0.050)), 0.0120)
    for q, r_ in ((b, 0.0330), (c, 0.0290)):
        n = Vector((side, 0.1, 0.35)).normalized()
        mtube(p, "dark", frame(q, n), r_, 0.064, 26, bevel=0.005)
        for k in (-1, 1):
            mring(p, "glow", frame(q + n * k * 0.0325, n), r_ * 0.66, 0.0030, 26, 6)
            mtube(p, "metal", frame(q + n * k * 0.0330, n), r_ * 0.44, 0.008, 18, bevel=0.002)
    # O motor da serra e o resguardo, com riscas de perigo.
    mtube(p, "dark", frame(d + axis * 0.0380, axis), 0.0340, 0.044, 28, bevel=0.005)
    mtube(p, "metal", frame(d + axis * 0.0640, axis), 0.0240, 0.012, 22, bevel=0.003)
    m = frame(d, axis, (0, 0, -1))
    turn = [math.radians(v) for v in range(-190, 1, 12)] if side > 0 else [math.radians(v) for v in range(-190, 1, 12)]
    arc = lambda r_, y: [at(m, r_ * math.cos(v), y, r_ * math.sin(v)) for v in turn]
    top = Vector((0, 1, 0))
    pick = lambda r_, y: [d + axis * y + (Matrix.Rotation(v, 3, "X") @ top) * r_ for v in (math.radians(w) for w in range(-40, 141, 12))]
    for y in (-0.0150, 0.0150):
        stem(p, "trim", pick(SAW_R + 0.0120, y), 0.0070, 0.0070, 8)
    for y in (-0.0150, 0.0150):
        rim = pick(SAW_R + 0.0120, y)
        inner = pick(SAW_R * 0.62, y)
        for k in range(0, len(rim) - 1, 1):
            gem(p, "hazard" if k % 4 < 2 else "dark", ID, [rim[k], rim[k + 1], inner[k], inner[k + 1]] + [q + axis * 0.003 * (1 if y > 0 else -1) for q in (rim[k], rim[k + 1], inner[k], inner[k + 1])], 0.0)
    del arc


def saw(p, side):
    """A serra (no jogo anda à roda): o disco dentado com o gume aceso."""
    m = frame(mirror(SAW_D, side), Vector((side, 0, 0)), (0, 0, -1))
    n, pts = 18, []
    for k in range(n):
        a = math.tau * k / n
        pts += [(SAW_R * 0.86 * math.cos(a), SAW_R * 0.86 * math.sin(a)), (SAW_R * 1.06 * math.cos(a + 0.05), SAW_R * 1.06 * math.sin(a + 0.05)), (SAW_R * 0.97 * math.cos(a + 0.16), SAW_R * 0.97 * math.sin(a + 0.16))]
    lie = m @ Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    bn.prism(p, "metal", lie, pts, 0.0050, 0.0)
    for y in (-0.0034, 0.0034):
        mring(p, "glow", sub(m, 0, y, 0), SAW_R * 0.80, 0.0030, 44, 6)
        mring(p, "dark", sub(m, 0, y, 0), SAW_R * 0.52, 0.0050, 32, 6)
    mtube(p, "dark", m, SAW_R * 0.30, 0.018, 24, bevel=0.004)
    mtube(p, "glow", m, SAW_R * 0.14, 0.022, 16)


# ======================================================================================
# O que se junta às peças do ROSCA
# ======================================================================================
def on_head(p, surf, *_a):
    m = T(HAT.x, 0, HAT.z)
    cor.wound(p, surf, m, -134, 1.8080, 0.0380, 3, ((60, 0.030), (44, -0.050), (-36, -0.052), (-60, 0.020), (-10, 0.060), (-110, 0.010)))
    cor.crack(p, surf, m, [(116, 1.80), (80, 1.77), (40, 1.80), (0, 1.79)], 12, 0.0044)
    # O óculo que estalou.
    c = Vector((-LENS.x, LENS.y, LENS.z - 0.0150))
    for k, (a, r_) in enumerate(((20, 0.046), (80, 0.040), (150, 0.047), (215, 0.044), (290, 0.046))):
        a = math.radians(a)
        mid = c + Vector((math.cos(a + 0.2), math.sin(a + 0.2), 0)) * r_ * 0.5
        rod(p, "label", c, mid, 0.0010, 5)
        rod(p, "label", mid, c + Vector((math.cos(a), math.sin(a), 0.004)) * r_, 0.0008, 5)


def preview_eyes(p):
    for s in (-1, 1):
        q = Vector((s * LENS.x, LENS.y, LENS.z - 0.0118))
        cor.menace(p, q, (0, 0, -1), s, 0.074, 0.050, 30, pupil="dark" if s > 0 else None)
    mring(p, "glow", frame((-LENS.x, LENS.y - 0.012, LENS.z - 0.0140), (0, 0, 1)), 0.0110, 0.0020, 20, 6)


def on_torso(p, surf, *_a):
    m = T(0, 0, 0.0)
    cor.crack(p, surf, m, [(-128, 1.420), (-104, 1.340), (-116, 1.240), (-96, 1.120)], 5, 0.0062)
    cor.crack(p, surf, m, [(-104, 1.340), (-70, 1.310), (-52, 1.360)], 8, 0.0046)
    cor.crack(p, surf, m, [(-116, 1.240), (-150, 1.200), (-172, 1.240)], 9, 0.0046)
    for s in (0, 1):
        f = lambda d: d if s == 0 else 180 - d
        cor.neon(p, surf, m, [(f(-24), 1.060), (f(-14), 1.180), (f(-16), 1.320)], 0.0042)


def on_cap(p, surf, m, side):
    cor.ringed(p, surf, m, -0.030, -170, 60, 0.0040)
    cor.crack(p, surf, m, [(-80, 0.050), (-40, 0.030), (0, 0.045), (40, 0.010)], 20 + side, 0.0046)


def on_upper(p, surf, m, side):
    cor.crack(p, surf, m, [(-60, -0.070), (-20, -0.130), (-50, -0.200)], 30 + side, 0.0042)


def on_fore(p, surf, m, side):
    cor.neon(p, surf, m, [(0, -0.060), (0, -0.200)], 0.0040)
    cor.crack(p, surf, m, [(-110, -0.050), (-70, -0.110), (-100, -0.190)], 40 + side, 0.0040)


def on_thigh(p, surf, m, side):
    cor.neon(p, surf, m, [(-20, -0.090), (-12, -0.200), (-22, -0.290)], 0.0042)
    cor.crack(p, surf, m, [(-110, -0.080), (-76, -0.160), (-104, -0.250)], 50 + side, 0.0046)


def on_shin(p, surf, m, side):
    cor.neon(p, surf, m, [(-4, -0.080), (6, -0.190), (0, -0.300)], 0.0042)
    cor.crack(p, surf, m, [(-70, -0.110), (-100, -0.190), (-78, -0.280)], 60 + side, 0.0046)


def on_foot(p, surf, side):
    m = bn.foot_frame(side, base.LEG)
    cor.neon(p, surf, m, [(-150, -0.050), (-90, -0.046), (-30, -0.050)], 0.0036)


def on_wrench(p, surf, *_a):
    """Dentes de serra ao longo do cabo."""
    H = base.hand_frame(-1)
    m = sub(H, -0.0300, -0.098, 0, rot=(-90, 0, 0))
    if (m.to_3x3() @ Y).z > 0:
        m = m @ Matrix.Rotation(math.pi, 4, "X")
    head = sub(m, 0, 0.122, 0.0, rot=(-18, 0, 0))
    lie = head @ Matrix(((0, 0, 1, 0), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1)))
    for k in range(5):
        a = math.radians(-40 + 34 * k)
        q = Vector((0.014 + 0.026 * math.cos(a), 0.012 + 0.034 * math.sin(a), 0))
        fang(p, "metal", at(lie, *q), lie.to_3x3() @ Vector((math.cos(a), math.sin(a) + 0.3, 0)), 0.040, 0.0100, lie.to_3x3() @ Vector((0, 0, 1)), 0.7)
    stem(p, "glow", [at(lie, 0.0120, -0.030, 0.0105), at(lie, 0.0240, 0.004, 0.0105), at(lie, 0.0280, 0.034, 0.0105)], 0.0026, 0.0026, 6)
    stem(p, "glow", [at(lie, 0.0120, -0.030, -0.0105), at(lie, 0.0240, 0.004, -0.0105), at(lie, 0.0280, 0.034, -0.0105)], 0.0026, 0.0026, 6)


def whiskers(old):
    """O bigode e as sobrancelhas, em lâminas de aço com a ponta acesa."""
    def build(p):
        old(p)
        for s in (-1, 1):
            for k in range(3):
                t = k / 2
                a = math.radians(lerp(12, 62, t))
                q = Vector((s * lerp(0.100, 0.044, t), lerp(1.578, 1.532, t), lerp(-0.212, -0.246, t)))
                fang(p, "glow", q, Vector((s * math.cos(a), -math.sin(a), -0.12)), lerp(0.050, 0.036, t), 0.0060, (0, 0, -1), 0.6)
    return build


def patch():
    return {
        "head": cor.grown(base.head, on_head, ("glow", "glass", "face", "screen")), "preview_eyes": preview_eyes, "whiskers": whiskers(base.whiskers),
        "torso": cor.grown(base.torso, on_torso), "backpack": turbo, "shoulder": cor.cap(base, on_cap),
        "upper_arm": cor.limb(base, "upper_arm", "SHOULDER", "ELBOW", on_upper), "forearm": cor.fore(base, on_fore),
        "thigh": cor.limb(base, "thigh", "HIP", "KNEE", on_thigh), "shin": cor.limb(base, "shin", "KNEE", "ANKLE", on_shin),
        "foot": cor.grown(base.foot, on_foot), "wrench": cor.grown(base.wrench, on_wrench),
    }


def dressed():
    return cor.dressed(base, patch())


def build_body(model, face_role="face"):
    with dressed():
        base.build_body(model, face_role)
    blower(model.part("ventoinha", "peito"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        saw_arm(model.part("braco_serra" + sfx, "peito"), side)
        saw(model.part("serra" + sfx, "peito"), side)


if __name__ == "__main__":
    cena.run(sys.modules[__name__])
