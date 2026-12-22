"""O que é comum aos robôs novos no jogo (BROTO, ROSCA…): as peças do kit vistas na pose do jogo, o
braço direito que se transforma e o seu rig, e a escrita dos ficheiros (com bit_novo_jogo.py).

Cada robô tem um `<robô>_novo_jogo.py` que diz que peças tem, quais se mexem, com que charneiras e em
que instantes; o movimento vem sempre do modelo (`arm_motion`), nunca é escrito à mão aqui.

A pose do jogo: pernas direitas por baixo da anca; braço esquerdo pendurado; antebraço direito em
frente com a arma pronta (o descanso do rig). O braço parado desenha-se com uma só malha (`armed` com
a arma, `relaxed` com a mão); as peças soltas só aparecem enquanto se transforma.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401  (traz o mathutils)
from mathutils import Matrix, Vector  # noqa: E402

import robot_kit as kit  # noqa: E402
import mech_parts  # noqa: E402
import bit_novo_jogo as bj  # noqa: E402  (as convenções do jogo e a escrita dos ficheiros)

RAISED = 0.30           # o antebraço chega à frente
START = 0.14            # e a transformação começa
STILL = (0.012, 0.988)  # antes e depois destes instantes o braço é uma malha só
# No jogo, "screen" é só o ecrã da cara: os vidrinhos das câmaras e das bocas vão em "rubber".
ROLES = {"screen": "rubber", "face": "screen", "visor": "screen"}
IDENTITY = Matrix.Identity(4)


# A versão que está a ser feita (corrompidos_jogo.py): o mesmo robô, com o modelo já "vestido" (`dressed()` do módulo dela),
# escrito noutro ficheiro, com outro prefixo e com as peças e os nós a mais que ela tiver.
VERSION = {}


def prefix(name):
    """O prefixo das peças do kit: o do robô, ou o da versão que estiver a ser feita."""
    return VERSION.get("prefix", name)


def at_t(u):
    return START + (1.0 - START) * u


def about(centre, turn):
    """A rotação `turn` (3x3) à volta de `centre`."""
    return Matrix.Translation(centre) @ turn.to_4x4() @ Matrix.Translation(-Vector(centre))


class Placed:
    """Uma peça do kit vista através de uma matriz, com os papéis do jogo."""

    def __init__(self, p, m=None):
        self.p, self.m = p, m or IDENTITY

    def add(self, role, bm, matrix):
        self.p.add(ROLES.get(role, role), bm, self.m @ matrix)


class Nothing:
    def add(self, _role, bm, _matrix):
        bm.free()


class Everything:
    """Um modelo em que todas as peças vão para a mesma peça do kit (o braço esquerdo), menos as de
    `skip` (nomes ou começos de nomes), que ficam escondidas lá dentro."""

    def __init__(self, p, skip=()):
        self.p, self.skip = Placed(p), tuple(skip)

    def part(self, name, _bone):
        return Nothing() if self.skip and name.startswith(self.skip) else self.p


class Arm:
    """O braço direito que se transforma. `model`: o módulo do modelo (ELBOW, WRIST, SHOULDER, limb,
    arm_motion); `builders`: as funções que fazem as peças do antebraço e da mão; `elbow`: o cotovelo
    na pose do jogo; `moving`: os nós (nome, pai, peças, peça que dá o movimento, charneira no modelo
    em repouso, instantes); `gun`: o nó do cano, com a mesma forma; `on_gun`: os nós presos ao cano;
    `spins`: {peça: sentido} das que dão meia volta certa."""

    def __init__(self, prefix, model, builders, elbow, aim=(0.0, -0.05, -1.0)):
        self.prefix, self.model, self.builders = prefix, model, builders
        self.elbow, self.aim = Vector(elbow), Vector(aim).normalized()
        side = Vector((1, 0, 0))
        self.back = side.cross(-self.aim)
        self.fore = Matrix((side, -self.aim, self.back)).transposed().to_4x4()
        self.fore.translation = self.elbow
        self.rest = model.limb(model.ELBOW, model.WRIST, 1)
        self.a = self.fore @ self.rest.inverted()           # do antebraço do modelo para o do jogo
        self.down = self.a.to_3x3().inverted()              # o antebraço pendurado, como no modelo em repouso
        self.upper = model.limb(model.SHOULDER, self.elbow, 1) @ model.limb(model.SHOULDER, model.ELBOW, 1).inverted()
        self.moving, self.gun, self.on_gun, self.spins = [], None, [], {}
        self._cache, self._motion = {}, {}

    def spot(self, u=0.0, v=0.0, w=0.0):
        """Um ponto do antebraço em repouso, no corpo."""
        return self.rest @ Vector((u, v, w))

    def part(self, name, _bone):
        got = self._cache[kit.DETAIL].setdefault(name, [])

        class Record:
            def add(self, role, bm, matrix):
                got.append((role, bm, matrix.copy()))
        return Record()

    def pieces(self):
        if kit.DETAIL not in self._cache:
            self._cache[kit.DETAIL] = {}
            for build in self.builders:
                build(self, 1, "")
        return self._cache[kit.DETAIL]

    def moved(self, u, name):
        """Onde está a peça no instante `u` da transformação (0 = mão, 1 = arma)."""
        if u not in self._motion:
            self._motion[u] = self.model.arm_motion(u)
        return self._motion[u].get(name, IDENTITY)

    def place(self, p, names, matrix):
        for name in names:
            for role, bm, m in self.pieces()[name]:
                Placed(p, matrix(name)).add(role, bm.copy(), m)

    def posed(self, u):
        """Cada peça no sítio do instante `u`, com o antebraço em frente."""
        return lambda name: self.a @ self.moved(u, name)

    def rest_place(self, ref):
        """Cada peça de um nó no sítio da arma pronta. O nó segue a peça `ref`; as outras vão presas a
        ela como estão na mão, que é o que se vê durante mais tempo."""
        return lambda name: self.a @ self.moved(1.0, ref) @ self.moved(0.0, ref).inverted() @ self.moved(0.0, name)

    def shift(self, u, ref):
        return self.a @ self.moved(u, ref) @ self.moved(1.0, ref).inverted() @ self.a.inverted()

    def nodes(self):
        out = [{"name": "RForearm", "part": self.prefix + "rforearm", "parent": "Arm", "pivot": bj.vec(self.elbow),
                "keys": [[0.0, bj.ZERO, bj.quat(self.down)], [RAISED, bj.ZERO, bj.IDENT]]}]
        for part, show in (("armed", [STILL[1], 1.01]), ("relaxed", [-1.0, STILL[0]])):
            out.append({"name": "R" + part.capitalize(), "part": self.prefix + part, "parent": "RForearm",
                        "pivot": bj.vec(self.elbow), "keys": [[0.0, bj.ZERO, bj.IDENT]], "show": show})
        refs = {"RForearm": None}
        for name, parent, _names, ref, hinge, times, *extra in self.moving + [self.gun] + self.on_gun:
            refs[name] = ref
            up = refs[parent]
            pivot = self.a @ self.moved(1.0, ref) @ hinge
            keys, sizes = [], []
            for u in times:
                local = (self.shift(u, up).inverted() if up else IDENTITY) @ self.shift(u, ref)
                sizes.append(round(local.to_scale().x, 5))
                if ref in self.spins and abs(local.to_3x3().to_quaternion().angle - math.pi) < 0.001:
                    # Meia volta certa deixava o sentido ao acaso: falta-lhe meio grau.
                    local = about(pivot, Matrix.Rotation(math.radians(-0.5 * self.spins[ref]), 3, self.back)) @ local
                keys.append([round(at_t(u), 4), bj.vec(local @ pivot - pivot), bj.quat(local.to_3x3().normalized())])
            if any(abs(size - 1.0) > 1e-3 for size in sizes):          # uma peça que cresce: a chave leva também o tamanho
                keys = [key + [size] for key, size in zip(keys, sizes)]
            entry = {"name": name, "parent": parent, "pivot": bj.vec(pivot), "keys": keys}
            if name != "Gun":
                entry.update(part=self.prefix + name.lower(), show=list(STILL))
            entry.update(*extra)
            out.append(entry)
        return out

    def rig(self, mouth_v, seconds, kick, **more):
        """O rig e a boca da arma (a distância ao cotovelo é `-mouth_v`)."""
        entry = {"nodes": self.nodes(), "rest": 1.0, "barrel_dir": bj.vec(self.aim), "screen_face": True, "show_seconds": seconds,
                 "kick": kick, **more}
        return entry, self.fore @ Vector((0, mouth_v, 0))

    def parts(self, armed, relaxed):
        """As peças do braço direito no kit: {nome: função}. `armed` e `relaxed`: as peças das malhas
        paradas (sem as da arma, que é uma peça à parte)."""
        out = {"rforearm": lambda p: self.place(p, ["antebraco"], lambda n: self.a),
               "armed": lambda p: self.place(p, armed, self.posed(1.0)),
               "relaxed": lambda p: self.place(p, relaxed, self.posed(0.0))}
        for name, _parent, names, ref, *_ in self.moving + [self.gun] + self.on_gun:
            out[name.lower()] = lambda p, names=names, ref=ref: self.place(p, names, self.rest_place(ref))
        return out


def limbs(arm, waist, pelvis, fore, hand, pad=None, low=IDENTITY, names=None):
    """O corpo em juntas, para o jogo o animar (scripts/presentation/robot_motion.gd): a bacia (com a cintura) à parte do
    tronco, as duas ombreiras, os dois braços de cima, e o antebraço e a mão esquerdos.

    `waist`: o ponto da coluna onde o tronco roda sobre a bacia; `pelvis`: as funções da cintura e da bacia, vistas por
    `low`; `fore(peça)` e `hand(peça)`: o antebraço e a mão esquerdos (com o que ela segura); `pad(peça, lado)`: a
    ombreira, se não for a do modelo. `names`: {peça: nome no kit} das que são de outro robô.
    Devolve as peças {nome: função} e as juntas, que vão em "limbs" no rig."""
    model = arm.model
    pad = pad or (lambda p, side: model.shoulder(Placed(p), side))

    def low_part(p):
        for build in pelvis:
            build(Placed(p, low))
    parts = {
        "pelvis": low_part,
        "pad_l": lambda p: pad(p, -1), "pad_r": lambda p: pad(p, 1),
        "upper_l": lambda p: model.upper_arm(Placed(p), -1), "upper_r": lambda p: model.upper_arm(Placed(p, arm.upper), 1),
        "fore_l": fore, "hand_l": hand,
    }
    flip = lambda v: Vector((-v[0], v[1], v[2]))
    joints = {
        "waist": bj.vec(waist), "shoulder_l": bj.vec(flip(model.SHOULDER)), "shoulder_r": bj.vec(model.SHOULDER),
        "elbow_l": bj.vec(flip(model.ELBOW)), "wrist_l": bj.vec(flip(model.WRIST)), "elbow_r": bj.vec(arm.elbow),
    }
    if names:
        joints["parts"] = names
        for name in names:
            parts.pop(name, None)
    return parts, joints


def leg_part(model, side, thigh, shin, toe_hinge):
    """Uma perna no espaço da perna do jogo: a anca na origem, o joelho e o tornozelo por baixo dela."""
    def build(p):
        names = [n for n in ("HIP", "KNEE", "ANKLE", "TOE_OUT", "LEG") if hasattr(model, n)]
        saved = {n: getattr(model, n) for n in names}
        model.HIP, model.KNEE, model.ANKLE, model.TOE_OUT = Vector((0, 0, 0)), Vector((0, -thigh, 0)), Vector((0, -thigh - shin, 0)), 0.0
        model.LEG = {"hip": model.HIP, "knee": model.KNEE, "ankle": model.ANKLE, "toe_out": 0.0}
        q = Placed(p)
        for zone, fn in (("_thigh", model.thigh), ("_shin", model.shin), ("_foot", model.foot), ("_toe", model.toe)):
            p.zone = zone
            fn(q, side)
        p.zone = None
        mech_parts.LAST_KNEE, mech_parts.LAST_ANKLE = model.KNEE.y, model.ANKLE.y
        mech_parts.LAST_TOE = (model.ANKLE.y + toe_hinge[0], toe_hinge[1])
        for n, v in saved.items():
            setattr(model, n, v)
    return build


def both(first, then):
    def build(p):
        first(p)
        then(p)
    return build


def export(file_name, prefix, rig_name, hip, parts, rig, fine, extra=None):
    """Faz o kit. `parts`: {nome: função(peça)}; `fine(nome)`: os segmentos das curvas em relação ao
    modelo do Blender; `extra`: regista mais peças no mesmo ficheiro (as de outra versão do robô)."""
    def scaled(fn, k):
        def build(p):
            kit.DETAIL *= k
            fn(p)
        return build

    more, nodes = VERSION.get("parts", {}), VERSION.get("nodes")
    if VERSION:
        file_name, rig_name, inner = VERSION["file"], prefix.rstrip("_"), rig

        def rig():
            entry, muzzle = inner()
            if nodes:
                nodes(entry, prefix)
            return entry, muzzle
        for name, fn in more.items():               # uma peça que já existe leva mais isto; as outras são novas
            parts[name] = both(parts[name], fn) if name in parts else fn

    def define():
        kit.PARTS.clear()
        kit.LOW_DETAIL[:] = []
        for name, fn in parts.items():
            kit.part(prefix + name)(scaled(fn, fine(name)))
        if extra:
            extra()
    bj.OUTPUT, bj.PREFIX, bj.RIG_NAME, bj.HIP = kit.ROOT / "art" / "robots" / file_name, prefix, rig_name, hip
    bj.define, bj.rig = define, rig
    bj.build()
