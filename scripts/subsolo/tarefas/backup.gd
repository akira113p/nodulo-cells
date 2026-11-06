extends "res://scripts/subsolo/tarefas/tarefa_base.gd"
## Backup: a cópia sobe, a conexão cai três vezes e é preciso retomar dentro de 1,5 s. Duas perdas recomeçam.

const BG := Color("0f1a1e")
const PAINEL := Color("16262c")
const TEXTO := Color("e6f1f2")
const CIANO := Color("73ebf2")
const OURO := Color("ffd163")
const VERDE := Color("73e699")
const VERM := Color("ff736b")

const JANELA := 1.5            ## segundos para retomar depois da queda
const TRECHO := 0.25           ## fração da barra entre uma queda e outra
const RITMO := 0.25 / 3.0      ## fração por segundo na subida
const BARRA := Rect2(90, 150, 460, 36)
const BOTAO := Rect2(240, 270, 160, 56)

var progresso := 0.0
var fase := "sobe"        ## sobe | queda
var resolvidas := 0       ## quedas já retomadas
var perdas := 0
var recomecos := 0
var restante := 0.0
var _antes := false


func titulo() -> String:
	return "Backup interrompido"


func instrucao() -> String:
	return "Quando a conexão cair, clique em Retomar a tempo."


func tempo_limite() -> float:
	return 45.0


func _iniciar() -> void:
	aprendizado = "A LGPD (art. 46) exige medidas de segurança: faça backup na regra 3-2-1, com 3 cópias, 2 mídias e 1 fora do local."
	progresso = 0.0
	fase = "sobe"
	resolvidas = 0
	perdas = 0
	recomecos = 0
	restante = 0.0
	_antes = false
	mensagem = "Copiando os dados"


func _alvo() -> float:
	return 1.0 if resolvidas >= 3 else TRECHO * float(resolvidas + 1)


func _atualizar(delta: float) -> void:
	if fase == "sobe":
		var alvo := _alvo()
		progresso = minf(progresso + RITMO * delta, alvo)
		if progresso >= alvo:
			if resolvidas >= 3:
				vencer()
				mensagem = "Backup concluído"
			else:
				fase = "queda"
				restante = JANELA
				mensagem = "A conexão caiu! Retome já"
	else:
		restante -= delta
		if restante <= 0.0:
			_perder()


func _perder() -> void:
	perdas += 1
	if perdas >= 2:
		perdas = 0
		resolvidas = 0
		progresso = 0.0
		recomecos += 1
		mensagem = "Duas perdas: recomeçando o backup"
	else:
		progresso = TRECHO * float(resolvidas)
		mensagem = "Perdeu a janela: refazendo o trecho"
	fase = "sobe"


func retomar() -> void:
	if estado != "jogando":
		return
	if fase == "queda":
		resolvidas += 1
		fase = "sobe"
		mensagem = "Retomado a tempo (%d/3)" % resolvidas
	else:
		mensagem = "Ainda copiando: espere a queda"


func _mouse(pos: Vector2, pressionado: bool, _movimento: bool) -> void:
	if pressionado and not _antes and BOTAO.has_point(pos):
		retomar()
	_antes = pressionado


func _tecla(codigo: int) -> void:
	if codigo == KEY_SPACE or codigo == KEY_ENTER or codigo == KEY_KP_ENTER:
		retomar()


func resolver_para_teste() -> void:
	for _i in 6000:
		if estado != "jogando":
			return
		if fase == "queda":
			retomar()
		atualizar(0.05)


func _txt(c: CanvasItem, f: Font, tam: int, p: Vector2, s: String, cor: Color, larg: float = -1.0) -> void:
	var al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER if larg > 0.0 else HORIZONTAL_ALIGNMENT_LEFT
	c.draw_string(f, p, s, al, larg, tam, cor)


func desenhar(c: CanvasItem, f: Font, tam: int) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, AREA), BG)
	c.draw_rect(Rect2(8, 8, AREA.x - 16, AREA.y - 16), PAINEL)
	var queda := fase == "queda" and estado == "jogando"
	_txt(c, f, tam, Vector2(24, 44), "Perdas: %d/2" % perdas, VERM if perdas > 0 else TEXTO)
	_txt(c, f, tam, Vector2(AREA.x - 184, 44), "Quedas retomadas: %d/3" % resolvidas, TEXTO, 160.0)
	# origem e destino
	c.draw_rect(Rect2(24, 140, 50, 56), Color("22383f"))
	c.draw_rect(Rect2(24, 140, 50, 56), CIANO, false, 2.0)
	_txt(c, f, tam - 4, Vector2(24, 214), "Origem", TEXTO, 50.0)
	c.draw_rect(Rect2(566, 140, 50, 56), Color("22383f"))
	c.draw_rect(Rect2(566, 140, 50, 56), VERDE if estado == "vitoria" else CIANO, false, 2.0)
	_txt(c, f, tam - 4, Vector2(566, 214), "Cópia", TEXTO, 50.0)
	# barra
	var p_vis := progresso
	if queda:
		p_vis = maxf(0.0, progresso - 0.1 * (1.0 - restante / JANELA))
	c.draw_rect(BARRA, BG)
	var cor_b: Color = VERM if queda else (VERDE if estado == "vitoria" else CIANO)
	c.draw_rect(Rect2(BARRA.position, Vector2(BARRA.size.x * p_vis, BARRA.size.y)), cor_b)
	c.draw_rect(BARRA, TEXTO, false, 1.0)
	for k in 3:
		var x := BARRA.position.x + BARRA.size.x * TRECHO * float(k + 1)
		var cor_t: Color = VERDE if k < resolvidas else (VERM if k == resolvidas else Color("3a4f55"))
		c.draw_line(Vector2(x, BARRA.position.y - 8.0), Vector2(x, BARRA.end.y + 8.0), cor_t, 2.0)
	_txt(c, f, tam, Vector2(BARRA.position.x, 232), "%d%%" % int(round(p_vis * 100.0)), TEXTO, BARRA.size.x)
	if queda:
		var w := BARRA.size.x * clampf(restante / JANELA, 0.0, 1.0)
		c.draw_rect(Rect2(BARRA.position.x, 108, w, 10), VERM)
		_txt(c, f, tam, Vector2(BARRA.position.x, 100), "CONEXÃO CAIU", VERM, BARRA.size.x)
	# botão
	var cor_btn: Color = OURO if queda else Color("3a4f55")
	c.draw_rect(BOTAO, Color(cor_btn, 0.25))
	c.draw_rect(BOTAO, cor_btn, false, 3.0)
	_txt(c, f, tam + 2, Vector2(BOTAO.position.x, BOTAO.position.y + 34.0), "Retomar", cor_btn if queda else TEXTO, BOTAO.size.x)
	_txt(c, f, tam - 4, Vector2(20, 356), "Regra 3-2-1: 3 cópias, 2 mídias, 1 fora do local", Color("8fb0b5"), AREA.x - 40.0)
	var cm: Color = VERDE if estado == "vitoria" else (VERM if estado == "falha" or queda else TEXTO)
	_txt(c, f, tam, Vector2(20, 378), mensagem, cm, AREA.x - 40.0)
