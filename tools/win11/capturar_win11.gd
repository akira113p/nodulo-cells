extends SceneTree
## Joga o notebook do Open Space sozinho: anda até a mesa, liga, lê e responde o email, arruma os arquivos (com o
## pop-up do antivírus), entra na intranet, roda o setup e desliga. Precisa de janela. Uso:
##   godot --path . --write-movie docs/win11/captures/win11.avi --fixed-fps 30 --script res://tools/win11/capturar_win11.gd

const MAIN_SCENE := preload("res://scenes/main.tscn")

var game: Node
var w: Node


func _initialize() -> void:
	call_deferred("_run")


func _esperar(s: float) -> void:
	await create_timer(s).timeout


func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._cancel_gta_cameo()
	game.completed_missions["cracha_recepcao"] = true
	w = game.win11_andar
	game.load_room(_idx("salao"), 380.0)
	game.player.position.x = 380.0
	game.dossies_coletados = game.total_dossies
	await _esperar(1.0)
	game.player.position.x = 500.0
	w.try_interact()
	await _esperar(1.6)
	await _esperar(4.2)  # atualizações e logon
	w.desktop.boot.botao_entrar.pressed.emit()
	await _esperar(1.2)
	var email = w.desktop.abrir_app("email").conteudo.get_child(0)
	await _esperar(0.8)
	for i in 3:
		email.abrir_email(i)
		await _esperar(0.9)
	email.abrir_email(0)
	await _esperar(0.6)
	email.responder(0, 0)
	await _esperar(1.0)
	var expl = w.desktop.abrir_app("explorador").conteudo.get_child(0)
	await _esperar(0.8)
	w.desktop.popups.disparar("antivirus")
	await _esperar(1.4)
	var conteudo = JSON.parse_string(FileAccess.get_file_as_string("res://data/win11_conteudo.json"))
	for a in conteudo["arquivos"]:
		expl.mover(a["nome"], a["destino"])
		await _esperar(0.45)
	await _esperar(0.8)
	var nav = w.desktop.abrir_app("navegador").conteudo.get_child(0)
	await _esperar(0.8)
	nav.ir("intranet.nodulo.local")
	await _esperar(1.0)
	nav.entrar(conteudo["intranet"]["usuario"], conteudo["intranet"]["senha"])
	await _esperar(1.2)
	var term = w.desktop.abrir_app("terminal").conteudo.get_child(0)
	await _esperar(0.8)
	term.executar("help")
	await _esperar(0.8)
	term.executar(conteudo["terminal"]["comando"])
	await _esperar(3.0)
	await _esperar(1.0)
	w._input(_esc())
	await _esperar(1.5)
	quit(0)


func _esc() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	return e


func _idx(id: String) -> int:
	var salas: Array = game.config["salas"]
	for i in salas.size():
		if String(salas[i]["id"]) == id:
			return i
	return 0
