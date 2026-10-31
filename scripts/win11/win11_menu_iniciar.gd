extends Panel
## Menu iniciar: apps fixados, busca (que sempre sugere o Bing primeiro) e botão desligar.

const Tema := preload("res://scripts/win11/win11_tema.gd")

signal app_pedido(id)
signal desligar_pedido

var aberto := false
var _apps := {}  # id → titulo
var _lista: VBoxContainer
var _busca: LineEdit
var _tween: Tween
var _y_aberto := 0.0


func _init() -> void:
	add_theme_stylebox_override("panel", Tema.caixa(Color(0.14, 0.17, 0.24, 0.97), 12))
	visible = false
	size = Vector2(360, 440)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	add_child(v)
	_busca = LineEdit.new()
	_busca.placeholder_text = "Pesquisar aplicativos, configurações e documentos"
	_busca.text_changed.connect(func(_t): _atualizar())
	v.add_child(_busca)
	_lista = VBoxContainer.new()
	_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_lista)
	var desl := Button.new()
	desl.text = "Desligar"
	desl.pressed.connect(func(): desligar_pedido.emit())
	v.add_child(desl)


func definir_apps(apps: Dictionary) -> void:
	_apps = apps
	_atualizar()


func buscar(texto: String) -> Array:
	var t := texto.strip_edges()
	var r := []
	if t != "":
		r.append("Pesquisar na web com Bing: \"%s\"" % t)
	for id in _apps:
		if t == "" or String(_apps[id]).to_lower().contains(t.to_lower()):
			r.append(String(_apps[id]))
	return r


func _atualizar() -> void:
	for c in _lista.get_children():
		c.queue_free()
	var itens := buscar(_busca.text)
	for nome in itens:
		var b := Button.new()
		b.text = nome
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.flat = true
		b.add_theme_color_override("font_color", Color("f2f4f8"))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.pressed.connect(func():
			for id in _apps:
				if _apps[id] == nome:
					app_pedido.emit(id)
					return)
		_lista.add_child(b)


func abrir() -> void:
	if aberto:
		return
	aberto = true
	_busca.text = ""
	_atualizar()
	visible = true
	_y_aberto = position.y
	position.y = _y_aberto + 60.0
	modulate.a = 0.0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position:y", _y_aberto, 0.15)
	_tween.tween_property(self, "modulate:a", 1.0, 0.15)


func fechar() -> void:
	if not aberto:
		return
	aberto = false
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_property(self, "position:y", _y_aberto + 60.0, 0.12)
	_tween.tween_property(self, "modulate:a", 0.0, 0.12)
	_tween.chain().tween_callback(func():
		visible = false
		position.y = _y_aberto)
