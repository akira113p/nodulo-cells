extends Node2D
## A colisão das realidades: itens de outros universos (blocos do Minecraft, itens do Smash, o táxi do GTA) caem das rachaduras
## de realidade no teto de cada área, quebram, explodem e, de vez em quando, a gravidade vira e eles sobem. Só assets do REA.

const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const CAMINHO := "res://data/subsolo_chuva.json"
const LIMITE := 22
const TOPO := 340.0          # a rachadura nasce a tanto acima do estagiário (logo dentro da tela)
const COR_UNIVERSO := {"Minecraft": Color(0.35, 1.0, 0.5), "Super Smash Flash 2": Color(0.45, 0.65, 1.0), "GTA San Andreas": Color(1.0, 0.85, 0.3)}

var sub: Node                # DcSubsolo (vfx, sons, plataformas caídas)
var ativa := true
var _dados := {}
var _area := {}
var _id := ""
var _itens: Array = []
var _rachaduras: Array = []  # [{x, y, t, cor}]
var _fragmentos: Array = []
var _acc := 0.0
var _t := 0.0
var _inverso_t := 0.0
var _prox_inverso := 25.0
var _jogador := Vector2.ZERO
var _tex := {}
var _rng := RandomNumberGenerator.new()


static func carregar() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CAMINHO))


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dados = carregar()
	_rng.randomize()


func area(id: String) -> void:
	_id = id
	_area = Mapa.area(id) if id != "" else {}
	_itens.clear()
	_rachaduras.clear()
	_fragmentos.clear()
	_acc = 0.0
	_inverso_t = 0.0
	_prox_inverso = 18.0 + _rng.randf() * 14.0
	queue_redraw()


func contagem() -> int:
	return _itens.size()


func inverso() -> bool:
	return _inverso_t > 0.0


func universos_da_area(id: String) -> Array:
	var r := []
	var cfg: Dictionary = _dados["areas"].get(id, {})
	for k in cfg.get("itens", []):
		var u := String(_dados["itens"][k]["universo"])
		if not (u in r):
			r.append(u)
	return r


## Cria um item do tipo `chave` em `pos` (testes e eventos); falso se estourou o limite.
func criar(chave: String, pos: Vector2, sobe := false) -> bool:
	if _itens.size() >= LIMITE or not _dados["itens"].has(chave):
		return false
	var d: Dictionary = _dados["itens"][chave]
	_itens.append({"k": chave, "d": d, "p": pos, "v": Vector2(_rng.randf_range(-40.0, 40.0), -_rng.randf_range(160.0, 260.0) if sobe else _rng.randf_range(60.0, 140.0)),
		"rot": _rng.randf() * TAU, "w": _rng.randf_range(-3.0, 3.0), "estado": "cai", "t": 0.0, "sobe": sobe, "crack": 0.0})
	return true


func avancar(dt: float, jogador: Vector2) -> void:
	_jogador = jogador
	_t += dt
	if not ativa or _area.is_empty():
		queue_redraw()
		return
	var cfg: Dictionary = _dados["areas"].get(_id, {})
	if _inverso_t > 0.0:
		_inverso_t = maxf(0.0, _inverso_t - dt)
	else:
		_prox_inverso -= dt
		if _prox_inverso <= 0.0:
			_inverso_t = 3.2
			_prox_inverso = 22.0 + _rng.randf() * 18.0
	_acc += dt * float(cfg.get("taxa", 0.0))
	while _acc >= 1.0:
		_acc -= 1.0
		_nascer(cfg)
	for i in range(_rachaduras.size() - 1, -1, -1):
		_rachaduras[i]["t"] = float(_rachaduras[i]["t"]) + dt
		if float(_rachaduras[i]["t"]) > 0.9:
			_rachaduras.remove_at(i)
	for i in range(_itens.size() - 1, -1, -1):
		if _passo(_itens[i], dt):
			_itens.remove_at(i)
	for i in range(_fragmentos.size() - 1, -1, -1):
		var f: Dictionary = _fragmentos[i]
		f["t"] = float(f["t"]) + dt
		f["v"] = (f["v"] as Vector2) + Vector2(0.0, 900.0) * dt
		f["p"] = (f["p"] as Vector2) + (f["v"] as Vector2) * dt
		if float(f["t"]) > 0.7:
			_fragmentos.remove_at(i)
	queue_redraw()


func _nascer(cfg: Dictionary) -> void:
	var itens: Array = cfg.get("itens", [])
	if itens.is_empty():
		return
	var chave := String(itens[_rng.randi() % itens.size()])
	var d: Dictionary = _dados["itens"][chave]
	if bool(d.get("raro", false)) and _rng.randf() > 0.35:
		chave = String(itens[0] if String(itens[0]) != "gta_taxi" else itens[1])
		d = _dados["itens"][chave]
	var x := _jogador.x + _rng.randf_range(-650.0, 650.0)
	x = clampf(x, 40.0, float(_area["largura"]) - 40.0)
	if cfg.has("x_max"):
		x = minf(x, float(cfg["x_max"]))
	if _jogador.x > float(cfg.get("x_max", 1.0e9)) + 400.0:
		return
	var sobe := inverso()
	var y := _jogador.y + (TOPO + 120.0 if sobe else -TOPO)
	if criar(chave, Vector2(x, y), sobe):
		_rachaduras.append({"x": x, "y": y, "t": 0.0, "cor": COR_UNIVERSO.get(String(d["universo"]), Color.WHITE)})


## true = remover o item
func _passo(it: Dictionary, dt: float) -> bool:
	it["t"] = float(it["t"]) + dt
	var d: Dictionary = it["d"]
	var tipo := String(d["tipo"])
	match String(it["estado"]):
		"cai":
			var antes: Vector2 = it["p"]
			if bool(it["sobe"]):
				it["v"] = (it["v"] as Vector2) + Vector2(0.0, -120.0) * dt
				it["p"] = antes + (it["v"] as Vector2) * dt
				it["rot"] = float(it["rot"]) + float(it["w"]) * dt
				if float((it["p"] as Vector2).y) < _jogador.y - TOPO - 160.0:
					return true
				return false
			it["v"] = (it["v"] as Vector2) + Vector2(0.0, 1500.0) * dt
			it["p"] = antes + (it["v"] as Vector2) * dt
			it["rot"] = float(it["rot"]) + float(it["w"]) * dt
			var chao := _chao_em(float((it["p"] as Vector2).x), antes.y, float((it["p"] as Vector2).y))
			if chao > -1.0e8:
				it["p"] = Vector2((it["p"] as Vector2).x, chao)
				_impacto(it, tipo)
			elif float((it["p"] as Vector2).y) > float(_area["ground_y"]) + 40.0:
				return true
		"pousado":
			it["rot"] = lerpf(float(it["rot"]), 0.0, minf(dt * 10.0, 1.0))
			match tipo:
				"bloco":
					it["crack"] = minf(float(it["t"]) / 1.1, 1.0)
					if float(it["t"]) > 1.1:
						_quebrar(it)
						return true
				"bomba":
					if float(it["t"]) > float(d["pavio"]):
						_explodir(it, float(d["raio"]))
						return true
				"carro":
					if float(it["t"]) > 2.6:
						return true
				_:
					if float(it["t"]) > 3.0:
						return true
	return false


## altura de chão onde o item cruza (plataforma de cima ou o chão da área); -1e9 se ainda está no ar
func _chao_em(x: float, y0: float, y1: float) -> float:
	var melhor := -1.0e9
	var plats: Array = sub.plataformas_vivas() if sub != null and sub.has_method("plataformas_vivas") else _area.get("plataformas", [])
	for p in plats:
		var top := float(p["top_y"])
		if absf(x - float(p["x"])) <= float(p["half_w"]) and y0 <= top and y1 >= top:
			if melhor < -1.0e8 or top < melhor:
				melhor = top
	if _id != "fuga" and y0 <= float(_area["ground_y"]) and y1 >= float(_area["ground_y"]):
		var g := float(_area["ground_y"])
		if melhor < -1.0e8 or g < melhor:
			melhor = g
	return melhor


func _impacto(it: Dictionary, tipo: String) -> void:
	it["estado"] = "pousado"
	it["t"] = 0.0
	var p: Vector2 = it["p"]
	if sub != null and sub.vfx != null:
		sub.vfx.faisca(p, 1.0)
	match tipo:
		"carro":
			_explodir(it, 1.5)
			it["t"] = 0.0
			it["estado"] = "pousado"
		"item":
			it["v"] = Vector2.ZERO


func _explodir(it: Dictionary, escala: float) -> void:
	var p: Vector2 = it["p"]
	if sub != null and sub.vfx != null:
		sub.vfx.explosao(p, escala)
	if sub != null and sub.has_method("tocar_som"):
		sub.tocar_som("explosao", -14.0 if escala < 1.0 else -9.0)


func _quebrar(it: Dictionary) -> void:
	var p: Vector2 = it["p"]
	for i in 7:
		_fragmentos.append({"p": p + Vector2(_rng.randf_range(-14.0, 14.0), -_rng.randf_range(4.0, 24.0)), "v": Vector2(_rng.randf_range(-130.0, 130.0), -_rng.randf_range(120.0, 320.0)), "t": 0.0, "c": it["k"]})


func _textura(arq: String) -> Texture2D:
	if not _tex.has(arq):
		_tex[arq] = load(arq) as Texture2D
	return _tex[arq]


func _draw() -> void:
	for r in _rachaduras:
		_desenhar_rachadura(r)
	for it in _itens:
		_desenhar_item(it)
	for f in _fragmentos:
		var tex := _textura(String(_dados["itens"][f["c"]]["arquivo"]))
		var a := clampf(1.0 - float(f["t"]) / 0.7, 0.0, 1.0)
		if tex != null:
			draw_texture_rect_region(tex, Rect2((f["p"] as Vector2) - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), Rect2(4.0, 4.0, 4.0, 4.0), Color(1, 1, 1, a))


func _desenhar_rachadura(r: Dictionary) -> void:
	var t := float(r["t"])
	var a := clampf(minf(t / 0.12, (0.9 - t) / 0.4), 0.0, 1.0)
	var c: Color = r["cor"]
	var p := Vector2(float(r["x"]), float(r["y"]))
	var pts := PackedVector2Array()
	for k in 7:
		var u := float(k) / 6.0
		pts.append(p + Vector2(sin(float(k) * 2.3 + float(r["x"])) * 14.0, (u - 0.5) * 70.0))
	draw_polyline(pts, Color(c, 0.35 * a), 8.0)
	draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.9 * a), 2.0)


func _desenhar_item(it: Dictionary) -> void:
	var d: Dictionary = it["d"]
	var tex := _textura(String(d["arquivo"]))
	if tex == null:
		return
	var esc := float(d["escala"])
	var quadros := int(d.get("quadros", 1))
	var tam := Vector2(tex.get_width() / float(quadros), tex.get_height()) * esc
	var q := int(float(it["t"]) * 8.0) % quadros if quadros > 1 else 0
	var origem := Rect2(float(q) * tex.get_width() / float(quadros), 0.0, tex.get_width() / float(quadros), tex.get_height())
	if d.has("regiao"):  # um quadro de uma folha (o táxi: a vista lateral entre as 18 direções)
		var rg: Array = d["regiao"]
		origem = Rect2(float(rg[0]), float(rg[1]), float(rg[2]), float(rg[3]))
		tam = origem.size * esc
	var pavio := 1.0
	if String(d["tipo"]) == "bomba" and String(it["estado"]) == "pousado":
		pavio = 1.0 if int(float(it["t"]) * 8.0) % 2 == 0 else 0.45  # pisca antes de explodir
	var cor := Color(1.0, pavio, pavio, 1.0)
	var p: Vector2 = it["p"]
	# rastro de queda
	if String(it["estado"]) == "cai":
		for k in range(1, 4):
			var rastro := p - (it["v"] as Vector2).normalized() * float(k) * 14.0
			draw_set_transform(rastro, float(it["rot"]), Vector2.ONE)
			draw_texture_rect_region(tex, Rect2(-tam * 0.5, tam), origem, Color(1, 1, 1, 0.16 / float(k)))
	draw_set_transform(p + Vector2(0.0, -tam.y * 0.5 if String(it["estado"]) == "pousado" else 0.0), float(it["rot"]), Vector2.ONE)
	draw_texture_rect_region(tex, Rect2(-tam * 0.5, tam), origem, cor)
	if String(d["tipo"]) == "bloco" and float(it["crack"]) > 0.0:
		var est := mini(int(float(it["crack"]) * 9.0), 9)
		var rach := _textura("res://assets/rea/minecraft_blocos/assets/minecraft/textures/block/destroy_stage_%d.png" % est)
		if rach != null:
			draw_texture_rect(rach, Rect2(-tam * 0.5, tam), false, Color(1, 1, 1, 0.9))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
