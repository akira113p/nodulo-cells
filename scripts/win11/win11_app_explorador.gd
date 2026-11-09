extends Control
## Explorador de Arquivos: arrastar os 5 arquivos de Downloads para a pasta certa. Conclui a tarefa "arquivos".

signal tarefa_feita(id)
signal arquivo_movido(nome)
signal movimento_errado(nome, pasta)
signal arquivo_aberto(nome)

const Sons := preload("res://scripts/win11/win11_sons.gd")
const Tema := preload("res://scripts/win11/win11_tema.gd")
const CONTEUDO := "res://data/win11_conteudo.json"
const PASTAS := {"Downloads": "Downloads", "Onboarding": "Documentos\\Onboarding", "Contratos": "Documentos\\Contratos", "Fotos": "Imagens\\Fotos"}

var _destino := {}  # arquivo → pasta certa
var _local := {}  # arquivo → pasta onde está agora
var _feito := false
var _aberta := "Downloads"
var _botoes := {}
var _icones := {}
var _grade: GridContainer
var _caminho: Label
var _fantasma: TextureRect
var _arrastando := ""
var _sons: Node


func _init() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(CONTEUDO))
	if d is Dictionary:
		for a in d["arquivos"]:
			_destino[a["nome"]] = a["destino"]
			_local[a["nome"]] = "Downloads"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(h)
	var esq := VBoxContainer.new()
	esq.custom_minimum_size.x = 190
	h.add_child(esq)
	for p in PASTAS:
		var b := Button.new()
		b.text = PASTAS[p]
		b.icon = Tema.icone("pasta")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.clip_text = true
		b.pressed.connect(func(): abrir_pasta(p))
		esq.add_child(b)
		_botoes[p] = b
	var dir := VBoxContainer.new()
	dir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(dir)
	_caminho = Label.new()
	_caminho.add_theme_color_override("font_color", Color("555555"))
	dir.add_child(_caminho)
	_grade = GridContainer.new()
	_grade.columns = 3
	_grade.add_theme_constant_override("h_separation", 18)
	_grade.add_theme_constant_override("v_separation", 14)
	dir.add_child(_grade)
	_fantasma = TextureRect.new()
	_fantasma.top_level = true
	_fantasma.visible = false
	_fantasma.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fantasma.texture = Tema.icone("arquivo")
	_fantasma.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_fantasma)
	_sons = Sons.new()
	add_child(_sons)
	abrir_pasta("Downloads")


func botao_pasta(pasta: String) -> Button:
	return _botoes.get(pasta)


func icone_de(nome: String) -> Control:
	return _icones.get(nome)


func arquivos_em(pasta: String) -> Array:
	var r := []
	for n in _local:
		if _local[n] == pasta:
			r.append(n)
	return r


func abrir_pasta(pasta: String) -> void:
	_aberta = pasta
	_caminho.text = "Este Computador > " + PASTAS.get(pasta, pasta)
	for c in _grade.get_children():
		c.queue_free()
	_icones.clear()
	for n in arquivos_em(pasta):
		var item := VBoxContainer.new()
		item.custom_minimum_size = Vector2(120, 64)
		var tr := TextureRect.new()
		tr.texture = Tema.icone("arquivo")
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.custom_minimum_size = Vector2(32, 32)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(tr)
		var l := Label.new()
		l.text = n
		l.add_theme_color_override("font_color", Color("1c1c1c"))
		l.add_theme_font_size_override("font_size", 11)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(l)
		item.gui_input.connect(func(ev): _item_input(n, ev))
		_grade.add_child(item)
		_icones[n] = item


## Reaplica o progresso de uma abertura anterior do Explorador (arquivo → true se já foi para a pasta certa).
func restaurar(ok: Dictionary) -> void:
	for n in ok:
		if _destino.has(n):
			_local[n] = _destino[n]
	_feito = arquivos_em("Downloads").is_empty()
	abrir_pasta(_aberta)


func mover(nome: String, pasta: String) -> bool:
	if not _local.has(nome) or not PASTAS.has(pasta) or _local[nome] == pasta:
		return false
	if pasta != _destino[nome]:
		_sons.tocar("error")
		movimento_errado.emit(nome, pasta)
		return false
	_local[nome] = pasta
	_sons.tocar("ding")
	arquivo_movido.emit(nome)
	abrir_pasta(_aberta)
	if not _feito and arquivos_em("Downloads").is_empty():
		_feito = true
		_sons.tocar("tada")
		tarefa_feita.emit("arquivos")
	return true


func _item_input(nome: String, e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and e.double_click:
			_arrastando = ""
			_fantasma.visible = false
			arquivo_aberto.emit(nome)
		elif e.pressed:
			_arrastando = nome
			_fantasma.size = Vector2(32, 32)
			_fantasma.global_position = e.global_position - Vector2(16, 16)
			_fantasma.visible = true
		elif _arrastando == nome:
			_fantasma.visible = false
			_arrastando = ""
			for p in _botoes:
				var b: Button = _botoes[p]
				if Rect2(b.global_position, b.size).has_point(e.global_position):
					mover(nome, p)
					return
	elif e is InputEventMouseMotion and _arrastando == nome:
		_fantasma.global_position = e.global_position - Vector2(16, 16)
