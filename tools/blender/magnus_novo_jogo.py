"""MAGNUS novo e MAGNUS IMPERADOR no jogo: as peças do kit feitas com a geometria dos modelos do Blender
(magnus_novo.py e magnus_solar.py), pela receita dos robôs novos (robo_novo_jogo.py).

    python3 tools/blender/magnus_novo_jogo.py

Escreve art/robots/magnusnovo.glb e atualiza as cabeças no roster, as juntas das pernas e os rigs "magnusn" e
"magnuss". O roster usa estas peças nas entradas "alt"."magnus_novo" (o corrompido) e "alt"."magnus_solar" (o
IMPERADOR, a forma verdadeira dele), que se vestem as duas com a marca "magnus_novo".

São o mesmo corpo: as pernas, o braço que se transforma e a arma fazem-se uma vez (prefixo magnusn_) e servem aos dois,
cada um com a sua paleta; a cabeça, o tronco, os ombros e o braço esquerdo são de cada um (magnuss_ no solar).
"""
import json
import math

import robo_novo_jogo as jogo
import robot_kit as kit
import bit_novo_jogo as bj
import magnus_novo as mg
import magnus_solar as ms
from mathutils import Vector

PREFIX, SOLAR = "magnusn_", "magnuss_"
FINE, FINE_HEAD, FINE_LOOSE = 0.50, 0.60, 0.42      # (as peças que só se veem a mexer levam menos)
HIP = Vector(mg.HIP)
THIGH, SHIN = 0.3030, 0.2700          # as pernas direitas: a anca fica à mesma altura do chão

ARM = jogo.Arm(PREFIX, mg, (mg.forearm, mg.bazooka, mg.hand), (0.575, 1.018, 0.060))
REST_HAND = mg.hand_rest(1)
ARM.moving += [
    ("RSleeve", "RForearm", ["manga"], "manga", ARM.spot(v=mg.CUFF_V), mg.PILLARS_AT[0]),
    ("RCollar", "RSleeve", ["colar"], "colar", ARM.spot(v=mg.CUFF_V), mg.COLLAR_AT),
    ("RTube", "RForearm", ["cano"], "cano", ARM.spot(v=-0.2020), mg.PILLARS_AT[0]),
    ("RRocket", "RForearm", ["foguete"], "foguete", ARM.spot(v=-0.1000), mg.ROCKET_AT),
    ("RVent0", "RForearm", ["escape0"], "escape0", ARM.spot(-0.0420, -0.1300, 0.0960), mg.VENTS_AT),
    ("RVent1", "RForearm", ["escape1"], "escape1", ARM.spot(0.0420, -0.1300, 0.0960), mg.VENTS_AT),
    ("RSight", "RForearm", ["mira"], "mira", ARM.spot(*mg.SIGHT), mg.SIGHT_AT),
    ("RPalm", "RForearm", ["palma"], "palma", ARM.spot(v=-mg.LN), (*mg.FIST_AT, mg.SWALLOW_AT[1])),
    ("RThumb", "RPalm", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, mg.FIST_AT),
]
for i in range(4):
    ARM.moving.append((f"RPlate{i}", "RForearm", [f"pilar{i}"], f"pilar{i}", ARM.spot(v=-0.1900), mg.PILLARS_AT[i % 2]))
for k in range(3):
    ARM.moving.append((f"RFingers{k}", f"RFingers{k - 1}" if k else "RPalm", [f"dedo{i}{k}" for i in range(4)], f"dedo1{k}",
                       REST_HAND[f"dedo1{k}"].translation, mg.FIST_AT))
# A boca pronta (manga, colar, tubo e foguete) recua a cada tiro; a meio veem-se as peças soltas.
MOUTH = ["manga", "colar", "cano", "foguete"]
ARM.gun = ("Gun", "RForearm", MOUTH, "manga", ARM.spot(v=mg.CUFF_V), (1.0,), {"show": [jogo.STILL[1], 1.01]})
LOOSE = [entry[0].lower() for entry in ARM.moving]


def rig():
    front = mg.CUFF_V - mg.SLIDE - mg.CUFF_H / 2 - mg.COLLAR_OUT
    return ARM.rig(front - 0.0200, 3.6, 1.0, viewmodel=[0.66, -0.08])


def head_part(mod, name):
    def build(p):
        q = jogo.Placed(p)
        if mod is ms:
            with ms.dressed():
                mg.head(q, "visor")
        else:
            mg.head(q, "visor")
        kit.HEADS[name] = {"top": 1.718, "center": round(mg.FACE_Y, 3), "aspect": round(mg.FACE_W / mg.FACE_H, 3), "pivot": [0.0, 1.5, -0.16]}
    return build


def dressed(mod, build):
    """A mesma peça, com o que é só de cada versão."""
    def go(p):
        if mod is ms:
            with ms.dressed():
                build(p)
        else:
            build(p)
    return go


def torso_part(p):
    q = jogo.Placed(p)
    for build in (mg.torso, mg.back, mg.neck, mg.pelvis):
        build(q)


def shoulders_part(p):
    for side in (-1, 1):
        mg.shoulder(jogo.Placed(p), side)


def arm_part(p):
    """A junta Arm: os dois braços de cima, o antebraço esquerdo (com a grilheta ou a pulseira) e a mão."""
    mg.upper_arm(jogo.Placed(p), -1)
    mg.upper_arm(jogo.Placed(p, ARM.upper), 1)
    whole = jogo.Everything(p)
    mg.forearm(whole, -1, "")
    mg.hand(whole, -1, "")


if __name__ == "__main__":
    hand = list(REST_HAND)
    plates = [f"pilar{i}" for i in range(4)]
    parts = {"head": head_part(mg, PREFIX + "head"), "torso": torso_part, "shoulders": shoulders_part, "arm": arm_part}
    # Pronta, a arma é a boca (o Gun); em mão, a boca está recolhida e desenha-se com o resto.
    parts.update(ARM.parts(plates + ["escape0", "escape1", "mira"], plates + ["manga", "mira"] + hand))
    parts["gun"] = lambda p: ARM.place(p, MOUTH, ARM.posed(1.0))
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(mg, side, THIGH, SHIN, mg.TOE_HINGE)
    own = {"head": head_part(ms, SOLAR + "head"), "torso": dressed(ms, torso_part), "shoulders": dressed(ms, shoulders_part), "arm": dressed(ms, arm_part)}

    def extra():
        """As peças só do solar, no mesmo ficheiro."""
        for name, fn in own.items():
            fine = FINE_HEAD if name == "head" else FINE

            def build(p, fn=fn, fine=fine):
                kit.DETAIL *= fine
                fn(p)
            kit.part(SOLAR + name)(build)
    jogo.export("magnusnovo.glb", PREFIX, "magnusn", HIP, parts, rig, lambda name: FINE_HEAD if name == "head" else FINE_LOOSE if name in LOOSE else FINE, extra)
    # O rig do solar é o mesmo, com as mesmas peças; e a cabeça dele também vai para o roster.
    rigs = json.loads((kit.ROOT / "art" / "robots" / "rigs.json").read_text(encoding="utf-8"))
    bj.merge_json("rigs.json", {"magnuss": rigs["magnusn"]})
    bj.PREFIX = SOLAR
    text = kit.ROSTER.read_text(encoding="utf-8")
    entry = '"' + SOLAR + 'head": ' + json.dumps(kit.HEADS[SOLAR + "head"])
    if entry not in text:
        import re
        pattern = r'"' + SOLAR + r'head"\s*:\s*\{[^}]+\}'
        if re.search(pattern, text):
            text = re.sub(pattern, entry, text, count=1)
        else:
            start = text.index('"heads": {') + len('"heads": {')
            text = text[:start] + "\n\t\t" + entry + "," + text[start:]
        json.loads(text)
        kit.ROSTER.write_text(text, encoding="utf-8", newline="\n")
