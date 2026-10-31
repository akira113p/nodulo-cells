extends Node2D
## Faixa de pedestre, semáforo e o táxi que atropela o estagiário com as regras do Smash
## (porcentagem, lançamento em arco, câmera lenta) e a tela "DEMITIDO". Filho da fusão: os
## sprites vivem nas camadas dela; aqui só a máquina de estados, o desenho do chão e os brilhos.
##
## estado: "" (nada) · "espera" (armado, esperando o estagiário na faixa) · "faixa" (parado, vermelho) ·
## "amarelo" · "verde" (táxi acelera) · "batida" · "voo" · "chao" · "demitido" · "fim"
## O estagiário nunca fica preso: cada estado tem prazo e `estabiliza()`/`reset()` soltam tudo.

const GMath := preload("res://scripts/glitch/glitch_math.gd")
const Regras := preload("res://scripts/glitch/fusao_regras.gd")

const FRENTE_TAXI := 167.0  # meia-extensão do táxi em px (4,4 m a 38 px/m na escala do jogo)
var _taxi_alvo := -INF  # x para onde o táxi dá ré se o estagiário parou na frente dele
const PCT_S := 0.3
const CINZA_SOBE_S := 0.25
const CINZA_DESCE_S := 0.3
const PRAZO_VERDE_S := 4.0

var fusao: Node2D
var estado := ""
var luz := "vermelho"
var porcentagem := 0

var _t := 0.0
var _sem: Dictionary = {}
var _taxi: Dictionary = {}
var _faixa: Node2D
var _faixa_out := -1.0
var _impacto := Vector2.ZERO
var _cinza := 0.0
var _dt_dem := 0.0
var _fumaca := 0.0
var _travou := false  # o trânsito já prendeu/moveu o estagiário (reset só solta se sim)


func _cfg() -> Dictionary:
	return fusao.cfg.get("transito", {})


func _player() -> Node2D:
	return fusao.manager.game.player


func ativo() -> bool:
	return estado != "" and estado != "fim"


## Armado ou em andamento: a luta do Smash espera o trânsito acabar.
func bloqueia_smash() -> bool:
	return ativo()


func carrega() -> void:
	if not _sem.is_empty() or _cfg().is_empty():
		return
	var c := _cfg()
	var gy := float(fusao._gy())
	var meta: Dictionary = fusao.gta_meta.get("props", {}).get("semaforo", {})
	if not meta.is_empty():
		var n: Sprite2D = fusao._sprite(meta, fusao._layers.rua)
		n.position = Vector2(float(c.semaforo_x), gy)
		n.visible = false
		_sem = {"node": n, "t": -0.35, "out": -1.0}
	var tmeta: Dictionary = fusao.gta_meta.get("taxi", {})
	if not tmeta.is_empty():
		var tn: Sprite2D = fusao._sprite(tmeta, fusao._layers.carro)
		tn.visible = false
		_taxi = {"node": tn, "meta": tmeta, "t": -0.6, "out": -1.0, "x": float(c.taxi_x), "v": 0.0, "wheel": 0.0, "head": -180.0}
		_taxi_pose()
	_faixa = Node2D.new()
	_faixa.name = "faixa"
	_faixa.draw.connect(_desenha_faixa.bind(_faixa))
	fusao._layers.rua.add_child(_faixa)
	_faixa_out = -1.0
	luz = "vermelho"


func arma() -> void:
	if _cfg().is_empty():
		return
	if _sem.is_empty():
		carrega()
	if estado == "":
		estado = "espera"
		_t = 0.0


func locks_player() -> bool:
	return estado in ["faixa", "amarelo", "verde", "batida", "voo", "chao", "demitido"]


func blocks_farewell() -> bool:
	return ativo()


func _no_chao(p: Node2D) -> bool:
	return bool(p.get("on_ground")) and absf(p.position.y - float(fusao._gy())) < 3.0


func _taxi_pose() -> void:
	if _taxi.is_empty():
		return
	var n: Sprite2D = _taxi.node
	var meta: Dictionary = _taxi.meta
	var hs: Array = meta.headings
	var best := 0
	var bd := INF
	for i in hs.size():
		var d := absf(wrapf(float(_taxi.head) - float(hs[i]), -180.0, 180.0))
		if d < bd:
			bd = d
			best = i
	var ph := posmod(int(_taxi.wheel), int(meta.wheel_phases))
	n.region_rect = Rect2(float(ph) * float(meta.w), float(best) * float(meta.h), float(meta.w), float(meta.h))
	n.position = Vector2(float(_taxi.x), float(fusao._gy()) - 6.0)


func tick(gdt: float, dt: float) -> void:
	if estado == "" and _sem.is_empty() and _faixa == null:
		return
	var c := _cfg()
	var p := _player()
	_t += gdt
	_tick_itens(gdt)
	match estado:
		"espera":
			var fx: Array = c.faixa
			# só trava com o estagiário em pé na faixa: no ar (pulo, rolamento, mergulho) espera pousar
			if p.position.x >= float(fx[0]) and _no_chao(p):
				_trava(p)
		"faixa":
			_para_jogador(p)
			if _t >= 0.5:
				_muda("amarelo")
				luz = "amarelo"
		"amarelo":
			_para_jogador(p)
			var re_ok := _taxi.is_empty() or float(_taxi.x) >= _taxi_alvo - 1.0
			if _t >= float(c.amarelo_s) and (re_ok or _t >= float(c.amarelo_s) + 1.5):
				_muda("verde")
				luz = "verde"
				fusao._snd("motor", -5.0, 0.0, 1.1)
				fusao._snd("pneu", -8.0, 0.0, 0.9)
		"verde":
			_para_jogador(p)
			var frente := float(_taxi.x) - FRENTE_TAXI if not _taxi.is_empty() else -INF
			if frente <= p.position.x or _t > PRAZO_VERDE_S or _taxi.is_empty():
				_batida(p)
		"batida":
			if _t >= 0.08:
				_muda("voo")
		"voo":
			_tick_voo(p, gdt)
		"chao":
			if _t >= 0.15:
				_muda("demitido")
				_demitido()
		"demitido":
			_tick_demitido(p, dt)
	_tick_taxi(gdt)
	if estado == "fim":
		# o cinza volta em 0,3 s
		if _cinza > 0.0:
			_cinza = maxf(0.0, _cinza - dt / CINZA_DESCE_S)
			_pino_cinza(_cinza)
		if _sem.is_empty() and _taxi.is_empty() and _cinza <= 0.0:
			estado = ""


func _trava(p: Node2D) -> void:
	_muda("faixa")
	_travou = true
	p.velocity = Vector2.ZERO
	# estagiário já passou da frente do táxi: o táxi dá ré até ter onde acelerar
	if not _taxi.is_empty():
		_taxi_alvo = maxf(float(_taxi.x), p.position.x + FRENTE_TAXI + 160.0)


## Prazo da luta do Smash: começa a sequência onde o estagiário está (só no chão); o táxi vai até ele.
func forca_faixa() -> void:
	var p := _player()
	if estado == "espera" and p != null and _no_chao(p):
		_trava(p)


func _muda(novo: String) -> void:
	estado = novo
	_t = 0.0


func _para_jogador(p: Node2D) -> void:
	# parado na faixa: o jogo já trava a entrada; aqui só tira a inércia
	p.velocity = Vector2(0.0, p.velocity.y)


func _batida(p: Node2D) -> void:
	_impacto = p.position
	_muda("batida")
	porcentagem = 0
	fusao.manager.cam.hitstop(120.0)
	fusao.manager.cam.add_trauma(0.35)
	fusao._snd("sw_brawl_hit_H", -3.0, 0.0)
	fusao._snd("brawl_punch_m", -5.0, 0.0)
	# faísca do golpe forte do Smash
	var cat: Dictionary = fusao._json(fusao.CATALOGO)
	var e: Dictionary = cat.get("efeitos", {}).get("effect_heavyHit", {})
	if not e.is_empty() and fusao._sm.has("fx"):
		(fusao._sm.fx as Array).append({"e": e, "p": _impacto + Vector2(0.0, -70.0), "t": 0.0, "s": 1.5})
	for i in 8:
		fusao._spawn({"p": _impacto + Vector2(0.0, -50.0), "v": Vector2(fusao._rng.randf_range(-160, 160), fusao._rng.randf_range(-220, -60)),
			"life": fusao._rng.randf_range(0.3, 0.6), "g": 400.0, "s": fusao._rng.randf_range(6.0, 12.0), "kind": "fumaca", "drag": 0.96})


func _tick_voo(p: Node2D, gdt: float) -> void:
	var c := _cfg()
	var k := clampf(_t / float(c.voo_s), 0.0, 1.0)
	porcentagem = int(round(float(c.porcentagem) * clampf(_t / PCT_S, 0.0, 1.0)))
	var gy := float(fusao._gy())
	p.position = Regras.lancamento(k, _impacto, Vector2(float(c.pouso_x), gy), float(c.voo_altura))
	p.velocity = Vector2.ZERO
	p.rotation = k * TAU * 2.0 * (-1.0)
	if k >= 1.0:
		porcentagem = int(c.porcentagem)
		p.position = Vector2(float(c.pouso_x), gy)
		p.rotation = 0.0
		p.velocity = Vector2.ZERO
		p.set("on_ground", true)
		if fusao.blocos_em(float(c.pouso_x)):
			fusao._pq_poeira(float(c.pouso_x))
		else:
			for i in 6:
				fusao._spawn({"p": Vector2(float(c.pouso_x), gy - 4.0), "v": Vector2(fusao._rng.randf_range(-120, 120), fusao._rng.randf_range(-90, -30)),
					"life": fusao._rng.randf_range(0.4, 0.8), "g": 0.0, "s": fusao._rng.randf_range(14.0, 26.0), "kind": "fumaca", "drag": 0.94})
		fusao._snd("poof", -6.0, 0.0, 0.8)
		fusao.manager.cam.add_trauma(0.2)
		_muda("chao")


func _demitido() -> void:
	_dt_dem = 0.0
	if not fusao.manager.reduced:
		fusao.manager.cam.slowmo(400.0, 400.0)
	fusao.hud.demitido(float(_cfg().demitido_s))


func _tick_demitido(p: Node2D, dt: float) -> void:
	# o tempo do "DEMITIDO" é de relógio (a câmera lenta não estica o castigo)
	_cinza = minf(1.0, _cinza + dt / CINZA_SOBE_S)
	_pino_cinza(_cinza)
	_para_jogador(p)
	_dt_dem += dt
	if _dt_dem >= float(_cfg().demitido_s):
		_acaba()


func _acaba() -> void:
	fusao.hud.demitido_cancela()
	fusao.manager._on_action({"do": "gag", "text": "F-rh-1", "kind": "toast", "dur": 2.4})
	fusao.hud.acende_estrela()
	if fusao.has_method("carregando_estagiario"):
		fusao.carregando_estagiario()
	_muda("fim")
	_fade_fim()
	_dt_dem = 0.0
	luz = "vermelho"
	_taxi_some()


## Semáforo, brilho e listras somem em ~0,4 s: o palco do Smash começa em x 1380.
func _fade_fim() -> void:
	if not _sem.is_empty() and float(_sem.out) < 0.0:
		_sem.out = 0.0
	if _faixa != null and _faixa_out < 0.0:
		_faixa_out = 0.0


func _pino_cinza(v: float) -> void:
	var post = fusao.manager.post
	if post != null:
		post.cinza = v


func _tick_itens(gdt: float) -> void:
	if not _sem.is_empty():
		_sem.t = float(_sem.t) + gdt
		if float(_sem.out) >= 0.0:
			_sem.out = float(_sem.out) + gdt
		fusao._stream(_sem, float(_sem.t), fusao._tint())
		if float(_sem.out) > 0.5:
			(_sem.node as Node).queue_free()
			_sem = {}
	if _faixa != null:
		if _faixa_out >= 0.0:
			_faixa_out += gdt
			if _faixa_out > 0.5:
				_faixa.queue_free()
				_faixa = null
		if _faixa != null:
			_faixa.queue_redraw()


func _tick_taxi(gdt: float) -> void:
	if _taxi.is_empty():
		return
	var c := _cfg()
	_taxi.t = float(_taxi.t) + gdt
	if float(_taxi.out) >= 0.0:
		_taxi.out = float(_taxi.out) + gdt
	var n: Sprite2D = _taxi.node
	if estado in ["faixa", "amarelo"] and float(_taxi.x) < _taxi_alvo:
		_taxi.x = move_toward(float(_taxi.x), _taxi_alvo, 420.0 * gdt)
	if estado in ["verde", "batida", "voo", "chao", "demitido", "fim"]:
		_taxi.v = minf(float(c.fuga_vel), float(_taxi.v) + gdt * 900.0)
		_taxi.x = float(_taxi.x) - float(_taxi.v) * gdt
		_taxi.wheel = float(_taxi.wheel) + gdt * float(_taxi.v) / 30.0
		if fusao._rng.randf() < 0.5:
			_fumaca_taxi()
		if float(_taxi.x) < -400.0 or float(_taxi.x) < fusao._view_rect().position.x - 300.0:
			_taxi_some()
			return
	else:
		# ronca parado no vermelho
		_fumaca -= gdt
		if _fumaca <= 0.0 and n.visible:
			_fumaca = 0.35
			_fumaca_taxi()
	_taxi_pose()
	fusao._stream(_taxi, float(_taxi.t), fusao._tint())


func _fumaca_taxi() -> void:
	var rear := Vector2(float(_taxi.x) + 1.7 * 76.0, float(fusao._gy()) - 10.0)
	fusao._spawn({"p": rear, "v": Vector2(fusao._rng.randf_range(10, 60), fusao._rng.randf_range(-70, -25)), "life": fusao._rng.randf_range(0.7, 1.2),
		"g": -30.0, "s": fusao._rng.randf_range(14.0, 24.0), "kind": "fumaca", "drag": 0.96})


func _taxi_some() -> void:
	if not _taxi.is_empty():
		(_taxi.node as Node).queue_free()
		_taxi = {}


## O estagiário solto na hora, o cinza e a rotação limpos; os sprites somem como os do GTA.
func estabiliza() -> void:
	_solta()
	if not _sem.is_empty() and float(_sem.out) < 0.0:
		_sem.out = 0.0
	if not _taxi.is_empty():
		_taxi_some()
	if _faixa != null and _faixa_out < 0.0:
		_faixa_out = 0.0
	if estado != "":
		estado = "fim"
	if _sem.is_empty() and _faixa == null:
		estado = ""


func _solta() -> void:
	_cinza = 0.0
	_dt_dem = 0.0
	porcentagem = 0
	_pino_cinza(0.0)
	if fusao.hud != null:
		fusao.hud.demitido_cancela()
	var mg = fusao.manager.game
	if mg != null and mg.player != null:
		(mg.player as Node2D).rotation = 0.0
		mg.player.velocity = Vector2.ZERO
		if mg.player.position.y > float(fusao._gy()):
			mg.player.position.y = float(fusao._gy())
	luz = "vermelho"


func reset() -> void:
	if _travou:
		_solta()
	_travou = false
	_taxi_alvo = -INF
	if not _sem.is_empty():
		(_sem.node as Node).queue_free()
	_sem = {}
	_taxi_some()
	if _faixa != null:
		_faixa.queue_free()
		_faixa = null
	estado = ""
	_t = 0.0


# ------------------------------------------------------------------ desenho

func _desenha_faixa(n: Node2D) -> void:
	var c := _cfg()
	var fx: Array = c.faixa
	var gy := float(fusao._gy())
	var a := 0.78 * GMath.smooth(0.0, 0.5, float(_sem.get("t", 1.0))) if not _sem.is_empty() else 0.78
	if _faixa_out >= 0.0:
		a *= 1.0 - clampf(_faixa_out / 0.5, 0.0, 1.0)
	var x := float(fx[0])
	var branco := Color(0.92, 0.92, 0.88, a)
	while x < float(fx[1]):
		# listras de 10 px com vão de 10 px, deitadas no chão (perspectiva achatada)
		n.draw_colored_polygon(PackedVector2Array([Vector2(x, gy - 2.0), Vector2(x + 10.0, gy - 2.0), Vector2(x + 14.0, gy + 12.0), Vector2(x + 4.0, gy + 12.0)]), branco)
		x += 20.0


## Brilhos das lentes do semáforo na camada aditiva `luz` da fusão.
func desenha_luz(c: CanvasItem, halo: Texture2D) -> void:
	if _sem.is_empty() or halo == null or not (_sem.node as Sprite2D).visible:
		return
	var a := GMath.smooth(0.55, 0.8, float(_sem.t))
	if float(_sem.out) >= 0.0:
		a *= 1.0 - clampf(float(_sem.out) / 0.2, 0.0, 1.0)
	var cores := {"vermelho": Color(1.0, 0.12, 0.1), "amarelo": Color(1.0, 0.8, 0.12), "verde": Color(0.15, 1.0, 0.35)}
	var lz: Array = _cfg().luzes[luz]
	var n: Sprite2D = _sem.node
	var off := Vector2(float(lz[0]) * (-1.0 if n.flip_h else 1.0), float(lz[1]))
	var p := n.position + off
	var col: Color = cores[luz]
	c.draw_texture_rect(halo, Rect2(p - Vector2(46, 46), Vector2(92, 92)), false, Color(col, 0.7 * a))
	c.draw_texture_rect(halo, Rect2(p - Vector2(16, 16), Vector2(32, 32)), false, Color(1, 1, 1, 0.5 * a))
	if estado in ["faixa", "amarelo", "verde"]:
		# poça de luz no asfalto
		c.draw_set_transform(Vector2(p.x, float(fusao._gy()) + 4.0), 0.0, Vector2(1.0, 0.14))
		c.draw_texture_rect(halo, Rect2(Vector2(-90, -90), Vector2(180, 180)), false, Color(col, 0.2 * a))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)


## "87%" sobre o estagiário durante o voo (a mesma fonte e cores do Smash).
func desenha_rotulo(c: CanvasItem) -> void:
	if porcentagem <= 0 or estado not in ["voo", "chao", "demitido"]:
		return
	var p := _player()
	fusao._pct(c, p.position + Vector2(0.0, -150.0), porcentagem, 1.0)
