extends Node2D
## A colisão das realidades: itens de outros universos (blocos do Minecraft, itens do Smash, o táxi do GTA) caem das rachaduras
## de realidade no teto de cada área, quebram, explodem e, de vez em quando, a gravidade vira e eles sobem. Só assets do REA.

const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const CAMINHO := "res://data/subsolo_chuva.json"
const Limpo := preload("res://scripts/subsolo/subsolo_limpo.gd")
const LIMITE := 22
const TOPO := 340.0          # a rachadura nasce a tanto acima do estagiário (logo dentro da tela)
const COR_UNIVERSO := {"Minecraft": Color(0.35, 1.0, 0.5), "Super Smash Flash 2": Color(0.45, 0.65, 1.0), "GTA San Andreas": Color(1.0, 0.85, 0.3)}

var sub: Node                # DcSubsolo (vfx, sons, plataformas caídas)
var sacrificio: Node         # letterbox da invasão
var fx: Node2D               # efeitos pixel animados (SubsoloFx)
var _sup := Vector2.ZERO     # extensão x da última superfície em que algo pousou
var _criaturas: Array = []   # Pokémon que saem das Pokébolas
var _mundo := {}             # mini-evento: um "mundo" invade o piso por uns 10 s
var _prox_mundo := 30.0
var _invasao_t := -1.0
var _invasao_i := 0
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
	_criaturas.clear()
	_mundo = {}
	_prox_mundo = 22.0 + _rng.randf() * 18.0
	_invasao_t = -1.0
	queue_redraw()


## O estagiário inverte a gravidade (alavanca do hub)
func inverter(segundos: float) -> void:
	_inverso_t = maxf(_inverso_t, segundos)


## A invasão da antecâmara: um universo de cada vez rasga o teto e despeja a sua marca (letterbox durante)
func invasao() -> void:
	_invasao_t = 0.0
	_invasao_i = 0
	if sacrificio != null and sacrificio.has_method("letterbox_para"):
		sacrificio.letterbox_para(0.5)


func invadindo() -> bool:
	return _invasao_t >= 0.0


## O Núcleo cospe itens para fora da porta (a despedida): arcos para a esquerda
func cuspir(pos: Vector2) -> bool:
	var cfg: Dictionary = _dados["areas"].get("final", {})
	var itens: Array = cfg.get("itens", [])
	if itens.is_empty() or _area.is_empty():
		return false
	var chave := String(itens[_rng.randi() % itens.size()])
	return criar(chave, pos, false, Vector2(-_rng.randf_range(250.0, 620.0), -_rng.randf_range(380.0, 720.0)))


func mundo_ativo() -> String:
	return String(_mundo.get("nome", ""))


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
func criar(chave: String, pos: Vector2, sobe := false, vel := Vector2.ZERO) -> bool:
	if _itens.size() >= int(Limpo.v("chuva", "limite", LIMITE)) or not _dados["itens"].has(chave):
		return false
	var d: Dictionary = _dados["itens"][chave]
	_itens.append({"k": chave, "d": d, "p": pos, "v": vel if vel != Vector2.ZERO else Vector2(_rng.randf_range(-40.0, 40.0), -_rng.randf_range(160.0, 260.0) if sobe else _rng.randf_range(60.0, 140.0)),
		"rot": _rng.randf() * TAU, "w": _rng.randf_range(-3.0, 3.0), "estado": "cai", "t": 0.0, "sobe": sobe, "crack": 0.0})
	return true


func avancar(dt: float, jogador: Vector2) -> void:
	_jogador = jogador
	_t += dt
	if not ativa or _area.is_empty():
		queue_redraw()
		return
	var cfg: Dictionary = _dados["areas"].get(_id, {})
	_eventos(dt)
	var eventos_ok: bool = _id in Limpo.v("chuva", "eventos_em", [_id])
	if _inverso_t > 0.0:
		_inverso_t = maxf(0.0, _inverso_t - dt)
	else:
		_prox_inverso -= dt
		if _prox_inverso <= 0.0 and eventos_ok:
			_inverso_t = 3.2
			_prox_inverso = 22.0 + _rng.randf() * 18.0
	_acc += dt * float((Limpo.v("chuva", "taxa", {}) as Dictionary).get(_id, cfg.get("taxa", 0.0)))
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
	for i in range(_criaturas.size() - 1, -1, -1):
		_criaturas[i]["t"] = float(_criaturas[i]["t"]) + dt
		if float(_criaturas[i]["t"]) > 3.6:
			_criaturas.remove_at(i)
	for i in range(_fragmentos.size() - 1, -1, -1):
		var f: Dictionary = _fragmentos[i]
		f["t"] = float(f["t"]) + dt
		f["v"] = (f["v"] as Vector2) + Vector2(0.0, 900.0) * dt
		f["p"] = (f["p"] as Vector2) + (f["v"] as Vector2) * dt
		if float(f["t"]) > 0.7:
			_fragmentos.remove_at(i)
	queue_redraw()


func _fx(nome: String, pos: Vector2, escala := 1.0, cor := Color.WHITE, laco := false, aditivo := true, base := false, vida := -1.0) -> int:
	return fx.tocar(nome, pos, escala, cor, laco, aditivo, base, vida) if fx != null else -1


## a rachadura de onde o item cai: um vórtice da cor do universo, com anel e poeira de estrelas
func _rasgo(pos: Vector2, universo: String, grande := false) -> void:
	var cor: Color = Color.WHITE.lerp(COR_UNIVERSO.get(universo, Color.WHITE), 0.55)
	var e := 0.55 if grande else 0.34
	_fx("vortice", pos, e, Color(cor.r, cor.g, cor.b, 0.85), false, true, false, 1.2)
	_fx("anel_elden", pos, e * 0.8, Color(cor.r, cor.g, cor.b, 0.6), false, true, false, 1.0)
	_fx("poeira_estrelas", pos + Vector2(0.0, 24.0), e * 1.1, cor, false, true, false, 0.9)
	_rachaduras.append({"x": pos.x, "y": pos.y, "t": 0.0, "cor": cor})


func _eventos(dt: float) -> void:
	# mini-evento de mundo
	if _mundo.is_empty():
		_prox_mundo -= dt
		if _prox_mundo <= 0.0 and _id in Limpo.v("chuva", "eventos_em", [_id]):
			_mundo = {"nome": "end" if _rng.randf() < 0.5 else "minecraft", "t": 0.0, "lado": 1.0 if _rng.randf() < 0.5 else -1.0, "x_ref": _jogador.x, "faisca": 0.0}
			_prox_mundo = 35.0 + _rng.randf() * 25.0
	else:
		_mundo["t"] = float(_mundo["t"]) + dt
		_mundo["faisca"] = float(_mundo["faisca"]) - dt
		if float(_mundo["faisca"]) <= 0.0:
			_mundo["faisca"] = 0.45
			var mc := String(_mundo["nome"]) == "minecraft"
			_fx("constelacao", Vector2(_borda_mundo(), _jogador.y - 120.0 + _rng.randf_range(-260.0, 160.0)), 0.5, Color(0.5, 1.0, 0.6) if mc else Color(0.8, 0.5, 1.0), false, true, false, 1.0)
		if float(_mundo["t"]) > 10.0:
			_mundo = {}
	# a invasão da antecâmara
	if _invasao_t >= 0.0:
		_invasao_t += dt
		var roteiro := [[0.4, "mc_pedra", -320.0], [0.7, "mc_terra", 0.0], [1.0, "mc_tnt", 260.0], [1.6, "ssf2_bobomb", -200.0], [1.9, "ssf2_capsula", 120.0],
			[2.4, "gta_taxi", 60.0], [3.1, "ssf2_estrela", -100.0]]
		while _invasao_i < roteiro.size() and _invasao_t >= float(roteiro[_invasao_i][0]):
			var e: Array = roteiro[_invasao_i]
			var pos := Vector2(_jogador.x + float(e[2]), _jogador.y - TOPO)
			if criar(String(e[1]), pos):
				_rasgo(pos, String(_dados["itens"][e[1]]["universo"]), true)
			_invasao_i += 1
		if _invasao_t > 3.4 and _invasao_i == roteiro.size():
			_invasao_i += 1
			if sub != null and sub.vfx != null:
				for k in 4:
					sub.vfx.curto(Vector2(_jogador.x - 300.0 + 200.0 * float(k), float(_area["ground_y"]) - 10.0))
			if sub != null and sub.has_method("tocar_som"):
				sub.tocar_som("curto", -8.0)
		if _invasao_t > 4.8:
			_invasao_t = -1.0
			if sacrificio != null and sacrificio.has_method("letterbox_para"):
				sacrificio.letterbox_para(0.0)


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
		_rasgo(Vector2(x, y), String(d["universo"]))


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
			it["alvo"] = _alvo(float((it["p"] as Vector2).x), float((it["p"] as Vector2).y))
			if _bate(it) and (d.has("dano_queda") or d.has("cura") or d.has("efeito") or tipo in ["caixa", "capsula"]):
				if _interagir(it, true):
					return true
			var chao := _chao_em(float((it["p"] as Vector2).x), antes.y, float((it["p"] as Vector2).y))
			if chao > -1.0e8:
				it["p"] = Vector2((it["p"] as Vector2).x, chao)
				_impacto(it, tipo)
			elif float((it["p"] as Vector2).y) > float(_area["ground_y"]) + 40.0:
				return true
		"desliza":
			var p: Vector2 = it["p"]
			var sup: Vector2 = it["sup"]
			p.x += float(it["vx"]) * dt
			if p.x < sup.x + 14.0 or p.x > sup.y - 14.0:
				it["vx"] = -float(it["vx"])
				p.x = clampf(p.x, sup.x + 14.0, sup.y - 14.0)
				if sub != null and sub.vfx != null:
					sub.vfx.faisca(p, 1.0)
			it["p"] = p
			it["rot"] = float(it["rot"]) + float(it["vx"]) * dt * 0.05
			if _bate(it) and d.has("dano_toque"):
				if _interagir(it, false):
					return true
			if float(it["t"]) > 6.0:
				return true
		"pousado":
			it["rot"] = lerpf(float(it["rot"]), 0.0, minf(dt * 10.0, 1.0))
			if _bate(it) and (d.has("cura") or d.has("efeito") or d.has("dano_toque") or tipo in ["caixa", "capsula"]):
				if _interagir(it, false):
					return true
			match tipo:
				"pokebola":
					if float(it["t"]) > 0.55 and not bool(it.get("solto", false)):
						it["solto"] = true
						var nomes: Array = _dados.get("pokemon", [])
						if not nomes.is_empty():
							_criaturas.append({"nome": String(nomes[_rng.randi() % nomes.size()]), "p": it["p"], "t": 0.0})
					if float(it["t"]) > 2.4:
						return true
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
				_sup = Vector2(float(p["x"]) - float(p["half_w"]), float(p["x"]) + float(p["half_w"]))
	if _id != "fuga" and y0 <= float(_area["ground_y"]) and y1 >= float(_area["ground_y"]):
		var g := float(_area["ground_y"])
		if melhor < -1.0e8 or g < melhor:
			melhor = g
			_sup = Vector2(0.0, float(_area["largura"]))
	return melhor


func _impacto(it: Dictionary, tipo: String) -> void:
	it["estado"] = "pousado"
	it["t"] = 0.0
	var p: Vector2 = it["p"]
	if sub != null and sub.vfx != null:
		sub.vfx.faisca(p, 1.0)
	_fx("poeira_estrelas", p, 0.55, Color(1, 1, 1, 0.9), false, false, true)
	match tipo:
		"carro":
			_explodir(it, 1.5)
			it["t"] = 0.0
			it["estado"] = "pousado"
		"item":
			it["v"] = Vector2.ZERO
		"casco":
			it["estado"] = "desliza"
			it["sup"] = _sup
			it["vx"] = 320.0 if _rng.randf() < 0.5 else -320.0
			it["t"] = 0.0


func _explodir(it: Dictionary, escala: float) -> void:
	var p: Vector2 = it["p"]
	var d: Dictionary = it["d"]
	var raio_px := float(d.get("raio_dano", 100.0))
	if sub != null and sub.vfx != null:
		sub.vfx.faisca(p + Vector2(0.0, -20.0), 4.0)
		sub.vfx._flash(0.4)
	if String(d["tipo"]) == "carro":
		_fx("explosao_a", p + Vector2(0.0, -80.0), raio_px / 150.0 * 0.6)
		for k in 3:
			_fx("fogo_rapido", p + Vector2(-60.0 + 60.0 * float(k), 0.0), 0.9, Color.WHITE, false, true, true, 2.4)
	elif String(d["tipo"]) == "bomba" and raio_px < 130.0:
		_fx("kabooms", p + Vector2(0.0, -40.0), raio_px / 120.0 * 0.42)
	else:
		_fx("explosao_a", p + Vector2(0.0, -50.0), raio_px / 150.0 * 0.5)
	if sub != null and sub.has_method("tocar_som"):
		sub.tocar_som("explosao", -14.0 if escala < 1.0 else -9.0)
	_tocar("res://assets/rea/subsolo_minecraft/sons/%s.ogg" % ("explosao" if escala < 1.0 else "explosao_2"), -6.0)
	# o dano da explosão: cheio no centro, metade na borda; e a câmera treme
	if d.has("dano") and sub != null and sub.has_method("dano"):
		var dist := _jogador.distance_to(p + Vector2(0.0, -40.0))
		var raio := float(d.get("raio_dano", 120.0))
		if dist < raio:
			sub.dano(float(d["dano"]) * lerpf(1.0, 0.5, dist / raio), p)
	if sacrificio != null and sacrificio.get("shake") != null:
		sacrificio.shake = maxf(float(sacrificio.get("shake")), 0.25 + 0.1 * escala)


func _quebrar(it: Dictionary) -> void:
	var p: Vector2 = it["p"]
	_fx("impacto", p + Vector2(0.0, -20.0), 0.32, Color(1, 1, 1, 0.9))
	for i in 7:
		_fragmentos.append({"p": p + Vector2(_rng.randf_range(-14.0, 14.0), -_rng.randf_range(4.0, 24.0)), "v": Vector2(_rng.randf_range(-130.0, 130.0), -_rng.randf_range(120.0, 320.0)), "t": 0.0, "c": it["k"]})


func _tocar(arquivo: String, db: float) -> void:
	var st := load(arquivo) as AudioStream
	if st == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## o item encosta no corpo do estagiário?
func _bate(it: Dictionary) -> bool:
	var p: Vector2 = it["p"]
	var meia := 30.0 + float(it["d"].get("escala", 2.0)) * 5.0
	return absf(p.x - _jogador.x) < meia and p.y > _jogador.y - 120.0 and p.y < _jogador.y + 14.0


## onde o item vai pousar (a sombra de aviso): a plataforma logo abaixo ou o chão da área
func _alvo(x: float, y: float) -> float:
	var melhor := 1.0e9
	for p in (sub.plataformas_vivas() if sub != null and sub.has_method("plataformas_vivas") else _area.get("plataformas", [])):
		var top := float(p["top_y"])
		if absf(x - float(p["x"])) <= float(p["half_w"]) and top >= y - 4.0 and top < melhor:
			melhor = top
	if _id != "fuga":
		melhor = minf(melhor, float(_area["ground_y"]))
	return melhor


## o que cada item faz quando encosta/cai no estagiário. true = o item acabou
func _interagir(it: Dictionary, caindo: bool) -> bool:
	var d: Dictionary = it["d"]
	var tipo := String(d["tipo"])
	var p: Vector2 = it["p"]
	if sub == null:
		return false
	if caindo and d.has("dano_queda"):
		if sub.dano(float(d["dano_queda"]), p):
			_tocar("res://assets/rea/subsolo_minecraft/sons/%s.ogg" % String(d.get("som_impacto", "pedra_quebra")), -4.0)
			if sub.vfx != null:
				sub.vfx.faisca(p, 3.0)
			it["estado"] = "pousado"
			it["v"] = Vector2.ZERO
			return String(d["tipo"]) == "bloco"
		return false
	if d.has("cura"):
		sub.curar(float(d["cura"]))
		_fx("bolhas_magicas", _jogador + Vector2(0.0, -50.0), 0.9, Color(0.6, 1.0, 0.6), false, true, false, 1.1)
		_tocar("res://assets/rea/subsolo_minecraft/sons/%s.ogg" % ("xp" if float(d["cura"]) < 15.0 else "comer"), -5.0)
		if sub.vfx != null:
			sub.vfx.faisca(p + Vector2(0.0, -30.0), 3.0)
		return true
	if String(d.get("efeito", "")) == "estrela":
		sub.invulneravel(6.0)
		_tocar("res://assets/rea/ssf2/sons/narrator_go.ogg", -9.0)
		if sub.vfx != null:
			sub.vfx.faisca(p + Vector2(0.0, -30.0), 5.0)
		return true
	if d.has("dano_toque"):
		if sub.dano(float(d["dano_toque"]), p):
			if sub.vfx != null:
				sub.vfx.faisca(p, 3.0)
			return true
		return false
	if tipo == "caixa" or tipo == "capsula":
		var sorteio: Array = _dados.get("capsula_sorteio" if tipo == "capsula" else "caixa_sorteio", [])
		if not sorteio.is_empty():
			var chave := String(sorteio[_rng.randi() % sorteio.size()])
			criar(chave, p + Vector2(0.0, -40.0), false, Vector2(_rng.randf_range(-60.0, 60.0), -280.0))
		_tocar("res://assets/rea/subsolo_minecraft/sons/pedra_quebra.ogg", -6.0)
		for k in 6:
			_fragmentos.append({"p": p + Vector2(_rng.randf_range(-14.0, 14.0), -_rng.randf_range(4.0, 28.0)), "v": Vector2(_rng.randf_range(-160.0, 160.0), -_rng.randf_range(120.0, 340.0)), "t": 0.0, "c": it["k"]})
		return true
	return false


func _textura(arq: String) -> Texture2D:
	if not _tex.has(arq):
		_tex[arq] = load(arq) as Texture2D
	return _tex[arq]


func _draw() -> void:
	if not _mundo.is_empty():
		_desenhar_mundo()
	for r in _rachaduras:
		_desenhar_rachadura(r)
	for it in _itens:
		_desenhar_aviso(it)
	for it in _itens:
		_desenhar_item(it)
	for c in _criaturas:
		_desenhar_criatura(c)
	for f in _fragmentos:
		var tex := _textura(String(_dados["itens"][f["c"]]["arquivo"]))
		var a := clampf(1.0 - float(f["t"]) / 0.7, 0.0, 1.0)
		if tex != null:
			draw_texture_rect_region(tex, Rect2((f["p"] as Vector2) - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), Rect2(4.0, 4.0, 4.0, 4.0), Color(1, 1, 1, a))


func _desenhar_rachadura(r: Dictionary) -> void:
	return  # o vórtice animado (SubsoloFx) desenha a rachadura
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
	if String(d["tipo"]) == "pokebola":
		q = mini(int(float(it["t"]) * 5.0), quadros - 1) if String(it["estado"]) == "pousado" else 0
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


## Um "mundo" invade o cenário em uma FAIXA que avança do lado, até ~340 px do estagiário (nunca em cima dele), e recua: dentro da
## faixa o piso e as plataformas viram grama (Minecraft) ou pedra do End; a fronteira treme com pixels se desfazendo e faíscas.
func _borda_mundo() -> float:
	var t := float(_mundo["t"])
	var k := 0.0
	if t < 4.0:
		k = smoothstep(0.0, 4.0, t)
	elif t < 7.0:
		k = 1.0
	else:
		k = 1.0 - smoothstep(7.0, 10.0, t)
	return float(_mundo["x_ref"]) + float(_mundo["lado"]) * lerpf(1150.0, 360.0, k)


func _desenhar_mundo() -> void:
	var lado := float(_mundo["lado"])
	var xb := _borda_mundo()
	var mc := String(_mundo["nome"]) == "minecraft"
	var cor := Color(0.25, 0.95, 0.35) if mc else Color(0.65, 0.3, 1.0)
	var fim := xb + lado * 1500.0
	var faixa := Rect2(minf(xb, fim), _jogador.y - 900.0, absf(fim - xb), 1800.0)
	draw_rect(faixa, Color(cor.r, cor.g, cor.b, 0.10))
	var tex := _textura("res://assets/rea/minecraft_blocos/assets/minecraft/textures/block/grass_block_side.png" if mc else "res://assets/rea/subsolo_minecraft/block/end_stone.png")
	var b := 48.0
	var tops: Array = [] if _id == "fuga" else [[faixa.position.x, faixa.end.x, float(_area["ground_y"])]]
	for p in (sub.plataformas_vivas() if sub != null and sub.has_method("plataformas_vivas") else []):
		var x0 := maxf(float(p["x"]) - float(p["half_w"]), faixa.position.x)
		var x1 := minf(float(p["x"]) + float(p["half_w"]), faixa.end.x)
		if x1 > x0 and absf(float(p["top_y"]) - _jogador.y) < 800.0:
			tops.append([x0, x1, float(p["top_y"])])
	if tex != null:
		for tp in tops:
			var x := floorf(float(tp[0]) / b) * b
			while x < float(tp[1]):
				draw_texture_rect(tex, Rect2(x, float(tp[2]) - 2.0, b, b), false, Color(1, 1, 1, 0.92))
				x += b
	# a fronteira: linha torta que treme + barras de pixel que se soltam
	var pts := PackedVector2Array()
	for k in 40:
		var y := _jogador.y - 600.0 + float(k) * 32.0
		pts.append(Vector2(xb + sin(float(k) * 1.7 + _t * 9.0) * 9.0 + sin(float(k) * 0.6 - _t * 4.0) * 14.0, y))
	draw_polyline(pts, Color(cor.r, cor.g, cor.b, 0.35), 10.0)
	draw_polyline(pts, Color(1, 1, 1, 0.85), 2.0)
	for k in 14:
		var h := fposmod(sin(float(k) * 91.7) * 4321.0, 1.0)
		var y := _jogador.y - 560.0 + h * 1100.0
		var dx := fposmod(_t * (40.0 + 90.0 * h) + h * 200.0, 120.0) * lado
		draw_rect(Rect2(xb + dx, y, 14.0 + 22.0 * h, 6.0), Color(cor.r, cor.g, cor.b, 0.6 * (1.0 - absf(dx) / 120.0)))


func _desenhar_criatura(c: Dictionary) -> void:
	var tex := _textura("res://assets/rea/ssf2/pokemon/%s.png" % c["nome"])
	if tex == null:
		return
	var t := float(c["t"])
	var esc := 80.0 / float(tex.get_height())
	var tam := tex.get_size() * esc
	var a := clampf(minf(t / 0.2, (3.6 - t) / 0.6), 0.0, 1.0)
	var pulo := absf(sin(t * 6.0)) * 26.0
	var p: Vector2 = c["p"]
	draw_texture_rect(tex, Rect2(p.x - tam.x * 0.5 + t * 22.0, p.y - tam.y - pulo, tam.x, tam.y), false, Color(1, 1, 1, a))


## a sombra vermelha que cresce onde um item perigoso vai cair (justo: dá para sair do caminho)
func _desenhar_aviso(it: Dictionary) -> void:
	var d: Dictionary = it["d"]
	if not bool(d.get("perigo", false)) or String(it["estado"]) != "cai" or bool(it["sobe"]) or not it.has("alvo"):
		return
	var p: Vector2 = it["p"]
	var chao := float(it["alvo"])
	var falta := chao - p.y
	if falta <= 0.0 or falta > 700.0:
		return
	var a := clampf(1.0 - falta / 700.0, 0.0, 1.0)
	var raio := (float(d.get("raio_dano", 60.0)) * 0.35 + 24.0)
	draw_set_transform(Vector2(p.x, chao), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, raio, Color(1.0, 0.15, 0.1, 0.18 + 0.4 * a))
	draw_arc(Vector2.ZERO, raio, 0.0, TAU, 28, Color(1.0, 0.45, 0.3, 0.5 * a), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
