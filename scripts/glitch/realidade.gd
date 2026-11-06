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
const Tinta := preload("res://assets/shaders/realidade_tinta.gdshader")
const Limpo := preload("res://scripts/subsolo/subsolo_limpo.gd")
## As camadas do dc_world que recebem a lavagem de tinta e a categoria de cada uma (que decide quanto ela demora a ser alcançada).
const CAMADAS := {"backdrop": "exterior", "wall": "parede", "props": "prop", "screens": "prop", "floor": "chao", "actors": "ator", "front_props": "prop", "foreground": "frente"}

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
var _tintas: Dictionary = {}  ## camada ou cena -> ShaderMaterial, só enquanto há evento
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
	_som(5, 0.0)
	get_tree().create_timer(0.18).timeout.connect(_som.bind(3, -1.0))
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
	_pintar()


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
	_executar(c, t, r, mod, flip, op)
	return true


## Chamado pelo dc_world._tile (parede e chão): eles não são deslocados em faixas (deixava emendas); a cor vem do shader da camada.
func desenhar_tile(_c: CanvasItem, _t: Texture2D, _r: Rect2, _escala: float, _mod: Color, _origem: Vector2, _camada: String) -> bool:
	return false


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


func _executar(c: CanvasItem, t: Texture2D, r: Rect2, mod: Color, flip: bool, op: Dictionary) -> void:
	if bool(op["sumir"]):
		return
	var centro := r.get_center()
	var rr := Rect2(r.position, Vector2(-r.size.x, r.size.y)) if flip else r
	var esc: Vector2 = op["esc"]
	if bool(op["inverter"]):
		esc.y = -esc.y
	for cp in op["copias"]:
		c.draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, 0.0, cp["off"]))
		c.draw_texture_rect(t, rr, false, mod * (cp["cor"] as Color) * Color(2, 2, 2, 1))
	c.draw_set_transform_matrix(Transform2D(float(op["rot"]), esc, float(op["skew"]), centro + (op["off"] as Vector2)) * Transform2D(0.0, Vector2.ONE, 0.0, -centro))
	c.draw_texture_rect(t, rr, false, mod)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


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
		_proximo = relogio + 20.0
	for i in range(_pendente.size() - 1, -1, -1):
		if relogio >= float(_pendente[i]["em"]):
			var p: Dictionary = _pendente[i]
			_pendente.remove_at(i)
			if _visivel():
				disparar(String(p["preset"]), _mesa() if p["origem"] == "mesa" else _perto(), float(p["forca"]))
	# eventos periódicos enquanto o glitch do final roda, mais frequentes e fortes com a intensidade dele
	if g != null and g.running and fase in ["alarme", "descer", "corredor", "subsolo"] and _visivel() and relogio >= _proximo and not ativo:
		var inten := float(g.intensity)
		var faixa: Array = Limpo.v("realidade", "intervalo", [45.0, 25.0]) if fase == "subsolo" else [45.0, 25.0]
		_proximo = relogio + lerpf(float(faixa[0]), float(faixa[1]), clampf(inten, 0.0, 1.0))  # raros: o glitch toda hora poluía a cena
		var nomes := ["rachadura", "duas_realidades", "varredura"]
		disparar(String(nomes[_rng.randi() % nomes.size()]), _perto(), clampf(0.55 + 0.45 * inten, 0.0, 1.0))


## Há cenário a distorcer: o mundo do dc_world ou as áreas do Subsolo.
func _visivel() -> bool:
	var sub = game.sacrificio.subsolo
	if sub != null and sub.has_method("tarefa_aberta") and sub.tarefa_aberta():
		return false  # com uma tarefa na tela a realidade não rasga o cenário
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
	_som(1, 0.0)
	g.request("spider_verse", {"i": float(m[1]), "dur": 1.2, "scripted": true, "mute": true})


# --- a lavagem de tinta (shader) ----------------------------------------------------------------------------

## Os desenhos do mundo que recebem o shader: as camadas do dc_world e, nas áreas do Subsolo, a cena delas.
func _alvos() -> Array:
	var alvos: Array = []
	if game.dc_world.visible:
		for nome in CAMADAS:
			var l = game.dc_world._layers.get(nome)
			if l != null:
				alvos.append([l, CAMADAS[nome]])
	var sub = game.sacrificio.subsolo
	if sub != null and String(game.sacrificio.phase) == "subsolo" and sub.get("_cena") != null:
		alvos.append([sub._cena, "prop"])
	return alvos


## Liga o material nos alvos enquanto há evento, atualiza o que ele precisa a cada quadro (o tempo vai em quadros de 12 por segundo, que é o
## que prende o ritmo) e tira o material no fim: sem evento o mundo volta a ser desenhado exatamente como antes.
func _pintar() -> void:
	if game == null or game.get("sacrificio") == null or game.dc_world == null:
		return
	if not ativo:
		for no in _tintas:
			if is_instance_valid(no):
				no.material = null
		_tintas.clear()
		return
	for par in _alvos():
		var no: CanvasItem = par[0]
		if not _tintas.has(no):
			var m := ShaderMaterial.new()
			m.shader = Tinta
			m.set_shader_parameter("atraso", float(cfg.get("atraso", {}).get(par[1], 0.0)))
			no.material = m
			_tintas[no] = m
	var a := PackedVector4Array([Vector4.ZERO, Vector4.ZERO])
	var b := PackedVector4Array([Vector4.ZERO, Vector4.ZERO])
	var cores := PackedVector4Array()
	cores.resize(6)
	var fps := float(cfg.get("fps", 12))
	for k in mini(2, eventos.size()):
		var ev: Dictionary = eventos[eventos.size() - 1 - k]
		var t := relogio - float(ev["t0"])
		a[k] = Vector4((ev["origem"] as Vector2).x, float(Campo.quadro(t, fps)) / fps, float(ev["vel"]), float(ev["dur"]))
		b[k] = Vector4(float(ev["forca"]) * (0.6 if reduzido else 1.0) * _quadro_limpo(ev, t), float(int(ev["semente"]) % 997) * 0.37, (ev["origem"] as Vector2).y, 0.0)
		var paleta: Array = cfg.get("presets", {}).get(String(ev["preset"]), {}).get("paleta", ["1c0b3d", "e0268f", "7af0ff"])
		for n in 3:
			var cor := Color(String(paleta[n]))
			cores[k * 3 + n] = Vector4(cor.r, cor.g, cor.b, 1.0)
	for no in _tintas:
		var m: ShaderMaterial = _tintas[no]
		m.set_shader_parameter("ev_a", a)
		m.set_shader_parameter("ev_b", b)
		m.set_shader_parameter("pal", cores)
		m.set_shader_parameter("chao", float(game.ground_y) + 30.0)


## Quadros presos em que a lavagem some e volta o desenho original (a gagueira do filme): no máximo um a cada 6 quadros e nunca no começo nem no
## fim, então nunca passa de 2 por segundo (o limite de flashes). Em "Reduzir efeitos" não há.
func _quadro_limpo(ev: Dictionary, t: float) -> float:
	var f := Campo.quadro(t, float(cfg.get("fps", 12)))
	if reduzido or t < 1.4 or float(ev["dur"]) - t < 1.4 or f % 6 != 5:
		return 1.0
	return 0.0 if Campo.sorteio(int(ev["semente"]), f) < 0.4 else 1.0


## Um estalo de som do glitch (os sons separados do vídeo de referência), no momento em que a cena muda.
func _som(clip: int, db: float) -> void:
	var sfx = get_parent().get("sfx_glitch") if get_parent() != null else null
	if sfx != null:
		sfx.estalo(clip, db)

