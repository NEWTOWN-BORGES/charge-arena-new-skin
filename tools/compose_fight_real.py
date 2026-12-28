#!/usr/bin/env python3
"""Os sons da LUTA, feitos de gravações verdadeiras por camadas: o golpe seco, o corpo, a chapa dos robôs, o grave que se sente e a sala.

    python3 tools/compose_fight_real.py <pasta das gravações> [nome ...]

As gravações são todas CC0 e vêm da OpenGameArt; a lista, com os autores e as ligações, está em docs/creditos-sons-luta.md. Não ficam
no repositório (são 90 MB): cada pacote vai para uma pasta com o nome da página. Escreve audio/sfx/fight/*.wav e *.ogg. Os volumes
estão todos aqui (o segundo número de cada receita): em `fight_sound.gd` só se mexe na mistura.
"""
from __future__ import annotations

import concurrent.futures
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from som_oficina import *  # noqa: E402,F401,F403
from som_oficina import SR, np  # noqa: E402

SAIDA = Path(__file__).resolve().parents[1] / "audio" / "sfx" / "fight"
LISTA = Path(__file__).resolve().parents[1] / "art" / "fight" / "sons.json"
FONTES = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("fontes")
PACOTES = {
    "soc": "37-hitspunches", "toa": "12-wet-towel-hittingfallingpunching-floor-sounds", "esp": "20-sword-sound-effects-attacks-and-clashes", "esc": "10-impactshield-blocks",
    "bam": "swish-bamboo-stick-weapon-swhoshes", "swi": "swishes-sound-pack", "arm": "fantasy-weapons-and-apparel-sfx-library", "met": "metal-impact-sounds", "wom": "wood-and-metal-sound-effects-volume-2",
    "mad": "35-wooden-crackshitsdestructions", "que": "75-cc0-breaking-falling-hit-sfx", "cem": "100-cc0-sfx", "ce2": "100-cc0-sfx-2", "tir": "25-cc0-bang-firework-sfx", "sci": "50-cc0-sci-fi-sfx",
    "rpg": "80-cc0-rpg-sfx", "ken": "50-rpg-sound-effects", "voz": "voiceover-pack-fighter-40-taunts", "ele": "electricity-game-sound-pack", "zum": "electric-buzz", "sab": "light-sabre-sounds",
    "mar": "battle-at-sea", "exp": "chunky-explosion", "lon": "muffled-distant-explosion", "tro": "rain-long-thunder", "fol": "20-rustles-dry-leaves", "pas": "fantozzis-footsteps-grasssand-stone",
    "pa2": "footsteps-leather-cloth-armor", "arv": "tree-creaking", "ond": "water-waves", "pra": "beach-ocean-waves", "ven": "wind-whoosh-loop", "pub": "crowd-shoutingspeaking-ambience",
    "pal": "applause-in-a-large-hall-or-church", "gri": "female-warrior-cheer", "gai": "solo-seagull-sound-effects", "fog": "fire-crackling", "lar": "fireplace-sound-loop", "tam": "horde-war-drums-loop",
    "agu": "40-cc0-water-splash-slime-sfx", "pop": "bubbles-pop", "pir": "pirates-orchestra-208",
    "bat": "52-cc0-drums-and-synths", "ove": "overloading-sound", "med": "medieval-sound-effects-weapon-impacts",
    "ani": "determination-anime-style-music", "per": "determined-pursuit-epic-orchestra-loop", "bos": "boss-battle-music",
    "kot": "bosskoto", "nen": "boss-battle-2-symphonic-metal",
}
_LISTAS: dict = {}


def onde(pacote: str, nome: str) -> str:
    """O ficheiro de um pacote pelo fim do nome, sem a extensão."""
    if pacote not in _LISTAS:
        pasta = FONTES / PACOTES[pacote]
        _LISTAS[pacote] = {re.sub(r"(\.(wav|ogg|mp3|flac|aif))+$", "", a.lower()): str(pasta / a) for a in sorted(os.listdir(pasta))}
    for k, v in _LISTAS[pacote].items():
        if k.endswith(nome.lower()):
            return v
    raise SystemExit(f"falta {nome} em {PACOTES[pacote]}")


def f(pacote: str, nome: str, canais: int = 1):
    """Uma gravação a começar no golpe."""
    return ataque(ler(onde(pacote, nome), canais))


def tudo(pacote: str, nome: str, canais: int = 1):
    """A gravação como está."""
    return ler(onde(pacote, nome), canais)


def x(pacote, nome, segundos, *faixas, tons=0.0):
    """O tijolo de quase todas as camadas: gravação, comprimento, equalização, tom, e volume certo."""
    s = f(pacote, nome)
    if tons:
        s = tom(s, tons)
    s = fim(s, segundos)
    return n(eq(s, *faixas) if faixas else s)


def g(nome, k, segundos, *faixas, tons=0.0):
    """Uma pancada das gravações de armas medievais: a k-ésima mais forte desse ficheiro."""
    chave = ("g", nome)
    if chave not in _LISTAS:
        _LISTAS[chave] = separa(ler(onde("med", nome)))
    s = ataque(_LISTAS[chave][k % min(6, len(_LISTAS[chave]))])
    if tons:
        s = tom(s, tons)
    s = fim(s, segundos)
    return n(eq(s, *faixas) if faixas else s)


def de(lista, k):
    return lista[k % len(lista)]


def cola(s, puxa=1.6, golpe=3.0, molho=-21.0, segundos=0.35, brilho=5000.0, seed=3, largo=False):
    """O que faz de várias camadas um só som: ataque, um pouco de aperto e a mesma sala."""
    s = realca(s, golpe)
    s = s / (np.abs(s).max() + 1e-9)
    s = aperta(s, puxa)
    return sala(s, segundos, molho, brilho, 6.0, seed, largo)


RECEITAS: dict = {}


def receita(nome, quantos, alvo, largo=False, janela=0.1):
    def poe(fn):
        RECEITAS[nome] = (fn, quantos, alvo, largo, janela)
        return fn
    return poe


# ================================================================ os socos e os pontapés (punhos de metal em blindagem)
@receita("soco", 5, -15.0)
def _(k):
    return cola(mistura(
        (x("soc", de(["hit12", "hit11", "hit23", "hit31", "hit10"], k), .26, ("hp", 60, 2), ("bell", 170, 3, 1.0)), 0, 0),
        (x("toa", de(["-01", "-04", "-06", "-11", "-07"], k), .10, ("hp", 900, 2), ("lp", 9500, 1)), 0, -6),
        (g(de(["mace axe blade and haft", "mace seax blade", "mace spear blade"], k), k, .16, ("hp", 500, 1), ("lp", 6000, 1), tons=-4), 1, -10),
        (x("que", de(["metal_hit_02", "metal_hit_06", "metal_hit_04", "metal_hit_02", "metal_hit_05"], k), .2, ("hp", 180, 1), tons=de([0, 1, 0, -3, 2], k)), 1, -9),
        (estrondo(168 + 9 * k, 66, .12, 3.0, seed=k), 0, -7)), 1.9, 4.0, -23.0)


@receita("soco_forte", 4, -10.5)
def _(k):
    return cola(mistura(
        (x("soc", de(["hit24", "hit36", "hit21", "hit25"], k), .42, ("hp", 42, 2), ("lp", 7000, 1)), 0, 0),
        (x("cem", de(["slam_02", "slam_03", "slam_04", "slam_06"], k), .34, ("hp", 70, 1), ("bell", 260, 3, .9)), 0, -3),
        (x("toa", de(["-02", "-08", "-12", "-03"], k), .14, ("hp", 800, 2)), 0, -5),
        (x("tir", de(["bang_01", "bang_06", "bang_07", "bang_09"], k), .30, ("hp", 500, 1), ("lp", 9000, 1)), 1, -8),
        (x("ce2" if k % 2 else "cem", de(["metal_08", "metal_hit_01", "metal_09", "metal_hit_01"], k), .45, ("hp", 240, 1), tons=de([0, 0, 0, -4], k)), 3, -11),
        (g(de(["mace norse sword blade", "mace sabre blade", "mace katana blade"], k), k, .4, ("hp", 300, 1), ("lp", 7000, 1), tons=-7), 0, -8),
        (x("que", de(["metal_falling_01", "metal_falling_02", "metal_falling_05", "metal_falling_04"], k), .5, ("hp", 900, 1), ("lp", 8000, 1)), 70, -23),
        (estrondo(125, 41, .42, 2.6, seed=k), 0, -2)), 2.4, 5.0, -15.0, .85, 4200.0, 3 + k)


@receita("gira", 6, -25.0)
def _(k):
    return mistura(
        (x("bam", de(["swosh-08", "swosh-12", "swosh-15", "swosh-22", "swosh-36", "swosh-14"], k), .34, ("hp", 160, 1), ("bell", 900, 4, .7), ("lp", 7000, 1)), 0, 0),
        (x("swi", de(["swish-10", "swish-11", "swish-12", "swish-13", "swish-9", "swish-7"], k), .2, ("hp", 300, 1)), 6, -8))


@receita("gira_forte", 4, -21.0)
def _(k):
    s = n(eq(fim(tom(f("bam", de(["swosh-38", "swosh-41", "swosh-13", "swosh-31"], k)), de([-3, -2, -4, -3], k)), .7), ("hp", 90, 1), ("bell", 420, 4, .8)))
    ar = n(varre(ruido(.42, 11 + k), 500, 2600, 1.4) * np.hanning(int(.42 * SR)) ** .8)
    return sala(mistura((s, 0, 0), (ar, 0, -7)), .5, -22.0)


# ================================================================ as lâminas
@receita("lamina", 6, -24.0)
def _(k):
    return mistura(
        (x("bam", de(["swosh-04", "swosh-11", "swosh-17", "swosh-20", "swosh-19", "swosh-37"], k), .36, ("hp", 260, 1), ("bell", 1500, 5, .8), tons=3), 0, 0),
        (x("esp", de(["__sword.2", "__sword.3", "__sword.4", "__sword.7", "__sword.1", "__sword.10"], k), .34, ("hp", 2600, 1), ("lp", 11000, 1)), 0, -8))


@receita("corta", 6, -14.0)
def _(k):
    return cola(mistura(
        (g(de(["axe katana blade on blade", "axe sabre blade on blade", "norse sword katana blade on blade"], k), k, .34, ("hp", 500, 1), ("lp", 12000, 2)), 0, -1),
        (x("arm", "clash-" + de(["21", "22", "23", "26", "28", "33"], k), .34, ("hp", 1500, 1), ("bell", 7800, -3, 1.0), ("lp", 12500, 2)), 0, -7),
        (x("esp", "clash." + de(["1", "3", "5", "6", "9", "8"], k), .22, ("hp", 1800, 1)), 0, -9),
        (x("ken", de(["knifeslice", "knifeslice2"], k), .26, ("hp", 700, 1), tons=de([0, 0, -2, 2, 3, -3], k)), 0, -6),
        (x("soc", de(["hit14", "hit15", "hit17", "hit18", "hit13", "hit04"], k), .24, ("hp", 80, 1), ("lp", 5000, 1)), 0, -3),
        (x("que", de(["metal_hit_03", "metal_hit_01", "metal_hit_06"], k), .16, ("hp", 500, 1)), 2, -13),
        (estrondo(190, 75, .12, 2.6, seed=k), 0, -9)), 1.6, 4.0, -21.0, .5, 7000.0)


@receita("corta_forte", 4, -10.0)
def _(k):
    return cola(mistura(
        (g(de(["sabre norse sword blade on blade", "norse sword katana blade on blade", "axe norse sword blade on blade", "mace norse sword blade"], k), k, .8, ("hp", 350, 1), ("lp", 12000, 2), tons=de([-2, -3, -2, -4], k)), 0, 0),
        (x("arm", "clash-" + de(["29", "27", "32", "39"], k), .7, ("hp", 900, 1), ("lp", 12000, 2), tons=de([-2, -1, -3, -2], k)), 0, -7),
        (x("arm", "thermos-scrape-0" + de(["1", "3", "4", "5"], k), .55, ("hp", 2200, 1), ("lp", 10500, 1), tons=-3), 5, -14),
        (x("soc", de(["hit08", "hit36", "hit24", "hit25"], k), .4, ("hp", 45, 1)), 0, -1),
        (x("tir", de(["bang_09", "bang_01", "bang_07", "bang_06"], k), .35, ("hp", 420, 1)), 0, -7),
        (x("cem", de(["metal_12", "metal_08", "metal_05", "metal_09"], k), .5, ("hp", 200, 1)), 2, -9),
        (x("que", de(["metal_falling_02", "metal_falling_01", "metal_falling_04", "metal_falling_05"], k), .5, ("hp", 1200, 1)), 80, -22),
        (estrondo(140, 44, .4, 2.4, seed=k), 0, -4)), 2.0, 5.0, -14.0, 1.0, 6500.0, 9 + k)


# O ninja: mais fino, mais rápido, com a eletricidade a morder.
def _faisca(segundos, seed):
    r = np.random.default_rng(seed)
    s = tudo("ele", "snaploop")
    i = int(r.uniform(0.2, 3.6) * SR)
    return n(eq(fim(s[i:i + int(segundos * SR)], segundos), ("hp", 1200, 2)))


@receita("talho", 5, -14.5)
def _(k):
    return cola(mistura(
        (x("esp", "__sword." + de(["3", "4", "6", "2", "7"], k), .2, ("hp", 2400, 1), ("lp", 12500, 2)), 0, -5),
        (x("rpg", de(["blade_01", "blade_02", "blade_03"], k), .2, ("hp", 1500, 1), tons=de([0, 0, 0, 3, -3], k)), 0, -3),
        (g("sabre katana blade on blade", k, .24, ("hp", 900, 1), ("lp", 12500, 2), tons=2), 0, -3),
        (x("soc", de(["hit17", "hit12", "hit18", "hit10", "hit14"], k), .16, ("hp", 140, 1)), 0, -4),
        (_faisca(.14, 30 + k), 6, -17),
        (estrondo(230, 95, .08, 2.6, seed=k), 0, -11)), 1.5, 5.0, -23.0, .4, 8000.0)


@receita("talho_forte", 4, -11.0)
def _(k):
    return cola(mistura(
        (x("esp", "__sword." + de(["9", "5", "8", "10"], k), .5, ("hp", 1500, 1), ("lp", 12500, 2)), 0, -5),
        (g("norse sword katana blade on blade", k, .7, ("hp", 600, 1), ("lp", 12500, 2)), 0, -1), (x("arm", "clash-" + de(["30", "31", "37", "42"], k), .5, ("hp", 1500, 1), ("lp", 12000, 2)), 0, -8),
        (x("soc", de(["hit36", "hit25", "hit24", "hit21"], k), .32, ("hp", 60, 1)), 0, -1),
        (x("ele", "groundhit", .26, ("hp", 900, 1)), 0, -8),
        (_faisca(.32, 40 + k), 10, -14),
        (estrondo(170, 50, .3, 2.6, seed=k), 0, -5)), 1.8, 5.0, -15.0, .8, 7500.0, 5 + k)


@receita("zas", 4, -19.0)
def _(k):
    return sala(mistura(
        (g(de(["sabre katana blade on blade", "spear katana blade on blade"], k), 2 + k, .5, ("hp", 1400, 1), ("lp", 13000, 2), tons=3), 0, 0),
        (x("esp", "clash." + de(["2", "7", "10", "4"], k), .2, ("hp", 2500, 1)), 0, -5)), .7, -17.0, 8000.0, seed=k)


@receita("zas_forte", 3, -14.0)
def _(k):
    return sala(mistura(
        (g("sabre norse sword blade on blade", k, .9, ("hp", 900, 1), ("lp", 12500, 2), tons=1), 0, 0), (x("arm", "clash-" + de(["41", "36", "35"], k), 1.0, ("hp", 1200, 1), ("lp", 12500, 2)), 0, -7),
        (x("arm", "thermos-scrape-0" + de(["2", "5", "1"], k), .6, ("hp", 2600, 1), ("lp", 11000, 1)), 0, -8),
        (x("cem", de(["bell_01", "gong_01", "bell_03"], k), .9, ("hp", 500, 1), ("lp", 9000, 1), tons=-5), 0, -14)), 1.2, -13.0, 7500.0, seed=4 + k)


# ================================================================ defender
@receita("defende", 5, -17.5)
def _(k):
    return cola(mistura(
        (x("esc", "impact." + de(["1", "3", "6", "9", "5"], k), .3, ("hp", 120, 1), ("lp", 8000, 1)), 0, 0),
        (g(de(["mace sabre blade", "mace norse sword blade", "axe sabre blade on hilt"], k), 1 + k, .3, ("hp", 250, 1), ("lp", 9000, 1), tons=-3), 0, -3), (x("que", de(["metal_hit_04", "metal_hit_05"], k), .25, ("hp", 120, 1), tons=de([0, 0, -2, 3, -2], k)), 0, -6),
        (x("met", de(["clink1_0", "clink2", "clink3"], k), .2, ("hp", 900, 1)), 1, -12),
        (estrondo(150, 70, .12, 2.4, seed=k), 0, -8)), 1.6, 3.0, -20.0, .45)


@receita("perfeita", 2, -11.5)
def _(k):
    brilho = mistura(
        (g("spear norse sword blade on blade", k, 1.0, ("hp", 700, 1), ("lp", 13000, 2)), 0, 0), (x("arm", "clash-" + de(["41", "39"], k), 1.1, ("hp", 1400, 1), ("lp", 13000, 2)), 0, -5),
        (x("met", "bing1", .7, ("hp", 500, 1), tons=de([5, 7], k)), 0, -7),
        (x("cem", "bell_03", .9, ("hp", 1500, 1)), 0, -12))
    return sala(mistura((brilho, 0, 0), (x("esc", "impact.10", .3, ("hp", 90, 1)), 0, -2), (x("tir", "bang_09", .3, ("hp", 300, 1)), 0, -8), (estrondo(160, 45, .5, 2.2, seed=k), 0, -3)), 1.4, -12.0, 8500.0, seed=2 + k)


@receita("quebra", 2, -10.0)
def _(k):
    return cola(mistura(
        (x("que", de(["glass_breaking_06", "glass_breaking_04"], k), .9, ("hp", 700, 1), ("lp", 11000, 1)), 4, -5),
        (x("cem", de(["slam_05", "slam_01"], k), .4, ("hp", 90, 1)), 0, -1),
        (x("ce2", "metal_hit_01", .6, ("hp", 150, 1), tons=-3), 0, -4),
        (x("tir", de(["bang_01", "bang_03"], k), .5, ("hp", 200, 1)), 0, -5),
        (x("que", "metal_falling_02", .6, ("hp", 800, 1)), 90, -16),
        (estrondo(130, 38, .55, 2.6, seed=k), 0, -1)), 2.2, 4.0, -13.0, 1.1, 6000.0, 6)


@receita("aco", 5, -17.0)
def _(k):
    return sala(mistura(
        (g(de(["norse sword katana blade on blade", "sabre norse sword blade on blade", "sabre katana blade on blade"], k), 1 + k, .6, ("hp", 500, 1), ("lp", 12500, 2)), 0, 0),
        (x("wom", de(["metal1", "metal2", "metal9", "metal5", "metal6"], k), .2, ("hp", 600, 1)), 0, -13)), .5, -19.0, 8000.0, seed=k)


@receita("ferro", 5, -14.5)
def _(k):       # ferramenta e sucata a bater em blindagem
    return cola(mistura(
        (x("soc", de(["hit23", "hit12", "hit31", "hit11", "hit10"], k), .24, ("hp", 60, 2)), 0, -3),
        (x("ce2" if k % 2 else "cem", de(["metal_08", "metal_hit_01", "metal_09", "metal_hit_01", "metal_08"], k), .34, ("hp", 200, 1), tons=de([2, 0, 1, -2, 4], k)), 0, -1),
        (x("wom", de(["metal2", "metal5", "metal1", "metal9", "metal6"], k), .28, ("hp", 420, 1), tons=de([-3, -5, -2, -4, -6], k)), 2, -4),
        (x("que", de(["metal_hit_04", "metal_hit_06", "metal_hit_02", "metal_hit_05", "metal_hit_03"], k), .22, ("hp", 180, 1)), 0, -5),
        (estrondo(150 + 8 * k, 58, .14, 3.0, seed=k), 0, -6)), 1.9, 4.5, -21.0, .4)


@receita("ferro_forte", 3, -10.0)
def _(k):       # e com toda a força: a chapa canta
    return cola(mistura(
        (x("soc", de(["hit24", "hit36", "hit21"], k), .40, ("hp", 42, 2)), 0, -2), (x("cem", de(["slam_02", "slam_04", "slam_06"], k), .34, ("hp", 70, 1)), 0, -2),
        (x("met", "bing1", .8, ("hp", 200, 1), tons=de([-6, -9, -4], k)), 0, -7), (x("cem", "metal_11", .5, ("hp", 160, 1), tons=de([-4, -2, -6], k)), 0, -3),
        (x("wom", de(["metal9", "metal6", "metal2"], k), .4, ("hp", 300, 1), tons=-7), 3, -5), (x("que", de(["metal_falling_02", "metal_falling_01", "metal_falling_04"], k), .5, ("hp", 800, 1)), 90, -17),
        (estrondo(118, 38, .45, 2.6, seed=k), 0, -2)), 2.4, 5.0, -15.0, .9, 4400.0, 5 + k)


@receita("lua", 5, -14.5)
def _(k):       # uma lua da ÓRBITA a bater: pedra que canta
    return cola(mistura(
        (x("soc", de(["hit23", "hit12", "hit31", "hit11", "hit10"], k), .24, ("hp", 60, 2)), 0, -3),
        (x("rpg", de(["item_stone_01", "stones_04", "item_stone_01", "stones_02", "stones_04"], k), .30, ("hp", 150, 1), tons=de([2, -1, 4, 0, 3], k)), 0, -1),
        (x("que", de(["rock_breaking_01", "rock_breaking_03", "rock_breaking_02", "rock_breaking_03", "rock_breaking_01"], k), .26, ("hp", 500, 1), tons=3), 4, -8),
        (x("met", "bing1", .8, ("hp", 420, 1), tons=de([3, 5, 0, 7, 2], k)), 0, -12),
        (estrondo(150 + 8 * k, 58, .16, 3.0, seed=k), 0, -5)), 1.8, 4.5, -21.0, .6)


@receita("lua_forte", 3, -10.0)
def _(k):       # e a lua grande a cair: o chão abre e ela fica a soar
    return cola(mistura(
        (x("soc", de(["hit24", "hit36", "hit21"], k), .40, ("hp", 42, 2)), 0, -2), (x("rpg", de(["stones_04", "stones_02", "stones_04"], k), .6, ("hp", 90, 1), tons=de([-7, -6, -9], k)), 0, 0),
        (x("que", de(["rock_breaking_02", "rock_breaking_01", "rock_breaking_03"], k), .9, ("hp", 260, 1), tons=-3), 8, -4), (x("met", "bing1", 1.3, ("hp", 180, 1), tons=de([-4, -7, -2], k)), 0, -10),
        (x("cem", "slam_04", .3, ("lp", 2600, 1), tons=-3), 0, -2), (estrondo(112, 34, .6, 2.6, seed=k), 0, 0)), 2.3, 5.0, -15.0, 1.2, 4200.0, 5 + k)


@receita("embate", 2, -9.5)
def _(k):
    return cola(mistura(
        (g("norse sword katana blade on blade", k, .8, ("hp", 300, 1), ("lp", 12000, 2), tons=-4), 0, 0), (x("arm", "clash-" + de(["36", "40"], k), .9, ("hp", 900, 1), ("lp", 12000, 2)), 0, -7),
        (x("mar", "cannon_hit_wall_no_splash", .8, ("hp", 60, 1), ("lp", 6000, 1)), 0, -2),
        (x("tir", de(["bang_01", "bang_09"], k), .4, ("hp", 300, 1)), 0, -4),
        (x("cem", "metal_08", .6, ("hp", 90, 1)), 0, -6),
        (_faisca(.5, 60 + k), 20, -16),
        (estrondo(150, 36, .7, 2.6, seed=k), 0, 0)), 2.4, 4.0, -12.0, 1.4, 6000.0, 8)


# ================================================================ mover-se
@receita("passo", 6, -31.0)
def _(k):
    # No estádio: pedra e areia fina, com o peso de um robô por baixo.
    return mistura(
        (x("pas", de(["stonel1", "stonel2", "stonel3", "stoner1", "stoner2", "stoner3"], k), .24, ("hp", 200, 1), ("lp", 8500, 1)), 0, 0),
        (x("ce2", de(["footstep_wood_01", "footstep_wood_03", "footstep_wood_04"], k), .16, ("lp", 900, 1), tons=-3), 0, -4),
        (x("pa2", de(["step_metal", "step_metal (2)", "step_metal (3)", "step_metal (4)"], k), .2, ("hp", 900, 1)), 4, -9),
        (estrondo(110, 60, .07, 2.0, seed=k), 0, -14))


@receita("passo_madeira", 6, -29.0)
def _(k):
    return mistura(
        (x("ken", de(["footstep08", "footstep01", "footstep03", "footstep00", "footstep07", "footstep02"], k), .22, ("hp", 90, 1), ("lp", 6000, 1)), 0, 0),
        (x("ce2", de(["footstep_wood_01", "footstep_wood_02", "footstep_wood_03", "footstep_wood_04"], k), .2, ("bell", 190, 4, 1.0)), 0, -3),
        (x("wom", de(["wood16", "wood2", "wood14", "wood17", "wood10", "wood13"], k), .16, ("hp", 300, 1), ("lp", 5000, 1), tons=-5), 1, -11),
        (x("pa2", de(["step_metal", "step_metal (2)", "step_metal (3)", "step_metal (4)"], k), .2, ("hp", 1200, 1)), 4, -12))


@receita("salto", 3, -25.0)
def _(k):
    return mistura(
        (x("bam", de(["swosh-26", "swosh-16", "swosh-39"], k), .36, ("hp", 180, 1), ("lp", 6000, 1), tons=2), 0, 0),
        (x("arm", de(["boots-leather-jump-01", "boots-leather-jump-02", "boots-leather-jump-03"], k), .22, ("hp", 60, 1)), 0, -2),
        (x("sci", "misc_04", .3, ("hp", 300, 1), ("lp", 4000, 1), tons=de([5, 7, 3], k)), 0, -13))


@receita("cai", 4, -16.0)
def _(k):
    return cola(mistura(
        (x("cem", de(["slam_04", "slam_03", "slam_02", "slam_06"], k), .3, ("hp", 45, 1), ("lp", 5500, 1)), 0, 0),
        (x("soc", de(["hit07", "hit02", "hit27", "hit35"], k), .3, ("hp", 40, 1)), 0, -4),
        (x("cem", de(["metal_03", "metal_07", "metal_10", "metal_06"], k), .3, ("hp", 250, 1)), 4, -12),
        (x("que", de(["rock_falling_01", "rock_falling_02", "rock_falling_08", "rock_falling_03"], k), .5, ("hp", 500, 1)), 25, -14),
        (estrondo(105, 42, .3, 2.6, seed=k), 0, -4)), 1.8, 2.0, -18.0, .6, 3800.0)


@receita("investida", 3, -17.5)
def _(k):
    jato = n(varre(ruido(.5, 21 + k), 420, 3400, 1.2) * np.interp(np.arange(int(.5 * SR)) / SR, [0, .05, .16, .5], [0, 1, .8, 0]))
    return sala(mistura(
        (x("bam", de(["swosh-41", "swosh-31", "swosh-38"], k), .5, ("hp", 110, 1), tons=-1), 0, 0), (jato, 0, -2),
        (x("sci", "rocket_01", .45, ("hp", 90, 1), ("lp", 5000, 1), tons=4), 0, -5),
        (x("soc", "hit33", .2, ("lp", 900, 1)), 0, -5)), .5, -20.0, seed=k)


@receita("some", 3, -18.0)
def _(k):
    # O ar a fechar-se onde ele estava: um sopro ao contrário e um estalo surdo.
    return sala(mistura(
        (x("bam", de(["swosh-13", "swosh-26", "swosh-34"], k), .4, ("hp", 200, 1), tons=de([4, 6, 3], k)), 0, 0), (n(eq(inverte(fim(f("ce2", "air_02"), .22, 1.0)), ("hp", 700, 1))), 0, -8),
        (x("sci", "teleport_01", .3, ("hp", 200, 1), tons=de([0, 3, -2], k)), 0, -9), (_faisca(.2, 70 + k), 12, -14),
        (estrondo(240, 60, .16, 2.4, seed=k), 0, -8)), .6, -18.0, 7000.0, seed=k)


@receita("fumo", 2, -15.0)
def _(k):
    return sala(mistura(
        (x("tir", de(["bang_08", "bang_10"], k), .4, ("hp", 90, 1), ("lp", 5000, 1)), 0, 0),
        (n(eq(fim(tudo("ce2", "air_01")[4000:], .9), ("hp", 500, 1), ("lp", 7000, 1))), 10, -6), (estrondo(140, 55, .25, 2.2, seed=k), 0, -5)), .7, -18.0)


@receita("embainha", 2, -20.0)
def _(k):
    return sala(mistura(
        (x("arm", de(["seax-unsheathe-01", "knife-unsheathe-03"], k), .4, ("hp", 900, 1)), 0, -2), (x("arm", "sheath-squeeze-04", .3, ("hp", 2500, 1), tons=4), 0, -9),
        (x("rpg", "metal_03", .3, ("hp", 1200, 1)), 240, 0), (x("ken", "metallatch", .2, ("hp", 700, 1)), 240, -3)), .8, -17.0, 8000.0)


@receita("servo", 5, -29.0)
def _(k):
    # As juntas dos robôs: um motorzinho que arranca e trava.
    t = np.arange(int(.22 * SR)) / SR
    alto = [540, 620, 470, 700, 580][k]
    fr = alto * (1 + .45 * np.sin(np.pi * t / .22) ** 1.5)
    fase = 2 * np.pi * np.cumsum(fr) / SR
    motor = (np.sin(fase) + .5 * np.sin(2.01 * fase) + .35 * np.sin(5.02 * fase)) * (1 + .35 * np.sin(2 * np.pi * 95 * t)) * np.sin(np.pi * t / .22) ** .6
    return mistura((n(eq(motor, ("hp", 500, 1), ("lp", 5200, 1))), 0, 0), (x("ken", "metalclick", .16, ("hp", 1500, 1)), 0, -8), (x("rpg", "lock_01", .2, ("hp", 1500, 1)), 150, -12))


@receita("queixa", 6, -21.0)
def _(k):
    # O robô acusa o golpe: um soluço da voz eletrónica, com a carcaça a vibrar.
    d = [.20, .26, .17, .30, .22, .24][k]
    t = np.arange(int(d * SR)) / SR
    f0 = [210, 180, 250, 165, 230, 195][k] * (1 + [.5, -.35, .7, -.4, .3, -.5][k] * (t / d) ** 1.4)
    fase = np.cumsum(f0) / SR
    serra = 2 * (fase % 1) - 1
    boca = eq(serra, ("bell", [700, 560, 820, 520, 640, 760][k], 16, 2.4), ("bell", [1500, 1150, 1700, 1050, 1900, 1300][k], 13, 3.0), ("hp", 220, 1), ("lp", 4600, 2))
    anel = boca * (1 + .8 * np.sign(np.sin(2 * np.pi * [47, 38, 61, 33, 52, 44][k] * t)))
    env = np.interp(t, [0, .012, d * .5, d], [0, 1, .7, 0])
    return sala(mistura((n(aperta(anel * env, 2.2)), 0, 0), (x("zum", "buzz_0", d, ("hp", 900, 1)), 0, -13), (x("met", "clink1_0", .14, ("hp", 600, 1)), 0, -11)), .35, -20.0)


# ================================================================ explosões, trovões e tiros
@receita("explode", 3, -10.0)
def _(k):
    return cola(mistura(
        (x("exp", "chunky_explosion", 1.7, ("hp", 35, 1), ("lp", 9000, 1), tons=de([0, 2, -2], k)), 0, 0),
        (x("tir", de(["bang_01", "bang_06", "cannon_04"], k), .5, ("hp", 350, 1)), 0, -3),
        (x("mar", de(["cannon_hit_wall_no_splash", "cannon_hit_cannon_1", "cannon_hit_wall_1"], k), 1.1, ("hp", 80, 1)), 0, -5),
        (x("que", de(["rock_falling_03", "metal_falling_01", "rock_falling_09"], k), .8, ("hp", 700, 1)), 190, -17),
        (estrondo(110, 34, .7, 2.8, seed=k), 0, -1)), 2.4, 4.0, -15.0, 1.3, 4500.0, 4 + k)


@receita("explode_grande", 2, -8.5, True)
def _(k):
    seco = mistura(
        (x("exp", "chunky_explosion", 2.8, ("hp", 28, 1), tons=de([-3, -5], k)), 0, 0),
        (x("mar", de(["cannon_hit_1", "ship_destroyed_1"], k), 2.4, ("hp", 60, 1), ("lp", 7000, 1)), 10, -4),
        (x("tir", "bang_01", .6, ("hp", 300, 1), tons=-2), 0, -4), (x("lon", "muffled_distant_explosion", 2.6, ("lp", 300, 1)), 40, -7),
        (x("que", "metal_falling_01", 1.0, ("hp", 900, 1)), 420, -19), (x("que", "rock_breaking_02", .8, ("hp", 600, 1)), 240, -17),
        (estrondo(95, 27, 1.3, 2.8, seed=k), 0, 0))
    return cola(abre(seco, 13, .5, k), 2.4, 4.0, -12.0, 2.2, 4200.0, 11 + k, True)


def _trovao(k, tamanho):
    """O raio cai ali ao lado: estala, racha o ar, e só depois vem o rolar."""
    r = np.random.default_rng(100 + k)
    estalo = np.zeros(int(.34 * SR))
    for j in range(9):
        i = int(r.uniform(0, .16) ** 1.3 * SR)
        c = r.standard_normal(int(.012 * SR)) * np.exp(-np.arange(int(.012 * SR)) / (r.uniform(.0008, .003) * SR))
        estalo[i:i + len(c)] += c * r.uniform(.35, 1.0)
    estalo = n(eq(aperta(estalo / np.abs(estalo).max(), 3.0), ("hp", 420, 1), ("lp", 11000, 1)))
    rola = parte(tudo("tro", "rain-thunder"), 20.6 + 1.7 * k, 20.6 + 1.7 * k + 1.2 + tamanho * 1.6)
    rola = n(eq(fim(entra(rola, 60), 1.2 + tamanho * 1.6, 1.4), ("hp", 38, 1), ("lp", 2600, 1)))
    racha = x("ele", de(["killconfirmed", "hit", "groundhit"], k), .55, ("hp", 260, 1), ("lp", 10000, 1))
    return mistura((estalo, 0, 0), (racha, 4, -3), (_faisca(.5, 80 + k), 30, -9), (x("tir", de(["bang_06", "bang_01", "bang_09"], k), .45, ("hp", 180, 1)), 6, -5),
        (rola, 40, -7 + tamanho * 3), (estrondo(120, 32, .6 + tamanho * .5, 2.8, seed=k), 8, -2))


@receita("trovao", 4, -10.5)
def _(k):
    return cola(_trovao(k, .25), 2.2, 5.0, -15.0, 1.1, 5000.0, 20 + k)


@receita("trovao_grande", 3, -8.5, True)
def _(k):
    return cola(abre(_trovao(k, 1.0), 12, .5, k), 2.4, 5.0, -11.0, 2.6, 4600.0, 30 + k, True)


@receita("raio", 5, -21.0)
def _(k):
    return mistura((_faisca(.24, 90 + k), 0, 0), (x("ele", "groundhit", .16, ("hp", 1200, 1), tons=de([3, 5, 0, 7, 2], k)), 0, -5), (x("zum", "buzz_0", .2, ("hp", 700, 1)), 0, -10))


@receita("canhao", 3, -11.0)
def _(k):
    return cola(mistura(
        (x("tir", de(["cannon_01", "cannon_02", "cannon_04"], k), .7, ("hp", 60, 1)), 0, 0), (x("mar", "cannon_fire_1", .9, ("hp", 34, 1), ("lp", 5000, 1), tons=de([3, 0, 5], k)), 0, -2),
        (x("tir", "bang_03", .4, ("hp", 200, 1)), 0, -5), (x("cem", "door_close_01", .25, ("hp", 300, 1)), 0, -8), (estrondo(130, 40, .45, 2.6, seed=k), 0, -2)), 2.2, 4.0, -15.0, .9, 4200.0, 2 + k)


@receita("salva_navio", 2, -9.5, True)
def _(k):
    seco = mistura(*[(x("mar", "cannon_fire_1", 1.6, ("hp", 32, 1), ("lp", 5200, 1), tons=[0, -2, 2][j]), 170 * j + 60 * k * j, -2 * j) for j in range(3)],
        *[(x("tir", ["cannon_01", "cannon_04", "cannon_02"][j], .7, ("hp", 150, 1)), 170 * j + 60 * k * j, -3 - 2 * j) for j in range(3)], (estrondo(90, 30, .9, 2.6), 0, -2))
    return cola(abre(seco, 14, .55, k), 2.0, 3.0, -11.0, 2.4, 3600.0, 14, True)


@receita("metralha", 5, -15.0)
def _(k):
    return cola(mistura(
        (x("tir", de(["shot_01", "shot_02", "shot_03"], k), .2, ("hp", 110, 1), tons=de([0, 0, 0, 2, -2], k)), 0, 0), (x("tir", "bang_05", .16, ("hp", 700, 1)), 0, -5),
        (x("ken", "metallatch", .1, ("hp", 1200, 1)), 14, -12), (estrondo(190, 80, .08, 2.8, seed=k), 0, -7)), 2.0, 5.0, -22.0, .35)


@receita("capsula", 4, -33.0)
def _(k):
    return mistura((x("met", de(["clink2", "clink3"], k), .2, ("hp", 1800, 1), tons=de([7, 9, 5, 10], k)), 0, 0), (x("rpg", de(["item_coins_01", "item_coins_02"], k), .3, ("hp", 2500, 1), tons=3), 45, -5))


# ================================================================ o tiro de cada um
@receita("tiro_explosao", 3, -17.0)
def _(k):       # a célula de plasma do BIT
    t = np.arange(int(.32 * SR)) / SR
    fr = 260 + 900 * np.exp(-t / .05) * (1 + .1 * k)
    nota = np.sin(2 * np.pi * np.cumsum(fr) / SR + 1.8 * np.sin(2 * np.pi * np.cumsum(fr * 1.5) / SR)) * np.exp(-t / .09)
    return cola(mistura((n(aperta(nota, 2.0)), 0, -2), (x("sci", "shoot_01", .2, ("hp", 90, 1)), 0, -4), (x("ele", "groundhit", .2, ("hp", 800, 1)), 0, -7), (estrondo(180, 62, .2, 2.6, seed=k), 0, -4)), 1.6, 4.0, -19.0, .5, 7000.0)


@receita("tiro_morteiro", 4, -15.5)
def _(k):       # as balas do SALVO
    return RECEITAS["metralha"][0](k + 1)


@receita("tiro_orbes", 3, -19.0)
def _(k):       # as luas da ÓRBITA: um sino que passa
    return sala(mistura((x("cem", "gong_01", .7, ("hp", 200, 1), tons=de([9, 12, 7], k)), 0, 0), (x("bam", de(["swosh-37", "swosh-39", "swosh-26"], k), .4, ("hp", 200, 1)), 0, -4), (x("rpg", "spell_02", .4, ("hp", 500, 1)), 0, -8), (estrondo(150, 90, .16, 1.6, seed=k), 0, -9)), .9, -14.0, 7000.0)


@receita("tiro_abalo", 3, -14.0)
def _(k):       # o peso do BIGORNA: um canhão curto e uma chapa
    return cola(mistura((x("tir", de(["cannon_04", "cannon_01", "cannon_03"], k), .5, ("hp", 70, 1), tons=-2), 0, 0), (x("cem", de(["metal_08", "metal_09", "metal_12"], k), .4, ("hp", 120, 1)), 0, -4), (x("cem", "slam_04", .25), 0, -4), (estrondo(120, 42, .3, 2.6, seed=k), 0, -2)), 2.0, 4.0, -18.0, .7)


@receita("tiro_broca", 4, -17.0)
def _(k):       # os parafusos do ROSCA: pregador pneumático
    return cola(mistura((x("rpg", "metal_02", .2, ("hp", 500, 1), tons=de([0, 2, -2, 4], k)), 0, 0), (x("ce2", "air_03", .18, ("hp", 900, 1)), 8, -4), (x("cem", "tools_05", .16, ("hp", 500, 1)), 0, -4), (x("tir", "shot_02", .14, ("hp", 200, 1)), 0, -3), (estrondo(170, 80, .08, 2.4, seed=k), 0, -8)), 1.7, 4.0, -22.0)


@receita("tiro_dreno", 3, -20.0)
def _(k):       # as seringas da BATIDA: ar comprimido e vidro
    return sala(mistura((x("ce2", "air_03", .24, ("hp", 600, 1), tons=de([3, 5, 1], k)), 0, 0), (x("cem", de(["glass_01", "glass_03", "glass_05"], k), .2, ("hp", 1500, 1)), 4, -9), (x("swi", "swish-10", .15, tons=5), 0, -3), (estrondo(260, 130, .07, 2.0, seed=k), 0, -8)), .4, -20.0)


@receita("tiro_arpeu", 3, -13.5)
def _(k):       # a bola do GANCHO: um pequeno canhão de navio
    return RECEITAS["canhao"][0](k)


@receita("tiro_iman", 4, -16.0)
def _(k):       # a sucata do MAGNUS
    return cola(mistura((x("rpg", "metal_02", .3, ("hp", 200, 1), tons=de([-5, -3, -7, -2], k)), 0, -1), (x("cem", de(["pot_01", "pot_02", "tools_05", "tools_01"], k), .3, ("hp", 200, 1)), 0, -3), (x("ele", "groundhit", .2, ("hp", 600, 1), tons=-5), 0, -5), (x("bam", "swosh-15", .3), 0, -6), (estrondo(150, 60, .16, 2.6, seed=k), 0, -4)), 1.8, 4.0, -20.0, .5)


@receita("morteiro", 3, -14.0)
def _(k):       # sai do tubo: oco e cheio de ar
    tubo = n(eq(fim(f("tir", de(["cannon_05", "cannon_02", "bang_10"], k)), .5), ("bell", 190 + 20 * k, 9, 3.0), ("lp", 4200, 1)))
    return cola(mistura((tubo, 0, 0), (x("ce2", "air_03", .3, ("hp", 500, 1), tons=-6), 10, -7), (x("cem", "metal_10", .3, ("hp", 200, 1)), 0, -8), (estrondo(160, 58, .24, 2.6, seed=k), 0, -2)), 1.8, 4.0, -17.0, .7)


# ================================================================ os objetos das abilidades
@receita("arpeu", 2, -14.0)
def _(k):
    return cola(mistura((x("ken", "metallatch", .2, ("hp", 300, 1)), 0, -3), (x("tir", "shot_01", .3, ("hp", 90, 1)), 6, -1), (x("bam", "swosh-31", .5, tons=2), 8, -3), (x("rpg", "chain_03", .7, ("hp", 900, 1)), 40, -8), (estrondo(160, 60, .2, 2.4, seed=k), 6, -4)), 1.8, 4.0, -18.0, .6)


@receita("corda", 3, -19.0)
def _(k):       # a corda a esticar com peso
    return sala(mistura((x("arm", "quiver-leather-squeeze-" + de(["06", "04", "14"], k), .8, ("hp", 200, 1), tons=-4), 0, 0), (x("ken", de(["creak1", "creak2", "creak3"], k), .6, ("hp", 250, 1), tons=-5), 60, -5), (x("arm", "sheath-squeeze-05", .6, ("hp", 1200, 1)), 0, -12)), .4, -21.0)


@receita("corrente", 3, -15.0)
def _(k):
    camadas = [(x("rpg", de(["chain_01", "chain_02", "chain_03"], k + j), .6, ("hp", 500, 1), tons=[-3, -5, -4, -6][j]), 95 * j, -1.2 * j) for j in range(4)]
    return sala(mistura(*camadas, (x("cem", "metal_11", .2, ("hp", 400, 1)), 20, -6), (x("cem", "metal_06", .4, tons=-3), 90, -8)), .7, -17.0, 6500.0)


@receita("ancora", 2, -9.0)
def _(k):       # toneladas de ferro a cair
    return cola(mistura(
        (x("met", "bong1", 1.6, ("hp", 90, 1), tons=de([-9, -7], k)), 0, -2), (x("mar", "cannon_hit_cannon_1", 1.2, ("hp", 50, 1)), 0, -1), (x("cem", "gong_02", .9, tons=-7), 0, -7),
        (x("rpg", "chain_03", .8, ("hp", 600, 1), tons=-6), 110, -9), (x("cem", "slam_03", .4), 0, -2), (estrondo(95, 30, .9, 2.8, seed=k), 0, 0)), 2.3, 4.0, -13.0, 1.6, 4200.0, 9)


@receita("bigorna", 2, -8.8)
def _(k):       # o sino da forja e o chão a ceder
    return cola(mistura(
        (x("met", "bing1", 1.0, ("hp", 150, 1), tons=de([-10, -8], k)), 0, -3), (x("cem", "gong_01", 1.3, ("hp", 120, 1), tons=de([-5, -3], k)), 0, -5), (x("arm", "clash-41", 1.0, ("hp", 1500, 1), tons=-6), 0, -10),
        (x("exp", "chunky_explosion", 1.2, ("lp", 3000, 1)), 0, -3), (x("cem", "slam_02", .4), 0, 0), (x("que", "rock_breaking_02", .8, ("hp", 400, 1)), 60, -10), (estrondo(100, 29, 1.0, 2.8, seed=k), 0, 1)), 2.4, 5.0, -13.0, 1.5, 4600.0, 10)


@receita("tabuas", 4, -13.0)
def _(k):       # o convés a rebentar
    return cola(mistura(
        (x("mad", de(["impactwood14", "impactwood12", "impactwood07", "impactwood10"], k), .8, ("hp", 60, 1)), 0, 0), (x("mad", de(["crack05", "crack01", "crack09", "crack04"], k), .8, ("hp", 500, 1)), 0, -5),
        (x("que", de(["wood_falling_01", "wood_falling_02", "wood_breaking_03", "wood_breaking_04"], k), .6, ("hp", 400, 1)), 120, -11), (estrondo(120, 45, .3, 2.4, seed=k), 0, -5)), 1.9, 4.0, -18.0, .6)


@receita("pedras", 4, -13.0)
def _(k):       # a laje a levantar-se
    return cola(mistura(
        (x("rpg", de(["item_stone_01", "stones_04", "item_stone_01", "stones_02"], k), .5, ("hp", 120, 1), tons=de([-4, -8, -7, -6], k)), 0, 0), (x("que", de(["rock_breaking_01", "rock_breaking_02", "rock_breaking_03", "rock_falling_03"], k), .8, ("hp", 300, 1)), 10, -4),
        (x("cem", "slam_04", .3, ("lp", 3000, 1), tons=-2), 0, -1), (x("rpg", de(["stones_01", "stones_03"], k), .7, ("hp", 400, 1)), 130, -10), (estrondo(115, 40, .36, 2.6, seed=k), 0, -2)), 2.0, 4.0, -17.0, .7)


@receita("broca", 2, -17.0)
def _(k):
    t = np.arange(int(1.1 * SR)) / SR
    fr = np.interp(t, [0, .18, .8, 1.1], [70, 178 + 12 * k, 186 + 12 * k, 60])
    fase = 2 * np.pi * np.cumsum(fr) / SR
    motor = sum(np.sin(h * fase + h) / h ** .8 for h in (1, 2, 3, 5, 7, 9, 12))
    morde = x("arm", "thermos-scrape-02", 1.0, ("hp", 1500, 1), ("lp", 9000, 1))[:len(t)]
    g = np.interp(t, [0, .08, .85, 1.1], [0, 1, 1, 0])
    return sala(mistura((n(aperta(motor * g / 4, 2.6)), 0, 0), (morde, 120, -7), (x("rpg", "metal_02", .3, ("hp", 500, 1)), 110, -7)), .4, -21.0)


@receita("iman", 2, -17.0)
def _(k):
    t = np.arange(int(1.0 * SR)) / SR
    zumbe = np.sin(2 * np.pi * 50 * t) + .7 * np.sin(2 * np.pi * 100 * t) + .5 * np.sin(2 * np.pi * 150 * t) + .5 * np.sin(2 * np.pi * 300 * t)
    zumbe = aperta(zumbe * np.interp(t, [0, .1, .7, 1.0], [0, 1, .9, 0]) * (1 + .3 * np.sin(2 * np.pi * (6 + 9 * t) * t)) / 2.4, 3.0)
    return sala(mistura((n(eq(zumbe, ("hp", 60, 1), ("lp", 3800, 1))), 0, 0), (_faisca(.5, 120 + k), 0, -11), (x("cem", "metal_11", .2, tons=-4), 380, -3), (x("rpg", "metal_02", .3, tons=-4), 400, -4), (x("cem", "tools_05", .4, tons=-3), 430, -7)), .5, -19.0)


@receita("coracao", 2, -16.0)
def _(k):
    um = mistura((estrondo(92, 46, .22, 2.6, 4.0), 0, 0), (x("soc", "hit33", .2, ("lp", 420, 1)), 0, -6))
    dois = mistura((estrondo(78, 42, .24, 2.4, 4.0), 0, 0), (x("soc", "hit35", .22, ("lp", 380, 1)), 0, -6))
    return sala(mistura((um, 0, 0), (dois, 230 - 30 * k, -3)), .4, -20.0, 1800.0)


@receita("barril", 2, -17.0)
def _(k):
    return sala(mistura(*[(x("cem", ["wooden_01", "wooded_box_open", "wooden_02"][j % 3], .25, ("hp", 90, 1), tons=[-5, -4, -7, -3, -6][j] + k), [0, 150, 270, 420, 520][j], -1.5 * j) for j in range(5)], (n(eq(fim(tudo("fog", "fire-1"), .8), ("hp", 1500, 1))), 0, -13)), .4, -21.0)


@receita("placa", 5, -18.0)
def _(k):       # uma placa da couraça que se solta
    return cola(mistura((x("que", de(["metal_hit_03", "metal_hit_06", "hit_12", "hit_13", "metal_hit_02"], k), .25, ("hp", 200, 1)), 0, 0), (x("cem", de(["dishes_01", "dishes_03", "dishes_04", "dishes_02", "pot_02"], k), .3, ("hp", 500, 1), tons=-5), 0, -5), (x("que", de(["metal_falling_03", "metal_falling_04", "metal_falling_05"], k), .3, ("hp", 900, 1)), 170, -9)), 1.6, 4.0, -21.0)


@receita("poe_placa", 3, -19.0)
def _(k):       # e uma que encaixa
    return cola(mistura((x("cem", de(["key_open_01", "door_open", "tools_04"], k), .2, ("hp", 300, 1), tons=-6), 0, 0), (x("cem", de(["door_close_03", "door_close_04", "metal_03"], k), .25, ("hp", 90, 1)), 40, -1), (x("ce2", "air_03", .16, ("hp", 1200, 1)), 60, -9)), 1.5, 3.0, -22.0)


# ================================================================ as plantas do BROTO
@receita("raiz", 4, -14.5)
def _(k):       # rompe a terra a torcer-se
    return cola(mistura(
        (x("mad", de(["crack02", "crack06", "crack03", "crack08"], k), .75, ("hp", 200, 1), tons=de([-3, -4, -2, -1], k)), 0, 0), (x("rpg", de(["stones_01", "stones_02", "stones_03", "item_stone_01"], k), .5, ("hp", 150, 1), tons=-5), 0, -3),
        (x("fol", de(["rustle02", "rustle10", "rustle12", "rustle20"], k), .5, ("hp", 900, 1)), 40, -10), (n(eq(fim(tom(tudo("arv", "tree_creak")[int((.3 + k) * SR):], -5), .6), ("hp", 180, 1))), 20, -9), (estrondo(105, 44, .34, 2.4, seed=k), 0, -4)), 1.8, 3.0, -19.0, .5)


@receita("tronco", 3, -11.5)
def _(k):
    return cola(mistura(
        (x("mad", de(["impactwood15", "impactwood24", "impactwood02"], k), 1.1, ("hp", 45, 1), ("lp", 8000, 1)), 0, 0), (x("mad", de(["crack06", "crack02", "crack01"], k), .9, ("hp", 300, 1), tons=-4), 0, -5),
        (x("fol", de(["rustle01", "rustle06", "rustle08"], k), .9, ("hp", 800, 1)), 70, -13), (x("exp", "chunky_explosion", .7, ("lp", 1400, 1)), 0, -6), (estrondo(100, 36, .55, 2.6, seed=k), 0, -2)), 2.0, 4.0, -16.0, .9, 4000.0, 3 + k)


@receita("arvore", 2, -10.0, True)
def _(k):
    seco = mistura(
        (x("mad", de(["impactwood20", "impactwood05"], k), 1.9, ("hp", 38, 1), ("lp", 7000, 1)), 0, 0), (n(eq(fim(tom(tudo("arv", "tree_creak")[int(.8 * SR):], -9), 1.8), ("hp", 90, 1))), 0, -4), (x("mad", "crack03", 1.6, ("hp", 300, 1), tons=-6), 30, -5),
        (x("fol", "rustle07", 1.8, ("hp", 700, 1)), 200, -11), (x("fol", "rustle13", 1.4, ("hp", 700, 1)), 600, -13), (x("exp", "chunky_explosion", 1.2, ("lp", 1200, 1), tons=-3), 0, -5), (estrondo(85, 29, 1.1, 2.6, seed=k), 0, 0))
    return cola(abre(seco, 12, .5, k), 2.0, 3.0, -13.0, 1.6, 4000.0, 6, True)


@receita("folha", 4, -19.5)
def _(k):       # uma folha cortante a sair
    return mistura((x("bam", de(["swosh-14", "swosh-21", "swosh-24", "swosh-25"], k), .3, ("hp", 200, 1), tons=3), 0, 0), (x("fol", de(["rustle10", "rustle09", "rustle17", "rustle15"], k), .3, ("hp", 1500, 1)), 0, -5), (x("ken", "knifeslice", .2, ("hp", 2500, 1), tons=3), 0, -11))


@receita("folha_forte", 3, -14.5)
def _(k):
    return cola(mistura((x("bam", de(["swosh-41", "swosh-38", "swosh-31"], k), .5, ("hp", 140, 1)), 0, -2), (x("fol", de(["rustle02", "rustle20", "rustle12"], k), .6, ("hp", 1200, 1)), 0, -3), (x("toa", de(["-02", "-08", "-11"], k), .2, ("hp", 300, 1)), 0, -3), (x("ken", "knifeslice2", .3, ("hp", 1500, 1)), 0, -8), (estrondo(150, 60, .2, 2.2, seed=k), 0, -5)), 1.6, 3.0, -19.0, .5)


@receita("folhas", 3, -23.0)
def _(k):       # um redemoinho de folhas secas
    return mistura((n(eq(fim(tudo("fol", de(["rustle07", "rustle08", "rustle13"], k)), 1.5, 1.5), ("hp", 700, 1))), 0, 0), (n(eq(fim(tudo("fol", de(["rustle01", "rustle14", "rustle06"], k)), 1.3), ("hp", 700, 1), )), 180, -3), (n(varre(ruido(1.2, 5 + k), 350, 1500, 1.2) * np.hanning(int(1.2 * SR))), 0, -6))


@receita("chicote", 3, -15.5)
def _(k):       # o cipó: assobia e estala na ponta
    return sala(mistura((x("bam", de(["swosh-16", "swosh-26", "swosh-13"], k), .34, ("hp", 200, 1), tons=5), 0, -5), (x("toa", de(["-01", "-02", "-08"], k), .12, ("hp", 1100, 2), tons=5), 110, 0), (x("mad", de(["crack05", "crack07", "crack10"], k), .2, ("hp", 1200, 1), tons=4), 110, -5), (estrondo(300, 120, .06, 2.4, seed=k), 110, -8)), .7, -17.0, 7000.0)


@receita("madeira", 5, -15.5)
def _(k):       # pancada de madeira em blindagem
    return cola(mistura((g(de(["spear spear haft on haft", "axe spear haft on haft", "mace spear haft"], k), k, .4, ("hp", 90, 1), tons=de([-3, -4, -5, -6, -2], k)), 0, 0), (x("wom", de(["wood1", "wood3", "wood12", "wood9", "wood11"], k), .3, ("hp", 90, 1), tons=de([-3, -6, -7, -6, -8], k)), 0, -5), (x("cem", de(["wooden_01", "wooden_02", "wooden_01", "wooden_03", "wooden_02"], k), .25, ("hp", 90, 1), tons=de([-2, -4, 1, -5, -2], k)), 0, -2), (x("soc", de(["hit11", "hit12", "hit30", "hit32", "hit18"], k), .24, ("hp", 70, 1)), 0, -2), (x("fol", de(["rustle10", "rustle16", "rustle18"], k), .25, ("hp", 1500, 1)), 20, -16), (estrondo(160, 70, .12, 2.4, seed=k), 0, -7)), 1.8, 4.0, -22.0)


@receita("madeira_forte", 3, -10.5)
def _(k):
    return cola(mistura((x("mad", de(["impactwood08", "impactwood23", "impactwood25"], k), .8, ("hp", 50, 1)), 0, 0), (x("mad", de(["crack04", "crack08", "crack10"], k), .5, ("hp", 500, 1)), 0, -7), (g("axe spear haft on haft", k, .5, ("hp", 80, 1), tons=-7), 0, -2), (x("soc", de(["hit36", "hit24", "hit21"], k), .36, ("hp", 45, 1)), 0, -1), (x("fol", "rustle02", .5, ("hp", 1200, 1)), 60, -17), (estrondo(125, 40, .4, 2.6, seed=k), 0, -2)), 2.2, 5.0, -16.0, .8)


@receita("flor_abre", 2, -18.0)
def _(k):       # as pétalas a desdobrar e um brilho por cima
    brilho = mistura(*[(x("rpg", de(["item_gem_01", "item_gem_03"], j), .3, ("hp", 900, 1), tons=[0, 3, 7, 10, 12, 15][j]), 70 * j, -1.5 * j) for j in range(6)])
    return sala(mistura((brilho, 0, -4), (x("fol", de(["rustle20", "rustle02"], k), .8, ("hp", 800, 1)), 0, -2), (n(varre(ruido(.7, 3 + k), 300, 2400, 1.2) * np.linspace(0, 1, int(.7 * SR)) ** 1.5), 0, -5), (x("ken", "cloth1", .5), 0, -7)), 1.2, -12.0, 8000.0)


@receita("botao", 1, -19.0)
def _(k):
    return sala(mistura((n(eq(inverte(fim(f("fol", "rustle20"), .6)), ("hp", 600, 1))), 0, 0), (x("ken", "cloth3", .4), 260, -4), (x("mad", "crack07", .4, ("hp", 300, 1), tons=-3), 300, -9)), .4, -21.0)


@receita("surfa", 2, -21.0)
def _(k):
    return mistura((n(eq(fim(entra(tudo("fol", de(["rustle07", "rustle03"], k)), 60), 1.6, 3.0), ("hp", 500, 1))), 0, 0), (n(varre(ruido(1.4, 9 + k), 500, 1300, .9) * np.interp(np.arange(int(1.4 * SR)) / SR, [0, .15, 1.0, 1.4], [0, 1, .8, 0])), 0, -3), (n(eq(fim(tom(tudo("arv", "tree_creak")[int(1.2 * SR):], -4), 1.0), ("hp", 200, 1))), 60, -12))


@receita("tora", 2, -12.5)
def _(k):       # um toro oco que cai e rebola
    return cola(mistura((x("mad", de(["impactwood14", "impactwood15"], k), .8, ("hp", 50, 1)), 0, 0), *[(x("cem", "wooden_01", .25, ("hp", 80, 1), tons=-8 + j), 190 + 130 * j, -6 - 3 * j) for j in range(3)], (estrondo(110, 48, .3, 2.4, seed=k), 0, -4)), 1.8, 3.0, -18.0, .6)


# ================================================================ o ninja
@receita("kunai", 5, -20.0)
def _(k):       # três dedos de aço a girar
    t = np.arange(int(.22 * SR)) / SR
    giro = .55 + .45 * np.sin(2 * np.pi * (44 + 4 * k) * t)
    s = x("esp", "__sword." + de(["3", "4", "2", "6", "7"], k), .22, ("hp", 2200, 1), ("lp", 12000, 2))
    s = np.pad(s, (0, max(0, len(t) - len(s))))[:len(t)] * giro
    return mistura((n(s), 0, 0), (x("bam", de(["swosh-17", "swosh-14", "swosh-20", "swosh-19", "swosh-11"], k), .22, ("hp", 500, 1), tons=7), 0, -3), (x("ken", "drawknife1", .14, ("hp", 2500, 1)), 0, -14))


@receita("crava", 4, -16.0)
def _(k):       # espeta-se e fica a vibrar
    t = np.arange(int(.45 * SR)) / SR
    vibra = np.sin(2 * np.pi * (930 + 120 * k) * t) * (1 + np.sin(2 * np.pi * 27 * t)) * np.exp(-t / .1)
    return cola(mistura((g("dagger axe blade on haft", k, .2, ("hp", 200, 1)), 0, 0), (x("wom", de(["wood10", "wood13", "wood5", "wood6"], k), .14, ("hp", 200, 1)), 0, -5), (x("rpg", de(["metal_01", "metal_03"], k), .24, ("hp", 1200, 1), tons=de([0, 2, 4, 1], k)), 0, -3), (n(vibra), 4, -13), (estrondo(240, 110, .06, 2.4, seed=k), 0, -7)), 1.5, 5.0, -21.0, .4)


# ================================================================ os momentos grandes (largos: soam em volta de quem joga)
def _inspira(segundos, seed, de_=300.0, ate=5200.0):
    """O ar a ser puxado antes do golpe: sobe e corta."""
    a = varre(ruido(segundos, seed), de_, ate, .9) * np.linspace(0, 1, int(segundos * SR)) ** 2.6
    p = inverte(sala(np.pad(eq(ruido(.03, seed), ("hp", 1500, 1)), (0, 10)), segundos, 0.0, 7000.0, seed=seed))
    p = p[-int(segundos * SR):] if len(p) > int(segundos * SR) else np.pad(p, (int(segundos * SR) - len(p), 0))
    return mistura((n(a), 0, 0), (n(p), 0, -3))


@receita("ko", 2, -7.8, True)
def _(k):       # o golpe que acaba a luta
    seco = mistura(
        (x("exp", "chunky_explosion", 2.6, ("hp", 26, 1), tons=-4), 0, 0), (x("mar", "cannon_hit_cannon_1", 1.6, ("hp", 50, 1), tons=-3), 0, -3), (x("soc", "hit36", .5, ("hp", 40, 1), tons=-3), 0, 0), (x("cem", "slam_02", .5, tons=-3), 0, -2),
        (x("met", "bong1", 1.8, ("hp", 100, 1), tons=-12), 0, -9), (x("que", "glass_breaking_06", .9, ("hp", 1500, 1), tons=-2), 20, -14), (x("lon", "muffled_distant_explosion", 2.6, ("lp", 260, 1)), 60, -5), (estrondo(88, 24, 1.8, 3.0, 4.0, seed=k), 0, 2))
    return cola(abre(seco, 13, .5, k), 2.6, 5.0, -9.0, 3.2, 4000.0, 17 + k, True)


@receita("estoira", 2, -8.2, True)
def _(k):       # e a carcaça a rebentar
    seco = mistura(
        (x("exp", "chunky_explosion", 2.4, ("hp", 30, 1), tons=de([0, -2], k)), 0, 0), (x("que", "metal_falling_01", 1.1, ("hp", 500, 1)), 160, -8), (x("que", "metal_falling_02", .7, ("hp", 600, 1)), 330, -10), (x("cem", "dishes_01", .7, ("hp", 500, 1), tons=-6), 480, -13),
        (x("que", "glass_breaking_04", .8, ("hp", 900, 1)), 40, -11), (x("tir", "bang_06", .6, ("hp", 300, 1)), 0, -4), (_faisca(.9, 140 + k), 60, -14), (x("cem", "metal_05", .6, tons=-4), 620, -12), (estrondo(100, 28, 1.2, 2.8, seed=k), 0, 1))
    return cola(abre(seco, 14, .6, k), 2.4, 4.0, -11.0, 2.4, 4800.0, 21 + k, True)


@receita("inspira", 2, -17.0, True)
def _(k):
    return abre(_inspira(.42 + .1 * k, 31 + k), 12, .7, k)


@receita("cartao", 2, -11.0, True)
def _(k):       # a ultimate anuncia-se: o ar sobe, o tambor cai
    sobe = _inspira(.38, 41 + k)
    bate = mistura((x("tir", "cannon_02", .9, ("hp", 40, 1), tons=-4), 0, 0), (x("arm", "clash-39", 1.0, ("hp", 1400, 1), tons=-4), 0, -10), (x("cem", "gong_02", .9, tons=-9), 0, -4), (estrondo(92, 30, 1.1, 2.8, seed=k), 0, 1))
    return cola(abre(mistura((sobe, 0, -7), (bate, 380, 0)), 13, .55, k), 2.0, 3.0, -10.0, 2.0, 4800.0, 23, True)


@receita("vs", 2, -10.0, True)
def _(k):
    seco = mistura((x("cem", "slam_03", .5, tons=-4), 0, 0), (x("arm", "clash-36", 1.0, ("hp", 900, 1), tons=-3), 0, -6), (x("mar", "cannon_fire_1", 1.6, ("hp", 30, 1)), 0, -1), (x("tir", "bang_01", .5, ("hp", 250, 1)), 0, -4), (estrondo(96, 30, 1.0, 2.8, seed=k), 0, 0))
    return cola(abre(seco, 13, .5, k), 2.2, 4.0, -10.0, 2.0, 5000.0, 25, True)


@receita("solta", 2, -10.5)
def _(k):       # a energia que se larga
    sopro = n(varre(ruido(.7, 51 + k), 3200, 260, 1.0) * np.interp(np.arange(int(.7 * SR)) / SR, [0, .015, .2, .7], [0, 1, .6, 0]))
    return cola(mistura((sopro, 0, -3), (x("sci", "explosion_01", .9, ("hp", 40, 1)), 0, 0), (x("tir", "bang_07", .5, ("hp", 200, 1)), 0, -3), (x("ele", "deathboom", 1.0, ("hp", 35, 1), ("lp", 2500, 1)), 0, -4), (estrondo(150, 36, .7, 2.6, seed=k), 0, -1)), 2.0, 4.0, -13.0, 1.4)


@receita("carrega", 3, -19.0)
def _(k):       # sobe, sobe, e pede para rebentar
    d = 1.15
    t = np.arange(int(d * SR)) / SR
    fr = (70 + 12 * k) * 2 ** (t / d * 2.4)
    fase = 2 * np.pi * np.cumsum(fr) / SR
    nota = (np.sin(fase) + .6 * np.sin(2 * fase + .3) + .45 * np.sin(3.01 * fase) + .3 * np.sin(5 * fase)) * (1 + .4 * np.sin(2 * np.pi * np.cumsum(5 + 22 * t / d) / SR)) * (t / d) ** .7
    ar = varre(ruido(d, 61 + k), 260, 5200, 1.0) * (t / d) ** 1.8
    zumbido = n(eq(fim(tudo("ele", "recharge")[int(k * 1.3 * SR):], d, 6.0), ("hp", 700, 1))) * np.linspace(.2, 1, int(d * SR))[:int(d * SR)]
    return sala(fim(mistura((n(aperta(nota / 2.4, 2.0)), 0, 0), (n(ar), 0, -4), (zumbido, 0, -10)), d + .02, 14.0), .6, -18.0, 7000.0)


@receita("desperta", 2, -9.5, True)
def _(k):       # o despertar: o corpo todo acende
    seco = mistura((x("ele", "powerup", 1.3, ("hp", 60, 1)), 0, -3), (x("exp", "chunky_explosion", 1.8, ("hp", 35, 1)), 0, 0), (x("ele", "death_1", 1.5, ("hp", 500, 1)), 0, -9), (x("tir", "bang_01", .5, ("hp", 250, 1)), 0, -5), (estrondo(120, 30, 1.2, 2.8, seed=k), 0, 0))
    return cola(abre(seco, 13, .55, k), 2.2, 4.0, -11.0, 2.0, 5600.0, 27, True)


@receita("barreira", 2, -14.0)
def _(k):       # contra a borda do ringue
    return cola(mistura((x("ele", "shieldhit", .9, ("hp", 45, 1)), 0, 0), (_faisca(.5, 150 + k), 0, -7), (x("cem", "metal_12", .5, ("hp", 150, 1), tons=-3), 0, -7), (x("soc", "hit21", .3), 0, -3)), 1.8, 3.0, -16.0, .9)


@receita("troca", 2, -17.0)
def _(k):
    return sala(mistura((x("bam", de(["swosh-41", "swosh-38"], k), .5, tons=3), 0, 0), (x("sci", "teleport_01", .3, tons=5), 0, -5), (x("ce2", "air_03", .2, ("hp", 800, 1)), 60, -5), (x("soc", "hit10", .16, ("hp", 200, 1)), 120, -6)), .6, -18.0, 7000.0)


@receita("suporte", 2, -15.0)
def _(k):       # o colega que entra a correr
    return sala(mistura((x("bam", "swosh-31", .6, tons=1), 0, 0), (x("arm", "boots-leather-jump-02", .3), 130, -2), (x("arm", de(["clash-16", "clash-25"], k), .3, ("hp", 1500, 1)), 130, -8), (estrondo(150, 60, .2, 2.2, seed=k), 130, -5)), .6, -17.0)


@receita("lider", 1, -14.0, True)
def _(k):
    seco = mistura((x("tam", "hector", .7, ("hp", 35, 1)), 0, 0), (g("sabre norse sword blade on blade", 1, .8, ("hp", 900, 1)), 0, -8), (x("bam", "swosh-38", .6), 0, -5))
    return cola(abre(seco, 12, .5), 1.8, 3.0, -13.0, 1.4, 5000.0, 29, True)


@receita("abilidade", 2, -18.0)
def _(k):
    return sala(mistura((x("rpg", "item_gem_01", .3, ("hp", 400, 1), tons=de([0, 2], k)), 0, 0), (x("ele", "groundhit", .16, ("hp", 1500, 1)), 0, -9), (x("bam", "swosh-25", .3, tons=3), 0, -5)), .7, -16.0, 8000.0)


@receita("meteoro", 3, -10.0)
def _(k):       # a rocha que bate a arder
    fogo = n(eq(fim(tom(tudo("fog", "fire-1"), -5), 1.0), ("hp", 300, 1)))
    return cola(mistura((x("exp", "chunky_explosion", 1.5, ("hp", 30, 1), tons=de([-2, 0, -4], k)), 0, 0), (x("que", de(["rock_breaking_02", "rock_falling_03", "rock_falling_09"], k), .8, ("hp", 300, 1), tons=-4), 30, -6), (x("cem", "slam_02", .4, tons=-3), 0, -2), (fogo, 20, -13), (estrondo(105, 31, .9, 2.8, seed=k), 0, 0)), 2.3, 4.0, -13.0, 1.5, 4200.0, 5 + k)


@receita("meteoro_cai", 3, -17.0)
def _(k):       # e o assobio de quem vem do céu
    d = .42
    t = np.arange(int(d * SR)) / SR
    fogo = eq(tom(tudo("lar", "fire")[int((2 + 5 * k) * SR):int((3 + 5 * k) * SR)], -7), ("hp", 200, 1))[:len(t)]
    fr = np.interp(t, [0, d], [1500 - 150 * k, 420])
    apito = np.sin(2 * np.pi * np.cumsum(fr) / SR + 1.2 * np.sin(2 * np.pi * 31 * t))
    g_ = (t / d) ** 1.7
    return mistura((n(varre(ruido(d, 91 + k), 2600, 480, 1.1) * g_), 0, 0), (n(apito * g_), 0, -9), (n(fogo * g_), 0, -6))


@receita("missil", 3, -16.5)
def _(k):       # o foguete larga o tubo
    jato = n(varre(ruido(.8, 111 + k), 1500, 3600, .8) * np.interp(np.arange(int(.8 * SR)) / SR, [0, .02, .18, .8], [0, 1, .7, 0]))
    return cola(mistura((x("sci", "rocket_01", .8, ("hp", 90, 1), tons=de([5, 7, 3], k)), 0, 0), (jato, 0, -2), (x("tir", de(["fw_01", "fw_06", "fw_05"], k), .3, ("hp", 200, 1)), 0, -3), (x("ce2", "air_03", .2, ("hp", 900, 1)), 0, -6), (estrondo(170, 70, .16, 2.4, seed=k), 0, -5)), 1.7, 4.0, -19.0, .5)


@receita("feixe", 2, -11.0, True)
def _(k):       # o raio inteiro do canhão: um clarão de som com o ar a ferver
    d = .95
    t = np.arange(int(d * SR)) / SR
    env = np.interp(t, [0, .01, .55, d], [0, 1, .85, 0])
    fase = 2 * np.pi * np.cumsum(92 + 6 * k + 3 * np.sin(2 * np.pi * 11 * t)) / SR
    nota = sum(np.sin(h * fase + .4 * h * np.sin(2 * np.pi * 7.3 * t)) / h ** .7 for h in (1, 2, 3, 4, 6, 9))
    chia = eq(tudo("ele", "turbo")[int((.5 + 2 * k) * SR):][:len(t)], ("hp", 900, 1), ("lp", 9500, 1))
    seco = mistura((n(aperta(nota * env / 3.4, 3.2)), 0, 0), (n(chia * env), 0, -6), (n(varre(ruido(d, 121 + k), 5200, 900, .7) * env), 0, -6), (x("tir", "bang_01", .5, ("hp", 200, 1)), 0, -1), (x("ele", "groundhit", .26, ("hp", 500, 1)), 0, -4), (estrondo(150, 38, .8, 2.8, seed=k), 0, 0))
    return cola(abre(seco, 12, .6, k), 2.2, 4.0, -13.0, 1.4, 6500.0, 33, True)


@receita("colapso", 2, -8.6, True)
def _(k):       # o buraco fecha-se sobre si e devolve tudo
    suga = _inspira(.16, 131 + k, 4000.0, 300.0)
    seco = mistura((suga, 0, -10), (x("lon", "muffled_distant_explosion", 2.4, ("hp", 26, 1), ("lp", 900, 1)), 120, 0), (x("exp", "chunky_explosion", 2.0, ("hp", 28, 1), tons=-7), 120, 0), (x("met", "bong1", 1.8, ("hp", 90, 1), tons=-15), 120, -6), (x("ele", "deathboom", 1.8, ("hp", 30, 1), tons=-3), 90, -3), (_faisca(.9, 160 + k), 140, -17), (estrondo(80, 22, 1.7, 3.0, 4.0, seed=k), 120, 2))
    return cola(abre(seco, 15, .65, k), 2.4, 3.0, -9.0, 3.0, 3400.0, 35, True)


@receita("transforma", 3, -16.0)
def _(k):       # peças a abrir, a rodar e a encaixar
    ordem = [("cem", "tools_01"), ("ken", "metallatch"), ("cem", "key_open_01"), ("cem", "tools_03"), ("ce2", "metal_05"), ("cem", "door_close_04")]
    camadas = [(x(a, b, .22, ("hp", 200, 1), tons=float([-3, -6, -4, -5, -2, -4][j] + k)), [0, 95, 190, 300, 410, 540][j] * (1 - .08 * k), [-3, -2, -4, -3, -1, 0][j]) for j, (a, b) in enumerate(ordem)]
    motor = tom(RECEITAS["servo"][0](k), -6)
    return sala(mistura(*camadas, (n(motor), 40, -8), (n(tom(RECEITAS["servo"][0](k + 1), -9)), 280, -8), (x("ce2", "air_03", .24, ("hp", 800, 1)), 540, -8), (estrondo(140, 60, .16, 2.4, seed=k), 540, -5)), .5, -19.0)


@receita("chama", 3, -14.0)
def _(k):       # o sol acende: a labareda enche o ar
    d = .9
    t = np.arange(int(d * SR)) / SR
    env = np.interp(t, [0, .03, .22, d], [0, 1, .7, 0])
    sopro = varre(ruido(d, 141 + k), 420, 1700, .7) * env * (1 + .35 * np.sin(2 * np.pi * (13 + 4 * k) * t) * np.sin(2 * np.pi * 5.3 * t))
    lume = eq(tudo("lar", "fire")[int((8 + 4 * k) * SR):][:len(t)], ("hp", 700, 1)) * env
    return cola(mistura((n(sopro), 0, 0), (x("rpg", de(["spell_fire_06", "spell_fire_05", "spell_fire_07"], k), .8, ("hp", 120, 1), tons=-4), 0, -2), (n(lume), 0, -7), (x("tir", "bang_10", .4, ("hp", 90, 1), ("lp", 2500, 1)), 0, -4), (estrondo(130, 48, .4, 2.4, seed=k), 0, -4)), 1.9, 2.0, -17.0, .8, 5200.0)


@receita("sol", 1, -12.0, True)
def _(k):       # o aro de ouro abre-se lá em cima
    d = 1.5
    t = np.arange(int(d * SR)) / SR
    coro = sum(np.sin(2 * np.pi * fr * t * (1 + .0016 * np.sin(2 * np.pi * 5 * t + j)) + j) for j, fr in enumerate([196, 294, 392, 494, 588, 784, 988])) / 7
    env = np.interp(t, [0, .35, .9, d], [0, 1, .8, 0])
    seco = mistura((n(aperta(coro * env, 1.8)), 0, -3), (RECEITAS["chama"][0](0), 0, 0), (x("cem", "gong_01", 1.2, ("hp", 180, 1), tons=5), 0, -6), (x("cem", "bell_03", .9, ("hp", 1500, 1), tons=-2), 60, -14), (estrondo(110, 40, .9, 2.4), 0, -3))
    return sala(abre(seco, 13, .7), 2.0, -10.0, 6500.0, seed=37, largo=True)


@receita("abalo", 2, -9.0)
def _(k):       # dois punhos de toneladas no chão
    return cola(mistura((x("cem", "slam_03", .5, ("hp", 36, 1), tons=-4), 0, 0), (x("exp", "chunky_explosion", 1.5, ("hp", 28, 1), ("lp", 5000, 1), tons=de([-3, -5], k)), 0, 0), (x("rpg", "item_stone_01", .5, ("hp", 90, 1), tons=-9), 0, -3), (x("que", "rock_breaking_02", .8, ("hp", 300, 1), tons=-4), 40, -7), (g("mace norse sword blade", k, .6, ("hp", 200, 1), tons=-10), 0, -7), (x("rpg", "stones_03", .8, ("hp", 300, 1), tons=-3), 260, -12), (estrondo(96, 27, 1.1, 3.0, seed=k), 0, 2)), 2.4, 4.0, -14.0, 1.3, 3800.0, 12)


@receita("taiko", 3, -11.0)
def _(k):       # um tambor da altura de uma pessoa: a baqueta grossa, a pele que desce e a caixa toda a tremer
    toque = tudo("tam", "hector", 2).mean(1)[int(de([11.775, 13.045, 5.665], k) * SR):][:int(.34 * SR)]
    return cola(mistura((n(eq(fim(toque, .34), ("hp", 48, 1), ("lp", 6500, 1))), 0, 0), (x("bat", de(["kick5", "kick6", "kick2"], k), .8, ("hp", 40, 1), ("lp", 2600, 1), tons=-2), 0, -2),
        (x("mad", "impactwood15", .30, ("hp", 170, 1), ("lp", 4200, 1), tons=-4), 0, -10), (estrondo(132, 62, .95, 1.5, seed=k), 0, -1), (estrondo(196, 124, .55, 1.2, seed=k + 4), 4, -10)), 2.2, 3.5, -15.0, 1.1, 3600.0, 21 + k)


@receita("aspira", 2, -14.0, True)
def _(k):       # o buraco negro puxa tudo
    d = 1.8
    t = np.arange(int(d * SR)) / SR
    grave = np.sin(2 * np.pi * np.cumsum(38 + 26 * np.sin(np.pi * t / d) + 7 * np.sin(2 * np.pi * 3.1 * t)) / SR)
    vento = varre(ruido(d, 101 + k), 1800, 240, .8)
    g = np.interp(t, [0, .5, 1.5, d], [0, .8, 1, 0])
    return sala(abre(mistura((n(aperta(grave * g, 2.6)), 0, 0), (n(vento * g), 0, -3), (n(eq(inverte(fim(tudo("lon", "muffled_distant_explosion"), d)), ("lp", 700, 1))), 0, -6)), 14, .7, k), 1.4, -12.0, 3000.0, seed=3, largo=True)


# ================================================================ o mar do GANCHO transformado
def _vaga(k, segundos, tons=-3.0):
    """Uma onda a rebentar, das gravadas na praia."""
    z = ataque(tudo("pra", de(["wave_01_cc0-18363__jasinski__alkaibeach", "wave_02_cc0-18363__jasinski__alkaibeach", "wave_03_cc0-18363__jasinski__alkaibeach", "wave_04_cc0-18363__jasinski__alkaibeach"], k)), .30, 60.0)
    return n(eq(fim(tom(z, tons), segundos, 1.3), ("hp", 60, 1), ("lp", 7500, 1)))


@receita("agua_corte", 3, -14.0)
def _(k):       # um corte de água: a lâmina assobia e a água vem agarrada a ela
    d = .42
    t = np.arange(int(d * SR)) / SR
    sopro = varre(ruido(d, 160 + k), 700, 4200, .8) * np.interp(t, [0, .05, .14, d], [0, 1, .5, 0])
    return cola(mistura((x("agu", de(["splash_08", "splash_06", "splash_14"], k), .55, ("hp", 240, 1), tons=de([-2, -4, -1], k)), 10, 0), (n(sopro), 0, -4), (x("agu", de(["splash_10", "splash_09", "slime_15"], k), .3, ("hp", 90, 1), tons=-2), 6, -5), (estrondo(190, 90, .14, 1.8, seed=k), 0, -10)), 1.7, 3.0, -19.0, .5, 6000.0, 30 + k)


@receita("agua_bate", 4, -11.5)
def _(k):       # a água a bater em chapa: pesada, com a pancada por baixo
    return cola(mistura((x("agu", de(["splash_04", "splash_10", "splash_11", "splash_02"], k), .8, ("hp", 70, 1), tons=de([-3, -4, -5, -4], k)), 0, 0), (x("agu", de(["splash_07", "splash_05", "splash_01", "splash_12"], k), .7, ("hp", 500, 1), tons=-2), 14, -6), (x("soc", de(["hit24", "hit36", "hit21", "hit25"], k), .3, ("hp", 50, 1), ("lp", 4000, 1)), 0, -3), (x("que", de(["metal_hit_02", "metal_hit_04", "metal_hit_06", "metal_hit_05"], k), .25, ("hp", 220, 1), tons=-3), 1, -13), (estrondo(140, 46, .30, 2.4, seed=k), 0, -4)), 2.0, 4.0, -17.0, .7, 5200.0, 33 + k)


@receita("onda_mar", 3, -10.0, True)
def _(k):       # uma onda da altura de um navio a rebentar
    cai = mistura((_vaga(k, 2.2, -5.0), 0, 0), (x("agu", "splash_07", 1.2, ("hp", 200, 1), tons=-6), 40, -3), (x("agu", "splash_04", 1.1, ("hp", 60, 1), tons=-8), 0, -1), (x("agu", "splash_01", 1.3, ("hp", 900, 1), tons=-3), 120, -9), (estrondo(92, 30, .9, 2.8, seed=k), 0, -1))
    return sala(abre(aperta(cai / np.abs(cai).max(), 1.9), 16, .7, k), 1.5, -12.0, 4600.0, seed=36 + k, largo=True)


@receita("jato", 2, -14.0)
def _(k):       # a água sai com força de um cano de latão
    d = .75
    t = np.arange(int(d * SR)) / SR
    env = np.interp(t, [0, .03, .30, d], [0, 1, .7, 0])
    corre = tudo("agu", "loop_water_01")[int(.4 * SR):][:len(t)]
    return cola(mistura((n(varre(ruido(d, 170 + k), 1500, 5200, .6) * env), 0, 0), (n(eq(corre, ("hp", 500, 1)) * env), 0, -4), (x("agu", "splash_12", .5, ("hp", 300, 1)), 0, -4), (x("agu", "bubble_01", .4, ("hp", 80, 1), tons=-5), 30, -10), (estrondo(170, 70, .2, 2.0, seed=k), 0, -7)), 1.8, 3.0, -18.0, .6, 6000.0, 40 + k)


def _gota(de_, ate, segundos, seed=0):
    """Uma bolha a cantar: um tom que sobe de repente, como as de sabão."""
    t = np.arange(int(segundos * SR)) / SR
    fr = de_ * (ate / de_) ** (t / segundos) ** .6
    return n(np.sin(2 * np.pi * np.cumsum(fr) / SR + seed) * np.exp(-t / segundos * 4.5) * np.minimum(t / .003, 1))


@receita("bolha", 4, -15.0)
def _(k):       # uma pancada numa bolha: ela cede, canta e volta
    return cola(mistura((x("agu", de(["bubble_01", "bubble_02", "bubble_03", "bubble_01"], k), .5, ("hp", 90, 1), tons=de([0, 3, -4, -3], k)), 0, 0), (_gota(210 + 40 * k, 620 + 70 * k, .20, k), 0, -4), (_gota(420 + 60 * k, 980, .14, k), 70, -11), (x("pop", "pop", .2, ("hp", 200, 1), tons=-5), 0, -9), (estrondo(160, 80, .16, 1.6, seed=k), 0, -8)), 1.5, 2.5, -16.0, .7, 6000.0, 44 + k)


@receita("bolha_abre", 1, -15.0, True)
def _(k):       # a bolha a encher à volta dele
    d = .6
    t = np.arange(int(d * SR)) / SR
    sobe = np.sin(2 * np.pi * np.cumsum(150 * (3.4 ** (t / d))) / SR) * np.interp(t, [0, .3, .5, d], [0, 1, .7, 0])
    ferve = tudo("agu", "loop_bubbles_1")[int(.6 * SR):][:len(t)] * np.interp(t, [0, .1, .5, d], [0, 1, .8, 0])
    return sala(abre(mistura((n(sobe), 0, -3), (n(eq(ferve, ("hp", 200, 1))), 0, 0), (_gota(500, 1300, .16), 480, -7), (n(varre(ruido(d, 180), 500, 3800, .8) * np.interp(t, [0, .4, d], [0, 1, 0])), 0, -8)), 12, .6), .9, -13.0, 6000.0, seed=48, largo=True)


@receita("sino_navio", 1, -13.0, True, .2)
def _(k):       # o sino de bordo
    d = 2.4
    t = np.arange(int(d * SR)) / SR
    y = sum(a * np.sin(2 * np.pi * 587 * r * t + j) * np.exp(-t * q) for j, (r, a, q) in enumerate(((.5, .5, 1.2), (1, 1, 1.6), (1.19, .6, 2.0), (1.5, .35, 2.4), (2.0, .7, 2.6), (2.53, .35, 3.6), (3.01, .4, 4.2), (4.17, .25, 6.0), (5.43, .18, 9.0))))
    bate = x("cem", "bell_03", .6, ("hp", 900, 1))
    return sala(abre(mistura((n(y * np.minimum(t / .002, 1)), 0, 0), (bate, 0, -8), (g("mace norse sword blade", 1, .12, ("hp", 900, 1)), 0, -12)), 11, .5), 1.8, -12.0, 6000.0, seed=49, largo=True)


@receita("baleia", 2, -12.0, True, .3)
def _(k):       # o canto dela: dois arcos de voz grave, a vibrar, com o peito a ressoar e o mar à volta
    d = 2.6
    t = np.arange(int(d * SR)) / SR
    fr = np.interp(t, *([[0, .5, 1.1, 1.5, 2.1, d], [92, 168, 132, 210, 150, 84]] if k == 0 else [[0, .35, .9, 1.6, d], [150, 240, 118, 96, 70]]))
    fr = fr * (1 + .018 * np.sin(2 * np.pi * 5.1 * t) + .010 * np.sin(2 * np.pi * 11.3 * t))
    fase = 2 * np.pi * np.cumsum(fr) / SR
    voz = sum(np.sin(fase * j + j) / j ** 1.15 for j in range(1, 13))
    env = np.interp(t, [0, .25, .9, 1.25, 1.7, d], [0, 1, .55, 1, .8, 0])
    voz = eq(aperta(voz * env / 3, 1.8), ("bell", 330, 9, 1.4), ("bell", 740, 7, 2.0), ("lp", 2600, 1), ("hp", 60, 1))
    ar = varre(ruido(d, 190 + k), 300, 900, .9) * env
    return sala(abre(mistura((n(voz), 0, 0), (n(ar), 0, -14), (_vaga(k, 2.4, -7.0), 0, -13)), 17, .7), 2.6, -7.0, 3200.0, seed=50 + k, largo=True)


@receita("perna_pau", 2, -13.0)
def _(k):       # a perna de pau no convés: seca, com o oco por baixo
    return cola(mistura((x("mad", "impactwood15", .22, ("hp", 120, 1), ("lp", 6000, 1), tons=de([-3, -5], k)), 0, 0), (x("ce2", "wood_01", .3, ("hp", 90, 1), tons=-6), 0, -3), (x("bat", de(["kick5", "kick6"], k), .4, ("hp", 45, 1), ("lp", 1800, 1)), 0, -4), (x("agu", "splash_09", .3, ("hp", 300, 1)), 12, -8), (estrondo(150, 58, .28, 2.0, seed=k), 0, -4)), 1.9, 4.0, -17.0, .7, 4200.0, 52 + k)


@receita("mar_abre", 1, -9.5, True, .3)
def _(k):       # o mar a recuar e a levantar-se todo de uma vez à volta do campo
    d = 1.1
    t = np.arange(int(d * SR)) / SR
    puxa = n(inverte(_vaga(2, d, -4.0))[:len(t)] * np.interp(t, [0, d], [.1, 1]))
    sobe = n(varre(ruido(d, 200), 200, 2600, .8) * np.interp(t, [0, .9, d], [0, 1, .2]))
    cai = mistura((_vaga(0, 2.8, -7.0), 0, 0), (_vaga(3, 2.6, -4.0), 260, -4), (x("agu", "splash_07", 1.2, ("hp", 200, 1), tons=-7), 0, -2), (x("exp", "chunky_explosion", 1.4, ("hp", 30, 1), ("lp", 2600, 1), tons=-6), 0, -4), (estrondo(84, 26, 1.6, 2.8), 0, 0))
    return sala(abre(mistura((puxa, 0, -4), (sobe, 0, -7), (cai, d * 1000 - 20, 0)), 18, .7), 2.0, -10.0, 4200.0, seed=54, largo=True)


# ================================================================ a imagem que se parte (a ultimate do FAÍSCA)
@receita("vidro_racha", 2, -13.0, True, .2)
def _(k):       # os cortes todos num só: o vidro estala de uma vez e fica a zunir, parado
    zune = n(eq(fim(tom(f("esp", de(["__sword.4", "__sword.7"], k)), 7), 1.6), ("hp", 3200, 1)))
    return sala(mistura(
        (x("que", de(["glass_breaking_01", "glass_breaking_03"], k), .7, ("hp", 500, 1)), 0, 0), (x("que", de(["glass_breaking_05", "glass_breaking_02"], k), .9, ("hp", 1600, 1), tons=4), 34, -5),
        (x("cem", de(["glass_02", "glass_04"], k), .5, ("hp", 2200, 1), tons=-3), 90, -9), (x("tir", "bang_01", .4, ("hp", 300, 1)), 0, -7), (zune, 40, -15), (estrondo(130, 34, .8, 2.6, seed=k), 0, -2)),
        1.6, -13.0, 7000.0, 9.0, 5 + k, True)


@receita("vidro_cai", 2, -14.0, True, .2)
def _(k):       # e os pedaços caem: um estilhaço grande e a chuva dos pequenos
    return sala(mistura(
        (x("que", de(["glass_breaking_06", "glass_breaking_04"], k), 1.0, ("hp", 300, 1), tons=-3), 0, 0), (x("que", de(["glass_falling_02", "glass_falling_03"], k), 1.3, ("hp", 1100, 1)), 110, -4),
        (x("que", de(["glass_falling_03", "glass_falling_02"], k), 1.2, ("hp", 2000, 1), tons=5), 330, -9), (x("cem", de(["glass_05", "glass_01"], k), .5, ("hp", 2600, 1), tons=3), 560, -12),
        (x("cem", de(["glass_03", "glass_02"], k), .5, ("hp", 2600, 1), tons=6), 720, -15), (estrondo(96, 30, .7, 2.4, seed=k), 0, -5)), 1.2, -14.0, 8000.0, 9.0, 8 + k, True)


# ================================================================ o público, o mar e a tripulação
def _gente(segundos, seed, tons=(-3, -1, 0, 2, 4)):
    """Muita gente: a mesma multidão várias vezes, cada uma noutro tom, noutro sítio e noutro lado."""
    base = tudo("pub", "crowd_shouting_0")
    r = np.random.default_rng(seed)
    y = np.zeros((int(segundos * SR), 2))
    for s in tons:
        z = tom(base, s)
        i = r.integers(0, max(1, len(z) - int(segundos * SR) - 1))
        z = z[i:i + int(segundos * SR)]
        lado = r.uniform(.2, .8)
        y[:len(z), 0] += z * np.cos(lado * np.pi / 2)
        y[:len(z), 1] += z * np.sin(lado * np.pi / 2)
    return y / len(tons) ** .5


@receita("aclama", 3, -17.0, True, 0.4)
def _(k):       # a bancada levanta-se
    d = 2.8
    g = _gente(d, 200 + k, (-2, 0, 2, 3, 5))
    p = tudo("pal", "immersive", 2)[int((4 + 6 * k) * SR):][:int(d * SR)]
    m = mistura((g / np.abs(g).max(), 0, 0), (p / np.abs(p).max(), 200, -7))
    m = contorno(m[:int(d * SR)], [(0, .05), (.28, 1), (1.1, .85), (d, 0)])
    return sala(eq(m, ("hp", 230, 1), ("bell", 1500, 3, .8), ("lp", 7500, 1)), 1.2, -12.0, 4500.0, seed=9, largo=True)


@receita("ohh", 3, -18.0, True, 0.3)
def _(k):       # o espanto: a mesma gente, a boca fechada em "o" e o tom a descer
    d = 1.5
    g = _gente(d * 1.1, 230 + k, (-5, -4, -2, -1, 1))
    o = eq(g, ("bell", 430, 13, 1.6), ("bell", 820, 9, 2.0), ("hp", 200, 1), ("lp", 1900, 2))
    o = contorno(o[:int(d * SR)], [(0, 0), (.12, 1), (.5, .8), (d, 0)])
    return sala(o, 1.2, -11.0, 3200.0, seed=8, largo=True)


@receita("vitoria", 1, -14.0, True, 0.4)
def _(k):       # a casa vem abaixo
    d = 5.5
    g = _gente(d, 260, (-2, 0, 1, 3, 5, 6))
    p = tudo("pal", "immersive", 2)[int(9 * SR):][:int(d * SR)]
    m = mistura((g / np.abs(g).max(), 0, 0), (p / np.abs(p).max(), 150, -4))
    m = contorno(m[:int(d * SR)], [(0, .1), (.35, 1), (3.2, .85), (d, 0)])
    bate = abre(mistura((x("tam", "hector", 1.2, ("hp", 35, 1)), 0, 0), (x("arm", "clash-41", 1.2, ("hp", 1500, 1)), 0, -12)), 12, .5)
    return sala(mistura((n(eq(m, ("hp", 230, 1), ("lp", 8000, 1))), 0, 0), (bate, 0, -3)), 1.4, -13.0, 4500.0, seed=12, largo=True)


@receita("derrota", 1, -15.0, True, 0.4)
def _(k):
    d = 2.6
    o = eq(_gente(d, 270, (-7, -6, -5, -3)), ("bell", 380, 12, 1.6), ("bell", 760, 7, 2.0), ("hp", 180, 1), ("lp", 1500, 2))
    o = contorno(o, [(0, 0), (.25, 1), (1.0, .7), (d, 0)])
    return sala(mistura((n(o), 0, 0), (abre(estrondo(70, 30, 1.4, 2.4, 3.0), 12, .4), 0, -4)), 1.6, -11.0, 3000.0, seed=13, largo=True)


@receita("tripulacao", 4, -18.0, True, 0.3)
def _(k):       # a marujada a gritar: vozes baixas, cada uma no seu tom
    z = parte(tudo("gri", "nosieslol"), *[(.28, .95), (1.05, 1.6), (3.1, 3.75), (5.0, 5.75)][k])
    r = np.random.default_rng(300 + k)
    y = np.zeros((int(1.5 * SR), 2))
    for j in range(9):
        v = eq(tom(z, -float(r.uniform(5, 11))), ("hp", 130, 1), ("lp", r.uniform(2200, 4200), 1))
        i = int(r.uniform(0, .16) * SR)
        v = v[:len(y) - i] * r.uniform(.5, 1.0)
        lado = r.uniform(.1, .9)
        y[i:i + len(v), 0] += v * np.cos(lado * np.pi / 2)
        y[i:i + len(v), 1] += v * np.sin(lado * np.pi / 2)
    return sala(fim(y, 1.5, 4.0), .7, -16.0, 3500.0, seed=k, largo=True)


@receita("range", 4, -24.0)
def _(k):       # o casco e os mastros a ranger
    a = tudo("arv", "tree_creak")
    return sala(n(eq(fim(entra(tom(a[int([0.0, .9, 2.0, 3.2][k] * SR):], [-9, -11, -8, -12][k]), 60), 1.7, 2.0), ("hp", 90, 1), ("lp", 3000, 1))), .6, -18.0, 2600.0)


@receita("gaivota", 4, -26.0)
def _(k):
    return sala(n(eq(fim(tudo("gai", ["ambient_3", "ambient_4", "ambient_5", "big_ambient"][k]), 1.4, 3.0), ("hp", 600, 1), ("lp", 7000, 1))), 1.6, -9.0, 4200.0)


# ================================================================ o locutor
VOZES = {"voz_escolhe": "choose_your_character", "voz_ronda_1": "round_1", "voz_ronda_2": "round_2", "voz_ultima": "final_round", "voz_luta": "__fight", "voz_combo": "__combo", "voz_troca": "combo_breaker",
    "voz_tempo": "__time", "voz_perfeita": "flawless_victory", "voz_vence": "you_win", "voz_perde": "you_lose"}


def _voz(nome):
    def fn(k):
        v = ataque(tudo("voz", nome), .08, 8.0)
        v = eq(v, ("hp", 85, 2), ("bell", 210, 2.5, 1.0), ("bell", 3000, 3.0, .8), ("hs", 8500, 2.0))
        v = comprime(v / np.abs(v).max(), -20, 3.5, 3.0, 90.0)
        grave = tom(v, -5)
        t = np.arange(len(v)) / SR
        metal = eq(v * np.sin(2 * np.pi * 62 * t), ("hp", 300, 1), ("lp", 5200, 1))
        junto = mistura((n(aperta(n(v) * 2.0, 1.5)), 0, 0), (n(grave), 0, -11), (n(metal), 0, -15))
        largo = abre(junto, 14, .3)
        eco = eq(largo, ("hp", 350, 1), ("lp", 2600, 1))
        return sala(mistura((largo, 0, 0), (eco, 190, -13), (eco, 390, -19)), 1.7, -15.0, 3800.0, seed=15, largo=True)
    return fn


for _nome, _de in VOZES.items():
    RECEITAS[_nome] = (_voz(_de), 1, -12.5, True, 0.2)


# ================================================================ os ambientes (ciclos sem emenda, em .ogg)
def _ar_estadio():
    d = 24.0
    longe = eq(_gente(d + 1.5, 400, (-6, -4, -2, 0, 2)), ("hp", 160, 1), ("lp", 2400, 1))
    perto = eq(_gente(d + 1.5, 401, (-1, 1, 3)), ("hp", 300, 1), ("lp", 5200, 1))
    r = np.random.default_rng(402)
    k = np.arange(len(longe)) / SR
    onda = 1 + .22 * np.sin(2 * np.pi * k / d * 3 + 1.0) + .14 * np.sin(2 * np.pi * k / d * 7)
    y = mistura((n(longe), 0, 0), (n(perto) * onda[:, None], 0, -9))
    for _ in range(7):     # palmas e assobios soltos
        i = r.uniform(0, d - 3)
        p = tudo("pal", "immersive", 2)[int(r.uniform(2, 24) * SR):][:int(2.6 * SR)]
        y = mistura((y, 0, 0), (n(p) * np.hanning(len(p))[:, None], i * 1000, -17))[:int((d + 1.5) * SR)]
    return volta(sala(y, 1.6, -9.0, 3000.0, seed=16, largo=True)[int(.5 * SR):int((d + 1.5) * SR)], 1.4)


def _ar_navio():
    d = 26.0
    r = np.random.default_rng(500)
    y = np.zeros((int((d + 3) * SR), 2))
    mar = [ler(p) for q in ("ond", "pra") for p in sorted(str(FONTES / PACOTES[q] / a) for a in os.listdir(FONTES / PACOTES[q]))]
    for j in range(34):    # as vagas no casco, umas atrás das outras
        z = tom(mar[r.integers(0, len(mar))], float(r.uniform(-7, -1)))
        z = n(eq(z, ("hp", 90, 1), ("lp", 5200, 1))) * np.hanning(len(z)) ** .5
        i = int(r.uniform(0, d + 3 - len(z) / SR) * SR)
        lado = r.uniform(.1, .9)
        v = db(r.uniform(-10, -2))
        y[i:i + len(z), 0] += z * np.cos(lado * np.pi / 2) * v
        y[i:i + len(z), 1] += z * np.sin(lado * np.pi / 2) * v
    fundo = np.stack([eq(ruido(d + 3, 501 + c), ("hp", 120, 1), ("lp", 700, 1)) for c in (0, 1)], 1)
    k = np.arange(len(fundo)) / SR
    fundo *= (1 + .5 * np.sin(2 * np.pi * k / 6.5) + .25 * np.sin(2 * np.pi * k / 4.1 + 2))[:, None]
    vento = tudo("ven", "loop", 2)
    vento = np.concatenate([vento] * 6)[:len(y)]
    y = mistura((n(y), 0, 0), (n(fundo), 0, -4), (n(eq(vento, ("lp", 2200, 1))), 0, -13))
    a = tudo("arv", "tree_creak")
    for j in range(6):     # a madeira, de vez em quando
        z = eq(fim(entra(tom(a[int(r.uniform(0, 3.5) * SR):], float(r.uniform(-12, -8))), 80), 1.6), ("hp", 90, 1), ("lp", 2400, 1))
        y = mistura((y, 0, 0), (n(z), (1.5 + 4.2 * j) * 1000, -15))[:int((d + 3) * SR)]
    return volta(y[int(1.0 * SR):int((d + 2.5) * SR)], 1.5)


# ================================================================ as músicas (já vêm sem emenda)
def _musica(pacote, nome, corte=None, junta=None):
    """`corte`: (de, até) em segundos, dois compassos iguais da música. O que vinha a seguir ao fim entra no princípio, para não se
    ouvir a emenda. `junta`: o que se toca por cima."""
    def fn():
        a = tudo(pacote, nome, 2)
        if junta:
            a = junta(a)
        if corte:
            de, ate = (int(round(q * SR)) for q in corte)
            volta = int(.6 * SR)
            sobe = np.linspace(0, 1, volta)[:, None] ** .5
            segue = a[ate:ate + volta]
            a = a[de:ate].copy()
            a[:volta] = a[:volta] * sobe + segue * np.sqrt(1 - sobe ** 2)
        borda = int(1.5 * SR)
        # O lugar dos golpes: menos grave de bombo e menos presença, que são deles.
        v = eq(np.concatenate([a[-borda:], a, a[:borda]]), ("hp", 38, 2), ("bell", 78, -2.5, .9), ("bell", 2600, -2.5, .7), ("hs", 9000, 1.0))
        return comprime(v, -16, 1.8, 12.0, 180.0)[borda:-borda]
    return fn


def _guerra(a):
    """Os tambores de guerra (8 compassos a 130) por cima da música (16 a 145): andam mais depressa, e por isso soam um tom acima."""
    t = tudo("tam", "hector", 2)
    meio = len(a) // 2
    t = np.stack([np.interp(np.arange(meio) * len(t) / meio, np.arange(len(t)), t[:, c]) for c in (0, 1)], 1)
    t = np.concatenate([t, t, np.zeros((len(a) - 2 * meio, 2))])
    return a + eq(t, ("hs", 6000, -4.0)) * (np.sqrt((a ** 2).mean()) / np.sqrt((t ** 2).mean())) * db(-3.5)


def _gale(a):
    """Os tambores de guerra mais devagar (8 compassos em 16 dos da música, a 180), a marcar as remadas, e a marujada a gritar no fim
    de cada frase."""
    t = tudo("tam", "hector", 2)
    compasso = 4 * 60 / 180
    alvo = int(round(16 * compasso * SR))
    t = np.stack([np.interp(np.arange(alvo) * len(t) / alvo, np.arange(len(t)), t[:, c]) for c in (0, 1)], 1)
    t = np.concatenate([t] * (len(a) // alvo + 1))[:len(a)]
    forte = lambda z: np.sqrt((z ** 2).mean()) + 1e-9
    y = a + eq(t, ("hp", 45, 1), ("hs", 5000, 3.0)) * (forte(a) / forte(t)) * db(-2.0)
    vozes = np.zeros_like(y)
    for b in range(7, len(a) // int(compasso * SR), 8):
        for q in (0, 2):
            grito = RECEITAS["tripulacao"][0]((b + q) % 4)
            i = int((.0036 + b * compasso + q * compasso / 4) * SR)
            grito = grito[:max(len(y) - i, 0)]
            vozes[i:i + len(grito)] += grito
    return y + vozes * (forte(a) / forte(vozes)) * db(-11.0)


CICLOS = {"ar_estadio": (_ar_estadio, -23.0, 3), "ar_navio": (_ar_navio, -24.0, 3), "musica_estadio": (_musica("ani", "determination"), -15.0, 3.5), "musica_navio": (_musica("per", "pursuit_loop"), -15.0, 3.5),
    "musica_final": (_musica("bos", "looping]"), -15.0, 3.5),
    # A transformação do BROTO: 32 compassos a 130, a começar onde a música rebenta.
    "musica_flor": (_musica("kot", "boss_koto", (.460 + 8 * 240 / 130, .460 + 40 * 240 / 130)), -14.0, 3.5),
    # A do FAÍSCA: guitarras e orquestra a 145, com tambores de guerra. (No pacote os nomes dos dois ficheiros estão trocados.)
    "musica_trovao": (_musica("nen", "opening", None, _guerra), -14.0, 3.5),
    # A do GANCHO: orquestra e acordeão a 180, do compasso 8 ao 88, com os tambores das galés e a marujada.
    "musica_mar": (_musica("pir", "orchestra", (.0036 + 8 * 4 / 3, .0036 + 88 * 4 / 3), _gale), -14.0, 3.5)}


# ================================================================ fazer
def faz(tarefa):
    nome, k = tarefa
    if nome in CICLOS:
        fn, alvo, q = CICLOS[nome]
        y = limita(nivela(fn(), alvo, 3.0), -3.0)
        with tempfile.TemporaryDirectory() as t:
            grava(t + "/a.wav", y)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", t + "/a.wav", "-c:a", "libvorbis", "-q:a", str(q), str(SAIDA / f"{nome}.ogg")], check=True)
        return nome, len(y) / SR, alvo, 0.0
    fn, quantos, alvo, largo, janela = RECEITAS[nome]
    y = fn(k)
    if not largo and y.ndim == 2:
        y = y.mean(1)
    # A cauda acaba quando já não se ouve.
    e = forca(y, 10.0)
    ate = int(np.where(e > e.max() * db(-50))[0][-1])
    y = acaba(y[:min(len(y), ate + int(.03 * SR))], alvo, -1.0, janela)
    ficheiro = f"{nome}_{k}" if quantos > 1 else nome
    for velho in (".wav", ".ogg"):
        (SAIDA / (ficheiro + velho)).unlink(missing_ok=True)
    if largo or len(y) > 1.05 * SR:          # os compridos em ogg; os curtos em wav, que o telemóvel toca sem esforço
        with tempfile.TemporaryDirectory() as t:
            grava(t + "/a.wav", y, k + 1)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", t + "/a.wav", "-c:a", "libvorbis", "-q:a", "4", str(SAIDA / f"{ficheiro}.ogg")], check=True)
    else:
        grava(str(SAIDA / f"{ficheiro}.wav"), y, k + 1)
    return ficheiro, len(y) / SR, round(sonoridade(y, janela), 1), round(float(np.abs(y).max()), 2)


def lista():
    """O que o jogo precisa de saber: quantas versões há de cada som e em que formato."""
    d = {}
    for a in sorted(SAIDA.iterdir()):
        if a.suffix in (".wav", ".ogg"):
            m = re.match(r"(.+?)(?:_(\d+))?$", a.stem)
            nome = m.group(1) if m.group(2) is not None and m.group(1) in RECEITAS and RECEITAS[m.group(1)][1] > 1 else a.stem
            d.setdefault(nome, [0, a.suffix[1:]])
            d[nome][0] += 1
            if d[nome][1] != a.suffix[1:]:
                d[nome][1] = "?"
    # Um som com umas versões curtas e outras compridas: diz-se versão a versão.
    for nome, (q, tipo) in list(d.items()):
        if tipo == "?":
            d[nome] = [q, ",".join("ogg" if (SAIDA / f"{nome}_{k}.ogg").exists() else "wav" for k in range(q))]
    for nome in d:                           # e o terceiro número: 2 quando enche os dois lados
        d[nome].append(2 if nome in CICLOS or RECEITAS[nome][3] else 1)
    LISTA.write_text(json.dumps(d, indent=0, sort_keys=True) + "\n")


def main():
    SAIDA.mkdir(parents=True, exist_ok=True)
    fica = {f"{nome}_{k}" if r[1] > 1 else nome for nome, r in RECEITAS.items() for k in range(r[1])} | set(CICLOS)
    for a in SAIDA.iterdir():                # os que já não têm receita saem
        if a.name.split(".")[0] not in fica:
            a.unlink()
    quer = sys.argv[2:]
    tarefas = [(nome, k) for nome, r in RECEITAS.items() for k in range(r[1])] + [(c, 0) for c in CICLOS]
    if quer:
        tarefas = [t for t in tarefas if t[0] in quer]
    total = 0.0
    with concurrent.futures.ProcessPoolExecutor(4) as ex:
        for nome, d, volume, pico in ex.map(faz, tarefas, chunksize=2):
            total += d
            if quer or volume < -34 or pico > 0.9:
                print(f"{nome:22s} {d:5.2f} s  {volume:6.1f} dB  pico {pico}")
    lista()
    print(f"{len(tarefas)} sons, {total:.0f} s")


if __name__ == "__main__":
    main()
