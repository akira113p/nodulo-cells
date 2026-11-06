extends RefCounted
## Contrato das mini-tarefas do Subsolo (as "tasks" no estilo Among Us): lógica pura e determinística pela semente.
## O painel (tarefa_painel.gd) cria a tarefa, repassa mouse, teclado e tempo e chama desenhar() dentro de AREA.
## Nada de nós nem de assets: tudo sai por _draw. Os testes headless chamam iniciar(), resolver_para_teste() e conferem `estado`.

const AREA := Vector2(640, 400)  ## área de jogo em px; origem no canto superior esquerdo; mouse e desenho usam estas coordenadas

var semente := 0
var estado := "jogando"  ## jogando | vitoria | falha
var tempo := 0.0
var mensagem := ""       ## feedback curto da última ação ("Cabo errado", "Rápido demais")
var aprendizado := ""    ## a linha de onboarding mostrada na vitória
var rng := RandomNumberGenerator.new()


func titulo() -> String:
	return ""


func instrucao() -> String:
	return ""


## 0 = sem limite. Passado o limite a tarefa falha ("Tempo esgotado") e o painel oferece tentar de novo com nova semente.
func tempo_limite() -> float:
	return 0.0


func iniciar(p_semente: int) -> void:
	semente = p_semente
	rng.seed = p_semente
	estado = "jogando"
	tempo = 0.0
	mensagem = ""
	_iniciar()


func atualizar(delta: float) -> void:
	if estado != "jogando":
		return
	tempo += delta
	_atualizar(delta)
	if estado == "jogando" and tempo_limite() > 0.0 and tempo > tempo_limite():
		falhar("Tempo esgotado")


## `pos` em coordenadas da AREA; `movimento` é verdadeiro quando só o mouse andou (com ou sem botão apertado).
func mouse(pos: Vector2, pressionado: bool, movimento: bool) -> void:
	if estado == "jogando":
		_mouse(pos, pressionado, movimento)


func tecla(codigo: int) -> void:
	if estado == "jogando":
		_tecla(codigo)


func vencer() -> void:
	estado = "vitoria"


func falhar(msg: String) -> void:
	estado = "falha"
	mensagem = msg


# Ganchos das subclasses
func _iniciar() -> void:
	pass


func _atualizar(_delta: float) -> void:
	pass


func _mouse(_pos: Vector2, _pressionado: bool, _movimento: bool) -> void:
	pass


func _tecla(_codigo: int) -> void:
	pass


## Desenha dentro de Rect2(Vector2.ZERO, AREA); o painel já transladou o canvas. `fonte` e `tam` vêm do painel.
func desenhar(_c: CanvasItem, _fonte: Font, _tam: int) -> void:
	pass


## Joga a solução sozinha, sem tempo: ao fim `estado == "vitoria"`. Só os testes usam.
func resolver_para_teste() -> void:
	pass
