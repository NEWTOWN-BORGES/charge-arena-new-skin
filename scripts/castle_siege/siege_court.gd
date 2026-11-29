extends RefCounted
## O chão da área de cada castelo do Castle Siege, em todos os mapas: o campo hexagonal da arena
## original de que o mapa é gémeo (COURT de cada mapa: a Cidade Alta na ARENA, a Ilha Jardim nas
## ILHAS, o Posto Terrestre na FLORESTA, a Base Submarina na SUBMARINA, a Estação Orbital no
## ESPAÇO; na versão sombria, COURT_TWIN: o gémeo escuro), com as cores do visual escolhido no
## jogo — no neon, placas escuras e os dois tubos acesos à volta (ciano por dentro, rosa por
## fora), como o ringue. Fica por baixo do castelo e um pouco à volta das muralhas, rente ao chão
## (só se vê: não tem colisão). Também dá o vidro das pontes do ESPAÇO (siege_textures.gd).

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Fortress = preload("res://scripts/castle_siege/fortress.gd")
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const ArtStyle = preload("res://scripts/presentation/art_style.gd")
const ArenaFinish = preload("res://scripts/presentation/arena_finish.gd")

const MARGIN := 2.0      # o chão passa as muralhas por isto, à volta
const CHAMFER := 3.0     # os cantos cortados, como o ringue
const LIFT := 0.016      # rente ao chão do mapa (por cima dele, sem se misturar)

## O campo hexagonal de uma arena: o vidro das pontes ou o chão opaco dos castelos.
static func hex_material(theme: Dictionary, glass: bool, weak: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/siege_hex_glass.gdshader" if glass else "res://shaders/siege_hex_floor.gdshader")
	mat.set_shader_parameter("floor_color", theme.floor)
	mat.set_shader_parameter("floor_alt", theme.floor_alt)
	mat.set_shader_parameter("seam_color", theme.seam)
	mat.set_shader_parameter("team_near", Config.COLOR_BLUE)
	mat.set_shader_parameter("team_far", Config.COLOR_RED)
	mat.set_shader_parameter("gloss", float(ArtStyle.look().get("court_gloss", 0.0)))
	mat.set_shader_parameter("finish_quality", 0.0 if weak else 2.0)
	mat.set_shader_parameter("surface_grain", ArenaFinish.SURFACES.graphite[0])
	return mat

## Os dois tubos das beiras: acesos num visual (ou num gémeo) neon, como os do ringue; nos
## outros, a linha e a junta do campo.
static func edge_materials(theme: Dictionary) -> Array:
	var neon: bool = theme.has("neon")
	var out := []
	for k in 2:
		var tube := StandardMaterial3D.new()
		var color: Color = (theme.neon if k == 0 else theme.get("neon_alt", theme.neon)) if neon else (theme.line if k == 0 else theme.seam)
		tube.albedo_color = color
		if neon:
			# Acesos de verdade: brilham (com o brilho ligado, espalham luz à volta).
			tube.emission_enabled = true
			tube.emission = color
			tube.emission_energy_multiplier = 2.2
		out.append(tube)
	return out

## v é o orquestrador (com os castelos já feitos); key, o campo da arena gémea.
static func build(v, key: String, weak: bool) -> void:
	var theme: Dictionary = ArenaTheme.theme(key)
	var floor_mat := hex_material(theme, false, weak)
	var tubes := edge_materials(theme)
	for team in [Config.TEAM_BLUE, Config.TEAM_RED]:
		var castle = v.castles[team]
		var box: AABB = Fortress.footprint(castle.center, 1.0 if team == Config.TEAM_BLUE else -1.0)
		var half := Vector2(box.size.x, box.size.z) * 0.5 + Vector2(MARGIN, MARGIN)
		var at := Vector3(box.get_center().x, castle.center.y + LIFT, box.get_center().z)
		var outline := _octagon(half)
		var pad := MeshInstance3D.new()
		pad.name = "ChaoCastelo%d" % team
		pad.mesh = _fan(outline)
		pad.material_override = floor_mat
		pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad.position = at
		v.add_child(pad)
		# Os tubos: um por dentro da beira do chão, o outro um pouco por fora.
		for k in 2:
			var ring := MeshInstance3D.new()
			ring.name = "TuboCastelo%d_%d" % [team, k]
			ring.mesh = _band(outline, -0.14 if k == 0 else 0.32, 0.09 if k == 0 else 0.07)
			ring.material_override = tubes[k]
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ring.position = at + Vector3(0, 0.006, 0)
			v.add_child(ring)

## O contorno do chão: um retângulo de cantos cortados (pela ordem do ângulo, de x para z).
static func _octagon(half: Vector2) -> PackedVector2Array:
	var c := minf(CHAMFER, minf(half.x, half.y) * 0.5)
	return PackedVector2Array([Vector2(half.x, -(half.y - c)), Vector2(half.x, half.y - c), Vector2(half.x - c, half.y),
		Vector2(-(half.x - c), half.y), Vector2(-half.x, half.y - c), Vector2(-half.x, -(half.y - c)),
		Vector2(-(half.x - c), -half.y), Vector2(half.x - c, -half.y)])

## O chão: um leque virado para cima.
static func _fan(pts: PackedVector2Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in pts.size():
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[(i + 1) % pts.size()]
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(p.x, 0, p.y))
		st.add_vertex(Vector3(q.x, 0, q.y))
	return st.commit()

## O contorno afastado de `dist` para fora (negativo: para dentro), com os cantos em esquadria.
static func _offset(pts: PackedVector2Array, dist: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var a: Vector2 = pts[(i - 1 + n) % n]
		var p: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var n1 := Vector2((p - a).y, -(p - a).x).normalized()
		var n2 := Vector2((b - p).y, -(b - p).x).normalized()
		var m := (n1 + n2).normalized()
		out.append(p + m * (dist / maxf(m.dot(n1), 0.2)))
	return out

## Um tubo raso ao longo do contorno (a `dist` da beira, `width` de largura), virado para cima.
static func _band(pts: PackedVector2Array, dist: float, width: float) -> ArrayMesh:
	var inner := _offset(pts, dist - width * 0.5)
	var outer := _offset(pts, dist + width * 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var n := pts.size()
	for i in n:
		var j := (i + 1) % n
		var ai := Vector3(inner[i].x, 0, inner[i].y)
		var bi := Vector3(inner[j].x, 0, inner[j].y)
		var ao := Vector3(outer[i].x, 0, outer[i].y)
		var bo := Vector3(outer[j].x, 0, outer[j].y)
		for v in [ai, bo, bi, ai, ao, bo]:
			st.add_vertex(v)
	return st.commit()
