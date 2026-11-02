extends SceneTree
## Joga o final inteiro sozinho, para gravar com o Movie Maker do Godot:
## alarme na Diretoria -> elevador até o Subsolo (apagão) -> corredor do Data Center ->
## antessala 3D ao vivo -> despedida -> o Núcleo chama -> a quebra para o 3D -> cena 3D completa
## -> epílogo -> cartela FIM.
## Uso: godot --path . --write-movie final.avi --fixed-fps 30 --resolution 1280x720 \
##        --script res://tools/record_final_demo.gd [-- --pular-3d]

const MAIN_SCENE := preload("res://scenes/main.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _press(key: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = down
	Input.parse_input_event(ev)


func _wait(seconds: float) -> void:
	var frames := int(seconds * 30.0)
	for i in frames:
		await process_frame


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._cancel_gta_cameo()
	# trava de segurança: nunca grava mais de 7 minutos de vídeo
	create_timer(420.0).timeout.connect(quit)
	var s = game.sacrificio
	var skip_3d := OS.get_cmdline_user_args().has("--pular-3d")
	# 1) Diretoria: o desafio acabou e o alarme dispara
	game.load_room(s._room_index("gabinete"), 860.0)
	await _wait(1.0)
	s.start_alarm()
	print("DEMO alarme")
	while s.phase == "alarme":
		await process_frame
	# 2) até o elevador e Subsolo
	await _wait(0.8)
	var el = game.dc_elevator
	# a tecla é apertada de novo a cada quadro porque o Godot solta tudo se a janela perder o foco
	while game.player.position.x > el.elevator_x() + 20.0:
		_press(KEY_A, true)
		await process_frame
	_press(KEY_A, false)
	await _wait(0.4)
	print("DEMO elevador")
	el._confirm(s._room_index("datacenter"))
	while s.phase != "corredor":
		await process_frame
	while el.is_busy():
		await process_frame
	# 3) corredor do Data Center até a antessala do Núcleo
	await _wait(1.2)
	while s.phase == "corredor":
		_press(KEY_D, true)
		await process_frame
	_press(KEY_D, false)
	print("DEMO despedida")
	# 4) despedida, transição e a cena 3D
	while s.phase == "despedida":
		await process_frame
	if skip_3d:
		await _wait(3.0)
		game.loki_cutscene.stop_cutscene()
	while game.loki_cutscene.is_active:
		await process_frame
	print("DEMO epilogo")
	# 5) epílogo e cartela
	while s.phase == "epilogo":
		await process_frame
	await _wait(9.0)
	await _wait(1.5)
	quit(0)
