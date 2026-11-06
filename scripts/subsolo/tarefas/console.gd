extends "res://scripts/subsolo/tarefas/tarefa_base.gd"
## Console: clicar de 1 a 12 em ordem numa grade 4x3 embaralhada. Erro zera; 14 s e reinicia.

const BG := Color("0f1a1e")
const PAINEL := Color("16262c")
const TEXTO := Color("e6f1f2")
const CIANO := Color("73ebf2")
const OURO := Color("ffd163")
const VERDE := Color("73e699")
const VERM := Color("ff736b")

const COLS := 4
const LINS := 3
const TOTAL := 12

var grade: Array = []    ## número em cada célula (linha a linha)
var proximo := 1
var zeradas := 0
var foco := 0
var flash_erro := 0.0
var _antes := false


func titulo() -> String:
	return "Console de acesso"


func instrucao() -> String:
	return "Clique de 1 a 12 em ordem; um erro zera a contagem."


func tempo_limite() -> float:
	return 14.0


func _iniciar() -> void:
	aprendizado = "MFA: o código vale uma vez só e vence logo; nunca repita nem compartilhe o código de verificação."
	grade = []
	for n in range(1, TOTAL + 1):
		grade.append(n)
	for i in range(TOTAL - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = grade[i]
		grade[i] = grade[j]
		grade[j] = tmp
	proximo = 1
	zeradas = 0
	foco = grade.find(1)
	flash_erro = 0.0
	_antes = false
	mensagem = "Comece pelo 1"


func _atualizar(delta: float) -> void:
	flash_erro = maxf(0.0, flash_erro - delta)


func escolher(idx: int) -> void:
	if estado != "jogando" or idx < 0 or idx >= TOTAL:
		return
	var n: int = grade[idx]
	if n < proximo:
		mensagem = "Esse código já foi usado (vale uma vez)"
	elif n == proximo:
		mensagem = "Código %d aceito" % n
		proximo += 1
		if proximo > TOTAL:
			vencer()
			mensagem = "Acesso autorizado"
	else:
		proximo = 1
		zeradas += 1
		flash_erro = 0.6
		mensagem = "Código fora de ordem: recomece do 1"


func _rect(i: int) -> Rect2:
	return Rect2(60.0 + 130.0 * float(i % COLS), 84.0 + 92.0 * float(i / COLS), 120.0, 80.0)


func _mouse(pos: Vector2, pressionado: bool, _movimento: bool) -> void:
	if pressionado and not _antes:
		for i in TOTAL:
			if _rect(i).has_point(pos):
				foco = i
				escolher(i)
				break
	_antes = pressionado


func _tecla(codigo: int) -> void:
	var col := foco % COLS
	var lin := foco / COLS
	match codigo:
		KEY_LEFT, KEY_A:
			col = (col + COLS - 1) % COLS
		KEY_RIGHT, KEY_D:
			col = (col + 1) % COLS
		KEY_UP, KEY_W:
			lin = (lin + LINS - 1) % LINS
		KEY_DOWN, KEY_S:
			lin = (lin + 1) % LINS
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			escolher(foco)
			return
		_:
			return
	foco = lin * COLS + col


func resolver_para_teste() -> void:
	for n in range(1, TOTAL + 1):
		escolher(grade.find(n))


func _txt(c: CanvasItem, f: Font, tam: int, p: Vector2, s: String, cor: Color, larg: float = -1.0) -> void:
	var al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER if larg > 0.0 else HORIZONTAL_ALIGNMENT_LEFT
	c.draw_string(f, p, s, al, larg, tam, cor)


func desenhar(c: CanvasItem, f: Font, tam: int) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, AREA), BG)
	c.draw_rect(Rect2(8, 8, AREA.x - 16, AREA.y - 16), PAINEL)
	_txt(c, f, tam, Vector2(24, 44), "Próximo código: %d" % mini(proximo, TOTAL), OURO)
	var restante := maxf(0.0, tempo_limite() - tempo)
	_txt(c, f, tam, Vector2(AREA.x - 184, 44), "Tempo: %d s" % int(ceil(restante)), VERM if restante < 4.0 else TEXTO, 160.0)
	for i in TOTAL:
		var r := _rect(i)
		var n: int = grade[i]
		var feito := n < proximo
		var fundo: Color = Color(VERDE, 0.2) if feito else Color("22383f")
		if flash_erro > 0.0:
			fundo = Color(VERM, 0.3)
		c.draw_rect(r, fundo)
		c.draw_rect(r, VERDE if feito else CIANO, false, 2.0)
		_txt(c, f, tam + 12, Vector2(r.position.x, r.position.y + 50.0), str(n), VERDE if feito else TEXTO, r.size.x)
		if foco == i and estado == "jogando":
			c.draw_rect(r.grow(5.0), OURO, false, 3.0)
	var cm: Color = VERDE if estado == "vitoria" else (VERM if estado == "falha" or flash_erro > 0.0 else TEXTO)
	_txt(c, f, tam, Vector2(20, 378), mensagem, cm, AREA.x - 40.0)
