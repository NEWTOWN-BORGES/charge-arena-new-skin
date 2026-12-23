extends RefCounted
## Environments for the arenas. Each arena of the story is its boss's own world, baked in Blender (dressing "cozida",
## tools/blender/arenas.py); the other maps belong to one of five: the floating sky deck, the
## countryside outpost, the seabed base, the orbital station and the city rooftop. Each colours
## the field and names the dressing that builds the world around it (scripts/presentation/arena_sky.gd,
## arena_ground.gd, arena_sea.gd, arena_space.gd, arena_city.gd). Rules never read this.
# A light field with crisp seams under saturated scenery, so every environment reads at a
# glance and the robots always stand out from the floor. The court floors are neutral greys
# with only a hint of their world, so every shot, power and ultimate reads against them;
# only the season-two neon worlds keep their dark coloured floors.
const ArtStyle = preload("res://scripts/presentation/art_style.gd")

const THEMES = {
	"aurora": {
		"name": "Arena Aurora",
		# The floating sky arena: a steel deck in the clouds.
		"dressing": "sky", "deck": Color("ff9f7a"), "deck_panel": Color("2f6fc0"), "hull": Color("3f7fd6"),
		"armour": Color("ffc94d"), "armour_trim": Color("ff6f5c"), "cushion": Color("fff0b8"),
		"floor": Color("d3d9e0"), "floor_alt": Color("c7ced7"), "seam": Color("8792a2"), "line": Color("5f6b7c"),
		"sky_top": Color("2f7fd0"), "sky_mid": Color("5fa8e6"), "sky_low": Color("d6eef6"),
		"block": Color("f6f2e8"), "block_alt": Color("2fc4a5"), "frame": Color("2a3140"), "accent": Color("ffc53d"),
		"stand": Color("4f6f8a"), "crowd": [Color("2fc4a5"), Color("ff7a5c"), Color("ffc53d"), Color("f6f2e8")],
	},
	"terra": {
		"name": "Posto Terrestre",
		# A concrete pad in a green valley, with sandstone terraces, pines, wind turbines,
		# solar farms, silos and a hangar.
		"dressing": "ground", "grass": Color("86d65a"), "grass_high": Color("78cb4e"), "cliff": Color("eaa566"),
		"dirt": Color("f1d08e"), "pad": Color("f0a86a"), "pad_panel": Color("c9542a"),
		"armour": Color("3fc6a6"), "armour_trim": Color("ff7a3c"), "cushion": Color("c8f3e4"),
		"floor": Color("d8d3c9"), "floor_alt": Color("ccc6ba"), "seam": Color("8e8577"), "line": Color("635c52"),
		"sky_top": Color("3f95e0"), "sky_mid": Color("7cc0ee"), "sky_low": Color("dff2f7"),
		"block": Color("f6f2e8"), "block_alt": Color("ff8a3d"), "frame": Color("2a3140"), "accent": Color("ffc53d"),
		"stand": Color("5d7f4f"), "crowd": [Color("ff8a3d"), Color("2fc4a5"), Color("ffc53d"), Color("f6f2e8")],
	},
	"oceano": {
		"name": "Base Submarina",
		# A lit steel deck on the sandy seabed: reef shelves, kelp and coral, habitat domes, a
		# yellow submarine, sonar masts and sunken cargo, in blue-green water.
		"dressing": "sea", "sand": Color("f3c979"), "sand_high": Color("edbd68"), "shelf": Color("2ea6c4"),
		"deck": Color("ffd36b"), "deck_panel": Color("ff8a3d"), "sun": Color("d2f5ff"),
		"armour": Color("ff8f70"), "armour_trim": Color("ffd23f"), "cushion": Color("ffd9cc"),
		"floor": Color("cfd8da"), "floor_alt": Color("c3cdd0"), "seam": Color("7e8e94"), "line": Color("56666d"),
		"sky_top": Color("0f5f8c"), "sky_mid": Color("1f8fb3"), "sky_low": Color("5cc9d6"),
		"block": Color("f4f8fa"), "block_alt": Color("ffb03d"), "frame": Color("233845"), "accent": Color("ff6f91"),
		"stand": Color("2f7f95"), "crowd": [Color("ffb03d"), Color("ff6f91"), Color("5cc9d6"), Color("f4f8fa")],
		"fog": {"color": Color("1b86b3"), "begin": 40.0, "end": 140.0},
	},
	"orbita": {
		"name": "Estação Orbital",
		# A white station deck in orbit: trusses, solar wings, modules, a docked shuttle and a
		# ringed planet below, against a violet starfield.
		"dressing": "space", "deck": Color("4fc3e8"), "deck_panel": Color("ff8a3d"), "hull": Color("3a3f72"),
		"armour": Color("ffb04d"), "armour_trim": Color("ff5c7a"), "cushion": Color("ffe6bf"),
		"floor": Color("d2d2da"), "floor_alt": Color("c6c6d0"), "seam": Color("7f7f92"), "line": Color("5c5c70"),
		"sky_top": Color("171a4a"), "sky_mid": Color("3b2a86"), "sky_low": Color("a35bbd"), "stars": 1.0, "glass_floor": true,
		"block": Color("f4f5fa"), "block_alt": Color("ff8a3d"), "frame": Color("262b45"), "accent": Color("7fe6ff"),
		"stand": Color("4a4f7a"), "crowd": [Color("ff8a3d"), Color("7fe6ff"), Color("ffd84a"), Color("f4f5fa")],
	},
	"jardim": {
		"name": "Ilha Jardim",
		# The grass island from the Blender diorama, its render lighting baked in
		# (arena_diorama.gd): teal checker floor, rubbery cream and orange walls, round trees.
		"dressing": "diorama",
		"floor": Color("d6dad1"), "floor_alt": Color("cacfc4"), "seam": Color("8a927f"), "line": Color("5d6655"),
		"sky_top": Color("6f9fbf"), "sky_mid": Color("86aecb"), "sky_low": Color("a9c6d8"),
		"block": Color("fff4e2"), "block_alt": Color("ff7a3c"), "frame": Color("2a3140"), "accent": Color("ffd23f"),
		"stand": Color("5d7f4f"), "crowd": [Color("ff7a3c"), Color("3fbfa0"), Color("ffd23f"), Color("fff4e2")],
	},
	"treino": {
		"name": "Circuito Aurora",
		# BIT: the street in front of the garage.
		"dressing": "cozida",
		"floor": Color("25464e"), "floor_alt": Color("2d545c"), "seam": Color("a8d8d0"), "line": Color("fff4e0"), "inlay": Color("5f7f84"),
		"sky_top": Color("4f9fdc"), "sky_mid": Color("8cc7ec"), "sky_low": Color("e6f0dc"), "block": Color("f4ecdc"), "block_alt": Color("16a392"), "frame": Color("28323a"), "accent": Color("ff8a34"), "stand": Color("6f8f6a"),
		"crowd": [Color("16a392"), Color("ff8a34"), Color("ffd23c"), Color("f4ecdc")],
	},
	"recife": {
		"name": "Recife dos Ganchos",
		# GANCHO: the deck of a galleon at the end of the afternoon.
		"dressing": "cozida",
		"floor": Color("43291d"), "floor_alt": Color("4e3123"), "seam": Color("d8b080"), "line": Color("fff0d0"), "inlay": Color("9a7638"),
		"sky_top": Color("4a93c8"), "sky_mid": Color("9cc8dc"), "sky_low": Color("ffd9a4"), "block": Color("d9a263"), "block_alt": Color("b8452c"), "frame": Color("3a2418"), "accent": Color("e8b04a"), "stand": Color("7b4a2c"),
		"crowd": [Color("b8452c"), Color("e8b04a"), Color("2f9fb0"), Color("fbf1dc")], "key": Color("ffe2b4"), "key_energy": 1.15,
	},
	"farol": {
		"name": "Baía do Farol",
		# SALVO: the coastal outpost, under its lighthouse.
		"dressing": "cozida",
		"floor": Color("363f2e"), "floor_alt": Color("414b37"), "seam": Color("b9b48a"), "line": Color("f4eccb"), "inlay": Color("7f7748"),
		"sky_top": Color("5a9cc4"), "sky_mid": Color("9cc8d8"), "sky_low": Color("efe6cc"), "block": Color("c9c5b6"), "block_alt": Color("74824a"), "frame": Color("2c3226"), "accent": Color("f0b429"), "stand": Color("7d5c36"),
		"crowd": [Color("74824a"), Color("f0b429"), Color("cf4330"), Color("f6f3e8")],
	},
	"mina": {
		"name": "Mina Profunda",
		# BIGORNA: the forge at the bottom of the mine, with the river of metal round the court.
		"dressing": "cozida", "corrupted_gain": 4.2,
		"floor": Color("2a2b33"), "floor_alt": Color("34353f"), "seam": Color("8f8a90"), "line": Color("ffd9a0"), "inlay": Color("a04e26"),
		"sky_top": Color("15131c"), "sky_mid": Color("2a222c"), "sky_low": Color("5a3a34"), "block": Color("a3aab4"), "block_alt": Color("f7b71e"), "frame": Color("23252b"), "accent": Color("ff6a14"), "stand": Color("4a4c55"),
		"crowd": [Color("f7b71e"), Color("ff6a14"), Color("a3aab4"), Color("6fd0ff")], "night": true, "key": Color("ffe4c4"), "key_energy": 0.95, "fill": Color("ff8a4a"), "fill_energy": 0.5, "ambient": Color("8a7a86"), "ambient_energy": 0.75,
	},
	"laboratorio": {
		"name": "Laboratório de Cristal",
		# BATIDA: the crystal lab.
		"dressing": "cozida",
		"floor": Color("1d4750"), "floor_alt": Color("24545c"), "seam": Color("a9f0e0"), "line": Color("ffffff"), "inlay": Color("4fa596"),
		"sky_top": Color("9cd0e0"), "sky_mid": Color("c4e6ea"), "sky_low": Color("eef8f6"), "block": Color("eef4f4"), "block_alt": Color("5fd0b4"), "frame": Color("2f424e"), "accent": Color("f0465a"), "stand": Color("8fa8b0"),
		"crowd": [Color("5fd0b4"), Color("f0465a"), Color("7ff0ff"), Color("ffffff")],
	},
	"oficina": {
		"name": "Oficina do Relógio",
		# ROSCA: the clock workshop.
		"dressing": "cozida", "corrupted_gain": 2.3,
		"floor": Color("28394f"), "floor_alt": Color("31455c"), "seam": Color("a9b6c4"), "line": Color("fff0c8"), "inlay": Color("94742f"),
		"sky_top": Color("6b5a4e"), "sky_mid": Color("a08468"), "sky_low": Color("e8c89c"), "block": Color("aab6c0"), "block_alt": Color("2f74b8"), "frame": Color("24303e"), "accent": Color("ffc21a"), "stand": Color("8d6a4a"),
		"crowd": [Color("2f74b8"), Color("ffc21a"), Color("d2452f"), Color("aab6c0")], "night": true, "key": Color("ffeed4"), "key_energy": 1.1, "ambient": Color("b8a894"), "ambient_energy": 0.95,
	},
	"tempestade": {
		"name": "Torre da Tempestade",
		# FAÍSCA: a skyscraper's roof on the night of the storm.
		"dressing": "cozida", "corrupted_gain": 2.8,
		"floor": Color("1b2342"), "floor_alt": Color("222c52"), "seam": Color("8fb0ff"), "line": Color("e8f4ff"), "inlay": Color("2a86a4"),
		"sky_top": Color("0c1030"), "sky_mid": Color("2a2a62"), "sky_low": Color("5a4a94"), "block": Color("dfe6f6"), "block_alt": Color("3d4a78"), "frame": Color("212840"), "accent": Color("ffd21a"), "stand": Color("2c3550"),
		"crowd": [Color("38e8ff"), Color("ffd21a"), Color("ff4fb0"), Color("dfe6f6")], "night": true, "key": Color("dbe6ff"), "key_energy": 0.95, "fill": Color("9a6bff"), "fill_energy": 0.5, "ambient": Color("7484c0"), "ambient_energy": 0.85,
	},
	"posto_05": {
		"name": "Posto Eclipse V",
		# MAGNUS: the magnet's yard, with the scrap that obeys him.
		"dressing": "cozida", "corrupted_gain": 2.4,
		"floor": Color("272b3f"), "floor_alt": Color("30354b"), "seam": Color("a99cd8"), "line": Color("fff0d0"), "inlay": Color("8a6a24"),
		"sky_top": Color("3a4478"), "sky_mid": Color("6a6aa4"), "sky_low": Color("b08aa8"), "block": Color("b4bcc8"), "block_alt": Color("7650cc"), "frame": Color("262a36"), "accent": Color("f7c02c"), "stand": Color("4a4f64"),
		"crowd": [Color("7650cc"), Color("f7c02c"), Color("d8352c"), Color("b4bcc8")], "night": true, "key": Color("f0e8ff"), "key_energy": 1.05, "fill": Color("a76bff"), "fill_energy": 0.4, "ambient": Color("8f92bc"), "ambient_energy": 0.90,
	},
	"observatorio": {
		"name": "Observatório Lunar",
		# ÓRBITA: the observatory on the moon.
		"dressing": "cozida",
		"floor": Color("2b2950"), "floor_alt": Color("343261"), "seam": Color("c0b8ff"), "line": Color("f6f2ff"), "inlay": Color("8a7240"),
		"sky_top": Color("05050f"), "sky_mid": Color("14122e"), "sky_low": Color("3a3468"), "block": Color("f4f5fb"), "block_alt": Color("7a6fe0"), "frame": Color("1e2040"), "accent": Color("ffc857"), "stand": Color("938ba8"),
		"crowd": [Color("7a6fe0"), Color("ffc857"), Color("7fe6ff"), Color("f4f5fb")], "stars": 1.0, "key": Color("fffaf2"), "key_energy": 1.15, "ambient": Color("a6a2d0"), "ambient_energy": 0.85,
	},
	"santuario": {
		"name": "Santuário Eclipse",
		# ECLIPSE: the shrine and its gate.
		"dressing": "cozida", "corrupted_gain": 2.6,
		"floor": Color("1c172e"), "floor_alt": Color("241e3a"), "seam": Color("a890ff"), "line": Color("efe6ff"), "inlay": Color("5f38ac"),
		"sky_top": Color("08050f"), "sky_mid": Color("1d1438"), "sky_low": Color("4a2f80"), "block": Color("c9c4dc"), "block_alt": Color("5f567c"), "frame": Color("1b1726"), "accent": Color("a566ff"), "stand": Color("443c5e"),
		"crowd": [Color("a566ff"), Color("c9c4dc"), Color("e08cff"), Color("6b6288")], "stars": 0.8, "key": Color("e0d6ff"), "key_energy": 0.95, "fill": Color("9a5cff"), "fill_energy": 0.6, "ambient": Color("7a6cae"), "ambient_energy": 0.85,
	},
	"coroa": {
		"name": "Coroa Solar",
		# HÉLIO: the temple of the sun.
		"dressing": "cozida",
		"floor": Color("213d69"), "floor_alt": Color("284779"), "seam": Color("c8d8ff"), "line": Color("fff6dc"), "inlay": Color("a98232"),
		"sky_top": Color("4f9fe0"), "sky_mid": Color("94cdf0"), "sky_low": Color("fff0cc"), "block": Color("f7f1e4"), "block_alt": Color("2a5cc0"), "frame": Color("26324e"), "accent": Color("ffc93c"), "stand": Color("ddd0b8"),
		"crowd": [Color("ffc93c"), Color("2a5cc0"), Color("ff8a14"), Color("f7f1e4")], "key": Color("fff4d6"), "key_energy": 1.15,
	},
	"estufa": {
		"name": "Estufa Suspensa",
		# BROTO's home: the court in the yard of a palm house (tools/blender/arenas.py), stone plates set in brass.
		"dressing": "cozida",
		"floor": Color("1d3a36"), "floor_alt": Color("25463f"), "seam": Color("9fc7a8"), "line": Color("f6f1de"), "inlay": Color("94804a"),
		"sky_top": Color("4f9fdc"), "sky_mid": Color("8cc7ec"), "sky_low": Color("dcefe6"),
		"block": Color("f3f7f2"), "block_alt": Color("2f8f86"), "frame": Color("24332f"), "accent": Color("e0a844"),
		"stand": Color("5d7f4f"), "crowd": [Color("7cbf4c"), Color("2f8f86"), Color("ffb63a"), Color("f3f7f2")],
	},
	"cidade": {
		"name": "Cidade Alta",
		# The top of a skyscraper: rooftop plant, a billboard and a helipad, with the towers of
		# the city around it and the streets far below.
		"dressing": "city", "roof": Color("5fd0e0"), "roof_panel": Color("7d5cf0"), "street": Color("4a4d6b"),
		"armour": Color("9a86f7"), "armour_trim": Color("ffd23f"), "cushion": Color("e6defe"),
		"floor": Color("dad4d6"), "floor_alt": Color("cec7ca"), "seam": Color("8f8388"), "line": Color("675c61"),
		"sky_top": Color("5e4fc0"), "sky_mid": Color("9d8fe0"), "sky_low": Color("f2c9e0"),
		"block": Color("f6f4fc"), "block_alt": Color("7d6cf0"), "frame": Color("2b2742"), "accent": Color("3fd9e6"),
		"stand": Color("5d549a"), "crowd": [Color("ff7fd4"), Color("3fd9e6"), Color("ffe066"), Color("f6f4fc")],
	},
}
# Season two's worlds: the five worlds again, corrupted - dark, lit by neon, never in daylight:
# a city at midnight, the sky deck at dawn, the valley at the end of the day, the deep sea at
# night and the orbital station under the eclipse. Each is its base world with its colours,
# its light ("key"/"fill"/"ambient", colour and strength) and a neon rim round the court.
const DARK_THEMES = {
	"cidade_negra": {"base": "cidade", "name": "Cidade Negra · meia-noite",
		"roof": Color("1c1a2e"), "roof_panel": Color("3a1f5e"), "street": Color("14121f"),
		"floor": Color("2a2440"), "floor_alt": Color("241f38"), "seam": Color("a24bff"), "line": Color("3ff0ff"),
		"sky_top": Color("05040f"), "sky_mid": Color("1a0b2e"), "sky_low": Color("4a1a5e"), "stars": 0.6,
		"block": Color("2e2a44"), "block_alt": Color("a24bff"), "frame": Color("0e0c18"), "accent": Color("ff3fbf"),
		"armour": Color("3a3458"), "armour_trim": Color("ff3fbf"), "cushion": Color("5a4f7a"), "stand": Color("1c1830"),
		"neon": Color("a24bff"), "neon_alt": Color("3ff0ff"),
		"key": Color("9fb0ff"), "key_energy": 0.45, "fill": Color("ff3fbf"), "fill_energy": 0.55, "ambient": Color("4a3a7a"), "ambient_energy": 0.5},
	"aurora_sombria": {"base": "aurora", "name": "Aurora Sombria · amanhecer",
		"deck": Color("3a2f4a"), "deck_panel": Color("1f2a44"), "hull": Color("22263a"),
		"floor": Color("363a58"), "floor_alt": Color("30344f"), "seam": Color("3ff0ff"), "line": Color("ffb08a"),
		"sky_top": Color("141a40"), "sky_mid": Color("5a3a7a"), "sky_low": Color("ff9a6a"),
		"block": Color("3a3f5a"), "block_alt": Color("3ff0ff"), "frame": Color("12141f"), "accent": Color("ffb08a"),
		"armour": Color("44405e"), "armour_trim": Color("3ff0ff"), "cushion": Color("6a6490"), "stand": Color("22263a"),
		"neon": Color("3ff0ff"), "neon_alt": Color("ff9a6a"),
		"key": Color("ffb08a"), "key_energy": 0.7, "fill": Color("a24bff"), "fill_energy": 0.45, "ambient": Color("5a4a80"), "ambient_energy": 0.6},
	"vale_corrompido": {"base": "terra", "name": "Vale Corrompido · fim do dia",
		"grass": Color("2a3326"), "grass_high": Color("252d22"), "cliff": Color("5a2f2a"), "dirt": Color("4a3228"),
		"pad": Color("3a2a2a"), "pad_panel": Color("ff3f6f"),
		"floor": Color("4a3040"), "floor_alt": Color("42293a"), "seam": Color("ff3f6f"), "line": Color("ffb86a"),
		"sky_top": Color("2a0f2e"), "sky_mid": Color("8a2a3a"), "sky_low": Color("ff7a3a"),
		"block": Color("4a3a44"), "block_alt": Color("ff3f6f"), "frame": Color("160d12"), "accent": Color("ffb86a"),
		"armour": Color("4a3040"), "armour_trim": Color("ff3f6f"), "cushion": Color("7a5060"), "stand": Color("2a1a22"),
		"neon": Color("ff3f6f"), "neon_alt": Color("ffb86a"),
		"key": Color("ff8a4a"), "key_energy": 0.6, "fill": Color("a24bff"), "fill_energy": 0.5, "ambient": Color("6a3a4a"), "ambient_energy": 0.55},
	"abismo_neon": {"base": "oceano", "name": "Abismo Néon · meia-noite",
		"sand": Color("1a2a33"), "sand_high": Color("16242c"), "shelf": Color("0e3a44"),
		"deck": Color("123a44"), "deck_panel": Color("3fffd0"), "sun": Color("3fffd0"),
		"floor": Color("0e3a44"), "floor_alt": Color("0b323b"), "seam": Color("3fffd0"), "line": Color("a24bff"),
		"sky_top": Color("020818"), "sky_mid": Color("06203a"), "sky_low": Color("0a3a5a"),
		"block": Color("1a3a44"), "block_alt": Color("3fffd0"), "frame": Color("06141a"), "accent": Color("3fffd0"),
		"armour": Color("1f4a55"), "armour_trim": Color("3fffd0"), "cushion": Color("3a6a74"), "stand": Color("0e2a33"),
		"neon": Color("3fffd0"), "neon_alt": Color("a24bff"), "fog": {"color": Color("041822"), "begin": 25.0, "end": 110.0},
		"key": Color("7fd8ff"), "key_energy": 0.35, "fill": Color("3fffd0"), "fill_energy": 0.55, "ambient": Color("1f4a5a"), "ambient_energy": 0.55},
	"eclipse_orbital": {"base": "orbita", "name": "Eclipse Orbital · meia-noite",
		"deck": Color("1a1030"), "deck_panel": Color("ff2a6a"), "hull": Color("120a22"),
		"floor": Color("1f1438"), "floor_alt": Color("1a1030"), "seam": Color("ff2a6a"), "line": Color("a24bff"),
		"sky_top": Color("000000"), "sky_mid": Color("12061e"), "sky_low": Color("3a0a3a"), "stars": 1.0,
		"block": Color("2a1f44"), "block_alt": Color("ff2a6a"), "frame": Color("08050f"), "accent": Color("ff2a6a"),
		"armour": Color("2e2248"), "armour_trim": Color("ff2a6a"), "cushion": Color("4a3a6a"), "stand": Color("140c22"),
		"neon": Color("ff2a6a"), "neon_alt": Color("a24bff"),
		"key": Color("ffd0a0"), "key_energy": 0.4, "fill": Color("a24bff"), "fill_energy": 0.65, "ambient": Color("3a2a5a"), "ambient_energy": 0.5},
}
# Exclusivo dos episódios opcionais. Não entra no sorteio de arenas de outros modos.
const FERRO_VELHO = {
	"name": "Ferro-Velho", "grass": Color("966546"), "grass_high": Color("ad794d"),
	"cliff": Color("934627"), "dirt": Color("c48c5e"), "pad": Color("ca6838"), "pad_panel": Color("7a3929"),
	"armour": Color("627687"), "armour_trim": Color("f5aa35"), "cushion": Color("ffe6bc"),
	"floor": Color("d5cbc2"), "floor_alt": Color("c9bfb7"), "seam": Color("8c776f"),
	"sky_top": Color("253451"), "sky_mid": Color("876579"), "sky_low": Color("ffa664"),
	"block_alt": Color("ce5d2f"), "stand": Color("6a5149"), "accent": Color("ffaf32"),
}
const BY_MAP = {
	"story_ferro_velho": "ferro_velho",
	"aurora": "aurora", "torre": "aurora", "treino": "treino",
	"mina": "mina", "estufa": "estufa", "colosseum": "terra",
	"farol": "farol", "laboratorio": "laboratorio", "recife": "recife",
	"oficina": "oficina", "tempestade": "tempestade",
	"observatorio": "observatorio", "santuario": "santuario", "coroa": "coroa", "posto_05": "posto_05",
	"cidade_negra": "cidade_negra", "aurora_sombria": "aurora_sombria", "vale_corrompido": "vale_corrompido",
	"abismo_neon": "abismo_neon", "eclipse_orbital": "eclipse_orbital",
	"torre_terra": "terra", "torre_oceano": "oceano", "torre_orbita": "orbita", "torre_cidade": "cidade", "torre_jardim": "jardim",
	"esquadrao": "aurora",
}
# The arenas in the order the map picker shows them, with the thumbnail of each: the rivals' own, then the open worlds.
# Ilha Jardim is no longer offered (its world stays for the maps that name it).
const WORLDS = ["treino", "oficina", "farol", "mina", "laboratorio", "estufa", "recife", "observatorio", "tempestade", "posto_05", "coroa", "santuario",
	"aurora", "terra", "oceano", "orbita", "cidade", "cidade_negra", "aurora_sombria", "vale_corrompido", "abismo_neon", "eclipse_orbital"]
const WORLD_PICTURE = "res://art/ui/maps/%s.png"
# The road stations between the bosses take the four ground-level worlds in turn; the sky
# deck stays the home arena.
const ROAD_CYCLE = ["terra", "cidade", "oceano", "orbita"]

static func id_for(map: Dictionary) -> String:
	var id = String(map.get("id", "aurora"))
	if id.begins_with("story_ferro_velho_"):
		return "ferro_velho"
	if BY_MAP.has(id):
		return BY_MAP[id]
	if id.begins_with("torre_") and DARK_THEMES.has(id.substr(6)):
		return id.substr(6)
	if id.begins_with("posto_"):
		return ROAD_CYCLE[posmod(int(id.substr(6)) - 1, ROAD_CYCLE.size())]
	# Cup and custom arenas: stable pick from the id, so the same map always looks the same.
	# The baked island only fits the tower layout it was modelled round, so it is left out.
	var pool = THEMES.keys().filter(func(key): return key != "jardim" and String(THEMES[key].dressing) != "cozida")
	return pool[posmod(id.hash(), pool.size())]

static func for_map(map: Dictionary) -> Dictionary:
	if map.has("corrupted"):
		return _corrupted(theme(id_for(map)), Color(String(map.corrupted)))
	return theme(id_for(map))

## Whether a map has an arena of its own, baked in Blender.
static func baked(map_id: String) -> bool:
	return String(THEMES.get(String(BY_MAP.get(map_id, "")), {}).get("dressing", "")) == "cozida"

## A baked arena in season two: the same place in the dark, in the neon of the corrupted robot that holds it.
static func _corrupted(day: Dictionary, neon: Color) -> Dictionary:
	var out: Dictionary = day.duplicate()
	for key in ["floor", "floor_alt"]:
		out[key] = (day[key] as Color).darkened(0.10).lerp(neon.darkened(0.62), 0.38).lerp(Color("20243c"), 0.30)
	for key in ["block", "block_alt", "stand"]:
		out[key] = (day[key] as Color).lerp(Color("2a2d44"), 0.72)
	out.merge({"seam": neon.darkened(0.25), "line": neon.lightened(0.45), "inlay": neon.darkened(0.35), "accent": neon, "night": true, "corrupted": neon,
		"sky_top": Color("05050f"), "sky_mid": Color("120f28").lerp(neon.darkened(0.75), 0.4), "sky_low": Color("2a2048").lerp(neon.darkened(0.5), 0.45), "stars": 0.6,
		"key": Color("b8c4ff"), "key_energy": 0.60, "fill": neon, "fill_energy": 0.60, "ambient": Color("5a5a86").lerp(neon, 0.18), "ambient_energy": 0.60}, true)
	return out

static func theme(key: String) -> Dictionary:
	if ArtStyle.current != "":
		return ArtStyle.world(_theme(key))
	return _theme(key)

static func _theme(key: String) -> Dictionary:
	# A season-two world is its base world with the dark colours laid over it.
	if key == "ferro_velho":
		return THEMES.terra.merged(FERRO_VELHO, true)
	if DARK_THEMES.has(key):
		var dark: Dictionary = THEMES[String(DARK_THEMES[key].base)].duplicate()
		dark.merge(DARK_THEMES[key], true)
		dark.erase("base")
		return dark
	return THEMES.get(key, THEMES.aurora)
