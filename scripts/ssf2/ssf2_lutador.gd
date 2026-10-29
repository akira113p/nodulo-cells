extends RefCounted
## Lutador do SSF2: porte do Character do motor (data/run, desmontado por tools/ssf2/avm2.py) — estados
## (CState), a linha do tempo de cada animação (sub-rótulos e scripts de quadro da stance, gravados por
## tools/ssf2/luta_scripts.py), corrida, pulos, queda, plataformas atravessáveis e borda, na mesma ordem
## do Character.PERFORMALL. Unidades do SSF2: px por passo, y para baixo, 30 passos por segundo.
## Constantes: stats do lutador (getOwnStats), padrões do CharacterData e timers/literais do Character
## (motor.json "personagem"). Cada função portada cita Classe.metodo.

const SSF2Motor := preload("res://scripts/ssf2/ssf2_motor.gd")
const SSF2Palco := preload("res://scripts/ssf2/ssf2_palco.gd")

# CState.<cinit>
const IDLE := 0
const ENTRANCE := 1
const REVIVAL := 2
const WALK := 3
const RUN := 4
const JUMP_CHAMBER := 5
const JUMP_RISING := 6
const JUMP_FALLING := 7
const LAND := 8
const ATTACKING := 9
const LEDGE_ROLL := 10
const ITEM_TOSS := 11
const CROUCH := 12
const GRABBING := 13
const INJURED := 14
const FLYING := 15
const DODGE_ROLL := 16
const AIR_DODGE := 17
const SIDESTEP_DODGE := 18
const LEDGE_HANG := 19
const LEDGE_CLIMB := 20
const ROLL := 21
const SHIELDING := 22
const STUNNED := 23
const DIZZY := 24
const TUMBLE_FALL := 25
const CRASH_LAND := 26
const CRASH_GETUP := 27
const FROZEN := 33
const TAUNT := 34
const CAUGHT := 36
const STAR_KO := 37
const SCREEN_KO := 38
const DEAD := 42
const SKID := 44
const HOVER := 45
const JUMP_MIDAIR_RISING := 46
const DISABLED := 47
const DASH := 48
const TURN := 49
const TECH_GROUND := 50
const TECH_ROLL := 51
const SHIELD_DROP := 52
const DASH_INIT := 54
const HEAVY_LAND := 55

const NOMES := {IDLE: "parado", WALK: "andando", RUN: "correndo", DASH: "correndo", DASH_INIT: "correndo",
	TURN: "correndo", SKID: "freando", CROUCH: "agachado", JUMP_CHAMBER: "pulo_prep", JUMP_RISING: "ar",
	JUMP_MIDAIR_RISING: "ar", JUMP_FALLING: "ar", LAND: "pousando", HEAVY_LAND: "pousando", LEDGE_HANG: "pendurado",
	LEDGE_CLIMB: "subindo", LEDGE_ROLL: "subindo", DISABLED: "indefeso", ATTACKING: "golpe", SHIELDING: "escudo",
	INJURED: "atingido", FLYING: "voando", TUMBLE_FALL: "caindo", CRASH_LAND: "no_chao", CRASH_GETUP: "levantando",
	DEAD: "morto", REVIVAL: "renascendo", ENTRANCE: "entrada"}

# os estados ocupados de Character.inFreeState e o CFreeState que libera cada um
const OCUPADOS := [DEAD, INJURED, FLYING, DISABLED, ATTACKING, SHIELDING, DODGE_ROLL, SIDESTEP_DODGE, AIR_DODGE,
	LEDGE_HANG, LEDGE_ROLL, LEDGE_CLIMB, STUNNED, DIZZY, TAUNT, FROZEN, CAUGHT, LAND, HEAVY_LAND, JUMP_CHAMBER, ROLL,
	GRABBING, REVIVAL, ITEM_TOSS, CRASH_LAND, CRASH_GETUP, STAR_KO, SCREEN_KO, TURN, TECH_GROUND, TECH_ROLL, SKID,
	SHIELD_DROP]

# Character.endAttack: rótulo → estado
const ESTADO_DO_ROTULO := {"stand": IDLE, "walk": WALK, "run": RUN, "jump": JUMP_RISING,
	"jump_midair": JUMP_MIDAIR_RISING, "fall": JUMP_FALLING, "land": LAND, "crouch": CROUCH, "falling": TUMBLE_FALL}

# rótulos que no estagiário são golpes (quadros dele a 30 por segundo, sem a linha do tempo do Mario)
const ROTULOS_DE_GOLPE := ["b", "b_air", "grab", "grab_hold", "pummel", "throw_forward", "throw_back", "throw_up",
	"throw_down", "getup_attack", "ledge_attack", "crouch_attack"]

var dados: Dictionary
var palco: RefCounted
var indice := 0
var stats := {}
var lit := {}

var id := ""
var pos := Vector2.ZERO
var pos_antes := Vector2.ZERO
var vel := Vector2.ZERO  # m_xSpeed, m_ySpeed
var vel_kb := Vector2.ZERO  # m_xKnockback, m_yKnockback
var kb_decaimento := Vector2.ZERO  # m_xKnockbackDecay, m_yKnockbackDecay
var face := 1  # 1 = olhando para a direita (m_facingForward)
var dano := 0.0
var vidas := 2
var estado := "parado"
var anim := ""
var quadro := 0
var pulos_ar := 0  # pulos no ar que ainda restam (MaxJump − m_jumpCount)
var hitlag := 0  # m_hitLag: depois do congelamento, quadros atordoado (INJURED/FLYING) sem agir
var hitstun := 0  # m_actionTimer do actionShot: quadros congelado no impacto (HitStun no SSF2)
var intangivel := 0
var invencivel := 0
var no_chao := false
var fila_stale: Array = []
var eventos: Array = []

var cs := IDLE  # m_state
var _frames_no_estado := 0  # m_framesSinceLastState
var _jump_count := 0
var _jump_speed_list: Array = []
var _held := {}
var _pressed := {}
var _held_antes := {}
var _timers := {}  # FrameTimer: nome → [atual, máximo]
var _plataforma: Dictionary = {}  # m_currentPlatform
var _atravessada := -1  # m_fallthroughPlatform (instância da peça)
var _acabou_de_atravessar := false  # m_justFellThroughPlatform
var _short_hop := false
var _jump_just_chambered := false
var _jump_just_let_go := false
var _jump_timer := 0
var _jump_speed_buffer := 0.0
var _pre_jump_state := IDLE
var _crouch_frame := -1
var _crouch_length := 0
var _last_crouch_timer := 0
var _walk_timer := 0
var _speed_timer := 0
var _speed_let_go := false
var _dash_ready := true
var _running_speed_level := false
var _skid_timer := 0
var _ledge: Dictionary = {}
var _last_ledge: Dictionary = {}
var _globais := {}  # setGlobalVariable dos scripts
var _vars_clipe := {}  # variáveis que o script grava no clipe (getStanceVar)
var _linha: Dictionary = {}  # linha do tempo do rótulo atual: quadros, rotulos, scripts
var _passos_no_rotulo := 0


func _init(d: Dictionary, p: RefCounted, i: int, f: int) -> void:
	dados = d
	palco = p
	indice = i
	face = 1 if f >= 0 else -1
	id = String(d.get("id", ""))
	var per: Dictionary = SSF2Motor.dados().get("personagem", {})
	stats = (per.get("estatisticas_padrao", {}) as Dictionary).duplicate()
	var proprios: Dictionary = d.get("stats", {})
	for k in proprios:
		if proprios[k] != null:
			stats[k] = proprios[k]
	var literais: Dictionary = per.get("literais", {})
	for k in literais:
		lit[k] = literais[k]["valor"]
	var timers: Dictionary = per.get("timers", {})
	for k in timers:
		_timers[k] = [0, int(timers[k])]
	# Character.setStats: o agachamento do pulo dura JumpStartup
	_timers["m_jumpStartup"] = [0, int(stats.get("jumpStartup", 0))]
	# Character.<init>: começam prontos
	_finish("m_starKOTimer")
	_finish("m_fallthroughTimer")
	_jump_count = int(stats.get("max_jump", 1))
	var lista = stats.get("jumpSpeedList")
	if lista is String and String(lista) != "":
		for v in String(lista).split(","):
			_jump_speed_list.append(float(v))
	elif lista is Array:
		_jump_speed_list = (lista as Array).duplicate()
	fila_stale = SSF2Motor.fila_nova()
	for k in ["LEFT", "RIGHT", "UP", "DOWN", "JUMP", "BUTTON1", "BUTTON2", "SHIELD", "GRAB"]:
		_held[k] = false
		_pressed[k] = false
		_held_antes[k] = false
	_tocar("stand")
	_atualizar_publicos()


func _st(chave: String, padrao: float = 0.0) -> float:
	var v = stats.get(chave, padrao)
	return float(v) if v != null else padrao


# --- FrameTimer --------------------------------------------------------------------------------

func _timer(n: String) -> Array:
	if not _timers.has(n):
		_timers[n] = [0, 0]
	return _timers[n]


func _tick(n: String) -> void:
	_timer(n)[0] += 1


func _completo(n: String) -> bool:
	var t := _timer(n)
	return t[0] >= t[1]


func _reset(n: String) -> void:
	_timer(n)[0] = 0


func _finish(n: String) -> void:
	var t := _timer(n)
	t[0] = t[1]


func _tempo(n: String) -> int:
	return _timer(n)[0]


# --- posição ------------------------------------------------------------------------------------

## Põe o lutador num ponto (entrada, renascer, testes): grudado no chão se houver chão logo abaixo.
func posicionar(p: Vector2) -> void:
	pos = p
	pos_antes = p
	vel = Vector2.ZERO
	vel_kb = Vector2.ZERO
	_ledge = {}
	var c := _chao_em(pos.x, pos.y + 1.0)
	if c.is_empty():
		c = _chao_perto(pos.x, pos.y)
	if not c.is_empty():
		_plataforma = c
		_attach_to_ground()
		no_chao = true
		_test_jump_count()
		_set_state(IDLE)
	else:
		_plataforma = {}
		no_chao = false
		_set_state(JUMP_FALLING)
	_atualizar_publicos()


func _chao_perto(x: float, y: float) -> Dictionary:
	for d in [0.5, 1.0, 1.5, 2.0]:
		var c := _chao_em(x, y + d)
		if not c.is_empty():
			return c
	return {}


# --- passo (Character.PERFORMALL) -------------------------------------------------------------

func passo(entrada: Dictionary) -> void:
	eventos.clear()
	pos_antes = pos
	_preperform()
	_ler_controles(entrada)
	_check_frame_control()
	_check_timers()
	_m_forces()
	_m_ground_collision_test()
	_m_char_jump()
	_m_char_hang()
	_m_char_crouch()
	_m_char_run()
	_m_char_fall()
	_m_flip_direction()
	_check_frame_control()
	_frames_no_estado += 1
	_atualizar_publicos()


func _atualizar_publicos() -> void:
	estado = String(NOMES.get(cs, "estado_%d" % cs))
	pulos_ar = maxi(0, int(stats.get("max_jump", 1)) - _jump_count)


# Character.m_getKey: teclas seguradas e apertadas neste passo
func _ler_controles(e: Dictionary) -> void:
	var x := int(e.get("x", 0))
	var y := int(e.get("y", 0))
	_held_antes = _held.duplicate()
	_held = {"LEFT": x < 0, "RIGHT": x > 0, "UP": y < 0, "DOWN": y > 0, "JUMP": bool(e.get("pulo", false)),
		"BUTTON1": bool(e.get("ataque_p", false)), "BUTTON2": bool(e.get("especial_p", false)),
		"SHIELD": bool(e.get("escudo", false)), "GRAB": bool(e.get("agarrar_p", false))}
	for k in _held:
		_pressed[k] = bool(_held[k]) and not bool(_held_antes.get(k, false))
	_pressed["LEFT"] = _pressed["LEFT"] or (x < 0 and bool(e.get("x_toque", false)))
	_pressed["RIGHT"] = _pressed["RIGHT"] or (x > 0 and bool(e.get("x_toque", false)))
	_pressed["UP"] = _pressed["UP"] or (y < 0 and bool(e.get("y_toque", false)))
	_pressed["DOWN"] = _pressed["DOWN"] or (y > 0 and bool(e.get("y_toque", false)))
	_pressed["JUMP"] = _pressed["JUMP"] or bool(e.get("pulo_p", false))
	_pressed["SHIELD"] = _pressed["SHIELD"] or bool(e.get("escudo_p", false))


func _pulo_apertado() -> bool:  # Character.jumpIsPressed
	return bool(_pressed["JUMP"])


func _pulo_segurado() -> bool:  # Character.jumpIsHeld
	return bool(_held["JUMP"])


# --- estados ------------------------------------------------------------------------------------

func _hitstun_ou_paralisia() -> bool:  # InteractiveSprite.isHitStunOrParalysis: congelado no impacto
	return hitstun > 0


func _livre(permite: Array = []) -> bool:  # Character.inFreeState
	return not (cs in OCUPADOS) or cs in permite


func _is_landing() -> bool:  # Character.isLanding
	return cs == LAND or cs == HEAVY_LAND


func _landing_skidding_chambering() -> bool:  # Character.isLandingOrSkiddingOrChambering
	return _is_landing() or cs == SKID or cs == JUMP_CHAMBER


func _in_knockback() -> bool:  # InteractiveSprite.inKnockback
	return vel_kb.x != 0.0 or vel_kb.y != 0.0


func _prevent_fall_off_state() -> bool:  # Character.inPreventFallOffState
	return cs in [GRABBING, SHIELDING, SHIELD_DROP, TECH_ROLL, DODGE_ROLL, CRASH_GETUP, ROLL, SIDESTEP_DODGE, LEDGE_ROLL]


# Character.setState
func _set_state(pedido: int) -> void:
	var antes := cs
	var mudou := pedido != antes
	var novo := pedido
	var para_idle := false
	if pedido == IDLE and antes != IDLE:
		para_idle = true
		if not no_chao:
			novo = JUMP_FALLING
		invencivel = 0
		_dash_ready = true
	elif pedido == LAND:
		invencivel = 0
	cs = novo
	if mudou:
		_frames_no_estado = 0
		if intangivel != 0 and not (cs in [CRASH_GETUP, TECH_ROLL, TECH_GROUND, AIR_DODGE, LEDGE_HANG]):
			intangivel = 0
		_m_control_frames()
	if para_idle:
		pass  # Character.checkEdgeLean: Task 8


# Character.m_controlFrames: a animação de cada estado
func _m_control_frames() -> void:
	match cs:
		DISABLED:
			_tocar("helpless" if _tem_rotulo("helpless") else "fall")
		IDLE, DASH_INIT:
			_tocar("stand")
		RUN, DASH, TURN:
			var ja_corria := anim == "run"
			_tocar("run")
			if cs == RUN and not ja_corria and (_linha.get("rotulos", {}) as Dictionary).has("run"):
				_ir_para("run", 0)
		WALK:
			_tocar("walk")
		SKID:
			_tocar("skid")
		LAND, HEAVY_LAND:
			if anim != "land" and anim != "heavyland":
				_tocar("heavyland" if cs == HEAVY_LAND else "land")
		JUMP_RISING, JUMP_CHAMBER:
			_tocar("jump")
		JUMP_MIDAIR_RISING:
			_tocar("jump_midair")
		JUMP_FALLING:
			_tocar("fall")
		LEDGE_HANG:
			_tocar("hang")
		LEDGE_CLIMB:
			_tocar("climbup")
		LEDGE_ROLL:
			_tocar("rollup")
		CROUCH:
			_tocar("crouch")
		TUMBLE_FALL:
			_tocar("falling")
		_:
			pass


# Character.forceEndAttack (sem golpe: só volta ao estado livre)
func _force_end_attack() -> void:
	var antes := cs
	var alvo := IDLE
	if cs == ATTACKING and not no_chao:
		alvo = JUMP_FALLING
	_ledge = {}
	_last_ledge = {}
	if cs == antes and not (cs in [DISABLED, DIZZY, FROZEN, STUNNED]):
		_set_state(alvo)


# Character.endAttack
func _end_attack(rotulo = null, stance = null) -> void:
	var alvo := IDLE
	if rotulo is String and ESTADO_DO_ROTULO.has(rotulo):
		alvo = int(ESTADO_DO_ROTULO[rotulo])
	_force_end_attack()
	if no_chao and rotulo != null:
		_set_state(alvo)
	if stance != null:
		_ir_para(stance, 0)


# --- linha do tempo da animação -------------------------------------------------------------------

func _tem_rotulo(r: String) -> bool:
	return (dados.get("animacoes", {}) as Dictionary).has(r)


func _linha_de(rotulo: String) -> Dictionary:
	var a: Dictionary = (dados.get("animacoes", {}) as Dictionary).get(rotulo, {})
	if a.has("linha_mario") and not (rotulo in ROTULOS_DE_GOLPE) and not (dados.get("golpes", {}) as Dictionary).has(rotulo):
		return a["linha_mario"]
	return {"quadros": int(a.get("quadros", 1)), "rotulos": a.get("rotulos", {}), "scripts": a.get("scripts", {})}


# Character.playFrame: troca de rótulo (a stance nova começa no primeiro quadro)
func _tocar(rotulo: String) -> void:
	if anim == rotulo:
		return
	anim = rotulo
	_linha = _linha_de(rotulo)
	quadro = 0
	_passos_no_rotulo = 0
	_vars_clipe.clear()
	_rodar_script(0, 0)


# Character.PREPERFORM → Utils.advanceFrame: um quadro por passo; no último volta ao primeiro; parada no
# hitlag/hitstun
func _preperform() -> void:
	if _hitstun_ou_paralisia():
		return
	var n := int(_linha.get("quadros", 1))
	quadro = 0 if quadro >= n - 1 else quadro + 1
	_passos_no_rotulo += 1
	_rodar_script(quadro, 0)


# stancePlayFrame / gotoAndStop: rótulo ou número do quadro (1 = o primeiro, como no Flash)
func _ir_para(alvo, prof: int) -> void:
	var q := -1
	if alvo is String:
		var rot: Dictionary = _linha.get("rotulos", {})
		if rot.has(alvo):
			q = int(rot[alvo])
	elif alvo is float or alvo is int:
		q = int(alvo) - 1
	if q < 0 or q >= int(_linha.get("quadros", 1)):
		return
	quadro = q
	_rodar_script(q, prof + 1)


## stance.currentLabel: o rótulo mais recente até o quadro atual
func rotulo_atual() -> String:
	var melhor := ""
	var mq := -1
	var rot: Dictionary = _linha.get("rotulos", {})
	for r in rot:
		var q := int(rot[r])
		if q <= quadro and q > mq:
			melhor = String(r)
			mq = q
	return melhor


func _var_clipe(nome: String, padrao):  # Character.getStanceVar
	return _vars_clipe.get(nome, padrao)


func _rodar_script(q: int, prof: int) -> void:
	if prof > 4:
		return
	var cmds = (_linha.get("scripts", {}) as Dictionary).get(str(q))
	if cmds == null:
		return
	var linha := _linha
	var rotulo := anim
	for c in cmds:
		if rotulo != anim or not is_same(linha, _linha):
			return  # o script trocou de animação: o resto era do clipe antigo
		_comando(c, prof)


func _comando(c: Array, prof: int) -> void:
	var nome := String(c[0])
	match nome:
		"stancePlayFrame", "gotoAndStop", "gotoAndPlay", "clip.gotoAndStop", "clip.gotoAndPlay":
			if c.size() > 1:
				_ir_para(c[1], prof)
		"endAttack":
			_end_attack(c[1] if c.size() > 1 else null, c[2] if c.size() > 2 else null)
		"playSound":
			if c.size() > 1 and c[1] is String:
				eventos.append({"t": "som", "id": c[1], "lutador": indice})
		"attachEffect":
			if c.size() > 1 and c[1] is String:
				_efeito_do_script(String(c[1]), c[2] if c.size() > 2 and c[2] is Dictionary else {})
		"set":
			if c.size() > 2:
				_vars_clipe[String(c[1])] = c[2]
		"setGlobalVariable":
			if c.size() > 2:
				_globais[String(c[1])] = c[2]
		"resetJumps":
			_jump_count = 0
		_:
			pass  # golpes, especiais e agarrões: Tasks 7–9


func _valor_do_script(v) -> float:
	if v is Array and (v as Array).size() >= 3 and String(v[0]) == "call" and String(v[1]) == "flipX" and v[2] != null:
		return float(v[2]) * face  # SSF2API.flipX(n)
	if v is float or v is int:
		return float(v)
	return 0.0


func _efeito_do_script(nome: String, args: Dictionary) -> void:
	var dx := _valor_do_script(args.get("x", 0))
	var dy := _valor_do_script(args.get("y", 0))
	var esc := absf(_valor_do_script(args.get("scaleX", 1.0)))
	_efeito(nome, Vector2(dx, dy), esc if esc > 0.0 else 1.0)


func _efeito(nome: String, deslocamento: Vector2 = Vector2.ZERO, escala: float = 1.0) -> void:
	eventos.append({"t": "efeito", "id": nome, "pos": pos + deslocamento, "face": face, "escala": escala,
		"lutador": indice})


func _som_do_personagem(chave: String) -> void:  # Character.playCharacterSound
	var sons = stats.get("sounds")
	if sons is Dictionary and (sons as Dictionary).get(chave) is String:
		eventos.append({"t": "som", "id": sons[chave], "lutador": indice})


## O quadro da folha do lutador a desenhar agora. Chefes: o quadro da stance. Estagiário em movimento: a
## lógica segue a linha do tempo do Mario e o desenho anda no fps da própria animação dele.
func quadro_visual() -> int:
	var a: Dictionary = (dados.get("animacoes", {}) as Dictionary).get(anim, {})
	var n := int(a.get("quadros", 1))
	if not a.has("linha_mario") or (anim in ROTULOS_DE_GOLPE) or (dados.get("golpes", {}) as Dictionary).has(anim):
		return clampi(quadro, 0, n - 1)
	var q := int(floor(_passos_no_rotulo * float(a.get("fps", 30)) / 30.0))
	if bool(a.get("laco", false)):
		return q % n
	return mini(q, n - 1)


func caixas_do_quadro() -> Dictionary:
	var a: Dictionary = (dados.get("animacoes", {}) as Dictionary).get(anim, {})
	var cx: Array = a.get("caixas", [])
	if cx.is_empty():
		return {}
	return cx[clampi(quadro_visual(), 0, cx.size() - 1)]


func _ret_no_mundo(r: Array) -> Rect2:
	var x := float(r[0])
	var w := float(r[2])
	if face < 0:
		x = -x - w
	return Rect2(pos.x + x, pos.y + float(r[1]), w, float(r[3]))


## Caixas de dano (hitBox*) do quadro atual no mundo.
func caixas_dano() -> Array:
	var out := []
	for r in caixas_do_quadro().get("hurt", []):
		out.append(_ret_no_mundo(r))
	return out


# --- palco: testes de ponto como o hitTestPoint do SSF2 -----------------------------------------------

func _net_x() -> float:  # Character.netXSpeed
	var v := vel.x + vel_kb.x
	if vel_kb.x != 0.0:
		v += vel_kb.x - kb_decaimento.x
	return v


func _net_y() -> float:  # Character.netYSpeed
	var v := vel.y + vel_kb.y
	if vel_kb.y != 0.0:
		v += vel_kb.y - kb_decaimento.y
	return v


func _terreno_em(x: float, y: float) -> bool:  # InteractiveSprite.testTerrainWithCoord
	return palco.solido_em(Vector2(x, y))


# Character.testPlatformWithCoord: plataforma só segura quem desce, não a que acabou de atravessar, nem
# quem segura baixo no ar
func _plataforma_em(x: float, y: float) -> Dictionary:
	if _net_y() < 0.0:
		return {}
	if bool(_held.get("DOWN", false)) and not no_chao and cs != ATTACKING:
		return {}
	var sups: Array = palco.superficies
	for i in sups.size():
		var s: Dictionary = sups[i]
		if String(s["tipo"]) != "plataforma":
			continue
		if int(s.get("instancia", -1)) == _atravessada and _atravessada >= 0:
			continue
		var topo := SSF2Palco.y_em(s, x)
		if is_nan(topo):
			continue
		if y >= topo and y <= topo + float(s.get("espessura", 1.0)):
			return {"tipo": "plataforma", "instancia": int(s.get("instancia", -1)), "x_influence": float(s.get("x_influence", 0.0)),
				"quique": float(s.get("quique", 0.0))}
	return {}


func _terreno_info(x: float, y: float) -> Dictionary:
	var sups: Array = palco.superficies
	for s in sups:
		if String(s["tipo"]) != "solido":
			continue
		var topo := SSF2Palco.y_em(s, x)
		if not is_nan(topo) and absf(topo - y) <= 3.0:
			return {"tipo": "solido", "instancia": int(s.get("instancia", -1)), "x_influence": float(s.get("x_influence", 0.0)),
				"quique": 0.0}
	return {"tipo": "solido", "instancia": -1, "x_influence": 0.0, "quique": 0.0}


# Character.testGroundWithCoord
func _chao_em(x: float, y: float) -> Dictionary:
	var p := _plataforma_em(x, y)
	if not p.is_empty():
		return p
	if _terreno_em(x, y):
		return _terreno_info(x, y)
	return {}


# InteractiveSprite.attachToGround: desce até 20 px procurando o chão e sobe de 0,5 em 0,5 até sair dele
func _attach_to_ground() -> bool:
	if _plataforma.is_empty():
		return false
	var resultado := true
	var y0 := pos.y
	var lim := pos.y + 20.0
	while pos.y < lim and _chao_em(pos.x, pos.y).is_empty():
		pos.y += 1.0
	if _chao_em(pos.x, pos.y).is_empty():
		pos.y = lim - 20.0
	if not _plataforma.is_empty() and _net_y() >= 0.0:
		var subiu := 0.0
		while not _chao_em(pos.x, pos.y).is_empty() and subiu < 150.0:
			pos.y -= 0.5
			subiu += 0.5
		var maximo := 40.0 if String(_plataforma.get("tipo", "")) == "solido" else 10.0
		if subiu >= maximo:
			pos.y += subiu - 0.5
			resultado = false
		if String(_plataforma.get("tipo", "")) == "plataforma" and _terreno_em(pos.x, pos.y):
			pos.y = y0
	return resultado


# InteractiveSprite.pushOutOfGround: sobe até 50 px para sair de dentro do terreno
func _push_out_of_ground() -> void:
	var n := 0
	while n < 50 and _terreno_em(pos.x, pos.y):
		pos.y -= 1.0
		n += 1
	if n >= 50:
		pos.y += n


# InteractiveSprite.unnattachFromGround
func _unattach_from_ground() -> void:
	var n := 0
	while n < 30 and not _chao_em(pos.x, pos.y + 1.0).is_empty():
		pos.y -= 1.0
		n += 1
	if n >= 30:
		pos.y += n
	no_chao = false
	_plataforma = {}


# InteractiveSprite.willFallOffRange: nenhum chão de y − alcance a y + alcance no x
func _will_fall_off(x: float, y: float, alcance: float) -> bool:
	var d := -alcance
	while d < alcance:
		if not _chao_em(x, y + d).is_empty():
			return false
		d += 1.0
	return true


# InteractiveSprite.moveSprite: anda a ponta do corpo no sentido do movimento em passos de até 1 px e para
# antes do primeiro ponto dentro do chão (a plataforma só segura quem desce)
func _move_sprite(dx: float, dy: float) -> Dictionary:
	if dx == 0.0 and dy == 0.0:
		return {}
	var meia := _st("width", 20.0) * 0.5
	var alt := _st("height", 40.0)
	var ox := 0.0
	var oy := 0.0
	var px := pos.x
	var py := pos.y
	if dx > 0.0:
		ox = -meia
		px += meia
	elif dx < 0.0:
		ox = meia
		px -= meia
	if dy == 0.0:
		oy = alt * 0.5
		py -= alt * 0.5
	elif dy < 0.0:
		oy = alt
		py -= alt
	var n := maxi(1, int(ceil(maxf(absf(dx), absf(dy)))))
	var sx := dx / n
	var sy := dy / n
	var bateu := {}
	for i in n:
		var c := _chao_em(px + sx, py + sy)
		if not c.is_empty() and not (dy <= 0.0 and String(c["tipo"]) == "plataforma"):
			bateu = c
			break
		px += sx
		py += sy
	if bateu.is_empty() and not _terreno_em(pos.x + dx, pos.y + dy):
		pos += Vector2(dx, dy)
	else:
		pos = Vector2(px + ox, py + oy)
	return bateu


# Character.m_attemptToMove
func _attempt_to_move(dx: float, dy: float) -> void:
	if cs == STAR_KO or cs == SCREEN_KO:
		return
	if dx == 0.0 and dy == 0.0:
		return
	if _hitstun_ou_paralisia():
		return
	if cs != LEDGE_ROLL and cs != LEDGE_HANG and not (no_chao and cs != FLYING and cs != INJURED):
		# no ar (ou arremessado): InteractiveSprite.moveSprite
		var bateu := _move_sprite(dx, dy)
		if not bateu.is_empty() and dy >= 0.0:
			_m_ground_collision_test()
		return
	# no chão: em sub-passos, com teste de parede no joelho
	var n := 1
	if absf(dx) >= float(lit.get("passo_grande_a_partir", 10)) or absf(dy) >= float(lit.get("passo_grande_a_partir", 10)):
		n = int(lit.get("passos_grandes", 5))
	var x_final := pos.x + dx
	var sx := dx / n
	var sy := dy / n
	var joelho_x := _st("knee_x_offset", 11.0)
	var joelho_y := _st("knee_y_offset", -25.0)
	var travou := false
	for i in n:
		var pode_parede := cs != LEDGE_HANG and no_chao and cs != FLYING and cs != INJURED
		var esq := sx < 0.0 and pode_parede and _terreno_em(pos.x + sx - joelho_x, pos.y + sy + joelho_y)
		var dir := sx > 0.0 and pode_parede and _terreno_em(pos.x + sx + joelho_x, pos.y + sy + joelho_y)
		if sy < 0.0 and not _terreno_em(pos.x, pos.y + sy):
			pos.y += sy
		if sx != 0.0 and not (_prevent_fall_off_state() and _will_fall_off(pos.x + sx, pos.y, 10.0)):
			if (dir and sx > 0.0) or (esq and sx < 0.0):
				travou = true
			else:
				pos.x += sx
		else:
			travou = true
		if sy > 0.0 and not _terreno_em(pos.x, pos.y + sy):
			pos.y += sy
		if not esq and not dir:
			_attach_to_ground()
	if not travou and dx != 0.0 and not _terreno_em(x_final, pos.y) and not _will_fall_off(x_final, pos.y, 10.0):
		pos.x = x_final
		_attach_to_ground()


# InteractiveSprite.decel
func _decel(taxa: float) -> void:
	if vel.x == 0.0:
		return
	var t := taxa
	if t >= 0.0:
		vel.x = -absf(-vel.x * t) if vel.x < 0.0 else vel.x * t
	else:
		var positivo := vel.x > 0.0
		vel.x = vel.x - absf(t) if positivo else vel.x + absf(t)
		if (positivo and vel.x < 0.0) or (not positivo and vel.x > 0.0):
			vel.x = 0.0
	if absf(vel.x) < float(lit.get("freio_minimo", 0.5)):
		vel.x = 0.0


# --- Character.checkTimers / checkFrameControl -----------------------------------------------------

func _check_timers() -> void:
	_jump_just_chambered = false
	_acabou_de_atravessar = false
	_tick("m_fallthroughTimer")
	if _completo("m_fallthroughTimer") or vel.y < 0.0:
		_finish("m_fallthroughTimer")
		_atravessada = -1
	_tick("m_turnTimer")
	if cs == LEDGE_HANG:
		_tick("m_ledgeHangTimer")
		if _tempo("m_ledgeHangTimer") >= 14:
			intangivel = 0
		if _completo("m_ledgeHangTimer"):
			vel.y = 0.0
			_unattach_from_ledge()
			_set_state(IDLE)
	if intangivel > 0 and cs != LEDGE_HANG:
		intangivel -= 1


func _check_frame_control() -> void:
	if cs == JUMP_RISING or cs == JUMP_MIDAIR_RISING:
		if vel.y >= -5.0 and bool(_var_clipe("done", true)):
			_set_state(JUMP_FALLING)


# --- Character.m_forces ---------------------------------------------------------------------------

func _m_forces() -> void:
	if cs == CAUGHT or _hitstun_ou_paralisia() or cs == DEAD:
		return
	if _in_knockback() and no_chao and vel_kb.y > 0.0:
		vel_kb.y = 0.0
	if vel_kb == Vector2.ZERO:
		return
	for vez in 2:  # a 30 quadros/s o recuo anda duas vezes (Main.FRAMERATE == 30)
		_attempt_to_move(vel_kb.x, 0.0)
		_attempt_to_move(0.0, vel_kb.y)
		_decel_knockback()


func _decel_knockback() -> void:  # Character.decel_knockback
	if vel_kb == Vector2.ZERO:
		return
	var x_pos := vel_kb.x > 0.0
	var y_neg := vel_kb.y < 0.0
	if vel_kb.x != 0.0:
		vel_kb.x += kb_decaimento.x
	if vel_kb.y != 0.0:
		vel_kb.y += kb_decaimento.y
	if (x_pos and vel_kb.x < 0.0) or (not x_pos and vel_kb.x > 0.0) or absf(vel_kb.x) < 0.0001:
		vel_kb.x = 0.0
	if (y_neg and vel_kb.y > 0.0) or (not y_neg and vel_kb.y < 0.0) or absf(vel_kb.y) < 0.0001:
		vel_kb.y = 0.0


# --- Character.m_groundCollisionTest ---------------------------------------------------------------

func _m_ground_collision_test() -> void:
	if _hitstun_ou_paralisia() or cs in [LEDGE_HANG, CAUGHT, REVIVAL, STAR_KO, SCREEN_KO]:
		return
	var estava := no_chao
	if no_chao and not (_net_y() < 0.0):
		_attach_to_ground()
	elif not no_chao:
		_push_out_of_ground()
	var chao := _chao_em(pos.x, pos.y + 1.0)
	_plataforma = chao
	var l4 := not chao.is_empty()
	if l4:
		_attach_to_ground()
	if (not no_chao and l4 and _net_y() < 0.0) or cs == LEDGE_HANG:
		_plataforma = {}
		no_chao = false
	if not no_chao and l4:
		_attach_to_ground()
		if cs != LEDGE_ROLL and cs != LEDGE_CLIMB:
			_efeito("effect_land")
		if cs != FLYING:
			vel.y = 0.0
			vel_kb.y = 0.0
	if no_chao and not l4 and cs != ATTACKING:
		var m := _st("max_jumpSpeed")
		vel.x = clampf(vel.x, -m, m)
	no_chao = l4
	if no_chao:
		_test_jump_count()
	if no_chao and _chao_em(pos.x, pos.y + 1.0).is_empty():
		_attach_to_ground()
	if no_chao and cs == DISABLED:
		_set_state(HEAVY_LAND)
	if estava and not no_chao and _is_landing():
		_set_state(JUMP_FALLING)
	if cs in [IDLE, LAND, HEAVY_LAND, WALK, JUMP_RISING, JUMP_MIDAIR_RISING, JUMP_FALLING, RUN, DASH, TURN, SKID, HOVER, CROUCH]:
		_check_ground_state_change()


# Character.checkGroundStateChange
func _check_ground_state_change() -> void:
	if not no_chao:
		if cs in [IDLE, RUN, WALK, SKID, JUMP_CHAMBER, LAND, HEAVY_LAND, CROUCH, TURN, DASH]:
			var m := _st("max_jumpSpeed")
			vel.x = clampf(vel.x, -m, m)
			if cs == TURN:
				face = -face
			_set_state(JUMP_FALLING)
	elif cs in [JUMP_RISING, JUMP_MIDAIR_RISING, JUMP_FALLING, HOVER]:
		_set_state(LAND)


# Character.testJumpCount
func _test_jump_count() -> void:
	if no_chao and cs != TUMBLE_FALL:
		_jump_count = 0
		_finish("m_midAirJumpConstantTime")
		_last_ledge = {}


# --- Character.m_charJump ---------------------------------------------------------------------------

func _m_char_jump() -> void:
	_tick("m_multiJumpDelay")
	_tick("m_jumpSpeedMidairDelay")
	if no_chao and _pulo_apertado():
		_jump_timer += 1
	else:
		var l1 := not _jump_just_let_go and _jump_timer != 0
		_jump_just_let_go = _jump_timer != 0
		if not l1:
			_jump_timer = 0
	if _pulo_apertado():
		_jump_timer = 0
	var max_jump := int(stats.get("max_jump", 1))
	var hold := bool(stats.get("holdJump", false))
	if cs == JUMP_CHAMBER:
		if not _jump_just_chambered:
			_tick("m_jumpStartup")
		if not _pulo_segurado():
			_short_hop = true
		_jump_just_let_go = not _pulo_segurado() or _completo("m_jumpStartup")
		if _completo("m_jumpStartup"):
			_init_ground_jump()
	elif _livre([TURN, SKID]) and cs != DASH_INIT and _jump_count < max_jump \
			and (_completo("m_jumpSpeedMidairDelay") or hold) and _pulo_apertado() and no_chao:
		if _timer("m_jumpStartup")[1] == 0:
			_init_ground_jump()
		else:
			_jump_chamber()
	elif _pulo_apertado() and not no_chao and _jump_count < max_jump \
			and (_completo("m_jumpSpeedMidairDelay") or (hold and _jump_count > 1 and bool(_var_clipe("done", true)))) \
			and _livre() and not _landing_skidding_chambering() and cs != HOVER \
			and not (_jump_count > 2 and not _completo("m_multiJumpDelay")):
		_init_midair_jump()
	elif cs == LEDGE_HANG and _pulo_apertado() and _tempo("m_ledgeHangTimer") > int(lit.get("borda_espera", 4)):
		_short_hop = false
		invencivel = 0
		_init_ground_jump()
	_jump_just_chambered = false


# Character.jumpChamber
func _jump_chamber() -> void:
	if cs == ATTACKING:
		_force_end_attack()
	_pre_jump_state = cs
	_crouch_frame = -1
	_reset("m_jumpStartup")
	_short_hop = false
	_jump_speed_buffer = vel.x
	if cs == TURN:
		face = -face
	_set_state(JUMP_CHAMBER)
	_jump_just_chambered = true


# Character.initGroundJump
func _init_ground_jump() -> void:
	var plat := _plataforma
	if cs == ATTACKING:
		_force_end_attack()
	if absf(_jump_speed_buffer) > absf(vel.x) and _jump_speed_buffer != 0.0:
		vel.x = _jump_speed_buffer
	_jump_speed_buffer = 0.0
	_reset("m_jumpSpeedMidairDelay")
	no_chao = false
	var k := 0
	var maximo := int(lit.get("pulo_subida_max", 40))
	while not _chao_em(pos.x, pos.y + 1.0).is_empty() and k < maximo:
		k += 1
		pos.y -= 1.0
	if k >= maximo:
		pos.y += k
	vel_kb.y = 0.0
	vel.y = -_st("shortHopSpeed") if _short_hop else -_st("jumpSpeed")
	if not plat.is_empty():
		vel.x += float(plat.get("x_influence", 0.0))
	var mx := _st("max_xSpeed")
	if absf(vel.x) > mx:
		vel.x = mx if vel.x > 0.0 else -mx
	_som_do_personagem("jump")
	_efeito("effect_jump")
	_reset("m_jumpEffectTimer")
	_reset("m_jumpStartup")
	_set_state(JUMP_RISING)
	var rot: Dictionary = _linha.get("rotulos", {})
	if rot.has("backflip") and ((face > 0 and bool(_held["LEFT"])) or (face < 0 and bool(_held["RIGHT"]))):
		_ir_para("backflip", 0)
	elif rot.has("jump"):
		_ir_para("jump", 0)
	_ledge = {}
	_last_ledge = {}
	_crouch_frame = -1
	var esq := bool(_held["LEFT"])
	var dir := bool(_held["RIGHT"])
	var acel := _st("accel_rate_air")
	var max_ar := _st("max_jumpSpeed")
	if (_pre_jump_state == DASH or _pre_jump_state == RUN or (_pre_jump_state == TURN and ((dir and face > 0) or (esq and face < 0)))) \
			and esq != dir:
		if dir and face < 0:
			vel.x = minf(acel, max_ar)
		elif esq and face > 0:
			vel.x = maxf(-acel, -max_ar)
		else:
			vel.x *= _st("groundToAirMultiplier", 1.0)
	else:
		vel.x *= _st("groundToAirMultiplier", 1.0)


# Character.initMidairJump
func _init_midair_jump() -> void:
	if cs == ATTACKING:
		_force_end_attack()
	_reset("m_jumpSpeedMidairDelay")
	var v := -_st("jumpSpeedMidair")
	if not _jump_speed_list.is_empty():
		if _jump_count < _jump_speed_list.size():
			v = -float(_jump_speed_list[_jump_count])
		else:
			v = -float(_jump_speed_list[_jump_speed_list.size() - 1])
	vel.y = v
	var esq := bool(_held["LEFT"])
	var dir := bool(_held["RIGHT"])
	var acel := _st("accel_rate_air")
	var max_ar := _st("max_jumpSpeed")
	if esq == dir:
		vel.x *= float(lit.get("pulo_ar_sem_direcao", 0.3))
	elif (dir and vel.x < 0.0) or (esq and vel.x > 0.0):
		vel.x = 0.0
		if dir:
			vel.x = minf(acel, max_ar)
		elif esq:
			vel.x = maxf(-acel, -max_ar)
	vel_kb.y = 0.0
	kb_decaimento = Vector2.ZERO
	_som_do_personagem("jump_midair")
	_reset("m_multiJumpDelay")
	_jump_count += 1
	_last_ledge = {}
	if bool(stats.get("midAirTurn", false)):
		if dir and face < 0:
			face = 1
		elif esq and face > 0:
			face = -1
	if not bool(stats.get("holdJump", false)):
		_efeito("effect_doublejump")
	_set_state(JUMP_MIDAIR_RISING)
	if anim == "jump_midair":  # Character.restartStance: o mesmo rótulo recomeça
		quadro = 0
		_passos_no_rotulo = 0
		_vars_clipe.clear()
		_rodar_script(0, 0)


# --- Character.m_charFall ------------------------------------------------------------------------------

func _m_char_fall() -> void:
	if not no_chao and not _hitstun_ou_paralisia() and not (cs in [LEDGE_HANG, CAUGHT, LEDGE_ROLL, ROLL, REVIVAL, DEAD]) \
			and _completo("m_starKOTimer"):
		var antes := vel.y
		var g := _st("gravity")
		var max_y := _st("max_ySpeed")
		if cs != FLYING and cs != INJURED:
			if vel.y < max_y and _completo("m_midAirJumpConstantTime"):
				vel.y += g
				if vel.y >= max_y:
					vel.y = max_y
		elif vel.y < max_y:
			vel.y = minf(vel.y + g, max_y)
		var rapida := _st("fastFallSpeed")
		if not _acabou_de_atravessar and bool(_pressed["DOWN"]) and vel.y < rapida and (vel.y > 0.0 or _net_y() > 0.0) \
				and cs != ATTACKING and _completo("m_midAirJumpConstantTime") \
				and not (cs in [STUNNED, FROZEN, DIZZY, FLYING, INJURED]):
			vel.y = rapida
			_efeito("effect_fastFall")
		_attempt_to_move(0.0, vel.y)
		var _a := antes
	elif not (cs in [FLYING, INJURED, ATTACKING]) and not _hitstun_ou_paralisia() and _completo("m_midAirJumpConstantTime"):
		vel.y = 0.0


# --- Character.m_charCrouch -------------------------------------------------------------------------

# Character.checkDoubleTap(1): o segundo toque para baixo (fora do agachado) em até 6 quadros
func _toque_duplo_baixo() -> bool:
	var janela := int(lit.get("toque_duplo_janela", 6))
	var l2 := false
	if _last_crouch_timer > janela and cs != CROUCH:
		_last_crouch_timer = 0
	if cs == CROUCH and _last_crouch_timer == 0:
		_last_crouch_timer = 1
	if _last_crouch_timer > 0 and cs != CROUCH and not bool(_held["DOWN"]):
		_last_crouch_timer += 1
	if _last_crouch_timer > 0 and cs != CROUCH and bool(_held["DOWN"]):
		_last_crouch_timer = 0
		l2 = true
	return l2


func _m_char_crouch() -> void:
	var l1 := _toque_duplo_baixo()
	if cs == LEDGE_HANG and bool(_pressed["DOWN"]) and _tempo("m_ledgeHangTimer") > int(lit.get("borda_espera", 4)):
		vel.y = 0.0
		_unattach_from_ledge()
		_set_state(IDLE)
		_set_state(JUMP_FALLING)
	elif bool(_held["DOWN"]) and _livre() and no_chao and not _landing_skidding_chambering() \
			and not (cs == DASH and _frames_no_estado < int(lit.get("agachar_da_arrancada_apos", 4))):
		if cs == DASH:
			vel.x = 0.0
		_set_state(CROUCH)
	elif cs != ATTACKING:
		_crouch_frame = -1
	if _livre() and no_chao and l1 and String(_plataforma.get("tipo", "")) == "plataforma" \
			and not _landing_skidding_chambering() and (_atravessada < 0 or int(_plataforma.get("instancia", -1)) != _atravessada):
		_init_fall_through()
		_crouch_frame = -1
	if cs == CROUCH:
		_crouch_length += 1
		if not bool(_held["DOWN"]):
			_set_state(IDLE)
	else:
		_crouch_length = 0


# Character.initFallThrough
func _init_fall_through() -> void:
	_acabou_de_atravessar = true
	_atravessada = int(_plataforma.get("instancia", -1))
	_unattach_from_ground()
	_reset("m_fallthroughTimer")
	_set_state(JUMP_FALLING)


# --- Character.m_charHang -----------------------------------------------------------------------------

func _m_char_hang() -> void:
	if not bool(stats.get("canGrabLedges", true)):
		return
	if not (cs in [LEDGE_HANG, LEDGE_ROLL, LEDGE_CLIMB]) and not _completo("m_ledgeDelay"):
		_tick("m_ledgeDelay")
		if _completo("m_ledgeDelay"):
			_last_ledge = {}
	if bool(_held["DOWN"]) or not _completo("m_ledgeDelay") or no_chao or not _livre([ATTACKING, DISABLED]) \
			or (cs != ATTACKING and vel.y < 0.0):
		return
	var mao = caixas_do_quadro().get("mao")
	if not (mao is Array):
		return
	var m := _ret_no_mundo(mao)
	for b in palco.bordas:
		var lado := int(b["lado"])
		var bp: Vector2 = b["pos"]
		if (lado < 0 and not (pos.x < bp.x)) or (lado > 0 and not (pos.x > bp.x)):
			continue
		var cx = b.get("caixa")
		var r := Rect2(bp - Vector2(5, 5), Vector2(10, 10))
		if cx is Array:
			r = Rect2(float(cx[0]), float(cx[1]), float(cx[2]), float(cx[3]))
		if m.intersects(r, true):
			_init_ledge_grab(b)
			_attach_to_ledge(lado < 0)
			return


# Character.initLedgeGrab
func _init_ledge_grab(b: Dictionary) -> void:
	_jump_speed_buffer = 0.0
	if cs == ATTACKING:
		_force_end_attack()
	_ledge = b
	_reset("m_ledgeDelay")
	eventos.append({"t": "som", "id": "common_cliffcatch", "lutador": indice})
	_som_do_personagem("ledge_grab")
	_jump_count = 0
	_finish("m_midAirJumpConstantTime")
	_plataforma = {}
	no_chao = false
	vel = Vector2.ZERO  # Character.resetMovement
	intangivel = 14
	_set_state(LEDGE_HANG)


# Character.attachToLedge
func _attach_to_ledge(direita: bool) -> void:
	if _ledge.is_empty():
		return
	var bp: Vector2 = _ledge["pos"]
	if bp.distance_to(pos) > float(lit.get("borda_distancia_max", 500)):
		_unattach_from_ledge()
		_set_state(IDLE)
		_ledge = {}
		_last_ledge = {}
		return
	pos = bp
	_reset("m_ledgeHangTimer")
	vel = Vector2.ZERO  # Character.killAllSpeeds
	vel_kb = Vector2.ZERO
	face = 1 if direita else -1
	_finish("m_midAirJumpConstantTime")


# Character.unnattachFromLedge
func _unattach_from_ledge() -> void:
	if _ledge.is_empty():
		return
	pos.y += _st("height") * 1.25
	pos.x += -_st("width") if face > 0 else _st("width")
	_last_ledge = _ledge
	_ledge = {}


# --- Character.m_charRun ------------------------------------------------------------------------------

# Character.checkDoubleTap(0): soltar e apertar de novo a direção em menos de 6 quadros arranca
func _toque_duplo_lado() -> bool:
	if not no_chao:
		return false
	var esq := bool(_held["LEFT"])
	var dir := bool(_held["RIGHT"])
	var l2 := false
	if not dir and not esq and absf(vel.x) < _st("max_xSpeed"):
		_speed_let_go = true
	if cs == WALK:
		_speed_timer = 0
	else:
		_speed_timer += 1
	if (dir or esq) and cs == RUN:
		l2 = true
	if cs == TURN or cs == DASH:
		l2 = true
	if _speed_timer < int(lit.get("toque_duplo_janela", 6)) and cs in [IDLE, WALK, SKID] and esq != dir and _speed_let_go \
			and ((dir and face > 0) or (esq and face < 0)):
		_speed_let_go = false
		l2 = true
	return l2


func _init_dash(direita: bool) -> void:  # Character.initDash
	if cs == ATTACKING:
		_force_end_attack()
	_dash_ready = false
	_speed_timer = 0
	face = 1 if direita else -1
	var k := _st("accel_start_dash", -1.0)
	if k < 0.0:
		k = _st("accel_start")
	vel.x = k * _st("max_xSpeed") * (1.0 if direita else -1.0)
	_set_state(DASH)
	_ir_para("dash", 0)
	_efeito("effect_run")


func _apply_ground_influence() -> void:  # InteractiveSprite.applyGroundInfluence
	var xi := float(_plataforma.get("x_influence", 0.0))
	if no_chao and xi != 0.0:
		_attempt_to_move(xi, 0.0)


func _check_platform_bounce() -> void:  # Character.checkPlatformBounce
	var q := float(_plataforma.get("quique", 0.0))
	if no_chao and q > 0.0:
		vel.y = -q
		_unattach_from_ground()
		_set_state(JUMP_RISING)


func _anda_para(sinal: float) -> void:
	# metade de Character.m_charRun para um lado (sinal 1 = direita): no ar, deriva; no chão, anda, arranca,
	# corre e vira
	var norm := _st("norm_xSpeed")
	var maxx := _st("max_xSpeed")
	var max_ar := _st("max_jumpSpeed")
	var acel := _st("accel_rate")
	var l1 := vel.x
	var l7 := vel.x > 0.0
	if not no_chao:
		if vel.x * sinal < max_ar:
			vel.x += _st("accel_rate_air") * sinal
		if vel.x != l1 and vel.x * sinal > max_ar:
			vel.x = max_ar * sinal
	else:
		if not _running_speed_level:
			if vel.x == 0.0:
				if cs != CROUCH:
					vel.x = _st("accel_start") * norm * sinal
			elif cs == WALK:
				if vel.x * sinal < norm:
					vel.x += acel * sinal
					if vel.x * sinal > norm:
						vel.x = norm * sinal
				else:
					_decel(_st("decel_rate"))
					if vel.x * sinal < norm:
						vel.x = norm * sinal
		elif cs != CROUCH:
			if _dash_ready and _running_speed_level and cs != DASH and absf(vel.x) < maxx:
				_init_dash(sinal > 0.0)
			else:
				if vel.x * sinal < maxx:
					vel.x += acel * sinal
				if vel.x * sinal > maxx:
					_decel(_st("decel_rate"))
					if vel.x * sinal < maxx:
						vel.x = maxx * sinal
		var andando_contra := (not l7 and face < 0) if sinal > 0.0 else (l7 and face > 0)
		var tem_turn := (_linha_de("run").get("rotulos", {}) as Dictionary).has("turn")
		if _completo("m_turnTimer") and cs == RUN and andando_contra and tem_turn and rotulo_atual() != "turn":
			_set_state(TURN)
			_ir_para("turn", 0)
		elif cs == RUN and absf(vel.x) > norm and andando_contra and not tem_turn:
			vel.x = _st("accel_start") * norm * sinal
	if cs == CROUCH:
		var cw := _st("crouchWalkSpeed")
		if vel.x * sinal > cw:
			_decel(_st("decel_rate"))
		elif vel.x * sinal < cw:
			vel.x = minf(cw, vel.x * sinal + acel) * sinal
	elif no_chao and not (cs in [FLYING, INJURED, AIR_DODGE, TURN, DASH, ITEM_TOSS]):
		_set_state(RUN if _running_speed_level else WALK)
		_speed_let_go = false


func _m_char_run() -> void:
	if cs != WALK:
		_walk_timer = 0
	else:
		_walk_timer += 1
	if not _hitstun_ou_paralisia():
		_apply_ground_influence()
		_check_platform_bounce()
	var l7 := vel.x > 0.0
	var esq := bool(_held["LEFT"])
	var dir := bool(_held["RIGHT"])
	if not _hitstun_ou_paralisia():
		var maxx := _st("max_xSpeed")
		var l5 := _running_speed_level
		_running_speed_level = _toque_duplo_lado()
		var l6 := l5 != _running_speed_level
		if cs == DASH or cs == TURN:
			_running_speed_level = true
			l6 = false
		if cs == TURN and rotulo_atual() != "turn":
			_dash_ready = false
			_reset("m_turnTimer")
			_set_state(RUN)
			if face > 0:
				face = -1
				if _running_speed_level and esq != dir and dir:
					_dash_ready = true
			else:
				face = 1
				if _running_speed_level and esq != dir and esq:
					_dash_ready = true
		if cs == DASH:
			if not esq and not dir:
				_dash_ready = true
			if rotulo_atual() != "dash":
				_dash_ready = false
				_set_state(RUN)
			elif _running_speed_level and esq != dir and ((esq and face > 0) or (dir and face < 0)):
				face = -face
				_set_state(DASH_INIT)
				vel.x = 0.0
		elif cs == DASH_INIT:
			_init_dash(face > 0)
		if cs == SKID:
			_skid_timer += 1
			if not esq and not dir:
				_dash_ready = true
		else:
			_skid_timer = 0
		if cs == RUN and not _running_speed_level:
			_speed_let_go = false
			_running_speed_level = false
			_speed_timer = 0
			_dash_ready = true
			_set_state(SKID)
		var bloqueado := cs in [DASH_INIT, DODGE_ROLL, SIDESTEP_DODGE, TURN] or (cs == CROUCH and _st("crouchWalkSpeed") <= 0.0) \
			or (cs == ITEM_TOSS and no_chao)
		if dir and (not esq or face > 0) and _livre([DISABLED, ITEM_TOSS]) and not bloqueado:
			_anda_para(1.0)
		elif esq and (not dir or face < 0) and _livre([DISABLED, ITEM_TOSS]) and not bloqueado:
			_anda_para(-1.0)
		elif no_chao and not (cs in [LEDGE_ROLL, DASH_INIT, ROLL, TECH_ROLL, DODGE_ROLL, FLYING, INJURED, ATTACKING]) and vel.x != 0.0:
			_decel(_st("decel_rate"))
		if not (cs in [CAUGHT, FLYING, INJURED]):
			var l10 := 10.0 if absf(vel.x) < 5.0 else absf(vel.x) * 2.0
			if vel.x != 0.0 and not (_prevent_fall_off_state() and no_chao and _will_fall_off(pos.x + vel.x, pos.y, l10)):
				_attempt_to_move(vel.x, 0.0)
			if no_chao and cs != CAUGHT:
				_attach_to_ground()
			elif not no_chao and cs != CAUGHT and vel.x != 0.0 and cs != ATTACKING and not esq and not dir:
				_decel(_st("decel_rate_air"))
		if cs == LEDGE_HANG and _tempo("m_ledgeHangTimer") > int(lit.get("borda_espera", 4)):
			if (bool(_pressed["LEFT"]) and not dir and face > 0) or (not esq and bool(_pressed["RIGHT"]) and face < 0):
				vel.y = 0.0
				_unattach_from_ledge()
				_set_state(IDLE)
	if cs == SKID and _skid_timer < int(lit.get("derrapada_virar_ate", 2)) \
			and ((esq and l7 and face > 0) or (dir and not l7 and face < 0)):
		_set_state(TURN)
		_ir_para("turn", 0)
	if no_chao and (cs == WALK or cs == RUN) and not esq and not dir and _livre():
		if cs == RUN and absf(vel.x) < _st("max_xSpeed"):
			_speed_let_go = false
			_running_speed_level = false
			_speed_timer = 0
			_dash_ready = true
			_set_state(SKID)
		elif not _running_speed_level or vel.x == 0.0:
			_dash_ready = true
			_set_state(IDLE)
	elif cs == RUN and dir != esq:
		if dir and face < 0:
			face = 1
			_set_state(WALK)
			_running_speed_level = false
		if esq and face > 0:
			face = -1
			_set_state(WALK)
			_running_speed_level = false


# Character.m_flipDirection: parado ou andando no chão, vira para o lado apertado
func _m_flip_direction() -> void:
	if not _livre() or cs in [CROUCH, DASH, DASH_INIT, TURN] or not no_chao or _landing_skidding_chambering():
		return
	var esq := bool(_held["LEFT"])
	var dir := bool(_held["RIGHT"])
	if dir and face < 0 and not esq:
		face = 1
	elif esq and face > 0 and not dir:
		face = -1
