"""BIT v3: braços a sério. Mãos de cinco dedos e o antebraço direito que se transforma no canhão.

Importado por mech_kit.define_parts (que lhe passa `part`). Coordenadas do Godot, no espaço do
corpo: Y para cima, frente em -Z, direita em +X.

A transformação (no jogo, de t = 0 mão a t = 1 canhão; robots.gd lê art/robots/rigs.json):
  1. os dedos fecham num punho (troca-se a mão aberta pelo punho);
  2. o punho dobra 180° para o lado de dentro do antebraço, à volta de uma charneira vertical,
     movido por um setor dentado na mão e um pinhão no antebraço;
  3. as três pétalas da boca abrem para fora, cada uma na sua charneira;
  4. o cano sai para a frente: uma cremalheira por cima do cano e um pinhão no topo do
     antebraço; as bobinas acendem.
  Ao mesmo tempo o cotovelo sobe do braço caído até à posição de apontar.
Tudo o que roda está centrado no seu eixo (cubos, pinos, rodas dentadas): o jogo roda cada peça à
volta do seu pivô. Os cabos entram nos eixos pelo centro (veio oco).
"""
import math

from mathutils import Matrix, Vector

import mech_kit as mk
from mech_kit import (BIT, at, axis_frame, bolts, boot, cable, connector, cyl_panel, frame, mbox,
                      mring, mtube, piston, rod, screw, servo, sub, vents)

# Pivôs, eixos e tempos das peças que se mexem (robot_kit escreve art/robots/rigs.json).
RIG = {}

E_R = BIT["elbow_r"]
MUZ = BIT["muzzle"]
AXIS = (MUZ - E_R).normalized()
REACH = (MUZ - E_R).length          # do cotovelo à boca do cano, com o canhão estendido
FM = frame(E_R, AXIS, front=(0, 1, 0))   # antebraço direito: Y ao longo do cano, Z para cima, X para fora
CH0, CH1 = 0.06, 0.5                 # a câmara do canhão, ao longo do antebraço
BARREL0 = 0.46                       # onde começa o cano (estendido)
RETRACT = 0.41                       # quanto o cano recua para dentro da câmara (mão)
RING_R = 0.092                       # raio do anel da boca (onde abrem as pétalas)
WRIST = Vector((-0.055, 0.535, -0.118))   # pulso direito no referencial FM (u, s, w)
HINGE = Vector((-0.118, 0.49, -0.118))    # charneira vertical que dobra a mão (lado de dentro)
PETALS = (90.0, 210.0, 330.0)        # ângulos das pétalas à volta do cano (0 = fora, 90 = cima)
HAND_SCALE = 1.25


def _vec(v):
    return [round(float(c), 5) for c in v]


def _fm(u, s, w):
    return at(FM, u, s, w)


def _fm_dir(u, s, w):
    return (FM.to_3x3() @ Vector((u, s, w))).normalized()


# ======================================================================================
# Engrenagens
# ======================================================================================
def gear(p, m, radius, teeth, width, role="metal", hub_role="dark", bolt_count=4):
    """Roda dentada à volta do Y local de `m`: disco, dentes, cubo, eixo e parafusos."""
    tooth = radius * 0.17
    mtube(p, role, m, radius - tooth * 0.55, width, max(14, teeth), bevel=0.0012)
    for i in range(teeth):
        a = i / teeth * math.tau
        c = sub(m, math.cos(a) * (radius - tooth * 0.5), 0, math.sin(a) * (radius - tooth * 0.5), rot=(0, -math.degrees(a), 0))
        mbox(p, role, c, (tooth * 1.25, width * 0.96, radius * math.tau / teeth * 0.48), 0.0, 1)
    mtube(p, hub_role, m, radius * 0.42, width * 1.25, 12)
    mtube(p, "metal", m, radius * 0.16, width * 1.8, 8)
    if bolt_count:
        bolts(p, sub(m, 0, width * 0.62, 0), radius * 0.29, bolt_count, size=max(0.0028, radius * 0.06), proud=0.0015)


def gear_sector(p, m, radius, teeth, width, arc, role="metal"):
    """Setor dentado (só `arc` graus, centrados em +X local) à volta do Y local de `m`."""
    tooth = radius * 0.17
    a0, a1 = -arc / 2, arc / 2
    mk.lathe(p, role, m, [(radius * 0.35, -width / 2), (radius - tooth * 0.5, -width / 2),
                          (radius - tooth * 0.5, width / 2), (radius * 0.35, width / 2)], 20, arc=(a0, a1))
    for i in range(teeth):
        a = math.radians(a0 + (a1 - a0) * (i + 0.5) / teeth)
        c = sub(m, math.cos(a) * (radius - tooth * 0.5), 0, math.sin(a) * (radius - tooth * 0.5), rot=(0, -math.degrees(a), 0))
        mbox(p, role, c, (tooth * 1.25, width * 0.96, radius * math.radians(arc) / teeth * 0.48), 0.0, 1)


def rack(p, m, length, teeth, height, width, role="metal"):
    """Cremalheira ao longo do Y local de `m` (centrada), com os dentes para +Z local."""
    mbox(p, role, m, (width, length, height), 0.002, 1)
    pitch = length / teeth
    for i in range(teeth):
        y = -length / 2 + pitch * (i + 0.5)
        mbox(p, role, sub(m, 0, y, height / 2 + height * 0.35), (width * 0.96, pitch * 0.5, height * 0.7), 0.0, 1)


# ======================================================================================
# Mãos de cinco dedos
# ======================================================================================
FINGERS = ((0.044, 0.030, 0.024), (0.050, 0.034, 0.026), (0.047, 0.032, 0.025), (0.038, 0.026, 0.021))
POSES = {"open": ((6, 8, 6), (8, 10)), "relaxed": ((16, 26, 16), (14, 20)), "fist": ((84, 100, 72), (40, 50))}


def finger_chain(p, m, lengths, bends, width, height, tip="rubber"):
    """Dedo ao longo de +Y local de `m`, a dobrar para a palma (-Z local) em cada junta. Cada
    junta: pino de metal ao longo de X com as tampas; cada falange: osso escuro, placa por
    cima e, na ponta, a almofada de borracha."""
    cur = m
    for i, (length, bend) in enumerate(zip(lengths, bends)):
        cur = sub(cur, rot=(-bend, 0, 0))
        mtube(p, "metal", sub(cur, rot=(0, 0, 90)), height * 0.4, width * 1.14, 10)
        for sx in (-1, 1):
            mtube(p, "dark", sub(cur, sx * width * 0.6, 0, 0, rot=(0, 0, -90 * sx)), height * 0.3, 0.004, 8)
        seg = sub(cur, 0, length / 2, 0)
        mbox(p, "dark", seg, (width, length * 0.84, height), 0.0045, 1)
        mbox(p, "shell", sub(seg, 0, 0.002, height * 0.52), (width * 0.88, length * 0.66, height * 0.3), 0.0035, 1)
        if i == len(lengths) - 1:
            mbox(p, tip, sub(seg, 0, length * 0.1, -height * 0.4), (width * 0.84, length * 0.62, height * 0.3), 0.0035, 1)
        cur = sub(cur, 0, length, 0)


def thumb_frame(palm, side, base, axis, curl):
    """Referencial do polegar dado no espaço da palma (o X vem espelhado por `side`): origem em
    `base`, +Y ao longo de `axis` e a dobrar (o -Z local de finger_chain) para `curl`."""
    def d(v):
        return at(palm, side * v[0], v[1], v[2]) - at(palm)
    return frame(at(palm, side * base[0], base[1], base[2]), d(axis), front=-d(curl))


def real_hand(p, m, side, pose="relaxed", s=HAND_SCALE):
    """Mão de cinco dedos em `m`: origem no pulso, +Y para os dedos, -Z para a palma e o polegar
    para o lado `side` (+1 = +X local). A palma é um chassis escuro com os tendões (cabos finos)
    por baixo e a placa das costas aparafusada; os quatro dedos têm três falanges em pinos e o
    polegar sai de uma base que roda para se opor aos dedos."""
    bends, thumb_bends = POSES[pose]
    width, length, thick = 0.1 * s, 0.095 * s, 0.04 * s
    palm = sub(m, 0, length / 2 + 0.012 * s, 0)
    mbox(p, "dark", palm, (width, length, thick), 0.011 * s, 1)
    back = sub(palm, 0, 0.004 * s, thick / 2 + 0.005 * s)
    mbox(p, "shell", back, (width * 0.9, length * 0.8, 0.012 * s), 0.006 * s, 1)
    mbox(p, "trim", sub(back, 0, -length * 0.36, 0.004 * s), (width * 0.7, 0.012 * s, 0.01 * s), 0.003 * s, 1)
    for u in (-1, 1):
        for v in (-1, 1):
            screw(p, sub(back, u * width * 0.32, v * length * 0.27, 0.006 * s, rot=(90, 0, 0)), 0, 0, 0.004 * s)
    # Tendões dos dedos, por baixo da palma, a sair dos atuadores no pulso.
    for i in range(4):
        u = (i - 1.5) * width / 4
        rod(p, "rubber", at(palm, u, -length * 0.44, -thick / 2 - 0.003 * s), at(palm, u, length * 0.44, -thick / 2 - 0.003 * s), 0.003 * s, 6)
    mbox(p, "rubber", sub(palm, 0, length * 0.12, -thick / 2 - 0.004 * s), (width * 0.62, length * 0.36, 0.008 * s), 0.003 * s, 1)
    # Os quatro dedos: o indicador do lado do polegar, o mindinho mais curto e mais dobrado.
    fw = width / 4 * 0.84
    for i, lengths in enumerate(FINGERS):
        u = side * (1.5 - i) * width / 4
        base = sub(palm, u, length / 2 + 0.003 * s, 0)
        mtube(p, "metal", sub(base, rot=(0, 0, 90)), thick * 0.28, fw * 1.1, 10)
        extra = (i * 3, i * 4, i * 2) if pose == "relaxed" else (0, 0, 0)
        finger_chain(p, base, [x * s for x in lengths], [b + e for b, e in zip(bends, extra)], fw, thick * 0.6)
    # Polegar: base que roda (cilindro), metacarpo e duas falanges, a opor-se aos dedos (a ponta
    # curva para a palma e para o indicador). No punho deita-se por baixo, atravessado sobre as
    # falanges do meio do indicador e do médio, sem sair do contorno da mão.
    if pose == "fist":
        tb = thumb_frame(palm, side, (0.034 * s, -0.005 * s, -0.03 * s), (0, 0.7, -0.71), (-1, 0, 0.35))
    else:
        tb = sub(palm, side * width * 0.46, -length * 0.16, -thick * 0.18, rot=(0, side * 52, -side * 38))
    mtube(p, "dark", tb, thick * 0.42, thick * 0.6, 12)
    meta = sub(tb, 0, 0.004 * s, 0)
    mbox(p, "dark", sub(meta, 0, 0.018 * s, 0), (fw * 1.15, 0.036 * s, thick * 0.66), 0.005 * s, 1)
    finger_chain(p, sub(meta, 0, 0.036 * s, 0), [0.034 * s, 0.028 * s], thumb_bends, fw * 1.1, thick * 0.64)


# ======================================================================================
# Braços de cima (os dois), cotovelos e o braço esquerdo com a mão
# ======================================================================================
def upper_arm(p, side, elbow):
    """Braço de cima: olhal no garfo do ombro, viga, atuador do cotovelo à frente (bíceps),
    blindagem por fora e o cubo do cotovelo com tampas aparafusadas (eixo ao longo de X). O cabo
    desce por trás e entra no cotovelo pelo centro."""
    y = BIT["shoulder_y"]
    pin = Vector((side * 0.47, y - 0.12, 0.01))
    mtube(p, "dark", axis_frame(pin, "z"), 0.034, 0.08, 14)
    bolts(p, sub(axis_frame(pin, "z"), 0, 0.042, 0), 0.022, 4, size=0.005, proud=0.002)
    rod(p, "dark", pin, elbow + Vector((0, 0.055, 0)), 0.042, 12)
    arm = frame(pin.lerp(elbow, 0.5), elbow - pin)
    mbox(p, "shell", sub(arm, side * 0.052, 0.0, 0.0), (0.03, 0.12, 0.1), 0.012)
    screw(p, sub(arm, side * 0.068, 0.0, 0.0, rot=(0, 0, -90 * side)), 0, 0.03, 0.005)
    screw(p, sub(arm, side * 0.068, 0.0, 0.0, rot=(0, 0, -90 * side)), 0, -0.03, 0.005)
    piston(p, pin + Vector((0, -0.03, -0.055)), elbow + Vector((0, 0.04, -0.06)), 0.016)
    # Motor de rotação do braço (guinada) logo abaixo do olhal, com tampa aparafusada; um segundo
    # atuador atrás (tríceps) e uma braçadeira a segurar o cabo.
    yaw = frame(pin + (elbow - pin) * 0.22, elbow - pin)
    mtube(p, "dark", yaw, 0.05, 0.035, 16, bevel=0.004)
    mring(p, "metal", sub(yaw, 0, 0.02, 0), 0.05, 0.006, 16, 4)
    bolts(p, sub(yaw, 0, 0.022, 0), 0.038, 5, size=0.005, proud=0.002)
    piston(p, pin + Vector((0, -0.04, 0.05)), elbow + Vector((0, 0.05, 0.055)), 0.013)
    mring(p, "metal", frame(pin.lerp(elbow, 0.55) + Vector((0, 0, 0.06)), elbow - pin), 0.014, 0.004, 10, 4)
    # Cotovelo: cubo ao longo de X, tampas aparafusadas dos dois lados.
    hub = axis_frame(elbow, "x")
    mtube(p, "dark", hub, 0.05, 0.1, 18, bevel=0.005)
    for sx in (-1, 1):
        cap = axis_frame(elbow + Vector((sx * 0.055, 0, 0)), "x" if sx > 0 else "-x")
        mtube(p, "metal", cap, 0.038, 0.01, 16)
        bolts(p, sub(cap, 0, 0.005, 0), 0.027, 5, size=0.005, proud=0.002)
        mtube(p, "metal", sub(cap, 0, 0.008, 0), 0.012, 0.008, 8)
    cable(p, [pin + Vector((0, 0.0, 0.045)), pin.lerp(elbow, 0.5) + Vector((0, 0, 0.06)),
              elbow + Vector((side * 0.062, 0.03, 0.02)), elbow + Vector((side * 0.062, 0, 0))], 0.008)


def left_forearm(p):
    """Antebraço esquerdo: viga entre o cotovelo e o pulso, dois atuadores lineares que movem o
    pulso (arfagem e desvio), blindagem por cima e por fora, pulso de dois eixos e a mão."""
    e, wr = BIT["elbow_l"], BIT["wrist_l"]
    m = frame(e, wr - e, front=(0.25, 0, -1))
    length = (wr - e).length
    mbox(p, "dark", sub(m, 0, 0.035, 0), (0.08, 0.07, 0.08), 0.01, 1)
    mbox(p, "dark", sub(m, 0, length * 0.52, 0.0), (0.075, length * 0.78, 0.07), 0.012)
    armor = sub(m, 0, length * 0.5, -0.045)
    mbox(p, "shell", armor, (0.11, length * 0.62, 0.032), 0.012)
    mbox(p, "trim", sub(armor, 0, length * 0.29, -0.004), (0.115, 0.03, 0.036), 0.008)
    for v in (-1, 1):
        screw(p, sub(armor, 0, v * length * 0.2, -0.017, rot=(-90, 0, 0)), 0.03, 0, 0.005)
        screw(p, sub(armor, 0, v * length * 0.2, -0.017, rot=(-90, 0, 0)), -0.03, 0, 0.005)
    side_plate = sub(m, 0.05, length * 0.45, 0.0)
    mbox(p, "shell", side_plate, (0.022, length * 0.5, 0.075), 0.008)
    vents(p, sub(side_plate, 0.012, 0, 0, rot=(0, 0, 0)), 3, 0.012, depth=0.05, spacing=0.024)
    for u in (-1, 1):
        piston(p, at(m, u * 0.03, 0.06, 0.05), at(m, u * 0.03, length - 0.03, 0.04), 0.012)
    # Pulso de dois eixos: anel, cruzeta e placa da mão.
    wrist = sub(m, 0, length, 0)
    mring(p, "metal", wrist, 0.045, 0.01, 16, 5)
    mtube(p, "dark", sub(wrist, 0, 0.014, 0), 0.032, 0.03, 12)
    mtube(p, "metal", sub(wrist, 0, 0.026, 0, rot=(0, 0, 90)), 0.011, 0.09, 8)
    mtube(p, "metal", sub(wrist, 0, 0.036, 0, rot=(90, 0, 0)), 0.009, 0.07, 8)
    cable(p, [at(m, -0.045, 0.03, 0.03), at(m, -0.05, length * 0.5, 0.045), at(m, -0.04, length - 0.02, 0.03), at(m, 0, length, 0)], 0.007)
    # Mão relaxada ao lado da coxa: a palma para dentro (para a coxa), o polegar para a frente.
    hand = sub(wrist, 0, 0.042, 0, rot=(0, -90, 0))
    real_hand(p, hand, side=1, pose="relaxed")


def bit_arms_static(p):
    """A peça "bit2_arm" (junta Arm): os dois braços de cima com os cotovelos e o braço
    esquerdo com a mão. O antebraço direito (que se transforma) é peça à parte."""
    upper_arm(p, -1, BIT["elbow_l"])
    upper_arm(p, 1, E_R)
    left_forearm(p)


# ======================================================================================
# Antebraço direito: transforma-se de mão em canhão, ao estilo Transformers — as peças saem,
# rodam, viram-se e voltam a encaixar noutro sítio, em tempos desencontrados.
#
# Cada peça é modelada na posição de CANHÃO (t = 1), exceto a mão (modelada na posição de mão).
# As chaves dizem, para cada t, o deslocamento e a rotação da peça em relação a essa posição
# (no referencial do antebraço: u para fora, s ao longo do cano, w para cima); o jogo interpola
# entre chaves (com suavização) e cada peça roda à volta do seu pivô.
# ======================================================================================
CORE0, CORE1 = 0.05, 0.36           # o núcleo do antebraço (fica sempre)
CORE_HALF = 0.075                   # meia largura e meia altura do núcleo
WRIST0 = Vector((-0.02, 0.38, -0.035))   # pulso da mão (posição de mão)
SEGS = ((0.33, 0.55, 0.068), (0.53, 0.74, 0.058), (0.72, 0.88, 0.048))   # o cano em três troços
PETAL_ANGLES = (45.0, 135.0, 225.0, 315.0)
GEARS = (("bit2_rgear0", (0.081, 0.12, -0.012), 0.04, 14), ("bit2_rgear1", (0.081, 0.186, -0.012), 0.026, 10),
         ("bit2_rgear2", (0.081, 0.214, 0.026), 0.018, 8))
PIECES = []


def K(t, off=(0.0, 0.0, 0.0), axis=(0.0, 1.0, 0.0), deg=0.0):
    return (t, off, axis, deg)


def piece(name, parent, pivot, keys, show=None):
    """Regista uma peça que se mexe: o nome do nó no jogo, o pai, o pivô (u, s, w) e as chaves."""
    def register(fn):
        PIECES.append({"name": name, "part": fn.__name__ if False else None, "fn": fn, "parent": parent,
                       "pivot": pivot, "keys": keys, "show": show})
        return fn
    return register


def F(u, s, w, rot=(0, 0, 0)):
    return sub(FM, u, s, w, rot=rot)


def right_core(p):
    """O núcleo do antebraço direito (peça "bit2_rforearm", roda no cotovelo): olhais do cotovelo,
    caixa, calhas da mão por baixo, o berço da célula de energia, os eixos das engrenagens e o
    anel da boca por onde sai o cano."""
    mid = (CORE0 + CORE1) / 2
    for sx in (-1, 1):
        mtube(p, "dark", F(sx * 0.072, 0.0, 0.0, rot=(0, 0, 90)), 0.052, 0.018, 18)
        mbox(p, "dark", F(sx * 0.072, 0.045, -0.02), (0.018, 0.09, 0.09), 0.006, 1)
    # Caixa do núcleo (oca: por dentro vão os troços do cano recolhidos).
    for sx in (-1, 1):
        mbox(p, "dark", F(sx * (CORE_HALF - 0.008), mid, 0), (0.016, CORE1 - CORE0, CORE_HALF * 2), 0.006)
    mbox(p, "dark", F(0, mid, -CORE_HALF + 0.008), (CORE_HALF * 2, CORE1 - CORE0, 0.016), 0.006)
    mbox(p, "dark", F(0, CORE0 + 0.02, 0), (CORE_HALF * 2, 0.04, CORE_HALF * 2), 0.01)
    # Calhas e cremalheira da mão por baixo.
    for sx in (-1, 1):
        rod(p, "metal", _fm(sx * 0.035, CORE0 + 0.05, -CORE_HALF - 0.012), _fm(sx * 0.035, CORE1, -CORE_HALF - 0.012), 0.006, 8)
    rack(p, F(0, mid + 0.02, -CORE_HALF - 0.004, rot=(180, 0, 0)), CORE1 - CORE0 - 0.08, 14, 0.008, 0.02)
    # Eixos das engrenagens do lado de fora (as rodas giram, são peças à parte) e a chapa.
    mbox(p, "dark", F(CORE_HALF + 0.002, 0.17, 0.0), (0.006, 0.17, 0.11), 0.003, 1)
    for _, (u, s_, w), r, _n in GEARS:
        mtube(p, "metal", F(u - 0.004, s_, w, rot=(0, 0, 90)), 0.006, 0.024, 8)
    # Berço da célula de energia, no topo, atrás.
    for sx in (-1, 1):
        mbox(p, "dark", F(sx * 0.03, 0.14, CORE_HALF + 0.004), (0.012, 0.11, 0.02), 0.003, 1)
    # Anel da boca, à frente do núcleo.
    ring = F(0, CORE1, 0)
    mtube(p, "trim", ring, 0.086, 0.026, 22, bevel=0.004)
    mtube(p, "dark", sub(ring, 0, 0.002, 0), 0.072, 0.03, 22)
    bolts(p, sub(ring, 0, 0.014, 0), 0.079, 6, size=0.005, proud=0.002, phase=0.26)
    # Cabos: do centro do cotovelo pelo lado de dentro até à frente, com folga.
    cable(p, [_fm(-0.075, 0.0, 0.0), _fm(-0.09, 0.08, 0.04), _fm(-0.088, CORE1 - 0.05, 0.05), _fm(-0.06, CORE1 - 0.01, 0.04)], 0.007)


@piece("RForearm", "Arm", (0, 0, 0), [K(0.0, axis=(1, 0, 0), deg=-62.0), K(0.36, axis=(1, 0, 0), deg=0.0)])
def bit2_rforearm(p):
    right_core(p)


# A mão (modelada em posição de mão): fecha, dobra para baixo e corre para trás nas calhas.
HAND_KEYS = [K(0.0), K(0.1), K(0.22, (0, -0.01, -0.03), (1, 0, 0), -90.0), K(0.36, (0, -0.07, -0.1), (1, 0, 0), -180.0),
             K(0.44, (0, -0.08, -0.1), (1, 0, 0), -180.0)]


@piece("RHand", "RForearm", tuple(WRIST0), HAND_KEYS, show=[-1.0, 0.1])
def bit2_rhand_open(p):
    _right_hand(p, "relaxed")


@piece("RFist", "RForearm", tuple(WRIST0), HAND_KEYS, show=[0.1, 2.0])
def bit2_rhand_fist(p):
    _right_hand(p, "fist")


def _right_hand(p, pose):
    wrist = F(*WRIST0)
    mtube(p, "dark", wrist, 0.03, 0.036, 12)
    mring(p, "metal", sub(wrist, 0, 0.02, 0), 0.032, 0.008, 14, 4)
    mtube(p, "metal", sub(wrist, 0, 0.024, 0, rot=(0, 0, 90)), 0.009, 0.07, 8)
    mbox(p, "dark", sub(wrist, 0, -0.02, -0.02), (0.05, 0.04, 0.03), 0.006, 1)
    real_hand(p, sub(wrist, 0, 0.028, 0, rot=(0, 90, 0)), side=-1, pose=pose)


# Os três troços do cano: saem um a um e rodam para trancar (baioneta).
@piece("RBarA", "RForearm", (0, SEGS[0][0], 0),
       [K(0.0, (0, -0.19, 0), (0, 1, 0), 60.0), K(0.22, (0, -0.19, 0), (0, 1, 0), 60.0),
        K(0.4, (0, 0.008, 0), (0, 1, 0), 60.0), K(0.46, deg=0.0)])
def bit2_rbar_a(p):
    _segment(p, 0)


@piece("RBarB", "RForearm", (0, SEGS[1][0], 0),
       [K(0.0, (0, -0.39, 0), (0, 1, 0), -60.0), K(0.3, (0, -0.39, 0), (0, 1, 0), -60.0),
        K(0.5, (0, 0.008, 0), (0, 1, 0), -60.0), K(0.56, deg=0.0)])
def bit2_rbar_b(p):
    _segment(p, 1)


def _segment(p, i):
    s0, s1, r = SEGS[i]
    m = F(0, (s0 + s1) / 2, 0)
    mtube(p, "dark", m, r, s1 - s0, 18, bevel=0.004)
    collar = F(0, s1 - 0.012, 0)
    mtube(p, "trim" if i == 0 else "metal", collar, r + 0.01, 0.024, 18, bevel=0.003)
    for k in range(3):
        a = k / 3 * math.tau + 0.4
        mbox(p, "dark", sub(collar, math.cos(a) * (r + 0.013), 0, math.sin(a) * (r + 0.013), rot=(0, -math.degrees(a), 0)),
             (0.012, 0.03, 0.02), 0.003, 1)
    for k in range(2):
        mring(p, "glow", F(0, s0 + 0.06 + k * 0.06, 0), r + 0.002, 0.005, 18, 4)


# As aletas de arrefecimento nos lados do troço A: saem no fim.
for _sx in (-1, 1):
    def _fins(p, sx=_sx):
        base = F(sx * 0.082, 0.44, 0.0)
        mbox(p, "dark", base, (0.014, 0.1, 0.06), 0.003, 1)
        for k in range(4):
            mbox(p, "metal", sub(base, sx * 0.012, -0.036 + k * 0.024, 0), (0.016, 0.006, 0.07), 0.001, 1)
    _fins.__name__ = "bit2_rfins_%s" % ("o" if _sx > 0 else "i")
    piece("RFins%s" % ("O" if _sx > 0 else "I"), "RBarA", (_sx * 0.082, 0.44, 0.0),
          [K(0.0, (-_sx * 0.026, 0, 0)), K(0.72, (-_sx * 0.026, 0, 0)), K(0.82, (_sx * 0.004, 0, 0)), K(0.86)])(_fins)


# O troço da frente é o cano do jogo ("bit2_gun": recua no tiro), com o travão de boca.
@piece("Gun", "RForearm", (0, SEGS[2][0], 0),
       [K(0.0, (0, -0.58, 0)), K(0.42, (0, -0.58, 0)), K(0.62, (0, 0.01, 0), (0, 1, 0), -50.0), K(0.68)])
def bit2_gun(p):
    _segment(p, 2)
    brake = F(0, REACH - 0.016, 0)
    mtube(p, "trim", brake, 0.068, 0.034, 18, bevel=0.008)
    mtube(p, "dark", sub(brake, 0, 0.018, 0), 0.044, 0.004, 16)
    mtube(p, "glow", sub(brake, 0, 0.014, 0), 0.036, 0.008, 16)


# As quatro pétalas da boca (filhas do cano): dobradas para trás por cima do cano, abrem para a
# frente e ficam um pouco abertas, em coroa.
for _i, _ang in enumerate(PETAL_ANGLES):
    _a = math.radians(_ang)
    _piv = (0.066 * math.cos(_a), REACH - 0.004, 0.066 * math.sin(_a))
    _out = (math.sin(_a), 0.0, -math.cos(_a))   # eixo da charneira: para fora é positivo

    def _petal(p, ang=_ang):
        cone = F(0, REACH + 0.024, 0)
        cyl_panel(p, "shell", cone, 0.07, 0.05, (ang - 38, ang + 38), thickness=0.01, steps=(6, 1), radius_top=0.078)
        a = math.radians(ang)
        mtube(p, "dark", frame(_fm(0.066 * math.cos(a), REACH - 0.004, 0.066 * math.sin(a)), _fm_dir(-math.sin(a), 0, math.cos(a))), 0.008, 0.026, 8)
    _petal.__name__ = "bit2_rpetal%d" % _i
    piece("RPetal%d" % _i, "Gun", _piv,
          [K(0.0, axis=_out, deg=160.0), K(0.72, axis=_out, deg=160.0), K(0.84, axis=_out, deg=10.0),
           K(0.9, axis=_out, deg=20.0)])(_petal)


# As duas placas dos lados: saem para o lado, rolam 180° a avançar e fecham à volta do cano.
for _sx in (-1, 1):
    def _plate(p, sx=_sx):
        plate = F(sx * 0.088, 0.5, 0.0)
        mbox(p, "shell", plate, (0.016, 0.24, 0.1), 0.007)
        mbox(p, "trim", sub(plate, 0, 0.108, 0), (0.019, 0.022, 0.104), 0.004, 1)
        vents(p, sub(plate, sx * 0.009, -0.03, 0.0), 3, 0.012, depth=0.07, spacing=0.024)
        for v in (-1, 1):
            screw(p, sub(plate, sx * 0.008, v * 0.09, 0.0, rot=(0, 0, -90 * sx)), 0, 0.032, 0.004)
            screw(p, sub(plate, sx * 0.008, v * 0.09, 0.0, rot=(0, 0, -90 * sx)), 0, -0.032, 0.004)
        mbox(p, "team", sub(plate, sx * 0.009, 0.05, 0.03), (0.004, 0.07, 0.014), 0.002, 1)
    _plate.__name__ = "bit2_rplate_%s" % ("o" if _sx > 0 else "i")
    piece("RPlate%s" % ("O" if _sx > 0 else "I"), "RForearm", (_sx * 0.088, 0.5, 0.0),
          [K(0.0, (_sx * 0.01, -0.29, 0.0), (0, 1, 0), 180.0), K(0.1, (_sx * 0.06, -0.29, 0.0), (0, 1, 0), 180.0),
           K(0.22, (_sx * 0.11, -0.2, 0.05), (0, 1, 0), 90.0), K(0.34, (_sx * 0.09, -0.06, 0.02)),
           K(0.44, (-_sx * 0.006, 0, 0)), K(0.5)])(_plate)


# A placa de cima: levanta-se, dá uma cambalhota inteira a avançar e assenta por cima do cano.
TOP_KEYS = [K(0.0, (0, -0.32, -0.006)), K(0.12, (0, -0.32, 0.05)), K(0.24, (0, -0.22, 0.13), (1, 0, 0), 90.0),
            K(0.36, (0, -0.1, 0.14), (1, 0, 0), 180.0), K(0.46, (0, -0.02, 0.07), (1, 0, 0), 270.0),
            K(0.54, (0, 0, -0.004), (1, 0, 0), 360.0), K(0.6)]


@piece("RTop", "RForearm", (0, 0.53, 0.082), TOP_KEYS)
def bit2_rtop(p):
    top = F(0, 0.53, 0.082)
    mbox(p, "shell", top, (0.11, 0.26, 0.018), 0.007)
    mbox(p, "dark", sub(top, 0, 0.02, 0.014), (0.026, 0.18, 0.012), 0.003, 1)
    for k in range(5):
        mbox(p, "metal", sub(top, 0, -0.06 + k * 0.035, 0.022), (0.03, 0.008, 0.008), 0.001, 1)
    mbox(p, "glow", sub(top, 0, 0.11, 0.022), (0.016, 0.016, 0.01), 0.002, 1)
    for u in (-1, 1):
        for v in (-1, 1):
            screw(p, sub(top, u * 0.042, v * 0.1, 0.009, rot=(90, 0, 0)), 0, 0, 0.004)


# O colar do pulso: desliza para a frente e tranca a junção dos troços A e B.
@piece("RCollar", "RForearm", (0, 0.545, 0), [K(0.0, (0, -0.17, 0)), K(0.3, (0, -0.17, 0)), K(0.5, (0, 0.015, 0)), K(0.56)])
def bit2_rcollar(p):
    c = F(0, 0.545, 0)
    mtube(p, "trim", c, 0.084, 0.03, 20, bevel=0.005)
    mtube(p, "dark", sub(c, 0, 0.002, 0), 0.076, 0.034, 20)
    bolts(p, sub(c, 0, 0.016, 0), 0.08, 6, size=0.005, proud=0.002)


# A célula de energia: sobe do berço, dá uma volta inteira e encaixa.
@piece("RCell", "RForearm", (0, 0.14, CORE_HALF + 0.026),
       [K(0.0, (0, 0, -0.05)), K(0.5, (0, 0, -0.05)), K(0.6, (0, 0, 0.04), (0, 1, 0), 90.0),
        K(0.66, (0, 0, 0.04), (0, 1, 0), 180.0), K(0.72, (0, 0, 0.02), (0, 1, 0), 270.0),
        K(0.78, (0, 0, 0), (0, 1, 0), 360.0), K(0.84)])
def bit2_rcell(p):
    c = F(0, 0.14, CORE_HALF + 0.026)
    mk.capsule(p, "glow", c, 0.022, 0.1, 12)
    for v in (-1, 1):
        mtube(p, "metal", sub(c, 0, v * 0.038, 0), 0.026, 0.01, 12)
    mtube(p, "dark", sub(c, 0, 0, 0), 0.025, 0.02, 12)


# As engrenagens do lado de fora (aparecem quando a placa de fora sai): giram durante a
# transformação, cada uma no sentido contrário da vizinha.
for _name, (_u, _s, _w), _r, _n in GEARS:
    _turns = {"bit2_rgear0": 1.5, "bit2_rgear1": -1.5 * 0.04 / 0.026, "bit2_rgear2": 1.5 * 0.04 / 0.018}[_name]
    _keys = [K(0.0, axis=(1, 0, 0), deg=0.0)]
    _steps = 24
    for _k in range(1, _steps + 1):
        _t = 0.06 + 0.84 * _k / _steps
        _keys.append(K(_t, axis=(1, 0, 0), deg=360.0 * _turns * _k / _steps))

    def _gear_fn(p, u=_u, s_=_s, w=_w, r=_r, n=_n):
        gear(p, F(u, s_, w, rot=(0, 0, -90)), r, n, 0.01)
    _gear_fn.__name__ = _name
    piece("RGear%s" % _name[-1], "RForearm", (_u, _s, _w), _keys)(_gear_fn)


def write_rig():
    """Os nós, pivôs (espaço do corpo) e chaves (deslocamento e quaternião) de cada peça."""
    from mathutils import Quaternion
    rot = FM.to_3x3()
    nodes = []
    for pc in PIECES:
        keys = []
        for t, off, axis, deg in pc["keys"]:
            q = Quaternion((rot @ Vector(axis)).normalized(), math.radians(deg))
            keys.append([round(t, 4), _vec(rot @ Vector(off)), [round(q.x, 6), round(q.y, 6), round(q.z, 6), round(q.w, 6)]])
        node = {"name": pc["name"], "part": pc["fn"].__name__, "parent": pc["parent"],
                "pivot": _vec(_fm(*pc["pivot"])), "keys": keys}
        if pc["show"]:
            node["show"] = pc["show"]
        nodes.append(node)
    # "screen_face": o BIT tem um ecrã a sério na cara (mostra as emoções do fps_player).
    RIG["bit2"] = {"nodes": nodes, "rest": 1.0, "barrel_dir": _vec(AXIS), "screen_face": True}


def define(part):
    """Regista as peças do BIT v3 (substitui os braços e o cano do v2)."""
    part("bit2_arm")(bit_arms_static)
    for pc in PIECES:
        part(pc["fn"].__name__)(pc["fn"])
    write_rig()
