"""Voltara: a planta da cidade (dados puros, sem bpy).

A mesma planta serve o mapa 3D (tools/blender/voltara_mapa.py), a bíblia da cidade
(docs/voltara/cidade.md) e, na fase 2, o mapa no jogo.

Coordenadas em metros: X para leste, Y para norte, Z para cima. (0, 0) fica na Avenida de
Voltara, a meio da Baixa. O mapa é um quadrado de 1200 m (de -600 a 600 nos dois eixos),
recortado como uma maquete: o mar a sul, as montanhas a norte.
"""

HALF = 600.0

# ---------------------------------------------------------------------------------------
# A costa: a linha entre a terra e o mar, de oeste para leste. O mar fica a sul dela.
# O cabo do Farol a sudoeste; a Baía do Farol (onde desagua o rio) logo a leste do cabo;
# a Praia de Voltara a meio; o cais do porto, direito, a sueste.
# ---------------------------------------------------------------------------------------
COAST = [
    (-700, -330), (-600, -335), (-545, -360), (-515, -405), (-485, -432), (-455, -412),
    (-438, -360), (-420, -318), (-395, -292), (-368, -280), (-342, -292), (-322, -318),
    (-300, -322), (-282, -296), (-262, -240), (-215, -212), (-120, -198), (0, -193),
    (110, -198), (200, -210), (236, -220), (300, -224), (560, -224), (620, -238), (700, -244),
]

# O rio Volta: nasce no glaciar, cai em cascata da montanha, atravessa a cidade a oeste da
# Baixa e desagua na Baía do Farol. Pontos de montante para jusante: (x, y, largura).
RIVER = [
    (-205, 600, 10), (-212, 520, 12), (-200, 450, 13), (-186, 392, 14), (-228, 318, 16),
    (-276, 236, 18), (-270, 150, 20), (-282, 62, 22), (-302, -24, 24), (-326, -110, 26),
    (-346, -196, 30), (-366, -268, 36),
]

# ---------------------------------------------------------------------------------------
# Relevo: colinas (x, y, altura, raio) e picos (x, y, altura, raio) por cima do vale.
# ---------------------------------------------------------------------------------------
HILLS = [
    ("Bairro Alto", -120, 70, 30, 95),
    ("Cidadela", -374, 62, 14, 55),
    ("Cabo do Farol", -478, -372, 30, 80),
    ("Colinas de Leste", 560, 210, 26, 120),
    ("Colina da Universidade", -30, 180, 6, 70),
]
PEAKS = [
    ("Pico do Norte", -60, 470, 175, 120),     # o Observatório no cume
    ("Serra da Mina", -420, 470, 200, 160),
    ("Pico Glaciar", -230, 560, 230, 150),
    ("Pico do Leste", 430, 540, 235, 170),
    ("Cume do Nexus", 600, 470, 170, 150),
    ("Serra do Poente", -620, 420, 160, 160),
]
SNOW_LINE = 138.0

# A anomalia de gravidade: uma cratera entre os picos, com o chão rachado a brilhar.
ANOMALY = {"x": 165, "y": 455, "r": 115, "floor": 58.0}

# A mina a céu aberto: socalcos em espiral até ao fundo, onde fica a arena.
MINE = {"x": -430, "y": 392, "r": 62, "depth": 42.0}

# ---------------------------------------------------------------------------------------
# Bairros: retângulos (x0, y0, x1, y1), estilo dos prédios e quarteirão (lado, rua).
# ---------------------------------------------------------------------------------------
DISTRICTS = [
    # nome,               estilo,       x0,   y0,   x1,   y1,  quarteirão, rua
    ("Baixa",             "torres",    -10,  -60,  190,  150,  44, 12),
    ("Baixa Oeste",       "torres",    -95,  -60,  -10,   20,  38, 12),
    ("Mercado",           "mercado",    90, -175,  230,  -70,  30,  8),
    ("Bairro Alto",       "bairro",   -215,   15,  -30,  140,  26,  7),
    ("Praia Oeste",       "moradias", -250, -170,  -20,  -75,  30,  9),
    ("Estufa",            "estufa",   -270,  -75, -150,   10,  34, 10),
    ("Docas",             "docas",     240, -215,  590, -120,  40, 12),
    ("Central Elétrica",  "industria", 300,  -95,  420,   20,  46, 12),
    ("Forja",             "forja",     420, -120,  590,  -20,  42, 12),
    ("Zona Industrial",   "industria", 240,  -20,  420,   95,  46, 12),
    ("Universidade",      "campus",   -110,  140,   40,  215,  50, 14),
    ("Norte",             "moradias",  140,  120,  220,  160,  30,  9),
    ("Leste",             "moradias",  560,  -10,  600,  130,  30,  9),
]

# ---------------------------------------------------------------------------------------
# Estradas: (nome, largura, tipo, pontos (x, y)). Tipos: avenida (com placa central e
# árvores), estrada, rua, montanha (com rails), trilho (terra batida).
# ---------------------------------------------------------------------------------------
ROADS = [
    # A Marginal primeiro: a Avenida acaba nela e acerta com a altura dela.
    ("Marginal", 14, "estrada", [(-262, -186), (-160, -175), (-40, -170), (90, -172), (200, -182), (250, -196), (330, -200), (600, -200)]),
    ("Avenida de Voltara", 26, "avenida", [(40, -178), (40, -60), (40, 60), (40, 150), (40, 232)]),
    ("Estrada do Farol", 10, "estrada", [(-262, -186), (-300, -205), (-346, -236), (-385, -258), (-418, -290), (-445, -340), (-470, -385)]),
    ("Avenida do Rio", 16, "estrada", [(40, 150), (-60, 135), (-150, 140), (-230, 140), (-300, 132), (-380, 120), (-470, 110), (-600, 100)]),
    ("Avenida do Porto", 16, "estrada", [(40, 60), (150, 60), (240, 50), (330, 30), (430, 20), (600, 15)]),
    ("Rua da Estação", 12, "estrada", [(40, 100), (105, 97), (150, 86), (178, 70), (184, 57)]),
    ("Estrada do Estádio", 14, "estrada", [(40, 232), (0, 233), (-60, 231), (-140, 231), (-200, 240)]),
    ("Estrada do Norte", 12, "estrada", [(40, 232), (110, 200), (180, 200), (250, 230), (330, 268), (400, 280), (470, 290)]),
    ("Estrada do Observatório", 9, "montanha", [(-200, 240), (-210, 300), (-196, 352), (-130, 368), (-60, 362), (-18, 388), (-80, 408), (-110, 430), (-102, 444), (-86, 450)]),
    ("Estrada da Anomalia", 9, "montanha", [(180, 200), (202, 262), (192, 318), (178, 355), (210, 365)]),
    ("Estrada da Mina", 9, "montanha", [(-380, 120), (-400, 200), (-372, 265), (-410, 320), (-395, 345)]),
    ("Estrada Velha", 7, "montanha", [(-410, 320), (-470, 380), (-520, 430), (-540, 470)]),
    ("Estrada dos Campos", 10, "estrada", [(-300, 132), (-309, 95), (-311, 55), (-319, 15), (-372, -45), (-420, -110), (-470, -160), (-484, -174)]),
    ("Caminho do Posto", 7, "trilho", [(-420, -110), (-466, -111)]),
    ("Estrada da Praia", 9, "rua", [(-150, 140), (-160, 60), (-165, -20), (-180, -100), (-190, -170)]),
    ("Rua do Mercado", 10, "rua", [(40, -110), (120, -120), (200, -125), (260, -150), (318, -172), (330, -200)]),
    ("Estrada do Ferro-Velho", 10, "estrada", [(430, 20), (480, 60), (520, 120), (540, 200), (520, 280), (470, 290)]),
    ("Entrada do Ferro-Velho", 8, "rua", [(528, 143), (492, 150), (456, 178)]),
    ("Trilho da Floresta", 6, "trilho", [(-470, 110), (-470, 180), (-440, 225), (-500, 290), (-556, 330), (-545, 375), (-496, 406)]),
    ("Trilho do Glaciar", 5, "trilho", [(-196, 352), (-200, 400), (-218, 450)]),
]

# O Circuito Aurora: a pista (fechada), de largura 12 m, com as boxes na reta da meta (a sul).
CIRCUIT = [(-170, 262), (-90, 258), (-20, 262), (5, 282), (0, 310), (-30, 322), (-70, 314), (-95, 334),
           (-140, 338), (-175, 318), (-185, 290)]

# A linha do comboio: do porto, pela zona industrial, à Estação Central, atravessa o rio e
# entra num túnel na serra a oeste.
RAILWAY = [(560, -205), (565, -120), (555, 0), (520, 85), (440, 118), (330, 120), (250, 118),
           (180, 118), (80, 122), (-20, 122), (-120, 115), (-230, 108), (-330, 100),
           (-420, 140), (-470, 230), (-520, 320), (-560, 380)]
STATION = (200, 120)
TUNNEL = (-560, 380)

# ---------------------------------------------------------------------------------------
# As arenas do jogo, cada uma no seu sítio. "peca" é o mundo exportado do jogo
# (.qa/voltara/mundos/<id>.glb ou art/worlds/<id>.glb), "noite" o gémeo corrompido da
# Temporada 2. corte: meia-largura x, meia-largura y (metros do jogo) à volta do centro;
# escala; z: altura do chão da arena (no ar, se flutua; negativa, no fundo do mar).
# ---------------------------------------------------------------------------------------
ARENAS = [
    # A História (com os rivais da Temporada 1 e, à noite, da Temporada 2)
    {"id": "oficina", "nome": "Oficina do Relógio", "peca": "cidade", "noite": "cidade_negra", "x": 95, "y": -55, "z": "torre:68", "corte": (12, 16), "escala": 1.5, "rot": 0, "boss": 6, "hard": 17},
    {"id": "farol", "nome": "Baía do Farol", "peca": "oceano", "noite": "abismo_neon", "x": -380, "y": -330, "z": -6, "corte": (22, 30), "escala": 1.2, "rot": 20, "boss": 1, "hard": 12},
    {"id": "mina", "nome": "Mina Profunda", "peca": "terra", "noite": "vale_corrompido", "x": -430, "y": 392, "z": "mina", "corte": (20, 24), "escala": 1.2, "rot": 0, "boss": 4, "hard": 15},
    {"id": "laboratorio", "nome": "Laboratório de Cristal", "peca": "oceano", "noite": "abismo_neon", "x": 20, "y": -335, "z": -8, "corte": (22, 30), "escala": 1.6, "rot": 0, "boss": 8, "hard": 19},
    {"id": "estufa", "nome": "Estufa Suspensa", "peca": "terra", "noite": "vale_corrompido", "x": 105, "y": 425, "z": 120, "corte": (20, 24), "escala": 1.3, "rot": -15, "boss": 3, "hard": 14},
    {"id": "recife", "nome": "Recife dos Ganchos", "peca": "oceano", "noite": "abismo_neon", "x": 430, "y": -345, "z": -7, "corte": (22, 30), "escala": 1.4, "rot": -25, "boss": 9, "hard": 20},
    {"id": "observatorio", "nome": "Observatório Lunar", "peca": "orbita", "noite": "eclipse_orbital", "x": -30, "y": 455, "z": "chao", "corte": (28, 22), "escala": 1.2, "rot": 0, "boss": 2, "hard": 13},
    {"id": "tempestade", "nome": "Torre da Tempestade", "peca": "cidade", "noite": "cidade_negra", "x": 321, "y": 3, "z": "torre:105", "corte": (12, 16), "escala": 1.5, "rot": 0, "boss": 7, "hard": 18},
    # A Coroa Solar é a coroa da Torre do Sol, a casa do campeão (como na História).
    {"id": "coroa", "nome": "Coroa Solar", "peca": "orbita", "noite": "eclipse_orbital", "x": 275, "y": 195, "z": "torre:122", "corte": (28, 22), "escala": 0.9, "rot": 0, "boss": 11, "hard": 23, "boss2": 10, "hard2": 21},
    # O espaço não se vê: fica lá em cima, fora do mapa. Chega-se pelo Porto Espacial, e cada
    # mapa do espaço tem a sua rampa de lançamento (z "espaco": a rampa, em terra).
    {"id": "santuario", "nome": "Santuário Eclipse", "peca": "orbita", "noite": "eclipse_orbital", "x": -505, "y": -272, "z": "espaco", "corte": (28, 22), "escala": 1.0, "rot": 0, "boss": 5, "hard": 16},
    {"id": "orbita", "nome": "Estação Orbital", "peca": "orbita", "noite": "eclipse_orbital", "x": -562, "y": -262, "z": "espaco", "corte": (28, 22), "escala": 1.0, "rot": 0},
    # Os mundos com nome próprio
    {"id": "aurora", "nome": "Arena Aurora", "peca": "aurora", "noite": "aurora_sombria", "x": -90, "y": 300, "z": 150, "corte": (22, 16), "escala": 2.0, "rot": 0},
    {"id": "cidade", "nome": "Cidade Alta", "peca": "cidade", "noite": "cidade_negra", "x": 124, "y": 18, "z": "torre:158", "corte": (12, 16), "escala": 1.5, "rot": 0},
    {"id": "terra", "nome": "Posto Terrestre", "peca": "terra", "noite": "vale_corrompido", "x": -502, "y": -110, "z": "chao", "corte": (20, 24), "escala": 1.3, "rot": 30},
    {"id": "jardim", "nome": "Ilha Jardim", "peca": "art:jardim", "noite": "art:jardim", "x": 40, "y": 530, "z": 150, "corte": (12, 15), "escala": 1.6, "rot": 0, "clarear": 0.55},
    # O Castle Siege e o MATA-MATA
    {"id": "ferro_velho", "nome": "Ferro-Velho (MATA-MATA)", "peca": "art:brawl_scrapyard", "noite": "art:brawl_scrapyard", "x": 412, "y": 196, "z": "chao", "corte": (74, 74), "escala": 0.55, "rot": 0},
    {"id": "siege_floresta", "nome": "Floresta (Castle Siege)", "peca": "art:siege_floresta", "noite": "art:siege_floresta", "x": -525, "y": 170, "z": "chao", "corte": (85, 45), "escala": 0.45, "rot": 0},
    {"id": "siege_ilhas", "nome": "Ilhas (Castle Siege)", "peca": "art:siege_ilhas", "noite": "art:siege_ilhas", "x": 265, "y": 430, "z": 92, "corte": (82, 62), "escala": 0.5, "rot": -10},
    {"id": "siege_submarina", "nome": "Submarina (Castle Siege)", "peca": "art:siege_submarina", "noite": "art:siege_submarina", "x": 190, "y": -450, "z": -11, "corte": (71, 43), "escala": 0.55, "rot": 0},
    {"id": "siege_espaco", "nome": "Espaço (Castle Siege)", "peca": "art:siege_espaco", "noite": "art:siege_espaco", "x": -448, "y": -262, "z": "espaco", "corte": (130, 185), "escala": 0.3, "rot": 90},
    {"id": "nexus", "nome": "NEXUS (Castle Siege)", "peca": "nexus", "noite": "nexus", "x": 470, "y": 341, "z": "chao", "corte": (91, 66), "escala": 0.6, "rot": 0},
    {"id": "siege_treino", "nome": "Treino (Castle Siege)", "peca": "art:siege_treino", "noite": "art:siege_treino", "x": 505, "y": 207, "z": "chao", "corte": (46, 18), "escala": 0.7, "rot": 90},
    {"id": "tatico", "nome": "Posto Tático (Castle Siege)", "peca": "proc:tatico", "noite": "proc:tatico", "x": 335, "y": 335, "z": "chao", "corte": (100, 70), "escala": 0.5, "rot": 0},
    {"id": "siege_arena", "nome": "Cidadela (Castle Siege)", "peca": "proc:cidadela", "noite": "proc:cidadela", "x": -374, "y": 62, "z": "chao", "corte": (60, 40), "escala": 0.8, "rot": 0},
]

# ---------------------------------------------------------------------------------------
# Lugares da História e dos bairros das missões (o centro de cada um).
# ---------------------------------------------------------------------------------------
PLACES = [
    ("Casa do BIT", -152, -118, "A casa do BIT: uma moradia com garagem, perto da praia."),
    ("Universidade de Voltara", -40, 178, "O campus onde o BIT estuda engenharia."),
    ("Avenida de Voltara", 40, 0, "A avenida da multa, de norte a sul, da praia ao estádio."),
    ("Esquadra", 72, 12, "A esquadra do AGENTE, na Avenida."),
    ("Circuito Aurora", -90, 298, "A pista onde os pilotos treinam; a Arena Aurora flutua por cima."),
    ("Oficinas do Circuito", -110, 245, "As boxes e as oficinas dos pilotos, na reta da meta."),
    ("Enfermaria do Circuito", -32, 246, "A enfermaria onde a BATIDA trabalha."),
    ("Estádio de Voltara", 105, 280, "O estádio da Taça Charge Arena."),
    ("Torre do Sol", 275, 195, "A casa do campeão: a torre solar com a Coroa Solar no topo."),
    ("Porto Espacial", -505, -228, "As rampas dos foguetes: daqui parte-se para o espaço (Estação Orbital, Santuário Eclipse e o Espaço do Castle Siege)."),
    ("Estação Central", 200, 120, "A estação do comboio."),
    ("Porto", 420, -230, "O cais, os guindastes e os navios."),
    ("Farol", -482, -420, "O farol na ponta do cabo."),
    ("Posto Eclipse", -540, 478, "O posto abandonado nos arredores, onde o ECLIPSE conspira."),
    ("Anomalia", 165, 455, "A cratera onde a gravidade falha e a terra flutua."),
    ("Praia de Voltara", -20, -210, "A praia grande, com a Marginal."),
    # Os bairros das missões (bando → bairro)
    ("Mercado", 150, -120, "Bairro das missões dos DESAFINADOS."),
    ("Observatório", -76, 472, "Bairro das missões dos SATÉLITES PERDIDOS, no cume."),
    ("Central Elétrica", 360, -40, "Bairro das missões dos LADRÕES DE CORRENTE."),
    ("Bairro Alto", -120, 75, "Bairro das missões dos COBRADORES, na colina."),
    ("Ferro-Velho", 412, 196, "Bairro das missões dos DESERTORES, no depósito de sucata."),
    ("Docas", 400, -165, "Bairro das missões do DESMANCHE."),
    ("Praça do Sol", 275, 195, "Bairro das missões dos ALVORADAS, à volta da Torre do Sol."),
    ("Estufa", -210, -35, "Bairro das missões dos ENXERTOS: as estufas e o jardim botânico."),
    ("Forja", 500, -75, "Bairro das missões dos MALHADORES."),
    ("Avenida", 40, -120, "As missões dos PROTÓTIPOS: as corridas ilegais na Avenida."),
]

# Os bandos das missões da cidade: bando → lugar (de PLACES) onde ficam os rivais.
BAND_PLACE = {
    "batida": "Mercado", "orbita": "Observatório", "faisca": "Central Elétrica",
    "magnus": "Bairro Alto", "salvo": "Ferro-Velho", "rosca": "Docas", "helio": "Praça do Sol",
    "broto": "Estufa", "bigorna": "Forja", "bit": "Avenida",
}
# Os rivais das missões da cidade (pele → bando), de scripts/story/story_script.gd.
CITY_RIVALS = {
    33: "batida", 34: "batida", 35: "batida", 36: "batida", 37: "batida", 38: "batida", 39: "batida",
    40: "orbita", 41: "orbita", 42: "orbita", 43: "orbita", 44: "orbita", 45: "orbita", 46: "orbita",
    47: "faisca", 48: "faisca", 49: "faisca", 50: "faisca", 51: "faisca",
    52: "magnus", 53: "magnus", 54: "magnus", 55: "magnus", 56: "magnus",
    57: "salvo", 58: "salvo", 59: "salvo",
    60: "rosca", 61: "rosca", 62: "rosca",
    63: "helio", 64: "helio", 65: "helio",
    66: "broto", 67: "broto",
    68: "bigorna", 69: "bigorna",
    70: "bit", 71: "bit",
}
# Os episódios extra: rivais e o lugar onde aparecem.
FILLER_RIVALS = {24: "Oficina do Relógio", 25: "Oficina do Relógio", 26: "Mercado", 27: "Mercado",
                 28: "Central Elétrica", 29: "Central Elétrica", 30: "Porto", 31: "Porto", 32: "Porto"}
# As personagens que não lutam: o BIT em casa, o AGENTE na esquadra, o VOLTZ no estádio.
CAST = {0: "Casa do BIT", 109: "Esquadra", 106: "Estádio de Voltara"}
CAST_NIGHT = {22: "Casa do BIT", 109: "Esquadra", 106: "Estádio de Voltara"}

# Os postes dos cabos amarelos: da Central Elétrica até à subestação na orla do Mercado.
PYLONS = [(318, -62), (276, -84), (238, -102)]
SUBSTATION = (214, -96)

# O Porto Espacial: as rampas (uma por mapa do espaço), o edifício de montagem e o controlo.
SPACEPORT = {"x": -505, "y": -228, "r": 95,
             "rampas": [("orbita", -562, -262), ("santuario", -505, -272), ("siege_espaco", -448, -262)],
             "montagem": (-540, -195), "controlo": (-462, -200)}

# As nuvens: uma camada de cúmulos por cima da cidade, com abertas sobre a Baixa.
CLOUD_LAYER = (100.0, 135.0)


def place(name):
    for p in PLACES:
        if p[0] == name:
            return p[1], p[2]
    for a in ARENAS:
        if a["nome"] == name:
            return a["x"], a["y"]
    raise KeyError(name)
