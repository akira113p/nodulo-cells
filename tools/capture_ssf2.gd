extends SceneTree
## Fotos dos personagens do Super Smash Flash 2 no jogo: os NPCs em cada andar, uma conversa
## (a Zelda acena falando) e as 8 skins lado a lado (parado, correndo, pulo no ar), ampliadas
## 2x sem suavizar.
## Uso (com janela): godot --path . --resolution 1280x720 --script res://tools/capture_ssf2.gd -- <pasta>

const MAIN_SCENE := preload("res://scenes/main.tscn")
## [nome, andar, x do jogador, skin, conversar com]
const VIEWS := [
	["terreo_pit", "saguao", 380.0, "estagiario", ""],
	["terreo_pacman", "saguao", 1000.0, "estagiario", ""],
	["openspace", "salao", 2450.0, "estagiario", ""],
	["laboratorio", "laboratorio", 1030.0, "estagiario", ""],
	["laboratorio_conversa", "laboratorio", 1050.0, "estagiario", "ssf2_zelda"],
	["diretoria", "gabinete", 820.0, "estagiario", ""],
	["skin_link_lab", "laboratorio", 700.0, "ssf2_link", ""],
]
const SKINS := ["ssf2_link", "ssf2_zelda", "ssf2_ganondorf", "ssf2_meta_knight", "ssf2_pit", "ssf2_gameandwatch",
	"ssf2_pacman", "ssf2_rayman"]


func _initialize() -> void:
	call_deferred("_run")


func _wait(n: int) -> void:
	for i in range(n):
		await process_frame


func _shot() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "user://ssf2"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await _wait(2)
	game._cancel_gta_cameo()
	create_timer(120.0).timeout.connect(quit)
	var salas: Array = game.config["salas"]
	for v in VIEWS:
		var idx := -1
		for i in range(salas.size()):
			if String(salas[i].get("id", "")) == v[1]:
				idx = i
		game.load_room(idx, v[2])
		game.player.current_skin = v[3]
		game.player.facing = 1
		await _wait(50)
		if v[4] != "":
			for n in game.active_npcs:
				if String(n.get("id", "")) == v[4]:
					game._start_dialogue(n)
			await _wait(40)
		(await _shot()).save_png("%s/%s.png" % [out_dir, v[0]])
		print("SSF2 ", v[0])
		if game.dialogue_active:
			game.dialogue_active = false
			await _wait(5)

	# as 8 skins lado a lado, no laboratório: parado, correndo e o pulo no ar
	var lab := -1
	for i in range(salas.size()):
		if String(salas[i].get("id", "")) == "laboratorio":
			lab = i
	game.load_room(lab, 520.0)
	await _wait(40)
	var p = game.player
	var poses := [["idle", 10.0], ["run", 5.0], ["jump2", 6.0], ["roll", 7.0], ["look_self", 24.0]]
	var cell := Vector2i(150, 170)
	var sheet := Image.create(cell.x * SKINS.size(), cell.y * poses.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.11, 0.14))
	for si in range(SKINS.size()):
		for pi in range(poses.size()):
			p.current_skin = SKINS[si]
			p.position = Vector2(520.0, game.ground_y)
			p.velocity = Vector2.ZERO
			p.on_ground = true
			# a pose entra como animação de contexto segurada, para o jogo não trocá-la
			p.current_anim = poses[pi][0]
			p.anim_frame = poses[pi][1]
			p.play_context(poses[pi][0], "", true)
			p._apply_current_frame()
			await _wait(2)
			var img := await _shot()
			img.convert(Image.FORMAT_RGBA8)
			var cam: Camera2D = game.camera
			var screen: Vector2 = (p.global_position - cam.get_screen_center_position()) * cam.zoom + Vector2(640.0, 360.0)
			var src := Rect2i(Vector2i(int(screen.x) - cell.x / 2, int(screen.y) - cell.y + 12), cell)
			sheet.blit_rect(img, src, Vector2i(si * cell.x, pi * cell.y))
			p.clear_context()
		print("SSF2 skin ", SKINS[si])
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	sheet.save_png("%s/skins.png" % out_dir)
	print("SSF2 skins")
	quit(0)
