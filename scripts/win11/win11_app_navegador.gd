extends Control
## Navegador (Edge pixel): intranet da Nódulo com login (tarefa "intranet"), 404 de humor, Bing e uma página secreta.

signal tarefa_feita(id)

const Sons := preload("res://scripts/win11/win11_sons.gd")
const CONTEUDO := "res://data/win11_conteudo.json"

var pagina_atual := "inicio"

var _usuario := ""
var _senha := ""
var _dica := ""
var _logado := false
var _feito := false
var _url: LineEdit
var _texto: Label
var _form: VBoxContainer
var _campo_usuario: LineEdit
var _campo_senha: LineEdit
var _aviso: Label
var _sons: Node

const PAGINAS := {
	"inicio": "Nódulo — Página inicial\n\nBem-vindo(a) à rede da Nódulo.\nDica: a intranet fica em intranet.nodulo.local",
	"intranet": "Intranet Nódulo — Painel do Estagiário\n\nOlá, estagiário(a)! Seu acesso foi liberado.\n• Cultura: perguntar cedo evita retrabalho.\n• Buddy: todo mundo precisa de um.\n• Café: segundo andar, esquerda.",
	"erro404": "404 — Página não encontrada\n\nEsta página saiu para o café e não voltou.",
	"bing": "Bing\n\nPesquisar: \"como terminar o onboarding\"\n\nResultados:\n1. Faça o onboarding.\n2. Termine o onboarding.\n3. Anúncio: compre mais um monitor.",
	"secreto": "Fórum da Forja (acesso restrito)\n\n\"Quem achou esta página merece um café.\"\n— Mestre Forja\n\nRegra da forja: senha não se compartilha.",
	"login": "Intranet Nódulo — Entrar\n\nUse seu usuário e a senha provisória do email do Dia 1.",
}


func _init() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(CONTEUDO))
	if d is Dictionary:
		_usuario = d["intranet"]["usuario"]
		_senha = d["intranet"]["senha"]
		_dica = d["intranet"]["dica_postit"]
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(v)
	var barra := HBoxContainer.new()
	v.add_child(barra)
	_url = LineEdit.new()
	_url.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_url.placeholder_text = "Digite um endereço"
	_url.text_submitted.connect(func(t): ir(t))
	barra.add_child(_url)
	var ir_b := Button.new()
	ir_b.text = "Ir"
	ir_b.pressed.connect(func(): ir(_url.text))
	barra.add_child(ir_b)
	_texto = Label.new()
	_texto.add_theme_color_override("font_color", Color("1c1c1c"))
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_texto)
	_form = VBoxContainer.new()
	_campo_usuario = LineEdit.new()
	_campo_usuario.placeholder_text = "Usuário"
	_form.add_child(_campo_usuario)
	_campo_senha = LineEdit.new()
	_campo_senha.placeholder_text = "Senha"
	_campo_senha.secret = true
	_form.add_child(_campo_senha)
	var ok := Button.new()
	ok.text = "Entrar"
	ok.pressed.connect(func(): entrar(_campo_usuario.text, _campo_senha.text))
	_form.add_child(ok)
	_aviso = Label.new()
	_aviso.add_theme_color_override("font_color", Color("e5534b"))
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_form.add_child(_aviso)
	v.add_child(_form)
	_sons = Sons.new()
	add_child(_sons)
	_mostrar("inicio")


func _normalizar(url: String) -> String:
	var u := url.strip_edges().to_lower()
	for pre in ["https://", "http://", "www."]:
		if u.begins_with(pre):
			u = u.substr(pre.length())
	return u.rstrip("/")


func ir(url: String) -> String:
	var u := _normalizar(url)
	var id := "erro404"
	match u:
		"", "nodulo.local":
			id = "inicio"
		"intranet.nodulo.local":
			id = "intranet" if _logado else "login"
		"bing.com", "bing":
			id = "bing"
		"nodulo.local/forja":
			id = "secreto"
	_url.text = u
	_mostrar(id)
	return id


func _mostrar(id: String) -> void:
	pagina_atual = id
	_texto.text = PAGINAS[id]
	_form.visible = id == "login"
	_aviso.text = ""
	if id == "login":
		_aviso.text = _dica


func entrar(usuario: String, senha: String) -> bool:
	if pagina_atual != "login":
		return false
	if usuario.strip_edges().to_lower() != _usuario or senha != _senha:
		_sons.tocar("error")
		_aviso.text = "Usuário ou senha incorretos. " + _dica
		return false
	_logado = true
	_sons.tocar("logon")
	_mostrar("intranet")
	if not _feito:
		_feito = true
		tarefa_feita.emit("intranet")
	return true
