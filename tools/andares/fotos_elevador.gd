extends SceneTree
## Quadros da viagem do elevador (precisa de janela). Uso:
##   godot --path . --script res://tools/andares/fotos_elevador.gd -- <pasta> [andar_destino_idx] [intervalo_em_quadros]

const MAIN := preload("res://scenes/main.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var pasta := args[0] if args.size() > 0 else "/tmp/elevador"
	var destino := int(args[1]) if args.size() > 1 else 1
	var passo := int(args[2]) if args.size() > 2 else 7
	DirAccess.make_dir_recursive_absolute(pasta)
	root.size = Vector2i(1280, 720)
	var game: Node = MAIN.instantiate()
	root.add_child(game)
	for i in 5:
		await process_frame
	game._cancel_gta_cameo()
	for m in ["cracha_recepcao", "notebook_configurado", "celula_dourada", "seguranca_aprovada", "crise_resolvida", "aprovacao_diretor"]:
		game.completed_missions[m] = true
	game.load_room(0, 975.0)
	for i in 50:
		await process_frame
	game.dc_elevator._confirm(destino)
	var n := 0
	var quadros := 0
	while game.dc_elevator.state != "" and n < 400:
		if quadros % passo == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/q_%03d.png" % [pasta, quadros / passo])
		await process_frame
		quadros += 1
		n += 1
	quit(0)
