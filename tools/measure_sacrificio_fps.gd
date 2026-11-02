extends SceneTree
## FPS médio das partes 2D do final (precisa de janela): corredor do subsolo em pane, a entrada
## da antessala (o 3D ao vivo aparecendo), a despedida, o Núcleo chamando, a chegada no 3D e o
## epílogo. Uso: godot --path . --script res://tools/measure_sacrificio_fps.gd

const MAIN_SCENE := preload("res://scenes/main.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _measure(label: String, seconds: float) -> void:
	var frames := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(seconds * 1000.0):
		await process_frame
		frames += 1
	print("FPS %s: %.1f" % [label, frames / seconds])


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	game._cancel_gta_cameo()
	var s = game.sacrificio
	s.start_from_datacenter(400.0)
	for i in 120:
		await process_frame
	game.player.position.x = 600.0
	await _measure("corredor (racks, faíscas, giroflex)", 4.0)
	game.player.position.x = 1450.0
	await _measure("entrada da antessala (2D + 3D ao vivo)", 3.0)
	game.player.position.x = 2200.0
	while s.phase != "despedida":
		await process_frame
	await _measure("despedida (antessala 3D ao vivo)", 3.0)
	s.t = 17.7
	await _measure("o Núcleo chamando", 2.0)
	while s.phase != "corte":
		await process_frame
	await _measure("chegada no 3D (cacos e voo)", 2.0)
	game.loki_cutscene.stop_cutscene()
	await _measure("epílogo", 3.0)
	quit(0)
