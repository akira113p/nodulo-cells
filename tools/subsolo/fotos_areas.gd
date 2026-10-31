extends SceneTree
## Tira uma foto de cada área do Subsolo (precisa de janela). Uso:
##   godot --path . --script res://tools/subsolo/fotos_areas.gd -- <pasta>

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var out := "/tmp/subsolo_fotos"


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
	var s = game.sacrificio
	s.start_from_datacenter(300.0)
	var m := Mapa.carregar()
	for id in m["ordem"]:
		s.subsolo.entrar(id)
		var a: Dictionary = Mapa.area(id)
		var pontos := [0.15, 0.5, 0.85] if float(a["largura"]) > 2000.0 else [0.5]
		for k in pontos.size():
			var x: float = float(a["largura"]) * float(pontos[k])
			game.player.position = Vector2(x, float(a["ground_y"]) if float(a["altura"]) <= 720.0 else float(a["plataformas"][mini(k * 3, (a["plataformas"] as Array).size() - 1)]["top_y"]))
			game.player.velocity = Vector2.ZERO
			s.set_process(false)
			for i in 40:
				await process_frame
			var img: Image = root.get_viewport().get_texture().get_image()
			img.save_png("%s/%s_%d.png" % [out, id, k])
			s.set_process(true)
	quit(0)
