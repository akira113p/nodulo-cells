extends Node2D
## As estações das tarefas no mundo do Subsolo: um console desenhado no piso, com um ícone discreto em cima (anel que pulsa devagar enquanto a
## tarefa está pendente, verde e parado depois de feita) e, perto dele, a tecla [E] com o nome. Só desenha (e só redesenha a cada quadro)
## quando há estação a menos de RAIO px do estagiário; fora disso fica parado. Sem assets: tudo em _draw.

const Assets := preload("res://scripts/world/dc_assets.gd")
const Tarefas := preload("res://scripts/subsolo/tarefas/tarefas.gd")
const RAIO := 900.0
const OURO := Color(1.0, 0.82, 0.38)
const VERDE := Color(0.45, 0.9, 0.6)
const PAINEL := Color("0f1a1e")

var tarefas: Tarefas = null
var acento := Color("38cbd0")
var jogador := Vector2.ZERO
var redesenhos := 0  ## quantas vezes pediu redesenho (os testes conferem que parado não redesenha)
var _t := 0.0
var _antes := -1


func configurar(estado: Tarefas, cor: Color) -> void:
	tarefas = estado
	acento = cor
	_antes = -1
	queue_redraw()


func limpar() -> void:
	tarefas = null
	queue_redraw()


## As estações a menos de `raio` px em x de `x` (a lista que vale redesenhar).
static func proximas(estacoes: Array, x: float, raio := RAIO) -> Array:
	return estacoes.filter(func(e): return absf(float(e["x"]) - x) <= raio)


func atualizar(delta: float, pos: Vector2) -> void:
	_t += delta
	jogador = pos
	if tarefas == null:
		return
	var feitas := tarefas.feitas()
	if feitas != _antes or not proximas(tarefas.estacoes, pos.x).is_empty():
		_antes = feitas
		redesenhos += 1
		queue_redraw()


func _draw() -> void:
	if tarefas == null:
		return
	for e in proximas(tarefas.estacoes, jogador.x):
		_estacao(e)


func _estacao(e: Dictionary) -> void:
	var x := float(e["x"])
	var y := float(e["y"])
	var feita := bool(e["feita"])
	var cor := VERDE if feita else OURO
	# console: corpo com borda de acento, uma tela acesa com o desenho da tarefa e uma lâmpada no topo (ouro pendente, verde feita)
	draw_rect(Rect2(x - 32.0, y - 96.0, 64.0, 96.0), PAINEL)
	draw_rect(Rect2(x - 32.0, y - 96.0, 64.0, 96.0), Color(acento, 0.9), false, 2.0)
	draw_rect(Rect2(x - 24.0, y - 86.0, 48.0, 38.0), Color(cor, 0.14))
	draw_rect(Rect2(x - 24.0, y - 86.0, 48.0, 38.0), Color(cor, 0.7), false, 1.0)
	_glifo(String(e["tipo"]), Vector2(x, y - 67.0), 1.0, Color(cor, 0.95))
	draw_rect(Rect2(x - 22.0, y - 38.0, 44.0, 8.0), Color(acento, 0.3))
	draw_rect(Rect2(x - 22.0, y - 24.0, 30.0, 5.0), Color(acento, 0.18))
	draw_circle(Vector2(x + 18.0, y - 21.0), 4.0, Color(cor, 0.95))
	draw_rect(Rect2(x - 12.0, y - 104.0, 24.0, 8.0), Color(cor, 0.85))
	# ícone em cima: anel que pulsa a 1 Hz (r 20→26, alfa 0,35→0) só enquanto pendente
	var c := Vector2(x, y - 138.0 - (0.0 if feita else 3.0 * sin(_t * 2.5)))
	draw_circle(c, 15.0, Color(0.05, 0.07, 0.1, 0.9))
	draw_arc(c, 15.0, 0.0, TAU, 28, Color(cor, 0.9), 2.0)
	if feita:
		draw_polyline(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-2, 5), c + Vector2(7, -5)]), VERDE, 3.0)
	else:
		var fase := fposmod(_t, 1.0)
		draw_arc(c, 20.0 + 6.0 * fase, 0.0, TAU, 28, Color(OURO, 0.35 * (1.0 - fase)), 2.0)
		_glifo(String(e["tipo"]), c, 1.0, OURO)
		if absf(x - jogador.x) <= Tarefas.alcance() and absf(y - jogador.y) <= 40.0:
			_prompt(Vector2(x, y - 174.0), Tarefas.nome(String(e["tipo"])))


## A tecla [E] e o nome da tarefa, centrados em `centro`.
func _prompt(centro: Vector2, nome: String) -> void:
	var f := Assets.font("adys_12")
	var s := Assets.font_size("adys_12")
	var w := f.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x + 44.0
	var r := Rect2(centro.x - w * 0.5, centro.y - 14.0, w, 26.0)
	draw_rect(r, Color(0.04, 0.05, 0.09, 0.88))
	draw_rect(r, Color(OURO, 0.7), false, 1.0)
	draw_rect(Rect2(r.position + Vector2(5, 4), Vector2(18, 18)), OURO)
	draw_string(f, r.position + Vector2(5, 17), "E", HORIZONTAL_ALIGNMENT_CENTER, 18.0, s, Color(0.08, 0.09, 0.11))
	draw_string(f, r.position + Vector2(30, 17), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color.WHITE)


## Um pictograma simples de cada tipo (cabo, crachá, disco, energia, filtro, antena, chaves, teclado), em volta de `c`.
func _glifo(tipo: String, c: Vector2, k: float, cor: Color) -> void:
	match tipo:
		"cabos":
			draw_circle(c + Vector2(-8, 4) * k, 2.5 * k, cor)
			draw_circle(c + Vector2(8, -4) * k, 2.5 * k, cor)
			draw_polyline(PackedVector2Array([c + Vector2(-8, 4) * k, c + Vector2(0, 6) * k, c + Vector2(0, -6) * k, c + Vector2(8, -4) * k]), cor, 1.5 * k)
		"cracha":
			draw_rect(Rect2(c + Vector2(-8, -5) * k, Vector2(16, 10) * k), cor, false, 1.5 * k)
			draw_circle(c + Vector2(-3, 0) * k, 2.0 * k, cor)
		"backup":
			for i in 3:
				draw_rect(Rect2(c + Vector2(-8, -8 + i * 6) * k, Vector2(16, 4) * k), cor)
		"servidor":
			draw_arc(c, 7.0 * k, -PI * 0.35, PI * 1.35, 14, cor, 1.5 * k)
			draw_line(c + Vector2(0, -9) * k, c + Vector2(0, 0), cor, 1.5 * k)
		"filtro":
			for i in 3:
				draw_line(c + Vector2(-8, -5 + i * 5) * k, c + Vector2(8, -5 + i * 5) * k, cor, 1.5 * k)
		"antena":
			draw_arc(c + Vector2(0, 4) * k, 8.0 * k, -PI * 0.85, -PI * 0.15, 10, cor, 1.5 * k)
			draw_line(c + Vector2(0, 4) * k, c + Vector2(0, -2) * k, cor, 1.5 * k)
		"chaves":
			draw_rect(Rect2(c + Vector2(-8, -6) * k, Vector2(6, 12) * k), cor, false, 1.5 * k)
			draw_rect(Rect2(c + Vector2(2, -6) * k, Vector2(6, 12) * k), cor)
		"console":
			for i in 3:
				for j in 3:
					draw_circle(c + Vector2(-6 + i * 6, -6 + j * 6) * k, 1.4 * k, cor)
		_:
			draw_circle(c, 5.0 * k, cor)
