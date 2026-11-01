extends SceneTree
## Uma foto de cada referência do Subsolo, com o estagiário perto dela (precisa de janela). Uso:
##   godot --path . --script res://tools/subsolo/fotos_referencias.gd -- <pasta>

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const Ref := preload("res://scripts/subsolo/subsolo_referencias.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var out := "/tmp/ref_fotos"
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
	s.phase = "subsolo"
	game.load_room(game.config["salas"].size() - 1, 170.0)
	s.subsolo.pular_cena()
	var n := 0
	for r in Ref.carregar()["referencias"]:
		if String(r["tipo"]) == "som":
			continue
		var a: Dictionary = Mapa.area(String(r["area"]))
		s.subsolo.entrar(String(r["area"]), 100.0)
		s.subsolo.pular_cena()
		var y := float(a["plataformas"][int(r["plataforma"])]["top_y"]) if r.has("plataforma") else float(a["ground_y"])
		game.player.position = Vector2(float(r["x"]) - (60.0 if r.has("plataforma") else 170.0), y - 4.0)
		game.player.velocity = Vector2.ZERO
		game.camera.reset_smoothing()
		await create_timer(2.6).timeout
		root.get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [out, n, r["id"]])
		n += 1
	quit(0)
