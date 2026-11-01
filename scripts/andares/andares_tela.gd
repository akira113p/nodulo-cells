extends CanvasLayer
## Base das telas modais dos desafios dos andares: camada própria, fundo escurecido, tremor, clarão e ajudantes de
## desenho no estilo da interface do Dead Cells (as mesmas fontes e caixas do dc_overlay). As subclasses preenchem
## `_desenhar_tela`, `_atualizar` e tratam as teclas em `_input` (sempre consumindo-as, para nada vazar para o escritório).

const Assets := preload("res://scripts/world/dc_assets.gd")
const Fx := preload("res://scripts/subsolo/subsolo_fx.gd")

const GOLD := Color(1.0, 0.82, 0.38)
const TEAL := Color(0.45, 0.92, 0.95)
const VERMELHO := Color(1.0, 0.38, 0.32)
const VERDE := Color(0.5, 1.0, 0.6)
const VP := Vector2(1280, 720)

signal terminou(resultado: Dictionary)

var t := 0.0
var escurecer := true  # false deixa o cenário visível por trás (o duelo acontece no próprio andar)
var fx: Node2D
var _c: Node2D
var _boxes := {}
var _tremor := 0.0
var _desl := Vector2.ZERO  # deslocamento do tremor neste quadro (as subclasses que giram o desenho o somam)
var _clarao := Color(0, 0, 0, 0)


func _ready() -> void:
	layer = 30
	_c = Node2D.new()
	_c.draw.connect(_ao_desenhar)
	add_child(_c)
	fx = Fx.new()
	add_child(fx)


func _process(delta: float) -> void:
	t += delta
	_tremor = maxf(0.0, _tremor - delta * 2.5)
	_clarao.a = maxf(0.0, _clarao.a - delta * 2.0)
	_atualizar(delta)
	_c.queue_redraw()


func _atualizar(_delta: float) -> void:
	pass


func _desenhar_tela(_canvas: CanvasItem) -> void:
	pass


func _ao_desenhar() -> void:
	if escurecer:
		_c.draw_rect(Rect2(Vector2.ZERO, VP), Color(0.02, 0.03, 0.06, 0.78))
	_desl = Vector2(sin(t * 61.0), cos(t * 53.0)) * 6.0 * _tremor
	_c.draw_set_transform(_desl, 0.0, Vector2.ONE)
	_desenhar_tela(_c)
	_c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _clarao.a > 0.0:
		_c.draw_rect(Rect2(Vector2.ZERO, VP), _clarao)


func chacoalhar(forca := 1.0) -> void:
	_tremor = maxf(_tremor, forca)


func clarear(cor: Color) -> void:
	_clarao = cor


# --- desenho ------------------------------------------------------------------------------------------

func txt(c: CanvasItem, fonte: String, pos: Vector2, s: String, cor: Color, alinhar := HORIZONTAL_ALIGNMENT_LEFT, largura := -1.0) -> void:
	s = s.replace("º", "°")
	var f := Assets.font(fonte)
	var fs := Assets.font_size(fonte)
	c.draw_string(f, pos + Vector2(1, 2), s, alinhar, largura, fs, Color(0, 0, 0, cor.a * 0.85))
	c.draw_string(f, pos, s, alinhar, largura, fs, cor)


func largura(fonte: String, s: String) -> float:
	return Assets.font(fonte).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, Assets.font_size(fonte)).x


## Texto que quebra em linhas dentro de `larg`; devolve quantas linhas ocupou (para empilhar o que vem depois).
func paragrafo(c: CanvasItem, fonte: String, pos: Vector2, s: String, larg: float, cor: Color, max_linhas := 6) -> int:
	var f := Assets.font(fonte)
	var fs := Assets.font_size(fonte)
	c.draw_multiline_string(f, pos + Vector2(1, 2), s, HORIZONTAL_ALIGNMENT_LEFT, larg, fs, max_linhas, Color(0, 0, 0, cor.a * 0.8))
	c.draw_multiline_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, larg, fs, max_linhas, cor)
	var linhas := f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, larg, fs, max_linhas).y / float(f.get_height(fs))
	return int(ceil(linhas))


func caixa(c: CanvasItem, nome: String, r: Rect2, margem: int, mod := Color.WHITE, escala := 2.0) -> void:
	if not _boxes.has(nome):
		var sb := StyleBoxTexture.new()
		sb.texture = Assets.tex("ui", nome)
		sb.texture_margin_left = margem
		sb.texture_margin_right = margem
		sb.texture_margin_top = margem
		sb.texture_margin_bottom = margem
		_boxes[nome] = sb
	var box: StyleBoxTexture = _boxes[nome]
	box.modulate_color = mod
	c.draw_set_transform(r.position, 0.0, Vector2(escala, escala))
	c.draw_style_box(box, Rect2(Vector2.ZERO, r.size / escala))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func tecla(c: CanvasItem, pos: Vector2, k: String, alfa := 1.0) -> float:
	var l := Assets.tex("ui", "key_left")
	var m := Assets.tex("ui", "key_tile")
	var r := Assets.tex("ui", "key_right")
	var tw := maxf(10.0, largura("adys_12", k))
	var tinta := Color(0.08, 0.09, 0.11, alfa)
	if l != null and m != null and r != null:
		c.draw_texture_rect(l, Rect2(pos, Vector2(9, 24)), false, Color(1, 1, 1, alfa))
		c.draw_texture_rect(m, Rect2(pos + Vector2(9, 0), Vector2(tw + 4.0, 24)), false, Color(1, 1, 1, alfa))
		c.draw_texture_rect(r, Rect2(pos + Vector2(9 + tw + 4.0, 0), Vector2(9, 24)), false, Color(1, 1, 1, alfa))
	var total := 18.0 + tw + 4.0
	c.draw_string(Assets.font("adys_12"), pos + Vector2(0, 17), k, HORIZONTAL_ALIGNMENT_CENTER, total, Assets.font_size("adys_12"), tinta)
	return total


## Um quadro de uma tira horizontal (as folhas de itens do SSF2: quadros lado a lado).
func quadro_de_tira(c: CanvasItem, textura: Texture2D, quadros: int, indice: int, centro: Vector2, escala: float, mod := Color.WHITE, rot := 0.0) -> void:
	if textura == null or quadros < 1:
		return
	var w := float(textura.get_width()) / float(quadros)
	var h := float(textura.get_height())
	var tam := Vector2(w, h) * escala
	c.draw_set_transform(centro, rot, Vector2.ONE)
	c.draw_texture_rect_region(textura, Rect2(-tam * 0.5, tam), Rect2(w * float(indice % quadros), 0, w, h), mod)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func carregar_png(caminho: String) -> Texture2D:
	return load(caminho) as Texture2D
