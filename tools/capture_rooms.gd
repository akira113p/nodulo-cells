extends SceneTree
## Salva capturas dos setores do jogo para comparar o cenário antes/depois.
## Uso: godot --path . --script res://tools/capture_rooms.gd -- <pasta>

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "user://rooms"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for _i in range(10):
		await process_frame
	var game: Node = main if main.has_method("load_room") else main.find_child("*", true, false)
	for n in main.get_children():
		if n.has_method("load_room"):
			game = n
	if game.has_method("stop_intro_sequence"):
		game.stop_intro_sequence(false)
	if game.has_method("_cancel_gta_cameo"):
		game._cancel_gta_cameo()
	var salas: Array = game.config.get("salas", [])
	for i in range(salas.size()):
		var width: float = float(salas[i].get("largura", 1280))
		var xs := [200.0, width * 0.5, width - 200.0] if width > 1400.0 else [width * 0.5]
		for k in range(xs.size()):
			game.load_room(i, xs[k])
			for _f in range(45):
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/sala%d_%d.png" % [out_dir, i, k])
	quit(0)
