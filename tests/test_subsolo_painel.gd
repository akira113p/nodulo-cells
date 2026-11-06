extends SceneTree

# O painel das tarefas (tarefa_painel.gd), as estações no mundo (subsolo_estacoes.gd) e a ligação com o DcSubsolo, tudo com uma tarefa FALSA
# (as mini-tarefas reais têm testes próprios): vitória, falha com "tentar de novo" e nova semente, tempo esgotado, Esc, mouse, uma só conclusão,
# jogador travado e sem dano com o painel aberto, porta trancada, última tarefa dispara a sobrecarga (uma vez, só quando o painel fecha).

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Tarefas := preload("res://scripts/subsolo/tarefas/tarefas.gd")
const Painel := preload("res://scripts/subsolo/tarefas/tarefa_painel.gd")
const Estacoes := preload("res://scripts/subsolo/subsolo_estacoes.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const Guia := preload("res://scripts/sistema/guia.gd")

var falhas := 0


class Falsa extends "res://scripts/subsolo/tarefas/tarefa_base.gd":
	func titulo() -> String:
		return "Tarefa falsa"

	func instrucao() -> String:
		return "[1] vence, [2] falha"

	func tempo_limite() -> float:
		return 5.0

	func _tecla(codigo: int) -> void:
		if codigo == KEY_1:
			aprendizado = "Linha de aprendizado."
			vencer()
		elif codigo == KEY_2:
			falhar("Errou")

	func _mouse(pos: Vector2, pressionado: bool, movimento: bool) -> void:
		if pressionado and not movimento and Rect2(100, 100, 100, 100).has_point(pos):
			aprendizado = "Clique."
			vencer()

	func desenhar(c: CanvasItem, _fonte: Font, _tam: int) -> void:
		c.draw_rect(Rect2(100, 100, 100, 100), Color.WHITE)

	func resolver_para_teste() -> void:
		vencer()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	await _painel()
	await _estacoes()
	await _no_jogo()
	if falhas > 0:
		push_error("PAINEL falhou: %d" % falhas)
		quit(1)
		return
	print("PAINEL ok")
	quit(0)


func _painel() -> void:
	var p: CanvasLayer = Painel.new()
	root.add_child(p)
	await process_frame
	var venceu: Array = []
	var cancelou: Array = []
	var fechou: Array = []
	p.concluida.connect(func(id): venceu.append(id))
	p.cancelada.connect(func(id): cancelou.append(id))
	p.fechada.connect(func(): fechou.append(1))
	expect(not p.abrir("t0", "tipo_que_nao_existe", 1), "tipo sem script não abre")
	expect(p.abrir_com("t0", Falsa.new(), 100, "TAREFA 1/6") and p.ativa and p.fase() == "jogando", "abre e começa a jogar")
	expect(not p.abrir_com("t1", Falsa.new(), 1), "não abre duas ao mesmo tempo")
	await process_frame
	await process_frame  # desenha de verdade (o _draw roda sem erro)
	p.entrada_tecla(KEY_2)
	expect(p.fase() == "falha" and venceu.is_empty(), "falha: o cartão de tentar de novo")
	p.confirmar()
	expect(p.fase() == "falha", "o cartão ignora o toque logo depois de falhar")
	p.avancar(0.5)
	await process_frame
	p.entrada_tecla(KEY_E)
	expect(p.fase() == "jogando" and p.semente != 100 and p.tentativas == 1, "tentar de novo: nova semente (%d)" % p.semente)
	p.entrada_tecla(KEY_1)
	expect(p.fase() == "vitoria" and venceu == ["t0"], "vitória avisa na hora, uma vez")
	p.avancar(0.1)
	p.entrada_tecla(KEY_E)
	expect(p.ativa, "o cartão da vitória espera um instante antes de fechar")
	p.avancar(0.5)
	await process_frame
	p.entrada_tecla(KEY_ENTER)
	expect(not p.ativa and fechou.size() == 1 and venceu == ["t0"] and cancelou.is_empty(), "fechar o cartão não conclui de novo nem cancela")
	# Esc no meio do jogo cancela e a estação segue pendente
	p.abrir_com("t3", Falsa.new(), 5)
	p.entrada_tecla(KEY_ESCAPE)
	expect(not p.ativa and cancelou == ["t3"] and venceu == ["t0"], "Esc sai sem concluir")
	# tempo esgotado
	p.abrir_com("t4", Falsa.new(), 5)
	p.avancar(2.0)
	p.avancar(4.0)
	expect(p.fase() == "falha" and String(p.tarefa.mensagem) == "Tempo esgotado", "passado o limite: tempo esgotado")
	p.sair()
	# mouse: o clique vai para as coordenadas da área
	p.abrir_com("t5", Falsa.new(), 5)
	p.entrada_mouse(p.origem_area() + Vector2(10, 10), true, false)
	expect(p.fase() == "jogando", "clique fora do alvo não vence")
	p.entrada_mouse(p.origem_area() + Vector2(150, 150), true, false)
	expect(p.fase() == "vitoria" and venceu == ["t0", "t5"], "clique no alvo vence (mouse em coordenadas da área)")
	p.sair()
	expect(cancelou == ["t3", "t4"], "Esc depois da vitória não cancela (%s)" % str(cancelou))
	p.queue_free()


func _estacoes() -> void:
	var t := Tarefas.new()
	t.configurar(Mapa.area("corredor_racks"), 3)
	var e: Node2D = Estacoes.new()
	root.add_child(e)
	e.configurar(t, Color("38cbd0"))
	await process_frame
	e.atualizar(0.1, Vector2(100.0, 570.0))
	await process_frame
	e.atualizar(0.1, Vector2(1500.0, 570.0))
	await process_frame  # (o desenho com [E] e anel roda aqui)
	expect(Estacoes.proximas(t.estacoes, 700.0).size() >= 2 and Estacoes.proximas(t.estacoes, 99999.0).is_empty(), "só as estações a menos de 900 px entram no desenho")
	var antes: int = e.redesenhos
	e.atualizar(0.1, Vector2(99999.0, 570.0))
	e.atualizar(0.1, Vector2(99999.0, 570.0))
	var parado: int = e.redesenhos
	for i in 20:
		e.atualizar(0.1, Vector2(99999.0, 570.0))
	expect(e.redesenhos == parado, "longe de todas, a camada não redesenha por quadro (%d)" % e.redesenhos)
	e.atualizar(0.1, Vector2(1500.0, 570.0))
	expect(e.redesenhos > parado and antes >= 1, "perto, ela redesenha")
	e.queue_free()


func _no_jogo() -> void:
	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var s: Node = game.sacrificio
	var sub: Node = s.subsolo
	game.completed_missions["aprovacao_diretor"] = true
	s.phase = "descer"
	game.load_room(_idx(game, "datacenter"), 170.0)
	sub.pular_cena()
	var fugas: Array = []
	sub.fuga_iniciada.connect(func(): fugas.append(1))
	sub.entrar("corredor_racks")
	sub.pular_cena()
	await process_frame
	var t = sub.tarefas
	expect(t.total() == 6 and sub.estacoes_pendentes().size() == 6, "entrar no labirinto liga as estações (%d)" % t.total())
	expect(sub.objetivo() == "Conclua as tarefas (0 de 6)", "o objetivo mostra o andamento (%s)" % sub.objetivo())
	expect(not sub.interagir(), "longe das estações o [E] segue para o jogo")
	var primeira: Dictionary = t.estacoes[0]
	game.player.position = Vector2(float(primeira["x"]), float(primeira["y"]))
	expect(not t.perto(game.player.position).is_empty(), "o estagiário está ao alcance da estação")
	expect(sub.interagir(), "perto da estação o [E] é consumido")
	if sub.tarefa_aberta():
		sub.painel.sair()
	# painel aberto: jogador travado, sem dano, sem chuva
	var e0: Dictionary = t.estacoes[1]
	expect(sub.painel.abrir_com(String(e0["id"]), Falsa.new(), 9, "TAREFA 1/6"), "abre uma tarefa falsa")
	sub._process(0.05)
	expect(sub.trava_jogador() and game.is_player_control_frozen(), "painel aberto trava o estagiário")
	expect(not sub.dano(30.0) and is_equal_approx(float(sub.vida), 100.0), "painel aberto: nada machuca")
	expect(not sub.chuva.ativa, "painel aberto: a chuva para")
	expect(Guia.alvo_subsolo(sub._area, game.player.position, sub.requisitos, sub.estacoes_pendentes()) != null, "com a saída trancada a seta aponta uma estação")
	sub.painel.entrada_tecla(KEY_1)
	expect(t.feitas() == 1 and sub.checkpoint == Vector2(float(e0["x"]), float(e0["y"])), "vencer marca a estação e vira checkpoint")
	sub.painel.avancar(0.6)
	sub.painel.entrada_tecla(KEY_E)
	expect(not sub.tarefa_aberta() and not sub.trava_jogador(), "fechado o cartão, o estagiário está solto")
	# a porta do labirinto está trancada
	var saida: Dictionary = sub._area["saida"]
	game.player.position = Vector2(float(saida["x"]) + 5.0, game.ground_y)
	sub._process(0.05)
	expect(sub.area_id == "corredor_racks" and game.player.position.x < float(saida["x"]), "porta trancada: o estagiário volta (%s)" % sub.area_id)
	# as outras: a última, com o painel aberto, só dispara a sobrecarga ao fechar
	for k in range(2, t.total() - 1):
		sub.concluir_tarefa(String(t.estacoes[k]["id"]))
	sub.concluir_tarefa(String(t.estacoes[0]["id"]))
	expect(t.feitas() == t.total() - 1 and fugas.is_empty(), "uma antes do fim: nada de fuga (%d)" % t.feitas())
	var ultima: Dictionary = t.estacoes[t.total() - 1]
	sub.painel.abrir_com(String(ultima["id"]), Falsa.new(), 11, "TAREFA 6/6")
	sub.painel.entrada_tecla(KEY_1)
	expect(bool(sub.requisitos.get("tarefas_completas", false)) and fugas.is_empty(), "a saída abre, mas a sobrecarga espera o painel fechar")
	sub.painel.avancar(0.6)
	sub.painel.entrada_tecla(KEY_E)
	expect(fugas == [1], "fechado o painel, a sobrecarga dispara (%d)" % fugas.size())
	expect(sub.concluir_tarefa(String(ultima["id"])) == "ja" and fugas == [1], "a sobrecarga é uma só")
	expect(sub.objetivo() == String(sub._area["objetivo"]), "feitas as tarefas, o objetivo volta ao texto da área")
	sub.pular_cena()
	game.player.position = Vector2(float(saida["x"]) + 5.0, game.ground_y)
	sub._process(0.05)
	expect(sub.area_id == "poco_a", "com todas feitas a porta abre (%s)" % sub.area_id)
	game.queue_free()
	await process_frame
	Mapa.esvaziar_cache()


func _idx(game: Node, id: String) -> int:
	var salas: Array = game.config["salas"]
	for i in salas.size():
		if String(salas[i]["id"]) == id:
			return i
	return -1


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
