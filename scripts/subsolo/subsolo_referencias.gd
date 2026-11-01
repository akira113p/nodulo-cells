extends Node2D
## Referências de outros universos espalhadas pelas áreas do Subsolo (data/subsolo_referencias.json): props (blocos do
## Minecraft, itens do Smash), mensagens de chão no estilo do Dark Souls e telas de terminal, aparições curtas dos
## personagens extraídos (surgem, fazem o gesto do jogo deles e somem) e sons. Só assets do REA; Dark Souls é só texto.

const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const Elenco := preload("res://scripts/subsolo/subsolo_elenco.gd")
const Homenagem := preload("res://scripts/subsolo/subsolo_homenagem.gd")
const CAMINHO := "res://data/subsolo_referencias.json"
const DOOR_X := 2480.0
const DISTANCIA_GESTO := 160.0
const DISTANCIA_SOME := 250.0
const MORTE_ENTRA := 0.6
const MORTE_FICA := 1.6
const MORTE_SAI := 0.8

signal som_tocado(id: String)

var _dados := {}
var _itens: Array = []
var _area := {}
var _elenco := {}
var _tex := {}
var _t := 0.0
var _jogador := Vector2.ZERO
var _morte_t := -1.0
var _camada: CanvasLayer
var _overlay: Node2D


static func carregar() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CAMINHO))


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dados = carregar()
	for p in Elenco.carregar():
		_elenco[String(p["id"])] = p
	_camada = CanvasLayer.new()
	_camada.layer = 57
	add_child(_camada)
	_overlay = Node2D.new()
	_overlay.draw.connect(_desenhar_morte)
	_camada.add_child(_overlay)


## Monta as referências da área ("" limpa).
func area(id: String) -> void:
	_itens.clear()
	_area = Mapa.area(id) if id != "" else {}
	if _area.is_empty():
		queue_redraw()
		return
	for r in _dados["referencias"]:
		if String(r["area"]) != id:
			continue
		var it := {"r": r, "alfa": 1.0 if String(r["tipo"]) == "prop" else 0.0, "gestos": 0, "gesto_t": -1.0, "tocado": false, "sumiu": false, "tempo": randf() * 2.0, "olha": 1}
		if String(r["tipo"]) == "aparicao":
			_carregar_personagem(it)
		_itens.append(it)
	queue_redraw()


func _carregar_personagem(it: Dictionary) -> void:
	var p: Dictionary = _elenco[String(it["r"]["personagem"])]
	it["p"] = p
	for tipo in ["idle", "gesto"]:
		var arq := String(p["arquivos"][tipo]["arquivo"])
		if not _tex.has(arq):
			_tex[arq] = load(arq) as Texture2D


func _item(id: String) -> Dictionary:
	for it in _itens:
		if String(it["r"]["id"]) == id:
			return it
	return {}


func alfa_de(id: String) -> float:
	return float(_item(id).get("alfa", 0.0))


func gestos_de(id: String) -> int:
	return int(_item(id).get("gestos", 0))


func morreu() -> void:
	_morte_t = 0.0
	_overlay.queue_redraw()


func morrendo() -> bool:
	return _morte_t >= 0.0


func _base_y(r: Dictionary) -> float:
	if r.has("plataforma"):
		return float(_area["plataformas"][int(r["plataforma"])]["top_y"])
	return float(_area["ground_y"])


func _pos(r: Dictionary) -> Vector2:
	return Vector2(float(r["x"]), _base_y(r))


func avancar(dt: float, jogador: Vector2) -> void:
	_t += dt
	_jogador = jogador
	if _morte_t >= 0.0:
		_morte_t += dt
		if _morte_t > MORTE_ENTRA + MORTE_FICA + MORTE_SAI:
			_morte_t = -1.0
		_overlay.queue_redraw()
	if _area.is_empty():
		return
	for it in _itens:
		var r: Dictionary = it["r"]
		var base := _pos(r)
		var d := jogador.distance_to(base)
		it["tempo"] = float(it["tempo"]) + dt
		match String(r["tipo"]):
			"texto":
				var alvo := clampf(1.0 - (absf(jogador.x - base.x) - 300.0) / 350.0, 0.0, 1.0) if absf(jogador.y - base.y) < 400.0 else 0.0
				it["alfa"] = move_toward(float(it["alfa"]), alvo, dt * 3.0)
			"som":
				if not bool(it["tocado"]) and jogador.x >= base.x:
					it["tocado"] = true
					_tocar(String(r["arquivo"]), float(r.get("db", -8.0)))
					som_tocado.emit(String(r["id"]))
			"aparicao":
				_aparicao(it, base, d, dt)
	queue_redraw()


func _aparicao(it: Dictionary, base: Vector2, d: float, dt: float) -> void:
	if bool(it["sumiu"]):
		return
	var r: Dictionary = it["r"]
	var feito := int(it["gestos"]) > 0 and float(it["gesto_t"]) < 0.0
	var alvo := 1.0 if d < float(r.get("ver", 800.0)) else 0.0
	if feito and d > DISTANCIA_SOME:
		alvo = 0.0
	it["alfa"] = move_toward(float(it["alfa"]), alvo, dt * 1.5)
	if feito and d > DISTANCIA_SOME and float(it["alfa"]) <= 0.0:
		it["sumiu"] = true
	it["olha"] = 1 if _jogador.x >= base.x else -1
	if d < DISTANCIA_GESTO and int(it["gestos"]) == 0 and float(it["alfa"]) > 0.5:
		it["gestos"] = 1
		it["gesto_t"] = 0.0
	if float(it["gesto_t"]) >= 0.0:
		it["gesto_t"] = float(it["gesto_t"]) + dt
		var f: Dictionary = it["p"]["arquivos"]["gesto"]
		if float(it["gesto_t"]) >= float(f["frames"]) / maxf(float(f["fps"]), 1.0):
			it["gesto_t"] = -1.0


func _tocar(arquivo: String, db: float) -> void:
	var s := load(arquivo) as AudioStream
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _textura(arq: String) -> Texture2D:
	if not _tex.has(arq):
		_tex[arq] = load(arq) as Texture2D
	return _tex[arq]


func _draw() -> void:
	for it in _itens:
		var r: Dictionary = it["r"]
		if float(it["alfa"]) <= 0.01:
			continue
		match String(r["tipo"]):
			"prop":
				_desenhar_prop(r)
			"texto":
				_desenhar_texto(r, float(it["alfa"]))
			"aparicao":
				_desenhar_aparicao(it)


func _desenhar_prop(r: Dictionary) -> void:
	var tex := _textura(String(r["arquivo"]))
	if tex == null:
		return
	var esc := float(r.get("escala", 2.0))
	var tam := tex.get_size() * esc
	var base := _pos(r)
	draw_set_transform(base, deg_to_rad(float(r.get("rot", 0.0))), Vector2.ONE)
	for k in int(r.get("n", 1)):
		draw_texture_rect(tex, Rect2(-tam.x * 0.5, -tam.y * float(k + 1), tam.x, tam.y), false, Color(0.82, 0.9, 1.0, 0.96))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _desenhar_texto(r: Dictionary, alfa: float) -> void:
	var fonte := ThemeDB.fallback_font
	var tam := 17
	var texto := String(r["texto"])
	var largura := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var base := _pos(r)
	if String(r.get("estilo", "mensagem")) == "terminal":
		var p := base + Vector2(-largura * 0.5, float(r.get("dy", -60.0)))
		draw_rect(Rect2(p + Vector2(-8.0, -tam - 2.0), Vector2(largura + 16.0, tam + 12.0)), Color(0.0, 0.05, 0.03, 0.7 * alfa))
		draw_string(fonte, p, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0.45, 1.0, 0.6, alfa))
		return
	# mensagem de chão: o texto laranja com uma poça de luz sob ele
	var p := base + Vector2(-largura * 0.5, float(r.get("dy", -34.0)))
	draw_set_transform(base + Vector2(0.0, -4.0), 0.0, Vector2(1.0, 0.22))
	draw_circle(Vector2.ZERO, largura * 0.45, Color(1.0, 0.62, 0.2, 0.2 * alfa))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_string_outline(fonte, p, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 4, Color(0.1, 0.04, 0.0, 0.85 * alfa))
	draw_string(fonte, p, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(1.0, 0.8, 0.4, alfa))


func _desenhar_aparicao(it: Dictionary) -> void:
	var gesto_ativo := float(it["gesto_t"]) >= 0.0
	var tipo := "gesto" if gesto_ativo else "idle"
	var p: Dictionary = it["p"]
	var f: Dictionary = p["arquivos"][tipo]
	var n := maxi(int(f["frames"]), 1)
	var fps := maxf(float(f["fps"]), 1.0)
	var q := mini(int(float(it["gesto_t"]) * fps), n - 1) if gesto_ativo else int(float(it["tempo"]) * fps) % n
	var w := float(f["w"])
	var h := float(f["h"])
	var id := String(p["id"])
	var esc := Homenagem.altura(id) / float(p.get("conteudo_h", h))
	var pe := Vector2(w * 0.5, float(p.get("pe_y", h)))
	var tex := _tex[String(f["arquivo"])] as Texture2D
	var alfa := float(it["alfa"])
	var base := _pos(it["r"])
	# um traço de luz fria ao surgir e sumir (a aparição "pisca" para dentro do mundo)
	draw_set_transform(base, 0.0, Vector2(float(it["olha"]), 1.0))
	draw_texture_rect_region(tex, Rect2(-pe.x * esc, -pe.y * esc, w * esc, h * esc), Rect2(float(q) * w, 0.0, w, h), Color(0.8, 0.92, 1.0, alfa * 0.95))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _desenhar_morte() -> void:
	if _morte_t < 0.0:
		return
	var tela := get_viewport().get_visible_rect().size
	var a := clampf(_morte_t / MORTE_ENTRA, 0.0, 1.0) if _morte_t < MORTE_ENTRA + MORTE_FICA else clampf(1.0 - (_morte_t - MORTE_ENTRA - MORTE_FICA) / MORTE_SAI, 0.0, 1.0)
	_overlay.draw_rect(Rect2(0.0, tela.y * 0.4, tela.x, tela.y * 0.2), Color(0.0, 0.0, 0.0, 0.72 * a))
	var fonte := ThemeDB.fallback_font
	var texto := String(_dados["morte"]["texto"])
	var tam := 72
	var larg := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	_overlay.draw_string(fonte, Vector2((tela.x - larg) * 0.5, tela.y * 0.5 + tam * 0.3), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0.72, 0.1, 0.08, a))
