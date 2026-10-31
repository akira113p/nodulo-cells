extends CanvasLayer
## HUD da fusão de realidades, acima do HUD do jogo (camada 7). Cada elemento tem a própria
## função de desenho (_desenha_*): por enquanto só a barra de itens de nove espaços do mundo de blocos.

const Regras := preload("res://scripts/glitch/fusao_regras.gd")
const DcAssetsRef := preload("res://scripts/world/dc_assets.gd")
const MC := "res://assets/rea/minecraft_blocos/assets/minecraft/textures/block/"
const TEXTURAS := {"grama": "grass_block_side", "terra": "dirt", "pedra": "stone"}
const ESPACO := 40.0
const FOLGA := 4.0
const VOO_S := 0.45
const ESTRELAS_MAX := 6
const BRILHO_S := 1.5
const BRILHO_PASSO := 0.375  # 2,7 trocas por segundo: abaixo do limite de 2 Hz de piscada

var barra: Array = []
var estrelas := 0
var _estrela_t := 99.0
var _ultimo_slot := 0
var _desenho: Node2D
var _voos: Array[Dictionary] = []
var _tex := {}
var _fonte: Font
var _dem_dur := 0.0
var _dem_t := 0.0


func _ready() -> void:
	layer = 7
	_desenho = Node2D.new()
	_desenho.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_desenho.draw.connect(_desenha)
	add_child(_desenho)
	_fonte = ThemeDB.fallback_font
	set_process(false)


func barra_adiciona(tipo: String) -> void:
	var antes := barra
	barra = Regras.empilha(barra, tipo)
	_ultimo_slot = 0
	for i in barra.size():
		var a: Dictionary = antes[i] if i < antes.size() else {}
		if barra[i] != a:
			_ultimo_slot = i
			break
	_redesenha()


## "DEMITIDO" grande no centro por `dur` segundos (fonte do próprio projeto).
func demitido(dur: float) -> void:
	_dem_dur = maxf(dur, 0.01)
	_dem_t = 0.0
	set_process(true)
	_redesenha()


func demitido_ativo() -> bool:
	return _dem_dur > 0.0


func demitido_cancela() -> void:
	_dem_dur = 0.0
	_redesenha()


func limpa() -> void:
	demitido_cancela()
	barra = []
	_voos.clear()
	set_process(false)
	_redesenha()


## Acende mais uma estrela de procurado (a nova pisca por 1,5 s).
func acende_estrela() -> void:
	if estrelas >= ESTRELAS_MAX:
		return
	estrelas += 1
	_estrela_t = 0.0
	set_process(true)
	_redesenha()


func apaga_estrelas() -> void:
	estrelas = 0
	_estrela_t = 99.0
	_redesenha()


## Brilho da estrela nova em `t` segundos: pisca devagar e fica acesa depois de 1,5 s.
func estrela_brilho(t: float) -> float:
	if t >= BRILHO_S:
		return 1.0
	return 1.0 if int(floor(maxf(t, 0.0) / BRILHO_PASSO)) % 2 == 0 else 0.25


func visivel_barra() -> bool:
	for e in barra:
		if not (e as Dictionary).is_empty():
			return true
	return false


## Um bloquinho que sai de `de` (posição na tela) e voa até o espaço onde o item chegou.
func voa(tipo: String, de: Vector2) -> void:
	if _voos.size() < 8:
		_voos.append({"tipo": tipo, "de": de, "t": 0.0, "slot": _ultimo_slot})
		set_process(true)


func _process(delta: float) -> void:
	if _dem_dur > 0.0:
		_dem_t += delta
	if _estrela_t < BRILHO_S:
		_estrela_t += delta
	for i in range(_voos.size() - 1, -1, -1):
		_voos[i].t = float(_voos[i].t) + delta
		if float(_voos[i].t) >= VOO_S:
			_voos.remove_at(i)
	if _voos.is_empty() and _estrela_t >= BRILHO_S and _dem_dur <= 0.0:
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
	_desenha_estrelas(_desenho)
	if _dem_dur > 0.0:
		_desenha_demitido(_desenho)


func _estrela_rect(i: int) -> Rect2:
	return Rect2(_vp().x - 236.0 + i * 36.0, 114.0, 28.0, 28.0)  # abaixo do aviso do HUD (base em y 106)


func _desenha_estrelas(c: CanvasItem) -> void:
	if estrelas <= 0:
		return
	for i in ESTRELAS_MAX:
		var r := _estrela_rect(i)
		var ctr := r.get_center()
		var pts := PackedVector2Array()
		for k in 10:
			var a := -PI * 0.5 + k * PI / 5.0
			pts.append(ctr + Vector2(cos(a), sin(a)) * (13.0 if k % 2 == 0 else 5.5))
		if i < estrelas:
			var br := estrela_brilho(_estrela_t) if i == estrelas - 1 else 1.0
			c.draw_colored_polygon(pts, Color(1.0, 0.82, 0.18, br))
		else:
			c.draw_colored_polygon(pts, Color(0.1, 0.1, 0.12, 0.55))
		pts.append(pts[0])
		c.draw_polyline(pts, Color(0.0, 0.0, 0.0, 0.85) if i < estrelas else Color(0.3, 0.3, 0.34, 0.8), 1.5)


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
		var para := _espaco_rect(int(v.get("slot", 0))).position + Vector2(ESPACO * 0.5, ESPACO * 0.5)
		var p := Regras.lancamento(k, v.de, para, 40.0)
		var s2 := lerpf(22.0, 28.0, k)
		c.draw_texture_rect(tex2, Rect2(p - Vector2(s2, s2) * 0.5, Vector2(s2, s2)), false)


func _desenha_demitido(c: CanvasItem) -> void:
	var f: Font = DcAssetsRef.font("berylium_48")
	var base := DcAssetsRef.font_size("berylium_48")
	var size := base * 2
	var a := clampf(_dem_t / 0.25, 0.0, 1.0) * (1.0 - clampf((_dem_t - (_dem_dur - 0.3)) / 0.3, 0.0, 1.0))
	var k := lerpf(1.25, 1.0, clampf(_dem_t / 0.25, 0.0, 1.0))
	var vp := _vp()
	var txt := "DEMITIDO"
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * k
	var p := Vector2(vp.x * 0.5 - tw * 0.5, vp.y * 0.5 + size * 0.3 * k)
	c.draw_set_transform(p, 0.0, Vector2(k, k))
	for o in [Vector2(-3, 3), Vector2(3, 3), Vector2(0, 4)]:
		c.draw_string(f, o, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, a))
	c.draw_string(f, Vector2.ZERO, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.92, 0.12, 0.1, a))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
