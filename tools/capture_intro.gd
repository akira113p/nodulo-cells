extends SceneTree
## Fotos da abertura (o menu e a cena do quarto) em instantes escolhidos, para conferir
## enquadramento, luz e poses sem rodar a cena inteira.
## Uso (com janela): godot --path . --resolution 1280x720 --script res://tools/capture_intro.gd -- <pasta> [t1 t2 ...]

const IntroScript := preload("res://scripts/intro/intro_quarto.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "user://intro"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var times: Array[float] = []
	for i in range(1, args.size()):
		times.append(float(args[i]))
	if times.is_empty():
		times = [-1.0, 0.0, 1.4, 2.4, 3.2, 4.4, 6.0, 7.2, 8.4, 9.3, 10.3, 10.9, 12.1, 12.9, 13.8, 14.7, 15.6, 18.0, 21.0]
	root.size = Vector2i(1280, 720)
	var intro = IntroScript.new()
	root.add_child(intro)
	create_timer(150.0).timeout.connect(quit)
	for i in 6:
		await process_frame
	for tt in times:
		if tt < 0.0:
			intro.start_menu()
			for i in 50:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/menu.png" % out_dir)
			print("INTRO menu")
			continue
		intro.state = "pausa"
		intro._ui_alpha = 0.0
		intro.ui.queue_redraw()
		intro.seek(tt)
		for i in 3:
			intro.seek(tt)
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/t_%05.2f.png" % [out_dir, tt])
		print("INTRO ", tt)
	quit(0)
