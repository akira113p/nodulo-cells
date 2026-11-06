extends "res://scripts/subsolo/tarefas/tarefa_base.gd"
## Servidor: repetir a sequência de 5 LEDs. Um erro repete a mesma sequência uma vez; o segundo sorteia outra.

const BG := Color("0f1a1e")
const PAINEL := Color("16262c")
const TEXTO := Color("e6f1f2")
const CIANO := Color("73ebf2")
const OURO := Color("ffd163")
const VERDE := Color("73e699")
const VERM := Color("ff736b")

const LEDS: Array[Color] = [Color("73ebf2"), Color("73e699"), Color("ffd163"), Color("ff736b")]
const TAMANHO := 5
const PASSO := 0.85
const ACESO := 0.55
const ATRASO := 0.6
const RAIO := 44.0

var sequencia: Array = []
var fase := "demo"        ## demo | entrada
var t_demo := -ATRASO
var entrada_i := 0
var erros_seq := 0
var novas := 0
var aceso := -1
var flash := -1
var flash_t := 0.0
var _antes := false


func titulo() -> String:
	return "Rack do servidor"


func instrucao() -> String:
	return "Observe os LEDs e repita a sequência (clique ou teclas 1 a 4)."


func tempo_limite() -> float:
	return 60.0


func _iniciar() -> void:
	aprendizado = "Mudança em produção só por roteiro e com registro: improvisar no servidor derruba o serviço."
	sequencia = []
	_sortear()
	erros_seq = 0
	novas = 0
	flash = -1
	flash_t = 0.0
	_antes = false
	_reiniciar_demo()


func _sortear() -> void:
	var antiga: Array = sequencia.duplicate()
	while true:
		sequencia = []
		for _i in TAMANHO:
			sequencia.append(rng.randi_range(0, 3))
		if sequencia != antiga:
			break


func _reiniciar_demo() -> void:
	fase = "demo"
	t_demo = -ATRASO
	entrada_i = 0
	aceso = -1
	mensagem = "Observe a sequência"


func pular_demo() -> void:
	fase = "entrada"
	aceso = -1
	entrada_i = 0
	mensagem = "Sua vez: repita a sequência"


func _atualizar(delta: float) -> void:
	flash_t = maxf(0.0, flash_t - delta)
	if fase == "demo":
		t_demo += delta
		aceso = -1
		if t_demo >= 0.0:
			var idx := int(t_demo / PASSO)
			if idx >= TAMANHO:
				pular_demo()
			elif fmod(t_demo, PASSO) < ACESO:
				aceso = sequencia[idx]


func apertar(led: int) -> void:
	if estado != "jogando" or fase != "entrada" or led < 0 or led > 3:
		return
	flash = led
	flash_t = 0.25
	if led == sequencia[entrada_i]:
		entrada_i += 1
		mensagem = "LED %d certo (%d/%d)" % [led + 1, entrada_i, TAMANHO]
		if entrada_i >= TAMANHO:
			vencer()
			mensagem = "Sequência confirmada"
	else:
		erros_seq += 1
		if erros_seq == 1:
			mensagem = "Errou: vou repetir a mesma sequência"
		else:
			erros_seq = 0
			novas += 1
			_sortear()
			mensagem = "Errou de novo: nova sequência"
		_reiniciar_demo()


func _centro(i: int) -> Vector2:
	return Vector2(110.0 + 140.0 * float(i), 180.0)


func _mouse(pos: Vector2, pressionado: bool, _movimento: bool) -> void:
	if pressionado and not _antes:
		for i in 4:
			if pos.distance_to(_centro(i)) <= RAIO:
				apertar(i)
	_antes = pressionado


func _tecla(codigo: int) -> void:
	match codigo:
		KEY_1, KEY_KP_1:
			apertar(0)
		KEY_2, KEY_KP_2:
			apertar(1)
		KEY_3, KEY_KP_3:
			apertar(2)
		KEY_4, KEY_KP_4:
			apertar(3)


func resolver_para_teste() -> void:
	pular_demo()
	for k in TAMANHO:
		apertar(sequencia[k])


func _txt(c: CanvasItem, f: Font, tam: int, p: Vector2, s: String, cor: Color, larg: float = -1.0) -> void:
	var al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER if larg > 0.0 else HORIZONTAL_ALIGNMENT_LEFT
	c.draw_string(f, p, s, al, larg, tam, cor)


func desenhar(c: CanvasItem, f: Font, tam: int) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, AREA), BG)
	c.draw_rect(Rect2(8, 8, AREA.x - 16, AREA.y - 16), PAINEL)
	c.draw_rect(Rect2(50, 100, 540, 190), Color("22383f"))
	c.draw_rect(Rect2(50, 100, 540, 190), CIANO, false, 2.0)
	var modo := "Observe" if fase == "demo" else "Sua vez"
	_txt(c, f, tam, Vector2(24, 44), modo, OURO if fase == "entrada" else CIANO)
	_txt(c, f, tam, Vector2(AREA.x - 184, 44), "Erro nesta sequência: %d/2" % erros_seq, VERM if erros_seq > 0 else TEXTO, 160.0)
	for i in 4:
		var ctr := _centro(i)
		var cor: Color = LEDS[i]
		var aceso_agora := aceso == i or (flash == i and flash_t > 0.0)
		if aceso_agora:
			c.draw_circle(ctr, RAIO + 12.0, Color(cor, 0.25))
			c.draw_circle(ctr, RAIO, cor)
		else:
			c.draw_circle(ctr, RAIO, cor.darkened(0.7))
		c.draw_arc(ctr, RAIO, 0.0, TAU, 40, cor, 2.0)
		_txt(c, f, tam + 2, Vector2(ctr.x - 30.0, 262.0), str(i + 1), OURO if fase == "entrada" else TEXTO, 60.0)
	for k in TAMANHO:
		var feito := k < entrada_i or estado == "vitoria"
		c.draw_circle(Vector2(320.0 + 24.0 * float(k - 2), 320.0), 7.0, VERDE if feito else Color("3a4f55"))
	var cm: Color = VERDE if estado == "vitoria" else (VERM if estado == "falha" or mensagem.begins_with("Err") else TEXTO)
	_txt(c, f, tam, Vector2(20, 378), mensagem, cm, AREA.x - 40.0)
