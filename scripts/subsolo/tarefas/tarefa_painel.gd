extends CanvasLayer
## O painel das tarefas do Subsolo: um modal (CanvasLayer + _draw + _input, mouse e teclado, como scripts/regulatorias/regulatoria.gd) que
## hospeda UMA mini-tarefa (scripts/subsolo/tarefas/<tipo>.gd, extends tarefa_base.gd). Cria a instância, repassa mouse, teclas e tempo,
## desenha a moldura, o título, a instrução, a barra de tempo, a mensagem e o resultado. Esc sai e a estação segue pendente; a falha oferece
## "Tentar de novo" com nova semente; a vitória mostra a linha de aprendizado e avisa `concluida` na hora (fechar o cartão não desfaz).

signal concluida(estacao_id: String)
signal cancelada(estacao_id: String)
signal fechada

const Assets := preload("res://scripts/world/dc_assets.gd")
const Tarefas := preload("res://scripts/subsolo/tarefas/tarefas.gd")
const OURO := Color(1.0, 0.82, 0.38)
const VERDE := Color(0.45, 0.9, 0.6)
const VERMELHO := Color(1.0, 0.45, 0.42)
const CIANO := Color(0.45, 0.92, 0.95)
const PAINEL := Vector2(760.0, 590.0)
const ATRASO_CONFIRMAR := 0.45  ## depois de vencer ou falhar, o cartão ignora cliques e teclas por este tempo (o soltar do mouse não fecha)

var ativa := false
var estacao_id := ""
var rotulo := ""
var tarefa: RefCounted = null
var semente := 0
var tentativas := 0
var ui: Control
var _venceu := false
var _t_resultado := 0.0
var _t := 0.0


func _init() -> void:
	layer = 70
	name = "TarefaPainel"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.draw.connect(_desenhar)
	add_child(ui)
	visible = false


## Abre a tarefa do `tipo` (o script precisa existir). Devolve false se já há uma aberta ou o tipo ainda não existe.
func abrir(est_id: String, tipo: String, p_semente: int, p_rotulo := "") -> bool:
	var inst := Tarefas.criar_instancia(tipo)
	if inst == null:
		return false
	return abrir_com(est_id, inst, p_semente, p_rotulo)


## Abre com uma instância já pronta (os testes passam uma tarefa falsa).
func abrir_com(est_id: String, instancia: RefCounted, p_semente: int, p_rotulo := "") -> bool:
	if ativa or instancia == null:
		return false
	estacao_id = est_id
	rotulo = p_rotulo
	tarefa = instancia
	semente = p_semente
	tentativas = 0
	_venceu = false
	_t_resultado = 0.0
	tarefa.iniciar(semente)
	ativa = true
	visible = true
	return true


## "jogando", "falha" ou "vitoria" (a da tarefa); "" com o painel fechado.
func fase() -> String:
	return String(tarefa.estado) if ativa and tarefa != null else ""


## Esc: sai sem concluir; a estação continua pendente e a tarefa recomeça do zero na próxima vez.
func sair() -> void:
	if not ativa:
		return
	var id := estacao_id
	var foi_vitoria := _venceu
	_fechar()
	if not foi_vitoria:
		cancelada.emit(id)


## [E], Enter, Espaço ou clique: na falha tenta de novo; na vitória fecha o cartão.
func confirmar() -> void:
	if not ativa or _t_resultado < ATRASO_CONFIRMAR:
		return
	match fase():
		"falha":
			tentar_de_novo()
		"vitoria":
			_fechar()


func tentar_de_novo() -> void:
	if not ativa or fase() != "falha":
		return
	tentativas += 1
	semente += 7919
	tarefa.iniciar(semente)
	_t_resultado = 0.0


func _fechar() -> void:
	ativa = false
	visible = false
	tarefa = null
	estacao_id = ""
	fechada.emit()


## Avança a tarefa e percebe a vitória (os testes chamam isto direto).
func avancar(delta: float) -> void:
	if not ativa or tarefa == null:
		return
	_t += delta
	tarefa.atualizar(delta)
	_checar()
	if fase() != "jogando":
		_t_resultado += delta
	if ui != null:
		ui.queue_redraw()


func _process(delta: float) -> void:
	avancar(delta)


func _checar() -> void:
	if tarefa != null and tarefa.estado == "vitoria" and not _venceu:
		_venceu = true
		_t_resultado = 0.0
		concluida.emit(estacao_id)


# ------------------------------------------------------------------ entrada

func _vp() -> Vector2:
	var s := ui.size if ui != null else Vector2.ZERO
	return s if s.x > 0.0 else get_viewport().get_visible_rect().size


func _painel_rect() -> Rect2:
	var vp := _vp()
	return Rect2((vp - PAINEL) * 0.5, PAINEL)


## O canto superior esquerdo da área de jogo (AREA) na tela.
func origem_area() -> Vector2:
	var p := _painel_rect()
	return p.position + Vector2((PAINEL.x - 640.0) * 0.5, 100.0)


func entrada_mouse(pos_tela: Vector2, pressionado: bool, movimento: bool) -> void:
	if not ativa or tarefa == null:
		return
	if fase() == "jogando":
		tarefa.mouse(pos_tela - origem_area(), pressionado, movimento)
		_checar()
	elif pressionado and not movimento:
		confirmar()


func entrada_tecla(codigo: int) -> void:
	if not ativa or tarefa == null:
		return
	if codigo == KEY_ESCAPE:
		sair()
		return
	if fase() == "jogando":
		tarefa.tecla(codigo)
		_checar()
	elif codigo in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		confirmar()


func _input(event: InputEvent) -> void:
	if not ativa:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion:
		entrada_mouse(event.position, (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0, true)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		entrada_mouse(event.position, event.pressed, false)
	elif event is InputEventKey and event.pressed and not event.echo:
		entrada_tecla(event.keycode)


# ------------------------------------------------------------------ desenho

func _desenhar() -> void:
	if not ativa or tarefa == null:
		return
	var vp := _vp()
	var f := Assets.font("dosis_18")
	var s := Assets.font_size("dosis_18")
	var ft := Assets.font("adys_27")
	var st := Assets.font_size("adys_27")
	var p := _painel_rect()
	ui.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.06, 0.82))
	ui.draw_rect(p, Color(0.07, 0.08, 0.14, 0.97))
	ui.draw_rect(p, CIANO.darkened(0.35), false, 2.0)
	var x := p.position.x + 60.0
	ui.draw_string(f, Vector2(x, p.position.y + 30.0), "%s  ·  DATA CENTER" % rotulo if rotulo != "" else "DATA CENTER", HORIZONTAL_ALIGNMENT_LEFT, -1, s, CIANO)
	ui.draw_string(ft, Vector2(x, p.position.y + 64.0), String(tarefa.titulo()), HORIZONTAL_ALIGNMENT_LEFT, -1, st, OURO)
	ui.draw_string(f, Vector2(x, p.position.y + 88.0), String(tarefa.instrucao()), HORIZONTAL_ALIGNMENT_LEFT, 640.0, s, Color(0.85, 0.86, 0.92))
	var area := Rect2(origem_area(), tarefa.AREA)
	ui.draw_rect(area, Color(0.04, 0.06, 0.09))
	ui.draw_set_transform(area.position, 0.0, Vector2.ONE)
	tarefa.desenhar(ui, f, s)
	ui.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ui.draw_rect(area, CIANO.darkened(0.55), false, 1.0)
	var limite: float = tarefa.tempo_limite()
	if limite > 0.0 and fase() == "jogando":
		var restante := clampf(1.0 - float(tarefa.tempo) / limite, 0.0, 1.0)
		var barra := Rect2(area.position.x, area.end.y + 8.0, area.size.x, 8.0)
		ui.draw_rect(barra, Color(0.15, 0.16, 0.22))
		ui.draw_rect(Rect2(barra.position, Vector2(barra.size.x * restante, barra.size.y)), VERMELHO if restante < 0.3 else CIANO)
	if String(tarefa.mensagem) != "" and fase() == "jogando":
		ui.draw_string(f, Vector2(area.position.x, area.end.y + 38.0), String(tarefa.mensagem), HORIZONTAL_ALIGNMENT_LEFT, 640.0, s, OURO)
	ui.draw_string(f, Vector2(x, p.end.y - 18.0), "[Esc] sai e a estação continua pendente", HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(0.6, 0.62, 0.7))
	match fase():
		"falha":
			_cartao(area, f, s, ft, st, VERMELHO, "Ainda não", String(tarefa.mensagem), "[E] tentar de novo")
		"vitoria":
			_cartao(area, f, s, ft, st, VERDE, "Tarefa concluída!", String(tarefa.aprendizado), "[E] continuar")


func _cartao(area: Rect2, f: Font, s: int, ft: Font, st: int, cor: Color, titulo: String, texto: String, dica: String) -> void:
	var r := Rect2(area.position + Vector2(40.0, 70.0), Vector2(area.size.x - 80.0, area.size.y - 140.0))
	ui.draw_rect(area, Color(0.02, 0.02, 0.06, 0.78))
	ui.draw_rect(r, Color(0.08, 0.09, 0.16, 0.98))
	ui.draw_rect(r, cor, false, 2.0)
	ui.draw_string(ft, r.position + Vector2(24.0, 52.0), titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, st + 4, cor)
	ui.draw_multiline_string(f, r.position + Vector2(24.0, 96.0), texto, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 48.0, s + 2, 5, Color.WHITE)
	if _t_resultado >= ATRASO_CONFIRMAR:
		ui.draw_string(f, r.position + Vector2(24.0, r.size.y - 18.0), dica, HORIZONTAL_ALIGNMENT_LEFT, -1, s, OURO)
