extends Node
## O sistema do jogo: save automático (ao concluir missão, ao chegar num andar e ao coletar item), "Continuar" no menu, a pausa
## (P ou Esc quando nada está aberto) e as opções salvas. Nunca salva o meio do final do Subsolo. Ganchos em docs/sistema/.

const Salvar := preload("res://scripts/sistema/salvar.gd")
const Opcoes := preload("res://scripts/sistema/opcoes.gd")
const PausaTela := preload("res://scripts/sistema/pausa.gd")
const PainelOpcoes := preload("res://scripts/sistema/painel_opcoes.gd")

var game: Node
var caminho_opcoes := Opcoes.CAMINHO
## Só salva quando o jogo é jogado de verdade (os testes e as gravações, que usam --script, não mexem no save de quem joga).
var autosave_ativo := not OS.get_cmdline_args().has("--script") and not OS.get_cmdline_args().has("-s")
var pausa: Node = null
var painel: Node = null

var _assinatura := ""
var _titulo_ligado: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(g: Node) -> void:
	game = g
	Opcoes.aplicar(Opcoes.ler(caminho_opcoes), g)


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
		"Opções":
			abrir_opcoes()
		"Reiniciar andar":
			fechar_pausa()
			var salas: Array = game.config.get("salas", [])
			game.load_room(game.current_room_idx, float(salas[game.current_room_idx].get("elevador_x", 200.0)))
		"Menu principal":
			fechar_pausa()
			get_tree().reload_current_scene()


func abrir_opcoes() -> void:
	if painel != null:
		return
	painel = PainelOpcoes.new()
	painel.game = game
	painel.caminho = caminho_opcoes
	painel.fechado.connect(func(): painel = null)
	add_child(painel)


func _process(_delta: float) -> void:
	if game == null:
		return
	_ligar_titulo()
	_autosalvar()


## Quando o menu principal aparece, escuta o pedido de "Continuar".
func _ligar_titulo() -> void:
	var t = game.title_screen
	if t != null and t != _titulo_ligado and t.has_signal("continuar_pedido"):
		_titulo_ligado = t
		t.continuar_pedido.connect(continuar_do_titulo)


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
