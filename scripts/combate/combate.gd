extends Node2D
## O combate do Subsolo: o estagiário ataca com o Abridor de Cartas (X ou botão esquerdo, combo de 3), atira com o Estilingue (Z ou botão
## direito) e bebe o Café do RH (Q); os monstros do Dead Cells aparecem pelo percurso, mais fortes quanto mais perto do fim, e nunca nas áreas
## dos NPCs nem enquanto ele faz uma tarefa. Morrer devolve ao início do trecho (o checkpoint do Subsolo). Dados em data/combate.json.

const Inimigo := preload("res://scripts/combate/inimigo.gd")
const Entrega := preload("res://scripts/combate/combate_entrega.gd")
const Spawns := preload("res://scripts/combate/combate_spawns.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const Arquivos := preload("res://scripts/sistema/arquivos.gd")
const DADOS := "res://data/combate.json"
const SONS := "res://assets/audio/combate/"

signal inimigo_morto(id: String)
signal equipamento_mudou

var sub: Node
var game: Node
var sacrificio: Node
var dados := {}
var inimigos: Array = []
var flechas: Array = []
var granadas: Array = []
var aneis: Array = []
var textos: Array = []
var entrega: Node2D
var hud: Control
var brilho_hud := 0.0  ## segundos de brilho nos três espaços do HUD, quando a cena de entrega acaba
var _icones := {}

var tem_espada := false
var tem_arco := false
var cafe := 0
var cafe_max := 3
var abates := 0

var atk_i := -1
var atk_t := -1.0
var combo_prox := 0
var combo_t := 0.0
var _fila := false
var _acertou := false
var arco_t := -1.0
var arco_recarga := 0.0
var _flecha_solta := false
var beber_t := -1.0
var dano_t := 0.0
var _sons := {}
var mortos_fixos := {}  ## índices dos monstros derrotados antes do checkpoint atual: ficam mortos
var abates_desde_cp: Array = []  ## índices dos derrotados depois dele: voltam se o estagiário morrer
var _specs: Array = []
var _cp_visto := Vector2.ZERO
const SOM_PREFIXO := {"golpe": "golpe_espada", "acerto": "acerto_carne", "morte": "zumbi_morte", "flecha": "arco_disparo", "flecha_inimigo": "arqueiro_tiro",
	"granada": "granadeiro_arremesso", "explosao": "granada_explosao", "cafe": "pocao_beber", "dano": "heroi_dano", "item": "pegar_item", "flecha_acerta": "flecha_acerta"}


func setup(s: Node, g: Node, sac: Node) -> void:
	sub = s
	game = g
	sacrificio = sac
	z_index = 3
	var j = JSON.parse_string(FileAccess.get_file_as_string(DADOS))
	dados = j if j is Dictionary else {}
	cafe_max = int(dados.get("jogador", {}).get("cafe", {}).get("cargas", 3))
	_precarregar_sons()
	_enfileirar_texturas()
	entrega = Entrega.new()
	entrega.name = "Entrega"
	entrega.z_index = -4
	entrega.combate = self
	add_child(entrega)
	var camada := CanvasLayer.new()
	camada.layer = 30
	add_child(camada)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hud.draw.connect(_desenhar_hud)
	camada.add_child(hud)


## Atalho de teste e da cena de entrega: o que os NPCs dão.
func dar(item: String) -> void:
	match item:
		"espada":
			tem_espada = true
		"arco":
			tem_arco = true
		"cafe":
			cafe = cafe_max
	equipamento_mudou.emit()


func equipado() -> bool:
	return tem_espada or tem_arco


func zerar() -> void:
	tem_espada = false
	tem_arco = false
	cafe = 0
	abates = 0
	_parar_acoes()
	limpar()


func limpar() -> void:
	inimigos.clear()
	flechas.clear()
	granadas.clear()
	aneis.clear()
	textos.clear()


func _player() -> Node:
	return game.player


## O estagiário pode agir: no Subsolo, fora de cena, de tarefa e da entrega dos NPCs.
func pode_agir() -> bool:
	return sub != null and sub.ativo() and sub.cena_atual() == "" and not sub.tarefa_aberta() and not entrega.ativa and sub.area_id != "final"


## O combate segura o estagiário no lugar (golpe, tiro, café, tropeço).
func trava() -> bool:
	return atk_t >= 0.0 or arco_t >= 0.0 or beber_t >= 0.0 or dano_t > 0.0 or entrega.ativa


func _parar_acoes() -> void:
	atk_t = -1.0
	atk_i = -1
	combo_t = 0.0
	combo_prox = 0
	_fila = false
	arco_t = -1.0
	beber_t = -1.0
	dano_t = 0.0
	if game != null and game.player != null:
		game.player.clear_forced()


# ---------------------------------------------------------------- áreas

## Entrou numa área: monta os monstros dela (nenhum nas áreas dos NPCs) e enche o café. As áreas sorteadas a cada partida (labirinto dos
## racks, poço B) ganham monstros pelo layout gerado; as outras usam a lista fixa de data/combate.json.
func area(id: String) -> void:
	_parar_acoes()
	limpar()
	mortos_fixos.clear()
	abates_desde_cp.clear()
	_specs.clear()
	entrega.area(id)
	if id == "":
		return
	if id != "antecamara" and not equipado():
		# entrar numa área de monstros sem ter passado pelos NPCs (atalho de teste) dá o equipamento, para o jogo não travar
		dar("espada")
		dar("arco")
		dar("cafe")
	cafe = cafe_max if equipado() else cafe
	var cfg = dados.get("gerado", {}).get(id)
	if cfg != null and Mapa.gerar and not (sub._area as Dictionary).is_empty():
		_specs = Spawns.gerar(sub._area, cfg, int(Mapa.semente) + id.hash() % 9973)
	else:
		_specs = (dados.get("areas", {}).get(id, []) as Array).duplicate(true)
	_cp_visto = sub.checkpoint
	_montar()


func _montar() -> void:
	inimigos.clear()
	for i in _specs.size():
		if mortos_fixos.has(i):
			continue
		_criar(_specs[i], i)


func _criar(e: Dictionary, idx: int) -> void:
	var tipo := String(e["t"])
	var def: Dictionary = dados["inimigos"].get(tipo, {})
	if def.is_empty() or not FileAccess.file_exists(Inimigo.PASTA + String(def["pasta"]) + "/anim.json"):
		return
	var chao: float = float(e.get("y", game.ground_y))
	var plat := {}
	if e.has("plat"):
		for p in game.active_platforms:
			if String(p.get("tipo", "")) == "subsolo" and absf(float(p["x"]) - float(e["plat"])) < 1.0 and (not e.has("y") or absf(float(p["top_y"]) - chao) < 1.0):
				plat = p
				break
		if plat.is_empty():
			return
		chao = float(plat["top_y"])
	var m := Inimigo.new(tipo, def, float(e["x"]), chao, plat)
	m.idx = idx
	if plat.is_empty():
		m.x_min = float(e.get("min", 40.0))
		m.x_max = float(e.get("max", float(game.room_width) - 40.0))
	m.x_max = minf(m.x_max, float(game.room_width) - 40.0)
	m.x_min = maxf(m.x_min, 40.0)
	m.dir = -1
	inimigos.append(m)


## O estagiário morreu: o trecho recomeça no checkpoint e os monstros que ele matou depois dele voltam inteiros (os de antes seguem mortos).
func reiniciar(_x_cp: float) -> void:
	_parar_acoes()
	flechas.clear()
	granadas.clear()
	aneis.clear()
	abates_desde_cp.clear()
	_montar()
	cafe = cafe_max if equipado() else cafe


# ---------------------------------------------------------------- quadro a quadro

func _process(delta: float) -> void:
	if not _fila_texturas.is_empty():
		var it: Array = _fila_texturas.pop_front()
		Inimigo.textura(String(it[0]), String(it[1]))
	if sub == null or not sub.ativo():
		return
	var pl := _player()
	arco_recarga = maxf(0.0, arco_recarga - delta)
	combo_t = maxf(0.0, combo_t - delta)
	brilho_hud = maxf(0.0, brilho_hud - delta)
	dano_t = maxf(0.0, dano_t - delta)
	if pode_agir():
		_entrada()
	_tique_golpe(delta)
	_tique_arco(delta)
	_tique_cafe(delta)
	if sub.checkpoint != _cp_visto:
		# um novo checkpoint torna definitivos os abates feitos até aqui
		_cp_visto = sub.checkpoint
		for i in abates_desde_cp:
			mortos_fixos[i] = true
		abates_desde_cp.clear()
	var agir := pode_agir()
	for m in inimigos:
		_checar_plataforma(m)
		var ve := agir and not _parede_entre(m.pos + Vector2(0.0, -50.0), pl.position + Vector2(0.0, -50.0))
		for ev in m.atualizar(delta, pl.position, ve):
			_evento(ev)
	inimigos = inimigos.filter(func(m): return m.alfa > 0.0 or m.vivo)
	_tique_projeteis(delta)
	for tx in textos:
		tx["t"] += delta
	textos = textos.filter(func(x): return float(x["t"]) < 0.9)
	for a in aneis:
		a["t"] += delta
	aneis = aneis.filter(func(a): return float(a["t"]) < 0.4)
	queue_redraw()
	hud.queue_redraw()


func _checar_plataforma(m) -> void:
	if m.plat.is_empty() or m.caindo or not m.vivo:
		return
	if not game.active_platforms.has(m.plat):
		m.cair()
	elif m.vivo == false:
		return


## Há parede (labirinto dos racks) entre dois pontos? Nem monstro ataca nem flecha passa através dela.
func _parede_entre(a: Vector2, b: Vector2) -> bool:
	for r in sub._area.get("solidos", []):
		var ret := Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"]))
		if _segmento_em_ret(a, b, ret):
			return true
	return false


static func _segmento_em_ret(a: Vector2, b: Vector2, r: Rect2) -> bool:
	if r.has_point(a) or r.has_point(b):
		return true
	var cantos := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(a, b, cantos[i], cantos[(i + 1) % 4]) != null:
			return true
	return false


func _entrada() -> void:
	if Input.is_action_just_pressed("combat_primary") and tem_espada:
		_espada()
	elif Input.is_action_just_pressed("combat_secondary") and tem_arco:
		_arco()
	elif Input.is_action_just_pressed("combat_skill_1") and cafe > 0:
		_beber()


# ---- espada

func _golpes() -> Array:
	return dados["jogador"]["espada"]["golpes"]


func _espada() -> void:
	if arco_t >= 0.0 or beber_t >= 0.0 or dano_t > 0.0 or _player().is_rolling:
		return
	if atk_t < 0.0:
		_iniciar_golpe(combo_prox if combo_t > 0.0 else 0)
	else:
		var g: Dictionary = _golpes()[atk_i]
		if atk_t >= float(g["duracao"]) * 0.35:
			_fila = true


func _iniciar_golpe(i: int) -> void:
	atk_i = i
	atk_t = 0.0
	_acertou = false
	_fila = false
	_player().play_forced(String(_golpes()[i]["anim"]))
	_som("golpe")


func _tique_golpe(delta: float) -> void:
	if atk_t < 0.0:
		return
	var pl := _player()
	var g: Dictionary = _golpes()[atk_i]
	atk_t += delta
	if atk_t < float(g["acerto"]) + 0.05:
		pl.position.x = clampf(pl.position.x + float(pl.facing) * 130.0 * delta, 36.0, float(game.room_width) - 36.0)
	if not _acertou and atk_t >= float(g["acerto"]):
		_acertou = true
		_aplicar_golpe(g)
	if atk_t >= float(g["duracao"]):
		if _fila:
			_iniciar_golpe((atk_i + 1) % _golpes().size())
		else:
			combo_prox = (atk_i + 1) % _golpes().size()
			combo_t = float(dados["jogador"]["espada"]["janela_combo"])
			atk_t = -1.0
			atk_i = -1
			pl.clear_forced()


func _aplicar_golpe(g: Dictionary) -> void:
	var pl := _player()
	var alc := float(g["alcance"])
	var alt := float(dados["jogador"]["espada"]["altura"])
	var x0: float = pl.position.x if pl.facing > 0 else pl.position.x - alc
	var area_g := Rect2(x0, pl.position.y - alt, alc, alt + 10.0)
	var acertou_alguem := false
	for m in inimigos:
		if m.vivo and not m.caindo and area_g.intersects(m.caixa()):
			acertou_alguem = true
			_dano_no_inimigo(m, float(g["dano"]), float(g["recuo"]))
	if acertou_alguem:
		sacrificio.shake = maxf(sacrificio.shake, 0.18 + 0.1 * float(atk_i))
	# a lâmina deixa um arco no ar mesmo sem acertar
	aneis.append({"tipo": "corte", "pos": pl.position + Vector2(float(pl.facing) * alc * 0.5, -alt * 0.55), "dir": pl.facing, "t": 0.0, "r": alc})


func _dano_no_inimigo(m, dano: float, recuo: float) -> void:
	var pl := _player()
	var morreu: bool = m.receber_golpe(dano, pl.position.x, recuo)
	textos.append({"pos": m.pos + Vector2(randf_range(-10.0, 10.0), -m.ALTURA - 8.0), "txt": str(int(dano)), "t": 0.0, "cor": Color(1.0, 0.9, 0.4)})
	_som("acerto")
	if morreu:
		abates += 1
		abates_desde_cp.append(m.idx)
		_som("morte")
		inimigo_morto.emit(m.id)
		if sub.fx != null:
			sub.fx.tocar("golpe_pequeno", m.pos + Vector2(0.0, -50.0), 0.5, Color(1.0, 0.8, 0.7))


# ---- estilingue

func _arco() -> void:
	if arco_recarga > 0.0 or atk_t >= 0.0 or beber_t >= 0.0 or dano_t > 0.0 or _player().is_rolling:
		return
	var a: Dictionary = dados["jogador"]["arco"]
	arco_t = 0.0
	_flecha_solta = false
	arco_recarga = float(a["recarga"])
	_player().play_forced("arco")


func _tique_arco(delta: float) -> void:
	if arco_t < 0.0:
		return
	var a: Dictionary = dados["jogador"]["arco"]
	arco_t += delta
	if not _flecha_solta and arco_t >= float(a["carga"]):
		_flecha_solta = true
		var pl := _player()
		flechas.append({"pos": pl.position + Vector2(float(pl.facing) * 44.0, -74.0), "vel": Vector2(float(pl.facing) * float(a["velocidade"]), 0.0), "dano": float(a["dano"]), "amigo": true, "origem": pl.position.x, "alcance": float(a["alcance"])})
		_som("flecha")
	if arco_t >= float(a["carga"]) + 0.22:
		arco_t = -1.0
		_player().clear_forced()


# ---- café

func _beber() -> void:
	if atk_t >= 0.0 or arco_t >= 0.0 or dano_t > 0.0 or sub.vida >= 100.0 or _player().is_rolling:
		return
	beber_t = 0.0
	_player().play_forced("drink")
	_som("cafe")


func _tique_cafe(delta: float) -> void:
	if beber_t < 0.0:
		return
	var c: Dictionary = dados["jogador"]["cafe"]
	beber_t += delta
	if beber_t >= float(c["tempo"]):
		beber_t = -1.0
		cafe -= 1
		sub.curar(float(c["cura"]))
		textos.append({"pos": _player().position + Vector2(0.0, -120.0), "txt": "+%d" % int(c["cura"]), "t": 0.0, "cor": Color(0.55, 1.0, 0.55)})
		_player().clear_forced()


# ---------------------------------------------------------------- inimigos, projéteis

func _evento(ev: Dictionary) -> void:
	match String(ev["tipo"]):
		"golpe":
			if (ev["ret"] as Rect2).intersects(_corpo_jogador()):
				_machucar(float(ev["dano"]), ev["de"])
		"flecha":
			ev["amigo"] = false
			ev["origem"] = (ev["pos"] as Vector2).x
			ev["alcance"] = 1400.0
			flechas.append(ev)
			_som("flecha_inimigo")
		"granada":
			ev["parada"] = false
			granadas.append(ev)
			_som("granada")


func _corpo_jogador() -> Rect2:
	var p: Vector2 = _player().position
	return Rect2(p.x - 20.0, p.y - 100.0, 40.0, 100.0)


## O estagiário rolando não leva dano (invulnerabilidade do rolamento do Dead Cells). Quem decide o resto é `sub.dano`.
func _machucar(dano: float, de: Vector2) -> void:
	if _player().is_rolling:
		return
	if sub.dano(dano, de):
		_parar_acoes()
		dano_t = 0.28
		_player().play_forced("dano")
		_som("dano")


func _tique_projeteis(delta: float) -> void:
	var corpo := _corpo_jogador()
	for f in flechas:
		f["pos"] += f["vel"] * delta
		var p: Vector2 = f["pos"]
		var ponta := Rect2(p.x - 10.0, p.y - 4.0, 20.0, 8.0)
		if bool(f["amigo"]):
			for m in inimigos:
				if m.vivo and not m.caindo and ponta.intersects(m.caixa()):
					_dano_no_inimigo(m, float(f["dano"]), 120.0)
					f["morta"] = true
					break
		elif ponta.intersects(corpo) and not _player().is_rolling:
			_machucar(float(f["dano"]), Vector2(p.x - signf(f["vel"].x) * 30.0, p.y))
			f["morta"] = true
		if absf(p.x - float(f["origem"])) > float(f["alcance"]) or p.x < 0.0 or p.x > float(game.room_width) or _parede_entre(p - f["vel"] * delta, p):
			f["morta"] = true
	flechas = flechas.filter(func(f): return not f.has("morta"))
	for g in granadas:
		g["pavio"] -= delta
		if not bool(g["parada"]):
			g["vel"].y += 1200.0 * delta
			g["pos"] += g["vel"] * delta
			var chao := _chao_em(g["pos"])
			if g["pos"].y >= chao:
				g["pos"].y = chao
				g["parada"] = true
				g["vel"] = Vector2.ZERO
		if float(g["pavio"]) <= 0.0:
			_explodir(g)
			g["morta"] = true
	granadas = granadas.filter(func(g): return not g.has("morta"))


## O chão sob um ponto: a plataforma mais alta abaixo dele ou o chão da área.
func _chao_em(p: Vector2) -> float:
	var y: float = game.ground_y
	for pl in game.active_platforms:
		if String(pl.get("tipo", "")) == "subsolo" and absf(p.x - float(pl["x"])) <= float(pl["half_w"]) and float(pl["top_y"]) >= p.y - 6.0:
			y = minf(y, float(pl["top_y"]))
	return y


func _explodir(g: Dictionary) -> void:
	var p: Vector2 = g["pos"]
	var r := float(g["raio"])
	aneis.append({"tipo": "explosao", "pos": p, "t": 0.0, "r": r, "dir": 1})
	if sub.vfx != null:
		sub.vfx.explosao(p, 0.7, false)
	sacrificio.shake = maxf(sacrificio.shake, 0.3)
	_som("explosao")
	var c := _corpo_jogador().get_center()
	if c.distance_to(p) <= r + 20.0:
		_machucar(float(g["dano"]), p)


# ---------------------------------------------------------------- sons

func _precarregar_sons() -> void:
	var d := DirAccess.open(SONS)
	if d == null:
		return
	for cat in SOM_PREFIXO:
		var lista := []
		for f in d.get_files():
			if f.begins_with(String(SOM_PREFIXO[cat]) + "_") and (f.ends_with(".wav") or f.ends_with(".ogg")):
				var st := Arquivos.audio(SONS + f)
				if st != null:
					lista.append(st)
		_sons[cat] = lista


func _som(cat: String, db := -4.0) -> void:
	var l: Array = _sons.get(cat, [])
	if l.is_empty():
		return
	var p := AudioStreamPlayer.new()
	p.stream = l.pick_random()
	p.volume_db = db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Na fila para carregar: as tiras de todos os monstros. Uma por quadro, logo que o jogo abre, para não travar nem na troca de área
## nem no primeiro golpe (ler e subir um PNG na hora custava de 30 a 350 ms).
var _fila_texturas: Array = []


func _enfileirar_texturas() -> void:
	for id in dados.get("inimigos", {}):
		var def: Dictionary = dados["inimigos"][id]
		var vistos := {}
		for papel in def["anim"]:
			var a := String(def["anim"][papel])
			if not vistos.has(a):
				vistos[a] = true
				_fila_texturas.append([String(def["pasta"]), a])


# ---------------------------------------------------------------- desenho

func _draw() -> void:
	if sub == null or not sub.ativo():
		return
	var esc := 1.0  # a escala de cada monstro vem de `escala` no data/combate.json (o estagiário tem ~105 px; o zumbi fica parecido)
	for m in inimigos:
		m.desenhar(self, esc)
		if m.vivo and m.vida < m.vida_max:
			var w := 52.0
			var o: Vector2 = m.pos + Vector2(-w * 0.5, -m.ALTURA - 16.0)
			draw_rect(Rect2(o, Vector2(w, 5.0)), Color(0, 0, 0, 0.7))
			draw_rect(Rect2(o + Vector2(1, 1), Vector2((w - 2.0) * clampf(m.vida / m.vida_max, 0.0, 1.0), 3.0)), Color(0.9, 0.2, 0.2))
		if m.vivo and m.estado == "carga":
			var k: float = m.aviso()
			var a: Vector2 = m.pos + Vector2(0.0, -m.ALTURA - 34.0)
			draw_string(ThemeDB.fallback_font, a + Vector2(-5.0, 0.0), "!", HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color(1.0, 0.25 + 0.5 * (1.0 - k), 0.2))
	for f in flechas:
		var d: Vector2 = (f["vel"] as Vector2).normalized()
		var cor := Color(1.0, 0.95, 0.7) if bool(f["amigo"]) else Color(1.0, 0.45, 0.35)
		if String(f.get("proj", "")) == "cuspe":
			draw_circle(f["pos"], 8.0, Color(0.55, 0.9, 0.25, 0.95))
			draw_circle(f["pos"], 4.0, Color(0.9, 1.0, 0.5))
			continue
		draw_line(f["pos"] - d * 22.0, f["pos"], cor, 3.0)
		draw_line(f["pos"], f["pos"] - d * 7.0 + Vector2(-d.y, d.x) * 5.0, cor, 2.0)
		draw_line(f["pos"], f["pos"] - d * 7.0 - Vector2(-d.y, d.x) * 5.0, cor, 2.0)
	for g in granadas:
		var pisca := 0.5 + 0.5 * sin(float(g["pavio"]) * 22.0)
		draw_circle(g["pos"] + Vector2(0, -8), 9.0, Color(0.18, 0.2, 0.22))
		draw_circle(g["pos"] + Vector2(0, -8), 4.0, Color(1.0, 0.25 + 0.5 * pisca, 0.1))
		draw_arc(g["pos"] + Vector2(0, -8), float(g["raio"]), 0.0, TAU, 40, Color(1.0, 0.3, 0.2, 0.18 + 0.2 * pisca), 2.0)
	for a in aneis:
		var k := float(a["t"]) / 0.4
		if String(a["tipo"]) == "explosao":
			draw_arc(a["pos"], float(a["r"]) * (0.4 + 0.8 * k), 0.0, TAU, 40, Color(1.0, 0.7, 0.3, 1.0 - k), 6.0 * (1.0 - k) + 1.0)
		else:
			var base: float = 0.0 if int(a["dir"]) > 0 else PI
			draw_arc(a["pos"] + Vector2(-float(a["dir"]) * 20.0, 0.0), float(a["r"]) * 0.9, base - 0.9, base + 0.9, 16, Color(1.0, 1.0, 0.9, 0.9 * (1.0 - k)), 5.0 * (1.0 - k) + 1.0)
	for tx in textos:
		var k := float(tx["t"]) / 0.9
		var c: Color = tx["cor"]
		draw_string(ThemeDB.fallback_font, tx["pos"] + Vector2(0.0, -40.0 * k), String(tx["txt"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 22, Color(c.r, c.g, c.b, 1.0 - k))


func _desenhar_hud() -> void:
	if sub == null or not sub.ativo() or sub.area_id == "final" or not equipado() or entrega.ativa:
		return
	if sub.tarefa_aberta():
		return
	var fonte := ThemeDB.fallback_font
	var base := Vector2(24.0, hud.size.y - 84.0)
	var slots := [
		{"t": "X", "nome": "Abridor", "tem": tem_espada, "icone": "abridor", "recarga": 0.0},
		{"t": "Z", "nome": "Estilingue", "tem": tem_arco, "icone": "estilingue", "recarga": arco_recarga / maxf(float(dados["jogador"]["arco"]["recarga"]), 0.01)},
		{"t": "Q", "nome": "Café x%d" % cafe, "tem": true, "icone": "cafe", "recarga": 0.0 if cafe > 0 else 1.0},
	]
	for i in slots.size():
		var s: Dictionary = slots[i]
		var r := Rect2(base + Vector2(i * 70.0, 0.0), Vector2(60.0, 60.0))
		hud.draw_rect(r, Color(0.05, 0.06, 0.09, 0.82))
		hud.draw_rect(r, Color(0.3, 0.8, 0.85, 0.9) if s["tem"] else Color(0.3, 0.3, 0.35, 0.6), false, 2.0)
		_icone(String(s["icone"]), r, bool(s["tem"]))
		if brilho_hud > 0.0:
			var g := brilho_hud / 0.5
			hud.draw_rect(r.grow(2.0 + 6.0 * (1.0 - g)), Color(1.0, 0.95, 0.6, 0.95 * g), false, 4.0)
			hud.draw_rect(r, Color(1.0, 1.0, 0.8, 0.45 * g))
		if float(s["recarga"]) > 0.0:
			hud.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * clampf(float(s["recarga"]), 0.0, 1.0))), Color(0, 0, 0, 0.55))
		hud.draw_string(fonte, r.position + Vector2(5.0, 14.0), String(s["t"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.9, 0.4))
		hud.draw_string(fonte, r.position + Vector2(0.0, 74.0), String(s["nome"]), HORIZONTAL_ALIGNMENT_LEFT, 64, 11, Color(0.85, 0.9, 0.95))


## O ícone do espaço: a pixel art de assets/sprites/combate/itens/, ampliada sem filtro (os 32 px viram 48).
func _icone(id: String, r: Rect2, tem := true) -> void:
	if not _icones.has(id):
		_icones[id] = Arquivos.textura("res://assets/sprites/combate/itens/%s.png" % id)
	var tex: Texture2D = _icones[id]
	if tex != null:
		hud.draw_texture_rect(tex, Rect2(r.get_center() - Vector2(24.0, 24.0), Vector2(48.0, 48.0)), false, Color.WHITE if tem else Color(0.5, 0.5, 0.55, 0.7))
