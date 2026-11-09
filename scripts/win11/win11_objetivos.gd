extends Panel
## Painel "Objetivos do Dia 1" no canto do notebook: lista as 5 tarefas da missão, marca as feitas e mostra, só
## na tarefa atual, o passo a passo do que fazer. Clicar no cabeçalho recolhe ou abre o painel.

const Tema := preload("res://scripts/win11/win11_tema.gd")

const LARGURA := 300.0
const PASSOS := [
	{"id": "ligar", "titulo": "Ligar o notebook",
		"como": ["Espere a barra de atualização terminar.", "Clique em \"Entrar\" na tela de logon."]},
	{"id": "email", "titulo": "Ler os e-mails",
		"como": ["Abra o app Email (ícone na área de trabalho ou na barra).", "Leia os 3 e-mails da lista.",
			"No e-mail do RH, escolha a primeira resposta (confirmar presença)."]},
	{"id": "arquivos", "titulo": "Organizar a pasta Downloads",
		"como": ["Abra o Explorador de Arquivos.", "Arraste cada arquivo de Downloads para a pasta da barra esquerda:",
			"@arquivos", "Dica: dê dois cliques num arquivo para abri-lo."]},
	{"id": "intranet", "titulo": "Entrar na intranet",
		"como": ["Abra o Navegador.", "Na barra de endereço, digite intranet.nodulo.local e dê Enter.",
			"Faça login. Usuário e senha provisória estão no e-mail \"Checklist\" do Dia 1."]},
	{"id": "setup", "titulo": "Rodar o setup do ambiente",
		"como": ["Abra o Terminal.", "Digite exatamente: nodulo setup --dia1", "Aperte Enter e espere terminar."]},
]

const ARQUIVOS := [["contrato_estagio.pdf", "Contratos"], ["regras_da_casa.pdf", "Onboarding"],
	["guia_do_dia1.docx", "Onboarding"], ["foto_cracha.png", "Fotos"], ["selfie_com_o_chefe.jpg", "Fotos"]]

var desktop: Control
var _recolhido := false
var _caixa: VBoxContainer
var _cabecalho: Button


func ligar(d: Control) -> void:
	desktop = d
	desktop.tarefa_feita.connect(func(_id): atualizar())
	atualizar()


func _init() -> void:
	name = "Objetivos"
	add_theme_stylebox_override("panel", Tema.caixa(Color(0.97, 0.98, 1.0, 0.96), 8))
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -LARGURA - 16.0
	offset_right = -16.0
	offset_top = 16.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	var margem := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 10)
	margem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margem)
	_caixa = VBoxContainer.new()
	_caixa.add_theme_constant_override("separation", 6)
	margem.add_child(_caixa)


func atualizar() -> void:
	for c in _caixa.get_children():
		c.queue_free()
	var feitas := 0
	var atual := ""
	for p in PASSOS:
		if _feita(p["id"]):
			feitas += 1
		elif atual == "":
			atual = p["id"]
	_cabecalho = Button.new()
	_cabecalho.text = "%s  OBJETIVOS DO DIA 1  (%d/%d)" % ["+" if _recolhido else "-", feitas, PASSOS.size()]
	_cabecalho.flat = true
	_cabecalho.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_cabecalho.focus_mode = Control.FOCUS_NONE
	_cabecalho.add_theme_color_override("font_color", Tema.COR_DESTAQUE)
	_cabecalho.add_theme_color_override("font_hover_color", Tema.COR_TEXTO)
	_cabecalho.pressed.connect(func():
		_recolhido = not _recolhido
		atualizar())
	_caixa.add_child(_cabecalho)
	if _recolhido:
		_ajustar()
		return
	var n := 0
	for p in PASSOS:
		n += 1
		_caixa.add_child(_linha(n, p, _feita(p["id"]), p["id"] == atual))
	var rodape := Label.new()
	rodape.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rodape.custom_minimum_size.x = LARGURA - 20.0
	rodape.add_theme_font_size_override("font_size", 12)
	if atual == "":
		rodape.text = "Tudo pronto! Aperte Esc para levantar. Para liberar o elevador, tenha também os 3 pergaminhos do Open Space."
		rodape.add_theme_color_override("font_color", Tema.COR_OK)
	else:
		rodape.text = "Depois das 5 tarefas, colete os 3 pergaminhos do Open Space para liberar o elevador."
		rodape.add_theme_color_override("font_color", Color("6b7587"))
	_caixa.add_child(rodape)
	_ajustar()


func _linha(numero: int, p: Dictionary, feita: bool, atual: bool) -> Control:
	var linha := PanelContainer.new()
	var sb := Tema.caixa(Color("dcebfb") if atual else Color(1, 1, 1, 0), 6)
	sb.set_content_margin_all(5)
	linha.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	linha.add_child(v)
	var t := Label.new()
	t.text = "%s  %s" % ["OK" if feita else str(numero) + ".", p["titulo"]]
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = LARGURA - 40.0
	t.add_theme_font_size_override("font_size", 14 if atual else 13)
	t.add_theme_color_override("font_color", Tema.COR_OK if feita else (Tema.COR_TEXTO if atual else Color("8a93a3")))
	v.add_child(t)
	if atual:
		for passo in _passos(p):
			var l := Label.new()
			l.text = String(passo) if String(passo).begins_with("[") else "• " + String(passo)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = LARGURA - 40.0
			l.add_theme_font_size_override("font_size", 12)
			l.add_theme_color_override("font_color", Tema.COR_TEXTO)
			v.add_child(l)
	return linha


## Os passos de uma tarefa; "@arquivos" vira a lista ao vivo dos 5 arquivos, com [OK] nos já guardados.
func _passos(p: Dictionary) -> Array:
	var r := []
	for passo in p["como"]:
		if passo == "@arquivos":
			for a in ARQUIVOS:
				var ok: bool = desktop != null and bool(desktop.arquivos_ok.get(a[0], false))
				r.append("[%s] %s → %s" % ["OK" if ok else "  ", a[0], a[1]])
		else:
			r.append(passo)
	return r


func _feita(id: String) -> bool:
	return desktop != null and bool(desktop.feitas.get(id, false))


func _ajustar() -> void:
	# O Panel não cresce sozinho: mede o conteúdo no próximo quadro.
	if not is_inside_tree():
		offset_bottom = offset_top + _caixa.get_combined_minimum_size().y + 20.0
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	offset_bottom = offset_top + _caixa.get_combined_minimum_size().y + 20.0
