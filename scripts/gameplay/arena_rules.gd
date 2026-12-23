extends RefCounted
## Authoritative, renderer-independent simulation. World Vector2 maps to X/Z.
const MAP_SCALE = 1.24
# The tall arena's half width. Narrow enough that the field fills a phone screen held
# upright instead of sitting in a band across the middle of it.
const TOWER_HALF_WIDTH = 5.3
# A map marked "tall" is the same map with its sides brought in: the walls, the bricks, the
# bumpers and the moving obstacles all pull towards the middle by this much, so the field
# comes out the shape of a phone held upright instead of a band across the middle of it.
# Everything scales together, so the arena keeps its character — only its proportions change.
const TALL_NARROW = 0.84
const HALF_WIDTH = 6.0 * MAP_SCALE
const BASE_HALF_LENGTH = 6.93 * MAP_SCALE
# The field's half length. A map may stretch it ("stretch" in its layout); the arena being
# played sets it, and the renderer and the rules read the same value.
static var HALF_LENGTH: float = BASE_HALF_LENGTH

# Every arena is this much longer than the original field (the size the test arena
# proved), unless its layout says otherwise.
const DEFAULT_STRETCH = 1.35

static func apply_stretch(layout: Dictionary) -> void:
	HALF_LENGTH = BASE_HALF_LENGTH * float(layout.get("stretch", DEFAULT_STRETCH))
const GOAL_RADIUS = 1.65
# The pilot's rail is an ellipse, not a circle: wide across the arena and shallow into it.
# A circle of radius 2.6 could never put the pilot further than 2.6 from the middle, no
# matter how roomy the arena was — the reach was capped by the rail itself, not by the map.
const TRACK_RADIUS = 2.6
const TRACK_WIDTH = 4.6
# The whole arc: how far along it a pilot walks from its middle to either end. Every ring
# in RINGS has a back wide enough to give all of it; an outline that has not gives a shorter
# walk, measured against its own walls in set_map.
const TRACK_LIMIT = 1.25
const TRACK_LIMIT_MIN = 0.6
const TRACK_CLEARANCE = 0.52
# Aim assist: how far (radians) a shot may be nudged to line up with a brick or with the
# middle of an accelerator.
const ASSIST_ANGLE = 0.022
const SPEED = 5.0
const BALL_SPEED = 15.5
const FIRE_INTERVAL = 0.42
# Tap to shoot: a shot per tap, as fast as the fingers go (the automatic gun keeps its pace).
const TAP_INTERVAL = 0.14
const PLAYER_LIVES = 5
const STUN_SECONDS = 0.5
# Where the gun points along the arc: straight down the field in the middle, opening to 55
# degrees at either end, so walking the arc from end to end sweeps everything - the rival's
# bricks in the middle of it, then the side wall from the far corner to the one beside the
# pilot, accelerators included. It opens slowly over the bricks, where a shot has to be
# placed, and quickly towards the ends. In degrees: the straight, the cubed and the
# fifth-power shares of the way along the arc. The curve is strictly increasing: a facing
# that turned back on itself would leave two places on the arc aiming the same way, and
# every solver in here, the AI included, would have nothing to converge on.
const AIM_SWEEP = Vector3(14.0, 24.0, 17.0)
## A generous default keeps the arena readable: obstacles create interesting
## ricochets without closing the player's firing lanes.
const OBSTACLE_RADIUS = 0.46
const OBSTACLE_TRAVEL = 2.15 * MAP_SCALE
const OBSTACLE_FREQUENCY = 0.62
const WIN_SCORE = 2
# Five rows to a bank, five bricks each: every wall in the game is five deep now, so a
# lane opened in the front of one still has four more behind it.
const BRICK_ROWS = [5, 5, 5, 5, 5]
const BRICK_COUNT = 50
const BRICK_LIVES = 3
const BRICK_EXTENT = Vector2(0.27, 0.14)
const BOOST_SPEED = 1.65
const BOOST_DAMAGE = 2
# The accelerators are flat pads set in the side walls: half of one's length, and how far
# apart they stand on an outline that does not say (RING_BOOSTS).
const BOOST_HALF = 1.10
const BOOST_RAIL_SPACING = 3.4
const BALL_RADIUS = 0.14
const Powers = preload("res://scripts/gameplay/powers.gd")
# Each pilot carries three powers (see Powers.CATALOG): two from the kit and, later, the
# skin's ultimate. The empty third slot is simply never ready.
const POWER_SLOTS = 3
const GHOST_SECONDS = 8.0
const LASER_SECONDS = 3.0
# The beam bites twice a second, so a full brick falls after two touches.
const LASER_TICK = 0.5
const LASER_DAMAGE = 2
const LASER_WIDTH = 0.22
# The lance folds off the walls like a shot does, so a corner of the arena can be reached
# from the other side of it.
# The laser runs straight: no fold off the walls.
const LASER_BOUNCES = 0
const REBUILD_BRICKS = 7
const MIRROR_SECONDS = 4.5
# Walls rise in front of the bricks they defend: one per bank of the current layout,
# a step towards the middle of the arena, split in two when a bank is wide enough that a
# single slab would seal it off completely.
const WALLS_SECONDS = 6.5
const WALL_CLEARANCE = 0.85
const WALL_OVERHANG = 0.12
const WALL_GROUP_GAP = 1.15
const WALL_MAX_SPAN = 3.2
const WALL_SPLIT_GAP = 0.9
# The shock pulse: every ball is swept off the field, the rival is left stunned and the
# moving bumpers seize up for as long as the pilot does.
const STUN_POWER_SECONDS = 4.5
# Ultimates. Every one of them glows for two seconds before it goes off, so both sides
# can see it coming.
const ULTIMATE_WINDUP = 2.0
# Sun ray: a thick beam, wide enough for four bricks of a row, that carries on past the
# arena. It bites three times.
const SUN_RAY_SECONDS = 1.5
const SUN_RAY_TICK = 0.5
const SUN_RAY_DAMAGE = 2
const SUN_RAY_HALF_WIDTH = 1.35
# BIT DE ELITE's ray, taught by HÉLIO: the sun ray's own length and bites, drawn two bricks
# wide, and in every row it crosses it takes the two bricks closest to its line - never
# the whole band of five the original swallows.
const SUN_BEAM_SECONDS = SUN_RAY_SECONDS
const SUN_BEAM_HALF_WIDTH = 0.72
const SUN_BEAM_PER_ROW = 2
# Meteors and lightning fall on the far half, never on the caster's own bricks.
const METEOR_SECONDS = 1.0
const METEOR_COUNT = 14
const METEOR_DAMAGE = 1
const METEOR_RADIUS = 0.38
const THUNDER_SECONDS = 2.0
const THUNDER_COUNT = 8
const THUNDER_DAMAGE = 2
const THUNDER_RADIUS = 0.42
# Singularity: the pilot becomes the epicentre. Every shot in flight loses its course and
# crawls into the core; when the core lets go it is one wall of force, not a fan of rounds.
const SINGULARITY_PULL = 1.5
const SINGULARITY_SWALLOW = 0.55
const SINGULARITY_SLOW = 0.22
const SINGULARITY_HOLD = 44
# Three waves come in out of the sky and sweep the arena, each one reaching further in;
# a shot is only caught once its wave has washed over it.
const SINGULARITY_WAVES = 2
const SINGULARITY_REACH = 18.0
# Sentries: two little gun platforms left standing in the middle of the ring. They fire by
# themselves, take the open goal when they can see it, and the rival has to shoot them down
# — they carry the same five lives a pilot does, and any loose ball can hurt them.
# Rosca's sentries are miniguns bolted to the floor: tough enough to keep firing a while.
const TURRET_LIVES = 5
const TURRET_RADIUS = 0.42
const TURRET_DAMAGE = 2
# Deliberately slower than a pilot's gun: two of them at the normal rate took the rival's
# whole wall down in thirteen seconds.
const TURRET_INTERVAL = FIRE_INTERVAL * 2.2
const TURRET_SPOTS = [Vector2(-3.1, 0.0), Vector2(3.1, 0.0)]
# Bloom heals two lives, and a brick already whole grows past the usual three.
const BLOOM_HEAL = 2
# The second shelf of the shop: six to attack and four to defend, each an answer to
# something (an ultimate, a buff, a pilot) or half of a combination.
const SNIPER_SPEED = 2.1
const SNIPER_DAMAGE = 3
const SNIPER_STUN = 1.2
const CLUSTER_SHARDS = 6
const CLUSTER_SPEED = 0.8
const DRAIN_STEAL = 4
const RICOCHET_EXTRA = 4
const EMP_DELAY = 5.0
const MORTAR_FLIGHT = 0.9
const MORTAR_RADIUS = 1.05
const MORTAR_DAMAGE = 2
const DOME_SECONDS = 6.0
const SLOW_SECONDS = 6.0
const SLOW_FACTOR = 0.5
const SPONGE_SECONDS = 5.0
const IMMUNE_SECONDS = 6.0
const BRICK_MAX_LIVES = 5
const EXPLOSION_RADIUS = 1.65
const EXPLOSION_DAMAGE = 2
# A single stream: ten rounds, one behind the other, at one round every six physics
# frames (0.1 s). RAPID_SECONDS is exactly ten of those.
const RAPID_INTERVAL = 0.09
const RAPID_ROUNDS = 10
const RAPID_SECONDS = 1.0
const AIR_PELLETS = 5
const AIR_DAMAGE = 2
const AIR_SPREAD = 0.72
const MAX_BALLS = 128
const BALL_FIELDS = 13
# Basic, explosive, rapid, air, sniper, cluster, ricochet and cluster fragment.
const PROJECTILE_KINDS = 8
const TURRET_FIELDS = 8
# Sobrecarga, the starter pilot's ultimate: for a few seconds the gauntlet hands out
# turbocharged rounds by itself, twice as fast as usual.
const SURGE_SECONDS = 6.0
const SURGE_INTERVAL = FIRE_INTERVAL * 0.5
# Rajada do Farol: the lantern fires the fan five times over instead of once, so the wave
# keeps coming while the pilot walks the arc.
const VOLLEY_WAVES = 5
const VOLLEY_SECONDS = 1.1
# Each pellet bites for one and not for two like the ability's do. Five waves of the full
# Leque came to 44 of wall damage on the standard wall, which would put the second boss of
# the campaign above the ninth; at one apiece it lands at 22, where a level 2 belongs.
const VOLLEY_DAMAGE = 1
# Salvo's missile barrage: four rockets out of the shoulder pod, one after another, each
# coming down somewhere on the rival's wall and blasting a small area.
const MISSILE_COUNT = 4
const MISSILE_GAP = 0.28
const MISSILE_FLIGHT = 0.75
const MISSILE_DAMAGE = 2
const MISSILE_RADIUS = 0.62
# Magnus's bazooka: the arm turns into a rocket tube, one rocket down the aim that bursts
# over a wide area on the first thing it meets.
const BAZOOKA_WINDUP = 0.45
const BAZOOKA_SPEED = 16.0
const BAZOOKA_DAMAGE = 2
const BAZOOKA_RADIUS = 3.0
# Couraca de cristal: for seven seconds the miner's wall is plated, and every blow that
# lands on it loses a life on the way in. An ordinary round stops doing anything at all, a
# turbocharged one bites once instead of twice.
const PLATING_SECONDS = 7.0
const PLATING_SOAK = 1
# The shock wave the vortex lets go with: it crosses the arena and keeps going past it.
# The front row takes the worst of it and the rows behind are sheltered by the ones ahead.
# As heavy as the sun ray, which bites a lane of bricks three times for two: the front two
# rows are broken, everything behind is struck.
const SHOCK_FRONT = 6
const SHOCK_SECOND = 4
const SHOCK_REST = 1
const SHOCK_PLAYER = 3
# A pilot caught by an ultimate is knocked out of the fight for a moment. Two seconds is
# long enough to be felt - no walking, no firing, no kit - and short enough that it is a
# blow and not a sentence.
const ULTIMATE_STUN = 2.0
# Depths this close together count as the same row of the wall.
const SHOCK_ROW = 0.2
# Every shield, barrier and guard - Cúpula, Muralha, Espelho, Esponja, Imune, the Couraça
# ultimate and the bosses' Barreira - takes 45% of what an ultimate throws at its side,
# at the wall and at the pilot alike.
const SHIELD_ABSORB = 0.45
# Pilhagem: how long the two walls spend crossing over in the air before they land.
const PLUNDER_SWAP = 1.15
# Solda: one life back on every brick of yours that has taken a hit. It never raises the
# dead - that is what the Reconstrucao is for - so it is the cheap patch, not the rescue.
const WELD_HEAL = 1
# Gelo: the rival walks at half pace and fires half as often while the frost holds.
const FREEZE_SECONDS = 5.0
const FREEZE_WALK = 0.45
const FREEZE_FIRE = 2.0
# Iman: your rounds bend towards whichever enemy brick is nearest to their heading, hard
# enough to save a shot that would have grazed and never enough to shoot for you.
const MAGNET_SECONDS = 7.0
const MAGNET_TURN = 2.2
const MAGNET_REACH = 4.5
# Perfurante: a round that breaks a brick carries on through it instead of stopping.
const PIERCE_SECONDS = 6.0
# Espinhos: while they are out, every enemy round that breaks against your wall costs the
# pilot that fired it a life of its own.
const THORNS_SECONDS = 8.0
const THORNS_BITE = 1
# How many numbers each side's power state takes in a network packet.
const POWER_FIELDS = 28
# A shot ends on a target or after MAX_BOUNCES ricochets: walls, shields, boosters,
# barriers and bumpers all reflect it. This lifetime is only a safety net for a shot caught in a repeating path
# that would otherwise bounce for the rest of the match.
const BALL_LIFE = 12.0
# A shot survives three ricochets; the fourth surface swallows it, so the arena never
# fills up with balls looping forever.
const MAX_BOUNCES = 3
const PERIMETER_RADIUS = 0.28 # Half of the visible 0.56-wide arena wall.
# AI difficulty: extra pause after each shot, movement speed, whether it dodges and how
# long it waits between powers. The default (index 2, DIFÍCIL) is the full-strength
# planner used by the AI tests.
const AI_LEVELS = [
	{"fire_gap": 1.8, "move": 0.45, "dodge": false, "power_gap": 8.0, "ultimate_wait": 20.0, "charge_tick": 2.4, "ultimate_gap": 30.0, "ultimate_rate": 1.0},
	{"fire_gap": 0.30, "move": 0.88, "dodge": true, "power_gap": 1.0, "ultimate_wait": 5.0, "charge_tick": 0.85, "ultimate_gap": 12.0, "ultimate_rate": 2.0},
	{"fire_gap": 0.0, "move": 1.0, "dodge": true, "power_gap": 0.5, "ultimate_wait": 2.5, "charge_tick": 0.55, "ultimate_gap": 9.0, "ultimate_rate": 2.0, "boosts": true},
]
const AI_POWER_GAP = 5.0
const WALLS = [Vector2(0, -BASE_HALF_LENGTH), Vector2(HALF_WIDTH, -BASE_HALF_LENGTH / 2), Vector2(HALF_WIDTH, BASE_HALF_LENGTH / 2), Vector2(0, BASE_HALF_LENGTH), Vector2(-HALF_WIDTH, BASE_HALF_LENGTH / 2), Vector2(-HALF_WIDTH, -BASE_HALF_LENGTH / 2)]
# Inner rounded walls: half thickness of the visible barrier.
const BARRIER_RADIUS = 0.16

var players: Array = []
var bricks: Array = []
var balls: Array = []
var obstacles: Array = []
var obstacle_time = 0.0
# While this runs, the moving bumpers are frozen where they stand (shock pulse).
var obstacle_stun = 0.0
# The match clock on the scoreboard: it runs only while the ball is in play.
var match_clock = 0.0
var scores: Array = [0, 0]
var phase = "countdown"
var timer = 2.5
var winner = -1
var next_id = 0
var events: Array = []
# True while an ultimate is striking the wall, so a dome can take the blow.
var ultimate_blow = false
var elapsed = 0.0
var ai_target_angle = 0.0
var ai_next_scan = 0.0
var ai_scan_index = 0
var ai_scan_budget = 4.0
var ai_best_score = -INF
var ai_next_fire_check = 0.0
var ai_next_power = 0.0
var ai_next_decision = 0.0
var ai_charge_time = 0.0
var ai_charge_steps = 0
var ai_next_ultimate = 0.0
var ai_level = 2
# Campaign levels pass their own AI pace; empty uses AI_LEVELS[ai_level].
var ai_profile: Dictionary = {}
# Aim assist for the human pilot: team 0 in PvE, both sides never in PvP.
var assist_team = -1
# Arena layout. Goals and pilot arcs never move, so rules, AI and network code stay
# shared; maps change the outline, boosters, obstacles, barriers and brick layout.
var map: Dictionary = {}
var walls: Array = WALLS.duplicate()
# This map's accelerators: {"p": on the wall, "n": its inward normal, "along": its direction}.
var boost_pads: Array = []
var turrets: Array = []
var track_limit: float = TRACK_LIMIT
# How many lives each brick of this arena starts with; boss rounds ask for more.
var brick_lives: int = BRICK_LIVES
var barriers: Array = []
# This map's obstacle specifications, already narrowed if the map asked to be tall.
var obstacle_specs: Array = []
# True while the two walls are crossing over, so they are put back down exactly once.
var carrying = false
# How wide a brick is on this map. A tall arena pulls its sides in, and the bricks come in
# with it: left at full width they would overlap each other and push past the new walls.
var brick_extent: Vector2 = BRICK_EXTENT
# Where each team's defensive walls stand on this map (see team_walls).
var wall_slabs: Array = [[], []]
var powers: Array = []
# The three power ids each team took into the match, in button order.
var loadouts: Array = [Powers.STARTER_KIT.duplicate(), Powers.STARTER_KIT.duplicate()]
var power_rng = RandomNumberGenerator.new()
var cached_firing_angles: Dictionary = {}
# How many ricochets a shot survives on this map (the 3 v 3 arena lives on them).
var max_bounces: int = MAX_BOUNCES
# 3 contra 3 ("squad" maps): each side fields three pilots. Pilots 0 and 1 are the two
# leaders on the arc round the goal (the index is the team, as everywhere else in here);
# 2..5 are the wingmen on the flank rails, team = index % 2, rail = (index - 2) / 2.
var squad: bool = false
# The bricks by 1 m cell, on the squad map: with 600 of them a shot only looks at its own
# neighbourhood instead of the whole wall, live and in the AI's forecasts alike.
var brick_grid: Dictionary = {}
# The wingmen's kits (pilots 2..5): two abilities and the ultimate of the robot each wears.
# Which pilot cast each team's running power: its effects come from that robot (a leader
# is its team's index, a 3 v 3 wingman past that). `acting`: the pilot firing right now.
var caster: Array = [0, 1]
var acting: int = -1
var squad_kits: Array = [["blast", "walls", "meteors"], ["rapid", "mirror", "bloom"], ["air", "weld", "plating"], ["blast", "freeze", "singularity"]]
var grid_low := Vector2.ZERO
var grid_high := Vector2.ZERO
# Where each obstacle's path is centred and how far from there it can reach a shot (path,
# radius and the shot's own radius): a shot nowhere near that circle skips the bumper
# without working out where it is.
var obstacle_home := PackedVector2Array()
var obstacle_reach := PackedFloat32Array()

func _init() -> void:
	set_map(default_map())

static func default_map() -> Dictionary:
	return {
		"id": "aurora", "outline": "estadio", "boosters": true, "bricks": "banks", "barriers": [],
		"obstacles": [
			{"kind": "slide", "center": Vector2(0, -1.25), "axis": Vector2.RIGHT, "travel": OBSTACLE_TRAVEL, "frequency": OBSTACLE_FREQUENCY, "phase": 0.0},
			{"kind": "slide", "center": Vector2(0, 1.25), "axis": Vector2.RIGHT, "travel": OBSTACLE_TRAVEL, "frequency": OBSTACLE_FREQUENCY, "phase": PI},
		],
	}

static func tower_map() -> Dictionary:
	return {
		"id": "torre", "name": "Torre Aurora", "outline": "estadio", "boosters": true, "bricks": "torre", "barriers": [], "lean": true,
		"obstacles": [
			{"kind": "slide", "center": Vector2(0, -2.6), "axis": Vector2.RIGHT, "travel": 2.4, "frequency": 0.55, "phase": 0.0, "radius": 0.42},
			{"kind": "slide", "center": Vector2(0, 2.6), "axis": Vector2.RIGHT, "travel": 2.4, "frequency": 0.55, "phase": PI, "radius": 0.42},
		],
	}

static func quick_map(world: String) -> Dictionary:
	# Quick play in the world chosen before the match: the tower layout, dressed as that world
	# (arena_theme.gd maps the id to it) and in a ring of its own. The sky keeps the original
	# "torre" id.
	var layout = tower_map()
	if world != "aurora":
		layout.id = "torre_" + world
	layout.outline = QUICK_RINGS.get(world, layout.outline)
	return layout

const QUICK_RINGS = {
	"terra": "barril", "oceano": "oval", "orbita": "losango", "cidade": "coliseu", "jardim": "torre",
	"cidade_negra": "octogono", "aurora_sombria": "cintura", "vale_corrompido": "barril", "abismo_neon": "oval", "eclipse_orbital": "losango",
}

static func pvp_map() -> Dictionary:
	return {
		"id": "colosseum", "name": "Coliseu Retangular", "tall": true, "lean": true, "outline": "coliseu", "boosters": true, "bricks": "colosseum", "barriers": [],
		"obstacles": [
			{"kind": "slide", "center": Vector2(-2.2, -1.1), "axis": Vector2.RIGHT, "travel": 1.8, "frequency": 0.55, "phase": 0.0},
			{"kind": "slide", "center": Vector2(2.2, 1.1), "axis": Vector2.RIGHT, "travel": 1.8, "frequency": 0.55, "phase": PI},
			{"kind": "orbit", "center": Vector2(0, 0), "travel": 1.2, "frequency": 0.45, "phase": 0.0, "radius": 0.42},
		],
	}

# The squad arena's half width: twice the PvP arena's (the colosseum at 0.84 of HALF_WIDTH).
const SQUAD_HALF_WIDTH = 12.5

static func squad_map() -> Dictionary:
	# 3 contra 3: twice the length and twice the width of the PvP arena, just the floor. Each
	# base has three rails - the arc round the goal and a flank rail either side of it - behind
	# a wall of 300 bricks, and the field between the two walls is a pinball table: pillars set
	# so a shot glancing off one carries on to the next, deflector walls on the flanks, bumpers
	# that slide and bumpers that circle, gold bumpers that turbocharge whatever strikes them.
	# A shot lives through seven ricochets here instead of three.
	var pin = 0.55
	return {
		"id": "esquadrao", "name": "Esquadrão 3v3", "outline": "squad", "stretch": 2.7, "narrow": 1.0, "lean": true,
		"squad": true, "bare": true, "bricks": "squad", "lives": 2, "bounces": 7,
		"boosters": true, "boost_depths": [-7.5, 0.0, 7.5],
		# The flank rails, team 0's, as (across, depth from its own goal line), walked from the
		# back corner forwards. "aim": where on the far end the pilot looks from each end of it.
		"lanes": [
			{"points": [Vector2(-10.4, 1.6), Vector2(-8.6, 3.5), Vector2(-6.3, 4.8)], "aim": [9.5, -2.5]},
			{"points": [Vector2(10.4, 1.6), Vector2(8.6, 3.5), Vector2(6.3, 4.8)], "aim": [-9.5, 2.5]},
		],
		"barriers": [
			{"a": Vector2(-10.6, -2.4), "b": Vector2(-8.0, -4.6)}, {"a": Vector2(10.6, -2.4), "b": Vector2(8.0, -4.6)},
			{"a": Vector2(-10.6, 2.4), "b": Vector2(-8.0, 4.6)}, {"a": Vector2(10.6, 2.4), "b": Vector2(8.0, 4.6)},
		],
		"obstacles": [
			{"kind": "fixed", "center": Vector2.ZERO, "radius": 0.6, "boost": true},
			{"kind": "orbit", "center": Vector2.ZERO, "travel": 2.6, "frequency": 0.45, "phase": 0.0, "radius": 0.5},
			{"kind": "fixed", "center": Vector2(-5.8, 0), "radius": pin},
			{"kind": "fixed", "center": Vector2(5.8, 0), "radius": pin},
			{"kind": "orbit", "center": Vector2(-5.8, 0), "travel": 1.8, "frequency": 0.7, "phase": 0.0, "radius": 0.42},
			{"kind": "orbit", "center": Vector2(5.8, 0), "travel": 1.8, "frequency": -0.7, "phase": PI, "radius": 0.42},
			{"kind": "fixed", "center": Vector2(0, -6.2), "radius": pin},
			{"kind": "fixed", "center": Vector2(0, 6.2), "radius": pin},
			{"kind": "slide", "center": Vector2(0, -10.2), "axis": Vector2.RIGHT, "travel": 6.0, "frequency": 0.3, "phase": 0.0, "radius": pin},
			{"kind": "slide", "center": Vector2(0, 10.2), "axis": Vector2.RIGHT, "travel": 6.0, "frequency": 0.3, "phase": PI, "radius": pin},
			{"kind": "fixed", "center": Vector2(-9.0, -10.5), "radius": 0.45, "boost": true},
			{"kind": "fixed", "center": Vector2(9.0, -10.5), "radius": 0.45, "boost": true},
			{"kind": "fixed", "center": Vector2(-9.0, 10.5), "radius": 0.45, "boost": true},
			{"kind": "fixed", "center": Vector2(9.0, 10.5), "radius": 0.45, "boost": true},
		],
	}

static func lane_length(layout: Dictionary, lane: int) -> float:
	var points: Array = layout.get("lanes", [])[lane].points
	var total := 0.0
	for i in range(points.size() - 1):
		total += Vector2(points[i]).distance_to(points[i + 1])
	return total

static func lane_point(layout: Dictionary, team: int, lane: int, u: float) -> Vector2:
	# A flank rail of the squad map, walked from its first point (u = -1) to its last (u = 1).
	# The points are team 0's, as (across, depth from its own goal line); team 1's rail is the
	# same one seen from the other end, the way the arcs mirror.
	var points: Array = layout.get("lanes", [])[lane].points
	var left: float = (clampf(u, -1.0, 1.0) + 1.0) * 0.5 * lane_length(layout, lane)
	var at: Vector2 = points[points.size() - 1]
	for i in range(points.size() - 1):
		var piece: float = Vector2(points[i]).distance_to(points[i + 1])
		if left <= piece or i == points.size() - 2:
			at = Vector2(points[i]).lerp(points[i + 1], clampf(left / maxf(piece, 0.0001), 0.0, 1.0))
			break
		left -= piece
	return Vector2(at.x, (HALF_LENGTH - at.y) * (1.0 if team == 0 else -1.0))

static func lane_aim(layout: Dictionary, team: int, lane: int, u: float) -> Vector2:
	# Like the arc: the pilot looks at a mark that slides along the far end of the arena as it
	# walks, so each spot on the rail is one line of fire.
	var reach: Array = layout.get("lanes", [])[lane].get("aim", [0.0, 0.0])
	var mark = Vector2(lerpf(reach[0], reach[1], (clampf(u, -1.0, 1.0) + 1.0) * 0.5), goal_center(1 - team).y)
	return (mark - lane_point(layout, team, lane, u)).normalized()

static func pilot_spot(layout: Dictionary, index: int, angle: float) -> Vector2:
	# Where pilot `index` stands at this point of its rail: a leader on the arc, a wingman on
	# its flank rail.
	if index < 2:
		return track_position(index, angle)
	return lane_point(layout, index % 2, (index - 2) / 2, angle)

static func pilot_facing(layout: Dictionary, index: int, angle: float) -> Vector2:
	if index < 2:
		return forward_direction(index, angle)
	return lane_aim(layout, index % 2, (index - 2) / 2, angle)

func pilot_position(index: int, angle: float) -> Vector2:
	return pilot_spot(map, index, angle)

func pilot_aim(index: int, angle: float) -> Vector2:
	return pilot_facing(map, index, angle)

func pilot_limit(index: int) -> float:
	return track_limit if index < 2 else 1.0

func pilot_rate(index: int) -> float:
	# How fast the rail's parameter runs at full stick - the arc's angle or the flank rail's
	# -1..1 - so every pilot walks at the same speed whatever its rail.
	if index < 2:
		return SPEED / TRACK_WIDTH
	return SPEED / maxf(lane_length(map, (index - 2) / 2) * 0.5, 0.1)

func set_map(new_map: Dictionary) -> void:
	map = new_map
	apply_stretch(map)
	walls = map_outline(map)
	boost_pads = booster_pads(map)
	barriers = map_barriers(map)
	obstacle_specs = map_obstacles(map)
	obstacle_home = PackedVector2Array()
	obstacle_reach = PackedFloat32Array()
	for spec in obstacle_specs:
		var path: float = float(spec.get("travel", 0.0)) if spec.get("kind", "fixed") in ["slide", "orbit"] else 0.0
		obstacle_home.append(spec.get("center", Vector2.ZERO))
		obstacle_reach.append(path + float(spec.get("radius", OBSTACLE_RADIUS)) + BALL_RADIUS)
	brick_extent = Vector2(BRICK_EXTENT.x * narrow_of(map), BRICK_EXTENT.y)
	wall_slabs = [team_walls(0, map), team_walls(1, map)]
	track_limit = track_limit_for(map)
	brick_lives = clampi(int(map.get("lives", BRICK_LIVES)), 1, BRICK_MAX_LIVES)
	max_bounces = int(map.get("bounces", MAX_BOUNCES))
	squad = bool(map.get("squad", false))
	cached_firing_angles.clear()
	reset_match()

# The rings. In every one of them the pilot can walk the whole arc and aim at practically all
# of the walls: nothing juts in to hide a stretch of them, and the sides send a bank shot on
# towards the rival's bricks (tests/regression/test_alcance.gd holds them to it). A quarter of
# each, from the back wall to the middle of the side: (half width, share of the half length).
# They are drawn to size, so "tall" does not narrow them.
const RINGS = {
	# Long parallel sides: the ball zigzags at a constant angle.
	"estadio": [Vector2(5.0, 1.0), Vector2(6.25, 0.82)],
	# Broad corners cut across, which turn a long shot into the bricks from the side.
	"coliseu": [Vector2(5.0, 1.0), Vector2(6.45, 0.655)],
	# Slanting sides nearly all the way, and a short straight belly.
	"octogono": [Vector2(5.2, 1.0), Vector2(6.85, 0.38)],
	# Curved sides: whatever it hits, a shot off the wall comes together over the rival's bricks.
	"oval": [Vector2(4.95, 1.0), Vector2(6.0, 0.80), Vector2(6.62, 0.56), Vector2(6.98, 0.336), Vector2(7.1, 0.112)],
	# Two long facets that open to the middle and close again.
	"losango": [Vector2(4.95, 1.0), Vector2(5.95, 0.82), Vector2(7.15, 0.12)],
	# A barrel: wide ends, a gentle belly.
	"barril": [Vector2(5.25, 1.0), Vector2(6.25, 0.69), Vector2(6.85, 0.24)],
	# A light waist: the near wall throws the ball across, the far one gathers it in.
	"cintura": [Vector2(5.1, 1.0), Vector2(6.55, 0.80), Vector2(6.05, 0.112)],
}
# Where each ring carries its accelerators, always whole on a flat stretch of wall.
const RING_BOOSTS = {
	"estadio": [-5.0, 0.0, 5.0], "coliseu": [-5.0, 0.0, 5.0], "octogono": [-3.1, 0.0, 3.1], "oval": [-5.2, 0.0, 5.2],
	"losango": [-5.0, 0.0, 5.0], "barril": [-5.4, 0.0, 5.4], "cintura": [-5.0, 0.0, 5.0],
}

static func ring_points(kind: String) -> Array:
	# The whole outline from its quarter, wound like every other one (see outline_points).
	var right: Array = []
	for p in RINGS[kind]: right.append(Vector2(p.x, -p.y * HALF_LENGTH))
	for i in range(right.size() - 1, -1, -1): right.append(Vector2(right[i].x, -right[i].y))
	var out: Array = [Vector2(-right[0].x, right[0].y)] + right
	for i in range(right.size() - 1, 0, -1): out.append(Vector2(-right[i].x, right[i].y))
	return out

static func outline_points(kind: String, narrow: float = 1.0) -> Array:
	if RINGS.has(kind):
		return ring_points(kind)
	if not is_equal_approx(narrow, 1.0):
		var pulled: Array = []
		for point in outline_points(kind):
			pulled.append(Vector2(point.x * narrow, point.y))
		return pulled
	# Same winding as WALLS, so every edge normal points into the arena. The goal ends
	# and the vertices at (±HALF_WIDTH, ±HALF_LENGTH / 2) are shared by every outline.
	var w = HALF_WIDTH
	var l = HALF_LENGTH
	match kind:
		"pinch":
			return [Vector2(0, -l), Vector2(w, -l / 2), Vector2(w - 1.9, -1.3), Vector2(w - 1.9, 1.3), Vector2(w, l / 2), Vector2(0, l), Vector2(-w, l / 2), Vector2(-w + 1.9, 1.3), Vector2(-w + 1.9, -1.3), Vector2(-w, -l / 2)]
		"wide":
			return [Vector2(0, -l), Vector2(w, -l / 2), Vector2(w + 1.3, -1.5), Vector2(w + 1.3, 1.5), Vector2(w, l / 2), Vector2(0, l), Vector2(-w, l / 2), Vector2(-w - 1.3, 1.5), Vector2(-w - 1.3, -1.5), Vector2(-w, -l / 2)]
		"octagon":
			return [Vector2(-2.3, -l), Vector2(2.3, -l), Vector2(w, -l / 2), Vector2(w, l / 2), Vector2(2.3, l), Vector2(-2.3, l), Vector2(-w, l / 2), Vector2(-w, -l / 2)]
		"torre":
			# Narrow and long: on a phone held upright the wide arenas leave bands of dead
			# screen above and below, because seen from the camera they come out wider than
			# tall. This one is the shape of the screen it is played on.
			return [Vector2(-3.4, -l), Vector2(3.4, -l), Vector2(TOWER_HALF_WIDTH, -l + 2.2), Vector2(TOWER_HALF_WIDTH, l - 2.2), Vector2(3.4, l), Vector2(-3.4, l), Vector2(-TOWER_HALF_WIDTH, l - 2.2), Vector2(-TOWER_HALF_WIDTH, -l + 2.2)]
		"stadium":
			# A long hall with a broad flat end behind each goal: the roomiest rail of all.
			return [Vector2(-5.0, -l), Vector2(5.0, -l), Vector2(w, -l + 2.6), Vector2(w, l - 2.6), Vector2(5.0, l), Vector2(-5.0, l), Vector2(-w, l - 2.6), Vector2(-w, -l + 2.6)]
		"lens":
			# Flat ends, sides bowed outwards: a wide rail and a belly that throws ricochets back.
			return [Vector2(-4.0, -l), Vector2(4.0, -l), Vector2(w, -l / 2), Vector2(w + 1.0, 0), Vector2(w, l / 2), Vector2(4.0, l), Vector2(-4.0, l), Vector2(-w, l / 2), Vector2(-w - 1.0, 0), Vector2(-w, -l / 2)]
		"gorge":
			# Flat ends and a waist that pinches at mid-field, without closing the rail.
			return [Vector2(-4.2, -l), Vector2(4.2, -l), Vector2(w, -l / 2), Vector2(w - 1.7, -1.4), Vector2(w - 1.7, 1.4), Vector2(w, l / 2), Vector2(4.2, l), Vector2(-4.2, l), Vector2(-w, l / 2), Vector2(-w + 1.7, 1.4), Vector2(-w + 1.7, -1.4), Vector2(-w, -l / 2)]
		"snake":
			# The colosseum with its long sides cut into short segments, so they can ripple
			# (see snake_walls).
			var sx = 4.4
			var sy = 2.4
			var pts: Array = [Vector2(-sx, -l), Vector2(sx, -l)]
			for i in range(SNAKE_SEGMENTS + 1):
				pts.append(Vector2(w, lerpf(-l + sy, l - sy, float(i) / SNAKE_SEGMENTS)))
			pts += [Vector2(sx, l), Vector2(-sx, l)]
			for i in range(SNAKE_SEGMENTS + 1):
				pts.append(Vector2(-w, lerpf(l - sy, -l + sy, float(i) / SNAKE_SEGMENTS)))
			return pts
		"squad":
			# The 3 v 3 arena: twice the PvP arena's width, the corners behind the goals only
			# just cut, so the flank rails fit in them.
			var sw = SQUAD_HALF_WIDTH
			return [Vector2(-sw + 2.1, -l), Vector2(sw - 2.1, -l), Vector2(sw, -l + 2.1), Vector2(sw, l - 2.1), Vector2(sw - 2.1, l), Vector2(-sw + 2.1, l), Vector2(-sw, l - 2.1), Vector2(-sw, -l + 2.1)]
		"colosseum":
			# Wide rectangular stadium with 45-degree chamfered corners, matching the drawn sketch.
			var cx = 4.4
			var cy = 2.4
			return [
				Vector2(-cx, -l), Vector2(cx, -l),
				Vector2(w, -l + cy), Vector2(w, l - cy),
				Vector2(cx, l), Vector2(-cx, l),
				Vector2(-w, l - cy), Vector2(-w, -l + cy)
			]
	return WALLS.duplicate()

static func side_x(kind: String, narrow: float = 1.0) -> float:
	if RINGS.has(kind):
		return RINGS[kind].back().x
	return {"pinch": HALF_WIDTH - 1.9, "wide": HALF_WIDTH + 1.3, "gorge": HALF_WIDTH - 1.7, "lens": HALF_WIDTH + 1.0, "torre": TOWER_HALF_WIDTH, "squad": SQUAD_HALF_WIDTH}.get(kind, HALF_WIDTH) * narrow

static func narrow_of(layout: Dictionary) -> float:
	return float(layout.get("narrow", TALL_NARROW if layout.get("tall", false) else 1.0))

static func map_outline(layout: Dictionary) -> Array:
	return outline_points(layout.get("outline", "hex"), narrow_of(layout))

const SNAKE_SEGMENTS = 14

static func snake_walls(layout: Dictionary, time: float) -> Array:
	# Serpent walls: the long sides ripple in and out, a slow wave running along them, so the
	# angle a ricochet leaves at keeps changing. They only ever come in (never past the
	# floor), stay still beside each side accelerator so it can always be reached, and calm
	# down towards the goal ends where the pilots walk.
	var points: Array = map_outline(layout)
	var spec: Dictionary = layout.get("snake", {})
	if spec.is_empty():
		return points
	var side: float = side_x(String(layout.get("outline", "hex")), narrow_of(layout))
	var amp: float = float(spec.get("amp", 0.8))
	var speed: float = float(spec.get("speed", 0.9))
	var wave: float = float(spec.get("wave", 0.6))
	var depths: Array = layout.get("boost_depths", [])
	for i in range(points.size()):
		var p: Vector2 = points[i]
		if absf(absf(p.x) - side) > 0.01:
			continue
		var calm: float = 1.0 - smoothstep(HALF_LENGTH - 4.4, HALF_LENGTH - 3.2, absf(p.y))
		for d in depths:
			calm *= smoothstep(0.8, 1.9, absf(p.y - float(d)))
		var phase: float = time * speed + p.y * wave + (PI if p.x > 0 else 0.0)
		points[i] = Vector2(p.x - signf(p.x) * amp * calm * 0.5 * (1.0 - cos(phase)), p.y)
	return points

static func map_obstacles(layout: Dictionary) -> Array:
	# A slider sweeps a narrower arena over a shorter run; an orbit keeps its circle, which
	# would turn into an ellipse if only one axis were scaled.
	var narrow: float = narrow_of(layout)
	var specs: Array = layout.get("obstacles", [])
	if is_equal_approx(narrow, 1.0):
		return specs
	var scaled: Array = []
	for spec in specs:
		var copy: Dictionary = spec.duplicate()
		var center: Vector2 = spec.get("center", Vector2.ZERO)
		copy["center"] = Vector2(center.x * narrow, center.y)
		if spec.get("kind", "fixed") == "slide":
			copy["travel"] = float(spec.get("travel", 0.0)) * narrow
		scaled.append(copy)
	return scaled

static func map_barriers(layout: Dictionary) -> Array:
	var narrow: float = narrow_of(layout)
	var fences: Array = layout.get("barriers", [])
	if is_equal_approx(narrow, 1.0):
		return fences
	var scaled: Array = []
	for fence in fences:
		var copy: Dictionary = fence.duplicate()
		copy["a"] = Vector2(fence.a.x * narrow, fence.a.y)
		copy["b"] = Vector2(fence.b.x * narrow, fence.b.y)
		scaled.append(copy)
	return scaled

static func map_bricks(layout: Dictionary, lives: int = BRICK_LIVES) -> Array:
	var bricks: Array = make_bricks(layout.get("bricks", "banks"), lives)
	var variation = int(layout.get("brick_variant", 0))
	if variation > 0:
		for brick in bricks:
			# Mirror both teams; change bank spacing/depth without changing collider sizes.
			brick.p.x *= 0.88 + variation * 0.018
			brick.p.y += (1 if brick.team == 0 else -1) * (variation % 3) * 0.14
	var narrow: float = narrow_of(layout)
	var boundary = map_outline(layout)
	var clearance = Vector2(BRICK_EXTENT.x * narrow, BRICK_EXTENT.y).length() * brick_scale(BRICK_MAX_LIVES) + PERIMETER_RADIUS + 0.04
	for brick in bricks:
		brick.p = contain_point(boundary, Vector2(brick.p.x * narrow, brick.p.y), clearance)
		brick.home = brick.p # Final map coordinates, including narrowing and variation.
	return bricks

static func contain_point(boundary: Array, point: Vector2, radius: float) -> Vector2:
	var result = point
	for pass_index in range(6):
		var changed = false
		var inside = point_inside(boundary, result)
		var nearest = INF
		var nearest_point = result
		var nearest_normal = Vector2.ZERO
		for i in range(boundary.size()):
			var a: Vector2 = boundary[i]
			var b: Vector2 = boundary[(i + 1) % boundary.size()]
			var closest = Geometry2D.get_closest_point_to_segment(result, a, b)
			var distance = result.distance_to(closest)
			var inward = Vector2(-(b-a).y, (b-a).x).normalized()
			if distance < nearest:
				nearest = distance
				nearest_point = closest
				nearest_normal = inward
			if inside and distance < radius:
				result = closest + inward * (radius + 0.001)
				changed = true
		if not inside:
			result = nearest_point + nearest_normal * (radius + 0.001)
			changed = true
		if not changed: break
	return result

static func track_limit_for(layout: Dictionary) -> float:
	# How far this arena lets a pilot walk before it would scrape a wall, a barrier or a
	# bumper. The arc is a circle around the goal, so a roomy outline gives a much longer
	# walk — and that walk is the only way to reach the side boosters. Static, because the
	# arena view draws the rail from the same number.
	var outline: Array = map_outline(layout)
	var specs: Array = map_obstacles(layout)
	var fences: Array = map_barriers(layout)
	var best = TRACK_LIMIT_MIN
	var angle = TRACK_LIMIT_MIN
	while angle <= TRACK_LIMIT:
		var clear = true
		for team in range(2):
			var at = track_position(team, angle)
			for i in range(outline.size()):
				var a: Vector2 = outline[i]
				var b: Vector2 = outline[(i + 1) % outline.size()]
				var t = clampf((at - a).dot(b - a) / maxf((b - a).length_squared(), 0.0001), 0, 1)
				if at.distance_to(a.lerp(b, t)) < TRACK_CLEARANCE:
					clear = false
			for spec in specs:
				# Bumpers move, so their whole path has to stay clear of the walk.
				for tick in range(40):
					if at.distance_to(spec_position(spec, tick * 0.3)) < TRACK_CLEARANCE - 0.07:
						clear = false
						break
			for fence in fences:
				var t = clampf((at - fence.a).dot(fence.b - fence.a) / maxf((fence.b - fence.a).length_squared(), 0.0001), 0, 1)
				if at.distance_to(fence.a.lerp(fence.b, t)) < TRACK_CLEARANCE:
					clear = false
		if not clear:
			break
		best = angle
		angle += 0.02
	return best

static func booster_pads(layout: Dictionary) -> Array:
	# One accelerator in each side wall at every depth. A shot that meets the wall there leaves
	# at the angle any other stretch of wall would give it, only faster and biting harder, so
	# an accelerator can be aimed at like any bank shot.
	if not layout.get("boosters", true):
		return []
	var outline: Array = map_outline(layout)
	var depths: Array = layout.get("boost_depths", RING_BOOSTS.get(String(layout.get("outline", "")), [-BOOST_RAIL_SPACING, 0.0, BOOST_RAIL_SPACING]))
	var pads: Array = []
	for depth in depths:
		for side in [-1.0, 1.0]:
			var best: Dictionary = {}
			for i in range(outline.size()):
				var a: Vector2 = outline[i]
				var b: Vector2 = outline[(i + 1) % outline.size()]
				if (a.y - depth) * (b.y - depth) > 0.0 or absf(b.y - a.y) < 0.00001:
					continue
				var at := Vector2(lerpf(a.x, b.x, (depth - a.y) / (b.y - a.y)), depth)
				if at.x * side > 0.0 and (best.is_empty() or absf(at.x) > absf(best.p.x) + 0.0001):
					var along: Vector2 = (b - a).normalized()
					best = {"p": at, "n": Vector2(-along.y, along.x), "along": along}
			if not best.is_empty():
				pads.append(best)
	return pads

static func outline_x_at(points: Array, y: float) -> float:
	# Widest boundary crossing at a given depth, for placing decoration outside the walls.
	var widest = 0.0
	for i in range(points.size()):
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		if (a.y - y) * (b.y - y) <= 0 and absf(b.y - a.y) > 0.00001:
			widest = maxf(widest, absf(lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))))
	return widest

static func point_inside(points: Array, point: Vector2) -> bool:
	var inside = false
	for i in range(points.size()):
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		if (a.y > point.y) != (b.y > point.y) and point.x < lerpf(a.x, b.x, (point.y - a.y) / (b.y - a.y)):
			inside = not inside
	return inside

func reset_match() -> void:
	scores = [0, 0]
	winner = -1
	elapsed = 0.0
	match_clock = 0.0
	powers = [new_power_state(), new_power_state()]
	shield_carry = [0.0, 0.0]
	rockets = []
	reset_round()

static func new_power_state() -> Dictionary:
	# charge: bricks broken towards opening this power the first time in the match.
	# cool: seconds it still has to sit out after being fired.
	return {"charge": [0, 0, 0], "cool": [0.0, 0.0, 0.0], "destroyed": 0, "rapid_time": 0.0, "ghost_time": 0.0,
		"laser_time": 0.0, "laser_tick": 0.0, "mirror_time": 0.0, "walls_time": 0.0,
		"surge_time": 0.0, "plating_time": 0.0, "plunder_time": 0.0,
		"freeze_time": 0.0, "magnet_time": 0.0, "pierce_time": 0.0, "thorns_time": 0.0,
		"ultimate_windup": 0.0, "ultimate_time": 0.0, "ultimate_tick": 0.0, "ultimate_shots": 0, "ultimate_id": "",
		"dome_time": 0.0, "slow_time": 0.0, "sponge_time": 0.0, "immune_time": 0.0, "mortar_time": 0.0, "mortar_x": 0.0, "mortar_y": 0.0}

# Set by the arena for the skins in the match: a hard-mode skin repaints its ultimate.
static var color_overrides: Dictionary = {}

static func power_color(id: String) -> Color:
	if color_overrides.has(id):
		return color_overrides[id]
	var entry: Dictionary = Powers.entry(id)
	return Color(entry.color) if not entry.is_empty() else Color("3d5a61")

static func power_label(id: String) -> String:
	var entry: Dictionary = Powers.entry(id)
	return String(entry.short) if not entry.is_empty() else "ULTIMATE"

func power_id(team: int, index: int) -> String:
	# The power on that button, or "" for a slot the pilot has not filled.
	var kit: Array = loadouts[team] if team >= 0 and team < loadouts.size() else []
	return String(kit[index]) if index >= 0 and index < kit.size() else ""

func power_wait(team: int, index: int) -> float:
	return Powers.wait_of(power_id(team, index))

func power_charge_cost(team: int, index: int) -> int:
	var entry: Dictionary = Powers.entry(power_id(team, index))
	return int(entry.charge) if not entry.is_empty() else 0

func running_power(team: int) -> bool:
	var state: Dictionary = powers[team]
	return state.rapid_time > 0 or state.laser_time > 0 or state.ultimate_windup > 0 or state.ultimate_time > 0

func reset_round() -> void:
	# Keep earned charges between goals, but no effect survives the round end.
	cached_firing_angles.clear()
	# Rockets still in the air do not carry into the next round.
	rockets.clear()
	obstacle_stun = 0.0
	for state in powers:
		state.rapid_time = 0.0
		state.ghost_time = 0.0
		state.laser_time = 0.0
		state.laser_tick = 0.0
		state.mirror_time = 0.0
		state.walls_time = 0.0
		state.surge_time = 0.0
		state.plating_time = 0.0
		state.plunder_time = 0.0
		state.cool = [0.0, 0.0, 0.0]
		carrying = false
		state.freeze_time = 0.0
		state.magnet_time = 0.0
		state.pierce_time = 0.0
		state.thorns_time = 0.0
		state.ultimate_windup = 0.0
		state.ultimate_time = 0.0
		state.ultimate_tick = 0.0
		state.ultimate_shots = 0
		state.ultimate_id = ""
	caster = [0, 1]
	ai_target_angle = 0.0
	ai_next_scan = 0.0
	ai_scan_index = 0
	ai_scan_budget = 4.0
	ai_best_score = -INF
	ai_next_fire_check = 0.0
	ai_next_power = 0.0
	ai_next_decision = 0.0
	ai_charge_time = 0.0
	ai_charge_steps = 0
	ai_next_ultimate = 0.0
	players = [
		{"p": track_position(0, 0), "angle": 0.0, "aim": Vector2.UP, "hp": PLAYER_LIVES, "stun": 0.0, "cooldown": 0.0},
		{"p": track_position(1, 0), "angle": 0.0, "aim": Vector2.DOWN, "hp": PLAYER_LIVES, "stun": 0.0, "cooldown": 0.0}
	]
	if squad:
		for index in range(2, 6):
			players.append({"p": pilot_position(index, 0.0), "angle": 0.0, "aim": pilot_aim(index, 0.0), "hp": PLAYER_LIVES, "stun": 0.0, "cooldown": 0.0,
				"kit": squad_kits[index - 2] if index - 2 < squad_kits.size() else [], "charge": [0, 0, 0], "cool": [0.0, 0.0, 0.0]})
	balls.clear()
	turrets.clear()
	bricks = map_bricks(map, brick_lives)
	build_brick_grid()
	obstacle_time = 0.0
	obstacles.clear()
	var specs: Array = obstacle_specs
	for i in range(specs.size()):
		var pos = obstacle_at(i, 0)
		obstacles.append({"id": i, "p": pos, "previous": pos, "v": Vector2.ZERO, "radius": specs[i].get("radius", OBSTACLE_RADIUS), "boost": specs[i].get("boost", false)})
	phase = "countdown"
	timer = 2.5
	events.clear()

func build_brick_grid() -> void:
	brick_grid.clear()
	if not squad:
		return
	for i in range(bricks.size()):
		var cell = Vector2i(floori(bricks[i].p.x), floori(bricks[i].p.y))
		if not brick_grid.has(cell):
			brick_grid[cell] = []
		brick_grid[cell].append(i)
		grid_low = bricks[i].p if i == 0 else grid_low.min(bricks[i].p)
		grid_high = bricks[i].p if i == 0 else grid_high.max(bricks[i].p)

static func goal_center(team: int) -> Vector2:
	return Vector2(0, HALF_LENGTH * (1 if team == 0 else -1))

static func track_position(team: int, angle: float) -> Vector2:
	return goal_center(team) + Vector2(sin(angle) * TRACK_WIDTH, -cos(angle) * TRACK_RADIUS * (1 if team == 0 else -1))

static func forward_direction(team: int, angle: float) -> Vector2:
	# Walking is aiming: each place on the arc is one line of fire (AIM_SWEEP).
	var s: float = clampf(angle / TRACK_LIMIT, -1.0, 1.0)
	var turn: float = deg_to_rad(s * (AIM_SWEEP.x + s * s * (AIM_SWEEP.y + s * s * AIM_SWEEP.z)))
	return Vector2(sin(turn), -cos(turn) * (1.0 if team == 0 else -1.0))

static func obstacle_position(index: int, time: float) -> Vector2:
	# Default arena's sliders; maps use obstacle_at.
	return Vector2(sin(time * OBSTACLE_FREQUENCY + index * PI) * OBSTACLE_TRAVEL, -1.25 if index == 0 else 1.25)

func obstacle_at(index: int, time: float) -> Vector2:
	return spec_position(obstacle_specs[index], time)

static func spec_position(spec: Dictionary, time: float) -> Vector2:
	var center: Vector2 = spec.get("center", Vector2.ZERO)
	var wave: float = time * spec.get("frequency", 0.0) + spec.get("phase", 0.0)
	match spec.get("kind", "fixed"):
		"slide":
			return center + spec.get("axis", Vector2.RIGHT) * sin(wave) * spec.get("travel", 0.0)
		"orbit":
			return center + Vector2(cos(wave), sin(wave)) * spec.get("travel", 0.0)
	return center

static func brick_scale(hp: int) -> float:
	# Past the usual three lives a brick stands taller and wider, from the bloom ultimate.
	return [0.0, 0.52, 0.76, 1.0, 1.1, 1.18][clampi(hp, 0, BRICK_MAX_LIVES)]

static func make_bricks(layout: String = "banks", lives: int = BRICK_LIVES) -> Array:
	# Team 0 first, mirrored for team 1. Most layouts carry forty bricks a side; the two
	# boss walls carry more, and every brick starts with however many lives the map asks
	# for — that is what separates an opening level from a boss round.
	var result: Array = []
	for team in range(2):
		var sign_y = 1 if team == 0 else -1
		var goal = goal_center(team)
		match layout:
			"wall":
				# Four unbroken rows in front of the goal: a lane has to be carved first,
				# and carving one takes four bricks and not two.
				for row in range(5):
					for column in range(14):
						add_brick(result, team, -1 if column < 7 else 1, Vector2((column - 6.5) * 0.72, goal.y - sign_y * (3.7 + row * 0.38)), 0.0, lives)
			"deep":
				# Five unbroken rows (the test arena): one more to carve through than "wall".
				for row in range(5):
					for column in range(14):
						add_brick(result, team, -1 if column < 7 else 1, Vector2((column - 6.5) * 0.72, goal.y - sign_y * (3.7 + row * 0.38)), 0.0, lives)
			"arc":
				# Four concentric arcs hugging the goal.
				for ring in [[3.5, 13, 0.9], [4.0, 13, 0.89], [4.5, 13, 0.87], [5.0, 13, 0.85], [5.5, 13, 0.83]]:
					for column in range(ring[1]):
						var angle = lerpf(-ring[2], ring[2], column / float(ring[1] - 1))
						var tangent = Vector2(cos(angle), sin(angle) * sign_y)
						add_brick(result, team, -1 if angle < 0 else 1, goal + Vector2(sin(angle), -cos(angle) * sign_y) * ring[0], tangent.angle(), lives)
			"islands":
				# Four separate clusters with open lanes between them, each four deep.
				for cluster in [Vector2(-4.0, 3.6), Vector2(-1.6, 4.2), Vector2(1.6, 4.2), Vector2(4.0, 3.6)]:
					for row in range(5):
						for column in range(3):
							add_brick(result, team, -1 if cluster.x < 0 else 1, Vector2(cluster.x + (column - 1) * 0.62, goal.y - sign_y * (cluster.y + row * 0.38)), 0.0, lives)
			"chevron":
				# Two diagonal lines opening towards the middle of the arena, four deep.
				for side in [-1, 1]:
					var direction = Vector2(side * 0.94, -sign_y * 0.34)
					for row in range(5):
						for column in range(7):
							var pos = Vector2(side * (0.6 + column * 0.68), goal.y - sign_y * (3.3 + column * 0.2 + row * 0.38))
							add_brick(result, team, side, pos, direction.angle(), lives)
			"torre":
				# Four rows that reach wall to wall in the narrow arena.
				for row in range(5):
					var count = 12
					for column in range(count):
						var x = lerpf(-3.6, 3.6, float(column) / float(count - 1))
						add_brick(result, team, -1 if x < 0 else 1, Vector2(x, goal.y - sign_y * (3.5 + row * 0.42)), 0.0, lives)
			"bulwark":
				# Four long rows: a boss wall you have to chew through, not slip past.
				for row in range(5):
					for column in range(16):
						add_brick(result, team, -1 if column < 8 else 1, Vector2((column - 7.5) * 0.66, goal.y - sign_y * (3.6 + row * 0.38)), 0.0, lives)
			"fortress":
				# Four stacked rows, narrowing as they go back: the final wall of the run.
				var deck = [17, 16, 16, 15, 14]
				for row in range(deck.size()):
					var count: int = deck[row]
					var span = 4.4 - row * 0.2
					for column in range(count):
						var x = lerpf(-span, span, float(column) / float(count - 1))
						add_brick(result, team, -1 if x < 0 else 1, Vector2(x, goal.y - sign_y * (3.6 + row * 0.38)), 0.0, lives)
			"squad":
				# Three hundred a side: eight rows from wall to wall in front of the three rails.
				for row in range(8):
					var count = 38 if row < 6 else 36
					for column in range(count):
						var x = (column - (count - 1) * 0.5) * 0.62
						add_brick(result, team, -1 if x < 0 else 1, Vector2(x, goal.y - sign_y * (6.0 + row * 0.38)), 0.0, lives)
			"colosseum":
				# Four dense rows, the widest in front: the PvP wall, built to be broken.
				for row in range(5):
					var count = 14
					var span = 4.1 - row * 0.18
					var y_dist = 5.7 - row * 0.52
					for column in range(count):
						var x = lerpf(-span, span, float(column) / float(count - 1))
						add_brick(result, team, -1 if x < 0 else 1, Vector2(x, goal.y - sign_y * y_dist), 0.0, lives)
			_:
				for side in [-1, 1]:
					var along = Vector2(side * 0.8660254, -sign_y * 0.5)
					var inward = Vector2(-side * 0.5, -sign_y * 0.8660254)
					for row in range(BRICK_ROWS.size()):
						for column in range(BRICK_ROWS[row]):
							var pos = goal + (along * (2.7 + column * 0.62) + inward * (0.3 + row * 0.32)) * MAP_SCALE
							add_brick(result, team, side, pos, along.angle(), lives)
	return result

static func add_brick(result: Array, team: int, group: int, pos: Vector2, rotation: float, lives: int = BRICK_LIVES) -> void:
	result.append({"id": result.size(), "team": team, "group": group, "p": pos, "home": pos, "rotation": rotation, "hp": lives, "alive": true})

func step(dt: float, commands: Array) -> void:
	events.clear()
	elapsed += dt
	if phase == "play":
		match_clock += dt
		step_rockets(dt)
	if phase != "play":
		# The wall comes back down even when the round is over. A plunder still in the air
		# when the match ended left every brick parked on the far side for good: the flight
		# is driven from here, and here is where the clock stops running.
		for state in powers:
			state.plunder_time = 0.0
		carry_bricks()
		if phase == "finished":
			return
		timer -= dt
		if timer <= 0:
			if phase == "goal":
				reset_round()
			else:
				phase = "play"
		return
	obstacle_stun = maxf(0.0, obstacle_stun - dt)
	if obstacle_stun <= 0:
		obstacle_time += dt
	for obstacle in obstacles:
		obstacle.previous = obstacle.p
		obstacle.p = obstacle_at(obstacle.id, obstacle_time)
		obstacle.v = (obstacle.p - obstacle.previous) / maxf(dt, 0.000001)
	if map.has("snake"):
		walls = snake_walls(map, obstacle_time)
	for team in range(2):
		var p: Dictionary = players[team]
		# Snapping the last sliver keeps the burst a whole number of frames long: the
		# accumulated float residue would otherwise buy it one extra round.
		var burst_left: float = powers[team].rapid_time - dt
		powers[team].rapid_time = 0.0 if burst_left < dt * 0.5 else burst_left
		for timer_name in ["ghost_time", "mirror_time", "walls_time", "surge_time", "plating_time", "freeze_time", "magnet_time", "pierce_time", "thorns_time", "dome_time", "slow_time", "sponge_time", "immune_time"]:
			powers[team][timer_name] = maxf(0.0, powers[team][timer_name] - dt)
		if powers[team].mortar_time > 0:
			powers[team].mortar_time = maxf(0.0, powers[team].mortar_time - dt)
			if powers[team].mortar_time <= 0:
				as_caster(team, func(): mortar_land(team))
		if powers[team].plunder_time > 0:
			# The two walls land the moment the flight ends, and that is when the lives
			# change hands: swapping them at take-off would give the theft away early.
			powers[team].plunder_time = maxf(0.0, powers[team].plunder_time - dt)
			if powers[team].plunder_time <= 0:
				plunder_bricks(team)
				events.append({"kind": "plunder_land", "team": team, "p": players[team].p})
		for slot in range(POWER_SLOTS):
			powers[team].cool[slot] = maxf(0.0, powers[team].cool[slot] - dt)
		as_caster(team, func(): step_laser(team, dt))
		as_caster(team, func(): step_ultimate(team, dt))
		if powers[team].rapid_time > 0 and int(caster[team]) != team:
			# A wingman's burst: from its own gun, on its own cadence.
			as_caster(team, func():
				if players[team].cooldown <= 0 and players[team].stun <= 0:
					shoot(team, 2))
		p.cooldown = maxf(0, p.cooldown - dt)
		var was_stunned: bool = p.stun > 0
		p.stun = maxf(0, p.stun - dt)
		if was_stunned and p.stun <= 0 and p.hp <= 0:
			p.hp = PLAYER_LIVES
		if p.stun > 0:
			continue
		var cmd: Dictionary = commands[team]
		var move: Vector2 = cmd.get("move", Vector2.ZERO)
		# Horizontal input moves along a fixed arc; vertical input never leaves it.
		# Walking speed is set along the rail, so a wider rail is not also a faster one.
		var frost: float = FREEZE_WALK if powers[team].freeze_time > 0 else 1.0
		p.angle = clampf(p.angle + clampf(move.x, -1, 1) * SPEED * frost / TRACK_WIDTH * dt, -track_limit, track_limit)
		p.p = track_position(team, p.angle)
		p.aim = forward_direction(team, p.angle)
		if activate_power(team, int(cmd.get("power", -1))):
			caster[team] = team
		var own_power: bool = int(caster[team]) == team
		if powers[team].rapid_time > 0 and own_power and p.cooldown <= 0:
			shoot(team, 2)
		elif cmd.get("fire", false) and p.cooldown <= 0 and (powers[team].laser_time <= 0 or not own_power) and not (powers[team].rapid_time > 0 and own_power):
			# While the lance is lit, the lance is the gun. The pilot used to keep firing
			# ordinary rounds underneath it, and those are what people saw ricocheting.
			shoot(team)
			if cmd.get("manual", false):
				p.cooldown = minf(p.cooldown, TAP_INTERVAL * (FREEZE_FIRE if powers[team].freeze_time > 0 else 1.0))
	for index in range(2, players.size()):
		step_wingman(index, dt, commands[index] if index < commands.size() else {})
	var pace: Dictionary = ai_profile if not ai_profile.is_empty() else AI_LEVELS[clampi(ai_level, 0, AI_LEVELS.size() - 1)]
	if not ai_profile.is_empty() or bool(commands[1].get("_ai", false)):
		# A pilot winds its kit up with the clock as well as with the bricks it
		# breaks, keeping powers and ultimates active throughout the match.
		ai_charge_time += dt
		var wind: float = float(pace.get("charge_tick", 1.6))
		while ai_charge_time >= wind:
			ai_charge_time -= wind
			ai_charge_steps += 1
			# The ultimate normally winds at half the pace of the bought powers - at full
			# pace the late bosses were throwing four in a hundred seconds. On DIFICIL it
			# winds at full pace, because a boss that sits on its ultimate for half the
			# match is not a hard boss, it is a quiet one.
			var half_pace: bool = float(pace.get("ultimate_rate", 1.0)) < 1.5
			for index in range(POWER_SLOTS):
				if index == POWER_SLOTS - 1 and half_pace and ai_charge_steps % 2 == 1:
					continue
				var cost = power_charge_cost(1, index)
				if cost > 0 and powers[1].charge[index] < cost:
					powers[1].charge[index] += 1
	step_turrets(dt)
	carry_bricks()
	steer_magnets(dt)
	for ball in balls.duplicate():
		if phase != "play":
			break
		if balls.has(ball):
			if ball.get("held", false):
				# Caught in a singularity: the pull moves it, and it touches nothing.
				continue
			ball.ttl -= dt
			if ball.ttl <= 0:
				if ball.get("power", 0) == 1:
					explode(ball)
				balls.erase(ball)
			else:
				# Slow field: the rival's rounds crawl through the defended half.
				var defender: int = 1 - int(ball.owner)
				var slowed: bool = powers[defender].slow_time > 0 and signf(ball.p.y) == signf(players[defender].p.y)
				advance_ball(ball, dt * (SLOW_FACTOR if slowed else 1.0), true)

func with_pilot(index: int, action: Callable):
	# A wingman uses its kit through the team's power machinery: for the length of the call
	# it stands in the leader's place with its own kit, charges and cooldowns (the effects
	# still running afterwards are the team's, like any power).
	var team: int = index % 2
	if index < 2:
		return action.call()
	var p: Dictionary = players[index]
	var saved = [loadouts[team], powers[team].charge, powers[team].cool, players[team]]
	loadouts[team] = p.kit
	powers[team].charge = p.charge
	powers[team].cool = p.cool
	players[team] = p
	var was_acting: int = acting
	acting = index
	var result = action.call()
	acting = was_acting
	if result is bool and result:
		caster[team] = index
	p.charge = powers[team].charge
	p.cool = powers[team].cool
	loadouts[team] = saved[0]
	powers[team].charge = saved[1]
	powers[team].cool = saved[2]
	players[team] = saved[3]
	return result

func as_caster(team: int, action: Callable) -> void:
	# Runs a team's power on from whoever cast it: a wingman stands in the leader's place.
	var index: int = int(caster[team])
	if index < 2 or index >= players.size():
		action.call()
		return
	var leader: Dictionary = players[team]
	players[team] = players[index]
	var was_acting: int = acting
	acting = index
	action.call()
	acting = was_acting
	players[team] = leader

func step_wingman(index: int, dt: float, cmd: Dictionary) -> void:
	# A wingman of the squad map: the leader's walk and gun on its own rail, and its own kit.
	var p: Dictionary = players[index]
	for slot in range(POWER_SLOTS):
		p.cool[slot] = maxf(0.0, p.cool[slot] - dt)
	var wanted: int = int(cmd.get("power", -1))
	if wanted >= 0 and p.stun <= 0:
		with_pilot(index, func(): return activate_power(index % 2, wanted))
	p.cooldown = maxf(0, p.cooldown - dt)
	var was_stunned: bool = p.stun > 0
	p.stun = maxf(0, p.stun - dt)
	if was_stunned and p.stun <= 0 and p.hp <= 0:
		p.hp = PLAYER_LIVES
	if p.stun > 0:
		return
	var move: Vector2 = cmd.get("move", Vector2.ZERO)
	p.angle = clampf(p.angle + clampf(move.x, -1, 1) * pilot_rate(index) * dt, -1.0, 1.0)
	p.p = pilot_position(index, p.angle)
	p.aim = pilot_aim(index, p.angle)
	if cmd.get("fire", false) and p.cooldown <= 0:
		p.cooldown = FIRE_INTERVAL
		var team: int = index % 2
		while balls.size() >= MAX_BALLS:
			balls.remove_at(0)
		balls.append({"id": next_id, "owner": team, "pilot": index, "p": p.p + p.aim * 0.64, "v": p.aim * BALL_SPEED, "bounces": 0, "boosted": false, "damage": 1, "ttl": BALL_LIFE, "power": 0, "ghost": false})
		next_id += 1
		events.append({"kind": "shot", "p": p.p, "team": team, "power": 0, "pilot": index})

func can_fire(team: int, dt: float = 0.0) -> bool:
	# Whether a shot asked for on the tick about to run would leave the barrel. A tap is
	# kept until this says yes, so one made during the reload is not thrown away.
	if phase != "play" or team < 0 or team >= players.size():
		return false
	var p: Dictionary = players[team]
	return p.cooldown <= dt and p.stun <= dt and powers[team].laser_time <= 0 and powers[team].rapid_time <= 0

func can_activate_power(team: int, index: int) -> bool:
	if team < 0 or team >= powers.size() or index < 0 or index >= POWER_SLOTS:
		return false
	if power_id(team, index) == "" or not map.get("powers", true):
		return false
	if phase != "play" or players[team].stun > 0 or running_power(team):
		return false
	# Frozen solid: the pilot still walks and still shoots, both at half of nothing, but
	# the kit is shut. Five seconds without a power is what makes the frost worth its cost.
	if powers[team].freeze_time > 0 and Powers.base_id(power_id(team, index)) != "immune":
		# Immunity is the one way out of the frost, so it answers even frozen.
		return false
	# The bricks open it once; after that it is the clock that says when it comes back.
	if powers[team].cool[index] > 0:
		return false
	return powers[team].charge[index] >= power_charge_cost(team, index)

func activate_power(team: int, index: int) -> bool:
	if not can_activate_power(team, index):
		return false
	var slot_id = power_id(team, index)
	var id = Powers.base_id(slot_id)
	var strength := 2 if slot_id != id else 1
	# The charge stays where it is: it was paid for once and it is not asked for again.
	powers[team].cool[index] = power_wait(team, index)
	var p: Dictionary = players[team]
	var heading = forward_direction(team, p.angle)
	events.append({"kind": "power", "power": index, "id": id, "team": team, "p": p.p, "pilot": acting if acting >= 0 else team})
	match id:
		"blast":
			shoot(team, 1)
			balls.back().strength = strength
		"rapid":
			powers[team].rapid_time = RAPID_SECONDS * strength
			p.cooldown = 0.0
		"air":
			# Stratified random spread leaves a useful fan, even on unlucky rolls.
			for pellet in range(AIR_PELLETS):
				var angle = lerpf(-AIR_SPREAD, AIR_SPREAD, pellet / float(AIR_PELLETS - 1))
				angle += power_rng.randf_range(-0.055, 0.055)
				spawn_ball(team, heading.rotated(angle), 3, AIR_DAMAGE * strength)
			p.cooldown = FIRE_INTERVAL
		"ghost":
			powers[team].ghost_time = GHOST_SECONDS * strength
		"laser":
			powers[team].laser_time = LASER_SECONDS * strength
			powers[team].laser_tick = LASER_TICK
			# The first bite lands at once; the rest follow on the beam's own clock.
			fire_laser(team)
		"rebuild":
			rebuild_bricks(team, strength)
		"mirror":
			powers[team].mirror_time = MIRROR_SECONDS * strength
		"walls":
			powers[team].walls_time = WALLS_SECONDS * strength
			events.append({"kind": "walls", "team": team, "p": p.p})
		"stun":
			shock_pulse(team, strength)
		"weld":
			weld_bricks(team, strength)
		"freeze":
			# The frost is set on the pilot that has to live with it, not on the one casting.
			if powers[1 - team].immune_time <= 0:
				powers[1 - team].freeze_time = FREEZE_SECONDS * strength
			else:
				events.append({"kind": "immune_block", "team": 1 - team, "p": players[1 - team].p})
			events.append({"kind": "freeze", "team": 1 - team, "p": players[1 - team].p, "seconds": FREEZE_SECONDS * strength})
		"magnet":
			powers[team].magnet_time = MAGNET_SECONDS * strength
			events.append({"kind": "magnet", "team": team, "p": p.p, "seconds": MAGNET_SECONDS * strength})
		"pierce":
			powers[team].pierce_time = PIERCE_SECONDS * strength
		"thorns":
			powers[team].thorns_time = THORNS_SECONDS * strength
			events.append({"kind": "thorns", "team": team, "p": p.p, "seconds": THORNS_SECONDS * strength})
		"sniper":
			# One round, twice as fast, three lives and no ricochet; a pilot it hits goes down.
			spawn_ball(team, assist_heading(team), 4, SNIPER_DAMAGE * strength)
			balls.back().v *= SNIPER_SPEED
			balls.back().bounces = max_bounces
			p.cooldown = FIRE_INTERVAL
			events.append({"kind": "shot", "p": p.p, "team": team, "power": 4})
		"cluster":
			# A slow shell that bursts into shards on whatever it touches first.
			spawn_ball(team, assist_heading(team), 5, 1)
			balls.back().strength = strength
			balls.back().v *= CLUSTER_SPEED
			p.cooldown = FIRE_INTERVAL
			events.append({"kind": "shot", "p": p.p, "team": team, "power": 5})
		"drain":
			drain_ultimate(team, strength)
		"ricochet":
			# A round with four ricochets to spare, twice as hard once it has bounced.
			spawn_ball(team, assist_heading(team), 6, 1)
			balls.back().bounces = -RICOCHET_EXTRA * strength
			p.cooldown = FIRE_INTERVAL
			events.append({"kind": "shot", "p": p.p, "team": team, "power": 6})
		"emp":
			emp_pulse(team, strength)
		"mortar":
			powers[team].mortar_strength = strength
			launch_mortar(team)
		"dome":
			powers[team].dome_time = DOME_SECONDS * strength
			events.append({"kind": "dome", "team": team, "p": p.p, "seconds": DOME_SECONDS * strength})
		"slow":
			powers[team].slow_time = SLOW_SECONDS * strength
			events.append({"kind": "slow_field", "team": team, "p": p.p, "seconds": SLOW_SECONDS * strength})
		"sponge":
			powers[team].sponge_time = SPONGE_SECONDS
			events.append({"kind": "sponge", "team": team, "p": p.p, "seconds": SPONGE_SECONDS})
		"immune":
			# Shakes off the frost and the daze, and nothing puts it down again for a while.
			powers[team].immune_time = IMMUNE_SECONDS * strength
			powers[team].freeze_time = 0.0
			p.stun = 0.0
			events.append({"kind": "immune", "team": team, "p": p.p, "seconds": IMMUNE_SECONDS * strength})
		_:
			if Powers.is_ultimate(id):
				# Ultimates take two seconds of glow before they land.
				powers[team].ultimate_id = id
				powers[team].ultimate_windup = ULTIMATE_WINDUP
			events.append({"kind": "ultimate_charge", "id": id, "team": team, "p": p.p, "pilot": acting if acting >= 0 else team})
	return true

func step_ultimate(team: int, dt: float) -> void:
	var state: Dictionary = powers[team]
	if state.ultimate_windup > 0:
		state.ultimate_windup = maxf(0.0, state.ultimate_windup - dt)
		if state.ultimate_windup > 0:
			return
		fire_ultimate(team)
		return
	if String(state.ultimate_id) == "singularity" and state.ultimate_time > 0:
		# The collapse is one long draw, not a string of strikes: it ends in the release.
		var before = 1.0 - state.ultimate_time / SINGULARITY_PULL
		state.ultimate_time = maxf(0.0, state.ultimate_time - dt)
		var after = 1.0 - state.ultimate_time / SINGULARITY_PULL
		for wave in range(SINGULARITY_WAVES):
			# Each wave is announced as it breaks, so both sides see the same three sweeps.
			var mark = float(wave) / float(SINGULARITY_WAVES)
			if before <= mark and after > mark:
				events.append({"kind": "singularity_wave", "team": team, "p": players[team].p,
					"index": wave, "seconds": SINGULARITY_PULL / float(SINGULARITY_WAVES)})
		singularity_pull(team, dt)
		if state.ultimate_time <= 0:
			shock_wave(team)
		return
	if state.ultimate_time <= 0 and state.ultimate_shots <= 0:
		return
	# The count of strikes rules, not the clock: the last one always lands.
	state.ultimate_time = maxf(0.0, state.ultimate_time - dt)
	state.ultimate_tick -= dt
	if state.ultimate_tick > 0 or state.ultimate_shots <= 0:
		return
	state.ultimate_shots -= 1
	match String(state.ultimate_id):
		"sun_ray":
			state.ultimate_tick = SUN_RAY_TICK
			sun_ray_bite(team)
		"sun_beam":
			state.ultimate_tick = SUN_RAY_TICK
			sun_beam_bite(team)
		"meteors":
			state.ultimate_tick = METEOR_SECONDS / METEOR_COUNT
			sky_strike(team, "meteor", METEOR_DAMAGE, METEOR_RADIUS)
		"thunder":
			state.ultimate_tick = THUNDER_SECONDS / THUNDER_COUNT
			sky_strike(team, "thunder", THUNDER_DAMAGE, THUNDER_RADIUS)
		"volley":
			state.ultimate_tick = MISSILE_GAP
			launch_missile(team)
		"b_salvo":
			state.ultimate_tick = VOLLEY_SECONDS / VOLLEY_WAVES
			volley_wave(team)
		"b_hail":
			state.ultimate_tick = METEOR_SECONDS / 5.0
			sky_strike(team, "meteor", 1, METEOR_RADIUS)
		"b_spark":
			state.ultimate_tick = THUNDER_SECONDS / 6.0
			sky_strike(team, "thunder", THUNDER_DAMAGE, THUNDER_RADIUS)

func fire_ultimate(team: int) -> void:
	var state: Dictionary = powers[team]
	var id = String(state.ultimate_id)
	events.append({"kind": "ultimate", "id": id, "team": team, "p": players[team].p, "pilot": acting if acting >= 0 else team})
	match id:
		"sun_ray":
			# The first bite lands with the flash; the rest are counted out after it.
			state.ultimate_time = SUN_RAY_SECONDS
			state.ultimate_tick = SUN_RAY_TICK
			state.ultimate_shots = roundi(SUN_RAY_SECONDS / SUN_RAY_TICK) - 1
			sun_ray_bite(team)
		"sun_beam":
			state.ultimate_time = SUN_BEAM_SECONDS
			state.ultimate_tick = SUN_RAY_TICK
			state.ultimate_shots = roundi(SUN_BEAM_SECONDS / SUN_RAY_TICK) - 1
			sun_beam_bite(team)
		"meteors":
			state.ultimate_time = METEOR_SECONDS
			state.ultimate_tick = METEOR_SECONDS / METEOR_COUNT
			state.ultimate_shots = METEOR_COUNT - 1
			sky_strike(team, "meteor", METEOR_DAMAGE, METEOR_RADIUS)
		"thunder":
			state.ultimate_time = THUNDER_SECONDS
			state.ultimate_tick = THUNDER_SECONDS / THUNDER_COUNT
			state.ultimate_shots = THUNDER_COUNT - 1
			sky_strike(team, "thunder", THUNDER_DAMAGE, THUNDER_RADIUS)
		"singularity":
			state.ultimate_time = SINGULARITY_PULL
			state.ultimate_shots = 0
			events.append({"kind": "singularity", "team": team, "p": players[team].p, "seconds": SINGULARITY_PULL})
		"sentries":
			deploy_turrets(team)
		"bloom":
			bloom_bricks(team)
		"plunder":
			state.plunder_time = PLUNDER_SWAP
		"surge":
			state.surge_time = SURGE_SECONDS
			players[team].cooldown = 0.0
			events.append({"kind": "surge", "team": team, "p": players[team].p, "seconds": SURGE_SECONDS, "gain": BOOST_DAMAGE - 1})
		"volley":
			state.ultimate_time = MISSILE_GAP * MISSILE_COUNT + MISSILE_FLIGHT
			state.ultimate_tick = MISSILE_GAP
			state.ultimate_shots = MISSILE_COUNT - 1
			launch_missile(team)
		"b_charge":
			shoot(team, 1)
			if not balls.is_empty():
				balls.back().v *= 1.15
				balls.back()["amplified"] = true
		"b_quick":
			state.rapid_time = RAPID_SECONDS * 1.25
			players[team].cooldown = 0.0
		"b_fan":
			for pellet in range(AIR_PELLETS + 2):
				var angle = lerpf(-AIR_SPREAD, AIR_SPREAD, pellet / float(AIR_PELLETS + 1))
				spawn_ball(team, forward_direction(team, players[team].angle).rotated(angle), 3, AIR_DAMAGE)
				balls.back()["amplified"] = true
		"b_salvo":
			state.ultimate_time = VOLLEY_SECONDS * 0.6
			state.ultimate_tick = VOLLEY_SECONDS / VOLLEY_WAVES
			state.ultimate_shots = 2
			volley_wave(team)
		"b_hail":
			state.ultimate_time = METEOR_SECONDS
			state.ultimate_tick = METEOR_SECONDS / 5.0
			state.ultimate_shots = 4
			sky_strike(team, "meteor", 1, METEOR_RADIUS)
		"b_spark":
			state.ultimate_time = THUNDER_SECONDS * 0.5
			state.ultimate_tick = THUNDER_SECONDS / 6.0
			state.ultimate_shots = 2
			sky_strike(team, "thunder", THUNDER_DAMAGE, THUNDER_RADIUS)
		"b_patch":
			weld_bricks(team)
			for brick in bricks:
				if brick.team == team and brick.alive and int(brick.id) % 4 == 0:
					brick.hp = mini(brick.hp + 1, brick_lives)
		"b_bar":
			state.walls_time = WALLS_SECONDS * 1.2
			events.append({"kind": "walls", "team": team, "p": players[team].p})
		"b_push":
			shock_pulse(team)
		"b_slow":
			if powers[1 - team].immune_time <= 0:
				powers[1 - team].freeze_time = FREEZE_SECONDS * 1.2
			events.append({"kind": "freeze", "team": 1 - team, "p": players[1 - team].p, "seconds": FREEZE_SECONDS * 1.2})
		"b_forge":
			fire_bazooka(team)
		"b_aim":
			state.magnet_time = MAGNET_SECONDS * 1.2
			events.append({"kind": "magnet", "team": team, "p": players[team].p, "seconds": MAGNET_SECONDS * 1.2})
		"b_drill":
			state.pierce_time = PIERCE_SECONDS * 1.2
		"plating":
			state.plating_time = PLATING_SECONDS
			events.append({"kind": "plating", "team": team, "p": players[team].p, "seconds": PLATING_SECONDS, "gain": PLATING_SOAK})

func sun_ray_bite(team: int, half_width: float = SUN_RAY_HALF_WIDTH) -> void:
	ultimate_blow = true
	# A band as wide as four bricks, straight out of the pilot and past the wall.
	var origin: Vector2 = players[team].p
	var heading: Vector2 = forward_direction(team, players[team].angle)
	var reach = 3.0 * (HALF_LENGTH + HALF_WIDTH)
	var side = Vector2(-heading.y, heading.x)
	for index in range(bricks.size()):
		var brick: Dictionary = bricks[index]
		if not brick.alive or brick.team == team:
			continue
		var offset: Vector2 = brick.p - origin
		var along = offset.dot(heading)
		if along < 0 or along > reach:
			continue
		if absf(offset.dot(side)) > half_width + brick_extent.x:
			continue
		damage_brick(index, SUN_RAY_DAMAGE, team, brick.p, true)
	ultimate_blow = false
	var enemy = 1 - team
	var to_enemy: Vector2 = players[enemy].p - origin
	if to_enemy.dot(heading) > 0 and absf(to_enemy.dot(side)) <= half_width:
		ultimate_hit_player(enemy, SUN_RAY_DAMAGE, players[enemy].p)
	events.append({"kind": "sun_ray", "team": team, "p": origin, "heading": heading, "width": half_width})

func sun_beam_bite(team: int) -> void:
	# Two bricks a row: of the bricks under the beam, each row gives up the two nearest its line.
	ultimate_blow = true
	var origin: Vector2 = players[team].p
	var heading: Vector2 = forward_direction(team, players[team].angle)
	var reach = 3.0 * (HALF_LENGTH + HALF_WIDTH)
	var side = Vector2(-heading.y, heading.x)
	var rows: Dictionary = {}
	for index in range(bricks.size()):
		var brick: Dictionary = bricks[index]
		if not brick.alive or brick.team == team:
			continue
		var offset: Vector2 = brick.p - origin
		var along = offset.dot(heading)
		var across = absf(offset.dot(side))
		if along < 0 or along > reach or across > SUN_BEAM_HALF_WIDTH + brick_extent.x:
			continue
		var row = snappedf(brick.p.y, 0.1)
		if not rows.has(row):
			rows[row] = []
		rows[row].append([across, index])
	for row in rows:
		var line: Array = rows[row]
		line.sort_custom(func(a, b): return a[0] < b[0])
		for pick in line.slice(0, SUN_BEAM_PER_ROW):
			damage_brick(int(pick[1]), SUN_RAY_DAMAGE, team, bricks[int(pick[1])].p, true)
	ultimate_blow = false
	var enemy = 1 - team
	var to_enemy: Vector2 = players[enemy].p - origin
	if to_enemy.dot(heading) > 0 and absf(to_enemy.dot(side)) <= SUN_BEAM_HALF_WIDTH:
		ultimate_hit_player(enemy, SUN_RAY_DAMAGE, players[enemy].p)
	events.append({"kind": "sun_ray", "team": team, "p": origin, "heading": heading, "width": SUN_BEAM_HALF_WIDTH})

func sky_strike(team: int, kind: String, damage: int, radius: float) -> void:
	# One strike somewhere over the rival's half, inside the arena outline.
	var enemy = 1 - team
	var sign_y = 1.0 if enemy == 0 else -1.0
	var at = Vector2.ZERO
	# Rain that falls on empty floor is only a light show. Each strike picks a brick that is
	# still standing and comes down on it, scattered just enough to look like weather.
	var standing: Array = []
	for brick in bricks:
		if brick.alive and brick.team == enemy:
			standing.append(brick.p)
	if not standing.is_empty():
		var mark: Vector2 = standing[power_rng.randi_range(0, standing.size() - 1)]
		at = mark + Vector2(power_rng.randf_range(-1, 1), power_rng.randf_range(-1, 1)) * radius * 0.45
		if point_inside(walls, at):
			return sky_hit(team, kind, damage, radius, at)
	for attempt in range(12):
		at = Vector2(power_rng.randf_range(-HALF_WIDTH, HALF_WIDTH), sign_y * power_rng.randf_range(0.4, HALF_LENGTH - 0.9))
		if point_inside(walls, at):
			break
	return sky_hit(team, kind, damage, radius, at)

func sky_hit(team: int, kind: String, damage: int, radius: float, at: Vector2) -> void:
	var enemy = 1 - team
	ultimate_blow = true
	for index in range(bricks.size()):
		var brick: Dictionary = bricks[index]
		if brick.alive and brick.team != team and brick.p.distance_to(at) <= radius + brick_extent.x:
			damage_brick(index, damage, team, brick.p, true)
	ultimate_blow = false
	if players[enemy].p.distance_to(at) <= radius:
		ultimate_hit_player(enemy, damage, players[enemy].p)
	events.append({"kind": kind, "team": team, "p": at, "radius": radius})

# Rockets in the air: {team, at, t (seconds to impact), damage, radius, kind}. The damage
# lands when they do, so the blast and the broken bricks happen together.
var rockets: Array = []

func rocket_target(team: int) -> Vector2:
	# A standing brick of the rival's, scattered a little; the open floor if none is left.
	var enemy = 1 - team
	var standing: Array = []
	for brick in bricks:
		if brick.alive and brick.team == enemy:
			standing.append(brick.p)
	if not standing.is_empty():
		var mark: Vector2 = standing[power_rng.randi_range(0, standing.size() - 1)]
		var at = mark + Vector2(power_rng.randf_range(-1, 1), power_rng.randf_range(-1, 1)) * 0.35
		if point_inside(walls, at):
			return at
		return mark
	var sign_y = 1.0 if enemy == 0 else -1.0
	return Vector2(power_rng.randf_range(-HALF_WIDTH * 0.6, HALF_WIDTH * 0.6), sign_y * power_rng.randf_range(1.0, HALF_LENGTH - 1.2))

func launch_missile(team: int) -> void:
	var at = rocket_target(team)
	rockets.append({"team": team, "at": at, "t": MISSILE_FLIGHT, "damage": MISSILE_DAMAGE, "radius": MISSILE_RADIUS, "kind": "missile"})
	events.append({"kind": "missile_launch", "team": team, "p": players[team].p, "at": at, "seconds": MISSILE_FLIGHT})

func fire_bazooka(team: int) -> void:
	# Straight down the aim: it bursts on the first rival brick in its lane, or at the end
	# of the rival's half.
	var origin: Vector2 = players[team].p
	var heading: Vector2 = forward_direction(team, players[team].angle)
	players[team].aim = heading
	var side = Vector2(-heading.y, heading.x)
	# The first rival brick close to the line of fire; failing that, the one nearest to it,
	# so a rocket aimed through a gap in the wall still lands on the wall.
	var best = INF
	var nearest = INF
	var nearest_along = 0.0
	for brick in bricks:
		if not brick.alive or brick.team == team:
			continue
		var offset: Vector2 = brick.p - origin
		var along = offset.dot(heading)
		if along <= 0.3:
			continue
		var across = absf(offset.dot(side))
		if across <= 0.9 + brick_extent.x and along < best:
			best = along
		if across < nearest:
			nearest = across
			nearest_along = along
	if best == INF and nearest < INF:
		best = nearest_along
	if best != INF and best > 0.0:
		# It punches into the wall before it bursts, so the blast takes rows, not a corner.
		best += 0.8
	if best == INF:
		best = 0.0
		for step in range(1, 80):
			if not point_inside(walls, origin + heading * step * 0.25):
				break
			best = step * 0.25
	var at: Vector2 = origin + heading * best
	var flight = BAZOOKA_WINDUP + best / BAZOOKA_SPEED
	rockets.append({"team": team, "at": at, "t": flight, "damage": BAZOOKA_DAMAGE, "radius": BAZOOKA_RADIUS, "kind": "bazooka"})
	powers[team].ultimate_time = flight + 0.2
	events.append({"kind": "bazooka_fire", "team": team, "p": origin, "at": at, "heading": heading, "seconds": flight, "windup": BAZOOKA_WINDUP})

func step_rockets(dt: float) -> void:
	for index in range(rockets.size() - 1, -1, -1):
		var rocket: Dictionary = rockets[index]
		rocket.t -= dt
		if rocket.t <= 0.0:
			rockets.remove_at(index)
			sky_hit(int(rocket.team), String(rocket.kind), int(rocket.damage), float(rocket.radius), rocket.at)

func volley_wave(team: int) -> void:
	# The same fan the Leque throws, fired five times over. The pilot can keep walking the
	# arc between waves, so the five of them can be spread across the whole wall.
	var heading: Vector2 = forward_direction(team, players[team].angle)
	players[team].aim = heading
	for pellet in range(AIR_PELLETS):
		var angle = lerpf(-AIR_SPREAD, AIR_SPREAD, pellet / float(AIR_PELLETS - 1))
		spawn_ball(team, heading.rotated(angle), 3, VOLLEY_DAMAGE)
	events.append({"kind": "volley", "team": team, "p": players[team].p, "heading": heading})

func plunder_progress() -> float:
	# How far through the flight the two walls are, nought to one.
	var swap: float = maxf(powers[0].plunder_time, powers[1].plunder_time)
	return 0.0 if swap <= 0 else clampf(1.0 - swap / PLUNDER_SWAP, 0.0, 1.0)

static func float_scatter(index: int, salt: float) -> float:
	# A fixed number per brick, worked out from its index. The host and the client fly the
	# same wall without a single extra byte in the packet.
	var value: float = sin(float(index + 1) * salt) * 43758.5453
	return value - floorf(value)

func carry_bricks() -> void:
	# The two walls trade places in the air. Every brick crosses to its opposite number's
	# spot, each at its own speed, and they settle mirrored - which is the shape they both
	# already had, only now with the other side's lives in them. Positions are what the
	# aim, the shots and the AI all read, so this is the simulation moving and not a trick
	# of the camera: a brick in flight is a target where it is drawn.
	var swap: float = maxf(powers[0].plunder_time, powers[1].plunder_time)
	if swap <= 0:
		if carrying:
			carrying = false
			for brick in bricks:
				brick.p = brick.get("home", brick.p)
				cached_firing_angles.clear()
		return
	carrying = true
	var per_team: int = bricks.size() / 2
	var progress: float = 1.0 - swap / PLUNDER_SWAP
	for index in range(bricks.size()):
		var brick: Dictionary = bricks[index]
		var twin: Dictionary = bricks[(index + per_team) % bricks.size()]
		# Each brick has its own pace, so the two walls cross in a spread and not as a
		# single sheet. They all land inside the flight, whatever pace they took.
		var pace: float = 0.62 + float_scatter(index, 12.9898) * 0.95
		brick.p = Vector2(brick.home).lerp(Vector2(twin.get("home", twin.p)), pow(clampf(progress, 0.0, 1.0), pace))
	cached_firing_angles.clear()

func singularity_front(team: int) -> float:
	# Three waves come in out of the sky, and each one sweeps the whole arena: this is how
	# far in the current one has washed. Everything beyond the front has been passed over
	# and is being dragged to the core, and whatever is fired in between is caught by the
	# next sweep.
	var progress = clampf(1.0 - powers[team].ultimate_time / SINGULARITY_PULL, 0.0, 1.0)
	return SINGULARITY_REACH * (1.0 - fmod(progress * float(SINGULARITY_WAVES), 1.0))

func singularity_pull(team: int, dt: float) -> void:
	# A wave sweeps the arena and everything it washes over is dragged towards the pilot,
	# crawling and harmless on the way; what reaches the core is swallowed and counted.
	var core: Vector2 = players[team].p
	var left: float = maxf(powers[team].ultimate_time, 0.12)
	var front: float = singularity_front(team)
	var index = balls.size() - 1
	while index >= 0:
		var ball: Dictionary = balls[index]
		var offset: Vector2 = core - ball.p
		var distance = offset.length()
		if not ball.get("held", false) and distance < front:
			# Still inside the front: the wave has not washed over it yet, so it flies its
			# own course a moment longer.
			index -= 1
			continue
		if distance <= SINGULARITY_SWALLOW:
			balls.remove_at(index)
			powers[team].ultimate_shots = mini(powers[team].ultimate_shots + 1, SINGULARITY_HOLD)
			events.append({"kind": "swallow", "team": team, "p": core})
			index -= 1
			continue
		ball["held"] = true
		# Slow enough to watch, never so slow that a shot is left outside the collapse.
		var speed = maxf(distance / left, BALL_SPEED * SINGULARITY_SLOW)
		ball.v = offset / distance * speed
		ball.p += ball.v * dt
		ball.ttl = maxf(ball.ttl, left + 0.3)
		index -= 1

func brick_ranks(team: int) -> Dictionary:
	# How far back each brick of this wall stands, counted in rows from the front: the one a
	# wave meets first is row nought. Depths are snapped, because an arc or a chevron has no
	# two bricks at exactly the same distance from the goal. Only what is standing counts,
	# so the front row is always the front of what is left.
	var goal_y: float = goal_center(team).y
	var depths: Array = []
	for brick in bricks:
		if brick.alive and brick.team == team:
			var depth: float = snappedf(absf(brick.p.y - goal_y), SHOCK_ROW)
			if not depths.has(depth):
				depths.append(depth)
	depths.sort()
	depths.reverse()
	var ranks: Dictionary = {}
	for index in range(bricks.size()):
		var brick: Dictionary = bricks[index]
		if brick.alive and brick.team == team:
			ranks[index] = depths.find(snappedf(absf(brick.p.y - goal_y), SHOCK_ROW))
	return ranks

func shock_wave(team: int) -> void:
	# The core lets go in one blow instead of a fan of rounds: a wall of force that crosses
	# the whole arena and keeps going past it. Everything the vortex was holding is thrown
	# back out with it, so nobody loses the rounds they had in play.
	var core: Vector2 = players[team].p
	var enemy = 1 - team
	# Ranked over the wall that is still standing, not the one it started as. By the time
	# this is charged the front rows are usually gone, and the row the wave meets first is
	# whatever is left at the front - otherwise the whole blow would land as ones.
	var ranks: Dictionary = brick_ranks(enemy)
	var rows: Dictionary = {}
	for index in ranks.keys():
		var rank: int = int(ranks[index])
		if not rows.has(rank):
			rows[rank] = []
		rows[rank].append(index)
	# Nothing is spared: the wave is one blow across the whole wall, and the rows behind the
	# front are sheltered by taking less, not by being missed.
	var marks: Array = []
	for rank in rows.keys():
		var bite: int = SHOCK_FRONT if int(rank) == 0 else (SHOCK_SECOND if int(rank) == 1 else SHOCK_REST)
		for index in rows[rank]:
			marks.append({"p": bricks[index].p, "bite": bite})
			ultimate_blow = true
			damage_brick(index, bite, team, bricks[index].p)
			ultimate_blow = false
	ultimate_hit_player(enemy, SHOCK_PLAYER, players[enemy].p)
	for ball in balls:
		if ball.get("held", false):
			ball.held = false
			var away: Vector2 = ball.p - core
			ball.v = (away.normalized() if away.length() > 0.001 else Vector2.UP) * BALL_SPEED
			ball.ttl = BALL_LIFE
	events.append({"kind": "shock_wave", "team": team, "p": core, "marks": marks})

func deploy_turrets(team: int) -> void:
	# Two platforms in the middle of the ring, one on each side of the centre. They stand
	# in the open on purpose: they shoot for you, and they can be shot.
	for spot in TURRET_SPOTS:
		turrets.append({"id": next_id, "team": team, "p": spot, "hp": TURRET_LIVES, "cooldown": TURRET_INTERVAL * 0.5, "alive": true, "aim": forward_direction(team, 0.0)})
		next_id += 1
	events.append({"kind": "sentries", "team": team, "spots": TURRET_SPOTS.duplicate()})

func clear_line(from: Vector2, to: Vector2, team: int, watch_pilot: bool = false) -> bool:
	# Nothing of that team's wall standing between these two points — and, when it matters,
	# no pilot either: the rival stands in front of its own goal and eats anything aimed at
	# it, so a sentry firing there would only be feeding the keeper.
	var travel: Vector2 = to - from
	if watch_pilot and segment_circle(from, travel, players[team].p, 0.43 + BALL_RADIUS) >= 0:
		return false
	for brick in bricks:
		if not brick.alive or brick.team != team:
			continue
		var t = segment_box((from - brick.p).rotated(-brick.rotation), travel.rotated(-brick.rotation), Vector2.ZERO, brick_extent * brick_scale(brick.hp) + Vector2.ONE * BALL_RADIUS)
		if t >= 0 and t <= 1:
			return false
	return true

func turret_target(turret: Dictionary) -> Vector2:
	# The open goal first — a sentry that can see it takes it — and otherwise the nearest
	# brick of the rival wall.
	var enemy = 1 - int(turret.team)
	var goal = goal_center(enemy)
	# The goal only counts once that wall is gone; until then it is a shield that eats the
	# round. So a sentry takes the goal exactly when a pilot could: wall down, keeper not
	# in the way.
	if brick_count(enemy) == 0 and clear_line(turret.p, goal, enemy, true):
		return goal
	var best = Vector2.INF
	var best_distance = INF
	for brick in bricks:
		if not brick.alive or brick.team != enemy:
			continue
		var distance: float = turret.p.distance_squared_to(brick.p)
		if distance < best_distance:
			best_distance = distance
			best = brick.p
	return best

func step_turrets(dt: float) -> void:
	for turret in turrets:
		if not turret.alive:
			continue
		turret.cooldown = maxf(0.0, turret.cooldown - dt)
		var target: Vector2 = turret_target(turret)
		if target == Vector2.INF:
			continue
		turret.aim = (target - turret.p).normalized()
		if turret.cooldown > 0:
			continue
		turret.cooldown = TURRET_INTERVAL
		while balls.size() >= MAX_BALLS:
			balls.remove_at(0)
		# The sentry's round: two of damage, standard rate, and no ricochet at all.
		balls.append({"id": next_id, "owner": int(turret.team), "p": turret.p + turret.aim * (TURRET_RADIUS + 0.22), "v": turret.aim * BALL_SPEED,
			"bounces": max_bounces, "boosted": false, "damage": TURRET_DAMAGE, "ttl": BALL_LIFE, "power": 0, "ghost": false, "held": false})
		next_id += 1
		events.append({"kind": "turret_shot", "team": int(turret.team), "p": turret.p, "heading": turret.aim})

func damage_turret(index: int, damage: int, at: Vector2) -> void:
	var turret: Dictionary = turrets[index]
	if not turret.alive:
		return
	turret.hp = maxi(0, int(turret.hp) - damage)
	turret.alive = turret.hp > 0
	events.append({"kind": "turret_down" if not turret.alive else "turret_hit", "team": int(turret.team), "p": at, "hp": turret.hp})

func weld_bricks(team: int, strength: int = 1) -> void:
	# One life back on every brick of yours that has taken a hit, and nothing at all for the
	# ones already down: a patch between rounds, not a wall raised from rubble.
	var mended: Array = []
	for index in range(bricks.size()):
		var brick: Dictionary = bricks[index]
		if brick.team != team or not brick.alive or brick.hp >= brick_lives:
			continue
		brick.hp = mini(brick.hp + WELD_HEAL * strength, brick_lives)
		mended.append(index)
	events.append({"kind": "weld", "team": team, "bricks": mended, "heal": WELD_HEAL * strength, "p": players[team].p})

func steer_magnets(dt: float) -> void:
	# A magnet bends its owner's rounds towards the nearest enemy brick ahead of them. It
	# turns, it never steers: a round pointed at the wrong half of the arena stays wrong.
	for team in range(2):
		if powers[team].magnet_time <= 0:
			continue
		for ball in balls:
			if ball.owner != team or ball.get("held", false):
				continue
			var heading: Vector2 = ball.v.normalized()
			var best: Vector2 = Vector2.ZERO
			var best_gap := INF
			for brick in bricks:
				if not brick.alive or brick.team == team:
					continue
				var offset: Vector2 = brick.p - ball.p
				var reach: float = offset.length()
				if reach > MAGNET_REACH or offset.dot(heading) <= 0:
					continue
				var gap: float = absf(angle_difference(heading.angle(), offset.angle())) * reach
				if gap < best_gap:
					best_gap = gap
					best = brick.p
			if best == Vector2.ZERO:
				continue
			var pull: float = MAGNET_TURN * dt
			var wanted: float = (best - ball.p).angle()
			ball.v = ball.v.rotated(clampf(angle_difference(ball.v.angle(), wanted), -pull, pull))

func bloom_bricks(team: int) -> void:
	# Two lives back on every brick; the ones already whole grow instead.
	var healed: Array = []
	for index in range(bricks.size()):
		var brick: Dictionary = bricks[index]
		if brick.team != team or not brick.alive:
			continue
		brick.hp = mini(brick.hp + BLOOM_HEAL, BRICK_MAX_LIVES)
		healed.append(index)
	events.append({"kind": "bloom", "team": team, "bricks": healed, "heal": BLOOM_HEAL, "p": players[team].p})

func plunder_bricks(team: int) -> void:
	# Swap the two walls, brick for brick: the layout is already mirrored, so the same
	# index on the other side is the same place on the other half.
	var per_team: int = bricks.size() / 2
	for index in range(per_team):
		var mine: Dictionary = bricks[index if team == 0 else index + per_team]
		var theirs: Dictionary = bricks[index + per_team if team == 0 else index]
		var keep: int = mine.hp
		mine.hp = theirs.hp
		theirs.hp = keep
		mine.alive = mine.hp > 0
		theirs.alive = theirs.hp > 0
	events.append({"kind": "plunder", "team": team, "p": players[team].p})

func shock_pulse(team: int, strength: int = 1) -> void:
	# Sweeps the field clean and leaves the rival on the floor for a few seconds.
	var enemy = 1 - team
	balls.clear()
	if powers[enemy].immune_time <= 0:
		players[enemy].stun = maxf(players[enemy].stun, STUN_POWER_SECONDS * strength)
	else:
		events.append({"kind": "immune_block", "team": enemy, "p": players[enemy].p})
	obstacle_stun = maxf(obstacle_stun, STUN_POWER_SECONDS * strength)
	events.append({"kind": "shock", "team": team, "p": players[team].p})
	events.append({"kind": "stun", "team": enemy, "p": players[enemy].p})

static func team_walls(team: int, layout: Dictionary = {}) -> Array:
	# One slab per bank of bricks, as wide as the bank and a step in front of it.
	var own: Array = []
	for data in map_bricks(layout):
		if data.team == team:
			own.append(data)
	own.sort_custom(func(a, b): return a.p.x < b.p.x)
	var banks: Array = []
	for data in own:
		if banks.is_empty() or data.p.x - banks.back().back().p.x > WALL_GROUP_GAP:
			banks.append([data])
		else:
			banks.back().append(data)
	var sign_y = 1.0 if team == 0 else -1.0
	var slabs: Array = []
	for bank in banks:
		var min_x: float = bank.front().p.x
		var max_x: float = bank.back().p.x
		# The front of the bank is the row closest to the middle of the arena.
		var front: float = INF
		for data in bank:
			front = minf(front, absf(data.p.y))
		var y = sign_y * (front - WALL_CLEARANCE)
		var left = min_x - BRICK_EXTENT.x * narrow_of(layout) - WALL_OVERHANG
		var right = max_x + BRICK_EXTENT.x * narrow_of(layout) + WALL_OVERHANG
		if right - left <= WALL_MAX_SPAN:
			slabs.append({"a": Vector2(left, y), "b": Vector2(right, y)})
			continue
		# A wide bank keeps a hole in the middle: the rival still has a line, with work.
		var middle = (left + right) * 0.5
		slabs.append({"a": Vector2(left, y), "b": Vector2(middle - WALL_SPLIT_GAP * 0.5, y)})
		slabs.append({"a": Vector2(middle + WALL_SPLIT_GAP * 0.5, y), "b": Vector2(right, y)})
	return slabs

func drain_ultimate(team: int, strength: int = 1) -> void:
	# Pulls charge out of the rival's ultimate into your own, and breaks a wind-up in half:
	# the answer to an ultimate you can see coming.
	var enemy = 1 - team
	var steal: int = mini(DRAIN_STEAL * strength, int(powers[enemy].charge[POWER_SLOTS - 1]))
	powers[enemy].charge[POWER_SLOTS - 1] -= steal
	var cost = power_charge_cost(team, POWER_SLOTS - 1)
	if cost > 0:
		powers[team].charge[POWER_SLOTS - 1] = mini(int(powers[team].charge[POWER_SLOTS - 1]) + steal, cost)
	var broke: bool = powers[enemy].ultimate_windup > 0
	if broke:
		powers[enemy].ultimate_windup = 0.0
		powers[enemy].ultimate_id = ""
	events.append({"kind": "drain", "team": team, "p": players[team].p, "from": players[enemy].p, "stolen": steal, "interrupted": broke})

func emp_pulse(team: int, strength: int = 1) -> void:
	# Switches off everything the rival has running and sets the kit back: mirror, walls,
	# plating, thorns, magnet, piercing, ghost rounds, overload, the new shields.
	var enemy = 1 - team
	for timer_name in ["mirror_time", "walls_time", "plating_time", "thorns_time", "magnet_time", "pierce_time", "ghost_time", "surge_time", "dome_time", "slow_time", "sponge_time", "immune_time", "rapid_time", "laser_time"]:
		powers[enemy][timer_name] = 0.0
	for slot in range(POWER_SLOTS - 1):
		powers[enemy].cool[slot] += EMP_DELAY * strength
	events.append({"kind": "emp", "team": team, "p": players[team].p, "target": players[enemy].p})

func launch_mortar(team: int) -> void:
	# A shell lobbed over walls, mirror and barriers onto the rival's toughest brick at the
	# back of the wall.
	var enemy = 1 - team
	var best: int = -1
	var best_score: float = -INF
	for index in range(bricks.size()):
		var brick: Dictionary = bricks[index]
		if not brick.alive or brick.team != enemy:
			continue
		var score: float = brick.hp * 10.0 + absf(brick.p.y)
		if score > best_score:
			best_score = score
			best = index
	var at: Vector2 = bricks[best].p if best >= 0 else goal_center(enemy) * 0.8
	powers[team].mortar_time = MORTAR_FLIGHT
	powers[team].mortar_x = at.x
	powers[team].mortar_y = at.y
	players[team].cooldown = FIRE_INTERVAL
	events.append({"kind": "mortar_launch", "team": team, "p": players[team].p, "target": at, "flight": MORTAR_FLIGHT})

func mortar_land(team: int) -> void:
	var at = Vector2(powers[team].mortar_x, powers[team].mortar_y)
	for index in range(bricks.size()):
		var brick: Dictionary = bricks[index]
		if brick.alive and brick.team != team and brick.p.distance_to(at) <= MORTAR_RADIUS:
			damage_brick(index, (MORTAR_DAMAGE * int(powers[team].get("mortar_strength", 1))), team, brick.p, true)
	var enemy = 1 - team
	if players[enemy].p.distance_to(at) <= MORTAR_RADIUS:
		damage_player(enemy, (MORTAR_DAMAGE * int(powers[team].get("mortar_strength", 1))), at)
	events.append({"kind": "mortar", "team": team, "p": at, "radius": MORTAR_RADIUS})

func cluster_burst(ball: Dictionary) -> void:
	# The shell breaks into shards that fan out from where it struck, one bounce each.
	var back: Vector2 = -ball.v.normalized()
	for k in range((CLUSTER_SHARDS * int(ball.get("strength", 1)))):
		var heading: Vector2 = back.rotated(lerpf(-1.3, 1.3, k / float((CLUSTER_SHARDS * int(ball.get("strength", 1))) - 1)))
		while balls.size() >= MAX_BALLS:
			balls.remove_at(0)
		balls.append({"id": next_id, "owner": ball.owner, "p": ball.p + heading * 0.2, "v": heading * BALL_SPEED * 0.85, "bounces": max_bounces - 1, "boosted": false, "damage": 1, "ttl": 0.9, "power": 7, "ghost": false})
		next_id += 1
	events.append({"kind": "cluster", "team": ball.owner, "p": ball.p})

func absorb_ball(ball: Dictionary, defender: int) -> void:
	# The sponge swallows the round and turns it into charge for every button.
	for index in range(POWER_SLOTS):
		var cost = power_charge_cost(defender, index)
		if cost > 0 and powers[defender].charge[index] < cost:
			powers[defender].charge[index] += 1
			if powers[defender].charge[index] == cost:
				events.append({"kind": "power_ready", "power": index, "team": defender, "p": players[defender].p})
	events.append({"kind": "absorb", "team": defender, "p": ball.p})

func rebuild_bricks(team: int, strength: int = 1) -> void:
	# Bring fallen bricks back whole, starting with the ones closest to the goal.
	var fallen: Array = []
	for index in range(bricks.size()):
		if bricks[index].team == team and not bricks[index].alive:
			fallen.append(index)
	fallen.sort_custom(func(a, b): return absf(bricks[a].p.y) > absf(bricks[b].p.y))
	var restored: Array = []
	for index in fallen.slice(0, REBUILD_BRICKS * strength):
		bricks[index].hp = brick_lives
		bricks[index].alive = true
		restored.append(index)
	events.append({"kind": "rebuild", "team": team, "bricks": restored, "p": players[team].p, "gain": brick_lives})

func step_laser(team: int, dt: float) -> void:
	var state: Dictionary = powers[team]
	if state.laser_time <= 0:
		return
	state.laser_time = maxf(0.0, state.laser_time - dt)
	state.laser_tick -= dt
	if state.laser_tick > 0 or state.laser_time <= 0:
		return
	state.laser_tick = LASER_TICK
	fire_laser(team)

func laser_length(origin: Vector2, heading: Vector2) -> float:
	# Sweep to the inner face, without the old quarter-unit overshoot through walls.
	var limit = 2.0 * (HALF_LENGTH + HALF_WIDTH)
	var direction = heading.normalized()
	var reach = limit
	for i in range(walls.size()):
		var contact = sweep_capsule(origin, direction * limit, walls[i], walls[(i + 1) % walls.size()], PERIMETER_RADIUS + LASER_WIDTH * 0.5)
		if contact.t >= 0.0 and contact.t <= 1.0:
			reach = minf(reach, contact.t * limit)
	return reach

func laser_path(origin: Vector2, heading: Vector2) -> Array:
	# The whole folded beam: the corner it meets, the one after that, and so on. Reflected
	# off the arena outline the same way a shot is, up to LASER_BOUNCES times.
	var points: Array = [origin]
	var at = origin
	var way = heading
	for fold in range(LASER_BOUNCES + 1):
		var reach = laser_length(at, way)
		var hit = at + way * reach
		points.append(hit)
		if fold == LASER_BOUNCES:
			break
		# Which wall it landed on decides where it goes next.
		var normal = Vector2.ZERO
		var closest = INF
		for i in range(walls.size()):
			var a: Vector2 = walls[i]
			var b: Vector2 = walls[(i + 1) % walls.size()]
			var edge: Vector2 = b - a
			var t = clampf((hit - a).dot(edge) / maxf(edge.length_squared(), 0.0001), 0, 1)
			var distance: float = hit.distance_to(a.lerp(b, t))
			if distance < closest:
				closest = distance
				normal = Vector2(-edge.y, edge.x).normalized()
		if normal == Vector2.ZERO:
			break
		way = way.bounce(normal).normalized()
		# Step off the wall so the next leg does not start outside the arena.
		at = hit + way * 0.06
	return points

func fire_laser(team: int) -> void:
	var origin: Vector2 = players[team].p
	var heading: Vector2 = forward_direction(team, players[team].angle)
	var path: Array = laser_path(origin, heading)
	var hit: Array = []
	var enemy = 1 - team
	var caught_pilot = false
	for leg in range(path.size() - 1):
		var from: Vector2 = path[leg]
		var travel: Vector2 = path[leg + 1] - from
		for index in range(bricks.size()):
			var brick: Dictionary = bricks[index]
			if not brick.alive or brick.team == team or hit.has(index):
				continue
			var extent = brick_extent * brick_scale(brick.hp) + Vector2.ONE * LASER_WIDTH
			var t = segment_box((from - brick.p).rotated(-brick.rotation), travel.rotated(-brick.rotation), Vector2.ZERO, extent)
			if t >= 0:
				hit.append(index)
		if segment_circle(from, travel, players[enemy].p, 0.43 + LASER_WIDTH) >= 0:
			caught_pilot = true
	for index in hit:
		damage_brick(index, LASER_DAMAGE, team, bricks[index].p, true)
	if caught_pilot:
		damage_player(enemy, 1, players[enemy].p)
	events.append({"kind": "laser", "team": team, "p": origin, "heading": heading, "length": origin.distance_to(path[1]), "path": path})

func credit_destroyed_brick(team: int) -> void:
	powers[team].destroyed += 1
	# The 3 v 3 wingmen charge their own kits off the same bricks.
	for index in range(2 + team, players.size(), 2):
		var kit: Array = players[index].get("kit", [])
		for slot in range(mini(kit.size(), POWER_SLOTS)):
			var entry: Dictionary = Powers.entry(String(kit[slot]))
			if not entry.is_empty():
				players[index].charge[slot] = mini(int(players[index].charge[slot]) + 1, int(entry.charge))
	for index in range(POWER_SLOTS):
		var cost = power_charge_cost(team, index)
		if cost <= 0:
			continue
		var previous: int = powers[team].charge[index]
		powers[team].charge[index] = mini(previous + 1, cost)
		if previous < cost and powers[team].charge[index] == cost:
			events.append({"kind": "power_ready", "power": index, "team": team, "p": players[team].p})

# What the shields have held back but not yet rounded off, per side: 45% of a blow of 1
# is not a whole life, so the fractions are kept and the average comes out exact.
var shield_carry = [0.0, 0.0]

func shielded(team: int) -> bool:
	var state: Dictionary = powers[team]
	return state.dome_time > 0 or state.walls_time > 0 or state.mirror_time > 0 or state.sponge_time > 0 \
		or state.immune_time > 0 or state.plating_time > 0

func absorb(team: int, damage: int) -> int:
	# The part of an ultimate's blow that gets through a shield.
	var kept: float = damage * (1.0 - SHIELD_ABSORB) + shield_carry[team]
	var whole: int = int(floor(kept + 0.0001))
	shield_carry[team] = maxf(0.0, kept - whole)
	return whole

func damage_brick(index: int, damage: int, owner: int, at: Vector2, mark: bool = false, incoming: Vector2 = Vector2.ZERO) -> void:
	var brick: Dictionary = bricks[index]
	if not brick.alive or brick.team == owner:
		return
	if ultimate_blow and shielded(brick.team):
		damage = absorb(brick.team, damage)
		if damage <= 0:
			events.append({"kind": "brick_hit", "p": at, "team": brick.team, "soaked": true, "bite": 0, "brick_id": index, "heading": incoming, "defense_open": false})
			return
	# Crystal plating soaks a life off every blow that lands, whatever threw it.
	var bite: int = maxi(0, damage - (PLATING_SOAK if powers[brick.team].plating_time > 0 else 0))
	brick.hp = maxi(0, brick.hp - bite)
	brick.alive = brick.hp > 0
	# `mark`: an ultimate landed this one, so the arena floats the number it took. Ordinary
	# fire says nothing - forty numbers a round would be noise, not information.
	events.append({"kind": "brick" if not brick.alive else "brick_hit", "p": at, "team": brick.team, "soaked": bite <= 0, "bite": bite if mark else 0, "brick_id": index, "heading": incoming, "defense_open": not brick.alive and brick_count(brick.team) == 0})
	if not brick.alive:
		cached_firing_angles.clear()
		credit_destroyed_brick(owner)

func ultimate_hit_player(team: int, damage: int, at: Vector2) -> void:
	# What an ultimate does to a pilot it catches: the damage, and then a moment on the
	# floor. Worth more than the life it takes, most of the time. A shield takes its share.
	if shielded(team):
		damage = absorb(team, damage)
	if damage > 0:
		damage_player(team, damage, at)
	if players[team].stun < ULTIMATE_STUN and powers[team].immune_time <= 0:
		players[team].stun = ULTIMATE_STUN
		events.append({"kind": "stun", "p": at, "team": team})

func damage_player(index: int, damage: int, at: Vector2) -> void:
	# `index` is the pilot: the team's leader for 0 and 1 (so a team works here too), a wingman
	# of the squad map past that.
	var team: int = index % 2
	if players[index].stun > 0:
		return
	players[index].hp = maxi(0, players[index].hp - damage)
	events.append({"kind": "player_hit", "p": at, "team": team, "pilot": index})
	if players[index].hp <= 0 and powers[team].immune_time <= 0:
		players[index].stun = STUN_SECONDS
		events.append({"kind": "stun", "p": at, "team": team, "pilot": index})

func explode(ball: Dictionary) -> void:
	for index in range(bricks.size()):
		var brick: Dictionary = bricks[index]
		if brick.alive and brick.team != ball.owner and brick.p.distance_to(ball.p) <= EXPLOSION_RADIUS:
			damage_brick(index, (EXPLOSION_DAMAGE * int(ball.get("strength", 1))), ball.owner, brick.p, true)
	var enemy: int = 1 - int(ball.owner)
	if players[enemy].p.distance_to(ball.p) <= EXPLOSION_RADIUS:
		damage_player(enemy, (EXPLOSION_DAMAGE * int(ball.get("strength", 1))), ball.p)
	events.append({"kind": "explosion", "p": ball.p, "team": ball.owner, "radius": EXPLOSION_RADIUS})

func aim_error(team: int, angle: float, target: Vector2) -> float:
	# How far the pilot standing at this point of the rail is turned away from the target.
	var from = track_position(team, angle)
	return angle_difference(forward_direction(team, angle).angle(), (target - from).angle())

func direct_angle(team: int, target: Vector2) -> float:
	# The place on the rail from which the pilot points straight at a spot. Walking right
	# always swings the aim right, so the error crosses zero exactly once: halve the arc
	# until it is found. Costs microseconds and never walks away from the answer.
	var low = -track_limit
	var high = track_limit
	var low_error = aim_error(team, low, target)
	var high_error = aim_error(team, high, target)
	if low_error * high_error > 0.0:
		# The target lies outside what this rail can cover: the nearest end is the answer.
		return low if absf(low_error) < absf(high_error) else high
	for pass_index in range(22):
		var middle = (low + high) * 0.5
		var error = aim_error(team, middle, target)
		if error * low_error <= 0.0:
			high = middle
			high_error = error
		else:
			low = middle
			low_error = error
	return (low + high) * 0.5

func firing_angles(team: int, _samples: int = 0) -> Array:
	# One entry per enemy brick still standing, sorted along the arc. No ball is simulated
	# here: sweeping 31 predicted shots used to cost 58 ms and froze the frame.
	if cached_firing_angles.has(team):
		return cached_firing_angles[team]
	var found: Array = []
	for index in range(bricks.size()):
		var brick: Dictionary = bricks[index]
		if not brick.alive or brick.team == team:
			continue
		var angle = direct_angle(team, brick.p)
		# Bricks stacked exactly behind one another share an angle; keep one of them. The
		# whole wall only spans about a third of a radian, and the turn is eased off at the
		# ends of the arc, so this window has to be very tight or most targets disappear.
		var duplicate = false
		for option in found:
			if absf(option.angle - angle) < 0.001:
				duplicate = true
				break
		if duplicate:
			continue
		found.append({"angle": angle, "brick": index, "p": brick.p})
	found.sort_custom(func(a, b): return a.angle < b.angle)
	cached_firing_angles[team] = found
	return found

func boost_angles(team: int) -> Array:
	# The places on the arc from which the pilot points at the middle of each accelerator.
	var found: Array = []
	for pad in boost_pads:
		var mark: Vector2 = pad.p + pad.n * (PERIMETER_RADIUS + BALL_RADIUS)
		var angle: float = direct_angle(team, mark)
		if absf(aim_error(team, angle, mark)) < 0.002:
			found.append(angle)
	return found

func assist_heading(team: int) -> Vector2:
	# Small magnetism: if a brick, or the middle of an accelerator, sits within a degree or so
	# of where the pilot points, the round leaves straight at it. Pure geometry, no prediction.
	var player: Dictionary = players[team]
	if team != assist_team:
		return player.aim
	var best: Vector2 = player.aim
	var best_gap: float = ASSIST_ANGLE
	var marks: Array = []
	for option in firing_angles(team): marks.append(option.p)
	for pad in boost_pads: marks.append(pad.p + pad.n * (PERIMETER_RADIUS + BALL_RADIUS))
	for mark in marks:
		var way: Vector2 = (mark - player.p).normalized()
		var gap: float = absf(player.aim.angle_to(way))
		if gap < best_gap:
			best_gap = gap
			best = way
	return best

func shoot(team: int, power: int = 0) -> void:
	# The machine gun keeps the cadence of its own stream; every other shot is single.
	var surged: bool = powers[team].surge_time > 0
	var bite: int = BOOST_DAMAGE if surged else 1
	if power == 2:
		var pilot: Dictionary = players[team]
		pilot.cooldown = RAPID_INTERVAL
		spawn_ball(team, assist_heading(team), power, bite, surged)
		events.append({"kind": "shot", "p": pilot.p, "team": team, "power": power, "pilot": acting if acting >= 0 else team})
		return
	var p: Dictionary = players[team]
	p.aim = forward_direction(team, p.angle)
	p.cooldown = (SURGE_INTERVAL if surged else FIRE_INTERVAL) * (FREEZE_FIRE if powers[team].freeze_time > 0 else 1.0)
	spawn_ball(team, assist_heading(team), power, bite, surged)
	events.append({"kind": "shot", "p": p.p, "team": team, "power": power, "pilot": acting if acting >= 0 else team})

func spawn_ball(team: int, heading: Vector2, power: int, damage: int = 1, boosted: bool = false) -> void:
	# Shots no longer expire against a wall, so a full arena drops the oldest one instead
	# of silently refusing to fire.
	while balls.size() >= MAX_BALLS:
		balls.remove_at(0)
	balls.append({"id": next_id, "owner": team, "pilot": acting if acting >= 0 else team, "p": players[team].p + heading * 0.64, "v": heading * BALL_SPEED, "bounces": 0, "boosted": boosted, "damage": damage, "ttl": BALL_LIFE, "power": power, "ghost": powers[team].ghost_time > 0})
	next_id += 1

func target_bricks(owner: int) -> Dictionary:
	# The bricks a shot from `owner` can hit, flattened into packed arrays once per forecast.
	# Nothing changes while a forecast runs, so every one of its sub-steps can reuse this.
	var index = PackedInt32Array()
	var at = PackedVector2Array()
	var turn = PackedFloat32Array()
	var reach = PackedVector2Array()
	for i in range(bricks.size()):
		var brick: Dictionary = bricks[i]
		if not brick.alive or brick.team == owner:
			continue
		index.append(i)
		at.append(brick.p)
		turn.append(brick.rotation)
		reach.append(brick_extent * brick_scale(brick.hp) + Vector2.ONE * BALL_RADIUS)
	return {"index": index, "p": at, "rotation": turn, "extent": reach}

func advance_ball(ball: Dictionary, dt: float, sweep_obstacles: bool = false, preview: bool = false, future_time: float = 0.0, _shooter_position: Vector2 = Vector2.ZERO, targets: Dictionary = {}) -> Dictionary:
	# Prediction uses the same collisions, but only mutates its private projectile.
	var remaining = dt
	for _iteration in range(8):
		if remaining <= 0.00001:
			return {}
		var start: Vector2 = ball.p
		var travel: Vector2 = ball.v * remaining
		var best = 1.01
		var kind = ""
		var struck_boost := false
		var target = -1
		var normal = Vector2.ZERO
		var surface_velocity = Vector2.ZERO
		var bounds_min = start.min(start + travel) - Vector2.ONE * 0.50
		var bounds_max = start.max(start + travel) + Vector2.ONE * 0.50
		# The swept segment's own box: whatever is further from it than its reach cannot be
		# struck on this step, and is skipped before any real test.
		var low: Vector2 = start.min(start + travel)
		var high: Vector2 = start.max(start + travel)
		if not brick_grid.is_empty() and not carrying:
			# (While a plunder carries the walls across, the bricks are not in their cells.)
			if bounds_max.x < grid_low.x or bounds_min.x > grid_high.x or bounds_max.y < grid_low.y or bounds_min.y > grid_high.y:
				pass
			else:
				# Only the cells the swept shot can touch: a brick's box never reaches half a
				# metre past its centre, the same margin the bounds above carry.
				for cy in range(floori(bounds_min.y), floori(bounds_max.y) + 1):
					for cx in range(floori(bounds_min.x), floori(bounds_max.x) + 1):
						var bucket = brick_grid.get(Vector2i(cx, cy))
						if bucket == null:
							continue
						for i in bucket:
							var brick: Dictionary = bricks[i]
							if not brick.alive or brick.team == ball.owner:
								continue
							var t = segment_box((start - brick.p).rotated(-brick.rotation), travel.rotated(-brick.rotation), Vector2.ZERO, brick_extent * brick_scale(brick.hp) + Vector2.ONE * BALL_RADIUS)
							if t >= 0 and t < best:
								best = t
								kind = "brick"
								target = i
		elif not targets.is_empty():
			var spots: PackedVector2Array = targets.p
			var turns: PackedFloat32Array = targets.rotation
			var reaches: PackedVector2Array = targets.extent
			for k in range(spots.size()):
				var spot: Vector2 = spots[k]
				if spot.x < bounds_min.x or spot.x > bounds_max.x or spot.y < bounds_min.y or spot.y > bounds_max.y:
					continue
				var t = segment_box((start - spot).rotated(-turns[k]), travel.rotated(-turns[k]), Vector2.ZERO, reaches[k])
				if t >= 0 and t < best:
					best = t
					kind = "brick"
					target = targets.index[k]
		else:
			for i in range(bricks.size()):
				if not bricks[i].alive or bricks[i].team == ball.owner:
					continue
				var brick: Dictionary = bricks[i]
				if brick.p.x < bounds_min.x or brick.p.x > bounds_max.x or brick.p.y < bounds_min.y or brick.p.y > bounds_max.y:
					continue
				var t = segment_box((start - brick.p).rotated(-brick.rotation), travel.rotated(-brick.rotation), Vector2.ZERO, brick_extent * brick_scale(brick.hp) + Vector2.ONE * BALL_RADIUS)
				if t >= 0 and t < best:
					best = t
					kind = "brick"
					target = i
		for index in range(players.size()):
			# `target` is the pilot struck: the team's leader for 0 and 1, a wingman past that.
			if index % 2 == ball.owner:
				continue
			var body: Vector2 = players[index].p
			if body.x < low.x - 0.6 or body.x > high.x + 0.6 or body.y < low.y - 0.6 or body.y > high.y + 0.6:
				continue
			var t = segment_circle(start, travel, body, 0.43 + BALL_RADIUS)
			if t >= 0 and t < best:
				best = t
				kind = "player"
				target = index
		for index in range(turrets.size()):
			var turret: Dictionary = turrets[index]
			if not turret.alive or int(turret.team) == ball.owner:
				continue
			var t = segment_circle(start, travel, turret.p, TURRET_RADIUS + BALL_RADIUS)
			if t >= 0 and t < best:
				best = t
				kind = "turret"
				target = index
		# Sweep against moving bumpers in their relative frame, including post-bounce time.
		for obstacle in (obstacles if not ball.get("ghost", false) else []):
			var id: int = obstacle.id
			if id < obstacle_home.size():
				var home: Vector2 = obstacle_home[id]
				var reach: float = obstacle_reach[id]
				if home.x < low.x - reach or home.x > high.x + reach or home.y < low.y - reach or home.y > high.y + reach:
					continue
			var obstacle_start: Vector2 = obstacle.previous + obstacle.v * (dt - remaining) if sweep_obstacles else obstacle.p
			var movement: Vector2 = obstacle.v * remaining if sweep_obstacles else Vector2.ZERO
			if preview:
				obstacle_start = obstacle_at(obstacle.id, future_time + dt - remaining)
				movement = obstacle_at(obstacle.id, future_time + dt) - obstacle_start
			var t = segment_circle(start, travel - movement, obstacle_start, obstacle.get("radius", OBSTACLE_RADIUS) + BALL_RADIUS)
			if t >= 0 and t < best:
				best = t
				kind = "obstacle"
				struck_boost = obstacle.get("boost", false)
				normal = (start + travel * t - (obstacle_start + movement * t)).normalized()
				surface_velocity = movement / remaining if preview else (obstacle.v if sweep_obstacles else Vector2.ZERO)
		# The goal shield becomes a scoring zone after BOTH enemy banks are cleared.
		for team in range(2):
			var t = segment_circle(start, travel, goal_center(team), GOAL_RADIUS + BALL_RADIUS)
			if t >= 0 and t < best:
				best = t
				kind = "goal" if brick_count(team) == 0 else "wall"
				target = 1 - team
				normal = (start + travel * t - goal_center(team)).normalized()
		var solid_barriers: Array = barriers if not ball.get("ghost", false) else []
		if not ball.get("ghost", false):
			# Raised walls only stop the other side's shots, like the bricks they cover.
			for defender in range(2):
				if defender != ball.owner and powers[defender].walls_time > 0:
					solid_barriers = solid_barriers + wall_slabs[defender]
		for barrier in solid_barriers:
			var fence_low: Vector2 = Vector2(barrier.a).min(barrier.b) - Vector2.ONE * (BARRIER_RADIUS + BALL_RADIUS)
			var fence_high: Vector2 = Vector2(barrier.a).max(barrier.b) + Vector2.ONE * (BARRIER_RADIUS + BALL_RADIUS)
			if fence_high.x < low.x or fence_low.x > high.x or fence_high.y < low.y or fence_low.y > high.y:
				continue
			var contact = sweep_capsule(start, travel, barrier.a, barrier.b, BARRIER_RADIUS + BALL_RADIUS)
			if contact.t < best:
				best = contact.t
				kind = "wall"
				normal = contact.normal
		var rim := false
		for i in range(walls.size()):
			var a: Vector2 = walls[i]
			var b: Vector2 = walls[(i + 1) % walls.size()]
			var radius = PERIMETER_RADIUS + BALL_RADIUS
			if maxf(a.x, b.x) + radius < low.x or minf(a.x, b.x) - radius > high.x or maxf(a.y, b.y) + radius < low.y or minf(a.y, b.y) - radius > high.y:
				continue
			var contact = sweep_capsule(start, travel, a, b, radius)
			var inward = Vector2(-(b-a).y, (b-a).x).normalized()
			var closest = Geometry2D.get_closest_point_to_segment(start, a, b)
			if start.distance_to(closest) < radius and travel.dot(inward) < 0:
				contact = {"t": 0.0, "normal": inward}
			if contact.t < best:
				best = contact.t
				kind = "wall"
				normal = contact.normal
				rim = true
		if rim:
			var touch: Vector2 = start + travel * best
			for pad in boost_pads:
				var off: Vector2 = touch - pad.p
				if absf(off.dot(pad.along)) <= BOOST_HALF and absf(off.dot(pad.n)) < 0.7:
					kind = "boost"
					break
		if kind == "":
			ball.p += travel
			return {}
		ball.p = start + travel * best
		if preview and kind in ["brick", "player", "goal", "turret"]:
			return {"kind": kind, "target": target, "damage": ball.get("damage", 1)}
		match kind:
			"brick":
				if not preview and powers[bricks[target].team].sponge_time > 0:
					absorb_ball(ball, bricks[target].team)
					balls.erase(ball)
					return {"kind": "absorbed", "target": target}
				if powers[bricks[target].team].mirror_time > 0:
					# The cape hands the shot back as a boosted round: faster, harder and
					# out of ricochets, so it has to find a target on the way home.
					ball.owner = bricks[target].team
					ball.v = -ball.v.normalized() * BALL_SPEED * BOOST_SPEED
					ball.boosted = true
					ball.damage = BOOST_DAMAGE
					ball.p += ball.v.normalized() * 0.02
					ball.bounces = max_bounces
					if not preview:
						events.append({"kind": "mirror", "p": ball.p, "team": bricks[target].team})
					remaining *= 1.0 - best
					continue
				var was_alive: bool = bricks[target].alive
				if not preview and int(ball.get("power", 0)) == 4:
					events.append({"kind": "sniper_hit", "team": ball.owner, "p": ball.p, "heading": ball.v.normalized()})
				# A round thrown by a power, or turbocharged by a bumper, says what it took;
				# a plain shot does not, or every round would drag a number behind it.
				var spoken: bool = int(ball.get("power", 0)) > 0 or ball.get("boosted", false)
				damage_brick(target, int(ball.get("damage", 1)), ball.owner, ball.p, spoken, ball.v.normalized())
				if not preview and powers[bricks[target].team].thorns_time > 0:
					# Thorns: breaking against this wall costs the pilot that threw it.
					damage_player(ball.owner, THORNS_BITE, ball.p)
					events.append({"kind": "thorns_bite", "team": bricks[target].team, "p": ball.p})
				if powers[ball.owner].pierce_time > 0 and was_alive and not bricks[target].alive:
					# Armour piercing: the round carries on through the brick it broke.
					ball.p += ball.v.normalized() * 0.08
					remaining *= 1.0 - best
					continue
				if ball.get("power", 0) == 1:
					explode(ball)
				elif ball.get("power", 0) == 5 and not preview:
					cluster_burst(ball)
				balls.erase(ball)
				return {"kind": kind, "target": target}
			"turret":
				# A sentry soaks the shot: five lives, like a pilot, and then it is gone.
				damage_turret(target, int(ball.get("damage", 1)), ball.p)
				if ball.get("power", 0) == 1:
					explode(ball)
				balls.erase(ball)
				return {"kind": kind, "target": target}
			"player":
				# Enemy hits remove one life. At zero, the pilot is disabled briefly;
				# own shots are excluded from collision detection above.
				var hit_team: int = target % 2
				if ball.get("power", 0) == 1:
					explode(ball)
				elif ball.get("power", 0) == 4:
					# The marksman's round puts the pilot down.
					damage_player(target, 2, ball.p)
					if not preview and powers[hit_team].immune_time <= 0 and players[target].stun < SNIPER_STUN:
						players[target].stun = SNIPER_STUN
						events.append({"kind": "stun", "p": ball.p, "team": hit_team, "pilot": target})
					elif not preview and powers[hit_team].immune_time > 0:
						events.append({"kind": "immune_block", "team": hit_team, "p": players[target].p})
					if not preview:
						events.append({"kind": "sniper_hit", "team": ball.owner, "p": ball.p, "heading": ball.v.normalized()})
				else:
					damage_player(target, 1, ball.p)
					if ball.get("power", 0) == 5 and not preview:
						cluster_burst(ball)
				balls.erase(ball)
				return {"kind": kind, "target": target}
			"goal":
				scores[target] += 1
				winner = target
				phase = "finished" if scores[target] >= WIN_SCORE else "goal"
				timer = 2.2
				events.append({"kind": "goal", "p": ball.p, "team": target})
				balls.clear()
				return {"kind": kind, "target": target}
			"wall", "boost", "obstacle":
				if ball.get("power", 0) == 5 and not preview:
					# The shell does not bounce: it bursts on the first thing it meets.
					cluster_burst(ball)
					balls.erase(ball)
					return {"kind": "spent"}
				# Every surface reflects, up to the map's limit: after that the shot fades.
				ball.bounces += 1
				if ball.get("power", 0) == 6:
					# The ricochet round hits harder with every surface behind it.
					ball.damage = 2
				if ball.bounces > max_bounces:
					# Out of ricochets: the shot fades against this surface.
					if preview:
						return {"kind": "spent"}
					if ball.get("power", 0) == 1:
						explode(ball)
					balls.erase(ball)
					events.append({"kind": "spent", "p": ball.p, "team": ball.owner, "surface": kind, "heading": ball.v.normalized()})
					return {"kind": "spent"}
				if kind == "obstacle":
					# Reflect relative to the moving surface, preserving the arcade shot speed.
					var shot_speed: float = ball.v.length()
					ball.v = ((ball.v - surface_velocity).bounce(normal) + surface_velocity).normalized() * shot_speed
				else:
					ball.v = ball.v.bounce(normal)
				if kind == "obstacle" and struck_boost:
					# A gold bumper boosts like the side accelerators.
					kind = "boost"
				if kind == "boost":
					ball.v = ball.v.normalized() * BALL_SPEED * BOOST_SPEED
					ball.boosted = true
					ball.damage = BOOST_DAMAGE
				ball.p += normal * 0.005
				if not preview:
					events.append({"kind": "boost" if kind == "boost" else "bounce", "p": ball.p, "team": ball.owner, "surface": kind, "heading": ball.v.normalized(), "power": int(ball.get("power", 0))})
				remaining *= 1.0 - best
	return {}

func brick_count(team: int) -> int:
	var count = 0
	for brick in bricks:
		if brick.team == team and brick.alive:
			count += 1
	return count

func ai_command() -> Dictionary:
	if phase != "play" or players[1].stun > 0:
		return {"move": Vector2.ZERO, "fire": false}
	# Spread a fine search across frames instead of running a full planner every tick: four
	# candidates per scan gap (bounded trajectory work on mobile, even on Hard), paid out one
	# at a time as the budget accrues so no single frame carries a whole batch.
	var scan_gap = 0.04 if ai_level >= 2 else 0.05
	ai_scan_budget = minf(ai_scan_budget + maxf(elapsed - ai_next_scan, 0.0) / scan_gap * 4.0, 4.0)
	ai_next_scan = elapsed
	while ai_scan_budget >= 1.0:
		ai_scan_budget -= 1.0
		if ai_scan_index == 0:
			ai_best_score = ai_angle_score(ai_target_angle)
		# The step follows the arc, so the scan always covers it end to end.
		var angle = 0.0 if ai_scan_index == 0 else ceilf(ai_scan_index / 2.0) * (track_limit / 24.0) * (1 if ai_scan_index % 2 else -1)
		var score = ai_angle_score(angle)
		if score > ai_best_score + 0.05:
			ai_best_score = score
			ai_target_angle = angle
		ai_scan_index = (ai_scan_index + 1) % 49
		if ai_scan_index == 0:
			break
	var level: Dictionary = ai_profile if not ai_profile.is_empty() else AI_LEVELS[clampi(ai_level, 0, AI_LEVELS.size() - 1)]
	var p: Vector2 = players[1].p
	var dodge = 0.0
	for ball in balls:
		if ball.owner == 0 and ball.v.y < -1:
			var arrival: float = (p.y - ball.p.y) / ball.v.y
			if arrival > 0 and arrival < 0.5:
				var x: float = ball.p.x + ball.v.x * arrival
				if absf(x - p.x) < 0.85:
					dodge += 1.0 if p.x > x else -1.0
	if not level.dodge:
		dodge = 0.0
	var move = Vector2(clampf((ai_target_angle - players[1].angle) * 8, -1, 1) * level.move, 0)
	if dodge != 0:
		# At the track boundary, evade inward instead of getting stuck against the end.
		if absf(players[1].angle + dodge * 0.12) > track_limit:
			dodge = -signf(players[1].angle)
		move.x = clampf(dodge, -1, 1) * level.move
		return {"move": move, "fire": false, "power": ai_evasive_power(level) if ai_level > 0 else -1, "_ai": true}
	var fire = false
	var power = -1
	var outcome: Dictionary = {}
	if players[1].cooldown <= 0 and elapsed >= ai_next_fire_check:
		ai_next_fire_check = elapsed + 0.10
		outcome = predict_shot(1, players[1].angle)
		fire = shot_value(outcome) > 0
		if fire:
			# Hold this validated angle on the firing frame; movement is the only aiming.
			move = Vector2.ZERO
			ai_next_fire_check = elapsed + 0.10 + level.fire_gap
	# Evaluate powers independently of weapon cooldown and fire cadence. A ready
	# shield/heal or ultimate must not wait for the next basic shot to be considered.
	if elapsed >= ai_next_decision and elapsed >= ai_next_power:
		ai_next_decision = elapsed + (0.12 if ai_level > 1 else (0.16 if ai_level == 1 else 0.5))
		if outcome.is_empty(): outcome = predict_shot(1, players[1].angle)
		var aimed = shot_value(outcome) > 0
		if ai_level > 0 and team_health(1) < wall_health_full(1) * 0.45:
			power = ai_defensive_power(level)
		if power < 0: power = ai_ultimate(level, aimed)
		if power < 0 and ai_level > 0: power = ai_defensive_power(level)
		if power < 0: power = ai_power(outcome, level)
		if power < 0 and aimed: power = ai_slot(["air"], level)
		if power < 0: power = ai_defensive_power(level)
		if power >= 0 and aimed: move = Vector2.ZERO
	return {"move": move, "fire": fire, "power": power, "_ai": true}

func ai_evasive_power(level: Dictionary) -> int:
	if elapsed < ai_next_decision or elapsed < ai_next_power: return -1
	ai_next_decision = elapsed + 0.18
	var defensive = ai_defensive_power(level)
	if defensive >= 0: return defensive
	if power_id(1, POWER_SLOTS - 1) in ["singularity", "plating", "bloom", "plunder", "b_patch", "b_bar", "b_push", "sentries"]:
		return ai_ultimate(level, false)
	return -1

func ai_power(outcome: Dictionary, level: Dictionary) -> int:
	# The boss only spends a power on a shot already worth taking, and the heavier
	# burst goes first so it does not sit unused behind the cheaper blast.
	if elapsed < ai_next_power or outcome.get("kind", "") not in ["brick", "goal"]:
		return -1
	# Heavier powers first, so a cheap one does not keep the expensive kit idle.
	var wanted = ["pierce", "rapid", "magnet", "stun", "blast", "ghost"]
	if ai_beam_target(): wanted.push_front("laser")
	return ai_slot(wanted, level)

func ai_ultimate(level: Dictionary, aimed: bool) -> int:
	# Check availability and tactical value independently from the basic weapon.
	if elapsed < float(level.get("ultimate_wait", 30.0)) or elapsed < ai_next_power or elapsed < ai_next_ultimate:
		return -1
	var id = power_id(1, POWER_SLOTS - 1)
	if not Powers.relic(id).is_empty() and can_activate_power(1, POWER_SLOTS - 1):
		return ai_slot([id], level)
	if not Powers.is_ultimate(id) or not can_activate_power(1, POWER_SLOTS - 1):
		return -1
	var ready = false
	match id:
		"sun_ray", "sun_beam":
			ready = ai_beam_target()
		"meteors", "thunder", "b_hail", "b_spark":
			# They rain on the far half; anything still standing over there will do.
			ready = brick_count(0) > 0
		"bloom":
			ready = team_health(1) < wall_health_full(1) * (0.93 if ai_level > 0 else 0.7)
		"plunder":
			# Worth it when the boss would be taking a better wall than it gives, or when
			# its own is battered enough that any trade is an improvement.
			ready = brick_count(1) < brick_count(0) or team_health(1) < wall_health_full(1) * 0.55
		"singularity":
			# Its whole point is a field full of shots to swallow.
			ready = balls.filter(func(b): return b.owner == 0).size() >= (1 if ai_level > 0 else 3)
		"sentries":
			ready = turrets.filter(func(t): return t.alive and t.team == 1).is_empty()
		"plating":
			# Armour is worth most with a wall left to armour and a wall coming at it.
			ready = brick_count(1) > 0 and (ai_level > 0 or team_health(1) < wall_health_full(1) * 0.85)
		"surge":
			# Six seconds of turbocharged fire: only while there is something to shoot at.
			ready = brick_count(0) > 0
		"volley":
			ready = brick_count(0) > 0
		"b_patch":
			ready = team_health(1) < wall_health_full(1) * 0.98
		"b_quick", "b_forge", "b_aim", "b_drill":
			ready = brick_count(0) > 0
		"b_charge", "b_fan", "b_salvo":
			ready = aimed
		_:
			ready = true
	if not ready:
		return -1
	ai_next_power = elapsed + float(level.get("power_gap", AI_POWER_GAP))
	ai_next_ultimate = elapsed + float(level.get("ultimate_gap", 30.0))
	return POWER_SLOTS - 1

func wall_health_full(team: int) -> int:
	# What this team's wall is worth when it is whole, for the arena it is standing in.
	var count = 0
	for brick in bricks:
		if brick.team == team:
			count += 1
	return count * brick_lives

func team_health(team: int) -> int:
	var total = 0
	for brick in bricks:
		if brick.team == team:
			total += brick.hp
	return total

func ai_slot(wanted: Array, level: Dictionary) -> int:
	# One power at a time, never before its own pause has run out.
	if elapsed < ai_next_power:
		return -1
	for id in wanted:
		for index in range(POWER_SLOTS):
			if power_id(1, index) == id and can_activate_power(1, index):
				ai_next_power = elapsed + float(level.get("power_gap", AI_POWER_GAP))
				return index
	return -1

func ai_defensive_power(level: Dictionary) -> int:
	if elapsed < ai_next_power:
		return -1
	var whole: int = maxi(bricks.size() / 2, 1)
	var left: float = float(brick_count(1)) / float(whole)
	var health: float = float(team_health(1)) / float(maxi(wall_health_full(1), 1))
	var incoming_threat: bool = balls.any(func(b): return b.owner == 0 and b.v.y > 0)
	var wanted: Array = []
	if left <= 0.2:
		wanted.append("rebuild")
	if left <= (0.9 if ai_level > 0 else 0.35) or (ai_level > 0 and incoming_threat):
		wanted.append_array(["walls", "plating"])
	if health < (0.98 if ai_level > 0 else 0.75):
		wanted.append("weld")
	if left <= (0.9 if ai_level > 0 else 0.6) or (ai_level > 0 and incoming_threat):
		wanted.append_array(["thorns", "mirror"])
	if ai_level > 0 and powers[0].freeze_time <= 0 and players[0].stun <= 0:
		wanted.append_array(["freeze", "stun"])
	return ai_slot(wanted, level)

func ai_beam_target() -> bool:
	var origin: Vector2 = players[1].p
	var heading = forward_direction(1, players[1].angle)
	var side = Vector2(-heading.y, heading.x)
	for brick in bricks:
		if brick.team != 0 or not brick.alive: continue
		var offset: Vector2 = brick.p - origin
		if offset.dot(heading) > 0 and absf(offset.dot(side)) < brick_extent.x + 0.2:
			return true
	return false

func ai_angle_score(angle: float) -> float:
	var distance = absf(angle - players[1].angle)
	var pace: Dictionary = ai_profile if not ai_profile.is_empty() else AI_LEVELS[clampi(ai_level, 0, 2)]
	var speed = SPEED * float(pace.move) * (FREEZE_WALK if powers[1].freeze_time > 0 else 1.0)
	var delay = distance * TRACK_WIDTH / maxf(speed, 0.1)
	return shot_value(predict_shot(1, angle, delay)) - distance * 2.0

func shot_value(outcome: Dictionary) -> float:
	match outcome.get("kind", ""):
		"goal":
			return 100.0 if outcome.target == 1 else -100.0
		"brick":
			var brick: Dictionary = bricks[outcome.target]
			if brick.team == 0:
				# Only the hardest rivals set out to use the accelerators; the others just meet them.
				var pace: Dictionary = ai_profile if not ai_profile.is_empty() else AI_LEVELS[clampi(ai_level, 0, 2)]
				var bite: int = int(outcome.damage) if pace.get("boosts", false) else 1
				return 10.0 + mini(brick.hp, bite) * 3.0 + (4.0 if brick.hp <= bite else 0.0)
		"player":
			if outcome.target == 1:
				return -100.0
	return 0.0

func predict_shot(team: int, angle: float, delay: float = 0.0) -> Dictionary:
	var origin = track_position(team, angle)
	var heading = forward_direction(team, angle)
	var probe = {"owner": team, "p": origin + heading * 0.64, "v": heading * BALL_SPEED, "bounces": 0, "damage": 1, "boosted": false}
	var targets = target_bricks(team)
	# Forecast obstacle motion; the opponent's future decisions remain unknown.
	for tick in range(80):
		var outcome = advance_ball(probe, 0.05, false, true, obstacle_time + delay + tick * 0.05, origin, targets)
		if not outcome.is_empty():
			return outcome
	return {"kind": "expired"}

func predict_path(team: int, angle: float) -> Dictionary:
	# The shot this pilot would fire now, sampled finely enough to draw an aiming guide.
	var origin = track_position(team, angle)
	var heading = forward_direction(team, angle)
	var probe = {"owner": team, "p": origin + heading * 0.64, "v": heading * BALL_SPEED, "bounces": 0, "damage": 1, "boosted": false}
	var points = PackedVector2Array([probe.p])
	var step = 0.05
	var targets = target_bricks(team)
	for tick in range(80):
		var outcome = advance_ball(probe, step, false, true, obstacle_time + tick * step, origin, targets)
		points.append(probe.p)
		if not outcome.is_empty():
			return {"points": points, "outcome": outcome}
	return {"points": points, "outcome": {"kind": "expired"}}

# The squad map's pilots look at one place on their rail every SQUAD_SCAN seconds, and
# forecast a shot in steps of SQUAD_TICK: the sweeps are exact, so a coarse step only
# costs the moving bumpers a little accuracy, and six pilots can afford it on a phone.
# Every look is a full forecast through up to seven ricochets: on a phone six pilots looking
# every 0.07 s ate most of a frame, so each one looks a little less often.
const SQUAD_SCAN = 0.11
const SQUAD_TICK = 0.2
const SQUAD_TICKS = 18

func squad_command(index: int) -> Dictionary:
	# A squad-map pilot nobody holds the stick of (all six, when the robots play each other):
	# it walks its own rail looking for the spot whose shot breaks an enemy brick - a ricochet
	# on the way counts extra, so they learn to play the pinball - holds still to fire, and
	# steps out of the way of a shot about to land on it.
	var pilot: Dictionary = players[index]
	if phase != "play" or pilot.stun > 0:
		return {"move": Vector2.ZERO, "fire": false}
	var team: int = index % 2
	if not pilot.has("plan"):
		# Out of step with each other, so the six forecasts never all land on one frame.
		pilot["plan"] = {"target": 0.0, "best": -INF, "scan": 0, "next_scan": elapsed + index * SQUAD_SCAN / 6.0, "next_fire": 0.0}
	var plan: Dictionary = pilot.plan
	var limit: float = pilot_limit(index)
	var rate: float = pilot_rate(index)
	if elapsed >= plan.next_scan:
		# Seventeen looks sweep the rail end to end, from the middle outwards.
		plan.next_scan = elapsed + SQUAD_SCAN
		if plan.scan == 0:
			plan.best = squad_score(index, plan.target, rate)
		var k: int = int(ceil(plan.scan / 2.0)) * (1 if plan.scan % 2 else -1)
		var u: float = limit * k / 8.0
		var score: float = squad_score(index, u, rate)
		if score > plan.best + 0.05:
			plan.best = score
			plan.target = u
		plan.scan = (plan.scan + 1) % 17
	var move = Vector2(clampf((plan.target - pilot.angle) * 8.0, -1, 1), 0)
	# Every pilot carries a kit: every second or so, whatever is charged goes off, the
	# ultimate first.
	var power := -1
	if elapsed >= float(plan.get("next_power", 0.0)):
		plan["next_power"] = elapsed + 1.0 + index * 0.13
		power = with_pilot(index, func():
			for slot in [POWER_SLOTS - 1, 0, 1]:
				if can_activate_power(team, slot):
					return slot
			return -1)
	var tangent: Vector2 = pilot_position(index, clampf(pilot.angle + 0.02, -limit, limit)) - pilot_position(index, clampf(pilot.angle - 0.02, -limit, limit))
	var dodge := 0.0
	for ball in balls:
		if int(ball.owner) == team:
			continue
		var heading: Vector2 = ball.v.normalized()
		var to_me: Vector2 = pilot.p - ball.p
		var closing: float = to_me.dot(heading)
		if closing <= 0.0 or closing > ball.v.length() * 0.45:
			continue
		var aside: Vector2 = to_me - heading * closing
		if aside.length() < 0.8:
			# Step the way that widens the miss, along the rail.
			dodge += 1.0 if aside.dot(tangent) >= 0.0 else -1.0
	if dodge != 0.0:
		if absf(pilot.angle + signf(dodge) * 0.1) > limit:
			dodge = -signf(pilot.angle)
		return {"move": Vector2(clampf(dodge, -1, 1), 0), "fire": false, "power": power}
	var fire := false
	if pilot.cooldown <= 0 and elapsed >= plan.next_fire:
		plan.next_fire = elapsed + 0.16
		fire = squad_value(team, squad_forecast(index, pilot.angle, 0.0)) > 0.0
		if fire:
			move = Vector2.ZERO
	return {"move": move, "fire": fire, "power": power}

func squad_score(index: int, u: float, rate: float) -> float:
	# What the shot from that spot is worth, less the walk to get there.
	var distance: float = absf(u - players[index].angle)
	return squad_value(index % 2, squad_forecast(index, u, distance / maxf(rate, 0.1))) - distance * 2.0

func squad_forecast(index: int, u: float, delay: float) -> Dictionary:
	var origin: Vector2 = pilot_position(index, u)
	var heading: Vector2 = pilot_aim(index, u)
	var probe = {"owner": index % 2, "p": origin + heading * 0.64, "v": heading * BALL_SPEED, "bounces": 0, "damage": 1, "boosted": false}
	for tick in range(SQUAD_TICKS):
		var outcome = advance_ball(probe, SQUAD_TICK, false, true, obstacle_time + delay + tick * SQUAD_TICK, origin)
		if not outcome.is_empty():
			outcome["bounces"] = int(probe.bounces)
			return outcome
	return {"kind": "expired"}

func squad_value(team: int, outcome: Dictionary) -> float:
	match outcome.get("kind", ""):
		"goal":
			return 100.0 if int(outcome.target) == team else -100.0
		"brick":
			var brick: Dictionary = bricks[outcome.target]
			if brick.team != team:
				return 10.0 + (4.0 if brick.hp <= int(outcome.damage) else 0.0) + float(outcome.get("bounces", 0)) * 0.8
		"player":
			if int(outcome.target) % 2 != team:
				return 6.0
	return 0.0

func snapshot() -> Dictionary:
	# Positions/rotations are deterministic; send only each brick's changing health.
	var hp = PackedByteArray()
	for brick in bricks:
		hp.append(brick.hp)
	return {"players": players.duplicate(true), "powers": powers.duplicate(true), "loadouts": loadouts.duplicate(true), "obstacle_stun": obstacle_stun, "brick_hp": hp, "balls": balls.duplicate(true), "turrets": turrets.duplicate(true), "obstacles": obstacles.duplicate(true), "obstacle_time": obstacle_time, "scores": scores.duplicate(), "phase": phase, "timer": timer, "winner": winner, "elapsed": elapsed}

func apply_snapshot(data: Dictionary) -> void:
	players = data.players
	powers = data.powers.duplicate(true)
	for i in range(bricks.size()):
		bricks[i].hp = data.brick_hp[i]
		bricks[i].alive = bricks[i].hp > 0
	balls = data.balls
	turrets = data.get("turrets", [])
	obstacles = data.obstacles
	obstacle_time = data.obstacle_time
	obstacle_stun = data.get("obstacle_stun", 0.0)
	scores = data.scores
	phase = data.phase
	timer = data.timer
	winner = data.winner
	elapsed = data.elapsed

func network_snapshot() -> Dictionary:
	# Flat packed arrays avoid DEFLATE and nested Variant allocation on every
	# network tick. Obstacles and player vectors are reconstructed deterministically.
	var player_data = PackedFloat32Array()
	for player in players:
		player_data.append_array([player.angle, player.hp, player.stun, player.cooldown])
	var hp = PackedByteArray()
	for brick in bricks:
		hp.append(brick.hp)
	var ball_data = PackedFloat32Array()
	for ball in balls:
		ball_data.append_array([ball.id, ball.owner, ball.p.x, ball.p.y, ball.v.x, ball.v.y, ball.bounces, 1.0 if ball.get("boosted", false) else 0.0, ball.get("damage", 1), ball.ttl, ball.get("power", 0), 1.0 if ball.get("ghost", false) else 0.0, 1.0 if ball.get("held", false) else 0.0])
	var power_data = PackedFloat32Array()
	for state in powers:
		power_data.append_array([state.charge[0], state.charge[1], state.charge[2], state.cool[0], state.cool[1], state.cool[2], state.destroyed, state.rapid_time,
			state.ghost_time, state.laser_time, state.mirror_time, state.walls_time, state.surge_time, state.plating_time,
			state.plunder_time, state.freeze_time, state.magnet_time, state.pierce_time, state.thorns_time,
			state.ultimate_windup, state.ultimate_time, state.dome_time, state.slow_time, state.sponge_time, state.immune_time,
			state.mortar_time, state.mortar_x, state.mortar_y])
	# Sentries: team, place, health and reload, so the client draws and predicts the same.
	var turret_data = PackedFloat32Array()
	for turret in turrets:
		turret_data.append_array([turret.id, turret.team, turret.p.x, turret.p.y, turret.hp, turret.cooldown, turret.aim.x, turret.aim.y])
	var phase_id = ["countdown", "play", "goal", "finished"].find(phase)
	var match_data = PackedFloat32Array([obstacle_time, scores[0], scores[1], phase_id, timer, winner, elapsed, obstacle_stun, match_clock])
	return {"p": player_data, "h": hp, "b": ball_data, "m": match_data, "w": power_data, "t": turret_data}

func apply_network_snapshot(data: Dictionary) -> bool:
	if not data.has_all(["p", "h", "b", "m", "w"]):
		return false
	# Check Variant types before assigning to typed locals; malformed packets must not
	# raise an error or leave a partially updated match.
	for key in ["p", "b", "m", "w"]:
		if typeof(data[key]) != TYPE_PACKED_FLOAT32_ARRAY:
			return false
	if typeof(data.h) != TYPE_PACKED_BYTE_ARRAY:
		return false
	if data.has("t") and typeof(data.t) != TYPE_PACKED_FLOAT32_ARRAY:
		return false
	var turret_data: PackedFloat32Array = data.get("t", PackedFloat32Array())
	if turret_data.size() % TURRET_FIELDS != 0 or turret_data.size() > TURRET_SPOTS.size() * 2 * TURRET_FIELDS:
		return false
	for value in turret_data:
		if not is_finite(value):
			return false
	var player_data: PackedFloat32Array = data.p
	var hp: PackedByteArray = data.h
	var ball_data: PackedFloat32Array = data.b
	var match_data: PackedFloat32Array = data.m
	var power_data: PackedFloat32Array = data.w
	if player_data.size() != 8 or hp.size() != bricks.size() or match_data.size() != 9 or power_data.size() != POWER_FIELDS * 2 or ball_data.size() % BALL_FIELDS != 0 or ball_data.size() > MAX_BALLS * BALL_FIELDS:
		return false
	for packed in [player_data, ball_data, match_data, power_data]:
		for value in packed:
			if not is_finite(value):
				return false
	for offset in range(0, ball_data.size(), BALL_FIELDS):
		var kind = ball_data[offset + 10]
		if kind != floorf(kind) or kind < 0 or kind >= PROJECTILE_KINDS:
			return false
		if ball_data[offset + 1] not in [0.0, 1.0] or ball_data[offset + 7] not in [0.0, 1.0] or ball_data[offset + 11] not in [0.0, 1.0] or ball_data[offset + 12] not in [0.0, 1.0]:
			return false
	for team in range(2):
		var base = team * POWER_FIELDS
		for index in range(POWER_SLOTS):
			powers[team].charge[index] = clampi(int(power_data[base + index]), 0, maxi(power_charge_cost(team, index), 0))
		for slot in range(POWER_SLOTS):
			powers[team].cool[slot] = maxf(0.0, power_data[base + 3 + slot])
		powers[team].destroyed = maxi(0, int(power_data[base + 6]))
		powers[team].rapid_time = clampf(power_data[base + 7], 0, RAPID_SECONDS)
		powers[team].ghost_time = clampf(power_data[base + 8], 0, GHOST_SECONDS)
		powers[team].laser_time = clampf(power_data[base + 9], 0, LASER_SECONDS)
		powers[team].mirror_time = clampf(power_data[base + 10], 0, MIRROR_SECONDS)
		powers[team].walls_time = clampf(power_data[base + 11], 0, WALLS_SECONDS)
		powers[team].surge_time = clampf(power_data[base + 12], 0, SURGE_SECONDS)
		powers[team].plating_time = clampf(power_data[base + 13], 0, PLATING_SECONDS)
		powers[team].plunder_time = clampf(power_data[base + 14], 0, PLUNDER_SWAP)
		powers[team].freeze_time = clampf(power_data[base + 15], 0, FREEZE_SECONDS)
		powers[team].magnet_time = clampf(power_data[base + 16], 0, MAGNET_SECONDS)
		powers[team].pierce_time = clampf(power_data[base + 17], 0, PIERCE_SECONDS)
		powers[team].thorns_time = clampf(power_data[base + 18], 0, THORNS_SECONDS)
		powers[team].ultimate_windup = clampf(power_data[base + 19], 0, ULTIMATE_WINDUP)
		powers[team].ultimate_time = clampf(power_data[base + 20], 0, maxf(THUNDER_SECONDS, SINGULARITY_PULL))
		powers[team].dome_time = clampf(power_data[base + 21], 0, DOME_SECONDS)
		powers[team].slow_time = clampf(power_data[base + 22], 0, SLOW_SECONDS)
		powers[team].sponge_time = clampf(power_data[base + 23], 0, SPONGE_SECONDS)
		powers[team].immune_time = clampf(power_data[base + 24], 0, IMMUNE_SECONDS)
		powers[team].mortar_time = clampf(power_data[base + 25], 0, MORTAR_FLIGHT)
		powers[team].mortar_x = power_data[base + 26]
		powers[team].mortar_y = power_data[base + 27]
		powers[team].ultimate_id = power_id(team, 2)
		var angle = clampf(player_data[team * 4], -track_limit, track_limit)
		players[team].angle = angle
		players[team].p = track_position(team, angle)
		players[team].aim = forward_direction(team, angle)
		players[team].hp = clampi(int(player_data[team * 4 + 1]), 0, PLAYER_LIVES)
		players[team].stun = maxf(0.0, player_data[team * 4 + 2])
		players[team].cooldown = maxf(0.0, player_data[team * 4 + 3])
	for i in range(bricks.size()):
		bricks[i].hp = mini(int(hp[i]), BRICK_MAX_LIVES)
		bricks[i].alive = bricks[i].hp > 0
	turrets.clear()
	for offset in range(0, turret_data.size(), TURRET_FIELDS):
		turrets.append({"id": int(turret_data[offset]), "team": clampi(int(turret_data[offset + 1]), 0, 1),
			"p": Vector2(turret_data[offset + 2], turret_data[offset + 3]),
			"hp": clampi(int(turret_data[offset + 4]), 0, TURRET_LIVES), "cooldown": maxf(0.0, turret_data[offset + 5]),
			"alive": turret_data[offset + 4] > 0, "aim": Vector2(turret_data[offset + 6], turret_data[offset + 7]).normalized()})
	balls.clear()
	for offset in range(0, ball_data.size(), BALL_FIELDS):
		balls.append({"id": int(ball_data[offset]), "owner": int(ball_data[offset + 1]), "p": Vector2(ball_data[offset + 2], ball_data[offset + 3]), "v": Vector2(ball_data[offset + 4], ball_data[offset + 5]), "bounces": int(ball_data[offset + 6]), "boosted": ball_data[offset + 7] > 0.5, "damage": int(ball_data[offset + 8]), "ttl": ball_data[offset + 9], "power": int(ball_data[offset + 10]), "ghost": ball_data[offset + 11] > 0.5, "held": ball_data[offset + 12] > 0.5})
	obstacle_time = maxf(0.0, match_data[0])
	for i in range(obstacles.size()):
		obstacles[i].previous = obstacles[i].p
		obstacles[i].p = obstacle_at(i, obstacle_time)
		obstacles[i].v = Vector2.ZERO
	scores = [int(match_data[1]), int(match_data[2])]
	var phases = ["countdown", "play", "goal", "finished"]
	phase = phases[clampi(int(match_data[3]), 0, phases.size() - 1)]
	timer = match_data[4]
	winner = int(match_data[5])
	elapsed = match_data[6]
	obstacle_stun = clampf(match_data[7], 0, STUN_POWER_SECONDS)
	match_clock = maxf(0.0, match_data[8])
	return true

static func segment_circle(start: Vector2, delta: Vector2, center: Vector2, radius: float) -> float:
	var offset = start - center
	var c = offset.length_squared() - radius * radius
	if c <= 0:
		return 0
	var a = delta.length_squared()
	if a < 0.0000001:
		return -1
	var b = 2.0 * offset.dot(delta)
	var discriminant = b * b - 4 * a * c
	if discriminant < 0:
		return -1
	var t = (-b - sqrt(discriminant)) / (2 * a)
	return t if t >= 0 and t <= 1 else -1.0

static func sweep_capsule(start: Vector2, delta: Vector2, a: Vector2, b: Vector2, radius: float) -> Dictionary:
	# Earliest contact of a moving point with a rounded wall: two faces and two end caps.
	# Only surfaces the point is moving towards count, so a ball never sticks inside.
	var best = {"t": 2.0, "normal": Vector2.ZERO}
	var edge = b - a
	var length = edge.length()
	if length > 0.00001:
		var direction = edge / length
		var denominator = delta.cross(direction)
		if absf(denominator) > 0.000001:
			for side in [1.0, -1.0]:
				var normal = Vector2(-direction.y, direction.x) * side
				if delta.dot(normal) >= 0:
					continue
				var origin = a + normal * radius
				var t = (origin - start).cross(direction) / denominator
				var u = (origin - start).cross(delta) / denominator
				if t >= 0 and t <= 1 and u >= 0 and u <= length and t < best.t:
					best = {"t": t, "normal": normal}
	for cap in [a, b]:
		if (start - cap).dot(delta) >= 0:
			continue
		var t = segment_circle(start, delta, cap, radius)
		if t >= 0 and t < best.t:
			best = {"t": t, "normal": (start + delta * t - cap).normalized()}
	return best

static func segment_box(start: Vector2, delta: Vector2, center: Vector2, extent: Vector2) -> float:
	var lo = 0.0
	var hi = 1.0
	for axis in range(2):
		if absf(delta[axis]) < 0.000001:
			if absf(start[axis] - center[axis]) > extent[axis]:
				return -1
		else:
			var t1 = (center[axis] - extent[axis] - start[axis]) / delta[axis]
			var t2 = (center[axis] + extent[axis] - start[axis]) / delta[axis]
			lo = maxf(lo, minf(t1, t2))
			hi = minf(hi, maxf(t1, t2))
			if lo > hi:
				return -1
	return lo
