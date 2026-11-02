extends SceneTree
## Quadros da parte 2D do final, em tempo real (precisa de janela).
## Uso: godot --path . --script res://tools/capture_sacrificio.gd -- <pasta> <alarme|corredor|despedida|epilogo>

const MAIN_SCENE := preload("res://scenes/main.tscn")
const TIMES := {
	"alarme": [1.6, 6.0, 13.5, 16.6, 19.5],
	"corredor": [0.8, 2.5, 4.5],
	"despedida": [1.6, 6.2, 10.4, 14.0, 16.4, 19.0, 21.2, 23.0, 23.9],
	"epilogo": [2.0, 4.5, 8.0, 12.0, 16.5, 21.0, 27.5],
	# tempos contados a partir do "obrigado" do Buddy (t = 15,2 da despedida)
	"transicao": [0.6, 2.4, 3.4, 4.1, 4.45, 4.75, 5.1, 5.5, 5.9, 6.3, 6.9, 7.6],
}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/sacrificio"
	var mode := args[1] if args.size() > 1 else "despedida"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._cancel_gta_cameo()
	var s = game.sacrificio
	match mode:
		"alarme":
			game.load_room(s._room_index("gabinete"), 860.0)
			s.start_alarm()
		"corredor":
			s.start_from_datacenter(420.0)
		"despedida":
			s.start_from_datacenter(1450.0)
			game.player.position.x = 1556.0
		"epilogo":
			s.start_from_datacenter(1450.0)
			s._begin("corte")
			s.on_cutscene_finished()
		"transicao":
			# chega ao subsolo (o 3D é montado no glitch da chegada) e só depois vai à despedida
			s.start_from_datacenter(1500.0)
			for _f in range(150):
				await process_frame
			game.player.position.x = 1850.0
			await process_frame
			await process_frame
			s.t = 15.0
	var t0 := Time.get_ticks_msec()
	var xs := [600.0, 980.0, 1380.0]
	var i := 0
	for at in TIMES[mode]:
		while (Time.get_ticks_msec() - t0) / 1000.0 < float(at):
			await process_frame
		if mode == "corredor":
			game.player.position.x = xs[mini(i, xs.size() - 1)]
			await process_frame
			await process_frame
		var img := root.get_texture().get_image()
		img.save_png("%s/%s_%05.1f.png" % [out, mode, float(at)])
		print("saved ", at)
		i += 1
	quit(0)
