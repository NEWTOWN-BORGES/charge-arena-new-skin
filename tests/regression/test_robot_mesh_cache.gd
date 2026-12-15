extends SceneTree
## As malhas juntas dos robôs (Robots.merged) ficam guardadas só enquanto um robô as usa, mais umas
## poucas das últimas montadas (Robots.SPARE_VERTS). Antes ficavam todas, para sempre: cada partida
## e cada robô visto no hangar juntavam mais, até o Redmi 15C ficar sem memória e encravar.
const View = preload("res://scripts/presentation/arena_view.gd")
const Robots = preload("res://scripts/presentation/robots.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func paint_mesh(pilot: Node3D) -> Mesh:
	for m in pilot.find_children("Robot_paint", "MeshInstance3D", true, false):
		return (m as MeshInstance3D).mesh
	return null

## As malhas guardadas que ainda existem sem a reserva as segurar nem nenhum nó em cena as usar
## (seriam memória perdida: só a cache as manteria vivas).
func held_elsewhere() -> int:
	var kept := {}
	for meshes in Robots._spare.values():
		for role in meshes:
			kept[meshes[role].get_instance_id()] = true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).mesh != null:
			kept[(m as MeshInstance3D).mesh.get_instance_id()] = true
	var count := 0
	for refs in Robots._merged.values():
		for role in refs:
			var mesh = refs[role].get_ref()
			if mesh != null and not kept.has(mesh.get_instance_id()):
				count += 1
	return count

func run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var view = View.new()
	view.quality_level = 0
	stage.add_child(view)
	await process_frame
	Robots._merged.clear()
	Robots._spare.clear()
	Robots._spare_verts = 0

	# Um robô vivo e outro igual: o segundo usa as mesmas malhas (a cache serve enquanto há quem as use).
	var first: Node3D = view.build_player(Color("72ddc6"), 0, 1, stage)
	var again: Node3D = view.build_player(Color("72ddc6"), 0, 1, stage)
	var mesh_a := paint_mesh(first)
	check(mesh_a != null and mesh_a == paint_mesh(again), "o mesmo robô com a mesma pintura reaproveita a malha junta")
	mesh_a = null    # o teste também a seguraria
	first.free()
	again.free()

	# Os robôs todos, em três cores de equipa (o MATA-MATA tem uma cor por robô), montados e largados
	# um a um, como no hangar e de partida para partida.
	var colours := [Color("72ddc6"), Color("ff4d5e"), Color("ffd34d")]
	var built := 0
	for colour in colours:
		for skin in range(Robots.cast().size()):
			var pilot: Node3D = view.build_player(colour, 0, skin, stage)
			built += 1
			pilot.free()
	check(built >= 60, "montados e largados %d robôs" % built)
	check(Robots._spare_verts <= Robots.SPARE_VERTS or Robots._spare.size() == 1,
		"a reserva fica no limite: %d vértices (máximo %d)" % [Robots._spare_verts, Robots.SPARE_VERTS])
	check(held_elsewhere() == 0, "nenhuma malha de um robô largado fica presa fora da reserva (%d)" % held_elsewhere())

	# Um robô vivo segura as suas malhas mesmo depois de saírem da reserva.
	var keeper: Node3D = view.build_player(Color("9b7bff"), 0, 5, stage)
	var kept := paint_mesh(keeper)
	for skin in range(Robots.cast().size()):
		var other: Node3D = view.build_player(Color("ff8a3d"), 0, skin, stage)
		other.free()
	var same: Node3D = view.build_player(Color("9b7bff"), 0, 5, stage)
	check(kept != null and paint_mesh(same) == kept, "um robô em campo continua a partilhar as malhas com o seguinte igual")
	keeper.free()
	same.free()

	stage.queue_free()
	await process_frame
	if failures > 0:
		push_error("%d verificações falharam" % failures)
	quit(1 if failures > 0 else 0)
