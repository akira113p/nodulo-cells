extends Panel
## Janela arrastável do Win11 pixel: barra de título com minimizar/maximizar/fechar e animações por Tween.

const Tema := preload("res://scripts/win11/win11_tema.gd")

signal fechada(janela)
signal minimizada(janela)

var titulo := "":
	set(v):
		titulo = v
		if _rotulo != null:
			_rotulo.text = v
var conteudo: Control

var _barra: Panel
var _rotulo: Label
var _arrastando := false
var _ponto := Vector2.ZERO
var _maximizada := false
var _guardado := Rect2()
var _tween: Tween
var _fechando := false


func _init() -> void:
	add_to_group("win11")
	add_theme_stylebox_override("panel", Tema.caixa(Tema.COR_JANELA))
	clip_contents = true
	_barra = Panel.new()
	_barra.name = "Barra"
	_barra.add_theme_stylebox_override("panel", Tema.caixa(Tema.COR_BARRA_JANELA, 0))
	_barra.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_barra.offset_bottom = Tema.ALTURA_TITULO
	_barra.gui_input.connect(_barra_input)
	add_child(_barra)
	_rotulo = Label.new()
	_rotulo.position = Vector2(10, 3)
	_rotulo.add_theme_color_override("font_color", Tema.COR_TEXTO)
	_rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barra.add_child(_rotulo)
	var i := 0
	for par in [["x", "fechar"], ["□", "alternar_maximizar"], ["–", "minimizar"]]:
		var b := Button.new()
		b.text = par[0]
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		b.offset_left = -36.0 * (i + 1)
		b.offset_right = -36.0 * i
		b.offset_bottom = Tema.ALTURA_TITULO
		b.pressed.connect(Callable(self, par[1]))
		_barra.add_child(b)
		i += 1
	conteudo = Control.new()
	conteudo.name = "Conteudo"
	conteudo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	conteudo.offset_top = Tema.ALTURA_TITULO
	add_child(conteudo)


func _ready() -> void:
	_rotulo.text = titulo
	pivot_offset = size / 2.0


func _barra_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_arrastando = e.pressed and not _maximizada
		_ponto = e.global_position - global_position
		if e.pressed and get_parent() != null:
			get_parent().move_child(self, -1)
		if e.pressed and e.double_click:
			alternar_maximizar()
	elif e is InputEventMouseMotion and _arrastando:
		var p: Vector2 = e.global_position - _ponto - _origem_pai()
		var lim := _limite_pai()
		p.x = clampf(p.x, 40.0 - size.x, lim.x - 40.0)
		p.y = clampf(p.y, 0.0, lim.y - Tema.ALTURA_TITULO)
		position = p


func _origem_pai() -> Vector2:
	var pai := get_parent() as Control
	return pai.global_position if pai != null else Vector2.ZERO


func _limite_pai() -> Vector2:
	var pai := get_parent() as Control
	return pai.size if pai != null else Vector2(1280, 720)


func _novo_tween() -> Tween:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return _tween


func abrir() -> void:
	pivot_offset = size / 2.0
	scale = Vector2(0.8, 0.8)
	modulate.a = 0.0
	var t := _novo_tween().set_parallel(true)
	t.tween_property(self, "scale", Vector2.ONE, 0.15)
	t.tween_property(self, "modulate:a", 1.0, 0.15)


func fechar() -> void:
	if _fechando:
		return
	_fechando = true
	_arrastando = false
	pivot_offset = size / 2.0
	var t := _novo_tween().set_parallel(true)
	t.tween_property(self, "scale", Vector2(0.8, 0.8), 0.1)
	t.tween_property(self, "modulate:a", 0.0, 0.1)
	t.chain().tween_callback(func():
		fechada.emit(self)
		queue_free())


func minimizar() -> void:
	_arrastando = false
	var y0 := position.y
	var t := _novo_tween().set_parallel(true)
	t.tween_property(self, "scale", Vector2(0.4, 0.4), 0.2)
	t.tween_property(self, "modulate:a", 0.0, 0.2)
	t.tween_property(self, "position:y", y0 + 120.0, 0.2)
	t.chain().tween_callback(func():
		visible = false
		position.y = y0
		minimizada.emit(self))


func restaurar() -> void:
	visible = true
	pivot_offset = size / 2.0
	scale = Vector2(0.8, 0.8)
	modulate.a = 0.0
	var t := _novo_tween().set_parallel(true)
	t.tween_property(self, "scale", Vector2.ONE, 0.15)
	t.tween_property(self, "modulate:a", 1.0, 0.15)


func alternar_maximizar() -> void:
	var lim := _limite_pai()
	if _maximizada:
		position = _guardado.position
		size = _guardado.size
	else:
		_guardado = Rect2(position, size)
		position = Vector2.ZERO
		size = Vector2(lim.x, lim.y - Tema.ALTURA_BARRA_TAREFAS)
	_maximizada = not _maximizada
	pivot_offset = size / 2.0
