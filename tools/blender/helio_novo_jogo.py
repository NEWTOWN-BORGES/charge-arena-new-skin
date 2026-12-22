"""HÉLIO novo e HÉLIO POENTE no jogo: as peças do kit feitas com a geometria dos modelos do Blender (helio_novo.py e
helio_poente.py), pela receita dos robôs novos (robo_novo_jogo.py).

    python3 tools/blender/helio_novo_jogo.py

Escreve art/robots/helionovo.glb e atualiza as cabeças no roster, as juntas das pernas e os rigs "helion" e "heliop".
O roster usa estas peças nas entradas "alt"."helio_novo" e "alt"."helio_poente" (o corrompido), que se vestem as duas
com a marca "helio_novo".

São o mesmo corpo: as pernas e a mão fazem-se uma vez (prefixo helion_); o que muda de cara tem peças de cada um
(heliop_ no corrompido). As asas são nós à parte: a asa ("wing" no rig: o eixo e quanto se levanta) e, presas a ela, sete
penas compridas ("quill": o eixo e quanto cada uma roda até abrir), que scripts/presentation/wings.gd abre quando ele
carrega a luz. Os círculos das costas andam sempre à roda: a auréola, que também flutua ("float"), a roda do sol e, no
corrompido, as labaredas do sol negro ("spin").
"""
import json
import re

import robo_novo_jogo as jogo
import robot_kit as kit
import bit_novo_jogo as bj
import helio_novo as hn
import helio_poente as hp
from mathutils import Vector

PREFIX, DUSK = "helion_", "heliop_"
FINE, FINE_HEAD, FINE_LOOSE = 0.50, 0.60, 0.42      # (as peças que só se veem a mexer levam menos)
HIP = Vector(hn.HIP)
THIGH, SHIN = 0.4950, 0.5150          # as pernas direitas: a anca fica à mesma altura do chão
WING_LIFT = 0.10                      # quanto a asa inteira se levanta ao abrir (radianos)

REST_HAND = hn.hand_rest(1)
HAND = list(REST_HAND)
RAYS = [f"raio{k}" for k in range(8)]
SWORD = ["lamina0", "lamina1", "eixo", "ponta"]


def arm_of(prefix):
    """O braço da espada, com as peças de cada versão."""
    arm = jogo.Arm(prefix, hn, (hn.forearm, hn.sword, hn.hand), (0.420, 1.320, 0.044))
    pivot = arm.rest @ hn.PIVOT
    half = (hn.SWING_AT[0], sum(hn.SWING_AT) / 2, hn.SWING_AT[1])           # meia volta: com o meio, o jogo sabe para que lado
    arm.moving += [
        ("RHinge", "RForearm", ["eixo"], "eixo", pivot, hn.CENTRE_AT),
        ("RBlade0", "RHinge", ["lamina0"], "lamina0", pivot, half),
        ("RBlade1", "RHinge", ["lamina1"], "lamina1", pivot, half),
        ("RSpike", "RHinge", ["ponta"], "ponta", pivot, hn.TIP_AT, {"show": [jogo.at_t(hn.SHOW["ponta"]), jogo.STILL[1]]}),
        ("RPalm", "RForearm", ["palma"], "palma", arm.spot(v=-hn.LN), (*hn.FIST_AT, hn.SWALLOW_AT[1]), {"show": [jogo.STILL[0], jogo.at_t(hn.HIDE["dedo"])]}),
        ("RThumb", "RPalm", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, hn.FIST_AT),
    ]
    for k in range(8):
        arm.moving.append((f"RRay{k}", "RForearm", [f"raio{k}"], f"raio{k}", hn.ray_frame(arm.rest, k).translation,
                           (hn.RAYS_AT[0] + hn.RAYS_STEP * k, hn.RAYS_AT[1] + hn.RAYS_STEP * k)))
    for k in range(3):
        arm.moving.append((f"RFingers{k}", f"RFingers{k - 1}" if k else "RPalm", [f"dedo{i}{k}" for i in range(4)], f"dedo1{k}",
                           REST_HAND[f"dedo1{k}"].translation, hn.FIST_AT))
    # A espada pronta recua a cada tiro; a meio veem-se as peças soltas.
    arm.gun = ("Gun", "RForearm", SWORD, "eixo", pivot, (1.0,), {"show": [jogo.STILL[1], 1.01]})
    return arm


ARM, DUSK_ARM = arm_of(PREFIX), arm_of(DUSK)
LOOSE = [entry[0].lower() for entry in ARM.moving]
HAND_NODES = ("RPalm", "RThumb", "RFingers0", "RFingers1", "RFingers2")


def rig(prefix=PREFIX, arm=ARM):
    entry, muzzle = arm.rig(hn.PIVOT.y - 0.0060 - 0.6000 - hn.TIP_OUT, 3.8, 0.5, viewmodel=[0.72, -0.04])
    if prefix != PREFIX:
        for node in entry["nodes"]:                      # a mão é a mesma
            if node["name"] in HAND_NODES:
                node["part"] = PREFIX + node["name"].lower()
    still = [[0.0, bj.ZERO, bj.IDENT]]
    add = lambda name, part, parent, pivot, **more: entry["nodes"].append({"name": name, "part": prefix + part, "parent": parent, "pivot": bj.vec(pivot), "keys": still, **more})
    for i, side in enumerate((1, -1)):
        plane = hn.wing_plane(side)
        out = (plane.to_3x3() @ Vector((1, 0, 0)))
        turn = Vector((0, 1, 0)).cross(out).normalized()                    # do cimo para fora
        add(f"RWing{i}", f"wing{i}", "Body", plane.translation, wing=[*bj.vec(-turn), WING_LIFT])
        for k in range(len(hn.LONG)):
            rest, spread = (hn.long_quill(k, side, w) for w in (0.0, 1.0))
            a, b = rest.to_3x3() @ Vector((0, 1, 0)), spread.to_3x3() @ Vector((0, 1, 0))
            add(f"RQuill{i}{k}", f"quill{i}{k}", f"RWing{i}", rest.translation, quill=[*bj.vec(a.cross(b).normalized()), round(a.angle(b) - WING_LIFT, 4)])
    # Os círculos das costas andam sempre à roda: a auréola (a partida do corrompido, não), a roda do sol e as labaredas.
    turn = [*bj.vec(Vector((0, 0.06, -1)).normalized()), 0.40] if prefix == PREFIX else []
    add("RHalo", "halo", "Body", hn.HALO, float=[0.0110, 0.9, 0.0, 0.03, *turn])
    add("RHub", "hub", "Body", hn.HUB, spin=[*bj.vec(Vector((0, 0.02, 1)).normalized()), 0.90])
    if prefix != PREFIX:
        add("RFlames", "flames", "Body", hp.SUNSET, spin=[0.0, 0.0, 1.0, 0.45])
    return entry, muzzle


def dressed(mod, build):
    """A mesma peça, com o que é só de cada versão."""
    def go(p):
        if mod is hp:
            with hp.dressed():
                build(p)
        else:
            build(p)
    return go


def head_part(name):
    def build(p):
        hn.head(jogo.Placed(p), "visor")
        kit.HEADS[name] = {"top": 2.151, "center": round(hn.FACE_Y, 3), "aspect": round(hn.FACE_W / hn.FACE_H, 3), "pivot": [0.0, 1.870, -0.040]}
    return build


def torso_part(p):
    q = jogo.Placed(p)
    for build in (hn.torso, hn.back, hn.neck, hn.waist, hn.pelvis):
        build(q)


def dusk_torso(p):
    """O corrompido traz às costas o sol negro."""
    torso_part(p)
    hp.black_sun(jogo.Placed(p))


def shoulders_part(p):
    for side in (-1, 1):
        hn.shoulder(jogo.Placed(p), side)


def arm_part(p):
    """A junta Arm: os dois braços de cima, o antebraço esquerdo com o escudo, e a mão."""
    hn.upper_arm(jogo.Placed(p), -1)
    hn.upper_arm(jogo.Placed(p, ARM.upper), 1)
    whole = jogo.Everything(p)
    hn.forearm(whole, -1, "")
    hn.hand(whole, -1, "")


def own_parts(prefix, arm):
    """O que cada versão tem de seu: {nome: função}."""
    parts = {"head": head_part(prefix + "head"), "torso": torso_part if prefix == PREFIX else dusk_torso, "shoulders": shoulders_part, "arm": arm_part,
             "halo": lambda p: hn.halo(jogo.Placed(p)), "hub": lambda p: hn.wheel(jogo.Placed(p))}
    for i, side in enumerate((1, -1)):
        parts[f"wing{i}"] = lambda p, side=side: hn.wing(jogo.Placed(p), side)
        for k in range(len(hn.LONG)):
            parts[f"quill{i}{k}"] = lambda p, k=k, side=side: hn.long_feather(jogo.Placed(p), k, side)
    parts.update(arm.parts(RAYS, RAYS + ["lamina0", "lamina1", "eixo"] + HAND))
    parts["gun"] = lambda p: arm.place(p, SWORD, arm.posed(1.0))
    if prefix != PREFIX:
        parts["flames"] = lambda p: hp.black_rays(jogo.Placed(p))
    return parts


def fine(name):
    return FINE_HEAD if name == "head" else FINE_LOOSE if name in LOOSE else FINE


if __name__ == "__main__":
    parts = own_parts(PREFIX, ARM)
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(hn, side, THIGH, SHIN, hn.TOE_HINGE)
    dusk = own_parts(DUSK, DUSK_ARM)
    for name in HAND_NODES:                              # a mão solta é a do HÉLIO
        dusk.pop(name.lower())
    for side, sfx in ((-1, "l"), (1, "r")):
        dusk["leg_" + sfx] = jogo.leg_part(hn, side, THIGH, SHIN, hn.TOE_HINGE)

    def extra():
        """As peças do corrompido, no mesmo ficheiro."""
        for name, fn in dusk.items():
            def build(p, fn=dressed(hp, fn), k=fine(name)):
                kit.DETAIL *= k
                fn(p)
            kit.part(DUSK + name)(build)
    jogo.export("helionovo.glb", PREFIX, "helion", HIP, parts, rig, fine, extra)
    # O rig do corrompido, com as peças dele; e a cabeça dele também vai para o roster.
    entry, _muzzle = rig(DUSK, DUSK_ARM)
    bj.merge_json("rigs.json", {"heliop": entry})
    for name in ("knees.json", "ankles.json", "toes.json"):
        found = json.loads((kit.ROOT / "art" / "robots" / name).read_text(encoding="utf-8"))
        bj.merge_json(name, {key.replace(PREFIX, DUSK): value for key, value in found.items() if key.startswith(PREFIX)})
    text = kit.ROSTER.read_text(encoding="utf-8")
    line = '"' + DUSK + 'head": ' + json.dumps(kit.HEADS[DUSK + "head"])
    pattern = r'"' + DUSK + r'head"\s*:\s*\{[^}]+\}'
    if re.search(pattern, text):
        text = re.sub(pattern, line, text, count=1)
    else:
        start = text.index('"heads": {') + len('"heads": {')
        text = text[:start] + "\n\t\t" + line + "," + text[start:]
    json.loads(text)
    kit.ROSTER.write_text(text, encoding="utf-8", newline="\n")
