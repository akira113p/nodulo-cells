extends Control
## Bloco de Notas: mostra um texto (somente leitura).

var nome_atual := ""
var texto_atual := ""

var _titulo: Label
var _area: TextEdit


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(v)
	_titulo = Label.new()
	_titulo.add_theme_color_override("font_color", Color("555555"))
	v.add_child(_titulo)
	_area = TextEdit.new()
	_area.editable = false
	_area.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_area)


func abrir_texto(nome: String, texto: String) -> void:
	nome_atual = nome
	texto_atual = texto
	_titulo.text = nome
	_area.text = texto
