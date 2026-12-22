"""GANCHO alto: o corsário das rotas no corpo do BIT novo (uma proposta que ficou de lado; o GANCHO novo é gancho_novo.py).

    python3 tools/blender/gancho_alto.py estudio <pasta>        # frente, costas e 3/4 (Cycles)
    python3 tools/blender/gancho_alto.py perto <pasta> [nomes]  # grandes planos (PERTO_PX: lado)
    python3 tools/blender/gancho_alto.py ancora <pasta>         # o braço em canhão e em âncora
    python3 tools/blender/gancho_alto.py trio <pasta>           # GANCHO de sempre, GANCHO novo e BIT novo
    python3 tools/blender/gancho_alto.py blend <saída.blend>

O corpo é o do BIT novo (tools/blender/bit_novo.py): as ancas à mesma altura (1,12 m), as pernas
compridas e esguias e os braços compridos. Sem cabeça, como o GANCHO de sempre: o olho está na
vigia da cúpula, por cima da pipa.

As peças são as do GANCHO v3 (tools/blender/gancho_pirate.py), todas, desenhadas pelas mesmas
funções através de uma semelhança (escala uniforme e deslocação) que as põe no tamanho e no sítio
do corpo novo (`Xf`):
- a pipa (aduelas, arcos com cravos, a vigia do núcleo, a espicha, o batoque, o talabarte com a
  fivela, o «07» e a etiqueta), a cúpula com a vigia do olho, o bico, os cubos e a luneta, e a
  capa de placas na verga com os braços da verga;
- o cabrestante da cintura e o baú do tesouro da bacia;
- os suportes dos ombros (munhão com capa e chaveta, pescoço de cisne, pino) e as dragonas;
- os braços de casaca com a corda-tendão e a roldana, o cotovelo de eixo de carreta, a manga com
  o canhão de lona e os botões, a mão de luva;
- o antebraço-canhão com todas as peças que se fazem âncora (rig "gancho2", pista "anchor").
As pernas são mais compridas: a forquilha da anca, o garfo e o eixo do joelho, o canhão da bota, o
molinete, a dobradiça de leme do tornozelo e o pé vão inteiros (escala uniforme); a coxa (calções,
liga, talha) e o cano da bota (correias, cordas-tendões) esticam-se até às juntas novas.
"""
import math
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
from mathutils import Matrix, Quaternion, Vector  # noqa: E402

import robot_kit as rk  # noqa: E402
import mech_kit as mk  # noqa: E402
import gancho_pirate as gp  # noqa: E402
import bit_novo as bn  # noqa: E402
from mech_cast import G_CHEST, arc_tube, ball, profile_radius, rev_panel  # noqa: E402
from mech_kit import axis_frame, frame, mbox, mring, mtube, plane, sub  # noqa: E402
from mech_parts import T  # noqa: E402

if mk.HEADS is None:
    mk.HEADS = {}

PALETTE = {"shell": "c2472e", "trim": "e0d4bb", "dark": "2a2426", "metal": "c29a52", "glow": "ffcf5a",
           "rubber": "17151a", "team": "2f9fc4", "hazard": "f2c230", "label": "e8e4da", "screen": "0b0a0c"}
EYES = "ffd36a"


class Xf:
    """Uma peça vista através de uma semelhança: as funções do GANCHO v3 desenham nela as peças de
    sempre, já no tamanho e no sítio do corpo novo."""

    def __init__(self, part, m, zones=True):
        self.part, self.m, self.zones = part, m, zones

    def add(self, role, bm, matrix):
        self.part.add(role, bm, self.m @ matrix)

    def screen(self, at, size, bulge=0.02, rot=(0, 0, 0)):
        rk.Part.screen(self, at, size, bulge, rot)

    @property
    def zone(self):
        return self.part.zone if self.zones else None

    @zone.setter
    def zone(self, value):
        if self.zones:     # nos renders a perna fica inteira; no jogo é cortada por zonas
            self.part.zone = value


def sim(new, old, k):
    """A semelhança que leva o ponto `old` (GANCHO v3) a `new` e escala tudo `k` à volta dele."""
    return T(*Vector(new)) @ Matrix.Scale(k, 4) @ T(*(-Vector(old)))


def xf(p, new, old, k):
    return Xf(p, sim(new, old, k))


# ======================================================================================
# O corpo novo
# ======================================================================================
K_CHEST, K_CAP, K_CASK = 0.88, 0.8, 0.82      # baú, cabrestante, pipa (com a cúpula e a capa)
K_SH, K_ARM, K_GUN = 0.82, 0.84, 0.88          # ombros, braços, antebraço-canhão
KL, KF = 0.9, 0.92                             # pernas (espessuras) e pé/tornozelo

HIP = Vector((0.19 * K_CHEST, 1.12, 0.0))      # as ancas debaixo dos casquilhos do baú
M_CHEST = sim((0, HIP.y, 0), (0, gp.HIP.y, 0), K_CHEST)
CHEST_TOP = HIP.y + (gp.CHEST_Y[1] - gp.HIP.y) * K_CHEST
M_CAP = sim((0, CHEST_TOP, 0), (0, gp.CAPSTAN_Y[0], 0), K_CAP)
CAP_TOP = CHEST_TOP + (gp.CAPSTAN_Y[1] - gp.CAPSTAN_Y[0]) * K_CAP
_LID = G_CHEST.y - gp.G_CASK[1] * math.sin(math.radians(gp.G_CASK_LAT))     # o tampo de baixo da pipa v3
CASK = Vector((0.0, CAP_TOP + (_LID - gp.CAPSTAN_Y[1]) * K_CAP + (G_CHEST.y - _LID) * K_CASK, 0.015))
M_CASK = sim(CASK, G_CHEST, K_CASK)


def shoulder_m(side):
    """O ombro: o munhão no sítio onde a pipa nova o leva (a mesma folga para fora da aduela)."""
    old = Vector((side * 0.35, gp.SHOULDER_Y, 0.01))
    hub_v3 = M_CASK @ old
    rim = gp.G_CASK[0] * math.sqrt(1 - ((gp.SHOULDER_Y - G_CHEST.y) / gp.G_CASK[1]) ** 2)
    new = Vector((side * (rim * K_CASK + (0.35 - rim) * K_SH), hub_v3.y, 0.008))
    return sim(new, old, K_SH)


PIN = {s: shoulder_m(s) @ gp.arm_pin(s) for s in (-1, 1)}
E_L = PIN[-1] + Vector((-0.025, -0.255, 0.01))
W_L = E_L + Vector((-0.025, -0.28, -0.09))
E_R = PIN[1] + Vector((0.025, -0.255, -0.03))
M_GUN = sim(E_R, gp.E_R, K_GUN)

# As pernas: as do BIT novo, compridas e direitas (anca na origem do espaço da perna).
KNEE_Y = -0.425
GROUND = -HIP.y
ANKLE_Y = GROUND + (gp.ANKLE_Y + gp.HIP.y) * KF
TOE = (ANKLE_Y + (gp.TOE_Y - gp.ANKLE_Y) * KF, gp.TOE_Z * KF)


# ======================================================================================
# Tronco, ombros e braços: as peças do GANCHO v3 no corpo novo
# ======================================================================================
def torso(p):
    """O baú da bacia, o cabrestante, a pipa com a capa e a cúpula com o olho."""
    gp.treasure_chest(Xf(p, M_CHEST))
    gp.capstan(Xf(p, M_CAP))
    gp.pirate_cask(Xf(p, M_CASK))
    keep = gp.pirate_torso
    gp.pirate_torso = lambda q, negro=False: None
    try:
        gp.pirate_hull(Xf(p, M_CASK))
    finally:
        gp.pirate_torso = keep


def head_metrics():
    """O topo e o centro do olho (para o jogo), como o pirate_hull os mede, no corpo novo."""
    eye_y = gp.GH_C.y + 0.1
    top = gp.GH_C.y + gp.GH_R + 0.04
    return (M_CASK @ Vector((0, top, 0))).y, (M_CASK @ Vector((0, eye_y, 0))).y


def shoulders(p):
    for side in (-1, 1):
        q = Xf(p, shoulder_m(side))
        gp.shoulder_mount(q, side)
        gp.epaulette(q, side)


def upper_arm(p, side, elbow):
    """O braço de casaca do v3, do pino do ombro ao cotovelo novo (mais comprido)."""
    old = gp.arm_pin(side)
    virtual = old + (elbow - PIN[side]) / K_ARM
    gp.pirate_upper_arm(xf(p, PIN[side], old, K_ARM), side, virtual)


def left_forearm(p):
    keep = gp.W_L
    gp.W_L = gp.E_L + (W_L - E_L) / K_ARM
    try:
        gp.left_forearm(xf(p, E_L, gp.E_L, K_ARM))
    finally:
        gp.W_L = keep


def arms_static(p):
    upper_arm(p, -1, E_L)
    upper_arm(p, 1, E_R)
    left_forearm(p)


def _key_at(keys, t):
    if t <= keys[0][0]:
        return keys[0], keys[0], 0.0
    for k0, k1 in zip(keys, keys[1:]):
        if t <= k1[0]:
            span = k1[0] - k0[0]
            return k0, k1, (t - k0[0]) / span if span > 0 else 1.0
    return keys[-1], keys[-1], 0.0


def piece_matrices(t):
    """A matriz de cada peça do braço-canhão no instante `t` da pista "anchor" (espaço do v3)."""
    rot = gp.FR.to_3x3()
    local = {}
    for pc in gp.PIECES:
        k0, k1, f = _key_at(pc["keys"], t)
        off = (rot @ Vector(k0[1])).lerp(rot @ Vector(k1[1]), f)
        q0 = Quaternion((rot @ Vector(k0[2])).normalized(), math.radians(k0[3]))
        q1 = Quaternion((rot @ Vector(k1[2])).normalized(), math.radians(k1[3]))
        pivot = gp._f(*pc["pivot"])
        local[pc["name"]] = T(*(pivot + off)) @ q0.slerp(q1, f).to_matrix().to_4x4() @ T(*(-pivot))
    out = {}

    def world(name):
        if name in out:
            return out[name]
        pc = next(c for c in gp.PIECES if c["name"] == name)
        parent = pc["parent"]
        m = (Matrix.Identity(4) if parent == "Arm" else world(parent)) @ local[name]
        out[name] = m
        return m
    for pc in gp.PIECES:
        world(pc["name"])
    return out


def right_arm(p, t=0.0):
    """O antebraço-canhão e as peças da âncora, no instante `t` (0 = canhão, 1 = âncora)."""
    mats = piece_matrices(t)
    for pc in gp.PIECES:
        show = pc["show"]
        if show and not (show[0] <= t <= show[1]):
            continue
        pc["fn"](Xf(p, M_GUN @ mats[pc["name"]]))


# ======================================================================================
# Pernas: as peças do GANCHO v3 nas pernas compridas do BIT novo
# ======================================================================================
def hip_fork_v3(p, out):
    """gancho_pirate.leg_thigh: a forquilha da anca (haste, colar, travessa, garfo, munhões e a
    culatra da coxa), como no v3."""
    mtube(p, "metal", T(0, 0.075, 0), 0.025, 0.07, 14)
    mring(p, "metal", T(0, 0.044, 0), 0.034, 0.009, 16, 5)
    mbox(p, "dark", T(0, 0.03, 0), (0.175, 0.026, 0.09), 0.01)
    for k in (-1, 1):
        cx = k * 0.075
        mbox(p, "dark", T(cx, 0.012, 0), (0.022, 0.045, 0.09), 0.008)
        mtube(p, "dark", axis_frame((cx, 0, 0), "x"), 0.046, 0.022, 18)
        gp.trunnion_cap(p, (cx + k * 0.016, 0, 0), k, 0.031)
    mtube(p, "metal", axis_frame((0, 0, 0), "x"), 0.022, 0.2, 12)
    for k in (-1, 1):
        mk.dome(p, "metal", axis_frame((k * 0.101, 0, 0), "x" if k > 0 else "-x"), 0.022, 0.012, 12, 3)
    mtube(p, "dark", axis_frame((0, 0, 0), "x"), 0.05, 0.126, 20, bevel=0.006)
    for k in (-1, 1):
        mring(p, "metal", axis_frame((k * 0.046, 0, 0), "x"), 0.051, 0.0065, 20, 5)
    mtube(p, "dark", frame((0, -0.004, 0.06), (0, 0, 1)), 0.016, 0.026, 10)
    ball(p, "metal", (0, -0.004, 0.079), 0.017, 10)


def windlass_v3(p, out):
    """O molinete de roquete por fora da coxa (tambor, roquete, lingueta e manivela), como no v3."""
    ox = "x" if out > 0 else "-x"
    wx = out * 0.124
    mbox(p, "dark", T(out * 0.102, -0.13, 0.03), (0.024, 0.07, 0.06), 0.008, 1)
    drum = axis_frame((wx, -0.13, 0.03), ox)
    mtube(p, "dark", drum, 0.02, 0.034, 12)
    for v in (-0.009, 0.009):
        mring(p, "trim", sub(drum, 0, v, 0), 0.022, 0.006, 12, 5)
    gp.ratchet(p, sub(drum, 0, 0.022, 0), 0.03, 10, 0.009)
    crank = sub(drum, 0, 0.034, 0)
    mbox(p, "metal", sub(crank, 0.024, 0, 0), (0.05, 0.008, 0.012), 0.002, 1)
    mtube(p, "dark", sub(crank, 0.048, 0.012, 0), 0.007, 0.024, 8)


def knee_fork_v3(p):
    """O garfo do joelho: as duas faces da verga, redondas no eixo."""
    for k in (-1, 1):
        cx = k * 0.074
        mbox(p, "dark", T(cx, gp.KNEE_Y + 0.042, 0.0), (0.022, 0.085, 0.092), 0.008)
        mtube(p, "dark", axis_frame((cx, gp.KNEE_Y, 0), "x"), 0.048, 0.022, 18)


def boot_cuff_v3(p, out):
    """O canhão da bota: abre em sino por cima do joelho, com a borda enrolada e as tachas."""
    K = gp.KNEE_Y
    cuff_lo = gp._mir(out, (-206, 26))
    cuff = [(K - 0.045, 0.1), (K - 0.01, 0.112), (K + 0.025, 0.124), (K + 0.046, 0.13)]
    rev_panel(p, "shell", T(0, 0, 0.004), cuff, (K - 0.045, K + 0.046), cuff_lo, 0.016, (20, 5))
    arc_tube(p, "trim", T(0, K + 0.046, 0.004), 0.131, 0.0095, cuff_lo[0], cuff_lo[1], 22, 6)
    mring(p, "rubber", T(0, K - 0.045, 0.006), 0.1, 0.008, 22, 4)
    for i in range(7):
        lon = cuff_lo[0] + (cuff_lo[1] - cuff_lo[0]) * (i + 0.5) / 7
        a = math.radians(lon)
        gp.rivet(p, (0.119 * math.cos(a), K + 0.012, 0.004 + 0.119 * math.sin(a)), (math.cos(a), -0.3, math.sin(a)), 0.0055)


def gudgeons_v3(p):
    """As fêmeas da dobradiça de leme do tornozelo (cintas de ferro com olhal)."""
    A = gp.ANKLE_Y
    mring(p, "dark", T(0, A + 0.036, 0.006), 0.085, 0.01, 22, 5)
    for k in (-1, 1):
        cx = k * 0.066
        mbox(p, "dark", T(cx, A + 0.046, 0.0), (0.013, 0.08, 0.034), 0.004)
        mtube(p, "dark", axis_frame((cx, A, 0), "x"), 0.028, 0.014, 16)
        for y in (0.03, 0.062):
            gp.rivet(p, (cx + k * 0.007, A + y, 0.0), (k, 0, 0), 0.0055)


def foot_v3(p):
    """O macho da dobradiça, a madre do pé e a bota (sola com cravos, salto, gáspea, correia com a
    fivela grande, contraforte), como no v3."""
    A = gp.ANKLE_Y
    ground = -gp.HIP.y
    ankle = Vector((0, A, 0))
    mtube(p, "dark", axis_frame(ankle, "x"), 0.033, 0.104, 16, bevel=0.004)
    for k in (-1, 1):
        mring(p, "metal", axis_frame((k * 0.036, A, 0), "x"), 0.034, 0.006, 16, 4)
    mtube(p, "metal", axis_frame(ankle, "x"), 0.012, 0.165, 8)
    for k in (-1, 1):
        mk.dome(p, "metal", axis_frame((k * 0.0825, A, 0), "x" if k > 0 else "-x"), 0.017, 0.01, 10, 3)
    mbox(p, "dark", T(0, (A + ground + 0.07) / 2 - 0.01, 0.0), (0.07, A - (ground + 0.07) + 0.01, 0.07), 0.01)
    base = ground + 0.036
    boot = [(0.136, 0.062, 0.042), (0.112, 0.078, 0.058), (0.05, 0.086, 0.066), (-0.03, 0.09, 0.064),
            (-0.11, 0.094, 0.054), (gp.TOE_Z + 0.002, 0.094, 0.05)]
    gp._sole(p, ground, [(0.112, gp.TOE_Z + 0.002), (0.112, -0.1), (0.104, 0.06), (0.09, 0.122), (0.07, 0.138),
                         (-0.07, 0.138), (-0.09, 0.122), (-0.104, 0.06), (-0.112, -0.1), (-0.112, gp.TOE_Z + 0.002)])
    mbox(p, "dark", T(0, ground + 0.042, 0.083), (0.15, 0.024, 0.1), 0.008, 1)
    gp.loft(p, "shell", T(0, 0, 0), [(z, w, h, base) for z, w, h in boot])
    gp.loft(p, "rubber", T(0, 0, 0), [(-0.092, 0.095, 0.071, base - 0.002), (-0.058, 0.094, 0.072, base - 0.002)])
    mbox(p, "shell", sub(T(0, base + 0.074, -0.03), rot=(-28, 0, 0)), (0.07, 0.012, 0.07), 0.006, 1)
    gp.buckle(p, plane((0, base + 0.075, -0.076), (0, 1, -0.15), (1, 0, 0)), 0.066, 0.05, 0.008)
    for k in (-1, 1):
        gp.rivet(p, (k * 0.077, base + 0.032, 0.1), (k, 0, 0.3), 0.006)
    mbox(p, "dark", T(0, base + 0.026, 0.139), (0.012, 0.04, 0.006), 0.002, 1)


def toe_v3(p):
    """A ponta da bota com a biqueira quadrada de latão, a sola da frente e a charneira."""
    ground = -gp.HIP.y
    base = ground + 0.036
    tz = gp.TOE_Z
    toe = [(tz - 0.002, 0.094, 0.05), (-0.19, 0.094, 0.046), (-0.25, 0.09, 0.04), (-0.278, 0.084, 0.036),
           (-0.294, 0.074, 0.032)]
    gp._sole(p, ground, [(-0.08, -0.302), (0.08, -0.302), (0.1, -0.29), (0.108, -0.25), (0.111, tz - 0.002),
                         (-0.111, tz - 0.002), (-0.108, -0.25), (-0.1, -0.29)])
    gp.loft(p, "shell", T(0, 0, 0), [(z, w, h, base) for z, w, h in toe])
    cap = toe[-3:]
    gp.loft(p, "metal", T(0, 0, 0), [(z - (0.005 if i == len(cap) - 1 else 0.0), w + 0.005, h + 0.005, base - 0.001)
                                     for i, (z, w, h) in enumerate(cap)])
    gp.loft(p, "metal", T(0, 0, 0), [(tz - 0.006, 0.097, 0.053, base - 0.001), (tz - 0.016, 0.097, 0.052, base - 0.001)])
    mtube(p, "metal", axis_frame((0, gp.TOE_Y, tz), "x"), 0.009, 0.232, 8)
    for k in (-1, 1):
        mk.dome(p, "metal", axis_frame((k * 0.116, gp.TOE_Y, tz), "x" if k > 0 else "-x"), 0.012, 0.007, 8, 2)


def _yt(v):
    """Uma altura da coxa do v3 (entre a anca e o joelho) na coxa nova, mais comprida."""
    a0, a1 = -0.052, gp.KNEE_Y + 0.06
    b0, b1 = -0.052 * KL, KNEE_Y + 0.06 * KL
    return b0 + (v - a0) * (b1 - b0) / (a1 - a0)


def _ys(v):
    """Uma altura do cano da bota do v3 (entre o joelho e o tornozelo) no cano novo."""
    a0, a1 = gp.KNEE_Y - 0.035, gp.ANKLE_Y + 0.07
    b0, b1 = KNEE_Y - 0.035 * KL, ANKLE_Y + 0.07 * KF
    return b0 + (v - a0) * (b1 - b0) / (a1 - a0)


def leg(p, out):
    """A perna do GANCHO no espaço da perna (pivô da anca na origem, chão em y = -1,12); `out` é o
    lado de fora (+1 direita, -1 esquerda). As zonas mandam cada troço inteiro para a coxa, a
    canela, o pé ou os dedos (o jogo corta a perna no joelho, no tornozelo e na charneira)."""
    import mech_parts
    mech_parts.LAST_KNEE = KNEE_Y
    mech_parts.LAST_ANKLE = ANKLE_Y
    mech_parts.LAST_TOE = TOE
    k = KL
    with gp.zone(p, "_thigh"):
        hip_fork_v3(xf(p, (0, 0, 0), (0, 0, 0), k), out)
        # A coxa: a verga escura e os calções de lona (três panos e a costura de trás), compridos.
        top, bottom = -0.05 * k, KNEE_Y + 0.068 * k
        mbox(p, "dark", T(0, (top + bottom) / 2, 0.0), (0.104 * k, top - bottom, 0.096 * k), 0.016 * k, taper=(1.08, 1.06))
        prof = [(KNEE_Y + 0.06 * k, 0.088 * k), (_yt(-0.16), 0.098 * k), (_yt(-0.1), 0.1 * k), (-0.052 * k, 0.09 * k)]
        for lo in ((-140, -40), gp._mir(out, (-32, 32)), gp._mir(out, (40, 80)), gp._mir(out, (148, 212))):
            rev_panel(p, "trim", T(0, 0, 0), prof, (KNEE_Y + 0.06 * k, -0.052 * k), lo, 0.022 * k, (8, 10), gap=0.008 * k)
        outer = gp._mir(out, (-32, 32))
        for lon in (outer[0] + 5, outer[1] - 5):
            a = math.radians(lon)
            for v in (-0.07, -0.1, -0.13, -0.16, -0.185):
                y = _yt(v)
                r = profile_radius(prof, y) + 0.001
                gp.rivet(p, (r * math.cos(a), y, r * math.sin(a)), (math.cos(a), 0, math.sin(a)), 0.006 * k)
        # A liga e o laço na cor da equipa, por fora.
        mring(p, "rubber", T(0, KNEE_Y + 0.062 * k, 0), 0.09 * k, 0.009 * k, 22, 5)
        bow = Vector((out * 0.094 * k, KNEE_Y + 0.064 * k, -0.02 * k))
        for s in (-1, 1):
            mring(p, "team", frame(bow + Vector((0, 0.0, s * 0.022 * k)), (1, 0, 0), front=(0, 0, s)) @
                  Matrix.Diagonal((1.0, 1.0, 1.6, 1.0)), 0.014 * k, 0.0045 * k, 10, 4)
            mbox(p, "team", sub(T(*(bow + Vector((out * 0.004 * k, -0.03 * k, s * 0.012 * k)))), rot=(s * 12, 0, 0)),
                 (0.006 * k, 0.05 * k, 0.012 * k), 0.002, 1)
        ball(p, "team", bow + Vector((out * 0.004 * k, 0, 0)), 0.009 * k, 8)
        # A talha do joelho atrás da coxa (mais comprida) e o chicote para o molinete.
        mring(p, "metal", frame((0, 0.03 * k, 0.052 * k), (1, 0, 0)), 0.011 * k, 0.004 * k, 10, 4)
        up = Vector((0, -0.03 * k, 0.082 * k))
        low = Vector((0, _yt(-0.158), 0.082 * k))
        gp.block(p, frame(up, (0, 1, 0), front=(0, 0, -1)), 0.06 * k, 0.04 * k, 0.03 * k)
        gp.block(p, frame(low, (0, -1, 0), front=(0, 0, -1)), 0.06 * k, 0.04 * k, 0.03 * k)
        for u in (-0.011, 0.0, 0.011):
            gp.rope(p, [up + Vector((u * k, -0.02 * k, 0.0)), low + Vector((u * k, 0.02 * k, 0.0))], 0.0045 * k, per=12, ends=False)
        mbox(p, "dark", T(0, KNEE_Y + 0.072 * k, 0.058 * k), (0.06 * k, 0.03 * k, 0.03 * k), 0.006 * k, 1)
        mring(p, "metal", frame((0, KNEE_Y + 0.098 * k, 0.074 * k), (1, 0, 0)), 0.011 * k, 0.004 * k, 10, 4)
        wy = _yt(-0.13)
        windlass_v3(xf(p, (0, wy, 0), (0, -0.13, 0), k), out)
        wx = out * 0.124 * k
        gp.rope(p, [low + Vector((0.0, 0.0, 0.025 * k)), Vector((out * 0.07 * k, low.y - 0.012, 0.07 * k)),
                    Vector((wx - out * 0.01 * k, wy, 0.05 * k))], 0.0045 * k, ends=False)
        knee_fork_v3(xf(p, (0, KNEE_Y, 0), (0, gp.KNEE_Y, 0), k))

    with gp.zone(p, "_shin"):
        gp.leg_knee(xf(p, (0, KNEE_Y, 0), (0, gp.KNEE_Y, 0), k))
        # A canela: a estrutura escura e o cano alto da bota por cima, comprido.
        a, b = KNEE_Y - 0.04 * k, ANKLE_Y + 0.04 * KF
        mbox(p, "dark", T(0, (a + b) / 2, 0.012 * k), (0.088 * k, a - b, 0.08 * k), 0.014 * k)
        shaft = [(ANKLE_Y + 0.03 * KF, 0.074 * k), (ANKLE_Y + 0.07 * KF, 0.08 * k), (_ys(-0.41), 0.094 * k),
                 (_ys(-0.35), 0.099 * k), (KNEE_Y - 0.035 * k, 0.1 * k)]
        back = gp._mir(out, (-248, 66))
        rev_panel(p, "shell", T(0, 0, 0.006 * k), shaft, (shaft[0][0], shaft[-1][0]), back, 0.022 * k, (22, 12))
        boot_cuff_v3(xf(p, (0, KNEE_Y, 0), (0, gp.KNEE_Y, 0), k), out)
        # As correias com fivela no lado de fora: três, porque o cano é o dobro do do v3.
        for f in (0.3, 0.53, 0.76):
            y = KNEE_Y + (ANKLE_Y - KNEE_Y) * f
            r = profile_radius(shaft, y) - 0.004 * k
            gp.strap_ring(p, (0, y, 0.006 * k), r, back, 0.024 * k, thick=0.008 * k)
            gp.buckle(p, plane((out * (r + 0.012 * k), y, 0.006 * k), (out, 0, 0), (0, 0, -out)), 0.04 * k, 0.032 * k, 0.006 * k)
        # Na fenda de trás: as duas cordas-tendões do joelho ao calcanhar, com o passa-cabos.
        for u in (-0.022, 0.022):
            gp.rope(p, [(u * k, KNEE_Y - 0.05 * k, 0.062 * k), (u * 1.2 * k, _ys(-0.4), 0.08 * k),
                        (u * k, ANKLE_Y + 0.045 * KF, 0.066 * k)], 0.0062 * k, per=12)
        mbox(p, "metal", T(0, _ys(-0.4), 0.09 * k), (0.07 * k, 0.016 * k, 0.014 * k), 0.004 * k, 1)
        gudgeons_v3(xf(p, (0, ANKLE_Y, 0), (0, gp.ANKLE_Y, 0), KF))

    with gp.zone(p, "_foot"):
        foot_v3(xf(p, (0, ANKLE_Y, 0), (0, gp.ANKLE_Y, 0), KF))
    with gp.zone(p, "_toe"):
        toe_v3(xf(p, (0, ANKLE_Y, 0), (0, gp.ANKLE_Y, 0), KF))


# ======================================================================================
# O GANCHO de sempre (para comparar), com as mesmas funções e sem semelhança
# ======================================================================================
def build_old(model, t=0.0):
    gp.pirate_hull(model.part("v3_tronco", None))
    gp.pirate_shoulders(model.part("v3_ombros", None))
    gp.pirate_arms_static(model.part("v3_bracos", None))
    mats = piece_matrices(t)
    p = model.part("v3_canhao", None)
    for pc in gp.PIECES:
        show = pc["show"]
        if not show or show[0] <= t <= show[1]:
            pc["fn"](Xf(p, mats[pc["name"]]))
    for side in (-1, 1):
        q = model.part(f"v3_perna{side}", None)
        gp.gancho_leg(Xf(q, T(side * gp.HIP.x, gp.HIP.y, gp.HIP.z), zones=False), side)


def build_new(model, t=0.0):
    torso(model.part("tronco", None))
    shoulders(model.part("ombros", None))
    arms_static(model.part("bracos", None))
    right_arm(model.part("canhao", None), t)
    for side in (-1, 1):
        q = model.part(f"perna{side}", None)
        leg(Xf(q, T(side * HIP.x, HIP.y, HIP.z), zones=False), side)


# ======================================================================================
# Renders
# ======================================================================================
def eye_image(size=256):
    """O olho da vigia: um anel dourado com a pupila e a sobrancelha (o "single" do jogo)."""
    import numpy as np
    yy, xx = np.mgrid[0:size, 0:size]
    u = (xx + 0.5) / size - 0.5
    v = (yy + 0.5) / size - 0.5
    r = np.hypot(u, v + 0.03)
    ring = np.clip(1.0 - np.abs(r - 0.2) / 0.045, 0, 1)
    pupil = np.clip(1.0 - (np.hypot(u, v + 0.03) - 0.07) / 0.012, 0, 1)
    ang = np.arctan2(v - 0.0, u)
    rb = np.hypot(u, v + 0.1)
    brow = np.clip(1.0 - np.abs(rb - 0.4) / 0.03, 0, 1) * ((ang > 0.5) & (ang < 2.6))
    a = np.clip(np.maximum(np.maximum(ring, pupil), brow) * 1.6, 0, 1)
    col = np.array(rk.hex_rgb(EYES))
    img = np.zeros((size, size, 4), np.float32)
    img[..., :3] = a[..., None] * col * 2.4
    img[..., 3] = 1.0
    im = bpy.data.images.new("olho_gancho", size, size, alpha=False, float_buffer=True)
    im.pixels.foreach_set(img.ravel())
    return im


def eye_material():
    mat = bpy.data.materials.new("olho_gancho")
    mat.use_nodes = True
    nt = mat.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = eye_image()
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.004, 0.004, 0.005, 1)
    bsdf.inputs["Roughness"].default_value = 0.1
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 1.6
    return mat


def make_scene(builders):
    """Uma cena limpa com os robôs pedidos: [(função, dx em Blender X, t)]."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = []
    for fn, dx, t in builders:
        model = bn.Model()
        if fn == "bit":
            bn.build_body(model)
            mats = bn.materials("estudio")
        else:
            fn(model, t)
            mats = bn.materials("estudio", palette=PALETTE)
            mats["screen"] = eye_material()
        for name, bone, p in model.pieces:
            for role in p.meshes:
                mats.setdefault(role, mats["dark"])
        made = bn.make_objects(model, mats)
        for ob in made:
            ob.location.x += dx
        if fn == "bit":
            bn.set_state(made, "solta")
        objs += made
    return objs


def stage(width, height, samples=96):
    scene = bpy.context.scene
    bn.cycles(width, height, samples, transparent=False)
    scene.cycles.use_denoising = True
    scene.view_settings.look = "AgX - Medium High Contrast"
    bn.studio_world(0.55, (0.86, 0.87, 0.88))
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
    floor = bpy.context.active_object
    fm = bpy.data.materials.new("chao")
    fm.use_nodes = True
    fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.82, 0.83, 0.84, 1)
    floor.data.materials.append(fm)
    floor.is_shadow_catcher = True
    return bn.camera(lens=70)


def estudio(outdir):
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    make_scene([(build_new, 0.0, 0.0)])
    cam = stage(900, 1200)
    for name, d in (("frente", (-0.55, 0.12, -0.83)), ("costas", (0.6, 0.15, 0.78)), ("lado", (-1.0, 0.1, -0.12))):
        bn.aim(cam, (0, 1.0, 0), d, dist=7.6)
        bn.shot(out / f"estudio-{name}.png")


def trio(outdir):
    """O GANCHO de sempre, o GANCHO novo e o BIT novo lado a lado, de frente."""
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    make_scene([(build_old, 1.25, 0.0), (build_new, 0.0, 0.0), ("bit", -1.2, 0.0)])
    cam = stage(1800, 1100)
    bn.aim(cam, (0, 1.0, 0), (-0.3, 0.1, -0.95), dist=10.5)
    bn.shot(out / "trio.png")


def ancora(outdir):
    """O braço direito em canhão e em âncora, de perto."""
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    for t in (0.0, 1.0):
        make_scene([(build_new, 0.0, t)])
        cam = stage(1000, 900, 64)
        bn.aim(cam, (0.32, 1.05, -0.45), (0.85, 0.35, -0.4), dist=3.2)
        bn.shot(out / f"ancora-{int(t)}.png")


CLOSE_UPS = (
    ("olho", (0.0, 1.69, -0.08), (0.35, 0.12, -0.93), 1.3),
    ("pipa", (0.0, 1.45, -0.1), (-0.3, 0.05, -0.95), 1.7),
    ("costas", (0.0, 1.3, 0.2), (0.4, 0.12, 0.91), 2.0),
    ("ombro", (0.3, 1.5, 0.0), (0.8, 0.2, -0.55), 1.4),
    ("cintura", (0.0, 1.22, -0.05), (-0.45, 0.1, -0.89), 1.4),
    ("coxa", (0.17, 0.92, 0.0), (0.75, 0.1, -0.65), 1.8),
    ("joelho", (0.17, 0.62, 0.0), (0.55, 0.12, -0.83), 1.7),
    ("bota", (0.17, 0.18, -0.05), (0.62, 0.25, -0.74), 1.4),
)


def perto(outdir, names=(), size=900):
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    make_scene([(build_new, 0.0, 0.0)])
    cam = stage(size, size, 64)
    for name, target, direction, dist in CLOSE_UPS:
        if names and name not in names:
            continue
        bn.aim(cam, target, direction, dist=dist)
        bn.shot(out / f"perto-{name}.png")


def save_blend(path):
    make_scene([(build_new, 0.0, 0.0)])
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(path).resolve()), compress=True)
    print("BLEND", path)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    cmd = args[0] if args else ""
    if cmd == "estudio":
        estudio(args[1])
    elif cmd == "perto":
        perto(args[1], args[2:], int(os.environ.get("PERTO_PX", "900")))
    elif cmd == "ancora":
        ancora(args[1])
    elif cmd == "trio":
        trio(args[1])
    elif cmd == "blend":
        save_blend(args[1])
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
