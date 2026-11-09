extends Control
## Terminal (cmd pixel): help/dir/cls/whoami/ping e o setup do onboarding. Conclui a tarefa "setup".

signal tarefa_feita(id)

const Sons := preload("res://scripts/win11/win11_sons.gd")
const CONTEUDO := "res://data/win11_conteudo.json"
const PROMPT := "C:\\Users\\estagiario>"
const PASSO := 0.12

var ocupado := false

var _comando := ""
var _saida_setup: Array = []
var _linhas: Array = []
var _historico: Array = []
var _cursor := 0
var _fila: Array = []
var _barra := ""
var _feito := false
var _out: RichTextLabel
var _entrada: LineEdit
var _timer: Timer
var _sons: Node


func _init() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(CONTEUDO))
	if d is Dictionary:
		_comando = _normalizar(d["terminal"]["comando"])
		_saida_setup = d["terminal"]["saida"]
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fundo := ColorRect.new()
	fundo.color = Color("0c0f14")
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	add_child(v)
	_out = RichTextLabel.new()
	_out.scroll_following = true
	_out.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_out.add_theme_color_override("default_color", Color("5de08a"))
	v.add_child(_out)
	_entrada = LineEdit.new()
	_entrada.placeholder_text = PROMPT
	_entrada.text_submitted.connect(func(t):
		_entrada.clear()
		executar(t))
	_entrada.gui_input.connect(_tecla)
	v.add_child(_entrada)
	_timer = Timer.new()
	_timer.wait_time = PASSO
	_timer.timeout.connect(_passo)
	add_child(_timer)
	_sons = Sons.new()
	add_child(_sons)
	_escrever("Microsoft Windows [versão 11.0.26100]\n(c) Cifra Segurança Digital. Todos os direitos reservados.\n".split("\n"))


func _ready() -> void:
	_entrada.grab_focus()


func _normalizar(t: String) -> String:
	return " ".join(t.strip_edges().to_lower().split(" ", false))


func linhas() -> Array:
	return _linhas


func _escrever(novas) -> void:
	for l in novas:
		_linhas.append(String(l))
	_redesenhar()


func _redesenhar() -> void:
	var t := "\n".join(_linhas)
	if ocupado and _barra != "":
		t += "\n" + _barra
	_out.text = t


func executar(linha: String) -> void:
	if ocupado:
		return
	var cmd := _normalizar(linha)
	if cmd == "":
		return
	_historico.append(linha.strip_edges())
	_cursor = _historico.size()
	_escrever([PROMPT + linha.strip_edges()])
	if cmd == _comando:
		_iniciar_setup()
		return
	match cmd:
		"help":
			_escrever(["Comandos:", "  help      esta lista", "  dir       lista a pasta", "  cls       limpa a tela",
					"  whoami    quem é você", "  ping cifra", "  " + _comando + "    configura o ambiente do Dia 1"])
		"dir":
			_escrever([" Pasta de C:\\Users\\estagiario", "", "05/10/2026  09:00    <DIR>  Documentos", "05/10/2026  09:00    <DIR>  Downloads",
					"05/10/2026  09:01             0  motivacao.txt"])
		"cls":
			_linhas.clear()
			_redesenhar()
		"whoami":
			_escrever(["cifra\\estagiario"])
		"ping cifra":
			_escrever(["Disparando cifra.local com 32 bytes:", "Resposta de 10.0.0.1: tempo=1ms", "Resposta de 10.0.0.1: tempo=1ms",
					"Resposta de 10.0.0.1: tempo=0ms (o servidor está feliz)"])
		_:
			_escrever(["'%s' não é reconhecido como um comando interno ou externo, um programa operável ou um arquivo em lote." % linha.strip_edges().split(" ")[0]])


func _iniciar_setup() -> void:
	ocupado = true
	_fila = _saida_setup.duplicate()
	_barra = "[----------] 0%"
	_redesenhar()
	_timer.start()


func _passo() -> void:
	if _fila.is_empty():
		_terminar()
		return
	var total := _saida_setup.size()
	var feitos := total - _fila.size() + 1
	_linhas.append(String(_fila.pop_front()))
	var cheio := int(round(10.0 * feitos / total))
	_barra = "[%s%s] %d%%" % ["#".repeat(cheio), "-".repeat(10 - cheio), int(100.0 * feitos / total)]
	_redesenhar()
	if _fila.is_empty():
		_terminar()


func pular_animacao() -> void:
	if not ocupado:
		return
	while not _fila.is_empty():
		_linhas.append(String(_fila.pop_front()))
	_terminar()


func _terminar() -> void:
	if not ocupado:
		return
	_timer.stop()
	ocupado = false
	_barra = ""
	_escrever(["", "Ambiente pronto!"])
	_sons.tocar("tada")
	_sons.tocar("print-complete")
	if not _feito:
		_feito = true
		tarefa_feita.emit("setup")


func historico_anterior() -> String:
	if _historico.is_empty():
		return ""
	_cursor = maxi(_cursor - 1, 0)
	return _historico[_cursor]


func historico_proximo() -> String:
	if _historico.is_empty():
		return ""
	_cursor = mini(_cursor + 1, _historico.size() - 1)
	return _historico[_cursor]


func _tecla(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		if e.keycode == KEY_UP:
			_entrada.text = historico_anterior()
			_entrada.caret_column = _entrada.text.length()
			_entrada.accept_event()
		elif e.keycode == KEY_DOWN:
			_entrada.text = historico_proximo()
			_entrada.caret_column = _entrada.text.length()
			_entrada.accept_event()
