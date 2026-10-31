extends Panel
## Barra de tarefas: botão Iniciar e apps fixados centralizados, bandeja e relógio à direita.

const Tema := preload("res://scripts/win11/win11_tema.gd")

signal app_clicado(id)
signal iniciar_clicado

var botoes := {}  # id → Button
var relogio: Label

var _centro: HBoxContainer
var _ativos := {}
var _iniciar: Button


func _init() -> void:
	add_theme_stylebox_override("panel", Tema.caixa(Tema.COR_BARRA_TAREFAS, 0))
	_centro = HBoxContainer.new()
	_centro.alignment = BoxContainer.ALIGNMENT_CENTER
	_centro.add_theme_constant_override("separation", 6)
	_centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_centro)
	_iniciar = _botao_icone("iniciar")
	_iniciar.pressed.connect(func(): iniciar_clicado.emit())
	_centro.add_child(_iniciar)
	relogio = Label.new()
	relogio.add_theme_color_override("font_color", Tema.COR_TEXTO_CLARO)
	relogio.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	relogio.offset_left = -70.0
	relogio.offset_right = -10.0
	relogio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(relogio)
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(atualizar_relogio)
	add_child(t)
	atualizar_relogio()


func _botao_icone(icone: String) -> Button:
	var b := Button.new()
	b.icon = Tema.icone(icone)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(40, 36)
	b.expand_icon = false
	return b


func atualizar_relogio() -> void:
	var h := Time.get_time_dict_from_system()
	relogio.text = "%02d:%02d" % [h["hour"], h["minute"]]


func adicionar_app(id: String, titulo: String, icone: String) -> void:
	var b := _botao_icone(icone)
	b.tooltip_text = titulo
	b.pressed.connect(func(): app_clicado.emit(id))
	_centro.add_child(b)
	botoes[id] = b


func definir_ativo(id: String, ativo: bool) -> void:
	_ativos[id] = ativo
	if botoes.has(id):
		(botoes[id] as Button).modulate = Color(1.0, 1.0, 1.0) if ativo else Color(0.82, 0.82, 0.86)
		(botoes[id] as Button).flat = not ativo


func ativo(id: String) -> bool:
	return bool(_ativos.get(id, false))
