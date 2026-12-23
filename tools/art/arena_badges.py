#!/usr/bin/env python3
"""As marcas das arenas no mapa e as imagens dos modos, tiradas das imagens grandes das arenas (art/story/scenes, de
tools/render_story_arenas.gd e tools/render_dark_worlds.gd).

    ROBOS_NOVOS=bit_novo,rosca_novo,bigorna_novo,gancho_novo,faisca_novo,helio_novo,eclipse_novo ONLY=0,4,5,6,7,9,10 \\
        LADO=1536 PASTA=.qa/bustos/ godot -s tools/render_portraits.gd        (os bustos dos robôs, em grande)
    python3 tools/art/arena_badges.py

Escreve art/ui/icones/arenas.png: o marco de cada arena em quadrados de 192, seis por linha, pela ordem de Campaign.ARENAS
(primeiro de dia, depois na Temporada 2); e art/ui/cards/modos/<modo>.jpg, a imagem de cada modo no cartão do mapa.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SCENES = ROOT / "art/story/scenes"
BUSTS = ROOT / ".qa/bustos"
CELL = 192
# arena: (imagem de dia, imagem da Temporada 2, centro e lado do marco na imagem de 1080x1920)
ARENAS = {
    "treino": ("treino", "treino_s2", 690, 690, 620),
    "oficina": ("arena_6", "arena_s2_6", 690, 640, 700),
    "farol": ("arena_1", "arena_s2_1", 712, 640, 640),
    "mina": ("arena_4", "arena_s2_4", 684, 730, 640),
    "laboratorio": ("arena_8", "arena_s2_8", 700, 640, 660),
    "estufa": ("arena_3", "arena_s2_3", 676, 700, 640),
    "recife": ("arena_9", "arena_s2_9", 680, 520, 760),
    "observatorio": ("arena_2", "arena_s2_2", 680, 700, 660),
    "tempestade": ("arena_7", "arena_s2_7", 690, 600, 660),
    "posto_05": ("arena_11", "posto_05_s2", 700, 620, 700),
    "coroa": ("arena_10", "arena_s2_10", 690, 600, 640),
    "santuario": ("arena_5", "arena_s2_5", 690, 640, 660),
}
WIDE = (984, 440)
NIGHT = (16, 20, 24)


def landmark(arena: str, dark: bool, size: int) -> Image.Image:
    day, night, x, y, side = ARENAS[arena]
    picture = Image.open(SCENES / f"{night if dark else day}.png").convert("RGB")
    left = min(max(0, x - side // 2), picture.width - side)
    top = max(0, y - side // 2)
    return picture.crop((left, top, left + side, top + side)).resize((size, size), Image.LANCZOS)


def sheet() -> None:
    out = Image.new("RGB", (CELL * 6, CELL * 4))
    for k, arena in enumerate(ARENAS):
        for dark in (False, True):
            cell = k + len(ARENAS) * dark
            tile = landmark(arena, dark, CELL)
            if arena == "mina" or dark:           # as que já são escuras: mais luz, para se verem em pequeno
                tile = tile.point(lambda v: min(255, int((v / 255.0) ** 0.80 * 262)))
            out.paste(tile, (cell % 6 * CELL, cell // 6 * CELL))
    out.save(ROOT / "art/ui/icones/arenas.png", optimize=True)


def strips(tiles: list[Image.Image], box: tuple[int, int, int, int], lean: int, out: Image.Image, gap: int = 5) -> None:
    """Uma fila de placas inclinadas, de borda a borda de `box`, cada uma com a sua imagem."""
    x0, y0, x1, y1 = box
    step = (x1 - x0 + lean) / len(tiles)
    scale = 3
    for k, tile in enumerate(tiles):
        left = x0 + step * k
        shape = [(left, y0), (left + step - gap, y0), (left + step - gap - lean, y1), (left - lean, y1)]
        mask = Image.new("L", ((x1 - x0) * scale, (y1 - y0) * scale))
        ImageDraw.Draw(mask).polygon([((px - x0) * scale, (py - y0) * scale) for px, py in shape], fill=255)
        mask = mask.resize((x1 - x0, y1 - y0), Image.LANCZOS)
        layer = Image.new("RGB", (x1 - x0, y1 - y0), NIGHT)
        side = max(int(step + lean) + 2, y1 - y0)
        picture = tile.resize((side, side), Image.LANCZOS)
        layer.paste(picture, (int(left - x0 - lean + (step + lean - side) / 2), (y1 - y0 - side) // 2))
        out.paste(layer, (x0, y0), mask)


def bust(skin: int, size: int, flip: bool = False) -> Image.Image:
    robot = Image.open(BUSTS / f"cast_{skin}.png").convert("RGBA").resize((size, size), Image.LANCZOS)
    return robot.transpose(Image.FLIP_LEFT_RIGHT) if flip else robot


def wide(scene: str, top: int) -> Image.Image:
    picture = Image.open(SCENES / f"{scene}.png").convert("RGB")
    high = picture.width * WIDE[1] // WIDE[0]
    return picture.crop((0, top, picture.width, top + high)).resize(WIDE, Image.LANCZOS)


def modes() -> None:
    folder = ROOT / "art/ui/cards/modos"
    folder.mkdir(parents=True, exist_ok=True)
    # JOGO RÁPIDO: as doze arenas.
    quick = Image.new("RGB", WIDE, NIGHT)
    tiles = [landmark(a, False, 300) for a in ARENAS]
    half = WIDE[1] // 2
    strips(tiles[:6], (0, 0, WIDE[0], half - 3), 36, quick)
    strips(tiles[6:], (0, half + 3, WIDE[0], WIDE[1]), 36, quick)
    quick.save(folder / "quick.jpg", quality=88)
    # MARATONA: os rivais, uns atrás dos outros.
    marathon = Image.new("RGB", WIDE, NIGHT)
    rivals = [(6, (43, 93, 138)), (4, (150, 112, 20)), (9, (150, 60, 42)), (7, (36, 66, 128)), (10, (54, 92, 170)), (5, (62, 40, 96))]
    tiles = []
    for skin, tone in rivals:
        tile = Image.new("RGB", (512, 512), tone)
        light = Image.new("L", (512, 512))
        ImageDraw.Draw(light).ellipse((40, -60, 472, 380), fill=110)
        tile.paste(Image.new("RGB", (512, 512), tuple(min(255, c + 90) for c in tone)), (0, 0), light.filter(ImageFilter.GaussianBlur(70)))
        robot = bust(skin, 512)
        tile.paste(robot, (0, 0), robot)
        tiles.append(tile.crop((70, 30, 442, 402)))
    strips(tiles, (0, 0, *WIDE), 72, marathon, 7)
    marathon.save(folder / "marathon.jpg", quality=88)
    # PvP: um contra o outro, na arena do duelo.
    duel = wide("arena_9", 330).filter(ImageFilter.GaussianBlur(3)).point(lambda v: int(v * 0.72))
    for skin, x, flip in ((0, 60, False), (9, WIDE[0] - 60 - 430, True)):
        robot = bust(skin, 430, flip)
        duel.paste(robot, (x, WIDE[1] - 430), robot)
    duel.save(folder / "pvp.jpg", quality=88)
    # RANQUEADA: o estádio da Taça. MODO HISTÓRIA: a porta do eclipse.
    wide("estadio", 560).save(folder / "ranked.jpg", quality=88)
    wide("arena_5", 400).save(folder / "bosses.jpg", quality=88)


if __name__ == "__main__":
    sheet()
    modes()
