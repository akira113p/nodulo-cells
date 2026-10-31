extends Control
## Email (Outlook pixel): lê os 3 emails do onboarding e responde o do RH. Conclui a tarefa "email".

signal tarefa_feita(id)

const Sons := preload("res://scripts/win11/win11_sons.gd")
const CONTEUDO := "res://data/win11_conteudo.json"

var _emails: Array = []
var _lidos := {}
var _feito := false
var _atual := -1
var _lista: ItemList
var _assunto: Label
var _corpo: Label
var _respostas: VBoxContainer
var _status: Label
var _sons: Node


func _init() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(CONTEUDO))
	_emails = d["emails"] if d is Dictionary else []
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var h := HSplitContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.split_offset = 190
	add_child(h)
	_lista = ItemList.new()
	_lista.custom_minimum_size.x = 170
	_lista.item_selected.connect(abrir_email)
	h.add_child(_lista)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	_assunto = Label.new()
	_assunto.add_theme_color_override("font_color", Color("1c1c1c"))
	_assunto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_assunto)
	_corpo = Label.new()
	_corpo.add_theme_color_override("font_color", Color("333333"))
	_corpo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_corpo)
	_respostas = VBoxContainer.new()
	v.add_child(_respostas)
	_status = Label.new()
	_status.add_theme_color_override("font_color", Color("4c9be8"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status)
	_sons = Sons.new()
	add_child(_sons)
	_atualizar_lista()


func _ready() -> void:
	_sons.tocar("notify-email")


func total() -> int:
	return _emails.size()


func lidos() -> int:
	return _lidos.size()


func _atualizar_lista() -> void:
	_lista.clear()
	for i in _emails.size():
		var lido: bool = _lidos.has(i)
		_lista.add_item(("" if lido else "● ") + String(_emails[i]["assunto"]))


func abrir_email(i: int) -> void:
	if i < 0 or i >= _emails.size():
		return
	_atual = i
	_lidos[i] = true
	var e: Dictionary = _emails[i]
	_assunto.text = "%s\nDe: %s" % [e["assunto"], e["de"]]
	_corpo.text = e["corpo"]
	for c in _respostas.get_children():
		c.queue_free()
	var k := 0
	for texto in e["respostas"]:
		var b := Button.new()
		b.text = texto
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var idx := k
		b.pressed.connect(func(): responder(i, idx))
		_respostas.add_child(b)
		k += 1
	_atualizar_lista()
	_lista.select(i)


func responder(i: int, escolha: int) -> bool:
	if i < 0 or i >= _emails.size():
		return false
	var certa: bool = escolha == int(_emails[i]["resposta_certa"])
	_sons.tocar("ding" if certa else "error")
	if not certa:
		_status.text = "Resposta não enviada. Releia com carinho."
		return false
	if String(_emails[i]["id"]) != "rh":
		_status.text = "Enviado."
		return true
	if _lidos.size() < _emails.size():
		_status.text = "Rascunho salvo. Leia todos os emails antes de responder o RH."
		return true
	_status.text = "Enviado! O RH ficou feliz."
	if not _feito:
		_feito = true
		tarefa_feita.emit("email")
	return true
