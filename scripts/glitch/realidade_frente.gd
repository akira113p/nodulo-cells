extends Node2D
## O acabamento da borda da instabilidade, por cima do mundo (criado pelo realidade.gd como filho do dc_world, então anda com a câmera): onde a
## frente acaba de chegar, uma faixa de pontilhado de quadrinho (pontos que encolhem para longe da borda, na cor do meio da rampa do evento) e
## pingos e respingos de tinta preta, como as manchas do Imageworks. A cor da cena e as pingadas são do shader. Preso a 12 quadros por segundo;
## em "Reduzir efeitos" some tudo isto.

const Campo := preload("res://scripts/glitch/realidade_campo.gd")
const LARGURA := 64.0  ## largura da faixa de pontilhado atrás da borda
const PASSO := 10.0
const TINTA := Color(0.03, 0.015, 0.07)

var real: Node = null
var _quadro := -1


func _ready() -> void:
	z_index = 40
	name = "frente_realidade"


func _process(_d: float) -> void:
	if real == null:
		return
	var q := Campo.quadro(real.relogio, float(real.cfg.get("fps", 12))) if real.ativo else -1
	if q != _quadro:
		_quadro = q
		queue_redraw()


func _draw() -> void:
	if real == null or not real.ativo or real.reduzido:
		return
	var pai := get_parent()
	var vis: Rect2 = pai.get("_vis") if pai.get("_vis") != null else Rect2(0, 0, 1280, 720)
	var chao := float(real.game.ground_y)
	for ev in real.eventos:
		var t: float = real.relogio - float(ev["t0"])
		var resta: float = float(ev["dur"]) - t
		if t > 0.7:  # só no estalo do começo; depois a borda some (parada na tela poluía)
			continue
		var alfa := clampf(resta / 1.2, 0.0, 1.0) * clampf(t / 0.3, 0.0, 1.0) * float(ev["forca"])
		var raio: float = float(ev["vel"]) * t
		if alfa <= 0.0 or raio > 2400.0:
			continue
		var paleta: Array = real.cfg.get("presets", {}).get(String(ev["preset"]), {}).get("paleta", ["1c0b3d", "e0268f", "7af0ff"])
		var cor := Color(String(paleta[1]))
		var f := Campo.quadro(t, float(real.cfg.get("fps", 12)))
		for lado in [-1.0, 1.0]:
			var borda: float = (ev["origem"] as Vector2).x + lado * raio
			if borda < vis.position.x - LARGURA or borda > vis.end.x + LARGURA:
				continue
			_pontilhado(borda, -lado, chao, cor, alfa)
			_tinta_preta(borda, chao, int(ev["semente"]), f, alfa, -lado)


## Pontos em grade diagonal que encolhem de LARGURA px de distância da borda até zero (`para_dentro` = lado onde já foi alcançado).
func _pontilhado(borda: float, para_dentro: float, chao: float, cor: Color, alfa: float) -> void:
	var linha := 0
	var y := 0.0
	while y < chao:
		var x0 := 0.5 * PASSO if linha % 2 == 1 else 0.0
		var x := x0
		while x < LARGURA:
			var r := 4.2 * (1.0 - x / LARGURA)
			if r > 0.8:
				draw_circle(Vector2(borda + para_dentro * x, y).round(), r, Color(cor, 0.85 * alfa))
			x += PASSO
		y += PASSO * 0.85
		linha += 1


## Pingos e respingos de tinta preta junto da borda: uma mancha com satélites menores.
func _tinta_preta(borda: float, chao: float, sem: int, f: int, alfa: float, para_dentro: float) -> void:
	for k in 7:
		var cx := borda + para_dentro * (Campo.sorteio(sem + k, f * 5 + 1) * 46.0 - 8.0)
		var cy := Campo.sorteio(sem + k, f * 5 + 2) * chao
		var r := 2.0 + Campo.sorteio(sem + k, f * 5 + 3) * 6.0
		draw_circle(Vector2(cx, cy).round(), r, Color(TINTA, 0.92 * alfa))
		for s in 3:
			var ang := Campo.sorteio(sem + k, f * 5 + 4 + s) * TAU
			var d := r * (1.4 + 1.6 * Campo.sorteio(sem + k, f * 5 + 7 + s))
			draw_circle(Vector2(cx + cos(ang) * d, cy + sin(ang) * d).round(), maxf(1.0, r * 0.3), Color(TINTA, 0.9 * alfa))
