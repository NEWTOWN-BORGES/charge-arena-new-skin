extends RefCounted
## Geometria de blocos para o SurfaceTool: quads com a ordem de desenho certa e caixas sem as
## faces que nunca se veem (o fundo do que assenta no chão).

## Um quad (4 cantos em volta do perímetro) com a normal n. O Godot desenha a frente no
## sentido horário, por isso a ordem é acertada pela normal.
static func quad(st: SurfaceTool, q: Array, n: Vector3, c: Color) -> void:
	if (q[2] - q[0]).cross(q[1] - q[0]).dot(n) < 0.0:
		q = [q[0], q[3], q[2], q[1]]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(c)
		st.set_normal(n)
		st.add_vertex(q[i])

## Caixa de a (canto mínimo) a b (canto máximo). O fundo só se pedido.
static func box(st: SurfaceTool, a: Vector3, b: Vector3, c: Color, bottom: bool = false) -> void:
	var p := [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z),
		Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)]
	quad(st, [p[4], p[5], p[6], p[7]], Vector3.UP, c)
	if bottom:
		quad(st, [p[0], p[1], p[2], p[3]], Vector3.DOWN, c)
	quad(st, [p[0], p[1], p[5], p[4]], Vector3.FORWARD, c)
	quad(st, [p[3], p[2], p[6], p[7]], Vector3.BACK, c)
	quad(st, [p[0], p[3], p[7], p[4]], Vector3.LEFT, c)
	quad(st, [p[1], p[2], p[6], p[5]], Vector3.RIGHT, c)
