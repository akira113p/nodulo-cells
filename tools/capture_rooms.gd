extends SceneTree
## Salva entrada e gameplay estabilizado de cada enquadramento dos sete andares.
## Uso: godot --path . --script res://tools/capture_rooms.gd -- <pasta>

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "user://rooms"
	if not out_dir.begins_with("/"):
		out_dir = ProjectSettings.globalize_path("res://" + out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	print("captura: cena instanciada")
	# Cancela o cameo pesado no primeiro quadro; a ferramenta fotografa o jogo,
	# não as cutscenes automáticas.
	await process_frame
	print("captura: primeiro quadro")
	var game: Node = main if main.has_method("load_room") else main.find_child("*", true, false)
	for n in main.get_children():
		if n.has_method("load_room"):
			game = n
	if game.has_method("stop_intro_sequence"):
		game.stop_intro_sequence(false)
	if game.has_method("_cancel_gta_cameo"):
		game._cancel_gta_cameo()
	for _i in range(2):
		await process_frame
	print("captura: cutscenes canceladas")
	var salas: Array = game.config.get("salas", [])
	for i in range(salas.size()):
		var width: float = float(salas[i].get("largura", 1280))
		var xs := [200.0, width * 0.5, width - 200.0] if width > 1400.0 else [width * 0.5]
		var positions := ["left", "center", "right"] if width > 1400.0 else ["center"]
		for k in range(xs.size()):
			print("captura: preparando sala ", i, " posição ", k)
			seed(1337 + i * 101 + k * 17)
			game.load_room(i, xs[k])
			if game.camera != null and game.camera.has_method("reset_smoothing"):
				game.camera.reset_smoothing()
			var room_id := String(salas[i].get("id", "sala%d" % i))
			for state in ["entry", "settled"]:
				if state == "entry":
					game.biome_banner_timer = 3.05
				else:
					game.biome_banner_timer = 0.0
					game.toast_timer = 0.0
				# Um quadro real atualiza câmera, paralaxe, renderizadores e HUD; as
				# cutscenes automáticas já foram canceladas acima.
				await process_frame
				await RenderingServer.frame_post_draw
				var path := "%s/%s_%s_%s.png" % [out_dir, room_id, positions[k], state]
				root.get_texture().get_image().save_png(path)
				print("captura: ", path)
	main.queue_free()
	await process_frame
	await process_frame
	quit(0)
