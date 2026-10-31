extends SceneTree

# O notebook do Open Space ligado ao onboarding (scripts/win11/win11_andar.gd e os ganchos do game.gd): sentar na
# mesa com [E], o desktop, Esc para levantar, a missão (5 tarefas + 3 pergaminhos) e o elevador do 3º andar.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const MESA_X := 560.0
const Tema := preload("res://scripts/win11/win11_tema.gd")

var falhas := 0
var game: Node
var w: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	game.completed_missions["cracha_recepcao"] = true
	w = game.get("win11_andar")
	expect(w != null, "o jogo tem o nó do notebook")
	if w != null:
		for secao in ["_portao", "_longe_e_sala_errada", "_ligar_e_esc", "_esc_cedo", "_trocar_de_sala", "_missao_e_elevador", "_reabrir"]:
			var r = await call(secao)
			if r != true:
				expect(false, "seção %s não terminou (erro de script?)" % secao)
	game.queue_free()
	await process_frame
	Tema.esvaziar_cache()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("WIN11_ANDAR falhou: %d" % falhas)
		quit(1)
		return
	print("WIN11_ANDAR ok")
	quit(0)


func _idx(id: String) -> int:
	var salas: Array = game.config["salas"]
	for i in salas.size():
		if String(salas[i]["id"]) == id:
			return i
	return -1


func _tecla(codigo: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = codigo
	e.pressed = true
	return e


func _no_desk() -> void:
	game.load_room(_idx("salao"), 300.0)
	game.player.position.x = MESA_X
	game.player.velocity = Vector2.ZERO


func _abrir() -> void:
	_no_desk()
	expect(w.try_interact(), "[E] na mesa abre o notebook")
	await create_timer(1.6).timeout


func _portao() -> bool:
	expect(game.dc_elevator.blocking_mission(_idx("laboratorio")) == "notebook_configurado", "o 3º andar depende do notebook")
	return true


func _longe_e_sala_errada() -> bool:
	_no_desk()
	game.player.position.x = 1500.0
	expect(not w.try_interact() and w.estado == "fora", "longe da mesa não abre")
	game.load_room(_idx("laboratorio"), 300.0)
	game.player.position.x = MESA_X
	expect(not w.try_interact() and w.estado == "fora", "em outra sala não abre")
	return true


func _ligar_e_esc() -> bool:
	await _abrir()
	expect(w.estado == "ligado" and w.desktop != null, "o desktop aparece")
	expect(w.locks_player() and game.is_player_control_frozen(), "o jogador fica parado")
	expect(w.handle_input(_tecla(KEY_D)), "as teclas do escritório não passam")
	expect(w.try_interact(), "[E] com o desktop aberto não reabre nem vaza")
	w._input(_tecla(KEY_ESCAPE))
	await create_timer(0.8).timeout
	expect(w.estado == "fora" and not w.locks_player() and not game.is_player_control_frozen(), "Esc levanta e devolve o controle")
	expect(w.desktop == null and w.camada.get_child_count() == 0, "o desktop é liberado")
	expect(not w.handle_input(_tecla(KEY_D)), "fechado, as teclas voltam ao jogo")
	return true


func _esc_cedo() -> bool:
	_no_desk()
	w.try_interact()
	await create_timer(0.2).timeout
	w._input(_tecla(KEY_ESCAPE))
	await create_timer(0.8).timeout
	expect(w.estado == "fora" and w.camada.get_child_count() == 0 and not game.is_player_control_frozen(), "Esc durante a entrada cancela limpo")
	return true


func _trocar_de_sala() -> bool:
	await _abrir()
	game.load_room(_idx("laboratorio"), 300.0)
	expect(w.estado == "fora" and w.camada.get_child_count() == 0, "trocar de sala fecha o desktop")
	return true


func _missao_e_elevador() -> bool:
	game.completed_missions.erase("notebook_configurado")
	game.completed_missions.erase("dossies_cultura")
	game.dossies_coletados = 0
	await _abrir()
	for t in ["ligar", "email", "arquivos", "intranet", "setup"]:
		w.desktop.marcar(t)
	w.concluir_se_possivel()
	expect(not game.completed_missions.get("notebook_configurado", false), "sem os pergaminhos a missão não conclui")
	expect(game.dc_elevator.blocking_mission(_idx("laboratorio")) == "notebook_configurado", "o elevador continua trancado")
	game.dossies_coletados = game.total_dossies
	w.concluir_se_possivel()
	expect(game.completed_missions.get("notebook_configurado", false), "com os pergaminhos a missão conclui")
	expect(game.dc_elevator.blocking_mission(_idx("laboratorio")) == "", "o elevador libera o 3º andar")
	w._input(_tecla(KEY_ESCAPE))
	await create_timer(0.8).timeout
	return true


func _reabrir() -> bool:
	await _abrir()
	expect(w.desktop.feitas.size() == 5 and w.desktop.tudo_feito(), "reabrir mostra as 5 tarefas feitas")
	expect(w.desktop.boot == null or not is_instance_valid(w.desktop.boot) or not w.desktop.boot.visible, "reabrir não repete o boot")
	expect(not w.desktop.popups.agendado, "reabrir não reagenda pop-ups")
	w._input(_tecla(KEY_ESCAPE))
	await create_timer(0.8).timeout
	return true


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
