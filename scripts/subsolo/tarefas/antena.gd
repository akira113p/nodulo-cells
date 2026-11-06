extends "res://scripts/subsolo/tarefas/tarefa_base.gd"
## Antena: manter o ponto dentro da zona verde da rede autorizada por 3 s seguidos. A zona anda devagar.

const BG := Color("0f1a1e")
const PAINEL := Color("16262c")
const TEXTO := Color("e6f1f2")
const CIANO := Color("73ebf2")
const OURO := Color("ffd163")
const VERDE := Color("73e699")
const VERM := Color("ff736b")

const CAMPO := Rect2(60, 56, 520, 270)
const RAIO_ZONA := 42.0
const META := 3.0
const PASSO_TECLA := 16.0

var p := Vector2(100, 100)
var f1 := 0.0
var f2 := 0.0
var t1 := 14.0
var t2 := 11.0
var verde := 0.0
var arrastando := false
var _antes := false


func titulo() -> String:
	return "Alinhar a antena"


func instrucao() -> String:
	return "Mantenha o ponto no verde por 3 segundos (arraste ou use WASD)."


func tempo_limite() -> float:
	return 25.0


func _iniciar() -> void:
	aprendizado = "Conecte-se só à rede autorizada ou à VPN da empresa: rede aberta expõe os dados."
	f1 = rng.randf_range(0.0, TAU)
	f2 = rng.randf_range(0.0, TAU)
	t1 = rng.randf_range(12.0, 16.0)
	t2 = rng.randf_range(9.0, 13.0)
	var alvo := zona(0.0)
	while true:
		p = Vector2(rng.randf_range(90.0, 550.0), rng.randf_range(80.0, 300.0))
		if p.distance_to(alvo) > 140.0:
			break
	verde = 0.0
	arrastando = false
	_antes = false
	mensagem = "Procurando a rede autorizada"


func zona(t: float) -> Vector2:
	return Vector2(320.0 + 130.0 * sin(TAU * t / t1 + f1), 190.0 + 70.0 * sin(TAU * t / t2 + f2))


func _limitar() -> void:
	p = Vector2(clampf(p.x, CAMPO.position.x + 10.0, CAMPO.end.x - 10.0), clampf(p.y, CAMPO.position.y + 10.0, CAMPO.end.y - 10.0))


func _atualizar(delta: float) -> void:
	var d := p.distance_to(zona(tempo))
	if d <= RAIO_ZONA:
		verde += minf(delta, 0.25)
		mensagem = "Sinal estável: segure"
		if verde >= META:
			vencer()
			mensagem = "Conectado à rede autorizada"
	else:
		verde = 0.0
		mensagem = "Sinal fraco: fora da rede autorizada" if d > RAIO_ZONA * 3.0 else "Quase lá: ajuste a antena"


func _mouse(pos: Vector2, pressionado: bool, _movimento: bool) -> void:
	if pressionado:
		if not _antes and pos.distance_to(p) <= 48.0:
			arrastando = true
		if arrastando:
			p = pos
			_limitar()
	else:
		arrastando = false
	_antes = pressionado


func _tecla(codigo: int) -> void:
	match codigo:
		KEY_LEFT, KEY_A:
			p.x -= PASSO_TECLA
		KEY_RIGHT, KEY_D:
			p.x += PASSO_TECLA
		KEY_UP, KEY_W:
			p.y -= PASSO_TECLA
		KEY_DOWN, KEY_S:
			p.y += PASSO_TECLA
	_limitar()


func resolver_para_teste() -> void:
	for _i in 600:
		if estado != "jogando":
			return
		p = zona(tempo + 0.05)
		atualizar(0.05)


func _txt(c: CanvasItem, f: Font, tam: int, pos: Vector2, s: String, cor: Color, larg: float = -1.0) -> void:
	var al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER if larg > 0.0 else HORIZONTAL_ALIGNMENT_LEFT
	c.draw_string(f, pos, s, al, larg, tam, cor)


func desenhar(c: CanvasItem, f: Font, tam: int) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, AREA), BG)
	c.draw_rect(Rect2(8, 8, AREA.x - 16, AREA.y - 16), PAINEL)
	c.draw_rect(CAMPO, BG)
	c.draw_rect(CAMPO, Color("3a4f55"), false, 2.0)
	for k in 4:
		c.draw_arc(zona(tempo), RAIO_ZONA + 40.0 * float(k + 1), 0.0, TAU, 48, Color(CIANO, 0.12), 1.0)
	var z := zona(tempo)
	c.draw_circle(z, RAIO_ZONA, Color(VERDE, 0.25))
	c.draw_arc(z, RAIO_ZONA, 0.0, TAU, 40, VERDE, 3.0)
	_txt(c, f, tam - 4, Vector2(z.x - 60.0, z.y - RAIO_ZONA - 8.0), "Rede autorizada (VPN)", VERDE, 120.0)
	_txt(c, f, tam - 4, Vector2(CAMPO.position.x + 8.0, CAMPO.end.y - 8.0), "Rede aberta: não conectar", Color(VERM, 0.8))
	var dentro := p.distance_to(z) <= RAIO_ZONA
	c.draw_circle(p, 11.0, VERDE if dentro else OURO)
	c.draw_line(p - Vector2(20, 0), p + Vector2(20, 0), OURO, 2.0)
	c.draw_line(p - Vector2(0, 20), p + Vector2(0, 20), OURO, 2.0)
	# barras de sinal e progresso
	var d := p.distance_to(z)
	var forca := clampf(1.0 - (d - RAIO_ZONA) / 160.0, 0.0, 1.0)
	for k in 5:
		var h := 6.0 + 5.0 * float(k)
		var cor: Color = VERDE if forca * 5.0 > float(k) else Color("3a4f55")
		c.draw_rect(Rect2(24.0 + 10.0 * float(k), 52.0 - h + 10.0, 7.0, h), cor)
	c.draw_rect(Rect2(260, 340, 300, 14), BG)
	c.draw_rect(Rect2(260, 340, 300.0 * clampf(verde / META, 0.0, 1.0), 14), VERDE)
	c.draw_rect(Rect2(260, 340, 300, 14), TEXTO, false, 1.0)
	_txt(c, f, tam - 2, Vector2(60, 352), "Estabilidade", TEXTO)
	var cm: Color = VERDE if estado == "vitoria" else (VERM if estado == "falha" else TEXTO)
	_txt(c, f, tam, Vector2(20, 378), mensagem, cm, AREA.x - 40.0)
