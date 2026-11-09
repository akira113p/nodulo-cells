extends Control
## Desktop do Win11 pixel: wallpaper, ícones, janelas, barra de tarefas e menu iniciar. Os apps se registram
## e avisam as tarefas do onboarding por `tarefa_feita`.

signal tarefa_feita(id)
signal fechar_pedido
signal app_aberto(id)
signal progresso

const Sons := preload("res://scripts/win11/win11_sons.gd")
const Tema := preload("res://scripts/win11/win11_tema.gd")
const Janela := preload("res://scripts/win11/win11_janela.gd")
const Barra := preload("res://scripts/win11/win11_barra.gd")
const Menu := preload("res://scripts/win11/win11_menu_iniciar.gd")
const Boot := preload("res://scripts/win11/win11_boot.gd")
const Popups := preload("res://scripts/win11/win11_popups.gd")
const AppEmail := preload("res://scripts/win11/win11_app_email.gd")
const AppExplorador := preload("res://scripts/win11/win11_app_explorador.gd")
const AppNavegador := preload("res://scripts/win11/win11_app_navegador.gd")
const AppBloco := preload("res://scripts/win11/win11_app_bloco.gd")
const AppTerminal := preload("res://scripts/win11/win11_app_terminal.gd")
const Objetivos := preload("res://scripts/win11/win11_objetivos.gd")
const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const CONTEUDO := "res://data/win11_conteudo.json"
const TAREFAS := ["ligar", "email", "arquivos", "intranet", "setup"]

var feitas := {}
var sons: Node
var barra: Panel
var menu: Panel
var camada_janelas: Control
var boot: Control
var popups: Node
var boot_visto := false
var objetivos: Panel
var arquivos_ok := {}  # arquivos de Downloads já colocados na pasta certa

var _apps := {}  # id → {titulo, icone, fabrica}
var _janelas := {}  # id → Win11Janela
var _icones: VBoxContainer
var _conteudo := {}
var _bloco: Control


func _init() -> void:
	add_to_group("win11")
	size = Vector2(1280, 720)
	theme = Tema.criar_theme()
	_fundo()
	_icones = VBoxContainer.new()
	_icones.position = Vector2(16, 16)
	_icones.add_theme_constant_override("separation", 14)
	add_child(_icones)
	camada_janelas = Control.new()
	camada_janelas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camada_janelas.offset_bottom = -Tema.ALTURA_BARRA_TAREFAS
	camada_janelas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(camada_janelas)
	barra = Barra.new()
	barra.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	barra.offset_top = -Tema.ALTURA_BARRA_TAREFAS
	barra.app_clicado.connect(_barra_clicou)
	barra.iniciar_clicado.connect(_alternar_menu)
	add_child(barra)
	menu = Menu.new()
	menu.position = Vector2(460, 720 - Tema.ALTURA_BARRA_TAREFAS - 452)
	menu.app_pedido.connect(func(id):
		menu.fechar()
		abrir_app(id))
	menu.desligar_pedido.connect(func(): fechar_pedido.emit())
	add_child(menu)
	sons = Sons.new()
	add_child(sons)


func _fundo() -> void:
	var img := Image.create(320, 180, false, Image.FORMAT_RGB8)
	var topo := Color("1d3a52")
	var base := Color("5a3f8c")
	for y in 180:
		var c := topo.lerp(base, float(y) / 179.0)
		for x in 320:
			var onda := 0.04 * sin(float(x) * 0.05 + float(y) * 0.08)
			img.set_pixel(x, y, c.lightened(onda) if onda > 0.0 else c.darkened(-onda))
	var fundo := TextureRect.new()
	fundo.texture = ImageTexture.create_from_image(img)
	fundo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fundo.stretch_mode = TextureRect.STRETCH_SCALE
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fundo)


func registrar_app(id: String, titulo: String, icone: String, fabrica: Callable) -> void:
	_apps[id] = {"titulo": titulo, "icone": icone, "fabrica": fabrica}
	barra.adicionar_app(id, titulo, icone)
	menu.definir_apps(_titulos())
	adicionar_icone(titulo, icone, func(): abrir_app(id))


func adicionar_icone(titulo: String, icone: String, acao: Callable) -> void:
	var b := Button.new()
	b.text = titulo
	b.icon = Tema.icone(icone)
	b.flat = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_color", Tema.COR_TEXTO_CLARO)
	b.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and e.double_click:
			acao.call())
	_icones.add_child(b)


func _titulos() -> Dictionary:
	var t := {}
	for id in _apps:
		t[id] = _apps[id]["titulo"]
	return t


func abrir_app(id: String) -> Panel:
	if not _apps.has(id):
		return null
	if _janelas.has(id) and is_instance_valid(_janelas[id]):
		var existente: Panel = _janelas[id]
		if not existente.visible:
			existente.restaurar()
		camada_janelas.move_child(existente, -1)
		return existente
	var j := Janela.new()
	j.titulo = _apps[id]["titulo"]
	j.size = Vector2(640, 420)
	j.position = Vector2(180, 40) + Vector2(24, 24) * _janelas.size()
	camada_janelas.add_child(j)
	var app: Control = (_apps[id]["fabrica"] as Callable).call()
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	j.conteudo.add_child(app)
	_janelas[id] = j
	barra.definir_ativo(id, true)
	j.fechada.connect(func(_x):
		_janelas.erase(id)
		barra.definir_ativo(id, false))
	j.abrir()
	sons.tocar("default")
	app_aberto.emit(id)
	return j


func janelas() -> Array:
	return _janelas.values().filter(func(j): return is_instance_valid(j))


func _barra_clicou(id: String) -> void:
	sons.tocar("default")
	if _janelas.has(id) and is_instance_valid(_janelas[id]):
		var j: Panel = _janelas[id]
		if j.visible:
			j.minimizar()
			sons.tocar("minimize")
		else:
			j.restaurar()
	else:
		abrir_app(id)


func _alternar_menu() -> void:
	sons.tocar("default")
	if menu.aberto:
		menu.fechar()
	else:
		menu.abrir()


func marcar(id: String) -> void:
	if feitas.get(id, false):
		return
	feitas[id] = true
	tarefa_feita.emit(id)


## Liga o notebook: carrega os textos, registra os 5 apps e os ícones da área de trabalho, mostra o boot (se ainda
## não ligou) e agenda os pop-ups de humor.
func montar(rapido := false) -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(CONTEUDO))
	_conteudo = d if d is Dictionary else {}
	registrar_app("email", "Email", "email", func(): return _ligar(AppEmail.new()))
	registrar_app("explorador", "Explorador de Arquivos", "explorador", func(): return _ligar_explorador(AppExplorador.new()))
	registrar_app("navegador", "Navegador", "navegador", func(): return _ligar(AppNavegador.new()))
	registrar_app("bloco", "Bloco de Notas", "bloco", func():
		_bloco = AppBloco.new()
		return _bloco)
	registrar_app("terminal", "Terminal", "terminal", func(): return _ligar(AppTerminal.new()))
	adicionar_icone("confidencial.txt", "arquivo", func(): abrir_confidencial())
	adicionar_icone("Paint", "bloco", func(): abrir_paint())
	adicionar_icone("Lixeira", "lixeira", func(): sons.tocar("recycle"))
	popups = Popups.new()
	add_child(popups)
	popups.ligar(self)
	objetivos = Objetivos.new()
	add_child(objetivos)
	objetivos.ligar(self)
	progresso.connect(objetivos.atualizar)
	if boot_visto:
		return
	boot = Boot.new()
	add_child(boot)
	boot.pronto.connect(func():
		boot_visto = true
		marcar("ligar")
		popups.agendar(self))
	boot.iniciar(rapido)


func _ligar_explorador(app: Control) -> Control:
	_ligar(app)
	app.restaurar(arquivos_ok)
	app.arquivo_movido.connect(func(nome):
		arquivos_ok[nome] = true
		progresso.emit())
	app.movimento_errado.connect(func(nome, pasta): popups.pasta_errada(nome, app.PASTAS.get(pasta, pasta)))
	app.arquivo_aberto.connect(abrir_arquivo)
	return app


## Duplo clique num arquivo do Explorador: imagem abre no visualizador, documento abre no Bloco de Notas.
func abrir_arquivo(nome: String) -> Panel:
	var imagens: Dictionary = _conteudo.get("imagens", {})
	if imagens.has(nome):
		return abrir_imagem(nome, String(imagens[nome]))
	var textos: Dictionary = _conteudo.get("textos", {})
	var j := abrir_app("bloco")
	if j != null and is_instance_valid(_bloco):
		_bloco.abrir_texto(nome, String(textos.get(nome, "(arquivo vazio)")))
	return j


func abrir_imagem(nome: String, caminho: String) -> Panel:
	var tex := Arquivos.textura(caminho)
	if tex == null:
		return null
	var j := Janela.new()
	j.titulo = nome
	j.size = Vector2(380, 520)
	j.position = Vector2(300, 20) + Vector2(24, 24) * (camada_janelas.get_child_count() % 4)
	camada_janelas.add_child(j)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	j.conteudo.add_child(tr)
	j.abrir()
	sons.tocar("default")
	return j


func _ligar(app: Control) -> Control:
	app.tarefa_feita.connect(marcar)
	return app


func abrir_confidencial() -> Panel:
	var j := abrir_app("bloco")
	if j != null and is_instance_valid(_bloco):
		_bloco.abrir_texto("confidencial.txt", String(_conteudo.get("confidencial", "")))
	return j


func abrir_paint() -> Control:
	return popups.abrir_paint_negado()


func tudo_feito() -> bool:
	for t in TAREFAS:
		if not feitas.get(t, false):
			return false
	return true


func estado() -> Dictionary:
	return {"feitas": feitas.duplicate(), "boot_visto": boot_visto or tudo_feito(), "arquivos_ok": arquivos_ok.duplicate()}


func carregar(e: Dictionary) -> void:
	feitas = (e.get("feitas", {}) as Dictionary).duplicate()
	boot_visto = bool(e.get("boot_visto", false))
	arquivos_ok = (e.get("arquivos_ok", {}) as Dictionary).duplicate()
	if objetivos != null:
		objetivos.atualizar()
	if boot_visto:
		if boot != null and is_instance_valid(boot):
			boot.queue_free()
			boot = null
