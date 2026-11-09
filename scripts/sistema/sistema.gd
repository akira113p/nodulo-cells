extends Node
## O sistema do jogo: save automático (ao concluir missão, ao chegar num andar e ao coletar item), "Continuar" no menu, a pausa
## (P ou Esc quando nada está aberto), as opções salvas, o controle (gamepad), o tutorial do primeiro dia, a abertura que o jogo lembra
## de pular, o mosaico que abre o jogo, o azul do notebook e o certificado de efetivação em PNG. Nunca salva o meio do final do
## Subsolo. Ganchos em docs/sistema/.

const Salvar := preload("res://scripts/sistema/salvar.gd")
const Opcoes := preload("res://scripts/sistema/opcoes.gd")
const PausaTela := preload("res://scripts/sistema/pausa.gd")
const PainelOpcoes := preload("res://scripts/sistema/painel_opcoes.gd")
const ControlesScript := preload("res://scripts/sistema/controles.gd")
const TutorialScript := preload("res://scripts/sistema/tutorial.gd")
const TransicaoScript := preload("res://scripts/sistema/transicao_genero.gd")
const Certificado := preload("res://scripts/sistema/certificado.gd")
const ElevadorVfx := preload("res://scripts/sistema/elevador_vfx.gd")
const SfxGlitch := preload("res://scripts/sistema/sfx_glitch.gd")
const PainelSlots := preload("res://scripts/sistema/painel_slots.gd")
const Quadrinho := preload("res://scripts/sistema/quadrinho.gd")
const Kpis := preload("res://scripts/regulatorias/kpis.gd")
const Regulatoria := preload("res://scripts/regulatorias/regulatoria.gd")
const KpiHud := preload("res://scripts/regulatorias/kpi_hud.gd")
const Conflito := preload("res://scripts/conflito/conflito_tela.gd")
const Jornada := preload("res://scripts/jornada/jornada.gd")
const Chaves := preload("res://scripts/regulatorias/chaves.gd")
const CelularHud := preload("res://scripts/jornada/celular_hud.gd")
const MesaRh := preload("res://scripts/jornada/mesa_rh.gd")
const Realidade := preload("res://scripts/glitch/realidade.gd")
const Guia := preload("res://scripts/sistema/guia.gd")
const ElevadorSubsolo := preload("res://scripts/sistema/elevador_subsolo.gd")
const Glifos := preload("res://scripts/sistema/glifos.gd")
const Assets := preload("res://scripts/world/dc_assets.gd")

const TUTORIAL_ESPERA := 1.5  # segundos de recepção livre antes de o tutorial aparecer

var game: Node
var caminho_opcoes := Opcoes.CAMINHO
## Só salva quando o jogo é jogado de verdade (os testes e as gravações, que usam --script, não mexem no save de quem joga).
var autosave_ativo := not OS.get_cmdline_args().has("--script") and not OS.get_cmdline_args().has("-s")
## Idem para as opções que o jogo lembra sozinho (abertura vista, tutorial feito), o tutorial e o certificado.
var grava_opcoes := autosave_ativo
var tutorial_ativo := autosave_ativo
var certificado_ativo := autosave_ativo and DisplayServer.get_name() != "headless"
var opcoes := Opcoes.PADRAO.duplicate()
var pausa: Node = null
var painel: Node = null
var slots: Node = null
var controles: Node = null
var tutorial: Node = null
var elevador_vfx: Node = null
var sfx_glitch: Node = null
var quadrinho: Node = null
var realidade: Node = null
var guia: CanvasLayer = null
var kpis: RefCounted = null  # indicadores da jornada de 90 dias (conclusão, NTS, rampagem, risco, ofensiva)
var regulatorias: CanvasLayer = null  # o treinamento jogável e a pesquisa de pulso
var kpi_hud: CanvasLayer = null
var conflito: CanvasLayer = null  # a Central de Chamados (Sala de Problemas)
var jornada: RefCounted = null  # a conversa RH-estagiário, os gatilhos das promessas e o pacote da empresa (Promessa Jogável)
var celular: CanvasLayer = null  # o celular do estagiário [M]
var mesa: CanvasLayer = null  # a Mesa do RH [G]
var dados_treinos: Dictionary = {}
var espera_contato := 25.0  # segundos de jogo livre antes de a pesquisa de um ponto de contato aparecer
var _livre_contato := 0.0
var elevador_subsolo: Array = []
var _glitch_ligado_antes := false
var transicao: CanvasLayer = null

var _assinatura := ""
var _titulo_ligado: Node = null
var _pulou_abertura := false
var _livre_t := 0.0
var _notebook_antes := false
var _ganhou_antes := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(g: Node) -> void:
	game = g
	if autosave_ativo:
		Salvar.migrar_antigo()  # o save de antes dos slots vira o slot 1 (só no jogo de verdade: testes e gravações não mexem nos saves)
	for nome in Assets.manifest().get("fonts", {}):
		Glifos.remendar(Assets.font(String(nome)))  # o • e os travessões deixam de sair como quadrado
	controles = ControlesScript.new()
	add_child(controles)
	elevador_vfx = ElevadorVfx.new()
	elevador_vfx.game = g
	add_child(elevador_vfx)
	sfx_glitch = SfxGlitch.new()
	sfx_glitch.game = g
	add_child(sfx_glitch)
	quadrinho = Quadrinho.new()
	quadrinho.game = g
	add_child(quadrinho)
	realidade = Realidade.new()
	realidade.game = g
	add_child(realidade)
	guia = Guia.new()  # a seta que mostra para onde ir
	guia.game = g
	add_child(guia)
	kpis = Kpis.new()
	kpis.grava = autosave_ativo
	if autosave_ativo:
		kpis.carregar()
	kpis.registrar_sessao()
	dados_treinos = Regulatoria.carregar().get("treinamentos", {})
	regulatorias = Regulatoria.new()
	regulatorias.concluida.connect(_treino_concluido)
	regulatorias.pulso_respondido.connect(_pulso_respondido)
	add_child(regulatorias)
	kpi_hud = KpiHud.new()
	kpi_hud.sistema = self
	add_child(kpi_hud)
	conflito = Conflito.new()  # depois do treinamento e do painel: lê as teclas primeiro
	conflito.sistema = self
	conflito.kpis = kpis
	conflito.resolvido.connect(_chamado_resolvido)
	conflito.checagem_feita.connect(_chamado_checagem)
	add_child(conflito)
	jornada = Jornada.new()
	jornada.kpis = kpis
	jornada.grava = autosave_ativo
	jornada.dia_fn = func() -> int: return kpis.dia_virtual(game.config, game.completed_missions)
	if autosave_ativo:
		jornada.carregar()
		pacote_trocou()  # o pacote guardado (Brasil ou Portugal) vale já no primeiro treinamento
	jornada.mensagem_chegou.connect(_mensagem_chegou)
	celular = CelularHud.new()  # os dois modais por último: leem as teclas antes de todos
	celular.sistema = self
	celular.jornada = jornada
	add_child(celular)
	mesa = MesaRh.new()
	mesa.sistema = self
	mesa.jornada = jornada
	add_child(mesa)
	recarregar_opcoes()


## Lê as opções do arquivo e as põe para valer (os testes trocam o caminho e chamam isto).
func recarregar_opcoes() -> void:
	opcoes = Opcoes.ler(caminho_opcoes)
	Opcoes.aplicar(opcoes, game)


## Chamado por Opcoes.aplicar: guarda as opções em uso e liga ou desliga o controle.
func opcoes_mudaram(d: Dictionary) -> void:
	opcoes = d.duplicate()
	if controles != null:
		controles.ligado = bool(d.get("controle", true))


func estado() -> Dictionary:
	var ssf2 = game.get("ssf2_andar")
	var win = game.get("win11_andar")
	var and_ = game.get("andares")
	var sac = game.get("sacrificio")
	return {
		"dialogo": game.dialogue_active, "quiz": game.quiz_active,
		"desafio": String(and_.estado) if and_ != null else "fora",
		"luta": ssf2 != null and String(ssf2.estado) != "fora",
		"notebook": win != null and String(win.estado) != "fora",
		"elevador": game.dc_elevator != null and game.dc_elevator.is_busy(),
		"final": sac != null and sac.active(),
		"abertura": game.intro_active or game.title_screen != null or (game.battle_mgr != null and game.battle_mgr.is_active) or (game.loki_cutscene != null and game.loki_cutscene.is_active),
		"cena": game.gta_cameo != null and game.gta_cameo.is_running(),
		"banner": game.victory_banner_timer > 0.0,
		"pausado": get_tree().paused,
	}


func pode_pausar() -> bool:
	return PausaTela.pode_abrir(estado())


func _input(event: InputEvent) -> void:
	if game == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_H and kpi_hud != null and pausa == null and painel == null:
		kpi_hud.alternar()  # painel da jornada de 90 dias
		return
	if event.keycode == KEY_M and celular != null and pausa == null and painel == null:
		celular.alternar()  # celular com o RH da Nódulo
		return
	if event.keycode == KEY_G and mesa != null and pausa == null and painel == null:
		mesa.alternar()  # Mesa do RH (demonstração)
		return
	if pausa == null and painel == null and event.keycode in [KEY_P, KEY_ESCAPE] and pode_pausar():
		abrir_pausa()
		get_viewport().set_input_as_handled()


func abrir_pausa() -> void:
	if pausa != null:
		return
	pausa = PausaTela.new()
	pausa.escolheu.connect(_ao_escolher)
	add_child(pausa)
	get_tree().paused = true


func fechar_pausa() -> void:
	if pausa != null:
		pausa.queue_free()
		pausa = null
	get_tree().paused = false


func _ao_escolher(item: String) -> void:
	match item:
		"Continuar":
			fechar_pausa()
		"Salvar agora":
			salvar_agora()
			game._show_toast("Jogo salvo no slot %d" % Salvar.slot_atual, 2.5)
		"Opções":
			abrir_opcoes()
		"Reiniciar andar":
			fechar_pausa()
			reiniciar_andar()
		"Menu principal":
			fechar_pausa()
			get_tree().reload_current_scene()


## "Reiniciar andar": zera o progresso do andar atual (as missões da sala, os itens e pergaminhos dela, o desafio e o bônus da luta, as
## tarefas do notebook e os chamados) e põe o estagiário de volta no elevador. Não mexe nos outros andares. No final (alarme do sacrifício) só
## recarrega a sala, para não deixar a sequência final pela metade.
func reiniciar_andar() -> void:
	var salas: Array = game.config.get("salas", [])
	var idx: int = game.current_room_idx
	var sala: Dictionary = salas[idx]
	var id := String(sala.get("id", ""))
	var no_final: bool = game.get("sacrificio") != null and game.sacrificio.active()
	if not no_final:
		for m in sala.get("missoes", []):
			game.completed_missions.erase(String(m))
		for item in sala.get("itens", []):
			var iid := String(item.get("id", ""))
			if game.collected_items.has(iid):
				game.collected_items.erase(iid)
				if String(item.get("tipo", "")) in ["dossie", "dossie_raro", "livro_manual"]:
					game.dossies_coletados = maxi(0, game.dossies_coletados - 1)
		if game.get("andares") != null:
			game.andares.feitos.erase(id)
		if game.get("ssf2_andar") != null:
			game.ssf2_andar.bonus_por_andar.erase(id)
			game.ssf2_andar.nivel_atual.erase(id)
		if id == "salao":
			if game.get("win11_andar") != null:
				game.win11_andar.reiniciar()
			if kpis != null:
				kpis.conflitos.clear()
				kpis.checagens.clear()
		game._show_toast("Andar reiniciado: as missões deste andar começaram de novo.", 3.5)
		salvar_agora()
	game.load_room(idx, float(sala.get("elevador_x", 200.0)))


func abrir_opcoes() -> void:
	if painel != null:
		return
	painel = PainelOpcoes.new()
	painel.game = game
	painel.caminho = caminho_opcoes
	painel.fechado.connect(func(): painel = null)
	add_child(painel)


func _process(delta: float) -> void:
	if game == null:
		return
	_ligar_titulo()
	_pular_abertura_vista()
	_autosalvar()
	_checar_tutorial(delta)
	_checar_notebook()
	_checar_final()
	_checar_contato(delta)
	_checar_chaves()
	_checar_boas_vindas()
	_glitch_no_subsolo()
	_esconder_depuracao()
	if realidade != null and game.dc_world != null and game.dc_world.realidade != realidade:
		game.dc_world.realidade = realidade  # o dc_world passa a perguntar a ela na hora de desenhar
	var sub = game.sacrificio.subsolo if game.get("sacrificio") != null else null
	if realidade != null and sub != null and sub.realidade != realidade:
		sub.realidade = realidade  # e as áreas do Subsolo também
	_elevador_no_subsolo()


## O gerenciador de glitch liga o painel de depuração (texto com FPS, lista de efeitos e eventos) junto com a cena nas versões de depuração, e
## quem joga com `jogar.sh` (Godot de depuração) via aquilo por cima do jogo inteiro. Some no instante em que a cena liga; F1 ainda mostra, e
## `--glitch-debug` (argumento do usuário) deixa ligado desde o começo.
func _esconder_depuracao() -> void:
	var sac = game.get("sacrificio")
	var g = sac.glitch if sac != null else null
	if g == null:
		return
	var ligado: bool = g.running
	if ligado and not _glitch_ligado_antes and g.debug != null and not OS.get_cmdline_user_args().has("--glitch-debug"):
		g.debug.visible = false
	_glitch_ligado_antes = ligado


## Cria (uma vez) o elevador que continua no Subsolo, atrás e na frente do estagiário, dentro do mundo.
func _elevador_no_subsolo() -> void:
	if not elevador_subsolo.is_empty() or game.world_node == null:
		return
	for frente in [false, true]:
		var n := ElevadorSubsolo.new()
		n.game = game
		n.frente = frente
		game.world_node.add_child(n)
		elevador_subsolo.append(n)


## O gerenciador de glitch só liga sozinho em alarme, descer e corredor; quem chega ao Subsolo por outro caminho (save, atalho) ficava sem.
func _glitch_no_subsolo() -> void:
	var sac = game.get("sacrificio")
	if sac != null and sac.glitch != null and String(sac.phase) == "subsolo" and sac.glitch.enabled and not sac.glitch.running:
		sac.glitch.start()


## Quando o menu principal aparece, escuta o pedido de "Continuar" e o fim da abertura.
func _ligar_titulo() -> void:
	var t = game.title_screen
	if t == null or t == _titulo_ligado:
		return
	_titulo_ligado = t
	if t.has_signal("continuar_pedido"):
		t.continuar_pedido.connect(continuar_do_titulo)
	if t.has_signal("jogar_pedido"):
		t.jogar_pedido.connect(abrir_slots)
	if t.has_signal("finished"):
		t.finished.connect(_ao_fim_da_abertura)


## Opção "Pular a abertura" ligada: a cena do quarto começa e já escurece para o jogo (o jogo liga a opção sozinho depois da primeira vez).
func _pular_abertura_vista() -> void:
	var t = game.title_screen
	if t == null:
		_pulou_abertura = false
	elif not _pulou_abertura and bool(opcoes.get("pular_abertura", false)) and String(t.get("state")) == "cena" and t.has_method("skip"):
		_pulou_abertura = true
		t.skip()


## A abertura acabou (inteira ou pulada): lembra que foi vista e o jogo aparece em mosaico que vai ficando nítido.
func _ao_fim_da_abertura() -> void:
	if not bool(opcoes.get("abertura_vista", false)):
		_lembrar({"abertura_vista": true})  # não liga "Pular a abertura" sozinho: quem quer a cena de novo a vê; pular é escolha nas Opções
	transicao_genero().tocar("mosaico")


## "Jogar" no menu: a tela dos 3 slots. Slot vazio começa um jogo novo (com a abertura); slot cheio continua do andar salvo ou se apaga.
func abrir_slots() -> void:
	if slots != null:
		return
	var algum_save := false
	for n in Salvar.SLOTS:
		algum_save = algum_save or Salvar.existe(Salvar.caminho_do_slot(n + 1))
	if not algum_save:  # 1ª vez: com os 3 slots vazios, "Jogar" já começa o jogo novo no slot 1 (sem a tela dos slots)
		Salvar.usar_slot(1)
		Salvar.apagar()
		_assinatura = ""
		if game.title_screen != null:
			game.title_screen.start_scene()
		return
	slots = PainelSlots.new()
	slots.salas = game.config.get("salas", [])
	slots.total_missoes = maxi((game.config.get("missoes_onboarding", []) as Array).size(), 1)
	slots.novo.connect(_slot_novo)
	slots.continuar.connect(_slot_continuar)
	slots.fechado.connect(func(): slots = null)
	get_tree().root.add_child(slots)


func _slot_novo(n: int) -> void:
	Salvar.usar_slot(n)
	Salvar.apagar()
	_assinatura = ""
	slots.fechar()
	if game.title_screen != null:
		game.title_screen.start_scene()


func _slot_continuar(n: int) -> void:
	Salvar.usar_slot(n)
	slots.fechar()
	continuar_do_titulo()


## Grava no arquivo de opções o que o jogo aprendeu sozinho (só no jogo de verdade; nos testes, em `grava_opcoes`).
func _lembrar(mudancas: Dictionary) -> void:
	for k in mudancas:
		opcoes[k] = mudancas[k]
	if grava_opcoes:
		Opcoes.gravar(opcoes, caminho_opcoes)


func transicao_genero() -> CanvasLayer:
	if transicao == null:
		transicao = TransicaoScript.new()
		add_child(transicao)
	return transicao


## Tutorial do primeiro dia: começa quando a recepção está livre há um instante e o jogador ainda não o fez.
func _checar_tutorial(delta: float) -> void:
	if tutorial != null or not tutorial_ativo or bool(opcoes.get("tutorial_visto", false)):
		return
	_livre_t = _livre_t + delta if game.current_room_idx == 0 and pode_pausar() else 0.0
	if _livre_t >= TUTORIAL_ESPERA:
		iniciar_tutorial()


func iniciar_tutorial() -> Node:
	if tutorial == null:
		tutorial = TutorialScript.new()
		tutorial.game = game
		tutorial.terminou.connect(_tutorial_acabou)
		add_child(tutorial)
	return tutorial


func _tutorial_acabou(_res: Dictionary) -> void:
	tutorial = null
	_lembrar({"tutorial_visto": true})


## O notebook abre com o véu azul do Windows.
func _checar_notebook() -> void:
	var win = game.get("win11_andar")
	var aberto: bool = win != null and String(win.estado) != "fora"
	if aberto and not _notebook_antes:
		transicao_genero().tocar("azul")
	_notebook_antes = aberto


## O final chegou ao fim ("FIM — obrigado por jogar"): gera o certificado de efetivação em PNG.
func _checar_final() -> void:
	var ganhou := bool(game.game_won)
	if ganhou and not _ganhou_antes and certificado_ativo:
		gerar_certificado()
	_ganhou_antes = ganhou


func gerar_certificado() -> bool:
	var ok: bool = await Certificado.gerar(self, game)
	if ok and is_inside_tree():
		var onde := Certificado.onde()
		get_tree().create_timer(3.0).timeout.connect(func():  # depois do aviso do fim
			if is_instance_valid(game):
				game._show_toast("Certificado de efetivação salvo: %s" % onde, 7.0))
	return ok


func continuar_do_titulo() -> void:
	var d := Salvar.ler()
	if d.is_empty():
		return
	if game.title_screen != null:
		game.title_screen.queue_free()
		game.title_screen = null
	game.world_node.visible = true
	if game.dc_overlay is CanvasLayer:
		(game.dc_overlay as CanvasLayer).visible = true
	game.stop_intro_sequence(false)
	Salvar.aplicar(game, d)
	_assinatura = Salvar.assinatura(game)
	if not bool(opcoes.get("tutorial_visto", false)):
		_lembrar({"tutorial_visto": true})  # quem continua um jogo já sabe jogar


func _autosalvar() -> void:
	if not autosave_ativo or game.title_screen != null or game.intro_active:
		return
	var sac = game.get("sacrificio")
	if sac != null and sac.active():
		return  # o final nunca é salvo no meio
	var salas: Array = game.config.get("salas", [])
	if game.current_room_idx < salas.size() and String(salas[game.current_room_idx].get("id", "")) == "datacenter":
		return
	var a := Salvar.assinatura(game)
	if a == _assinatura:
		return
	_assinatura = a
	if game.completed_missions.is_empty() and game.current_room_idx == 0 and game.collected_items.is_empty():
		return  # o começo do jogo não vale um save
	Salvar.gravar(Salvar.capturar(game))


## Salva agora (os testes e o "sair" usam).
func salvar_agora() -> bool:
	return Salvar.gravar(Salvar.capturar(game))


# ------------------------------------------------------------------ jornada de 90 dias

## O diálogo de um NPC com `treinamento` termina abrindo o treinamento regulatório dele (a missão só conclui ao terminar as cartas).
func abrir_treinamento(id: String) -> bool:
	if id == "chamados":
		return abrir_chamados()
	if regulatorias == null or kpis.treinos.has(id):
		return false
	return regulatorias.abrir(id)


func _treino_concluido(res: Dictionary) -> void:
	var id := String(res["id"])
	kpis.registrar_treino(res)
	jornada.treino_concluido(id)  # se estava devolvido para revisar, a revisão acabou
	game.completed_missions[id] = true
	game._show_toast("Treinamento concluído: medalha de %s (%d de %d de primeira)" % [res["medalha"], res["acertos"], res["total"]], 4.5)


## O NPC com "treinamento": "chamados" abre a Central de Chamados. Os 5 chamados são opcionais; 3 resolvidos concluem a missão.
## Sempre devolve true (tratou a conversa), para o jogo não concluir a missão sozinho.
func abrir_chamados() -> bool:
	if conflito == null:
		return false
	conflito.kpis = kpis
	if not conflito.ativa and not conflito.abrir():
		game._show_toast("A Central de Chamados está fora do ar.", 3.0)
	return true


func _chamado_resolvido(res: Dictionary) -> void:
	kpis.registrar_conflito(res)
	var n: int = kpis.chamados_resolvidos()
	if n >= Kpis.CHAMADOS_PARA_MISSAO and not bool(game.completed_missions.get("chamados_resolvidos", false)):
		game.completed_missions["chamados_resolvidos"] = true
		game._show_toast("Missão concluída: chamados resolvidos! Medalha de Resolução: %s" % kpis.medalha_resolucao(), 4.5)
	else:
		game._show_toast("Problema resolvido: medalha de %s (%d de 5 chamados)" % [res["medalha"], n], 3.5)


func _chamado_checagem(id: String, opcao: String) -> void:
	kpis.registrar_checagem(id, opcao)
	jornada.gatilho_checagem(id, opcao)  # a promessa quebrou? o pacote da empresa diz quem recebe qual mensagem


## As boas-vindas do dia 1 só chegam com o jogo livre: nunca no menu inicial nem durante a abertura.
func _checar_boas_vindas() -> void:
	if jornada != null and jornada.mensagens.is_empty() and not game.intro_active and game.title_screen == null:
		jornada.iniciar()


func _mensagem_chegou(_m: Dictionary) -> void:
	game._show_toast("Nova mensagem do RH Nódulo: aperte [M] para abrir o celular", 4.0)


## O pacote da empresa mudou (ou foi carregado): o treinamento de dados que o jogo mostra e abre passa a ser o do país.
func pacote_trocou() -> void:
	dados_treinos = Regulatoria.carregar().get("treinamentos", {})


func _pulso_respondido(dia: int, nota: int) -> void:
	kpis.registrar_pulso(dia, nota)
	game._show_toast("Obrigado! Sua resposta do dia %d chegou ao RH." % dia, 3.5)


## Passou um ponto de contato (dia 1, 5, 15, 45 ou 90) sem pesquisa: com o jogo livre, a pesquisa de 1 clique aparece.
func _checar_contato(delta: float) -> void:
	if regulatorias == null or regulatorias.ativa or game.is_player_control_frozen() or bool(estado()["abertura"]):
		_livre_contato = 0.0
		return
	var c: int = kpis.contato_pendente(kpis.dia_virtual(game.config, game.completed_missions))
	if c == 0:
		_livre_contato = 0.0
		return
	_livre_contato += delta
	if _livre_contato >= espera_contato:
		_livre_contato = 0.0
		regulatorias.abrir_pulso(c)


## Jogador Nº 1: cada Chave (ou o Ovo) conquistada vira aviso na tela e mensagem do RH no celular, uma vez só.
func _checar_chaves() -> void:
	if jornada == null or game.intro_active or game.title_screen != null or jornada.mensagens.is_empty():
		return
	var e: Dictionary = Chaves.estado(kpis, game.config, game.completed_missions)
	for id in ["conformidade", "conversa", "nucleo", "ovo"]:
		if bool(e[id]) and not kpis.chaves_avisadas.has(id):
			kpis.chaves_avisadas.append(id)
			kpis.salvar()
			var portal := Chaves.portal_aberto(e)
			game._show_toast(("PORTAL ABERTO: as três Chaves estão abertas!" if portal and id != "ovo" else "%s conquistada (%d de 3 Chaves)" % [Chaves.nome(id), Chaves.total(e)]), 5.0)
			jornada.nova_mensagem(Chaves.mensagem(id, e), "chave")
