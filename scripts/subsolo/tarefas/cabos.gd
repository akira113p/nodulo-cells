extends "res://scripts/subsolo/tarefas/tarefa_base.gd"
## Cabos: ligar cada cabo à porta da mesma cor. Três erros embaralham as portas ainda livres.

const BG := Color("0f1a1e")
const PAINEL := Color("16262c")
const TEXTO := Color("e6f1f2")
const CIANO := Color("73ebf2")
const OURO := Color("ffd163")
const VERDE := Color("73e699")
const VERM := Color("ff736b")

const CORES: Array[Color] = [Color("6ba8ff"), Color("ff8fd0"), Color("ff9a4d"), Color("b58cff")]
const NOMES: Array[String] = ["Azul", "Rosa", "Laranja", "Lilás"]
const ATIVOS: Array[String] = ["SRV-01", "SW-CORE", "FW-EDGE", "NAS-02"]
const PLUG_X := 150.0
const PORTA_X := 520.0
const Y0 := 100.0
const DY := 76.0

var portas: Array = []     ## posição da porta (de cima para baixo) -> cor que ela aceita
var ligados: Array = []    ## por cor: já ligado?
var erros := 0
var embaralhadas := 0
var sel_cabo := 0
var sel_porta := 0
var modo_porta := false
var arrastando := -1
var arrasto_pos := Vector2.ZERO
var _antes := false


func titulo() -> String:
	return "Ligar os cabos"


func instrucao() -> String:
	return "Arraste cada cabo até a porta da mesma cor."


func tempo_limite() -> float:
	return 40.0


func _iniciar() -> void:
	aprendizado = "Todo ativo precisa de etiqueta e identificação: sem inventário não há como protegê-lo (ISO 27001)."
	portas = [0, 1, 2, 3]
	_misturar(portas)
	while portas == [0, 1, 2, 3]:
		_misturar(portas)
	ligados = [false, false, false, false]
	erros = 0
	embaralhadas = 0
	sel_cabo = 0
	sel_porta = 0
	modo_porta = false
	arrastando = -1
	_antes = false
	mensagem = "Ligue os 4 ativos"


func _misturar(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = a[i]
		a[i] = a[j]
		a[j] = tmp


func _embaralhar() -> void:
	var slots: Array = []
	var cores: Array = []
	for s in 4:
		var cor: int = portas[s]
		if not ligados[cor]:
			slots.append(s)
			cores.append(cor)
	if slots.size() < 2:
		return
	var antiga: Array = cores.duplicate()
	_misturar(cores)
	if cores == antiga:
		cores.push_back(cores.pop_front())
	for k in slots.size():
		var s: int = slots[k]
		portas[s] = cores[k]


func _y(i: int) -> float:
	return Y0 + DY * float(i)


func _total_ligados() -> int:
	var n := 0
	for i in 4:
		if ligados[i]:
			n += 1
	return n


func ligar(cabo: int, slot: int) -> void:
	if estado != "jogando" or cabo < 0 or cabo > 3 or slot < 0 or slot > 3:
		return
	if ligados[cabo]:
		return
	var cor: int = portas[slot]
	if ligados[cor]:
		mensagem = "Porta já ocupada"
		return
	if cor == cabo:
		ligados[cabo] = true
		mensagem = "%s ligado" % ATIVOS[cabo]
		if _total_ligados() == 4:
			vencer()
			mensagem = "Todos os ativos identificados"
		else:
			sel_cabo = _proximo_cabo(1)
	else:
		erros += 1
		mensagem = "Porta errada (%d/3)" % erros
		if erros >= 3:
			erros = 0
			embaralhadas += 1
			_embaralhar()
			mensagem = "Três erros: portas embaralhadas"


func _proximo_cabo(dir: int) -> int:
	var i := sel_cabo
	for _k in 4:
		i = (i + dir + 4) % 4
		if not ligados[i]:
			return i
	return sel_cabo


func _slot_em(pos: Vector2) -> int:
	for i in 4:
		if Rect2(PORTA_X - 30.0, _y(i) - 30.0, 130.0, 60.0).has_point(pos):
			return i
	return -1


func _mouse(pos: Vector2, pressionado: bool, _movimento: bool) -> void:
	if pressionado:
		if not _antes:
			arrastando = -1
			for i in 4:
				if not ligados[i] and pos.distance_to(Vector2(PLUG_X, _y(i))) <= 28.0:
					arrastando = i
					sel_cabo = i
		if arrastando >= 0:
			arrasto_pos = pos
	else:
		if _antes and arrastando >= 0:
			var a := arrastando
			arrastando = -1
			var slot := _slot_em(pos)
			if slot >= 0:
				ligar(a, slot)
			else:
				mensagem = "Solte o cabo sobre uma porta"
	_antes = pressionado


func _tecla(codigo: int) -> void:
	match codigo:
		KEY_UP, KEY_W:
			if modo_porta:
				sel_porta = (sel_porta + 3) % 4
			else:
				sel_cabo = _proximo_cabo(-1)
		KEY_DOWN, KEY_S:
			if modo_porta:
				sel_porta = (sel_porta + 1) % 4
			else:
				sel_cabo = _proximo_cabo(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not modo_porta:
				if not ligados[sel_cabo]:
					modo_porta = true
					mensagem = "Escolha a porta e tecle Enter"
			else:
				modo_porta = false
				ligar(sel_cabo, sel_porta)
		KEY_ESCAPE:
			modo_porta = false


func resolver_para_teste() -> void:
	for cabo in 4:
		ligar(cabo, portas.find(cabo))


# --- desenho ---
func _txt(c: CanvasItem, f: Font, tam: int, p: Vector2, s: String, cor: Color, larg: float = -1.0) -> void:
	var al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER if larg > 0.0 else HORIZONTAL_ALIGNMENT_LEFT
	c.draw_string(f, p, s, al, larg, tam, cor)


func desenhar(c: CanvasItem, f: Font, tam: int) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, AREA), BG)
	c.draw_rect(Rect2(8, 8, AREA.x - 16, AREA.y - 16), PAINEL)
	_txt(c, f, tam, Vector2(24, 40), "Erros: %d/3" % erros, VERM if erros > 0 else TEXTO)
	_txt(c, f, tam, Vector2(AREA.x - 164, 40), "Ligados: %d/4" % _total_ligados(), TEXTO, 140.0)
	for i in 4:
		var y := _y(i)
		var cor: Color = CORES[i]
		var fim := Vector2(PLUG_X, y)
		if ligados[i]:
			fim = Vector2(PORTA_X, _y(portas.find(i)))
		elif arrastando == i:
			fim = arrasto_pos
		c.draw_line(Vector2(112, y), fim, cor, 6.0)
		c.draw_circle(fim, 13.0, cor)
		if sel_cabo == i and not ligados[i] and arrastando < 0:
			c.draw_arc(fim, 18.0, 0.0, TAU, 28, OURO, 3.0)
		c.draw_rect(Rect2(28, y - 24, 84, 48), BG)
		c.draw_rect(Rect2(28, y - 24, 84, 48), VERDE if ligados[i] else cor, false, 2.0)
		_txt(c, f, tam - 2, Vector2(28, y + 5), ATIVOS[i], TEXTO, 84.0)
	for s in 4:
		var y := _y(s)
		var cor_p: int = portas[s]
		var cor: Color = CORES[cor_p]
		var r := Rect2(PORTA_X, y - 26.0, 90.0, 52.0)
		c.draw_rect(r, BG)
		if ligados[cor_p]:
			c.draw_rect(r, Color(VERDE, 0.25))
		c.draw_rect(r, cor, false, 3.0)
		c.draw_rect(Rect2(r.position.x, y - 26.0, 8.0, 52.0), cor)
		_txt(c, f, tam - 2, Vector2(r.position.x + 8.0, y + 5.0), NOMES[cor_p], TEXTO, 82.0)
		if modo_porta and sel_porta == s:
			c.draw_rect(r.grow(5.0), OURO, false, 3.0)
	var cm: Color = VERDE if estado == "vitoria" else (VERM if estado == "falha" else TEXTO)
	_txt(c, f, tam, Vector2(20, 378), mensagem, cm, AREA.x - 40.0)
