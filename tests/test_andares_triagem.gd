extends SceneTree

# A triagem de phishing do andar 3 ligada à luta do Meta Knight (scripts/andares/andares.gd, andares_triagem.gd e o gancho do
# ssf2_andar): falar com o chefe abre a triagem antes da provocação, as teclas do escritório não vazam, o resultado baixa o nível do
# computador, Esc pula sem bônus, depois de uma derrota o desafio não repete e trocar de sala fecha tudo limpo.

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
	var tem: bool = game.get("andares") != null
	expect(tem, "o jogo tem o nó dos desafios dos andares")
	if tem:
		for secao in ["_perfeito", "_pular", "_nao_repete", "_teclas_nao_vazam", "_troca_de_sala"]:
			var r = await call(secao)
			if r != true:
				expect(false, "seção %s não terminou (erro de script?)" % secao)
	game.queue_free()
	await process_frame
	if falhas > 0:
		push_error("ANDARES_TRIAGEM falhou: %d" % falhas)
		quit(1)
		return
	print("ANDARES_TRIAGEM ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)


# --- ajuda ----------------------------------------------------------------------------------------------

func _sala(id: String) -> int:
	for i in game.config["salas"].size():
		if String(game.config["salas"][i].get("id", "")) == id:
			return i
	return -1


## Vai ao andar 3 sem desafio feito nem missão concluída e devolve o Meta Knight.
func _andar3() -> Dictionary:
	game.dialogue_active = false
	game.completed_missions.erase("seguranca_aprovada")
	game.andares.feitos.erase("seguranca")
	game.ssf2_andar.bonus_por_andar.erase("seguranca")
	game.ssf2_andar.nivel_atual["seguranca"] = 5
	game.load_room(_sala("seguranca"), 400.0)
	for npc in game.active_npcs:
		if String(npc.get("id", "")) == "ssf2_meta_knight":
			return npc
	return {}


func _tecla(k: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = true
	root.push_input(ev)
	var solta := ev.duplicate() as InputEventKey
	solta.pressed = false
	root.push_input(solta)


## Fala com o chefe e passa as falas até a triagem abrir.
func _ate_a_triagem(npc: Dictionary) -> bool:
	game.player.position.x = float(npc.get("x", 0.0)) - 60.0
	_tecla(KEY_E)
	for i in 10:
		if not game.dialogue_active:
			break
		_tecla(KEY_E)
	return game.andares.estado == "triagem" and game.andares.tela != null


func _responder_tudo(acertando: bool) -> void:
	var tela = game.andares.tela
	for k in tela.emails.size():
		var e: Dictionary = tela.emails[tela.i]
		var golpe := bool(e["phishing"])
		var decisao := "phishing" if golpe == acertando else "legitimo"
		tela.decidir(decisao)
		tela.proximo()


# --- seções ---------------------------------------------------------------------------------------------

func _perfeito() -> bool:
	var npc := _andar3()
	expect(not npc.is_empty(), "o Meta Knight está no andar 3")
	expect(game.andares.pede_desafio("seguranca"), "o andar 3 pede a triagem")
	expect(_ate_a_triagem(npc), "falar com o Meta Knight abre a triagem")
	expect(game.ssf2_andar.estado == "fora", "a luta ainda não começou")
	expect(game.is_player_control_frozen(), "o estagiário fica parado na triagem")
	var tela = game.andares.tela
	expect(tela.emails.size() == 6 and tela.fase == "ler", "a triagem começa lendo o primeiro e-mail")
	var antes := float(tela.integridade)
	_responder_tudo(true)
	expect(tela.fase == "fim" and tela.acertos() == 6, "seis acertos terminam a triagem")
	expect(is_equal_approx(float(tela.integridade), antes), "acertar não machuca a integridade")
	tela.concluir(false)
	await process_frame
	expect(game.andares.estado == "fora" and game.andares.tela == null, "a tela some ao concluir")
	expect(game.andares.feitos.has("seguranca"), "o desafio fica registrado")
	expect(int(game.ssf2_andar.bonus_por_andar.get("seguranca", -1)) == 2, "seis acertos dão bônus 2")
	expect(game.ssf2_andar.estado == "transicao", "depois da triagem vem o corte para a demonstração (o andar 3 não tem provocação)")
	expect(game.ssf2_andar.nivel_efetivo() == 3, "o computador começa 2 níveis mais fraco (5 − 2 = 3)")
	game.ssf2_andar._encerrar(true)
	return true


func _pular() -> bool:
	var npc := _andar3()
	expect(_ate_a_triagem(npc), "a triagem abre de novo")
	_tecla(KEY_ESCAPE)
	await process_frame
	expect(game.andares.estado == "fora", "Esc pula a triagem")
	expect(not game.andares.feitos.has("seguranca"), "pular não conta como feito")
	expect(int(game.ssf2_andar.bonus_por_andar.get("seguranca", 0)) == 0, "pular não dá bônus")
	expect(game.ssf2_andar.estado == "transicao" and game.ssf2_andar.nivel_efetivo() == 5, "pular segue para a luta no nível normal")
	game.ssf2_andar._encerrar(true)
	# errar tudo: a integridade cai e o bônus é zero
	npc = _andar3()
	expect(_ate_a_triagem(npc), "a triagem abre para o teste de erros")
	var tela = game.andares.tela
	_responder_tudo(false)
	for i in 60:
		tela._atualizar(0.1)
	expect(float(tela.integridade) < 100.0, "errar derruba a integridade (%.0f)" % float(tela.integridade))
	expect(tela.acertos() == 0, "nenhum acerto")
	tela.concluir(false)
	await process_frame
	expect(int(game.ssf2_andar.bonus_por_andar.get("seguranca", -1)) == 0 and game.ssf2_andar.nivel_efetivo() == 5, "errar tudo não dá bônus")
	game.ssf2_andar._encerrar(true)
	return true


func _nao_repete() -> bool:
	var npc := _andar3()
	game.andares.feitos["seguranca"] = {"bonus": 1, "acertos": 4, "total": 6, "andar": "seguranca"}
	game.ssf2_andar.bonus_por_andar["seguranca"] = 1
	game.player.position.x = float(npc.get("x", 0.0)) - 60.0
	_tecla(KEY_E)
	for i in 10:
		if not game.dialogue_active:
			break
		_tecla(KEY_E)
	expect(game.andares.estado == "fora", "com o desafio feito, não abre de novo")
	expect(game.ssf2_andar.estado == "transicao", "vai direto ao corte da demonstração")
	expect(game.ssf2_andar.nivel_efetivo() == 4, "o bônus 1 continua valendo (5 − 1 = 4)")
	game.ssf2_andar._encerrar(true)
	return true


func _teclas_nao_vazam() -> bool:
	var npc := _andar3()
	expect(_ate_a_triagem(npc), "a triagem abre")
	var batalha_antes: bool = game.battle_mgr.is_active
	for k in [KEY_E, KEY_B, KEY_L, KEY_F5, KEY_J]:
		_tecla(k)
	await process_frame
	expect(not game.dialogue_active, "E não abre diálogo durante a triagem")
	expect(game.battle_mgr.is_active == batalha_antes, "B não inicia a batalha")
	expect(not game.sacrificio.active(), "L não inicia o final")
	expect(game.andares.estado == "triagem", "a triagem continua aberta")
	game.andares.encerrar()
	return true


func _troca_de_sala() -> bool:
	var npc := _andar3()
	expect(_ate_a_triagem(npc), "a triagem abre")
	game.load_room(_sala("saguao"), 200.0)
	await process_frame
	expect(game.andares.estado == "fora" and game.andares.tela == null, "trocar de sala fecha a triagem")
	expect(not game.is_player_control_frozen(), "o controle volta")
	return true
