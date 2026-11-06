extends SceneTree
## A comunicação de mão dupla: boas-vindas do dia 1, gatilho da checagem de realidade gerando a mensagem do RH, a resposta que volta para a
## Mesa, a Mesa empurrando mensagem, a persistência em user://jornada.cfg e o celular e o sistema funcionando dentro do jogo.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Pacote := preload("res://scripts/jornada/pacote.gd")
const Jornada := preload("res://scripts/jornada/jornada.gd")
const CelularHud := preload("res://scripts/jornada/celular_hud.gd")
const Kpis := preload("res://scripts/regulatorias/kpis.gd")

var failures := 0
const TMP := "user://teste_jornada.cfg"


func _initialize() -> void:
	call_deferred("_run")


func expect(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		push_error("FALHOU: " + msg)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	Pacote.redefinir()
	var j := _conversa()
	_persistencia(j)
	await _celular()
	await _no_jogo()
	Pacote.redefinir()
	if failures == 0:
		print("JORNADA ok")
		quit(0)
	else:
		push_error("JORNADA failed: %d assertion(s)" % failures)
		quit(1)


func _conversa() -> Jornada:
	var j := Jornada.new()
	j.caminho = TMP
	j.grava = true
	j.kpis = Kpis.new()
	j.kpis.grava = false
	var chegadas: Array = []
	j.mensagem_chegou.connect(func(m): chegadas.append(m))
	var voltaram: Array = []
	j.resposta_registrada.connect(func(r): voltaram.append(r))
	expect(j.iniciar() and not j.iniciar(), "as boas-vindas do dia 1 saem uma vez só")
	expect(j.mensagens.size() == 2 and j.nao_lidas() == 1 and chegadas.size() == 1, "boas-vindas: 2 mensagens, 1 não lida, 1 aviso")
	for p in Pacote.promessas():
		expect(String(j.mensagens[1]["texto"]).contains(String(p["texto"])), "as boas-vindas contam a promessa: " + String(p["texto"]))
	expect(String(j.pendente()["origem"]) == "boas_vindas", "a mensagem das promessas espera resposta")
	j.marcar_lidas()
	expect(j.nao_lidas() == 0, "abrir o celular marca tudo como lido")
	j.responder(int(j.pendente()["id"]), 0)
	# a checagem de realidade "Não acontece" em 1:1 semanal
	var antes := j.mensagens.size()
	var ac := j.gatilho_checagem("c1_lideranca", "nao_acontece")
	expect(ac.size() == 2, "não acontece no 1:1 aciona dois gatilhos (estagiário e gestor)")
	expect(j.mensagens.size() == antes + 1, "só o gatilho do estagiário vira mensagem; o do gestor espera a Mesa")
	var m: Dictionary = j.mensagens[-1]
	expect(String(m["texto"]).begins_with("Vimos que o 1:1 ainda não aconteceu") and String(m["texto"]).contains("avise seu gestor"), "a mensagem é a do pacote")
	expect((m["respostas"] as Array) == ["Sim, avisem", "Prefiro falar eu"] and not bool(m["lida"]) and String(m["promessa"]) == "p_1on1", "dois botões, não lida, ligada à promessa")
	expect(j.nao_lidas() == 1 and chegadas.size() == 2, "chega o aviso de mensagem nova")
	expect(j.gatilho_checagem("c1_lideranca", "nao_acontece").is_empty(), "o mesmo gatilho não dispara duas vezes")
	expect(j.gatilho_checagem("c1_lideranca", "acontece").is_empty() and j.gatilho_checagem("c9_nada", "nao_acontece").is_empty(), "'acontece' e chamado desconhecido não disparam nada")
	expect(j.disparados.size() == 2 and bool(j.disparados[0]["entregue"]) != bool(j.disparados[1]["entregue"]), "a Mesa vê os dois disparados, um entregue e um esperando")
	# a resposta volta
	expect(not j.responder(int(m["id"]), 5) and j.respostas.size() == 1, "botão que não existe não responde")
	expect(j.responder(int(m["id"]), 0), "responde 'Sim, avisem'")
	expect(j.respostas.size() == 2 and String(j.respostas[-1]["resposta"]) == "Sim, avisem" and String(j.respostas[-1]["promessa"]) == "p_1on1" and voltaram.size() == 2, "a resposta fica gravada e volta para a Mesa")
	expect(String(j.mensagens[-1]["origem"]) == "retorno" and String(j.mensagens[-1]["texto"]).contains("gestor") and bool(j.mensagens[-1]["lida"]), "o RH devolve o retorno certo para a resposta escolhida")
	expect(not j.responder(int(m["id"]), 1) and j.pendente().is_empty(), "responder duas vezes não vale")
	# a Mesa empurra o gatilho do gestor para o celular
	var gestor: Dictionary = {}
	for g in Pacote.gatilhos():
		if String(g["para"]) == "gestor" and String(g["promessa"]) == "p_1on1":
			gestor = g
	expect(not j.foi_enviado(gestor) and j.enviar_gatilho(gestor) and j.foi_enviado(gestor) and not j.enviar_gatilho(gestor), "a Mesa envia ao gestor uma vez")
	expect(String(j.mensagens[-1]["origem"]) == "mesa" and String(j.mensagens[-1]["texto"]).contains("enviou ao seu gestor"), "o estagiário recebe a cópia do que foi enviado ao gestor")
	# três respostas rápidas no plano dos 90 dias
	j.gatilho_checagem("c3_expectativa", "ninguem_falou")
	expect((j.pendente()["respostas"] as Array).size() == 3, "'ninguém me falou' no plano dos 90 dias traz 3 botões")
	# os sinais reais para o risco
	j.kpis.registrar_checagem("c1_lideranca", "nao_acontece")
	var si := j.sinais_reais({}, {})
	expect(si["promessas"] == {"p_1on1": "nao_acontece"}, "os sinais reais traduzem o chamado em promessa")
	expect(int(Kpis.motivos_risco(si)["pontos"]) == 2, "uma promessa do gestor que não acontece vale 2 pontos")
	return j


func _persistencia(j: Jornada) -> void:
	j.salvar()
	var j2 := Jornada.new()
	j2.caminho = TMP
	j2.carregar()
	expect(j2.mensagens.size() == j.mensagens.size() and j2.respostas.size() == j.respostas.size() and j2.disparados.size() == j.disparados.size() and j2.enviados == j.enviados, "mensagens, respostas, disparados e enviados voltam do disco")
	expect(j2.nao_lidas() == j.nao_lidas() and j2.pendente().get("id", 0) == j.pendente().get("id", 0), "o selo de não lidas e a pergunta pendente voltam iguais")
	expect(not j2.iniciar(), "com a conversa carregada as boas-vindas não repetem")
	j2.nova_mensagem("depois de carregar", "mesa")
	expect(int(j2.mensagens[-1]["id"]) > int(j.mensagens[-2]["id"]), "os ids de mensagem continuam crescendo")
	var sem := Jornada.new()
	sem.caminho = "user://teste_jornada_sem.cfg"
	sem.iniciar()
	expect(not FileAccess.file_exists("user://teste_jornada_sem.cfg"), "sem `grava` nada vai para o disco")
	DirAccess.remove_absolute(TMP)


func _celular() -> void:
	var j := Jornada.new()
	j.kpis = Kpis.new()
	j.iniciar()
	var c := CelularHud.new()
	c.jornada = j
	root.add_child(c)
	await process_frame
	expect(not c.aberto and not c.visible, "o celular nasce fechado")
	expect(c.abrir() and c.aberto and c.visible and j.nao_lidas() == 0, "abre e marca as mensagens como lidas")
	for i in 3:
		await process_frame
	expect(c.quadros >= 1, "o celular desenha sem erro (%d quadros)" % c.quadros)
	var itens := c.balao_lista(ThemeDB.fallback_font, 16)
	expect(itens.size() == 2 and float(itens[1]["y"]) > float(itens[0]["y"]), "os balões ficam um abaixo do outro")
	var ev := InputEventKey.new()
	ev.keycode = KEY_1
	ev.pressed = true
	c._input(ev)
	expect(j.respostas.size() == 1 and j.mensagens.size() == 3, "a tecla 1 responde e o RH retorna")
	var ev2 := InputEventKey.new()
	ev2.keycode = KEY_M
	ev2.pressed = true
	c._input(ev2)
	expect(not c.aberto, "M fecha o celular")
	c.queue_free()


func _no_jogo() -> void:
	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var sis = game.sistema
	sis.autosave_ativo = false
	expect(sis.jornada != null and sis.celular != null and sis.mesa != null, "o sistema monta a jornada, o celular e a Mesa")
	var livre: bool = not game.intro_active and game.title_screen == null
	expect(sis.jornada.mensagens.is_empty() == (not livre), "as boas-vindas só chegam com o jogo livre (livre=%s)" % str(livre))
	game.title_screen = null
	game.intro_active = false
	await process_frame
	await process_frame
	expect(sis.jornada.mensagens.size() >= 2, "com o jogo livre chegam as boas-vindas do RH")
	var n: int = sis.jornada.mensagens.size()
	sis.kpis.grava = false
	sis.kpis.checagens = {}
	sis.conflito.checagem_feita.emit("c2_feedback", "nao_acontece")
	expect(String(sis.kpis.checagens.get("c2_feedback", "")) == "nao_acontece", "a checagem continua gravada nos KPIs")
	expect(sis.jornada.disparados.size() >= 1 and sis.jornada.mensagens.size() == n, "a checagem aciona o gatilho do gestor (feedback), que espera a Mesa")
	sis.conflito.checagem_feita.emit("c3_expectativa", "ninguem_falou")
	expect(sis.jornada.mensagens.size() == n + 1 and sis.jornada.nao_lidas() >= 1, "o gatilho para o estagiário chega ao celular, com selo")
	expect(String(game.toast_text).contains("[M]"), "um aviso na tela diz que chegou mensagem")
	expect(sis.celular.abrir() and sis.regulatorias.ativa and game.is_player_control_frozen(), "com o celular aberto o estagiário fica parado")
	sis.celular.fechar()
	expect(not sis.regulatorias.ativa and not game.is_player_control_frozen(), "fechar o celular solta o estagiário")
	game.queue_free()
	await process_frame
