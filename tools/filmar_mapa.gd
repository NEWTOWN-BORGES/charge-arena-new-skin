extends SceneTree
## O vídeo de uma arena para a sala do duelo (art/ui/mapas/<arena>.ogv): seis segundos de partida vistos de uma câmara parada (com
## ela a andar, o Theora desfazia-se em quadrados ou pesava dez vezes mais; quem se aproxima é a sala). Uma arena de cada vez, com o próprio gravador do Godot:
##   xvfb-run -a godot --rendering-driver opengl3 --path <projeto> --write-movie <arena>.avi --fixed-fps 24 --resolution 480x704 \
##       -s tools/filmar_mapa.gd -- <arena>
##   ffmpeg -i <arena>.avi -an -c:v libtheora -q:v 7 -g 144 art/ui/mapas/<arena>.ogv       (sem os primeiros instantes: -ss)
const SECONDS := 6.0
var game
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var place := String(OS.get_cmdline_user_args()[0])
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for k in 3: await process_frame
	if game.hud.privacy_prompt_open(): game.hud.answer_privacy(false)
	game.game_settings.tutorial_lobby = true; game.game_settings.tutorial_match = true
	if game.hud.tutorial_running(): game.hud.tutorial.close(true)
	game.skins.unlock_all = true
	var boss: int = game.Campaign.owner_of(place)
	game.skins.selected = 0 if boss != 0 else 9
	game.power_shop.kit = ["rapid", "laser"]
	game.start_pve(game.Campaign.quick_map(place), boss)
	game.game_settings.auto_fire = true
	game.rules.phase = "play"
	game.hud.get_parent().hide()
	root.msaa_3d = Viewport.MSAA_4X
	var arena = game.arena
	var eye := Camera3D.new()
	eye.fov = 46.0
	eye.far = 400.0
	arena.add_child(eye)
	eye.current = true
	print("FILME_COMECA ", Engine.get_process_frames())
	var warm := 60
	for k in warm + int(SECONDS * 24):
		var t := float(k - warm) / (SECONDS * 24.0)
		var turn := TAU * t
		var yaw := deg_to_rad(13.0)
		var rise := deg_to_rad(39.0)
		var far := 27.5
		var at := Vector3(0, 0.4, 0.6)
		eye.global_position = at + Vector3(sin(yaw) * cos(rise), sin(rise), cos(yaw) * cos(rise)) * far
		eye.look_at(at)
		game.rules.scores = [0, 0]
		if game.rules.phase != "goal": game.rules.phase = "play"
		game.hud.move_vector = Vector2(sin(turn * 2.0 + 0.6), 0)
		if k == warm + 40 or k == warm + 96:
			for team in 2: game.rules.powers[team].charge = [99, 99, 0]
			game.hud.power_request = 0 if k < warm + 90 else 1
		await process_frame
	quit()
