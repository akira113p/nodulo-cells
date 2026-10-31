extends Node2D
## A fusão de realidades no corredor do Data Center: os universos entram como CENÁRIO, cada um
## do jeito do próprio jogo, em pontos fixos do corredor (nada caindo do céu).
##  · minecraft — o piso racha e vira blocos de grama e terra numa onda que sai da rachadura;
##    flores e grama nascem em cima; na estabilização cada bloco trinca (os 10 estágios de quebra
##    do jogo) e estoura em pedacinhos. Texturas: jar do Minecraft do usuário, via REA.
##  · minerador — o Minerador de Dados (personagem ORIGINAL do projeto, de blocos) nasce do chão
##    e anda bugado: trava, as pernas viram hélice, a cabeça vira para trás, volta no tempo
##    (elástico), afunda no bloco e termina andando contra a parede do elevador.
##  · vigia — numa queda de energia, o gêmeo apagado dele (original) aparece parado lá atrás,
##    com estática no rosto e a lanterna do capacete acesa; quando a luz volta, sumiu.
##  · gta — peças de rua do GTA San Andreas (gta3.img do usuário) carregam no corredor como o
##    jogo carrega: silhueta sem textura, a textura chegando, o fade pontilhado; os postes
##    acendem em vapor de sódio. Dois pedestres comuns andam com as animações do ped.ifp.
##  · carro — um rasgo do GTA abre na parede e um Greenwood sai dele vindo para a câmera,
##    derrapa de lado (fumaça, marca de pneu, câmera lenta), o executivo se joga da frente, a
##    buzina toca e o carro some pela esquerda. O estagiário fica parado assistindo (~2,5 s).
##  · smash — uma plataforma flutuante surge e dois lutadores ORIGINAIS (Bólido e Kiko) trocam
##    golpes com as porcentagens subindo; o smash carregado manda o Kiko direto na tela: ele
##    esmaga contra o vidro, fica um instante e escorrega até cair (o "screen KO").
##  · estabiliza — tudo volta: blocos quebram, as peças do GTA somem, o minerador vira fumaça.
## Ação do roteiro: {"do": "fusao", "peca": <uma das acima>}.

const GMath := preload("res://scripts/glitch/glitch_math.gd")
const Punch := preload("res://scripts/glitch/glitch_punch.gd")
const Regras := preload("res://scripts/glitch/fusao_regras.gd")
const Hud := preload("res://scripts/glitch/fusao_hud.gd")
const Transito := preload("res://scripts/glitch/fusao_transito.gd")
const Ambiente := preload("res://scripts/glitch/fusao_ambiente.gd")
const LOWRES_SHADER := preload("res://assets/shaders/fusao_lowres.gdshader")
const DcAssetsRef := preload("res://scripts/world/dc_assets.gd")
const STREAM_SHADER := preload("res://assets/shaders/fusao_streaming.gdshader")
const CFG := "res://assets/glitch/fusao.json"
const GTA := "res://assets/sprites/gta_fusao/manifest.json"
const ORIG := "res://assets/sprites/fusao_originais/manifest.json"
const MC := "res://assets/rea/minecraft_blocos/assets/minecraft/textures/"
const SONS := "res://assets/audio/fusao/"
const CATALOGO := "res://assets/rea/catalogo.json"
const SODIO := Color(1.0, 0.62, 0.26)
const PECAS := ["minecraft", "minerador", "vigia", "gta", "carro", "faixa", "smash", "estabiliza"]

var manager: Node
var cfg: Dictionary = {}
var gta_meta: Dictionary = {}
var orig: Dictionary = {}
var active := {}

var _rng := RandomNumberGenerator.new()
var _clock := 0.0
var _tex := {}
var _layers := {}
var _tela_layer: CanvasLayer
var _tela: Node2D
var _noite_layer: CanvasLayer
var _noite: Node2D
var _escuro_layer: CanvasLayer
var _escuro: Node2D
var _players := {}
var _snd_last := {}
var _font: Font
var hud: CanvasLayer
var _slam_player: Object
var _parts: Array[Dictionary] = []
# minecraft
var _cols: Array[Dictionary] = []
# pulo quadrado (em cima dos blocos): t < 0 = livre; senão o fusão guia a altura do jogador
var _pq_t := -1.0
var _pq_base := 0.0
var _pq_h := 0.0
var _pq_ar := 0.0
var _pq_chao := true
var _pq_blocos := false
var _pq_y := 0.0
var _mc_t := -1.0
var _mc_break := -1.0
var _mc_dirty := false
# minerador
var _mi := {}
# vigia
var _vg := {}
# gta
var _props: Array[Dictionary] = []
var _peds: Array[Dictionary] = []
var _gta_t := -1.0
# carro
var _car := {}
var _forja_pendente := 0.0
var _skids: Array[Dictionary] = []
# smash
var _sm := {}
var _ko := {}
var _sm_pendente := false
var _sm_espera := 0.0
const SM_ESPERA_MAX := 2.5
var transito: Node2D
var ambiente: Node
var _carga := {}
var _carga_zona := false


# ------------------------------------------------------------------ montagem

func _ready() -> void:
	z_index = 0
	cfg = _json(CFG)
	gta_meta = _json(GTA)
	orig = _json(ORIG)
	for spec in [["vigia", -9, false], ["blocos", -10, false], ["rua", -9, false], ["luz", -8, true],
			["gente", -7, false], ["carro", -6, false], ["poeira", -5, false], ["rotulos", 6, false], ["brilho", 7, true]]:
		var n := Node2D.new()
		n.name = String(spec[0])
		n.z_index = int(spec[1])
		n.z_as_relative = false
		n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if bool(spec[2]):
			var add := CanvasItemMaterial.new()
			add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			n.material = add
		add_child(n)
		_layers[spec[0]] = n
	_layers.vigia.draw.connect(_draw_vigia)
	_layers.blocos.draw.connect(_draw_blocos)
	_layers.rua.draw.connect(_draw_rua)
	_layers.luz.draw.connect(_draw_luz)
	_layers.gente.draw.connect(_draw_gente)
	_layers.carro.draw.connect(_draw_carro_sombra)
	_layers.poeira.draw.connect(_draw_poeira)
	_layers.rotulos.draw.connect(_draw_rotulos)
	# a queda de luz do vigia: escuro de tela inteira logo acima do escurecimento do final (55)
	_escuro_layer = CanvasLayer.new()
	_escuro_layer.layer = 56
	add_child(_escuro_layer)
	_escuro = Node2D.new()
	_escuro.draw.connect(_draw_escuro)
	_escuro_layer.add_child(_escuro)
	# acima do escurecimento da queda de energia (camada 55 do final), andando com a câmera:
	# só a lanterna e o contorno do vigia furam o escuro
	_noite_layer = CanvasLayer.new()
	_noite_layer.layer = 57
	_noite_layer.follow_viewport_enabled = true
	add_child(_noite_layer)
	_noite = Node2D.new()
	var add2 := CanvasItemMaterial.new()
	add2.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_noite.material = add2
	_noite.draw.connect(_draw_noite)
	_noite_layer.add_child(_noite)
	_tela_layer = CanvasLayer.new()
	_tela_layer.layer = 55
	add_child(_tela_layer)
	_tela = Node2D.new()
	_tela.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tela.draw.connect(_draw_tela)
	_tela_layer.add_child(_tela)
	for k in ["buzina", "pneu", "motor", "poof", "carrega", "rangido", "zumbido", "bloco_por_0", "bloco_por_1",
			"bloco_por_2", "bloco_quebra_0", "bloco_quebra_1", "bloco_quebra_2"]:
		_add_player(k, SONS + k + ".wav")
	var cat := _json(CATALOGO)
	var sons: Dictionary = cat.get("sons", {})
	for k in ["brawl_punch_m", "brawl_swing_m", "ssb_hit1", "ssb_hit2", "sw_brawl_hit_H", "sw_brawl_hit_S", "crowd_gasp_m",
			"narrator_ready", "narrator_go", "crowd_cheer"]:
		_add_player(k, String(sons.get(k, "")))
	var f = load(String(cat.get("fonte_hud", ""))) if cat.has("fonte_hud") else null
	_font = f if f is Font else ThemeDB.fallback_font
	hud = Hud.new()
	add_child(hud)
	transito = Transito.new()
	transito.fusao = self
	add_child(transito)
	ambiente = Ambiente.new()
	ambiente.borda = float((cfg.get("zonas", {}) as Dictionary).get("borda", 200.0))
	add_child(ambiente)


func _add_player(k: String, path: String) -> void:
	var p := AudioStreamPlayer.new()
	if path != "" and ResourceLoader.exists(path):
		p.stream = load(path)
	add_child(p)
	_players[k] = p


func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("fusão: falta " + path)
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


func _t(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


func _mc(name: String) -> Texture2D:
	return _t(MC + "block/" + name + ".png")


func on_start() -> void:
	_rng = manager.sub_rng("fusao")
	_reset()
	_liga_slam()


func on_stop() -> void:
	_desliga_slam()
	_reset()


## Escuta o mergulho do jogador (quem não tem o sinal, como os fakes dos testes, fica de fora).
func _liga_slam() -> void:
	_desliga_slam()
	var pl = manager.game.player if manager != null and manager.game != null and "player" in manager.game else null
	if pl != null and is_instance_valid(pl) and pl.has_signal("slammed_ground"):
		pl.slammed_ground.connect(_on_slam)
		_slam_player = pl


func _desliga_slam() -> void:
	if _slam_player != null and is_instance_valid(_slam_player) and _slam_player.is_connected("slammed_ground", _on_slam):
		_slam_player.disconnect("slammed_ground", _on_slam)
	_slam_player = null


func _reset() -> void:
	_carga_fim()
	_carga_zona = false
	if ambiente != null:
		ambiente.reseta()
	active.clear()
	_parts.clear()
	_cols.clear()
	_pq_t = -1.0
	_pq_chao = true
	_pq_blocos = false
	_mc_t = -1.0
	_mc_break = -1.0
	if hud != null:
		hud.limpa()
	_mi = {}
	_vg = {}
	_gta_t = -1.0
	for list in [_props, _peds]:
		for it in list:
			if it.has("node") and is_instance_valid(it.node):
				(it.node as Node).queue_free()
		list.clear()
	if _car.has("node") and is_instance_valid(_car.node):
		_libera_carro(_car.node)
	_car = {}
	_forja_pendente = 0.0
	if hud != null:
		hud.apaga_estrelas()
	_skids.clear()
	_sm = {}
	_sm_pendente = false
	if transito != null:
		transito.reset()
	_ko = {}
	if _tela_layer != null:
		_tela_layer.transform = Transform2D.IDENTITY
	_clock = 0.0
	for n in _layers.values():
		(n as CanvasItem).queue_redraw()
	if _tela != null:
		_tela.queue_redraw()
	if _noite != null:
		_noite.queue_redraw()


func debug_counts() -> String:
	return "fusão %s blocos %d partículas %d" % [",".join(PackedStringArray(active.keys())), _cols.size(), _parts.size()]


func on_action(ev: Dictionary) -> bool:
	if String(ev.get("do", "")) != "fusao":
		return false
	start(String(ev.get("peca", "")))
	return true


func start(peca: String) -> void:
	if not PECAS.has(peca) or manager.game == null:
		return
	manager.log_event("fusão %s" % peca)
	match peca:
		"minecraft":
			_start_minecraft()
		"minerador":
			_start_minerador()
		"vigia":
			_vg = {"armado": true, "t": -1.0}
			active["vigia"] = true
		"gta":
			_start_gta()
		"carro":
			_start_carro()
		"faixa":
			transito.arma()
		"smash":
			# a luta espera o atropelamento acabar (a plataforma nasce adiante do estagiário)
			if transito.bloqueia_smash():
				_sm_pendente = true
				_sm_espera = 0.0
			else:
				_start_smash()
		"estabiliza":
			_estabiliza()


## O estagiário fica parado assistindo enquanto o carro sai do rasgo e derrapa.
func locks_player() -> bool:
	# no escuro, com a lanterna na cara, o estagiário para
	if not _vg.is_empty() and not bool(_vg.get("armado", true)):
		var vt := float(_vg.t)
		if vt > 0.05 and vt < float(cfg.vigia.dura) - 0.25:
			return true
	if transito.locks_player():
		return true
	if _car.is_empty():
		return false
	var w: Array = cfg.carro.get("trava_s", [0.3, 2.9])
	return float(_car.t) >= float(w[0]) and float(_car.t) < float(w[1])


## A despedida espera o carro e a luta terminarem.
func blocks_farewell() -> bool:
	return _sm_pendente or transito.blocks_farewell() or (not _car.is_empty() and float(_car.t) < 3.2) or (not _sm.is_empty() and float(_sm.t) < 6.5) or not _ko.is_empty()


func _gy() -> float:
	return float(manager.game.ground_y)


func _px() -> float:
	return float(manager.game.player.position.x)


func _view_rect() -> Rect2:
	var xf := get_viewport().get_canvas_transform()
	var zoom := xf.get_scale().x
	return Rect2(xf.affine_inverse().origin, get_viewport().get_visible_rect().size / maxf(zoom, 0.01))


func _snd(k: String, db := -6.0, gap := 0.05, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = _players.get(k)
	if p == null or p.stream == null or DisplayServer.get_name() == "headless":
		return
	if _clock - float(_snd_last.get(k, -9.0)) < gap:
		return
	_snd_last[k] = _clock
	p.volume_db = db - (4.0 if manager.reduced else 0.0)
	p.pitch_scale = pitch * maxf(0.5, manager.audio_speed)
	p.play()


# ------------------------------------------------------------------ passo

func tick(dt: float) -> void:
	if manager.game == null:
		return
	_clock += dt
	var gdt := dt * Engine.time_scale
	if _mc_t >= 0.0:
		_tick_minecraft(gdt)
	_tick_pulo_quadrado(gdt)
	if not _mi.is_empty():
		_tick_minerador(gdt)
	if not _vg.is_empty():
		_tick_vigia(dt)
	if _gta_t >= 0.0:
		_tick_gta(gdt)
	if not _car.is_empty():
		_tick_carro(gdt, dt)
	if _forja_pendente > 0.0:
		_tick_forja(dt)
	transito.tick(gdt, dt)
	_tick_carga(dt)
	_tick_ambiente(dt)
	if _sm_pendente:
		if not transito.bloqueia_smash():
			_sm_pendente = false
			_start_smash()
		else:
			# prazo: o estagiário parado fora da faixa não segura a luta para sempre
			_sm_espera += dt
			if _sm_espera > SM_ESPERA_MAX and transito.estado == "espera":
				transito.forca_faixa()
	if not _sm.is_empty():
		_tick_smash(gdt)
	if not _ko.is_empty():
		_tick_ko(dt)
	_ancora_tela()
	_tick_parts(gdt)
	for k in ["luz", "gente", "carro", "poeira", "vigia", "rua", "rotulos"]:
		(_layers[k] as CanvasItem).queue_redraw()
	if _mc_dirty or not _mi.is_empty():
		(_layers.blocos as CanvasItem).queue_redraw()
		_mc_dirty = false
	_tela.queue_redraw()
	_noite.queue_redraw()
	_escuro.queue_redraw()


func _tick_parts(gdt: float) -> void:
	for i in range(_parts.size() - 1, -1, -1):
		var p: Dictionary = _parts[i]
		p.age += gdt
		if p.age >= p.life:
			_parts.remove_at(i)
			continue
		p.v.y += float(p.get("g", 900.0)) * gdt
		p.v *= pow(float(p.get("drag", 1.0)), gdt * 60.0)
		p.p += p.v * gdt
		if p.has("floor") and p.p.y > float(p.floor):
			p.p.y = float(p.floor)
			p.v.y *= -0.3
			p.v.x *= 0.6


func _spawn(p: Dictionary) -> void:
	if _parts.size() > 420:
		return
	p.age = 0.0
	_parts.append(p)


# ------------------------------------------------------------------ minecraft: o chão

func _start_minecraft() -> void:
	var c: Dictionary = cfg.minecraft
	var ox := float(c.origem)
	_cols.clear()
	_cria_chao(float(c.x0), float(c.x1), ox, 0)
	_mc_t = 0.0
	_mc_break = -1.0
	active["minecraft"] = true
	# a rachadura de onde a onda sai (os estágios de quebra do jogo) e terra voando dela
	for k in 18:
		_spawn({"p": Vector2(ox + _rng.randf_range(-50, 50), _gy() + 2.0), "v": Vector2(_rng.randf_range(-120, 120), _rng.randf_range(-420, -160)),
			"life": 0.7, "g": 1300.0, "s": 7.0, "c": Color(0.46, 0.33, 0.22) if k % 3 else Color(0.37, 0.62, 0.27), "kind": "q", "floor": _gy() + 6.0})
	manager.cam.add_trauma(0.18)
	_snd("bloco_quebra_1", -4.0)


## Colunas de x0 a x1 com a onda saindo de `origem`; `grupo` 0 é o chão do Minecraft, 1 o do Smash.
## O relógio das colunas é o `_mc_t` (quando o grupo nasce depois, os tempos somam o instante atual).
func _cria_chao(x0: float, x1: float, ox: float, grupo: int) -> void:
	var c: Dictionary = cfg.minecraft
	var b := float(c.bloco_px)
	var t0 := maxf(_mc_t, 0.0) if grupo > 0 else 0.0
	var flores: Dictionary = c.flores
	var tipos: Array = flores.tipos
	var x := x0
	while x < x1:
		var d := absf(x + b * 0.5 - ox)
		var fl := ""
		if d > b * 1.5 and _rng.randf() < float(flores.prob):
			fl = String(tipos[_rng.randi() % tipos.size()])
		_cols.append({"x": x, "t_in": t0 + 0.55 + d / float(c.onda_px_s) + _rng.randf() * 0.06, "fl": fl,
			"fx": _rng.randf_range(-6.0, 6.0), "brk": -1.0, "landed": false, "gone": false, "grupo": grupo, "trinca": 0,
			"linhas": (c.linhas as Array).duplicate()})
		x += b
	_zona_som("blocos", x0, x1)


func _tick_minecraft(gdt: float) -> void:
	_mc_t += gdt
	var c: Dictionary = cfg.minecraft
	var b := float(c.bloco_px)
	var gy := _gy()
	for col in _cols:
		if not col.landed and _mc_t >= float(col.t_in) + 0.16:
			col.landed = true
			_mc_dirty = true
			_snd("bloco_por_%d" % (_rng.randi() % 3), -11.0, 0.05, _rng.randf_range(0.9, 1.1))
			for k in 3:
				_spawn({"p": Vector2(float(col.x) + _rng.randf() * b, gy + 2.0), "v": Vector2(_rng.randf_range(-60, 60), _rng.randf_range(-160, -60)),
					"life": 0.45, "g": 600.0, "s": 5.0, "c": Color(0.46, 0.33, 0.22) if k > 0 else Color(0.37, 0.62, 0.27), "kind": "q"})
		if _mc_t < float(col.t_in) + 0.9:
			_mc_dirty = true
		if _mc_break >= 0.0 and not col.gone:
			_mc_dirty = true
			var bk := _mc_break - float(col.brk)
			if bk >= 0.5:
				col.gone = true
				_snd("bloco_quebra_%d" % (_rng.randi() % 3), -9.0, 0.06, _rng.randf_range(0.9, 1.12))
				_shatter_col(col)
	if _mc_break >= 0.0:
		_mc_break += gdt
		var all_gone := true
		for col in _cols:
			if not col.gone:
				all_gone = false
		if all_gone:
			_mc_t = -1.0
			_cols.clear()
			hud.limpa()
			active.erase("minecraft")
			ambiente.zona("blocos", 0.0, 0.0, false)
			_mc_dirty = true


# ------------------------------------------------------------------ quebrar bloco com o mergulho

const TIPO_BLOCO := {"grass_block_side": "grama", "dirt": "terra", "stone": "pedra"}


## Tira a linha de cima da coluna que está em `x` (a última se repete no fim: o chão não abre
## buraco) e devolve o tipo do item ("grama", "terra", "pedra") ou "" se não há bloco pousado ali.
func quebra_bloco(x: float) -> String:
	if _mc_break >= 0.0 or _mc_t < 0.0:
		return ""
	var b := float((cfg.minecraft as Dictionary).bloco_px)
	for col in _cols:
		if x < float(col.x) or x >= float(col.x) + b:
			continue
		if col.gone or not col.landed or _mc_t < float(col.t_in):
			return ""
		var lc: Array = col.linhas
		var nome := String(lc[0])
		lc.remove_at(0)
		lc.append(lc[lc.size() - 1] if not lc.is_empty() else nome)
		col.fl = ""
		_mc_dirty = true
		var tipo: String = TIPO_BLOCO.get(nome, "terra")
		var gy := _gy()
		var tex := _mc(nome)
		_snd("bloco_quebra_%d" % (_rng.randi() % 3), -9.0, 0.06, _rng.randf_range(0.9, 1.12))
		for k in 6:
			_spawn({"p": Vector2(float(col.x) + _rng.randf() * b, gy + _rng.randf() * b * 0.5),
				"v": Vector2(_rng.randf_range(-140, 140), _rng.randf_range(-340, -120)), "life": _rng.randf_range(0.4, 0.7),
				"g": 1500.0, "s": 9.0, "tex": tex, "reg": Rect2(float(_rng.randi() % 12), float(_rng.randi() % 12), 3, 3),
				"kind": "frag", "floor": gy + 8.0})
		hud.barra_adiciona(tipo)
		hud.voa(tipo, get_viewport().get_canvas_transform() * Vector2(float(col.x) + b * 0.5, gy))
		return tipo
	return ""


func _on_slam(pos: Vector2) -> void:
	quebra_bloco(pos.x)


# ------------------------------------------------------------------ pulo quadrado

func pulo_quadrado_ativo() -> bool:
	return _pq_t >= 0.0


## Verdadeiro se x está sobre uma coluna de blocos já pousada e inteira (de qualquer grupo).
func blocos_em(x: float) -> bool:
	var b := float((cfg.minecraft as Dictionary).bloco_px)
	for col in _cols:
		if col.landed and not col.gone and x >= float(col.x) and x < float(col.x) + b:
			return true
	return false


## Num pulo do chão sobre os blocos, a altura anda em degraus de 6 px (a física do jogador fica de fora).
func _tick_pulo_quadrado(gdt: float) -> void:
	var pl = manager.game.player
	if pl == null or not is_instance_valid(pl) or not ("on_ground" in pl and "jump_force" in pl and "is_diving" in pl):
		_pq_t = -1.0
		return
	var chao: bool = pl.on_ground
	var jf := float(pl.jump_force)
	if _pq_t >= 0.0:
		if _cols.is_empty() or pl.is_diving or pl.velocity.y < jf * 0.5:
			_pq_t = -1.0
		else:
			_pq_t += gdt
			if _pq_t >= _pq_ar:
				pl.position.y = _pq_base
				_pq_t = -1.0
				_pq_poeira(pl.position.x)
			else:
				pl.position.y = _pq_base - Regras.pulo_quadrado(_pq_t, _pq_h, _pq_ar, 6.0)
				pl.velocity.y = 0.0
	elif _pq_chao and not chao and _pq_blocos and pl.velocity.y <= jf + maxf(float(pl.gravity), 1.0) * 0.1 and not pl.is_diving:
		var g := maxf(float(pl.gravity), 1.0)
		_pq_h = jf * jf / (2.0 * g)
		_pq_ar = 2.0 * absf(jf) / g
		_pq_base = _pq_y
		_pq_t = gdt
		pl.position.y = _pq_base - Regras.pulo_quadrado(_pq_t, _pq_h, _pq_ar, 6.0)
		pl.velocity.y = 0.0
		_pq_poeira(pl.position.x)
	if chao:
		_pq_y = pl.position.y
		_pq_blocos = blocos_em(pl.position.x)
	_pq_chao = chao


func _pq_poeira(x: float) -> void:
	var gy := _gy()
	_snd("bloco_por_%d" % (_rng.randi() % 3), -12.0, 0.05, _rng.randf_range(0.9, 1.1))
	for k in 4:
		_spawn({"p": Vector2(x + _rng.randf_range(-12, 12), gy + 2.0), "v": Vector2(_rng.randf_range(-70, 70), _rng.randf_range(-150, -50)),
			"life": 0.4, "g": 600.0, "s": 5.0, "c": Color(0.46, 0.33, 0.22) if k > 0 else Color(0.37, 0.62, 0.27), "kind": "q"})


## Pedacinhos de bloco: quadradinhos com a própria textura, como as partículas de quebra do jogo.
func _shatter_col(col: Dictionary) -> void:
	var b := float(cfg.minecraft.bloco_px)
	var gy := _gy()
	var linhas: Array = col.linhas
	for r in 2:
		var tex := _mc(String(linhas[r]))
		for k in 5:
			var sx := float(_rng.randi() % 12)
			var sy := float(_rng.randi() % 12)
			_spawn({"p": Vector2(float(col.x) + _rng.randf() * b, gy + r * b + _rng.randf() * b * 0.6),
				"v": Vector2(_rng.randf_range(-140, 140), _rng.randf_range(-380, -120)), "life": _rng.randf_range(0.5, 0.85),
				"g": 1500.0, "s": 9.0, "tex": tex, "reg": Rect2(sx, sy, 3, 3), "kind": "frag", "floor": gy + 8.0})
	if String(col.fl) != "":
		var ft := _mc(String(col.fl))
		_spawn({"p": Vector2(float(col.x) + b * 0.5, gy - 20.0), "v": Vector2(_rng.randf_range(-60, 60), -260.0), "life": 0.7,
			"g": 1300.0, "s": 24.0, "tex": ft, "reg": Rect2(0, 0, 16, 16), "kind": "frag", "tint": _grama() if String(col.fl) == "short_grass" else Color.WHITE})


func _grama() -> Color:
	var g: Array = cfg.minecraft.cor_grama
	return Color(float(g[0]), float(g[1]), float(g[2]))


func _draw_blocos() -> void:
	var c: CanvasItem = _layers.blocos
	if not _mi.is_empty():
		_draw_minerador(c)
	# a onda de choque do smash descendo da plataforma até o chão
	if not _sm.is_empty() and _sm.has("onda") and manager.game != null:
		var wk := (float(_sm.t) - float(_sm.onda)) / 0.15
		if wk >= 0.0 and wk < 1.8:
			var y0 := float(_sm.y)
			var y1 := y0 + (_gy() - y0) * minf(wk, 1.0)
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
			c.draw_line(Vector2(float(_sm.x), y0), Vector2(float(_sm.x), y1), Color(1, 1, 0.85, clampf(1.8 - wk, 0.0, 1.0)), 6.0)
	if _cols.is_empty() or manager.game == null:
		return
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	var m: Dictionary = cfg.minecraft
	var b := float(m.bloco_px)
	var gy := _gy()
	var linhas: Array = m.linhas
	var esc: Array = m.escurece
	var view := _view_rect().grow(b)
	for col in _cols:
		if col.gone:
			continue
		var x := float(col.x)
		if x + b < view.position.x or x > view.end.x:
			continue
		var k := (_mc_t - float(col.t_in)) / 0.22
		if k <= 0.0:
			continue
		var dy := (1.0 - GMath.ease_out_back(minf(k, 1.0))) * b * 0.7
		var lc: Array = col.linhas
		for r in lc.size():
			var tex: Texture2D = _mc(String(lc[r]))
			if tex == null:
				continue
			var e := float(esc[r])
			c.draw_texture_rect(tex, Rect2(x, gy + r * b + dy, b, b), false, Color(e, e, e * 1.02))
		# a trinca antes de quebrar (os 10 estágios do próprio jogo, escurecendo como lá)
		if _mc_break >= 0.0 and float(col.brk) >= 0.0:
			var bk := clampf((_mc_break - float(col.brk)) / 0.5, 0.0, 0.999)
			if _mc_break >= float(col.brk):
				var st := _mc("destroy_stage_%d" % int(bk * 10.0))
				if st != null:
					for r in 2:
						c.draw_texture_rect(st, Rect2(x, gy + r * b + dy, b, b), false, Color(0.1, 0.08, 0.06, 0.85))
		# a trinca do golpe do smash (fica até o bloco estourar)
		if int(col.trinca) > 0 and _mc_break < 0.0:
			var st2 := _mc("destroy_stage_%d" % mini(int(col.trinca), 9))
			if st2 != null:
				for r in 2:
					c.draw_texture_rect(st2, Rect2(x, gy + r * b + dy, b, b), false, Color(0.1, 0.08, 0.06, 0.85))
		# flor ou grama nascendo em cima
		if String(col.fl) != "":
			var fk := clampf((k - 1.6) / 1.2, 0.0, 1.0)
			if fk > 0.0:
				var ft := _mc(String(col.fl))
				if ft != null:
					var hh := b * GMath.ease_out_back(fk)
					var tint := _grama() if String(col.fl) == "short_grass" else Color.WHITE
					c.draw_texture_rect(ft, Rect2(x + float(col.fx), gy - hh + dy, b, hh), false, tint * Color(0.92, 0.92, 0.92))
	# a rachadura inicial, antes da onda
	if _mc_t >= 0.0 and _mc_t < 0.7:
		var st2 := _mc("destroy_stage_%d" % clampi(int(_mc_t / 0.55 * 10.0), 0, 9))
		if st2 != null:
			var ox := float(m.origem) - b * 0.5
			for i in [-1, 0, 1]:
				c.draw_texture_rect(st2, Rect2(ox + i * b, gy, b, b), false, Color(0.05, 0.05, 0.05, 0.9))


# ------------------------------------------------------------------ minerador (original)

func _start_minerador() -> void:
	var c: Dictionary = cfg.minerador
	var nasce := clampf(_px() - float(c.atras), float(c.nasce_x[0]), float(c.nasce_x[1]))
	_mi = {"x": nasce, "dir": 1.0, "t": 0.0, "mode": "nasce", "mode_t": 0.0, "phase": 0.0,
		"hist": [], "sink": float(c.texel) * 34.0, "head_flip": false, "ghost": [], "leg_spin": 0.0,
		"q": 0.0, "fim": false, "nome": String(c.nome), "dest": float(c.patrulha[1]), "look": 0.0}
	active["minerador"] = true
	_snd("bloco_quebra_0", -6.0)


func _tick_minerador(gdt: float) -> void:
	var c: Dictionary = cfg.minerador
	var T := float(c.texel)
	_mi.t += gdt
	_mi.mode_t += gdt
	var spd := float(c.velocidade)
	var mode := String(_mi.mode)
	var moving := true
	match mode:
		"nasce":
			moving = false
			_mi.sink = maxf(0.0, float(_mi.sink) - gdt * T * 50.0)
			if _rng.randf() < 0.5:
				_spawn({"p": Vector2(float(_mi.x) + _rng.randf_range(-30, 30), _gy()), "v": Vector2(_rng.randf_range(-50, 50), _rng.randf_range(-200, -80)),
					"life": 0.5, "g": 700.0, "s": 6.0, "c": Color(0.46, 0.33, 0.22), "kind": "q"})
			if _mi.sink <= 0.0:
				_next_mode("anda")
		"fuga":
			spd *= 2.4
			if _mi.mode_t > 1.3:
				_mi.dir = -float(_mi.dir)
				_next_mode("anda")
		"afunda":
			# preso no bloco: não anda enquanto afunda e volta
			moving = false
			if _mi.mode_t > maxf(1.0, float(_mi.get("mode_len", 1.2))):
				_next_mode("anda")
		"olha":
			moving = false
			if _mi.mode_t > 1.4:
				_mi.look = 0.0
				_next_mode("fuga")
		"some":
			moving = false
			if _mi.mode_t > 0.05:
				_poof(Vector2(float(_mi.x), _gy() - T * 16.0))
				_mi = {}
				active.erase("minerador")
				return
		_:
			if mode == "parede" and _mi.mode_t > 1.7:
				# desiste da parede invisível, dá meia-volta e patrulha para o outro lado
				var pat: Array = c.patrulha
				_mi.dir = -float(_mi.dir)
				_mi.dest = float(pat[0]) if float(_mi.dir) < 0.0 else float(pat[1])
				_next_mode("anda")
			elif _mi.mode_t > float(_mi.get("mode_len", 1.2)) and mode != "parede":
				var opcoes := ["trava", "helice", "cabeca", "elastico", "anda", "trava", "helice"]
				if absf(float(_mi.dest) - float(_mi.x)) > 90.0:
					opcoes.append("afunda")
				_next_mode(opcoes[_rng.randi() % opcoes.size()])
	# andar (com o "lag" do modo trava: a posição anda aos trancos)
	if moving:
		var step: float = spd * gdt * float(_mi.dir)
		if mode == "trava":
			_mi.q += step
			if int(_mi.mode_t * 5.0) != int((_mi.mode_t - gdt) * 5.0):
				_mi.x += _mi.q
				_mi.q = 0.0
		elif mode != "parede":
			_mi.x += step
		var passou: bool = (float(_mi.x) <= float(_mi.dest)) if float(_mi.dir) < 0.0 else (float(_mi.x) >= float(_mi.dest))
		if passou:
			_mi.x = float(_mi.dest)
			if mode != "parede":
				_next_mode("parede")
	# fase do passo
	var ph_speed := 5.5
	if mode == "trava":
		if int(_mi.mode_t * 5.0) != int((_mi.mode_t - gdt) * 5.0):
			_mi.phase += 0.2 * TAU
	elif moving or mode == "parede":
		_mi.phase += gdt * ph_speed
	if mode == "helice":
		_mi.leg_spin += gdt * 17.0
	# elástico: volta para onde estava 0,7 s atrás, deixando um fantasma
	var hist: Array = _mi.hist
	hist.append(float(_mi.x))
	if hist.size() > 60:
		hist.pop_front()
	if mode == "elastico" and int(_mi.mode_t / 0.55) != int((_mi.mode_t - gdt) / 0.55) and hist.size() > 40:
		(_mi.ghost as Array).append({"x": float(_mi.x), "t": 0.0, "phase": float(_mi.phase)})
		_mi.x = float(hist[0])
	if mode == "afunda":
		var k := float(_mi.mode_t)
		_mi.sink = T * 16.0 * GMath.smooth(0.0, 0.25, k) * (1.0 - GMath.smooth(0.75, 0.95, k))
	elif mode != "nasce":
		_mi.sink = maxf(0.0, float(_mi.sink) - gdt * 200.0)
	if mode == "parede":
		# andando contra uma parede que não existe: as pernas não param e ele treme no lugar,
		# depois olha para trás antes de desistir
		_mi.x = float(_mi.dest) + sin(_mi.t * 31.0) * 1.5
		_mi.head_flip = _mi.mode_t > 0.9 and _mi.mode_t < 1.4
	var gh: Array = _mi.ghost
	for i in range(gh.size() - 1, -1, -1):
		gh[i].t += gdt
		if float(gh[i].t) > 0.22:
			gh.remove_at(i)


func _next_mode(m: String) -> void:
	_mi.mode = m
	_mi.mode_t = 0.0
	_mi.mode_len = _rng.randf_range(0.8, 1.5)
	_mi.head_flip = m == "cabeca"
	if m == "helice":
		_snd("carrega", -16.0, 0.3, 0.6)


func _rig_pose(phase: float, mode: String) -> Dictionary:
	var swing := sin(phase) * 0.6
	var pose := {"perna_f": swing, "perna_t": -swing, "braco_f": -swing * 0.85, "braco_t": swing * 0.85,
		"cabeca": sin(phase * 2.0) * 0.04, "bob": absf(sin(phase)) * 2.0}
	if mode == "helice":
		pose.perna_f = float(_mi.leg_spin)
		pose.perna_t = float(_mi.leg_spin) + PI
		pose.braco_f = sin(_mi.t * 20.0) * 1.2
		pose.braco_t = -sin(_mi.t * 20.0) * 1.2
	elif mode in ["nasce", "olha"]:
		pose.perna_f = 0.0
		pose.perna_t = 0.0
		pose.braco_f = -0.2 if mode == "olha" else -2.6
		pose.braco_t = 0.1 if mode == "olha" else -2.4
		pose.bob = 0.0
	elif mode == "fuga":
		pose.braco_f = -2.9 + sin(phase * 2.0) * 0.3
		pose.braco_t = -2.7 + cos(phase * 2.0) * 0.3
	return pose


func _draw_minerador(c: CanvasItem) -> void:
	var T := float(cfg.minerador.texel)
	var gy := _gy()
	for g in _mi.ghost:
		_draw_rig(c, float(g.x), gy, float(_mi.dir), _rig_pose(float(g.phase), "anda"), Color(0.6, 1.0, 0.7, 0.35), false)
	var mode := String(_mi.mode)
	var mod := Color.WHITE
	# o mundo dele é claro e o corredor está no escuro: um pouco de sombra para casar
	mod = Color(0.88, 0.86, 0.84)
	_draw_rig(c, float(_mi.x), gy + float(_mi.sink), float(_mi.dir), _rig_pose(float(_mi.phase), mode), mod, bool(_mi.head_flip))


## Rótulos por cima dos atores: a plaquinha do minerador e as porcentagens da luta.
func _draw_rotulos() -> void:
	var c: CanvasItem = _layers.rotulos
	if not _mi.is_empty():
		_draw_plaquinha(c)
	transito.desenha_rotulo(c)
	if not _sm.is_empty():
		var t := float(_sm.t)
		var fade := GMath.smooth(0.6, 0.9, t) * (1.0 - GMath.smooth(6.4, 6.8, t))
		var surface := float(_sm.y) + 3.0
		var cx := float(_sm.x)
		if t > 1.0 and t < 6.4:
			_pct(c, Vector2(cx + float(_sm.bx), surface - 176.0), int(_sm.pb), fade)
			if bool(_sm.kiko):
				_pct(c, Vector2(cx + float(_sm.kx), surface - 176.0), int(_sm.pk), fade)


func _draw_plaquinha(c: CanvasItem) -> void:
	var T := float(cfg.minerador.texel)
	var gy := _gy()
	var mode := String(_mi.mode)
	var nome := String(_mi.nome)
	if mode in ["trava", "elastico"] and int(_clock * 8.0) % 3 == 0:
		nome = nome.substr(0, 14) + "█" + nome.substr(15)
	elif mode == "helice" and int(_clock * 6.0) % 4 == 0:
		nome = "null"
	var fnt := ThemeDB.fallback_font
	var tw := fnt.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var top := gy + float(_mi.sink) - T * 34.0 - 14.0
	if float(_mi.sink) < T * 20.0:
		c.draw_rect(Rect2(float(_mi.x) - tw * 0.5 - 3.0, top - 13.0, tw + 6.0, 16.0), Color(0, 0, 0, 0.45))
		c.draw_string(fnt, Vector2(float(_mi.x) - tw * 0.5, top), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.92))


## O bonequinho de blocos osso a osso. Vista de lado olhando para a direita; dir = -1 espelha.
func _draw_rig(c: CanvasItem, x: float, foot_y: float, dir: float, pose: Dictionary, mod: Color, head_flip: bool) -> void:
	var tex := _t(String(orig.get("minerador", {}).get("png", "")))
	if tex == null:
		return
	var reg: Dictionary = orig.minerador.regioes
	var T := float(cfg.minerador.texel)
	var base := Transform2D(0.0, Vector2(dir, 1.0), 0.0, Vector2(x, foot_y - float(pose.bob)))
	var hip := Vector2(0.0, -12.0 * T)
	var back := Color(mod.r * 0.68, mod.g * 0.68, mod.b * 0.7, mod.a)
	var r := func(k: String) -> Rect2:
		var a: Array = reg[k]
		return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
	var torso_xf := base * Transform2D(0.0, hip)
	var shoulder := Vector2(0.0, -11.0 * T)
	# braço e perna de trás
	c.draw_set_transform_matrix(torso_xf * Transform2D(float(pose.braco_t), shoulder))
	c.draw_texture_rect_region(tex, Rect2(-2.0 * T, -1.0 * T, 4.0 * T, 12.0 * T), r.call("braco"), back)
	c.draw_set_transform_matrix(base * Transform2D(float(pose.perna_t), hip))
	c.draw_texture_rect_region(tex, Rect2(-2.0 * T, 0.0, 4.0 * T, 12.0 * T), r.call("perna"), back)
	# tronco, perna da frente, cabeça
	c.draw_set_transform_matrix(torso_xf)
	c.draw_texture_rect_region(tex, Rect2(-2.0 * T, -12.0 * T, 4.0 * T, 12.0 * T), r.call("tronco"), mod)
	c.draw_set_transform_matrix(base * Transform2D(float(pose.perna_f), hip))
	c.draw_texture_rect_region(tex, Rect2(-2.0 * T, 0.0, 4.0 * T, 12.0 * T), r.call("perna"), mod)
	var head_xf := torso_xf * Transform2D(float(pose.cabeca), Vector2(0.0, -12.0 * T))
	if head_flip:
		head_xf = head_xf * Transform2D(0.0, Vector2(-1.0, 1.0), 0.0, Vector2.ZERO)
	c.draw_set_transform_matrix(head_xf)
	c.draw_texture_rect_region(tex, Rect2(-4.5 * T, -10.0 * T, 10.0 * T, 10.0 * T), r.call("cabeca"), mod)
	# braço da frente com a picareta
	var arm_xf := torso_xf * Transform2D(float(pose.braco_f), shoulder)
	c.draw_set_transform_matrix(arm_xf * Transform2D(-0.55, Vector2(0.0, 9.5 * T)))
	c.draw_texture_rect_region(tex, Rect2(-6.5 * T, -9.0 * T, 12.0 * T, 12.0 * T), r.call("picareta"), mod)
	c.draw_set_transform_matrix(arm_xf)
	c.draw_texture_rect_region(tex, Rect2(-2.0 * T, -1.0 * T, 4.0 * T, 12.0 * T), r.call("braco"), mod)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func _poof(at: Vector2) -> void:
	_snd("poof", -6.0)
	for k in 14:
		_spawn({"p": at + Vector2(_rng.randf_range(-40, 40), _rng.randf_range(-70, 60)), "v": Vector2(_rng.randf_range(-40, 40), _rng.randf_range(-90, -20)),
			"life": _rng.randf_range(0.5, 0.9), "g": -40.0, "s": _rng.randf_range(22.0, 38.0), "kind": "poof", "drag": 0.97})


# ------------------------------------------------------------------ vigia (original)

func _tick_vigia(dt: float) -> void:
	var c: Dictionary = cfg.vigia
	var sc = manager.scene
	if bool(_vg.armado):
		_vg.armado = false
		_vg.t = 0.0
		var xr: Array = c.x
		_vg.x = clampf(_px() + float(c.adiante), float(xr[0]), float(xr[1]))
		if sc != null and sc.has_method("_play_sfx"):
			sc._play_sfx("queda_energia", -6.0)
		_snd("zumbido", -8.0)
		manager.cam.add_trauma(0.1)
		manager.log_event("fusão vigia aparece x=%d" % int(_vg.x))
		return
	_vg.t = float(_vg.t) + dt
	if float(_vg.t) > float(c.dura):
		manager.log_event("fusão vigia some")
		_vg = {}
		active.erase("vigia")


## Quanto a tela está apagada agora pela queda de luz do vigia (0..0,88). A luz volta com duas
## piscadas lentas (abaixo de 3 por segundo, como manda o SafetyGovernor).
func _escuro_k() -> float:
	if _vg.is_empty() or bool(_vg.get("armado", true)):
		return 0.0
	var t := float(_vg.t)
	var dur := float(cfg.vigia.dura)
	var k := GMath.smooth(0.0, 0.08, t)
	var back := dur - 0.55
	if t > back:
		var u := t - back
		k = 0.0 if u > 0.5 else (0.0 if (u > 0.12 and u < 0.3) else 1.0)
	return 0.88 * k


func _draw_escuro() -> void:
	var k := _escuro_k()
	if k <= 0.0:
		return
	_escuro.draw_rect(Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size), Color(0.0, 0.0, 0.01, k))


func _vigia_alpha() -> float:
	# ele só existe enquanto está escuro
	return clampf(_escuro_k() / 0.88, 0.0, 1.0)


func _vigia_top() -> Vector2:
	var T := float(cfg.minerador.texel)
	return Vector2(float(_vg.x) - 8.0 * T, _gy() - 32.0 * T)


func _draw_vigia() -> void:
	var c: CanvasItem = _layers.vigia
	var a := _vigia_alpha()
	if a <= 0.0:
		return
	var tex := _t(String(orig.get("vigia", {}).get("png", "")))
	if tex == null:
		return
	var T := float(cfg.minerador.texel)
	var top := _vigia_top()
	c.draw_texture_rect(tex, Rect2(top, Vector2(16.0, 32.0) * T), false, Color(1, 1, 1, a))
	# o rosto: estática (12 quadros por segundo, cinza bem escuro)
	var face: Array = orig.vigia.rosto
	var fr := int(_clock * 12.0)
	for yy in int(face[3]):
		for xx in int(face[2]):
			var h := float(((xx + 3) * 73856093 ^ (yy + 7) * 19349663 ^ fr * 83492791) & 0xff) / 255.0
			if h > 0.55:
				var g := 0.1 + 0.22 * h
				c.draw_rect(Rect2(top + Vector2(float(face[0]) + xx, float(face[1]) + yy) * T, Vector2(T, T)), Color(g, g, g * 1.1, a))


## Por cima do escuro: o contorno frio do vigia e a lanterna do capacete mirando no estagiário.
func _draw_noite() -> void:
	var a := _vigia_alpha()
	if a <= 0.0:
		return
	var c := _noite
	var T := float(cfg.minerador.texel)
	var top := _vigia_top()
	var t := float(_vg.t)
	var rim := Color(0.45, 0.55, 0.75, 0.22 * a)
	var tex := _t(String(orig.get("vigia", {}).get("png", "")))
	if tex != null:
		for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1)]:
			c.draw_texture_rect(tex, Rect2(top + o * 2.0, Vector2(16.0, 32.0) * T), false, rim)
	var halo: Texture2D = DcAssetsRef.tex("fx", "glow_white")
	var lan: Array = orig.vigia.lanterna
	var lp := top + Vector2(float(lan[0]), float(lan[1])) * T
	var k := GMath.smooth(0.25, 0.4, t) * a
	if k <= 0.0 or halo == null:
		return
	var target := Vector2(_px(), _gy() - 90.0)
	var d := (target - lp).normalized()
	var nrm := Vector2(-d.y, d.x)
	var far := lp + d * minf(lp.distance_to(target) + 120.0, 900.0)
	c.draw_polygon(PackedVector2Array([lp + nrm * 4.0, lp - nrm * 4.0, far - nrm * 90.0, far + nrm * 90.0]),
		PackedColorArray([Color(0.75, 0.85, 1.0, 0.3 * k), Color(0.75, 0.85, 1.0, 0.3 * k), Color(0.75, 0.85, 1.0, 0.0), Color(0.75, 0.85, 1.0, 0.0)]))
	c.draw_texture_rect(halo, Rect2(lp - Vector2(30, 30), Vector2(60, 60)), false, Color(0.85, 0.92, 1.0, 0.95 * k))
	c.draw_texture_rect(halo, Rect2(target - Vector2(70, 70), Vector2(140, 140)), false, Color(0.75, 0.85, 1.0, 0.18 * k))


# ------------------------------------------------------------------ gta: a rua carregando

func _start_gta() -> void:
	var g: Dictionary = cfg.gta
	transito.carrega()
	_gta_t = 0.0
	active["gta"] = true
	var zg: Array = (cfg.get("zonas", {}) as Dictionary).get("gta", [920, 1450])
	ambiente.zona("cidade", float(zg[0]), float(zg[1]), true)
	for spec in g.props:
		var meta: Dictionary = gta_meta.get("props", {}).get(String(spec.nome), {})
		if meta.is_empty():
			continue
		var n := _sprite(meta, _layers.rua)
		n.position = Vector2(float(spec.x), _gy())
		n.flip_h = bool(spec.get("espelha", false))
		n.visible = false
		_props.append({"node": n, "spec": spec, "t": -float(spec.atraso), "luz": spec.get("luz", []), "out": -1.0, "meta": meta})
	for spec in g.pedestres:
		var meta2: Dictionary = gta_meta.get("pedestres", {}).get(String(spec.id), {})
		if meta2.is_empty():
			continue
		var n2 := _sprite(meta2, _layers.gente)
		n2.position = Vector2(float(spec.x), _gy())
		n2.visible = false
		var dir := signf(float(spec.ate) - float(spec.x))
		var faixa: Array = spec.get("faixa", [0, 0])
		_peds.append({"node": n2, "spec": spec, "meta": meta2, "t": -float(spec.atraso), "x": float(spec.x), "y": float(faixa[0]),
			"z": int(faixa[1]),
			"dir": dir, "anim": String(spec.anda), "at": 0.0, "out": -1.0, "estado": "anda"})


func _sprite(meta: Dictionary, parent: Node) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _t(String(meta.png))
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, float(meta.w), float(meta.h))
	var esc := float(gta_meta.get("escala_no_jogo", 2))
	s.scale = Vector2(esc, esc)
	s.offset = -Vector2(float(meta.anchor[0]), float(meta.anchor[1]))
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = STREAM_SHADER
	if s.texture != null:
		m.set_shader_parameter("texels", Vector2(s.texture.get_width(), s.texture.get_height()))
	m.set_shader_parameter("fade", 0.0)
	m.set_shader_parameter("sem_textura", 1.0)
	s.material = m
	parent.add_child(s)
	return s


## Carregar como o San Andreas: silhueta cinza sem textura (fade pontilhado), depois a textura.
func _stream(it: Dictionary, t: float, tint: Color) -> void:
	var n: Sprite2D = it.node
	var m := n.material as ShaderMaterial
	if t < 0.0:
		n.visible = false
		return
	n.visible = true
	var fade := GMath.smooth(0.0, 0.14, t)
	var flat := 1.0 - GMath.smooth(0.32, 0.62, t)
	if float(it.out) >= 0.0:
		var o := float(it.out)
		flat = maxf(flat, GMath.smooth(0.0, 0.15, o))
		fade = minf(fade, 1.0 - GMath.smooth(0.15, 0.45, o))
		if o > 0.45:
			n.visible = false
	m.set_shader_parameter("fade", fade)
	m.set_shader_parameter("sem_textura", flat)
	m.set_shader_parameter("tint", tint)


func _tint() -> Color:
	# o corredor está escuro e vermelho de alarme: as peças entram um pouco apagadas
	return Color(0.84, 0.8, 0.8)


func _tick_gta(gdt: float) -> void:
	_gta_t += gdt
	for it in _props:
		var was := float(it.t)
		it.t = was + gdt
		if was < 0.0 and float(it.t) >= 0.0:
			_snd("carrega", -13.0, 0.08, _rng.randf_range(0.9, 1.15))
		if bool(it.get("sai", false)):
			it.out = float(it.out) + gdt
		_stream(it, float(it.t), _tint())
	for p in _peds:
		_tick_ped(p, gdt)
	# acabou de sumir tudo
	if _props.all(func(i): return float(i.out) > 0.5) and _peds.all(func(i): return float(i.out) > 0.5) and not _props.is_empty():
		for list in [_props, _peds]:
			for it in list:
				(it.node as Node).queue_free()
			list.clear()
		_gta_t = -1.0
		active.erase("gta")
		ambiente.zona("cidade", 0.0, 0.0, false)


func _ped_frame(p: Dictionary, anim: String, t: float) -> int:
	var a: Dictionary = p.meta.anims.get(anim, {})
	if a.is_empty():
		return 0
	var n := int(a.quadros)
	var i := int(t * float(a.fps))
	i = posmod(i, n) if bool(a.laco) else mini(i, n - 1)
	return int(a.primeiro) + i


func _ped_len(p: Dictionary, anim: String) -> float:
	var a: Dictionary = p.meta.anims.get(anim, {})
	return float(a.get("quadros", 1)) / float(a.get("fps", 15)) if not a.is_empty() else 0.0


func _play_ped(p: Dictionary, anim: String) -> void:
	if p.meta.anims.has(anim):
		p.anim = anim
		p.at = 0.0


func _tick_ped(p: Dictionary, gdt: float) -> void:
	var was := float(p.t)
	p.t = was + gdt
	if float(p.t) < 0.0:
		if bool(p.get("sai", false)):
			p.out = float(p.out) + gdt
		_stream(p, -1.0, _tint())
		return
	if was < 0.0:
		_snd("carrega", -14.0, 0.08, 0.8)
	p.at = float(p.at) + gdt
	var spec: Dictionary = p.spec
	var anim := String(p.anim)
	match String(p.estado):
		"anda":
			p.x = float(p.x) + float(p.dir) * float(spec.vel) * gdt
			if (float(p.dir) < 0.0 and float(p.x) <= float(spec.ate)) or (float(p.dir) > 0.0 and float(p.x) >= float(spec.ate)):
				p.estado = "parado"
				_play_ped(p, "IDLE_stance")
		"olha":
			if float(p.at) >= _ped_len(p, anim):
				p.estado = "parado"
				_play_ped(p, "IDLE_stance")
		"mergulha":
			# pula para fora da faixa do carro, para perto da câmera
			var k := clampf(float(p.at) / 0.6, 0.0, 1.0)
			p.y = maxf(float(p.y), 22.0 * GMath.ease_out_cubic(k))
			p.x = float(p.x) + float(p.dir) * 150.0 * gdt * (1.0 - k)
			if float(p.at) >= _ped_len(p, anim):
				p.estado = "chao"
				p.at = 0.0
		"chao":
			if float(p.at) > 0.9 and anim == "EV_dive":
				_play_ped(p, "getup_front")
			elif anim == "getup_front" and float(p.at) >= _ped_len(p, anim):
				p.estado = "confuso"
				_play_ped(p, "XPRESSscratch")
		"confuso":
			if float(p.at) >= _ped_len(p, anim):
				p.estado = "parado"
				_play_ped(p, "IDLE_stance")
		"maos":
			if float(p.at) >= 1.6:
				p.estado = "anda"
				spec = spec.duplicate()
				spec.ate = float(p.x) + 140.0 * float(p.dir)
				p.spec = spec
				_play_ped(p, String(spec.anda))
	if bool(p.get("sai", false)):
		p.out = float(p.out) + gdt
	var n: Sprite2D = p.node
	var meta: Dictionary = p.meta
	var fi := _ped_frame(p, String(p.anim), float(p.at))
	var cols := int(meta.cols)
	n.region_rect = Rect2(float(fi % cols) * float(meta.w), float(fi / cols) * float(meta.h), float(meta.w), float(meta.h))
	n.flip_h = float(p.dir) > 0.0
	n.position = Vector2(float(p.x), _gy() + float(p.y))
	n.z_index = maxi(int(p.z), 2 if float(p.y) > 8.0 else 0)
	_stream(p, float(p.t), _tint())


func _draw_rua() -> void:
	var c: CanvasItem = _layers.rua
	# o rasgo do GTA na parede por onde o carro sai
	if not _car.is_empty():
		_draw_portal(c)
	# marcas de pneu no chão
	for s in _skids:
		var a := clampf(1.0 - float(s.age) / 6.0, 0.0, 1.0) * 0.55
		c.draw_line(s.a, s.b, Color(0.05, 0.05, 0.06, a), 5.0)


func _draw_luz() -> void:
	var c: CanvasItem = _layers.luz
	var halo: Texture2D = DcAssetsRef.tex("fx", "glow_white")
	var gy := _gy()
	# postes de vapor de sódio: acendem rosados e esquentam até o laranja, com duas piscadas
	for it in _props:
		var luz: Array = it.luz
		if luz.is_empty() or not (it.node as Sprite2D).visible:
			continue
		var lt := float(it.t) - 0.75
		if lt < 0.0:
			continue
		var warm := GMath.smooth(0.0, 1.4, lt)
		var on := 1.0 if (lt > 0.35 or lt < 0.12) and not (lt > 0.5 and lt < 0.6) else 0.35
		if float(it.out) >= 0.0:
			on *= 1.0 - GMath.smooth(0.0, 0.2, float(it.out))
		var col := Color(1.0, 0.45, 0.55).lerp(SODIO, warm)
		var p := Vector2(float(it.spec.x) + float(luz[0]) * (-1.0 if bool(it.spec.get("espelha", false)) else 1.0), gy + float(luz[1]))
		if halo != null:
			c.draw_texture_rect(halo, Rect2(p - Vector2(70, 70), Vector2(140, 140)), false, Color(col, 0.55 * on))
		if float(luz[1]) < -100.0:
			var w := 150.0
			c.draw_polygon(PackedVector2Array([p + Vector2(-8, 6), p + Vector2(8, 6), Vector2(p.x + w, gy + 6), Vector2(p.x - w, gy + 6)]),
				PackedColorArray([Color(col, 0.16 * on), Color(col, 0.16 * on), Color(col, 0.0), Color(col, 0.0)]))
			c.draw_set_transform(Vector2(p.x, gy + 4.0), 0.0, Vector2(1.0, 0.12))
			if halo != null:
				c.draw_texture_rect(halo, Rect2(Vector2(-160, -160), Vector2(320, 320)), false, Color(col, 0.28 * on))
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
	transito.desenha_luz(c, halo)
	# faróis do carro
	if not _car.is_empty() and halo != null:
		_draw_farois(c, halo)
		if _vigia_no_carro():
			var jp := _janela_pos() + Vector2(0.0, -6.0 * float(_car.s))
			var hs := 26.0 * float(_car.s)
			c.draw_texture_rect(halo, Rect2(jp - Vector2(hs, hs) * 0.5, Vector2(hs, hs)), false, Color(1.0, 0.85, 0.5, 0.5))


# ------------------------------------------------------------------ carro

func _start_carro() -> void:
	var meta: Dictionary = gta_meta.get("carro", {})
	if meta.is_empty():
		return
	var c: Dictionary = cfg.carro
	var n := _sprite(meta, _layers.carro)
	n.visible = false
	var portal: Array = c.portal
	_car = {"node": n, "meta": meta, "t": 0.0, "x": float(portal[0]), "y": float(c.sai_y), "head": -90.0, "s": 0.42,
		"wheel": 0.0, "v": 0.0, "estado": "rasgo", "portal": 0.0, "honk": false, "tires": false, "smoke": 0.0, "slowmo": false}
	var vol := Node2D.new()
	vol.name = "volante"
	vol.draw.connect(_draw_volante.bind(vol))
	_layers.carro.add_child(vol)
	n.set_meta("volante", vol)
	active["carro"] = true
	_snd("motor", -8.0)
	manager.cam.add_trauma(0.12)
	# o executivo olha para os dois lados (roadcross) quando ouve o motor
	for p in _peds:
		if String(p.spec.id) == "wmybu" and String(p.estado) in ["parado", "anda"]:
			p.estado = "olha"
			_play_ped(p, "roadcross")


func _car_frame(head: float, wheel: float) -> Rect2:
	var meta: Dictionary = _car.meta
	var hs: Array = meta.headings
	var best := 0
	var bd := INF
	for i in hs.size():
		var d := absf(wrapf(head - float(hs[i]), -180.0, 180.0))
		if d < bd:
			bd = d
			best = i
	var ph := posmod(int(wheel), int(meta.wheel_phases))
	return Rect2(float(ph) * float(meta.w), float(best) * float(meta.h), float(meta.w), float(meta.h))


func _tick_carro(gdt: float, dt: float) -> void:
	var c: Dictionary = cfg.carro
	_car.t = float(_car.t) + gdt
	var t := float(_car.t)
	var portal: Array = c.portal
	var px0 := float(portal[0])
	var stop_x := float(c.para_x)
	var head := float(_car.head)
	# o rasgo abre (0..0,5), o carro sai vindo para a câmera (0,5..1,1)
	_car.portal = GMath.smooth(0.0, 0.45, t) * (1.0 - GMath.smooth(2.0, 2.6, t))
	if t >= 0.5 and t < 1.1:
		var k := GMath.ease_out_cubic((t - 0.5) / 0.6)
		_car.s = lerpf(0.42, 1.0, k)
		_car.y = lerpf(float(c.sai_y), -6.0, k)
		head = -90.0
		_car.wheel = float(_car.wheel) + gdt * 22.0
		if not bool(_car.honk) and t > 0.62:
			_car.honk = true
			_snd("buzina", -5.0)
	elif t >= 1.1 and t < 1.75:
		# a derrapagem: gira até passar do ponto, escorrega de lado para a esquerda
		var k2 := (t - 1.1) / 0.65
		head = lerpf(-90.0, -200.0, GMath.ease_out_cubic(k2))
		_car.x = lerpf(px0, stop_x + 30.0, GMath.ease_out_cubic(k2))
		_car.s = 1.0
		_car.y = -6.0
		_car.wheel = float(_car.wheel) + gdt * 6.0
		if not bool(_car.tires):
			_car.tires = true
			_snd("pneu", -6.0)
			for p in _peds:
				if String(p.spec.id) == "wmybu":
					p.estado = "mergulha"
					_play_ped(p, "EV_dive")
					p.dir = -1.0
				elif String(p.estado) != "maos":
					p.estado = "maos"
					_play_ped(p, "handsup")
		if not bool(_car.slowmo) and t > 1.22:
			_car.slowmo = true
			manager.cam.slowmo(520.0, 420.0)
			manager.cam.zoom_punch(0.05, 6.0, 14.0)
			manager.cam.add_trauma(0.22)
		_smoke_rear(head, 2)
		_skid_mark(head)
	elif t >= 1.75 and t < 2.5:
		var k3 := GMath.ease_in_out_sine((t - 1.75) / 0.35)
		head = lerpf(-200.0, -180.0, k3)
		_car.x = lerpf(stop_x + 30.0, stop_x, k3)
		if t > 2.05 and bool(_car.honk) and not bool(_car.get("honk2", false)):
			_car.honk2 = true
			_snd("buzina", -4.0, 0.0, 0.97)
		if _rng.randf() < 0.2:
			_smoke_rear(head, 1)
	elif t >= 2.5:
		# vai embora pela esquerda, acelerando
		head = -180.0
		_car.v = minf(float(c.fuga_vel), float(_car.v) + gdt * 900.0)
		_car.x = float(_car.x) - float(_car.v) * gdt
		_car.wheel = float(_car.wheel) + gdt * float(_car.v) / 30.0
		if not bool(_car.get("vroom", false)):
			_car.vroom = true
			_snd("motor", -6.0, 0.0, 1.15)
		if _rng.randf() < 0.5:
			_smoke_rear(head, 1)
		var view := _view_rect()
		if float(_car.x) < view.position.x - 300.0 or float(_car.x) < -400.0:
			_libera_carro(_car.node)
			_car = {}
			active.erase("carro")
			hud.acende_estrela()
			_forja_pendente = 4.0
			for p in _peds:
				if String(p.estado) == "parado":
					_play_ped(p, "IDLE_stance")
			return
	_car.head = head
	# câmera: olha um pouco para o carro na saída do rasgo
	if t < 0.05:
		manager.cam.look_at(Vector2(clampf((px0 - _px()) * 0.35, -160.0, 160.0), -10.0), 0.5)
	elif t > 2.6 and t < 2.7:
		manager.cam.look_at(Vector2.ZERO, 0.6)
	var n: Sprite2D = _car.node
	n.visible = t >= 0.5
	n.region_rect = _car_frame(head, float(_car.wheel))
	var esc := float(gta_meta.get("escala_no_jogo", 2))
	n.scale = Vector2(esc, esc) * float(_car.s)
	n.position = Vector2(float(_car.x), _gy() + float(_car.y))
	# saindo do rasgo: escuro no fundo, ganhando a luz do corredor
	var lit := GMath.smooth(0.5, 1.0, t)
	var m := n.material as ShaderMaterial
	m.set_shader_parameter("fade", GMath.smooth(0.5, 0.62, t))
	m.set_shader_parameter("sem_textura", 0.0)
	m.set_shader_parameter("tint", Color(0.85, 0.82, 0.82).lerp(Color(0.25, 0.2, 0.18), 1.0 - lit))
	if n.has_meta("volante"):
		(n.get_meta("volante") as CanvasItem).queue_redraw()
	for s in _skids:
		s.age = float(s.age) + gdt
	for i in range(_skids.size() - 1, -1, -1):
		if float(_skids[i].age) > 6.0:
			_skids.remove_at(i)


func _libera_carro(n: Node) -> void:
	if n.has_meta("volante"):
		var v = n.get_meta("volante")
		if is_instance_valid(v):
			(v as Node).queue_free()
	n.queue_free()


## Onde o Vigia (original) senta: o centro do vidro escuro do heading atual, empurrado ~0,5 m
## (19 px de sprite a 38 px/m) para a frente do carro; de frente para a câmera não anda.
func _janela_pos() -> Vector2:
	var meta: Dictionary = _car.meta
	var hs: Array = meta.headings
	var best := 0
	var bd := INF
	for i in hs.size():
		var d := absf(wrapf(float(_car.head) - float(hs[i]), -180.0, 180.0))
		if d < bd:
			bd = d
			best = i
	var j: Array = (meta.janela as Array)[best]
	var h := deg_to_rad(float(_car.head))
	var local := Vector2(float(j[0]) - float(meta.anchor[0]), float(j[1]) - float(meta.anchor[1])) + Vector2(cos(h), 0.0) * 19.0
	var esc := float(gta_meta.get("escala_no_jogo", 2)) * float(_car.s)
	return Vector2(float(_car.x), _gy() + float(_car.y)) + local * esc


func _vigia_no_carro() -> bool:
	return not _car.is_empty() and float(_car.t) >= 0.62 and (_car.node as CanvasItem).visible


func _draw_volante(c: CanvasItem) -> void:
	if not _vigia_no_carro():
		return
	var p := _janela_pos()
	var k := float(_car.s) * float(gta_meta.get("escala_no_jogo", 2))
	# capacete escuro e ombros, contra o vidro
	var pts := PackedVector2Array()
	for i in 14:
		var a := PI + PI * float(i) / 13.0
		pts.append(p + Vector2(cos(a) * 5.0, sin(a) * 6.0 - 1.0) * k)
	pts.append(p + Vector2(4.0, 3.0) * k)
	pts.append(p + Vector2(-4.0, 3.0) * k)
	c.draw_colored_polygon(pts, Color(0.03, 0.03, 0.05, 0.92))
	c.draw_rect(Rect2(p + Vector2(-5.5, 3.0) * k, Vector2(11.0, 3.0) * k), Color(0.04, 0.04, 0.06, 0.8))


## Pontos do carro na tela: as rodas de trás e os faróis, girando com a direção.
func _car_point(local: Vector2) -> Vector2:
	var h := deg_to_rad(float(_car.head))
	var fwd := Vector2(cos(h), sin(h) * 0.22)
	var side := Vector2(-sin(h) * 0.3, cos(h) * 0.05)
	var s := float(_car.s)
	return Vector2(float(_car.x), _gy() + float(_car.y)) + (fwd * local.x + side * local.y) * 76.0 * s


func _smoke_rear(head: float, n: int) -> void:
	for k in n:
		var side := -1.0 if k % 2 == 0 else 1.0
		var p := _car_point(Vector2(-1.7, side * 0.8)) + Vector2(0.0, -6.0)
		_spawn({"p": p, "v": Vector2(_rng.randf_range(-40, 40), _rng.randf_range(-70, -25)), "life": _rng.randf_range(0.7, 1.2),
			"g": -30.0, "s": _rng.randf_range(16.0, 28.0), "kind": "fumaca", "drag": 0.96})


func _skid_mark(head: float) -> void:
	for side in [-1.0, 1.0]:
		var p := _car_point(Vector2(-1.7, side * 0.8))
		p.y = _gy() - 2.0 + side * 2.0
		var key := "skid%d" % int(side)
		if _car.has(key):
			_skids.append({"a": _car[key], "b": p, "age": 0.0})
		_car[key] = p


func _draw_portal(c: CanvasItem) -> void:
	var k := float(_car.portal)
	if k <= 0.01:
		return
	var portal: Array = cfg.carro.portal
	var cen := Vector2(float(portal[0]), _gy() + float(portal[1]))
	var rx := 180.0 * k
	var ry := 120.0 * k
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var n := 28
	for i in n:
		var a := TAU * float(i) / n
		var jag := 1.0 + 0.12 * sin(a * 7.0 + _clock * 3.0) + 0.08 * sin(a * 13.0 - _clock * 5.0)
		var p := cen + Vector2(cos(a) * rx, sin(a) * ry) * jag
		pts.append(p)
		uvs.append(Vector2(0.5 + cos(a) * 0.5 * jag, 0.5 + sin(a) * 0.5 * jag))
	# lá dentro: fim de tarde numa rua de cidade grande (céu roxo-laranja, sol, palmeiras e asfalto)
	var cols := PackedColorArray()
	var sky_top := Color(0.24, 0.16, 0.36)
	var sky_low := Color(1.0, 0.58, 0.28)
	for q in pts:
		var v := clampf((q.y - (cen.y - ry)) / (2.0 * ry), 0.0, 1.0)
		cols.append(sky_top.lerp(sky_low, GMath.smooth(0.0, 0.62, v)) if v < 0.66 else Color(0.16, 0.14, 0.15))
	c.draw_polygon(pts, cols)
	if k > 0.5:
		var sun := cen + Vector2(18.0, 6.0) * k
		c.draw_circle(sun, 30.0 * k, Color(1.0, 0.82, 0.45, 0.95))
		c.draw_rect(Rect2(cen.x - rx * 0.86, cen.y + ry * 0.3, rx * 1.72, ry * 0.12), Color(0.1, 0.08, 0.1))
		var dash := cen.x - rx * 0.7
		while dash < cen.x + rx * 0.7:
			c.draw_rect(Rect2(dash, cen.y + ry * 0.48, 22.0 * k, 4.0), Color(0.95, 0.8, 0.3, 0.9))
			dash += 46.0 * k
		for side in [-1.0, 1.0]:
			var base := cen + Vector2(side * rx * 0.55, ry * 0.32)
			var tip := base + Vector2(side * -10.0, -ry * 0.95)
			c.draw_line(base, tip, Color(0.08, 0.05, 0.1), 5.0 * k)
			for f in 6:
				var ang := -PI * 0.5 + (float(f) - 2.5) * 0.55
				c.draw_line(tip, tip + Vector2(cos(ang), sin(ang) + 0.6) * 34.0 * k, Color(0.08, 0.05, 0.1), 4.0 * k)
	var edge := pts.duplicate()
	edge.append(pts[0])
	c.draw_polyline(edge, Color(1.0, 0.6, 0.25, 0.95), 4.0)
	c.draw_polyline(edge, Color(1.0, 0.9, 0.7, 0.8), 1.5)


func _draw_farois(c: CanvasItem, halo: Texture2D) -> void:
	var t := float(_car.t)
	var head := float(_car.head)
	var on := GMath.smooth(0.15, 0.5, t)
	var facing_cam := cos(deg_to_rad(head + 90.0))  # 1 = de frente para a câmera
	for side in [-1.0, 1.0]:
		var p := _car_point(Vector2(2.6, side * 0.72)) + Vector2(0.0, -34.0 * float(_car.s))
		var sz := (40.0 + 70.0 * maxf(0.0, facing_cam)) * float(_car.s)
		c.draw_texture_rect(halo, Rect2(p - Vector2(sz, sz), Vector2(sz, sz) * 2.0), false, Color(1.0, 0.93, 0.75, 0.55 * on))
	# o facho no chão para onde o carro aponta
	var front := _car_point(Vector2(2.8, 0.0))
	var dirv := Vector2(cos(deg_to_rad(head)), 0.0)
	if absf(dirv.x) > 0.2:
		var tip := front + dirv * 420.0
		c.draw_polygon(PackedVector2Array([front + Vector2(0, -30), front + Vector2(0, 4), Vector2(tip.x, _gy() + 8.0), Vector2(tip.x, _gy() - 90.0)]),
			PackedColorArray([Color(1, 0.93, 0.75, 0.18 * on), Color(1, 0.93, 0.75, 0.18 * on), Color(1, 0.93, 0.75, 0.0), Color(1, 0.93, 0.75, 0.0)]))


func _draw_carro_sombra() -> void:
	if _car.is_empty() or float(_car.t) < 0.55:
		return
	var c: CanvasItem = _layers.carro
	var s := float(_car.s)
	var h := deg_to_rad(float(_car.head))
	var w := (200.0 + 40.0 * absf(cos(h))) * s
	c.draw_set_transform(Vector2(float(_car.x), _gy() + float(_car.y) + 2.0), 0.0, Vector2(1.0, 0.16))
	c.draw_circle(Vector2.ZERO, w, Color(0, 0, 0, 0.42 * GMath.smooth(0.55, 0.9, float(_car.t))))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


# ------------------------------------------------------------------ smash: a luta e o screen KO

func _start_smash() -> void:
	var c: Dictionary = cfg.smash
	var palco: Array = c.palco
	var xr: Array = c.palco_x
	_sm = {"t": 0.0, "x": clampf(_px() + float(c.adiante), float(xr[0]), float(xr[1])), "y": _gy() + float(palco[1]), "pb": 0.0, "pk": 0.0, "kx": float(c.kiko_x), "bx": float(c.bolido_x),
		"b_pose": 0, "k_pose": 0, "fx": [], "events": {}, "kiko": true, "fim": false}
	active["smash"] = true
	# o Caos (A4) conta daqui: a hora em que a luta realmente começa, não a do evento adiado
	if manager.director != null and manager.director.has_method("marca"):
		manager.director.marca("f_smash_ini")
	_snd("carrega", -8.0, 0.0, 0.7)
	var sx := float(_sm.x)
	ambiente.zona("plateia", sx - 300.0, sx + 300.0, true)
	# o segundo chão de blocos, sob a plataforma (a trinca vem no golpe do smash)
	if _mc_break < 0.0:
		var meia := float(c.get("chao_meia_largura", 200.0))
		if _mc_t < 0.0:
			_mc_t = 0.0
		_cria_chao(sx - meia, sx + meia, sx, 1)
		active["minecraft"] = true
		_mc_dirty = true


## O golpe do smash chega ao chão: as colunas mais perto racham e duas ou três estouram.
func _trinca_smash() -> void:
	var sx := float(_sm.x)
	var alvo: Array = _cols.filter(func(c): return int(c.grupo) == 1 and not c.gone and c.landed)
	alvo.sort_custom(func(a, b): return absf(float(a.x) - sx) < absf(float(b.x) - sx))
	alvo = alvo.slice(0, 8)
	var estoura := 2 + _rng.randi() % 2
	for i in alvo.size():
		var col: Dictionary = alvo[i]
		col.trinca = 5 + _rng.randi() % 5
		if i % 3 == 1 and estoura > 0:
			estoura -= 1
			col.gone = true
			_snd("bloco_quebra_%d" % (_rng.randi() % 3), -9.0, 0.06, _rng.randf_range(0.9, 1.12))
			_shatter_col(col)
	manager.cam.add_trauma(0.12)
	_mc_dirty = true


func _sm_once(key: String) -> bool:
	if (_sm.events as Dictionary).has(key):
		return false
	_sm.events[key] = true
	return true


func _hit_fx(name: String, at: Vector2, s: float) -> void:
	var cat := _json(CATALOGO)
	var e: Dictionary = cat.get("efeitos", {}).get(name, {})
	if not e.is_empty():
		(_sm.fx as Array).append({"e": e, "p": at, "t": 0.0, "s": s})


func _tick_smash(gdt: float) -> void:
	_sm.t = float(_sm.t) + gdt
	var t := float(_sm.t)
	var kiko_pos := Vector2(float(_sm.x) + float(_sm.kx), float(_sm.y))
	if t > 0.3 and _sm_once("ready"):
		_snd("narrator_ready", -6.0)
	if t > 1.15 and _sm_once("go"):
		_snd("narrator_go", -5.0)
	_sm.b_pose = int(t * 3.0) % 2
	_sm.k_pose = int(t * 3.0 + 1.0) % 2
	# três trocas rápidas e o smash carregado
	for hit in [[1.4, 14.0, "effect_hit1", "ssb_hit1"], [1.85, 31.0, "effect_hit2", "ssb_hit2"], [2.3, 58.0, "effect_hit3", "ssb_hit1"]]:
		var ht := float(hit[0])
		if t > ht - 0.14 and t < ht:
			_sm.b_pose = 2
		elif t >= ht and t < ht + 0.16:
			_sm.b_pose = 3
			_sm.k_pose = 2
			if _sm_once("h%.2f" % ht):
				_sm.pk = float(hit[1])
				_sm.kx = float(_sm.kx) + 10.0
				_hit_fx(String(hit[2]), kiko_pos + Vector2(-14.0, -86.0), 1.6)
				_snd("brawl_punch_m", -7.0, 0.0)
				_snd(String(hit[3]), -6.0, 0.0)
		elif t >= ht + 0.16 and t < ht + 0.34:
			_sm.k_pose = 2
	if t >= 2.6 and t < 3.15:
		_sm.b_pose = 2
		if _sm_once("carga"):
			_snd("brawl_swing_m", -6.0, 0.0, 0.8)
	if t >= 3.15 and _sm_once("smash"):
		_sm.b_pose = 3
		_sm.pk = 142.0
		_sm.kiko = false
		_hit_fx("effect_heavyHit", kiko_pos + Vector2(-10.0, -90.0), 1.5)
		_snd("sw_brawl_hit_H", -3.0, 0.0)
		manager.cam.hitstop(110.0)
		manager.cam.add_trauma(0.3)
		manager.cam.zoom_punch(0.06, 7.0, 16.0)
		_sm.onda = t
		var sp: Vector2 = get_viewport().get_canvas_transform() * (kiko_pos + Vector2(0.0, -80.0))
		_ko = {"t": 0.0, "from": sp, "estado": "voa", "y": 0.0, "v": 0.0, "slip": 0.0, "cracks": []}
	if _sm.has("onda"):
		if t < float(_sm.onda) + 0.3:  # só enquanto a onda desce (0,27 s); a trinca marca de novo
			_mc_dirty = true
		if t >= float(_sm.onda) + 0.15 and _sm_once("trinca"):
			_trinca_smash()
	if t >= 3.4 and t < 6.0:
		_sm.b_pose = 3 if t < 3.6 else int(t * 4.0) % 2
	if t > 6.6:
		_sm.fim = true
	if t > 7.2:
		_sm = {}
		active.erase("smash")
		ambiente.zona("plateia", 0.0, 0.0, false)
		return
	for f in _sm.fx:
		f.t = float(f.t) + gdt
	_sm.fx = (_sm.fx as Array).filter(func(f): return float(f.t) < float(f.e.frames) / float(f.e.fps))


func _draw_gente() -> void:
	if _sm.is_empty():
		return
	var c: CanvasItem = _layers.gente
	var t := float(_sm.t)
	var cx := float(_sm.x)
	var py := float(_sm.y)
	# a plataforma surge de cima para baixo (e some do mesmo jeito no fim)
	var plat := _t(String(orig.get("plataforma", {}).get("png", "")))
	var wipe := GMath.smooth(0.0, 0.45, t) * (1.0 - GMath.smooth(6.6, 7.1, t))
	if plat != null and wipe > 0.0:
		var sz := Vector2(plat.get_width(), plat.get_height()) * 3.0
		var vis := sz.y * wipe
		c.draw_texture_rect_region(plat, Rect2(Vector2(cx - sz.x * 0.5, py), Vector2(sz.x, vis)), Rect2(0, 0, plat.get_width(), plat.get_height() * wipe), Color(0.9, 0.88, 0.92))
		if wipe < 1.0:
			c.draw_rect(Rect2(cx - sz.x * 0.5, py + vis - 2.0, sz.x, 3.0), Color(0.6, 0.9, 1.0, 0.9))
	var fade := GMath.smooth(0.6, 0.9, t) * (1.0 - GMath.smooth(6.4, 6.8, t))
	if fade <= 0.0:
		return
	var surface := py + 3.0
	var bo := _t(String(orig.get("bolido", {}).get("png", "")))
	var ki := _t(String(orig.get("kiko", {}).get("png", "")))
	if bo != null:
		_draw_fighter(c, bo, orig.bolido, int(_sm.b_pose), Vector2(cx + float(_sm.bx), surface), false, fade, t)
	if ki != null and bool(_sm.kiko):
		_draw_fighter(c, ki, orig.kiko, int(_sm.k_pose), Vector2(cx + float(_sm.kx), surface), false, fade, t)
	for f in _sm.fx:
		var e: Dictionary = f.e
		var strip := _t(String(e.strip))
		if strip == null:
			continue
		var fi := mini(int(float(f.t) * float(e.fps)), int(e.frames) - 1)
		var w := float(e.w)
		var h := float(e.h)
		var s := float(f.s)
		c.draw_texture_rect_region(strip, Rect2((f.p as Vector2) - Vector2(w, h) * s * 0.5, Vector2(w, h) * s), Rect2(fi * w, 0, w, h))


func _draw_fighter(c: CanvasItem, tex: Texture2D, meta: Dictionary, pose: int, feet: Vector2, flip: bool, a: float, t: float) -> void:
	var w := float(meta.w)
	var h := float(meta.h)
	var s := 3.0
	var drop := (1.0 - GMath.ease_out_cubic(clampf((t - 0.6) / 0.3, 0.0, 1.0))) * 120.0
	var shake := Vector2(sin(t * 70.0) * 2.0, 0.0) if pose == 2 and t > 2.6 and t < 3.15 else Vector2.ZERO
	var dst := Rect2(feet + Vector2(-w * s * 0.5, -(h - 2.0) * s - drop) + shake, Vector2(w * s, h * s))
	if flip:
		dst = Rect2(dst.position + Vector2(dst.size.x, 0.0), Vector2(-dst.size.x, dst.size.y))
	c.draw_texture_rect_region(tex, dst, Rect2(pose * w, 0, w, h), Color(1, 1, 1, a))


func _pct(c: CanvasItem, at: Vector2, v: int, a: float) -> void:
	var txt := "%d%%" % v
	var size := 26
	var col := Color(1, 1, 1).lerp(Color(1.0, 0.85, 0.2), clampf(v / 60.0, 0.0, 1.0)).lerp(Color(1.0, 0.2, 0.15), clampf((v - 60.0) / 80.0, 0.0, 1.0))
	var tw := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := at - Vector2(tw * 0.5, 0.0)
	for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
		c.draw_string(_font, p + o, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, a))
	c.draw_string(_font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col, a))


func _tick_ko(dt: float) -> void:
	_ko.t = float(_ko.t) + dt
	var t := float(_ko.t)
	match String(_ko.estado):
		"voa":
			if t >= 0.42:
				_ko.estado = "vidro"
				_ko.t = 0.0
				_ko.canvas0 = get_viewport().get_canvas_transform()
				_snd("sw_brawl_hit_S", -2.0, 0.0, 0.7)
				_snd("crowd_gasp_m", -4.0, 0.0)
				manager.cam.add_trauma(0.32)
				var vp := get_viewport().get_visible_rect().size
				var tela: Array = cfg.smash.tela
				var cr := RandomNumberGenerator.new()
				cr.seed = manager.seed_value + 77
				_ko.cracks = Punch.make_cracks(Vector2(vp.x * float(tela[0]), vp.y * float(tela[1]) - 40.0), 150.0, cr)
		"vidro":
			if t >= 0.6:
				_ko.estado = "escorrega"
				_ko.t = 0.0
				_snd("rangido", -8.0, 0.0)
		"escorrega":
			# gruda e solta (stick-slip), cada vez mais rápido
			var slip := fmod(t, 0.2) > 0.12
			if slip:
				_ko.v = float(_ko.v) + dt * 260.0
			else:
				_ko.v = float(_ko.v) * 0.6
			_ko.y = float(_ko.y) + float(_ko.v) * dt + (dt * 20.0 if slip else 0.0)
			if t >= 1.35:
				_ko.estado = "cai"
				_ko.t = 0.0
		"cai":
			_ko.v = float(_ko.v) + dt * 2600.0
			_ko.y = float(_ko.y) + float(_ko.v) * dt
			if t > 0.6:
				_ko.estado = "fim"
				_ko.t = 0.0
		"fim":
			if t > 1.2:
				_ko = {}


## As rachaduras do vidro ficam onde nasceram: a camada da tela acompanha o cenário (câmera,
## tremor, zoom) enquanto o Kiko gruda, escorrega e cai. No voo e depois do fim, identidade.
func _ancora_tela() -> void:
	if _tela_layer == null:
		return
	if _ko.is_empty() or not _ko.has("canvas0"):
		_tela_layer.transform = Transform2D.IDENTITY
	else:
		_tela_layer.transform = Regras.ancora(_ko.canvas0, get_viewport().get_canvas_transform())


func _draw_tela() -> void:
	if _ko.is_empty():
		return
	var c := _tela
	var vp := get_viewport().get_visible_rect().size
	var tela: Array = cfg.smash.tela
	var target := Vector2(vp.x * float(tela[0]), vp.y * float(tela[1]))
	var esc := float(cfg.smash.tela_escala)
	var t := float(_ko.t)
	var estado := String(_ko.estado)
	# rachaduras do vidro (somem no fim)
	var crack_a := 0.0
	if estado in ["vidro", "escorrega", "cai"]:
		crack_a = 0.8
	elif estado == "fim":
		crack_a = 0.8 * (1.0 - clampf(t / 1.2, 0.0, 1.0))
	for ln in _ko.cracks:
		var w := float(ln.w) * 0.45
		c.draw_line(ln.a, ln.b, Color(1, 1, 1, crack_a * 0.7), w)
		c.draw_line((ln.a as Vector2) + Vector2(1, 1), (ln.b as Vector2) + Vector2(1, 1), Color(0, 0, 0, crack_a * 0.35), maxf(1.0, w * 0.6))
	if estado == "voa":
		var k := clampf(t / 0.42, 0.0, 1.0)
		var e := GMath.ease_in_expo(k) * 0.65 + k * 0.35
		var pos: Vector2 = (_ko.from as Vector2).lerp(target, e)
		var s := lerpf(3.0, esc * 0.95, e)
		var ki := _t(String(orig.get("kiko", {}).get("png", "")))
		if ki != null:
			var w2 := float(orig.kiko.w)
			var h2 := float(orig.kiko.h)
			c.draw_set_transform(pos, t * TAU * 2.2, Vector2(s, s))
			c.draw_texture_rect_region(ki, Rect2(-w2 * 0.5, -h2 * 0.5, w2, h2), Rect2(3.0 * w2, 0, w2, h2))
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	if estado == "fim":
		return
	var splat := _t(String(orig.get("kiko_tela", {}).get("png", "")))
	if splat == null:
		return
	var sq := 1.0
	if estado == "vidro":
		sq = 1.0 + 0.07 * exp(-t * 9.0) * cos(t * 40.0)
	var size := Vector2(64.0, 64.0) * esc * Vector2(sq, 2.0 - sq)
	var top := target - size * 0.5 + Vector2(0.0, float(_ko.y))
	# o rastro no vidro: a marca de onde ele foi escorregando
	if float(_ko.y) > 1.0:
		c.draw_rect(Rect2(target.x - size.x * 0.22, target.y - size.y * 0.35, size.x * 0.44, float(_ko.y)), Color(1, 1, 1, 0.08))
		for hx in [-0.42, 0.42]:
			c.draw_line(Vector2(target.x + size.x * hx, target.y - size.y * 0.4), Vector2(target.x + size.x * hx, top.y + size.y * 0.1), Color(1, 1, 1, 0.16), 6.0)
	c.draw_texture_rect(splat, Rect2(top, size), false)


func _draw_poeira() -> void:
	var c: CanvasItem = _layers.poeira
	var smoke_tex: Texture2D = DcAssetsRef.tex("fx", "glow_white")
	for p in _parts:
		var k := float(p.age) / float(p.life)
		var a := 1.0 - k
		match String(p.kind):
			"q":
				var s := float(p.s)
				c.draw_rect(Rect2((p.p as Vector2) - Vector2(s, s) * 0.5, Vector2(s, s)), Color(p.c, a))
			"frag":
				var s2 := float(p.s)
				var tex: Texture2D = p.tex
				if tex != null:
					c.draw_texture_rect_region(tex, Rect2((p.p as Vector2) - Vector2(s2, s2) * 0.5, Vector2(s2, s2)), p.reg, Color(p.get("tint", Color(0.85, 0.85, 0.85)), minf(1.0, a * 2.0)))
			"fumaca":
				var s3 := float(p.s) * (1.0 + k * 1.6)
				if smoke_tex != null:
					c.draw_texture_rect(smoke_tex, Rect2((p.p as Vector2) - Vector2(s3, s3), Vector2(s3, s3) * 2.0), false, Color(0.72, 0.72, 0.74, 0.32 * a))
			"poof":
				# a fumacinha do jogo de blocos: os 8 quadros, do maior para o menor
				var fr := clampi(7 - int(k * 8.0), 0, 7)
				var pt := _t(MC + "particle/generic_%d.png" % fr)
				var s4 := float(p.s)
				if pt != null:
					c.draw_texture_rect(pt, Rect2((p.p as Vector2) - Vector2(s4, s4) * 0.5, Vector2(s4, s4)), false, Color(0.85, 0.85, 0.85, 0.9))


# ------------------------------------------------------------------ forja

## O Mestre Forja reclama do carro assim que o Greenwood some; espera a fala atual acabar.
func _tick_forja(dt: float) -> void:
	_forja_pendente -= dt
	var sc = manager.scene
	if sc == null or not is_instance_valid(sc) or not sc.has_method("_say"):
		_forja_pendente = 0.0
		return
	if String(sc.line) != "":
		return
	sc._say("Mestre Forja", "Quem estacionou isso no meu Data Center?!", 2.6)
	_forja_pendente = 0.0


# ------------------------------------------------------------------ estagiário carregando

func _zona_som(nome: String, x0: float, x1: float) -> void:
	if ambiente != null:
		ambiente.zona(nome, x0, x1, true)


func _sprite_estagiario() -> Sprite2D:
	var pl = manager.game.player if manager != null and manager.game != null and "player" in manager.game else null
	if pl == null or not is_instance_valid(pl) or not ("sprite_node" in pl):
		return null
	var sp = pl.sprite_node
	return sp if sp is Sprite2D and is_instance_valid(sp) else null


## O estagiário aparece em baixa resolução e vai ficando nítido (bloco 4, 2, 1 em 0,8 s).
func carregando_estagiario() -> void:
	var sp := _sprite_estagiario()
	if sp == null:
		return
	if not _carga.is_empty() and _carga.sp == sp:
		_carga.t = 0.0
		return
	_carga_fim()
	var mat := ShaderMaterial.new()
	mat.shader = LOWRES_SHADER
	mat.set_shader_parameter("bloco", 4.0)
	_carga = {"sp": sp, "orig": sp.material, "mat": mat, "t": 0.0}
	sp.material = mat


## Devolve o material de antes (o mesmo objeto, inclusive null).
func _carga_fim() -> void:
	if _carga.is_empty():
		return
	var sp = _carga.sp
	if is_instance_valid(sp) and sp.material == _carga.mat:
		sp.material = _carga.orig
	_carga = {}


func _tick_carga(dt: float) -> void:
	if _carga.is_empty():
		# primeira vez que o estagiário entra na zona do GTA com a rua ativa
		if active.has("gta") and not _carga_zona:
			var zg: Array = (cfg.get("zonas", {}) as Dictionary).get("gta", [920, 1450])
			var x := _px()
			if x >= float(zg[0]) and x <= float(zg[1]):
				_carga_zona = true
				carregando_estagiario()
		return
	_carga.t = float(_carga.t) + dt
	var t := float(_carga.t)
	if t >= 0.8 or not is_instance_valid(_carga.sp):
		_carga_fim()
		return
	(_carga.mat as ShaderMaterial).set_shader_parameter("bloco", 4.0 if t < 0.27 else (2.0 if t < 0.53 else 1.0))


func _tick_ambiente(dt: float) -> void:
	var sc = manager.scene
	var fala: bool = sc != null and is_instance_valid(sc) and "line" in sc and String(sc.line) != ""
	ambiente.reduzido = bool(manager.reduced)
	ambiente.tick(dt, _px(), fala)


# ------------------------------------------------------------------ estabiliza

func _estabiliza() -> void:
	var px := _px()
	if not _cols.is_empty() and _mc_break < 0.0:
		_mc_break = 0.0
		for col in _cols:
			col.brk = absf(float(col.x) - px) / float(cfg.minecraft.quebra_px_s) + _rng.randf() * 0.12
	if not _mi.is_empty():
		_next_mode("some")
	var i := 0
	# as peças do GTA somem uma depois da outra (o "despawn" do jogo, ao contrário do carregar)
	for it in _props:
		if not bool(it.get("sai", false)):
			it.sai = true
			it.out = -0.12 * i
			i += 1
	for p in _peds:
		if not bool(p.get("sai", false)):
			p.sai = true
			p.out = -0.1 * i
			i += 1
	_vg = {}
	_forja_pendente = 0.0
	_sm_pendente = false
	_carga_fim()
	ambiente.estabiliza()
	transito.estabiliza()
	hud.apaga_estrelas()
	active.erase("vigia")
