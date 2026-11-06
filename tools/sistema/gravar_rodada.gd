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


## A abertura sem mocap: quarto escuro, porta abre, luz acende e o celular aparece com as mensagens.
func _abertura() -> void:
	var Salvar = load("res://scripts/sistema/salvar.gd")
	Salvar.prefixo = "user://demo_save_abertura_"
	for n in 3:
		Salvar.apagar(Salvar.caminho_do_slot(n + 1))
	game._open_title()
	await create_timer(1.6).timeout
	# "Iniciar" (primeiro item do menu quando não há save)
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
