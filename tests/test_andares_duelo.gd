extends SceneTree

# O duelo do Colecionador no andar 5 (andares_duelo.gd, duelo_logica.gd e o gancho do quiz no game.gd): falar com o Colecionador
# abre o duelo no lugar do quiz, cinco acertos vencem e concluem a missão pelo mesmo caminho do quiz antigo, errar chama células que
# acertam quem está no chão e passam por quem pula, zerar as vidas reinicia a rodada, Esc desiste, as teclas não vazam e um
# andar já concluído cai no quiz antigo.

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
	for secao in ["_abre_no_lugar_do_quiz", "_erro_chama_celulas", "_desvio_pelo_pulo", "_sem_vidas_reinicia", "_desistir", "_teclas_nao_vazam", "_ja_concluido", "_vitoria"]:
		var r = await call(secao)
		if r != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	game.queue_free()
	await process_frame
	if falhas > 0:
		push_error("ANDARES_DUELO falhou: %d" % falhas)
		quit(1)
		return
	print("ANDARES_DUELO ok")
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


## Vai à Diretoria e fala com o Colecionador até o duelo abrir.
func _abrir() -> bool:
	game.andares.encerrar()
	game.dialogue_active = false
	game.quiz_active = false
	game.completed_missions.erase("aprovacao_diretor")
	game.load_room(_sala("gabinete"), 400.0)
	var npc := {}
	for n in game.active_npcs:
		if String(n.get("id", "")) == "diretor":
			npc = n
	game.player.position = Vector2(float(npc.get("x", 980.0)) - 70.0, game.ground_y)
	_tecla(KEY_E)
	for i in 10:
		if not game.dialogue_active:
			break
		_tecla(KEY_E)
	return game.andares.estado == "duelo" and game.andares.tela != null


func _certa(tela) -> int:
	return int(tela.e["perguntas"][int(tela.e["i"])]["correta"])


func _errada(tela) -> int:
	return (_certa(tela) + 1) % 3


# --- seções ---------------------------------------------------------------------------------------------

func _abre_no_lugar_do_quiz() -> bool:
	expect(_abrir(), "falar com o Colecionador abre o duelo")
	expect(not game.quiz_active, "o quiz antigo não abre")
	var tela = game.andares.tela
	expect(tela.fase == "intro" and game.is_player_control_frozen(), "o duelo começa na fala dele, com o estagiário parado")
	tela.comecar()
	expect(tela.fase == "pergunta" and int(tela.e["paciencia"]) == 5 and int(tela.e["vidas"]) == 3, "paciência 5 e 3 vidas")
	game.andares.encerrar()
	return true


func _erro_chama_celulas() -> bool:
	expect(_abrir(), "o duelo abre")
	var tela = game.andares.tela
	tela.comecar()
	var errada: int = _errada(tela)
	tela.responder(errada)
	expect(tela.fase == "ataque" and tela.agenda.size() == 3, "errar chama o ataque de 3 células")
	expect(not game.is_player_control_frozen(), "durante o ataque o estagiário se mexe")
	expect(int(tela.e["i"]) == 0 and int(tela.e["paciencia"]) == 5, "o erro não avança nem tira paciência")
	# o estagiário parado no chão leva a primeira célula
	game.player.position = Vector2(tela.ARENA_X, game.ground_y)
	var viu_partes := 0
	var viu_carga := false
	var viu_parada := false
	for i in 80:
		tela._process(0.05)
		viu_partes = maxi(viu_partes, tela._parts.size())
		viu_carga = viu_carga or tela._carga > 0.0
		viu_parada = viu_parada or tela._hitstop > 0.0
	expect(int(tela.e["vidas"]) < 3, "a célula baixa acerta quem está no chão (vidas %d)" % int(tela.e["vidas"]))
	expect(viu_carga and viu_partes > 20 and viu_parada, "o Colecionador carrega antes de lançar, o disparo e o impacto soltam partículas e o impacto congela um instante")
	game.andares.encerrar()
	return true


func _desvio_pelo_pulo() -> bool:
	expect(_abrir(), "o duelo abre")
	var tela = game.andares.tela
	tela.comecar()
	tela.responder(_errada(tela))
	# a primeira célula é sempre baixa: com o estagiário no alto (pulo), ela passa
	var vidas_antes := int(tela.e["vidas"])
	tela.agenda = [{"t": 0.0, "alto": false}]
	game.player.position = Vector2(tela.ARENA_X, game.ground_y - 150.0)
	for i in 60:
		tela._process(0.05)
	expect(int(tela.e["vidas"]) == vidas_antes, "o pulo desvia da célula baixa")
	# a alta passa por cima de quem fica no chão
	tela.agenda = [{"t": 0.0, "alto": true}]
	tela._t_ataque = 0.0
	game.player.position = Vector2(tela.ARENA_X, game.ground_y)
	var antes := int(tela.e["vidas"])
	for i in 60:
		tela._process(0.05)
	expect(int(tela.e["vidas"]) == antes, "a célula alta passa por cima de quem está no chão")
	expect(tela.fase == "pergunta", "acabado o ataque, a mesma pergunta volta")
	game.andares.encerrar()
	return true


func _sem_vidas_reinicia() -> bool:
	expect(_abrir(), "o duelo abre")
	var tela = game.andares.tela
	tela.comecar()
	tela.responder(_certa(tela))
	tela._process(3.0)
	expect(tela.fase == "pergunta" and int(tela.e["i"]) == 1, "um acerto avança a pergunta")
	tela.responder(_errada(tela))
	game.player.position = Vector2(tela.ARENA_X, game.ground_y)
	# três células baixas com o estagiário parado: as três acertam (a invulnerabilidade dura 0,6 s)
	tela.agenda = [{"t": 0.0, "alto": false}, {"t": 1.0, "alto": false}, {"t": 2.0, "alto": false}]
	tela._t_ataque = 0.0
	for i in 200:
		tela._process(0.05)
		if tela.fase == "derrota":
			break
	expect(tela.fase == "derrota" and int(tela.e["vidas"]) == 0, "sem vidas, o duelo mostra a derrota")
	tela._process(3.0)
	expect(tela.fase == "pergunta" and int(tela.e["vidas"]) == 3 and int(tela.e["i"]) == 1 and int(tela.e["paciencia"]) == 4, "a rodada recomeça sem perder o progresso")
	game.andares.encerrar()
	return true


func _desistir() -> bool:
	expect(_abrir(), "o duelo abre")
	_tecla(KEY_ESCAPE)
	await process_frame
	expect(game.andares.estado == "fora" and not bool(game.completed_missions.get("aprovacao_diretor", false)), "Esc desiste sem concluir")
	expect(not game.is_player_control_frozen(), "o controle volta")
	return true


func _teclas_nao_vazam() -> bool:
	expect(_abrir(), "o duelo abre")
	var batalha_antes: bool = game.battle_mgr.is_active
	for k in [KEY_B, KEY_L, KEY_F5, KEY_J]:
		_tecla(k)
	await process_frame
	expect(game.battle_mgr.is_active == batalha_antes and not game.sacrificio.active(), "B e L não vazam")
	expect(game.andares.estado == "duelo", "o duelo continua aberto")
	game.andares.encerrar()
	return true


func _ja_concluido() -> bool:
	game.andares.encerrar()
	game.dialogue_active = false
	game.quiz_active = false
	game.completed_missions["aprovacao_diretor"] = true
	game.load_room(_sala("gabinete"), 400.0)
	expect(not game.andares.iniciar_duelo({}), "com a missão concluída o duelo não abre")
	game.completed_missions.erase("aprovacao_diretor")
	return true


func _vitoria() -> bool:
	expect(_abrir(), "o duelo abre para a vitória")
	var tela = game.andares.tela
	tela.comecar()
	for k in 5:
		tela.responder(_certa(tela))
		tela._process(3.0)
	expect(tela.fase == "vitoria" and bool(tela.e["venceu"]), "cinco acertos vencem")
	tela._process(4.0)
	await process_frame
	expect(game.andares.estado == "fora" and game.andares.tela == null, "a tela some ao vencer")
	expect(bool(game.completed_missions.get("aprovacao_diretor", false)), "vencer conclui aprovacao_diretor pelo caminho do quiz")
	return true
