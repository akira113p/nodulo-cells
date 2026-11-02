extends Node
## A Instabilidade da Realidade em espaço de mundo (criada pelo sistema.gd; o dc_world pergunta a ela na hora de desenhar cada textura). Um
## evento nasce num ponto e se espalha como uma frente (ver realidade_campo.gd): quando a frente alcança um objeto do cenário, de um
## personagem ou do exterior que se vê pela janela, ele é desenhado deslocado, duplicado em outras versões da realidade, escorrido em faixas
## de tinta, quebrado em placas, inclinado, invertido, repintado ou some, e depois tudo volta. Não guarda nem muda nenhum objeto: só decide
## como desenhar, então a restauração é perfeita por construção. Gatilhos: o alarme da Diretoria (rachadura na mesa que se espalha até a
## janela), a descida (duas realidades) e o corredor (varredura), e eventos periódicos enquanto o glitch do final roda, mais fortes com a
## intensidade dele. "Reduzir efeitos" corta a força para 40% e as placas, as faixas e a inversão.

const Campo := preload("res://scripts/glitch/realidade_campo.gd")
const Frente := preload("res://scripts/glitch/realidade_frente.gd")

var game: Node = null
var cfg: Dictionary = {}
var eventos: Array = []
var relogio := 0.0
var ativo := false
var reduzido := false
var disparados: Array = []  ## nomes dos eventos disparados (os testes e o gravador olham)
var _usados := 0
var _fase_antes := ""
var _proximo := -1.0
var _pendente: Array = []  ## eventos agendados: {em, preset, origem, forca}
var _rng := RandomNumberGenerator.new()
var _frente: Node2D = null
var _aranha_em := -10.0  ## quando o boneco levou o último empurrão do Aranhaverso


func _ready() -> void:
	cfg = Campo.carregar()
	_rng.seed = 4242


func disparar(preset: String, origem: Vector2, forca := 1.0, semente := -1) -> Dictionary:
	var ev := Campo.novo(cfg, preset, origem, forca * (0.4 if reduzido else 1.0), semente if semente >= 0 else _rng.randi() % 100000, relogio)
	if ev.is_empty():
		return {}
	eventos.append(ev)
	disparados.append(preset)
	ativo = true
	_tela(ev)
	return ev


func _process(delta: float) -> void:
	relogio += delta
	_usados = 0
	for i in range(eventos.size() - 1, -1, -1):
		if relogio - float(eventos[i]["t0"]) >= float(eventos[i]["dur"]):
			eventos.remove_at(i)
	ativo = not eventos.is_empty()
	if _frente == null and game != null and game.dc_world != null:
		_frente = Frente.new()
		_frente.real = self
		game.dc_world.add_child(_frente)
	_gatilhos()
	_boneco()


## O evento mais forte sobre um objeto de centro `centro`: [evento, intensidade] ou [] se nenhum o alcança.
func _melhor(centro: Vector2, cat: String) -> Array:
	var melhor: Array = []
	var forca := 0.0
	for ev in eventos:
		var i := Campo.intensidade(ev, cfg, centro, cat, relogio - float(ev["t0"]))
		if i > forca:
			forca = i
			melhor = [ev, i]
	return melhor


func _id(r: Rect2) -> int:
	return int(r.position.x) * 31 + int(r.position.y) * 17 + int(r.size.x) * 7


## Chamado pelo dc_world._draw_tex: devolve true se desenhou o objeto (distorcido) no lugar do desenho normal.
func desenhar(c: CanvasItem, t: Texture2D, r: Rect2, mod: Color, flip: bool, camada: String) -> bool:
	if _usados >= int(cfg.get("limite_por_quadro", 90)):
		return false
	var cat := Campo.categoria(camada)
	var m := _melhor(r.get_center(), cat)
	if m.is_empty():
		return false
	_usados += 1
	var ev: Dictionary = m[0]
	var op := Campo.operador(ev, cfg, _id(r), cat, float(m[1]), relogio - float(ev["t0"]), r.size, reduzido)
	_executar(c, t, r, mod, flip, op, int(ev["semente"]) + _id(r))
	return true


## Chamado pelo dc_world._tile (parede e chão): desenha em faixas verticais, cada uma com a sua intensidade, então a frente corre pela parede.
func desenhar_tile(c: CanvasItem, t: Texture2D, r: Rect2, escala: float, mod: Color, origem: Vector2, camada: String) -> bool:
	var cat := Campo.categoria(camada)
	if cat != "parede" and cat != "chao":
		return false
	var largura := 96.0
	var tocou := false
	var x := r.position.x
	while x < r.end.x:
		var faixa := Rect2(x, r.position.y, minf(largura, r.end.x - x), r.size.y)
		var m := _melhor(faixa.get_center(), cat)
		var src := Rect2((faixa.position - origem) / escala, faixa.size / escala)
		if m.is_empty() or _usados >= int(cfg.get("limite_por_quadro", 90)):
			c.draw_texture_rect_region(t, faixa, src, mod)
		else:
			tocou = true
			_usados += 1
			var ev: Dictionary = m[0]
			var op := Campo.operador(ev, cfg, _id(faixa), cat, float(m[1]), relogio - float(ev["t0"]), faixa.size, reduzido)
			if bool(op["sumir"]):
				c.draw_rect(faixa, Color(0.02, 0.02, 0.04, 0.9))
			else:
				for cp in op["copias"]:
					c.draw_texture_rect_region(t, Rect2(faixa.position + (cp["off"] as Vector2), faixa.size), src, mod * (cp["cor"] as Color) * Color(2, 2, 2, 1))
				c.draw_texture_rect_region(t, Rect2(faixa.position + (op["off"] as Vector2), faixa.size), src, mod * (op["paleta"] as Color))
				if int(op["escorrer"]) > 0:
					_pincelar(c, t, faixa, src, mod, int(ev["semente"]) + _id(faixa))
		x += largura
	return true if tocou else true


## Para os personagens (dc_world._draw_actors): {off, copias} se o evento alcança o personagem, senão {}.
func ator(id: String, centro: Vector2, tam: Vector2) -> Dictionary:
	if not ativo:
		return {}
	var m := _melhor(centro, "ator")
	if m.is_empty():
		return {}
	var ev: Dictionary = m[0]
	var op := Campo.operador(ev, cfg, id.hash(), "ator", float(m[1]), relogio - float(ev["t0"]), tam, reduzido)
	return {"off": op["off"], "copias": op["copias"], "sumir": op["sumir"]}


func _executar(c: CanvasItem, t: Texture2D, r: Rect2, mod: Color, flip: bool, op: Dictionary, sem: int) -> void:
	if bool(op["sumir"]):
		return
	var centro := r.get_center()
	var rr := Rect2(r.position, Vector2(-r.size.x, r.size.y)) if flip else r
	var esc: Vector2 = op["esc"]
	if bool(op["inverter"]):
		esc.y = -esc.y
	var base := Transform2D(float(op["rot"]), esc, float(op["skew"]), centro + (op["off"] as Vector2)) * Transform2D(0.0, Vector2.ONE, 0.0, -centro)
	for cp in op["copias"]:
		c.draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, 0.0, cp["off"]))
		c.draw_texture_rect(t, rr, false, mod * (cp["cor"] as Color) * Color(2, 2, 2, 1))
	c.draw_set_transform_matrix(base)
	c.draw_texture_rect(t, rr, false, mod * (op["paleta"] as Color))
	if int(op["escorrer"]) > 0:
		_escorrer(c, t, r, mod * (op["paleta"] as Color), flip, int(op["escorrer"]), float(op["comp"]), sem)
	for k in int(op["placas"]):
		_placa(c, t, r, mod, flip, k, sem)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


## Tinta que escorre: de uma linha da textura perto da base (80% da altura) saem colunas esticadas para baixo, em comprimentos diferentes.
func _escorrer(c: CanvasItem, t: Texture2D, r: Rect2, mod: Color, flip: bool, n: int, comp: float, sem: int) -> void:
	var tw := float(t.get_width())
	var th := float(t.get_height())
	var topo := r.position.y + r.size.y * 0.8
	for k in n:
		var u := Campo.sorteio(sem, k * 3 + 1)
		if u < 0.3:
			continue
		var col := (n - 1 - k) if flip else k
		var dx := r.position.x + r.size.x * float(k) / float(n)
		var cor: Color = Campo.Aranha.PALETA[int(Campo.sorteio(sem, k * 3 + 2) * 7.0) % 7]
		c.draw_texture_rect_region(t, Rect2(dx, topo, r.size.x / float(n) + 0.6, r.size.y * 0.2 + comp * u * u), Rect2(tw * float(col) / float(n), th * 0.8, tw / float(n), 2.0), mod * Color.WHITE.lerp(cor, 0.3) * Color(1.1, 1.1, 1.1, 1.0))


## Pincelada vertical numa faixa de parede ou chão: colunas estreitas em que uma só linha da textura é arrastada por toda a altura.
func _pincelar(c: CanvasItem, t: Texture2D, faixa: Rect2, src: Rect2, mod: Color, sem: int) -> void:
	for k in 10:
		if Campo.sorteio(sem, k * 3 + 1) < 0.5:
			continue
		var cor: Color = Campo.Aranha.PALETA[int(Campo.sorteio(sem, k * 3 + 2) * 7.0) % 7]
		var linha := src.position.y + src.size.y * Campo.sorteio(sem, k * 3 + 3)
		c.draw_texture_rect_region(t, Rect2(faixa.position.x + faixa.size.x * float(k) / 10.0, faixa.position.y, faixa.size.x / 10.0 + 0.6, faixa.size.y),
			Rect2(src.position.x + src.size.x * float(k) / 10.0, linha, src.size.x / 10.0, 1.0), mod * Color.WHITE.lerp(cor, 0.35))


func _placa(c: CanvasItem, t: Texture2D, r: Rect2, mod: Color, flip: bool, k: int, sem: int) -> void:
	var pts := Campo.placa(sem, k, r.size)
	if pts.size() < 3 or Geometry2D.triangulate_polygon(pts).is_empty():
		return
	var uvs := PackedVector2Array()
	var pos := PackedVector2Array()
	var desl := Vector2((Campo.sorteio(sem, k * 5 + 40) - 0.5) * 0.5 * r.size.x, (Campo.sorteio(sem, k * 5 + 41) - 0.5) * 0.3 * r.size.y).round()
	for p in pts:
		uvs.append(Vector2(1.0 - p.x / r.size.x if flip else p.x / r.size.x, p.y / r.size.y))
		pos.append(r.position + p + desl)
	var chapada := Campo.sorteio(sem, k * 5 + 42) < 0.4
	if chapada:
		var cor: Color = Campo.Aranha.PALETA[int(Campo.sorteio(sem, k * 5 + 43) * 7.0) % 7]
		c.draw_colored_polygon(pos, Color(cor, 0.8))
	else:
		c.draw_colored_polygon(pos, mod, uvs, t)
	c.draw_polyline(pos + PackedVector2Array([pos[0]]), Color(1, 1, 1, 0.7), 1.0)


# --- gatilhos -----------------------------------------------------------------------------------------

func _mesa() -> Vector2:
	var mundo = game.dc_world
	var melhor := Vector2(game.player.position.x + 260.0, game.ground_y - 60.0)
	var d_min := 1.0e9
	for d in mundo.layout.get("decor", []):
		var nome := String(d.get("c", d.get("o", "")))
		if nome.contains("desk"):
			var rc: Rect2 = mundo._decor_rect(d)
			var dist := absf(rc.get_center().x - game.player.position.x)
			if dist < d_min:
				d_min = dist
				melhor = rc.get_center()
	return melhor


func _gatilhos() -> void:
	if game == null or game.get("sacrificio") == null or game.dc_world == null:
		return
	var sac = game.sacrificio
	var g = sac.glitch
	var fase := String(sac.phase)
	reduzido = g != null and bool(g.get("reduced"))
	if fase != _fase_antes:
		match fase:
			"alarme":
				_pendente.append({"em": relogio + 1.5, "preset": "rachadura", "origem": "mesa", "forca": 1.0})
			"descer":
				_pendente.append({"em": relogio + 0.6, "preset": "duas_realidades", "origem": "jogador", "forca": 0.9})
			"corredor":
				_pendente.append({"em": relogio + 0.6, "preset": "varredura", "origem": "jogador", "forca": 0.9})
		_fase_antes = fase
		_proximo = relogio + 6.0
	for i in range(_pendente.size() - 1, -1, -1):
		if relogio >= float(_pendente[i]["em"]):
			var p: Dictionary = _pendente[i]
			_pendente.remove_at(i)
			if _visivel():
				disparar(String(p["preset"]), _mesa() if p["origem"] == "mesa" else _perto(), float(p["forca"]))
	# eventos periódicos enquanto o glitch do final roda, mais frequentes e fortes com a intensidade dele
	if g != null and g.running and fase in ["alarme", "descer", "corredor", "subsolo"] and _visivel() and relogio >= _proximo and not ativo:
		var inten := float(g.intensity)
		_proximo = relogio + lerpf(9.0, 4.0, clampf(inten, 0.0, 1.0))
		var nomes := ["rachadura", "duas_realidades", "varredura"]
		disparar(String(nomes[_rng.randi() % nomes.size()]), _perto(), clampf(0.55 + 0.45 * inten, 0.0, 1.0))


## Há cenário a distorcer: o mundo do dc_world ou as áreas do Subsolo.
func _visivel() -> bool:
	return game.dc_world.visible or String(game.sacrificio.phase) == "subsolo"


func _perto() -> Vector2:
	return Vector2(game.player.position.x + _rng.randf_range(-420.0, 420.0), game.ground_y - _rng.randf_range(40.0, 220.0))


# --- camadas que só complementam ----------------------------------------------------------------------------

func _glitch() -> Node:
	if game == null or game.get("sacrificio") == null:
		return null
	return game.sacrificio.glitch


## Na hora do disparo a tela leva um estalo de separação de cor e rasgo horizontal (o pedido do jogo passa pelas regras de segurança do glitch).
func _tela(ev: Dictionary) -> void:
	var g := _glitch()
	if g == null:
		return
	var i := clampf(float(ev["forca"]), 0.2, 1.0)
	g.request("rgb_split", {"i": i, "dur": 0.9, "scripted": true, "mute": true})
	g.request("h_tear", {"i": i, "dur": 0.5, "scripted": true, "mute": true})


## O boneco do estagiário acompanha: quando a frente o alcança ele ganha os cacos do Aranhaverso por um instante.
func _boneco() -> void:
	var g := _glitch()
	if g == null or not ativo or relogio - _aranha_em < 1.4 or game.get("player") == null:
		return
	var m := _melhor(game.player.position + Vector2(0.0, -40.0), "ator")
	if m.is_empty() or float(m[1]) < 0.5:
		return
	_aranha_em = relogio
	g.request("spider_verse", {"i": float(m[1]), "dur": 1.2, "scripted": true, "mute": true})
