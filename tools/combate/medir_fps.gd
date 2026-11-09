extends SceneTree
## Mede o FPS no Subsolo com e sem o combate (precisa de janela). Uso: godot --path . --script res://tools/combate/medir_fps.gd

const MAIN_SCENE := preload("res://scenes/main.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _medir(rotulo: String, seg: float) -> void:
	var ini := Time.get_ticks_usec()
	var ult := ini
	var n := 0
	var pior := 0.0
	while float(Time.get_ticks_usec() - ini) / 1.0e6 < seg:
		await process_frame
		var agora := Time.get_ticks_usec()
		pior = maxf(pior, float(agora - ult) / 1000.0)
		ult = agora
		n += 1
	print("%s: %.1f fps medios, pior quadro %.1f ms" % [rotulo, n / (float(Time.get_ticks_usec() - ini) / 1.0e6), pior])


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var s = game.sacrificio
	s.phase = "subsolo"
	game.load_room(game.config["salas"].size() - 1, 170.0)
	var sub = s.subsolo
	sub.pular_cena()
	sub.entrar("hub", 300.0)
	sub.pular_cena()
	sub.invulneravel(9999.0)
	await create_timer(3.0).timeout  # a fila de texturas termina
	await _medir("hub com combate", 4.0)
	sub.combate.set_process(false)
	sub.combate.visible = false
	sub.combate.inimigos.clear()
	await _medir("hub sem combate", 4.0)
	sub.entrar("corredor_racks", 150.0)
	sub.pular_cena()
	await _medir("labirinto sem combate", 4.0)
	quit(0)
