extends RefCounted
## The robot cast. Parts are modelled in Blender (tools/blender/robot_kit.py writes
## art/robots/kit.glb), recipes live in art/robots/roster.json, and this script assembles
## a pilot from them. Each moving group (body, legs, weapon, spinning crest) becomes ONE mesh
## with the colours baked into its vertices, so a robot costs a handful of draws: that mesh,
## an ink outline per group and a face screen of its own.
const KIT = preload("res://art/robots/kit.glb")
const HEROIC_KIT = preload("res://art/robots/heroic_cast.glb")
# ECLIPSE 16: the executor, built joint by joint like BIT
# (tools/blender/eclipse_mech.py).
const ECLIPSE_KIT = preload("res://art/robots/eclipse16.glb")
# BATIDA 13: the circuit's medic (tools/blender/batida_medic.py).
const BATIDA_KIT = preload("res://art/robots/batida13.glb")
# ROSCA 13: the workshop engineer (tools/blender/rosca_engineer.py).
const ROSCA_KIT = preload("res://art/robots/rosca13.glb")
# OFICINA brick styles for the player's wall (tools/blender/brick_styles.py).
const BRICK_STYLES_KIT = preload("res://art/robots/bricks13.glb")
# The MATA-MATA's scrap monsters and barons (tools/blender/scrap_monsters.py).
const MONSTER_KIT = preload("res://art/robots/monstros.glb")
const COSMETICS = preload("res://scripts/progression/cosmetics.gd")
const ROSTER = preload("res://art/robots/roster.json")
# Where each leg bends: the knee height in leg space (tools/blender/robot_kit.py writes it).
const KNEES = preload("res://art/robots/knees.json")
# Where a leg with an ankle joint (BIT) bends at the ankle, in leg space (robot_kit.py writes it).
const ANKLES = preload("res://art/robots/ankles.json")
# Where the toes of a jointed foot hinge, [y, z] in leg space (robot_kit.py writes it): they bend
# back on it while the heel lifts, so the foot peels off the ground (BIT, GANCHO).
const TOES = preload("res://art/robots/toes.json")
# Robots whose arm transforms (BIT: the right hand turns into the cannon, Transformers style):
# each moving piece's node, parent, pivot and keys (robot_kit.py / bit_arms.py write it).
const RIGS = preload("res://art/robots/rigs.json")
const PAINT = preload("res://shaders/robot_paint.gdshader")
const PAINT_LOW = preload("res://shaders/robot_paint_low.gdshader")
const ArtStyle = preload("res://scripts/presentation/art_style.gd")
const FACE = preload("res://shaders/robot_face.gdshader")
const OUTLINE = preload("res://shaders/robot_outline.gdshader")
const LEG_PIVOT = Vector3(0.19, 0.40, 0.0)
const MUZZLE = Vector3(0.29, 0.70, -0.86)
const STATION_SKIN = 100
const DUMMY_SKIN = 99                    # o boneco da sala de treino da LUTA
# As transformações da LUTA (fight_rules.gd, FORM + o robô de origem): corpos que só lá aparecem e não se escolhem em lado nenhum.
const FORMS := {81: "salvo_gala", 82: "orbita_gala", 83: "broto_flor", 84: "bigorna_gala", 86: "rosca_gala", 87: "faisca_celeste", 88: "batida_gala", 89: "gancho_mares"}
## Os que já têm a transformação desenhada de raiz: a cor dela, o ficheiro do corpo e os adereços
## novos, pela ordem em que nascem. (Os outros, por agora, só mudam de cor.) É por
## aqui que o hangar sabe quem tem o botão (scripts/presentation/metamorfose.gd).
const AWAKE := {3: [Color("ff8cc4"), "brotoflor", ["RRibbon", "RFlower", "RLeafWing", "Head/RSprout"]], 7: [Color("ffd23c"), "faiscaceleste", ["RSheathed", "RStorm"]],
	9: [Color("4fd8ff"), "ganchomares", ["RTail", "RFish", "RSail", "RHelm", "RParrot", "Head/RPlume"]]}

static func form_of(index: int) -> int:
	return 80 + index if AWAKE.has(index) else -1

# Each robot's wall brick, by cast index: the robot's own thing, whatever its shape, on a base they all share, in the team's
# colour (tools/blender/tijolos.py). A hard skin uses its boss's brick in its own colours, with a neon line round the base.
const BRICKS = ["tijolo_bit", "tijolo_salvo", "tijolo_orbita", "tijolo_broto", "tijolo_bigorna", "tijolo_eclipse",
	"tijolo_rosca", "tijolo_faisca", "tijolo_batida", "tijolo_gancho", "tijolo_helio", "tijolo_magnus"]
const EYES = ["capsule", "dots", "bars", "square", "slant", "monocle", "visor", "equalizer", "single", "rings", "stars", "arcs", "slits", "sweet", "grandpa", "cabin", "veteran", "doctor", "astro", "ninja", "broken", "noble", "hero", "dusk", "void"]
# Tops and crests are modelled for a head whose top is at HEAD_TOP and centre at HEAD_CENTER;
# the roster's "heads" table says where each real head sits, and the parts follow it.
const HEAD_TOP = 1.8
const HEAD_CENTER = 1.44
# Crests that turn in their own plane, behind the head, pivot about these centres.
const DISC_SPINS = {"spin_rays": Vector3(0, 1.44, 0.42), "spin_halo": Vector3(0, 1.5, 0.45)}
const CENTRED_SPINS = ["spin_rays", "spin_halo", "spin_orbit"]
# Vertex alpha tells the paint shader what a surface is made of.
const FINISH = {"glow": 1.0, "metal": 0.75, "dark": 0.5, "rubber": 0.45, "rust": 0.295, "leaf": 0.35, "leaf2": 0.35, "cloud": 0.15, "rock": 0.05, "rock2": 0.05, "grass": 0.22, "turf": 0.27}
# Foliage takes its own colour when the paint names one, else the part's two main colours.
const LEAF_FALLBACK = {"leaf": "shell", "leaf2": "label", "cloud": "shell", "rock": "shell", "rock2": "trim", "grass": "shell", "turf": "shell"}
# The studio look has no ink line: soft light and the dark seams between panels carry the
# shapes. Leave the hull code for a stylised mode, off by default.
const INK = false
# Small hardware (bolts, axles, seals, cables) gets no ink hull: outlined, every bolt read as
# a dot and the hull doubled their triangles.
const NO_INK = ["glow", "metal", "rubber"]

static func ink() -> bool:
	# The studio look has none; a stylised look (ArtStyle "bd") draws the hull on every robot.
	return INK or ArtStyle.ink()
const PAINTED = 0.25
const OUTLINE_GROUP = "robot_outline"

static var _parts: Dictionary = {}
# The merged meshes (merged()) by key, held weakly: a robot on screen keeps its meshes alive and a
# robot gone frees them. The most recently built stay held in _spare (up to SPARE_VERTS vertices),
# so going back and forth in the hangar or the next match with the same robots does not merge them
# again. Held strongly, this cache kept the meshes of every robot, colour and paint ever built,
# match after match, until a phone with little memory (Redmi 15C) stalled.
static var _merged: Dictionary = {}
static var _spare: Dictionary = {}
static var _spare_verts := 0
const SPARE_VERTS = 400000

static func cast() -> Array:
	return ROSTER.data.cast

static func recipe(skin: int) -> Dictionary:
	var data: Dictionary = ROSTER.data
	if skin >= STATION_SKIN:
		# The road between the bosses: ten heads over five chassis families.
		var variant: int = skin - STATION_SKIN
		var kind: int = posmod(variant, 10)
		var family: int = clampi(variant / 10, 0, 4)
		var station: Dictionary = data.station
		var parts: Dictionary = station.families[family].duplicate()
		parts["head"] = station.heads[kind % 5]
		parts["top"] = station.tops[kind]
		parts["spin"] = ""
		return {"parts": parts, "palette": station.palette, "eye_style": station.eyes[kind], "key": "road%d" % variant,
			"scale": [1.0, 1.0, 1.0], "wear": station.get("wear", 0.4), "mouth": false, "hip": LEG_PIVOT, "muzzle": MUZZLE}
	var index = clampi(skin, 0, data.cast.size() - 1)
	var entry: Dictionary = data.cast[index]
	var key := "cast%d" % index
	var mark := String(NEW_ROBOTS.get(index, ""))
	if skin == DUMMY_SKIN:
		entry = data.alt.boneco
		key = "boneco"
	elif FORMS.has(skin):
		entry = data.alt[FORMS[skin]]
		key = FORMS[skin]
	elif mark != "" and use_new(mark) and (data.get("alt", {}) as Dictionary).has(mark):
		entry = data.alt[mark]
		key += "n"
	var hard: bool = bool(entry.get("hard", false))
	if entry.has("base"):
		# A hard-mode skin: its boss, repainted, with a few pieces added ("parts_add").
		var merged_entry: Dictionary = data.cast[int(entry.base)].duplicate()
		var parts: Dictionary = merged_entry.parts.duplicate()
		parts.merge(entry.get("parts_add", {}), true)
		merged_entry.parts = parts
		merged_entry.palette = entry.palette
		entry = merged_entry
	# Robots built with the mechanical kit (v2) say where their hips and muzzle are.
	return {"parts": entry.parts, "palette": entry.palette, "eye_style": entry.eye_style, "key": key,
		"scale": entry.get("scale", [1.0, 1.0, 1.0]), "wear": entry.get("wear", 0.4), "mouth": entry.get("mouth", false),
		"hip": _vector(entry.get("hip", []), LEG_PIVOT), "muzzle": _vector(entry.get("muzzle", []), MUZZLE), "hard": hard}

static func _vector(values: Array, fallback: Vector3) -> Vector3:
	return Vector3(values[0], values[1], values[2]) if values.size() == 3 else fallback

## Ankle (legs with a jointed foot): keeps the foot parallel to the ground against the body's,
## hip's and knee's pitch; `toe` tips the toes down (the back leg peeling off the ground).
static func level_foot(body: Node3D, leg: Node3D, toe: float = 0.0) -> void:
	var knee: Node3D = leg.get_node_or_null("Knee")
	if knee == null:
		return
	var foot: Node3D = knee.get_node_or_null("Ankle")
	if foot != null:
		foot.rotation.x = -(body.rotation.x + leg.rotation.x + knee.rotation.x) - toe

## Ankle and toes of a jointed foot: `pitch` tips the foot away from flat on the ground (+ the
## toes up, - the heel up) against the body's, hip's and knee's pitch; the toes bend back by
## `bend` on their hinge (so they stay on the ground while the heel lifts).
static func pose_foot(body: Node3D, leg: Node3D, pitch: float, bend: float = 0.0) -> void:
	var knee: Node3D = leg.get_node_or_null("Knee")
	if knee == null:
		return
	var foot: Node3D = knee.get_node_or_null("Ankle")
	if foot == null:
		return
	foot.rotation.x = -(body.rotation.x + leg.rotation.x + knee.rotation.x) + pitch
	var toe: Node3D = foot.get_node_or_null("Toe")
	if toe != null:
		toe.rotation.x = bend

## The foot through one stride, as [pitch, toe bend] for pose_foot. `own` is the leg's phase:
## sin > 0 with the leg in front, cos > 0 with the foot in the air. On the ground the heel lands
## with the toes up, the foot goes flat, then the heel peels off behind while the toes stay down
## and bend; it leaves the ground toes-down and pointing back, the toes still bent, swings through
## straightening them and comes up toes-first for the next heel strike.
static func stride_foot(own: float) -> Vector2:
	var s: float = sin(own)
	var pitch: float
	var bend: float
	if cos(own) <= 0.0:
		var strike: float = smoothstep(0.55, 1.0, s)
		var peel: float = 1.0 - smoothstep(-1.0, -0.15, s)
		pitch = 0.24 * strike - 0.9 * peel
		bend = 0.9 * peel
	else:
		var lift: float = smoothstep(-1.0, -0.3, s)
		var reach: float = smoothstep(0.35, 1.0, s)
		pitch = lerpf(-0.9, -0.12, lift) * (1.0 - reach) + 0.24 * reach
		bend = 0.9 * (1.0 - smoothstep(-1.0, 0.15, s))
	return Vector2(pitch, bend)

static func head(name: String) -> Dictionary:
	return ROSTER.data.heads.get(name, {"top": HEAD_TOP, "center": HEAD_CENTER, "aspect": 1.45})

# Set around a build to draw a locked pilot as a silhouette: everything near black, eyes out,
# and only a hard-mode skin's neon still faintly alight - a hint, not a look.
static var shadow_build = false
const SHADOW_BLACK = Color("050507")

static func colors(skin: int, team: Color, tint: bool = false, override: Dictionary = {}) -> Dictionary:
	# Every role resolved to a colour. Empty entries in the roster follow the team colour.
	var palette: Dictionary = recipe(skin).palette
	var out = {}
	for role in ["shell", "trim", "dark", "metal", "glow", "eyes"]:
		var hex = String(palette.get(role, ""))
		out[role] = Color(hex) if hex != "" else team
	# Seals, sleeves and cables: near-black polymer unless the recipe says otherwise.
	var rubber = String(palette.get("rubber", ""))
	out["rubber"] = Color(rubber) if rubber != "" else Color(out.dark).darkened(0.45)
	# Warning yellow and the paper of inspection labels: the same on every machine.
	out["hazard"] = Color(String(palette.get("hazard", "f2c230")))
	out["label"] = Color(String(palette.get("label", "f4f1e8")))
	# Rust streaks and patches (SALVO, the old veteran): a dull orange-brown unless the recipe says.
	out["rust"] = Color(String(palette.get("rust", "8a4a2a")))
	if String(palette.get("glow", "")) == "":
		out.glow = team.lightened(0.3)
	if String(palette.get("eyes", "")) == "":
		out.eyes = team.lightened(0.45)
	out["team"] = team
	# A cor da eletricidade e do vidro do capacete, em quem as tem diferentes (texto: não são tinta).
	for extra in ["spark", "dome"]:
		if palette.has(extra):
			out[extra] = String(palette[extra])
	if shadow_build:
		# In the dark: the body black and drawn unlit (see _mount). Only a hard skin carries
		# neon - its lights and colour accents burn and trace its shape; a standard pilot is
		# a plain black silhouette.
		var entry: Dictionary = ROSTER.data.cast[clampi(skin, 0, ROSTER.data.cast.size() - 1)] if skin < STATION_SKIN else {}
		var hard: bool = entry.has("base")
		var neon: Color = Color(out.glow) if hard else SHADOW_BLACK
		var accent: Color = Color(out.trim).darkened(0.7) if hard else SHADOW_BLACK
		for role in ["shell", "dark", "metal", "rubber", "hazard", "label", "team", "rust"]:
			out[role] = SHADOW_BLACK
		out.trim = accent
		out.glow = neon
		out.eyes = neon
		return out
	if ArtStyle.current != "":
		ArtStyle.robot(out, team)
	# A paint from the OFICINA: hull, trim, metal and lights in other colours. Seals and
	# labels follow the new darks.
	if not tint and not override.is_empty():
		for role in override:
			out[role] = Color(String(override[role]))
		out.rubber = Color(out.dark).darkened(0.45)
	if tint:
		# A boss not yet beaten fights in gunmetal and its team's colour.
		out.shell = Color("3d404a")
		out.trim = team
		out.glow = team.lightened(0.3)
		out.eyes = team.lightened(0.4)
	return out

static func part(name: String) -> Array:
	# [mesh, role] pairs of one kit part, read once from the imported scene.
	if _parts.is_empty():
		for library in [KIT, HEROIC_KIT, ECLIPSE_KIT, BATIDA_KIT, ROSCA_KIT, BRICK_STYLES_KIT, MONSTER_KIT]:
			_read_kit(library)
	# O kit de um robô novo só se carrega quando alguém o veste (o começo do nome da peça diz qual é).
	var family: String = name.get_slice("_", 0)
	if NEW_KITS.has(family) and not _new_read.has(family):
		_new_read[family] = true
		_read_kit(load("res://art/robots/" + String(NEW_KITS[family]) + ".glb"))
	if not _parts.has(name) and name != "" and not name.begins_with("lo_"):
		missing[name] = true
	return _parts.get(name, [])

## As peças que alguém pediu e não estão nos kits. Os APKs levam só as que o jogo usa (tools/slim_build.py): o ensaio de
## cada APK confirma que esta lista fica vazia.
static var missing: Dictionary = {}

static func _read_kit(library: PackedScene) -> void:
	var scene: Node = library.instantiate()
	for root in scene.get_children():
		var items: Array = []
		for child in root.get_children():
			if child is MeshInstance3D:
				items.append([child.mesh, child.mesh.surface_get_material(0).resource_name])
		_parts[String(root.name)] = items
		# Godot strips the _wheel import suffix from the old roller legs.
		if library == KIT and root.name == "leg":
			_parts["leg_wheel"] = items
	scene.free()

## Os robôs redesenhados: o BIT, o SALVO, a ÓRBITA, o BROTO, o BIGORNA, o ECLIPSE, o ROSCA, o FAÍSCA, a BATIDA, o GANCHO, o HÉLIO e o MAGNUS
## (tools/blender/<robô>_novo_jogo.py), entradas "alt" do roster. Só se vestem nas versões exportadas
## com a sua marca; as ferramentas de render e os testes podem pedi-los com force_new_bit ou com as
## marcas em force_new. As versões (os corrompidos da história difícil, o BIT DE ELITE, o ECLIPSE RUBRO e o MAGNUS IMPERADOR,
## tools/blender/versoes_jogo.py) vestem-se com a marca do robô de que são feitas (WORN_WITH).
const Spinner = preload("res://scripts/presentation/spinner.gd")
const Floater = preload("res://scripts/presentation/floater.gd")
const Wings = preload("res://scripts/presentation/wings.gd")
const Shards = preload("res://scripts/presentation/shards.gd")
const Swinger = preload("res://scripts/presentation/swinger.gd")
const NEW_ROBOTS := {0: "bit_novo", 1: "salvo_novo", 2: "orbita_novo", 3: "broto_novo", 4: "bigorna_novo", 5: "eclipse_novo", 6: "rosca_novo", 7: "faisca_novo", 8: "batida_novo", 9: "gancho_novo",
	10: "helio_novo", 11: "magnus_novo", 12: "salvo_blindado", 13: "orbita_dourada", 14: "broto_selvagem", 15: "bigorna_forja", 16: "eclipse_rubro",
	17: "rosca_turbo", 18: "faisca_tempestade", 19: "batida_neon", 20: "gancho_negro", 21: "helio_poente", 22: "bit_elite", 23: "magnus_solar"}
const ECLIPSE := 5
# As versões vestem-se com a marca do robô de origem.
const WORN_WITH := {"magnus_solar": "magnus_novo", "helio_poente": "helio_novo", "salvo_blindado": "salvo_novo", "orbita_dourada": "orbita_novo",
	"broto_selvagem": "broto_novo", "bigorna_forja": "bigorna_novo", "eclipse_rubro": "eclipse_novo", "rosca_turbo": "rosca_novo",
	"faisca_tempestade": "faisca_novo", "batida_neon": "batida_novo", "gancho_negro": "gancho_novo", "bit_elite": "bit_novo"}
const NEW_KITS := {"tijolo": "tijolos", "drone": "drone", "bitn": "bitnovo", "broton": "brotonovo", "roscan": "roscanovo", "bigornan": "bigornanovo", "salvon": "salvonovo",
	"batidan": "batidanovo", "ganchon": "ganchonovo", "orbitan": "orbitanovo", "faiscan": "faiscanovo", "magnusn": "magnusnovo", "magnuss": "magnusnovo",
	"helion": "helionovo", "heliop": "helionovo", "eclipsen": "eclipsenovo", "bite": "bitelite", "eclipser": "eclipserubro",
	"salvoz": "salvoblindado", "orbitad": "orbitadourada", "brotos": "brotoselvagem", "bigornaf": "bigornaforja", "roscat": "roscaturbo",
	"faiscat": "faiscatempestade", "batidax": "batidaneon", "ganchoz": "ganchonegro", "boneco": "boneco", "brotof": "brotoflor", "ganchom": "ganchomares", "faiscac": "faiscaceleste"}
static var force_new_bit := false
static var force_new: Array = []
static var _new_read: Dictionary = {}

static func use_new(mark: String) -> bool:
	mark = WORN_WITH.get(mark, mark)
	return force_new.has(mark) or (force_new_bit and mark == "bit_novo") or OS.has_feature(mark)

static func use_new_bit() -> bool:
	return use_new("bit_novo")

## As mesmas peças com menos triângulos (tools/a15/aligeirar.gd; só vão na versão do A15), para quando se veem de longe:
## por peça, uma lista por malha de [aresta, índices], da mais fina para a mais grossa. O motor escolhe pelo tamanho no ecrã.
const LIGHTER := "res://art/robots/leve/%s.res"
const LIGHT_STEPS := [0.018, 0.045]
static var _lighter: Dictionary = {}
static var use_lighter: bool = OS.has_feature("a15")

static func lighter(name: String) -> Array:
	var kit: String = String(NEW_KITS.get(name.get_slice("_", 0), "")) if use_lighter else ""
	if kit == "":
		return []
	if not _lighter.has(kit):
		var path := LIGHTER % kit
		_lighter[kit] = load(path).get_meta("pieces") if ResourceLoader.exists(path) else {}
	return _lighter[kit].get(name, [])

static func merged(key: String, placed: Array, paint: Dictionary, outline: bool = true) -> Dictionary:
	# `placed`: [part name, Transform3D] pairs (identity, translation or uniform scale).
	# Returns "paint": every painted part in one mesh, its colour and finish in the vertex
	# colours; "screen" when there is a face; "glass", what is see-through (the new ÓRBITA's
	# helmet); "spark", what crackles (the new FAÍSCA's crest); and "outline": the group with smooth normals,
	# so the inflated ink hull has no cracks along hard edges.
	if _merged.has(key):
		var alive: Dictionary = _alive(_merged[key])
		if not alive.is_empty():
			_keep(key, alive)
			return alive
		_merged.erase(key)
	var verts = PackedVector3Array()
	var normals = PackedVector3Array()
	var tints = PackedColorArray()
	# The contact shadows baked in Blender (robot_kit.bake_ao): (occlusion, 1) per vertex, in UV2;
	# (1, 0) where nothing was baked (the lights, other kits). The paint shaders darken by it.
	var shades = PackedVector2Array()
	var index = PackedInt32Array()
	var apart := {"screen": [], "glass": [], "spark": []}      # os papéis com material próprio, cada um na sua malha
	var coats: Array = []      # [vértices, de que altura, até que altura, a cor] de cada material: as cores do estalo (robot_smear.gd)
	var hull_verts = PackedVector3Array()
	var hull_index = PackedInt32Array()
	var steps: Array = [PackedInt32Array(), PackedInt32Array()]      # os índices de cada degrau mais leve
	var stepped := false
	for entry in placed:
		var at: Transform3D = entry[1]
		var pieces: Array = part(entry[0])
		var light: Array = lighter(entry[0])
		for slot in pieces.size():
			var item: Array = pieces[slot]
			var role: String = item[1]
			if apart.has(role):
				apart[role].append([item[0], at])
				continue
			var arrays: Array = item[0].surface_get_arrays(0)
			var points: PackedVector3Array = at * PackedVector3Array(arrays[Mesh.ARRAY_VERTEX])
			var faces = PackedInt32Array(arrays[Mesh.ARRAY_INDEX]) if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
			var tone: Color = Color(paint.get(role, paint.get(LEAF_FALLBACK.get(role, role), Color.WHITE))).srgb_to_linear()
			tone.a = ArtStyle.finish(role, FINISH.get(role, PAINTED))
			var fill = PackedColorArray()
			fill.resize(points.size())
			fill.fill(tone)
			var base = verts.size()
			var span: AABB = at * (item[0] as Mesh).get_aabb()
			coats.append([points.size(), span.position.y, span.end.y, tone])
			verts.append_array(points)
			normals.append_array(arrays[Mesh.ARRAY_NORMAL])
			tints.append_array(fill)
			# The kit carries the occlusion as its UV, marked (occlusion, 1); anything else (a
			# light, or a part without the bake) gets (1, 0): no shadow.
			var baked = arrays[Mesh.ARRAY_TEX_UV]
			if role != "glow" and baked != null and (baked as PackedVector2Array).size() == points.size() and is_equal_approx((baked as PackedVector2Array)[0].y, 1.0):
				shades.append_array(baked)
			else:
				var bare = PackedVector2Array()
				bare.resize(points.size())
				bare.fill(Vector2(1.0, 0.0))
				shades.append_array(bare)
			var start = index.size()
			index.append_array(faces)
			for i in range(start, index.size()):
				index[i] += base
			if not light.is_empty():
				stepped = true
				for k in LIGHT_STEPS.size():
					var fewer: PackedInt32Array = faces
					if slot < light.size() and int(light[slot][0]) == points.size():
						for option in light[slot][1]:
							if float(option[0]) <= LIGHT_STEPS[k]:
								fewer = option[1]
					var from: int = steps[k].size()
					steps[k].append_array(fewer)
					for i in range(from, steps[k].size()):
						steps[k][i] += base
			if outline and not role in NO_INK:
				var hull_base = hull_verts.size()
				hull_verts.append_array(points)
				var hull_start = hull_index.size()
				hull_index.append_array(faces)
				for i in range(hull_start, hull_index.size()):
					hull_index[i] += hull_base
	var out: Dictionary = {}
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tints
	arrays[Mesh.ARRAY_TEX_UV2] = shades
	arrays[Mesh.ARRAY_INDEX] = index
	if not verts.is_empty():      # (os raios do FAÍSCA novo são só luz)
		var mesh = ArrayMesh.new()
		var lods: Dictionary = {}
		if stepped:
			var last: int = index.size()
			for k in LIGHT_STEPS.size():
				if steps[k].size() < last:      # (um degrau tem de ser mesmo mais leve do que o anterior)
					last = steps[k].size()
					lods[LIGHT_STEPS[k]] = steps[k]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		mesh.set_meta("coats", coats)
		out["paint"] = mesh
	for role in apart:
		if apart[role].is_empty():
			continue
		var tool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for piece in apart[role]:
			tool.append_from(piece[0], 0, piece[1])
		out[role] = tool.commit()
	if outline and not hull_verts.is_empty():
		var shell = []
		shell.resize(Mesh.ARRAY_MAX)
		shell[Mesh.ARRAY_VERTEX] = hull_verts
		shell[Mesh.ARRAY_INDEX] = hull_index
		var hull = SurfaceTool.new()
		hull.create_from_arrays(shell)
		# Weld every copy of a position so the normals average across hard edges.
		hull.deindex()
		hull.index()
		hull.generate_normals()
		out["outline"] = hull.commit()
	var refs: Dictionary = {}
	for role in out:
		refs[role] = weakref(out[role])
	_merged[key] = refs
	_keep(key, out)
	if _merged.size() > 256:
		for old in _merged.keys():
			if _alive(_merged[old]).is_empty():
				_merged.erase(old)
	return out

## The meshes of a cached entry, or {} when any of them was freed.
static func _alive(refs: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for role in refs:
		var mesh = refs[role].get_ref()
		if mesh == null:
			return {}
		out[role] = mesh
	return out

## Holds the meshes of `key` as the newest spare ones; the oldest go once the spares pass
## SPARE_VERTS (meshes still on a robot stay alive through it).
static func _keep(key: String, meshes: Dictionary) -> void:
	if _spare.has(key):
		_spare.erase(key)
	else:
		_spare_verts += _vertex_count(meshes)
	_spare[key] = meshes
	while _spare_verts > SPARE_VERTS and _spare.size() > 1:
		var oldest: String = _spare.keys()[0]
		_spare_verts -= _vertex_count(_spare[oldest])
		_spare.erase(oldest)

static func _vertex_count(meshes: Dictionary) -> int:
	var total := 0
	for role in meshes:
		var mesh = meshes[role]
		if mesh is ArrayMesh and mesh.get_surface_count() > 0:
			total += mesh.surface_get_array_len(0)
	return total

static func build(view, body: Node3D, skin: int, team: Color, tint: bool = false, override: Dictionary = {}) -> void:
	var plan = recipe(skin)
	var parts: Dictionary = plan.parts
	var paint = colors(skin, team, tint, override)
	paint["wear"] = float(plan.wear)
	body.set_meta("design_signature", plan.key)
	body.set_meta("robot_skin", skin)
	var size: Array = plan.scale
	body.scale = Vector3(size[0], size[1], size[2])
	# A fused hull (no head part) keeps its face in the trunk and says where it is itself.
	var shape = head(String(parts.head) if String(parts.head) != "" else String(parts.torso))
	var lift = Transform3D(Basis.IDENTITY, Vector3(0, float(shape.top) - HEAD_TOP, 0))
	var centre = Transform3D(Basis.IDENTITY, Vector3(0, float(shape.center) - HEAD_CENTER, 0))
	# The trunk is one piece; the head (with whatever sits on it) turns on the neck and the
	# free arm swings from the shoulder, each on a joint of its own (Body/Head, Body/Arm).
	var core: Array = []
	for slot in ["torso", "shoulders", "back", "extra"]:
		if String(parts.get(slot, "")) != "":
			core.append([parts[slot], Transform3D.IDENTITY])
	_mount(view, body, plan.key + ":core", core, paint)
	var head_parts: Array = []
	if String(parts.get("head", "")) != "":
		head_parts.append([parts.head, Transform3D.IDENTITY])
	if String(parts.get("top", "")) != "":
		head_parts.append([parts.top, lift])
	if String(parts.get("hat", "")) != "":
		# Hard-mode pieces are modelled in place on their robot, like the head itself.
		head_parts.append([parts.hat, Transform3D.IDENTITY])
	var head_joint = _joint(view, body, "Head", plan.key + ":head", head_parts, paint, true, _vector(shape.get("pivot", []), Vector3.INF))
	var limbs: Dictionary = RIGS.data.get(String(parts.get("arm", "")).trim_suffix("_arm"), {}).get("limbs", {})
	if not limbs.is_empty():
		_build_limbs(view, body, String(parts.arm).trim_suffix("arm"), limbs, plan, paint)
	elif String(parts.get("arm", "")) != "":
		_joint(view, body, "Arm", plan.key + ":arm", [[parts.arm, Transform3D.IDENTITY]], paint, false)
	var hip: Vector3 = plan.hip
	for side in [-1, 1]:
		var leg = Node3D.new()
		leg.name = "LegL" if side == -1 else "LegR"
		leg.position = Vector3(side * hip.x, hip.y, hip.z)
		body.add_child(leg)
		# A mechanical leg has an outside (bearing caps, vents) and comes as a left and right pair.
		var leg_part = String(parts.legs) + ("_l" if side == -1 else "_r")
		if part(leg_part).is_empty():
			leg_part = String(parts.legs)
		if not part(leg_part + "_thigh").is_empty() and KNEES.data.has(leg_part):
			# Two pieces on two joints: the thigh swings from the hip, the shin from the knee
			# (LegL/Knee), so the leg can bend as the robot runs.
			_mount(view, leg, plan.key + ":" + leg_part + "_thigh", [[leg_part + "_thigh", Transform3D.IDENTITY]], paint)
			var knee = Node3D.new()
			knee.name = "Knee"
			knee.position = Vector3(0, float(KNEES.data[leg_part]), 0)
			leg.add_child(knee)
			_mount(view, knee, plan.key + ":" + leg_part + "_shin", [[leg_part + "_shin", Transform3D.IDENTITY]], paint)
			if ANKLES.data.has(leg_part) and not part(leg_part + "_foot").is_empty():
				# A third piece on its own joint: the foot turns at the ankle (LegL/Knee/Ankle) and
				# stays flat on the ground while the leg swings (level_foot).
				var ankle = Node3D.new()
				ankle.name = "Ankle"
				ankle.position = Vector3(0, float(ANKLES.data[leg_part]) - float(KNEES.data[leg_part]), 0)
				knee.add_child(ankle)
				_mount(view, ankle, plan.key + ":" + leg_part + "_foot", [[leg_part + "_foot", Transform3D.IDENTITY]], paint)
				if TOES.data.has(leg_part) and not part(leg_part + "_toe").is_empty():
					# The toes on their hinge (LegL/Knee/Ankle/Toe): they stay down while the heel
					# rises at the end of a step (pose_foot).
					var toe = Node3D.new()
					toe.name = "Toe"
					var hinge: Array = TOES.data[leg_part]
					toe.position = Vector3(0, float(hinge[0]) - float(ANKLES.data[leg_part]), float(hinge[1]))
					ankle.add_child(toe)
					_mount(view, toe, plan.key + ":" + leg_part + "_toe", [[leg_part + "_toe", Transform3D.IDENTITY]], paint)
		else:
			_mount(view, leg, plan.key + ":" + leg_part, [[leg_part, Transform3D.IDENTITY]], paint)
	var gun = Node3D.new()
	gun.name = "Gun"
	body.add_child(gun)
	# The gun arm swings from the shoulder, not from the feet: the Gun joint sits at the
	# shoulder and everything in it is drawn back by the same amount.
	var shoulder = Vector3(float(plan.muzzle.x), 1.2, 0.0)
	gun.position = shoulder
	var placed_gun = _mount(view, gun, plan.key + ":gun", [[parts.gun, Transform3D.IDENTITY]], paint)
	for node in placed_gun:
		node.position -= shoulder
	var flash = view.sphere(gun, plan.muzzle - shoulder, Vector3.ONE * 0.01, Color("fff1c7"), true)
	flash.name = "Flash"
	gun.set_meta("rest", shoulder)
	# The barrel is only the barrel: it sits in a forearm housing that belongs to the arms (the
	# Arm joint) on most robots. Where it does, the arms carry it (carry_gun), so it never
	# comes out of its housing when they swing.
	var arms: Node3D = body.get_node_or_null("Arm")
	var rig_name: String = String(parts.get("arm", "")).trim_suffix("_arm")
	if arms != null and String(parts.get("arm", "")) != "" and RIGS.data.has(rig_name):
		_build_rig(view, body, RIGS.data[rig_name], plan, paint, gun, placed_gun, shoulder)
	elif arms != null and _holds_gun(arms, gun, placed_gun):
		gun.set_meta("arm_rest", arms.transform.affine_inverse() * gun.transform)
	var crest = String(parts.get("spin", ""))
	if crest != "":
		# The crest rides on the head: a mount that undoes the neck's offset, so the crest
		# keeps its modelled place and turns with the head.
		var crest_base = Node3D.new()
		crest_base.name = "CrestMount"
		crest_base.position = -head_joint.position
		head_joint.add_child(crest_base)
		var holder: Node3D = crest_base
		var inverse = Transform3D.IDENTITY
		# v2 crests are modelled in place on their own robot, so they need no offset.
		var offset: Transform3D = Transform3D.IDENTITY if (crest.ends_with("2_spin") or crest.ends_with("3_spin")) else (centre if crest in CENTRED_SPINS else lift)
		if DISC_SPINS.has(crest):
			# Turn in the disc's own plane: a mount tipped onto its side, the Spin inside it.
			holder = Node3D.new()
			holder.name = "KeyMount"
			holder.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), offset * DISC_SPINS[crest])
			crest_base.add_child(holder)
			inverse = holder.transform.affine_inverse()
		var spin = Node3D.new()
		spin.name = "Spin"
		holder.add_child(spin)
		for node in _mount(view, spin, plan.key + ":spin", [[crest, offset]], paint):
			node.transform = inverse
	var face: ShaderMaterial = _face(body)
	face.set_shader_parameter("eye_color", paint.eyes)
	face.set_shader_parameter("style", EYES.find(ArtStyle.eyes()) if ArtStyle.eyes() != "" else maxi(EYES.find(String(plan.eye_style)), 0))
	face.set_shader_parameter("aspect", float(shape.aspect))
	face.set_shader_parameter("seed", float(hash(plan.key) % 997) * 0.01 + randf() * 3.0)
	face.set_shader_parameter("mouth", 1.0 if plan.mouth and ArtStyle.eyes() == "" else 0.0)
	# Um corrompido (os de modo difícil) tem as emoções malévolas e vermelhas (o GANCHO NEGRO).
	face.set_shader_parameter("evil", 1.0 if bool(plan.get("hard", false)) else 0.0)
	face.set_shader_parameter("serio", 1.0 if String(plan.parts.head) == "ganchom_head" else 0.0)
	# A robot may tint the glass of its screen (the roster's "glass"); the rest keep it dark.
	var glass = String(plan.palette.get("glass", ""))
	if glass != "":
		face.set_shader_parameter("glass", Color(glass))

static func brick_part(skin: int, tint: bool = false) -> String:
	# The themed brick of a cast skin (a hard skin takes its boss's); "" for the station pilots
	# and single-colour builds, which keep the soft arena brick.
	if tint or skin < 0 or skin >= ROSTER.data.cast.size():
		return ""
	var base = int(ROSTER.data.cast[skin].get("base", skin))
	return String(BRICKS[base]) if base >= 0 and base < BRICKS.size() else ""

static func brick(view, node: Node3D, skin: int, team: Color, tint: bool = false, style: String = "") -> bool:
	# The wall of whoever defends it: that robot's mechanical brick in its own colours, with
	# the team's colour on the lid and the band of the plinth (blue near, red far) so the two
	# walls always read as the two teams. A hard skin adds its neon. Returns false when the
	# soft arena brick was used instead (station pilots): a rubbery block in the team colour
	# with a cream cushion on top.
	var part = brick_part(skin, tint)
	# An OFICINA brick style replaces the robot's own brick.
	if style != "" and part != "" and not part(style).is_empty():
		part = style
	var strong = Color.from_hsv(team.h, maxf(team.s * 1.6, 0.76), team.v * 0.88)
	if part != "":
		var themed = colors(skin, team, tint)
		if part == style:
			# A brick style wears its own colours, whoever's wall it is.
			for entry in COSMETICS.BRICKS:
				if entry.part == style:
					for role in entry.palette:
						themed[role] = Color(entry.palette[role])
		themed["wear"] = 0.15
		themed["team"] = strong
		var placed = [[detail_name(view, part), Transform3D.IDENTITY]]
		var hard = ROSTER.data.cast[skin].has("base")
		if hard:
			placed.append(["tijolo_neon" if part.begins_with("tijolo_") else "brick_neon", Transform3D.IDENTITY])
		_mount(view, node, "brick:%s:%s" % [placed[0][0], "neon" if hard else ""], placed, themed, false)
		return true
	var paint = colors(0, team, tint)
	paint["wear"] = 0.0
	# The rubber of the Blender island: the team colour at full strength under the cream
	# cushion (the pale pilot tints read as white once the colours are Blender's).
	paint["team"] = strong
	# The cushion takes the world's tint (arena_theme "cushion"); cream on the island.
	var cushion: Color = view.theme.get("cushion", Color("fff4e2")) if "theme" in view else Color("fff4e2")
	paint["shell"] = cushion
	_mount(view, node, "brick:soft", [["brick_soft", Transform3D.IDENTITY]], paint, false)
	return false

# Tests set this to see the phone's half-detail scenery on a computer.
static var light_parts := false

static func detail_name(view, name: String) -> String:
	# The half-detail copy of a scenery part (kit "lo_" parts) on a phone below the top profile.
	if (OS.has_feature("mobile") or light_parts) and not part("lo_" + name).is_empty():
		return "lo_" + name
	return name

static func prop(view, node: Node3D, key: String, parts: Array, paint: Dictionary) -> Array:
	# Arena furniture from the same kit (bumpers, goal posts), painted like the robots.
	var placed: Array = []
	for name in parts:
		placed.append([detail_name(view, name), Transform3D.IDENTITY])
	if not paint.has("wear"):
		paint["wear"] = 0.4
	return _mount(view, node, key, placed, paint)

static func _mount(view, parent: Node3D, key: String, placed: Array, paint: Dictionary, outline: bool = true) -> Array:
	var signature = ""
	for role in ["shell", "trim", "dark", "metal", "glow", "team", "rubber", "hazard", "label", "rust", "leaf", "leaf2", "cloud", "rock", "rock2", "grass", "turf"]:
		signature += Color(paint.get(role, Color.WHITE)).to_html(false)
	var inked = outline and ink()
	var meshes = merged(key + ":" + signature + (":ink" if inked else ""), placed, paint, inked)
	# Real shadows only from what stands by the court (robots, bricks, goal furniture).
	var casts = ArtStyle.shadows() and (not parent.is_inside_tree() or Vector2(parent.global_position.x, parent.global_position.z).length() < 18.0)
	var nodes: Array = []
	for role in meshes:
		var node = MeshInstance3D.new()
		node.mesh = meshes[role]
		node.name = "Robot_" + role
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if role == "outline":
			node.material_override = _outline(view)
			node.add_to_group(OUTLINE_GROUP)
			node.visible = view.quality_level > 0 or ArtStyle.ink()
		elif role == "glass":
			# Transparente: não faz sombra, e na silhueta às escuras não se desenha.
			node.material_override = _clear_material(preload("res://shaders/robot_bubble.gdshader"), "tint", String(paint.get("dome", "")))
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visible = not shadow_build
		elif role == "spark":
			# Eletricidade: é luz, não faz sombra. Os tambores do FAÍSCA novo só a mostram quando lhes batem.
			node.material_override = _clear_material(preload("res://shaders/robot_spark.gdshader"), "color", String(paint.get("spark", "")))
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visible = not shadow_build and not (parent is Floater and meshes.has("paint"))
		elif shadow_build:
			# Unlit: no highlight, no reflection gives the body away; only the vertex colours
			# (black and neon) are drawn.
			node.material_override = _shadow_material(role == "screen")
		elif role == "screen":
			var face = ShaderMaterial.new()
			face.shader = FACE
			node.material_override = face
		else:
			node.material_override = paint_material(view, paint.wear)
		parent.add_child(node)
		nodes.append(node)
	return nodes

static var _clear: Dictionary = {}

## O que não é tinta nem ecrã, um material por cor: o vidro de um capacete (o da ÓRBITA nova: vê-se o que está lá dentro e
## brilha nas bordas; "dome" na paleta) e a eletricidade (a crista e os raios do FAÍSCA novo; "spark").
static func _clear_material(shader: Shader, field: String, tone: String) -> ShaderMaterial:
	var key := field + tone
	if not _clear.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = shader
		if tone != "":
			mat.set_shader_parameter(field, Color(tone))
			if field == "color":
				mat.set_shader_parameter("hot", Color(tone).lerp(Color.WHITE, 0.72))
		_clear[key] = mat
	return _clear[key]

static var _shadow_materials: Dictionary = {}

static func _shadow_material(screen: bool) -> Material:
	if not _shadow_materials.has(screen):
		var mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = SHADOW_BLACK if screen else Color.WHITE
		mat.vertex_color_use_as_albedo = not screen
		_shadow_materials[screen] = mat
	return _shadow_materials[screen]

static func _joint(view, body: Node3D, joint_name: String, key: String, placed: Array, paint: Dictionary, below: bool, about := Vector3.INF) -> Node3D:
	# A jointed piece: mounted in body space, then its node moved to the pivot (the bottom of
	# a head, the top of an arm; or `about`, for a head that turns on itself inside its helmet)
	# and its meshes moved back, so rotating the node turns the piece about that joint.
	var joint = Node3D.new()
	joint.name = joint_name
	body.add_child(joint)
	if placed.is_empty():
		return joint
	var meshes = _mount(view, joint, key, placed, paint)
	var bounds := AABB()
	var first = true
	for node in meshes:
		if node is MeshInstance3D and node.mesh != null:
			var box: AABB = node.mesh.get_aabb()
			bounds = box if first else bounds.merge(box)
			first = false
	var centre = bounds.get_center()
	var pivot = Vector3(centre.x, bounds.position.y + bounds.size.y * 0.12, centre.z) if below else Vector3(centre.x, bounds.end.y - bounds.size.y * 0.12, centre.z)
	if about.is_finite():
		pivot = about
	joint.position = pivot
	for node in meshes:
		node.position -= pivot
	return joint

## O corpo em juntas dos robôs novos ("limbs" no rig): a bacia, as ombreiras, os braços, o antebraço e a mão esquerdos, cada
## um no seu nó e no seu pivô, para o animador (robot_motion.gd) os mexer. O tronco continua a ser o próprio corpo:
##   Pelvis · PadL · PadR · Arm/UpperR · Arm/UpperL/ForeL/HandL   (e, do rig, Arm/RForearm…)
## Parados, ficam exatamente como modelados; quem não os conhece continua a rodar a junta Arm inteira.
static func _build_limbs(view, body: Node3D, prefix: String, limbs: Dictionary, plan: Dictionary, paint: Dictionary) -> void:
	var at := func(joint: String) -> Vector3: return _vector(limbs[joint], Vector3.ZERO)
	var names: Dictionary = limbs.get("parts", {})
	var piece := func(parent: Node3D, node_name: String, part_name: String, pivot: Vector3, from: Vector3) -> Node3D:
		var node := Node3D.new()
		node.name = node_name
		parent.add_child(node)
		node.position = pivot - from
		if part_name != "":
			var kit: String = String(names.get(part_name, prefix + part_name))
			for mesh in _mount(view, node, plan.key + ":" + kit, [[kit, Transform3D.IDENTITY]], paint):
				mesh.position -= pivot
		return node
	var left: Vector3 = at.call("shoulder_l")
	var right: Vector3 = at.call("shoulder_r")
	piece.call(body, "Pelvis", "pelvis", at.call("waist"), Vector3.ZERO)
	piece.call(body, "PadL", "pad_l", left, Vector3.ZERO)
	piece.call(body, "PadR", "pad_r", right, Vector3.ZERO)
	var middle: Vector3 = (left + right) * 0.5
	var arms: Node3D = piece.call(body, "Arm", "", middle, Vector3.ZERO)
	piece.call(arms, "UpperR", "upper_r", right, middle)
	var upper: Node3D = piece.call(arms, "UpperL", "upper_l", left, middle)
	var fore: Node3D = piece.call(upper, "ForeL", "fore_l", at.call("elbow_l"), left)
	piece.call(fore, "HandL", "hand_l", at.call("wrist_l"), at.call("elbow_l"))
	body.set_meta("limbs", limbs)

## A transforming arm (rigs.json): one node per moving piece, on its pivot, under its parent (the
## Arm joint, another piece, the Gun or the Body itself: SALVO's missile pod sits on the shoulder,
## not on the arm); the barrel (Gun) rides on its piece through carry_gun. Posed at the rig's rest
## (the cannon out) until someone calls pose_rig.
static func _build_rig(view, body: Node3D, rig: Dictionary, plan: Dictionary, paint: Dictionary, gun: Node3D, placed_gun: Array, shoulder: Vector3) -> void:
	var arms: Node3D = body.get_node("Arm")
	var holders := {"Arm": arms, "Gun": gun, "Body": body}
	var pivots := {"Arm": arms.position, "Gun": Vector3.ZERO, "Body": Vector3.ZERO}
	if body.has_node("Head"):      # o disco do ECLIPSE novo paira entre os cornos e vira-se com a cabeça
		holders["Head"] = body.get_node("Head")
		pivots["Head"] = holders["Head"].position
	var limbs: Dictionary = body.get_meta("limbs", {})
	if not limbs.is_empty():       # o anel da ÓRBITA vai na bacia; a singularidade do ECLIPSE, por cima da mão esquerda
		for item in [["Pelvis", "Pelvis", "waist"], ["HandL", "Arm/UpperL/ForeL/HandL", "wrist_l"]]:
			holders[item[0]] = body.get_node(item[1])
			pivots[item[0]] = _vector(limbs[item[2]], Vector3.ZERO)
	var order: Array = []
	# Each piece follows a track: "deploy" (BIT and SALVO: hand to cannon, rests as the cannon),
	# "anchor" (GANCHO: cannon to anchor, rests as the cannon) or "volley" (SALVO's missile pod:
	# opens for the volley, rests shut); the body keeps each track's value.
	var rest_track := String(rig.get("track", "deploy"))
	var tracks: Array = [rest_track]
	for entry in rig.nodes:
		var track := String((entry as Dictionary).get("track", rest_track))
		if not tracks.has(track):
			tracks.append(track)
	body.set_meta("rig_tracks", tracks)
	for entry in rig.nodes:
		var e: Dictionary = entry
		var pivot: Vector3 = _vector(e.pivot, Vector3.ZERO)
		var parent_name := String(e.parent)
		if String(e.name) == "Gun":
			gun.set_meta("rig_track", String(e.get("track", "deploy")))
			for node in placed_gun:
				node.position += shoulder - pivot
			# A metralhadora rotativa (SALVO BLINDADO): os canos vão num Rotor no eixo do cano, que
			# carry_gun faz rodar a cada tiro; o próprio cano não roda (recua ao longo de si).
			if bool(plan.parts.get("gun_spin", false)):
				var rotor := Node3D.new()
				rotor.name = "Rotor"
				gun.add_child(rotor)
				for node in placed_gun:
					(node as Node).reparent(rotor, false)
			var flash: Node3D = gun.get_node_or_null("Flash")
			if flash != null:
				flash.position = plan.muzzle - pivot
			gun.set_meta("rig_keys", e.keys)
			gun.set_meta("rig_rest", pivot - pivots[parent_name])
			gun.set_meta("rig_parent", "Arm/" + parent_name)
			gun.set_meta("rig_axis", _vector(rig.get("barrel_dir", []), Vector3(0, 0, -1)))
			gun.set_meta("rig_kick", float(rig.get("kick", 1.0)))      # um cano curto recua menos
			if e.has("show"):
				gun.set_meta("rig_show", e.show)      # a minigun do ROSCA: a meio veem-se os canos soltos
			pivots["Gun"] = pivot
			continue
		var holder: Node3D = holders.get(parent_name)
		if holder == null:
			continue
		# O anel da ÓRBITA nova gira sozinho; os tambores do FAÍSCA novo flutuam; as asas do HÉLIO novo abrem-se; as
		# lâminas do ECLIPSE novo andam à volta de um anel de luz.
		var node: Node3D = Spinner.new() if e.has("spin") else Floater.new() if e.has("float") else Wings.new() if e.has("wing") else Shards.new() if e.has("shards") else Swinger.new() if e.has("swing") else Node3D.new()
		node.name = String(e.name)
		if e.has("spin"):
			node.axis = _vector(e.spin.slice(0, 3), Vector3.UP).normalized()
			node.speed = float(e.spin[3])
		holder.add_child(node)
		node.position = pivot - pivots[parent_name]
		if e.has("float"):
			node.setup(e.float)
		if e.has("swing"):
			node.setup(e.swing)
		if e.has("wing"):
			node.setup(e.wing)
		if e.has("shards"):
			node.setup(e.shards)
		if e.has("quill"):
			holder.hold(node, e.quill)
		if e.has("shard"):
			holder.hold(node, e.shard)
		# Um corrompido pode trocar uma peça do braço por outra no mesmo sítio ("rig_parts" no
		# parts_add do roster: o GANCHO NEGRO tem uma ponta de espada em vez do arpéu da boca).
		var piece_part: String = String(plan.parts.get("rig_parts", {}).get(String(e.part), String(e.part)))
		if piece_part != "":      # (um nó sem peça só leva os outros atrás: o meio das lâminas do ECLIPSE novo)
			for mesh in _mount(view, node, plan.key + ":" + piece_part, [[piece_part, Transform3D.IDENTITY]], paint):
				mesh.position -= pivot
		node.set_meta("rig_rest", node.position)
		node.set_meta("rig_keys", e.keys)
		node.set_meta("rig_track", String(e.get("track", "deploy")))
		if e.has("flow"):
			node.set_meta("rig_flow", true)      # passa pelas chaves do meio sem parar
		if e.has("show"):
			node.set_meta("rig_show", e.show)
		holders[node.name] = node
		pivots[node.name] = pivot
		if not ["spin", "float", "wing", "quill", "shards", "shard", "swing"].any(func(own): return e.has(own)):
			order.append(node)
	body.set_meta("rig", order)
	if bool(rig.get("twin", false)):
		_build_twin(body)
	if bool(rig.get("sheath", false)):
		body.set_meta("rig_sheath", true)       # a arma tira-se da bainha às costas (FAÍSCA)
	body.set_meta(rest_track, float(rig.get("rest", 1.0)))
	if tracks.has("volley"):
		body.set_meta("volley", 0.0)
		# Where the volley's missiles leave the pod (its rack raised), in the body's space.
		body.set_meta("pod_mouth", _vector(rig.get("pod_mouth", []), Vector3(0.5, 1.55, -0.3)))
	body.set_meta("screen_face", bool(rig.get("screen_face", false)))
	if rig.has("show_seconds"):
		body.set_meta("rig_show_seconds", float(rig.show_seconds))      # quanto dura a transformação no hangar
	if rig.has("viewmodel"):
		# O braço na 1.ª pessoa: o tamanho e quanto o cotovelo fica atrás da âncora (o SALVO novo).
		body.set_meta("rig_viewmodel", Vector2(float(rig.viewmodel[0]), float(rig.viewmodel[1])))
	# The anchor arm (GANCHO): where the chain leaves the forearm (the hawse) and where it holds
	# the anchor (its ring), as markers on those pieces; the barrel's axis and its reach.
	if rig.has("hawse") and holders.has(String(rig.get("hawse_node", ""))) and holders.has(String(rig.get("ring_node", ""))):
		var hawse := Node3D.new()
		hawse.name = "Hawse"
		var on: Node3D = holders[String(rig.hawse_node)]
		on.add_child(hawse)
		hawse.position = _vector(rig.hawse, Vector3.ZERO) - pivots[String(rig.hawse_node)]
		var ring := Node3D.new()
		ring.name = "Ring"
		var holder: Node3D = holders[String(rig.ring_node)]
		holder.add_child(ring)
		ring.position = _vector(rig.ring, Vector3.ZERO) - pivots[String(rig.ring_node)]
		body.set_meta("rig_hawse", String(body.get_path_to(hawse)))
		body.set_meta("rig_axis_local", _vector(rig.get("barrel_dir", []), Vector3(0, 0, -1)))
		body.set_meta("rig_crown", float(rig.get("crown", 0.35)))
	if tracks.has("anchor") and rest_track != "anchor":
		# O GANCHO novo já tem a âncora na mão ("deploy"); esta pista é a folga que lhe dá antes de a lançar.
		body.set_meta("anchor", 0.0)
	pose_rig(body, float(rig.get("rest", 1.0)))

## SALVO's missile pod (the rig's "volley" track): the lid swings open and the rack rises for a
## volley, and they close again `hold` seconds after the last missile. Every missile calls this,
## so the pod stays open while they keep leaving. Robots without a pod are left alone.
static func open_pod(body: Node3D, hold: float = 0.9) -> void:
	if body == null or not body.is_inside_tree() or not (body.get_meta("rig_tracks", []) as Array).has("volley"):
		return
	if body.has_meta("pod_tween"):
		var old = body.get_meta("pod_tween")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	var now: float = float(body.get_meta("volley", 0.0))
	var tween := body.create_tween()
	tween.tween_method(func(v: float) -> void: body.set_meta("volley", v), now, 1.0, 0.3 * (1.0 - now))
	tween.tween_interval(hold)
	tween.tween_method(func(v: float) -> void: body.set_meta("volley", v), 1.0, 0.0, 0.45)
	body.set_meta("pod_tween", tween)

## Poses a transforming arm at `t` (0 = hand, 1 = cannon): every piece to its keyed offset and
## turn. The barrel follows in carry_gun (call this first). Also works on a copy of the pieces
## (the first-person view) given the list of nodes.
static func pose_rig(body: Node3D, t: float, nodes = null) -> void:
	if nodes == null and not body.has_meta("rig"):
		return
	var order = nodes if nodes != null else body.get_meta("rig")
	for node in order:
		var n: Node3D = node
		# `t` is the hand-to-cannon track (BIT); a piece on another track (GANCHO's anchor) reads
		# its own value from the body.
		var track := String(n.get_meta("rig_track", "deploy"))
		var at: float = t if track == "deploy" else float(body.get_meta(track, 0.0))
		var oq: Array = sample_rig(n.get_meta("rig_keys"), at, n.has_meta("rig_flow"))
		n.transform = Transform3D(Basis(oq[1]).scaled(Vector3.ONE * oq[2]), (n.get_meta("rig_rest") as Vector3) + oq[0])
		if n.has_meta("rig_show"):
			var show: Array = n.get_meta("rig_show")
			n.visible = at >= float(show[0]) and at < float(show[1])

## Where a rig piece (or the barrel) is on its track: the body keeps one value per track.
static func track_t(body: Node3D, node: Node) -> float:
	var track := String(node.get_meta("rig_track", "deploy"))
	return float(body.get_meta(track, 1.0 if track == "deploy" else 0.0))

## [offset, rotation, size] of a rig piece at `t`: eased between its keys ([t, [x, y, z], [qx, qy, qz, qw]], plus a
## size for a piece that grows on its way). `flow`: it goes through the keys in between without stopping.
static func sample_rig(keys: Array, t: float, flow: bool = false) -> Array:
	var first: Array = keys[0]
	if t <= float(first[0]):
		return [_v3(first[1]), _quat(first[2]), _size(first)]
	var last: Array = keys[keys.size() - 1]
	if t >= float(last[0]):             # (quase sempre: a arma pronta)
		return [_v3(last[1]), _quat(last[2]), _size(last)]
	for i in range(keys.size() - 1):
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if t <= float(b[0]):
			var x: float = clampf((t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001), 0.0, 1.0)
			if flow and keys.size() > 2:
				x = x * x if i == 0 else x * (2.0 - x) if i == keys.size() - 2 else x
			else:
				x = x * x * (3.0 - 2.0 * x)
			var qa: Quaternion = _quat(a[2])
			var qb: Quaternion = _quat(b[2])
			if qa.dot(qb) < 0.0:
				qb = -qb
			return [_v3(a[1]).lerp(_v3(b[1]), x), qa.slerp(qb, x), lerpf(_size(a), _size(b), x)]
	return [_v3(last[1]), _quat(last[2]), _size(last)]

static func _size(k: Array) -> float:
	return float(k[3]) if k.size() > 3 else 1.0

static func _v3(v: Array) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2]))

static func _quat(v: Array) -> Quaternion:
	return Quaternion(float(v[0]), float(v[1]), float(v[2]), float(v[3])).normalized()

static func _holds_gun(arms: Node3D, gun: Node3D, barrel: Array) -> bool:
	# Does the arms' piece hold the barrel's housing? It does when the back of the barrel (where
	# it goes into the forearm) lies inside the arms' bounds.
	var reach := AABB()
	var first = true
	for node in arms.get_children():
		if node is MeshInstance3D and node.mesh != null:
			var box: AABB = arms.transform * node.transform * node.mesh.get_aabb()
			reach = box if first else reach.merge(box)
			first = false
	if first or barrel.is_empty():
		return false
	var bounds := AABB()
	first = true
	for node in barrel:
		if node is MeshInstance3D and node.mesh != null:
			var box: AABB = node.transform * node.mesh.get_aabb()
			bounds = box if first else bounds.merge(box)
			first = false
	var back: Vector3 = gun.transform * Vector3(bounds.get_center().x, bounds.get_center().y, bounds.end.z)
	return reach.grow(0.06).has_point(back)

static func carry_gun(body: Node3D) -> void:
	_carry_gun(body)
	if body.has_meta("twin"):
		sync_twin(body)

## O BROTO arma os dois braços: o esquerdo passa a ser o espelho do direito (braço, antebraço e cano), e o dele, com a
## flor na mão, volta quando a arma recolhe. Copiam-se aqui os nós do direito; sync_twin põe-nos no sítio a cada pose.
static func _build_twin(body: Node3D) -> void:
	var arms: Node3D = body.get_node("Arm")
	var pairs: Array = []
	var roots: Array = []
	for original in [arms.get_node_or_null("UpperR"), arms.get_node_or_null("RForearm"), body.get_node_or_null("Gun")]:
		if original == null:
			return
		var copy: Node3D = original.duplicate()
		copy.name = String(original.name) + "Twin"
		original.get_parent().add_child(copy)
		copy.visible = false
		roots.append([original, copy])
		_twin_pairs(original, copy, pairs)
	body.set_meta("twin", {"roots": roots, "pairs": pairs})

static func _twin_pairs(original: Node, copy: Node, pairs: Array) -> void:
	for i in mini(original.get_child_count(), copy.get_child_count()):
		var child: Node = original.get_child(i)
		if child is Node3D:
			pairs.append([child, copy.get_child(i)])
		_twin_pairs(child, copy.get_child(i), pairs)

static func sync_twin(body: Node3D) -> void:
	var twin: Dictionary = body.get_meta("twin")
	var on: bool = float(body.get_meta("deploy", 1.0)) > 0.012
	var arms: Node3D = body.get_node("Arm")
	var mirror := Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	for pair in twin.roots:
		var original: Node3D = pair[0]
		var copy: Node3D = pair[1]
		copy.visible = on and original.visible
		if on:
			# Espelho no plano de simetria do corpo, visto do sítio onde o nó está pendurado.
			var at: Transform3D = arms.transform if original.get_parent() == arms else Transform3D.IDENTITY
			copy.transform = at.affine_inverse() * mirror * at * original.transform
	if on:
		for pair in twin.pairs:
			(pair[1] as Node3D).transform = (pair[0] as Node3D).transform
			(pair[1] as Node3D).visible = (pair[0] as Node3D).visible
	var left: Node3D = arms.get_node_or_null("UpperL")
	if left != null:
		left.visible = not on
	var pad: Node3D = body.get_node_or_null("PadL")
	var other: Node3D = body.get_node_or_null("PadR")
	if on and pad != null and other != null:
		pad.basis = mirror.basis * other.basis * mirror.basis

static func _carry_gun(body: Node3D) -> void:
	# Puts the barrel where its housing is: on the arms (Arm joint) when they hold it, else at
	# its rest on the shoulder; then slides it back along itself by the recoil ("kick" meta).
	# Call after posing the arms. The barrel never turns on its own.
	var gun: Node3D = body.get_node_or_null("Gun")
	if gun == null:
		return
	_spin_rotor(gun)
	var slide := Transform3D(Basis.IDENTITY, Vector3(0, 0, float(gun.get_meta("kick", 0.0))))
	var arms: Node3D = body.get_node_or_null("Arm")
	if gun.has_meta("rig_keys") and arms != null:
		# A transforming arm: the barrel rides on its piece (the forearm), keyed by the same t,
		# and recoils along itself.
		var piece: Node3D = body.get_node_or_null(String(gun.get_meta("rig_parent")))
		if piece != null:
			var track := String(gun.get_meta("rig_track", "deploy"))
			var oq: Array = sample_rig(gun.get_meta("rig_keys"), float(body.get_meta(track, 1.0 if track == "deploy" else 0.0)))
			var kick := Transform3D(Basis.IDENTITY, -(gun.get_meta("rig_axis") as Vector3) * float(gun.get_meta("kick", 0.0)) * float(gun.get_meta("rig_kick", 1.0)))
			gun.transform = arms.transform * piece.transform * Transform3D(Basis(oq[1]), (gun.get_meta("rig_rest") as Vector3) + oq[0]) * kick
			show_gun(gun, track_t(body, gun))
			return
	if arms != null and gun.has_meta("arm_rest"):
		gun.transform = arms.transform * (gun.get_meta("arm_rest") as Transform3D) * slide
	else:
		gun.transform = Transform3D(Basis.IDENTITY, gun.get_meta("rest", gun.position)) * slide

## A barrel drawn only while the arm is ready (ROSCA's cluster; its loose barrels show the rest of
## the way): its meshes on or off, the flash left alone.
static func show_gun(gun: Node3D, t: float) -> void:
	if not gun.has_meta("rig_show"):
		return
	var show: Array = gun.get_meta("rig_show")
	var on: bool = t >= float(show[0]) and t < float(show[1])
	for child in gun.get_children():
		if child is Node3D and child.name != "Flash":
			(child as Node3D).visible = on

## The rotary gun's barrels (SALVO BLINDADO's "Rotor"): they spin up on every shot (the "kick"
## meta) and run down about a second after the last one, around the barrel's axis. The time step
## comes from a clock kept on the gun, so every caller of carry_gun turns them without passing dt.
const ROTOR_SPEED := 22.0

static func _spin_rotor(gun: Node3D) -> void:
	var rotor: Node3D = gun.get_node_or_null("Rotor")
	if rotor == null:
		return
	var now: int = Time.get_ticks_usec()
	var dt: float = clampf(float(now - int(gun.get_meta("rotor_clock", now))) / 1000000.0, 0.0, 0.1)
	gun.set_meta("rotor_clock", now)
	var speed: float = float(gun.get_meta("rotor_speed", 0.0))
	speed = 1.0 if float(gun.get_meta("kick", 0.0)) > 0.002 else maxf(0.0, speed - dt * 1.1)
	gun.set_meta("rotor_speed", speed)
	var angle: float = fmod(float(gun.get_meta("rotor_angle", 0.0)) + speed * ROTOR_SPEED * dt, TAU)
	gun.set_meta("rotor_angle", angle)
	var axis: Vector3 = (gun.get_meta("rig_axis", Vector3(0, 0, -1)) as Vector3).normalized()
	rotor.transform = Transform3D(Basis(axis, angle), Vector3.ZERO)

static func _face(body: Node3D) -> ShaderMaterial:
	var screen: MeshInstance3D = body.get_node_or_null("Head/Robot_screen")
	if screen == null:
		screen = body.get_node_or_null("Robot_screen")
	# A silhouette's screen is plain black: its face settings go to a throwaway material.
	if screen != null and screen.material_override is ShaderMaterial:
		return screen.material_override
	return ShaderMaterial.new()

static func set_mood(body: Node3D, mood: int) -> void:
	# 0 calm, 1 happy, 2 dizzy, 3 angry. Cheap to call every frame: only writes on change.
	if body.get_meta("robot_mood", 0) == mood:
		return
	body.set_meta("robot_mood", mood)
	_face(body).set_shader_parameter("mood", mood)

static func paint_material(view, wear: float = 0.4) -> ShaderMaterial:
	# One material for every robot, brick and prop with the same wear: colours live in the
	# vertices, so the whole cast shares a handful of materials.
	var key = "robot:paint:%.2f" % wear
	if view.materials.has(key):
		return view.materials[key]
	var mat = ShaderMaterial.new()
	mat.set_meta("robot_paint", true)
	mat.set_shader_parameter("wear", wear)
	mat.shader = _paint_shader(view.quality_level)
	mat.set_shader_parameter("surface_grain", preload("res://art/materials/alloy_roughness.png"))
	mat.set_shader_parameter("surface_detail", 1.0 if view.quality_level == 2 else 0.0)
	if "theme" in view and view.theme.has("sky_low"):
		# Far scenery fades into the world's own air.
		var air: Color = Color(view.theme.sky_mid).lerp(view.theme.sky_low, 0.55).srgb_to_linear()
		mat.set_shader_parameter("haze", Vector3(air.r, air.g, air.b))
	if "theme" in view and view.theme.has("ambient"):
		# A night world (dawn, dusk, midnight; arena_view turns its reflections off) has no bright
		# studio for the metal to mirror: it keeps a little of it.
		mat.set_shader_parameter("studio_reflection", 0.3)
	if "key_light" in view and is_instance_valid(view.key_light):
		# The painted scenery takes its light and shade from the world's sun.
		mat.set_shader_parameter("sun_dir", view.key_light.transform.basis.z.normalized())
	view.materials[key] = mat
	return mat

static func _paint_shader(level: int) -> Shader:
	if ArtStyle.paint_shader() != null:
		return ArtStyle.paint_shader()
	return PAINT_LOW if level == 0 else PAINT

static func _outline(view) -> ShaderMaterial:
	if not view.materials.has("robot:outline"):
		var mat = ShaderMaterial.new()
		mat.shader = OUTLINE
		if ArtStyle.ink():
			# The comic line: a touch thicker and nearly black.
			mat.set_shader_parameter("width", 0.02)
			mat.set_shader_parameter("ink", Color(0.035, 0.03, 0.05))
		view.materials["robot:outline"] = mat
	return view.materials["robot:outline"]

static func set_quality(view, level: int) -> void:
	# Leve drops per-light shading and the ink hulls; the other profiles restore both.
	for mat in view.materials.values():
		if mat is ShaderMaterial and mat.get_meta("robot_paint", false):
			mat.shader = _paint_shader(level)
			mat.set_shader_parameter("surface_detail", 1.0 if level == 2 else 0.0)
	if view.is_inside_tree():
		for node in view.get_tree().get_nodes_in_group(OUTLINE_GROUP):
			node.visible = level > 0 or ArtStyle.ink()
