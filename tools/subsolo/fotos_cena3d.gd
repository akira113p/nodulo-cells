extends SceneTree
## Fotos do elenco na cena 3D (antessala): quadros da cena em alguns instantes (precisa de janela). Uso:
##   godot --path . --script res://tools/subsolo/fotos_cena3d.gd -- <pasta>

const MAIN_SCENE := preload("res://scenes/main.tscn")

var out := "/tmp/cena3d_fotos"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else out
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var cs = game.loki_cutscene
	cs.start_cutscene()
	for t in [9.82, 10.15, 10.5, 10.9]:
		cs.seek(t)
		for i in 8:
			await process_frame
		await create_timer(0.4).timeout
		var img: Image = root.get_viewport().get_texture().get_image()
		img.save_png("%s/t%04.1f.png" % [out, t])
	quit(0)
