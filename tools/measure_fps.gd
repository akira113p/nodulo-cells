extends SceneTree
## Mede o FPS médio de cada sala do escritório (com janela; o 2D com luz não roda headless).
## Uso: godot --path . --script res://tools/measure_fps.gd

func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for _i in range(10):
		await process_frame
	game.stop_intro_sequence(false)
	game._cancel_gta_cameo()
	var args := OS.get_cmdline_user_args()
	if args.has("--nopost"):
		game.dc_overlay._post_layer.visible = false
		game.dc_overlay.set_process(false)
	if args.has("--nocameo"):
		game.gta_cameo.visible = false
		game.gta_cameo.process_mode = Node.PROCESS_MODE_DISABLED
	var salas: Array = game.config.get("salas", [])
	for i in range(salas.size()):
		game.load_room(i, float(salas[i].get("largura", 1280)) * 0.5)
		for _f in range(30):
			await process_frame
		if args.has("--nolights"):
			for n in game.dc_world.get_children():
				if n is PointLight2D:
					n.visible = false
		var frames := 0
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 3000:
			await process_frame
			frames += 1
		print("sala %d (%s): %.1f FPS" % [i, salas[i].get("nome", ""), frames / 3.0])
	quit(0)
