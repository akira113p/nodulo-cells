extends "res://scripts/subsolo/tarefas/tarefa_base.gd"
## Filtro: liberar as duas travas, jogar o filtro sujo no lixo e encaixar o novo. Não há falha, só ordem.

const BG := Color("0f1a1e")
const PAINEL := Color("16262c")
const TEXTO := Color("e6f1f2")
const CIANO := Color("73ebf2")
const OURO := Color("ffd163")
const VERDE := Color("73e699")
const VERM := Color("ff736b")

const SLOT := Rect2(245, 100, 150, 110)
const TRAVA_E := Rect2(205, 120, 28, 70)
const TRAVA_D := Rect2(407, 120, 28, 70)
const LIXO := Rect2(480, 250, 120, 100)
const PRATELEIRA := Rect2(40, 250, 150, 100)

var travas: Array = [false, false]   ## true = liberada
var sujo := 0     ## 0 = no rack, 1 = no lixo
var novo := 0     ## 0 = na prateleira, 1 = encaixado
var foco := 0
var arrastando := -1
var arrasto_pos := Vector2.ZERO
var press_pos := Vector2.ZERO
var arrasto_off := Vector2.ZERO
var _antes := false


func titulo() -> String:
	return "Trocar o filtro"


func instrucao() -> String:
	return "Solte as travas, descarte o filtro sujo e encaixe o novo."


func tempo_limite() -> float:
	return 40.0


func _iniciar() -> void:
	aprendizado = "Manutenção preventiva protege a disponibilidade: filtro sujo superaquece o rack e derruba o serviço."
	travas = [false, false]
	sujo = 0
	novo = 0
	foco = 0
	arrastando = -1
	_antes = false
	mensagem = "Comece pelas travas"


func _travas_ok() -> bool:
	return travas[0] and travas[1]


func ativar(i: int) -> void:
	if estado != "jogando":
		return
	match i:
		0, 1:
			if travas[i]:
				mensagem = "Trava já liberada"
			else:
				travas[i] = true
				mensagem = "Trava liberada" if not _travas_ok() else "Travas liberadas: retire o filtro sujo"
		2:
			if sujo == 1:
				mensagem = "Filtro sujo já descartado"
			elif not _travas_ok():
				mensagem = "Libere as duas travas primeiro"
			else:
				sujo = 1
				mensagem = "Filtro sujo no lixo: encaixe o novo"
		3:
			if novo == 1:
				mensagem = "Filtro novo já encaixado"
			elif sujo == 0:
				mensagem = "Retire o filtro sujo antes"
			else:
				novo = 1
				vencer()
				mensagem = "Filtro novo encaixado"


func _rect_item(i: int) -> Rect2:
	match i:
		0:
			return TRAVA_E
		1:
			return TRAVA_D
		2:
			return SLOT if sujo == 0 else Rect2()
		_:
			return PRATELEIRA if novo == 0 else Rect2()


func _mouse(pos: Vector2, pressionado: bool, _movimento: bool) -> void:
	if pressionado:
		if not _antes:
			arrastando = -1
			for i in [2, 3, 0, 1]:
				if _rect_item(i).grow(4.0).has_point(pos):
					arrastando = i
					press_pos = pos
					arrasto_off = pos - _rect_item(i).position
					foco = i
					break
		if arrastando >= 0:
			arrasto_pos = pos
	else:
		if _antes and arrastando >= 0:
			var i := arrastando
			arrastando = -1
			var moveu := pos.distance_to(press_pos) > 8.0
			if i <= 1 or not moveu:
				ativar(i)
			elif i == 2:
				if not _travas_ok() or LIXO.has_point(pos):
					ativar(2)
				else:
					mensagem = "Solte o filtro sujo no lixo"
			else:
				if SLOT.grow(10.0).has_point(pos) or sujo == 0:
					ativar(3)
				else:
					mensagem = "Solte o filtro novo no rack"
	_antes = pressionado


func _tecla(codigo: int) -> void:
	match codigo:
		KEY_LEFT, KEY_A:
			foco = (foco + 3) % 4
		KEY_RIGHT, KEY_D:
			foco = (foco + 1) % 4
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			ativar(foco)


func resolver_para_teste() -> void:
	ativar(0)
	ativar(1)
	ativar(2)
	ativar(3)


func _txt(c: CanvasItem, f: Font, tam: int, p: Vector2, s: String, cor: Color, larg: float = -1.0) -> void:
	var al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER if larg > 0.0 else HORIZONTAL_ALIGNMENT_LEFT
	c.draw_string(f, p, s, al, larg, tam, cor)


func _filtro(c: CanvasItem, r: Rect2, limpo: bool) -> void:
	c.draw_rect(r, Color("3d4f55") if limpo else Color("5b4a3a"))
	var cor: Color = CIANO if limpo else Color("2e241b")
	for k in 7:
		var x := r.position.x + 12.0 + (r.size.x - 24.0) * float(k) / 6.0
		c.draw_line(Vector2(x, r.position.y + 8.0), Vector2(x, r.end.y - 8.0), cor, 3.0)
	if not limpo:
		for k in 9:
			c.draw_circle(Vector2(r.position.x + 14.0 + float((k * 37) % 120), r.position.y + 12.0 + float((k * 23) % 84)), 4.0, Color("7a6650"))
	c.draw_rect(r, CIANO if limpo else Color("8c7a64"), false, 3.0)


func desenhar(c: CanvasItem, f: Font, tam: int) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, AREA), BG)
	c.draw_rect(Rect2(8, 8, AREA.x - 16, AREA.y - 16), PAINEL)
	# rack e slot
	c.draw_rect(Rect2(190, 84, 260, 142), Color("22383f"))
	c.draw_rect(SLOT, BG)
	c.draw_rect(SLOT, Color("3a4f55"), false, 2.0)
	if sujo == 0 and arrastando != 2:
		_filtro(c, SLOT, false)
	elif sujo == 0 and arrastando == 2 and not _travas_ok():
		_filtro(c, SLOT, false)
	if novo == 1:
		_filtro(c, SLOT, true)
	for i in 2:
		var r: Rect2 = _rect_item(i)
		c.draw_rect(r, Color(VERDE, 0.3) if travas[i] else Color(VERM, 0.3))
		c.draw_rect(r, VERDE if travas[i] else VERM, false, 3.0)
		_txt(c, f, tam - 4, Vector2(r.position.x - 10.0, r.end.y + 16.0), "Aberta" if travas[i] else "Trava", TEXTO, r.size.x + 20.0)
	# lixo
	c.draw_rect(LIXO, BG)
	c.draw_rect(LIXO, VERM if sujo == 0 else VERDE, false, 2.0)
	_txt(c, f, tam, Vector2(LIXO.position.x, LIXO.end.y - 8.0), "Lixo", TEXTO, LIXO.size.x)
	if sujo == 1:
		_filtro(c, Rect2(LIXO.position + Vector2(22, 22), Vector2(76, 50)), false)
	# prateleira
	c.draw_rect(PRATELEIRA, BG)
	c.draw_rect(PRATELEIRA, CIANO, false, 1.0)
	_txt(c, f, tam - 2, Vector2(PRATELEIRA.position.x, PRATELEIRA.position.y - 6.0), "Filtro novo", TEXTO, PRATELEIRA.size.x)
	if novo == 0 and arrastando != 3:
		_filtro(c, Rect2(PRATELEIRA.position + Vector2(0, 0), Vector2(150, 100)).grow(-6.0), true)
	# arrastado
	if arrastando >= 2 and arrasto_pos.distance_to(press_pos) > 8.0 and (arrastando == 3 or _travas_ok()):
		var tam_f := SLOT.size if arrastando == 2 else PRATELEIRA.size - Vector2(12, 12)
		_filtro(c, Rect2(arrasto_pos - arrasto_off * 0.5, tam_f), arrastando == 3)
	# foco do teclado
	var rf: Rect2 = _rect_item(foco)
	if rf.size != Vector2.ZERO and estado == "jogando":
		c.draw_rect(rf.grow(6.0), OURO, false, 3.0)
	var cm: Color = VERDE if estado == "vitoria" else (VERM if estado == "falha" else TEXTO)
	_txt(c, f, tam, Vector2(20, 378), mensagem, cm, AREA.x - 40.0)
