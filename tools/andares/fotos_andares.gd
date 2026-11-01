extends SceneTree
## Fotos dos desafios e do cenário dos andares do meio (precisa de janela). Uso:
##   godot --path . --script res://tools/andares/fotos_andares.gd -- <pasta> <triagem|riscos|duelo|cenario|props>

const MAIN := preload("res://scenes/main.tscn")

var game: Node
var pasta := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	pasta = args[0] if args.size() > 0 else "/tmp/andares"
	var modo := args[1] if args.size() > 1 else "triagem"
	DirAccess.make_dir_recursive_absolute(pasta)
	root.size = Vector2i(1280, 720)
	game = MAIN.instantiate()
	root.add_child(game)
	for i in 5:
		await process_frame
	game._cancel_gta_cameo()
	match modo:
		"triagem":
			await _triagem()
		"riscos":
			await _riscos()
		"duelo":
			await _duelo()
		"cenario":
			await _cenario()
		"props":
			await _props()
	quit(0)


func _sala(id: String) -> int:
	for i in game.config["salas"].size():
		if String(game.config["salas"][i].get("id", "")) == id:
			return i
	return -1


func _esperar(quadros: int) -> void:
	for i in quadros:
		await process_frame


func _foto(nome: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])


func _triagem() -> void:
	game.load_room(_sala("seguranca"), 400.0)
	await _esperar(20)
	game.andares.iniciar("seguranca", Callable())
	await _esperar(20)
	await _foto("triagem_1_ler")
	var tela = game.andares.tela
	tela.decidir("phishing" if not bool(tela.emails[0]["phishing"]) else "legitimo")  # errado de propósito
	await _esperar(14)
	await _foto("triagem_2_queda")
	await _esperar(26)
	await _foto("triagem_3_erro")
	tela.proximo()
	tela.decidir("phishing" if bool(tela.emails[tela.i]["phishing"]) else "legitimo")
	await _esperar(8)
	await _foto("triagem_4_certo")
	tela.proximo()
	for k in 4:
		tela.decidir("phishing" if bool(tela.emails[tela.i]["phishing"]) else "legitimo")
		tela.proximo()
	await _esperar(10)
	await _foto("triagem_5_fim")


func _riscos() -> void:
	game.load_room(_sala("crise"), 400.0)
	await _esperar(20)
	game.andares.iniciar("crise", Callable())
	await _esperar(30)
	await _foto("riscos_1_carta")
	var tela = game.andares.tela
	tela.responder(String(tela.cartas[tela.i]["destino"]))
	await _esperar(8)
	await _foto("riscos_2_voando")
	await _esperar(24)
	var c: Dictionary = tela.cartas[tela.i]
	tela.responder("plano" if String(c["destino"]) != "plano" else "escalar")
	await _esperar(40)
	await _foto("riscos_3_erro")
	for k in 4:
		tela.responder(String(tela.cartas[tela.i]["destino"]))
	await _esperar(20)
	await _foto("riscos_4_fim")


func _duelo() -> void:
	pass


func _cenario() -> void:
	for id in ["seguranca", "crise", "gabinete"]:
		game.load_room(_sala(id), 600.0)
		await _esperar(60)
		await _foto("cenario_" + id)


func _props() -> void:
	pass
