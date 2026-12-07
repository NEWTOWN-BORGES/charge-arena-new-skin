"""A planta do FERRO-VELHO, o mapa do MATA-MATA.

É uma grelha de 60×60 ladrilhos de 2 m (120×120 m), ao estilo dos mapas grandes do Brawl Stars
(o Showdown de 10 jogadores):
- paredes divisórias em blocos (em L, colchetes, cruzes, escadas e um labirinto), que fazem corredores
  e becos;
- arbustos altos para esconder;
- lagos de margens redondas;
- a beira cheia de arbustos.

Por cima, a estrutura da jungle do LoL:
- um rio raso na diagonal (NO→SE), que se atravessa a pé, com os três fossos dos objetivos:
  o TITÃ DE SUCATA a noroeste, o ARAUTO DA FORJA ao centro e o DRAGÃO DE FERRO a sudeste,
  cada um com o seu fosso de água à volta;
- de cada lado do rio, uma jungle com dois covis de monstrinhos em clareiras fechadas por paredes,
  cada clareira com 3 ou 4 entradas (algumas com arbustos);
- um quinto covil no rio, entre o TITÃ e o ARAUTO;
- dez nascimentos à volta, longe uns dos outros: anda-se até encontrar o inimigo.

O mapa é simétrico em relação ao rio (a diagonal): cada metade é o espelho da outra.
Só Python (sem Blender): é usado pelo construtor do Blender (brawl_scrapyard.py) e pelo chão
pintado (brawl_ground.py).

    python3 tools/blender/brawl_layout.py [planta.png]   # verifica os caminhos e desenha a planta
"""
import heapq
import math
import random
import sys
from collections import deque

N = 60
TILE = 2.0
HALF = N * TILE / 2.0

GROUND, BORDER, WALL, BLOCK, BUSH, LAKE, RIVER = ".", "X", "W", "K", "B", "~", "r"
CRATE, BARREL, TYRE, FENCE, PIT, RING, SPAWN, LAIR = "C", "R", "T", "F", "P", "p", "S", "L"
WALKABLE = set([GROUND, BUSH, RIVER, PIT, SPAWN, LAIR])
SHOTS_PASS = set([GROUND, BUSH, RIVER, PIT, SPAWN, LAIR, LAKE, FENCE])

# Os três objetivos: centro (ladrilhos), raio do chão do fosso, as entradas (ângulos em graus:
# 0 = leste (+x), 90 = sul (+z)) e o fosso de água à volta.
OBJECTIVES = [
    {"id": "tita", "name": "TITÃ DE SUCATA", "c": (13.0, 13.0), "r": 3.8, "doors": [-45.0, 135.0], "core": "core_titan"},
    {"id": "arauto", "name": "ARAUTO DA FORJA", "c": (29.5, 29.5), "r": 4.6, "doors": [-90.0, 0.0, 90.0, 180.0], "core": "core_arauto"},
    {"id": "dragao", "name": "DRAGÃO DE FERRO", "c": (46.0, 46.0), "r": 3.8, "doors": [-45.0, 135.0], "core": "core_dragon"},
]
MOAT = 1.4
DOOR_HALF = 17.0      # meia abertura de cada entrada (graus)

# Os nascimentos da metade NE (o espelho dá os outros cinco).
SPAWNS_NE = [(22, 3), (40, 3), (56, 8), (56, 26), (54, 40)]

# Os covis: os da metade NE têm um espelho (o mesmo covil, outro nome); a engrenagem fica no rio.
CAMPS_NE = [("lata", "parafuso", (38, 14)), ("mola", "pistao", (47, 30))]
RIVER_CAMP = ("engrenagem", (21, 21))


def world(i, j):
    """O centro do ladrilho (i, j) em metros do Godot (x, z)."""
    return ((i + 0.5) * TILE - HALF, (j + 0.5) * TILE - HALF)


class Plan:
    def __init__(self):
        self.g = [[GROUND] * N for _ in range(N)]

    def get(self, i, j):
        if 0 <= i < N and 0 <= j < N:
            return self.g[j][i]
        return BORDER

    def set(self, i, j, c, mirror=True):
        if 0 < i < N - 1 and 0 < j < N - 1:
            self.g[j][i] = c
            if mirror:
                self.g[i][j] = c

    def stamp(self, i0, j0, rows, mirror=True):
        """Uma peça desenhada em texto (espaço = deixa o que lá está), e o seu espelho."""
        for dj, row in enumerate(rows):
            for di, c in enumerate(row):
                if c != " ":
                    self.set(i0 + di, j0 + dj, c, mirror)

    def fill(self, i0, j0, w, h, c, mirror=True):
        for j in range(j0, j0 + h):
            for i in range(i0, i0 + w):
                self.set(i, j, c, mirror)


def _angle(i, j, c):
    return math.degrees(math.atan2(j - c[1], i - c[0]))


def _near_door(a, doors):
    return any(abs((a - d + 180.0) % 360.0 - 180.0) <= DOOR_HALF for d in doors)


def build():
    p = Plan()
    for k in range(N):
        for c in ((k, 0), (k, N - 1), (0, k), (N - 1, k)):
            p.g[c[1]][c[0]] = BORDER
    # O rio raso na diagonal (5 ladrilhos de largura).
    for j in range(1, N - 1):
        for i in range(1, N - 1):
            if abs(i - j) <= 2:
                p.g[j][i] = RIVER

    # ---------------------------------------------------------------- a metade NE (espelhada)
    # A beira norte: faixas de arbustos com aberturas nos nascimentos.
    p.fill(5, 1, 13, 2, BUSH)
    p.fill(8, 3, 5, 1, BUSH)
    p.fill(27, 1, 9, 2, BUSH)
    p.fill(29, 3, 4, 1, BUSH)
    p.fill(45, 1, 8, 2, BUSH)
    p.fill(47, 3, 4, 1, BUSH)
    # A beira leste.
    p.fill(57, 12, 2, 10, BUSH)
    p.fill(56, 15, 1, 4, BUSH)
    p.fill(57, 31, 2, 6, BUSH)
    p.fill(57, 45, 2, 8, BUSH)
    p.fill(56, 47, 1, 4, BUSH)
    # O canto NE: uma escadaria de blocos.
    p.stamp(53, 1, ["WWWWWW",
                    " WWWWW",
                    "  WWWW",
                    "   WWW"])
    # O labirinto do nordeste (corredores de 1 a 2 ladrilhos).
    p.stamp(44, 6, ["W..WWW..WW",
                    "W.......W.",
                    "WWW.WW..W.",
                    "....W.....",
                    ".WW.W.WWW.",
                    ".W......W.",
                    ".W.WWWW.W.",
                    ".........."])
    # O lago em cruz do norte, com arbustos e caixotes à volta.
    p.stamp(28, 5, [".~~~.",
                    "~~~~~",
                    "~~~~~",
                    "~~~~~",
                    ".~~~."])
    p.stamp(26, 6, ["B", "B", "B"])
    p.stamp(33, 8, ["C"])
    p.stamp(28, 10, ["BB.BB"])
    # A sul do nascimento do norte: uma pirâmide de blocos virada para baixo (obriga a contornar).
    p.stamp(19, 6, ["WWWWWWW",
                    " WWWWW ",
                    "  WWW  "])
    p.stamp(15, 4, [".B.", "BBB", ".B."])
    # Os colchetes do norte, com arbustos entre eles.
    p.stamp(35, 5, ["WW", "W.", "W.", "WW"])
    p.stamp(42, 5, ["WW", ".W", ".W", "WW"])
    p.stamp(38, 6, ["BBB", "BBB"])
    # Entre o TITÃ e o covil da lata: um L, uma mancha de arbustos, um T e uma cruz.
    p.stamp(21, 10, ["WWWW", "W...", "W..."])
    p.stamp(24, 13, ["BBBB", "BBBB", "BBBB"])
    p.stamp(28, 14, ["WWWWW", "..W..", "..W.."])
    p.stamp(21, 15, [".W.", "WWW", ".W."])
    p.stamp(25, 18, ["CC"])
    p.stamp(30, 19, ["RT"])
    p.stamp(31, 11, ["BB", "BB"])
    # O covil da lata (clareira com entradas a norte e oeste com arbustos e a sul aberta).
    p.stamp(33, 10, ["WWWWBBBWWWW",
                     "W.........W",
                     "W.........W",
                     "B.........W",
                     "B.........W",
                     "B.........W",
                     "W.........W",
                     "W.........W",
                     "WWWW...WWWW"])
    # O covil da mola (entradas a norte e oeste abertas, a leste e a sul com arbustos).
    p.stamp(42, 26, ["WWWW...WWWW",
                     "W.........W",
                     "W.........W",
                     "..........B",
                     "..........B",
                     "..........B",
                     "W.........W",
                     "W.........W",
                     "WWWWBBBWWWW"])
    # O leste: um lago em L com arbustos, um colchete, uma cruz de blocos, bidões e um L.
    p.stamp(48, 16, ["~~..",
                     "~~..",
                     "~~~~",
                     "~~~~"])
    p.stamp(52, 15, ["BB", "BB", "BB"])
    p.stamp(48, 20, ["BBBB"])
    p.stamp(45, 15, ["WW", ".W", ".W", "WW"])
    p.stamp(45, 21, [".W.", "WWW", ".W."])
    p.stamp(49, 22, ["BBB", "BBB"])
    p.stamp(53, 22, ["R", "R"])
    p.stamp(54, 13, ["WW", "W."])
    # Entre os covis e o ARAUTO: um lago quadrado, um colchete virado para o centro e caixotes.
    p.stamp(36, 20, ["~~~", "~~~", "~~~"])
    p.stamp(39, 21, ["WWW", "W..", "W..", "WWW"])
    p.stamp(35, 24, ["B.", "BB"])
    p.stamp(33, 20, ["CC"])
    p.stamp(38, 33, ["WWW", "W..", "W.."])
    # Uma parede divisória longa entre o covil da mola e o DRAGÃO, com uma passagem.
    p.stamp(43, 35, ["WWWWW..WWWW"])
    p.stamp(48, 36, ["BB", "BB"])
    # A pirâmide do sudeste e os arbustos da beira.
    p.stamp(48, 37, ["  W  ",
                     " WWW ",
                     "WWWWW"])
    p.stamp(53, 33, ["B", "B", "B"])
    # As margens do rio: caixotes, bidões e pneus (cobertura), com juncos (arbustos) no rio.
    p.stamp(18, 11, ["T"])
    p.stamp(27, 22, ["C"])
    p.stamp(41, 31, ["R"])
    p.stamp(38, 30, ["BB"])
    p.stamp(54, 46, ["TT"])

    # ---------------------------------------------------------------- os fossos dos objetivos
    for o in OBJECTIVES:
        c, r = o["c"], o["r"]
        for j in range(1, N - 1):
            for i in range(1, N - 1):
                d = math.hypot(i - c[0], j - c[1])
                a = _angle(i, j, c)
                if d <= r:
                    p.g[j][i] = PIT
                elif d <= r + 1.0:
                    p.g[j][i] = PIT if _near_door(a, o["doors"]) else RING
                elif d <= r + 1.0 + MOAT:
                    p.g[j][i] = RIVER
    for (i, j) in ((36, 38), (37, 39), (8, 4), (9, 5)):
        p.set(i, j, BUSH)
    # ---------------------------------------------------------------- nascimentos e covis
    spawns = []
    for (i, j) in SPAWNS_NE:
        p.fill(i - 1, j - 1, 3, 3, GROUND)
        p.set(i, j, SPAWN)
        spawns += [(i, j), (j, i)]
    camps = []
    for (a, b, (i, j)) in CAMPS_NE:
        p.set(i, j, LAIR)
        camps.append((a, (i, j)))
        camps.append((b, (j, i)))
    p.fill(RIVER_CAMP[1][0] - 1, RIVER_CAMP[1][1] - 1, 3, 3, RIVER)
    p.set(RIVER_CAMP[1][0], RIVER_CAMP[1][1], LAIR)
    camps.append(RIVER_CAMP)
    _fill_motifs(p, spawns, camps)
    _fill_cover(p, spawns, camps)
    return p, spawns, camps


# Os motivos que enchem a jungle em ritmo (como nos mapas grandes do Brawl Stars): cada um só fica
# se tiver chão livre à volta e não fechar nenhum caminho.
MOTIFS = [
    ["WWW", "W..", "W.."], ["..W", "..W", "WWW"], ["WWW", "..W", "..W"], ["W..", "W..", "WWW"],
    [".W.", "WWW", ".W."],
    ["WW", "W.", "W.", "WW"], ["WW", ".W", ".W", "WW"], ["WWWW", "W..W"], ["W..W", "WWWW"],
    ["..W..", ".WWW.", "WWWWW"], ["WWWWW", ".WWW.", "..W.."],
    ["BBB", "BBB", "BBB"], ["BBBB", "BBBB"], ["BB", "BB", "BB", "BB"],
    ["WWWW", "BBBB"], ["BBBB", "WWWW"], ["WB", "WB", "WB", "WB"], ["BW", "BW", "BW", "BW"],
    ["W.W", "BBB", "W.W"], ["WWW", "WBW", "WBW"], ["WBW", "WBW", "WWW"],
    ["B~~B", "B~~B"], ["~~B", "~~B", "BBB"],
    ["WW", "WW", "WW"], ["WWW", "WWW"], ["WWBB", "WWBB"], ["BBWW", "BBWW"],
    ["W..", "WW.", ".WW"], [".WW", "WW.", "W.."],
    ["BBBBB", ".WWW."], [".WWW.", "BBBBB"],
]


def _reserved(p, spawns, camps):
    """Onde os motivos não entram: o rio e a sua margem, os fossos, os nascimentos e as clareiras."""
    res = set()
    for j in range(N):
        for i in range(N):
            if abs(i - j) <= 3 or i <= 1 or j <= 1 or i >= N - 2 or j >= N - 2:
                res.add((i, j))
            for o in OBJECTIVES:
                if math.hypot(i - o["c"][0], j - o["c"][1]) <= o["r"] + 1.0 + MOAT + 0.6:
                    res.add((i, j))
    for (i, j) in spawns:
        for dj in range(-2, 3):
            for di in range(-2, 3):
                res.add((i + di, j + dj))
    for _, (i, j) in camps:
        for dj in range(-4, 5):
            for di in range(-5, 6):
                res.add((i + di, j + dj))
    return res


def _fill_motifs(p, spawns, camps):
    rng = random.Random(1907)
    res = _reserved(p, spawns, camps)
    spots = [(i, j) for j in range(2, N - 2) for i in range(2, N - 2) if i >= j + 4]
    rng.shuffle(spots)
    for (i0, j0) in spots:
        order = list(range(len(MOTIFS)))
        rng.shuffle(order)
        for k in order:
            rows = MOTIFS[k]
            h, w = len(rows), max(len(r) for r in rows)
            box = [(i0 + di, j0 + dj) for dj in range(h) for di in range(w) if rows[dj][di:di + 1] not in ("", ".")]
            ring = [(i0 + di, j0 + dj) for dj in range(-1, h + 1) for di in range(-1, w + 1)]
            # Na metade NE, em chão livre (o espelho fica na outra metade); pode encostar ao que já
            # lá está (fazem-se estruturas maiores), mas não às zonas guardadas.
            if any(q in res or p.get(*q) != GROUND or q[0] < q[1] + 4 for q in box):
                continue
            if any(q in res for q in ring) or sum(1 for q in ring if p.get(*q) != GROUND) > 3:
                continue
            saved = {(i0 + di, j0 + dj): p.get(i0 + di, j0 + dj) for dj in range(h) for di in range(w)}
            saved.update({(b, a): p.get(b, a) for (a, b) in list(saved)})
            p.stamp(i0, j0, rows)
            if _all_connected(p, spawns[0]):
                break
            for (a, b), c in saved.items():
                p.g[b][a] = c


# O abrigo que enche os descampados (pedido depois de jogar: "o mapa tem muito descampado"): muros
# curtos, arbustos e montes de sucata (caixas, bidões, pneus), pequenos para não fecharem caminhos.
COVER = [
    ["WW"], ["W", "W"], ["WWW"], ["W", "W", "W"], ["WW", "W."], ["WW", ".W"],
    ["BB", "BB"], ["BBB"], ["B", "B", "B"], ["BB"], ["B", "B"],
    ["C"], ["R"], ["T"], ["CC"], ["C", "R"], ["RT"], ["TT"], ["CRC"],
    ["WB"], ["B", "W"], ["WC"], ["T", "B"],
]
COVER_MAX_OPEN = 3      # o maior quadrado de chão sem nada (ladrilhos de 2 m: 6 m), fora das clareiras


def _protected(p, spawns, camps):
    """Onde o abrigo não entra: a borda, o rio (só as margens de fora levam), os fossos, os
    nascimentos e o meio de cada covil (onde os bichos estão)."""
    res = set()
    for j in range(N):
        for i in range(N):
            if abs(i - j) <= 2 or i <= 1 or j <= 1 or i >= N - 2 or j >= N - 2:
                res.add((i, j))
            for o in OBJECTIVES:
                if math.hypot(i - o["c"][0], j - o["c"][1]) <= o["r"] + 1.0 + MOAT + 0.6:
                    res.add((i, j))
    for (i, j) in spawns:
        for dj in range(-2, 3):
            for di in range(-2, 3):
                res.add((i + di, j + dj))
    for _, (i, j) in camps:
        for dj in range(-3, 4):
            for di in range(-3, 4):
                res.add((i + di, j + dj))
    return res


def _open_squares(p):
    """Para cada ladrilho, o lado do maior quadrado de chão livre (relva ou terra, sem nada) que acaba
    nele (em baixo, à direita). O rio, os fossos e os nascimentos não contam: têm o seu desenho."""
    free = (GROUND, LAIR)
    dp = [[0] * N for _ in range(N)]
    for j in range(N):
        for i in range(N):
            if p.get(i, j) in free:
                dp[j][i] = 1 + (min(dp[j - 1][i], dp[j][i - 1], dp[j - 1][i - 1]) if i and j else 0)
    return dp


def _try_cover(p, rng, res, spawns, spot):
    order = list(range(len(COVER)))
    rng.shuffle(order)
    for k in order:
        rows = COVER[k]
        h, w = len(rows), max(len(r) for r in rows)
        i0, j0 = spot[0] - w // 2, spot[1] - h // 2
        box = [(i0 + di, j0 + dj) for dj in range(h) for di in range(w) if rows[dj][di:di + 1] not in ("", ".")]
        if any(q in res or p.get(*q) != GROUND or q[0] < q[1] + 2 for q in box):
            continue
        saved = {(i0 + di, j0 + dj): p.get(i0 + di, j0 + dj) for dj in range(h) for di in range(w)}
        saved.update({(b, a): p.get(b, a) for (a, b) in list(saved)})
        p.stamp(i0, j0, [r.replace(".", " ") for r in rows])
        if _all_connected(p, spawns[0]):
            return True
        for (a, b), c in saved.items():
            p.g[b][a] = c
    return False


def _fill_cover(p, spawns, camps):
    rng = random.Random(2512)
    # Dentro de cada covil: sucata nos cantos (o meio fica livre para os bichos).
    for (_, _, (ci, cj)) in CAMPS_NE:
        for (di, dj, c) in ((-3, -2, CRATE), (3, -2, BARREL), (-3, 2, TYRE), (3, 2, CRATE)):
            if p.get(ci + di, cj + dj) == GROUND:
                p.set(ci + di, cj + dj, c)
    res = _protected(p, spawns, camps)
    tried = set()
    for _ in range(600):
        dp = _open_squares(p)
        # O maior quadrado vazio que ainda tem onde pôr abrigo (na metade NE; o espelho trata da outra).
        best, spot = COVER_MAX_OPEN, None
        for j in range(N):
            for i in range(N):
                k = dp[j][i]
                if k <= best:
                    continue
                cx, cy = i - (k - 1) / 2.0, j - (k - 1) / 2.0
                cells = sorted(((a, b) for b in range(j - k + 1, j + 1) for a in range(i - k + 1, i + 1)),
                               key=lambda q: (q[0] - cx) ** 2 + (q[1] - cy) ** 2)
                for q in cells:
                    if q[0] >= q[1] + 2 and q not in res and q not in tried and p.get(*q) == GROUND:
                        best, spot = k, q
                        break
        if spot is None:
            return
        if not _try_cover(p, rng, res, spawns, spot):
            tried.add(spot)


def _all_connected(p, start):
    seen = reach(p, start)
    return all((i, j) in seen for j in range(N) for i in range(N) if walkable(p, i, j))


# ---------------------------------------------------------------- caminhos
def walkable(p, i, j):
    return p.get(i, j) in WALKABLE


def reach(p, start):
    seen = {start}
    q = deque([start])
    while q:
        i, j = q.popleft()
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (i + di, j + dj)
            if n not in seen and walkable(p, *n):
                seen.add(n)
                q.append(n)
    return seen


def path(p, a, b):
    """O caminho mais curto (A*) entre dois ladrilhos, a preferir o chão aos arbustos e ao rio."""
    cost = {GROUND: 1.0, SPAWN: 1.0, LAIR: 1.0, PIT: 1.0, BUSH: 1.6, RIVER: 1.3}
    best = {a: 0.0}
    came = {}
    heap = [(0.0, a)]
    while heap:
        _, cur = heapq.heappop(heap)
        if cur == b:
            break
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            n = (cur[0] + di, cur[1] + dj)
            if not walkable(p, *n):
                continue
            if di and dj and not (walkable(p, cur[0] + di, cur[1]) and walkable(p, cur[0], cur[1] + dj)):
                continue
            g = best[cur] + cost[p.get(*n)] * (1.414 if di and dj else 1.0)
            if g < best.get(n, 1e9):
                best[n] = g
                came[n] = cur
                heapq.heappush(heap, (g + math.hypot(b[0] - n[0], b[1] - n[1]), n))
    out = [b]
    while out[-1] != a:
        if out[-1] not in came:
            return []
        out.append(came[out[-1]])
    return out[::-1]


def simplify(points, step=3):
    """Um ponto a cada `step` ladrilhos (e o último): as trilhas para pintar e para os bots."""
    if len(points) <= 2:
        return points
    out = points[::step]
    if out[-1] != points[-1]:
        out.append(points[-1])
    return out


def trails(p, spawns, camps):
    """As trilhas de terra batida: cada covil ao fosso mais perto e aos dois nascimentos mais
    perto; o caminho do rio de fosso em fosso."""
    pits = [(int(round(o["c"][0])), int(round(o["c"][1]))) for o in OBJECTIVES]
    out = []
    for _, at in camps:
        near_pit = min(pits, key=lambda q: math.hypot(q[0] - at[0], q[1] - at[1]))
        out.append(path(p, at, near_pit))
        for s in sorted(spawns, key=lambda q: math.hypot(q[0] - at[0], q[1] - at[1]))[:2]:
            out.append(path(p, s, at))
    out.append(path(p, pits[0], pits[1]))
    out.append(path(p, pits[1], pits[2]))
    return [t for t in out if t]


def check(p, spawns, camps):
    seen = reach(p, spawns[0])
    problems = []
    for s in spawns:
        if s not in seen:
            problems.append("nascimento %s isolado" % (s,))
    for name, at in camps:
        if at not in seen:
            problems.append("covil %s isolado" % name)
    for o in OBJECTIVES:
        c = (int(round(o["c"][0])), int(round(o["c"][1])))
        if c not in seen:
            problems.append("fosso %s isolado" % o["id"])
    free = sum(1 for j in range(N) for i in range(N) if walkable(p, i, j))
    unreached = free - len(seen)
    if unreached:
        problems.append("%d ladrilhos andáveis fechados (bolsas sem saída)" % unreached)
    return problems


def layout():
    """Tudo o que o construtor e o jogo precisam (ladrilhos e metros)."""
    p, spawns, camps = build()
    rng = random.Random(7)
    camp_out = []
    for name, (i, j) in camps:
        x, z = world(i, j)
        ring = [[round(x + 4.5 * math.cos(a), 2), round(z + 4.5 * math.sin(a), 2)] for a in (k * math.tau / 8 for k in range(8))]
        camp_out.append({"id": name, "tile": [i, j], "at": [round(x, 2), round(z, 2)], "patrol": ring})
    obj_out = []
    for o in OBJECTIVES:
        x, z = world(o["c"][0], o["c"][1])
        obj_out.append({"id": o["id"], "name": o["name"], "at": [round(x, 2), round(z, 2)],
                        "radius": round(o["r"] * TILE, 2), "doors": o["doors"]})
    tr = trails(p, spawns, camps)
    return {
        "plan": p, "rng": rng,
        "spawns": [[round(v, 2) for v in world(i, j)] for (i, j) in spawns],
        "spawn_tiles": spawns,
        "camps": camp_out,
        "objectives": obj_out,
        "trails_tiles": tr,
        "trails": [[[round(v, 2) for v in world(i, j)] for (i, j) in simplify(t)] for t in tr],
    }


COLORS = {GROUND: (222, 176, 120), BORDER: (60, 50, 44), WALL: (176, 92, 64), BLOCK: (150, 150, 160),
          BUSH: (240, 180, 40), LAKE: (40, 140, 220), RIVER: (110, 200, 230), CRATE: (190, 130, 60),
          BARREL: (230, 110, 40), TYRE: (40, 40, 46), FENCE: (120, 90, 60), PIT: (130, 130, 150),
          RING: (90, 90, 105), SPAWN: (255, 255, 255), LAIR: (255, 60, 200)}


def draw(lay, path_png, px=14):
    from PIL import Image, ImageDraw
    p = lay["plan"]
    im = Image.new("RGB", (N * px, N * px))
    d = ImageDraw.Draw(im)
    for j in range(N):
        for i in range(N):
            col = COLORS[p.g[j][i]]
            if p.g[j][i] == GROUND and (i + j) % 2:
                col = (212, 166, 110)
            d.rectangle([i * px, j * px, i * px + px - 1, j * px + px - 1], fill=col)
    for t in lay["trails_tiles"]:
        d.line([(i * px + px // 2, j * px + px // 2) for (i, j) in t], fill=(150, 100, 60), width=3)
    for (i, j) in lay["spawn_tiles"]:
        d.ellipse([i * px - 4, j * px - 4, i * px + px + 3, j * px + px + 3], outline=(20, 20, 20), width=3)
    im.save(path_png)


if __name__ == "__main__":
    lay = layout()
    probs = check(lay["plan"], lay["spawn_tiles"], [(c["id"], tuple(c["tile"])) for c in lay["camps"]])
    print("PROBLEMAS:" if probs else "caminhos OK", *probs, sep="\n  ")
    walls = sum(row.count(WALL) for row in lay["plan"].g)
    bush = sum(row.count(BUSH) for row in lay["plan"].g)
    lake = sum(row.count(LAKE) for row in lay["plan"].g)
    print("blocos", walls, "| arbustos", bush, "| lagos", lake, "| trilhas", len(lay["trails"]))
    if len(sys.argv) > 1:
        draw(lay, sys.argv[1])


# ---------------------------------------------------------------- as formas suaves (água)
# Os lagos têm as margens redondas (como no Brawl Stars): a máscara dos ladrilhos de lago passa
# por uma abertura e um fecho com raio ROUND (os cantos para fora e para dentro arredondam), e
# a distância com sinal (negativa dentro de água) dá contornos suaves (marching squares).
# O rio é analítico: a faixa da diagonal e os fossos à volta dos objetivos, sem os fossos secos.
FIELD_STEP = 0.25                       # metros entre amostras
ROUND = 0.9                             # raio dos cantos dos lagos (m)
RIVER_HALF = 3.6                        # meia largura do rio (m, na perpendicular à diagonal)


def _edt_1d(f):
    import numpy as np
    n = len(f)
    d = np.empty(n)
    v = [0] * n
    z = [0.0] * (n + 1)
    k = 0
    z[0], z[1] = -1e20, 1e20
    for q in range(1, n):
        s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2.0 * q - 2.0 * v[k])
        while s <= z[k]:
            k -= 1
            s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2.0 * q - 2.0 * v[k])
        k += 1
        v[k] = q
        z[k] = s
        z[k + 1] = 1e20
    k = 0
    for q in range(n):
        while z[k + 1] < q:
            k += 1
        d[q] = (q - v[k]) ** 2 + f[v[k]]
    return d


def _edt(mask):
    """Distância euclidiana (em amostras) de cada ponto ao ponto mais perto de `mask`."""
    import numpy as np
    big = 1e12
    g = np.where(mask, 0.0, big)
    for c in range(g.shape[1]):
        g[:, c] = _edt_1d(g[:, c])
    for r in range(g.shape[0]):
        g[r, :] = _edt_1d(g[r, :])
    return np.sqrt(g)


def _sdf(mask):
    """Distância com sinal (negativa dentro), em amostras."""
    return _edt(mask) - _edt(~mask)


def lake_field(p, margin=3.0):
    """A distância com sinal aos lagos (m), numa grelha de FIELD_STEP com origem em (-HALF, -HALF);
    devolve (grelha, n). Só os ladrilhos de lago entram."""
    import numpy as np
    n = int(round(2 * HALF / FIELD_STEP)) + 1
    xs = -HALF + np.arange(n) * FIELD_STEP
    ii = np.clip(((xs + HALF) / TILE).astype(int), 0, N - 1)
    lake = np.array([[p.get(i, j) == LAKE for i in range(N)] for j in range(N)])
    mask = lake[ii[:, None], ii[None, :]]       # [z, x]
    r = ROUND / FIELD_STEP
    opened = _sdf(_sdf(mask) < -r) < r          # abre: arredonda os cantos para fora
    closed = _sdf(_sdf(opened) < r) < -r        # fecha: arredonda os cantos para dentro
    closed |= opened & mask
    return _sdf(closed) * FIELD_STEP, n


def river_sdf(x, z):
    """A distância com sinal ao rio (m): negativa na água. A faixa da diagonal e os fossos à volta
    dos objetivos; os fossos secos (o chão e o anel de cada objetivo) ficam de fora."""
    import numpy as np
    band = np.abs(x - z) / math.sqrt(2.0) - RIVER_HALF
    # Nas pontas o rio entra pelas grelhas dos cantos (não sai do mapa).
    along = (x + z) / math.sqrt(2.0)
    band = np.maximum(band, np.abs(along) - (HALF * math.sqrt(2.0) - 3.0))
    d = band
    for o in OBJECTIVES:
        cx, cz = world(o["c"][0], o["c"][1])
        dist = np.hypot(x - cx, z - cz)
        inner = (o["r"] + 1.0) * TILE
        outer = (o["r"] + 1.0 + MOAT) * TILE
        moat = np.maximum(inner - dist, dist - outer)
        # União suave da faixa com o fosso; depois o anel e o chão do objetivo ficam secos.
        k = 2.0
        h = np.clip(0.5 + 0.5 * (moat - d) / k, 0.0, 1.0)
        d = moat * (1 - h) + d * h - k * h * (1 - h)
        d = np.maximum(d, inner - dist)
    return d
