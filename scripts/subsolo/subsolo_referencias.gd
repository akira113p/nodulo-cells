extends Node2D
## Referências de outros universos espalhadas pelas áreas do Subsolo (data/subsolo_referencias.json): props (blocos do
## Minecraft, itens do Smash), mensagens de chão no estilo do Dark Souls e telas de terminal, aparições curtas dos
## personagens extraídos (surgem, fazem o gesto do jogo deles e somem) e sons. Só assets do REA; Dark Souls é só texto.

const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const Elenco := preload("res://scripts/subsolo/subsolo_elenco.gd")
const Homenagem := preload("res://scripts/subsolo/subsolo_homenagem.gd")
const CAMINHO := "res://data/subsolo_referencias.json"
const MC := "res://assets/rea/subsolo_minecraft/"
const SKIN_ESCALA := 3.3   # px do jogo por pixel da skin (o Steve fica com ~105 px, a altura do estagiário)
const GATE_TOPO := 0.3     # o portal do chão é visto de cima, achatado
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
var vfx: Node2D          # SubsoloVfx (explosões e faíscas das referências)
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
		var it := {"r": r, "alfa": 1.0 if String(r["tipo"]) in ["prop", "portal_end"] else 0.0, "seq": -1.0, "feito": false, "x": float(r["x"]), "gestos": 0, "gesto_t": -1.0, "tocado": false, "sumiu": false, "tempo": randf() * 2.0, "olha": 1}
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
			"prop":
				_prop_vivo(it, base, d, dt)
			"olhos", "herobrine":
				_assombro(it, base, d, dt)
			"corrida":
				_corrida(it, base, d, dt)
			"creeper":
				_creeper(it, base, d, dt)
			"portal_end":
				_portal(it, base, d, dt)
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


## prop vivo: flutua e, se for a Smash Ball, estoura quando o estagiário encosta
func _prop_vivo(it: Dictionary, base: Vector2, d: float, dt: float) -> void:
	var r: Dictionary = it["r"]
	if bool(it["feito"]):
		return
	if String(r.get("toque", "")) == "estoura" and _jogador.distance_to(base + Vector2(0.0, -float(r.get("dy", -40.0)))) < 56.0:
		it["feito"] = true
		it["alfa"] = 0.0
		if vfx != null:
			vfx.explosao(base + Vector2(0.0, float(r.get("dy", -40.0))), 0.7)
			vfx.faisca(base + Vector2(0.0, float(r.get("dy", -40.0))), 4.0)
		_tocar("res://assets/rea/ssf2/sons/starkosound.ogg", -8.0)


## Herobrine (e os olhos dele no escuro): aparece de longe, perfeitamente parado, e some num quadro quando alguém chega perto
func _assombro(it: Dictionary, base: Vector2, d: float, dt: float) -> void:
	if bool(it["feito"]):
		return
	var r: Dictionary = it["r"]
	var perto := float(r.get("some_em", 380.0))
	if d < perto and float(it["alfa"]) > 0.0:
		it["alfa"] = 0.0
		it["feito"] = true
		return
	var alvo := 1.0 if d > perto + 40.0 and d < float(r.get("ver", 950.0)) else 0.0
	it["alfa"] = move_toward(float(it["alfa"]), alvo, dt * 2.5)


## Sonic cruza a tela correndo
func _corrida(it: Dictionary, base: Vector2, d: float, dt: float) -> void:
	if bool(it["feito"]):
		return
	if float(it["seq"]) < 0.0:
		if absf(_jogador.x - base.x) < float(it["r"].get("ver", 1000.0)):
			it["seq"] = 0.0
			it["x"] = _jogador.x - 900.0
			var voz: Array = _elenco["sonic"].get("vozes", [])
			if voz.size() > 2:
				_tocar(String(voz[2]), -5.0)
		return
	it["seq"] = float(it["seq"]) + dt
	it["x"] = float(it["x"]) + 1500.0 * dt
	it["alfa"] = 1.0
	if float(it["seq"]) > 2.4:
		it["feito"] = true
		it["alfa"] = 0.0


## Creeper: aparece, chega perto, incha e explode (de mentira: só o efeito)
func _creeper(it: Dictionary, base: Vector2, d: float, dt: float) -> void:
	if bool(it["feito"]):
		return
	if float(it["seq"]) < 0.0:
		it["alfa"] = move_toward(float(it["alfa"]), 1.0 if d < float(it["r"].get("ver", 900.0)) else 0.0, dt * 2.0)
		if d < 280.0 and float(it["alfa"]) > 0.5:
			it["seq"] = 0.0
		return
	it["seq"] = float(it["seq"]) + dt
	if float(it["seq"]) >= 1.5:
		it["feito"] = true
		it["alfa"] = 0.0
		if vfx != null:
			vfx.explosao(base, 1.0)
		_tocar("res://assets/rea/ssf2/sons/starkosound.ogg", -10.0)


## Portal do End 2D: os olhos de Ender entram um a um, o portal acende e o Steve sai dele andando
func _portal(it: Dictionary, base: Vector2, d: float, dt: float) -> void:
	var dx := absf(_jogador.x - base.x)
	if float(it["seq"]) < 0.0:
		if dx < float(it["r"].get("ver", 760.0)):
			it["seq"] = 0.0
		return
	var antes := float(it["seq"])
	it["seq"] = antes + dt
	if antes < 3.6 and float(it["seq"]) >= 3.6:
		_tocar("res://assets/rea/subsolo_ultrakill/sons/eletricidade.wav", -9.0)
	if antes < 4.8 and float(it["seq"]) >= 4.8 and vfx != null:
		vfx.faisca(base + Vector2(0.0, -20.0), 3.0)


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
				_desenhar_prop(r, it)
			"texto":
				_desenhar_texto(r, float(it["alfa"]))
			"aparicao":
				_desenhar_aparicao(it)
			"olhos":
				_desenhar_olhos(it)
			"herobrine":
				_desenhar_herobrine(it)
			"corrida":
				_desenhar_corrida(it)
			"creeper":
				_desenhar_creeper(it)
	for it in _itens:
		if String(it["r"]["tipo"]) == "portal_end":
			_desenhar_portal(it)


func _desenhar_prop(r: Dictionary, it: Dictionary = {}) -> void:
	if bool(it.get("feito", false)):
		return
	var tex := _textura(String(r["arquivo"]))
	if tex == null:
		return
	var esc := float(r.get("escala", 2.0))
	var quadros := int(r.get("quadros", 1))
	var tam := Vector2(tex.get_width() / float(quadros), tex.get_height()) * esc
	var base := _pos(r)
	var q := int(_t * 6.0) % quadros
	var bob := sin(_t * 2.2 + float(r["x"])) * float(r.get("flutua", 0.0))
	draw_set_transform(base + Vector2(0.0, bob - float(r.get("dy", 0.0))), deg_to_rad(float(r.get("rot", 0.0))), Vector2.ONE)
	if float(r.get("flutua", 0.0)) > 0.0:
		draw_circle(Vector2(0.0, -tam.y * 0.5), tam.x * 0.9, Color(0.6, 0.8, 1.0, 0.12 + 0.06 * sin(_t * 3.0)))
	for k in int(r.get("n", 1)):
		draw_texture_rect_region(tex, Rect2(-tam.x * 0.5, -tam.y * float(k + 1), tam.x, tam.y), Rect2(float(q) * tex.get_width() / float(quadros), 0.0, tex.get_width() / float(quadros), tex.get_height()), Color(0.82, 0.9, 1.0, 0.96))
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


# ---------------------------------------------------------------- Minecraft: Steve, Herobrine, Creeper e o portal

## uma parte da skin: `src` na skin (px), `pos`/`tam` e `pivo` em px de skin relativos ao pé; gira em torno do pivô
func _parte(skin: Texture2D, base: Vector2, dir: int, esc: float, src: Rect2, pos: Vector2, pivo: Vector2, ang: float, cor: Color) -> void:
	var t := Transform2D(0.0, Vector2(float(dir) * esc, esc), 0.0, base) * Transform2D(ang, pivo)
	draw_set_transform_matrix(t)
	draw_texture_rect_region(skin, Rect2(pos - pivo, src.size), src, cor)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Steve (ou Herobrine) de lado, andando para a direita: braços e pernas balançam
func _skin_de_lado(skin: Texture2D, base: Vector2, dir: int, tempo: float, andando: bool, cor: Color) -> void:
	var sw := sin(tempo * 8.0) * 0.7 if andando else 0.0
	var b := Vector2(0.0, -32.0)  # a skin tem 32 px; a origem fica no pé
	_parte(skin, base, dir, SKIN_ESCALA, Rect2(48, 52, 4, 12), b + Vector2(-2.0, 8.0), b + Vector2(0.0, 10.0), -sw, cor)   # braço de trás
	_parte(skin, base, dir, SKIN_ESCALA, Rect2(16, 52, 4, 12), b + Vector2(-2.0, 20.0), b + Vector2(0.0, 20.0), sw, cor)   # perna de trás
	_parte(skin, base, dir, SKIN_ESCALA, Rect2(16, 20, 4, 12), b + Vector2(-2.0, 8.0), b + Vector2(0.0, 8.0), 0.0, cor)    # corpo
	_parte(skin, base, dir, SKIN_ESCALA, Rect2(0, 8, 8, 8), b + Vector2(-4.0, 0.0), b + Vector2(0.0, 8.0), sin(tempo * 4.0) * 0.03, cor)  # cabeça
	_parte(skin, base, dir, SKIN_ESCALA, Rect2(0, 20, 4, 12), b + Vector2(-2.0, 20.0), b + Vector2(0.0, 20.0), -sw, cor)  # perna da frente
	_parte(skin, base, dir, SKIN_ESCALA, Rect2(40, 20, 4, 12), b + Vector2(-2.0, 8.0), b + Vector2(0.0, 10.0), sw, cor)    # braço da frente


## de frente; `braco` levanta o braço direito (aceno)
func _skin_de_frente(skin: Texture2D, base: Vector2, braco: float, cor: Color) -> void:
	var b := Vector2(0.0, -32.0)
	_parte(skin, base, 1, SKIN_ESCALA, Rect2(36, 52, 4, 12), b + Vector2(4.0, 8.0), b + Vector2(6.0, 10.0), 0.0, cor)
	_parte(skin, base, 1, SKIN_ESCALA, Rect2(4, 20, 4, 12), b + Vector2(-4.0, 20.0), b + Vector2(-2.0, 20.0), 0.0, cor)
	_parte(skin, base, 1, SKIN_ESCALA, Rect2(20, 52, 4, 12), b + Vector2(0.0, 20.0), b + Vector2(2.0, 20.0), 0.0, cor)
	_parte(skin, base, 1, SKIN_ESCALA, Rect2(20, 20, 8, 12), b + Vector2(-4.0, 8.0), b + Vector2(0.0, 8.0), 0.0, cor)
	_parte(skin, base, 1, SKIN_ESCALA, Rect2(8, 8, 8, 8), b + Vector2(-4.0, 0.0), b + Vector2(0.0, 8.0), 0.0, cor)
	_parte(skin, base, 1, SKIN_ESCALA, Rect2(44, 20, 4, 12), b + Vector2(-8.0, 8.0), b + Vector2(-6.0, 10.0), -braco, cor)


func _desenhar_herobrine(it: Dictionary) -> void:
	var a := float(it["alfa"])
	var skin := _textura(MC + "entity/player/wide/herobrine.png")
	if skin == null:
		return
	var base := _pos(it["r"])
	_skin_de_frente(skin, base, 0.0, Color(0.55, 0.62, 0.7, a))
	# os olhos brilham (4 px de skin viram um clarão branco)
	var olho := Vector2(float(base.x), base.y - 32.0 * SKIN_ESCALA + 4.0 * SKIN_ESCALA)
	for sx in [-2.5, 1.5]:
		draw_circle(olho + Vector2(sx * SKIN_ESCALA, 0.5 * SKIN_ESCALA), 11.0, Color(1, 1, 1, 0.22 * a * (0.7 + 0.3 * sin(_t * 5.0))))


func _desenhar_olhos(it: Dictionary) -> void:
	var a := float(it["alfa"]) * (0.5 + 0.5 * absf(sin(_t * 1.3)))
	var p := _pos(it["r"]) + Vector2(0.0, float(it["r"].get("dy", -120.0)))
	for sx in [-9.0, 9.0]:
		draw_circle(p + Vector2(sx, 0.0), 9.0, Color(1, 1, 1, 0.12 * a))
		draw_rect(Rect2(p + Vector2(sx - 3.0, -2.0), Vector2(6.0, 4.0)), Color(1, 1, 1, a))


func _desenhar_corrida(it: Dictionary) -> void:
	if float(it["seq"]) < 0.0 or bool(it["feito"]):
		return
	var f: Dictionary = _elenco["sonic"]["arquivos"]["corrida"]
	var tex := _textura(String(f["arquivo"]))
	if tex == null:
		return
	var w := float(f["w"])
	var h := float(f["h"])
	var esc := Homenagem.altura("sonic") / h
	var q := int(float(it["seq"]) * float(f["fps"])) % int(f["frames"])
	var base := _pos(it["r"])
	for k in range(4, -1, -1):
		var x := float(it["x"]) - float(k) * 46.0
		var a := (0.9 if k == 0 else 0.32 / float(k))
		draw_texture_rect_region(tex, Rect2(x - w * 0.5 * esc, base.y - h * esc, w * esc, h * esc), Rect2(float(q) * w, 0.0, w, h), Color(0.75, 0.88, 1.0, a))
	for k in 5:
		var ly := base.y - 14.0 - float(k) * 18.0
		draw_line(Vector2(float(it["x"]) - 200.0 - float(k) * 30.0, ly), Vector2(float(it["x"]) - 40.0, ly), Color(1, 1, 1, 0.35), 2.0)


func _desenhar_creeper(it: Dictionary) -> void:
	var a := float(it["alfa"])
	var skin := _textura(MC + "entity/creeper/creeper.png")
	if skin == null or a <= 0.01:
		return
	var base := _pos(it["r"])
	var inchar := 1.0 + (0.35 * clampf(float(it["seq"]) / 1.5, 0.0, 1.0) if float(it["seq"]) >= 0.0 else 0.0)
	var piscando := float(it["seq"]) >= 0.0 and int(float(it["seq"]) * 10.0) % 2 == 0
	var cor := Color(2.2, 2.2, 2.2, a) if piscando else Color(0.85, 0.95, 0.85, a)
	var e := SKIN_ESCALA * inchar
	draw_set_transform(base, 0.0, Vector2(e, e))
	draw_texture_rect_region(skin, Rect2(-4.0, -24.0, 8.0, 8.0), Rect2(8, 8, 8, 8), cor)
	draw_texture_rect_region(skin, Rect2(-4.0, -16.0, 8.0, 12.0), Rect2(20, 20, 8, 12), cor)
	draw_texture_rect_region(skin, Rect2(-4.0, -4.0, 4.0, 4.0), Rect2(4, 22, 4, 6), cor)
	draw_texture_rect_region(skin, Rect2(0.0, -4.0, 4.0, 4.0), Rect2(4, 22, 4, 6), cor)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## o portal do chão, visto de cima: 12 blocos de moldura (com os olhos), a superfície estrelada e o Steve saindo
func _desenhar_portal(it: Dictionary) -> void:
	var base := _pos(it["r"])
	var seq := float(it["seq"])
	var bloco := 16.0 * SKIN_ESCALA
	var topo_tex := _textura(MC + "block/end_portal_frame_top.png")
	var olho_tex := _textura(MC + "block/end_portal_frame_eye.png")
	var ender := _textura(MC + "item/ender_eye.png")
	var estrelas := _textura(MC + "entity/end_portal/end_portal.png")
	if topo_tex == null:
		return
	# posições da moldura numa grade 5x5 sem os cantos, achatada para parecer o chão
	var celulas := []
	for cx in 5:
		for cz in 5:
			var borda := cx == 0 or cx == 4 or cz == 0 or cz == 4
			if borda and not ((cx == 0 or cx == 4) and (cz == 0 or cz == 4)):
				celulas.append(Vector2i(cx, cz))
	var largura := bloco * 5.0
	var origem := base + Vector2(-largura * 0.5, -bloco * 5.0 * GATE_TOPO)
	var ativado := seq >= 3.6
	# fundo: de trás para frente (cz crescente)
	var interior := Rect2(origem + Vector2(bloco, bloco * GATE_TOPO), Vector2(bloco * 3.0, bloco * 3.0 * GATE_TOPO))
	for cz in 5:
		if cz == 1:
			_desenhar_interior(interior, estrelas, seq, ativado)
		if cz == 2 and seq >= 4.6:
			_desenhar_steve_do_portal(it, base, seq)
		for i in celulas.size():
			var c: Vector2i = celulas[i]
			if c.y != cz:
				continue
			var r := Rect2(origem + Vector2(float(c.x) * bloco, float(c.y) * bloco * GATE_TOPO), Vector2(bloco, bloco * GATE_TOPO))
			draw_texture_rect(topo_tex, r, false, Color(0.9, 0.98, 1.0))
			var tempo_olho := 0.25 * float(i)
			if seq >= tempo_olho:
				var queda := clampf(1.0 - (seq - tempo_olho) / 0.3, 0.0, 1.0)
				if queda > 0.0 and ender != null:
					draw_texture_rect(ender, Rect2(r.position + Vector2(r.size.x * 0.1, -queda * 60.0 - r.size.y * 0.9), Vector2(bloco * 0.8, bloco * 0.8)), false, Color(1, 1, 1, 1.0 - queda * 0.3))
				elif olho_tex != null:
					draw_texture_rect(olho_tex, r, false, Color(1.0, 1.0, 1.0))
	if ativado:
		# a coluna de luz do portal ativo
		var h := minf((seq - 3.6) * 260.0, 230.0)
		draw_rect(Rect2(interior.position.x, interior.position.y - h, interior.size.x, h), Color(0.3, 1.0, 0.85, 0.12 + 0.05 * sin(_t * 6.0)))
	if seq >= 8.2:
		_desenhar_steve_em_pe(it, base)


func _desenhar_interior(r: Rect2, estrelas: Texture2D, seq: float, ativado: bool) -> void:
	if not ativado:
		draw_rect(r, Color(0.02, 0.04, 0.05))
		return
	var a := clampf((seq - 3.6) / 1.0, 0.0, 1.0)
	draw_rect(r, Color(0.01, 0.07, 0.08, a))
	if estrelas != null:
		var n := float(estrelas.get_width())
		for k in 2:
			var off := fposmod(_t * (14.0 + 9.0 * float(k)), n - 64.0)
			draw_texture_rect_region(estrelas, r, Rect2(off, float(k) * 90.0, 64.0, 64.0 * GATE_TOPO * 1.2), Color(0.3, 1.0, 0.85, 0.42 * a))
	for k in 18:
		var fx := fposmod(sin(float(k) * 12.9898) * 43758.5, 1.0)
		var fy := fposmod(_t * (0.25 + fx * 0.3) + fx * 7.0, 1.0)
		draw_rect(Rect2(r.position + Vector2(fx * r.size.x, (1.0 - fy) * r.size.y - fy * 40.0), Vector2(3.0, 3.0)), Color(0.7, 1.0, 0.95, a * (1.0 - fy)))


func _desenhar_steve_do_portal(it: Dictionary, base: Vector2, seq: float) -> void:
	var skin := _textura(MC + "entity/player/wide/steve.png")
	var t := seq - 4.6
	var sobe := clampf(t / 1.0, 0.0, 1.0)
	var anda := clampf((t - 1.0) / 3.4, 0.0, 1.0)
	if anda >= 1.0:
		return
	var p := base + Vector2(lerpf(0.0, 250.0, anda), (1.0 - sobe) * 50.0 - 6.0)
	_skin_de_lado(skin, p, 1, t, anda > 0.0, Color(1, 1, 1, clampf(t / 0.5, 0.0, 1.0)))


func _desenhar_steve_em_pe(it: Dictionary, base: Vector2) -> void:
	var skin := _textura(MC + "entity/player/wide/steve.png")
	var t := float(it["seq"]) - 8.2
	var aceno := absf(sin(t * 5.0)) * 2.4 if t < 2.6 else 0.0
	_skin_de_frente(skin, base + Vector2(250.0, 0.0), aceno, Color.WHITE)
