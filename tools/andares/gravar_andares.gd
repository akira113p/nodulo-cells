extends SceneTree
## Joga sozinho os andares do meio para gravar um vídeo (Movie Maker, 30 fps, precisa de janela). Uso:
##   godot --path . --write-movie /tmp/andares.avi --fixed-fps 30 --script res://tools/andares/gravar_andares.gd
## Mostra: o elevador, a triagem de phishing, o quadro de riscos, o duelo do Colecionador, a impressora e o fliperama.

const MAIN := preload("res://scenes/main.tscn")

var game: Node


func _initialize() -> void:
	call_deferred("_run")


func _sala(id: String) -> int:
	for i in game.config["salas"].size():
		if String(game.config["salas"][i].get("id", "")) == id:
			return i
	return -1


func _esperar(quadros: int) -> void:
	for i in quadros:
		await process_frame


func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = MAIN.instantiate()
	root.add_child(game)
	await _esperar(8)
	game._cancel_gta_cameo()
	game.andares.props.caminho_progresso = "user://progresso_video.cfg"
	for m in ["cracha_recepcao", "notebook_configurado", "celula_dourada"]:
		game.completed_missions[m] = true
	# elevador: Recepção → Open Space
	game.load_room(0, 975.0)
	await _esperar(40)
	game.dc_elevator._confirm(1)
	while game.dc_elevator.state != "":
		await process_frame
	await _esperar(30)
	# impressora do Open Space
	game.player.position.x = 1630.0
	await _esperar(20)
	game.andares.try_interact()
	await _esperar(70)
	# andar 3: triagem de phishing
	game.completed_missions.erase("seguranca_aprovada")
	game.load_room(_sala("seguranca"), 400.0)
	await _esperar(70)
	game.andares.iniciar("seguranca", Callable())
	await _esperar(40)
	var tela = game.andares.tela
	for k in 6:
		var e: Dictionary = tela.emails[tela.i]
		var errar := k == 1
		tela.decidir("phishing" if bool(e["phishing"]) != errar else "legitimo")
		await _esperar(60 if errar else 36)
		tela.proximo()
		await _esperar(10)
	await _esperar(50)
	tela.concluir(false)
	await _esperar(20)
	game.andares.encerrar()
	# andar 4: quadro de riscos
	game.load_room(_sala("crise"), 400.0)
	await _esperar(70)
	game.andares.iniciar("crise", Callable())
	await _esperar(40)
	tela = game.andares.tela
	for k in 6:
		var c: Dictionary = tela.cartas[tela.i]
		tela.responder("plano" if k == 2 and String(c["destino"]) != "plano" else String(c["destino"]))
		await _esperar(34)
	await _esperar(50)
	game.andares.encerrar()
	# andar 5: duelo do Colecionador
	game.completed_missions.erase("aprovacao_diretor")
	game.load_room(_sala("gabinete"), 400.0)
	await _esperar(70)
	var npc := {}
	for n in game.active_npcs:
		if String(n.get("id", "")) == "diretor":
			npc = n
	game.quiz_data = npc["quiz_final"]
	game.player.position = Vector2(float(npc.get("x", 980.0)) - 70.0, game.ground_y)
	game.andares.iniciar_duelo(npc)
	await _esperar(70)
	tela = game.andares.tela
	tela.comecar()
	await _esperar(30)
	tela.responder(int(tela.e["perguntas"][0]["correta"]))
	await _esperar(80)
	tela.responder((int(tela.e["perguntas"][1]["correta"]) + 1) % 3)
	await _esperar(190)
	await _esperar(30)
	game.andares.encerrar()
	# fliperama do Laboratório
	game.load_room(_sala("laboratorio"), 900.0)
	game.player.position.x = 1030.0
	await _esperar(50)
	game.andares.try_interact()
	tela = game.andares.tela
	# um "jogador automático": vai em direção ao item bom mais baixo e foge dos maus
	for k in 440:
		var alvo := -1.0
		var y_max := -1.0
		for it in tela.e["itens"]:
			if bool(it["bom"]) and float(it["y"]) > y_max:
				y_max = float(it["y"])
				alvo = float(it["x"])
		if alvo >= 0.0:
			tela.e["x"] = move_toward(float(tela.e["x"]), alvo, 8.0)
		await process_frame
	game.andares.encerrar()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://progresso_video.cfg"))
	quit(0)
