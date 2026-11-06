extends "res://scripts/subsolo/tarefas/tarefa_base.gd"
## Crachá: passar o cartão pela fenda em ritmo certo (0,55 a 1,10 s). Sem limite de tentativas.

const BG := Color("0f1a1e")
const PAINEL := Color("16262c")
const TEXTO := Color("e6f1f2")
const CIANO := Color("73ebf2")
const OURO := Color("ffd163")
const VERDE := Color("73e699")
const VERM := Color("ff736b")

const CX0 := 100.0       ## centro do cartão na largada
const CX1 := 540.0       ## centro do cartão no fim do curso
const ENTRADA := 240.0   ## o cartão entra na fenda
const SAIDA := 530.0     ## o cartão sai da fenda
const CARD_Y := 190.0
const MIN_PASSADA := 0.55
const MAX_PASSADA := 1.10
const PASSO_TECLA := 88.0

var cx := CX0
var arrastando := false
var offset := 0.0
var t_in := -1.0
var toques := 0
var tentativas := 0
var ultima_duracao := -1.0
var _antes := false


func titulo() -> String:
	return "Passar o crachá"


func instrucao() -> String:
	return "Passe o cartão pela fenda, nem rápido nem devagar."


func tempo_limite() -> float:
	return 30.0


func _iniciar() -> void:
	aprendizado = "O crachá é pessoal: nunca empreste e barre quem tenta entrar de carona na porta."
	cx = CX0
	arrastando = false
	t_in = -1.0
	toques = 0
	tentativas = 0
	ultima_duracao = -1.0
	_antes = false
	mensagem = "Passe o cartão"


func _mover(novo: float) -> void:
	cx = clampf(novo, CX0, CX1)
	if cx < ENTRADA:
		t_in = -1.0
	elif t_in < 0.0:
		t_in = tempo
	if cx >= SAIDA and t_in >= 0.0:
		_avaliar(tempo - t_in)


func _avaliar(dur: float) -> void:
	tentativas += 1
	ultima_duracao = dur
	if dur < MIN_PASSADA:
		mensagem = "Rápido demais"
		_devolver()
	elif dur > MAX_PASSADA:
		mensagem = "Devagar demais"
		_devolver()
	else:
		vencer()
		mensagem = "Acesso liberado"


func _devolver() -> void:
	cx = CX0
	t_in = -1.0
	arrastando = false
	toques = 0


func _mouse(pos: Vector2, pressionado: bool, _movimento: bool) -> void:
	if pressionado:
		if not _antes:
			if Rect2(cx - 50.0, CARD_Y - 31.0, 100.0, 62.0).grow(8.0).has_point(pos):
				arrastando = true
				offset = cx - pos.x
		if arrastando:
			_mover(pos.x + offset)
	else:
		if _antes and arrastando:
			_devolver()
			mensagem = "Passe o cartão até o fim"
	_antes = pressionado


func _tecla(codigo: int) -> void:
	if codigo == KEY_RIGHT or codigo == KEY_D:
		toques += 1
		_mover(CX0 + float(toques) * PASSO_TECLA)


func resolver_para_teste() -> void:
	_devolver()
	for k in 5:
		_tecla(KEY_RIGHT)
		if estado != "jogando":
			return
		atualizar(0.3)


func _txt(c: CanvasItem, f: Font, tam: int, p: Vector2, s: String, cor: Color, larg: float = -1.0) -> void:
	var al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER if larg > 0.0 else HORIZONTAL_ALIGNMENT_LEFT
	c.draw_string(f, p, s, al, larg, tam, cor)


func desenhar(c: CanvasItem, f: Font, tam: int) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, AREA), BG)
	c.draw_rect(Rect2(8, 8, AREA.x - 16, AREA.y - 16), PAINEL)
	# leitor
	c.draw_rect(Rect2(190, 120, 380, 140), Color("22383f"))
	c.draw_rect(Rect2(190, 120, 380, 140), CIANO, false, 2.0)
	c.draw_rect(Rect2(ENTRADA - 10.0, CARD_Y - 6.0, SAIDA - ENTRADA + 20.0, 12.0), BG)
	var luz: Color = VERDE if estado == "vitoria" else (OURO if t_in >= 0.0 else Color("3a4f55"))
	c.draw_circle(Vector2(540, 140), 7.0, luz)
	_txt(c, f, tam - 2, Vector2(200, 142), "LEITOR", CIANO)
	# cartão
	var r := Rect2(cx - 50.0, CARD_Y - 31.0, 100.0, 62.0)
	c.draw_rect(r, Color("2d6a73"))
	c.draw_rect(r, OURO if arrastando else TEXTO, false, 2.0)
	c.draw_rect(Rect2(r.position.x + 8.0, r.position.y + 10.0, 22.0, 26.0), Color("e6f1f2"))
	c.draw_rect(Rect2(r.position.x, r.position.y + 44.0, 100.0, 7.0), OURO)
	_txt(c, f, tam - 6, Vector2(r.position.x + 36.0, r.position.y + 22.0), "ESTAGIÁRIO", TEXTO)
	# medidor da passada
	var gx := 120.0
	var gw := 400.0
	var esc := 1.8
	c.draw_rect(Rect2(gx, 310, gw, 16), BG)
	c.draw_rect(Rect2(gx + gw * MIN_PASSADA / esc, 310, gw * (MAX_PASSADA - MIN_PASSADA) / esc, 16), Color(VERDE, 0.5))
	c.draw_rect(Rect2(gx, 310, gw, 16), TEXTO, false, 1.0)
	var vivo := -1.0
	if t_in >= 0.0 and estado == "jogando":
		vivo = tempo - t_in
	elif ultima_duracao >= 0.0:
		vivo = ultima_duracao
	if vivo >= 0.0:
		var mx := gx + gw * minf(vivo, esc) / esc
		c.draw_rect(Rect2(mx - 2.0, 304, 4, 28), OURO)
	_txt(c, f, tam - 2, Vector2(gx, 348), "Ideal: 0,55 a 1,10 s", TEXTO)
	if ultima_duracao >= 0.0:
		_txt(c, f, tam - 2, Vector2(gx + 200.0, 348), ("Passada: %.2f s" % ultima_duracao).replace(".", ","), OURO, 200.0)
	for k in 5:
		c.draw_circle(Vector2(290 + 15 * k, 285), 4.0, OURO if k < toques else Color("3a4f55"))
	var cm: Color = VERDE if estado == "vitoria" else (VERM if estado == "falha" or mensagem.ends_with("demais") else TEXTO)
	_txt(c, f, tam, Vector2(20, 378), mensagem, cm, AREA.x - 40.0)
