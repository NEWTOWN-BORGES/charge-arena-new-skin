"""SALVO v3: o veterano da grande guerra robótica. Velho, amolgado e remendado, mas ainda dá cartas.

Importado por mech_kit.define_parts (que lhe passa `part`), depois do mech_cast: as peças daqui
substituem as do SALVO v2 com os mesmos nomes (o roster não muda). Coordenadas do Godot, no
espaço do corpo: Y para cima, frente em -Z, direita em +X.

A mecânica é a de uma máquina de guerra antiga, de tanque e de artilharia (nada de servos como no
BIT, nada de cordas como no GANCHO):
- as juntas são cubos de roda de lagarta (disco com a coroa de parafusos e o aro de borracha);
- os músculos são molas de lâminas, amortecedores com fole e cilindros de recuo;
- a blindagem é de chapas rebitadas, com mossas, remendos soldados e escorridos de ferrugem;
- a bacia e a anca seguem a anatomia humana (asas ilíacas, sacro, púbis, acetábulo com a bola do
  fémur, colo e trocânter); as pernas descem a direito; os pés são sapatas de lagarta com a ponta
  articulada.

Acessórios: elos de lagarta de reserva no peito, rádio de campanha às costas (antena de chicote e
auscultador), pá de campanha, bidão, cabo de reboque enrolado no sacro e o rolo da rede de
camuflagem. Continua sem cara: a caixa blindada com a marca da unidade e o sensor pequeno.

O que se transforma (robots.gd lê art/robots/rigs.json, chave "salvo2"):
- o braço direito é uma metralhadora pesada (pista "deploy", em repouso como arma): os dedos
  fecham, o punho dobra e corre para baixo da culatra, as portinholas abrem, o cano sai em dois
  troços (a camisa de arrefecimento furada e o cano com o quebra-chamas), a tampa de alimentação
  abre para a cinta de balas entrar e fecha, a pega de transporte levanta-se, a alavanca de armar
  recua e volta e a alça de mira levanta;
- o casulo de mísseis do ombro (pista "volley", presa ao corpo): no ultimate a tampa abre-se para
  trás, a grade sobe com as quatro pontas dos mísseis e, no fim, volta a fechar.
"""
import math

import bmesh
from mathutils import Matrix, Vector

import mech_kit as mk
from mech_kit import (at, axis_frame, bolts, cyl_panel, frame, lathe, mbox, mring, mtube, piston, plane, rod,
                      screw, sphere_panel, sub, vents)
from mech_cast import SALVO, S_CHEST, SH_Y, arc_tube, ball, extruded, on_barrel, rev_panel
from mech_parts import T, core_round, shoulder, waist
from gancho_pirate import _mir, bar, buckle, rivet, rope, strap_ring, zone
from bit_arms import finger_chain, thumb_frame

# Pivôs, eixos e tempos das peças que se mexem (robot_kit escreve art/robots/rigs.json).
RIG = {}

HIP = Vector((0.23, SALVO["hip"].y, 0.0))
GROUND = -HIP.y               # o chão, no espaço da perna
KNEE_Y = -0.25                # joelho, no espaço da perna (anca na origem)
ANKLE_Y = -0.47               # tornozelo: 0,11 m acima do chão
TOE_Y = GROUND + 0.02         # a charneira da ponta do pé, rente à sola…
TOE_Z = -0.11                 # …no meio da sapata
KNEE_IN = 0.0                 # o joelho fica por baixo da anca: a perna desce a direito


# ======================================================================================
# Ferramentas de veterano: chapas amolgadas, remendos, ferrugem, molas e cubos de roda
# ======================================================================================
class Dented:
    """Uma peça vista à parte: o que se lhe junta fica amolgado nas mossas dadas, cada uma
    (centro, raio, fundura, direção) no espaço do corpo (ou da perna)."""

    def __init__(self, p, dents):
        self.p = p
        self.dents = [(Vector(c), r, d, Vector(n).normalized()) for c, r, d, n in dents]

    @property
    def zone(self):
        return getattr(self.p, "zone", None)

    def add(self, role, bm, matrix):
        bmesh.ops.transform(bm, matrix=matrix, verts=bm.verts)
        if matrix.to_3x3().determinant() < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        for v in bm.verts:
            for c, r, depth, n in self.dents:
                dist = (v.co - c).length
                if dist < r:
                    v.co += n * depth * 0.5 * (1.0 + math.cos(math.pi * dist / r))
        self.p.add(role, bm, Matrix.Identity(4))


class Shifted:
    """Uma peça vista à parte: o que se lhe junta vai deslocado de (dx, 0, 0)."""

    def __init__(self, p, dx):
        self.p = p
        self.m = Matrix.Translation((dx, 0.0, 0.0))

    def add(self, role, bm, matrix):
        self.p.add(role, bm, self.m @ matrix)


def grid_plate(p, role, m, w, h, t=0.012, nu=8, nv=6):
    """Chapa plana subdividida (para poder amolgar): no referencial de marcação `m` (`plane`: Y =
    para fora, X = largura, Z = altura), com a espessura para dentro."""
    nu, nv = mk.lod(nu, 2), mk.lod(nv, 2)
    bm = bmesh.new()
    rows = []
    for j in range(nv + 1):
        row = []
        for i in range(nu + 1):
            row.append(bm.verts.new(((i / nu - 0.5) * w, 0.0, (j / nv - 0.5) * h)))
        rows.append(row)
    for j in range(nv):
        for i in range(nu):
            bm.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
    ret = bmesh.ops.extrude_face_region(bm, geom=list(bm.faces))
    moved = [e for e in ret["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=moved, vec=(0.0, -t, 0.0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.add(role, bm, m)


def rivet_row(p, a, b, normal, count, r=0.0058, role="metal"):
    """Uma fila de rebites de `a` a `b` numa chapa com a normal dada."""
    a, b = Vector(a), Vector(b)
    for i in range(count):
        rivet(p, a.lerp(b, (i + 0.5) / count), normal, r, role)


def patch(p, m, w, h, role="shell"):
    """Remendo soldado: uma chapa por cima (referencial de marcação `m`), o cordão de soldadura à
    volta (aos solavancos, como à mão) e um rebite em cada canto."""
    mbox(p, role, sub(m, 0, 0.004, 0), (w, 0.008, h), 0.002, 1)
    corners = [at(m, -w / 2, 0.006, -h / 2), at(m, w / 2, 0.006, -h / 2), at(m, w / 2, 0.006, h / 2), at(m, -w / 2, 0.006, h / 2)]
    rope(p, corners + [corners[0]], 0.0034, "metal", sides=6, lay=0.009, per=4, ends=False, twist=0.4)
    n = at(m, 0, 1, 0) - at(m, 0, 0, 0)
    for u in (-1, 1):
        for v in (-1, 1):
            rivet(p, at(m, u * (w / 2 - 0.012), 0.009, v * (h / 2 - 0.012)), n, 0.0055)


def rust(p, top, normal, down=(0.0, -1.0, 0.0), length=0.07, width=0.014):
    """Um escorrido de ferrugem a descer de `top` por uma chapa com a normal dada (fino e a afinar)."""
    n = Vector(normal).normalized()
    d = Vector(down)
    d = (d - n * d.dot(n)).normalized()
    side = n.cross(d).normalized()
    bm = bmesh.new()
    rows = []
    for k in range(4):
        t = k / 3
        c = Vector(top) + d * length * t + n * 0.0016 + side * 0.003 * math.sin(t * 5.0)
        hw = width * (1.0 - 0.7 * t) / 2
        rows.append((bm.verts.new(c - side * hw), bm.verts.new(c + side * hw)))
    for (a0, b0), (a1, b1) in zip(rows, rows[1:]):
        bm.faces.new((a0, b0, b1, a1))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        if f.normal.dot(n) < 0:
            f.normal_flip()
    p.add("rust", bm, Matrix.Identity(4))


def leaf_spring(p, a, b, bow, leaves=4, width=0.038, thick=0.0065, sag=0.018):
    """Feixe de molas de lâminas de `a` a `b`, a fazer barriga para `bow`; as lâminas de baixo são
    cada vez mais curtas. Duas abraçadeiras (U) com as porcas apertam o feixe ao meio."""
    a, b, n = Vector(a), Vector(b), Vector(bow).normalized()
    axis = (b - a).normalized()
    for i in range(leaves):
        k = 1.0 - i * 0.2
        mid = (a + b) / 2
        pa, pb = mid + (a - mid) * k, mid + (b - mid) * k
        pts = [pa.lerp(pb, j / 4) + n * (sag * math.sin(math.pi * j / 4) + i * thick * 1.05) for j in range(5)]
        for q0, q1 in zip(pts, pts[1:]):
            mbox(p, "metal" if i == 0 else "dark", frame((q0 + q1) / 2, q1 - q0, front=n), (width, (q1 - q0).length + 0.004, thick), 0.0015, 1)
        if i == 0:
            for end in (pa, pb):
                mtube(p, "metal", frame(end + n * thick * 0.5, n.cross(axis)), 0.011, width + 0.006, 10)
    mid = (a + b) / 2 + n * (sag + leaves * thick * 0.5)
    for u in (-0.024, 0.024):
        c = mid + axis * u
        mbox(p, "dark", frame(c, axis, front=n), (width + 0.016, 0.01, leaves * thick + 0.012), 0.002, 1)
        for s in (-1, 1):
            ball(p, "metal", c + n.cross(axis) * s * (width / 2 + 0.009) + n * (leaves * thick * 0.5 + 0.006), 0.0065, 6)


def hub(p, c, out, r=0.07, width=0.05, bolts_n=8):
    """Cubo de roda de lagarta ao longo de X (para o lado `out`): o disco, o aro de borracha, a
    coroa de parafusos, o prato e a tampa do centro."""
    ox = "x" if out > 0 else "-x"
    f = axis_frame(c, ox)
    mtube(p, "dark", f, r * 0.82, width, 20, bevel=0.004)
    mring(p, "rubber", sub(f, 0, width * 0.1, 0), r * 0.86, r * 0.17, 22, 6)
    lathe(p, "metal", sub(f, 0, width / 2, 0), [(r * 0.7, 0.0), (r * 0.62, 0.008), (r * 0.36, 0.014), (r * 0.3, 0.02)], 20)
    bolts(p, sub(f, 0, width / 2 + 0.006, 0), r * 0.48, bolts_n, size=0.006, proud=0.002)
    mk.dome(p, "metal", sub(f, 0, width / 2 + 0.018, 0), r * 0.24, r * 0.16, 12, 3)


def track_links(p, z0, z1, ground, width=0.22, length=0.056, horns=True):
    """Sapatas de lagarta de z0 a z1 (no espaço da perna): a chapa com a garra por baixo, os pinos
    entre elas e as guias por cima."""
    n = max(1, int(round(abs(z1 - z0) / length)))
    step = (z1 - z0) / n
    for i in range(n):
        za, zb = z0 + step * i, z0 + step * (i + 1)
        zc = (za + zb) / 2
        mbox(p, "dark", T(0, ground + 0.019, zc), (width, 0.024, abs(step) * 0.9), 0.004, 1)
        mbox(p, "metal", T(0, ground + 0.005, zc), (width * 0.96, 0.01, 0.014), 0.002, 1)
        mtube(p, "metal", axis_frame((0, ground + 0.022, za), "x"), 0.008, width + 0.016, 8)
        if horns:
            mbox(p, "metal", T(0, ground + 0.04, zc), (0.022, 0.018, abs(step) * 0.5), 0.003, 1)


# ======================================================================================
# Pernas: ancas de cubo, coxas de mola, canelas de amortecedor e pés de lagarta
# ======================================================================================
def salvo_leg(p, out):
    """Perna do SALVO no espaço da perna (pivô da anca na origem, chão em y = -0,58); `out` é o lado
    de fora (+1 direita, -1 esquerda). A anca e a coxa seguem a anatomia humana:
    - anca: a cabeça do fémur é uma bola de aço que roda no acetábulo da bacia; o colo do fémur
      sai dela para fora e para baixo até ao grande trocânter (o ressalto de fora da anca);
    - coxa: o fémur desce a direito da anca ao joelho; à volta, as chapas rebitadas fazem de
      quadríceps, isquiotibiais e vasto lateral (este amolgado), e o feixe de molas de lâminas por
      fora faz de fáscia lata;
    - joelho: cubo de roda com a joelheira de chapa por cima, amolgada;
    - canela: chapa da frente com um remendo soldado e dois amortecedores com fole atrás;
    - tornozelo: cubo mais pequeno entre duas orelhas;
    - pé: sapata de lagarta com garras, chapa inclinada por cima, para-lamas e olhal de reboque
      atrás; a ponta (dois elos e a proteção) dobra numa charneira."""
    import mech_parts
    mech_parts.LAST_KNEE = KNEE_Y
    mech_parts.LAST_ANKLE = ANKLE_Y
    mech_parts.LAST_TOE = (TOE_Y, TOE_Z)
    g = GROUND
    ox = "x" if out > 0 else "-x"

    kx = -out * KNEE_IN
    knee_c = Vector((kx, KNEE_Y, 0))
    with zone(p, "_thigh"):
        # --- anca: a cabeça do fémur (a bola que roda no acetábulo), a gola, o colo e o trocânter ---
        ball(p, "metal", (0, 0, 0), 0.052, 18)
        neck = Vector((out * 0.75, -0.66, 0.0)).normalized()
        mring(p, "dark", frame(neck * 0.046, neck), 0.034, 0.008, 16, 4)
        troc = Vector((out * 0.088, -0.084, 0.0))
        rod(p, "dark", neck * 0.03, troc, 0.031, 12)
        mbox(p, "dark", T(*troc), (0.07, 0.09, 0.1), 0.03)
        sphere_panel(p, "shell", T(*troc), 0.058, (-10, 70), _mir(out, (-70, 70)), 0.016, (8, 5))
        for lon in (-40, 0, 40):
            a = math.radians(lon if out > 0 else 180 - lon)
            q = troc + Vector((math.cos(a), 0.55, math.sin(a))).normalized() * 0.059
            rivet(p, q, q - troc, 0.0055)
        # --- o fémur: desce a direito da anca até ao joelho ---
        top, base = Vector((kx, -0.1, 0.0)), knee_c + Vector((0, 0.065, 0))
        fl = (top - base).length
        fm = frame(base, top - base, front=(0, 0, 1))
        mbox(p, "dark", sub(fm, 0, fl / 2, 0), (0.1, fl + 0.02, 0.094), 0.014, taper=(1.06, 1.04))
        prof = [(0.0, 0.098), (fl * 0.5, 0.106), (fl, 0.102)]
        dent = Dented(p, [(at(fm, out * 0.108, fl * 0.55, -0.035), 0.045, 0.013, (-out, 0, 0))])
        rev_panel(p, "shell", fm, prof, (0.0, fl), _mir(out, (-150, -40)), 0.02, (10, 6), gap=0.008)
        rev_panel(p, "shell", fm, prof, (0.0, fl), _mir(out, (40, 140)), 0.02, (10, 6), gap=0.008)
        rev_panel(dent, "shell", fm, prof, (0.0, fl), _mir(out, (-34, 34)), 0.02, (10, 8), gap=0.008)
        for lon in (-142, -48, 48, 132):
            a = math.radians(lon if out > 0 else 180 - lon)
            rivet_row(p, at(fm, 0.111 * math.cos(a), fl - 0.014, 0.111 * math.sin(a)), at(fm, 0.095 * math.cos(a), 0.012, 0.095 * math.sin(a)),
                      at(fm, math.cos(a), 0, math.sin(a)) - at(fm, 0, 0, 0), 4)
        # O feixe de molas de lâminas por fora (a fáscia lata), do trocânter ao joelho.
        leaf_spring(p, troc + Vector((out * 0.045, -0.03, 0.035)), knee_c + Vector((out * 0.112, 0.06, 0.035)), (out, 0, 0), 4)
        rust(p, at(fm, out * 0.115, fl * 0.5, 0.06), (out, 0, 0.3), length=0.06)
        # O garfo do joelho: as duas faces do fémur, redondas no eixo.
        for k in (-1, 1):
            cx = kx + k * 0.072
            mbox(p, "dark", T(cx, KNEE_Y + 0.045, 0.0), (0.022, 0.09, 0.094), 0.008)
            mtube(p, "dark", axis_frame((cx, KNEE_Y, 0), "x"), 0.05, 0.022, 18)

    # A canela e o pé ficam por baixo do joelho (para dentro): modelados com o joelho em x = 0.
    leg = p
    p = Shifted(leg, kx)
    with zone(leg, "_shin"):
        knee = Vector((0, KNEE_Y, 0))
        # --- joelho: o eixo, o cubo de roda por fora, a tampa por dentro e a joelheira ---
        mtube(p, "metal", axis_frame(knee, "x"), 0.02, 0.21, 10)
        mtube(p, "dark", axis_frame(knee, "x"), 0.054, 0.12, 20, bevel=0.005)
        hub(p, (out * 0.094, KNEE_Y, 0), out, 0.064, 0.04, 6)
        mtube(p, "metal", axis_frame((-out * 0.09, KNEE_Y, 0), ox), 0.036, 0.012, 16)
        kd = Dented(p, [((out * 0.03, KNEE_Y + 0.02, -0.105), 0.04, 0.012, (0, 0, 1))])
        sphere_panel(kd, "shell", T(0, KNEE_Y + 0.005, 0.0), 0.1, (-40, 52), (-138, -42), 0.022, (10, 8))
        for lon in (-120, -90, -60):
            a = math.radians(lon)
            rivet(p, (0.097 * math.cos(a) * 0.81, KNEE_Y + 0.07, 0.097 * math.sin(a) * 0.81), (math.cos(a), 0.6, math.sin(a)), 0.006)
        # --- canela: estrutura, a chapa da frente (com o remendo) e as laterais ---
        y_top, y_bot = KNEE_Y - 0.05, ANKLE_Y + 0.045
        mbox(p, "dark", T(0, (y_top + y_bot) / 2, 0.012), (0.09, y_top - y_bot, 0.08), 0.012)
        shin = [(y_bot, 0.082), (-0.39, 0.092), (-0.33, 0.098), (y_top, 0.096)]
        rev_panel(p, "shell", T(0, 0, 0.004), shin, (y_bot, y_top), _mir(out, (-160, -22)), 0.02, (12, 6), gap=0.006)
        rev_panel(p, "shell", T(0, 0, 0.004), shin, (y_bot, y_top), _mir(out, (-14, 30)), 0.02, (6, 6), gap=0.006)
        patch(p, plane((out * 0.03, -0.37, -0.094), (0, 0, -1), (1, 0, 0)), 0.06, 0.07)
        rivet_row(p, (-0.07, y_top - 0.01, -0.07), (0.07, y_top - 0.01, -0.07), (0, 0.3, -1), 5)
        # Os dois amortecedores atrás: o corpo, a haste cromada, o fole e os olhais.
        for u in (-0.04, 0.04):
            hi_, lo_ = Vector((u, KNEE_Y - 0.035, 0.07)), Vector((u, ANKLE_Y + 0.04, 0.074))
            mid = hi_.lerp(lo_, 0.55)
            mtube(p, "dark", frame(mid.lerp(lo_, 0.5), hi_ - lo_), 0.019, (mid - lo_).length, 12)
            rod(p, "metal", hi_, mid, 0.009, 8)
            for k in range(4):
                mring(p, "rubber", frame(hi_.lerp(mid, 0.25 + k * 0.17), hi_ - lo_), 0.014, 0.005, 12, 4)
            for end in (hi_, lo_):
                mtube(p, "metal", axis_frame(end, "x"), 0.011, 0.03, 8)
        mbox(p, "dark", T(0, KNEE_Y - 0.035, 0.07), (0.11, 0.02, 0.03), 0.004, 1)
        rust(p, (out * 0.08, KNEE_Y - 0.06, -0.02), (out, 0, -0.4), length=0.07)
        # --- tornozelo: as orelhas da canela, com o olhal à volta do eixo ---
        for k in (-1, 1):
            cx = k * 0.068
            mbox(p, "dark", T(cx, ANKLE_Y + 0.045, 0.0), (0.016, 0.085, 0.05), 0.004)
            mtube(p, "dark", axis_frame((cx, ANKLE_Y, 0), "x"), 0.034, 0.016, 16)
            rivet(p, (cx + k * 0.009, ANKLE_Y + 0.05, 0.0), (k, 0, 0), 0.006)

    with zone(leg, "_foot"):
        ankle = Vector((0, ANKLE_Y, 0))
        # --- o cubo do tornozelo, o pino e o bloco até à sapata ---
        mtube(p, "dark", axis_frame(ankle, "x"), 0.036, 0.118, 16, bevel=0.004)
        mtube(p, "metal", axis_frame(ankle, "x"), 0.013, 0.17, 8)
        hub(p, (out * 0.092, ANKLE_Y, 0), out, 0.045, 0.026, 6)
        mbox(p, "dark", T(0, (ANKLE_Y + g + 0.07) / 2 - 0.01, 0.01), (0.08, ANKLE_Y - (g + 0.07) + 0.01, 0.08), 0.01)
        # --- a sapata: chassis, os elos (até à charneira), a chapa inclinada por cima ---
        mbox(p, "dark", T(0, g + 0.05, 0.03), (0.2, 0.036, TOE_Z * -1 + 0.16), 0.01)
        track_links(p, TOE_Z + 0.002, 0.16, g)
        glacis = sub(T(0, g + 0.088, -0.04), rot=(-22, 0, 0))
        gd = Dented(p, [((out * 0.05, g + 0.1, -0.06), 0.035, 0.01, (0, -0.4, 1))])
        grid_plate(gd, "shell", glacis, 0.2, 0.15, 0.014, 6, 4)
        rivet_row(p, at(glacis, -0.085, 0.004, 0.06), at(glacis, 0.085, 0.004, 0.06), (0, 1, 0.3), 4)
        # O para-lamas e o olhal de reboque no calcanhar.
        heel = axis_frame((0, g + 0.075, 0.12), "x")
        cyl_panel(p, "shell", heel, 0.05, 0.2, (-110, 10), 0.012, (6, 1))
        mring(p, "metal", frame((0, g + 0.06, 0.175), (1, 0, 0)), 0.02, 0.006, 12, 4)
        mbox(p, "dark", T(0, g + 0.06, 0.158), (0.03, 0.03, 0.02), 0.004, 1)

    with zone(leg, "_toe"):
        # --- a ponta: dois elos, a proteção da frente e a charneira ---
        track_links(p, -0.25, TOE_Z - 0.002, g)
        nose = sub(T(0, g + 0.05, -0.215), rot=(-38, 0, 0))
        mbox(p, "shell", nose, (0.2, 0.012, 0.09), 0.006, 1)
        rivet_row(p, at(nose, -0.08, 0.006, 0.02), at(nose, 0.08, 0.006, 0.02), (0, 1, -0.6), 3)
        rod(p, "metal", (-0.105, g + 0.022, -0.252), (0.105, g + 0.022, -0.252), 0.011, 8)
        mtube(p, "metal", axis_frame((0, TOE_Y, TOE_Z), "x"), 0.009, 0.23, 8)
        for k in (-1, 1):
            mk.dome(p, "metal", axis_frame((k * 0.115, TOE_Y, TOE_Z), "x" if k > 0 else "-x"), 0.012, 0.007, 8, 2)


# ======================================================================================
# Bacia: como a de um humano, em chapa rebitada
# ======================================================================================
def pelvis_bowl(p):
    """A bacia do SALVO segue a anatomia humana:
    - as duas asas ilíacas, abertas em taça da frente (a espinha ilíaca) até ao sacro, com a crista
      rebitada por cima (a asa direita amolgada);
    - o sacro atrás, preso à coluna (a cintura), com o cabo de reboque enrolado;
    - de cada lado, o acetábulo: a taça que cobre a bola do fémur (a anca roda lá dentro), com o
      aro de borracha (o lábio);
    - o púbis à frente, a unir os dois ramos que vêm dos acetábulos, e os ísquios atrás, em baixo."""
    hx, hy, zc = HIP.x, HIP.y, 0.02
    mbox(p, "dark", T(0, 0.645, 0.03), (0.2, 0.15, 0.2), 0.03)
    # As asas ilíacas e a crista.
    prof = [(0.6, 0.17), (0.66, 0.215), (0.72, 0.25), (0.78, 0.268), (0.81, 0.262)]
    dent = Dented(p, [((0.236, 0.745, zc - 0.12), 0.05, 0.016, (-0.85, 0.0, 0.5))])
    for side, lo in ((1, (-64, 62)), (-1, (118, 244))):
        rev_panel(dent if side > 0 else p, "shell", T(0, 0, zc), prof, (0.6, 0.81), lo, 0.024, (14, 6))
        arc_tube(p, "trim", T(0, 0.812, zc), 0.262, 0.013, lo[0], lo[1], 20, 6)
        for k in range(6):
            ang = math.radians(lo[0] + (lo[1] - lo[0]) * (k + 0.5) / 6)
            rivet(p, (0.268 * math.cos(ang), 0.785, zc + 0.268 * math.sin(ang)), (math.cos(ang), 0.25, math.sin(ang)), 0.006)
        front = math.radians(lo[0] if side > 0 else lo[1])
        ball(p, "dark", (0.262 * math.cos(front), 0.78, zc + 0.262 * math.sin(front)), 0.022, 10)
    rust(p, (-0.255, 0.79, zc - 0.05), (-1, 0, -0.2), length=0.07)
    # O sacro atrás, entre as asas, com o cabo de reboque enrolado.
    sacrum = plane((0, 0.7, zc + 0.205), (0, -0.3, 1), (-1, 0, 0))
    grid_plate(p, "shell", sacrum, 0.24, 0.2, 0.016, 4, 4)
    for u in (-0.1, 0.1):
        rivet_row(p, at(sacrum, u, 0.002, -0.08), at(sacrum, u, 0.002, 0.08), (0, -0.3, 1), 4)
    for k in range(3):
        mring(p, "metal", frame((0.0, 0.69 - k * 0.004, zc + 0.226 + k * 0.014), (0, -0.3, 1)), 0.072 - k * 0.003, 0.0085, 22, 5)
    mbox(p, "rubber", sub(sacrum, 0, 0.05, 0.0), (0.03, 0.016, 0.17), 0.004, 1)
    rope(p, [(0.07, 0.66, zc + 0.25), (0.09, 0.6, zc + 0.24), (0.1, 0.55, zc + 0.22)], 0.008, "metal", sides=6, lay=0.03, ends=False)
    mring(p, "metal", frame((0.102, 0.53, zc + 0.215), (1, 0, 0)), 0.018, 0.006, 12, 4)
    # Os acetábulos (a taça por cima da bola do fémur), os ramos do púbis e os ísquios.
    for side in (-1, 1):
        c = Vector((side * hx, hy, 0.0))
        up = Vector((-side * 0.5, 1.0, 0.0)).normalized()
        lathe(p, "dark", frame(c, up), [(0.072, -0.012), (0.076, 0.016), (0.068, 0.046), (0.046, 0.066), (0.0, 0.074)], 20)
        mring(p, "rubber", frame(c - up * 0.008, up), 0.07, 0.009, 20, 5)
        bolts(p, frame(c + up * 0.05, up), 0.042, 6, size=0.006, proud=0.002)
        rod(p, "dark", c + up * 0.06, (side * 0.15, 0.665, zc), 0.036, 12)
        rod(p, "dark", c + Vector((-side * 0.035, -0.02, -0.05)), (side * 0.028, 0.55, -0.1), 0.022, 10)
        rod(p, "dark", c + Vector((-side * 0.035, -0.03, 0.05)), (side * 0.11, 0.5, 0.095), 0.022, 10)
        ball(p, "dark", (side * 0.11, 0.495, 0.1), 0.027, 10)
    mbox(p, "trim", T(0, 0.55, -0.105), (0.07, 0.065, 0.032), 0.01, 1)
    for v in (-1, 1):
        rivet(p, (0, 0.55 + v * 0.018, -0.122), (0, 0, -1), 0.006)


# ======================================================================================
# Tronco: o peito-tambor de sempre, rebitado e amolgado, com os acessórios
# ======================================================================================
C = S_CHEST
R, L = 0.3, 0.62


def chest_drum(p):
    """O tambor do peito (o mesmo do SALVO v2): chassis escuro, nervuras, tampas aparafusadas e os
    painéis curvos; agora com as filas de rebites, uma mossa grande no peito esquerdo, um remendo
    no direito e a ferrugem a escorrer das nervuras."""
    ax = axis_frame(C, "x")
    mtube(p, "dark", ax, R - 0.03, L - 0.02, 28)
    for x in (-0.2, 0.0, 0.2):
        mring(p, "dark", sub(ax, 0, x, 0), R - 0.028, 0.012, 28, 4)
    for side in (-1, 1):
        end = sub(axis_frame(C, "x" if side > 0 else "-x"), 0, L / 2, 0)
        mtube(p, "dark", end, R - 0.01, 0.03, 28)
        mring(p, "trim", sub(end, 0, 0.012, 0), R - 0.02, 0.018, 28, 6)
        bolts(p, sub(end, 0, 0.018, 0), R - 0.07, 10, size=0.011)
    # Os painéis: dorso, as duas metades do peito (a esquerda amolgada), a cinta da barriga e as costas.
    cyl_panel(p, "shell", ax, R, L - 0.04, (-48, 42), 0.035, (14, 2), gap=0.014)
    dpos, dn = on_barrel(C, R, 18, -0.17)
    dent = Dented(p, [(dpos, 0.075, 0.022, -dn), (on_barrel(C, R, -8, -0.22)[0], 0.04, 0.01, -dn)])
    for side in (-1, 1):
        cyl_panel(dent if side < 0 else p, "shell", sub(ax, 0, side * 0.175, 0), R, 0.24, (48, 132), 0.035,
                  (16, 8) if side < 0 else (12, 2), gap=0.012)
    cyl_panel(p, "trim", ax, R + 0.002, 0.2, (138, 168), 0.035, (5, 2), gap=0.01)
    cyl_panel(p, "shell", ax, R, L - 0.04, (-140, -54), 0.035, (12, 2), gap=0.014)
    core_round(p, sub(axis_frame((0, C.y - 0.02, C.z - R), "-z"), 0, 0.0, 0), 0.052)
    from mech_kit import serial
    pos, n = on_barrel(C, R, 22, 0.19)
    serial(p, plane(pos, n, (-1, 0, 0)), "02", 0.034)
    for side in (-1, 1):
        for deg in (-18, 26):
            pos, n = on_barrel(C, R, deg, side * 0.26, 0.0)
            screw(p, frame(pos, n), 0, 0)
    # Rebites ao longo das juntas dos painéis do peito.
    for x in (-0.285, -0.065, 0.065, 0.285):
        for deg in (-36, -14, 8, 30):
            pos, n = on_barrel(C, R, deg, x, 0.0)
            rivet(p, pos, n, 0.0062)
    # O remendo soldado no peito direito, por cima de um rombo antigo.
    pos, n = on_barrel(C, R, 34, 0.2)
    patch(p, plane(pos, n, (1, 0, 0)), 0.1, 0.07)
    for x, deg in ((-0.2, -2), (0.0, 46), (0.2, -30)):
        pos, n = on_barrel(C, R, deg, x)
        rust(p, pos, n, length=0.07)


def spare_links(p):
    """Elos de lagarta de reserva aparafusados à frente da barriga, como blindagem a mais: três
    sapatas com a garra para fora, os pinos e a barra que as segura."""
    for x in (-0.17, 0.0, 0.17):
        pos, n = on_barrel(C, R, -38, x, 0.0)
        f = plane(pos, n, (1, 0, 0))
        mbox(p, "dark", sub(f, 0, 0.014, 0), (0.15, 0.024, 0.075), 0.005, 1)
        mbox(p, "metal", sub(f, 0, 0.03, 0.0), (0.14, 0.01, 0.016), 0.002, 1)
        for v in (-1, 1):
            mtube(p, "metal", frame(at(f, 0, 0.016, v * 0.04), at(f, 1, 0, 0) - at(f, 0, 0, 0)), 0.008, 0.17, 8)
        mbox(p, "metal", sub(f, 0, 0.03, 0.028), (0.02, 0.014, 0.02), 0.003, 1)
    a, _ = on_barrel(C, R + 0.045, -38, -0.27, 0.0)
    b, _ = on_barrel(C, R + 0.045, -38, 0.27, 0.0)
    rod(p, "metal", a, b, 0.009, 8)
    for x in (-0.27, 0.27):
        pos, n = on_barrel(C, R, -38, x, 0.0)
        mbox(p, "dark", frame(pos + n * 0.022, n), (0.03, 0.045, 0.03), 0.005, 1)
        mk.dome(p, "metal", frame(pos + n * 0.046, n), 0.012, 0.008, 10, 3)
    pos, n = on_barrel(C, R + 0.04, -46, 0.17, 0.0)
    rust(p, pos, n, length=0.05)


def radio_pack(p):
    """As costas: o rádio de campanha numa grade (a antena de chicote dobrada, os botões, o
    mostrador aceso e o auscultador pendurado no cabo enrolado), o bidão à direita e a pá de
    campanha à esquerda, presos por cintas; os dois bocais de propulsão ficam por baixo."""
    zb = C.z + R + 0.03
    # A grade de tubo onde vai tudo.
    for x in (-0.28, 0.3):
        rod(p, "dark", (x, 0.98, zb), (x, 1.4, zb), 0.012, 8)
    for y in (1.0, 1.38):
        rod(p, "dark", (-0.3, y, zb), (0.32, y, zb), 0.012, 8)
    for x in (-0.28, 0.3):
        for y in (1.0, 1.38):
            mbox(p, "dark", T(x, y, zb - 0.02), (0.03, 0.03, 0.04), 0.005, 1)
    # O rádio.
    box = T(0.04, 1.2, zb + 0.08)
    mbox(p, "shell", box, (0.24, 0.3, 0.13), 0.02)
    face = sub(box, 0, 0.0, 0.066)
    mbox(p, "dark", face, (0.2, 0.24, 0.01), 0.006, 1)
    dial = axis_frame(at(face, -0.05, 0.06, 0.008), "z")
    mring(p, "metal", dial, 0.03, 0.006, 16, 4)
    mtube(p, "glow", dial, 0.025, 0.006, 16)
    vents(p, sub(face, 0.05, 0.06, 0.006, rot=(90, 0, 0)), 4, 0.07, depth=0.008, spacing=0.016)
    for i, u in enumerate((-0.06, 0.0, 0.06)):
        k = axis_frame(at(face, u, -0.07, 0.012), "z")
        mtube(p, "dark", k, 0.016, 0.016, 12)
        mtube(p, "metal", sub(k, 0, 0.01, 0), 0.008, 0.008, 8)
    rod(p, "metal", at(box, -0.08, 0.16, 0.0), at(box, -0.08, 0.19, 0.0), 0.007, 6)
    rod(p, "metal", at(box, 0.08, 0.16, 0.0), at(box, 0.08, 0.19, 0.0), 0.007, 6)
    rod(p, "metal", at(box, -0.08, 0.19, 0.0), at(box, 0.08, 0.19, 0.0), 0.007, 6)
    for u in (-1, 1):
        for v in (-1, 1):
            rivet(p, at(box, u * 0.105, v * 0.13, 0.066), (0, 0, 1), 0.006)
    rust(p, at(box, 0.1, -0.08, 0.066), (0, 0, 1), length=0.06)
    # A antena de chicote: a base e a vara a dobrar-se para trás, com a ponta.
    base = at(box, 0.09, 0.15, -0.02)
    mtube(p, "dark", frame(base + Vector((0, 0.02, 0)), (0, 1, 0)), 0.014, 0.04, 10)
    whip = [base + Vector(d) for d in ((0, 0.04, 0), (0.005, 0.28, 0.02), (0.01, 0.5, 0.08), (0.014, 0.64, 0.2), (0.016, 0.7, 0.34))]
    bar(p, whip, 0.0055, "dark", per=6)
    ball(p, "metal", whip[-1], 0.012, 8)
    # O auscultador pendurado do lado esquerdo e o cabo enrolado em espiral até ao rádio.
    hs = Vector((-0.1, 1.15, zb + 0.13))
    mk.capsule(p, "dark", frame(hs, (0, 1, 0)), 0.018, 0.13, 10)
    for v in (-1, 1):
        mtube(p, "dark", frame(hs + Vector((0, v * 0.06, 0.012)), (0, 0, 1)), 0.022, 0.02, 12)
    coil = []
    a0, a1 = hs + Vector((0, -0.07, 0)), at(box, -0.12, -0.1, 0.03)
    for k in range(37):
        t = k / 36
        q = a0.lerp(a1, t) + Vector((0, -0.05 * math.sin(math.pi * t), 0))
        ang = t * math.tau * 6
        coil.append(q + Vector((0.012 * math.cos(ang), 0, 0.012 * math.sin(ang))))
    rope(p, coil, 0.0032, "rubber", sides=5, per=1, ends=False, twist=0.0)
    # O bidão à direita, com as cintas.
    can = T(0.245, 1.17, zb + 0.06)
    mbox(p, "shell", can, (0.12, 0.2, 0.09), 0.012)
    for s in (-1, 1):
        mbox(p, "shell", sub(can, 0, 0, 0.046, rot=(0, 0, s * 35)), (0.012, 0.2, 0.006), 0.002, 1)
    for u in (-0.03, 0.0, 0.03):
        rod(p, "metal", at(can, u, 0.1, -0.02), at(can, u, 0.12, 0.0), 0.006, 6)
    mtube(p, "dark", frame(at(can, 0.04, 0.11, 0.02), (0, 1, 0)), 0.014, 0.02, 10)
    for v in (-0.05, 0.05):
        mbox(p, "rubber", sub(can, 0, v, 0), (0.13, 0.018, 0.1), 0.004, 1)
    # A pá de campanha à esquerda: o cabo de madeira, a pega em D e a lâmina para baixo.
    sx, sz = -0.2, zb + 0.07
    rod(p, "trim", (sx, 1.0, sz), (sx, 1.38, sz), 0.013, 8)
    arc_tube(p, "metal", frame((sx, 1.42, sz), (0, 0, 1)), 0.03, 0.007, 0, 180, 10, 5)
    rod(p, "metal", (sx - 0.03, 1.42, sz), (sx + 0.03, 1.42, sz), 0.007, 6)
    blade = [(-0.05, 0.0), (0.05, 0.0), (0.055, -0.1), (0.0, -0.15), (-0.055, -0.1)]
    extruded(p, "metal", sub(T(sx, 1.0, sz), rot=(0, 0, 0)), blade, 0.008)
    for y in (1.08, 1.3):
        mbox(p, "rubber", T(sx, y, sz - 0.01), (0.05, 0.022, 0.05), 0.004, 1)
    # Os dois bocais de propulsão por baixo do rádio, no seu suporte.
    for side in (-1, 1):
        mbox(p, "dark", T(side * 0.11, 1.005, zb + 0.04), (0.09, 0.05, 0.08), 0.008)
        noz = axis_frame((side * 0.11, C.y - 0.175, zb + 0.04), "-y")
        lathe(p, "metal", noz, [(0.055, -0.03), (0.06, 0.0), (0.075, 0.07), (0.08, 0.09), (0.07, 0.092)], 18)
        mtube(p, "glow", sub(noz, 0, 0.08, 0), 0.05, 0.004, 16)


def salvo_torso(p, with_neck=False):
    """O tronco do SALVO v3: o peito-tambor rebitado, os elos de reserva, as costas com o rádio, a
    cintura de sempre e a bacia nova (como a de um humano)."""
    chest_drum(p)
    spare_links(p)
    radio_pack(p)
    waist(p, 0.69, C.y - R + 0.03, 0.15)
    pelvis_bowl(p)


def salvo_hull(p):
    """O SALVO continua sem cara: a caixa de cantos redondos encaixada no tambor do peito, com a
    marca da unidade onde estaria a cara, o sensor pequeno, as cúpulas dos lados e a pega; agora
    rebitada, com um remendo de lado, ferrugem a escorrer e o rolo da rede de camuflagem atado
    atrás da pega."""
    from mech_kit import dome, inspection_label, serial
    salvo_torso(p)
    y = SH_Y
    mk.HEADS["salvo3_hull"] = {"top": round(y + 0.15, 3), "center": round(y, 3), "aspect": 1.0}
    box = T(0, y, C.z - 0.03)
    mbox(p, "dark", sub(box, 0, -0.06, 0.03), (0.4, 0.2, 0.34), 0.06)
    mbox(p, "shell", box, (0.44, 0.28, 0.4), 0.1, 3)
    face = sub(box, 0, 0.0, -0.2)
    mbox(p, "trim", face, (0.3, 0.19, 0.02), 0.012, 1)
    mark = sub(face, 0, 0.01, -0.012)
    for k in range(4):
        a = k * 90 + 45
        d = (math.cos(math.radians(a)), math.sin(math.radians(a)))
        mbox(p, "team", sub(mark, d[0] * 0.03, d[1] * 0.03, 0, rot=(0, 0, a + 90)), (0.05, 0.014, 0.006), 0.003, 1)
    for u in (-1, 1):
        mbox(p, "dark", sub(face, u * 0.11, -0.06, -0.012), (0.04, 0.008, 0.006), 0.002, 1)
    # Os rebites à volta da placa da cara.
    for v in (-0.082, 0.082):
        rivet_row(p, at(face, -0.13, v, -0.011), at(face, 0.13, v, -0.011), (0, 0, -1), 6)
    cam = axis_frame(at(box, 0.13, 0.09, -0.205), "-z")
    mtube(p, "dark", cam, 0.02, 0.02, 12)
    mtube(p, "glow", sub(cam, 0, 0.011, 0), 0.008, 0.004, 8)
    rust(p, at(box, 0.13, 0.065, -0.212), (0, 0, -1), length=0.05, width=0.012)
    for side in (-1, 1):
        cap = axis_frame((side * 0.22, y - 0.01, C.z - 0.02), "x" if side > 0 else "-x")
        mtube(p, "dark", cap, 0.1, 0.03, 20)
        dome(p, "trim", sub(cap, 0, 0.012, 0), 0.09, 0.05, 20, 5)
        bolts(p, sub(cap, 0, 0.016, 0), 0.094, 6, size=0.008)
        mbox(p, "dark", T(side * 0.14, y + 0.17, C.z), (0.04, 0.07, 0.05), 0.012)
    rod(p, "metal", (-0.16, y + 0.21, C.z), (0.16, y + 0.21, C.z), 0.018, 12)
    mtube(p, "rubber", axis_frame((0, y + 0.21, C.z), "x"), 0.024, 0.14, 12)
    mbox(p, "team", T(0, y + 0.141, C.z + 0.08), (0.24, 0.01, 0.06), 0.004, 1)
    serial(p, plane((0.1, y - 0.02, C.z + 0.171), (0, 0, 1), (1, 0, 0)), "02", 0.04)
    inspection_label(p, plane((-0.12, y + 0.03, C.z + 0.172), (0, 0, 1), (1, 0, 0)), 0.08, 0.045)
    # O remendo no lado direito da caixa.
    patch(p, plane((0.222, y - 0.04, C.z - 0.1), (1, 0, 0), (0, 0, -1)), 0.1, 0.07)
    # O rolo da rede de camuflagem atrás da pega, atado com duas cintas e as pontas da corda.
    roll = axis_frame((0, y + 0.185, C.z + 0.12), "x")
    mtube(p, "trim", roll, 0.045, 0.34, 14)
    for x in (-0.17, 0.17):
        lathe(p, "trim", axis_frame((x, y + 0.185, C.z + 0.12), "x" if x > 0 else "-x"),
              [(0.045, 0.0), (0.04, 0.012), (0.026, 0.018), (0.0, 0.02)], 12)
    for x in (-0.1, 0.1):
        mring(p, "rubber", axis_frame((x, y + 0.185, C.z + 0.12), "x"), 0.048, 0.006, 14, 4)
    for x in (-0.06, 0.04, 0.12):
        rope(p, [(x, y + 0.15, C.z + 0.16), (x + 0.01, y + 0.1, C.z + 0.17), (x + 0.005, y + 0.06, C.z + 0.172)], 0.004, "trim",
             sides=5, per=3, ends=False)


# ======================================================================================
# Ombros: a ombreira rebitada à esquerda e o lança-foguetes antigo à direita
# ======================================================================================
SHOULDER_Y = SALVO["shoulder_y"]
DRUM_X = 0.4705                             # o tambor do ombro (mech_parts.shoulder com 0,35 e 0,09)
POD = Vector((0.505, 1.49, 0.01))           # o centro da caixa do casulo
POD_W, POD_H, POD_D = 0.27, 0.2, 0.38
POD_TUBES = [(u, v) for v in (0.05, -0.05) for u in (-0.06, 0.06)]
PIECES = []


def K(t, off=(0.0, 0.0, 0.0), axis=(1.0, 0.0, 0.0), deg=0.0):
    return (t, off, axis, deg)


def piece(name, parent, pivot, keys, show=None, track="deploy"):
    """Regista uma peça que se mexe: o nome do nó no jogo, o pai ("Arm", "Gun", outra peça ou
    "Body"), o pivô, as chaves e a pista. As do braço estão no referencial do antebraço (FM:
    u, s, w); as do casulo ("volley") no espaço do corpo."""
    def register(fn):
        PIECES.append({"fn": fn, "name": name, "parent": parent, "pivot": pivot, "keys": keys, "show": show, "track": track})
        return fn
    return register


def pauldron(p):
    """A ombreira esquerda: a cúpula de chapa (amolgada por fora), a orla com os rebites, o suporte
    e a risca da equipa."""
    x, y = -DRUM_X, SHOULDER_Y
    mbox(p, "dark", T(x, y + 0.1, 0.01), (0.07, 0.06, 0.1), 0.012, 1)
    m = T(x - 0.02, y + 0.03, 0.01)
    c = Vector((x - 0.02, y + 0.03, 0.01))
    dent = Dented(p, [(c + Vector((-0.134, 0.134, 0.0)), 0.06, 0.02, (0.7, -0.7, 0.0)),
                      (c + Vector((-0.1, 0.12, -0.09)), 0.035, 0.01, (0.5, -0.6, 0.6))])
    sphere_panel(dent, "shell", m, 0.19, (18, 78), (100, 260), 0.035, (16, 9))
    sphere_panel(p, "trim", m, 0.195, (4, 16), (100, 260), 0.03, (14, 2), gap=0.006)
    for lon in range(112, 260, 18):
        a, lat = math.radians(lon), math.radians(17)
        q = c + Vector((math.cos(lat) * math.cos(a), math.sin(lat), math.cos(lat) * math.sin(a))) * 0.2
        rivet(p, q, q - c, 0.0062)
    mbox(p, "team", T(x - 0.07, y + 0.2, 0.01), (0.1, 0.01, 0.16), 0.004, 1)
    rust(p, c + Vector((-0.17, 0.05, 0.06)), (-1, 0.3, 0.3), length=0.06)


def pod_housing(p):
    """O lança-foguetes do ombro direito (a parte fixa): o suporte e a calha, a caixa de chapa
    rebitada aberta em cima (a de fora amolgada, com a risca da equipa), a frente com as quatro
    bocas e as charneiras da tampa atrás."""
    x, y = DRUM_X, SHOULDER_Y
    mbox(p, "dark", T(x, y + 0.11, 0.01), (0.08, 0.08, 0.14), 0.012)
    mbox(p, "metal", T(x, y + 0.16, 0.01), (0.1, 0.02, 0.3), 0.006, 1)
    c, w, h, d = POD, POD_W, POD_H, POD_D
    mbox(p, "dark", T(c.x, c.y - h / 2 + 0.03, c.z), (w - 0.03, 0.04, d - 0.03), 0.01, 1)
    grid_plate(p, "shell", plane((c.x, c.y - h / 2, c.z), (0, -1, 0), (1, 0, 0)), w, d, 0.014, 4, 6)
    outer = Dented(p, [((c.x + w / 2, c.y + 0.02, c.z + 0.05), 0.06, 0.016, (-1, 0, 0))])
    grid_plate(outer, "shell", plane((c.x + w / 2, c.y, c.z), (1, 0, 0), (0, 0, -1)), d, h, 0.014, 10, 6)
    grid_plate(p, "shell", plane((c.x - w / 2, c.y, c.z), (-1, 0, 0), (0, 0, 1)), d, h, 0.014, 4, 3)
    grid_plate(p, "shell", plane((c.x, c.y, c.z + d / 2), (0, 0, 1), (-1, 0, 0)), w, h, 0.014, 4, 3)
    front = plane((c.x, c.y, c.z - d / 2), (0, 0, -1), (1, 0, 0))
    grid_plate(p, "shell", front, w, h, 0.014, 4, 3)
    for u, v in POD_TUBES:
        mring(p, "dark", frame(at(front, u, 0.004, v), (0, 0, -1)), 0.04, 0.008, 16, 4)
        mtube(p, "dark", frame(at(front, u, -0.004, v), (0, 0, -1)), 0.036, 0.012, 16)
    for sx in (-1, 1):
        for sz in (-1, 1):
            rivet_row(p, (c.x + sx * (w / 2 + 0.001), c.y - h / 2 + 0.015, c.z + sz * (d / 2 - 0.015)),
                      (c.x + sx * (w / 2 + 0.001), c.y + h / 2 - 0.015, c.z + sz * (d / 2 - 0.015)), (sx, 0, 0), 4)
    mbox(p, "team", T(c.x + w / 2 + 0.002, c.y - 0.04, c.z - 0.06), (0.006, 0.05, 0.2), 0.002, 1)
    rust(p, (c.x + w / 2 + 0.002, c.y + 0.06, c.z + 0.15), (1, 0, 0), length=0.08)
    for u in (-0.1, 0.1):
        mtube(p, "metal", axis_frame((c.x + u, c.y + h / 2 + 0.004, c.z + d / 2), "x"), 0.01, 0.05, 8)


@piece("PodLid", "Body", (POD.x, POD.y + POD_H / 2, POD.z + POD_D / 2),
       [K(0.0), K(0.08), K(0.34, deg=112.0), K(1.0, deg=112.0)], track="volley")
def salvo2_pod_lid(p):
    """A tampa do casulo: abre-se para trás na charneira e fica em pé enquanto os foguetes saem."""
    c, w, h, d = POD, POD_W, POD_H, POD_D
    top = plane((c.x, c.y + h / 2 + 0.014, c.z), (0, 1, 0), (1, 0, 0))
    grid_plate(p, "shell", top, w + 0.012, d + 0.012, 0.014, 4, 6)
    for su in (-1, 1):
        rivet_row(p, at(top, su * (w / 2 - 0.01), 0.001, -d / 2 + 0.02), at(top, su * (w / 2 - 0.01), 0.001, d / 2 - 0.02), (0, 1, 0), 6)
    mbox(p, "team", sub(top, 0, 0.002, 0.0), (0.1, 0.006, 0.22), 0.002, 1)
    rod(p, "metal", at(top, -0.05, 0.01, d / 2 - 0.02), at(top, 0.05, 0.01, d / 2 - 0.02), 0.007, 6)
    for u in (-0.05, 0.05):
        rod(p, "metal", at(top, u, 0.001, d / 2 - 0.02), at(top, u, 0.01, d / 2 - 0.02), 0.007, 6)
    mtube(p, "metal", axis_frame((c.x, c.y + h / 2 + 0.004, c.z + d / 2), "x"), 0.011, 0.12, 8)


@piece("PodRack", "Body", (POD.x, POD.y - 0.06, POD.z + 0.15),
       [K(0.0), K(0.22), K(0.62, (0.0, 0.11, 0.0), deg=14.0), K(1.0, (0.0, 0.11, 0.0), deg=14.0)], track="volley")
def salvo2_pod_rack(p):
    """A grade com os quatro foguetes: sobe com as pontas para cima antes da rajada."""
    c, d = POD, POD_D
    for u in (-0.06, 0.06):
        rod(p, "dark", (c.x + u, c.y - 0.075, c.z + 0.16), (c.x + u, c.y - 0.075, c.z - 0.15), 0.01, 8)
    for z in (0.12, -0.1):
        rod(p, "dark", (c.x - 0.09, c.y - 0.075, c.z + z), (c.x + 0.09, c.y - 0.075, c.z + z), 0.009, 8)
    for u, v in POD_TUBES:
        tail, nose = Vector((c.x + u, c.y + v, c.z + 0.125)), Vector((c.x + u, c.y + v, c.z - d / 2 + 0.03))
        m = frame(nose, (0, 0, -1))
        body = (tail - nose).length - 0.07
        mtube(p, "dark", frame(tail.lerp(nose, 0.5) + Vector((0, 0, 0.035)), (0, 0, -1)), 0.031, body, 14)
        lathe(p, "metal", sub(m, 0, -0.07, 0), [(0.031, 0.0), (0.029, 0.025), (0.02, 0.05), (0.008, 0.066), (0.0, 0.07)], 14)
        mring(p, "team", sub(m, 0, -0.09, 0), 0.032, 0.005, 14, 4)
        for k in range(4):
            a = k * 90 + 45
            mbox(p, "dark", sub(frame(tail, (0, 0, 1)), math.cos(math.radians(a)) * 0.034, 0.008, math.sin(math.radians(a)) * 0.034,
                                rot=(0, -a, 0)), (0.026, 0.04, 0.004), 0.001, 1)
        mtube(p, "glow", frame(tail + Vector((0, 0, 0.004)), (0, 0, 1)), 0.016, 0.006, 10)


def salvo_upper_arm(p, side, pin, elbow):
    """Braço de cima: o olhal no garfo do ombro, a viga, o cilindro hidráulico à frente (bíceps) e
    outro atrás, a chapa rebitada por fora (amolgada no direito) e o cotovelo de cubo de roda."""
    mtube(p, "dark", axis_frame(pin, "z"), 0.036, 0.08, 14)
    bolts(p, sub(axis_frame(pin, "z"), 0, 0.042, 0), 0.024, 4, size=0.005, proud=0.002)
    rod(p, "dark", pin, elbow + Vector((0, 0.06, 0)), 0.046, 12)
    piston(p, pin + Vector((0, -0.03, -0.058)), elbow + Vector((0, 0.045, -0.062)), 0.018)
    piston(p, pin + Vector((0, -0.04, 0.055)), elbow + Vector((0, 0.05, 0.058)), 0.013)
    mid = pin.lerp(elbow, 0.52)
    plate = plane(mid + Vector((side * 0.064, 0, 0)), (side, 0, 0), (0, 0, -side))
    dents = [(mid + Vector((side * 0.064, 0.02, -0.02)), 0.04, 0.012, (-side, 0, 0))] if side > 0 else []
    grid_plate(Dented(p, dents), "shell", plate, 0.11, 0.17, 0.016, 6, 8)
    for v in (-0.07, 0.07):
        rivet_row(p, at(plate, -0.045, 0.002, v), at(plate, 0.045, 0.002, v), (side, 0, 0), 3)
    hub(p, elbow, side, 0.056, 0.11, 6)
    rust(p, at(plate, 0.03, 0.002, -0.05), (side, 0, 0), length=0.05)


# ======================================================================================
# A mão de luva de trabalho (três dedos e o polegar) e o braço esquerdo
# ======================================================================================
FINGERS = ((0.044, 0.036, 0.028), (0.048, 0.038, 0.03), (0.042, 0.034, 0.026))
POSES = {"relaxed": ((22, 28, 18), (14, 18)), "fist": ((84, 98, 76), (40, 50))}


def salvo_hand(p, m, side, pose="relaxed", s=1.32):
    """Mão em `m`: origem no pulso, +Y para os dedos, -Z para a palma, o polegar para o lado `side`.
    A palma escura com a chapa das costas rebitada e o protetor dos nós; três dedos grossos e o
    polegar que se opõe, cada falange com a sua placa e a almofada de borracha na ponta."""
    bends, thumb = POSES[pose]
    width, length, thick = 0.1 * s, 0.09 * s, 0.042 * s
    palm = sub(m, 0, length / 2 + 0.012 * s, 0)
    mbox(p, "dark", palm, (width, length, thick), 0.012 * s, 1)
    back = sub(palm, 0, 0.004 * s, thick / 2 + 0.006 * s)
    mbox(p, "shell", back, (width * 0.94, length * 0.84, 0.014 * s), 0.006 * s, 1)
    n = at(back, 0, 0, 1) - at(back, 0, 0, 0)
    for u in (-1, 1):
        for v in (-1, 1):
            rivet(p, at(back, u * width * 0.34, v * length * 0.3, 0.008 * s), n, 0.005 * s)
    mbox(p, "trim", sub(back, 0, length * 0.42, 0.004 * s), (width * 0.98, 0.016 * s, 0.012 * s), 0.004 * s, 1)
    fw = width / 3 * 0.86
    for i, lengths in enumerate(FINGERS):
        u = side * (1 - i) * width / 3
        base = sub(palm, u, length / 2 + 0.003 * s, 0)
        mtube(p, "metal", sub(base, rot=(0, 0, 90)), thick * 0.3, fw * 1.1, 10)
        finger_chain(p, base, [x * s for x in lengths], bends, fw, thick * 0.66)
    # O polegar opõe-se aos dedos; no punho deita-se atravessado sobre as falanges do meio.
    if pose == "fist":
        tb = thumb_frame(palm, side, (0.032 * s, -0.005 * s, -0.03 * s), (0, 0.7, -0.71), (-1, 0, 0.35))
    else:
        tb = sub(palm, side * width * 0.48, -length * 0.15, -thick * 0.18, rot=(0, side * 50, -side * 36))
    mtube(p, "dark", tb, thick * 0.44, thick * 0.6, 12)
    finger_chain(p, sub(tb, 0, 0.03 * s, 0), [0.036 * s, 0.03 * s], thumb, fw * 1.05, thick * 0.68)


def left_forearm(p):
    """O antebraço esquerdo: o chassis torneado, as chapas curvas com as cintas rebitadas, dois
    cilindros de recuo ao longo dele, o pulso de dois eixos e a mão de luva."""
    e, wr = SALVO["elbow_l"], SALVO["wrist_l"]
    m = frame(e, wr - e, front=(0.3, 0, -1))
    length = (wr - e).length
    mbox(p, "dark", sub(m, 0, 0.02, 0), (0.08, 0.07, 0.09), 0.012, 1)
    lathe(p, "dark", sub(m, 0, 0.05, 0), [(0.08, 0.0), (0.12, 0.05), (0.125, length * 0.6), (0.095, length - 0.05)], 20, True, True)
    dent = Dented(p, [(at(m, -0.13, length * 0.45, 0.02), 0.04, 0.012, at(m, 1, 0, 0) - at(m, 0, 0, 0))])
    for lo in ((-60, 60), (70, 190), (200, 290)):
        cyl_panel(dent if lo[0] == 70 else p, "shell", sub(m, 0, 0.05 + length * 0.4, 0), 0.14, length * 0.46, lo, 0.03, (10, 5), gap=0.012)
    for v in (0.07, length * 0.72):
        mring(p, "trim", sub(m, 0, v, 0), 0.135, 0.016, 22, 5)
        for k in range(6):
            a = math.radians(k * 60 + 15)
            rivet(p, at(m, math.cos(a) * 0.15, v, math.sin(a) * 0.15), at(m, math.cos(a), 0, math.sin(a)) - at(m, 0, 0, 0), 0.0055)
    for u in (-1, 1):
        piston(p, at(m, u * 0.1, 0.06, -0.09), at(m, u * 0.1, length - 0.06, -0.08), 0.012)
    mbox(p, "glow", sub(m, -0.05, length * 0.45, 0.14), (0.03, 0.03, 0.01), 0.004, 1)
    rust(p, at(m, 0.14, length * 0.3, 0.0), at(m, 1, 0, 0) - at(m, 0, 0, 0), length=0.05)
    wrist = sub(m, 0, length, 0)
    mtube(p, "dark", sub(wrist, 0, -0.02, 0), 0.07, 0.05, 16, bevel=0.004)
    mring(p, "metal", sub(wrist, 0, 0.004, 0), 0.066, 0.009, 16, 5)
    for k in range(3):
        mring(p, "rubber", sub(wrist, 0, 0.014 + k * 0.011, 0), 0.05 - k * 0.003, 0.008, 14, 4)
    mtube(p, "metal", sub(wrist, 0, 0.03, 0, rot=(0, 0, 90)), 0.014, 0.11, 8)
    salvo_hand(p, sub(wrist, 0, 0.034, 0, rot=(0, -90, 0)), side=1, pose="relaxed", s=1.5)


def salvo_arms_static(p):
    """A peça "salvo2_arm" (junta Arm): os dois braços de cima com os cotovelos e o braço esquerdo
    com a mão. O antebraço direito (que se transforma) é peça à parte."""
    pin = Vector((DRUM_X, SHOULDER_Y - 0.12, 0.01))
    salvo_upper_arm(p, -1, Vector((-pin.x, pin.y, pin.z)), SALVO["elbow_l"])
    salvo_upper_arm(p, 1, pin, SALVO["elbow_r"])
    left_forearm(p)


def salvo_shoulders(p):
    """Os ombros: as juntas de sempre (mech_parts.shoulder), a ombreira rebitada à esquerda e a
    parte fixa do casulo à direita (a tampa e a grade são peças que se mexem)."""
    for side in (-1, 1):
        shoulder(p, side, 0.35, SHOULDER_Y, 0.01, 0.11, 0.086, 0.09)
    pauldron(p)
    pod_housing(p)


# ======================================================================================
# O braço direito que se transforma na metralhadora pesada (pista "deploy": 0 = mão, 1 = arma).
# Cada peça é modelada na posição de arma, menos a mão (modelada como mão); as chaves dizem o
# deslocamento e a rotação em relação a essa posição, no referencial do antebraço (u para fora,
# s ao longo do cano, w para cima). A ordem:
#   0,00-0,10  os dedos fecham (troca-se a mão aberta pelo punho);
#   0,10-0,36  o punho dobra para trás e corre para baixo da culatra; o cotovelo sobe;
#   0,36-0,46  as portinholas da boca correm para os lados;
#   0,46-0,76  o cano sai em dois troços: a camisa de arrefecimento furada e o cano com o
#              quebra-chamas e a mira de ponto;
#   0,62-0,80  a tampa de alimentação abre, a cinta de balas entra na culatra e a tampa fecha;
#   0,78-0,90  a pega de transporte levanta-se, a alavanca de armar recua e volta e a alça de
#              mira levanta.
# ======================================================================================
E_R = SALVO["elbow_r"]
MUZ = SALVO["muzzle"]
AXIS = (MUZ - E_R).normalized()
REACH = (MUZ - E_R).length
FM = frame(E_R, AXIS, front=(0, 1, 0))
H0, H1 = 0.07, 0.46                 # a caixa da culatra, ao longo do antebraço
HW, HH = 0.098, 0.085               # meia largura e meia altura da culatra
COVER0 = 0.24                       # onde começa a tampa de alimentação
JACKET = (0.44, 0.74, 0.052)        # a camisa de arrefecimento (s0, s1, raio)
BARREL = (0.72, REACH, 0.028)       # o cano da frente (o cano do jogo)
BOX = Vector((HW + 0.075, 0.27, -0.025))   # a caixa de munição, por fora do antebraço
WRIST0 = Vector((0.0, 0.5, -0.045))   # o pulso (posição de mão)


def F(u, s, w, rot=(0, 0, 0)):
    return sub(FM, u, s, w, rot=rot)


def _fm(u, s, w):
    return at(FM, u, s, w)


def _fd(u, s, w):
    return (FM.to_3x3() @ Vector((u, s, w))).normalized()


@piece("RForearm", "Arm", (0, 0, 0), [K(0.0, deg=-62.0), K(0.36)])
def salvo2_rforearm(p):
    """A caixa da culatra da metralhadora (fica sempre): os olhais do cotovelo, as paredes ocas, as
    chapas dos lados rebitadas (a de fora amolgada), a chapa de cima de trás, a moldura da boca, as
    calhas do punho por baixo, a calha da cinta e a caixa de munição pendurada por fora."""
    mid = (H0 + H1) / 2
    for sx in (-1, 1):
        mtube(p, "dark", F(sx * 0.072, 0.0, 0.0, rot=(0, 0, 90)), 0.054, 0.018, 18)
        mbox(p, "dark", F(sx * 0.072, 0.045, -0.02), (0.018, 0.09, 0.09), 0.006, 1)
        mbox(p, "dark", F(sx * (HW - 0.008), mid, 0), (0.016, H1 - H0, HH * 2), 0.006)
    mbox(p, "dark", F(0, mid, -HH + 0.008), (HW * 2, H1 - H0, 0.016), 0.006)
    mbox(p, "dark", F(0, (H0 + COVER0) / 2, HH - 0.008), (HW * 2, COVER0 - H0, 0.016), 0.006)
    mbox(p, "dark", F(0, H0 + 0.02, 0), (HW * 2, 0.04, HH * 2), 0.01)
    outer = plane(_fm(HW + 0.008, mid, 0), _fd(1, 0, 0), _fd(0, 1, 0))
    grid_plate(Dented(p, [(_fm(HW + 0.008, mid - 0.06, 0.03), 0.04, 0.012, _fd(-1, 0, 0))]), "shell", outer, H1 - H0, HH * 2 + 0.01, 0.014, 10, 5)
    inner = plane(_fm(-HW - 0.008, mid, 0), _fd(-1, 0, 0), _fd(0, -1, 0))
    grid_plate(p, "shell", inner, H1 - H0, HH * 2 + 0.01, 0.014, 4, 2)
    top = plane(_fm(0, (H0 + COVER0) / 2, HH + 0.008), _fd(0, 0, 1), _fd(1, 0, 0))
    grid_plate(p, "shell", top, HW * 2 + 0.01, COVER0 - H0, 0.014, 2, 3)
    for sx in (-1, 1):
        for w in (HH - 0.014, 0.0, -HH + 0.014):
            rivet_row(p, _fm(sx * (HW + 0.009), H0 + 0.02, w), _fm(sx * (HW + 0.009), H1 - 0.02, w), _fd(sx, 0, 0), 6)
    mbox(p, "team", F(0, (H0 + COVER0) / 2, HH + 0.016), (0.05, 0.1, 0.004), 0.002, 1)
    # A moldura da frente com a boca no meio e o aro.
    for w in (HH - 0.02, -HH + 0.02):
        mbox(p, "trim", F(0, H1, w), (HW * 2, 0.02, 0.04), 0.004, 1)
    for u in (-(HW - 0.02), HW - 0.02):
        mbox(p, "trim", F(u, H1, 0), (0.04, 0.02, HH * 2 - 0.08), 0.003, 1)
    mring(p, "metal", F(0, H1 + 0.011, 0), 0.058, 0.008, 20, 4)
    # As calhas do punho por baixo e a calha da cinta (a janela de alimentação) por fora, em cima.
    for u in (-0.04, 0.04):
        rod(p, "metal", _fm(u, H0 + 0.05, -HH - 0.014), _fm(u, H1, -HH - 0.014), 0.006, 8)
    mbox(p, "dark", F(HW + 0.004, 0.35, HH - 0.03), (0.016, 0.1, 0.045), 0.004, 1)
    mbox(p, "metal", F(HW + 0.014, 0.35, HH - 0.052), (0.02, 0.11, 0.008), 0.002, 1)
    # A caixa de munição pendurada por fora: a lata com a tampa, a pega, o fecho e as riscas.
    box = F(*BOX)
    mbox(p, "shell", box, (0.1, 0.22, 0.14), 0.01)
    mbox(p, "trim", sub(box, 0, 0, 0.068), (0.104, 0.224, 0.014), 0.004, 1)
    rod(p, "metal", at(box, 0.0, -0.06, 0.078), at(box, 0.0, -0.06, 0.1), 0.006, 6)
    rod(p, "metal", at(box, 0.0, 0.06, 0.078), at(box, 0.0, 0.06, 0.1), 0.006, 6)
    rod(p, "metal", at(box, 0.0, -0.06, 0.1), at(box, 0.0, 0.06, 0.1), 0.006, 6)
    mbox(p, "metal", sub(box, 0.052, 0.09, 0.05), (0.008, 0.03, 0.03), 0.002, 1)
    for v in (-0.05, 0.05):
        mbox(p, "trim", sub(box, 0.052, v, -0.01), (0.003, 0.06, 0.012), 0.001, 1)
    mbox(p, "dark", sub(box, -0.054, 0, 0), (0.012, 0.18, 0.1), 0.003, 1)
    rust(p, at(box, 0.051, -0.08, 0.03), _fd(1, 0, 0), _fd(0, 0, -1), length=0.06)
    rust(p, _fm(HW + 0.017, 0.16, 0.05), _fd(1, 0, 0), _fd(0, 0, -1), length=0.06)
    from mech_kit import cable
    cable(p, [_fm(-0.075, 0.0, 0.0), _fm(-0.09, 0.08, 0.04), _fm(-0.11, H1 - 0.08, 0.04), _fm(-0.1, H1 - 0.03, 0.02)], 0.007)


HAND_KEYS = [K(0.0), K(0.1), K(0.22, (0, -0.02, -0.04), deg=-90.0), K(0.36, (0, -0.1, -0.13), deg=-180.0),
             K(0.44, (0, -0.1, -0.13), deg=-180.0)]


def _right_hand(p, pose):
    wrist = F(*WRIST0)
    mtube(p, "dark", wrist, 0.034, 0.04, 12)
    mring(p, "metal", sub(wrist, 0, 0.022, 0), 0.036, 0.008, 14, 4)
    mtube(p, "metal", sub(wrist, 0, 0.026, 0, rot=(0, 0, 90)), 0.01, 0.08, 8)
    mbox(p, "dark", sub(wrist, 0, -0.02, -0.02), (0.06, 0.04, 0.03), 0.006, 1)
    salvo_hand(p, sub(wrist, 0, 0.03, 0, rot=(0, 90, 0)), side=-1, pose=pose, s=1.42)


@piece("RHand", "RForearm", tuple(WRIST0), HAND_KEYS, show=[-1.0, 0.1])
def salvo2_rhand_open(p):
    _right_hand(p, "relaxed")


@piece("RFist", "RForearm", tuple(WRIST0), HAND_KEYS, show=[0.1, 2.0])
def salvo2_rhand_fist(p):
    _right_hand(p, "fist")


# As portinholas da boca: fechadas enquanto é mão, correm para os lados antes de o cano sair.
for _sx in (-1, 1):
    def _shutter(p, sx=_sx):
        c = F(sx * 0.097, H1 + 0.014, 0)
        mbox(p, "shell", c, (0.064, 0.012, 0.11), 0.004, 1)
        mbox(p, "dark", sub(c, -sx * 0.026, 0.009, 0), (0.01, 0.008, 0.08), 0.002, 1)
        for v in (-1, 1):
            rivet(p, at(c, sx * 0.018, 0.007, v * 0.04), _fd(0, 1, 0), 0.005)
    _shutter.__name__ = "salvo2_rshutter_%s" % ("o" if _sx > 0 else "i")
    piece("RShutter%s" % ("O" if _sx > 0 else "I"), "RForearm", (_sx * 0.097, H1 + 0.014, 0.0),
          [K(0.0, (-_sx * 0.065, 0, 0)), K(0.36, (-_sx * 0.065, 0, 0)), K(0.46)])(_shutter)


@piece("RJacket", "RForearm", (0, JACKET[0], 0), [K(0.0, (0, -0.3, 0)), K(0.46, (0, -0.3, 0)), K(0.62, (0, 0.006, 0)), K(0.66)])
def salvo2_rjacket(p):
    """A camisa de arrefecimento do cano, furada, com os colares; sai primeiro."""
    s0, s1, r = JACKET
    mtube(p, "dark", F(0, (s0 + s1) / 2, 0), r, s1 - s0, 20, bevel=0.004)
    for k in range(6):
        s_ = s0 + 0.05 + k * (s1 - s0 - 0.09) / 5
        for j in range(8):
            a = math.radians(j * 45 + (22.5 if k % 2 else 0))
            mtube(p, "rubber", frame(_fm(math.cos(a) * r, s_, math.sin(a) * r), _fd(math.cos(a), 0, math.sin(a))), 0.0085, 0.004, 8)
    mtube(p, "metal", F(0, s0 + 0.012, 0), r + 0.008, 0.024, 20, bevel=0.003)
    mtube(p, "trim", F(0, s1 - 0.014, 0), r + 0.01, 0.028, 20, bevel=0.004)


@piece("RHandle", "RJacket", (0, 0.58, JACKET[2]), [K(0.0, deg=-90.0), K(0.78, deg=-90.0), K(0.88)])
def salvo2_rhandle(p):
    """A pega de transporte por cima da camisa: deitada enquanto sai, levanta-se no fim."""
    for s_ in (0.55, 0.65):
        rod(p, "dark", _fm(0, s_, JACKET[2]), _fm(0, s_, JACKET[2] + 0.07), 0.008, 8)
    rod(p, "dark", _fm(0, 0.55, JACKET[2] + 0.07), _fm(0, 0.65, JACKET[2] + 0.07), 0.009, 8)
    mtube(p, "rubber", F(0, 0.6, JACKET[2] + 0.07), 0.014, 0.07, 10)
    mtube(p, "metal", F(0, 0.58, JACKET[2], rot=(0, 0, -90)), 0.007, 0.03, 8)


@piece("Gun", "RForearm", (0, BARREL[0], 0), [K(0.0, (0, -0.56, 0)), K(0.5, (0, -0.56, 0)), K(0.72, (0, 0.008, 0)), K(0.76)])
def salvo2_gun(p):
    """O cano da frente da metralhadora (o cano do jogo: recua no tiro), com o quebra-chamas
    cónico de fendas, a mira de ponto em cima e a boca acesa."""
    s0, s1, r = BARREL
    mtube(p, "dark", F(0, (s0 + s1 - 0.07) / 2, 0), r, s1 - 0.07 - s0, 14, bevel=0.003)
    mtube(p, "metal", F(0, s0 + 0.02, 0), r + 0.01, 0.03, 14, bevel=0.003)
    lathe(p, "metal", F(0, s1 - 0.085, 0), [(r + 0.004, 0.0), (r + 0.01, 0.01), (r + 0.016, 0.07), (r + 0.012, 0.085)], 16)
    for k in range(4):
        a = k * 90 + 45
        mbox(p, "dark", sub(F(0, s1 - 0.035, 0), math.cos(math.radians(a)) * (r + 0.014), 0, math.sin(math.radians(a)) * (r + 0.014),
                            rot=(0, -a, 0)), (0.006, 0.04, 0.012), 0.001, 1)
    mtube(p, "dark", F(0, s1 + 0.001, 0), r * 0.9, 0.006, 12)
    mtube(p, "glow", F(0, s1 - 0.002, 0), r * 0.75, 0.008, 12)
    post = F(0, s1 - 0.12, r + 0.002)
    mbox(p, "metal", sub(post, 0, 0, 0.022), (0.008, 0.008, 0.044), 0.001, 1)
    mbox(p, "dark", sub(post, 0, 0, 0.005), (0.03, 0.02, 0.012), 0.003, 1)


@piece("RCover", "RForearm", (0, COVER0, HH + 0.002), [K(0.0), K(0.62), K(0.68, deg=38.0), K(0.74, deg=38.0), K(0.8)])
def salvo2_rcover(p):
    """A tampa de alimentação por cima da culatra: abre para a cinta entrar e fecha."""
    cover = plane(_fm(0, (COVER0 + H1) / 2, HH + 0.009), _fd(0, 0, 1), _fd(1, 0, 0))
    grid_plate(p, "shell", cover, HW * 2 + 0.012, H1 - COVER0, 0.016, 2, 3)
    for sx in (-1, 1):
        rivet_row(p, at(cover, sx * (HW - 0.01), 0.001, -(H1 - COVER0) / 2 + 0.02), at(cover, sx * (HW - 0.01), 0.001, (H1 - COVER0) / 2 - 0.02), _fd(0, 0, 1), 4)
    mbox(p, "metal", F(0, H1 - 0.03, HH + 0.022), (0.05, 0.02, 0.012), 0.003, 1)
    mtube(p, "metal", F(0, COVER0 + 0.004, HH + 0.004, rot=(0, 0, -90)), 0.009, HW * 2 - 0.02, 8)


@piece("RBelt", "RForearm", (HW, 0.35, HH - 0.03), [K(0.0, (0.03, -0.05, -0.05)), K(0.66, (0.03, -0.05, -0.05)), K(0.74)])
def salvo2_rbelt(p):
    """A cinta de balas: sai da caixa de munição, faz a curva e entra na janela da culatra
    (cada bala deitada ao comprido, presa pelo seu elo)."""
    a = _fm(BOX.x, BOX.y + 0.02, BOX.z + 0.075)
    b = _fm(BOX.x - 0.01, 0.35, HH + 0.04)
    c = _fm(HW + 0.012, 0.35, HH - 0.022)
    from gancho_pirate import _catmull
    path = _catmull([a, b, c], 4)
    for k, q in enumerate(path[:-1]):
        mtube(p, "trim", frame(q, AXIS), 0.0105, 0.07, 8)
        lathe(p, "metal", frame(q + AXIS * 0.035, AXIS), [(0.0105, 0.0), (0.008, 0.012), (0.004, 0.022), (0.0, 0.026)], 8)
        mring(p, "dark", frame(q - AXIS * 0.012, AXIS), 0.013, 0.003, 10, 4)


@piece("RCharge", "RForearm", (HW + 0.016, 0.3, -0.02), [K(0.0), K(0.8), K(0.85, (0, -0.07, 0)), K(0.9)])
def salvo2_rcharge(p):
    """A alavanca de armar do lado de fora: recua e volta (a primeira bala entra na câmara)."""
    c = F(HW + 0.016, 0.3, -0.02)
    mbox(p, "dark", c, (0.014, 0.05, 0.02), 0.003, 1)
    rod(p, "metal", _fm(HW + 0.02, 0.3, -0.02), _fm(HW + 0.06, 0.3, -0.02), 0.007, 8)
    mtube(p, "dark", F(HW + 0.062, 0.3, -0.02), 0.012, 0.05, 10)


@piece("RSight", "RForearm", (0, 0.12, HH + 0.016), [K(0.0, deg=-90.0), K(0.82, deg=-90.0), K(0.9)])
def salvo2_rsight(p):
    """A alça de mira de folha, atrás, em cima da culatra: deitada, levanta-se no fim."""
    c = F(0, 0.12, HH + 0.05)
    mbox(p, "metal", c, (0.036, 0.006, 0.07), 0.002, 1)
    for u in (-1, 1):
        mbox(p, "metal", sub(c, u * 0.012, 0, 0.042), (0.01, 0.006, 0.016), 0.001, 1)
    mring(p, "dark", sub(c, 0, 0, 0.01), 0.01, 0.003, 10, 4)
    mtube(p, "metal", F(0, 0.12, HH + 0.016, rot=(0, 0, -90)), 0.006, 0.04, 8)


# ======================================================================================
def write_rig():
    """Os nós, pivôs (espaço do corpo) e chaves (deslocamento e quaternião) de cada peça."""
    from mathutils import Quaternion
    nodes = []
    for pc in PIECES:
        body = pc["track"] == "volley"
        rot = Matrix.Identity(3) if body else FM.to_3x3()
        pivot = Vector(pc["pivot"]) if body else _fm(*pc["pivot"])
        keys = []
        for t, off, axis, deg in pc["keys"]:
            q = Quaternion((rot @ Vector(axis)).normalized(), math.radians(deg))
            keys.append([round(t, 4), [round(float(c), 5) for c in rot @ Vector(off)],
                         [round(q.x, 6), round(q.y, 6), round(q.z, 6), round(q.w, 6)]])
        node = {"name": pc["name"], "part": pc["fn"].__name__, "parent": pc["parent"], "track": pc["track"],
                "pivot": [round(float(c), 5) for c in pivot], "keys": keys}
        if pc["show"]:
            node["show"] = pc["show"]
        nodes.append(node)
    # De onde saem os foguetes da rajada (as pontas, com a grade levantada), no espaço do corpo.
    mouth = Vector((POD.x, POD.y + 0.17, POD.z - POD_D / 2 - 0.02))
    RIG["salvo2"] = {"nodes": nodes, "rest": 1.0, "track": "deploy", "barrel_dir": [round(float(c), 5) for c in AXIS],
                     "pod_mouth": [round(float(c), 5) for c in mouth]}


# ======================================================================================
# SALVO BLINDADO: o veterano do deserto re-equipado. A grade de barras e os blocos de blindagem
# reativa, o lenço do deserto e os óculos de visão noturna (extras do corpo) e a metralhadora
# rotativa (peças trocadas no braço: o cano e a caixa do rotor). O néon é o papel "glow".
# ======================================================================================
def _strip(p, role, pts, normals, width, thick):
    """Fita chata ao longo de `pts` (pano, correia): uma caixa por troço, deitada na superfície
    (`normals` diz, em cada ponto, para onde é o lado de fora)."""
    for a, b, na, nb in zip(pts, pts[1:], normals, normals[1:]):
        d = b - a
        if d.length < 1e-5:
            continue
        m = frame((a + b) / 2, d, front=(na + nb).normalized())
        mbox(p, role, m, (width, d.length * 1.1, thick), min(width, thick) * 0.35, 1)


def era_block(p, m, w, h, t=0.032):
    """Um bloco de blindagem reativa em `m` (Y local = para fora, X = largura, Z = altura): a caixa,
    a tampa por cima e os dois parafusos."""
    mbox(p, "shell", sub(m, 0, t / 2, 0), (w, t, h), 0.006, 1)
    mbox(p, "trim", sub(m, 0, t + 0.002, 0), (w * 0.82, 0.006, h * 0.72), 0.002, 1)
    n = at(m, 0, 1, 0) - at(m)
    for u in (-1, 1):
        rivet(p, at(m, u * w * 0.3, t + 0.006, 0), n, 0.0065)


def slat_cage(p):
    """A grade de barras chatas à frente da barriga (blindagem de grade, afastada 7,5 cm do tambor
    por cima dos elos de reserva): cinco barras ao comprido, os dois aros com o néon e as
    braçadeiras aparafusadas ao tambor. Fica abaixo da vigia e aberta atrás, por causa do rádio."""
    rc = R + 0.075
    for deg in (-15, -25, -35, -45, -55):
        pos, n = on_barrel(C, rc, deg, 0.0, 0.0)
        mbox(p, "metal", plane(pos, n, (1, 0, 0)), (0.6, 0.008, 0.028), 0.002, 1)
    for x in (-0.3, 0.3):
        arc = [on_barrel(C, rc + 0.006, d, x, 0.0)[0] for d in range(-8, -63, -5)]
        neon = [on_barrel(C, rc + 0.024, d, x, 0.0)[0] for d in range(-8, -63, -5)]
        for a, b in zip(arc, arc[1:]):
            rod(p, "dark", a, b, 0.012, 8)
        for a, b in zip(neon, neon[1:]):
            rod(p, "glow", a, b, 0.009, 6)
        for d in (-10, -58):
            a, n = on_barrel(C, R, d, x, 0.0)
            b, _ = on_barrel(C, rc, d, x, 0.0)
            rod(p, "dark", a, b, 0.013, 8)
            mbox(p, "metal", frame(a + n * 0.008, n), (0.04, 0.016, 0.04), 0.004, 1)
    for d in (-8, -61):
        a, _ = on_barrel(C, rc + 0.004, d, -0.3, 0.0)
        b, _ = on_barrel(C, rc + 0.004, d, 0.3, 0.0)
        rod(p, "dark", a, b, 0.01, 8)


def reactive_armor(p):
    """Os blocos de blindagem reativa: duas filas na frente de cima do tambor (à direita do lenço e
    uma coluna à esquerda), com um filete de néon por baixo de cada fila, e uma grelha de blocos na
    face de fora de cada casulo de mísseis."""
    for deg in (24, 38):
        for x in (-0.255, 0.035, 0.13, 0.225):
            pos, n = on_barrel(C, R + 0.002, deg, x, 0.0)
            era_block(p, plane(pos, n, (1, 0, 0)), 0.088, 0.068)
        a, _ = on_barrel(C, R + 0.006, deg - 7.6, -0.3, 0.0)
        b, _ = on_barrel(C, R + 0.006, deg - 7.6, -0.21, 0.0)
        rod(p, "glow", a, b, 0.007, 6)
        a, _ = on_barrel(C, R + 0.006, deg - 7.6, -0.01, 0.0)
        b, _ = on_barrel(C, R + 0.006, deg - 7.6, 0.27, 0.0)
        rod(p, "glow", a, b, 0.007, 6)
    # As faces de fora dos dois casulos (o direito é o da rajada; o esquerdo é deste extra).
    for cx, cy, cz, side in ((POD.x + POD_W / 2, POD.y, POD.z, 1), (-0.63, 1.52, -0.02, -1)):
        for v in (-0.045, 0.045):
            for k in (-1, 0, 1):
                m = plane((cx, cy + v, cz + k * 0.118), (side, 0, 0), (0, 0, -side))
                era_block(p, m, 0.108, 0.082, 0.028)
        if side > 0:
            # O casulo da rajada ganha o mesmo néon nas arestas de fora que o segundo casulo já tem.
            for v in (-1, 1):
                a = Vector((cx + 0.006, cy + v * (POD_H / 2 - 0.008), cz - POD_D / 2 + 0.01))
                rod(p, "glow", a, a + Vector((0, 0, POD_D - 0.02)), 0.012, 6)


def shemagh(p):
    """O lenço do deserto (shemagh) enrolado ao pescoço, entre a caixa e o tambor: o rolo de pano
    torcido, branco com riscas cor de tijolo, o nó à frente à esquerda e as duas pontas a cair pelo
    peito, com as riscas e a franja."""
    cz = C.z - 0.03
    ax, az = 0.245, 0.215
    pts = []
    for k in range(40):
        t = k / 40 * math.tau + math.pi * 0.62
        c, s = math.cos(t), math.sin(t)
        x = ax * math.copysign(abs(c) ** 0.5, c)
        z = cz + az * math.copysign(abs(s) ** 0.5, s)
        dz = z - C.z
        y = max(C.y + math.sqrt(max(R * R - dz * dz, 0.0)) + 0.022, SH_Y - 0.115)
        pts.append(Vector((x, y + 0.006 * math.sin(k * 1.7), z)))
    rope(p, pts + pts[:2], 0.034, "label", sides=9, lay=0.11, ends=False, twist=0.1)
    for k in range(0, 40, 5):
        q, nxt = pts[k], pts[(k + 1) % 40]
        mring(p, "rust", frame(q, nxt - q), 0.036, 0.007, 12, 4)
    knot = Vector((-0.11, 1.35, -0.235))
    ball(p, "label", knot, 0.045, 12)
    mring(p, "rust", frame(knot, (0.3, 1, -0.2)), 0.043, 0.008, 12, 4)
    # As duas pontas, deitadas no peito esquerdo, a abrir um pouco para baixo.
    for x0, x1, d0, d1, w in ((-0.125, -0.165, 44, 4, 0.078), (-0.085, -0.06, 42, 15, 0.066)):
        pts_t, ns = [], []
        for k in range(8):
            f = k / 7
            pos, n = on_barrel(C, R + 0.02 + 0.006 * math.sin(f * 5.0), d0 + (d1 - d0) * f, x0 + (x1 - x0) * f, 0.0)
            pts_t.append(pos)
            ns.append(n)
        _strip(p, "label", pts_t, ns, w, 0.012)
        for f in (0.68, 0.8):
            pos, n = on_barrel(C, R + 0.027, d0 + (d1 - d0) * f, x0 + (x1 - x0) * f, 0.0)
            mbox(p, "rust", plane(pos, n, (1, 0, 0)), (w * 1.02, 0.006, 0.012), 0.002, 1)
        end, n = on_barrel(C, R + 0.02, d1, x1, 0.0)
        down = Vector((0.0, math.cos(math.radians(d1)), math.sin(math.radians(d1))))
        for j in range(6):
            q = end + Vector((-w / 2 + (j + 0.5) * w / 6, 0, 0))
            rod(p, "rust" if j % 2 else "label", q, q - down * 0.028 + n * 0.004, 0.0045, 5)


def nv_goggles(p):
    """Os óculos de visão noturna puxados para cima, na aresta da frente do topo da caixa: a
    placa, os dois tubos com as viseiras de borracha e as lentes acesas a verde, a ponte e a
    correia de borracha à volta da caixa (a marca e o sensor continuam à vista)."""
    cz = C.z - 0.03
    a = math.radians(48)
    n = Vector((0.0, math.sin(a), -math.cos(a)))
    base = Vector((0.0, SH_Y + 0.04, cz - 0.1)) + n * 0.1
    mbox(p, "dark", plane(base + n * 0.006, n, (1, 0, 0)), (0.2, 0.014, 0.05), 0.006, 1)
    mbox(p, "dark", frame(base + n * 0.03, n), (0.05, 0.03, 0.03), 0.008, 1)
    for u in (-0.058, 0.058):
        c = base + Vector((u, 0, 0)) + n * 0.014
        mtube(p, "rubber", frame(c + n * 0.006, n), 0.031, 0.014, 16)
        mtube(p, "dark", frame(c + n * 0.034, n), 0.027, 0.046, 16, bevel=0.003)
        mring(p, "metal", frame(c + n * 0.058, n), 0.027, 0.004, 16, 4)
        mtube(p, "glow", frame(c + n * 0.06, n), 0.021, 0.005, 16)
    pts, ns = [], []
    for k in range(37):
        t = k / 36 * math.tau
        c, s = math.cos(t), math.sin(t)
        pts.append(Vector((0.196 * math.copysign(abs(c) ** 0.5, c), SH_Y + 0.11, cz + 0.176 * math.copysign(abs(s) ** 0.5, s))))
        ns.append(Vector((math.copysign(abs(c) ** 1.5, c), 0.0, math.copysign(abs(s) ** 1.5, s))).normalized())
    _strip(p, "rubber", pts, ns, 0.022, 0.006)


def salvo_x_extra(p):
    """Os extras do SALVO BLINDADO (o veterano do deserto), à volta do corpo novo: o segundo casulo
    no ombro esquerdo, a cartucheira à cintura, o radar de tiro em cima do rádio, as placas dos
    ombros, os faróis de combate, os dois escapes atrás dos ombros; a grade de barras e os blocos
    de blindagem reativa, o lenço do deserto e os óculos de visão noturna; e o néon (o "glow" da
    paleta: verde de visão noturna)."""
    pod = T(-0.5, 1.52, -0.02)
    mbox(p, "shell", pod, (0.26, 0.2, 0.36), 0.03)
    mbox(p, "trim", sub(pod, 0, 0.105, 0), (0.24, 0.02, 0.3), 0.008, 1)
    for ix in (-0.06, 0.06):
        for iy in (-0.045, 0.045):
            tube = axis_frame((-0.5 + ix, 1.52 + iy, -0.2), "-z")
            mtube(p, "dark", tube, 0.042, 0.05, 14)
            mtube(p, "glow", sub(tube, 0, 0.02, 0), 0.028, 0.02, 12)
    mbox(p, "dark", T(-0.5, 1.4, 0.0), (0.08, 0.06, 0.2), 0.01)
    bolts(p, sub(pod, 0, 0.11, 0), 0.08, 4, size=0.008)
    for sz in (-1, 1):
        rivet_row(p, (-0.631, 1.44, -0.02 + sz * 0.16), (-0.631, 1.6, -0.02 + sz * 0.16), (-1, 0, 0), 3)
    # A cartucheira à cintura: a correia e os cartuchos de pé, com as pontas acesas.
    mring(p, "rubber", T(0, 0.8, 0.02), 0.172, 0.014, 32, 5)
    for k in range(16):
        a = k / 16 * math.tau
        q = Vector((math.cos(a) * 0.19, 0.8, 0.02 + math.sin(a) * 0.19))
        shell = frame(q, (0, 1, 0))
        mtube(p, "metal", shell, 0.016, 0.07, 10)
        mtube(p, "glow", sub(shell, 0, 0.04, 0), 0.012, 0.014, 8)
    # O radar de tiro em cima do rádio, a varrer, com o emissor aceso.
    mast = Vector((-0.04, 1.36, 0.43))
    rod(p, "metal", mast, mast + Vector((0, 0.26, 0.02)), 0.016, 8)
    dish = frame(mast + Vector((0, 0.28, 0.03)), (0.0, 0.5, 1.0))
    lathe(p, "shell", dish, [(0.0, 0.0), (0.06, 0.005), (0.11, 0.028), (0.12, 0.042), (0.11, 0.047), (0.0, 0.01)], 20)
    rod(p, "metal", at(dish, 0, 0.02, 0), at(dish, 0, 0.1, 0), 0.007, 6)
    ball(p, "glow", at(dish, 0, 0.105, 0), 0.018, 8)
    # Placas de blindagem aparafusadas nos ombros e faróis de combate no peito.
    for side in (-1, 1):
        plate = T(side * 0.56, 1.4, 0.0) @ Matrix.Rotation(math.radians(-side * 18), 4, "Z")
        mbox(p, "trim", plate, (0.2, 0.05, 0.3), 0.012)
        bolts(p, sub(plate, 0, 0.026, 0), 0.08, 4, size=0.008)
        lamp = axis_frame((side * 0.17, 1.52, -0.3), "-z")
        mtube(p, "dark", lamp, 0.045, 0.05, 14)
        mtube(p, "glow", sub(lamp, 0, 0.026, 0), 0.034, 0.01, 14)
        mring(p, "metal", sub(lamp, 0, 0.028, 0), 0.046, 0.007, 14, 4)
    # Dois escapes de motor diesel atrás dos ombros, com a boca em brasa.
    for side in (-1, 1):
        pipe = T(side * 0.37, 1.0, 0.3)
        mtube(p, "metal", sub(pipe, 0, 0.25, 0), 0.03, 0.5, 12)
        lathe(p, "dark", sub(pipe, 0, 0.5, 0), [(0.03, 0.0), (0.04, 0.06), (0.03, 0.06)], 12)
        mtube(p, "glow", sub(pipe, 0, 0.555, 0), 0.026, 0.01, 12)
        mbox(p, "dark", T(side * 0.34, 1.1, 0.3), (0.06, 0.04, 0.04), 0.006, 1)
    # Néon: filetes à volta do casulo e das placas dos ombros, anéis nos escapes e na cartucheira
    # (grossos, para se verem de longe).
    for dy in (-0.105, 0.105):
        for dx in (-0.135, 0.135):
            rod(p, "glow", (-0.5 + dx, 1.52 + dy, -0.19), (-0.5 + dx, 1.52 + dy, 0.17), 0.014, 6)
    for side in (-1, 1):
        plate = T(side * 0.56, 1.4, 0.0) @ Matrix.Rotation(math.radians(-side * 18), 4, "Z")
        for dz in (-0.155, 0.155):
            rod(p, "glow", at(plate, -0.1, 0.028, dz), at(plate, 0.1, 0.028, dz), 0.014, 6)
        for v in (0.1, 0.3):
            mring(p, "glow", T(side * 0.37, 1.0 + v, 0.3), 0.034, 0.012, 14, 4)
    mring(p, "glow", T(0, 0.845, 0.02), 0.19, 0.008, 32, 4)
    # O re-equipamento: a grade, os blocos reativos, o lenço e os óculos.
    slat_cage(p)
    reactive_armor(p)
    shemagh(p)
    nv_goggles(p)


# ======================================================================================
# A metralhadora rotativa do BLINDADO: as peças que trocam no braço (roster: "gun" e "rig_parts")
# ======================================================================================
def salvox_gun(p):
    """Os seis canos da metralhadora rotativa (é o cano do jogo: recua no tiro e o jogo roda-o à
    volta do eixo, como um Rotor): o veio, os canos à volta dele, as três braçadeiras e o anel
    néon da boca. No mesmo sítio e com as mesmas chaves que o cano da metralhadora pesada."""
    s0, s1 = 0.6, BARREL[1]
    rb, r = 0.034, 0.0105
    mtube(p, "metal", F(0, (s0 + s1 - 0.1) / 2, 0), 0.012, s1 - 0.1 - s0, 10)
    for k in range(6):
        a = math.radians(k * 60 + 30)
        u, w = math.cos(a) * rb, math.sin(a) * rb
        mtube(p, "dark", F(u, (s0 + s1) / 2, w), r, s1 - s0, 10, bevel=0.002)
        mtube(p, "rubber", F(u, s1 + 0.001, w), r * 0.55, 0.004, 8)
    for s_, rr, ln, role in ((s0 + 0.03, 0.054, 0.03, "trim"), ((s0 + s1) / 2 + 0.02, 0.05, 0.022, "metal"),
                             (s1 - 0.03, 0.052, 0.034, "trim")):
        mtube(p, role, F(0, s_, 0), rr, ln, 18, bevel=0.003)
        for k in range(6):
            a = math.radians(k * 60)
            rivet(p, _fm(math.cos(a) * (rr + 0.001), s_, math.sin(a) * (rr + 0.001)), _fd(math.cos(a), 0, math.sin(a)), 0.0045)
    mring(p, "glow", F(0, s1 - 0.011, 0), 0.053, 0.006, 18, 4)


def salvox_rjacket(p):
    """A caixa do rotor da metralhadora rotativa, no lugar da camisa furada (sai primeiro, com as
    mesmas chaves): o tambor com as aletas de arrefecimento, o rolamento da frente com o anel
    néon e o motor elétrico de lado, com a roda dentada que faz rodar os canos."""
    from bit_arms import gear
    s0 = JACKET[0]
    mtube(p, "dark", F(0, s0 + 0.09, 0), 0.066, 0.18, 22, bevel=0.005)
    for k in range(5):
        mring(p, "metal", F(0, s0 + 0.03 + k * 0.03, 0), 0.068, 0.006, 22, 4)
    mtube(p, "trim", F(0, s0 + 0.19, 0), 0.058, 0.022, 22, bevel=0.003)
    mring(p, "glow", F(0, s0 + 0.202, 0), 0.06, 0.006, 22, 4)
    motor = F(0.082, s0 + 0.08, -0.012)
    mtube(p, "shell", motor, 0.03, 0.12, 14, bevel=0.004)
    mtube(p, "dark", F(0.082, s0 + 0.015, -0.012), 0.022, 0.012, 12)
    mbox(p, "dark", F(0.06, s0 + 0.08, -0.012), (0.03, 0.1, 0.04), 0.004, 1)
    gear(p, F(0.082, s0 + 0.15, -0.012), 0.024, 10, 0.014)
    gear(p, F(0, s0 + 0.15, 0), 0.058, 22, 0.012, role="metal", bolt_count=6)
    for v in (0.04, 0.12):
        rivet(p, _fm(0.082 + 0.03, s0 + v, -0.012), _fd(1, 0, 0), 0.005)


def define(part):
    """Regista as peças do SALVO v3 (substitui as do v2 com os mesmos nomes)."""
    part("salvo2_leg_l")(lambda p: salvo_leg(p, -1))
    part("salvo2_leg_r")(lambda p: salvo_leg(p, 1))
    part("salvo2_torso")(salvo_torso)
    part("salvo3_hull")(salvo_hull)
    part("salvo2_shoulders")(salvo_shoulders)
    part("salvo2_arm")(salvo_arms_static)
    part("salvo_x_extra")(salvo_x_extra)
    part("salvox_gun")(salvox_gun)
    part("salvox_rjacket")(salvox_rjacket)
    for pc in PIECES:
        part(pc["fn"].__name__)(pc["fn"])
    write_rig()
