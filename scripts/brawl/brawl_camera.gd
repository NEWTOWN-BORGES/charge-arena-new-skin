extends Camera3D
## A câmara do MATA-MATA: por cima e um pouco atrás do teu robô (cerca de 60°, como no Brawl
## Stars), a seguir suave e a espreitar um nada para onde apontas. O tremor dos efeitos entra pelo
## h_offset/v_offset (brawl.gd).

# Mais alta do que no início (16 e 9): vê-se cerca de 25% mais mapa à volta (pedido depois de
# jogar no telemóvel: "estou limitado pela tela").
const HEIGHT := 20.0
const BACK := 11.5
const LEAD := 2.5                  # quanto espreita para onde se aponta (m)

var target: Node3D
var aim := Vector3.ZERO            # a direção da mira no chão (de brawl_controls)

func _ready() -> void:
	fov = 50.0
	near = 0.5
	far = 160.0
	current = true

func snap() -> void:
	if target != null:
		var focus: Vector3 = target.global_position
		global_position = focus + Vector3(0, HEIGHT, BACK)
		look_at(focus + Vector3(0, 0.8, 0), Vector3.UP)

func _process(dt: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var focus: Vector3 = target.global_position + Vector3(aim.x, 0, aim.z) * LEAD
	var want: Vector3 = focus + Vector3(0, HEIGHT, BACK)
	global_position = global_position.lerp(want, 1.0 - exp(-dt * 6.0))
	look_at(global_position + Vector3(0, -HEIGHT, -BACK) + Vector3(0, 0.8, 0), Vector3.UP)
