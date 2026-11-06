extends "res://scripts/subsolo/tarefas/tarefa_base.gd"
## Chaves: cinco chaves em linha; cada toque inverte a chave e as vizinhas. Ligar todas. 12 toques reiniciam.

const BG := Color("0f1a1e")
const PAINEL := Color("16262c")
const TEXTO := Color("e6f1f2")
const CIANO := Color("73ebf2")
const OURO := Color("ffd163")
const VERDE := Color("73e699")
const VERM := Color("ff736b")

const N := 5
const MAX_TOQUES := 12

var ligadas: Array = []
var inicial: Array = []
var receita: Array = []   ## os toques usados para embaralhar (a solução existe por construção)
var toques := 0
var reinicios := 0
var foco := 0
var _antes := false


func titulo() -> String:
	return "Quadro do nobreak"


func instrucao() -> String:
	return "Ligue as 5 chaves: cada toque inverte a chave e as vizinhas."


func tempo_limite() -> float:
	return 45.0


func _iniciar() -> void:
	aprendizado = "Continuidade do negócio: nobreak e planos BCP/DRP mantêm o serviço de pé quando a energia cai."
	receita = []
	while true:
		ligadas = [true, true, true, true, true]
		receita = []
		var n: int = rng.randi_range(4, 6)
		for _k in n:
			var i: int = rng.randi_range(0, N - 1)
			_inverter(ligadas, i)
			receita.append(i)
		if not _todas(ligadas):
			break
	inicial = ligadas.duplicate()
	toques = 0
	reinicios = 0
	foco = 0
	_antes = false
	mensagem = "Ligue todas as chaves"


func _inverter(a: Array, i: int) -> void:
	for j in [i - 1, i, i + 1]:
		if j >= 0 and j < N:
			a[j] = not a[j]


func _todas(a: Array) -> bool:
	for v in a:
		if not v:
			return false
	return true


func tocar(i: int) -> void:
	if estado != "jogando" or i < 0 or i >= N:
		return
	_inverter(ligadas, i)
	toques += 1
	foco = i
	if _todas(ligadas):
		vencer()
		mensagem = "Quadro todo ligado"
	elif toques >= MAX_TOQUES:
		ligadas = inicial.duplicate()
		toques = 0
		reinicios += 1
		mensagem = "12 toques: quadro reiniciado"
	else:
		mensagem = "Toques: %d/%d" % [toques, MAX_TOQUES]


func _rect(i: int) -> Rect2:
	return Rect2(55.0 + 112.0 * float(i), 130.0, 80.0, 140.0)


func _mouse(pos: Vector2, pressionado: bool, _movimento: bool) -> void:
	if pressionado and not _antes:
		for i in N:
			if _rect(i).has_point(pos):
				tocar(i)
				break
	_antes = pressionado


func _tecla(codigo: int) -> void:
	match codigo:
		KEY_LEFT, KEY_A:
			foco = (foco + N - 1) % N
		KEY_RIGHT, KEY_D:
			foco = (foco + 1) % N
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			tocar(foco)


## Solução mais curta: testa os 32 subconjuntos de toques (a ordem não importa).
func resolver_para_teste() -> void:
	var melhor := -1
	var melhor_n := 99
	for mascara in 32:
		var copia: Array = ligadas.duplicate()
		var n := 0
		for i in N:
			if mascara & (1 << i):
				_inverter(copia, i)
				n += 1
		if _todas(copia) and n < melhor_n:
			melhor = mascara
			melhor_n = n
	for i in N:
		if melhor >= 0 and (melhor & (1 << i)):
			tocar(i)


func _txt(c: CanvasItem, f: Font, tam: int, p: Vector2, s: String, cor: Color, larg: float = -1.0) -> void:
	var al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER if larg > 0.0 else HORIZONTAL_ALIGNMENT_LEFT
	c.draw_string(f, p, s, al, larg, tam, cor)


func desenhar(c: CanvasItem, f: Font, tam: int) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, AREA), BG)
	c.draw_rect(Rect2(8, 8, AREA.x - 16, AREA.y - 16), PAINEL)
	var n_on := 0
	for v in ligadas:
		if v:
			n_on += 1
	_txt(c, f, tam, Vector2(24, 44), "Ligadas: %d/%d" % [n_on, N], VERDE if n_on == N else TEXTO)
	_txt(c, f, tam, Vector2(AREA.x - 184, 44), "Toques: %d/%d" % [toques, MAX_TOQUES], VERM if toques >= 9 else TEXTO, 160.0)
	c.draw_line(_rect(0).get_center(), _rect(N - 1).get_center(), Color("3a4f55"), 4.0)
	for i in N:
		var r := _rect(i)
		var on: bool = ligadas[i]
		c.draw_rect(r, Color("22383f"))
		c.draw_rect(r, VERDE if on else VERM, false, 3.0)
		var topo := r.position.y + 14.0 if on else r.position.y + 70.0
		c.draw_rect(Rect2(r.position.x + 18.0, topo, 44.0, 56.0), VERDE if on else VERM)
		c.draw_rect(Rect2(r.position.x + 18.0, topo, 44.0, 56.0), TEXTO, false, 1.0)
		_txt(c, f, tam - 2, Vector2(r.position.x, r.end.y + 22.0), "Linha %d" % (i + 1), TEXTO, r.size.x)
		_txt(c, f, tam - 4, Vector2(r.position.x, r.position.y - 8.0), "LIG" if on else "DESL", VERDE if on else VERM, r.size.x)
		if foco == i and estado == "jogando":
			c.draw_rect(r.grow(6.0), OURO, false, 3.0)
	var cm: Color = VERDE if estado == "vitoria" else (VERM if estado == "falha" else TEXTO)
	_txt(c, f, tam, Vector2(20, 378), mensagem, cm, AREA.x - 40.0)
