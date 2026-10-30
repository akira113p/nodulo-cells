extends CanvasLayer
## HUD da fusão de realidades, acima do HUD do jogo (camada 6). Cada elemento tem a própria
## função de desenho (_desenha_*): por enquanto só a barra de itens de nove espaços do mundo de blocos.

const Regras := preload("res://scripts/glitch/fusao_regras.gd")
const MC := "res://assets/rea/minecraft_blocos/assets/minecraft/textures/block/"
const TEXTURAS := {"grama": "grass_block_side", "terra": "dirt", "pedra": "stone"}
const ESPACO := 40.0
const FOLGA := 4.0
const VOO_S := 0.45

var barra: Array = []
var _desenho: Node2D
var _voos: Array[Dictionary] = []
var _tex := {}
var _fonte: Font


func _ready() -> void:
	layer = 7
	_desenho = Node2D.new()
	_desenho.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_desenho.draw.connect(_desenha)
	add_child(_desenho)
	_fonte = ThemeDB.fallback_font
	set_process(false)


func barra_adiciona(tipo: String) -> void:
	barra = Regras.empilha(barra, tipo)
	_redesenha()


func limpa() -> void:
	barra = []
	_voos.clear()
	set_process(false)
	_redesenha()


func visivel_barra() -> bool:
	for e in barra:
		if not (e as Dictionary).is_empty():
			return true
	return false


## Um bloquinho que sai de `de` (posição na tela) e voa até o espaço onde o item chegou.
func voa(tipo: String, de: Vector2) -> void:
	if _voos.size() < 8:
		_voos.append({"tipo": tipo, "de": de, "t": 0.0})
		set_process(true)


func _process(delta: float) -> void:
	for i in range(_voos.size() - 1, -1, -1):
		_voos[i].t = float(_voos[i].t) + delta
		if float(_voos[i].t) >= VOO_S:
			_voos.remove_at(i)
	if _voos.is_empty():
		set_process(false)
	_redesenha()


func _redesenha() -> void:
	if _desenho != null:
		_desenho.queue_redraw()


func _textura(tipo: String) -> Texture2D:
	var nome: String = TEXTURAS.get(tipo, "")
	if nome == "":
		return null
	if not _tex.has(nome):
		var p := MC + nome + ".png"
		_tex[nome] = load(p) if ResourceLoader.exists(p) else null
	return _tex[nome]


func _vp() -> Vector2:
	return get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1152, 648)


func _desenha() -> void:
	if visivel_barra() or not _voos.is_empty():
		_desenha_barra(_desenho)


func _espaco_rect(i: int) -> Rect2:
	var vp := _vp()
	var larg := 9.0 * ESPACO + 8.0 * FOLGA
	return Rect2(vp.x * 0.5 - larg * 0.5 + i * (ESPACO + FOLGA), vp.y - 160.0, ESPACO, ESPACO)


func _desenha_barra(c: CanvasItem) -> void:
	for i in 9:
		var r := _espaco_rect(i)
		c.draw_rect(r, Color(0.08, 0.08, 0.1, 0.72))
		c.draw_rect(r, Color(0.55, 0.55, 0.58, 0.9), false, 2.0)
		if i < barra.size() and not (barra[i] as Dictionary).is_empty():
			var e: Dictionary = barra[i]
			var tex := _textura(String(e.tipo))
			if tex != null:
				c.draw_texture_rect(tex, Rect2(r.position + Vector2(6, 6), Vector2(28, 28)), false)
			var s := str(int(e.n))
			var w := _fonte.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			c.draw_string(_fonte, r.end - Vector2(w + 3.0, 4.0) + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0, 0, 0, 0.9))
			c.draw_string(_fonte, r.end - Vector2(w + 3.0, 4.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	for v in _voos:
		var k := clampf(float(v.t) / VOO_S, 0.0, 1.0)
		var tex2 := _textura(String(v.tipo))
		if tex2 == null:
			continue
		var para := _espaco_rect(0).position + Vector2(ESPACO * 0.5, ESPACO * 0.5)
		var p := Regras.lancamento(k, v.de, para, 40.0)
		var s2 := lerpf(22.0, 28.0, k)
		c.draw_texture_rect(tex2, Rect2(p - Vector2(s2, s2) * 0.5, Vector2(s2, s2)), false)
