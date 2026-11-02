extends CanvasLayer
## A rajada de quadrinho do glitch Aranhaverso: nos picos (parâmetro `burst` do efeito spider_verse) a tela ganha, por três quadros que
## enfraquecem, um pontilhado rosa de meio-tom (pontos pequenos perto do estagiário e grandes na borda) e uma estrela de contorno atrás
## dele. O sistema.gd cria este nó; ele só lê o gerenciador de glitch do final (nenhum gancho no resto). No modo "Reduzir efeitos" o
## catálogo zera o `burst`, então nada disso aparece. As contas (`rajada`, `estrela`, `raio_ponto`) estão em glitch_aranhaverso.gd.

const Aranha := preload("res://scripts/glitch/glitch_aranhaverso.gd")
const PASSO := 26.0  # distância entre os pontos do pontilhado

var game: Node = null
var forca := 0.0  ## força da rajada neste quadro (0 = nada na tela)
var _quadro := 0
var _centro := Vector2(640, 360)
var _desenho: Node2D


func _ready() -> void:
	layer = 25
	_desenho = Node2D.new()
	_desenho.draw.connect(_desenhar)
	add_child(_desenho)
	visible = false


func _process(_delta: float) -> void:
	var sac = game.get("sacrificio") if game != null else null
	var g = sac.glitch if sac != null else null
	var nova := 0.0
	if g != null and g.running and g.amp("spider_verse") > 0.0 and g.sprites != null:
		var rel: int = g.sprites.aranha_quadro_relativo()
		nova = Aranha.rajada(rel, float(g.param("spider_verse", "burst", 0.0)))
		_quadro = int(g.sprites.get("_aranha_fase"))
	if nova > 0.0 and game.player != null:
		_centro = game.player.get_global_transform_with_canvas().origin + Vector2(0.0, -40.0)
	if nova != forca or nova > 0.0:
		forca = nova
		visible = forca > 0.0
		_desenho.queue_redraw()


func _desenhar() -> void:
	if forca <= 0.0:
		return
	var vp := get_viewport().get_visible_rect().size
	var maximo := maxf(_centro.distance_to(Vector2.ZERO), maxf(_centro.distance_to(Vector2(vp.x, 0.0)), maxf(_centro.distance_to(Vector2(0.0, vp.y)), _centro.distance_to(vp))))
	var y := PASSO * 0.5
	var linha := 0
	while y < vp.y:
		var x := PASSO * 0.5 + (PASSO * 0.5 if linha % 2 == 1 else 0.0)  # grade em diagonal, como no meio-tom
		while x < vp.x:
			var r := Aranha.raio_ponto(Vector2(x, y).distance_to(_centro) / maxf(maximo, 1.0), forca) * PASSO * 0.5
			if r >= 0.8:
				_desenho.draw_circle(Vector2(x, y), r, Color(1.0, 0.3, 0.6, 0.5 * forca))
			x += PASSO
		y += PASSO * 0.5
		linha += 1
	var estrela := Aranha.estrela(_quadro, _centro, 260.0 * (0.6 + 0.4 * forca), 110.0, 9)
	_desenho.draw_colored_polygon(estrela, Color(1.0, 1.0, 1.0, 0.55 * forca))
	_desenho.draw_polyline(estrela + PackedVector2Array([estrela[0]]), Color(0.15, 0.0, 0.2, 0.9 * forca), 4.0)
