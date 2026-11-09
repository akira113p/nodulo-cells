extends SceneTree

# O Subsolo jogado por API: chegada do elevador, antecâmara → corredor dos racks → poço A, colapso por tempo,
# checkpoint, reinício, voz do Mestre Forja e a saída ao trocar de andar; e o percurso inteiro (elevador → áreas 1-6 → final →
# despedida → corte 3D → epílogo) com o tempo mínimo medido, sem interface falsa, e o custo por quadro dos efeitos.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var falhas := 0
var game: Node
var s: Node
var sub: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	s = game.sacrificio
	sub = s.subsolo
	for secao in ["_chegada", "_transicoes", "_colapso", "_checkpoint", "_voz_do_forja", "_mudar_de_sala", "_percurso_completo", "_fps"]:
		var r = await call(secao)
		if r != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	game.queue_free()
	await process_frame
	Mapa.esvaziar_cache()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("SUBSOLO_FLUXO falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_FLUXO ok")
	quit(0)


func _idx(id: String) -> int:
	var salas: Array = game.config["salas"]
	for i in salas.size():
		if String(salas[i]["id"]) == id:
			return i
	return -1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _chegada() -> bool:
	game.completed_missions["aprovacao_diretor"] = true
	s.phase = "descer"
	game.load_room(_idx("datacenter"), 170.0)
	expect(s.phase == "subsolo" and sub.area_id == "antecamara", "chegar ao Subsolo começa na antecâmara (%s / %s)" % [s.phase, sub.area_id])
	expect(s.objective() == String(Mapa.area("antecamara")["objetivo"]), "o objetivo é o da área")
	expect(sub.cena_atual() == "entrada" and game.is_player_control_frozen(), "a cena de entrada segura o jogador")
	sub.pular_cena()
	expect(not game.is_player_control_frozen(), "pulada a cena, o jogador está solto")
	await _frames(5)
	expect(not game.dc_world.visible, "o dc_world continua escondido depois de alguns quadros")
	return true


func _transicoes() -> bool:
	var a: Dictionary = Mapa.area("antecamara")
	game.player.position.x = float(a["saida"]["x"]) + 5.0
	await _frames(3)
	expect(sub.area_id == "corredor_racks", "passar da porta leva ao corredor dos racks (%s)" % sub.area_id)
	var b: Dictionary = Mapa.area("corredor_racks")
	game.player.position.x = float(b["saida"]["x"]) + 5.0
	await _frames(3)
	expect(sub.area_id == "corredor_racks" and game.player.position.x < float(b["saida"]["x"]), "a porta trancada segura o estagiário (%s)" % sub.area_id)
	for est in sub.tarefas.estacoes.duplicate():
		sub.concluir_tarefa(String(est["id"]))
	game.player.position.x = float(b["saida"]["x"]) + 5.0
	await _frames(3)
	expect(sub.area_id == "poco_a", "passar da porta leva ao poço A (%s)" % sub.area_id)
	# cair até o chão do poço leva ao hub, sem softlock
	var c: Dictionary = Mapa.area("poco_a")
	game.player.position = Vector2(640.0, float(c["ground_y"]))
	await _frames(3)
	expect(sub.area_id == "hub", "chegar ao chão do poço leva ao hub (%s)" % sub.area_id)
	return true


func _colapso() -> bool:
	sub.entrar("poco_a")
	var c: Dictionary = Mapa.area("poco_a")
	var cai: Dictionary = c["plataformas"][1]
	var tempo := float(cai["colapsa_em"])
	var existe := func() -> bool:
		for p in game.active_platforms:
			if is_equal_approx(float(p["x"]), float(cai["x"])) and is_equal_approx(float(p["top_y"]), float(cai["top_y"])):
				return true
		return false
	expect(existe.call(), "a plataforma que cai existe no começo")
	sub._t_area = tempo - 0.3
	await _frames(4)
	expect(existe.call(), "ainda existe 0,3 s antes")
	sub._t_area = tempo + 0.1
	await _frames(4)
	expect(not existe.call(), "some no tempo marcado")
	sub.entrar("poco_a")
	expect(existe.call(), "entrar de novo na área recria a plataforma")
	return true


func _checkpoint() -> bool:
	sub.entrar("corredor_racks")
	game.player.position = Vector2(1700.0, float(game.ground_y))
	game.player.velocity = Vector2.ZERO
	await _frames(6)
	expect(is_equal_approx(sub.checkpoint.x, 1650.0), "passar do checkpoint o grava (%s)" % str(sub.checkpoint))
	game.player.position = Vector2(2000.0, 200.0)
	game.player.velocity = Vector2(120.0, -300.0)
	sub.reiniciar_no_checkpoint()
	expect(game.player.position == sub.checkpoint and game.player.velocity == Vector2.ZERO, "reiniciar devolve ao checkpoint parado")
	return true


func _voz_do_forja() -> bool:
	sub.entrar("corredor_racks")
	s.speaker = ""
	game.player.position.x = 900.0
	await _frames(4)
	expect(s.speaker == "Mestre Forja", "o Mestre Forja avisa no corredor dos racks (%s)" % s.speaker)
	return true


func _mudar_de_sala() -> bool:
	sub.entrar("poco_a")
	game.load_room(_idx("laboratorio"), 300.0)
	await _frames(3)
	expect(sub.area_id == "" and game.dc_world.visible and s.world_h == 720.0, "trocar de andar encerra o Subsolo")
	expect(game.ground_y == 570.0 and game.player.ground_y == 570.0, "o chão volta ao normal")
	expect(not sub._cena.visible, "a camada das áreas some")
	return true


## textura de interface falsa (tela de carregamento do GTA, cursor, janelas falsas) em qualquer nó do jogo
func _interface_falsa(n: Node) -> String:
	var ruins := ["loadsc", "cursor_ghost", "fake_", "bsod"]
	for prop in ["texture", "texture_normal"]:
		var t = n.get(prop) if prop in n else null
		if t is Texture2D:
			for r in ruins:
				if String((t as Texture2D).resource_path).contains(r):
					return String((t as Texture2D).resource_path)
	for c in n.get_children():
		var r := _interface_falsa(c)
		if r != "":
			return r
	return ""


func _passo(sec: float) -> void:
	for i in int(sec / 0.05):
		s._process(0.05)
		game.player.update_player(0.05, game.room_width, game.active_platforms, game.is_player_control_frozen())


## Percurso completo por API: cada área se cruza por sua saída real; o tempo mínimo soma o que é inevitável (andar, quedas,
## as cenas curtas, a fuga, a despedida, a cena 3D e o epílogo).
func _percurso_completo() -> bool:
	var run_speed: float = game.player.run_speed
	var minimo := 0.0
	game.completed_missions["aprovacao_diretor"] = true
	game.completed_missions.erase("nucleo_salvo")
	s.phase = "descer"
	s._retomar_area = ""  # percurso do zero (sair no meio do Subsolo guarda a área para a volta)
	game.load_room(_idx("datacenter"), 170.0)
	var visitadas := []
	var fugas := []
	sub.fuga_iniciada.connect(func(): fugas.append(1))
	var dist_andada := 0.0
	var ordem: Array = Mapa.carregar()["ordem"]
	for i in ordem.size() - 1:
		var id := String(ordem[i])
		expect(sub.area_id == id, "o percurso está na área %s (%s)" % [id, sub.area_id])
		visitadas.append(sub.area_id)
		var a: Dictionary = Mapa.area(id)
		if sub.cena_atual() != "":
			minimo += sub._diretor.duracao(sub.cena_atual())
			sub.pular_cena()
		if id == "corredor_racks":
			expect(not bool(sub.requisitos.get("tarefas_completas", false)), "a porta do labirinto começa trancada")
			expect(sub.tarefas.total() >= 6, "o labirinto tem de 6 a 8 estações (%d)" % sub.tarefas.total())
			# cada tarefa vale o tempo mínimo dela (a soma do catálogo); andar entre as estações já entra em `dist_andada`
			minimo += sub.tarefas.soma_dur_min()
			for est in sub.tarefas.estacoes.duplicate():
				sub.concluir_tarefa(String(est["id"]))
			expect(bool(sub.requisitos.get("tarefas_completas", false)), "todas as tarefas abrem a porta")
		var sp: Array = a["spawn"]
		var saida: Dictionary = a["saida"]
		match String(saida["tipo"]):
			"porta":
				dist_andada += absf(float(saida["x"]) - float(sp[0]))
				game.player.position = Vector2(float(saida["x"]) + 5.0, game.player.position.y)
			"queda":
				var altura := absf(float(saida["y"]) - float(sp[1]))
				minimo += sqrt(2.0 * altura / 1500.0)
				game.player.position = Vector2(640.0, float(saida["y"]))
		game.player.velocity = Vector2.ZERO
		await _frames(4)
	minimo += dist_andada / run_speed
	expect(fugas.size() == 1, "a fuga é iniciada uma só vez no percurso (%d)" % fugas.size())
	expect(visitadas == ["antecamara", "corredor_racks", "poco_a", "hub", "fuga", "poco_b"], "passou pelas 6 áreas em ordem (%s)" % str(visitadas))
	expect(sub.area_id == "final" and s.phase == "corredor", "a última área é o corredor até o Núcleo (%s / %s)" % [sub.area_id, s.phase])
	if sub.cena_atual() != "":
		minimo += sub._diretor.duracao(sub.cena_atual())
		sub.pular_cena()
	expect(s.homenagem.modo_atual == "corredor", "o corredor de honra está montado")
	# o corredor de honra é percorrido andando; depois a despedida
	minimo += (2155.0 - 170.0) / run_speed
	game.player.position.x = 1000.0
	await _frames(4)
	game.player.position.x = 2160.0
	# a despedida espera o fim de qualquer distorção em andamento
	for i in 120:
		_passo(0.5)
		if s.phase == "despedida":
			break
	expect(s.phase == "despedida", "a despedida começa na porta (%s px=%s dlg=%s glitch=%s)" % [s.phase, game.player.position.x, game.dialogue_active, s._glitch_on() and s.glitch.blocks_farewell()])
	var pedidos := [0]
	s.request_3d.connect(func(_f, _uv): pedidos[0] += 1)
	_passo(21.0)
	minimo += s.BREAK_T
	expect(s.phase == "corte" and pedidos[0] == 1, "a despedida quebra para o 3D uma vez (%s / %d)" % [s.phase, pedidos[0]])
	minimo += 146.0  # a cena 3D da efetivação (timeline de 146 s)
	game.loki_cutscene.stop_cutscene()
	expect(s.phase == "epilogo" and s.homenagem.modo_atual == "epilogo", "o 3D devolve ao epílogo com o elenco (%s)" % s.phase)
	_passo(21.0)
	_passo(5.0)
	minimo += 36.6
	expect(s.phase == "fim", "o epílogo termina na cartela (%s)" % s.phase)
	s.skip()
	expect(s.phase == "" and bool(game.completed_missions.get("nucleo_salvo", false)) and game.game_won, "o final fecha o jogo e salva o banco")
	expect(_interface_falsa(game) == "", "nenhuma interface falsa durante o percurso (%s)" % _interface_falsa(game))
	print("SUBSOLO_PERCURSO tempo minimo (inevitavel): %.1f min; a primeira jogada com tentativas fica ~1,5x" % (minimo / 60.0))
	expect(minimo >= 5.0 * 60.0 and minimo <= 12.0 * 60.0, "o tempo mínimo fica entre 5 e 12 min (%.1f)" % (minimo / 60.0))
	return true


func _fps() -> bool:
	sub.entrar("fuga")
	sub.vfx.fogo(Vector2(500, 500), 1.5)
	for i in 3:
		sub.vfx.explosao(Vector2(600 + i * 120, 500), 1.3)
	for i in 12:
		sub.vfx.faisca(Vector2(700, 400), 5.0)
	sub.vfx.definir_nucleo(Vector2(900, 450))
	sub.vfx.nucleo(1.3)
	var orfaos_antes := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var t0 := Time.get_ticks_usec()
	for i in 180:
		s._process(1.0 / 60.0)
		sub.vfx._process(1.0 / 60.0)
		game.player.update_player(1.0 / 60.0, game.room_width, game.active_platforms, false)
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / 180.0
	expect(ms <= 18.0, "custo por quadro com os VFX no pior caso: %.2f ms (limite 18)" % ms)
	expect(sub.vfx.contagem() <= sub.vfx.limite_particulas, "partículas dentro do teto (%d)" % sub.vfx.contagem())
	expect(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orfaos_antes, "nenhum nó órfão novo")
	sub.vfx.nucleo(0.0)
	return true


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
