extends SceneTree
## Grava, como um jogador, os trechos da quinta rodada (precisa de janela; o vídeo sai com o áudio do jogo). Não mexe no save nem nas opções.
## Uso (o .avi vira mp4 com o ffmpeg):
##   godot --path . --write-movie /tmp/x.avi --fixed-fps 30 --resolution 1280x720 --script res://tools/sistema/gravar_rodada.gd -- elevador
##   godot --path . --write-movie /tmp/x.avi --fixed-fps 30 --resolution 1280x720 --script res://tools/sistema/gravar_rodada.gd -- subsolo
## elevador: Recepção, painel (planta), sobe ao 4º andar com a viagem inteira.
## slots: o menu "Jogar", a tela dos 3 slots (saves de demonstração, nunca os de quem joga), apagar com confirmação, jogo novo e "Salvar agora" na pausa.
## subsolo: Diretoria, desce ao Subsolo, chegada com o elevador no lugar, e o glitch rolando sozinho (os efeitos pedidos pelo jogo são contados).

const MAIN := preload("res://scenes/main.tscn")
const TODAS := ["cracha_recepcao", "dossies_cultura", "notebook_configurado", "celula_dourada", "seguranca_aprovada", "crise_resolvida"]

var game: Node
var efeitos := {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var modo := args[0] if args.size() > 0 else "elevador"
	if args.has("antiga"):  # segundo argumento: grava com a faxina visual do Subsolo desligada (o "antes" do A/B)
		load("res://scripts/subsolo/subsolo_limpo.gd").ativo = false
	root.size = Vector2i(1280, 720)
	game = MAIN.instantiate()
	root.add_child(game)
	for i in 5:
		await process_frame
	game._cancel_gta_cameo()
	game.sistema.grava_opcoes = false
	game.sistema.autosave_ativo = false
	for m in TODAS:
		game.completed_missions[m] = true
	match modo:
		"elevador":
			await _elevador()
		"subsolo":
			await _subsolo()
		"personagem":
			await _personagem()
		"slots":
			await _slots()
		"realidade":
			await _realidade()
		"duelo":
			await _duelo()
		"labirinto":
			await _labirinto()
		"abertura":
			await _abertura()
		"jornada":
			await _jornada()
		"tarefas":
			await _tarefas()
		"conflito":
			await _conflito()
		"mesa":
			await _mesa()
		"comeco":
			await _comeco()
		"cj":
			await _cj()
	game.queue_free()
	await create_timer(0.3).timeout
	quit(0)


func _tecla(code: int) -> void:
	for apertado in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = apertado
		Input.parse_input_event(e)
		await process_frame


## Abre o painel, escolhe o andar apertando W ou S (a lista vai do 5º andar ao Subsolo) e confirma com E; espera a viagem acabar.
func _viajar(passos: int, tecla: int) -> void:
	var el = game.dc_elevator
	el.try_open()
	await create_timer(1.8).timeout
	for i in passos:
		await _tecla(tecla)
		await create_timer(0.4).timeout
	await create_timer(0.8).timeout
	await _tecla(KEY_E)
	var teto := 0.0
	while el.state != "" and teto < 40.0:
		await process_frame
		teto += 1.0 / 30.0
	print("GRAVAR viagem terminou em andar ", el.floor_of(game.current_room_idx), " (", teto, " s)")


func _elevador() -> void:
	var el = game.dc_elevator
	game.player.position.x = el.elevator_x() - 30.0
	await create_timer(1.0).timeout
	await _viajar(4, KEY_W)  # da Recepção (índice 5) ao 4º andar (índice 1)
	await create_timer(2.0).timeout


func _subsolo() -> void:
	var sac = game.sacrificio
	game.completed_missions["aprovacao_diretor"] = true
	game.load_room(5, 200.0)
	await create_timer(0.5).timeout
	sac._begin("descer")
	sac.glitch.effect_started.connect(func(fx): efeitos[String(fx.id)] = int(efeitos.get(String(fx.id), 0)) + 1)
	await create_timer(1.0).timeout
	await _viajar(6, KEY_S)  # do 5º andar (índice 0) ao Subsolo (índice 6)
	var g = sac.glitch
	game.player.auto_move = 1.0
	for k in 28:
		await create_timer(1.0).timeout
		if k == 7:
			game.player.auto_move = 0.0
		print("GRAVAR t=%2d fase=%s area=%s ato=%s intensidade=%.2f ativos=%d" % [k + 1, sac.phase, sac.subsolo.area_id, String(g.director.act.get("id", "-")), g.intensity, g.active.size()])
	print("GRAVAR efeitos pedidos: ", efeitos)
	print("GRAVAR sons de glitch tocados: ", game.sistema.sfx_glitch.tocados)
	print("GRAVAR eventos da realidade: ", game.sistema.realidade.disparados, " subsolo ligado=", sac.subsolo.realidade == game.sistema.realidade)


## Só a chegada ao Subsolo e o estagiário de perto: grava em `args[1]` uma linha por quadro (quadro, força do glitch do personagem, onde ele
## está na tela), para recortar o vídeo em volta dele com o ffmpeg.
func _personagem() -> void:
	var args := OS.get_cmdline_user_args()
	var sac = game.sacrificio
	game.completed_missions["aprovacao_diretor"] = true
	game.load_room(5, 200.0)
	await create_timer(0.5).timeout
	sac._begin("descer")
	await create_timer(0.5).timeout
	game.load_room(6, 170.0)
	var g = sac.glitch
	var log := FileAccess.open(args[1], FileAccess.WRITE) if args.size() > 1 else null
	game.player.auto_move = 1.0
	for q in 30 * 16:
		await process_frame
		if q == 30 * 3:
			game.player.auto_move = 0.0
		var pos: Vector2 = game.player.get_global_transform_with_canvas().origin
		if log != null:
			log.store_line("%d,%.2f,%d,%d,%.2f" % [q, g.amp("spider_verse"), int(pos.x), int(pos.y), g.intensity])
	print("GRAVAR sons de glitch tocados: ", game.sistema.sfx_glitch.tocados)


func _demo(sala: String, missoes: int, quando: String) -> Dictionary:
	var m: Array = []
	for i in missoes:
		m.append(TODAS[i % TODAS.size()] + ("" if i < TODAS.size() else "_%d" % i))
	return {"versao": 1, "sala": sala, "missoes": m, "itens": [], "dossies": 0, "nivel_cpu": {}, "bonus": {}, "desafios": {}, "visitados": [], "quando": quando}


func _slots() -> void:
	var Salvar = load("res://scripts/sistema/salvar.gd")
	Salvar.prefixo = "user://demo_save_"
	for n in 3:
		Salvar.apagar(Salvar.caminho_do_slot(n + 1))
	Salvar.gravar(_demo("gabinete", 6, "2026-11-02T12:23:38"), Salvar.caminho_do_slot(1))
	Salvar.gravar(_demo("laboratorio", 3, "2026-11-01T18:05:10"), Salvar.caminho_do_slot(3))
	Salvar.usar_slot(1)
	game.completed_missions.clear()
	game._open_title()
	await create_timer(3.0).timeout
	await _tecla(KEY_ENTER)  # "Jogar"
	await create_timer(2.0).timeout
	await _tecla(KEY_D)
	await create_timer(0.8).timeout
	await _tecla(KEY_D)
	await create_timer(1.2).timeout
	await _tecla(KEY_A)
	await _tecla(KEY_A)
	await create_timer(0.8).timeout
	await _tecla(KEY_ENTER)  # abre Continuar / Apagar no slot 1
	await create_timer(1.6).timeout
	await _tecla(KEY_S)
	await create_timer(0.8).timeout
	await _tecla(KEY_ENTER)  # Apagar pede confirmação
	await create_timer(2.0).timeout
	await _tecla(KEY_ESCAPE)  # cancela
	await create_timer(1.0).timeout
	await _tecla(KEY_ESCAPE)  # volta à lista
	await _tecla(KEY_D)  # slot 2, vazio
	await create_timer(1.0).timeout
	await _tecla(KEY_ENTER)  # jogo novo: começa a abertura
	await create_timer(3.0).timeout
	print("GRAVAR slots: estado do menu=", game.title_screen.state if game.title_screen != null else "sem menu", " slot em uso=", Salvar.slot_atual)
	for n in 3:
		Salvar.apagar(Salvar.caminho_do_slot(n + 1))


## A jornada de 90 dias: o painel, o diálogo com o Seu Moeda, o treinamento de ciber (com um erro de propósito), a medalha, a nota de utilidade,
## a pesquisa do dia 1 e o painel aberto com [H].
func _jornada() -> void:
	game.completed_missions.clear()
	game.sistema.espera_contato = 2.5
	game.load_room(0, 640.0)
	await create_timer(2.0).timeout
	var npc := {}
	for n in game.config["salas"][0]["npcs"]:
		if n["nome"] == "Seu Moeda":
			npc = n
	game._start_dialogue(npc)
	for i in 3:
		await create_timer(1.6).timeout
		await _tecla(KEY_E)
	await create_timer(1.5).timeout
	# e-mails: 1 certo, 2 certo, 3 errado de propósito, 4 certo, 5 certo, e a 3 volta no fim
	for tecla in [KEY_1, KEY_2, KEY_2, KEY_2, KEY_1, KEY_1]:
		await _tecla(tecla)
		await create_timer(2.4).timeout
		await _tecla(KEY_ENTER)
		await create_timer(1.2).timeout
	await _tecla(KEY_5)  # nota de utilidade
	await create_timer(1.5).timeout
	await _tecla(KEY_ENTER)  # volta ao jogo
	await create_timer(4.0).timeout
	await _tecla(KEY_4)  # pesquisa do dia 1
	await create_timer(2.5).timeout
	await _tecla(KEY_H)
	await create_timer(4.0).timeout
	print("GRAVAR jornada: treinos=", game.sistema.kpis.treinos.keys(), " pulsos=", game.sistema.kpis.pulsos)


func _tecla_estado(code: int, apertado: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = apertado
	Input.parse_input_event(e)


## Anda com A/D até o x pedido (o jogador de verdade, pelo teclado).
func _andar_ate(x: float, limite := 12.0) -> void:
	var t := 0.0
	while absf(game.player.global_position.x - x) > 24.0 and t < limite:
		var tecla := KEY_D if game.player.global_position.x < x else KEY_A
		_tecla_estado(tecla, true)
		await process_frame
		t += 1.0 / 30.0
	_tecla_estado(KEY_D, false)
	_tecla_estado(KEY_A, false)
	await process_frame


## O começo do jogo como quem joga: menu, abertura inteira, Recepção, crachá com a Guilhermina, o treinamento de ciber com o
## Seu Moeda, a pesquisa do dia 1, o celular e o painel da jornada, e a subida pelo elevador.
func _comeco() -> void:
	var Salvar = load("res://scripts/sistema/salvar.gd")
	Salvar.prefixo = "user://demo_save_comeco_"
	for n in 3:
		Salvar.apagar(Salvar.caminho_do_slot(n + 1))
	game.completed_missions.clear()
	game.sistema.espera_contato = 4.0
	game._open_title()
	await create_timer(2.5).timeout
	await _tecla(KEY_ENTER)  # Jogar: com os slots vazios começa a abertura
	await create_timer(36.5).timeout
	await create_timer(2.0).timeout
	print("GRAVAR comeco: no jogo, sala=", game.current_room_index if "current_room_index" in game else "?", " x=", game.player.global_position.x)
	await _andar_ate(285.0)
	await _tecla(KEY_E)  # Guilhermina
	for i in 6:
		await create_timer(2.2).timeout
		await _tecla(KEY_E)
	await create_timer(1.0).timeout
	_tecla_estado(KEY_SPACE, true)
	await create_timer(0.1).timeout
	_tecla_estado(KEY_SPACE, false)
	await _andar_ate(700.0)
	await _tecla(KEY_E)  # Seu Moeda
	for i in 3:
		await create_timer(1.8).timeout
		await _tecla(KEY_E)
	await create_timer(1.5).timeout
	for tecla in [KEY_1, KEY_2, KEY_1, KEY_2, KEY_1]:
		await _tecla(tecla)
		await create_timer(2.2).timeout
		await _tecla(KEY_ENTER)
		await create_timer(1.0).timeout
	await _tecla(KEY_5)
	await create_timer(1.5).timeout
	await _tecla(KEY_ENTER)
	await create_timer(5.5).timeout
	await _tecla(KEY_4)  # pesquisa do dia 1, se aparecer
	await create_timer(2.0).timeout
	await _tecla(KEY_M)  # celular
	await create_timer(4.0).timeout
	await _tecla(KEY_ESCAPE)
	await create_timer(1.0).timeout
	await _tecla(KEY_H)  # painel da jornada com as três Chaves
	await create_timer(4.0).timeout
	await _tecla(KEY_H)
	var el: float = float(game.config["salas"][0].get("elevador_x", 1000.0))
	await _andar_ate(el, 15.0)
	await _tecla(KEY_E)
	await create_timer(6.0).timeout
	print("GRAVAR comeco: fim, missões=", game.completed_missions.keys())


## A visita de Los Santos na Recepção: o CJ entra pegando fogo, os NPCs reagem e ele pula pela janela.
func _cj() -> void:
	game.completed_missions.clear()
	game.load_room(0, 140.0)
	await create_timer(1.5).timeout
	game.gta_cameo_started = false
	game._start_gta_cameo_once()
	var t := 0.0
	while game.gta_cameo.is_running() and t < 40.0:
		await create_timer(0.5).timeout
		t += 0.5
	await create_timer(3.0).timeout
	print("GRAVAR cj: durou ", t, " s")


## A abertura sem mocap: quarto escuro, porta abre, luz acende e o celular aparece com as mensagens.
func _abertura() -> void:
	var Salvar = load("res://scripts/sistema/salvar.gd")
	Salvar.prefixo = "user://demo_save_abertura_"
	for n in 3:
		Salvar.apagar(Salvar.caminho_do_slot(n + 1))
	game._open_title()
	await create_timer(1.6).timeout
	# "Jogar" (primeiro item): com os 3 slots vazios o jogo novo começa direto no slot 1, sem a tela dos slots
	await _tecla(KEY_ENTER)
	# a cena inteira dura CARD + 3.4 s (~30 s), grava mais um para ver o fade
	await create_timer(32.0).timeout
	print("GRAVAR abertura: fim, estado=", game.title_screen.state if game.title_screen != null else "sem menu")


## O alarme da Diretoria de verdade: a rachadura nasce na mesa e se espalha por objetos, personagens, parede e exterior até sumir.
func _realidade() -> void:
	var sac = game.sacrificio
	game.completed_missions["aprovacao_diretor"] = true
	sac.start_alarm()
	var re = game.sistema.realidade
	for k in 16:
		await create_timer(1.0).timeout
		print("GRAVAR t=%2d fase=%s eventos=%d forca=%s" % [k + 1, sac.phase, re.eventos.size(), re.eventos[0]["forca"] if not re.eventos.is_empty() else "-"])
	print("GRAVAR realidade disparou: ", re.disparados)


## O duelo do Colecionador na Diretoria: erra de propósito e o estagiário toma a primeira célula parado (carga, disparo e impacto) e desvia da segunda pulando.
func _duelo() -> void:
	game.andares.encerrar()
	game.completed_missions.erase("aprovacao_diretor")
	var sala := 0
	for i in game.config["salas"].size():
		if String(game.config["salas"][i].get("id", "")) == "gabinete":
			sala = i
	game.load_room(sala, 400.0)
	var npc := {}
	for n in game.active_npcs:
		if String(n.get("id", "")) == "diretor":
			npc = n
	game.player.position = Vector2(float(npc.get("x", 980.0)) - 70.0, game.ground_y)
	for i in 10:
		await _tecla(KEY_E)
		await create_timer(0.3).timeout
		if game.andares.estado == "duelo" and game.andares.tela != null:
			break
	var tela = game.andares.tela
	if tela == null:
		print("GRAVAR duelo não abriu")
		return
	tela.comecar()
	await create_timer(0.5).timeout
	tela.responder((int(tela.e["perguntas"][int(tela.e["i"])]["correta"]) + 1) % 3)
	game.player.position = Vector2(tela.ARENA_X, game.ground_y)
	await create_timer(5.0).timeout
	print("GRAVAR duelo vidas=", tela.e["vidas"], " fase=", tela.fase)


## O labirinto dos racks: entra no corredor gerado (semente fixa), confere que a parede do meio da fileira de baixo segura o estagiário correndo para ela e
## depois visita uma sala de cada fileira, para o vídeo mostrar as salas, as portas e os poços.
func _labirinto() -> void:
	var sac = game.sacrificio
	game.completed_missions["aprovacao_diretor"] = true
	game.load_room(5, 200.0)
	await create_timer(0.5).timeout
	sac._begin("descer")
	await create_timer(0.5).timeout
	game.load_room(6, 170.0)
	await create_timer(0.8).timeout
	var Mapa = load("res://scripts/subsolo/subsolo_mapa.gd")
	Mapa.semente = 11
	Mapa.esvaziar_cache()
	sac.subsolo.entrar("corredor_racks")
	await create_timer(1.0).timeout
	print("GRAVAR labirinto ligações: ", Mapa.area("corredor_racks")["grade"]["ligacoes"])
	for i in 25:  # passa as falas da chegada, que prendem o estagiário
		if not game.is_player_control_frozen() and not game.dialogue_active:
			break
		await _tecla(KEY_E)
		await create_timer(0.25).timeout
	game.player.position = Vector2(2200.0, 2070.0)
	game.player.velocity = Vector2.ZERO
	var d := InputEventKey.new()
	d.keycode = KEY_D
	d.physical_keycode = KEY_D
	d.pressed = true
	Input.parse_input_event(d)  # D apertado por 3 s: o estagiário corre para a direita
	await create_timer(3.0).timeout
	var d_solta := d.duplicate() as InputEventKey
	d_solta.pressed = false
	Input.parse_input_event(d_solta)
	print("GRAVAR parede do meio: o estagiário correu para a direita e parou em x=", int(game.player.position.x), " (a parede está em 2380 a 2420)")
	for pos in [Vector2(600.0, 2070.0), Vector2(1800.0, 1350.0), Vector2(3000.0, 630.0), Vector2(4200.0, 1350.0), Vector2(5400.0, 2070.0)]:
		game.player.position = pos
		game.player.velocity = Vector2.ZERO
		await create_timer(1.6).timeout


## tarefas: o labirinto com as estações (semente 11): a porta trancada, a lista de tarefas no HUD, uma estação aberta com [E] (a real, se o script
## do tipo existe; resolvida pela API de teste para o vídeo mostrar o cartão de aprendizado), as outras feitas pela API e a sobrecarga na última.
func _tarefas() -> void:
	var sac = game.sacrificio
	game.completed_missions["aprovacao_diretor"] = true
	game.load_room(5, 200.0)
	await create_timer(0.5).timeout
	sac._begin("descer")
	await create_timer(0.5).timeout
	game.load_room(6, 170.0)
	await create_timer(0.8).timeout
	var Mapa = load("res://scripts/subsolo/subsolo_mapa.gd")
	Mapa.semente = 11
	Mapa.esvaziar_cache()
	var sub = sac.subsolo
	sub.entrar("corredor_racks")
	await create_timer(1.0).timeout
	for i in 25:  # passa as falas da chegada, que prendem o estagiário
		if not game.is_player_control_frozen() and not game.dialogue_active:
			break
		await _tecla(KEY_E)
		await create_timer(0.25).timeout
	var est: Array = sub.tarefas.estacoes
	print("GRAVAR tarefas: ", est.size(), " estações: ", est.map(func(e): return "%s %s %s" % [e["tipo"], e["sala"], e["x"]]))
	var porta: Dictionary = sub._area["saida"]
	game.player.position = Vector2(float(porta["x"]) - 60.0, float(porta["y_min"]) + 520.0)
	game.player.velocity = Vector2.ZERO
	await create_timer(0.3).timeout
	game.player.position.x = float(porta["x"]) + 5.0
	await create_timer(1.8).timeout
	game.player.position = Vector2(float(est[0]["x"]) - 220.0, float(est[0]["y"]))
	game.player.velocity = Vector2.ZERO
	await create_timer(1.5).timeout
	game.player.position = Vector2(float(est[0]["x"]), float(est[0]["y"]))
	await create_timer(1.2).timeout
	await _tecla(KEY_E)
	await create_timer(2.0).timeout
	print("GRAVAR tarefa aberta: ", sub.tarefa_aberta())
	if sub.tarefa_aberta():
		sub.painel.tarefa.resolver_para_teste()
		await create_timer(3.0).timeout
		await _tecla(KEY_E)
		await create_timer(0.8).timeout
	for k in range(1, est.size()):
		game.player.position = Vector2(float(est[k]["x"]), float(est[k]["y"]))
		game.player.velocity = Vector2.ZERO
		await create_timer(1.2).timeout
		sub.concluir_tarefa(String(est[k]["id"]))
		await create_timer(0.9).timeout
	await create_timer(4.0).timeout
	print("GRAVAR tarefas feitas: ", sub.tarefas.feitas(), "/", sub.tarefas.total(), " saída aberta: ", bool(sub.requisitos.get("tarefas_completas", false)))


## conflito: o chamado 1 da Central de Chamados inteiro, do NPC do Open Space à checagem de realidade e ao radar (tecla H). Um "robô" desvia
## das mensagens apertando as teclas de verdade (A, D, W, S).
func _conflito() -> void:
	var sis = game.sistema
	sis.kpis.grava = false
	sis.kpis.conflitos = {}
	sis.kpis.checagens = {}
	game.completed_missions.erase("chamados_resolvidos")
	var npc := {}
	for sala in game.config["salas"]:
		for n in sala.get("npcs", []):
			if String(n.get("id", "")) == "central_chamados":
				npc = n
	game.load_room(1, float(npc["x"]) - 170.0)
	await create_timer(1.5).timeout
	game._start_dialogue(npc)
	for i in (npc["dialogos"] as Array).size():
		await create_timer(2.4).timeout
		game._advance_dialogue()
	await create_timer(1.0).timeout
	var t = sis.conflito
	print("GRAVAR Central aberta: ", t.ativa, " fase: ", t.fase)
	await create_timer(2.5).timeout
	t.iniciar(0)
	await create_timer(1.8).timeout
	var errou := false
	var guarda := 0
	while t.fase != "fim" and guarda < 60:
		guarda += 1
		match String(t.fase):
			"pausa":
				t.responder_pausa(0)
				await create_timer(1.0).timeout
			"menu":
				var passo := int(t.e["passo"])
				if int(t.e["pistas"]) == 0:
					t.escolher_verbo("ouvir")
				elif passo == 0 and not errou:
					t.escolher_verbo("investigar")
					await create_timer(1.6).timeout
					errou = true
					t.escolher_opcao(_pos_opcao(t, "investigar", "reativa"))
				elif passo == 0:
					t.escolher_verbo("investigar")
					await create_timer(1.6).timeout
					t.escolher_opcao(_pos_opcao(t, "investigar", "certa"))
				elif passo == 1:
					t.escolher_verbo("propor")
					await create_timer(1.6).timeout
					t.escolher_opcao(_pos_opcao(t, "propor", "certa"))
				else:
					t.escolher_verbo("combinar")
					await create_timer(1.6).timeout
					t.escolher_opcao(_pos_opcao(t, "combinar", "certa"))
				await create_timer(0.2).timeout
			"retorno":
				await create_timer(2.6).timeout
				t.continuar()
			"ataque":
				await _desviar(t)
			_:
				await create_timer(0.2).timeout
	print("GRAVAR chamado: fase=", t.fase, " tensão=", t.e["tensao"], " estresse=", t.e["estresse"], " passos=", t.e["passo"])
	await create_timer(3.5).timeout
	t.continuar()
	await create_timer(2.5).timeout
	t.responder_checagem(0)
	await create_timer(2.5).timeout
	t.fechar()
	await create_timer(1.0).timeout
	sis.kpi_hud.alternar()
	await create_timer(4.0).timeout
	print("GRAVAR KPIs: conflitos=", sis.kpis.conflitos.keys(), " checagens=", sis.kpis.checagens, " medalha=", sis.kpis.medalha_resolucao())


func _pos_opcao(t: Node, verbo: String, tipo: String) -> int:
	var ord: Array = t.Logica.ordem(t.e, verbo)
	for p in ord.size():
		if String(t.ch["turnos"][verbo]["opcoes"][int(ord[p])]["tipo"]) == tipo:
			return p
	return 0


func _desviar(t: Node) -> void:
	var teclas := {KEY_A: false, KEY_D: false, KEY_W: false, KEY_S: false}
	while t.fase == "ataque" and not t.ataque.is_empty():
		var a: Dictionary = t.ataque
		var jog: Vector2 = a["jog"]
		var caixa: Vector2 = a["caixa"]
		var d: Vector2 = (caixa * 0.5 + Vector2(0.0, caixa.y * 0.2) - jog) * 0.012
		var b: PackedFloat32Array = a["bal"]
		var i := 0
		while i + 3 < b.size():
			var v := jog - Vector2(b[i], b[i + 1])
			var dist := v.length() - b[i + 2]
			if dist < 75.0:
				d += v.normalized() * (75.0 - dist) / 75.0 * 2.0
			i += 4
		var quer := {KEY_A: d.x < -0.2, KEY_D: d.x > 0.2, KEY_W: d.y < -0.2, KEY_S: d.y > 0.2}
		for k in quer:
			if quer[k] != teclas[k]:
				teclas[k] = quer[k]
				var e := InputEventKey.new()
				e.keycode = k
				e.physical_keycode = k
				e.pressed = quer[k]
				Input.parse_input_event(e)
		await create_timer(0.04).timeout
	for k in teclas:
		if teclas[k]:
			var e := InputEventKey.new()
			e.keycode = k
			e.physical_keycode = k
			e.pressed = false
			Input.parse_input_event(e)


## mesa: a Promessa Jogável em ~70 s. Dia 1 no celular (promessas da vaga), a Central de Chamados com a checagem "Não acontece", a mensagem
## do RH e a resposta, a Mesa do RH (placar, coorte com selo DEMONSTRAÇÃO, motivo, gatilho enviado), Brasil para Portugal (LGPD para RGPD),
## "Publicar atualização" e o aviso no celular. O chamado em si é abreviado (ele inteiro está em `-- conflito`): o resultado entra pelo mesmo sinal.
func _mesa() -> void:
	var sis = game.sistema
	var Pacote = load("res://scripts/jornada/pacote.gd")
	Pacote.redefinir()
	sis.kpis.grava = false
	sis.kpis.conflitos = {}
	sis.kpis.checagens = {}
	sis.kpis.pulsos = {}
	sis.kpis.treinos = {}
	sis.jornada.grava = false
	sis.jornada.mensagens = []
	sis.jornada.respostas = []
	sis.jornada.disparados = []
	sis.jornada.enviados = []
	sis.jornada.revisar = {}
	game.completed_missions.clear()  # começa no dia 1: só os dois treinamentos abaixo contam
	for id in ["reg_lgpd", "reg_cyber"]:
		sis.kpis.registrar_treino({"id": id, "acertos": 4, "total": 4, "medalha": "ouro", "nts": 5, "dia": 1})
	sis.pacote_trocou()
	game.load_room(0, 640.0)
	await create_timer(2.0).timeout
	# 1) dia 1: o RH conta as promessas da vaga no celular
	var dia_real: Callable = sis.jornada.dia_fn
	sis.jornada.dia_fn = func() -> int: return 1
	sis.jornada.mensagens = []  # o sistema pode ter mandado as boas-vindas sozinho durante a espera; aqui elas saem no dia 1
	sis.jornada.iniciar()
	sis.jornada.dia_fn = dia_real
	await create_timer(3.0).timeout
	await _tecla(KEY_M)
	await create_timer(4.5).timeout
	await _tecla(KEY_1)
	await create_timer(2.5).timeout
	await _tecla(KEY_M)
	await create_timer(0.8).timeout
	# 2) Central de Chamados: o chamado do 1:1 e a checagem de realidade "Não acontece"
	var t = sis.conflito
	sis.abrir_chamados()
	await create_timer(2.0).timeout
	t.iniciar(0)
	await create_timer(2.5).timeout
	t.res_final = t.Logica.resultado(t.e, t.ch)
	t.resolvido.emit(t.res_final)
	t.fase = "checagem"
	t.sel = 1
	await create_timer(3.0).timeout
	t.responder_checagem(1)
	await create_timer(0.8).timeout
	t.fechar()
	await create_timer(2.5).timeout
	# 3) a mensagem do RH chega; ele responde e a resposta volta para a Mesa
	await _tecla(KEY_M)
	await create_timer(4.0).timeout
	await _tecla(KEY_1)
	await create_timer(3.0).timeout
	await _tecla(KEY_M)
	await create_timer(0.8).timeout
	# 4) Mesa do RH
	await _tecla(KEY_G)
	await create_timer(3.5).timeout
	await _tecla(KEY_TAB)
	await create_timer(3.0).timeout
	await _tecla(KEY_2)
	await create_timer(3.5).timeout
	await _tecla(KEY_ENTER)
	await create_timer(2.5).timeout
	await _tecla(KEY_ENTER)
	await create_timer(3.5).timeout
	await _tecla(KEY_ESCAPE)
	await create_timer(0.5).timeout
	await _tecla(KEY_3)
	await create_timer(2.5).timeout
	await _tecla(KEY_DOWN)
	await create_timer(0.8).timeout
	await _tecla(KEY_ENTER)
	await create_timer(3.0).timeout
	await _tecla(KEY_4)
	await create_timer(2.0).timeout
	await _tecla(KEY_DOWN)
	await _tecla(KEY_ENTER)
	await create_timer(3.5).timeout
	await _tecla(KEY_DOWN)
	await _tecla(KEY_ENTER)
	await create_timer(3.5).timeout
	await _tecla(KEY_G)
	await create_timer(2.0).timeout
	# 5) o aviso da atualização no celular e o treinamento devolvido no painel da jornada
	await _tecla(KEY_M)
	await create_timer(4.5).timeout
	await _tecla(KEY_M)
	await create_timer(0.8).timeout
	await _tecla(KEY_H)
	await create_timer(3.5).timeout
	print("GRAVAR mesa: mensagens=", sis.jornada.mensagens.size(), " respostas=", sis.jornada.respostas.size(), " pacote=", Pacote.ativo_id, " v", Pacote.versao_publicada(), " revisar=", sis.jornada.revisar.keys())
	Pacote.redefinir()
