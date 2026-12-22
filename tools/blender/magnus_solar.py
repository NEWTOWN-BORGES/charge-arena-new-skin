"""MAGNUS solar: quem ele era antes do ECLIPSE, o braço direito do HÉLIO na equipa Raio Solar (o MAGNUS IMPERADOR).

    python3 tools/blender/magnus_solar.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

É o corpo do MAGNUS novo (magnus_novo.py), em marfim e ouro, com tudo o que lhe tiraram ainda inteiro: o sol do peito
destapado e aceso, a auréola completa, a gaveta da memória fechada com um sol, a bandeira sã à cintura. No lugar da
garra tem uma coroa de raios com gemas acesas; no lugar dos cadeados e das correntes, a capa da equipa, em duas
bandeiras; no lugar da grilheta, uma pulseira.
"""
import math
import sys
from contextlib import contextmanager
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import magnus_novo as mg  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from batida_novo import facing  # noqa: E402
from bigorna_novo import mtube  # noqa: E402
from bit_novo import S, T, dome, hose  # noqa: E402
from broto_novo import lerp, oval, round_edge, shell, skin, stem  # noqa: E402
from faisca_novo import gem  # noqa: E402
from magnus_novo import (ANKLE, ARM_LOOK, ARM_PIECES, ELBOW, HALO, HALO_R, HEIGHT, HIP, ID, KNEE, PAULDRON, SHOULDER, SKULL, TRUNK, WRIST, X, Y, Z,  # noqa: E402,F401
                         arc_bar, arm_motion, bones, front, hoop, ray, slab)
from mech_kit import at, frame, lathe, mring, sub  # noqa: E402

NAME = "MAGNUS_SOLAR"
PALETTE = {
    "shell": "eedfbd", "trim": "c08a2a", "dark": "2a232b", "metal": "bdb6aa", "rubber": "171216", "screen": "0b0704",
    "glow": "ffcb45", "team": "72ddc6", "hazard": "dca538", "label": "f5ead0", "rust": "94681f",
}
FINISH = {"metal": (0.30, 0.90), "shell": (0.36, 0.0), "trim": (0.28, 0.92), "hazard": (0.24, 0.95), "rust": (0.40, 0.85), "dark": (0.50, 0.15), "rubber": (0.80, 0.0)}
FLAT = Matrix.Rotation(math.radians(90), 4, "X")


def finish(mats):
    """Nos renders: luz de sol, quente."""
    bsdf = mats["glow"].node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.90, 0.48, 0.04, 1)
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.60, 0.05, 1)
    bsdf.inputs["Emission Strength"].default_value = 1.15


def star(p, role, m, r0, r1, r2, count, half, depth, turn=0.0):
    """Os raios de um sol: compridos e curtos à vez."""
    for k in range(count):
        bn.prism(p, role, m, ray(360 / count * k + turn, half, r0, r1 if k % 2 else r2), depth, min(0.0030, depth * 0.24))


def emblem(p):
    """O sol da equipa, destapado: o disco, os raios inteiros e o coração aceso."""
    y = 1.2900
    m = facing(TRUNK.point(-90, y, 0.0140), TRUNK.normal(-90, y))
    mtube(p, "rust", sub(m, 0, 0, 0.0020) @ FLAT, 0.1420, 0.0240, 40, bevel=0.004)
    star(p, "hazard", sub(m, 0, 0, 0.0080), 0.1360, 0.2140, 0.1860, 16, 8.4, 0.0160)
    lathe(p, "hazard", sub(m, 0, 0, 0.0120) @ FLAT, [(0.1360, -0.0040), (0.1360, 0.0060), (0.1240, 0.0140), (0.1080, 0.0140), (0.1000, 0.0080)], 44)
    lathe(p, "shell", sub(m, 0, 0, 0.0140) @ FLAT, [(0.1020, -0.0020), (0.1000, 0.0100), (0.0840, 0.0200), (0.0700, 0.0200), (0.0660, 0.0120)], 44)
    star(p, "hazard", sub(m, 0, 0, 0.0330), 0.0700, 0.0960, 0.0880, 16, 7.0, 0.0050, 11.25)
    dome(p, "glow", sub(m, 0, 0, 0.0220) @ FLAT, 0.0660, 0.0260, 36)
    for k in range(8):
        a = math.radians(45 * k + 22.5)
        mtube(p, "metal", sub(m, 0.1160 * math.cos(a), 0.1160 * math.sin(a), 0.0280) @ FLAT, 0.0070, 0.0080, 12, bevel=0.002)


def scars(p):
    """Sem riscos: um friso de ouro a debruar o peitoral."""
    for s in (1, -1):
        rim = [TRUNK.point(d if s > 0 else 180 - d, 1.4540 - 0.0004 * (d + 87), 0.0110) for d in (-74, -62, -50, -38, -28)]
        hose(p, rim, 0.0060, "hazard", 8)
        low = [TRUNK.point(d if s > 0 else 180 - d, 1.1660 + 0.0011 * max(0.0, d + 78), 0.0110) for d in (-70, -58, -46, -36, -28)]
        hose(p, low, 0.0060, "hazard", 8)


def halo(p):
    """A auréola solar, inteira, com um fio de luz por dentro."""
    m = facing(HALO, (0, 0.10, -1))
    lathe(p, "hazard", m @ FLAT, [(HALO_R - 0.0170, -0.0130), (HALO_R + 0.0150, -0.0130), (HALO_R + 0.0190, 0.0), (HALO_R + 0.0150, 0.0130), (HALO_R - 0.0170, 0.0130), (HALO_R - 0.0210, 0.0), (HALO_R - 0.0170, -0.0130)], 72)
    mring(p, "glow", sub(m, 0, 0, 0.0100) @ FLAT, HALO_R - 0.0010, 0.0060, 72, 8)
    star(p, "hazard", m, HALO_R + 0.0120, HALO_R + 0.1080, HALO_R + 0.0720, 16, 5.6, 0.0160)
    for s in (-1, 1):
        a, b = Vector((s * 0.0900, 1.5400, 0.2400)), at(m, -s * HALO_R * math.cos(math.radians(24)), HALO_R * math.sin(math.radians(24)), -0.0160)
        stem(p, "metal", [a, a.lerp(b, 0.5) + Vector((0, 0.010, 0.030)), b], 0.0130, 0.0100, 10)


def mouth(p):
    """Sem presas nem lume: três frisos escuros no queixo de ouro."""
    for s in (-1, 1):
        for k in range(2):
            a, b = Vector((s * 0.0060, 1.5060 - 0.0160 * k, -0.3920)), Vector((s * (0.0580 - 0.0100 * k), 1.5080 - 0.0160 * k, -0.3845 + 0.0010 * k))
            slab(p, "dark", frame(a.lerp(b, 0.5), b - a, (0, 0, -1)), (0.0060, (b - a).length, 0.0060), 0.0016)


def preview_face(p):
    """Só para os renders: os dois olhos inteiros, firmes mas bons."""
    for side in (-1, 1):
        def f(x, y, side=side):
            u, v = 0.0350 * x, 0.0165 * y
            return front(side * (0.0600 + u), 1.5670 + v + 0.20 * u, 0.0046)
        oval(p, "glow", ID, f, (0, 0, -1), lambda a: (round_edge(3.2)(a)[0], round_edge(3.2)(a)[1] * (1.0 if math.sin(a) < 0 else 0.86)), 0.0030, 0.0004, 40, 3)


def memory(p):
    """A gaveta da memória, fechada: uma tampa de ouro com um sol aceso."""
    m = frame((-0.0830, 1.7060, -0.2100), Vector((-0.42, 1, -0.12)).normalized(), (0, 0, -1))
    slab(p, "metal", sub(m, 0, 0.0040, 0), (0.0800, 0.0220, 0.1040), 0.0060)
    slab(p, "hazard", sub(m, 0, 0.0140, 0), (0.0660, 0.0100, 0.0900), 0.0040)
    q = sub(m, 0, 0.0200, 0) @ Matrix.Rotation(math.radians(-90), 4, "X")
    star(p, "shell", q, 0.0140, 0.0290, 0.0230, 8, 14.0, 0.0030)
    dome(p, "glow", sub(m, 0, 0.0190, 0), 0.0130, 0.0060, 18)


def grip(p):
    """A coroa: um aro de ouro à volta do elmo, com cinco raios à frente e uma gema acesa em cada um."""
    hoop(p, "hazard", ID, SKULL, 1.6520, 1.6760, 0.0190, 0.0160, 0.0040, 52)
    for deg, tall, wide in ((-90, 0.1240, 0.0270), (-58, 0.0900, 0.0230), (-122, 0.0900, 0.0230), (-22, 0.0660, 0.0200), (202, 0.0660, 0.0200)):
        q, n = SKULL.point(deg, 1.6640, 0.0180), SKULL.normal(deg, 1.6400)
        n = Vector((n.x, 0, n.z)).normalized()
        m = facing(q, (n + Y * -0.10).normalized())
        gem(p, "hazard", m, [(-wide, -0.0100, -0.0040), (wide, -0.0100, -0.0040), (-wide * 0.8, -0.0100, 0.0100), (wide * 0.8, -0.0100, 0.0100), (-wide, 0.0180, -0.0040), (wide, 0.0180, -0.0040), (0, tall, 0.0), (0, 0.0200, 0.0140)], 0.0020)
        gem(p, "glow", sub(m, 0, 0.0060, 0.0120), [(-0.0100, 0, 0), (0.0100, 0, 0), (0, 0.0150, 0), (0, -0.0130, 0), (0, 0, 0.0070)], 0.0008)
    hub = facing((0, 1.6020, -0.0500), (0, 0.05, 1))         # na nuca, o sol que a garra tapou
    mtube(p, "hazard", sub(hub, 0, 0, 0.0080) @ FLAT, 0.0560, 0.0240, 30, bevel=0.005)
    star(p, "hazard", sub(hub, 0, 0, 0.0120), 0.0540, 0.0880, 0.0740, 12, 9.0, 0.0100)
    dome(p, "glow", sub(hub, 0, 0, 0.0190) @ FLAT, 0.0340, 0.0120, 24)


def mark(p, m, size):
    """Na fivela, o sol."""
    star(p, "hazard", m, size * 0.50, size * 1.18, size * 0.94, 12, 11.0, 0.0044)
    dome(p, "glow", sub(m, 0, 0, -0.0010) @ FLAT, size * 0.54, 0.0070, 20)


def cloth(p, point, width, length, tip, border=0.0110, sun=None, folds=2.4, nu=30, nv=12):
    """Uma bandeira: `point(s, v, lift)` dá a superfície (`s` ao largo, `v` a distância ao cimo), acaba em bico de `tip`,
    debruada a ouro e com um sol no meio."""
    end = lambda s: length + tip * (1 - abs(2 * s - 1))
    skin(p, "label", ID, lambda s, t: point(s, end(s) * t, 0.0), (0, 0, -1) if sun is None else sun[3], 0.0050, 0.0008, nu, nv)
    face = (0, 0, -1) if sun is None else sun[3]
    e = border / width
    skin(p, "hazard", ID, lambda s, t: point(s, end(s) - border * (1 - t) * 1.6, 0.0014), face, 0.0030, 0.0005, nu, 1)
    for s0, s1 in ((0.0, e), (1 - e, 1.0)):
        skin(p, "hazard", ID, lambda s, t, s0=s0, s1=s1: point(lerp(s0, s1, s), end(lerp(s0, s1, s)) * t, 0.0014), face, 0.0030, 0.0005, 1, nv)
    if sun:
        v0, r_, _n, out = sun
        polar = lambda rr, a: point(0.5 + rr * math.cos(a) / width, v0 - rr * math.sin(a), 0.0014)
        oval(p, "hazard", ID, lambda x, y: point(0.5 + r_ * 0.44 * x / width, v0 - r_ * 0.44 * y, 0.0014), out, round_edge(2.0), 0.0030, 0.0005, 20, 2)
        for k in range(12):
            a = math.tau * k / 12
            skin(p, "hazard", ID, lambda s, t, a=a, k=k: polar(lerp(r_ * 0.54, r_ * (1.0 if k % 2 else 0.84), t), a + (s - 0.5) * 0.42 * (1 - 0.94 * t)), out, 0.0030, 0.0003, 2, 3)


def rag(p):
    """A mesma bandeira que em MAGNUS é um farrapo, ainda sã."""
    ox, top, oz, wide = -0.1060, 0.8640, -0.2260, 0.1760

    def point(s, v, lift):
        t = v / 0.34
        fold = 0.0060 * math.sin(math.tau * 2.0 * s + 0.8) * (0.3 + t)
        return Vector((ox + (s - 0.5) * wide, top - v, oz - 0.030 * t - fold - lift))
    cloth(p, point, wide, 0.2900, 0.0560, sun=(0.1500, 0.0600, None, (0, 0, -1)))
    slab(p, "hazard", T(ox, top + 0.0040, oz + 0.0020), (wide + 0.0200, 0.0240, 0.0320), 0.0060)


def locks(p):
    """Em vez dos cadeados e das correntes: o sol da equipa nas costas e a capa, em duas bandeiras."""
    m = facing((0, 1.3300, 0.3520), (0, 0.06, 1))
    mtube(p, "hazard", sub(m, 0, 0, 0.0020) @ FLAT, 0.0720, 0.0200, 36, bevel=0.004)
    star(p, "hazard", sub(m, 0, 0, 0.0060), 0.0700, 0.1240, 0.1020, 16, 8.4, 0.0120)
    dome(p, "glow", sub(m, 0, 0, 0.0110) @ FLAT, 0.0440, 0.0160, 28)
    for s in (-1, 1):
        a, b = Vector((s * 0.1500, 1.5060, 0.3000)), Vector((s * 0.4500, 1.4900, 0.2300))
        along = b - a

        def point(u, v, lift, s=s, a=a, along=along):
            t = v / 0.80
            q = a.lerp(b, u) if s > 0 else a.lerp(Vector((-0.4500, 1.4900, 0.2300)), u)
            fold = 0.0110 * math.sin(math.tau * 2.6 * u + 0.6) * (0.25 + t)
            return Vector((q.x + s * 0.0500 * t * (u - 0.35), q.y - v, q.z + 0.1000 * math.sin(math.pi * 0.62 * min(1.0, t)) + fold + lift))
        cloth(p, point, along.length, 0.6600, 0.1000, 0.0150, (0.3700, 0.0900, None, (0, 0, 1)), nu=36, nv=16)
        stem(p, "hazard", [a + Vector((-s * 0.0140, 0.004, -0.004)), a.lerp(b, 0.5) + Vector((0, 0.010, 0.0)), b + Vector((s * 0.0140, 0.004, -0.004))], 0.0130, 0.0130, 12)
        for q in (a, b):
            n = (q - Vector((0, 1.40, 0))).normalized()
            c = facing(q + Vector((0, 0.004, 0.014)), (n.x * 0.3, 0.2, 1))
            star(p, "hazard", c, 0.0180, 0.0360, 0.0290, 10, 13.0, 0.0080)
            dome(p, "glow", c @ FLAT, 0.0190, 0.0110, 18)


def chips(p, M, side):
    """Nas ombreiras, em vez dos golpes, um sol em relevo."""
    c = (-46, 0.0160)
    on = lambda x, y, lift: PAULDRON.point(c[0] + 300 * x, c[1] + y, lift)
    oval(p, "hazard", M, lambda x, y: on(0.0270 * x, 0.0270 * y, 0.0050), Vector((0.02, 0, 0)), round_edge(2.0), 0.0080, 0.0020, 22, 3)
    for k in range(12):
        a = math.tau * k / 12
        far = 0.0760 if k % 2 else 0.0600
        skin(p, "hazard", M, lambda s, t, a=a, far=far: on(lerp(0.0350, far, t) * math.cos(a + (s - 0.5) * 0.40 * (1 - 0.94 * t)), lerp(0.0350, far, t) * math.sin(a + (s - 0.5) * 0.40 * (1 - 0.94 * t)), 0.0040),
             Vector((0.02, 0, 0)), 0.0060, 0.0010, 2, 4)


def shackle(p, F):
    """Em vez da grilheta, uma pulseira de ouro com três gemas."""
    v = mg.CUFF_V + 0.0660
    hoop(p, "hazard", F, mg.FORE, v - 0.0160, v + 0.0160, 0.0160, 0.0240, 0.0060)
    for a in (-45, 0, 45):
        q = F @ frame(mg.FORE.point(a, v, 0.0170), mg.FORE.normal(a, v))
        gem(p, "glow", q, [(-0.0140, 0, 0), (0.0140, 0, 0), (0, 0, 0.0100), (0, 0, -0.0100), (0, 0.0090, 0)], 0.0010)


NUMBER = "rust"
CHANGED = ("NUMBER", "emblem", "scars", "halo", "mouth", "preview_face", "memory", "grip", "mark", "rag", "locks", "chips", "shackle")


@contextmanager
def dressed():
    """O MAGNUS com as peças desta versão no lugar das que o ECLIPSE lhe pôs."""
    saved = {name: getattr(mg, name) for name in CHANGED}
    for name in CHANGED:
        setattr(mg, name, globals()[name])
    try:
        yield mg
    finally:
        for name, fn in saved.items():
            setattr(mg, name, fn)


def build_body(model, face_role="face"):
    with dressed():
        mg.build_body(model, face_role)


CLOSE_UPS = mg.CLOSE_UPS

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
