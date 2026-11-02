extends "res://scripts/andares/andares_tela.gd"
## A tela de slots de save (o "Jogar" do menu): três cartões, cada um com o andar, as missões feitas, a data e uma barra de progresso, ou "VAZIO".
## Slot vazio: Enter começa um jogo novo (com a abertura). Slot cheio: Enter abre "Continuar" / "Apagar" (apagar pede confirmação).
## A/D (ou setas) escolhem o slot, W/S escolhem a ação, Enter confirma e Esc volta. Quem abre e trata `novo` e `continuar` é o sistema.gd.
## `caminhos` são os arquivos dos slots (os testes passam temporários para não tocar o save de quem joga).

const Salvar := preload("res://scripts/sistema/salvar.gd")
const CARTAO := Vector2(340, 330)
const PASSO := 370.0
const TOPO := 190.0

signal novo(slot: int)
signal continuar(slot: int)
signal fechado

var salas: Array = []
var total_missoes := 8
var caminhos: Array = []
var estado := "slots"  ## slots, acao ou confirmar
var sel := 0  ## o slot (0 a 2)
var acao := 0  ## 0 = Continuar, 1 = Apagar
var _dados: Array = []  ## o save lido de cada slot ({} se vazio)


func _ready() -> void:
	super._ready()
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	if caminhos.is_empty():
		for n in Salvar.SLOTS:
			caminhos.append(Salvar.caminho_do_slot(n + 1))
	sel = clampi(Salvar.slot_atual - 1, 0, Salvar.SLOTS - 1)
	recarregar()


func recarregar() -> void:
	_dados.clear()
	for c in caminhos:
		_dados.append(Salvar.ler(String(c)))


func vazio(i: int) -> bool:
	return (_dados[i] as Dictionary).is_empty()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	var k: int = event.keycode
	var confirma: bool = k in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	var volta: bool = k in [KEY_ESCAPE, KEY_BACKSPACE]
	match estado:
		"slots":
			if k in [KEY_A, KEY_LEFT]:
				sel = posmod(sel - 1, caminhos.size())
			elif k in [KEY_D, KEY_RIGHT]:
				sel = posmod(sel + 1, caminhos.size())
			elif volta:
				fechar()
			elif confirma:
				if vazio(sel):
					novo.emit(sel + 1)
				else:
					estado = "acao"
					acao = 0
		"acao":
			if k in [KEY_W, KEY_UP, KEY_S, KEY_DOWN, KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
				acao = 1 - acao
			elif volta:
				estado = "slots"
			elif confirma:
				if acao == 0:
					continuar.emit(sel + 1)
				else:
					estado = "confirmar"
		"confirmar":
			if volta:
				estado = "acao"
			elif confirma:
				Salvar.apagar(String(caminhos[sel]))
				recarregar()
				estado = "slots"


func fechar() -> void:
	fechado.emit()
	queue_free()


func _desenhar_tela(c: CanvasItem) -> void:
	txt(c, "berylium_48", Vector2(0, 110.0), "JOGAR", GOLD, HORIZONTAL_ALIGNMENT_CENTER, VP.x)
	txt(c, "adys_18", Vector2(0, 150.0), "Escolha um slot", Color(TEAL, 0.9), HORIZONTAL_ALIGNMENT_CENTER, VP.x)
	for i in caminhos.size():
		_cartao(c, i)
	var dica := "A / D escolhem  •  Enter confirma  •  Esc volta"
	match estado:
		"acao":
			dica = "W / S escolhem  •  Enter confirma  •  Esc volta"
		"confirmar":
			dica = "Enter apaga de vez  •  Esc cancela"
	txt(c, "adys_12", Vector2(0, TOPO + CARTAO.y + 56.0), dica, Color(0.75, 0.82, 0.84), HORIZONTAL_ALIGNMENT_CENTER, VP.x)


func _cartao(c: CanvasItem, i: int) -> void:
	var r := Rect2(Vector2(VP.x * 0.5 - PASSO * 1.5 + 15.0 + PASSO * float(i) - 15.0, TOPO), CARTAO)
	var aqui := i == sel
	caixa(c, "box_collector", r, 10, Color(1, 1, 1, 0.98 if aqui else 0.7))
	if aqui:
		var pulso := 0.6 + 0.4 * sin(t * 6.0)
		c.draw_rect(r.grow(5.0), Color(GOLD, 0.25 * pulso), false, 6.0)
		c.draw_rect(r.grow(2.0), GOLD, false, 2.0)
	var cor := Color.WHITE if aqui else Color(0.8, 0.85, 0.88)
	txt(c, "berylium_27", Vector2(r.position.x, r.position.y + 52.0), "SLOT %d" % (i + 1), GOLD if aqui else Color(GOLD, 0.7), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if vazio(i):
		txt(c, "dosis_27", Vector2(r.position.x, r.position.y + 160.0), "VAZIO", Color(0.55, 0.6, 0.65), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		txt(c, "adys_12", Vector2(r.position.x, r.position.y + 200.0), "Enter começa um jogo novo,", Color(0.7, 0.75, 0.78), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		txt(c, "adys_12", Vector2(r.position.x, r.position.y + 218.0), "com a abertura", Color(0.7, 0.75, 0.78), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		return
	var d := Salvar.resumo(_dados[i], salas, total_missoes)
	txt(c, "dosis_18", Vector2(r.position.x, r.position.y + 108.0), String(d["sala"]), cor, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(c, "adys_12", Vector2(r.position.x, r.position.y + 132.0), String(d["andar"]).to_upper(), TEAL, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var barra := Rect2(r.position.x + 36.0, r.position.y + 156.0, r.size.x - 72.0, 14.0)
	c.draw_rect(barra, Color(0.04, 0.07, 0.1))
	c.draw_rect(Rect2(barra.position, Vector2(barra.size.x * float(d["missoes"]) / float(maxi(int(d["total"]), 1)), barra.size.y)), GOLD)
	c.draw_rect(barra, Color(TEAL, 0.5), false, 1.0)
	txt(c, "adys_12", Vector2(r.position.x, r.position.y + 192.0), "%d de %d missões" % [int(d["missoes"]), int(d["total"])], cor, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(c, "adys_12", Vector2(r.position.x, r.position.y + 212.0), String(d["quando"]), Color(0.7, 0.75, 0.78), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if aqui and estado != "slots":
		var acoes := ["Continuar", "Apagar"]
		if estado == "confirmar":
			txt(c, "adys_18", Vector2(r.position.x, r.position.y + 262.0), "Apagar este slot?", VERMELHO, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			txt(c, "adys_12", Vector2(r.position.x, r.position.y + 286.0), "Não dá para desfazer.", Color(1.0, 0.8, 0.7), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			return
		for a in 2:
			var b := Rect2(r.position.x + 24.0 + float(a) * 150.0, r.position.y + 246.0, 132.0, 40.0)
			if a == acao:
				caixa(c, "box_select", b.grow(2.0), 6)
			else:
				c.draw_rect(b, Color(0.05, 0.08, 0.1, 0.7))
			txt(c, "dosis_18", b.position + Vector2(0.0, 27.0), acoes[a], Color.WHITE if a == acao else Color(0.8, 0.85, 0.88), HORIZONTAL_ALIGNMENT_CENTER, b.size.x)
	elif aqui:
		txt(c, "adys_12", Vector2(r.position.x, r.position.y + 270.0), "Enter: continuar ou apagar", Color(0.75, 0.82, 0.84), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
