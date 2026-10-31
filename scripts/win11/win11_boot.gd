extends Control
## Tela de ligar do notebook: "Instalando atualização N de 347…" e depois o logon do estagiário.

signal pronto

const Sons := preload("res://scripts/win11/win11_sons.gd")
const Tema := preload("res://scripts/win11/win11_tema.gd")
const ATUALIZACOES := 347

var concluido := false
var botao_entrar: Button

var _sons: Node
var _rotulo: Label
var _barra: ProgressBar
var _logon: Control
var _carregando: Control


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fundo := ColorRect.new()
	fundo.color = Color("0b1018")
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	_sons = Sons.new()
	add_child(_sons)

	_carregando = CenterContainer.new()
	_carregando.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	_carregando.add_child(col)
	var logo := TextureRect.new()
	logo.texture = Tema.icone("iniciar")
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.custom_minimum_size = Vector2(96, 96)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	col.add_child(logo)
	_rotulo = Label.new()
	_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo.custom_minimum_size.x = 420
	_rotulo.add_theme_color_override("font_color", Color("f2f4f8"))
	col.add_child(_rotulo)
	_barra = ProgressBar.new()
	_barra.max_value = ATUALIZACOES
	_barra.show_percentage = false
	_barra.custom_minimum_size = Vector2(320, 8)
	col.add_child(_barra)
	add_child(_carregando)

	_logon = CenterContainer.new()
	_logon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col2 := VBoxContainer.new()
	_logon.add_child(col2)
	_logon.visible = false
	var avatar := TextureRect.new()
	avatar.texture = Tema.icone("bloco")
	avatar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	avatar.custom_minimum_size = Vector2(96, 96)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	col2.add_child(avatar)
	var nome := Label.new()
	nome.text = "Estagiário"
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nome.add_theme_color_override("font_color", Color("f2f4f8"))
	col2.add_child(nome)
	botao_entrar = Button.new()
	botao_entrar.text = "Entrar"
	botao_entrar.pressed.connect(_entrar)
	col2.add_child(botao_entrar)
	add_child(_logon)


func iniciar(rapido := false) -> void:
	concluido = false
	modulate.a = 1.0
	visible = true
	_sons.tocar("startup")
	if rapido:
		_mostrar_logon()
		return
	_logon.visible = false
	_carregando.visible = true
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_method(_atualizar, 1.0, float(ATUALIZACOES), 3.5)
	t.tween_callback(_mostrar_logon)


func _atualizar(n: float) -> void:
	_barra.value = n
	_rotulo.text = "Instalando atualização %d de %d…\nNão desligue o computador" % [int(n), ATUALIZACOES]


func _mostrar_logon() -> void:
	_carregando.visible = false
	_logon.visible = true


func _entrar() -> void:
	if concluido:
		return
	concluido = true
	_sons.tocar("logon")
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.3)
	t.tween_callback(func():
		visible = false
		pronto.emit())
