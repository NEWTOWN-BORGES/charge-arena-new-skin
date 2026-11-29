extends RefCounted
## Gerado por tools/blender/siege_space.py: as peças da Estação Orbital nas plataformas do
## mapa ESPAÇO, já fora dos caminhos — [peça, x, y, z, rumo (graus), escala, pintura].
const PROPS := [
	["env_lamp", -53.03, 0.00, -13.08, 0.0, 1.80, "lamp"],
	["env_lamp", 53.03, 0.00, -13.08, 180.0, 1.80, "lamp"],
	["env_lamp", -53.03, 0.00, 13.08, 0.0, 1.80, "lamp"],
	["env_lamp", 53.03, 0.00, 13.08, 180.0, 1.80, "lamp"],
	["env_lamp", -72.00, 0.00, -11.00, 0.0, 1.80, "lamp"],
	["env_lamp", 72.00, 0.00, -11.00, 180.0, 1.80, "lamp"],
	["env_lamp", -72.00, 0.00, 11.00, 0.0, 1.80, "lamp"],
	["env_lamp", 72.00, 0.00, 11.00, 180.0, 1.80, "lamp"],
	["env_lamp", -42.00, 0.00, -26.00, 0.0, 1.80, "lamp"],
	["env_lamp", 42.00, 0.00, -26.00, 180.0, 1.80, "lamp"],
	["env_lamp", -42.00, 0.00, 26.00, 0.0, 1.80, "lamp"],
	["env_lamp", 42.00, 0.00, 26.00, 180.0, 1.80, "lamp"],
	["env_lamp", -19.00, 2.50, -33.00, 0.0, 1.80, "lamp"],
	["env_lamp", 19.00, 2.50, -33.00, 180.0, 1.80, "lamp"],
	["env_lamp", -19.00, 2.50, 33.00, 0.0, 1.80, "lamp"],
	["env_lamp", 19.00, 2.50, 33.00, 180.0, 1.80, "lamp"],
	["env_lamp", -5.48, 0.00, -6.82, 0.0, 1.80, "lamp"],
	["env_lamp", 5.45, 0.00, -6.96, 180.0, 1.80, "lamp"],
	["prop_container", -57.00, 0.00, -10.00, 90.0, 1.80, "container"],
	["prop_container", 57.00, 0.00, -10.00, 90.0, 1.80, "container"],
	["prop_barrels", -57.00, 0.00, 10.00, 90.0, 1.70, "barrels"],
	["prop_barrels", 57.00, 0.00, 10.00, 90.0, 1.70, "barrels"],
	["prop_container", 0.81, 0.50, 32.74, 0.0, 1.80, "container"],
]
