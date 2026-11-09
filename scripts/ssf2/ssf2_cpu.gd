extends RefCounted
## Computador das lutas do SSF2: aproxima, golpeia no alcance real de cada golpe (a união das caixas "atk" dos
## quadros do golpe, nos dados extraídos do jogo), defende com escudo e esquivas, levanta, sai da borda e volta
## ao palco com os pulos e o especial de recuperação. O nível (1–9) muda o atraso de reação, a frequência de
## golpes, a chance de escudo/esquiva e a vontade de usar smashes e especiais. Determinístico pela semente.
## A IA do próprio SSF2 (classe AI do data/run) não foi portada: o comportamento fino é deste arquivo.

const SSF2Dados := preload("res://scripts/ssf2/ssf2_dados.gd")
const SSF2Lutador := preload("res://scripts/ssf2/ssf2_lutador.gd")

const NO_CHAO := ["a", "a_forward_tilt", "a_up_tilt", "crouch_attack", "a_forwardsmash", "a_up", "a_down"]
const NO_AR := ["a_air", "a_air_forward", "a_air_backward", "a_air_up", "a_air_down"]
const ESPECIAIS := ["b", "b_forward", "b_down"]
const MARGEM_PALCO := 6.0  # a borda esquerda do Desk; à direita o tampo passa do limite de KO (Task 2)
const DIREITA_SEGURA := 1180.0

static var _alcances := {}

var nivel := 5
var _rng := RandomNumberGenerator.new()
var _fila: Array = []  # entradas planejadas, uma por passo
var _espera := 0
var _segurar := {}  # direção mantida entre decisões
var _ultimo_x := 0.0
var _parado := 0  # decisões seguidas sem sair do lugar segurando uma direção


func _init(n: int, semente: int) -> void:
	nivel = clampi(n, 1, 9)
	_rng.seed = semente


## A entrada de um passo para o lutador `eu`.
func decidir(partida: RefCounted, eu: int) -> Dictionary:
	var vazia: Dictionary = SSF2Dados.entrada_vazia()
	if partida.fase != "luta" and partida.fase != "vai":
		_fila.clear()
		return vazia
	var me = partida.lutadores[eu]
	var alvo = null
	for l in partida.lutadores:
		if l != me and l.vidas > 0:
			alvo = l
	if alvo == null or me.cs == SSF2Lutador.DEAD:
		return vazia
	if not _fila.is_empty():
		return _fila.pop_front()
	var palco = partida.palco
	if me.cs == SSF2Lutador.REVIVAL:
		return _e({"x": _para(me.pos.x, _centro(palco, me.pos.x))}) if _rng.randf() < 0.06 else vazia
	if _fora_do_palco(me, palco):
		return _recuperar(me, palco)
	if me.estado == "pendurado":
		return _na_borda(me)
	if me.estado == "no_chao":
		return _levantar(me, alvo)
	if me.estado in ["voando", "caindo", "atingido"]:
		var e := _e({"x": _para(me.pos.x, _centro(palco, me.pos.x))})
		if not me.no_chao and me.pos.y > alvo.pos.y - 200.0 and _rng.randf() < 0.04 * nivel:
			e["escudo"] = true
			e["escudo_p"] = true  # tech no chão
		return e
	if me.estado in ["golpe", "agarrando", "arremessando", "escudo", "rolando", "esquiva", "esquiva_ar", "subindo",
			"rolando_borda", "ataque_borda", "pulo_prep", "pousando", "atordoado", "agarrado"]:
		return _segue_no_estado(me, alvo)
	_espera -= 1
	if _espera > 0:
		return _e(_segurar)
	_espera = maxi(1, 11 - nivel) + _rng.randi_range(0, 3)
	return _lutar(me, alvo, palco)


func _e(campos: Dictionary) -> Dictionary:
	var e: Dictionary = SSF2Dados.entrada_vazia()
	for k in campos:
		e[k] = campos[k]
	return e


static func _para(de: float, para: float) -> int:
	return 1 if para > de else -1


func _centro(palco, x: float) -> float:
	return palco.centro_seguro(x)


func _fora_do_palco(me, palco) -> bool:
	var b: Vector2 = palco.ancora()
	if me.pos.x < b.x - MARGEM_PALCO:
		return true
	if me.pos.x > palco.direita_segura(DIREITA_SEGURA) + 60.0:
		return true
	return not me.no_chao and me.pos.y > b.y + 8.0


# volta ao palco: segura para dentro, pula no ar e, sem pulos, usa o especial para cima
func _recuperar(me, palco) -> Dictionary:
	var b: Vector2 = palco.ancora()
	var dentro := _para(me.pos.x, _centro(palco, me.pos.x))
	var e := _e({"x": dentro})
	if me.no_chao:
		return e
	if me.estado in ["indefeso", "golpe"]:
		return e
	if me.vel.y > 1.0 and me.pulos_ar > 0 and (me.pos.y > b.y - 30.0 or _rng.randf() < 0.3):
		e["pulo"] = true
		e["pulo_p"] = true
		_fila.append(_e({"x": dentro}))
		_fila.append(_e({"x": dentro}))
		return e
	if me.pulos_ar == 0 and me.vel.y > 0.0 and me.pos.y > b.y - 60.0:
		e["y"] = -1
		e["y_toque"] = true
		e["especial_p"] = true
		e["especial"] = true
		for i in 6:
			_fila.append(_e({"x": dentro, "y": -1}))
	return e


func _na_borda(me) -> Dictionary:
	if _rng.randf() > 0.15:
		return SSF2Dados.entrada_vazia()
	var r := _rng.randf()
	if r < 0.45:
		return _e({"x": me.face, "x_toque": true})
	if r < 0.7:
		return _e({"pulo": true, "pulo_p": true})
	if r < 0.85:
		return _e({"ataque_p": true})
	return _e({"escudo": true, "escudo_p": true})


func _levantar(me, alvo) -> Dictionary:
	if _rng.randf() > 0.12:
		return SSF2Dados.entrada_vazia()
	var r := _rng.randf()
	if r < 0.4:
		return _e({"y": -1, "y_toque": true})
	if r < 0.7:
		var x := _para(alvo.pos.x, me.pos.x)
		return _e({"x": x, "x_toque": true})
	return _e({"ataque_p": true})


func _segue_no_estado(me, alvo) -> Dictionary:
	if me.estado == "agarrando":
		# arremessa para a frente (ou para trás de costas para a borda)
		if _rng.randf() < 0.2:
			return _e({"x": me.face if _rng.randf() < 0.7 else -me.face, "x_toque": true})
		return SSF2Dados.entrada_vazia()
	if me.estado == "agarrado" or me.estado == "atordoado":
		# se debate: aperta direções e botões
		return _e({"x": 1 if _rng.randf() < 0.5 else -1, "x_toque": true, "ataque_p": _rng.randf() < 0.3})
	if me.estado == "golpe" and me.golpe_atual in ["b", "b_air"] and me.id == "meta_knight":
		# Mach Tornado: toques no especial para subir (NeutralSpecial_82.tornadoCheck)
		var toque: bool = _rng.randf() < 0.5
		return _e({"especial": toque, "especial_p": toque, "x": _para(me.pos.x, alvo.pos.x)})
	if me.estado == "escudo":
		return _e({"escudo": true})
	return SSF2Dados.entrada_vazia()


static func alcances(dados: Dictionary) -> Dictionary:
	var id := String(dados.get("id", ""))
	if _alcances.has(id):
		return _alcances[id]
	var out := {}
	var anims: Dictionary = dados.get("animacoes", {})
	for rotulo in NO_CHAO + NO_AR + ESPECIAIS + ["b_up"]:
		var a: Dictionary = anims.get(rotulo, {})
		var uniao := Rect2()
		var tem := false
		for c in a.get("caixas", []):
			for nome in (c.get("atk", {}) as Dictionary):
				var r: Array = c["atk"][nome]
				var rr := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
				uniao = rr if not tem else uniao.merge(rr)
				tem = true
		if tem:
			out[rotulo] = uniao
	_alcances[id] = out
	return out


# golpes cuja área (de frente para o alvo) cobre o alvo agora
func _golpes_que_alcancam(me, alvo, lista: Array) -> Array:
	var al: Dictionary = alcances(me.dados)
	var dx: float = (alvo.pos.x - me.pos.x) * (1.0 if alvo.pos.x >= me.pos.x else -1.0)
	var dy: float = alvo.pos.y - me.pos.y
	var out := []
	for rotulo in lista:
		if not al.has(rotulo):
			continue
		var r: Rect2 = al[rotulo]
		var folga := 6.0
		var alcance_x := r.position.x - folga <= dx and dx <= r.end.x + folga
		var alcance_y := r.position.y - 30.0 <= dy - 20.0 and dy - 40.0 <= r.end.y + 10.0
		if alcance_x and alcance_y:
			out.append(rotulo)
	return out


func _lutar(me, alvo, palco) -> Dictionary:
	var dx: float = alvo.pos.x - me.pos.x
	var dist := absf(dx)
	var rumo := 1 if dx > 0.0 else -1
	_segurar = {}
	# defesa: escudo ou esquiva contra golpe de perto
	if me.no_chao and alvo.estado == "golpe" and dist < 90.0 and _rng.randf() < 0.05 * nivel:
		var r := _rng.randf()
		if r < 0.6:
			var e := _e({"escudo": true, "escudo_p": true})
			for i in _rng.randi_range(6, 14):
				_fila.append(_e({"escudo": true}))
			return e
		if r < 0.85:
			_fila.append(_e({"escudo": true, "x": -rumo, "x_toque": true}))
			return _e({"escudo": true, "escudo_p": true})
		_fila.append(_e({"escudo": true, "y": 1, "y_toque": true}))
		return _e({"escudo": true, "escudo_p": true})
	# golpe no alcance
	var quer_golpear := _rng.randf() < 0.25 + 0.075 * nivel
	if quer_golpear:
		var lista := NO_CHAO.duplicate() if me.no_chao else NO_AR.duplicate()
		var possiveis := _golpes_que_alcancam(me, alvo, lista)
		var especiais := _golpes_que_alcancam(me, alvo, ESPECIAIS)
		if not especiais.is_empty() and _rng.randf() < 0.04 * nivel:
			return _apertar(me, String(especiais[_rng.randi_range(0, especiais.size() - 1)]), rumo)
		if me.id == "ganondorf" and me.no_chao and (alvo.estado == "atordoado" or (dist > 160.0 and _rng.randf() < 0.02 * nivel)):
			return _apertar(me, "b", rumo)  # Warlock Punch no atordoado ou de longe
		if me.id == "meta_knight" and dist > 120.0 and dist < 260.0 and _rng.randf() < 0.03 * nivel:
			return _apertar(me, "b_forward", rumo)  # Drill Rush
		if not possiveis.is_empty():
			var fortes := possiveis.filter(func(r): return r in ["a_forwardsmash", "a_up", "a_down"])
			var escolha: String
			if not fortes.is_empty() and _rng.randf() < 0.06 * nivel:
				escolha = String(fortes[_rng.randi_range(0, fortes.size() - 1)])
			else:
				escolha = String(possiveis[_rng.randi_range(0, possiveis.size() - 1)])
			return _apertar(me, escolha, rumo)
	# aproximar (sem passar da borda segura) e pular atrás de quem está em cima
	var e := _e({})
	var para_x: float = alvo.pos.x
	var b: Vector2 = palco.ancora()
	var x_segura := clampf(para_x, b.x + 25.0, palco.direita_segura(DIREITA_SEGURA))
	if absf(x_segura - me.pos.x) > 18.0:
		e["x"] = _para(me.pos.x, x_segura)
		_segurar = {"x": e["x"]}
		if me.no_chao and dist > 150.0 and nivel >= 4 and me.estado != "correndo" and _rng.randf() < 0.5:
			# arrancada: toque duplo
			_fila.append(_e({}))
			_fila.append(_e({"x": e["x"], "x_toque": true}))
	# preso numa parede (a base do grampeador, o degrau da gaveta): pula
	if e.has("x") and absf(me.pos.x - _ultimo_x) < 1.0:
		_parado += 1
	else:
		_parado = 0
	_ultimo_x = me.pos.x
	if me.no_chao and _parado >= 2:
		_parado = 0
		e["pulo"] = true
		e["pulo_p"] = true
		for i in 8:
			_fila.append(_e({"x": e.get("x", 0), "pulo": true}))
	elif me.no_chao and alvo.pos.y < me.pos.y - 60.0 and dist < 160.0 and _rng.randf() < 0.3:
		e["pulo"] = true
		e["pulo_p"] = true
	elif not me.no_chao and alvo.pos.y < me.pos.y - 40.0 and me.pulos_ar > 0 and me.vel.y > 0.0 and _rng.randf() < 0.2:
		e["pulo"] = true
		e["pulo_p"] = true
	return e


# as teclas de cada golpe (BUTTON2 normal, BUTTON1 especial; smash = direção e golpe juntos)
func _apertar(me, rotulo: String, rumo: int) -> Dictionary:
	match rotulo:
		"a", "a_air":
			return _e({"ataque_p": true})
		"a_forward_tilt":
			for i in 5:
				_fila.append(_e({"x": rumo}))
			_fila.append(_e({"x": rumo, "ataque_p": true}))
			return _e({"x": rumo})
		"a_up_tilt":
			for i in 5:
				_fila.append(_e({"y": -1}))
			_fila.append(_e({"y": -1, "ataque_p": true}))
			return _e({"y": -1})
		"crouch_attack":
			for i in 4:
				_fila.append(_e({"y": 1}))
			_fila.append(_e({"y": 1, "ataque_p": true}))
			return _e({"y": 1, "y_toque": true})
		"a_forwardsmash":
			var carga := _rng.randi_range(0, 4 * nivel)
			for i in carga:
				_fila.append(_e({"ataque": true}))
			return _e({"x": rumo, "x_toque": true, "smash": true, "ataque_p": true, "ataque": true})
		"a_up":
			return _e({"y": -1, "y_toque": true, "smash": true, "ataque_p": true, "ataque": true})
		"a_down":
			return _e({"y": 1, "y_toque": true, "smash": true, "ataque_p": true, "ataque": true})
		"a_air_forward":
			return _e({"x": me.face, "ataque_p": true})
		"a_air_backward":
			return _e({"x": -me.face, "ataque_p": true})
		"a_air_up":
			return _e({"y": -1, "ataque_p": true})
		"a_air_down":
			return _e({"y": 1, "ataque_p": true})
		"b":
			return _e({"especial_p": true, "especial": true})
		"b_forward":
			return _e({"x": rumo, "x_toque": true, "especial_p": true, "especial": true})
		"b_down":
			return _e({"y": 1, "y_toque": true, "especial_p": true, "especial": true})
		"b_up":
			return _e({"y": -1, "y_toque": true, "especial_p": true, "especial": true})
	return SSF2Dados.entrada_vazia()
