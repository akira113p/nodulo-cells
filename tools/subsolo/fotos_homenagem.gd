extends SceneTree
## Fotos da homenagem: o corredor de honra (com o estagiário passando), a despedida e o epílogo (precisa de janela). Uso:
##   godot --path . --script res://tools/subsolo/fotos_homenagem.gd -- <pasta>

const MAIN_SCENE := preload("res://scenes/main.tscn")

var out := "/tmp/homenagem_fotos"


func _initialize() -> void:
	call_deferred("_run")


func _foto(nome: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, nome])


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
	var s = game.sacrificio
	s.start_from_datacenter(1000.0)
	s.subsolo.pular_cena()
	for x in [1000.0, 1250.0, 1500.0]:
		game.player.position.x = x
		game.player.velocity = Vector2.ZERO
		await create_timer(2.2).timeout
		_foto("corredor_%d" % int(x))
	game.player.position.x = 2155.0
	s._start_farewell()
	for k in [2.0, 6.0, 8.5, 1.5]:
		await create_timer(k).timeout
		_foto("despedida_%d" % k)
	await create_timer(1.0).timeout
	_foto("despedida_gesto")
	quit(0)
