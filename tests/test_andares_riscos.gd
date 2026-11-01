extends SceneTree

# O quadro de riscos do andar 4 ligado à luta do Ganondorf (andares_riscos.gd e o gancho do ssf2_andar): falar com o chefe abre o
# quadro, acertar as seis cartas dá bônus 2, cada erro custa 5 s do relógio, o prazo que estoura fecha o quadro, Esc pula sem bônus
# e as teclas do escritório não vazam.

const MAIN_SCENE := preload("res://scenes/main.tscn")

var falhas := 0
var game: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	for secao in ["_perfeito", "_erro_custa_tempo", "_prazo_estoura", "_pular", "_teclas_nao_vazam"]:
		var r = await call(secao)
		if r != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	game.queue_free()
	await process_frame
	if falhas > 0:
		push_error("ANDARES_RISCOS falhou: %d" % falhas)
		quit(1)
		return
	print("ANDARES_RISCOS ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)


func _sala(id: String) -> int:
	for i in game.config["salas"].size():
		if String(game.config["salas"][i].get("id", "")) == id:
			return i
	return -1


func _tecla(k: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = true
	root.push_input(ev)
	var solta := ev.duplicate() as InputEventKey
	solta.pressed = false
	root.push_input(solta)


## Abre o quadro de riscos falando com o Ganondorf no andar 4.
func _abrir() -> bool:
	game.dialogue_active = false
	game.completed_missions.erase("crise_resolvida")
	game.andares.feitos.erase("crise")
	game.ssf2_andar.bonus_por_andar.erase("crise")
	game.ssf2_andar.nivel_atual["crise"] = 6
	game.load_room(_sala("crise"), 400.0)
	var npc := {}
	for n in game.active_npcs:
		if String(n.get("id", "")) == "ssf2_ganondorf":
			npc = n
	game.player.position.x = float(npc.get("x", 0.0)) - 60.0
	_tecla(KEY_E)
	for i in 10:
		if not game.dialogue_active:
			break
		_tecla(KEY_E)
	return game.andares.estado == "riscos" and game.andares.tela != null


func _perfeito() -> bool:
	expect(_abrir(), "falar com o Ganondorf abre o quadro de riscos")
	expect(game.ssf2_andar.estado == "fora" and game.is_player_control_frozen(), "a luta espera e o estagiário fica parado")
	var tela = game.andares.tela
	expect(tela.cartas.size() == 6 and tela.fase == "jogando", "seis cartas para colocar")
	for k in 6:
		var c: Dictionary = tela.cartas[tela.i]
		tela.responder(String(c["destino"]))
	expect(tela.fase == "fim" and tela.acertou == 6 and tela.erros == 0, "seis acertos fecham o quadro")
	tela.concluir(false)
	await process_frame
	expect(game.andares.estado == "fora" and game.andares.feitos.has("crise"), "o desafio fica registrado")
	expect(int(game.ssf2_andar.bonus_por_andar.get("crise", -1)) == 2, "seis acertos dão bônus 2")
	expect(game.ssf2_andar.estado == "provocacao" and game.ssf2_andar.nivel_efetivo() == 4, "o computador começa 2 níveis mais fraco (6 − 2 = 4)")
	game.ssf2_andar._encerrar(true)
	return true


func _erro_custa_tempo() -> bool:
	expect(_abrir(), "o quadro abre")
	var tela = game.andares.tela
	var antes: float = tela.restante()
	var c: Dictionary = tela.cartas[tela.i]
	var errado := "plano" if String(c["destino"]) != "plano" else "escalar"
	tela.responder(errado)
	expect(tela.erros == 1 and tela.acertou == 0, "um erro registrado")
	expect(absf((antes - tela.restante()) - 5.0) < 0.01, "o erro custa 5 s do relógio (%.2f)" % (antes - tela.restante()))
	game.andares.encerrar()
	return true


func _prazo_estoura() -> bool:
	expect(_abrir(), "o quadro abre")
	var tela = game.andares.tela
	var c: Dictionary = tela.cartas[tela.i]
	tela.responder(String(c["destino"]))
	tela._atualizar(60.0)
	expect(tela.estourou and tela.fase == "fim", "sem tempo, o quadro fecha")
	expect(tela.resultado()["acertos"] == 1 and tela.resultado()["bonus"] == 0, "uma carta certa não dá bônus")
	game.andares.encerrar()
	return true


func _pular() -> bool:
	expect(_abrir(), "o quadro abre")
	_tecla(KEY_ESCAPE)
	await process_frame
	expect(game.andares.estado == "fora" and not game.andares.feitos.has("crise"), "Esc pula sem registrar")
	expect(game.ssf2_andar.estado == "provocacao" and game.ssf2_andar.nivel_efetivo() == 6, "pular segue para a luta no nível normal")
	game.ssf2_andar._encerrar(true)
	return true


func _teclas_nao_vazam() -> bool:
	expect(_abrir(), "o quadro abre")
	var batalha_antes: bool = game.battle_mgr.is_active
	for k in [KEY_E, KEY_B, KEY_L, KEY_F5, KEY_J]:
		_tecla(k)
	await process_frame
	expect(not game.dialogue_active and game.battle_mgr.is_active == batalha_antes and not game.sacrificio.active(), "B, L, E e F5 não vazam")
	expect(game.andares.estado == "riscos", "o quadro continua aberto")
	game.andares.encerrar()
	return true
