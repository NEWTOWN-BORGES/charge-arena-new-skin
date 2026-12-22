"""BIT novo no jogo: as peças do kit (prefixo bitn_) feitas com a geometria do modelo do Blender
(tools/blender/bit_novo.py), postas nas convenções do jogo.

    python3 tools/blender/bit_novo_jogo.py

Escreve art/robots/bitnovo.glb, com as versões leves (lo_) e a sombra de contacto cozida, e atualiza:
- a cabeça na tabela "heads" do roster;
- as alturas do joelho, do tornozelo e dos dedos (knees.json, ankles.json, toes.json);
- o braço que se transforma, o rig "bitn" (rigs.json).

O roster usa estas peças na entrada "alt"."bit_novo", que o jogo só veste com a marca de exportação
"bit_novo" (scripts/presentation/robots.gd).

A pose do jogo:
- As pernas direitas, no espaço da perna (a anca na origem). O joelho e o tornozelo ficam por
  baixo dela, em z = 0: o jogo roda a canela e o pé à volta desses pontos. Cada pedaço vai por
  zona (coxa, canela, pé, dedos), para o corte não partir a joelheira nem o tornozelo.
- O braço esquerdo pendurado, como na ficha.
- O braço direito de canhão: o antebraço aponta em frente, com o canhão de fora (o descanso do
  rig). A mão é modelada na ponta desse antebraço; quando o braço volta a ser mão, o antebraço
  roda para baixo e leva-a.
Coordenadas do Godot (Y para cima, frente em -Z, direita do robô em +X).
"""
import fcntl
import json
import math
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import robot_kit as kit  # noqa: E402  (prepara o mech_kit)
import mech_kit  # noqa: E402
import mech_parts  # noqa: E402
import bit_novo as bn  # noqa: E402

# As versões leves (lo_): o mech_kit lê o detalhe do script principal, e o que o robot_kit muda a
# cada peça é o seu próprio DETAIL. Aqui as primitivas leem-no diretamente do robot_kit.
mech_kit.lod = lambda n, least: max(least, int(round(n * kit.DETAIL)))

OUTPUT = kit.ROOT / "art" / "robots" / "bitnovo.glb"
PREFIX = "bitn_"
RIG_NAME = "bitn"

# A perna no espaço da perna: direita, com o joelho e o tornozelo por baixo da anca.
LEG = {"hip": Vector((0.0, 0.0, 0.0)), "knee": Vector((0.0, -0.425, 0.0)), "ankle": Vector((0.0, -0.98, 0.0)), "toe_out": 0.0}
HIP = Vector((0.14, 1.12, -0.02))       # onde o corpo pendura as pernas (o "hip" do roster)

# O braço direito: o de cima quase a prumo, o antebraço em frente e um pouco para baixo.
R_ELBOW = Vector((0.275, 1.345, 0.03))
AIM = Vector((0.0, -0.05, -1.0)).normalized()
FOREARM_LENGTH = (bn.ELBOW - bn.WRIST).length
R_ARM = {"shoulder": bn.SHOULDER, "elbow": R_ELBOW, "wrist": R_ELBOW + AIM * FOREARM_LENGTH}
# A mão: o antebraço roda 88° para baixo e abre 6° para fora, e fica pendurado ao lado da coxa.
DOWN = Matrix.Rotation(math.radians(6), 3, "Z") @ Matrix.Rotation(math.radians(-88), 3, "X")
HANG_ARM = {"shoulder": bn.SHOULDER, "elbow": R_ELBOW, "wrist": R_ELBOW + DOWN @ AIM * FOREARM_LENGTH}

# As chaves do braço (t: 0 = mão, 1 = canhão): a mão recolhe e some, o antebraço sobe, a tampa da
# janela fecha, o cano sai do punho e as aletas abrem-se em estrela.
HAND_GONE = 0.3
COVER_IN = 0.32
FOREARM_UP = 0.36
GUN_OUT = (0.36, 0.7)
FINS_OPEN = (0.72, 0.95)


def about(m, centre):
    """A matriz `m` (3x3) a rodar à volta de `centre`."""
    return Matrix.Translation(centre) @ m.to_4x4() @ Matrix.Translation(-centre)


def head_part(p):
    bn.head(p, game=True)
    kit.HEADS[PREFIX + "head"] = {"top": round(bn.HEAD_Y[1] + 0.03, 3), "center": round(bn.SCREEN_C.y, 3),
                                  "aspect": round(bn.SCREEN[0] / bn.SCREEN[1], 3)}


def torso_part(p):
    bn.chest(p)
    bn.neck(p)
    bn.bellows(p)
    bn.pelvis(p)


def shoulders_part(p):
    for side in (-1, 1):
        bn.shoulder(p, side)


def arm_part(p):
    """A junta Arm: os dois braços de cima, e o antebraço e a mão do lado esquerdo."""
    bn.upper_arm(p, -1)
    bn.forearm(p, -1)
    bn.hand(p, -1, "solta")
    bn.upper_arm(p, 1, R_ARM)


def rforearm_part(p):
    bn.forearm(p, 1, R_ARM)


def rhand_part(p):
    # A mão pendurada (como a do lado esquerdo), levada para a ponta do antebraço em frente.
    F = about(DOWN.inverted(), R_ELBOW) @ bn.hand_frame(1, HANG_ARM)
    bn.hand(p, 1, "solta", F=F)


def rcover_part(p):
    bn.window_cover(p, 1, R_ARM)


def gun_part(p):
    bn.cannon(p, 1, R_ARM, "cano")


def rfins_part(p):
    bn.cannon(p, 1, R_ARM, "aletas")


def leg_part(side):
    def build(p):
        for zone, fn in (("_thigh", bn.thigh), ("_shin", bn.shin), ("_foot", bn.foot), ("_toe", bn.toe)):
            p.zone = zone
            fn(p, side, LEG)
        p.zone = None
        mech_parts.LAST_KNEE = LEG["knee"].y
        mech_parts.LAST_ANKLE = LEG["ankle"].y
        mech_parts.LAST_TOE = (LEG["ankle"].y + bn.TOE_HINGE[0], bn.TOE_HINGE[1])
    return build


def cannon_points():
    """A base do cano (o fim do punho), as aletas e a boca, no espaço do corpo (canhão de fora)."""
    ax, v0 = bn.cannon_axis(1, R_ARM)
    point = lambda v: (ax @ Vector((0.0, v, 0.0, 1.0))).to_3d()
    return point(v0), point(v0 - bn.FIN_AT), point(v0 - bn.CANNON_LENGTH)


def vec(v):
    return [round(float(c), 5) for c in v]


def quat(m):
    q = m.to_quaternion()
    return [round(q.x, 6), round(q.y, 6), round(q.z, 6), round(q.w, 6)]


IDENT = [0.0, 0.0, 0.0, 1.0]
ZERO = [0.0, 0.0, 0.0]


def rig():
    """O rig "bitn": os pivôs no espaço do corpo e as chaves (deslocamento no referencial do pai e
    rotação à volta do pivô), como os do BIT de sempre (tools/blender/bit_arms.py)."""
    base, fins, muzzle = cannon_points()
    wrist = R_ARM["wrist"]
    back = (R_ELBOW - wrist).normalized()        # ao longo do antebraço, para o cotovelo
    spin = Matrix.Rotation(math.radians(-55), 3, AIM)
    nodes = [
        {"name": "RForearm", "part": PREFIX + "rforearm", "parent": "Arm", "pivot": vec(R_ELBOW),
         "keys": [[0.0, ZERO, quat(DOWN)], [FOREARM_UP, ZERO, IDENT]]},
        {"name": "RHand", "part": PREFIX + "rhand", "parent": "RForearm", "pivot": vec(wrist),
         "keys": [[0.0, ZERO, IDENT], [0.12, ZERO, IDENT], [HAND_GONE, vec(back * 0.1), IDENT]],
         "show": [0.0, HAND_GONE]},
        {"name": "RCover", "part": PREFIX + "rcover", "parent": "RForearm", "pivot": vec(R_ELBOW - back * 0.17),
         "keys": [[0.0, ZERO, IDENT]], "show": [COVER_IN, 1.01]},
        {"name": "Gun", "parent": "RForearm", "pivot": vec(base),
         "keys": [[0.0, vec(back * 0.26), IDENT], [GUN_OUT[0], vec(back * 0.26), IDENT], [GUN_OUT[1], ZERO, IDENT], [1.0, ZERO, IDENT]]},
        {"name": "RFins", "part": PREFIX + "rfins", "parent": "Gun", "pivot": vec(fins),
         "keys": [[FINS_OPEN[0], ZERO, quat(spin)], [FINS_OPEN[1], ZERO, IDENT]], "show": [FINS_OPEN[0], 1.01]},
    ]
    # "screen_face": o ecrã a sério da cara mostra as emoções (como o BIT de sempre).
    return {"nodes": nodes, "rest": 1.0, "barrel_dir": vec(AIM), "screen_face": True}, muzzle


def define():
    kit.PARTS.clear()
    bn.GLASS = "rubber"          # no jogo, "screen" é só o ecrã da cara
    parts = {"head": head_part, "torso": torso_part, "shoulders": shoulders_part, "arm": arm_part,
             "rforearm": rforearm_part, "rhand": rhand_part, "rcover": rcover_part, "gun": gun_part,
             "rfins": rfins_part}
    for name, fn in parts.items():
        kit.part(PREFIX + name)(fn)
    kit.part(PREFIX + "leg_l")(leg_part(-1))
    kit.part(PREFIX + "leg_r")(leg_part(1))
    kit.LOW_DETAIL[:] = [PREFIX + name for name in parts]


def merge_json(name, table):
    path = OUTPUT.parent / name
    data = json.loads(path.read_text(encoding="utf-8"))
    data.update(table)
    path.write_text(json.dumps(data, indent=1, sort_keys=True) + "\n", encoding="utf-8")


def write_metrics(rig_entry):
    text = kit.ROSTER.read_text(encoding="utf-8")
    for name, values in kit.HEADS.items():
        if not name.startswith(PREFIX):
            continue
        entry = '"' + name + '": ' + json.dumps(values)
        pattern = r'"' + re.escape(name) + r'"\s*:\s*\{[^}]+\}'
        if re.search(pattern, text):
            text = re.sub(pattern, entry, text, count=1)
        else:
            start = text.index('"heads": {') + len('"heads": {')
            text = text[:start] + "\n\t\t" + entry + "," + text[start:]
    json.loads(text)
    kit.ROSTER.write_text(text, encoding="utf-8", newline="\n")
    for file_name, table in (("knees.json", kit.KNEES), ("ankles.json", kit.ANKLES), ("toes.json", kit.TOES)):
        merge_json(file_name, {k: v for k, v in table.items() if k.startswith(PREFIX)})
    merge_json("rigs.json", {RIG_NAME: rig_entry})


def build():
    define()
    objects = kit.build_kit()
    kit.bake_ao(objects)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_yup=True, export_texcoords=True,
                              export_materials="EXPORT", export_extras=False, export_apply=True,
                              export_vertex_color="NONE")
    tris = {}
    for name, root in objects.items():
        count = 0
        for child in root.children:
            child.data.calc_loop_triangles()
            count += len(child.data.loop_triangles)
        tris[name] = count
    rig_entry, muzzle = rig()
    with open(OUTPUT.parent / ".fila", "w") as queue:       # um de cada vez: há cozinheiros a correr ao mesmo tempo
        fcntl.flock(queue, fcntl.LOCK_EX)
        write_metrics(rig_entry)
    print(OUTPUT.name, OUTPUT.stat().st_size, "bytes")
    for name in sorted(tris):
        if not name.endswith(("_thigh", "_shin", "_foot", "_toe")):
            print("  ", name, tris[name], "triângulos")
    print("MUZZLE", vec(muzzle), "HIP", vec(HIP))


if __name__ == "__main__":
    build()
