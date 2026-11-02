extends Node2D
## Cenário vivo dos andares do meio, desenhado por cima do escritório (coordenadas do mundo): no 3º andar, câmeras de CFTV
## que giram para seguir o estagiário e piscam o LED vermelho; no 4º, TVs de alerta com a faixa de notícias do prazo e uma
## sirene girando no teto; no 5º, células douradas à deriva do lado de fora das janelas (o Colecionador coleciona células).
## Tudo é desenho por código (arte original do escritório); nada entra no dc_world.gd.

const Assets := preload("res://scripts/world/dc_assets.gd")

const LIMITE_CAMERA := deg_to_rad(35.0)
const CAMERAS_X := [420.0, 900.0, 1330.0]
const CAMERA_Y := 112.0
const TVS_X := [870.0, 1490.0]
const TV_Y := 268.0
const SIRENE := Vector2(800.0, 66.0)
const FAIXA := "PRAZO ESTOURANDO  •  CLIENTE AGUARDANDO  •  COMUNIQUE O RISCO  •  PEÇA AJUDA CEDO  •  "
const JANELA_CELULAS := Rect2(580.0, 112.0, 620.0, 210.0)
const NUM_CELULAS := 12

var game: Node2D
var sala := ""
var t := 0.0
var angulos: Array[float] = [0.0, 0.0, 0.0]


func setup(g: Node2D) -> void:
	game = g
	z_index = 3


func on_room_loaded(room_id: String) -> void:
	sala = room_id
	angulos = [0.0, 0.0, 0.0]
	queue_redraw()


## Os adereços do andar atual: [{tipo, pos}], para os testes e para quem precisar saber o que há na sala.
func props() -> Array:
	var saida: Array = []
	match sala:
		"seguranca":
			for x in CAMERAS_X:
				saida.append({"tipo": "camera", "pos": Vector2(x, CAMERA_Y)})
		"crise":
			for x in TVS_X:
				saida.append({"tipo": "tv_alerta", "pos": Vector2(x, TV_Y)})
			saida.append({"tipo": "sirene", "pos": SIRENE})
		"gabinete":
			for k in NUM_CELULAS:
				saida.append({"tipo": "celula", "pos": posicao_celula(k, 0.0)})
	return saida


## Inclinação da câmera (rad, 0 = apontando para baixo; positivo = para a direita) para olhar `alvo`, limitada a ±35°.
static func angulo_camera(pivo: Vector2, alvo: Vector2) -> float:
	return clampf(atan2(alvo.x - pivo.x, maxf(alvo.y - pivo.y, 1.0)), -LIMITE_CAMERA, LIMITE_CAMERA)


## Um trecho da faixa de notícias que rola (`passo` caracteres para a frente), sempre com `tamanho` caracteres.
static func trecho_da_faixa(passo: int, tamanho: int) -> String:
	var dobro := FAIXA + FAIXA
	return dobro.substr(posmod(passo, FAIXA.length()), tamanho)


## Posição da célula `k` do lado de fora da janela da Diretoria no instante `tempo`: sempre dentro da janela.
static func posicao_celula(k: int, tempo: float) -> Vector2:
	var base_x := JANELA_CELULAS.position.x + (float(k) + 0.5) / float(NUM_CELULAS) * JANELA_CELULAS.size.x
	var base_y := JANELA_CELULAS.position.y + 30.0 + float(k % 4) * 46.0
	var x := base_x + sin(tempo * 0.35 + float(k) * 1.7) * 26.0
	var y := base_y + cos(tempo * 0.45 + float(k) * 2.3) * 14.0
	return Vector2(clampf(x, JANELA_CELULAS.position.x, JANELA_CELULAS.end.x), clampf(y, JANELA_CELULAS.position.y, JANELA_CELULAS.end.y))


func _process(delta: float) -> void:
	t += delta
	if game == null or sala == "":
		return
	if sala == "seguranca":
		var alvo: Vector2 = game.player.position + Vector2(0.0, -50.0)
		for i in CAMERAS_X.size():
			var a := angulo_camera(Vector2(CAMERAS_X[i], CAMERA_Y + 14.0), alvo)
			angulos[i] = lerp_angle(angulos[i], a, clampf(delta * 3.0, 0.0, 1.0))
	if sala == "seguranca" or sala == "crise" or sala == "gabinete":
		queue_redraw()


func _draw() -> void:
	if game == null:
		return
	match sala:
		"seguranca":
			_desenhar_cameras()
		"crise":
			_desenhar_alerta()
		"gabinete":
			_desenhar_celulas()


func _desenhar_cameras() -> void:
	var alvo: Vector2 = game.player.position + Vector2(0.0, -50.0)
	for i in CAMERAS_X.size():
		var topo := Vector2(CAMERAS_X[i], CAMERA_Y - 4.0)
		var pivo := Vector2(CAMERAS_X[i], CAMERA_Y + 14.0)
		var d := Vector2(sin(angulos[i]), cos(angulos[i]))
		var n := Vector2(d.y, -d.x)
		var perto := absf(game.player.position.x - CAMERAS_X[i]) < 520.0
		# cone de luz vermelho fraquinho na direção em que a câmera olha
		if perto:
			var lente := pivo + d * 30.0
			var ponta := lente + d * 330.0
			var abre := n * 70.0
			draw_colored_polygon(PackedVector2Array([lente, ponta + abre, ponta - abre]), Color(1.0, 0.25, 0.2, 0.05))
		# placa, cabo e sombra assentam a câmera na arquitetura em vez de deixá-la flutuando.
		draw_line(Vector2(topo.x, 36.0), topo, Color(0.035, 0.045, 0.07, 0.75), 2.0)
		draw_circle(topo + Vector2(3.0, 5.0), 12.0, Color(0.0, 0.0, 0.0, 0.22))
		draw_rect(Rect2(topo.x - 9.0, topo.y - 2.0, 18.0, 11.0), Color(0.12, 0.13, 0.16))
		draw_rect(Rect2(topo.x - 7.0, topo.y, 14.0, 2.0), Color(0.5, 0.64, 0.82, 0.34))
		draw_line(topo + Vector2(0, 8), pivo, Color(0.2, 0.22, 0.26), 4.0)
		var corpo := PackedVector2Array([pivo - n * 9.0 - d * 6.0, pivo + n * 9.0 - d * 6.0, pivo + n * 7.0 + d * 30.0, pivo - n * 7.0 + d * 30.0])
		draw_colored_polygon(corpo, Color(0.2, 0.23, 0.28))
		draw_polyline(PackedVector2Array([corpo[0], corpo[1], corpo[2], corpo[3], corpo[0]]), Color(0.05, 0.06, 0.08), 2.0)
		draw_circle(pivo + d * 31.0, 5.5, Color(0.03, 0.04, 0.06))
		draw_circle(pivo + d * 31.0 + n * 1.5 - d * 1.5, 1.8, Color(0.5, 0.85, 1.0, 0.8))
		var led_aceso := int(t * 1.5 + float(i) * 0.7) % 2 == 0
		draw_circle(pivo - d * 3.0 - n * 5.0, 2.6, Color(1.0, 0.15, 0.1, 1.0 if led_aceso else 0.25))
		if led_aceso:
			draw_circle(pivo - d * 3.0 - n * 5.0, 6.0, Color(1.0, 0.15, 0.1, 0.16))
		# varredura sutil, curta e legível, sem criar os raios laterais que já foram removidos.
		if perto:
			var scan := pivo + d * (72.0 + fmod(t * 90.0 + float(i) * 51.0, 180.0))
			draw_line(scan - n * 12.0, scan + n * 12.0, Color(0.35, 0.78, 1.0, 0.12), 1.0)
	# a câmera mais perto "anota" o estagiário: um quadradinho de mira sobre ele
	var melhor := 0
	for i in CAMERAS_X.size():
		if absf(CAMERAS_X[i] - alvo.x) < absf(CAMERAS_X[melhor] - alvo.x):
			melhor = i
	if absf(CAMERAS_X[melhor] - alvo.x) < 380.0:
		var r := Rect2(alvo - Vector2(34.0, 62.0), Vector2(68.0, 112.0))
		var cor := Color(1.0, 0.3, 0.25, 0.5 + 0.2 * sin(t * 5.0))
		for canto in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
			var sx := 1.0 if canto.x == r.position.x else -1.0
			var sy := 1.0 if canto.y == r.position.y else -1.0
			draw_line(canto, canto + Vector2(10.0 * sx, 0.0), cor, 2.0)
			draw_line(canto, canto + Vector2(0.0, 10.0 * sy), cor, 2.0)


func _desenhar_alerta() -> void:
	var fonte := Assets.font("adys_12")
	var tam := Assets.font_size("adys_12")
	for x in TVS_X:
		var r := Rect2(x - 78.0, TV_Y - 46.0, 156.0, 92.0)
		draw_rect(Rect2(r.position + Vector2(7.0, 9.0), r.size), Color(0.0, 0.0, 0.0, 0.28))
		draw_rect(r.grow(6.0), Color(0.07, 0.07, 0.09))
		draw_rect(r.grow(4.0), Color(0.38, 0.18, 0.18), false, 2.0)
		draw_rect(r, Color(0.14, 0.03, 0.04))
		var pisca := int(t * 1.6) % 2 == 0
		draw_rect(Rect2(r.position, Vector2(r.size.x, 26.0)), Color(0.75, 0.1, 0.1, 0.95 if pisca else 0.45))
		draw_string(fonte, Vector2(r.position.x, r.position.y + 18.0), "ALERTA: PRAZO", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, tam, Color(1, 0.95, 0.9))
		var seg := maxi(0, 59 - int(fmod(t, 60.0)))
		draw_string(Assets.font("berylium_27"), Vector2(r.position.x, r.position.y + 62.0), "00:%02d" % seg, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, Assets.font_size("berylium_27"), Color(1.0, 0.45, 0.35))
		draw_rect(Rect2(r.position.x, r.end.y - 20.0, r.size.x, 20.0), Color(0, 0, 0, 0.55))
		draw_string(fonte, Vector2(r.position.x + 6.0, r.end.y - 6.0), trecho_da_faixa(int(t * 7.0), 22), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 8.0, tam, Color(1.0, 0.8, 0.5))
		for line_y in range(int(r.position.y) + 4, int(r.end.y), 5):
			draw_line(Vector2(r.position.x + 2.0, line_y), Vector2(r.end.x - 2.0, line_y), Color(1.0, 0.72, 0.58, 0.035), 1.0)
		draw_circle(r.end + Vector2(-7.0, 4.0), 2.0, Color(1.0, 0.32, 0.22, 0.85))
		# brilho do tubo sobre a parede
		draw_rect(r.grow(18.0), Color(1.0, 0.15, 0.1, 0.05))
	# sirene no teto: base, lente e dois cones de luz que giram
	var giro := t * 1.6
	for k in 2:
		var a := giro + float(k) * PI
		var d := Vector2(cos(a), sin(a) * 0.55)
		var n := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([SIRENE, SIRENE + d * 360.0 + n * 46.0, SIRENE + d * 360.0 - n * 46.0]), Color(1.0, 0.12, 0.08, 0.07))
	draw_rect(Rect2(SIRENE.x - 16.0, SIRENE.y - 10.0, 32.0, 10.0), Color(0.12, 0.12, 0.15))
	draw_circle(SIRENE + Vector2(0.0, 4.0), 13.0, Color(0.9, 0.1, 0.08))
	draw_circle(SIRENE + Vector2(0.0, 4.0), 24.0, Color(1.0, 0.15, 0.1, 0.12 + 0.08 * sin(giro * 2.0)))
	draw_arc(SIRENE + Vector2(0.0, 4.0), 31.0 + sin(giro * 2.0) * 3.0, 0.0, TAU, 24, Color(1.0, 0.3, 0.2, 0.12), 2.0)


func _desenhar_celulas() -> void:
	var cel := Assets.prop("cell", false)
	var glow := Assets.tex("fx", "glow_yellow")
	for k in NUM_CELULAS:
		var p := posicao_celula(k, t)
		var escala := 0.7 + 0.35 * float(k % 3) / 2.0
		var alfa := 0.45 + 0.2 * sin(t * 1.3 + float(k))
		# silhueta deslocada dá profundidade de vidro sem alterar a trajetória das células.
		draw_circle(p + Vector2(5.0, 8.0), 8.0 * escala, Color(0.02, 0.04, 0.08, alfa * 0.24))
		if glow != null:
			draw_texture_rect(glow, Rect2(p - Vector2(36, 36) * escala, Vector2(72, 72) * escala), false, Color(1.0, 0.8, 0.3, alfa * 0.6))
		if cel != null:
			var s := Vector2(cel.get_width(), cel.get_height()) * escala
			draw_set_transform(p, sin(t * 0.8 + float(k)) * 0.3, Vector2.ONE)
			draw_texture_rect(cel, Rect2(-s * 0.5, s), false, Color(1.6, 1.3, 0.6, alfa))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_circle(p, 6.0 * escala, Color(1.0, 0.85, 0.4, alfa))
