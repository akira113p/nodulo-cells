extends Node2D
## A frente da instabilidade, por cima do mundo (criada pelo realidade.gd como filha do dc_world, então anda com a câmera): uma linha fina
## de contorno claro e colorido onde a rachadura chega, com pingos e respingos de tinta de cor chapada ao redor, como na separação entre o
## desenho limpo e o pintado do Aranhaverso. Tudo preso a 12 quadros por segundo. Em "Reduzir efeitos" fica só a linha, mais fraca.

const Campo := preload("res://scripts/glitch/realidade_campo.gd")

var real: Node = null
var _vazio := true


func _ready() -> void:
	z_index = 40
	name = "frente_realidade"


func _process(_d: float) -> void:
	if real == null:
		return
	if real.ativo or not _vazio:
		_vazio = not real.ativo
		queue_redraw()


func _draw() -> void:
	if real == null or not real.ativo:
		return
	var vis: Rect2 = (get_parent() as Node2D).get("_vis") if get_parent().get("_vis") != null else Rect2(0, 0, 1280, 720)
	var fps := float(real.cfg.get("fps", 12))
	for ev in real.eventos:
		var t: float = real.relogio - float(ev["t0"])
		var resta: float = float(ev["dur"]) - t
		if resta <= Campo.QUEDA * 0.5:
			continue
		var raio: float = float(ev["vel"]) * t
		var alfa := clampf(resta / 1.2, 0.0, 1.0) * float(ev["forca"])
		var f := Campo.quadro(t, fps)
		var sem := int(ev["semente"])
		for lado in [-1.0, 1.0]:
			var x: float = (ev["origem"] as Vector2).x + lado * raio
			if x < vis.position.x - 40.0 or x > vis.end.x + 40.0:
				continue
			_linha(x, vis, alfa, sem, f, lado, real.reduzido)


func _linha(x: float, vis: Rect2, alfa: float, sem: int, f: int, lado: float, reduzido: bool) -> void:
	var y0 := vis.position.y
	var y1 := vis.end.y
	var tremor := float(int((Campo.sorteio(sem, f * 3 + 1) - 0.5) * 6.0))
	draw_line(Vector2(x + tremor - 2.0, y0), Vector2(x + tremor - 2.0, y1), Color(Campo.Aranha.PALETA[0], 0.5 * alfa), 2.0)
	draw_line(Vector2(x + tremor + 2.0, y0), Vector2(x + tremor + 2.0, y1), Color(Campo.Aranha.PALETA[3], 0.5 * alfa), 2.0)
	draw_line(Vector2(x + tremor, y0), Vector2(x + tremor, y1), Color(1, 1, 1, 0.85 * alfa), 1.0)
	if reduzido:
		return
	var n := int(8.0 + 10.0 * alfa)
	for k in n:
		var dy := y0 + (y1 - y0) * Campo.sorteio(sem + k, f * 7 + 2)
		var dx := x + (Campo.sorteio(sem + k, f * 7 + 3) - 0.5) * 90.0 * (-lado)
		var raio := 1.5 + Campo.sorteio(sem + k, f * 7 + 4) * 5.0
		var cor: Color = Campo.Aranha.PALETA[int(Campo.sorteio(sem + k, f * 7 + 5) * 7.0) % 7]
		draw_circle(Vector2(dx, dy).round(), raio, Color(cor, 0.85 * alfa))
		if Campo.sorteio(sem + k, f * 7 + 6) < 0.35:  # pingo que escorre
			draw_line(Vector2(dx, dy).round(), Vector2(dx, dy + 8.0 + 26.0 * Campo.sorteio(sem + k, f * 7 + 7)).round(), Color(cor, 0.75 * alfa), maxf(1.0, raio * 0.5))
